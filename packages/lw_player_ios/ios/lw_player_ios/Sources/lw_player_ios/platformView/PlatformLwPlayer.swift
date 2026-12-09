import Flutter
import Foundation
import UIKit

final class PlatformLwPlayer: LwPlayer {
    override init(
        playerId: Int64,
        queuingSink: QueuingEventSink<PlatformVideoEvent>,
        pcmQueuingSink: QueuingEventSink<PlatformAudioPcmEvent>,
        request: PlatformCreateRequest
    ) {
        super.init(
            playerId: playerId,
            queuingSink: queuingSink,
            pcmQueuingSink: pcmQueuingSink,
            request: request
        )
        startPrepare()
    }

    var nativeView: UIView? {
        guard !isDisposed else { return nil }
        return player.view
    }
}
