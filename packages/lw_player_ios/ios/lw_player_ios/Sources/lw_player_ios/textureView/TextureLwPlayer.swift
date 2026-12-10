import CoreImage
import FSPlayer
import Flutter
import Foundation
import UIKit

final class TextureLwPlayer: LwPlayer, FlutterTexture,
    FSVideoRenderingDelegate
{
    private let textureRegistry: FlutterTextureRegistry?
    private var latestPixelBuffer: CVPixelBuffer?
    private let bufferLock = NSLock()
    private var _assignedTextureId: Int64 = -1

    private static let sharedCIContext = CIContext(options: [
        .useSoftwareRenderer: false
    ])

    override var playerId: Int64 {
        return _assignedTextureId
    }

    init(
        registrar: FlutterPluginRegistrar,
        queuingSink: QueuingEventSink<PlatformVideoEvent>,
        pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
        request: PlatformCreateRequest
    ) {
        let registry = registrar.textures()
        self.textureRegistry = registry
        super.init(
            playerId: -1,
            queuingSink: queuingSink,
            pcmQueuingSink: pcmQueuingSink,
            request: request
        )

        self._assignedTextureId = registry.register(self)

        if let view = self.renderView {
            view.preventDisplay = true
            view.displayDelegate = self
        }
        startPrepare()
    }

    override func takeSnapshot(type: PlatformSnapshotType) async
        -> FlutterStandardTypedData?
    {
        if isDisposed { return nil }

        let naturalSize = player.naturalSize

        bufferLock.lock()
        let pixelBuffer = latestPixelBuffer
        bufferLock.unlock()

        guard let buffer = pixelBuffer else { return nil }

        return await Task.detached(priority: .userInitiated) {
            let ciImage = CIImage(cvPixelBuffer: buffer)
            var targetRect = ciImage.extent

            if naturalSize.width > 0, naturalSize.height > 0,
                naturalSize.width <= targetRect.width,
                naturalSize.height <= targetRect.height
            {
                targetRect = CGRect(
                    x: (targetRect.width - naturalSize.width) / 2.0,
                    y: (targetRect.height - naturalSize.height) / 2.0,
                    width: naturalSize.width,
                    height: naturalSize.height
                )
            }

            guard
                let cgImage = TextureLwPlayer.sharedCIContext.createCGImage(
                    ciImage,
                    from: targetRect
                )
            else {
                return nil
            }
            guard let pngData = UIImage(cgImage: cgImage).pngData() else {
                return nil
            }
            return FlutterStandardTypedData(bytes: pngData)
        }.value
    }

    func videoRenderingWillDisplay(
        _ renderer: FSVideoRenderingProtocol,
        videoFrame: CVPixelBuffer
    ) -> Unmanaged<CVPixelBuffer>? {
        applyCleanApertureIfNeeded(videoFrame)

        bufferLock.lock()
        if isDisposed {
            bufferLock.unlock()
            return Unmanaged.passUnretained(videoFrame)
        }
        latestPixelBuffer = videoFrame
        let texId = _assignedTextureId
        bufferLock.unlock()

        if texId != -1 {
            textureRegistry?.textureFrameAvailable(texId)
        }
        return Unmanaged.passUnretained(videoFrame)
    }

    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        bufferLock.lock()
        defer { bufferLock.unlock() }
        guard !isDisposed, let buffer = latestPixelBuffer else { return nil }
        // 必须 passRetained：Flutter 引擎持有此 buffer 直到上传纹理完成
        return Unmanaged.passRetained(buffer)
    }

    private func applyCleanApertureIfNeeded(_ pixelBuffer: CVPixelBuffer) {
        let validW = Int(player.naturalSize.width)
        let validH = Int(player.naturalSize.height)
        let bufferW = CVPixelBufferGetWidth(pixelBuffer)
        let bufferH = CVPixelBufferGetHeight(pixelBuffer)

        guard validW > 0, validH > 0, validW < bufferW || validH < bufferH
        else {
            return
        }

        if #available(iOS 15.0, *) {
            if CVBufferCopyAttachment(
                pixelBuffer,
                kCVImageBufferCleanApertureKey,
                nil
            ) != nil {
                return
            }
        } else {
            if CVBufferGetAttachment(
                pixelBuffer,
                kCVImageBufferCleanApertureKey,
                nil
            ) != nil {
                return
            }
        }

        let dict: [CFString: Any] = [
            kCVImageBufferCleanApertureWidthKey: validW,
            kCVImageBufferCleanApertureHeightKey: validH,
            kCVImageBufferCleanApertureHorizontalOffsetKey: Double(
                validW - bufferW
            ) / 2.0,
            kCVImageBufferCleanApertureVerticalOffsetKey: Double(
                validH - bufferH
            ) / 2.0,
        ]
        CVBufferSetAttachment(
            pixelBuffer,
            kCVImageBufferCleanApertureKey,
            dict as CFDictionary,
            .shouldPropagate
        )
    }

    override func dispose() {
        renderView?.displayDelegate = nil

        bufferLock.lock()
        let texId = _assignedTextureId
        _assignedTextureId = -1
        latestPixelBuffer = nil
        bufferLock.unlock()

        if texId != -1 {
            textureRegistry?.unregisterTexture(texId)
        }
        super.dispose()
    }
}
