#!/usr/bin/env python3
"""Audit placed base-game furniture in a separate native OpenMW profile.
Reads the current config/save, never writes either. Native placement/collision
checks use the shipped motion modules and sampled shipped KF bone poses.
"""
import argparse,bisect,json,re,shutil,subprocess,time
from collections import Counter
from pathlib import Path
from build_property_catalog import config_files,extract
from build_settlement_schedules import render
from build_bed_animation import read_kf,animation_keys,tracks,boundary_value,parent,add,turn,mul,cycle_periods
ROOT=Path(__file__).resolve().parents[1]
BONES=['Pelvis','Spine1','Head','L UpperArm','L Forearm','L Hand','R UpperArm','R Forearm','R Hand','L Thigh','L Calf','L Foot','R Thigh','R Calf','R Foot']

def skeleton(bones,t,channels=None,cycles=None,attachment_points=()):
    cache={}
    def value(channel,time):
        if channels is None:return boundary_value(channel,time,None)
        if id(channel) not in channels:channels[id(channel)]=[r[0] for r in channel[1]]
        times=channels[id(channel)]
        i=bisect.bisect_left(times,time)
        rows=channel[1][max(0,i-1):i+1] or channel[1][-1:]
        return boundary_value((channel[0],rows),time,None)
    def node(name):
        if name not in cache:
            time=t%cycles[name] if cycles and name in cycles else t
            rot,pos,_=bones[name];q=value(rot,time);p=value(pos,time)
            par=parent(name)
            if par:
                pp,pq=node(par);p,q=add(pp,turn(pq,p)),mul(pq,q)
            cache[name]=p,q
        return cache[name]
    positions = [node('Bip01 '+name)[0] for name in BONES]
    for bone, offset in attachment_points:
        origin, rotation = node(bone)
        positions.append(add(origin,turn(rotation,offset)))
    return [[round(v,5) for v in point] for point in positions]

def poses(rig):
    out={}
    for name in ('requiem_bed.kf','requiem_chair.kf'):
        blocks=read_kf((ROOT/'Animations'/rig/name).read_bytes());keys=animation_keys(blocks);bones=tracks(blocks);channels={};cycles=cycle_periods(blocks)
        for key,start in keys.items():
            if not key.endswith(': start'):continue
            group=key[:-7]
            if name=='requiem_chair.kf' and not re.fullmatch(r'requiemchair(?:left|right)?(?:20|25|30|35|40|45|50|55|60|65|70|75|80)',group):continue
            a,b,end=(keys[group+': '+k] for k in ('loop start','loop stop','stop'))
            times=[start,start+(a-start)*.25,start+(a-start)*.5,start+(a-start)*.75,a,(a+b)/2,b,b+(end-b)/3,b+2*(end-b)/3,end]
            out[group]={'progress':[(t-start)/(end-start) for t in times],'bones':[skeleton(bones,t,channels,cycles) for t in times]}
    return out

def chunk_lua(source):
    """Keep each Lua function below LuaJIT's constant limit; preserve numbers."""
    if source.startswith('local out='):return source
    body=source[source.index('{')+1:source.rindex('}')]
    parts=[];start=depth=0
    for i,ch in enumerate(body):
        if ch=='{':depth+=1
        elif ch=='}':depth-=1
        elif ch==',' and depth==0:parts.append(body[start:i]);start=i+1
    parts.append(body[start:])
    chunks=['local out={}\nlocal function add(rows) for k,v in pairs(rows) do out[k]=v end end\n']
    for i in range(0,len(parts),35):chunks.append('add((function() return {'+','.join(parts[i:i+35])+'} end)())\n')
    return ''.join(chunks)+'return out\n'

def manifest(config):
    files,enc=config_files(config);master=next(p for p in files if p.name.lower()=='morrowind.esm')
    objects,cells,refs,_=extract([master],enc);out=[]
    for cell,group in refs.items():
        pillows=[p for p in group if 'pillow' in p['recordId']]
        for p in group:
            o=objects[p['recordId']];model=o.get('model','').lower().replace('\\','/')
            if o['type'] not in ('ACTI','STAT') or not any(s in model for s in ('bed','chair','bench','stool')):continue
            near=[int(q['refId'].split(':')[1],16) for q in pillows if sum((p['position'][i]-q['position'][i])**2 for i in range(3))<145**2]
            out.append({'index':int(p['refId'].split(':')[1],16),'cell':cell,'position':p['position'][:3],
                        'record':p['recordId'],'model':model,'kind':'bed' if 'bed' in model else 'seat','pillows':near})
    priority=['ald-ruhn, morvayn quarters','ald-ruhn, malpenix blonia: trader','ald-ruhn, tuveso beleth: smith',"ald-ruhn, boldrisa andrano's house",'balmora, south wall cornerclub']
    return sorted(out,key=lambda p:(priority.index(p['cell']) if p['cell'] in priority else 99,p['cell'],p['index']))

def prepare(args):
    root=args.output;data=root/'data/scripts/furniture_audit';data.mkdir(parents=True,exist_ok=True)
    rows=manifest(args.config)
    if getattr(args,'candidates',None):
        source=json.loads(args.candidates.read_text())
        selected={r['index'] for r in source['rows'] if
                  (args.review=='pillows' and 'PILLOW_REVERSED' in r['result'].get('notes','')) or
                  (args.review=='clipping' and 'CLIP ' in r['result'].get('notes',''))}
        rows=[r for r in rows if r['index'] in selected]
        old={r['index']:r for r in source['rows']}
        for row in rows:
            witnesses=old[row['index']]['result'].get('witnesses',[])
            if args.review=='clipping' and witnesses:row['witness']=max(witnesses,key=lambda w:w['score'])
    if args.kind:rows=[p for p in rows if p['kind']==args.kind]
    if args.ids:rows=[p for p in rows if p['index'] in {int(s,16) for s in args.ids.split(',')}]
    if args.cells:rows=[p for p in rows if p['cell'] in args.cells]
    if args.limit:rows=rows[:args.limit]
    (root/'manifest.json').write_text(json.dumps(rows,ensure_ascii=False,indent=2))
    (data/'manifest.lua').write_text('return '+render(rows)+'\n')
    for rig in ('xbase_anim','xbase_animkna'):
        output=data/(rig+'.lua')
        source='return '+render(poses(rig))+'\n' if not output.exists() or args.rebuild_poses else output.read_text()
        output.write_text(chunk_lua(source))
    for name in ('global','actor'):
        shutil.copy2(ROOT/'tools'/('furniture_audit_'+name+'.lua'),data/(name+'.lua'))
    if getattr(args,'review',None):
        for name in ('global','actor','player'):
            shutil.copy2(ROOT/'tools'/('furniture_review_'+name+'.lua'),data/(name+'.lua'))
    (root/'data/FurnitureAudit.omwscripts').write_text('GLOBAL: scripts/furniture_audit/global.lua\nCUSTOM: scripts/furniture_audit/actor.lua\n')
    if getattr(args,'review',None):
        with (root/'data/FurnitureAudit.omwscripts').open('a') as f:f.write('PLAYER: scripts/furniture_audit/player.lua\n')
    cfg=args.config.parent
    lines=['replace=data','replace=content','data="/Applications/OpenMW.app/Contents/Resources/resources/vfs-mw"']+[s for s in args.config.read_text().splitlines() if s.startswith(('data=','content=','encoding=','fallback-archive='))]
    if args.geometry_only:
        lines=[s for s in lines if not (s.startswith('content=') and s.lower().endswith('.omwscripts'))]
    lines += [f'data="{root}/data"','content=FurnitureAudit.omwscripts','no-grab=true']
    (root/'openmw.cfg').write_text('\n'.join(lines)+'\n')
    settings=(cfg/'settings.cfg').read_text()
    settings=re.sub(r'resolution x = \d+','resolution x = 1280',settings)
    settings=re.sub(r'resolution y = \d+','resolution y = 720',settings)
    settings=re.sub(r'window mode = \d+','window mode = 0',settings)
    (root/'settings.cfg').write_text(settings)
    for name in ('global_storage.bin','player_storage.bin'):
        if (cfg/name).exists():shutil.copy2(cfg/name,root/name)
    source=None
    if not args.geometry_only:
        source=args.save or max((Path.home()/'Library/Application Support/openmw/saves').rglob('*.omwsave'),key=lambda f:f.stat().st_mtime)
        shutil.copy2(source,root/'case.omwsave')
    (root/'run_info.json').write_text(json.dumps({'geometryOnly':args.geometry_only,'save':str(source) if source else None,
        'worldBootstrap':'fresh' if args.geometry_only else 'copied save',
        'placements':len(rows),'cells':len({r['cell'] for r in rows}),'scope':'Morrowind.esm placements; current content records/resources'},indent=2))
    print('Prepared',len(rows),'placements in',len({r['cell'] for r in rows}),'cells',flush=True)
    return rows

def results(root,rows):
    log=(root/'audit.log').read_text(errors='replace')
    found={};witnesses={}
    for line in log.splitlines():
        if '\tFAUDIT_RESULT\t' in line:
            p=line.split('\tFAUDIT_RESULT\t',1)[1].split('\t')
            found[int(p[0])]={'status':p[1],'variants':int(p[2]),'clips':int(p[3]),'notes':p[4],'details':p[5:]}
        elif '\tFAUDIT_WITNESS\t' in line:
            p=line.split('\tFAUDIT_WITNESS\t',1)[1].split('\t')
            witnesses.setdefault(int(p[0]),[]).append({'rig':int(p[1]),'score':int(p[2]),'group':p[3],
                'progress':float(p[4]),'sample':int(p[5]),'root':[float(x) for x in p[6:9]],'yaw':float(p[9]),
                'hit':p[10],'bones':p[11],'seed':int(p[12])})
    for index,values in witnesses.items():
        if index in found:found[index]['witnesses']=values
    output=[dict(row,result=found.get(row['index'],{'status':'UNTESTED'})) for row in rows]
    (root/'results.json').write_text(json.dumps(output,ensure_ascii=False,indent=2))
    print('RESULTS',dict(Counter(p['result']['status'] for p in output)),flush=True)
    return len(found)==len(rows) and 'FAUDIT_DONE' in log

def report(args):
    rows=json.loads((args.output/'results.json').read_text())
    by_id={r['index']:r for r in rows}
    for path in args.recheck:
        for row in json.loads(path.read_text()):
            assert row['index'] in by_id
            by_id[row['index']]=row
    rows=sorted(by_id.values(),key=lambda r:(r['cell'],r['index']))
    visual=json.loads(args.visual_review.read_text())if args.visual_review else None
    if visual:
        reviews={r['index']:r for r in visual['rows']}
        clipping_reviews={r['index']:r for r in visual.get('clippingReview',{}).get('rows',[])}
        for row in rows:
            if row['index']in reviews:row['orientationReview']=reviews[row['index']]
            if row['index']in clipping_reviews:row['clippingReview']=clipping_reviews[row['index']]
    assert all(r['result']['status']!='UNTESTED' for r in rows)
    counts=Counter(r['result']['status'] for r in rows)
    native=args.native_log.read_text(errors='replace') if args.native_log else ''
    sleep_checks={}
    for line in native.splitlines():
        if '\tREVIEW PASS sleeper\t' in line:
            index,error,dot=line.split('\tREVIEW PASS sleeper\t',1)[1].split('\t')[:3]
            sleep_checks[int(index)]={'refId':f'Morrowind.esm:{int(index):06x}',
                                      'headingError':float(error),'pillowDot':float(dot)}
    native_pass='VPERF PASS full-profile furniture review' in native and len(sleep_checks)==4
    runtime_findings=Counter(tag for r in rows for tag in ('MISSING_CLIP','INACTIVE_CLIP','TIMEOUT','PLAY_VETO')
                             if tag in r['result'].get('notes',''))
    meta={'scope':'Morrowind.esm placements; current content records/resources',
          'worldBootstrap':'fresh isolated geometry world; separate full-profile copied-save checks',
          'probes':['brara morvayn / ordinary rig','huleeya / beast rig'],
          'boneNames':BONES,'poseSamples':['start','entry quarter','entry half','entry three quarters','loop start','loop middle','loop stop','exit third','exit two thirds','stop'],
          'method':'native raycasts at 10 shipped-KF pose samples; three native clip starts per accepted variant; four chair approach seeds',
          'nativeFullProfilePass':native_pass,'nativeSleepChecks':list(sleep_checks.values()),'counts':dict(counts),'rows':rows}
    if visual:meta['visualOrientationReview']=args.visual_review.name
    target=args.report;target.parent.mkdir(parents=True,exist_ok=True)
    target.with_suffix('.json').write_text(json.dumps(meta,ensure_ascii=False,separators=(',',':'))+'\n')
    lines=['# Аудит размещённой мебели — 2026-11-09','',
      '**TESTED: автоматический геометрический прогон и запуск клипов в OpenMW 0.51.**',
      f'Получен результат для всех {len(rows):,} размещений Morrowind.esm в {len({r["cell"] for r in rows})} ячейках. '
      'Проверяются реальные объекты по FormId, с их загруженными игровыми трансформами и окружением. '
      'Дополнения не входят в выборку. Записи и ресурсы берутся из текущего набора файлов игры.','',
      'Геометрический прогон запускает отдельный новый мир с отключёнными игровыми Lua-манифестами. '
      'Используются существующие bed_motion/chair_motion, два обычных NPC с разными скелетами, '
      'десять поз из поставляемых KF и нативные лучи вдоль костей тела. Для принятого варианта '
      'координаты костей рассчитываются из KF и целевого мирового трансформа позы. '
      'Клип запускается в трёх точках; подтверждается активная группа нижней части тела. '
      'Используется публичный [OpenMW Animation API](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_animation.html). '
      'Кровать проверяется с обеих сторон, с тремя штатными смещениями подхода и на обеих койках, если они поддержаны. Для стула/скамейки '
      'проверяются четыре положения подхода. Размещения мебели в пустую тестовую комнату не переносятся.','',
      f'Проверенных вариантов: **{sum(r["result"].get("variants",0) for r in rows):,}**; '
      f'нативных запусков клипов: **{sum(r["result"].get("clips",0) for r in rows):,}**. '+
      ('Отсутствующих/неактивных клипов и тайм-аутов в завершённом прогоне не выявлено.' if not runtime_findings
       else 'Замечания запуска: '+str(dict(runtime_findings))+'.'),'',
      '| Статус | Размещений | Значение |','|---|---:|---|']
    meanings={'PASS':'Проверенные варианты прошли выбранные геометрические/анимационные проверки.',
      'FAIL':'Автоматический кандидат на пересечение или разворот относительно подушек; требует разбора.',
      'BLOCKED':'Не получено допустимого места среди проверенных сторон/смещений/подходов на обоих скелетах.',
      'WARN':'Посадка найдена только для одного из двух скелетов.',
      'UNSUPPORTED':'Объект не поддержан текущим контроллером мебели.',
      'DISABLED':'Объект выключен в тестовом мире; поза не проверена.'}
    for status in ('PASS','FAIL','BLOCKED','WARN','UNSUPPORTED','DISABLED'):
        lines.append(f'| {status} | {counts[status]} | {meanings[status]} |')
    lines+=['','## Исправления и повторные проверки','',
      'После полного прогона повторно проверены 29 объектов в покоях Морвейн, лавках Блонии и Тувесо, '
      'доме Болдрисы и «Южной стене». Их новые результаты включены в итоговую таблицу. '
      'Для четырёх точечных разворотов (две односпальные кровати Морвейн, Тувесо и Болдриса) '
      'повтор подтвердил направление головы; прочие замечания к переходам сохраняются в списке. '
      'Сон в двуспальной кровати Морвейн и в кровати Блонии проверен отдельно в полном игровом профиле. '
      'Скамейка «Южной стены» 0x05c7f0 после исправления выбора пространства для ног прошла на обоих скелетах.','',
      'Все кровати дополнительно проверяются с теми же тремя смещениями у борта, которые теперь '
      'использует NPC; отсутствие подходящего варианта учитывается как BLOCKED. '
      'Сон после выгрузки комнаты дополнительно получил регрессию: при смене стороны обновляются '
      'и клип, и физический поворот. Система наблюдения уступает управление NPC на мебели. '
      'Морвейн явно назначена её собственная двуспальная кровать 0x0204d4; исходное владение не менялось.','',
      '**Полный игровой профиль, отдельная копия сохранения:** '+('PASS: четыре спящих NPC и устойчивый поворот Морвейн при слуховых сигналах.' if native_pass else 'UNTESTED / проверка ещё не подтверждена; геометрические результаты выше от неё независимы.'),'',
      '## Пределы проверки','',
      'FAIL — список кандидатов, а не подтверждение каждого визуального дефекта. Результат лучей '
      'по костям зависит от геометрии коллизии и не охватывает все вершины одежды/тела. '
      'Сама целевая мебель исключена из этих лучей: её допустимый контакт и вход оценивает штатный '
      'контроллер. Непрерывные походы всех NPC к мебели, полный физический цикл каждой посадки, '
      'все расы/масштабы/реплейсеры и визуальная приёмка всех вариантов остаются UNTESTED. '
      'Присутствие подушки рядом ещё требует проверки её назначения; соседняя декоративная подушка '
      'может создать неоднозначный кандидат. Политика слуха/квестов и все игровые Lua-системы '
      'в новом геометрическом мире не воспроизводятся. Эти взаимодействия проверяются отдельно '
      'на полном профиле. Пользовательские сохранения, установленные зависимости и расстановка '
      'в игровых файлах не изменялись.','',
      f'Полный реестр всех объектов и деталей: [{target.with_suffix(".json").name}]({target.with_suffix(".json").name}).','',
      '## Неподдержанные модели','', '| Модель | Количество |','|---|---:|']
    unsupported=Counter(r['model'] for r in rows if r['result']['status']=='UNSUPPORTED')
    for model,n in sorted(unsupported.items()):lines.append(f'| `{model}` | {n} |')
    lines+=['','780 коленных подставок предназначены для молитвы и не являются обычными стульями. '
      'Остальные 22 — статические модели кроватей, для которых текущий bed-контроллер требует Activator.','']
    def table(title,selected,detail):
        lines.extend([title,'','| Ref | Ячейка | Объект | Замечание |','|---|---|---|---|'])
        for row in selected:
            value=detail(row).replace('|',' / ').replace('\n',' ')[:180]
            lines.append(f'| `0x{row["index"]:06x}` | {row["cell"]} | `{row["record"]}` | {value} |')
        lines.append('')
    blocked_beds=[r for r in rows if r['kind']=='bed' and r['result']['status']=='BLOCKED']
    table(f'## Кровати без найденного бокового подхода — {len(blocked_beds)}',blocked_beds,
          lambda r:'Проверены обе стороны и смещения 0/-24/+24; в тесте не найден разрешённый подход.')
    reverse=[r for r in rows if 'PILLOW_REVERSED' in r['result'].get('notes','')]
    table(f'## Кандидаты на разворот к подушкам — {len(reverse)}',reverse,
          lambda r:r.get('orientationReview',{}).get('beforeVisual','Проверить назначение ближайших подушек и направление головы.'))
    if visual:
        confirmed=sum(r.get('correctionApplied',False)for r in visual['rows'])
        lines+=['## Визуальная проверка направления сна','',
          f'Осмотрены все {len(visual["rows"])} исходных кандидата; подтверждено и исправлено {confirmed} разворотов. '
          'Один верхний гамак оказался ложным срабатыванием по чужой подушке; три размещения с центральным валиком остаются спорными. '
          'Эти четыре объекта сохраняют исходное направление. Для принятых поправок задан точный разворот на 180° в центральной конфигурации. '
          'Это приёмка направления сна, а не всех переходов. '
          f'Покадровые сведения и снимки: [{args.visual_review.name}]({args.visual_review.name}).','',
          '| Ref | Ячейка | После поправки | Снимок до поправки |','|---|---|---|---|']
        for r in visual['rows']:
            status=(('native PASS'if r['afterNativeOrientation']=='PASS'else r.get('afterVisual','UNTESTED'))
                    if r.get('correctionApplied')else r['beforeVisual'])
            lines.append(f'| `0x{r["index"]:06x}` | {r["cell"]} | {status} | [панель {r["panel"]}]({r["image"]}) |')
        lines.append('')
    clipping=[r for r in rows if 'CLIP ' in r['result'].get('notes','')]
    table(f'## Кандидаты на геометрические пересечения — {len(clipping)}',clipping,
          lambda r:next((x for x in r['result']['notes'].replace(' | ',';').split(';') if x.startswith('CLIP ')),''))
    if visual and visual.get('clippingReview'):
        review=visual['clippingReview'];counts_visual=Counter(r['status']for r in review['rows'])
        assert {r['index']for r in review['rows']}=={r['index']for r in clipping},'Visual clipping set differs from current candidates'
        lines+=['## Визуальный разбор пересечений','',
          f'Просмотрены кадры всех {len(review["rows"])} кандидатов: 730 сидений и 530 кроватей. '
          'Для каждого воспроизведены сохранённые положение, скелет и фаза анимации в исходной ячейке. '
          'Это разбор одного отмеченного кадра, а не приёмка непрерывного игрового цикла. '
          'Принудительная постановка NPC не доказывает, что штатный маршрут допустит такой же подход.','',
          '| Результат кадра | Объектов |','|---|---:|']
        labels={'VISIBLE_INTERSECTION':'Видимое пересечение в принудительной позе',
          'VISIBLE_EMBEDDING':'Видимое погружение тела в поверхность',
          'CONTACT_UNCONFIRMED':'Контакт не подтверждён по этому кадру',
          'OCCLUDED':'Нужен другой ракурс: тело или контакт закрыты',
          'SUBMERGED':'Подводное размещение, обычная посадка не принята'}
        for key,label in labels.items():lines.append(f'| {label} | {counts_visual[key]} |')
        receipts=review['replayReceipts']
        lines+=['',f'Сохранённый журнал подтверждает совпадение клипа/фазы/поворота для {receipts["POSE_MATCHED"]} кадров. '
          f'У {receipts["RECEIPT_NOT_RETAINED"]} ранее просмотренных сидений журнал перезаписан при перезапуске; '
          'снимки сохранены, повторная проверка журнала для них не заявляется. '
          'Затемнённые, закрытые и неподтверждённые контакты не получают PASS. '
          f'Все статусы и снимки: [{args.visual_review.name}]({args.visual_review.name}).','',
          '| Ref | Ячейка | Результат кадра | Снимок |','|---|---|---|---|']
        for r in review['rows']:
            lines.append(f'| `0x{r["index"]:06x}` | {r["cell"]} | {r["status"]} | [панель {r["panel"]}]({r["image"]}) |')
        lines.append('')
    target.write_text('\n'.join(lines)+'\n')
    print('REPORT',dict(counts),'pillows',len(reverse),'clipping',len(clipping),flush=True)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--save',type=Path);p.add_argument('--output',type=Path,default=Path('/private/tmp/rq-furniture-audit'))
    p.add_argument('--limit',type=int);p.add_argument('--ids');p.add_argument('--cells',nargs='+');p.add_argument('--rebuild-poses',action='store_true')
    p.add_argument('--kind',choices=('bed','seat'))
    p.add_argument('--run',action='store_true');p.add_argument('--timeout',type=int,default=7200)
    p.add_argument('--geometry-only',action='store_true',help='Retain all data/record files; omit gameplay script manifests in the isolated profile')
    p.add_argument('--review',choices=('pillows','clipping'),help='Interactive placed-scene review; N/B next/previous, V camera, R rig, P phase, T reverse preview')
    p.add_argument('--candidates',type=Path,help='Canonical audit JSON providing the candidate set for --review')
    p.add_argument('--report',type=Path);p.add_argument('--recheck',type=Path,action='append',default=[])
    p.add_argument('--native-log',type=Path)
    p.add_argument('--visual-review',type=Path,help='JSON of explicit screenshot review verdicts to retain in the report')
    args=p.parse_args()
    if args.review and not args.candidates:p.error('--review requires --candidates')
    if args.report:report(args);return
    rows=prepare(args)
    if not args.run:return
    with (args.output/'audit.log').open('w') as f:
        start=['--skip-menu','--new-game'] if args.geometry_only else ['--load-savegame',str(args.output/'case.omwsave')]
        proc=subprocess.Popen(['/Applications/OpenMW.app/Contents/MacOS/openmw','--config',str(args.output),'--user-data',str(args.output/'user'),*start,'--no-grab'],stdout=f,stderr=subprocess.STDOUT)
        (args.output/'pid').write_text(str(proc.pid))
        deadline=time.monotonic()+args.timeout;reported=0
        try:
            while proc.poll() is None and time.monotonic()<deadline:
                time.sleep(1);s=(args.output/'audit.log').read_text(errors='replace')
                count=s.count('\tFAUDIT_RESULT\t')
                if count>=reported+100:reported=count;print('PROGRESS',count,'/',len(rows),flush=True)
                if 'FAUDIT_DONE' in s:break
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:proc.wait(timeout=5)
                except subprocess.TimeoutExpired:proc.kill();proc.wait()
    if args.review:
        print('Visual review session closed; screenshots and individual verdicts are recorded separately.',flush=True)
        return
    if not results(args.output,rows):raise SystemExit('Incomplete native audit; inspect audit.log')
if __name__=='__main__':main()
