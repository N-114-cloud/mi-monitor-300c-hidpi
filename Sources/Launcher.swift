import AppKit
import SwiftUI

@MainActor final class Delegate: NSObject, NSApplicationDelegate {
  var controller: Controller?
  var window: NSWindow?
  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      let c = Controller(try Launcher.reference())
      c.refresh()
      controller = c
      let host = NSHostingController(rootView: Dashboard(c: c))
      host.sizingOptions = [.preferredContentSize]
      let w = NSWindow(contentViewController: host)
      w.styleMask = [.titled, .closable, .miniaturizable]
      w.isReleasedWhenClosed = false
      w.title = "小米屏幕助手"
      w.setContentSize(host.view.fittingSize)
      w.appearance = NSAppearance(named: .aqua)
      if let target = NSScreen.screens.first(where: {
        ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32)
          == CGMainDisplayID()
      }) {
        w.setFrameOrigin(
          NSPoint(
            x: target.visibleFrame.midX - w.frame.width / 2,
            y: target.visibleFrame.midY - w.frame.height / 2))
      }
      window = w
      let menu = NSMenu()
      let root = NSMenuItem()
      let items = NSMenu()
      items.addItem(
        withTitle: "退出小米屏幕助手", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
      root.submenu = items
      menu.addItem(root)
      NSApp.mainMenu = menu
      w.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
    } catch {
      NSAlert(error: error).runModal()
      NSApp.terminate(nil)
    }
  }
  func applicationDidChangeScreenParameters(_ n: Notification) { controller?.changed() }
  func applicationShouldTerminateAfterLastWindowClosed(_ application: NSApplication) -> Bool {
    true
  }
}

@main @MainActor struct Launcher {
  static func reference() throws -> Reference {
    guard let file = Bundle.main.url(forResource: "Profile", withExtension: "json") else {
      throw Problem("未找到小米屏校准档案。")
    }
    return try JSONDecoder().decode(Reference.self, from: Data(contentsOf: file))
  }
  static func main() {
    let application = NSApplication.shared
    let args = CommandLine.arguments
    if args.contains("--verify") {
      application.setActivationPolicy(.prohibited)
      do {
        let ref = try reference()
        let s = try Screens.capture()
        let checked = decide(s, ref)
        guard !checked.blocked else { throw Problem("请检查连接及显示模式列表。") }
        try Screens.preflight(s, ref: ref)
        let after = try Screens.capture()
        guard s == after else { throw Problem("检测过程中屏幕发生变化。") }
        let c = Controller(ref)
        c.refresh()
        guard c.snapshot == s, c.state == checked else { throw Problem("显示结果不一致。") }
        if args.contains("--render") {
          let v = NSHostingView(rootView: Dashboard(c: c))
          v.setFrameSize(v.fittingSize)
          v.layoutSubtreeIfNeeded()
          if let b = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
            v.cacheDisplay(in: v.bounds, to: b)
            try b.representation(using: .png, properties: [:])?.write(
              to: URL(fileURLWithPath: "Dashboard.png"))
          }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        print(String(decoding: try encoder.encode(after), as: UTF8.self))
        print(
          "Catalog matched. CG configuration built and cancelled. No mode applied. State:", checked)
        exit(checked == .matched ? 0 : 2)
      } catch {
        print(error.localizedDescription)
        exit(1)
      }
    }
    let delegate = Delegate()
    application.setActivationPolicy(.regular)
    application.delegate = delegate
    withExtendedLifetime(delegate) { application.run() }
  }
}
