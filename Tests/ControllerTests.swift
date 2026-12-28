import SwiftUI

struct Failure: Error {}
// Link the actual view model with a private in-memory backend. No CoreGraphics calls.
@MainActor enum Screens {
  static var live: Snapshot!
  static var requests = [String]()
  static var reject = false
  static func capture() throws -> Snapshot {
    if reject { throw Failure() }
    return live
  }
  static func preflight(_ s: Snapshot, ref: Reference) throws { requests.append("preflight") }
  static func apply(_ s: Snapshot, ref: Reference, confirmedFrom: Snapshot? = nil) throws {
    if let initial = confirmedFrom {
      if !confirmed(before: initial, now: s, ref: ref) { throw Failure() }
      requests.append("session")
    } else {
      requests.append("trial")
    }
  }
}
@main @MainActor struct Session {
  static func main() throws {
    let target = Mode(id: 81, w: 2560, h: 1440, pw: 5120, ph: 2880, hz: 120, usable: true)
    let ref = Reference(target: target, catalog: "synthetic")
    let main = Panel(
      id: 41, v: 0x61a9, p: 0x300c, main: true, mirrored: false, angle: 0, x: 0, y: 0, mode: target,
      signal: Signal(w: 3840, h: 2160, hz: 120), fixed: true)
    let right = Panel(
      id: 42, v: 0x3092, p: 0xd014, main: false, mirrored: false, angle: 270, x: 2560, y: 0,
      mode: Mode(id: 82, w: 1080, h: 1920, pw: 2160, ph: 3840, hz: 60, usable: true),
      signal: Signal(w: 3840, h: 2160, hz: 60), fixed: true)
    let ready = Snapshot(primary: main, secondary: right, catalog: ref.catalog)
    var away = ready
    away.primary.mode = Mode(id: 210, w: 3840, h: 2160, pw: 3840, ph: 2160, hz: 120, usable: true)
    away.secondary.x = 3840
    var seconds = 0.0
    func new(_ s: Snapshot) -> Controller {
      Screens.live = s
      Screens.requests = []
      Screens.reject = false
      seconds = 0
      let c = Controller(ref, clock: { seconds }, exitTrial: { Screens.requests.append("exit") })
      c.refresh()
      return c
    }
    func expect(_ r: [String], _ name: String) {
      precondition(Screens.requests == r, name + " got " + Screens.requests.description)
      print("PASS", name)
    }
    var c = new(ready)
    c.start()
    c.keep()
    expect([], "matched display never touched")
    Screens.reject = true
    c.refresh()
    precondition(c.snapshot == nil && c.state.blocked)
    print("PASS unreadable data clears stale state")
    c = new(away)
    expect(["preflight"], "open only verifies")
    Screens.live = ready
    c.start()
    expect(["preflight"], "menu change between launch and click aborts trial")
    c = new(away)
    c.start()
    c.keep()
    expect(["preflight", "trial"], "no keep before verified")
    seconds = 16
    c.tick()
    expect(["preflight", "trial", "exit"], "trial expires")
    c = new(away)
    c.start()
    Screens.live = ready
    seconds = 3
    c.tick()
    precondition(c.state == .matched)
    Screens.live.secondary.y = 1
    c.tick()
    expect(["preflight", "trial", "exit"], "offset drift exits trial")
    c = new(away)
    c.start()
    Screens.live = ready
    seconds = 3
    c.tick()
    Screens.live.secondary.angle = 0
    c.keep()
    expect(["preflight", "trial", "exit"], "drift before confirmation refused")
    c = new(away)
    c.start()
    Screens.live = ready
    seconds = 3
    c.tick()
    c.keep()
    expect(["preflight", "trial", "session"], "verified confirmation allowed")
    precondition(!c.inTrial && c.state == .matched)
    c = new(away)
    c.start()
    seconds = 5
    c.tick()
    expect(["preflight", "trial", "exit"], "failure to switch exits")
    c = new(away)
    c.start()
    c.cancel()
    expect(["preflight", "trial", "exit"], "manual rollback exits")
  }
}
