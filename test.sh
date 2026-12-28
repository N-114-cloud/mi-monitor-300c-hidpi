#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p Build Evidence
xcrun swiftc -parse-as-library Sources/Policy.swift Tests/PolicyTests.swift -o Build/PolicyCheck
Build/PolicyCheck | tee Evidence/Policy.txt
xcrun swiftc -parse-as-library Sources/Policy.swift Sources/Controller.swift Tests/ControllerTests.swift -o Build/TrialCheck
Build/TrialCheck | tee Evidence/Controller.txt
