#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="$PWD/Build/小米屏幕助手.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/Info.plist"
xcrun swiftc -parse-as-library Sources/{Screens,Policy}.swift Tests/Reference.swift -o Build/Calibrate
xcrun swiftc -parse-as-library Sources/{Screens,Policy}.swift Tests/Preview.swift -o Build/Preview
mkdir -p Build/Panel.iconset
xcrun swift Tests/Icon.swift
iconutil -c icns Build/Panel.iconset -o "$app/Contents/Resources/Panel.icns"
if [[ "${1:-}" == "--compile-only" ]]; then
  echo '仅编译验证，本次不采集显示器数据。'
else
  if [[ ! -f Build/Profile.json ]]; then (cd Build && ./Calibrate); fi
  cp Build/Profile.json "$app/Contents/Resources/Profile.json"
fi
xcrun swiftc -swift-version 5 -warnings-as-errors -parse-as-library -O Sources/*.swift -o "$app/Contents/MacOS/MiDisplay150"
codesign --force --sign - --identifier local.displayhelper.mi150 "$app"
codesign --verify --strict "$app"
