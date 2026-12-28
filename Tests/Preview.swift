import AppKit
import Darwin

func say(_ s: String) {
  print(Date().formatted(date: .omitted, time: .standard), s)
  fflush(stdout)
}
func readout(_ s: Snapshot) -> String {
  let a = s.primary
  let b = s.secondary
  return
    "Mi #\(a.mode.id) \(a.mode.w)x\(a.mode.h) render \(a.mode.pw)x\(a.mode.ph) \(a.mode.hz)Hz fixed=\(a.fixed) out=\(a.signal.w)x\(a.signal.h)@\(a.signal.hz) CFORCE #\(b.mode.id) \(b.mode.w)x\(b.mode.h) \(b.mode.hz)Hz \(b.angle)° relative=\(s.rightPanel.x),\(s.rightPanel.y)"
}
func precheck(_ s: Snapshot, _ mode: CGDisplayMode) throws {
  var txn: CGDisplayConfigRef?
  guard CGBeginDisplayConfiguration(&txn) == .success, let txn else {
    throw Problem("Cannot prepare")
  }
  let set = CGConfigureDisplayWithDisplayMode(txn, s.primary.id, mode, nil)
  let cancel = CGCancelDisplayConfiguration(txn)
  guard set == .success, cancel == .success else { throw Problem("Cannot validate mode") }
}
@main struct Preview {
  static func run() throws {
    guard CommandLine.arguments.count == 2 else {
      throw Problem("read | preflight | preview | after")
    }
    let arg = CommandLine.arguments[1]
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.prohibited)
    let ref = try JSONDecoder().decode(
      Reference.self, from: Data(contentsOf: URL(fileURLWithPath: "Profile.json")))
    let original = URL(fileURLWithPath: "original.json")
    let first = try Screens.capture()
    say(readout(first))
    if arg == "read" { return }
    if arg == "after" {
      let saved = try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: original))
      guard saved == first else { throw Problem("Not an exact match to original.") }
      say("BOTH MATCH pre-preview state")
      return
    }
    guard first.identitiesOK, first.primary.mode == ref.target, first.primary.signal.target,
      first.primary.fixed, first.catalog == ref.catalog, first.rightPanel.x == 0,
      first.rightPanel.y == 0, first.secondary.angle == 270
    else { throw Problem("Baseline mismatch") }
    let base = try Screens.selectedMode(first, ref: ref)
    let native = try JSONDecoder().decode(
      Reference.self, from: Data(contentsOf: URL(fileURLWithPath: "Native.json")))
    let wanted = native.target
    guard native.catalog == first.catalog, wanted.usable, wanted.w == 3840, wanted.h == 2160,
      wanted.pw == 3840, wanted.ph == 2160, abs(wanted.hz - 120) < 0.1
    else { throw Problem("Recalibrate fixed 4K profile") }
    let matches = try Screens.allModes(first.primary.id).filter { describe($0) == wanted }
    guard matches.count == 1, let target = matches.first else {
      throw Problem("Ambiguous 4K fixed 120Hz mode")
    }
    try precheck(first, base)
    try precheck(first, target)
    guard try Screens.capture() == first else { throw Problem("State changed") }
    if arg == "preflight" {
      try JSONEncoder().encode(first).write(to: original, options: .withoutOverwriting)
      say("Baseline and 4K transactions prepared & cancelled, baseline saved")
      return
    }
    guard arg == "preview",
      try JSONDecoder().decode(Snapshot.self, from: Data(contentsOf: original)) == first
    else { throw Problem("Preflight missing or outdated") }
    var config: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&config) == .success, let config else {
      throw Problem("Cannot begin")
    }
    guard CGConfigureDisplayWithDisplayMode(config, first.primary.id, target, nil) == .success
    else {
      CGCancelDisplayConfiguration(config)
      throw Problem("Rejected")
    }
    signal(SIGALRM, SIG_DFL)
    alarm(64)
    guard CGCompleteDisplayConfiguration(config, .forAppOnly) == .success else {
      throw Problem("Temporary preview refused")
    }
    let start = ProcessInfo.processInfo.systemUptime
    var samples = 0
    var last = -10.0
    repeat {
      let elapsed = ProcessInfo.processInfo.systemUptime - start
      if elapsed >= 60 { break }
      RunLoop.current.run(until: Date(timeIntervalSinceNow: min(0.5, 60 - elapsed)))
      if ProcessInfo.processInfo.systemUptime - start >= 60 { break }
      let s = try Screens.capture()
      if elapsed - last >= 9.5 {
        say(readout(s))
        last = elapsed
      }
      guard s.identitiesOK, s.primary.id == first.primary.id, s.primary.mode == wanted,
        s.primary.signal.target, s.primary.fixed, first.rightPanel == s.rightPanel
      else { throw Problem("Changed output or secondary. Exiting trial. " + readout(s)) }
      samples += 1
    } while true
    say("Timed release after \(ProcessInfo.processInfo.systemUptime-start)s, \(samples) checks")
  }
  static func main() {
    do {
      try run()
      exit(0)
    } catch {
      say(error.localizedDescription)
      exit(2)
    }
  }
}
