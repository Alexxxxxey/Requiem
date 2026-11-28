"""Draw the original South Wall from Morrowind.esm and Morrowind.bsa only.

Source files are read-only. The temporary data root deliberately contains no
loose meshes or other plugins. Module fills are schematic; wall cuts and large
furniture footprints come from the original meshes. This is a reference drawing,
not a navigation or staircase acceptance test.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np

from audit_balmora_building_fit import Audit, section
from render_fighters_guild_plan import Canvas
from test_requiem_cities_placements import hull


CELL = 'balmora, south wall cornerclub'
FLOORS = (-251, 5, 261)
INK = '#26313d'
MUTED = '#64716f'
GREEN = '#397567'
FURNITURE = '#c7ab7f'
TITLES = ('Подвал', '1-й этаж', '2-й этаж')
KEY_NPCS = {'habasi': 'Хабаси', 'phane rielle': 'Фейн',
            'bacola closcius': 'Бакола'}


def original_audit(data, cache):
    root = cache / 'original-only'
    root.mkdir(parents=True, exist_ok=True)
    for name in ('Morrowind.esm', 'Morrowind.bsa'):
        src, dest = (data / name).resolve(strict=True), root / name
        if dest.is_symlink():
            if dest.resolve() != src:
                dest.unlink()
        elif dest.exists():
            raise ValueError('Expected a source symlink: ' + str(dest))
        if not dest.exists():
            dest.symlink_to(src)
    cfg = cache / 'original-only.cfg'
    cfg.write_text(f'data="{root}"\ncontent=Morrowind.esm\n'
                   'fallback-archive=Morrowind.bsa\nencoding=win1251\n')
    return Audit(cfg, cache)


def module_cells(refs):
    """Derive whole bays from original hall/room module placements."""
    floors = [set() for _ in FLOORS]
    for ref in refs:
        rid = ref['recordId']
        if not rid.startswith(('in_hlaalu_hall_', 'in_hlaalu_room_')):
            continue
        if rid == 'in_hlaalu_hall_rail':
            continue
        x, y, z = ref['position'][:3]
        levels = [round((z - 128) / 256) + 1]
        if rid == 'in_hlaalu_hall_stairsl':
            levels = [round(z / 256), round(z / 256) + 1]
        for level in levels:
            floors[level].add((round((x + 256) / 256),
                               round((768 - y) / 256)))
    if tuple(map(len, floors)) != (13, 8, 6):
        raise ValueError('Unexpected original module inventory')
    return floors


def original_exterior(a):
    """Measure the vanilla shell in the interior drawing's orientation.

    Anchor at the paired lower load doors. Preserve the measured discrepancy
    at the upper pair instead of stretching the mesh to force both to agree.
    """
    by_id = {ref['refId']: ref for rows in a.groups.values() for ref in rows}
    street = by_id['morrowind.esm:008020']
    inside = a.pair(street)
    r, offset, dz = a.registration(street, inside)
    shell = by_id['morrowind.esm:00a0a9']
    mesh = a.tris(shell).copy()
    mesh[:, :, :2] = (mesh[:, :, :2] - offset) @ r
    mesh[:, :, 2] -= dz
    cuts = [section(mesh, FLOORS[level] + 130) for level in (1, 2)]
    low, high = mesh.min((0, 1)), mesh.max((0, 1))
    wall_low, wall_high = cuts[0].min((0, 1)), cuts[0].max((0, 1))
    upper = by_id['morrowind.esm:008021']
    upper_inside = a.pair(upper)
    upper_centre = a.centre(upper)
    predicted = (a.centre(upper_inside)[:2] @ r.T) + offset
    receipt = {
        'shellReference': shell, 'shellObject': a.objects[shell['recordId']],
        'anchorStreetDoor': street['refId'], 'anchorInsideDoor': inside['refId'],
        'registration': {'rotation': r.tolist(), 'offset': offset.tolist(), 'dz': dz},
        'upperDoorPlanarResidual': float(np.linalg.norm(upper_centre[:2] - predicted)),
        'axes': 'width and depth in the same orientation as the interior sheets',
        'wallSectionLocalZ': FLOORS[1] + 130,
        'wallBoundsLocal': [wall_low.tolist(), wall_high.tolist()],
        'wallWidthDepthUnits': (wall_high - wall_low)[:2].tolist(),
        'wallWidthDepthBays': ((wall_high - wall_low)[:2] / 256).tolist(),
        'wholeMeshBoundsLocal': [low.tolist(), high.tolist()],
        'wholeMeshWidthDepthUnits': (high - low)[:2].tolist(),
        'wholeMeshWidthDepthBays': ((high - low)[:2] / 256).tolist(),
        'scope': 'Outer axis-aligned spans, not usable area or an integer bay count. '
                 'Whole-mesh projection includes roof overhangs and base details. '
                 'Door alignment is approximate; no exterior fit certification.',
    }
    return mesh, cuts, receipt


def exterior_panel(c, mesh, cuts, receipt, px, py, scale=.43):
    c.rect((px, py, px + 640, py + 840), '#ffffff', '#d9ddda', radius=16)
    c.text(px + 26, py + 23, 'Экстерьер', 29, True)
    c.text(px + 26, py + 65, 'Оригинальная модель · вид сверху', 18, color=MUTED)
    ox, oy = px + 55, py + 132

    def point(x, y):
        return ox + (x + 384) * scale, oy + (896 - y) * scale

    def number(value):
        return f'{value:.1f}'.replace('.', ',')

    # Project the full mesh, preserving the non-rectangular silhouette rather
    # than filling a convex hull or treating the bounding box as interior area.
    for tri in mesh:
        poly = [point(*p[:2]) for p in tri]
        c.polygon(poly, '#e2ded5', '#e2ded5')
    for x in range(-384, 897, 256):
        c.line([point(x, 896), point(x, -250)], '#c3c8c2', 1, True)
    for y in range(-128, 897, 256):
        c.line([point(-440, y), point(896, y)], '#c3c8c2', 1, True)
    for col, letter in enumerate('АБВГД'):
        c.text(*point(-256 + col * 256, 950), letter, 17,
               color=MUTED, anchor='middle')
    for row in range(4):
        c.text(*point(-442, 787 - row * 256), str(row + 1), 17,
               color=MUTED, anchor='middle')
    for cut, color, dashed in zip(cuts, ('#9c634b', '#4c7b8b'), (False, True)):
        for line in cut:
            c.line([point(*p[:2]) for p in line], color, 2, dashed)

    # Dimensions of the complete original model, in the shared sheet axes.
    lo, hi = np.array(receipt['wholeMeshBoundsLocal'])[:, :2]
    w, d = receipt['wholeMeshWidthDepthBays']
    top_y, right_x = hi[1] + 80, hi[0] + 95
    for x in (lo[0], hi[0]):
        c.line([point(x, hi[1] + 15), point(x, top_y + 13)], '#626963', 1)
        c.line([point(x - 9, top_y - 9), point(x + 9, top_y + 9)], INK, 2)
    c.line([point(lo[0], top_y), point(hi[0], top_y)], INK, 2)
    c.text(*point((lo[0] + hi[0]) / 2, top_y + 62),
           f'≈ {number(w)} ячейки', 18, True, anchor='middle')
    for y in (lo[1], hi[1]):
        c.line([point(hi[0] + 15, y), point(right_x + 13, y)], '#626963', 1)
        c.line([point(right_x - 9, y - 9), point(right_x + 9, y + 9)], INK, 2)
    c.line([point(right_x, lo[1]), point(right_x, hi[1])], INK, 2)
    c.text(*point(right_x + 24, (lo[1] + hi[1]) / 2),
           f'≈ {number(d)}\nячейки', 18, True)
    c.text(*point(-55, 475), 'Корпус', 18, True, anchor='middle')
    c.text(*point(-55, 418), 'и кровля', 16, anchor='middle')

    ww, wd = receipt['wallWidthDepthBays']
    notes = (
        f'По стенам 1-го этажа: ≈ {number(ww)} × {number(wd)} ячейки.',
        f'С кровлей и выступами: ≈ {number(w)} × {number(d)} ячейки.',
        'Коричневый — стены 1-го; синий пунктир — 2-го.',
    )
    for i, note in enumerate(notes):
        c.text(px + 26, py + 657 + i * 32, note, 17, color=MUTED)
    c.line([(px + 26, py + 777), (px + 26 + 256 * scale, py + 777)], INK, 3)
    c.text(px + 26, py + 793, '256 единиц = 1 ячейка', 16, color=MUTED)


def panel(c, a, refs, cells, level, px, py, scale=.43):
    width, height = 640, 840
    c.rect((px, py, px + width, py + height), '#ffffff', '#d9ddda', radius=16)
    c.text(px + 26, py + 23, TITLES[level], 29, True)
    c.text(px + 26, py + 65, f'{len(cells[level])} ячеек',
           18, color=MUTED)
    ox, oy = px + 55, py + 132

    def point(x, y):
        return ox + (x + 384) * scale, oy + (896 - y) * scale

    def world_text(x, y, value, size=15, bold=False, color=INK):
        c.text(*point(x, y), value, size, bold, color, 'middle')

    # All panels use the same coordinates and scale, including the empty area.
    for col, letter in enumerate('АБВГД'):
        c.text(*point(-256 + col * 256, 950), letter, 17,
               color=MUTED, anchor='middle')
    for row in range(4):
        c.text(*point(-442, 787 - row * 256), str(row + 1), 17,
               color=MUTED, anchor='middle')
    for col, row in sorted(cells[level]):
        x, y = -256 + col * 256, 768 - row * 256
        fill = '#eee5cf'
        if level == 0 and col >= 2 and row <= 2:
            fill = '#e3ead9'
        if level == 2 and col == 0:
            fill = '#dce9ec'
        if (level in (0, 1) and (col, row) == (0, 2)) or (
                level in (1, 2) and (col, row) == (1, 2)):
            fill = '#dededa'
        c.rect((*point(x - 128, y + 128), *point(x + 128, y - 128)), fill)
    for col, row in sorted(cells[level]):
        x, y = -256 + col * 256, 768 - row * 256
        for dx, dy, p1, p2 in (
            (1, 0, (x + 128, y - 128), (x + 128, y + 128)),
            (0, 1, (x - 128, y - 128), (x + 128, y - 128)),
        ):
            if (col + dx, row + dy) in cells[level]:
                c.line([point(*p1), point(*p2)], '#c5c9bd', 1, True)

    # Large original furnishings. Exclude ropes, tapestries and small clutter.
    selected = []
    for ref in sorted(refs, key=lambda r: 'rug' not in r['recordId']):
        rid = ref['recordId']
        obj = a.objects[rid]
        use = rid.startswith(('furn_de_p_', 'furn_de_bar_',
                              'active_de_p_bed_', 'furn_de_rug_'))
        use |= obj['type'] == 'CONT' or rid.startswith('sack_')
        if not use:
            continue
        v = a.tris(ref).reshape(-1, 3)
        if abs(float(v[:, 2].min()) - FLOORS[level]) > 120:
            continue
        # The high connector shelf belongs to the basement as well.
        fill = '#e1d9c6' if 'rug' in rid else FURNITURE
        if 'bed_' in rid:
            fill = '#9eb8bd'
        c.polygon([point(*p) for p in hull(v[:, :2])], fill, '#9e8d70')
        selected.append(ref['refId'])

    # An actual horizontal section of original architectural surfaces.
    for ref in refs:
        if not ref['recordId'].startswith('in_hlaalu_'):
            continue
        if a.objects[ref['recordId']]['type'] == 'DOOR':
            continue
        for line in section(a.tris(ref), FLOORS[level] + 130):
            c.line([point(*p[:2]) for p in line], INK, 2)

    # Whole native stair bays; treads/arrows are schematic symbols.
    stair_bays = []
    if level in (0, 1):
        stair_bays.append((-256, 256, 'Л1', level == 0))
    if level in (1, 2):
        stair_bays.append((0, 256, 'Л2', level == 1))
    for x, y, name, up in stair_bays:
        for dy in range(-78, 79, 23):
            c.line([point(x - 67, y + dy), point(x + 67, y + dy)],
                   '#a4a7a1', 1)
        end, start = (y + 64, y - 64) if up else (y - 64, y + 64)
        c.line([point(x, start), point(x, end)], '#58615d', 2)
        d = -1 if up else 1
        c.line([point(x - 12, end + d * 16), point(x, end),
                point(x + 12, end + d * 16)], '#58615d', 2)
        world_text(x, y + 119, name + (' ↑' if up else ' ↓'), 15, True)

    # Original closed doors; load doors are distinguished in red.
    for ref in refs:
        if a.objects[ref['recordId']]['type'] != 'DOOR':
            continue
        v = a.tris(ref).reshape(-1, 3)
        if abs(float(v[:, 2].min()) - FLOORS[level]) > 10:
            continue
        load = 'destinationPosition' in ref
        c.polygon([point(*p) for p in hull(v[:, :2])],
                  '#b56c50' if load else '#9d784d', '#774e37')
        if load:
            if level == 1:
                c.line([point(-146, 0), point(-300, 0)], '#ad654c', 2)
                world_text(-270, -48, 'Вход с улицы', 14, color='#98563e')
            else:
                c.line([point(256, 103), point(256, -8)], '#ad654c', 2)
                world_text(256, -25, 'Верхний вход', 14, color='#98563e')

    for ref in refs:
        rid = ref['recordId']
        if rid not in KEY_NPCS:
            continue
        x, y, z = ref['position'][:3]
        if abs(z - FLOORS[level]) > 30:
            continue
        cx, cy = point(x, y)
        c.polygon([(cx + 5 * math.cos(t), cy + 5 * math.sin(t))
                   for t in np.linspace(0, math.tau, 16)], GREEN, GREEN)
        # Place names inside their actual areas without implying partitions.
        tx, ty = {0: (270, 530), 1: (-248, 485), 2: (258, 490)}[level]
        world_text(tx, ty, KEY_NPCS[rid], 15, True, GREEN)

    if level == 0:
        world_text(600, 830, 'Общий зал · 3×3', 19, True)
        world_text(252, 610, 'За\nстойкой', 14)
        world_text(663, 650, 'Стол', 13)
        world_text(0, 12, 'Проход к залу', 15)
        notes = ('Л1 связывает подвал и 1-й этаж.',
                 'Стойка, один обеденный стол и две скамьи.',
                 'Купальни и отдельной кухни нет.')
    elif level == 1:
        world_text(256, 445, 'Запасы', 15)
        world_text(82, 70, 'Прихожая', 15)
        notes = ('Хабаси находится в общем пространстве.',
                 'Л1 ведёт в подвал; Л2 — на 2-й этаж.',
                 'Бочки, мешки и ящик стоят в правом верхнем углу.')
    else:
        world_text(-256, 591, 'Съёмная', 16, True)
        world_text(-256, 550, 'комната · 1×2', 14)
        world_text(-223, 290, 'Кровать', 13)
        world_text(30, 592, 'Общий холл', 16)
        notes = ('Одна съёмная комната, одна кровать.',
                 'Справа — общий холл и верхний выход на улицу.',
                 'Отдельной спальни Баколы нет.')
    for i, note in enumerate(notes):
        c.text(px + 26, py + 657 + i * 32, note, 17, color=MUTED)
    c.line([(px + 26, py + 777), (px + 26 + 256 * scale, py + 777)], INK, 3)
    c.text(px + 26, py + 793, '256 единиц = 1 ячейка', 16, color=MUTED)
    return selected


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--source-data', type=Path, required=True)
    ap.add_argument('--cache', type=Path, required=True)
    ap.add_argument('--output', type=Path, required=True)
    args = ap.parse_args()
    args.cache.mkdir(parents=True, exist_ok=True)
    args.output.mkdir(parents=True, exist_ok=True)
    a = original_audit(args.source_data, args.cache)
    refs = a.groups[CELL]
    cells = module_cells(refs)
    c = Canvas(2010, 1110)
    c.text(30, 24, 'ЮЖНАЯ СТЕНА · ОРИГИНАЛЬНЫЙ MORROWIND', 34, True)
    c.text(30, 78, 'Все этажи в одном масштабе и ориентации',
           22, color=MUTED)
    selected = []
    for level, name in enumerate(('lower', 'main', 'upper')):
        selected.extend(panel(c, a, refs, cells, level, 30 + 655 * level, 135))
        single = Canvas(700, 900)
        panel(single, a, refs, cells, level, 30, 25)
        single.save(args.output / name)
    c.text(30, 1000, 'Источник: Morrowind.esm + исходные модели Morrowind.bsa. '
           'Стены — сечение моделей; лестницы обозначены условно.', 19, color=MUTED)
    c.text(30, 1034, 'Пунктир — сетка 256×256, а не перегородки. Показаны крупная мебель '
           'и позиции Хабаси, Фейна и Баколы; мелкий декор опущен.', 19, color=MUTED)
    c.text(30, 1068, 'Светлый фон за контуром не относится к помещению. '
           'Схема служит исходной справкой о планировке.', 19, color=MUTED)
    c.save(args.output / 'all-floors')
    mesh, cuts, exterior = original_exterior(a)
    outside = Canvas(700, 900)
    exterior_panel(outside, mesh, cuts, exterior, 30, 25)
    outside.save(args.output / 'exterior')
    comparison = Canvas(2665, 1110)
    comparison.text(30, 24, 'ЮЖНАЯ СТЕНА · ЭКСТЕРЬЕР И ЭТАЖИ ОРИГИНАЛЬНОЙ ИГРЫ', 34, True)
    comparison.text(30, 78, 'Одинаковый масштаб и ориентация · одна ячейка = 256 × 256 единиц',
                    22, color=MUTED)
    exterior_panel(comparison, mesh, cuts, exterior, 30, 135)
    for level in range(3):
        panel(comparison, a, refs, cells, level, 685 + 655 * level, 135)
    comparison.text(30, 1000, 'Габариты экстерьера — ширина × глубина внешней модели, '
                    'а не полезная площадь помещений. Контуры совмещены по нижнему входу.',
                    19, color=MUTED)
    comparison.text(30, 1034, 'Серый силуэт включает кровлю и выступы; цветные линии — '
                    'сечения наружных стен. Пунктирная сетка не обозначает перегородки.',
                    19, color=MUTED)
    comparison.text(30, 1068, 'Источник: Morrowind.esm + Morrowind.bsa. '
                    'Положение верхнего входа имеет исходное расхождение около '
                    f"{exterior['upperDoorPlanarResidual']:.0f} единиц; это сравнительная схема.",
                    19, color=MUTED)
    comparison.save(args.output / 'with-exterior')
    if not all('Morrowind.bsa:' in src['source'] for src in a.assets.sources.values()):
        raise ValueError('An original-only mesh source was expected')
    receipt = {
        'status': 'IMPLEMENTED reference drawing; source inventory checked; '
                  'native walking/appearance UNTESTED',
        'cell': CELL, 'content': a.content,
        'archive': {'file': 'Morrowind.bsa', 'sha256': hashlib.sha256(
            (args.source_data / 'Morrowind.bsa').read_bytes()).hexdigest()},
        'floorHeights': FLOORS, 'bayCounts': list(map(len, cells)),
        'bayCoordinates': [sorted(rows) for rows in cells],
        'referenceCount': len(refs), 'furnitureDrawn': sorted(set(selected)),
        'exterior': exterior,
        'references': [dict(r, object=a.objects[r['recordId']]) for r in refs],
        'meshes': a.assets.sources,
        'scope': 'Original source only. Mesh wall cuts at floor+130. '
                 'Schematic whole-bay stair symbols. Original large furniture '
                 'footprints. Small objects and hanging decoration omitted. '
                 'Exterior registration is approximate and anchored at the lower '
                 'door pair. No native fit or in-game acceptance claim.',
    }
    (args.output / 'source.json').write_text(json.dumps(receipt, ensure_ascii=False,
                                                     indent=2) + '\n')
    print(json.dumps({'bayCounts': receipt['bayCounts'],
                      'referenceCount': len(refs), 'output': str(args.output)}))


if __name__ == '__main__':
    main()
