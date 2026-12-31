#!/bin/bash
# Build UnbrokenFPS tweak: fat arm64+arm64e dylib + rootless & rootful .deb
set -euo pipefail
cd "$(dirname "$0")"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
xcrun clang -arch arm64 -arch arm64e -isysroot "$SDK" \
  -miphoneos-version-min=12.0 -fobjc-arc -O2 -dynamiclib \
  -framework UIKit -framework QuartzCore -framework Foundation \
  -install_name /Library/MobileSubstrate/DynamicLibraries/UnbrokenFPS.dylib \
  UnbrokenFPS.m -o UnbrokenFPS.dylib
command -v ldid >/dev/null && ldid -S UnbrokenFPS.dylib || echo "ldid not found, skipping pseudo-sign"
lipo -info UnbrokenFPS.dylib

make_deb() { # $1 = prefix (/var/jb or empty) $2 = suffix
  rm -rf pkg && mkdir -p "pkg$1/Library/MobileSubstrate/DynamicLibraries" \
    "pkg$1/Library/Application Support/UnbrokenFPS" pkg/DEBIAN
  cp UnbrokenFPS.dylib UnbrokenFPS.plist "pkg$1/Library/MobileSubstrate/DynamicLibraries/"
  cp yuta.png "pkg$1/Library/Application Support/UnbrokenFPS/"
  cat > pkg/DEBIAN/control <<EOF
Package: com.unbroken.sensi.fps
Name: Unbroken FPS
Version: 1.0.0
Architecture: iphoneos-arm64
Description: Small draggable live FPS square over games, Yuta background, no PiP controls
Maintainer: unbroken sensi
Section: Tweaks
Depends: mobilesubstrate
EOF
  dpkg-deb -b pkg "com.unbroken.sensi.fps_1.0.0_$2.deb" 2>/dev/null || \
    tar -czf "com.unbroken.sensi.fps_1.0.0_$2.tar.gz" -C pkg .
}
make_deb "/var/jb" rootless
make_deb "" rootful
ls -lh UnbrokenFPS.dylib *.deb *.tar.gz 2>/dev/null || true
