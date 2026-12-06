#!/bin/zsh
# Regenerates AppIcon.icns from docs/images/icon.svg. Run it after changing the logo; the result is committed.
# The logo is drawn at 80% of the canvas, the margin macOS app icons leave around their shape.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

python3 - "$tmp/icon.svg" <<'PY'
import re, sys
body = re.sub(r"^<svg[^>]*>|</svg>\s*$", "", open("docs/images/icon.svg").read().strip())
open(sys.argv[1], "w").write(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">'
    f'<g transform="translate(12.8 12.8) scale(0.8)">{body}</g></svg>')
PY

# Renders the SVG at a given pixel size onto a transparent canvas.
cat > "$tmp/render.swift" <<'SWIFT'
import AppKit
let arguments = CommandLine.arguments
let image = NSImage(contentsOf: URL(fileURLWithPath: arguments[1]))!
let size = Int(arguments[3])!
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                              hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
NSGraphicsContext.current = nil
try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: arguments[2]))
SWIFT
swiftc -O "$tmp/render.swift" -o "$tmp/render"

mkdir "$tmp/AppIcon.iconset"
for size in 16 32 128 256 512; do
    "$tmp/render" "$tmp/icon.svg" "$tmp/AppIcon.iconset/icon_${size}x${size}.png" $size
    "$tmp/render" "$tmp/icon.svg" "$tmp/AppIcon.iconset/icon_${size}x${size}@2x.png" $((size * 2))
done
iconutil -c icns "$tmp/AppIcon.iconset" -o AppIcon.icns
echo "Wrote AppIcon.icns"
