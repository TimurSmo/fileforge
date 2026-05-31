#!/usr/bin/env python3
"""
generate_icon.py
Generates FileForge app icon at all required macOS sizes using only stdlib.
Run this once before building the Xcode project.
"""

import struct, zlib, os, math

def make_png(width, height, pixels):
    """pixels: list of (r,g,b,a) tuples, row-major"""
    def chunk(tag, data):
        c = zlib.crc32(tag + data) & 0xffffffff
        return struct.pack('>I', len(data)) + tag + data + struct.pack('>I', c)

    raw = b''
    for y in range(height):
        raw += b'\x00'
        for x in range(width):
            r, g, b, a = pixels[y * width + x]
            raw += bytes([r, g, b, a])

    compressed = zlib.compress(raw, 9)

    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
    png += chunk(b'IDAT', compressed)
    png += chunk(b'IEND', b'')
    return png


def lerp(a, b, t):
    return a + (b - a) * t


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(v)))


def render_icon(size):
    pixels = []
    cx, cy = size / 2, size / 2
    r = size / 2

    # Colors
    bg1 = (30, 80, 200)    # deep blue
    bg2 = (110, 40, 200)   # purple
    doc_color = (255, 255, 255)
    accent = (80, 210, 255)  # cyan

    for py in range(size):
        for px in range(size):
            # Rounded rect mask (macOS icon shape: ~87.5% radius / size * corner)
            corner = size * 0.2232
            dx = abs(px - cx)
            dy = abs(py - cy)

            # Inside rounded rectangle?
            in_rect = False
            if dx <= r and dy <= r:
                if dx <= r - corner or dy <= r - corner:
                    in_rect = True
                else:
                    cdx = dx - (r - corner)
                    cdy = dy - (r - corner)
                    if math.sqrt(cdx*cdx + cdy*cdy) <= corner:
                        in_rect = True

            if not in_rect:
                pixels.append((0, 0, 0, 0))
                continue

            # Background gradient
            t = (px + py) / (size * 2)
            bgr = clamp(lerp(bg1[0], bg2[0], t))
            bgg = clamp(lerp(bg1[1], bg2[1], t))
            bgb = clamp(lerp(bg1[2], bg2[2], t))

            # Draw a document shape
            margin = size * 0.2
            doc_w = size * 0.45
            doc_h = size * 0.55
            doc_x = cx - doc_w / 2 - size * 0.05
            doc_y = cy - doc_h / 2

            fold = doc_w * 0.28
            fold_x = doc_x + doc_w - fold
            fold_y = doc_y + fold

            in_doc = False
            is_fold = False
            is_fold_triangle = False

            if doc_x <= px <= doc_x + doc_w and doc_y <= py <= doc_y + doc_h:
                # Cut corner
                if px >= fold_x and py <= fold_y:
                    in_fold_zone = True
                    # Triangle cut
                    tx = px - fold_x
                    ty = py - doc_y
                    if tx + (fold - ty) < fold:
                        in_doc = True
                    else:
                        is_fold_triangle = True
                else:
                    in_doc = True

            # Second doc (shifted)
            doc2_x = doc_x + size * 0.12
            doc2_y = doc_y - size * 0.05
            doc2_w = doc_w
            doc2_h = doc_h
            fold2 = doc2_w * 0.28
            fold2_x = doc2_x + doc2_w - fold2
            fold2_y = doc2_y + fold2

            in_doc2 = False
            if doc2_x <= px <= doc2_x + doc2_w and doc2_y <= py <= doc2_y + doc2_h:
                if px >= fold2_x and py <= fold2_y:
                    tx = px - fold2_x
                    ty = py - doc2_y
                    if tx + (fold2 - ty) < fold2:
                        in_doc2 = True
                else:
                    in_doc2 = True

            # Draw lines on the doc
            in_line = False
            if in_doc:
                line_margin_x = doc_w * 0.15
                line_x1 = doc_x + line_margin_x
                line_x2 = doc_x + doc_w - line_margin_x * 1.5
                line_h_frac = doc_h * 0.07
                for i, frac in enumerate([0.35, 0.48, 0.61, 0.74]):
                    ly = doc_y + doc_h * frac
                    xend = line_x2 if i < 3 else line_x1 + (line_x2 - line_x1) * 0.6
                    if line_x1 <= px <= xend and ly <= py <= ly + size * 0.025:
                        in_line = True

            if in_doc2 and not in_doc:
                dr, dg, db = 200, 220, 255
                alpha = 220
            elif in_doc:
                if is_fold_triangle:
                    dr, dg, db = 180, 200, 255
                    alpha = 230
                elif in_line:
                    dr = clamp(lerp(accent[0], 100, 0.3))
                    dg = clamp(lerp(accent[1], 150, 0.3))
                    db = clamp(lerp(accent[2], 220, 0.3))
                    alpha = 255
                else:
                    dr, dg, db = 245, 248, 255
                    alpha = 255
            else:
                dr, dg, db = bgr, bgg, bgb
                alpha = 255

            # Arrow symbol in bottom-right
            arrow_cx = cx + size * 0.18
            arrow_cy = cy + size * 0.22
            arrow_r = size * 0.14
            adx = px - arrow_cx
            ady = py - arrow_cy
            dist = math.sqrt(adx*adx + ady*ady)

            if dist <= arrow_r:
                # Circle bg
                t2 = (px + py) / (size * 2)
                dr = clamp(lerp(accent[0], 60, t2))
                dg = clamp(lerp(accent[1], 160, t2))
                db = clamp(lerp(accent[2], 255, t2))
                alpha = 255

                # Arrow shape inside circle
                inner = arrow_r * 0.55
                stem_w = arrow_r * 0.22
                head_h = arrow_r * 0.4
                head_w = arrow_r * 0.5

                # Upward arrow
                rel_x = px - arrow_cx
                rel_y = py - arrow_cy

                in_stem = abs(rel_x) <= stem_w and rel_y >= -inner * 0.3 and rel_y <= inner
                in_head = rel_y <= -inner * 0.3 + head_h and abs(rel_x) <= head_w and rel_y >= -inner

                if in_stem or in_head:
                    dr, dg, db = 255, 255, 255
                    alpha = 255

            pixels.append((clamp(dr), clamp(dg), clamp(db), clamp(alpha)))

    return pixels


SIZES = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    icon_dir = os.path.join(
        script_dir,
        "FileForge",
        "Resources",
        "Assets.xcassets",
        "AppIcon.appiconset"
    )
    os.makedirs(icon_dir, exist_ok=True)

    print("Generating app icons...")
    cache = {}
    for size, filename in SIZES:
        if size not in cache:
            print(f"  Rendering {size}x{size}...")
            cache[size] = render_icon(size)
        pixels = cache[size]
        png_data = make_png(size, size, pixels)
        out_path = os.path.join(icon_dir, filename)
        with open(out_path, 'wb') as f:
            f.write(png_data)
        print(f"  ✓ {filename} ({len(png_data):,} bytes)")

    # Update Contents.json with actual filenames
    images_json = []
    mappings = [
        ("16x16", "1x", "icon_16x16.png"),
        ("16x16", "2x", "icon_16x16@2x.png"),
        ("32x32", "1x", "icon_32x32.png"),
        ("32x32", "2x", "icon_32x32@2x.png"),
        ("128x128", "1x", "icon_128x128.png"),
        ("128x128", "2x", "icon_128x128@2x.png"),
        ("256x256", "1x", "icon_256x256.png"),
        ("256x256", "2x", "icon_256x256@2x.png"),
        ("512x512", "1x", "icon_512x512.png"),
        ("512x512", "2x", "icon_512x512@2x.png"),
    ]
    for size, scale, fname in mappings:
        images_json.append(f'    {{\n      "filename" : "{fname}",\n      "idiom" : "mac",\n      "scale" : "{scale}",\n      "size" : "{size}"\n    }}')

    contents = '{\n  "images" : [\n' + ',\n'.join(images_json) + '\n  ],\n  "info" : {\n    "author" : "xcode",\n    "version" : 1\n  }\n}\n'
    contents_path = os.path.join(icon_dir, "Contents.json")
    with open(contents_path, 'w') as f:
        f.write(contents)
    print(f"  ✓ Contents.json updated")
    print("\nAll icons generated successfully!")

if __name__ == "__main__":
    main()
