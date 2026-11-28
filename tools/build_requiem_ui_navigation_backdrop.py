#!/usr/bin/env python3
"""Build Requiem UI's original soft cross; no third-party artwork is used."""
from pathlib import Path
import struct
import zlib


ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "optional/requiem_ui/textures/RequiemUI/navigation_cross.png"
SIZE = 512


def smoothstep(low, high, value):
    value = min(1, max(0, (value - low) / (high - low)))
    return value * value * (3 - 2 * value)


def opacity(x, y):
    along, across = sorted((abs(x), abs(y)), reverse=True)
    # Four tapering kite arms with feathered edges and a transparent center.
    half_width = .025 + min(.60 * along, .65 * (1 - along))
    edge = 1 - smoothstep(half_width - .018, half_width + .018, across)
    center = smoothstep(.14, .70, along)
    tip = 1 - smoothstep(.94, 1, along)
    return .58 * edge * center * tip


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def build():
    rows = bytearray()
    for row in range(SIZE):
        rows.append(0)  # PNG filter: None
        for column in range(SIZE):
            x, y = (column + .5) * 2 / SIZE - 1, (row + .5) * 2 / SIZE - 1
            rows.extend((7, 8, 10, round(255 * opacity(x, y))))
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b"")


if __name__ == "__main__":
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_bytes(build())
    print(f"Built {TARGET.relative_to(ROOT)} ({SIZE}x{SIZE} RGBA)")
