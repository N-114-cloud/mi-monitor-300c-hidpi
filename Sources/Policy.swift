import Foundation

struct Mode: Equatable, Codable {
  var id: Int32, w: Int, h: Int, pw: Int, ph: Int, hz: Double, usable: Bool
  var targetSize: Bool {
    usable && w == 2560 && h == 1440 && pw == 5120 && ph == 2880 && abs(hz - 120) < 0.1
  }
}
struct Signal: Equatable, Codable {
  var w: Int, h: Int, hz: Double
  var target: Bool { w == 3840 && h == 2160 && abs(hz - 120) < 0.1 }
}
struct Panel: Equatable, Codable {
  var id: UInt32, v: UInt32, p: UInt32, main: Bool, mirrored: Bool, angle: Int, x: Int, y: Int
  var mode: Mode, signal: Signal, fixed: Bool
}
struct Reference: Codable {
  var target: Mode, catalog: String
}
struct Snapshot: Equatable, Codable {
  var primary: Panel, secondary: Panel, catalog: String
  var scale: Int {
    Int((Double(primary.signal.w) * 100 / Double(max(primary.mode.w, 1))).rounded())
  }
  var identitiesOK: Bool {
    primary.v == 0x61a9 && primary.p == 0x300c && secondary.v == 0x3092 && secondary.p == 0xd014
      && primary.main && !secondary.main && primary.id != secondary.id
      && !primary.mirrored && !secondary.mirrored && primary.angle == 0
  }
  // Coordinates are in points. The right edge moves if the main desktop width changes.
  var rightPanel: Panel {
    var result = secondary
    result.x -= primary.x + primary.mode.w
    result.y -= primary.y
    return result
  }
}
enum Decision: Equatable {
  case matched, canTry
  case stop(String)
  var blocked: Bool {
    if case .stop = self { return true }
    return false
  }
}
enum Action { case none, trial }
func nextAction(_ state: Decision, approved: Bool) -> Action {
  state == .canTry && approved ? .trial : .none
}
func decide(_ s: Snapshot, _ ref: Reference) -> Decision {
  guard s.identitiesOK else { return .stop("请确认小米是主屏，两屏使用扩展模式。") }
  let m = s.primary
  if m.mode.targetSize && m.fixed && m.signal.target && s.scale == 150 { return .matched }
  guard s.catalog == ref.catalog, ref.target.targetSize else {
    return .stop("可用档位有变化，需要重新核对固定刷新率。")
  }
  guard s.secondary.angle == 270, s.rightPanel.x == 0, s.rightPanel.y == 0 else {
    return .stop("副屏排列和校准时不同，已暂停切换。")
  }
  guard m.mode != ref.target else { return .stop("当前信号与桌面档位不一致，请稍后复查。") }
  return .canTry
}
func confirmed(before: Snapshot, now: Snapshot, ref: Reference) -> Bool {
  before.primary.id == now.primary.id && before.rightPanel == now.rightPanel
    && now.catalog == before.catalog && now.primary.mode == ref.target
    && decide(now, ref) == .matched
}
