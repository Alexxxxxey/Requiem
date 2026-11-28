"""Render the current Fighters Guild rooms from the existing builder and addon.

The room grid, partition openings/doors and flight bays come from the guild
builder; selected furniture footprints come from the actual installed meshes.
This is an orientation/room-role drawing, not a navigation acceptance test.
Requires the same NumPy/Pillow environment as the placement tools.
"""
import argparse
from html import escape
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
import numpy as np

import requiem_cities_fighters_guild as guild
from requiem_cities_mages_guild import X, Y, Z, floor_edges
from test_requiem_cities_placements import Scene, hull

INK = '#26313d'
MUTED = '#596979'
COLORS = {'T': '#e6ead4', 'H': '#e0ebed', 'E': '#eee0d5',
          'D': '#f3e8c9', 'S': '#dfdfed', 'P': '#e1e9d7',
          'O': '#dbe7e3', 'R': '#f3e8c9'}
SCALE = .375


class Canvas:
    """Emit SVG and a matching supersampled PNG without a browser renderer."""
    def __init__(self, width, height):
        self.width, self.height = width, height
        self.image = Image.new('RGB', (width*2, height*2), '#f4f3ef')
        self.draw = ImageDraw.Draw(self.image)
        self.svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" '
                    f'height="{height}" viewBox="0 0 {width} {height}">',
                    '<rect width="100%" height="100%" fill="#f4f3ef"/>']

    def line(self, points, color=INK, width=2, dash=False):
        pts = [(x*2, y*2) for x, y in points]
        if dash:
            a, b = np.array(pts[0]), np.array(pts[-1])
            length = np.linalg.norm(b-a)
            for t in np.arange(0, length, 12):
                self.draw.line([tuple(a+(b-a)*t/length),
                                tuple(a+(b-a)*min(t+7, length)/length)],
                               fill=color, width=width*2)
        else:
            self.draw.line(pts, fill=color, width=width*2, joint='curve')
        attr = ' stroke-dasharray="4 3"' if dash else ''
        self.svg.append(f'<polyline points="{" ".join(f"{x},{y}" for x,y in points)}" '
                        f'fill="none" stroke="{color}" stroke-width="{width}"{attr}/>')

    def rect(self, box, fill, stroke=None, width=1, radius=0):
        x, y, x2, y2 = box
        self.draw.rounded_rectangle(tuple(v*2 for v in box), radius=radius*2,
                                    fill=fill, outline=stroke, width=width*2)
        self.svg.append(f'<rect x="{x}" y="{y}" width="{x2-x}" height="{y2-y}" '
                        f'rx="{radius}" fill="{fill}" stroke="{stroke or "none"}" '
                        f'stroke-width="{width}"/>')

    def polygon(self, points, fill, stroke):
        self.draw.polygon([(x*2, y*2) for x,y in points], fill=fill,
                          outline=stroke, width=2)
        self.svg.append(f'<polygon points="{" ".join(f"{x},{y}" for x,y in points)}" '
                        f'fill="{fill}" stroke="{stroke}" stroke-width="1"/>')

    def text(self, x, y, value, size=20, bold=False, color=INK, anchor='start'):
        font = ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial'
                                  + (' Bold.ttf' if bold else '.ttf'), size*2)
        for n, row in enumerate(value.split('\n')):
            top = y+n*size*1.25
            self.draw.text((x*2, top*2), row, font=font, fill=color,
                           anchor={'start':'lt','middle':'mt','end':'rt'}[anchor])
            self.svg.append(f'<text x="{x}" y="{top+size*.82}" text-anchor="{anchor}" '
                            f'font-family="Arial, sans-serif" font-size="{size}" '
                            f'font-weight="{700 if bold else 400}" fill="{color}">'
                            f'{escape(row)}</text>')

    def badge(self, x, y, number):
        self.draw.ellipse(((x-16)*2,(y-16)*2,(x+16)*2,(y+16)*2), fill=INK)
        self.svg.append(f'<circle cx="{x}" cy="{y}" r="16" fill="{INK}"/>')
        self.text(x,y-11,str(number),22,True,'#ffffff','middle')

    def save(self, path):
        path.with_suffix('.svg').write_text('\n'.join(self.svg+['</svg>']))
        self.image.resize((self.width, self.height), Image.Resampling.LANCZOS).save(
            path.with_suffix('.png'))


FURNITURE = (
    (0x5c566,0x5c567,0x900,0x901,0x902,0x3660,0x3661,0x903,0xddaf,0xddb1,0xddb2,0xdda2,0xdda5),
    (0x3600,0x916,0x908,0x90a,0x913,0x511c5,0x511c6,0x70561,
     0xddb9,0xddba,0xddbb,0xdde2,0x4bde3,0x4bde4,0x4bde5,0x3640,0x3641,0x3650,0x3651,0x3652),
    (0x919,0xddf1,0xddf2,0xddf5,0x922,0x924,0xddf4,0xdded,
     0x910,0x3610,0x5c594,0x5c5cf,0x3630,0x3631,0xddbc,0xddbd,0xddbe,0xddbf,0x4bde9,0x4bdea),
    (0x914,0xdde8,0xdd95,0xdd97,0xdd9c,0xddc7,0xddc8,0xddca,
     0xddcb,0xddc6,0xddc9,0x3605,0x5c595,0xddf6,0x3620,0x3621,0x3622),
)


def make_plan(scene, output):
    c = Canvas(1600, 1585)
    c.text(40,26,'ГИЛЬДИЯ ВОИНОВ · БАЛМОРА',34,True)
    c.text(40,73,'Текущая планировка · 25 ноября 2026 · все этажи в одной ориентации',21,color=MUTED)
    rooms = []

    def panel(col,row,title,sub):
        px,py=30+col*525,120+row*690
        c.rect((px,py,px+505,py+670),'#ffffff','#dedfdc',radius=18)
        c.text(px+22,py+22,title,27,True)
        c.text(px+22,py+59,sub,18,color=MUTED)
        return px,py

    for level,(title,sub) in enumerate((
        ('Подвал','Тренировочный уровень'),
        ('1-й этаж','Уровень входа с улицы'),
        ('2-й этаж','Общая столовая и отдых'),
        ('3-й этаж','Спальные помещения'),
    )):
        px,py=panel(level%3,level//3,title,sub)
        ox,oy=px+108,py+102
        def point(x,y):return ox+(x-168)*SCALE,oy+(832-y)*SCALE
        for r,row in enumerate(guild.FLOORS[level]):
            for col,room in enumerate(row):
                x,y,_=guild.world_point(X[col],Y[r],Z[level])
                a,b=point(x-128,y+128),point(x+128,y-128)
                c.rect((*a,*b),COLORS.get(room,'#e9edf1'))

        # Selected actual mesh footprints, not invented furniture positions.
        for i in FURNITURE[level]:
            if i not in scene.live:continue
            v=scene.verts(i)
            if not len(v):continue
            c.polygon([point(*p) for p in hull(v[:,:2])],'#d5c2a6','#9c8668')

        c.line([(ox,oy),(ox+288,oy),(ox+288,oy+384),
                (ox,oy+384),(ox,oy)],width=5)

        for axis,col,r,kind in floor_edges(level,guild.FLOORS,guild.OPEN,guild.DOORS):
            if kind=='open':continue
            horizontal=axis=='v'
            x=X[col]-(128 if horizontal else 0)
            y=Y[r]+(0 if horizontal else 128)
            wx,wy,_=guild.world_point(x,y,Z[level])
            dx,dy=(128,0) if horizontal else (0,128)
            a,b=point(wx-dx,wy-dy),point(wx+dx,wy+dy)
            if kind=='wall':c.line([a,b],width=5)
            else:
                a,b=np.array(a),np.array(b)
                c.line([a,a+(b-a)*.28],width=5)
                c.line([a+(b-a)*.72,b],width=5)
        # Draw each real leaf at its authored hinge and native +90-degree
        # open pose, including Hasphat's outward-hung bedroom door.
        floor=-379+level*256
        for i in scene.live:
            if scene.kind(i)!='DOOR' or 'DODT' in scene.live[i]:continue
            v=scene.verts(i)
            if abs(v[:,2].min()-floor)>4:continue
            pivot=np.array(scene.pose(i)[:2]);xy=v[:,:2]-pivot
            _,axes=np.linalg.eigh(xy.T@xy);axis=axes[:,-1]
            if xy.mean(0)@axis<0:axis=-axis
            delta=axis*(xy@axis).max()
            hinge=point(*pivot)
            arc=[point(*(pivot+np.array([[np.cos(t),np.sin(t)],
                                         [-np.sin(t),np.cos(t)]])@delta))
                 for t in np.linspace(0,np.pi/2,20)]
            c.line([hinge,arc[-1]],color='#74604b',width=2)
            c.line(arc,color='#aa9176',width=1)

        stairs={0:{'a':('А','↑ на 1-й')},
                1:{'a':('А','↓ в подвал'),'b':('Б','↑ на 2-й')},
                2:{'b':('Б','↓ на 1-й'),'c':('В','↑ на 3-й')},
                3:{'c':('В','↓ на 2-й')}}[level]
        for r,row in enumerate(guild.FLOORS[level]):
            for col,room in enumerate(row):
                if room not in stairs:continue
                x,y,_=guild.world_point(X[col],Y[r],Z[level]);sx,sy=point(x,y)
                for dy in (-33,-24,-15,-6,3,12,21,30):
                    c.line([(sx-32,sy+dy),(sx+32,sy+dy)],'#bdc8d0',1)
                letter,caption=stairs[room]
                c.rect((sx-41,sy-27,sx+41,sy+28),'#e9edf1',radius=5)
                c.text(sx,sy-25,letter,23,True,anchor='middle')
                c.text(sx,sy+6,caption,15,anchor='middle')
        if level==0:
            c.badge(*point(510,400),1)
            lines=[('1 · Тренировочный зал',True),
                   ('Два мата, манекены и стрельба.',False),
                   ('Посты Хасфата и Флении.',False),
                   ('Скрытого погреба и люков больше нет.',False)]
        elif level==1:
            ex,ey=point(168,192)
            c.line([(ex,ey-24),(ex,ey+24)],COLORS['H'],7)
            c.line([(ex-74,ey),(ex-5,ey)],'#4c7e83',3)
            c.line([(ex-16,ey-9),(ex-5,ey),(ex-16,ey+9)],'#4c7e83',3)
            c.text(ex-74,ey-30,'Вход',18,True,color='#4c7e83')
            c.badge(*point(565,455),2);c.badge(*point(550,650),3)
            for x,y,label in ((350,-155,'Стол Эйдис'),(760,-145,'Ремонт')):
                c.text(*point(x,y),label,16,True,anchor='middle')
            lines=[('2 · Приёмная и службы',True),
                   ('Стол Эйдис, ремонт и место ожидания.',False),
                   ('3 · Оружейная / склад 3×1',True),
                   ('Оружие и стрелы; мастерский замок.',False)]
        elif level==2:
            c.badge(*point(565,450),4)
            lines=[('4 · Столовая и отдых',True),
                   ('Один общий зал; отдельного кабинета нет.',False),
                   ('Общий стол на четыре места.',False),
                   ('Стол с едой у бочонка с водой.',False)]
        else:
            c.badge(*point(515,210),5)
            c.badge(*point(560,675),6);c.badge(*point(840,570),7)
            lines=[('5 · Общая спальня и умывальник',True),
                   ('4 места, личные сундуки и столики.',False),
                   ('6 · Спальня Эйдис 2×1',True),
                   ('7 · Комната Хасфата 2×1',True)]
        for n,(value,bold) in enumerate(lines):
            c.text(px+22,py+515+n*31,value,20,bold)
        rooms.append({'level':level,'grid':guild.FLOORS[level],
                      'roles':[v for v,b in lines if b]})

    px,py=panel(1,1,'Что изменилось','Собранная планировка · требуется осмотр')
    for y,title,text in [
        (118,'Без скрытого погреба','Оба люка и отдельная подземная\nкомната удалены.'),
        (227,'Эйдис принимает на 1-м этаже','Рабочий стол в приёмной;\nличная спальня наверху.'),
        (336,'Обычные запасы и личные вещи','Именной сундук — в комнате Хасфата.\nБочонок с водой — у стола с едой.'),
        (466,'Лестницы А / Б / В','Все три марша сохранены на местах.\nНовая мебель показана по моделям.'),
    ]:
        c.text(px+24,py+y,title,22,True)
        c.text(px+24,py+y+36,text,20,color=MUTED)
    c.text(px+24,py+588,'Крупная мебель — по фактическим\nкоординатам. Мелкие предметы опущены.',19,color=MUTED)

    px,py=panel(2,1,'Как читать схему','7 основных помещений + лестницы')
    c.line([(px+30,py+125),(px+90,py+125)],width=5)
    c.text(px+110,py+113,'Стена',21)
    c.line([(px+30,py+171),(px+48,py+171)],width=5)
    c.line([(px+72,py+171),(px+90,py+171)],width=5)
    c.text(px+110,py+159,'Проход / дверной проём',21)
    c.rect((px+30,py+203,px+90,py+233),'#e9edf1','#bdc8d0')
    c.text(px+110,py+207,'Лестничная ячейка',21)
    c.rect((px+30,py+251,px+90,py+281),'#d5c2a6','#9c8668')
    c.text(px+110,py+255,'Крупная мебель',21)
    c.text(px+24,py+310,'Лестницы связывают этажи:',22,True)
    for j,(label,note) in enumerate([
        ('А','Подвал ↔ 1-й этаж'),('Б','1-й ↔ 2-й этаж'),('В','2-й ↔ 3-й этаж')]):
        c.rect((px+25,py+356+j*53,px+68,py+394+j*53),'#e9edf1',radius=6)
        c.text(px+46,py+363+j*53,label,23,True,anchor='middle')
        c.text(px+86,py+365+j*53,note,22)
    c.text(px+24,py+538,'Службы на 1-м этаже — зоны\nодного зала. Эйдис и Хасфат\nимеют отдельные комнаты за дверями.',21)
    c.text(40,1517,'Стены, проёмы и мебель — по текущей сборке. Контуры упрощены; мелкие предметы не показаны.',19,color=MUTED)
    c.text(40,1547,'Роли отражают расстановку. Полные распорядки и маршруты жителей ещё требуют отдельной проверки.',19,color=MUTED)
    output.parent.mkdir(parents=True,exist_ok=True)
    c.save(output)
    output.with_suffix('.json').write_text(json.dumps({
        'cell':guild.GUILD,'date':'2026-11-25','source':'guild.FLOORS/OPEN/DOORS + addon mesh footprints',
        'orientation':'World X right, world Y up; not a geographic compass',
        'mainFloorBounds':[168,-192,936,832], 'rooms':rooms,
        'hiddenCellar':False,'privateRooms':{'Eydis':'2x1','Hasphat':'2x1'},
        'limitations':['Simplified wall contours; selected furniture only',
                       'Drawing is not proof of NPC routines or traversal'],
    },ensure_ascii=False,indent=2)+'\n')


def make_proposal(output):
    """Paper proposal only: no scene, addon, NPC or installed data mutations."""
    floors=(('TTT','TTa','TTT','TTT'),('OOO','bHa','HHH','HHH'),
            ('RRR','bRR','RRc','RRR'),('EEP','SSP','SSc','SSS'))
    colors={**COLORS,'O':'#dbe7e3','R':'#f3e8c9'}
    door_pairs=(set(), {frozenset(((0,1),(1,1)))},
                set(),
                {frozenset(((0,1),(1,1))),frozenset(((1,1),(1,2)))})
    stair_pairs=({frozenset(((0,2),(1,2)))},
                 {frozenset(((1,0),(2,0))),frozenset(((1,2),(2,2)))},
                 {frozenset(((0,0),(1,0))),frozenset(((1,2),(2,2)))},
                 {frozenset(((2,2),(3,2)))})
    # Keep the existing staircase bays in this proposal. Room boundaries,
    # their clearances and actual door swings still need implementation QA.
    for level,rows in enumerate(guild.FLOORS):
        for r,row in enumerate(rows):
            for col,code in enumerate(row):
                if code.islower():assert floors[level][3-col][r]==code
    assert sum(row.count('P')for row in floors[3])==2
    c=Canvas(1130,1615)
    c.text(30,24,'НОВАЯ ПЛАНИРОВКА · ВАРИАНТ',32,True)
    c.text(30,69,'Без скрытого погреба · Хасфат 2×1 · все спальни на третьем этаже',21,color=MUTED)
    notes=(
        ('Подвал','Тренировки',('Открытый тренировочный зал.',
          'Два мата, манекены и стрельба.', 'Люк и отдельный погреб убираем.')),
        ('1-й этаж','Посетители и снаряжение',('Приёмная и рабочий стол Эйдис.',
          'Вейн, Фасиль и выдача снаряжения.', 'За дверью — оружейная и склад 3×1.')),
        ('2-й этаж','Общий зал',('Единый зал: столовая и отдых.',
          'Большой стол, буфет и скамьи.', 'Отдельного кабинета и перегородки нет.')),
        ('3-й этаж','Жилой этаж',('Эйдис 2×1 · Хасфат 2×1.',
          'Общая спальня: 2 двухъярусные кровати.', 'Умывальники — в общей жилой зоне.')),
    )
    graph_report=[]
    for level,(title,sub,lines) in enumerate(notes):
        px,py=20+(level%2)*555,115+(level//2)*685
        c.rect((px,py,px+535,py+665),'#ffffff','#dedfdc',radius=18)
        c.text(px+24,py+23,title,28,True)
        c.text(px+24,py+63,sub,20,color=MUTED)
        ox,oy=px+122,py+105
        def p(x,y):return ox+x*96,oy+y*96
        for r,row in enumerate(floors[level]):
            for col,code in enumerate(row):
                c.rect((*p(col,r),*p(col+1,r+1)),colors.get(code,'#e9edf1'))
        for k in (1,2):c.line([p(k,0),p(k,4)],'#cbd0ca',1,True)
        for k in (1,2,3):c.line([p(0,k),p(3,k)],'#cbd0ca',1,True)
        c.line([p(0,0),p(3,0),p(3,4),p(0,4),p(0,0)],width=5)
        links={}
        for r,row in enumerate(floors[level]):
            for col,code in enumerate(row):
                here=(r,col);links.setdefault(here,[])
                for dr,dc in ((0,1),(1,0)):
                    rr,cc=r+dr,col+dc
                    if rr>=4 or cc>=3:continue
                    there=(rr,cc);pair=frozenset((here,there))
                    door=pair in door_pairs[level]
                    opened=code==floors[level][rr][cc] or pair in stair_pairs[level]
                    if door or opened:
                        links[here].append(there);links.setdefault(there,[]).append(here)
                    if opened:continue
                    a,b=(p(col+1,r),p(col+1,r+1))if dc else(p(col,r+1),p(col+1,r+1))
                    a,b=np.array(a),np.array(b)
                    if not door:c.line([a,b],width=5);continue
                    c.line([a,a+(b-a)*.28],width=5)
                    c.line([a+(b-a)*.72,b],width=5)
                    hinge=a+(b-a)*.28
                    # Door arcs here are symbols, not a native swing audit.
                    u=(b-a)*.44;v=np.array([u[1],-u[0]])
                    c.line([hinge,hinge+v],'#806d59',2)
                    c.line([hinge+u*np.cos(t)+v*np.sin(t)
                            for t in np.linspace(0,np.pi/2,14)],'#aa9176',1)
        seen=set();pending=[(0,0)]
        while pending:
            q=pending.pop()
            if q in seen:continue
            seen.add(q);pending+=links[q]
        assert len(seen)==12,(level,seen)
        graph_report.append({'level':level,'connectedCells':len(seen),'grid':floors[level]})
        def furn(box):c.rect((*p(*box[:2]),*p(*box[2:])), '#d5c2a6','#9c8668',1,4)
        def label(x,y,text,size=18):c.text(*p(x,y),text,size,True,anchor='middle')
        if level==0:
            furn((.15,.15,1.85,1.23));furn((.15,1.50,1.85,2.58))
            label(1, .55,'Маты');label(1,1.90,'Маты')
            label(1.5,2.82,'Тренировки',21)
            for x in (.55,1.4):
                a,b=p(x,3.48);c.rect((a-13,b-22,a+13,b+22),'#d5c2a6','#9c8668',1,10)
            label(2.55,3.38,'Мишень',16)
        elif level==1:
            for x in (.15,1.05,2):furn((x,.08,x+.75,.3))
            label(1.5,.5,'Оружейная / склад 3×1',19)
            label(1.5,2.13,'Приёмная',21)
            furn((.12,2.87,.9,3.15));label(.58,3.35,'Стол Эйдис',16)
            furn((2.15,3.2,2.86,3.55));label(2.5,2.82,'Ремонт',16)
            ex,ey=p(0,2.5)
            c.line([(ex,ey-24),(ex,ey+24)],colors['H'],7)
            c.line([(ex-73,ey),(ex-6,ey)],'#4c7e83',3)
            c.line([(ex-16,ey-9),(ex-6,ey),(ex-16,ey+9)],'#4c7e83',3)
            c.text(ex-75,ey-29,'Вход',18,True,color='#4c7e83')
        elif level==2:
            furn((1.2,.3,2.8,.8))
            for x in (1.42,2,2.58):
                furn((x-.12,.04,x+.12,.21));furn((x-.12,.9,x+.12,1.07))
            furn((.12,.08,.82,.30));label(1.75,1.43,'Столовая',20)
            furn((.1,2.05,.4,2.8))
            furn((.1,3.65,1.2,3.9));furn((1.9,3.07,2.9,3.3))
            label(1.2,3.1,'Отдых',20)
        else:
            furn((.12,.5,1.04,.92));furn((1.62,.08,1.92,.42))
            label(.85,.1,'Эйдис 2×1',19)
            furn((2.06,.08,2.46,1.0))
            furn((2.72,.14,2.95,.46));furn((2.72,.57,2.95,.89))
            furn((2.2,1.79,2.9,1.95));label(2.52,1.06,'Хасфат\n2×1',18)
            for y in (2.3,3.15):
                furn((.12,y,1.04,y+.35))
                c.line([p(.2,y+.17),p(.96,y+.17)],'#9c8668',1)
            furn((.12,1.15,.62,1.48));label(.56,1.65,'Умывание',14)
            label(1.54,2.09,'Общая\nспальня\n4 места',17)
        captions={0:{'a':('А','↑ на 1-й')},
                  1:{'a':('А','↓ в подвал'),'b':('Б','↑ на 2-й')},
                  2:{'b':('Б','↓ на 1-й'),'c':('В','↑ на 3-й')},
                  3:{'c':('В','↓ на 2-й')}}[level]
        for r,row in enumerate(floors[level]):
            for col,code in enumerate(row):
                if code not in captions:continue
                x,y=p(col+.5,r+.5)
                for d in (-33,-24,-15,15,24,33):c.line([(x-32,y+d),(x+32,y+d)],'#bdc8d0',1)
                letter,caption=captions[code]
                c.rect((x-41,y-25,x+41,y+27),'#e9edf1',radius=5)
                c.text(x,y-25,letter,23,True,anchor='middle')
                c.text(x,y+6,caption,15,anchor='middle')
        for n,text in enumerate(lines):c.text(px+24,py+518+n*34,text,20,bold=n==0)
    c.text(30,1517,'1 квадрат = стандартная секция. Хасфат 2×1 = 512×256; комната на схеме повёрнута.',19,color=MUTED)
    c.text(30,1547,'Эскиз: мебель условная. Двери и соединения показаны; коллизии и проходы ещё не проверены.',19,color=MUTED)
    c.text(30,1577,'Именные сундуки Хасфата — в его комнату. Исходные вещи и владельцы сохраняются.',19,color=MUTED)
    output.parent.mkdir(parents=True,exist_ok=True);c.save(output)
    output.with_suffix('.json').write_text(json.dumps({
        'status':'PROPOSAL / UNIMPLEMENTED / UNTESTED in OpenMW',
        'date':'2026-11-21','decidedUserConstraints':['No hidden cellar','Hasphat private room exactly two modules, 2x1',
                                                 'No dedicated Eydis office; move her worktable into another space'],
        'proposedEydisWorkplace':'Street-level reception; future daytime NPC post follows the worktable',
        'proposedFloors':graph_report,'stairBays':'Existing positions retained on paper',
        'paperChecks':['Every floor cell connected through open edges or indicated doors',
                       'Hasphat exactly two adjacent modules', 'Existing stair bay positions retained'],
        'notValidated':['Native complete stair assemblies and circulation','Furniture dimensions/intersections',
                        'Door swings/approaches','NPC routines','Native item rehoming'],
        'installedDataChanged':False,
    },ensure_ascii=False,indent=2)+'\n')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--plugin',type=Path,default=Path('optional/requiem_cities/Requiem_Cities.omwaddon'))
    p.add_argument('--cache',type=Path,default=Path('/tmp/fighters-plan-cache'))
    p.add_argument('--output',type=Path)
    p.add_argument('--proposal',action='store_true',help='Draw a paper proposal only; no scene/build/install')
    a=p.parse_args()
    if a.proposal:
        make_proposal(a.output or Path('docs/assets/fighters_layout_proposal_20261121/plan'))
    else:
        a.cache.mkdir(parents=True,exist_ok=True)
        make_plan(Scene(a.config,a.plugin,a.cache,cell=guild.GUILD),
                  a.output or Path('docs/assets/fighters_replan_20261121/current_plan'))
