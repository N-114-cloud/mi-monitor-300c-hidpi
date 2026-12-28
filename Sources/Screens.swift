import AppKit
import CryptoKit

struct Problem: LocalizedError {
  let message: String
  init(_ text: String) { message = text }
  var errorDescription: String? { message }
}
func describe(_ m: CGDisplayMode) -> Mode {
  Mode(
    id: m.ioDisplayModeID, w: m.width, h: m.height, pw: m.pixelWidth, ph: m.pixelHeight,
    hz: m.refreshRate, usable: m.isUsableForDesktopGUI())
}
enum Screens {
  typealias Record = [String: Any]
  static func signals() throws -> [String: Signal] {
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/ioreg")
    task.arguments = ["-arw0", "-d1", "-c", "IOMobileFramebufferShim"]
    task.standardOutput = pipe
    try task.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0,
      let list = try PropertyListSerialization.propertyList(from: data, format: nil) as? [Record]
    else {
      throw Problem("读不到实际输出信号，已停止。")
    }
    var result = [String: Signal]()
    for d in list {
      guard let attrs = d["DisplayAttributes"] as? Record,
        let product = attrs["ProductAttributes"] as? Record,
        let v = product["LegacyManufacturerID"] as? UInt32, let p = product["ProductID"] as? UInt32,
        let active = d["DPTimingModeId"] as? Int, let timings = d["TimingElements"] as? [Record],
        let t = timings.first(where: { $0["ID"] as? Int == active }),
        t["IsVirtual"] as? Bool == false, t["IsInterlaced"] as? Bool == false,
        let hor = t["HorizontalAttributes"] as? Record,
        let vert = t["VerticalAttributes"] as? Record,
        let w = hor["Active"] as? Int, let h = vert["Active"] as? Int,
        let raw = vert["SyncRate"] as? Double,
        w > 0, h > 0, raw > 0
      else { continue }
      let key = "\(v).\(p)"
      guard result[key] == nil else { throw Problem("检测到同型号的多个输出，已停止。") }
      result[key] = Signal(w: w, h: h, hz: raw / 65536.0)
    }
    return result
  }
  static func allModes(_ id: UInt32) throws -> [CGDisplayMode] {
    let opts = [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary
    guard let list = CGDisplayCopyAllDisplayModes(id, opts) as? [CGDisplayMode], !list.isEmpty
    else {
      throw Problem("无法读取系统可用的显示模式。")
    }
    return list
  }
  static func digest(_ list: [CGDisplayMode]) -> String {
    let rows = list.map { m in
      "\(m.ioDisplayModeID) \(m.width) \(m.height) \(m.pixelWidth) \(m.pixelHeight) \(m.refreshRate) \(m.ioFlags) \(m.isUsableForDesktopGUI())"
    }.sorted().joined(separator: "\n")
    let version = ProcessInfo.processInfo.operatingSystemVersionString
    return SHA256.hash(data: Data((version + "\n" + rows).utf8)).map { String(format: "%02x", $0) }
      .joined()
  }
  static func capture() throws -> Snapshot {
    var count: UInt32 = 0
    guard CGGetOnlineDisplayList(0, nil, &count) == .success, count == 2,
      NSScreen.screens.count == 2
    else {
      throw Problem("请接好小米与 CFORCE 两块屏幕，退出镜像后重新检测。")
    }
    let io = try signals()
    var main: Panel?
    var secondary: Panel?
    for s in NSScreen.screens {
      guard let id = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? UInt32,
        CGDisplayIsActive(id) != 0, CGDisplayIsAsleep(id) == 0, CGDisplayIsBuiltin(id) == 0,
        let mode = CGDisplayCopyDisplayMode(id)
      else { throw Problem("请唤醒两块外接屏幕后重新检测。") }
      let v = CGDisplayVendorNumber(id)
      let p = CGDisplayModelNumber(id)
      let frame = CGDisplayBounds(id)
      guard let signal = io["\(v).\(p)"] else { throw Problem("未能确认显示器的实际信号，未切换。") }
      let low = s.minimumRefreshInterval
      let high = s.maximumRefreshInterval
      let fixed =
        low > 0 && high > 0 && abs(1 / low - 1 / high) < 0.1
        && abs(1 / high - mode.refreshRate) < 0.1
      let panel = Panel(
        id: id, v: v, p: p, main: CGDisplayIsMain(id) != 0,
        mirrored: CGDisplayIsInMirrorSet(id) != 0, angle: Int(CGDisplayRotation(id)),
        x: Int(frame.minX), y: Int(frame.minY), mode: describe(mode), signal: signal, fixed: fixed)
      if v == 0x61a9 && p == 0x300c { main = panel }
      if v == 0x3092 && p == 0xd014 { secondary = panel }
    }
    guard let primary = main, let side = secondary else { throw Problem("找不到配对的小米和 CFORCE。") }
    return Snapshot(primary: primary, secondary: side, catalog: digest(try allModes(primary.id)))
  }
  static func selectedMode(_ s: Snapshot, ref: Reference) throws -> CGDisplayMode {
    let list = try allModes(s.primary.id)
    let matches = list.filter { describe($0) == ref.target }
    guard s.identitiesOK, ref.catalog == s.catalog, digest(list) == ref.catalog,
      ref.target.targetSize, matches.count == 1, let m = matches.first
    else {
      throw Problem("固定 120 Hz 的档位未能唯一匹配。")
    }
    return m
  }
  static func preflight(_ s: Snapshot, ref: Reference) throws {
    let mode = try selectedMode(s, ref: ref)
    var config: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&config) == .success, let config else {
      throw Problem("系统暂时不能预检。")
    }
    let result = CGConfigureDisplayWithDisplayMode(config, s.primary.id, mode, nil)
    let cancel = CGCancelDisplayConfiguration(config)
    guard result == .success, cancel == .success else { throw Problem("系统预检失败，没有提交切换。") }
  }
  static func apply(_ s: Snapshot, ref: Reference, confirmedFrom: Snapshot? = nil) throws {
    if let before = confirmedFrom {
      guard confirmed(before: before, now: s, ref: ref) else { throw Problem("试用状态发生变化，取消保留。") }
    } else {
      guard nextAction(decide(s, ref), approved: true) == .trial else {
        throw Problem("当前状态不需要或不允许切换。")
      }
      try preflight(s, ref: ref)
    }
    let mode = try selectedMode(s, ref: ref)
    guard try capture() == s else { throw Problem("屏幕连接或设置刚刚改变，请重新检测。") }
    var config: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&config) == .success, let config else {
      throw Problem("系统暂时不能切换。")
    }
    guard CGConfigureDisplayWithDisplayMode(config, s.primary.id, mode, nil) == .success else {
      CGCancelDisplayConfiguration(config)
      throw Problem("系统拒绝了所选档位。")
    }
    let option: CGConfigureOption = confirmedFrom == nil ? .forAppOnly : .forSession
    guard CGCompleteDisplayConfiguration(config, option) == .success else {
      throw Problem("系统未接受更改，请检查显示器设置。")
    }
  }
}
