import AppKit

for dim in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = dim * scale
    let b = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b)
    let t = NSAffineTransform()
    t.scale(by: CGFloat(n) / 512)
    t.concat()
    func tile(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath
    {
      NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
    }
    NSGradient(
      starting: NSColor(srgbRed: 0.22, green: 0.50, blue: 1, alpha: 1),
      ending: NSColor(srgbRed: 0.06, green: 0.13, blue: 0.32, alpha: 1))!.draw(
        in: tile(30, 30, 452, 452, 103), angle: -65)
    NSColor.white.setFill()
    tile(85, 160, 342, 229, 33).fill()
    tile(230, 118, 52, 63, 8).fill()
    tile(163, 105, 186, 23, 11).fill()
    let deep = NSColor(srgbRed: 0.06, green: 0.16, blue: 0.36, alpha: 1)
    NSGradient(starting: deep, ending: NSColor(srgbRed: 0.1, green: 0.41, blue: 0.84, alpha: 1))!
      .draw(in: tile(104, 181, 304, 190, 18), angle: 38)
    let tick = NSBezierPath()
    tick.move(to: NSPoint(x: 184, y: 273))
    tick.line(to: NSPoint(x: 235, y: 225))
    tick.line(to: NSPoint(x: 331, y: 325))
    tick.lineWidth = 30
    tick.lineCapStyle = .round
    tick.lineJoinStyle = .round
    NSColor(srgbRed: 0.45, green: 1, blue: 0.83, alpha: 1).setStroke()
    tick.stroke()
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    let url = URL(fileURLWithPath: "Build/Panel.iconset/icon_\(dim)x\(dim)\(suffix).png")
    try b.representation(using: .png, properties: [:])!.write(to: url)
  }
}
