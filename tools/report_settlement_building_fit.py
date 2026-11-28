"""Publish the completed read-only world audit as an index and town reports."""
import argparse
from collections import Counter,defaultdict
import csv
import json
import math
from pathlib import Path
import shutil
import textwrap

import numpy as np

from audit_settlement_building_fit import RU,TOWN_NAMES,slug


STATUS={'REVIEW':'REVIEW — требуется разбор','SAMPLED FIT':'SAMPLED FIT — без сигналов в пробах',
    'INCOMPLETE':'INCOMPLETE — неполные данные','UNRESOLVED':'UNRESOLVED — не удалось совместить',
    'BELOW GROUND':'BELOW GROUND — пробы под грунтом',
    'NONBUILDING / UNDERGROUND':'Подземелье / связанная неархитектурная ячейка'}


def title(town):return RU.get(town,town)


def score(row):
    fraction=row.get('severeOutside',0)/max(row.get('aboveTerrain',1),1)
    return (bool(row.get('comparableRiseMismatch')),row.get('severeOutside',0)*fraction,
            row.get('roofOver64',0),row.get('maxRoofOverrun',0))


def issues(row):
    if row.get('reason'):return row['reason']
    parts=[]
    if row.get('comparableRiseMismatch'):parts.append('Разная высота между сопоставимыми входами')
    if row.get('severeOutside'):parts.append(f"Выход за корпус до {row['maxFootprintMissDistance']:.0f} ед.")
    if row.get('roofOver64'):parts.append(f"Высотный сигнал до {row['maxRoofOverrun']:.0f} ед.")
    if row.get('partialCoverage'):parts.append('Неполное покрытие пола, потолка или грунта')
    if row.get('shellMatching',{}).get('composite'):parts.append('Составной корпус: назначение предварительное')
    if row.get('chainDepth'):parts.append(f"Цепочка внутренних переходов: {row['chainDepth']}")
    if not parts and row.get('geometricStatus')=='REVIEW':parts.append('Небольшое краевое/высотное расхождение')
    return '; '.join(parts) or 'В поддержанной выборке предупреждений нет'


def draw_town(town,rows,path):
    from PIL import Image,ImageDraw,ImageFont
    candidates=sorted((r for r in rows if any(f['roofOutline'] for f in r.get('floors',[])) and (r.get('severeOutside') or r.get('roofOver64'))),
        key=lambda r:(r.get('chainDepth',0)==0,not r['shellMatching']['composite'],score(r)),reverse=True)[:2]
    if not candidates:return False
    font_path='/System/Library/Fonts/Supplemental/Arial.ttf'
    font=ImageFont.truetype(font_path,24);small=ImageFont.truetype(font_path,18)
    image=Image.new('RGB',(1600,980),'#f4f0e8');draw=ImageDraw.Draw(image)
    draw.text((20,14),title(town)+': расчётное совмещение моделей',font=font,fill='#222222')
    draw.text((20,52),'Синий — пол; оранжевый — сечение наружных стен на 80 ед. выше пола.',font=small,fill='#333333')
    draw.text((20,80),'Красные точки — за корпусом дальше 128 ед.; фиолетовые — высотный сигнал.',font=small,fill='#333333')
    for n,row in enumerate(candidates):
        x=n*800
        for j,line in enumerate(textwrap.wrap(row['displayName'],48)):
            draw.text((x+20,126+j*27),line,font=font,fill='#222222')
        floor=max((f for f in row['floors'] if f['roofOutline']),key=lambda f:(f['severeOutside'],f['roofOver64'],f['samples']))
        r=np.array(row['registration']['rotation']);offset=np.array(row['registration']['offset'])
        tris=np.array(floor['floorTriangles'])[:,:,:2];outline=np.array(floor['roofOutline'])
        if len(outline):outline=(outline[:,:,:2]-offset)@r
        points=tris.reshape(-1,2)
        if len(outline):points=np.concatenate((points,outline.reshape(-1,2)))
        lo,hi=points.min(0),points.max(0);centre=(lo+hi)/2
        scale=min(730/max(hi[0]-lo[0],1),610/max(hi[1]-lo[1],1))
        def pixel(a):return (a-centre)*[scale,-scale]+[x+400,530]
        for a in np.arange(math.floor(lo[0]/256)*256,hi[0]+1,256):
            draw.line([tuple(v) for v in pixel(np.array(((a,lo[1]),(a,hi[1]))))],fill='#ddd6c9')
        for b in np.arange(math.floor(lo[1]/256)*256,hi[1]+1,256):
            draw.line([tuple(v) for v in pixel(np.array(((lo[0],b),(hi[0],b))))],fill='#ddd6c9')
        for tri in tris:draw.polygon([tuple(p) for p in pixel(tri)],fill='#c7dbe5')
        for line in outline:draw.line([tuple(p) for p in pixel(line)],fill='#b66b17',width=3)
        samples=(np.array(floor['worldSamples'])[:,:2]-offset)@r
        for mask,color in ((floor['highMask'],'#8551a3'),(floor['severeMask'],'#b3332c')):
            for p in pixel(samples[np.array(mask)]):draw.ellipse((p[0]-2.5,p[1]-2.5,p[0]+2.5,p[1]+2.5),fill=color)
        draw.text((x+20,857),f"Сетка 256 ед.; пол около Z={floor['localZ']}; шаг проб 64 ед.",font=small,fill='#444444')
        confidence='Составной корпус, предварительно' if row['shellMatching']['composite'] else 'Привязка к двери приближённая'
        if row.get('chainDepth'):confidence+=f"; цепочка из {row['chainDepth']} переходов"
        draw.text((x+20,886),confidence,font=small,fill='#444444')
    draw.text((20,941),'Схемы из геометрии, не скриншоты игры. Полная приёмка здания не выполнена.',font=small,fill='#333333')
    image.save(path,quality=91);return True


def publish(source,root,figures=True,dense_source=None):
    summary=json.loads((source/'summary.json').read_text());rows=json.loads((source/'geometry.json').read_text())
    assert summary['complete'] and not summary.get('townFilter'),'Publish requires a completed, unfiltered world audit'
    expected={x['cell'] for x in summary['inventory'] if x['town'] is not None}
    assert expected=={r['cell'] for r in rows} and len(expected)==len(rows),'Incomplete or duplicate coverage'
    reports=root/'docs/audits/building_fit';assets=root/'docs/assets/building_fit'
    reports.mkdir(parents=True,exist_ok=True);assets.mkdir(parents=True,exist_ok=True)
    shutil.copyfile(source/'summary.json',assets/'world_20261115.json')
    shutil.copyfile(source/'buildings.csv',reports/'ALL_BUILDINGS.csv')
    with (reports/'ALL_INTERIORS.csv').open('w',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=('cell','town','scope','component','rootEntries','reason'),extrasaction='ignore')
        writer.writeheader();writer.writerows(summary['inventory'])
    with (reports/'EXTERIOR_PARTS.csv').open('w',newline='') as f:
        parts=summary.get('exteriorParts',[])
        columns=('refId','recordId','worldCell','worldCellName','source','family')
        writer=csv.DictWriter(f,fieldnames=columns);writer.writeheader();writer.writerows(parts)
    dense_note=''
    if dense_source:
        dense=json.loads((dense_source/'summary.json').read_text())
        assert dense['complete'] and dense['spacing']==32 and dense['content']==summary['content']
        assert all(summary['assets'].get(k)==v for k,v in dense['assets'].items())
        shutil.copyfile(dense_source/'summary.json',assets/'dense_20261115.json')
        lookup={r['cell']:r for r in rows}
        with (reports/'DENSE_COMPARISON.csv').open('w',newline='') as f:
            writer=csv.writer(f);writer.writerow(('town','cell','samples64','samples32','outsideFraction64','outsideFraction32','roofFraction64','roofFraction32'))
            for d in dense['cells']:
                c=lookup[d['cell']]
                fraction=lambda r,k:round(r.get(k,0)/max(r.get('aboveTerrain',0),1),5)
                writer.writerow((d['town'],d['cell'],c.get('samples',0),d.get('samples',0),
                    fraction(c,'severeOutside'),fraction(d,'severeOutside'),fraction(c,'roofOver64'),fraction(d,'roofOver64')))
        dense_note=f"Дополнительно повторены {len(dense['cells'])} ячеек шести поселений с шагом 32: эшлендерские, обычные, имперские, нордские, Хлаалу и Телванни. [Сравнение двух сеток](building_fit/DENSE_COMPARISON.csv) · [Замеры и источники](../assets/building_fit/dense_20261115.json). Повторная сетка проверяет устойчивость выборки; точность самой привязки к входу ею не доказывается."
    groups=defaultdict(list)
    for row in rows:groups[row['town']].append(row)
    stats=[];rise_rows=[]
    for town,items in sorted(groups.items()):
        stem=slug(town);counts=Counter(x['geometricStatus'] for x in items)
        buildings=[r for r in items if r['scope']=='BUILDING'];measured=[r for r in buildings if r.get('floors')]
        image_path=assets/(stem+'.jpg')
        picture=figures and town in TOWN_NAMES and draw_town(town,items,image_path)
        lines=[f'# {title(town)} — соответствие интерьеров наружным корпусам','',
            '**2026-11-15 · расчёт текущей сборки TESTED; нативный осмотр UNTESTED.**','',
            f"В реестре {len(items)} интерьерных ячеек: архитектурных {len(buildings)}, с рассчитанными пробами {len(measured)}. Это ячейки, не число отдельных домов: этажи и крылья могут иметь собственные ячейки.",'',
            '[Общая методика и ограничения](../MORROWIND_BUILDING_FIT.md) · [Вся таблица](ALL_BUILDINGS.csv) · [Источники и замеры](../../assets/building_fit/world_20261115.json).','',
            'Статусы: '+', '.join(f'{k}: {v}' for k,v in sorted(counts.items()))+'.','']
        if picture:lines += [f'![Расчётные планы](../../assets/building_fit/{stem}.jpg)','']
        direct=[]
        for row in items:
            for pair in row.get('doorPairDistances',[]):
                if pair['thresholdsComparable'] and abs(pair['riseDifference'])>64:
                    direct.append((row,pair));rise_rows.append(dict(town=town,cell=row['cell'],**pair))
        if direct:
            lines+=['## Сопоставимые входы: разница высот','',
                'Пары взаимных переходов; одинаковая модель и масштаб на каждой стороне. Измерены нижние точки моделей. Глубина дверных ниш не устраняет разницу подъёмов. Условные стадии постройки и необычные пороги требуют проверки в игре.','',
                '| Интерьер | Наружный подъём | Внутренний подъём | Разница | Пары уличных дверей |','|---|---:|---:|---:|---|']
            for row,p in sorted(direct,key=lambda item:abs(item[1]['riseDifference']),reverse=True):
                lines.append(f"| {row['displayName']} | {p['exteriorRise']:.2f} | {p['interiorRise']:.2f} | {p['riseDifference']:+.2f} | {' / '.join(p['street'])} |")
            lines.append('')
        lines+=['## Все ячейки поселения','',
            'Числа в двух колонках проб — количество точек, не площадь и не число дефектов. REVIEW означает необходимость разбора. Сигналы при составном корпусе или цепочке переходов особенно зависят от привязки.','',
            '| Интерьер | Статус | Уличных дверей | За корпусом >128 ед., проб | Выше крыши >64 ед., проб | Примечание |',
            '|---|---|---:|---:|---:|---|']
        for row in sorted(items,key=lambda r:r['cell']):
            lines.append(f"| {row['displayName']} | {STATUS[row['geometricStatus']]} | {row['streetDoorCount']} | {row.get('severeOutside','—')} | {row.get('roofOver64','—')} | {issues(row).replace('|','/')} |")
        lines+=['','Никакие исправления здания этим аудитом не применялись. Окна, пересечения соседних квартир, мебель и маршруты требуют отдельной проверки.','']
        (reports/(stem+'.md')).write_text('\n'.join(lines))
        stats.append({'town':town,'interiors':len(items),'buildingCells':len(buildings),'sampled':len(measured),
            'review':counts['REVIEW'],'unresolved':counts['UNRESOLVED'],'incomplete':counts['INCOMPLETE'],
            'fit':counts['SAMPLED FIT'],'belowGround':counts['BELOW GROUND'],'streetDoors':sum(r['streetDoorCount'] for r in items)})
    with (reports/'SETTLEMENTS.csv').open('w',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=list(stats[0]));writer.writeheader();writer.writerows(stats)
    (assets/'entrance_rises_20261115.json').write_text(json.dumps(rise_rows,ensure_ascii=False,indent=2))
    counts=Counter(x['geometricStatus'] for x in rows);scope=Counter(x['scope'] for x in summary['inventory'])
    main=[f'# Морровинд — сверка интерьеров и наружных корпусов по поселениям','',
        '**2026-11-15 · IMPLEMENTED / геометрический аудит TESTED; нативная приёмка UNTESTED.**','',
        f"Проверен статический реестр всех {len(summary['inventory'])} интерьерных ячеек установленной сборки. Поадресная сверка охватывает {len(rows)} ячеек в {len(groups)} группах: города, деревни, лагеря, форты, поместья и отдельные постройки/руины за городом. Для {sum(bool(r.get('floors')) for r in rows)} ячеек рассчитаны пробы пола/потолка/наружного корпуса. Остальные имеют явный статус и причину; отсутствие результата не считается соответствием.",'',
        f"Источники: {len(summary['content'])} активных файлов контента, {len(summary['assets'])} разрешённых моделей с SHA256. Включены Вварденфелл, Морнхолд и поселения Солстхейма; используются текущие корпуса Requiem Cities. Файлы игры и зависимостей не менялись.",'',
        '[Все здания, CSV](building_fit/ALL_BUILDINGS.csv) · [Полный реестр интерьеров, включая исключения](building_fit/ALL_INTERIORS.csv) · [Сводка поселений](building_fit/SETTLEMENTS.csv) · [Наружные архитектурные части](building_fit/EXTERIOR_PARTS.csv) · [Замеры и источники, JSON](../assets/building_fit/world_20261115.json) · [Разницы высот входов](../assets/building_fit/entrance_rises_20261115.json).','',
        '## Что означают результаты','']
    for status,count in sorted(counts.items()):main.append(f'- **{STATUS[status]}: {count}.**')
    main+=['',f"Частичное покрытие отмечено у {sum(bool(r.get('partialCoverage')) for r in rows)} ячеек: это включает INCOMPLETE и часть REVIEW. Конкретные пробелы указаны в поадресных таблицах.",'',
        f"Классификация реестра: {scope['BUILDING']} архитектурных ячеек, {scope['CONNECTED NONBUILDING']} связанных неархитектурных, {scope['OUTSIDE SETTLEMENT BUILDINGS']} вне предмета сверки зданий и {scope['EDITOR / UNREACHABLE']} служебных/неподключённых без привязки к поселению. Эти исключения не превращены в проверенные жилые дома. Наружные части без отдельного интерьера перечислены в отдельном CSV; для них сопоставление комнат не применимо.",'',
        f"У {len({r['cell'] for r in rise_rows})} ячеек найдены пары одинаковых дверных моделей с расхождением подъёмов больше 64 единиц ({len(rise_rows)} пар). Это более надёжные замеры, чем положение всего интерьера; список приведён внутри соответствующих поселений. Сюжетные стадии и фактические пороги ещё требуют нативного осмотра.",'',
        '## Города, деревни, лагеря, форты и поместья','',
        '| Поселение | Ячеек | Архитектурных | С пробами | REVIEW | Не совмещены | Неполные |','|---|---:|---:|---:|---:|---:|---:|']
    for s in stats:
        if s['town'] in TOWN_NAMES:
            main.append(f"| [{title(s['town'])}](building_fit/{slug(s['town'])}.md) | {s['interiors']} | {s['buildingCells']} | {s['sampled']} | {s['review']} | {s['unresolved']} | {s['incomplete']} |")
    main+=['','## Постройки и руины за пределами поселений','',
        '| Место / регион | Ячеек | С пробами | REVIEW | Не совмещены |','|---|---:|---:|---:|---:|']
    for s in stats:
        if s['town'] not in TOWN_NAMES:
            main.append(f"| [{title(s['town'])}](building_fit/{slug(s['town'])}.md) | {s['interiors']} | {s['sampled']} | {s['review']} | {s['unresolved']} |")
    main+=['','## Методика и границы','',
        'Расширен существующий инструмент Балморы: общий парсер контента/моделей, нативные вращения и масштаб, LAND, лучи и сравнение пола/потолка с кровлей. Уличные двери сопоставляются взаимно по обеим точкам перехода; точка появления может лежать в соседней клетке мира. Внутренние переходы дают цепочку преобразований до корпуса. Для Морнхолда улицами считаются пять ячеек с наружным освещением; грунт измеряется по моделям мостовой, а не придумывается на нулевой высоте.','',
        'Для остальных архитектурных наборов пол ищется по направленным вверх поверхностям с уклоном до примерно 45°, с группировкой высот по 32 единицы и сеткой проб 64. Поэтому результаты нового общего прохода не обязаны численно совпадать с прежним специализированным проходом Балморы по текстурам пола. Старый набор Балморы сохранён отдельно; регрессионный прогон его 43 адресов даёт прежние статусы и метрики.','',
        'Составные имперские корпуса, башни Телванни и кантоны собираются по близким соприкасающимся архитектурным частям и всем известным уличным входам. Такое назначение **предварительное**: соседняя часть или условная стадия может исказить охват. Глубокие входные ниши, горизонтальные люки, повороты и цепочки внутренних переходов добавляют неопределённость. Инструмент не утверждает, что всё красное на плане требует перестройки.','',
        'Порог бокового значительного сигнала — 128 единиц за проекцией корпуса, высотного — 64. Более мелкий выход/разница потолка от 24 также даёт REVIEW. Это допуски анализа, не настройки баланса. Пробы с потолком под местным грунтом не объявляются выступающим надземным помещением. Отсутствующий потолок или грунт отмечается как неполное покрытие.','',
        'Реестр статический: включает будущие постройки Вороньей Скалы и другие условные/квестовые стадии; не читает конкретное сохранение и не определяет текущее Enable/Disable, время суток или ход квеста. Не выполнены сплошная сверка окон, пересечения всех квартир одного корпуса, коллизии мебели и нативные маршруты. **SAMPLED FIT не означает TESTED для всего здания.**','',
        '## Проверки и следующий шаг','',
        'Восемнадцать геометрических и граничных моделей проверяют лучи, разные диагонали LAND, отрицательные клетки, составные преобразования, взаимные переходы через границу клетки, запрет сопоставлять дверь с самой собой, архитектурные классы, узкие проходы, учёт неподключённых помещений и сохранение неизвестного грунта. По реестру проверяются уникальность адресов, отсутствие пропусков, ссылки отчётов и SHA256 исходных данных. Схемы просмотрены как расчётные изображения.','',dense_note,'',
        'Следующий шаг — разбирать по одному поселению: сначала сопоставимые входы и крупные выступы при простом корпусе, затем составные/неподключённые случаи. Исправления интерьеров и фасадов этим аудитом не согласовывались и не применялись. [Команды повторения](../DEVELOPMENT.md#world-interiorexterior-audit--2026-11-15).','']
    (root/'docs/audits/MORROWIND_BUILDING_FIT.md').write_text('\n'.join(main))
    print('Published',len(stats),'groups;',len(rows),'rows;',sum(bool(r.get('floors')) for r in rows),'sampled;',len(rise_rows),'entrance pairs')


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',type=Path,required=True)
    p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);p.add_argument('--no-figures',action='store_true')
    p.add_argument('--dense-source',type=Path);args=p.parse_args()
    publish(args.source,args.root,not args.no_figures,args.dense_source)


if __name__=='__main__':main()
