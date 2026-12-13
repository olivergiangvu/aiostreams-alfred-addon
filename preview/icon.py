"""Deterministic, dependency-free PNG companion icon for Alfred.

The independent mark is a pair of media cards and a play glyph.
Geometry mirrors docs/assets/workflow-icon.svg; no upstream logos are copied.
"""
import struct
import zlib

SIZE = 512
SAMPLES = 2
LAYERS = (
    ((8, 8, 248, 248, 52), (23, 21, 38, 255)),
    ((70, 52, 210, 158, 22), (88, 66, 128, 255)),
    ((46, 80, 210, 204, 25), (182, 161, 255, 255)),
    ((54, 88, 202, 196, 17), (41, 34, 63, 255)),
)

def rounded(x, y, shape):
    left, top, right, bottom, r = shape
    if not (left <= x <= right and top <= y <= bottom):
        return False
    dx = max(left + r - x, x - (right - r), 0)
    dy = max(top + r - y, y - (bottom - r), 0)
    return dx * dx + dy * dy <= r * r

def pixel(x, y):
    if 111 <= x <= 160 and abs(y - 142) <= (160 - x) * 29 / 49:
        return (255, 255, 255, 255)
    for shape, color in reversed(LAYERS):
        if rounded(x, y, shape):
            return color
    return (0, 0, 0, 0)

def chunk(kind, data):
    return (struct.pack(">I", len(data)) + kind + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff))

def workflow_icon_png():
    # Supersample edges; alpha-weight the RGB values to avoid dark fringes.
    raw = bytearray()
    scale = 256 / SIZE
    for y in range(SIZE):
        raw.append(0)
        for x in range(SIZE):
            colors = [pixel((x + (sx + .5) / SAMPLES) * scale,
                            (y + (sy + .5) / SAMPLES) * scale)
                      for sy in range(SAMPLES) for sx in range(SAMPLES)]
            alpha = sum(c[3] for c in colors)
            if alpha:
                raw.extend(round(sum(c[i] * c[3] for c in colors) / alpha)
                           for i in range(3))
                raw.append(round(alpha / len(colors)))
            else:
                raw.extend((0, 0, 0, 0))
    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b""))
