import AVFoundation
import FSPlayer
import Flutter
import Foundation
import QuartzCore
import UIKit

class LwPlayer: NSObject {

    private let _basePlayerId: Int64

    var playerId: Int64 {
        return _basePlayerId
    }

    let player: FSPlayer
    let queuingSink: QueuingEventSink<PlatformVideoEvent>
    let pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>

    private(set) var isDisposed = false
    private var isPrepared = false
    private var isAudioPcmEnabled = false
    private var lastPcmSendTimeSec: CFTimeInterval = 0
    private let autoPlay: Bool
    private var trackTypeCache: [Int32: String] = [:]

    var isDestroyed: Bool {
        return isDisposed
    }

    var renderView: (UIView & FSVideoRenderingProtocol)? {
        return player.view as? (UIView & FSVideoRenderingProtocol)
    }

    init(
        playerId: Int64,
        queuingSink: QueuingEventSink<PlatformVideoEvent>,
        pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
        request: PlatformCreateRequest
    ) {
        self._basePlayerId = playerId
        self.queuingSink = queuingSink
        self.pcmQueuingSink = pcmQueuingSink
        self.autoPlay = request.autoPlay

        let options = FSOptions.byDefault()
        for opt in request.options {
            LwPlayer.applyOption(opt, to: options)
        }

        if !request.httpHeaders.isEmpty {
            if !request.httpHeaders.isEmpty {
                let headersStr =
                    request.httpHeaders.map { "\($0.key): \($0.value)" }.joined(
                        separator: "\r\n"
                    ) + "\r\n"
                options.setFormatOptionValue(headersStr, forKey: "headers")
            }
        }

        let contentStr: String
        if request.sourceType == .file, request.uri.hasPrefix("file://"),
            let url = URL(string: request.uri)
        {
            contentStr = url.path
        } else {
            contentStr = request.uri
        }

        try? AVAudioSession.sharedInstance().setCategory(
            .playback,
            mode: .default
        )
        try? AVAudioSession.sharedInstance().setActive(true)

        self.player = FSPlayer(
            content: contentStr,
            options: options
        )
        super.init()

        setupNotifications()
    }

    func startPrepare() {
        guard !isDisposed, !isPrepared else { return }
        isPrepared = true
        player.prepareToPlay()
    }

    func onVideoSizeUpdated(width: Int, height: Int) {}

    func dispose() {
        if isDisposed { return }
        isDisposed = true
        isAudioPcmEnabled = false

        player.audioSamplesCallback = { _, _, _, _ in }
        NotificationCenter.default.removeObserver(self)

        let idToClear = self.playerId
        player.shutdown()
        queuingSink.clearIf { $0.playerId == idToClear }
        pcmQueuingSink.clearIf { $0.playerId == idToClear }
    }

    // ========== 参数配置 ==========

    func applyOption(_ opt: PlatformOption) {
        guard !isDisposed else { return }
        let cat = LwPlayer.mapOptionCategory(opt.category)
        if let num = opt.value as? NSNumber {
            player.setOptionIntValue(num.int64Value, forKey: opt.key, of: cat)
        } else if let str = opt.value as? String {
            if let intVal = Int64(str) {
                player.setOptionIntValue(intVal, forKey: opt.key, of: cat)
            } else {
                player.setOptionValue(str, forKey: opt.key, of: cat)
            }
        }
    }

    private static func applyOption(
        _ opt: PlatformOption,
        to options: FSOptions?
    ) {
        let cat = mapOptionCategory(opt.category)
        if let num = opt.value as? NSNumber {
            options?.setOptionIntValue(num.int64Value, forKey: opt.key, of: cat)
        } else if let str = opt.value as? String {
            if let intVal = Int64(str) {
                options?.setOptionIntValue(intVal, forKey: opt.key, of: cat)
            } else {
                options?.setOptionValue(str, forKey: opt.key, of: cat)
            }
        }
    }

    private static func mapOptionCategory(_ category: PlatformOptionCategory)
        -> FSOptionCategory
    {
        switch category {
        case .format: return FSOptionCategory(rawValue: 1)
        case .codec: return FSOptionCategory(rawValue: 2)
        case .sws: return FSOptionCategory(rawValue: 3)
        case .player: return FSOptionCategory(rawValue: 4)
        }
    }

    // ========== 轨道信息 ==========

    private static func parseInt64(_ value: Any?) -> Int64? {
        if let num = value as? NSNumber { return num.int64Value }
        if let str = value as? String { return Int64(str) }
        return nil
    }

    private static func parseDouble(_ value: Any?) -> Double? {
        if let num = value as? NSNumber { return num.doubleValue }
        if let str = value as? String { return Double(str) }
        return nil
    }

    func getTrackInfo() -> [PlatformTrackInfo] {
        guard !isDisposed,
            let meta = player.monitor.mediaMeta,
            let streams = meta[FS_KEY_STREAMS] as? [[String: Any]]
        else {
            return []
        }

        trackTypeCache.removeAll()
        return streams.compactMap { stream in
            guard let idx = LwPlayer.parseInt64(stream[FS_KEY_STREAM_IDX])
            else {
                return nil
            }
            let rawType = (stream[FS_KEY_STREAM_TYPE] as? String) ?? ""
            trackTypeCache[Int32(idx)] = rawType

            let trackType: PlatformTrackType
            switch rawType.lowercased() {
            case FS_VAL_TYPE__VIDEO: trackType = .video
            case FS_VAL_TYPE__AUDIO: trackType = .audio
            case FS_VAL_TYPE__SUBTITLE: trackType = .timedText
            default: trackType = .unknown
            }

            let fpsNum = LwPlayer.parseDouble(stream[FS_KEY_FPS_NUM]) ?? 0
            let fpsDen = LwPlayer.parseDouble(stream[FS_KEY_FPS_DEN]) ?? 0
            let fps = (fpsNum > 0 && fpsDen > 0) ? (fpsNum / fpsDen) : nil

            let bitrate = LwPlayer.parseInt64(stream[FS_KEY_BITRATE])
            let width = LwPlayer.parseInt64(stream[FS_KEY_WIDTH])
            let height = LwPlayer.parseInt64(stream[FS_KEY_HEIGHT])
            let sampleRate = LwPlayer.parseInt64(stream[FS_KEY_SAMPLE_RATE])
            let lang = stream[FS_KEY_LANGUAGE] as? String

            let channelLayout =
                LwPlayer.parseInt64(stream["channel_layout"]) ?? 0
            let channelCount =
                channelLayout > 0 ? Int64(channelLayout.nonzeroBitCount) : nil

            return PlatformTrackInfo(
                index: idx,
                trackType: trackType,
                language: (lang?.isEmpty == false) ? lang : "und",
                codec: stream[FS_KEY_CODEC_NAME] as? String,
                bitrate: (bitrate ?? 0) > 0 ? bitrate : nil,
                width: (width ?? 0) > 0 ? width : nil,
                height: (height ?? 0) > 0 ? height : nil,
                frameRate: fps,
                sampleRate: (sampleRate ?? 0) > 0 ? sampleRate : nil,
                channelCount: channelCount
            )
        }
    }

    func deselectTrack(index: Int32) {
        guard !isDisposed else { return }
        if trackTypeCache[index] == nil {
            _ = getTrackInfo()
        }
        guard let rawType = trackTypeCache[index], !rawType.isEmpty else {
            return
        }

        let trackTypeEnum: PlatformTrackType?
        switch rawType.lowercased() {
        case FS_VAL_TYPE__VIDEO: trackTypeEnum = .video
        case FS_VAL_TYPE__AUDIO: trackTypeEnum = .audio
        case FS_VAL_TYPE__SUBTITLE: trackTypeEnum = .timedText
        default: trackTypeEnum = nil
        }

        if let type = trackTypeEnum,
            getSelectedTrack(trackType: type) != Int64(index)
        {
            return
        }

        player.closeCurrentStream(rawType)
    }

    func getSelectedTrack(trackType: PlatformTrackType) -> Int64 {
        guard !isDisposed, let meta = player.monitor.mediaMeta else {
            return -1
        }
        switch trackType {
        case .video:
            return LwPlayer.parseInt64(meta[FS_VAL_TYPE__VIDEO]) ?? -1
        case .audio:
            return LwPlayer.parseInt64(meta[FS_VAL_TYPE__AUDIO]) ?? -1
        case .timedText, .subtitle:
            return LwPlayer.parseInt64(meta[FS_VAL_TYPE__SUBTITLE]) ?? -1
        case .unknown, .metadata:
            return -1
        }
    }

    // ========== 专有功能（截图 / 缩放 / 字幕 / 声道 / PCM） ==========
    @MainActor
    func takeSnapshot(type: PlatformSnapshotType) async -> FlutterStandardTypedData? {
        if isDisposed { return nil }
        guard let view = renderView else { return nil }

        let nativeType: FSSnapshotType
        switch type {
        case .origin: nativeType = FSSnapshotTypeOrigin
        case .screen: nativeType = FSSnapshotTypeScreen
        case .effectOrigin: nativeType = FSSnapshotTypeEffect_Origin
        case .effectSubtitleOrigin:
            nativeType = FSSnapshotTypeEffect_Subtitle_Origin
        }

        // UI 线程（@MainActor）安全访问 UIView 获取画面，并用 takeRetainedValue() 防止内存泄漏
        let cgImage = view.snapshot(nativeType).takeRetainedValue()

        // 切换到后台工作线程执行耗时的 PNG 编码压缩，不阻塞 UI
        return await Task.detached(priority: .userInitiated) {
            let uiImage = UIImage(cgImage: cgImage)
            guard let pngData = uiImage.pngData() else { return nil }
            return FlutterStandardTypedData(bytes: pngData)
        }.value
    }



    func setAudioPcmEnabled(_ enabled: Bool) {
        if isDisposed { return }
        isAudioPcmEnabled = enabled

        if !enabled {
            player.audioSamplesCallback = { _, _, _, _ in }
            let idToClear = self.playerId
            pcmQueuingSink.clearIf { $0.playerId == idToClear }
            lastPcmSendTimeSec = 0
            return
        }

        player.audioSamplesCallback = {
            [weak self] samples, sampleSize, sampleRate, channels in

            guard let self = self, !self.isDisposed, self.isAudioPcmEnabled
            else { return }
            let targetPlayerId = self.playerId
            let sr = Int64(sampleRate)
            let ch = Int64(channels)
            if sampleSize == -1 || samples == nil {
                // 缓冲区清空信号：立即清理队列中未发送的旧音频帧
                self.pcmQueuingSink.clearIf { $0.playerId == targetPlayerId }
                self.lastPcmSendTimeSec = 0
                self.pcmQueuingSink.success(
                    PlatformAudioPcmEvent(
                        playerId: targetPlayerId,
                        bytes: FlutterStandardTypedData(bytes: Data()),
                        sampleRate: sr,
                        channels: ch,
                        isFlushed: true
                    )
                )
                return
            }
            // 波形渲染节流（约 30 FPS / 33ms），防止 QueuingEventSink 队列溢出及跨端压力
            let now = CACurrentMediaTime()
            if now - self.lastPcmSendTimeSec < 0.033 {
                return
            }
            self.lastPcmSendTimeSec = now
            let byteCount = Int(sampleSize) * MemoryLayout<Int16>.size
            let data = Data(bytes: samples!, count: byteCount)
            // QueuingEventSink.success 内部自带 NSLock 与主线程切换，可直接安全调用
            self.pcmQueuingSink.success(
                PlatformAudioPcmEvent(
                    playerId: targetPlayerId,
                    bytes: FlutterStandardTypedData(bytes: data),
                    sampleRate: sr,
                    channels: ch,
                    isFlushed: false
                )
            )
        }
    }

    func setScalingMode(_ mode: PlatformScalingMode) {
        guard !isDisposed else { return }
        switch mode {
        case .aspectFit: player.scalingMode = .aspectFit
        case .aspectFill: player.scalingMode = .aspectFill
        case .fill: player.scalingMode = .fill
        }
    }

    func getScalingMode() -> PlatformScalingMode {
        guard !isDisposed else { return .aspectFit }
        switch player.scalingMode {
        case .aspectFill: return .aspectFill
        case .fill: return .fill
        default: return .aspectFit
        }
    }

    func setSubtitlePreference(_ config: PlatformSubtitleConfig?) {
        guard !isDisposed else { return }
        var pref = fs_subtitle_default_preference()
        if let config = config {
            pref.Scale = Float(config.scale)
            pref.BottomMargin = Float(config.bottomMargin)
            pref.ForceOverride = Int32(config.forceOverride)
            pref.PrimaryColour = UInt32(
                truncatingIfNeeded: config.primaryColour
            )
            pref.SecondaryColour = UInt32(
                truncatingIfNeeded: config.secondaryColour
            )
            pref.BackColour = UInt32(truncatingIfNeeded: config.backColour)
            pref.OutlineColour = UInt32(
                truncatingIfNeeded: config.outlineColour
            )
            pref.Outline = Float(config.outline)
            withUnsafeMutablePointer(to: &pref.FontName) { ptr in
                LwPlayer.copyString(config.fontName, to: ptr, capacity: 256)
            }
            withUnsafeMutablePointer(to: &pref.FontsDir) { ptr in
                LwPlayer.copyString(config.fontsDir, to: ptr, capacity: 1024)
            }
        }
        player.subtitlePreference = pref
    }

    private static func copyString(
        _ str: String,
        to tuplePtr: UnsafeMutableRawPointer,
        capacity: Int
    ) {
        memset(tuplePtr, 0, capacity)
        _ = str.withCString { cStr in
            strncpy(
                tuplePtr.assumingMemoryBound(to: CChar.self),
                cStr,
                capacity - 1
            )
        }
    }

    func setAudioChannel(_ channel: PlatformAudioChannel) {
        guard !isDisposed else { return }
        switch channel {
        case .stereo: player.setAudioChannel(FSAudioChannelStereo)
        case .right: player.setAudioChannel(FSAudioChannelRight)
        case .left: player.setAudioChannel(FSAudioChannelLeft)
        }
    }

    func getAudioChannel() -> PlatformAudioChannel {
        guard !isDisposed else { return .stereo }
        switch player.getAudioChanne() {
        case FSAudioChannelRight: return .right
        case FSAudioChannelLeft: return .left
        default: return .stereo
        }
    }

    // ========== 事件监听器 ==========
    private func setupNotifications() {
        let nc = NotificationCenter.default
        nc.addObserver(
            self,
            selector: #selector(onPrepared),
            name: .FSPlayerIsPreparedToPlay,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onDidFinish(_:)),
            name: .FSPlayerDidFinish,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onLoadStateChanged),
            name: .FSPlayerLoadStateDidChange,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onPlaybackStateChanged),
            name: .FSPlayerPlaybackStateDidChange,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onNaturalSizeAvailable),
            name: .FSPlayerNaturalSizeAvailable,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onSeekComplete),
            name: .FSPlayerDidSeekComplete,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onFirstVideoFrame),
            name: .FSPlayerFirstVideoFrameRendered,
            object: player
        )
        nc.addObserver(
            self,
            selector: #selector(onAfterSeekFirstFrame),
            name: .FSPlayerAfterSeekFirstVideoFrameDisplay,
            object: player
        )
    }

    @objc private func onPrepared() {
        guard !isDisposed else { return }
        let size = player.naturalSize
        let width = Int(size.width)
        let height = Int(size.height)
        onVideoSizeUpdated(width: width, height: height)

        let rawDuration = player.duration
        let durationMs =
            (rawDuration.isFinite && rawDuration > 0)
            ? Int64(rawDuration * 1000.0)
            : 0

        queuingSink.success(
            PlatformVideoEvent(
                playerId: playerId,
                eventType: .initialized,
                durationMs: durationMs,
                width: Int64(width),
                height: Int64(height),
                sarNum: 1,
                sarDen: 1,
                loadState: Int64(
                    FSPlayerLoadState.playable.rawValue
                        | FSPlayerLoadState.playthroughOK.rawValue
                )
            )
        )
        if autoPlay { player.play() }
    }

    @objc private func onDidFinish(_ note: Notification) {
        guard !isDisposed else { return }
        let reason =
            note.userInfo?[FSPlayerDidFinishReasonUserInfoKey] as? Int ?? 0
        if reason == FSFinishReason.playbackError.rawValue {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId: playerId,
                    eventType: .error,
                    what: -1,
                    extra: -1
                )
            )
        } else {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId: playerId,
                    eventType: .completed
                )
            )
        }
    }

    @objc private func onLoadStateChanged() {
        guard !isDisposed else { return }
        let state = player.loadState
        if state.contains(.stalled) {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId: playerId,
                    eventType: .bufferingStart,
                    loadState: Int64(FSPlayerLoadState.stalled.rawValue)
                )
            )
        } else if state.contains(.playable) {
            queuingSink.success(
                PlatformVideoEvent(
                    playerId: playerId,
                    eventType: .bufferingEnd,
                    loadState: Int64(
                        FSPlayerLoadState.playable.rawValue
                            | FSPlayerLoadState.playthroughOK.rawValue
                    )
                )
            )
        }
    }

    @objc private func onPlaybackStateChanged() {
        guard !isDisposed else { return }
        let mapped: PlatformPlaybackState
        switch player.playbackSchedule {
        case .idle: mapped = .idle
        case .initialized: mapped = .initialized
        case .preparing: mapped = .preparing
        case .prepared: mapped = .prepared
        case .started: mapped = .started
        case .paused: mapped = .paused
        case .completed: mapped = .completed
        case .stopped: mapped = .stopped
        case .error: mapped = .error
        @unknown default: mapped = .unknown
        }
        queuingSink.success(
            PlatformVideoEvent(
                playerId: playerId,
                eventType: .playbackStateChanged,
                playbackState: mapped
            )
        )
    }

    @objc private func onNaturalSizeAvailable() {
        guard !isDisposed else { return }
        let size = player.naturalSize
        let width = Int(size.width)
        let height = Int(size.height)
        if width > 0 && height > 0 {
            onVideoSizeUpdated(width: width, height: height)
            queuingSink.success(
                PlatformVideoEvent(
                    playerId: playerId,
                    eventType: .videoSizeChanged,
                    width: Int64(width),
                    height: Int64(height),
                    sarNum: 1,
                    sarDen: 1
                )
            )
        }
    }

    @objc private func onSeekComplete() {
        guard !isDisposed else { return }
        queuingSink.success(
            PlatformVideoEvent(
                playerId: playerId,
                eventType: .seekComplete
            )
        )
    }

    @objc private func onFirstVideoFrame() {
        guard !isDisposed else { return }
        queuingSink.success(
            PlatformVideoEvent(
                playerId: playerId,
                eventType: .videoRenderingStart,
                firstFrameCostMs: 0
            )
        )
    }

    @objc private func onAfterSeekFirstFrame() {
        guard !isDisposed else { return }
        queuingSink.success(
            PlatformVideoEvent(
                playerId: playerId,
                eventType: .afterSeekFirstFrame,
                seekFirstFrameCostMs: 0
            )
        )
    }
}
