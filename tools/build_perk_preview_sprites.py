"""Build original transparent constellation sprites (standard library only)."""
from pathlib import Path
import math
import struct
import zlib

ROOT = Path(__file__).resolve().parents[1] / 'textures/Requiem/ui/perks'


def png(path, width, height, pixel):
    def chunk(kind, data):
        return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        for x in range(width):
            rows.extend(pixel(x, y))
    data = b'\x89PNG\r\n\x1a\n'
    data += chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
    data += chunk(b'IDAT', zlib.compress(rows, 9)) + chunk(b'IEND', b'')
    path.write_bytes(data)


def sprite(name, size):
    def pixel(x, y):
        dx = (x - (size - 1) / 2) / (size / 2)
        dy = (y - (size - 1) / 2) / (size / 2)
        r = math.hypot(dx, dy)
        if name == 'halo':
            alpha = math.exp(-r * r * 7) * .7 * max(0, 1 - r) ** .6
        elif name == 'star':
            alpha = min(1, math.exp(-r * r * 100) * 1.2
                        + math.exp(-abs(dx) * 75 - abs(dy) * 9) * .65
                        + math.exp(-abs(dy) * 75 - abs(dx) * 9) * .65
                        + math.exp(-r * r * 12) * .16)
        else:
            alpha = min(.78, max(0, r - .2) * .72)
        color = 0 if name == 'vignette' else 255
        return color, color, color, round(alpha * 255)
    png(ROOT / (name + '.png'), size, size, pixel)


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    sprite('star', 128)
    sprite('halo', 128)
    sprite('vignette', 256)
    # 180 independently rasterized directions, sampled as subtextures by OpenMW.
    tile, cols, rows = 128, 16, 12
    directions = [(math.cos(math.radians(i)), math.sin(math.radians(i))) for i in range(180)]
    def pixel(x, y):
        index = y // tile * cols + x // tile
        if index >= len(directions):
            return 255, 255, 255, 0
        dx, dy = x % tile - 63.5, y % tile - 63.5
        co, si = directions[index]
        along, across = dx * co + dy * si, -dx * si + dy * co
        alpha = max(0, 1 - abs(across) / 1.2) * min(1, max(0, 63 - abs(along)))
        return 255, 255, 255, round(alpha * 255)
    png(ROOT / 'links.png', tile * cols, tile * rows, pixel)
    print('Built four original constellation UI sprites')


if __name__ == '__main__':
    main()
