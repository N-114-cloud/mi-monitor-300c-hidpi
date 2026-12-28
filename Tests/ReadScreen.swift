import AppKit

let screens = NSScreen.screens
for s in screens {
  let d = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! UInt32
  print(
    s.localizedName, d, CGDisplayBounds(d), s.frame, s.backingScaleFactor, CGDisplayRotation(d),
    s.maximumFramesPerSecond, s.minimumRefreshInterval, s.maximumRefreshInterval)
  for opts in [nil, [kCGDisplayShowDuplicateLowResolutionModes as String: true] as CFDictionary] {
    let list = CGDisplayCopyAllDisplayModes(d, opts) as! [CGDisplayMode]
    print("mode list", list.count)
    for m in list
    where m.width == 2560 && m.height == 1440 && m.pixelWidth == 5120 && m.refreshRate > 119 {
      print(m.ioDisplayModeID, m.ioFlags, m.isUsableForDesktopGUI())
    }
  }
}
