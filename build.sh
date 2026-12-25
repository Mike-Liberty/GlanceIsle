#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=13.0
mkdir -p build
tmp=$(mktemp -d build/compile.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
app="$tmp/GlanceIsle.app"
bin="$app/Contents/MacOS"
res="$app/Contents/Resources"
mkdir -p "$bin" "$res"
cp Assets/Info.plist "$app/Contents/"
cp LICENSE "$res/LICENSE.txt"
iconutil -c icns Assets/Desk.iconset -o "$res/Desk.icns"
cp Web/{index.html,desk.js,style.css} "$res/"
swiftc -O Sources/*.swift -o "$bin/GlanceIsle"
if [[ $(uname -m) == arm64 && ${DDC:-0} == 1 ]]; then
    clang -O2 -fmodules -I Vendor/m1ddc/headers Vendor/m1ddc/sources/*.m -framework CoreDisplay -o "$bin/m1ddc"
    cp Vendor/m1ddc/LICENSE "$res/m1ddc-LICENSE.txt"
    codesign --force --sign - "$bin/m1ddc"
fi
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
rm -rf build/GlanceIsle.app
mv "$app" build/
echo "Built build/GlanceIsle.app"
