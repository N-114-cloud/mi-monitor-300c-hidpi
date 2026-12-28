import SwiftUI

private let ink = Color(red: 0.075, green: 0.124, blue: 0.20)
private let slate = Color(red: 0.307, green: 0.370, blue: 0.46)
private let accent = Color(red: 0.10, green: 0.31, blue: 0.82)
private let success = Color(red: 0.018, green: 0.41, blue: 0.30)
private func dims(_ w: Int, _ h: Int) -> String { "\(w) × \(h)" }
private func hz(_ rate: Double) -> String { "\(Int(rate.rounded())) Hz" }

struct Dashboard: View {
  @ObservedObject var c: Controller
  var s: Snapshot? { c.snapshot }
  var ok: Bool { c.state == .matched }
  var title: String {
    if c.inTrial { return "试用中 · \(c.remaining) 秒" }
    switch c.state {
    case .matched: return "已达标"
    case .canTry: return "可恢复"
    case .stop: return "暂停切换"
    }
  }
  var explanation: String {
    if c.inTrial { return "倒计时结束或关闭窗口后自动退出试用。保留仅对本次登录生效。" }
    if !c.note.isEmpty { return c.note }
    switch c.state {
    case .matched: return "已是目标模式，不需要切换。"
    case .canTry: return "试用只调整小米主屏，15 秒内未确认将自动退出。"
    case .stop(let reason): return reason
    }
  }
  func metric(_ label: String, _ value: String, _ unit: String) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(label).font(.system(size: 13, weight: .medium)).foregroundStyle(
        Color.white.opacity(0.80))
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(value).font(.system(size: 35, weight: .semibold, design: .rounded)).monospacedDigit()
        Text(unit).font(.system(size: 18, weight: .medium))
      }.foregroundStyle(.white)
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  func row(_ symbol: String, _ label: String, _ value: String) -> some View {
    HStack(spacing: 10) {
      Image(systemName: symbol).foregroundStyle(slate).frame(width: 19)
      Text(label).foregroundStyle(slate)
      Spacer()
      Text(value).monospacedDigit().fontWeight(.medium)
    }.font(.system(size: 14)).frame(height: 25)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 17) {
      HStack(spacing: 10) {
        Image(systemName: "display").font(.system(size: 22, weight: .medium)).foregroundStyle(
          accent)
        Text("小米主屏").font(.system(size: 22, weight: .semibold))
        Text("Mi Monitor").foregroundStyle(slate).font(.system(size: 14))
        Spacer()
        Label(title, systemImage: ok ? "checkmark.circle.fill" : "info.circle.fill")
          .font(.system(size: 13, weight: .semibold))
          .padding(.horizontal, 12).padding(.vertical, 6)
          .foregroundStyle(ok ? success : accent)
          .background((ok ? success : accent).opacity(0.10), in: Capsule())
      }
      VStack(spacing: 15) {
        HStack(spacing: 12) {
          metric(
            "实际输出",
            s.map {
              $0.primary.signal.w == 3840 && $0.primary.signal.h == 2160
                ? "4K" : "\($0.primary.signal.h)p"
            } ?? "—", "")
          metric(
            s?.primary.fixed == true ? "固定刷新率" : "刷新率",
            s.map { "\(Int($0.primary.signal.hz.rounded()))" } ?? "—", "Hz")
          metric("界面大小", s.map { "\($0.scale)" } ?? "—", "%")
        }
        Rectangle().fill(.white.opacity(0.20)).frame(height: 1)
        HStack {
          Text("目标   4K  ·  120 Hz  ·  150%")
          Spacer()
          Text(s.map { dims($0.primary.signal.w, $0.primary.signal.h) } ?? "未读取")
        }.font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.94))
      }.padding(.horizontal, 23).padding(.vertical, 18)
        .background(
          LinearGradient(
            colors: [
              Color(red: 0.08, green: 0.16, blue: 0.33), Color(red: 0.12, green: 0.29, blue: 0.60),
            ], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 16))
      VStack(spacing: 8) {
        row(
          "macwindow", "系统桌面",
          s.map {
            dims($0.primary.mode.w, $0.primary.mode.h)
              + ($0.primary.mode.pw == 2 * $0.primary.mode.w ? "  HiDPI" : "")
          } ?? "—")
        row(
          "square.on.square", "渲染尺寸", s.map { dims($0.primary.mode.pw, $0.primary.mode.ph) } ?? "—")
        Divider().padding(.vertical, 3)
        row(
          "display", "CFORCE 副屏",
          s.map {
            dims($0.secondary.mode.w, $0.secondary.mode.h) + "  ·  " + hz($0.secondary.mode.hz)
              + "  ·  \($0.secondary.angle)°"
          } ?? "—")
        HStack {
          Text("副屏只读").fontWeight(.medium)
          Spacer()
          Text(
            s.map { $0.rightPanel.x == 0 && $0.rightPanel.y == 0 ? "主屏右侧，顶部对齐" : "使用当前排列" } ?? "—")
        }.font(.system(size: 12)).foregroundStyle(slate).padding(.leading, 29)
      }.padding(.horizontal, 17).padding(.vertical, 14)
        .background(.white, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(ink.opacity(0.08)))
      Text(explanation).font(.system(size: 14, weight: .medium)).foregroundStyle(ink).frame(
        maxWidth: .infinity, minHeight: 34, alignment: .leading
      ).fixedSize(horizontal: false, vertical: true)
      HStack(spacing: 10) {
        if c.inTrial {
          Button("退出并还原") { c.cancel() }.keyboardShortcut(.cancelAction)
          Spacer()
          Button("本次登录保留") { c.keep() }.buttonStyle(.borderedProminent).disabled(!ok)
        } else {
          Text("检测于 " + c.timestamp).font(.system(size: 12)).foregroundStyle(slate)
          Spacer()
          if c.state == .canTry {
            Button("重新检测") { c.refresh() }
            Button("试用 150%") { c.start() }.buttonStyle(.borderedProminent)
          } else {
            Button {
              c.refresh()
            } label: {
              Label("重新检测", systemImage: "arrow.clockwise")
            }.buttonStyle(.borderedProminent)
          }
        }
      }.controlSize(.large).tint(accent)
    }.padding(24).frame(width: 546).foregroundStyle(ink)
      .background(Color(red: 0.953, green: 0.965, blue: 0.982)).environment(\.colorScheme, .light)
  }
}
