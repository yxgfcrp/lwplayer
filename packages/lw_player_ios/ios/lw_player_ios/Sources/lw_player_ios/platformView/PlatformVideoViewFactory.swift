import Flutter
import Foundation
import UIKit

final class PlatformVideoViewFactory: NSObject, FlutterPlatformViewFactory {
    private weak var plugin: LwPlayerIosPlugin?

    init(plugin: LwPlayerIosPlugin) {
        self.plugin = plugin
        super.init()
    }

    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        var playerId: Int64 = -1
        if let dict = args as? [String: Any],
           let idNum = dict["playerId"] as? NSNumber {
            playerId = idNum.int64Value
        }

        let nativeView: UIView
        if let playerView = (plugin?.getVideoPlayer(playerId) as? PlatformLwPlayer)?.nativeView {
            playerView.removeFromSuperview()
            playerView.frame = frame
            playerView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            playerView.clipsToBounds = true
            nativeView = playerView
        } else {
            let placeholder = UIView(frame: frame)
            placeholder.backgroundColor = .black
            nativeView = placeholder
        }

        return PlatformVideoView(view: nativeView)
    }
}
