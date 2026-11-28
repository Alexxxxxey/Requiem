"""Build placed-NPC schedules and the review register from Morrowind.esm alone."""
import argparse
from collections import Counter, defaultdict, deque
import json
import math
from pathlib import Path
import re
import struct
import tempfile

from build_fort_bed_owners import CELL as FORT_CELL, OWNERS as FORT_OWNERS
from build_property_catalog import config_files, extract, records, text
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ROOT / 'scripts/Requiem'
OUTPUT = RUNTIME / 'settlements'
REVIEW = ROOT / 'docs/DESIGN/SETTLEMENT_SCHEDULE_REVIEW.md'
TOWNS = """Ald Velothi|Ald-ruhn|Balmora|Caldera|Dagon Fel|Ebonheart|Gnaar Mok|Gnisis|Hla Oad|Khuul|Maar Gan|Molag Mar|Pelagiad|Sadrith Mora|Seyda Neen|Suran|Tel Aruhn|Tel Branora|Tel Fyr|Tel Mora|Tel Vos|Vivec|Vos""".lower().split('|')
CAMPS = ['ahemmusa camp','erabenimsun camp','urshilaku camp','zainab camp']
FORTS = ['buckmoth legion fort','moonmoth legion fort','ghostgate']
ESTATES = ['arvel plantation','dren plantation','ules manor','arano plantation','gro-bagrat plantation','omani manor']
STRONGHOLDS = ['bal isra','odai plateau',"uvirith's grave"]
RUINS = 'andasreth berandas falasmaryon falensarano hlormaren indoranyon kogoruhn marandus rotheran telasero valenvaryon'.split()
ALIASES = {'arvel manor':'arvel plantation','tower of tel fyr':'tel fyr','corprusarium':'tel fyr','corprusarium bowels':'tel fyr',
           'morvayn manor':'ald-ruhn','wolverine hall':'sadrith mora','holamayan monastery':'holamayan',
           'indarys manor':'bal isra','rethan manor':'odai plateau','tel uvirith':"uvirith's grave",
           'ministry of truth':'vivec','hawia egg mine':'vivec','caldera mine':'caldera mining settlement',
           'arrow':'dagon fel','chun-ook':'ebonheart','elf-skerring':'sadrith mora',"falvilo's endeavor":'vos','fair helas':'ald velothi'}
VESSELS = {'arrow','chun-ook','elf-skerring',"falvilo's endeavor",'fair helas'}
INNS = """ald skar inn|eight plates|lucky lockup|shenk's shovel|the end of the world|six fishes|druegh-jigger's rest|madach tradehouse|thongar's tradehouse|andus tradehouse|st. veloth's hostel|the pilgrim's rest|halfway tavern|fara's hole in the wall|gateway inn|suran tradehouse|sethan's tradehouse|the covenant|black shalk cornerclub|the flowers of gold|the lizard's head|varo tradehouse|dirty muriel's cornerclub|elven nations cornerclub""".split('|')
# Main public rooms only. A guild bedroom, an armory or a private yurt
# does not become a public shelter just because the building is unlocked.
PUBLIC_NIGHT_HALLS = {
    'ald-ruhn, the rat in the pot', 'ald-ruhn, council hostel', 'ald-ruhn, temple', 'ald-ruhn, guild of fighters', 'ald-ruhn, guild of mages',
    'balmora, temple', 'balmora, guild of fighters', 'balmora, guild of mages', 'balmora, south wall cornerclub',
    'caldera, guild of mages', 'ebonheart, imperial chapels', 'ghostgate, temple', 'gnisis, temple',
    'tel aruhn, plot and plaster', 'tel vos, services tower', 'maar gan, shrine', 'molag mar, temple', 'suran, suran temple', 'vos, vos chapel',
    'buckmoth legion fort, interior', 'moonmoth legion fort, interior', 'sadrith mora, wolverine hall: imperial shrine',
    'vivec, guild of fighters', 'vivec, guild of mages', 'vivec, hlaalu temple', 'vivec, redoran temple shrine',
    'vivec, st. olms temple', 'vivec, telvanni temple',
}
# These scripts only track dialogue locals or journal/death counters.
PASSIVE = {'','localstate','nolore','nohello','ahemmusakill','erabenimsunkill','urshilakukill','zainabkill','warloverkill','redorancouncilor','templestewards'}
RESTRICTED = re.compile(r'underworks|sewer|prison|dungeon|holding cells|arena pit|treasury|vault|secret|corprusarium|slave market|underground caves|sorkvild|morvayn manor|ministry of truth')
HOME = re.compile(r"house$|shack$|yurt$| hut$|cave dwelling$")
SHOP = re.compile(r': (?:trader|outfitter|pawnbroker|smith|armorer|clothier|alchemist|apothecary|bookseller|enchanter)$')
# Dedicated retail cells with other vanilla names. These bindings grant
# closing hours, independently of the daytime customer appointment list.
RETAIL = re.compile(r': (?:fine clothier|fine alchemist|general merchandise|healer)$')
REVIEWED_SHOPS = {'balmora, the razor hole'} | {'vivec, '+name for name in (
    'hlaalu alchemist','hlaalu general goods','hlaalu pawnbroker','hlaalu weaponsmith',
    'redoran smith','redoran trader','telvanni alchemist','telvanni apothecary',
    'telvanni enchanter',"jobasha's rare books")}
# Clearance in ESM units when selecting an authored pathgrid node near a door.
WATCH_POST_CLEARANCE = 192
NPC_COMMAND = re.compile(r'(?:"([^"\r\n]+)"|([\w\'-]+))\s*->\s*(?:ai(?:travel|follow|escort|activate)|position(?:cell)?|setpos|enable\b|disable\b|getdistance|getpos|move(?:world)?\b|startcombat)',re.I)
CELL_TRANSIT = re.compile(r'plaza$|waistworks$|canalworks$|manor district$|wolverine hall$|tower entry$')
STORY = {'vivec_god','almalexia','yagrum bagarn','divayth fyr','crassius curio','vivec','dagoth ur','jiub'}
# Reviewed same-cell bedroom access. These ownerless locks are not inferred
# from shop service or from the presence of an owned bed elsewhere in the cell.
BEDROOM_DOORS = {0x001db0: [(0x00b994, 10)]}  # Uulernil's upstairs bedroom.
AHNASSI = 0x00be73
# Captives without a prisoner script, placed inside cells in mixed-use buildings.
# A jail also has guards and visitors. Its name alone cannot identify its inmates.
UNSCRIPTED_PRISONERS = {
    0x0241b2: 'alodie jes', 0x0241b3: 'norring', 0x0241b4: 'joshur',
    0x040034: 'vuvil senim', 0x04c2e5: 'imperial guard_prisoner',
}
# Actual confinement and a running movement scene, rather than quest membership.
NATIVE_SCENES = {
    0x03cfc7: {'quest':'hr_rescuesarethi','untilStage':70},
    0x071c38: {'quest':'hr_ransommandas','untilStage':70},
    0x010825: {'quest':'mg_sabotage','fromStage':10,'script':'galbedirscript',
               'untilLocal':'doonce','localValue':5},
}

def slug(name):
    return re.sub(r'[^a-z0-9]+','_',name).strip('_')

def ident(ref):
    return int(ref['refId'].split(':')[1],16)

def xyz(ref):
    return [round(v) for v in ref['position'][:3]]

def distance(a,b):
    return math.dist(a[:3],b[:3])

def model_set(name):
    return set(re.findall(r"'([^']+\.nif)'",(RUNTIME/name).read_text().lower()))

def metadata(master,encoding):
    actors,risky_doors,targeted={},set(),defaultdict(set)
    pathgrids={}
    for kind,entries,_ in records(master):
        f=dict(entries)
        if kind=='PGRD' and 'PGRP' in f:
            x,y,_,_=struct.unpack('<iiHH',f['DATA'])
            name=text(f.get('NAME',b''),encoding).lower()
            points=list(struct.iter_unpack('<iiiBBH',f['PGRP']))
            links=iter(n for n, in struct.iter_unpack('<I',f.get('PGRC',b'')))
            pathgrids[name,x,y]=[(p[:3],[next(links) for _ in range(p[4])]) for p in points]
        if kind in ('NPC_','DOOR'):
            name=text(f['NAME'],encoding).lower()
            script=text(f.get('SCRI',b''),encoding).lower()
            if kind=='DOOR' and script: risky_doors.add(name)
            if kind=='NPC_':
                n=f.get('NPDT',b'')
                actors[name]=(script,any(k in ('AI_T','AI_F','AI_E','AI_A') for k,_ in entries),
                              f.get('AIDT',bytes(12))[2],len(n)==52 and struct.unpack_from('<H',n,38)[0]==0,
                              n[46] if len(n)==52 else n[4])
        if kind in ('SCPT','INFO'):
            src=text(f.get('SCTX' if kind=='SCPT' else 'BNAM',b''),encoding)
            source=(text(f['SCHD'][:32],encoding).split('\0')[0] if kind=='SCPT'
                    else 'INFO '+text(f.get('INAM',b''),encoding))
            for line in src.splitlines():
                code=line.split(';',1)[0]
                for quoted,bare in NPC_COMMAND.findall(code): targeted[(quoted or bare).lower()].add(source)
                for quoted,bare in re.findall(r'\b(?:getdistance|getlos)\s+(?:"([^"]+)"|([\w-]+))',code,re.I):
                    targeted[(quoted or bare).lower()].add(source)
        if kind=='CELL':
            ref=None
            for tag,value in entries:
                if tag=='FRMR': ref=struct.unpack('<I',value)[0]
                elif tag=='TNAM' and ref is not None: risky_doors.add(ref)
    return actors,risky_doors,targeted,pathgrids

def render(value):
    if isinstance(value,bool): return 'true' if value else 'false'
    if isinstance(value,str): return json.dumps(value,ensure_ascii=False)
    if isinstance(value,list): return '{'+','.join(map(render,value))+'}'
    if isinstance(value,dict):
        return '{'+', '.join((k if re.fullmatch(r'[a-zA-Z_]\w*',k) else '['+render(k)+']')+'='+render(v) for k,v in value.items())+'}'
    return str(value)

def inventory(master,encoding):
    objects,cells,refs,_=extract([master],encoding)
    for ref in refs[FORT_CELL]:
        if ident(ref) in FORT_OWNERS:
            assert ref.pop('ownerFactionId')=='imperial legion' and ref.pop('factionRank')==0
            ref['ownerNpcId']=FORT_OWNERS[ident(ref)]
    actors,risky,targeted,pathgrids=metadata(master,encoding)
    mines={k.split(',')[0] for k,c in cells.items() if c['interior'] and 'mine' in k and any(
        p['recordId'] in actors and objects[p['recordId']]['classId'] in ('miner','slave') and
        not actors[p['recordId']][3] and 'dead' not in p['recordId'] for p in refs[k])}
    names=set(TOWNS+CAMPS+FORTS+ESTATES+STRONGHOLDS+RUINS+['holamayan','caldera mining settlement']) | (mines-set(ALIASES))
    owners={}
    for k,c in cells.items():
        name=c['name'].lower()
        stem=name.split(',')[0]
        town=ALIASES.get(stem,stem)
        if name.startswith(('caldera, mining','caldera, slave shack')): town='caldera mining settlement'
        if town in names: owners[k]=town
    # A mining camp or outlying tower may stand in an unnamed exterior grid.
    for k,c in cells.items():
        if c['interior'] or k in owners or c['name']: continue
        neighbors={owners[d['destCell']] for d in refs[k] if d.get('destCell') in owners}
        if len(neighbors)==1: owners[k]=next(iter(neighbors))
    return objects,cells,refs,actors,risky,targeted,owners,pathgrids

def door_graph(region,town,owners,refs,kind,node,risky):
    """Match reciprocal teleport links by both origin and landing, separately from legal access."""
    doors={}
    for k in region:
        for d in refs[k]:
            if kind(d)!='DOOR' or not d.get('destinationPosition'):continue
            pos=d['destinationPosition']
            dest=d.get('destCell') or '@exterior:'+str(math.floor(pos[0]/8192))+','+str(math.floor(pos[1]/8192))
            if dest!=k and owners.get(dest)==town:
                doors[ident(d)]=(k,dest,d)
    directions=defaultdict(list)
    for i,(a,b,d) in doors.items(): directions[a,b].append((i,d))
    partners={}
    for i,(a,b,d) in doors.items():
        candidates=[]
        for j,e in directions[b,a]:
            error=max(distance(d['position'],e['destinationPosition']),distance(e['position'],d['destinationPosition']))
            unique=len(directions[a,b])==len(directions[b,a])==1
            if error<=(1024 if unique else 420): candidates.append((error,j))
        if candidates: partners[i]=min(candidates)[1]
    edges=[]; exits=defaultdict(list);graph=defaultdict(set)
    for i,j in sorted(partners.items()):
        if j<=i or partners.get(j)!=i:continue
        a,b,d=doors[i];e=doors[j][2]
        for k,other,out,back in ((a,b,d,e),(b,a,e,d)):
            exits[node(k)].append((node(other),out,back))
        if any(x['recordId'] in risky or ident(x) in risky or x.get('keyId') for x in (d,e)):continue
        edge=[node(a),node(b),i,j];edges.append(edge)
        if not d.get('lockLevel') and not e.get('lockLevel'):
            graph[node(a)].add(node(b));graph[node(b)].add(node(a))
    return doors,edges,exits,graph

def guard_relief(rows,npcs,objects):
    """Pair nearby guards of the same faction without emptying two posts at once."""
    guards=defaultdict(list)
    for i,row in rows.items():
        if row['role']=='watch' and not row.get('nightPost'):
            guards[npcs[i]['cellId'],objects[row['id']]['factionId']].append(i)
    for group in guards.values():
        pairs=sorted((distance(rows[a]['point'],rows[b]['point']),a,b) for a in group for b in group if a<b and
                     abs(rows[a]['point'][2]-rows[b]['point'][2])<240)
        for length,a,b in pairs:
            if length<=2300 and 'shiftPost' not in rows[a] and 'shiftPost' not in rows[b]:
                rows[a]['shiftPost'],rows[b]['shiftPost']=b,a


def store_watch_post(grid,offset,landing,occupied):
    """Use a connected vanilla walking point clear of door landings and other posts."""
    if not grid:return
    points=[(p[0]+offset[0],p[1]+offset[1],p[2]) for p,_ in grid]
    first=min(range(len(points)),key=lambda i:distance(landing,points[i]))
    pending=deque([first]);visited={first}
    while pending:
        i=pending.popleft();p=points[i]
        if all(distance(p,other)>=WATCH_POST_CLEARANCE for other in occupied):return list(p)
        for j in sorted(grid[i][1],key=lambda j:distance(points[j],landing)):
            if j not in visited:visited.add(j);pending.append(j)

def reviewed_beds():
    """Read reviewed household/preferred bindings from the central runtime config."""
    with tempfile.TemporaryDirectory(prefix='requiem-shared-beds-') as directory:
        output=Path(directory)/'beds.tsv'
        script=Path(directory)/'read.lua'
        script.write_text('local c=dofile('+json.dumps(str(RUNTIME/'balance_config.lua'))+').nightRest\n'
            'local f=assert(io.open('+json.dumps(str(output))+',"w"))\n'
            'for index,row in pairs(c.sharedBeds) do\n'
            ' assert(#row.occupants==2 and row.occupants[1]~=row.occupants[2])\n'
            ' f:write("S\\t",index,"\\t",row.cell,"\\t",row.occupants[1],"\\t",row.occupants[2],"\\t",table.concat(row.passages or {},"|"),"\\t",row.exitDoor or "","\\n")\n'
            'end\nfor index,row in pairs(c.preferredBeds) do\n'
            ' f:write("P\\t",index,"\\t",row.cell,"\\t",row.bed,"\\n")\n'
            'end\nf:close()\n')
        library_runner()(script,True)
        rows=[line.split('\t') for line in output.read_text().splitlines()]
    shared=[dict(index=int(index),cell=cell,occupants=[first,second],
                 passages=passages.split('|') if passages else [],exitDoor=int(exit_door) if exit_door else None)
            for _,index,cell,first,second,passages,exit_door in sorted(r for r in rows if r[0]=='S')]
    preferred=[dict(index=int(index),cell=cell,bed=int(bed))
               for _,index,cell,bed in (r for r in rows if r[0]=='P')]
    return shared,preferred

def build(master,encoding):
    objects,cells,refs,actors,risky,targeted,owners,pathgrids=inventory(master,encoding)
    bed_models,seat_models=model_set('bed_surfaces.lua'),model_set('chair_motion.lua')
    bunk_models=set(re.findall(r"\['([^']+\.nif)'\].*upperZ=", (RUNTIME/'bed_surfaces.lua').read_text()))
    all_counts=Counter(p['recordId'] for group in refs.values() for p in group if p['recordId'] in actors)
    shared,preferred={},{}
    households,choices=reviewed_beds()
    for binding in households:
        bed=next(p for p in refs[binding['cell']] if ident(p)==binding['index'])
        assert objects[bed['recordId']]['type']=='ACTI' and bed.get('ownerNpcId') in binding['occupants']
        assert not bed.get('ownerFactionId') and not bed.get('ownerGlobal')
        for berth,npc in enumerate(binding['occupants'],1):
            assert all_counts[npc]==1 and npc not in shared
            shared[npc]=dict(binding,berth=berth)
    for binding in choices:
        npc=next(p for p in refs[binding['cell']] if ident(p)==binding['index'])
        bed=next(p for p in refs[binding['cell']] if ident(p)==binding['bed'])
        name=npc['recordId']
        assert name in actors and all_counts[name]==1 and name not in shared and name not in preferred
        assert objects[bed['recordId']]['type']=='ACTI' and bed.get('ownerNpcId')==name
        assert not bed.get('ownerFactionId') and not bed.get('ownerGlobal')
        preferred[name]=binding
    directory=defaultdict(list)
    for cell,town in sorted(owners.items()): directory[town].append(cell)
    results,issues,exemptions={},{},set()
    for town,region in sorted(directory.items()):
        grids=[list(map(int,k.split(':')[1].split(','))) for k in region if k.startswith('@')]
        if town=='seyda neen': continue
        log=defaultdict(list)
        sites={k:{'cell':k} for k in region if cells[k]['interior']}
        if not grids:
            raise ValueError('No exterior grid for '+town)
        def node(k): return k if k in sites else 'street'
        def kind(p): return objects.get(p['recordId'],{}).get('type')
        def furniture(p,models): return objects.get(p['recordId'],{}).get('model','').lower().replace('\\','/') in models
        npcs={ident(p):p for k in region for p in refs[k] if kind(p)=='NPC_'}
        doors,edges,exits,graph=door_graph(region,town,owners,refs,kind,node,risky)
        bodies=defaultdict(list);beds=defaultdict(list);chairs=defaultdict(list)
        for i,p in npcs.items(): bodies[node(p['cellId'])].append(p)
        for k in sites:
            for p in refs[k]:
                if kind(p)=='ACTI' and furniture(p,bed_models): beds[k].append(p)
                if kind(p)=='STAT' and furniture(p,seat_models): chairs[k].append(p)
        def owner(p): return p.get('ownerNpcId','')
        def public(p): return not any(p.get(x) for x in ('ownerNpcId','ownerFactionId','ownerGlobal'))
        home_evidence=set(); possible_homes=defaultdict(list); assigned_beds=defaultdict(list); shops=[]; inns=[]
        shopkeepers={}
        for k,site in sites.items():
            label=k.rsplit(', ',1)[-1]
            if CELL_TRANSIT.search(label):site['transit']=True
            ids={p['recordId'] for p in bodies[k]}
            if HOME.search(label):
                candidates={owner(p) for p in beds[k] if owner(p) in actors}
                candidates.update(n for n in actors if label.startswith(n+"'s ") or label.startswith(n+"' "))
                home_evidence.update(candidates)
                if len(candidates)==1:
                    resident=next(iter(candidates))
                    if all_counts[resident]==1 and not ids-{resident}:
                        possible_homes[resident].append(k)
                    else:log['Общее или неоднозначное жильё'].append(k+' · '+', '.join(sorted(ids|candidates)))
                else:log['Общее или неоднозначное жильё'].append(k+' · '+(', '.join(sorted(ids|candidates)) or 'владелец не указан'))
            for bed in beds[k]:
                n=owner(bed)
                if n in actors and all_counts[n]==1: assigned_beds[n].append((k,ident(bed)))
            if label in INNS or k in PUBLIC_NIGHT_HALLS or (town=='vivec' and label.endswith(' plaza')):
                site['publicNight']=True
            if label in INNS:
                # Public seats near the inn's service area, never rooms upstairs.
                hosts=sorted(bodies[k],key=lambda p:(objects[p['recordId']]['classId']!='publican',
                    'Barter' not in objects[p['recordId']]['services'],ident(p)))
                host=hosts[0] if hosts else None
                seats=sorted((p for p in chairs[k] if public(p) and host and
                    abs(p['position'][2]-host['position'][2])<85 and distance(p['position'],host['position'])<750),key=ident)
                if seats:
                    site['commonRoomSeats']=[ident(p) for p in seats];site['guestSeat']=ident(seats[0])
                    # A door's reciprocal landing is a real standing position.
                    land=[back['destinationPosition'] for _,_,back in exits[k] if abs(back['destinationPosition'][2]-host['position'][2])<85]
                    land.extend(p['position'] for p in bodies[k] if p!=host and
                                abs(p['position'][2]-host['position'][2])<60 and
                                distance(p['position'],seats[0]['position'])<600)
                    if land:
                        site['commonRoom']=[round(x) for x in min(land,key=lambda p:distance(p,seats[0]['position']))[:3]]
                        inns.append(k)
                    else:
                        site.pop('guestSeat');site.pop('commonRoomSeats')
                if k not in inns:log['Зал таверны требует разметки'].append(k)
            if SHOP.search(label) or RETAIL.search(label) or k in REVIEWED_SHOPS:
                sellers=[p for p in bodies[k] if 'Barter' in objects[p['recordId']]['services']]
                if len(sellers)==1:
                    vendor=sellers[0];shopkeepers[k]=ident(vendor)
                    if not SHOP.search(label):continue
                    site['vendor']=ident(vendor)
                    # Use the customer's side of the bar. Reflect the seller's
                    # perpendicular offset across the actual row of bar sections.
                    bars=[p for p in refs[k] if '_bar_' in p['recordId'] and distance(p['position'],vendor['position'])<190]
                    bars.sort(key=lambda p:distance(p['position'],vendor['position']))
                    if bars:
                        bar=bars[0];x,y,z=vendor['position'][:3];bx,by,_=bar['position'][:3]
                        dx,dy=bx-x,by-y
                        if 38<math.hypot(dx,dy)<145 and abs(z-bar['position'][2])<80:
                            site['counter']=[round(bx+dx),round(by+dy),round(z)];shops.append(k)
                    if k not in shops:log['Прилавок требует разметки'].append(k)
                else:
                    log['Не определён единственный торговец лавки'].append(k)
        homes={}
        for resident,options in possible_homes.items():
            if len(options)==1:homes[resident]=options[0]
            else:log['Несколько возможных домов'].append(resident+' · '+', '.join(sorted(options)))
        safe_edges={(a,b,i,j) for a,b,i,j in edges}
        def frontage(dest,commercial):
            return (dest=='street' or sites[dest].get('transit')
                    or (commercial and dest=='ald-ruhn, redoran council hall'))
        def latch(k,resident,path,commercial=False):
            dest,inside,outside=path
            if not frontage(dest,commercial):return
            a,b=ident(outside),ident(inside)
            if (dest,k,a,b) not in safe_edges and (k,dest,b,a) not in safe_edges:return
            if any(d.get('ownerFactionId') or d.get('ownerGlobal') or owner(d) not in ('',resident) for d in (inside,outside)):return
            level=outside.get('lockLevel',0)
            if inside.get('lockLevel') or (level and owner(outside)!=resident):return
            entry=dict(outer=a,inner=b,entryFrom=dest)
            if level:entry['originalLock']=level
            graph[dest].add(k);graph[k].add(dest)
            return entry
        def all_paired(k,shop=False):
            # Some upstairs rooms use a teleport to another part of the same
            # interior. It cannot provide another way in from a public space.
            return len(exits[k])==sum(kind(d)=='DOOR' and bool(d.get('destinationPosition'))
                and not (shop and d.get('destCell')==k) for d in refs[k])
        for resident,k in homes.items():
            if not k.endswith('yurt') and len(exits[k])==1 and all_paired(k):
                entry=latch(k,resident,exits[k][0])
                if entry:sites[k].update(entry,private=True)
        rows={}
        for i,p in sorted(npcs.items()):
            n=p['recordId'];day=node(p['cellId']);obj=objects[n];cl=obj['classId'];script,ai,fight,dead,_=actors[n]
            if i in UNSCRIPTED_PRISONERS:
                assert n==UNSCRIPTED_PRISONERS[i], (i,n)
            prisoner=i in UNSCRIPTED_PRISONERS or 'prisoner' in script
            reason=None
            if dead or 'dead' in n.split() or 'corpse' in n:reason='Тело или изначально мёртвый NPC'
            elif town in STRONGHOLDS:reason='Постройка Великого дома зависит от квеста'
            elif town in RUINS or (RESTRICTED.search(day) and n not in shared) or day.split(',')[0] in VESSELS:reason='Особая, закрытая или боевая зона'
            elif cl=='slave' or prisoner:reason='Рабство, освобождение или заключение'
            elif fight>=70 or cl=='dreamers':reason='Враждебное поведение'
            row={'id':n,'day':day,'point':xyz(p)}
            label=f"{n} [0x{i:06x}] · {p['cellId']}"
            if reason:
                row['role']='protected'
                if prisoner and all_counts[n]==1:exemptions.add(n)
                details=[script] if script else []
                if ai:details.append('исходный пакет движения')
                if n in targeted:details.extend(sorted(targeted[n]))
                log[reason].append(' · '.join([label]+details))
                rows[i]=row
                continue
            if i!=AHNASSI and (ai or script not in PASSIVE or n in targeted or n in STORY):
                row['nativeDay']=True
                log['Исходный дневной AI, обычный ночлег'].append(label+(' · '+script if script else ''))
            scene=NATIVE_SCENES.get(i)
            if script=='sleeperscript':scene={'script':script,'activeLocal':'sleeperon'}
            if scene:
                row['nativeScene']=scene
                row['overrides']=['nativeQuest']
            if 'Travel' in obj['services'] or cl in ('shipmaster','guild guide','caravaner','gondolier'):role='transport'
            elif cl in ('guard','ordinator','ordinator guard','buoyant armiger') or n.endswith(' guard') or n in (
                    'imperial archer','imperial spearman','hlaalu sharpshooter','redoran sharpshooter'):role='watch'
            elif 'Barter' in obj['services'] and day!='street':role='townMerchant'
            elif cl=='miner' or obj['services'] or cl in ('publican','noble','wise woman'):role='townStaff'
            else:role='townCivilian'
            row['role']=role
            home=homes.get(n)
            owned=assigned_beds[n]
            if n in shared:
                binding=shared[n]
                home=binding['cell']
                assert home in sites and any(ident(b)==binding['index'] for b in beds[home])
                assert role not in ('watch','transport')
                row.update(bed=binding['index'],bedBerth=binding['berth'])
                if binding['exitDoor']:
                    door=next(p for p in refs[home] if ident(p)==binding['exitDoor'])
                    assert kind(door)=='DOOR' and not door.get('destinationPosition')
                    assert not door.get('lockLevel') and not door.get('keyId')
                    assert ident(door) not in risky and door['recordId'] not in risky
                    row['homeExitDoor']=binding['exitDoor']
                if day!=home and binding['passages']:
                    assert all(k in sites for k in binding['passages'])
                    row['homePassages']={k:True for k in binding['passages']}
            elif n in preferred:
                binding=preferred[n]
                home=binding['cell']
                assert (home,binding['bed']) in owned and role not in ('watch','transport')
                row['bed']=binding['bed']
            elif i==AHNASSI:
                # The invitation shares an ownerless bed with the player. Keep the
                # actual bed and the keyed exterior lock exactly as authored.
                assert home=="pelagiad, ahnassi's house" and len(beds[home])==1
                bed=beds[home][0]
                assert ident(bed)==0x0437d6 and public(bed)
                row.update(bed=ident(bed),unownedHomeBed=True,overrides=['nativeQuest','relocatedHome'],
                           questResidence=dict(quest='romance_ahnassi',absentStage=33,
                                              moveStage=80,point=[402,-327,639]))
            elif len(owned)==1 and (home==owned[0][0] or day==owned[0][0]) and role not in ('watch','transport'):
                home,row['bed']=owned[0]
            elif role not in ('watch','transport'):
                log['Ночлег без однозначной личной кровати'].append(label)
            if home and role not in ('watch','transport'):row['home']=home
            if i in BEDROOM_DOORS:
                assert row.get('bed') and home
                room_doors=[]
                for door_id,level in BEDROOM_DOORS[i]:
                    door=next(p for p in refs[home] if ident(p)==door_id)
                    assert kind(door)=='DOOR' and not door.get('destinationPosition')
                    assert door.get('lockLevel')==level and door_id not in risky and door['recordId'] not in risky
                    assert not door.get('keyId') and door.get('ownerNpcId',n)==n
                    room_doors.append([door_id,level])
                row['bedroomDoors']=room_doors
            rows[i]=row
        assigned_posts=defaultdict(list)
        for k,i in sorted(shopkeepers.items()):
            vendor=rows[i];site=sites[k]
            if vendor['role']!='townMerchant':continue
            vendor['closesShop']=True
            staff=[rows[ident(p)] for p in bodies[k] if ident(p)!=i]
            other_users=[r['id'] for r in staff if r['role']!='watch']
            if other_users:
                log['Лавка с жильцами или другими пользователями входа'].append(k+' · '+', '.join(other_users))
                continue
            if (site.get('publicNight') or site.get('transit') or not all_paired(k,shop=True)
                    or not exits[k] or not all(frontage(dest,True) for dest,_,_ in exits[k])):
                log['Отдельный вход лавки не подтверждён'].append(k)
                continue
            entrances=[]
            for path in exits[k]:
                entry=latch(k,vendor['id'],path,commercial=True)
                if entry:entrances.append(entry)
                else:log['Вход лавки сохраняет исходный доступ'].append(f'{k} · 0x{ident(path[2]):06x}')
            if not entrances:continue
            site.update(entrances[0],shopOwner=vendor['id'])
            if len(entrances)>1:site['additionalEntrances']=entrances[1:]
            for guard in staff:
                entry=min(entrances,key=lambda e:distance(guard['point'],doors[e['inner']][2]['position']))
                cell=doors[entry['outer']][0]
                landing=doors[entry['inner']][2]['destinationPosition']
                x,y=map(int,cell.split(':')[1].split(',')) if cell.startswith('@') else (0,0)
                grid=pathgrids.get((cells[cell]['name'].lower(),x,y))
                occupied=[p['position'] for p in refs[cell] if kind(p)=='NPC_']
                occupied.extend(d['destinationPosition'] for _,dest,d in doors.values() if dest==cell)
                point=store_watch_post(grid,(8192*x,8192*y),landing,occupied+assigned_posts[cell])
                if point:
                    guard['nightPost']={'place':entry['entryFrom'],'point':point}
                    assigned_posts[cell].append(point)
                else:log['Ночной пост стражника требует разметки'].append(k+' · '+guard['id'])
        shops=[k for k in shops if rows[sites[k]['vendor']].get('closesShop')]
        # Never route through an unreviewed locked door, even when there is
        # another (unlocked) pair between the same two cells.
        permitted={entry['outer'] for site in sites.values() if site.get('outer')
                   for entry in [site,*site.get('additionalEntrances',[])]}
        edges=[edge for edge in edges if all(not doors[d][2].get('lockLevel') or d in permitted for d in edge[2:])]
        reviewed_keyed_home=None
        if rows.get(AHNASSI,{}).get('questResidence'):
            row=rows[AHNASSI];home=row['home']
            (dest,inside,outside),=exits[home]
            assert dest=='street' and ident(outside)==0x000dbe and ident(inside)==0x0437d5
            assert owner(outside)==row['id'] and outside.get('keyId')=='key_ahnassi' and outside.get('lockLevel')==45
            assert not inside.get('lockLevel') and not inside.get('keyId')
            assert all(ident(d) not in risky and d['recordId'] not in risky for d in (inside,outside))
            # Walkable street side of this threshold. Both the teleport landing
            # and door origin are above the ground the resident actually walks on.
            row['keyedEntrance']={'door':ident(outside),'key':outside['keyId'],'approach':[3425,-57655,1530]}
            edges.append([dest,home,ident(outside),ident(inside)])
            reviewed_keyed_home=home
        def access(start,passages=None):
            found={start:0};q=deque([start])
            while q:
                here=q.popleft()
                if here!=start and here!='street' and not sites[here].get('transit') and not (passages and here in passages):continue
                for dest in graph[here]:
                    if dest not in found:found[dest]=found[here]+1;q.append(dest)
            return found
        outdoor_anchors={}
        for k in sites:
            anchors=[];pending=[k];visited={k}
            while pending:
                here=pending.pop()
                for dest,_,back in exits[here]:
                    if dest not in graph[here]:continue
                    if dest=='street':anchors.append(back['position'])
                    elif dest not in visited and sites[dest].get('transit'):
                        visited.add(dest);pending.append(dest)
            outdoor_anchors[k]=anchors
        faction_beds=defaultdict(list)
        for room,group in beds.items():
            if not group or sites[room].get('private') or sites[room].get('shopOwner') or RESTRICTED.search(room):
                continue
            for bed in group:
                faction=bed.get('ownerFactionId')
                if faction and not owner(bed) and not bed.get('ownerGlobal'):
                    faction_beds[faction].append((room,bed))
        preferences=[]
        used_seats=set()
        for i,row in rows.items():
            role=row['role'];day=row['day'];p=npcs[i];n=row['id']
            if role in ('protected','transport'):continue
            allowed=access(day,row.get('homePassages'))
            if row.get('keyedEntrance') and 'street' in allowed:
                allowed[row['home']]=allowed['street']+1
            if row.get('home') and row['home'] not in allowed:
                assert n not in shared, 'Shared bedroom has no safe route for '+n
                log['Дом без безопасного маршрута'].append(f'{n} · {row["home"]}');row.pop('home');row.pop('bed',None)
            if not row.get('home') and (n in home_evidence or assigned_beds[n] or
                    (day in sites and HOME.search(day.rsplit(', ',1)[-1]))):
                # Being placed in a household with unresolved ownership is not
                # evidence that the resident needs outside accommodation.
                row['uncertainHome']=True
            faction=objects[n]['factionId']
            if role in ('townCivilian','townStaff','townMerchant') and not row.get('bed'):
                choices=[]
                for room,bed in faction_beds.get(faction,[]):
                    if room not in allowed:continue
                    # Do not use a locked entrance, or a private house as a corridor.
                    rank=max(0,bed.get('factionRank',0))
                    point=p['position'] if day==room else None
                    landings=[back['destinationPosition'] for _,_,back in exits[room]]
                    approach=distance(point,bed['position']) if point else min(
                        (distance(q,bed['position']) for q in landings),default=0)
                    model=objects[bed['recordId']].get('model','').lower().replace('\\','/')
                    for berth in range(1,3 if model in bunk_models else 2):
                        priority=(allowed[room],approach,ident(bed),berth)
                        binding=[room,ident(bed)]+([berth] if berth>1 else [])
                        choices.append((priority,binding))
                        if actors[n][4]>=rank:preferences.append((priority,i,room,ident(bed),berth))
                if choices:
                    row['bedFaction']=faction
                    row['factionBeds']=[binding for _,binding in sorted(choices)]
            if (role in ('townCivilian','townStaff','townMerchant') and not row.get('home') and not row.get('bed') and
                    not row.get('uncertainHome') and not any(sites.get(k,{}).get('publicNight') for k in allowed)):
                log['Нет подтверждённого маршрута в общественный зал'].append(f'{n} [0x{i:06x}] · {p["cellId"]}')
            room=row.get('home',day)
            if role=='townCivilian' and 'street' in allowed and day!='street' and 'mine' not in town and town not in RUINS:
                outside=[v for v in bodies['street'] if rows[ident(v)]['role']=='townCivilian']
                # For an interior reached through a canton, use the nearest
                # reachable local entrance, not another district's world coordinates.
                portals=[inside['destinationPosition'] for dest,inside,_ in exits[day] if dest=='street']
                if outside and portals:
                    near=min(outside,key=lambda v:min(distance(v['position'],x) for x in portals))
                    if min(distance(near['position'],x) for x in portals)<2400:row['socialPoint']=xyz(near)
            if role=='townCivilian':
                for key,options in [('inn',inns),('market',shops)]:
                    anchors=[p['position']] if day=='street' else outdoor_anchors[day]
                    def venue_cost(site):
                        delta=min((distance(a,b) for a in anchors for b in outdoor_anchors[site]),default=0)
                        # Prefer a place reachable without leaving the current building.
                        return (0 if site==day else 1, delta+allowed[site]*300,site)
                    choices=sorted((s for s in options if s in allowed and s!=row.get('home')),key=venue_cost)
                    if choices:row[key]=choices[0]
            if role=='watch':continue
            seats=[ch for ch in chairs[room] if (public(ch) or owner(ch)==n) and ident(ch) not in used_seats]
            seats.sort(key=lambda ch:(owner(ch)!=n,distance(ch['position'],p['position']) if day==room else 0,ident(ch)))
            if seats:
                row['seat']=ident(seats[0]);row['evening']=room;used_seats.add(row['seat'])
            # A second standing point is taken from the same accessible room or
            # exterior grid. Never invent a bed, move into another house, or cross a mine level.
            stops=[(back['destinationPosition'],ident(back)) for dest,_,back in exits[day] if
                   (day!='street' or back['destinationPosition'] and
                    math.floor(back['destinationPosition'][0]/8192)==math.floor(p['position'][0]/8192) and
                    math.floor(back['destinationPosition'][1]/8192)==math.floor(p['position'][1]/8192))
                   and abs(p['position'][2]-back['destinationPosition'][2])<120 and 100<distance(p['position'],back['destinationPosition'])<1900]
            stops.extend((other['position'],ident(other)) for other in bodies[day] if other['cellId']==p['cellId'] and
                         rows[ident(other)]['role'] not in ('protected','transport') and
                         abs(p['position'][2]-other['position'][2])<100 and 110<distance(p['position'],other['position'])<1800)
            if stops:
                stops.sort(key=lambda item:(distance(p['position'],item[0]),item[1]))
                row['breakPoint']=[round(x) for x in stops[i%len(stops)][0][:3]]
            if not row.get('bed') and not row.get('seat') and not row.get('breakPoint') and not row.get('inn') and not row.get('market'):
                log['Доступна только исходная точка'].append(f'{n} [0x{i:06x}] · {day}')
        # Baseline allocation for the ten-day planner and the first-choice order.
        # In game each resident may take another free, accessible faction bed.
        assigned=set()
        for _,i,room,bed_id,berth in sorted(preferences):
            if (bed_id,berth) not in assigned and 'preferredBunk' not in rows[i]:
                rows[i]['preferredBunk']=[room,bed_id]+([berth] if berth>1 else [])
                assigned.add((bed_id,berth))
        guard_relief(rows,npcs,objects)
        for row in rows.values():
            if (row['day']=='street' or row.get('socialPoint') or row.get('inn') or row.get('market') or row.get('nightPost') or row.get('factionBeds') or row.get('keyedEntrance') or row.get('bedBerth')) and (
                    row['role']!='protected' and all_counts[row['id']]==1):
                exemptions.add(row['id'])
        # Read-only book of unresolved door access; shared/rented properties stay open.
        for resident,k in homes.items():
            if not sites[k].get('private') and k!=reviewed_keyed_home:
                reason='Полог юрты — исходный доступ до разбора' if k.endswith('yurt') else 'Частный вход требует проверки'
                log[reason].append(k+' · '+resident)
        if any(site.get('publicNight') for site in sites.values()):
            # Walking distances are measured only within one coordinate space:
            # first the approach to the door, then from its reciprocal landing.
            for edge in edges:
                forward,back=edge[2:4]
                edge.extend([[round(x) for x in doors[d][2]['destinationPosition'][:3]] for d in (back,forward)])
        elif any(row['role'] in ('townCivilian','townStaff','townMerchant') and not row.get('home') for row in rows.values()):
            log['Не подтверждено общественное здание для ночлега'].append(town+' · сохраняется местное ночное занятие')
        results[town]={'grids':grids,'places':sites,'edges':edges,'residents':rows}
        issues[town]=log
    return results,issues,owners,exemptions

def files(results,issues,owners,exemptions):
    header='-- Generated from Morrowind.esm by tools/build_settlement_schedules.py.\n'
    output={}
    interiors={k:slug(t) for k,t in owners.items() if not k.startswith('@')}
    grids={k.split(':')[1]:slug(t) for k,t in owners.items() if k.startswith('@')}
    def mapping(items):
        return '{\n'+''.join(f'    [{render(k)}]={render(v)},\n' for k,v in sorted(items.items()))+'}'
    output[OUTPUT/'index.lua']=header+'return {grids='+mapping(grids)+', interiors='+mapping(interiors)+'}\n'
    patch=ROOT/'scripts/npcschedule/patches/requiem_vvardenfell.lua'
    output[patch]=(header+"return {name='Requiem: Vvardenfell',contentFiles={'Requiem.omwscripts'},\n"
                   +"    data={EXEMPT_IDS="+mapping(dict.fromkeys(exemptions,True))+"}}\n")
    for town,data in results.items():
        rows=''.join(f'    [0x{i:06x}]={render(row)},\n' for i,row in sorted(data['residents'].items()))
        edges=''.join('    '+render(e)+',\n' for e in data['edges'])
        output[OUTPUT/(slug(town)+'.lua')]=(header+'return {grids='+render(data['grids'])+',places='+mapping(data['places'])+
            ',edges={\n'+edges+'},residents={\n'+rows+'}}\n')
    text_lines=['# Вварденфелл — расписания и случаи для ручного разбора','',
        'Источник — размещения базового Morrowind.esm с двумя личными кроватями Requiem в форте Пелагиад, четырьмя явно назначенными супружескими двуспальными кроватями и выбранной личной кроватью Брары Морвейн. Числа относятся к экземплярам NPC. '
        '«Своя служба» означает исходный пост перевозчика или другой службы с круглосуточным доступом. '
        '«Исходный AI» означает, что расписание уступает управление оригиналу. У таких NPC не резервируется мебель и не меняется замок.','',
        '| Поселение / территория | Назначено расписание, включая службу | Исходный AI |','|---|---:|---:|',
        '| Seyda Neen | 27 | 2 |']
    for town,data in sorted(results.items()):
        rows=data['residents'];protected=sum(r['role']=='protected' for r in rows.values())
        text_lines.append(f'| {town} | {len(rows)-protected} | {protected} |')
    text_lines+=['','## Как разбирать','',
        '- **Ночлег.** Житель вне дежурства спит в своей кровати. Члены фракции без личной кровати могут занять свободную койку своей фракции с учётом ранга. Жители без дома и доступной койки ищут ближайший общественный зал. Если такого зала нет, сохраняют местное ночное занятие. Сарети, Веним, Ллетри и Дралор имеют четыре явно назначенные двуспальные кровати с отдельной половиной для каждого супруга. Андрело и Сарен пока не разрешены; прочее совместное проживание и сдаваемые места требуют отдельного разбора.',
        '- **Двери и услуги.** Неоднозначный вход остаётся под исходными правилами. Для непроверенного прилавка или зала сначала определить публичное место для посетителя.',
        '- **Квестовые жители.** Упоминание в квесте, исходный скрипт или AI не запрещают ночлег. Днём остаётся исходный AI. Ночью выбирается личная кровать, фракционная койка или общественный зал. Активное перемещение, бой и явно описанная сцена имеют приоритет. В закрытых зонах и заключении сохраняется исходное управление.',
        '- **Строящиеся поместья и древние крепости.** Жильцов, пленников и противников разбираем отдельно. Запись территории в каталоге не включает там гражданские обходы автоматически.',
        '- **Граница.** Четыре крупных племенных лагеря включены. Мелкие кочевые стоянки, случайные путники и пустые/заброшенные шахты не считаются городами. Wolverine Hall входит в Sadrith Mora, Fort Darius в Gnisis, Fort Pelagiad в Pelagiad, Hawkmoth в Ebonheart.','']
    text_lines+=['## Seyda Neen','',
        'Вступительная сцена управляет chargen boat guard 1 [0x02a330] и chargen dock guard [0x02a334]. '
        'Сохранены её исходные пакеты. Два служащих канцелярии могут уходить в общий зал Аррилла после оформления. '
        'Склад: для Адрарии Вандации [0x062391] маршрут с возвращением через запертый служебный вход не подтверждён. '
        '[Расписание Сейда Нин](NPC_AI.md#seyda-neen-daily-routines).','']
    for town in sorted(issues):
        text_lines+=['## '+town,'']
        for reason,entries in sorted(issues[town].items()):
            text_lines+=['### '+reason,'']+['- '+e for e in sorted(entries)]+['']
    output[REVIEW]='\n'.join(text_lines)+'\n'
    return output

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--master',type=Path)
    parser.add_argument('--encoding',default='cp1252')
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    if args.master:master,encoding=args.master,args.encoding
    else:
        paths,encoding=config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')
        master=next(p for p in paths if p.name.lower()=='morrowind.esm')
    if master.name.lower()!='morrowind.esm':parser.error('Expected Morrowind.esm')
    data=build(master,encoding);output=files(*data)
    if args.check:
        extra=set(OUTPUT.glob('*.lua'))-set(output)
        if extra:raise SystemExit('Unexpected generated schedule files: '+str(sorted(extra)))
    for path,content in output.items():
        if args.check:
            if not path.exists() or path.read_text()!=content:raise SystemExit('Stale '+str(path))
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_text(content)
    counts=Counter(row['role'] for town in data[0].values() for row in town['residents'].values())
    print(len(data[0])+1,'territories including Seyda Neen;',sum(counts.values())+29,'placed NPCs;',counts)
if __name__=='__main__':main()
