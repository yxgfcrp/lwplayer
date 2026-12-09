import Flutter
import UIKit

final class PlatformVideoView: NSObject, FlutterPlatformView {
    private let _view: UIView

    init(view: UIView) {
        self._view = view
        super.init()
    }

    func view() -> UIView {
        return _view
    }
}
