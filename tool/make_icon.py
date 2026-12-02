"""Generates the Jobstellen app icon (pure standard library, no downloads).

Usage: python tool/make_icon.py
Writes assets/icon/icon.png (1024x1024, rounded blue square with a white
briefcase and an amber clasp) and assets/icon/icon_foreground.png (same
artwork on transparent background, for the Android adaptive icon).
"""
import math
import os
import struct
import zlib

SIZE = 1024
BLUE = (0x1E, 0x3A, 0x8A)
WHITE = (255, 255, 255)
AMBER = (0xF5, 0x9E, 0x0B)


def rrect(px, py, cx, cy, hw, hh, r):
    """Signed distance to a rounded rectangle (negative inside)."""
    qx = abs(px - cx) - (hw - r)
    qy = abs(py - cy) - (hh - r)
    outside = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return outside + min(max(qx, qy), 0.0) - r


def circle(px, py, cx, cy, r):
    return math.hypot(px - cx, py - cy) - r


def cover(d):
    return min(1.0, max(0.0, 0.5 - d))


def blend(dst, src, a):
    """Composite src colour with coverage a over dst (r, g, b, alpha)."""
    if a <= 0:
        return dst
    da = dst[3]
    oa = a + da * (1 - a)
    if oa <= 0:
        return (0, 0, 0, 0)
    return tuple(
        (src[i] * a + dst[i] * da * (1 - a)) / oa for i in range(3)
    ) + (oa,)


def artwork(px, py, with_background):
    px_ = (px - 512) / 1.0
    out = (0, 0, 0, 0.0)
    if with_background:
        out = blend(out, BLUE, cover(rrect(px, py, 512, 512, 512, 512, 230)))
    # handle: outlined rounded rectangle, mostly hidden behind the body
    ring = max(
        rrect(px, py, 512, 390, 112, 100, 46),
        -rrect(px, py, 512, 390, 112 - 44, 100 - 44, 18),
    )
    out = blend(out, WHITE, cover(ring))
    # body
    out = blend(out, WHITE, cover(rrect(px, py, 512, 590, 270, 190, 48)))
    # belt line separating lid and base
    out = blend(out, BLUE, cover(rrect(px, py, 512, 575, 270, 9, 0)))
    # amber clasp
    out = blend(out, BLUE, cover(circle(px, py, 512, 575, 62)))
    out = blend(out, AMBER, cover(circle(px, py, 512, 575, 46)))
    return out


def write_png(path, with_background):
    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            r, g, b, a = artwork(x + 0.5, y + 0.5, with_background)
            raw += bytes((round(r), round(g), round(b), round(a * 255)))

    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(png)


if __name__ == "__main__":
    out_dir = os.path.join(os.path.dirname(__file__), "..", "assets", "icon")
    os.makedirs(out_dir, exist_ok=True)
    write_png(os.path.join(out_dir, "icon.png"), True)
    write_png(os.path.join(out_dir, "icon_foreground.png"), False)
    print("icons written to", os.path.normpath(out_dir))
