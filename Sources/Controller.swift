import AppKit
import SwiftUI

@MainActor
final class Controller: ObservableObject {
  @Published var snapshot: Snapshot?
  @Published var state: Decision = .stop("正在读取显示器…")
  @Published var remaining = 0
  @Published var timestamp = "—"
  @Published var note = ""
  private var before: Snapshot?
  private var timer: Timer?
  private var expiry: TimeInterval = 0
  private var lastChange: DispatchWorkItem?
  private var provisional = false
  let ref: Reference
  private let clock: () -> TimeInterval
  private let exitTrial: @MainActor () -> Void
  init(
    _ profile: Reference,
    clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    exitTrial: @escaping @MainActor () -> Void = { NSApp.terminate(nil) }
  ) {
    ref = profile
    self.clock = clock
    self.exitTrial = exitTrial
  }
  var inTrial: Bool { before != nil }
  func refresh() {
    guard !inTrial else { return }
    note = ""
    timestamp = Date().formatted(date: .omitted, time: .standard)
    do {
      let s = try Screens.capture()
      snapshot = s
      state = decide(s, ref)
      if state == .canTry { try Screens.preflight(s, ref: ref) }
    } catch {
      snapshot = nil
      state = .stop(error.localizedDescription)
    }
  }
  func changed() {
    lastChange?.cancel()
    let job = DispatchWorkItem { [weak self] in self?.refresh() }
    lastChange = job
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: job)
  }
  func start() {
    guard !inTrial, let old = snapshot, nextAction(state, approved: true) == .trial else { return }
    do {
      let live = try Screens.capture()
      guard live == old else {
        refresh()
        note = "显示设置有变化，已重新检测。"
        return
      }
      try Screens.apply(live, ref: ref)
      before = live
      provisional = true
      remaining = 15
      expiry = clock() + 15
      timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
        MainActor.assumeIsolated { self?.tick() }
      }
      RunLoop.main.add(timer!, forMode: .common)
      state = .stop("正在核对试用模式…")
    } catch {
      refresh()
      note = error.localizedDescription
    }
  }
  func tick() {
    guard let old = before else { return }
    let now = clock()
    if now >= expiry {
      cancel()
      return
    }
    remaining = Int(ceil(expiry - now))
    guard remaining <= 13 else { return }
    guard let s = try? Screens.capture(), confirmed(before: old, now: s, ref: ref) else {
      if !provisional || remaining <= 11 { cancel() }
      return
    }
    provisional = false
    snapshot = s
    state = .matched
  }
  func cancel() {
    // The only unconfirmed configuration is .forAppOnly. Exiting releases
    // it without writing to the other screen or resetting session defaults.
    if inTrial {
      timer?.invalidate()
      exitTrial()
    }
  }
  func keep() {
    guard let old = before, !provisional, clock() < expiry else { return }
    do {
      let s = try Screens.capture()
      try Screens.apply(s, ref: ref, confirmedFrom: old)
      timer?.invalidate()
      before = nil
      remaining = 0
      refresh()
      if let s = snapshot, state == .matched, confirmed(before: old, now: s, ref: ref) {
        note = "已为本次登录保留主屏设置。"
      } else {
        state = .stop("保留后未通过复核，请检查系统显示器设置。")
      }
    } catch { cancel() }
  }
}
