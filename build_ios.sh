#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
mkdir -p build/Payload/DefactoTown.app
APP="$PWD/build/Payload/DefactoTown.app"
xcrun --sdk iphoneos clang++ -std=c++20 -O2 -arch arm64 -isysroot "$SDK" -miphoneos-version-min=16.0 -c Sources/TownCore.cpp -o build/TownCore.o
xcrun --sdk iphoneos swiftc -parse-as-library -O -sdk "$SDK" -target arm64-apple-ios16.0 -import-objc-header Sources/TownCore.h Sources/MemoryStore.swift Sources/GuffChat.swift Sources/GuffMind.swift Sources/GuffBanter.swift Sources/GuffSocial.swift Sources/GuffLexicon.swift Sources/GuffSynapse.swift Sources/GuffXeno.swift Sources/GuffResonance.swift Sources/GuffGrounding.swift Sources/GuffCortex.swift Sources/SpeechPages.swift Sources/GuffResearch.swift Sources/GuffOnDevice.swift Sources/GuffLink.swift Sources/Town.swift build/TownCore.o -Xlinker -lc++ -framework UIKit -framework SpriteKit -framework Security -Xlinker -weak_framework -Xlinker FoundationModels -o "$APP/DefactoTown"
cp Info.plist "$APP/Info.plist"
cp Assets/*.png Assets/scenery.json Assets/preview.jpg "$APP/"
sips -z 120 120 Assets/AppIcon.png --out "$APP/Icon60@2x.png" >/dev/null
sips -z 180 180 Assets/AppIcon.png --out "$APP/Icon60@3x.png" >/dev/null
file "$APP/DefactoTown"
xcrun lipo "$APP/DefactoTown" -verify_arch arm64
plutil -lint "$APP/Info.plist"
xcrun vtool -show-build "$APP/DefactoTown"
(cd build && rm -f DeFacto32_1.0.1_unsigned.ipa && zip -qr DeFacto32_1.0.1_unsigned.ipa Payload)
unzip -t build/DeFacto32_1.0.1_unsigned.ipa
