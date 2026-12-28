import Foundation

@main struct Check {
  static func main() {
    var count = 0
    func expect(_ value: Bool, _ test: String) {
      guard value else { fatalError("FAIL " + test) }
      print("PASS", test)
      count += 1
    }
    let target = Mode(id: 125, w: 2560, h: 1440, pw: 5120, ph: 2880, hz: 120, usable: true)
    let normal = Mode(id: 200, w: 3840, h: 2160, pw: 3840, ph: 2160, hz: 120, usable: true)
    let side = Mode(id: 85, w: 1080, h: 1920, pw: 2160, ph: 3840, hz: 60, usable: true)
    let base = Panel(
      id: 1, v: 0x61a9, p: 0x300c, main: true, mirrored: false, angle: 0, x: 0, y: 0, mode: target,
      signal: Signal(w: 3840, h: 2160, hz: 120), fixed: true)
    let aux = Panel(
      id: 3, v: 0x3092, p: 0xd014, main: false, mirrored: false, angle: 270, x: 2560, y: 0,
      mode: side, signal: Signal(w: 3840, h: 2160, hz: 60), fixed: true)
    var old = base
    var other = aux
    old.mode = normal
    other.x = 3840
    let goal = Snapshot(primary: base, secondary: aux, catalog: "validated")
    let from = Snapshot(primary: old, secondary: other, catalog: "validated")
    let ref = Reference(target: target, catalog: "validated")
    func check(_ s: Snapshot) -> Decision { decide(s, ref) }
    expect(check(goal) == .matched, "stable mode is a no-op")
    expect(check(from) == .canTry, "native 1x may trial the verified profile")
    expect(
      confirmed(before: from, now: goal, ref: ref),
      "preserve CFORCE placement relative to the shared edge")
    expect(goal.scale == 150 && from.scale == 100, "derives zoom from output and logical points")
    var s = goal
    s.primary.mode.pw = 2560
    s.primary.mode.ph = 1440
    expect(check(s) != .matched, "reject same-size non-HiDPI")
    s = goal
    s.primary.mode.id = 126
    s.primary.fixed = false
    expect(check(s) != .matched, "reject VRR twin")
    s = goal
    s.primary.fixed = false
    expect(check(s) != .matched, "verify actual fixed frequency")
    s = goal
    s.primary.signal.hz = 60
    expect(check(s) != .matched, "cannot accept 60 Hz wire")
    s = goal
    s.primary.signal.w = 2560
    s.primary.signal.h = 1440
    expect(check(s) != .matched, "cannot accept lower signal")
    s = goal
    s.primary.signal.hz = 119.9989
    expect(check(s) == .matched, "nominal 120 Hz rounding")
    s = from
    s.catalog = "changed"
    expect(check(s).blocked, "catalog changes cannot reuse mode numbers")
    s = from
    s.primary.mirrored = true
    expect(check(s).blocked, "mirror refused")
    s = from
    s.primary.main = false
    expect(check(s).blocked, "changed main refused")
    s = from
    s.primary.v = 12
    expect(check(s).blocked, "unrelated vendor refused")
    s = from
    s.secondary.p = 90
    expect(check(s).blocked, "wrong secondary refused")
    s = goal
    s.secondary.y = 48
    expect(!confirmed(before: from, now: s, ref: ref), "vertical offset change detected")
    s = goal
    s.secondary.mode.hz = 50
    expect(!confirmed(before: from, now: s, ref: ref), "secondary refresh drift detected")
    s = goal
    s.secondary.angle = 0
    expect(!confirmed(before: from, now: s, ref: ref), "secondary rotation change detected")
    s = goal
    s.secondary.id = 12
    expect(!confirmed(before: from, now: s, ref: ref), "reconnected secondary detected")
    s = goal
    s.secondary.signal.w = 1920
    expect(!confirmed(before: from, now: s, ref: ref), "secondary output change detected")
    s = goal
    s.primary.id = 18
    expect(!confirmed(before: from, now: s, ref: ref), "main reconnected mid-trial refused")
    expect(nextAction(.matched, approved: true) == .none, "no request for already correct mode")
    expect(nextAction(.canTry, approved: false) == .none, "opening the tool never applies")
    expect(nextAction(.canTry, approved: true) == .trial, "only deliberate trial can apply")
    expect(nextAction(.stop("x"), approved: true) == .none, "no bypass of failed checks")
    print(count, "tests passed")
  }
}
