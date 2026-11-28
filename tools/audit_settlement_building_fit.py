"""Extend the existing read-only building-fit audit to the installed world.

Inventories every interior and teleport door, groups buildings by settlement,
and follows reciprocal interior-door chains to exterior or Mournhold street
geometry. Uses Audit.measure, asset resolution and native transforms from the
Balmora audit; does not edit game content or dependencies.
"""
import argparse
from collections import Counter,defaultdict,deque
import csv
from itertools import combinations
import json
import math
from pathlib import Path
import re
import struct

import numpy as np

from audit_balmora_building_fit import Audit,projected_distance,section,terrain,vertical
from build_property_catalog import config_files,records,text
from build_ore_placement import split_reference_fields
from build_settlement_schedules import TOWNS,CAMPS,FORTS,ESTATES,STRONGHOLDS,ALIASES


TOWN_NAMES=set(TOWNS+CAMPS+FORTS+ESTATES+STRONGHOLDS+[
    'holamayan','caldera mining settlement','mournhold','raven rock','fort frostmoth',
    'skaal village','thirsk','castle karstaag'])
ALIASES=dict(ALIASES,**{'solstheim, thirsk':'thirsk',"falvillo's endeavor":'vos',
    'solstheim, castle karstaag':'castle karstaag'})
RU={'ald-ruhn':'Альдрун','balmora':'Балмора','caldera':'Кальдера','dagon fel':'Дагон Фел',
    'ebonheart':'Эбенгард','gnaar mok':'Гнаар Мок','gnisis':'Гнисис','hla oad':'Хла Оуд',
    'khuul':'Хуул','maar gan':'Маар Ган','molag mar':'Молаг Мар','pelagiad':'Пелагиад',
    'sadrith mora':'Садрит Мора','seyda neen':'Сейда Нин','suran':'Суран','tel aruhn':'Тель Арун',
    'tel branora':'Тель Бранора','tel fyr':'Тель Фир','tel mora':'Тель Мора','tel vos':'Тель Вос',
    'vivec':'Вивек','vos':'Вос','mournhold':'Морнхолд','raven rock':'Воронья Скала',
    'fort frostmoth':'Форт Инеевой Бабочки','skaal village':'Деревня скаалов','thirsk':'Тирск',
    'ahemmusa camp':'Лагерь Ахеммуза','erabenimsun camp':'Лагерь Эрабенимсун',
    'urshilaku camp':'Лагерь Уршилаку','zainab camp':'Лагерь Зайнаб','ald velothi':'Альд Велоти',
    'arano plantation':'Плантация Арано','arvel plantation':'Плантация Арвел','dren plantation':'Плантация Дрен',
    'gro-bagrat plantation':'Плантация Гро-Баграт','bal isra':'Бал Исра','odai plateau':'Плато Одай',
    'omani manor':'Поместье Омани','ules manor':'Поместье Улес',"uvirith's grave":'Могила Увирита',
    'castle karstaag':'Замок Карстаага','holamayan':'Холамаян','ghostgate':'Призрачные Врата',
    'buckmoth legion fort':'Форт Пёстрой Бабочки','moonmoth legion fort':'Форт Лунной Бабочки',
    'caldera mining settlement':'Шахтёрское поселение Кальдеры'}


def slug(name):return re.sub('[^a-z0-9]+','_',name.lower()).strip('_')


def model_name(obj):return Path(obj.get('model','').replace('\\','/')).stem.lower()


def interior_architecture(obj):
    if obj.get('type') not in ('STAT','ACTI'):return False
    m=model_name(obj)
    return m.startswith(('in_hlaalu','in_redoran','in_r_','in_ar_','in_impsmall','in_impbig',
        'in_imp_','in_c_','in_com_','in_common','in_t_','in_v_','in_vs_','in_vsl_',
        'in_vivec','in_velothi','in_mh_','in_de_shack','in_de_ship','in_nord','in_s_',
        'in_greathall','in_thirsk','in_ashl','bm_colony','bm_ka_','in_stronghold',
        'in_strong_','in_strongruin')) or (
        obj.get('recordId','').startswith('rqcity_') and any(x in m for x in ('hall','stair','lucky','bay_'))) or 'yurt' in m


def exterior_family(obj):
    if obj.get('type') not in ('STAT','ACTI'):return None
    m=model_name(obj)
    if m.startswith(('ex_hlaalu_b_','ex_hlaalu_tower','ex_de_shack_')) and not any(x in m for x in ('plank','awning','platform')):return 'hlaalu'
    if m.startswith(('ex_redoran_hut','ex_redoran_building','ex_redoran_tavern','ex_redoran_tower','ex_redoran_barracks','ex_ar_01')):return 'redoran'
    if m.startswith(('ex_common_house','ex_common_tavern','ex_common_shack','ex_common_building','ex_common_lighthouse','ex_common_tower_thatch')):return 'common'
    if m.startswith(('ex_imp_keep','ex_imp_tower','ex_imp_guardtower','ex_imp_wall_tower','ex_imp_govmansion','ex_emp_tower')):return 'imperial'
    if m.startswith(('ex_t_housepod','ex_t_housestem','ex_t_manor','ex_t_tower','ex_t_councilhall','ex_t_turret','ex_t_slavepod','ex_t_slavemarket','ex_t_gateway_great')):return 'telvanni'
    if m.startswith('ex_vivec_') and not any(x in m for x in ('waterspout','water_','_lp_','_ent_','bridge','dock','stair','ramp')):return 'vivec'
    if m.startswith(('ex_velothi_temple','ex_velothi_tower','ex_velothi_stronghold','ex_velothi_entrance','ex_velothi_hilltent','ex_stronghold','ex_strongruin')):return 'velothi'
    if m in ('ex_gg_01','ex_gg_02','ex_gg_03','ex_gg_ent_01'):return 'ghostgate'
    if m.startswith('ex_holamayan'):return 'holamayan'
    if m=='bm_ex_karstaag':return 'karstaag'
    if m.startswith(('ex_s_longhouse','ex_s_mainhall','ex_s_foodhut','ex_s_smith','ex_nord_house','ex_nord_tavern')):return 'nord'
    if m.startswith(('ex_colony_house','ex_colony_barn','ex_colony_p_residence','ex_colony_bar_inn','ex_colony_miners_office','ex_colony_tower','ex_colony_sop')):return 'colony'
    if m.startswith(('ex_mh_building','ex_mh_palace','ex_mh_temple','ex_mh_museum','ex_mh_bar_')) and not any(x in m for x in ('win','wall','door')):return 'mournhold'
    if 'yurt' in m or m.startswith('ex_ashl_tent_'):return 'yurt'
    if m.startswith(('ex_de_ship','ex_ship_','ex_longboatwrk')):return 'ship'
    if obj.get('recordId','') in ('rqcity_balmora_eight_plates','rqcity_balmora_fighters_mirrored','rqcity_balmora_lucky_lockup','rqcity_balmora_mages_closed_wing'):return 'owned'
    return None


def named_town(name):
    name=name.lower()
    if name.startswith(('caldera, mining','caldera, slave shack')):return 'caldera mining settlement'
    if name.startswith('mournhold'):return 'mournhold'
    if name.startswith('solstheim, thirsk'):return 'thirsk'
    if name.startswith('solstheim, castle karstaag'):return 'castle karstaag'
    stem=name.split(',')[0];town=ALIASES.get(stem,stem)
    return town if town in TOWN_NAMES else None


def compose(parent,local):
    pr,po,pz=parent;lr,lo,lz=local
    return pr@lr,lo@pr.T+po,pz+lz


def destination(ref):
    if ref.get('destCell'):return ref['destCell']
    p=ref['destinationPosition'];return f'@exterior:{math.floor(p[0]/8192)},{math.floor(p[1]/8192)}'


def world_key(cell):return '@world' if cell.startswith('@exterior:') else cell


def pair_doors(doors):
    """Mutual links in world coordinates; never pair a door with itself."""
    directions=defaultdict(list)
    for ref in doors.values():directions[world_key(ref['cellId']),world_key(destination(ref))].append(ref)
    partners={};pair_errors={}
    for ident,ref in doors.items():
        back=[b for b in directions[world_key(destination(ref)),world_key(ref['cellId'])] if b['refId']!=ident]
        if not back:continue
        score=lambda b:max(math.dist(ref['position'][:3],b['destinationPosition'][:3]),math.dist(b['position'][:3],ref['destinationPosition'][:3]))
        partner=min(back,key=score);error=score(partner)
        if error<=(1024 if len(back)==len(directions[world_key(ref['cellId']),world_key(destination(ref))])==1 else 420):
            partners[ident]=partner['refId'];pair_errors[ident]=error
    mutual={k:v for k,v in partners.items() if partners.get(v)==k}
    return mutual,pair_errors


class WorldAudit(Audit):
    def __init__(self,config,output):
        super().__init__(config,output)
        self.flags={};self.regions={}
        paths,encoding=config_files(config)
        for path in paths:
            for kind,fields,_ in records(path):
                if kind!='CELL':continue
                header,_=split_reference_fields(fields);d=dict(header);bits,x,y=struct.unpack('<Iii',d['DATA'])
                cid=text(d['NAME'],encoding).lower() if bits&1 else f'@exterior:{x},{y}'
                self.flags[cid]=bits
                if 'RGNN' in d:self.regions[cid]=text(d['RGNN'],encoding)
        self.roots={c for c,v in self.cells.items() if not v['interior'] or (self.flags.get(c,0)&128 and c.startswith('mournhold,'))}
        self.refs={r['refId']:r for refs in self.groups.values() for r in refs}
        self.doors={k:r for k,r in self.refs.items() if self.objects.get(r['recordId'],{}).get('type')=='DOOR' and 'destinationPosition' in r}
        self.partners,self.pair_errors=pair_doors(self.doors)
        self.by_cell=defaultdict(list)
        for ref in self.doors.values():self.by_cell[ref['cellId']].append(ref)
        self.shells=defaultdict(list);self.local_bounds={};self.mesh_errors={}
        for ref in self.refs.values():
            if ref['cellId'] in self.roots and exterior_family(self.objects.get(ref['recordId'],{})):
                self.shells[ref['cellId']].append(ref)
        self.inventory=self.catalogue()

    def catalogue(self):
        interiors={c for c,v in self.cells.items() if v['interior'] and c not in self.roots and not v.get('deleted')}
        graph=defaultdict(set)
        for ref in self.doors.values():
            a,b=ref['cellId'],destination(ref)
            if a in interiors and b in interiors:graph[a].add(b);graph[b].add(a)
        seen=set();result=[]
        for seed in sorted(interiors):
            if seed in seen:continue
            component={seed};queue=deque([seed]);seen.add(seed)
            while queue:
                for child in graph[queue.popleft()]-seen:seen.add(child);component.add(child);queue.append(child)
            entries=[r for c in component for r in self.by_cell[c] if destination(r) in self.roots]
            towns={named_town(c) for c in component};towns.discard(None)
            root_towns={named_town(self.cells[destination(r)]['name']) for r in entries};root_towns.discard(None)
            towns=towns|root_towns
            civil=any(interior_architecture(self.objects.get(r['recordId'],{})) for c in component for r in self.groups[c])
            if not entries and not towns:
                for c in component:result.append({'cell':c,'scope':'EDITOR / UNREACHABLE','town':None,'reason':'No street route or settlement binding; test, unused or disconnected cell'})
                continue
            if not towns and not civil:
                for c in component:result.append({'cell':c,'scope':'OUTSIDE SETTLEMENT BUILDINGS','town':None,'reason':'No settlement binding or supported building architecture'})
                continue
            if len(towns)==1:town=next(iter(towns))
            elif towns:town=' + '.join(sorted(towns))
            else:
                names=sorted({self.cells[destination(r)]['name'] or self.regions.get(destination(r),'Unnamed exterior') for r in entries})
                town='outlying: '+(' / '.join(names) or seed.split(',')[0])
            for c in sorted(component):
                supported=any(interior_architecture(self.objects.get(r['recordId'],{})) for r in self.groups[c])
                result.append({'cell':c,'town':town,'scope':'BUILDING' if supported else 'CONNECTED NONBUILDING',
                    'component':seed,'componentCells':len(component),'rootEntries':len(entries),
                    'townAmbiguous':len(towns)>1})
        return result

    def bounds(self,ref):
        model=self.objects[ref['recordId']]['model']
        if model not in self.local_bounds:
            xyz=np.concatenate([v for _,v,_ in self.assets.model(model)])
            self.local_bounds[model]=(xyz.min(0),xyz.max(0))
        from audit_balmora_building_fit import rotation
        lo,hi=self.local_bounds[model];corners=np.array([(x,y,z) for x in (lo[0],hi[0]) for y in (lo[1],hi[1]) for z in (lo[2],hi[2])])
        p=corners*self.scales.get(ref['refId'],1)@rotation(ref['position']).T+ref['position'][:3]
        return p.min(0),p.max(0)

    def shell_at(self,street):
        centre=self.centre(street);candidates=[]
        # Neighbouring exterior grids can contain the same building's roof.
        roots=[street['cellId']]
        if street['cellId'].startswith('@exterior:'):
            gx,gy=map(int,street['cellId'].split(':')[1].split(','));roots=[f'@exterior:{x},{y}' for x in range(gx-1,gx+2) for y in range(gy-1,gy+2)]
        for root in roots:
            for shell in self.shells[root]:
                try:
                    lo,hi=self.bounds(shell)
                    if np.linalg.norm(np.maximum(np.maximum(lo[:2]-centre[:2],centre[:2]-hi[:2]),0))>512 or not lo[2]-512<centre[2]<hi[2]+512:continue
                    tris=self.tris(shell);lines=section(tris,centre[2]);family=exterior_family(self.objects[shell['recordId']])
                    if len(lines):
                        a=lines[:,0,:2];edge=lines[:,1,:2]-a;den=np.maximum((edge*edge).sum(1),1e-9)
                        t=np.clip(((centre[:2]-a)*edge).sum(1)/den,0,1)
                        distance=float(np.linalg.norm(centre[:2]-a-edge*t[:,None],axis=1).min())
                    else:distance=float(projected_distance(tris,np.array([centre[:2]]))[0])+64
                    candidates.append((distance,shell,family))
                except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error) as error:self.mesh_errors[shell['refId']]=str(error)
        candidates.sort(key=lambda x:(x[0],x[1]['refId']))
        if not candidates or candidates[0][0]>512:raise ValueError('No exterior architectural body near entry')
        best=candidates[0];matched={best[1]['refId']:best[1]};family=best[2]
        # Forts/cantons/towers consist of separate bases, storeys and roofs.
        # Do not expand between independent complete houses of the same kit.
        if family in ('imperial','vivec','telvanni','velothi','ghostgate'):
            pool=[s for root in roots for s in self.shells[root] if exterior_family(self.objects[s['recordId']])==family]
            changed=True
            while changed:
                changed=False
                for s in pool:
                    if s['refId'] in matched:continue
                    try:lo,hi=self.bounds(s)
                    except (ValueError,KeyError,FileNotFoundError,StopIteration,struct.error):continue
                    # Exclude separate canton bodies and fort towers joined
                    # only by surrounding fortification or long bridges.
                    if np.linalg.norm((lo[:2]+hi[:2])/2-centre[:2])>(4200 if family=='vivec' else 2400):continue
                    for other in list(matched.values()):
                        a,b=self.bounds(other);gap=np.maximum(np.maximum(a-hi,lo-b),0)
                        if np.linalg.norm(gap)<=8:
                            matched[s['refId']]=s;changed=True;break
        return list(matched.values()),{'distance':round(best[0],2),'family':family,
            'nextDistance':round(candidates[1][0],2) if len(candidates)>1 else None,
            'composite':len(matched)>1,'compositeAssignment':'PROVISIONAL' if len(matched)>1 else 'SINGLE BODY'}

    def structure(self,cell):
        walls=[];levels=defaultdict(list);used=[];errors=[]
        for ref in self.groups[cell]:
            if not interior_architecture(self.objects.get(ref['recordId'],{})):continue
            try:
                tris=self.tris(ref);walls.append(tris);used.append(ref['refId'])
                n=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0]);length=np.linalg.norm(n,axis=1)
                keep=(n[:,2]>length*.7)&(np.ptp(tris[:,:,2],axis=1)<=64)
                for tri in tris[keep]:levels[round(float(tri[:,2].mean())/32)*32].append(tri)
            except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error) as error:errors.append({'refId':ref['refId'],'error':str(error)})
        if not walls or not levels:raise ValueError('No supported walkable architectural surfaces')
        return np.concatenate(walls),levels,used,errors

    def registrations(self,cells):
        placements={};failures=defaultdict(list);queue=deque()
        # Try upright low street entries first; a horizontal roof hatch must
        # not prevent a usable main entrance from anchoring the same building.
        entries=sorted((r for c in cells for r in self.by_cell[c] if destination(r) in self.roots),key=lambda r:(r['position'][2],r['refId']))
        for inside in entries:
            if inside['cellId'] in placements:continue
            sid=self.partners.get(inside['refId'])
            if not sid:failures[inside['cellId']].append('No reciprocal street door');continue
            street=self.doors[sid]
            try:
                local=self.registration(street,inside);shells,matching=self.shell_at(street)
                placements[inside['cellId']]={'transform':local,'shells':shells,'matching':matching,'root':street['cellId'],
                    'anchorStreet':sid,'anchorInside':inside['refId'],'depth':0,'path':[inside['refId']]}
                queue.append(inside['cellId'])
            except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error) as error:failures[inside['cellId']].append(str(error))
        while queue:
            parent=queue.popleft();anchor=placements[parent]
            for front in self.by_cell[parent]:
                child=destination(front);back=self.partners.get(front['refId'])
                if child not in cells or child in placements or not back:continue
                try:
                    local=self.registration(front,self.doors[back])
                    placements[child]=dict(anchor,transform=compose(anchor['transform'],local),depth=anchor['depth']+1,path=anchor['path']+[back])
                    queue.append(child)
                except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error) as error:failures[child].append(str(error))
        # A room can connect several exterior pieces, including across a native
        # exterior-grid boundary. Include bodies at every reciprocal street exit.
        for inside in entries:
            place=placements.get(inside['cellId']);sid=self.partners.get(inside['refId'])
            if not place or not sid:continue
            street=self.doors[sid]
            if world_key(street['cellId'])!=world_key(place['root']):continue
            try:
                extra,_=self.shell_at(street);merged={s['refId']:s for s in place['shells']+extra}
                place['shells']=list(merged.values())
                if len(merged)>1:place['matching']=dict(place['matching'],composite=True,compositeAssignment='PROVISIONAL')
            except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error):pass
        for place in placements.values():
            if place['depth']:
                root_place=placements[self.refs[place['anchorInside']]['cellId']]
                place['shells']=root_place['shells'];place['matching']=root_place['matching']
        return placements,failures

    def ground_at(self,root):
        if root.startswith('@exterior:'):return lambda xy:terrain(self.lands,xy)
        parts=[]
        for ref in self.groups[root]:
            m=model_name(self.objects.get(ref['recordId'],{}))
            if m.startswith('ex_mh_') and any(x in m for x in ('road','plaza','courtyard','pavement','floor')):
                try:parts.append(self.tris(ref))
                except (ValueError,KeyError,FileNotFoundError,StopIteration):pass
        if not parts:return lambda xy:np.full(len(xy),np.nan)
        tris=np.concatenate(parts)
        return lambda xy:vertical(tris,xy,np.full(len(xy),-100000.),True)

    def door_metrics(self,cell,placement):
        pairs=[]
        for inside in self.by_cell[cell]:
            sid=self.partners.get(inside['refId'])
            if sid and destination(inside) in self.roots and world_key(destination(inside))==world_key(placement['root']):
                pairs.append((self.doors[sid],inside))
        out=[]
        for (a,b),(c,d) in combinations(pairs,2):
            try:
                # Same model and same placed scale per side make minimum-Z
                # rises comparable. Mixed horizontal hatches remain diagnostic.
                comparable=(model_name(self.objects[a['recordId']])==model_name(self.objects[c['recordId']]) and
                    model_name(self.objects[b['recordId']])==model_name(self.objects[d['recordId']]) and
                    self.scales.get(a['refId'],1)==self.scales.get(c['refId'],1) and self.scales.get(b['refId'],1)==self.scales.get(d['refId'],1))
                for ref in (a,b,c,d):self.door(ref)
                er=self.threshold(c)-self.threshold(a);ir=self.threshold(d)-self.threshold(b)
                xy=float(np.linalg.norm(self.centre(c)[:2]-self.centre(a)[:2]));iy=float(np.linalg.norm(self.centre(d)[:2]-self.centre(b)[:2]))
                out.append({'street':[a['refId'],c['refId']],'inside':[b['refId'],d['refId']],
                    'thresholdsComparable':comparable,'exteriorRise':round(er,2),'interiorRise':round(ir,2),
                    'riseDifference':round(ir-er,2),'exteriorXY':round(xy,2),'interiorXY':round(iy,2)})
            except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error):continue
        return out

    def run_world(self,output,spacing=64,towns=None):
        self.town_filter=towns
        rows=[];groups=defaultdict(list)
        for item in self.inventory:
            if item['town'] is not None:groups[item['town']].append(item)
        selected={k:v for k,v in groups.items() if not towns or k in towns}
        for town,items in sorted(selected.items()):
            cells={x['cell'] for x in items};placements,failures=self.registrations(cells)
            print('TOWN',town,len(items),'anchored',len(placements),flush=True)
            for item in items:
                cell=item['cell'];row=dict(item,displayName=self.cells[cell]['name'],cellSource=self.cells[cell]['source'],
                    geometricStatus='UNRESOLVED',nativeVisual='UNTESTED',doorCount=len(self.by_cell[cell]),
                    streetDoorCount=sum(destination(r) in self.roots for r in self.by_cell[cell]))
                if item['scope']=='CONNECTED NONBUILDING':
                    row['geometricStatus']='NONBUILDING / UNDERGROUND';rows.append(row);continue
                anchor=placements.get(cell)
                if not anchor:
                    row['reason']='; '.join(sorted(set(failures[cell]))) or 'No usable reciprocal route to street geometry';rows.append(row);continue
                try:
                    r,offset,dz=anchor['transform'];room,levels,used,errors=self.structure(cell)
                    body=np.concatenate([self.tris(s) for s in anchor['shells']])
                    floors=self.measure(room,levels,body,r,offset,dz,spacing,self.ground_at(anchor['root']),min_area=4096)
                    if not floors:raise ValueError('No architectural floor band large enough for samples')
                    row.update(registration={'rotation':r.tolist(),'offset':offset.tolist(),'dz':dz},
                        root=anchor['root'],anchorStreet=anchor['anchorStreet'],anchorInside=anchor['anchorInside'],
                        chainDepth=anchor['depth'],doorChain=anchor['path'],shellMatching=anchor['matching'],
                        shells=[{'refId':s['refId'],'recordId':s['recordId'],'source':s['source']} for s in anchor['shells']],
                        structuralReferences=len(used),structuralErrors=errors,doorPairDistances=self.door_metrics(cell,anchor),floors=floors)
                    for name in ('samples','aboveTerrain','missingCeiling','missingGround','outsideRoofFootprint','ceilingAboveRoof','severeOutside','roofOver64'):
                        row[name]=sum(f[name] for f in floors)
                    row['maxFootprintMissDistance']=max(f['maxFootprintMissDistance'] for f in floors)
                    row['maxRoofOverrun']=max(f['maxRoofOverrun'] for f in floors)
                    row['comparableRiseMismatch']=any(p['thresholdsComparable'] and abs(p['riseDifference'])>64 for p in row['doorPairDistances'])
                    incomplete=bool(errors) or row['missingGround']>row['samples']*.1 or row['missingCeiling']>row['samples']*.1
                    warning=row['outsideRoofFootprint'] or row['ceilingAboveRoof'] or row['comparableRiseMismatch']
                    row['geometricStatus']='REVIEW' if warning else 'INCOMPLETE' if incomplete else 'BELOW GROUND' if not row['aboveTerrain'] else 'SAMPLED FIT'
                    row['partialCoverage']=incomplete
                    row['registrationConfidence']='PROVISIONAL COMPOSITE' if anchor['matching']['composite'] else 'APPROXIMATE DOOR ANCHOR'
                except (ValueError,KeyError,IndexError,FileNotFoundError,StopIteration,struct.error) as error:row['reason']=str(error)
                rows.append(row)
                print(' ',cell,row['geometricStatus'],row.get('severeOutside',0),row.get('roofOver64',0),row.get('reason',''),flush=True)
            # Bound memory: placed arrays are cheap to reconstruct, shared model
            # geometry and on-disk BSA cache remain reusable between settlements.
            self.parts.clear()
            export_world(self,rows,output,spacing,final=False)
        export_world(self,rows,output,spacing,final=True)
        return rows


GEOMETRY_KEYS={'floorTriangles','worldSamples','outsideMask','severeMask','highMask','roofOutline'}


def compact(row):
    out={k:v for k,v in row.items() if k!='floors'}
    if 'floors' in row:out['floors']=[{k:v for k,v in f.items() if k not in GEOMETRY_KEYS} for f in row['floors']]
    return out


def export_world(audit,rows,output,spacing,final):
    output.mkdir(parents=True,exist_ok=True)
    metadata={'auditVersion':2,'complete':final,'config':audit.config,'content':audit.content,
        'townFilter':getattr(audit,'town_filter',None),
        'spacing':spacing,'assets':audit.assets.sources,'meshErrors':audit.mesh_errors,
        'limits':{'xyTolerance':128,'zTolerance':64,'floorBand':32,'minimumFloorBandArea':4096,
            'note':'Static installed records, including quest/conditional stages. General walkable structural surfaces, approximate reciprocal door registration, provisional composite shells. No native visuals, complete window coverage or apartment-overlap certification.'},
        'inventory':audit.inventory,'cells':[compact(x) for x in rows]}
    if final:
        metadata['exteriorParts']=[{'refId':r['refId'],'recordId':r['recordId'],'worldCell':c,
            'worldCellName':audit.cells[c]['name'],'source':r['source'],'family':exterior_family(audit.objects[r['recordId']])}
            for c,refs in audit.shells.items() for r in refs]
        metadata['teleportDoors']=len(audit.doors);metadata['reciprocallyPairedDoors']=len(audit.partners)
    (output/'summary.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2))
    with (output/'buildings.csv').open('w',newline='') as f:
        columns=('town','cell','scope','geometricStatus','streetDoorCount','chainDepth','structuralReferences','samples',
            'aboveTerrain','severeOutside','roofOver64','maxFootprintMissDistance','maxRoofOverrun',
            'comparableRiseMismatch','partialCoverage','reason','nativeVisual')
        writer=csv.DictWriter(f,fieldnames=columns,extrasaction='ignore');writer.writeheader();writer.writerows(rows)
    if final:
        # Raw geometry is for reproducible plans, not the published compact register.
        (output/'geometry.json').write_text(json.dumps(rows,ensure_ascii=False))


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--output',type=Path,required=True);p.add_argument('--spacing',type=int,default=64);p.add_argument('--towns',nargs='+')
    args=p.parse_args()
    if args.spacing<=0:p.error('--spacing must be positive')
    args.output.mkdir(parents=True,exist_ok=True);audit=WorldAudit(args.config,args.output)
    rows=audit.run_world(args.output,args.spacing,args.towns)
    print('DONE',len(rows),dict(Counter(r['geometricStatus'] for r in rows)),flush=True)


if __name__=='__main__':main()
