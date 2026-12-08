#!/bin/zsh
# Builds Twofold.app into build/.
#   --install    copy it to ~/Applications and launch it
#   --universal  one binary for Apple silicon and Intel (for releases)
set -euo pipefail
cd "${0:A:h}/.."

if [[ " $* " == *" --universal "* ]]; then
    mkdir -p build/slices
    for arch in arm64 x86_64; do
        swift build -c release --product Twofold --triple $arch-apple-macosx26.0
        cp "$(swift build -c release --triple $arch-apple-macosx26.0 --show-bin-path)/Twofold" build/slices/Twofold-$arch
    done
    lipo -create build/slices/Twofold-arm64 build/slices/Twofold-x86_64 -output build/slices/Twofold
    bin=build/slices
else
    swift build -c release --product Twofold
    bin="$(swift build -c release --show-bin-path)"
fi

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
# The version comes from Sources/Twofold/Version.swift.
version=$(sed -n 's/.*marketing = "\(.*\)".*/\1/p' Sources/Twofold/Version.swift)
build=$(sed -n 's/.*build = "\(.*\)".*/\1/p' Sources/Twofold/Version.swift)
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" -c "Set :CFBundleVersion $build" "$app/Contents/Info.plist"
cp build/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$app"
echo "Built $app"

if [[ " $* " == *" --install "* ]]; then
    pkill -x Twofold 2>/dev/null || true
    mkdir -p ~/Applications
    rm -rf ~/Applications/Twofold.app
    cp -R "$app" ~/Applications/
    open ~/Applications/Twofold.app
    echo "Installed ~/Applications/Twofold.app"
fi
