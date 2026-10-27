#!/bin/zsh
# Builds Twofold.app into build/. Pass --install to copy it to ~/Applications and launch it.
set -euo pipefail
cd "${0:A:h}/.."

swift build -c release --product Twofold
bin="$(swift build -c release --show-bin-path)"

if [[ ! -f build/AppIcon.icns ]]; then
    mkdir -p build/AppIcon.iconset
    swift scripts/make-icon.swift build/icon-1024.png
    for size in 16 32 128 256 512; do
        sips -z $size $size build/icon-1024.png --out build/AppIcon.iconset/icon_${size}x${size}.png >/dev/null
        sips -z $((size * 2)) $((size * 2)) build/icon-1024.png --out build/AppIcon.iconset/icon_${size}x${size}@2x.png >/dev/null
    done
    iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi

app=build/Twofold.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/Twofold" "$app/Contents/MacOS/Twofold"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp build/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
echo "Built $app"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x Twofold 2>/dev/null || true
    mkdir -p ~/Applications
    rm -rf ~/Applications/Twofold.app
    cp -R "$app" ~/Applications/
    open ~/Applications/Twofold.app
    echo "Installed ~/Applications/Twofold.app"
fi
