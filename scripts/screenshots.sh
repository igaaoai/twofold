#!/bin/zsh
# Regenerates docs/screenshots/*.png and docs/social-preview.png from the demo (fake accounts).
# Captures the real window, so it needs Screen Recording permission for your terminal,
# and it briefly covers the screen with the demo wallpaper. Don't touch the Mac while it runs.
set -euo pipefail
cd "${0:A:h}/.."

swift build -c release --product Twofold
app=.build/release/Twofold   # the bare binary: the .app would read your real settings
tmp=$(mktemp -d)
trap 'pkill -f "Twofold --demo" 2>/dev/null || true; rm -rf "$tmp"' EXIT

# Prints "x,y,width,height" of the centered demo panel window, or nothing.
cat > "$tmp/winid.swift" <<'EOF'
import CoreGraphics
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list where (w[kCGWindowOwnerName as String] as? String) == "Twofold" && (w[kCGWindowLayer as String] as? Int ?? 0) > 20 {
    let b = w[kCGWindowBounds as String] as! [String: Any]
    if (b["Width"] as! Double) > 600 { print("\(Int(b["X"] as! Double)),\(Int(b["Y"] as! Double)),\(Int(b["Width"] as! Double)),\(Int(b["Height"] as! Double))") }
}
EOF
swiftc -O "$tmp/winid.swift" -o "$tmp/winid"

# shoot <output> <x offset> <y offset> <width> <height> <demo args...>
# Offsets are from the panel's top-left corner (the window has 16pt side and 8pt top insets).
shoot() {
    local out=$1 dx=$2 dy=$3 w=$4 h=$5; shift 5
    pkill -f "Twofold --demo" 2>/dev/null || true; sleep 0.5
    ($app --demo --backdrop --spotlight "$@" >/dev/null 2>&1 &)
    local bounds=""
    for _ in {1..20}; do sleep 0.5; bounds=$("$tmp/winid" | head -1); [[ -n $bounds ]] && break; done
    if [[ -z $bounds ]]; then echo "Twofold window not found; skipping $out" >&2; return 1; fi
    sleep 3.5   # let the open and screen-change animations finish
    local x y rest
    IFS=, read x y rest <<< "$bounds"
    screencapture -x -R "$((x + 16 + dx)),$((y + 8 + dy)),$w,$h" "$out"
    pkill -f "Twofold --demo" 2>/dev/null || true
    echo "$out"
}

m=44  # margin of wallpaper around the panel
for scheme in dark light; do
    shoot docs/screenshots/list-$scheme.png     -$m -$m $((600 + 2 * m)) $((560 + 2 * m)) --show list --$scheme
    shoot docs/screenshots/add-$scheme.png      -$m -$m $((600 + 2 * m)) $((345 + 2 * m)) --show add --$scheme
    shoot docs/screenshots/settings-$scheme.png -$m -$m $((600 + 2 * m)) $((392 + 2 * m)) --show settings --$scheme
done

# 1280×640 link preview: the panel searching "g", centered.
shoot "$tmp/social.png" -20 -70 640 320 --show search --dark
sips -z 640 1280 "$tmp/social.png" --out docs/social-preview.png >/dev/null
echo docs/social-preview.png
