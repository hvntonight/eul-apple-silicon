#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
D="${EUL_BUILD_DIR:-$PWD/.build}"
mkdir -p "$D"
D="$(cd "$D" && pwd -P)"
python3 Local/check.py
xcrun swiftc -module-cache-path "$D/swiftmodulecache" eul/Utilities/NativeNetwork.swift Local/NetworkTests.swift -o "$D/network-tests"
"$D/network-tests"
xcodebuild -project eul.xcodeproj -scheme eul -configuration Release -destination 'platform=macOS,arch=arm64' \
    -derivedDataPath "$D/DerivedData" -clonedSourcePackagesDirPath "$D/SourcePackages" -packageCachePath "$D/pkgcache" \
    -onlyUsePackageVersionsFromResolvedFile -scmProvider system -jobs 4 ARCHS=arm64 ONLY_ACTIVE_ARCH=YES \
    MACOSX_DEPLOYMENT_TARGET=13.0 CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
    SWIFT_OPTIMIZATION_LEVEL=-O STRIP_INSTALLED_PRODUCT=YES COMPILER_INDEX_STORE_ENABLE=NO "$@" build 2>&1 | tee "$D/build.log" | \
    awk '/error:|BUILD (SUCCEEDED|FAILED)|warning:|^The following build commands failed/{if (++n<30) print substr($0,1,410)}'
python3 Local/verify.py "$D/DerivedData/Build/Products/Release/eul.app" --bundle-only