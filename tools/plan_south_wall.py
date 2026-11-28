"""Draw the South Wall proposal with full native stair bays and measured furniture.

This paper study changes no game records. The input JSON contains a read-only
shell survey from audit_balmora_building_fit and measured furniture bounds.
"""
import argparse
from collections import deque
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

from render_fighters_guild_plan import Canvas


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'docs/assets/south_wall_plan_20261125'
PAPER = '#f4f3ef'
INK = '#26313d'
MUTED = '#596979'
GREEN = '#4c8175'
RUST = '#ae6545'
COLORS = {'public': '#eee4cc', 'private': '#e1e7ef', 'guild': '#e4dfed',
          'stock': '#e1e8d7', 'bath': '#d9e9e8', 'stairs': '#d5d1c9'}
RADIUS = 28
STEP = 4

# Coordinates share the original interior grid. A bay is 256 x 256 units.
# Row 1 is the new rear row. All three drawings keep the same orientation.
X = (-384, -128, 128, 384, 640, 896)
Y = (896, 640, 384, 128, -128)
MAIN = {(c, r) for c in range(3) for r in range(4)} - {(0, 3)}
UPPER = {(c, r) for c in range(3) for r in range(3)}
ENTRY_EXTENSION = MAIN | {(0, 3)}
HALL_SIDE_BAYS = {(3, row) for row in range(3)}
HALL_SIDE_EXTENSION = MAIN | HALL_SIDE_BAYS
COMPACT_LOWER = MAIN | {(0, 3)}
WIDE_LOWER = COMPACT_LOWER | {(3, row) for row in range(4)}
WIDE_MAIN = MAIN | {(3, 0), (3, 1)}
WIDE_UPPER = UPPER | {(3, 0)}
LOWER = ({(c, r) for c in range(2, 5) for r in range(3)}
         | {(0, 2), (1, 1), (1, 2), (0, 3), (1, 3), (2, 3)})


def box(x, y, width, depth):
    return [x, y, x + width, y + depth]


def furniture(name, bounds, style='table'):
    return {'name': name, 'box': bounds, 'style': style}


def door(name, hinge, closed, opened):
    return {'name': name, 'hinge': hinge, 'closed': closed, 'open': opened}


def rooms():
    lower = [
        furniture('Купель', box(-110, 397, 127.1, 230.3), 'tub'),
        furniture('Скамья купальни', box(70, 200, 32.7, 165.1), 'bench'),
        furniture('Бельё', box(-116, 345, 45, 40), 'stock'),
        furniture('Ведро', box(-116, 285, 42, 42), 'round'),
        furniture('Рабочий стол', box(145, 475, 90, 178.1)),
        furniture('Стойка', box(300, 350, 64, 320), 'counter'),
        furniture('Очаг', box(200, 730, 120.3, 153.9), 'hearth'),
        furniture('Дымоход', box(240, 856, 40, 40), 'flue'),
    ]
    for y in (350, 690):
        lower.append(furniture('Общий стол', box(580.95, y - 45, 178.1, 90)))
        for offset in (-90, 90):
            lower.append(furniture('Скамья', box(587.45, y + offset - 16.35, 165.1, 32.7), 'bench'))
    for y in (405, 520, 635):
        lower.append(furniture('Табурет', box(396, y - 18, 36, 36), 'round'))
    main = [
        furniture('Стол Хабаси', box(-328.1, 748.8, 72.2, 72.4)),
        furniture('Место Хабаси', box(-314.4, 827.3, 44.8, 55.3), 'chair'),
        furniture('Место посетителя', box(-314.4, 667.3, 44.8, 55.3), 'chair'),
        furniture('Скамья у лестницы', box(-362, 450, 32.7, 165.1), 'bench'),
        furniture('Скамья у входа', box(193.4, -106, 165.1, 32.7), 'bench'),
        furniture('Бочка', box(148, 808, 64, 64), 'round'),
        furniture('Бочка', box(298, 808, 64, 64), 'round'),
        furniture('Ящик', box(226, 750, 60, 60), 'stock'),
        furniture('Мешок', box(330, 670, 40, 40), 'round'),
        furniture('Дымоход', box(240, 856, 40, 40), 'flue'),
    ]
    upper = [
        furniture('Двухъярусная', box(-365, 750, 225.1, 120.4), 'bunk'),
        furniture('Койка', box(-110, 750, 225, 115.1), 'bed'),
        furniture('Кровать Баколы', box(140, 735, 225, 115.1), 'bed'),
        furniture('Сундук Баколы', box(320, 660, 45, 40), 'stock'),
        furniture('Съёмная кровать', box(-280, 155, 115.1, 225), 'bed_vertical'),
        furniture('Столик', box(-357, 160, 44, 44)),
        furniture('Сундук', box(-356, 560, 72, 40), 'stock'),
        furniture('Умывальный столик', box(-240, 584, 60, 40)),
        furniture('Дымоход', box(240, 856, 40, 40), 'flue'),
    ]
    return {
        'lower': {'title': 'Нижний этаж', 'level': -251, 'cells': LOWER,
                  'stairs': [(0, 2, 'Л1', 'вверх')], 'furniture': lower,
                  'zones': [([-128, 128, 128, 640], 'bath')],
                  'rooms': [([-128, 128, 128, 640], 'bath')],
                  'doors': [door('Купальня', (-64, 128), (64, 128), (-64, 256))],
                  'entry': (-256, 60),
                  'goals': {'лестница Л1': (-256, 80), 'вход в зал': (256, 200),
                            'купель': (65, 500), 'скамья купальни': (32, 300),
                            'рабочий стол': (268, 560), 'очаг': (260, 700),
                            'стойка': (470, 520), 'стол 1': (530, 350),
                            'стол 2': (530, 690), 'скамья 1': (670, 205),
                            'скамья 2': (670, 495), 'скамья 3': (670, 545),
                            'скамья 4': (670, 835)},
                  'labels': [(0, 530, 'Купальня'), (230, 690, 'Кухня'),
                             (500, 850, 'Трактир'), (-8, -45, 'Общий проход')],
                  'notes': ['Два общих стола со скамьями, стойка и кухня.',
                            'В купальню входят из общего прохода.',
                            'Купель занимает два полных модуля.',
                            'Л1 соединяет этот этаж с первым.']},
        'main': {'title': 'Первый этаж · нижний вход', 'level': 5, 'cells': MAIN,
                 'stairs': [(0, 2, 'Л1', 'вниз'), (1, 2, 'Л2', 'вверх')],
                 'furniture': main,
                 'zones': [([-384, 640, -128, 896], 'guild'), ([128, 640, 384, 896], 'stock')],
                 'rooms': [([-384, 640, -128, 896], 'guild'), ([128, 640, 384, 896], 'stock')],
                 'doors': [door('Хабаси', (-128, 704), (-128, 832), (0, 704)),
                           door('Кладовая', (128, 832), (128, 704), (0, 832))],
                 'entry': (-80, 0),
                 'goals': {'Л1 верхняя площадка': (-256, 420), 'Л2 начало': (0, 85),
                           'посетитель Хабаси': (-200, 690), 'Хабаси': (-200, 855),
                           'кладовая': (178, 768), 'ящик': (256, 715),
                           'бочка 1': (180, 775), 'бочка 2': (330, 775),
                           'общий коридор': (0, 770)},
                 'labels': [(-195, 875, 'Хабаси'), (260, 730, 'Кладовая'),
                            (0, 775, 'Общий\nкоридор'), (-256, 410, 'Площадка'),
                            (256, 500, 'Общий\nпроход'), (185, -20, 'Вход и ожидание')],
                 'notes': ['От входа можно пройти в зал и к жилью.',
                           'Хабаси принимает в отдельной комнате.',
                           'В заднем ряду также находится кладовая.',
                           'Л1 ведёт вниз, Л2 — на жилой этаж.']},
        'upper': {'title': 'Второй этаж · верхний вход', 'level': 261, 'cells': UPPER,
                  'stairs': [(1, 2, 'Л2', 'вниз')], 'furniture': upper,
                  'zones': [([-384, 640, 128, 896], 'private'),
                            ([128, 640, 384, 896], 'private'),
                            ([-384, 128, -128, 640], 'private')],
                  'rooms': [([-384, 640, 128, 896], 'private'),
                            ([128, 640, 384, 896], 'private'),
                            ([-384, 128, -128, 640], 'private')],
                  'doors': [door('Общая спальня', (64, 640), (-64, 640), (64, 512)),
                            door('Бакола', (192, 640), (320, 640), (192, 512)),
                            door('Отдельный номер', (-128, 448), (-128, 576), (-256, 448))],
                  'entry': (256, 180),
                  'goals': {'Л2 верхняя площадка': (0, 420),
                            'двухъярусная': (-260, 710), 'койка': (0, 710),
                            'Бакола': (260, 700), 'отдельная кровать': (-330, 280),
                            'сундук номера': (-320, 520), 'умывальный столик': (-210, 545)},
                  'labels': [(-100, 700, 'Общая спальня · 3 места'), (256, 700, 'Бакола'),
                             (-256, 420, 'Отдельный номер'), (45, 440, 'Площадка'),
                             (256, 300, 'Верхний\nвход')],
                  'notes': ['Четыре гостевых места в двух комнатах.',
                            'Общая спальня — две кровати в ярусы',
                            'и одна отдельная койка. Бакола спит отдельно.',
                            'Номера открываются на общую площадку.']},
    }


def outer_edges(cells):
    edges = []
    for c, r in cells:
        x0, x1, y0, y1 = X[c], X[c + 1], Y[r + 1], Y[r]
        for neighbour, a, b in [((c - 1, r), (x0, y0), (x0, y1)),
                                 ((c + 1, r), (x1, y0), (x1, y1)),
                                 ((c, r + 1), (x0, y0), (x1, y0)),
                                 ((c, r - 1), (x0, y1), (x1, y1))]:
            if neighbour not in cells:
                edges.append((a, b))
    return edges


def compact_lower_plan():
    row = dict(rooms()['lower'])
    props = [
        furniture('Купель', box(146, 141, 127.1, 230.3), 'tub'),
        furniture('Скамья купальни', box(326, -56, 32.7, 165.1), 'bench'),
        furniture('Бельё', box(140, 89, 45, 40), 'stock'),
        furniture('Ведро', box(322, -108, 42, 42), 'round'),
        furniture('Стойка', box(124, 756, 64, 128), 'counter'),
        furniture('Рабочий стол', box(282, 420, 90, 178.1)),
        furniture('Очаг', box(252, 730, 120.3, 153.9), 'hearth'),
        furniture('Дымоход', box(240, 856, 40, 40), 'flue'),
    ]
    for x, y in [(-272, 570), (14, 710)]:
        props.append(furniture('Общий стол', box(x - 89.05, y - 45, 178.1, 90)))
        for offset in (-90, 90):
            props.append(furniture('Скамья', box(x - 82.55, y + offset - 16.35, 165.1, 32.7), 'bench'))
    row.update(
        title='Нижний этаж · зал под корпусом',
        cells=COMPACT_LOWER,
        furniture=props,
        zones=[([128, -128, 384, 384], 'bath')],
        rooms=[([128, -128, 384, 384], 'bath')],
        doors=[door('Купальня', (128, -64), (128, 64), (256, -64))],
        goals={'лестница Л1': (-256, 80), 'вход в зал': (0, 425),
               'купель': (321, 244), 'скамья купальни': (288, 44),
               'кухня': (220, 800), 'очаг': (300, 695), 'стойка': (80, 855),
               'рабочий стол': (240, 500),
               'стол 1': (-130, 570), 'стол 2': (-130, 710),
               'скамья 1': (-272, 425), 'скамья 2': (-272, 715),
               'скамья 3': (14, 565), 'скамья 4': (14, 855)},
        labels=[(-235, 840, 'Основной зал'), (240, 635, 'Кухня'),
                (280, 280, 'Купальня'), (0, 320, 'В зал'),
                (-8, -45, 'Общий проход')],
        notes=['Зал занимает А1–Б2, кухня со стойкой — В1–В2.',
               'Купальня занимает В3–В4 и открывается из Б4.',
               'Л1 сохраняет полный модуль и выход в А4.',
               'Вариант нижнего этажа на 12 модулей.'],
        footprintNote='Штриховой контур — корпус сверху. А4 требует примерки цоколя.',
    )
    return row


def revised_floor_plans():
    base = rooms()
    lower = dict(base['lower'])
    lower_props = [
        furniture('Стойка', box(380, 564, 64, 320), 'counter'),
        furniture('Рабочий стол', box(538, 420, 90, 178.1)),
        furniture('Очаг', box(508, 730, 120.3, 153.9), 'hearth'),
        furniture('Дымоход', box(584, 856, 40, 40), 'flue'),
        furniture('Купель', box(402, 141, 127.1, 230.3), 'tub'),
        furniture('Скамья купальни', box(582, -56, 32.7, 165.1), 'bench'),
        furniture('Бельё', box(396, 89, 45, 40), 'stock'),
        furniture('Ведро', box(578, -108, 42, 42), 'round'),
    ]
    for x in (-220, 140):
        lower_props.append(furniture('Общий стол', box(x - 89.05, 575, 178.1, 90)))
        for y in (530, 710):
            lower_props.append(furniture('Скамья', box(x - 82.55, y - 16.35, 165.1, 32.7), 'bench'))
    lower.update(
        title='Подвал · 4 × 4', cells=WIDE_LOWER, furniture=lower_props,
        zones=[([384, -128, 640, 384], 'bath')],
        rooms=[([384, -128, 640, 384], 'bath')],
        doors=[door('Купальня', (384, -64), (384, 64), (512, -64))],
        projectedMain=sorted(WIDE_MAIN),
        goals={'Л1': (-256, 80), 'вход в зал': (0, 425),
               'стол 1': (-70, 620), 'стол 2': (290, 620),
               'скамья 1': (-220, 475), 'скамья 2': (-220, 765),
               'скамья 3': (140, 475), 'скамья 4': (140, 765),
               'стойка': (336, 780), 'за стойкой': (476, 650),
               'рабочий стол': (496, 500), 'очаг': (560, 695),
               'купель': (577, 244), 'скамья купальни': (544, 44)},
        labels=[(0, 850, 'Основной зал · 3 × 2'), (540, 650, 'Кухня'),
                (520, 280, 'Купальня'), (0, 320, 'В зал'),
                (-8, -45, 'Общий проход')],
        notes=['Справа добавлен ряд Г1–Г4 шириной 256 ед.',
               'Два общих стола, четыре скамьи, длинная стойка.',
               'Кухня — Г1–Г2, купальня — Г3–Г4.',
               'Л1 занимает полный модуль А3.'],
        footprintNote='Пунктир — первый этаж. Г3–Г4 заглублены. А4 требует цоколя.',
    )

    main = dict(base['main'])
    main_props = [
        furniture('Стол приёмной', box(-292.1, 735, 72.2, 72.4)),
        furniture('Стул приёмной', box(-278.4, 828, 44.8, 55.3), 'chair'),
        furniture('Стул приёмной', box(-278.4, 652.3, 44.8, 55.3), 'chair'),
        furniture('Скамья приёмной', box(-70, 650, 165.1, 32.7), 'bench'),
        furniture('Скамья у лестницы', box(-362, 450, 32.7, 165.1), 'bench'),
        furniture('Скамья у входа', box(193.4, -106, 165.1, 32.7), 'bench'),
        furniture('Бочка', box(148, 808, 64, 64), 'round'),
        furniture('Бочка', box(298, 808, 64, 64), 'round'),
        furniture('Ящик', box(226, 750, 60, 60), 'stock'),
        furniture('Мешок', box(330, 670, 40, 40), 'round'),
        furniture('Стол Хабаси', box(430, 646.9, 90, 178.1)),
        furniture('Кресло Хабаси', box(452.6, 827.3, 44.8, 55.3), 'chair'),
        furniture('Стул посетителя', box(452.6, 588.3, 44.8, 55.3), 'chair'),
        furniture('Скамья посетителей', box(592, 416, 32.7, 165.1), 'bench'),
        furniture('Дымоход', box(584, 856, 40, 40), 'flue'),
    ]
    main.update(
        title='Первый этаж · приёмная и Хабаси', cells=WIDE_MAIN,
        furniture=main_props,
        zones=[([-384, 640, 128, 896], 'public'),
               ([384, 384, 640, 896], 'guild'), ([128, 640, 384, 896], 'stock')],
        rooms=[([384, 384, 640, 896], 'guild'), ([128, 640, 384, 896], 'stock')],
        doors=[door('Хабаси', (384, 576), (384, 448), (512, 576)),
               door('Кладовая', (128, 832), (128, 704), (0, 832))],
        goals={'Л1 верхняя площадка': (-256, 420), 'Л2 начало': (0, 85),
               'стол приёмной': (-180, 770), 'стул приёмной': (-200, 850),
               'скамья приёмной': (0, 610), 'Хабаси': (535, 855),
               'посетитель Хабаси': (535, 616), 'скамья посетителей': (552, 500),
               'кладовая': (178, 768), 'ящик': (256, 715),
               'бочка 1': (180, 775), 'бочка 2': (330, 775)},
        labels=[(-110, 855, 'Общая приёмная'), (495, 430, 'Хабаси · 1 × 2'),
                (256, 720, 'Кладовая\n1 × 1'), (-256, 410, 'Площадка'),
                (256, 500, 'Общий\nпроход'), (185, -20, 'Вход и ожидание')],
        notes=['Хабаси занимает Г1–Г2: комната 1 × 2.',
               'Кладовая В1 — 1 × 1.',
               'Общая приёмная занимает А1–Б1.',
               'В правом крыле добавлены две ячейки.'],
    )

    upper = dict(base['upper'])
    upper_props = [f for f in upper['furniture'] if f['name'] not in ('Дымоход', 'Сундук Баколы')]
    upper_props.extend([
        furniture('Умывальный столик Баколы', box(500, 810, 60, 60)),
        furniture('Сундук Баколы', box(560, 660, 60, 40), 'stock'),
        furniture('Дымоход', box(584, 856, 40, 40), 'flue'),
    ])
    upper.update(
        title='Второй этаж · спальни', cells=WIDE_UPPER,
        furniture=upper_props,
        zones=[([-384, 640, 128, 896], 'private'),
               ([128, 640, 640, 896], 'private'),
               ([-384, 128, -128, 640], 'private')],
        rooms=[([-384, 640, 128, 896], 'private'),
               ([128, 640, 640, 896], 'private'),
               ([-384, 128, -128, 640], 'private')],
        goals={**upper['goals'], 'столик Баколы': (530, 770), 'сундук Баколы': (520, 680)},
        labels=[(-100, 700, 'Общая спальня · 2 × 1'), (384, 700, 'Бакола · 2 × 1'),
                (-256, 420, 'Номер · 1 × 2'), (45, 440, 'Площадка'),
                (256, 300, 'Верхний\nвход')],
        notes=['Все три спальни занимают по два модуля.',
               'Общая: двухъярусная кровать и одна койка.',
               'Бакола: кровать, столик и личный сундук.',
               'Наверху добавлена одна ячейка Г1.'],
    )
    return {'lower': lower, 'main': main, 'upper': upper}


def distance_to_segment(xx, yy, a, b):
    a, b = np.array(a), np.array(b)
    delta = b - a
    t = np.clip(((xx - a[0]) * delta[0] + (yy - a[1]) * delta[1]) / (delta @ delta), 0, 1)
    return np.hypot(xx - a[0] - t * delta[0], yy - a[1] - t * delta[1])


def room_edges(row):
    edges = list(outer_edges(row['cells']))
    edges.extend(row.get('partitions', []))
    for bounds, _ in row['rooms']:
        x0, y0, x1, y1 = bounds
        edges.extend([((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)),
                      ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))])
    return edges


def check_plan(row):
    xx, yy = np.meshgrid(np.arange(-384, 897, STEP), np.arange(-128, 897, STEP))
    inside = np.zeros(xx.shape, dtype=bool)
    for c, r in row['cells']:
        inside |= (xx >= X[c]) & (xx <= X[c + 1]) & (yy >= Y[r + 1]) & (yy <= Y[r])
    blocked = np.zeros(xx.shape, dtype=bool)
    for a, b in room_edges(row):
        wall = distance_to_segment(xx, yy, a, b) < RADIUS + 5
        for d in row['doors']:
            h, end = np.array(d['hinge']), np.array(d['closed'])
            edge, offset = np.array(b) - a, h - a
            if abs(edge[0] * offset[1] - edge[1] * offset[0]) > .01:
                continue
            axis = int(h[0] == end[0])
            value = yy if axis else xx
            wall &= ~((value > min(h[axis], end[axis]) + RADIUS + 5)
                      & (value < max(h[axis], end[axis]) - RADIUS - 5))
        blocked |= wall
    for c, r, _, _ in row['stairs']:
        x0, y0, x1, y1 = X[c], Y[r + 1], X[c + 1], Y[r]
        blocked |= (xx > x0 - RADIUS) & (xx < x1 + RADIUS) & (yy > y0 - RADIUS) & (yy < y1 + RADIUS)
    for f in row['furniture']:
        x0, y0, x1, y1 = f['box']
        blocked |= np.hypot(np.maximum(np.maximum(x0 - xx, xx - x1), 0),
                            np.maximum(np.maximum(y0 - yy, yy - y1), 0)) < RADIUS
    for d in row['doors']:
        blocked |= distance_to_segment(xx, yy, d['hinge'], d['open']) < RADIUS + 8
    ok = inside & ~blocked
    def index(point):
        return round((point[1] + 128) / STEP), round((point[0] + 384) / STEP)
    seed = index(row['entry'])
    assert ok[seed], ('blocked starting point', row['title'])
    seen, todo = {seed}, deque([seed])
    while todo:
        y, x = todo.popleft()
        for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
            if 0 <= ny < ok.shape[0] and 0 <= nx < ok.shape[1] and ok[ny, nx] and (ny, nx) not in seen:
                seen.add((ny, nx))
                todo.append((ny, nx))
    targets = dict(row['goals'])
    for d in row['doors']:
        h, end = np.array(d['hinge']), np.array(d['closed'])
        v = end - h
        normal = np.array([-v[1], v[0]]) / np.linalg.norm(v)
        for side in (-1, 1):
            targets[d['name'] + f' door side {side}'] = (h + end) / 2 + normal * side * 40
    goals = {name: index(point) in seen for name, point in targets.items()}
    door_hits = []
    for d in row['doors']:
        h = np.array(d['hinge'])
        a, b = np.array(d['closed']) - h, np.array(d['open']) - h
        angle = math.atan2(a[1], a[0])
        turn = math.atan2(float(a[0] * b[1] - a[1] * b[0]), float(a @ b))
        for pose in range(91):
            theta = angle + turn * pose / 90
            leaf = h + np.linspace(0, np.linalg.norm(a), 66)[:, None] * [math.cos(theta), math.sin(theta)]
            for f in row['furniture']:
                x0, y0, x1, y1 = f['box']
                gap = np.hypot(np.maximum(np.maximum(x0 - leaf[:, 0], leaf[:, 0] - x1), 0),
                               np.maximum(np.maximum(y0 - leaf[:, 1], leaf[:, 1] - y1), 0))
                if (gap < 8).any():
                    door_hits.append([d['name'], pose, f['name']])
    return {'actorDiameter': RADIUS * 2, 'raster': STEP, 'openDoorRoutes': goals,
            'doorPosesPerLeaf': 91, 'doorThicknessEnvelope': 16,
            'doorFurnitureIntersections': door_hits,
            'passed': all(goals.values()) and not door_hits}


def draw_floor(row, target):
    c = Canvas(1100, 1150)
    c.text(40, 24, row['title'], 32, True)
    c.text(40, 72, f"Проект · пол Z {row['level']} · модуль 256 × 256", 20, color=MUTED)
    scale, ox, oy = .72, 90, 145
    def p(x, y):
        return ox + (x + 384) * scale, oy + (896 - y) * scale
    def rect(bounds, fill, stroke=None, width=1):
        x0, y0, x1, y1 = bounds
        c.rect((*p(x0, y1), *p(x1, y0)), fill, stroke, width)
    def label(x, y, text, size=19, color=INK):
        px, py = p(x, y)
        c.text(px, py, text, size, color=color, anchor='middle')
    for col, r in row['cells']:
        rect([X[col], Y[r + 1], X[col + 1], Y[r]], COLORS['public'], '#d4d0c4')
        if row['level'] == -251 and col >= 3:
            rect([X[col], Y[r + 1], X[col + 1], Y[r]], '#dce7d8')
    for bounds, kind in row['zones']:
        rect(bounds, COLORS[kind])
    if row['title'].startswith(('Первый', 'Второй')):
        for col in range(3):
            rect([X[col], 640, X[col + 1], 896], COLORS['public'] if col == 1 else COLORS['private'])
        for bounds, kind in row['zones']:
            rect(bounds, COLORS[kind])
        c.line([p(-384, 640), p(384, 640)], RUST, 2, True)
        label(0, 936, 'Новый задний ряд · 256 ед.', 18, RUST)
    for col, r in row['cells']:
        x0, x1, y0, y1 = X[col], X[col + 1], Y[r + 1], Y[r]
        c.line([p(x0, y0), p(x1, y0)], '#cbc8bd', 1, True)
        c.line([p(x0, y0), p(x0, y1)], '#cbc8bd', 1, True)
    for a, b in room_edges(row):
        c.line([p(*a), p(*b)], INK, 5)
    for col, r, name, direction in row['stairs']:
        bounds = [X[col], Y[r + 1], X[col + 1], Y[r]]
        rect(bounds, COLORS['stairs'], INK, 3)
        for y in range(bounds[1] + 40, bounds[3] - 20, 20):
            c.line([p(bounds[0] + 50, y), p(bounds[2] - 50, y)], '#99958c', 1)
        centre = (bounds[0] + bounds[2]) / 2
        port_y = bounds[1] if direction == 'вверх' else bounds[3]
        c.line([p(centre - 64, port_y), p(centre + 64, port_y)], COLORS['public'], 8)
        start_y, end_y = (bounds[1] + 80, bounds[3] - 80)
        if direction == 'вниз':
            start_y, end_y = end_y, start_y
        c.line([p(centre, start_y), p(centre, end_y)], '#686861', 3)
        tail = 14 if direction == 'вниз' else -14
        c.line([p(centre - 10, end_y + tail), p(centre, end_y), p(centre + 10, end_y + tail)], '#686861', 3)
        label(centre, bounds[3] - 30, name + ' · ' + direction, 18)
        label(centre, bounds[1] + 35, '256 × 256', 17)
    furniture_colors = {'bed': '#abbfd1', 'bunk': '#90abc5', 'bed_vertical': '#abbfd1',
                        'table': '#ba976b', 'counter': '#a78154', 'bench': '#c5a77e',
                        'chair': '#c5a77e', 'stock': '#a7af8a', 'tub': '#91b9b2',
                        'round': '#c2aa7b', 'hearth': '#b98a73', 'flue': '#7b7870'}
    for f in row['furniture']:
        x0, y0, x1, y1 = f['box']
        rect(f['box'], furniture_colors[f['style']], '#796c5a')
        style = f['style']
        if style in ('bed', 'bunk'):
            rect([x0 + 8, y0 + 12, x0 + 38, y1 - 12], '#e6e7e1')
            if style == 'bunk':
                c.line([p(x0 + 50, y0 + 8), p(x0 + 50, y1 - 8)], '#55748e', 3)
                label((x0 + x1) / 2 + 20, (y0 + y1) / 2 + 14, '2 места', 16)
        elif style == 'bed_vertical':
            rect([x0 + 12, y0 + 8, x1 - 12, y0 + 38], '#e6e7e1')
        elif style == 'tub':
            rect([x0 + 12, y0 + 12, x1 - 12, y1 - 12], '#d0e1df', '#6a918a')
        elif style in ('table', 'counter', 'hearth') and (x1 - x0) > 60:
            value = 'Стол' if style == 'table' else 'Стойка' if style == 'counter' else 'Очаг'
            label((x0 + x1) / 2, (y0 + y1) / 2 + 12, value, 15)
    for d in row['doors']:
        c.line([p(*d['hinge']), p(*d['closed'])], COLORS['public'], 8)
        c.line([p(*d['hinge']), p(*d['closed'])], '#9c9282', 1, True)
        c.line([p(*d['hinge']), p(*d['open'])], '#6b5138', 10)
        h = np.array(d['hinge'])
        a = np.array(d['closed']) - h
        b = np.array(d['open']) - h
        angle = math.atan2(a[1], a[0])
        delta = math.atan2(float(a[0] * b[1] - a[1] * b[0]), float(a @ b))
        arc = [h + np.linalg.norm(a) * np.array([math.cos(angle + t * delta), math.sin(angle + t * delta)]) for t in np.linspace(0, 1, 24)]
        for left, right in zip(arc, arc[1:]):
            c.line([p(*left), p(*right)], '#9c9282', 1)
    if row['title'].startswith('Первый'):
        door_x = row.get('streetDoorX', -128)
        c.line([p(door_x, -64), p(door_x, 64)], COLORS['public'], 9)
        c.line([p(door_x - 82, 0), p(door_x + 38, 0)], GREEN, 4)
        label(-280, -35, 'С улицы', 18, GREEN)
    if row['title'].startswith('Второй'):
        c.line([p(192, 128), p(320, 128)], COLORS['public'], 9)
        c.line([p(256, 55), p(256, 165)], GREEN, 4)
        label(260, 45, 'С наружной площадки', 18, GREEN)
    for x, y, value in row['labels']:
        label(x, y, value)
    if row['level'] == -251:
        for a, b in outer_edges(row.get('projectedMain', MAIN)):
            c.line([p(*a), p(*b)], RUST, 2, True)
    for n in range(max(col for col, _ in row['cells']) + 1):
        c.text(*p((X[n] + X[n + 1]) / 2, 980), 'АБВГД'[n], 20, True, MUTED, 'middle')
    for n in range(max(r for _, r in row['cells']) + 1):
        c.text(*p(-430, (Y[n] + Y[n + 1]) / 2), str(n + 1), 20, True, MUTED, 'middle')
    c.line([(1000, 160), (950, 160)], INK, 3)
    c.text(940, 145, 'С', 20, True, anchor='end')
    c.line([(90, 940), (90 + 256 * scale, 940)], INK, 3)
    c.text(90, 952, '256 игровых единиц', 18, color=MUTED)
    for n, line in enumerate(row['notes']):
        c.text(90, 1000 + n * 29, line, 21)
    if row['level'] == -251:
        note = row.get('footprintNote', 'Штриховой контур — корпус сверху. Зал справа заглублён в склон.')
        c.text(90, 1120, note, 19, color=RUST)
    c.save(target)


def exterior(survey, target):
    c = Canvas(1500, 1240)
    c.text(35, 20, 'Наружный корпус и предлагаемая пристройка', 32, True)
    c.text(35, 68, 'Привязка к нижнему входу · вид сверху · серый контур — действующий корпус', 20, color=MUTED)
    c.text(35, 102, 'Терракотовый — граница модулей предлагаемого интерьера', 18, color=RUST)
    scale, ox, oy = .65, 345, 155
    def p(x, y):
        return ox + x * scale, oy + (1000 - y) * scale
    for z in (85, 341):
        for line in survey['shellSections'][str(z)]:
            c.line([p(*point[:2]) for point in line], '#9b9c96', 2)
    for a, b in outer_edges(MAIN):
        c.line([p(*a), p(*b)], RUST, 4)
    c.line([p(-384, 640), p(384, 640)], RUST, 2, True)
    c.text(*p(0, 810), 'Новый задний ряд', 23, True, RUST, 'middle')
    c.text(*p(0, 760), 'Комнаты сверху, служебная часть ниже', 17, color=RUST, anchor='middle')
    c.text(*p(0, 570), 'Основной корпус', 23, True, MUTED, 'middle')
    c.text(*p(0, 525), 'Новая кровля над жилым этажом', 18, color=MUTED, anchor='middle')
    c.line([p(-128, 0), p(-230, 0)], GREEN, 4)
    c.text(*p(-245, 25), 'Нижний вход', 18, color=GREEN, anchor='end')
    measurements = survey['measurements']
    current = measurements['doors']['0x8021']['streetCentreLocal'][:2]
    c.line([p(*current), p(256, 128)], GREEN, 3, True)
    c.text(*p(450, 200), 'Верхний портал', 20, True)
    c.text(*p(450, 150), 'Стыковка с площадкой', 18)
    c.text(*p(450, 105), 'по новому плану', 18)
    c.line([p(260, 896), p(260, 960)], '#77564c', 7)
    c.text(*p(450, 970), 'Дымоход кухни', 19)
    c.text(930, 180, 'Разрез вдоль склона', 23, True)
    c.text(930, 220, 'Через середину здания', 17, color=MUTED)
    def profile_point(y, z):
        return 930 + (y + 128) * .43, 820 - (z + 251) * .57
    profile = survey['centreProfile']
    for key, color in [('ground', '#8a8d70'), ('roof', '#999c99')]:
        for n in range(len(profile['y']) - 1):
            a, b = profile[key][n:n + 2]
            if a is not None and b is not None:
                c.line([profile_point(profile['y'][n], a), profile_point(profile['y'][n + 1], b)], color, 3)
    for z, y0, y1 in [(-251, -128, 640), (5, -128, 896), (261, 128, 896)]:
        c.line([profile_point(y0, z), profile_point(y1, z)], GREEN, 2)
    c.line([profile_point(128, 539), profile_point(896, 539)], RUST, 4)
    c.line([profile_point(896, 5), profile_point(896, 539)], RUST, 3)
    c.text(930, 290, 'Новая кровля показана схематично', 16, color=RUST)
    c.text(930, 860, 'Серый — текущая кровля', 17, color=MUTED)
    c.text(930, 890, 'Зелёный — уровни полов', 17, color=GREEN)
    c.text(930, 920, 'Оливковый — поверхность склона', 17, color='#767b5d')
    notes = ['Для этого варианта требуется переделка экстерьера.',
             'Задний ряд добавляет один модуль — 256 единиц.',
             'Кровля должна закрыть новые комнаты и потолок верхнего этажа.',
             'Пристройка входит в склон; публичные входы остаются на прежних уровнях.',
             'Верхний портал и наружную площадку нужно состыковать с новой сеткой.',
             'От задней границы плана до соседнего корпуса — примерно 350 единиц.',
             'А4 также требует совместной примерки цоколя и исходного крыльца.']
    for i, note in enumerate(notes):
        c.text(45, 1020 + i * 31, note, 20, color=INK if i == 0 else MUTED)
    c.save(target)


def lower_volume(envelope, target):
    c = Canvas(1500, 1260)
    c.text(40, 24, 'Нижний этаж, наружные стены и склон', 32, True)
    c.text(40, 74, 'Надземный корпус и подземное крыло · 27 ноября 2026 · замеры рельефа', 20, color=MUTED)
    scale = .51
    def p(x, y):
        return 75 + (x + 384) * scale, 145 + (896 - y) * scale
    for col, row in LOWER:
        cell_name = 'АБВГД'[col] + str(row + 1)
        bounds = [X[col], Y[row + 1], X[col + 1], Y[row]]
        color = '#e4e3dd'
        if col >= 3:
            color = '#d6e5d1'
        if cell_name == 'А4':
            color = '#edcbbb'
        c.rect((*p(bounds[0], bounds[3]), *p(bounds[2], bounds[1])), color, '#b5b8b0')
        cx, cy = p((bounds[0] + bounds[2]) / 2, (bounds[1] + bounds[3]) / 2)
        c.text(cx, cy - 26, cell_name, 20, True, anchor='middle')
        if col >= 3:
            cover = envelope['perCell'][cell_name]['coverAboveZ5Min']
            c.text(cx, cy + 5, f'грунт ≥ {cover:.0f}', 17, color=GREEN, anchor='middle')
    for a, b in outer_edges(LOWER):
        c.line([p(*a), p(*b)], GREEN, 3)
    for a, b in outer_edges(MAIN):
        c.line([p(*a), p(*b)], RUST, 4, True)
    for edge in envelope['entrySteps']['projectedBoundary']:
        c.line([p(*point[:2]) for point in edge], '#6f6e66', 1)
    c.text(*p(-256, -165), 'А4 — цоколь и крыльцо', 18, True, RUST, 'middle')
    c.text(75, 730, 'Штриховой контур — надземный корпус проекта.', 20, color=RUST)
    c.text(75, 770, 'Зелёные клетки — подземное крыло за его стенами.', 20, color=GREEN)
    c.text(75, 810, 'В А4 серым показана исходная наружная лестница.', 19, color=MUTED)
    c.text(75, 850, 'Числа — минимум грунта над перекрытием Z +5.', 19, color=MUTED)

    c.text(860, 145, 'Поперечный разрез через зал', 23, True)
    c.text(860, 186, 'Схема объёмов на линии Y 256', 18, color=MUTED)
    def q(x, z):
        return 860 + (x + 384) * .43, 760 - (z + 251) * .46
    def volume(bounds, fill, stroke):
        x0, z0, x1, z1 = bounds
        c.rect((*q(x0, z1), *q(x1, z0)), fill, stroke, 2)
    volume([-384, -251, 896, 5], '#e4e3dd', GREEN)
    volume([384, -251, 896, 5], '#d6e5d1', GREEN)
    volume([-384, 5, 384, 539], '#eee4cc', RUST)
    c.line([q(-384, 261), q(384, 261)], RUST, 2)
    c.text(*q(0, 450), 'Жилые этажи', 18, anchor='middle')
    c.text(*q(640, -80), 'Подземный зал', 18, color=GREEN, anchor='middle')
    profile = envelope['crossHallProfile']['points']
    for left, right in zip(profile, profile[1:]):
        c.line([q(*left), q(*right)], '#7a8062', 4)
    c.text(860, 810, 'Оливковый — поверхность склона.', 19, color='#747a5e')
    c.text(860, 850, 'Пол подвала Z −251, перекрытие до Z +5.', 18, color=MUTED)

    notes = [
        'Семь из пятнадцати модулей нижнего этажа выходят за надземный контур.',
        'Г1–Д3 заглублены. Номинальный минимум грунта над перекрытием — 184 ед.',
        'А4 выступает над землёй примерно на 51–52 ед. и требует наружного объёма.',
        'Цоколь А4 нужно проектировать вместе с крыльцом. Плита на Z +5 перекроет часть ступеней.',
        'Точная конструкция цоколя, ступени и их коллизии остаются UNTESTED.',
    ]
    for n, note in enumerate(notes):
        c.text(45, 1000 + n * 38, note, 21, color=INK if n < 3 else MUTED)
    c.save(target)


def entry_extension(target):
    c = Canvas(1500, 1100)
    c.text(40, 24, 'Южная стена · одна ячейка у нижнего входа', 31, True)
    c.text(40, 73, 'Исторический вариант А4 · отозван после уточнения пользователя', 20, color=RUST)
    scale = .50
    def p(x, y):
        return 80 + (x + 640) * scale, 150 + (896 - y) * scale
    for col, row in LOWER:
        bounds = [X[col], Y[row + 1], X[col + 1], Y[row]]
        fill = '#dce7d8' if col >= 3 else '#e7e5dd'
        c.rect((*p(bounds[0], bounds[3]), *p(bounds[2], bounds[1])), fill, '#c8c9c0')
    c.rect((*p(-384, 128), *p(-128, -128)), '#c9dce6', '#4c7e94', 3)
    for a, b in outer_edges(MAIN):
        c.line([p(*a), p(*b)], RUST, 2, True)
    for a, b in outer_edges(ENTRY_EXTENSION):
        c.line([p(*a), p(*b)], '#4c7e94', 4)
    for col in range(5):
        c.text(*p((X[col] + X[col + 1]) / 2, 970), 'АБВГД'[col], 20, True, MUTED, 'middle')
    for row in range(4):
        c.text(*p(-430, (Y[row] + Y[row + 1]) / 2), str(row + 1), 20, True, MUTED, 'middle')
    c.text(*p(640, 530), 'Подземное крыло\nпод склоном', 21, color=GREEN, anchor='middle')
    c.text(*p(0, 530), 'Корпус прежнего\nварианта', 21, anchor='middle')
    c.text(*p(-256, 110), 'Прихожая\nА4 · 256 × 256', 17, True, '#345d70', 'middle')
    for door_x, color in [(-128, RUST), (-384, '#345d70')]:
        c.line([p(door_x, -64), p(door_x, 64)], color, 5)
    c.line([p(-128, 0), p(-384, 0)], '#345d70', 3)
    c.line([p(-364, 12), p(-384, 0), p(-364, -12)], '#345d70', 3)
    c.text(*p(-256, -40), 'вход ← 256 ед.', 17, color='#345d70', anchor='middle')
    for a, b in [((-279, -100), (-171, 100)), ((-535, -100), (-427, 100))]:
        color = '#9b9d95' if a[0] == -279 else '#345d70'
        c.line([p(*a), p(b[0], a[1]), p(*b), p(a[0], b[1]), p(*a)], color, 2,
               dash=a[0] == -279)
    c.text(*p(-510, 120), 'Крыльцо', 17, color='#345d70', anchor='middle')
    c.text(970, 155, 'Что даёт эта ячейка', 24, True)
    notes = ['Прихожая на первом этаже.',
             'Наружные стены над нижним проходом А4.',
             'Одноэтажный объём над подвалом.',
             'Нижняя дверь и крыльцо сдвигаются на 256 ед.',
             'В бывшем входе — внутренний проход.',
             'Между крыльцом и соседним корпусом',
             'сохраняется расчётный промежуток.',
             'Задний ряд прежнего варианта учтён',
             'в показанном контуре.']
    for n, note in enumerate(notes):
        c.text(970, 212 + n * 40, note, 18, color=MUTED)
    c.text(60, 760, 'Синий контур — корпус с добавленной А4. Штриховой — предыдущий вариант.', 22, color='#345d70')
    c.text(60, 805, 'Зал Г1–Д3 сохраняет расчётное заглубление в склон.', 22, color=GREEN)
    c.text(60, 850, 'В сторону зала один модуль перекрыл бы три из шести подземных ячеек.', 20, color=MUTED)
    c.text(60, 895, 'Расширение к А4 закрывает выявленный выступ у входа.', 21)
    c.text(60, 965, 'PROPOSED · точная стыковка фасада, дверей, крыльца и коллизий — UNTESTED.', 20, color=MUTED)
    c.save(target)


def hall_side_extension(envelope, target):
    c = Canvas(1500, 1160)
    c.text(40, 24, 'Южная стена · расширение в сторону подземного зала', 30, True)
    c.text(40, 73, 'Один модуль в ширину · 256 × 768 ед. · 27 ноября 2026', 20, color=MUTED)
    scale = .54
    def p(x, y):
        return 85 + (x + 384) * scale, 150 + (896 - y) * scale
    for col, row in LOWER | MAIN:
        bounds = [X[col], Y[row + 1], X[col + 1], Y[row]]
        fill = '#ece8de'
        if col == 4:
            fill = '#dce7d8'
        if (col, row) in HALL_SIDE_BAYS:
            fill = '#bfd9e4'
        if (col, row) == (0, 3):
            fill = '#edcbbb'
        c.rect((*p(bounds[0], bounds[3]), *p(bounds[2], bounds[1])), fill, '#c3c6bd')
    for a, b in outer_edges(MAIN):
        c.line([p(*a), p(*b)], RUST, 3, True)
    for a, b in outer_edges(HALL_SIDE_EXTENSION):
        c.line([p(*a), p(*b)], '#3e7d96', 4)
    for row in range(3):
        y = (Y[row] + Y[row + 1]) / 2
        c.text(*p(512, y + 40), 'Г' + str(row + 1), 22, True, '#345e70', 'middle')
        c.text(*p(512, y - 15), 'Пристройка', 17, color='#345e70', anchor='middle')
        c.text(*p(768, y + 40), 'Д' + str(row + 1), 22, True, GREEN, 'middle')
        c.text(*p(768, y - 15), 'Под склоном', 17, color=GREEN, anchor='middle')
    c.text(*p(0, 540), 'Контур прежнего\nварианта', 22, anchor='middle')
    c.text(*p(-256, 20), 'А4', 22, True, RUST, 'middle')
    for col in range(5):
        if col == 3:
            continue
        c.text(*p((X[col] + X[col + 1]) / 2, 965), 'АБВГД'[col], 21, True, MUTED, 'middle')
    for row in range(4):
        c.text(*p(-440, (Y[row] + Y[row + 1]) / 2), str(row + 1), 21, True, MUTED, 'middle')
    c.line([p(384, 920), p(640, 920)], '#3e7d96', 3)
    c.text(*p(512, 970), '+256 ед.', 18, True, '#345e70', 'middle')
    c.text(890, 160, 'Расширение вправо по плану', 23, True)
    notes = ['Новый ряд Г1–Г3 входит в наружный корпус.',
             'Три нижних модуля оказываются под ним.',
             'Д1–Д3 продолжаются дальше под склоном.',
             'Полностью перекрыть зал по ширине',
             'можно расширением на два модуля.',
             'Задний ряд из прежнего плана учтён',
             'в показанном контуре.']
    for n, note in enumerate(notes):
        c.text(890, 215 + n * 38, note, 19, color=MUTED)
    c.text(890, 550, 'Посадка в склон', 23, True)
    ground_min = min(envelope['perCell']['Г' + str(row)]['groundMin'] for row in range(1, 4))
    ground_max = max(envelope['perCell']['Г' + str(row)]['groundMax'] for row in range(1, 4))
    c.text(890, 600, f'Грунт в ряду Г — от {ground_min:.0f} до {ground_max:.0f} ед.', 18, color=MUTED)
    c.text(890, 638, 'Часть бокового объёма будет заглублена.', 18, color=MUTED)
    c.text(890, 676, 'Высота крыши и видимая часть фасада', 18, color=MUTED)
    c.text(890, 714, 'требуют объёмной примерки.', 18, color=MUTED)
    c.text(55, 805, 'Синий — предлагаемый корпус. Штриховой — прежний контур.', 22, color='#345e70')
    c.text(55, 855, 'Это расширение на одну ячейку в ширину вдоль трёх ячеек зала.', 22)
    c.text(55, 905, 'А4 остаётся отдельным узлом цоколя и крыльца.', 21, color=RUST)
    c.text(55, 985, 'PROPOSED · высота боковой части и размещение помещений требуют примерки.', 20, color=MUTED)
    c.text(55, 1025, 'UNTESTED · фасад, кровля, сопряжение с рельефом и коллизии.', 20, color=MUTED)
    c.save(target)


def compact_footprint(target):
    c = Canvas(1500, 1080)
    c.text(40, 24, 'Нижний этаж · использование площади под корпусом', 30, True)
    c.text(40, 73, '27 ноября 2026 · модуль 256 × 256', 20, color=MUTED)
    scale = .53
    def p(x, y):
        return 85 + (x + 384) * scale, 150 + (896 - y) * scale
    for col, row in COMPACT_LOWER:
        bounds = [X[col], Y[row + 1], X[col + 1], Y[row]]
        fill = '#e7e5dd'
        if col < 2 and row < 2:
            fill = '#eee4cc'
        if col == 2 and row >= 2:
            fill = '#d9e9e8'
        c.rect((*p(bounds[0], bounds[3]), *p(bounds[2], bounds[1])), fill, '#c7c7bd')
    for a, b in outer_edges(LOWER):
        c.line([p(*a), p(*b)], '#aaada5', 2, True)
    for a, b in outer_edges(COMPACT_LOWER):
        c.line([p(*a), p(*b)], '#3e7d96', 4)
    for a, b in outer_edges(MAIN):
        c.line([p(*a), p(*b)], RUST, 2, True)
    for col in range(3):
        c.text(*p((X[col] + X[col + 1]) / 2, 965), 'АБВ'[col], 21, True, MUTED, 'middle')
    for row in range(4):
        c.text(*p(-440, (Y[row] + Y[row + 1]) / 2), str(row + 1), 21, True, MUTED, 'middle')
    c.text(*p(-128, 690), 'Основной зал', 24, True, anchor='middle')
    c.text(*p(256, 690), 'Кухня', 22, True, anchor='middle')
    c.text(*p(256, 165), 'Купальня', 21, True, anchor='middle')
    c.text(*p(640, 520), 'Прежнее\nподземное\nкрыло', 21, color='#858b81', anchor='middle')
    c.text(*p(-256, 270), 'Л1', 22, True, anchor='middle')
    c.text(*p(-256, 0), 'А4', 22, True, RUST, 'middle')
    c.text(900, 170, 'Площадь нижнего этажа', 23, True)
    c.text(900, 225, '12 модулей в новом варианте.', 21)
    c.text(900, 270, '15 модулей в предыдущем.', 21, color=MUTED)
    notes = ['Зал — А1–Б2.', 'Кухня со стойкой — В1–В2.',
             'Купальня — В3–В4.', 'Лестница — полный модуль А3.',
             'Общий путь — А4, Б4 и Б3.']
    for n, note in enumerate(notes):
        c.text(900, 365 + n * 43, note, 21, color=MUTED)
    c.text(55, 785, 'Синий — новый нижний этаж. Серый пунктир — прежнее крыло.', 22, color='#345e70')
    c.text(55, 835, 'Терракотовый пунктир — намеченный надземный корпус.', 22, color=RUST)
    c.text(55, 905, 'А4 требует совместной примерки цоколя и крыльца.', 21)
    c.text(55, 955, 'TESTED — плоские подходы и размах двери. UNTESTED — конструкция и проход в игре.', 19, color=MUTED)
    c.save(target)


def revised_footprints(target):
    c = Canvas(1500, 1100)
    c.text(40, 24, 'Южная стена · контуры и размеры комнат', 31, True)
    c.text(40, 73, '27 ноября 2026 · общий модуль 256 × 256', 20, color=MUTED)
    scale = .55
    def p(x, y):
        return 85 + (x + 384) * scale, 160 + (896 - y) * scale
    for col, row in WIDE_LOWER:
        c.rect((*p(X[col], Y[row]), *p(X[col + 1], Y[row + 1])), '#e8e8df', '#c5c8bf')
    for cells, color, width, dash in [(WIDE_LOWER, '#3e7d96', 5, False),
                                      (WIDE_MAIN, RUST, 4, False),
                                      (WIDE_UPPER, '#7b6696', 3, True)]:
        for a, b in outer_edges(cells):
            c.line([p(*a), p(*b)], color, width, dash)
    for col in range(4):
        c.text(*p((X[col] + X[col + 1]) / 2, 965), 'АБВГ'[col], 21, True, MUTED, 'middle')
    for row in range(4):
        c.text(*p(-440, (Y[row] + Y[row + 1]) / 2), str(row + 1), 21, True, MUTED, 'middle')
    c.text(*p(512, 260), 'Подвал\nпод склоном', 18, color=GREEN, anchor='middle')
    c.text(*p(-256, 0), 'А4', 22, True, RUST, 'middle')
    c.text(810, 170, 'Размеры закрытых комнат', 24, True)
    labels = [('Хабаси', '1 × 2'), ('Кладовая', '1 × 1'),
              ('Отдельный номер', '1 × 2'), ('Общая спальня', '2 × 1'),
              ('Бакола', '2 × 1')]
    for n, (name, size) in enumerate(labels):
        c.text(810, 235 + n * 54, name, 22)
        c.text(1320, 235 + n * 54, size, 22, True, anchor='end')
    c.text(810, 570, 'Подвал — 16 модулей.', 22, color='#3e7d96')
    c.text(810, 615, 'Первый этаж — 13 модулей.', 22, color=RUST)
    c.text(810, 660, 'Второй этаж — 10 модулей.', 22, color='#7b6696')
    c.text(55, 820, 'Справа в подвал добавлен ряд Г1–Г4 шириной 256 ед.', 22)
    c.text(55, 865, 'Правое крыло первого этажа — Г1–Г2, верхнего — Г1.', 21)
    c.text(55, 910, 'А4 требует совместной примерки цоколя и крыльца.', 21, color=RUST)
    c.text(55, 990, 'UNTESTED · фасад, кровля и полная лестничная сборка в игре.', 20, color=MUTED)
    c.save(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--survey', type=Path, default=OUTPUT / 'survey.json')
    parser.add_argument('--output', type=Path, default=OUTPUT)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    survey = json.loads(args.survey.read_text())
    envelope_path = args.survey.parent / 'lower-envelope.json'
    envelope = json.loads(envelope_path.read_text())
    assert envelope['lowerCells'] == len(LOWER)
    assert envelope['mainCells'] == len(MAIN)
    assert envelope['outsideProposedMainCells'] == len(LOWER - MAIN)
    for col, row in LOWER:
        name = 'АБВГД'[col] + str(row + 1)
        assert envelope['perCell'][name]['bounds'] == [X[col], Y[row + 1], X[col + 1], Y[row]]
        if col >= 3:
            assert envelope['perCell'][name]['coverAboveZ5Min'] > 0
    plans = rooms()
    checked = {key: check_plan(row) for key, row in plans.items()}
    for key, result in checked.items():
        print(key, result)
        draw_floor(plans[key], args.output / key)
    compact = compact_lower_plan()
    assert COMPACT_LOWER - MAIN == {(0, 3)}
    compact_check = check_plan(compact)
    print('compact_lower', compact_check)
    draw_floor(compact, args.output / 'compact-lower')
    compact_footprint(args.output / 'compact-footprint')
    revised = revised_floor_plans()
    revised_checks = {}
    assert WIDE_UPPER <= WIDE_MAIN <= WIDE_LOWER
    for key, row in revised.items():
        revised_checks[key] = check_plan(row)
        print('revised_' + key, revised_checks[key])
        draw_floor(row, args.output / ('revised-' + key))
    bedroom_sizes = [[(b[2] - b[0]) / 256, (b[3] - b[1]) / 256]
                     for b, _ in revised['upper']['rooms']]
    assert all(x * y >= 2 for x, y in bedroom_sizes)
    habasi_bounds, stock_bounds = [bounds for bounds, _ in revised['main']['rooms']]
    assert (habasi_bounds[2] - habasi_bounds[0]) * (habasi_bounds[3] - habasi_bounds[1]) == 2 * 256**2
    assert (stock_bounds[2] - stock_bounds[0]) * (stock_bounds[3] - stock_bounds[1]) == 256**2
    revised_footprints(args.output / 'revised-footprints')
    expanded = dict(plans['main'])
    expanded.update(cells=ENTRY_EXTENSION, entry=(-344, 0), streetDoorX=-384,
                    partitions=[((-128, -128), (-128, -64)), ((-128, 64), (-128, 128))])
    expanded['furniture'] = [f for f in expanded['furniture'] if f['name'] != 'Скамья у входа']
    expanded['furniture'].append(furniture('Скамья у входа', box(-362, 80, 165.1, 32.7), 'bench'))
    expanded['labels'] = [label for label in expanded['labels'] if label[2] != 'Вход и ожидание']
    expanded['labels'].extend([(-256, 60, 'Прихожая'), (185, -20, 'Общий проход')])
    expanded['notes'] = ['Исторический вариант А4 · отозван.',
                         'Прихожая стоит над нижней площадкой.',
                         'Нижняя дверь и крыльцо сдвигаются на 256 ед.',
                         'Прежний дверной проём становится внутренним.']
    entry_check = check_plan(expanded)
    assert entry_check['passed'], entry_check
    draw_floor(expanded, args.output / 'entry-extension-main')
    entry_extension(args.output / 'entry-extension')
    assert len(HALL_SIDE_BAYS) == 3
    assert len(LOWER - HALL_SIDE_EXTENSION) == 4
    hall_side_extension(envelope, args.output / 'hall-side-extension')
    exterior(survey, args.output / 'exterior')
    lower_volume(envelope, args.output / 'lower-volume')
    overview = Image.new('RGB', (2200, 2300), PAPER)
    for key, xy in [('lower', (0, 0)), ('main', (1100, 0)), ('upper', (0, 1150))]:
        overview.paste(Image.open(args.output / (key + '.png')), xy)
    image = Image.open(args.output / 'lower-volume.png')
    image.thumbnail((1100, 1150), Image.Resampling.LANCZOS)
    overview.paste(image, (1100, 1250))
    overview.save(args.output / 'all-floors.png')
    overview.paste(Image.open(args.output / 'compact-lower.png'), (0, 0))
    overview.paste(Image.new('RGB', (1100, 1150), PAPER), (1100, 1150))
    compact_map = Image.open(args.output / 'compact-footprint.png')
    compact_map.thumbnail((1100, 1150), Image.Resampling.LANCZOS)
    overview.paste(compact_map, (1100, 1250))
    overview.save(args.output / 'compact-all-floors.png')
    overview = Image.new('RGB', (2200, 2300), PAPER)
    for key, xy in [('lower', (0, 0)), ('main', (1100, 0)), ('upper', (0, 1150))]:
        overview.paste(Image.open(args.output / ('revised-' + key + '.png')), xy)
    footprint = Image.open(args.output / 'revised-footprints.png')
    footprint.thumbnail((1100, 1150), Image.Resampling.LANCZOS)
    overview.paste(footprint, (1100, 1250))
    overview.save(args.output / 'revised-all-floors.png')
    serializable = {key: {**row, 'cells': sorted(row['cells'])} for key, row in plans.items()}
    receipt = {'status': 'PROPOSED', 'date': '2026-11-25', 'revised': '2026-11-27',
               'activeStudy': 'revisedFloors',
               'plansScope': 'Historical baseline. Current three-floor draft is revisedFloors.plans.',
               'plans': serializable,
               'checks': checked, 'nativeStairBays': [256, 256],
               'guestBeds': 4, 'ownerBeds': 1, 'guestRooms': 2,
               'guestDormitory': 'one native two-tier bunk plus one single bed',
               'newMainAndUpperBays': 3, 'newLowerBathBays': 2,
               'exteriorChangeRequired': True, 'lowerEnvelopeSurvey': envelope_path.name,
               'lowerEnvelopeCalculatedCoverMinimum': min(
                   data['coverAboveZ5Min'] for name, data in envelope['perCell'].items()
                   if name.startswith(('Г', 'Д'))),
               'entryPlinthAndPorch': 'KNOWN ISSUE / joint volume and stair fitting required at A4',
               'entryExtensionProposal': {'status': 'WITHDRAWN / user meant the underground hall wing',
                                          'newBay': 'A4', 'size': [256, 256],
                                          'storeysAddedAboveLower': 1, 'mainCells': len(ENTRY_EXTENSION),
                                          'lowerEntranceTranslation': [-256, 0, 0],
                                          'retainsPreviousRearRow': True, 'paperChecks': entry_check},
               'hallSideExtensionProposal': {'status': 'PREVIOUS OPTION', 'direction': 'local +X',
                                             'width': 256, 'length': 768,
                                             'bays': ['Г1', 'Г2', 'Г3'],
                                             'mainFootprintBays': len(HALL_SIDE_EXTENSION),
                                             'remainingBuriedHallBays': ['Д1', 'Д2', 'Д3'],
                                             'retainsPreviousRearRow': True,
                                             'roofHeightAndRoomAllocation': 'pending massing study'},
               'compactLowerProposal': {'status': 'PREVIOUS OPTION', 'activeStudy': False,
                                         'plan': {**compact, 'cells': sorted(COMPACT_LOWER)},
                                         'cells': sorted(COMPACT_LOWER),
                                         'mainHallBays': ['А1', 'А2', 'Б1', 'Б2'],
                                         'kitchenBays': ['В1', 'В2'], 'bathBays': ['В3', 'В4'],
                                         'paperChecks': compact_check,
                                         'exposedEntryBay': 'А4 / plinth and porch fitting pending'},
               'revisedFloors': {'status': 'PROPOSED',
                                 'plans': {key: {**row, 'cells': sorted(row['cells'])}
                                           for key, row in revised.items()},
                                 'checks': revised_checks, 'bedroomSizes': bedroom_sizes,
                                 'habasiModules': [1, 2], 'stockModules': [1, 1],
                                 'footprintModules': {'lower': 16, 'main': 13, 'upper': 10}},
               'limits': ['2D approach checks only; native 3D navigation and door use UNTESTED',
                          'Upper/lower bunk use, supports and all stair seams UNTESTED',
                          'Exterior door registration uses the lower door; upper mismatch about 108 units',
                          'Exact portal, wall/roof thickness and LAND junctions need implementation fitting'],
               'surveyFile': args.survey.name}
    (args.output / 'plan.json').write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + '\n')
    assert all(result['passed'] for result in checked.values()), 'See blocked goals above'
    assert compact_check['passed'], compact_check
    assert all(result['passed'] for result in revised_checks.values()), revised_checks


if __name__ == '__main__':
    main()
