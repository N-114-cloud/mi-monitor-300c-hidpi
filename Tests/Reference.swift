import AppKit

@main struct Calibrate {
  static func main() {
    do { try run() } catch {
      print(error.localizedDescription)
      exit(1)
    }
  }
  static func run() throws {
    _ = NSApplication.shared
    let s = try Screens.capture()
    let native = CommandLine.arguments.dropFirst().first == "--native"
    let m = s.primary.mode
    let sizeOK =
      native
      ? (m.w == 3840 && m.h == 2160 && m.pw == 3840 && m.ph == 2160 && m.usable
        && abs(m.hz - 120) < 0.1) : m.targetSize
    guard s.identitiesOK, sizeOK, s.primary.fixed,
      s.primary.signal.target, s.secondary.angle == 270, s.rightPanel.x == 0, s.rightPanel.y == 0
    else {
      throw Problem("校准前请检查桌面档位、固定 120 Hz、两块屏幕的方向和排列。")
    }
    let enc = JSONEncoder()
    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
    let ref = Reference(target: s.primary.mode, catalog: s.catalog)
    if !native { _ = try Screens.selectedMode(s, ref: ref) }
    guard try Screens.capture() == s else { throw Problem("采样期间显示状态改变，请重试。") }
    try enc.encode(ref).write(
      to: URL(fileURLWithPath: native ? "Native.json" : "Profile.json"),
      options: .withoutOverwriting)
    print(String(decoding: try enc.encode(s), as: UTF8.self))
  }
}
