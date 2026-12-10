import FSPlayer
import Flutter
import UIKit

public final class LwPlayerIosPlugin: NSObject, FlutterPlugin, LwPlayerApi {
    private let registrar: FlutterPluginRegistrar
    private var players: [Int64: LwPlayer] = [:]
    private let queuingSink = QueuingEventSink<PlatformVideoEvent>()
    private let pcmQueuingSink = QueuingEventSink<PlatformAudioPcmEvent>()
    private var nextPlatformViewId: Int64 = 100_000

    init(registrar: FlutterPluginRegistrar) {
        self.registrar = registrar
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = LwPlayerIosPlugin(registrar: registrar)
        LwPlayerApiSetup.setUp(
            binaryMessenger: registrar.messenger(),
            api: instance
        )

        registrar.register(
            PlatformVideoViewFactory(plugin: instance),
            withId: "com.nb.lw_player/video_view"
        )

        VideoEventsStreamHandler.register(
            with: registrar.messenger(),
            streamHandler: VideoEventsHandler(sink: instance.queuingSink)
        )

        AudioPcmEventsStreamHandler.register(
            with: registrar.messenger(),
            streamHandler: AudioPcmEventsHandler(plugin: instance)
        )
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        for (_, vp) in players {
            vp.dispose()
        }
        players.removeAll()
        queuingSink.setDelegate(nil)
        pcmQueuingSink.setDelegate(nil)
    }

    func getVideoPlayer(_ playerId: Int64) -> LwPlayer? {
        return players[playerId]
    }

    // ========== 生命周期 ==========

    func create(request: PlatformCreateRequest) throws -> Int64? {
        let vp: LwPlayer
        switch request.viewType {
        case .platformView:
            let id = nextPlatformViewId
            nextPlatformViewId += 1
            vp = PlatformLwPlayer(
                playerId: id,
                queuingSink: queuingSink,
                pcmQueuingSink: pcmQueuingSink,
                request: request
            )
        case .textureView:
            vp = TextureLwPlayer(
                registrar: registrar,
                queuingSink: queuingSink,
                pcmQueuingSink: pcmQueuingSink,
                request: request
            )
        }
        players[vp.playerId] = vp
        return vp.playerId
    }

    func dispose(playerId: Int64) throws {
        players.removeValue(forKey: playerId)?.dispose()
    }

    // ========== 播放控制 ==========

    func play(playerId: Int64) throws { players[playerId]?.player.play() }
    func pause(playerId: Int64) throws { players[playerId]?.player.pause() }
    func stop(playerId: Int64) throws { players[playerId]?.player.stop() }

    func seekTo(playerId: Int64, positionMs: Int64, accurate: Bool) throws {
        guard let fsPlayer = players[playerId]?.player else { return }
        fsPlayer.enableAccurateSeek(accurate)
        fsPlayer.currentPlaybackTime = TimeInterval(positionMs) / 1000.0
    }

    func setVolume(playerId: Int64, leftVolume: Double, rightVolume: Double)
        throws
    {
        guard leftVolume.isFinite, rightVolume.isFinite else { return }
        let avg = (leftVolume + rightVolume) / 2.0
        players[playerId]?.player.playbackVolume = Float(
            max(0.0, min(1.0, avg))
        )
    }

    func setLooping(playerId: Int64, looping: Bool) throws {
        players[playerId]?.player.playbackLoop = looping ? 0 : 1
    }

    func setPlaybackSpeed(playerId: Int64, speed: Double) throws {
        players[playerId]?.player.playbackRate = Float(speed)
    }

    func setOption(playerId: Int64, option: PlatformOption) throws {
        players[playerId]?.applyOption(option)
    }

    // ========== 视频时间 ==========

    func getCurrentPosition(playerId: Int64) throws -> Int64 {
        guard let sec = players[playerId]?.player.currentPlaybackTime,
            sec.isFinite, sec > 0
        else { return 0 }
        return Int64(sec * 1000.0)
    }

    func getDuration(playerId: Int64) throws -> Int64 {
        guard let sec = players[playerId]?.player.duration,
            sec.isFinite, sec > 0
        else { return 0 }
        return Int64(sec * 1000.0)
    }

    func getPlayableDuration(playerId: Int64) throws -> Int64 {
        guard let sec = players[playerId]?.player.playableDuration,
            sec.isFinite, sec > 0
        else { return 0 }
        return Int64(sec * 1000.0)
    }

    // ========== 轨道信息 ==========

    func getTrackInfo(playerId: Int64) throws -> [PlatformTrackInfo] {
        return players[playerId]?.getTrackInfo() ?? []
    }

    func selectTrack(playerId: Int64, index: Int64) throws {
        players[playerId]?.player.exchangeSelectedStream(Int32(index))
    }

    func deselectTrack(playerId: Int64, index: Int64) throws {
        players[playerId]?.deselectTrack(index: Int32(index))
    }

    func getSelectedTrack(playerId: Int64, trackType: PlatformTrackType) throws
        -> Int64
    {
        return players[playerId]?.getSelectedTrack(trackType: trackType) ?? -1
    }

    // ========== 专有功能 ==========
    @MainActor
    func snapshot(playerId: Int64, type: PlatformSnapshotType) async throws
        -> FlutterStandardTypedData?
    {
        return await players[playerId]?.takeSnapshot(type: type)
    }


    func stepToNextFrame(playerId: Int64) throws {
        players[playerId]?.player.stepToNextFrame()
    }

    func setLogLevel(playerId: Int64, level: PlatformLogLevel) throws {
        let nativeLevel: FSLogLevel
        switch level {
        case .unknown: nativeLevel = FS_LOG_UNKNOWN
        case .defaultLevel: nativeLevel = FS_LOG_DEFAULT
        case .verbose: nativeLevel = FS_LOG_VERBOSE
        case .debug: nativeLevel = FS_LOG_DEBUG
        case .info: nativeLevel = FS_LOG_INFO
        case .warn: nativeLevel = FS_LOG_WARN
        case .error: nativeLevel = FS_LOG_ERROR
        case .fatal: nativeLevel = FS_LOG_FATAL
        case .silent: nativeLevel = FS_LOG_SILENT
        }
        FSPlayer.setLogLevel(nativeLevel)
    }

    func setAudioPcmEnabled(playerId: Int64, enabled: Bool) throws {
        players[playerId]?.setAudioPcmEnabled(enabled)
    }

    func setRotateDegrees(playerId: Int64, x: Double, y: Double, z: Double)
        throws
    {
        guard let view = players[playerId]?.renderView else { return }
        view.xRotateDegrees = Float(x)
        view.yRotateDegrees = Float(y)
        view.zRotateDegrees = Float(z)
    }

    func getRotateDegrees(playerId: Int64) throws -> PlatformRotateDegrees {
        let view = players[playerId]?.renderView
        return PlatformRotateDegrees(
            x: Double(view?.xRotateDegrees ?? 0),
            y: Double(view?.yRotateDegrees ?? 0),
            z: Double(view?.zRotateDegrees ?? 0)
        )
    }

    func startFastRecord(playerId: Int64, path: String) throws -> Int64 {
        guard let fsPlayer = players[playerId]?.player else { return -1 }
        return Int64(fsPlayer.startFastRecord(path))
    }

    func stopFastRecord(playerId: Int64) throws -> Int64 {
        guard let fsPlayer = players[playerId]?.player else { return -1 }
        return Int64(fsPlayer.stopFastRecord())
    }
    
    func switchVideoDecoder(playerId: Int64, useHardware: Bool) throws -> Bool {
        guard let fsPlayer = players[playerId]?.player else { return false }
        return fsPlayer.switchVideoDecoder(useHardware)
    }

    

    func setScalingMode(playerId: Int64, mode: PlatformScalingMode) throws {
        players[playerId]?.setScalingMode(mode)
    }

    func getScalingMode(playerId: Int64) throws -> PlatformScalingMode {
        return players[playerId]?.getScalingMode() ?? .aspectFit
    }

    @MainActor
    func setBackgroundImage(
        playerId: Int64,
        imageBytes: FlutterStandardTypedData?
    ) async throws {

        guard let view = players[playerId]?.renderView else { return }

        guard view.responds(to: NSSelectorFromString("setBackgroundImage:"))
        else { return }

        var finalImage: UIImage? = nil
        if let bytes = imageBytes?.data, !bytes.isEmpty {
            let imageData = bytes
            finalImage = await Task.detached(priority: .userInitiated) {

                return UIImage(data: imageData)
            }.value
        }
        view.setValue(finalImage, forKey: "backgroundImage")
    }

    func setBackgroundBlur(playerId: Int64, iterations: Int64, sigma: Double)
        throws
    {
        guard let view = players[playerId]?.renderView else { return }
        guard
            view.responds(
                to: NSSelectorFromString("setBackgroundBlurIterations:")
            ),
            view.responds(to: NSSelectorFromString("setBackgroundBlurSigma:"))
        else {
            return
        }

        view.setValue(Int32(iterations), forKey: "backgroundBlurIterations")
        view.setValue(Float(sigma), forKey: "backgroundBlurSigma")
    }

    func setBackgroundColor(playerId: Int64, color: Int64) throws {
        guard let view = players[playerId]?.renderView else { return }
        let argb = UInt32(truncatingIfNeeded: color)
        let a = UInt8((argb >> 24) & 0xFF)
        let r = UInt8((argb >> 16) & 0xFF)
        let g = UInt8((argb >> 8) & 0xFF)
        let b = UInt8(argb & 0xFF)
        view.setBackgroundColor?(r, g: g, b: b, transparent: a == 0)
    }



    func getPlaybackMetrics(playerId: Int64) throws -> PlatformPlaybackMetrics {
        guard let fsPlayer = players[playerId]?.player else {
            return PlatformPlaybackMetrics(
                tcpSpeedBytesPerSec: 0,
                videoCachedDurationMs: 0,
                audioCachedDurationMs: 0,
                isHdrContent: false
            )
        }
        let speed = fsPlayer.currentDownloadSpeed()
        let playableSec = fsPlayer.playableDuration
        let cachedMs =
            (playableSec.isFinite && playableSec > 0)
            ? Int64(playableSec * 1000.0) : 0

        // 通过 videoMeta 判断当前视频流本身是否为 HDR（PQ: smpte2084 / HLG: arib-std-b67）
        var isHdr = false
        if let videoMeta = fsPlayer.monitor.videoMeta as? [String: Any],
            let colorTrc = videoMeta["color_trc"] as? String
        {
            let trc = colorTrc.lowercased()
            isHdr =
                trc.contains("smpte2084") || trc.contains("arib-std-b67")
                || trc.contains("hdr")
        }

        return PlatformPlaybackMetrics(
            tcpSpeedBytesPerSec: speed,
            videoCachedDurationMs: cachedMs,
            audioCachedDurationMs: cachedMs,
            isHdrContent: isHdr
        )
    }

    func setColorPreference(
        playerId: Int64,
        brightness: Double,
        saturation: Double,
        contrast: Double
    ) throws {
        players[playerId]?.renderView?.colorPreference =
            FSColorConvertPreference(
                brightness: Float(brightness),
                saturation: Float(saturation),
                contrast: Float(contrast)
            )
    }
    
    func setSubtitleExtraDelay(playerId: Int64, delay: Double) throws {
        players[playerId]?.player.currentSubtitleExtraDelay = Float(delay)
    }
    
    func getSubtitleExtraDelay(playerId: Int64) throws -> Double {
        return Double(players[playerId]?.player.currentSubtitleExtraDelay ?? 0)
    }
    
    func setAudioExtraDelay(playerId: Int64, delay: Double) throws {
        players[playerId]?.player.currentAudioExtraDelay = Float(delay)
    }
    
    func getAudioExtraDelay(playerId: Int64) throws -> Double {
        return Double(players[playerId]?.player.currentAudioExtraDelay ?? 0)
    }
    
    
    func setSubtitlePreference(
        playerId: Int64,
        config: PlatformSubtitleConfig?
    ) throws {
        players[playerId]?.setSubtitlePreference(config)
    }
    
    
    func loadThenActiveSubtitle(playerId: Int64, path: String) throws -> Bool {
        guard let url = toUrl(path) else { return false }
        return players[playerId]?.player.loadThenActiveSubtitle(url) ?? false
    }
    
    
    func addOnlyExternalSubtitle(playerId: Int64, path: String) throws -> Int64
    {
        guard let url = toUrl(path) else { return -1 }
        return (players[playerId]?.player.loadSubtitleOnly(url) ?? false)
            ? 0 : -1
    }
    
    
    func addOnlyExternalSubtitles(playerId: Int64, paths: [String]) throws
        -> Int64
    {
        let urls = paths.compactMap { toUrl($0) }
        return (players[playerId]?.player.loadSubtitlesOnly(urls) ?? false)
            ? Int64(urls.count) : 0
    }
    
    
    func setAudioChannel(playerId: Int64, channel: PlatformAudioChannel) throws
    {
        players[playerId]?.setAudioChannel(channel)
    }
    
    
    func getAudioChannel(playerId: Int64) throws -> PlatformAudioChannel {
        return players[playerId]?.getAudioChannel() ?? .stereo
    }
    
    
    private func toUrl(_ path: String) -> URL? {
        if path.hasPrefix("file://") {
            if let url = URL(string: path) { return url }
            let rawPath = String(path.dropFirst("file://".count))
            return URL(fileURLWithPath: rawPath)
        }
        if path.hasPrefix("http://") || path.hasPrefix("https://") {
            if let url = URL(string: path) { return url }
            if let encoded = path.addingPercentEncoding(
                withAllowedCharacters: .urlFragmentAllowed
            ) {
                return URL(string: encoded)
            }
            return nil
        }
        return URL(fileURLWithPath: path)
    }

    
    // ========== Stream Handlers ==========

    private final class VideoEventsHandler: VideoEventsStreamHandler {
        private let sink: QueuingEventSink<PlatformVideoEvent>
        init(sink: QueuingEventSink<PlatformVideoEvent>) {
            self.sink = sink
        }

        override func onListen(
            withArguments arguments: Any?,
            sink events: PigeonEventSink<PlatformVideoEvent>
        ) {
            sink.setDelegate(events)
        }

        override func onCancel(withArguments arguments: Any?) {
            sink.setDelegate(nil)
        }
    }

    private final class AudioPcmEventsHandler: AudioPcmEventsStreamHandler {
        private weak var plugin: LwPlayerIosPlugin?

        init(plugin: LwPlayerIosPlugin) {
            self.plugin = plugin
        }

        override func onListen(
            withArguments arguments: Any?,
            sink events: PigeonEventSink<PlatformAudioPcmEvent>
        ) {
            plugin?.pcmQueuingSink.setDelegate(events)
        }

        override func onCancel(withArguments arguments: Any?) {
            plugin?.pcmQueuingSink.setDelegate(nil)
            plugin?.players.values.forEach { $0.setAudioPcmEnabled(false) }
            plugin?.pcmQueuingSink.clearIf { _ in true }
        }
    }

}
