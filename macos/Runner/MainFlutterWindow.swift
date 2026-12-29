import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    MainFlutterWindow.removeFileDropTargets(from: flutterViewController.view)

    super.awakeFromNib()
  }

  /// Removes what `desktop_drop`, a plugin of fPaint, lays over the whole
  /// Flutter view to catch dropped files: FIDE takes none, so a file dragged
  /// over it would look welcome and then do nothing.
  static func removeFileDropTargets(from view: NSView) {
    for target in view.subviews
    where target.registeredDraggedTypes.contains(.fileURL) {
      target.removeFromSuperview()
    }
  }
}
