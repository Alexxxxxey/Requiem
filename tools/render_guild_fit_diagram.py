"""Explain guild footprint mismatches using the published read-only bounds.

Rectangles represent measured bounds, not detailed walls, usable floor area,
room partitions or stair openings. Both panels use the lower-door registration
from the receipt; native fit acceptance remains separate.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from render_fighters_guild_plan import Canvas


INK = '#293944'
MUTED = '#61716f'
GRAY = '#dfe3db'
BLUE = '#c1deea'
RED = '#e7a394'
SCALE = .43


def orient(box, fighter):
    lo, hi = np.asarray(box)[:, :2]
    if fighter:
        return np.array(((lo[1], -hi[0]), (hi[1], -lo[0])))
    return np.array((lo, hi))


def outside_rectangles(floor, shell):
    (x0, y0), (x1, y1) = floor
    (a, b), (d, e) = shell
    possible = ((x0, y0, min(x1, a), y1), (max(x0, d), y0, x1, y1),
                (max(x0, a), y0, min(x1, d), min(y1, b)),
                (max(x0, a), max(y0, e), min(x1, d), y1))
    return [p for p in possible if p[2] > p[0] and p[3] > p[1]]


def draw_panel(c, receipt, px, py):
    fighter = receipt['cell'].endswith('fighters')
    floor_z = -120 if fighter else -248
    floor_row = next(f for f in receipt['floors'] if f['localZ'] == floor_z)
    floor = orient(floor_row['bounds'], fighter)
    shell = orient(receipt['wholeShellBoundsLocal'], fighter)
    low, high = np.minimum(floor[0], shell[0]), np.maximum(floor[1], shell[1])
    centre = (low + high) / 2
    cx, cy = px + 368, py + 360

    def point(x, y):
        return cx + (x - centre[0]) * SCALE, cy - (y - centre[1]) * SCALE

    def rectangle(box, fill, stroke=None, width=1):
        a, b = np.asarray(box)
        if fill is None:
            c.line([point(a[0], a[1]), point(a[0], b[1]),
                    point(b[0], b[1]), point(b[0], a[1]), point(a[0], a[1])],
                   stroke, width)
        else:
            c.rect((*point(a[0], b[1]), *point(b[0], a[1])), fill, stroke, width)

    c.rect((px, py, px + 760, py + 830), '#ffffff', '#d9dfdb', radius=18)
    c.text(px + 28, py + 24, 'Гильдия воинов' if fighter else 'Гильдия магов', 30, True)
    c.text(px + 28, py + 70, 'Наложение габаритов одного этажа · вид сверху', 18, color=MUTED)
    rectangle(shell, GRAY, '#778474', 3)
    rectangle(floor, BLUE)
    pieces = outside_rectangles(floor, shell)
    for x0, y0, x1, y1 in pieces:
        rectangle(((x0, y0), (x1, y1)), RED)
    # Schematic four-by-three module grid, clipped to the measured floor bounds.
    for i in range(1, 4):
        x = floor[0, 0] + (floor[1, 0] - floor[0, 0]) * i / 4
        c.line([point(x, floor[0, 1]), point(x, floor[1, 1])], '#7d9ca6', 1, True)
    for i in range(1, 3):
        y = floor[0, 1] + (floor[1, 1] - floor[0, 1]) * i / 3
        c.line([point(floor[0, 0], y), point(floor[1, 0], y)], '#7d9ca6', 1, True)
    a, b = shell
    for start, end in (((a[0], a[1]), (a[0], b[1])),
                        ((a[0], b[1]), (b[0], b[1])),
                        ((b[0], b[1]), (b[0], a[1])),
                        ((b[0], a[1]), (a[0], a[1]))):
        c.line([point(*start), point(*end)], '#778474', 2, True)
    rectangle(floor, None, '#36788f', 3)

    c.text(*point(*(floor.mean(0))), 'Внутренний этаж\n4 × 3 ячейки',
           25, True, anchor='middle')
    x0, y0, x1, y1 = max(pieces, key=lambda p: (p[2] - p[0]) * (p[3] - p[1]))
    red_middle = ((x0 + x1) / 2, (y0 + y1) / 2)
    amount = (x1 - x0) / 256
    text = f"Выступ\n≈ {amount:.1f} ячейки".replace('.', ',')
    if fighter:
        c.text(*point(red_middle[0], red_middle[1] + 110), text, 18, True,
               '#8d352a', 'middle')
    else:
        start = point(*red_middle)
        c.line([start, (px + 635, start[1])], '#a74937', 2)
        c.text(px + 643, start[1] - 21, text, 18, True, '#8d352a')

    # Dimension lines use the actual measured spans; the cell grid is schematic.
    for box, y, color, label in ((floor, py + 627, '#36788f', 'Длина внутреннего пола'),
                                  (shell, py + 696, '#687561', 'Наружная длина с кровлей')):
        left, right = point(box[0, 0], 0)[0], point(box[1, 0], 0)[0]
        c.line([(left, y), (right, y)], color, 2)
        for x in (left, right):
            c.line([(x - 5, y + 6), (x + 5, y - 6)], color, 2)
        amount = (box[1, 0] - box[0, 0]) / 256
        value = f'{amount:.2f}'.replace('.', ',')
        c.text((left + right) / 2, y + 12, f'{label}: ≈ {value} ячейки',
               18, color=color, anchor='middle')
    c.text(px + 28, py + 768, 'В этой ориентации этаж длиннее корпуса примерно на 0,4 ячейки.',
           17, color=MUTED)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source', type=Path, default=Path(
        'docs/assets/requiem_cities/balmora_building_fit_20261127/volume-spans.json'))
    ap.add_argument('--output', type=Path, default=Path(
        'docs/assets/requiem_cities/balmora_building_fit_20261127/guild-overlap'))
    args = ap.parse_args()
    data = json.loads(args.source.read_text())
    c = Canvas(1580, 1120)
    c.text(30, 23, 'ГИЛЬДИИ: ГДЕ ВНУТРЕННИЙ ЭТАЖ ВЫХОДИТ ЗА КОРПУС', 31, True)
    c.text(30, 73, 'Смотрим на здание сверху · одинаковый масштаб для обеих гильдий',
           21, color=MUTED)
    for i, row in enumerate(data['measurements']):
        draw_panel(c, row, 20 + i * 780, 124)
    for x, color, label in ((30, GRAY, 'Наружный габарит дома, включая кровлю'),
                             (650, BLUE, 'Внутренний этаж'),
                             (1050, RED, 'Этаж за наружным габаритом')):
        c.rect((x, 982, x + 26, 1008), color)
        c.text(x + 39, 985, label, 18)
    c.text(30, 1035, 'Прямоугольники показывают общие размеры; комнаты, изгибы стен '
           'и лестничные отверстия опущены. Сетка модулей условная.', 18, color=MUTED)
    c.text(30, 1070, 'Совмещение по нижнему входу приближённое: место выступа зависит '
           'от сдвига, но разница длин от него не исчезает.', 18, color=MUTED)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    c.save(args.output)
    args.output.with_suffix('.json').write_text(json.dumps({
        'source': str(args.source),
        'sourceSha256': hashlib.sha256(args.source.read_bytes()).hexdigest(),
        'scope': 'Schematic measured axis-aligned bounds, not detailed walls or floor '
                 'coverage. Whole exterior model includes its roof. Fighter panel '
                 'rotated 90 degrees to align both long axes. Identical scale. '
                 'Door-aligned overlap is approximate; this is not a proposed repair '
                 'or native architecture acceptance.',
        'measurements': data['measurements'],
    }, ensure_ascii=False, indent=2) + '\n')
    print(args.output.with_suffix('.png'))


if __name__ == '__main__':
    main()
