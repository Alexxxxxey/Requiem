"""Export an opt-in native PLAYER walk for the three Cities interiors.

Read-only masters/addon/meshes; writes only the requested disposable review
folder. The generated manifest must never be added to the normal game profile.
Requires NumPy and the same installed sources as test_cities_interior_refit.py.
"""
import argparse
import json
import math
from pathlib import Path
import shutil
import struct
import tempfile

import numpy as np
from test_cities_interior_refit import TOKENS
from test_requiem_cities_placements import Scene, hull
from requiem_cities_fighters_guild import INSIDE as FIGHTERS_INSIDE, ENTRY_CORNER, WALL_POST

ROOT=Path(__file__).resolve().parents[1]
CASES=(('mages','Balmora, Guild of Mages',(-251,-507,5,261),(-450,-495,-250)),
       ('fighters','Balmora, Guild of Fighters',(-123,-379,133,389),(*FIGHTERS_INSIDE[:2],-122)),
       ('lucky','Balmora, Lucky Lockup',(0,256,512),(279,-259,1)))


def lua(value):
    if isinstance(value,str):return json.dumps(value)
    if isinstance(value,bool):return 'true' if value else 'false'
    if isinstance(value,(int,float)):return str(value)
    if isinstance(value,list):return '{'+','.join(map(lua,value))+'}'
    if isinstance(value,dict):return '{'+','.join(k+'='+lua(v) for k,v in value.items())+'}'
    raise TypeError(type(value))


def export(config,plugin,output,cache,split_floors=False,only=None):
    cases=[]
    stairs=json.loads((ROOT/'tools/data/requiem_cities_access_paths.json').read_text())
    for key,cell,levels,entry in CASES:
        if only and key not in only:continue
        scene=Scene(config,plugin,cache,cell=cell);objects={};obstacles=[]
        for i in scene.live:
            name=scene.name(i)
            if scene.kind(i) not in ('STAT','CONT','ACTI','APPA') or name in(ENTRY_CORNER,WALL_POST)or name.startswith(('in_hlaalu_','rqcity_mages_bay','rqcity_lucky_lockup_hall')):continue
            if scene.kind(i) not in ('CONT','APPA') and not any(word in name for word in TOKENS):continue
            if name=='rqcity_guild_enchanting_table' or 'mat' in name:continue
            parts=scene.transformed(i)
            if parts:objects[i]=np.concatenate([v[f] for v,f in parts]).reshape(-1,3)
        jobs=[]
        for z in levels:
            for i,vertices in objects.items():
                lo,hi=vertices.min(0),vertices.max(0)
                if hi[2]<z+12 or lo[2]>z+135:continue
                if abs(lo[2]-z)<=16:
                    obstacles.append(dict(floor=z,ref=i,polygon=hull(vertices[:,:2]).tolist(),bounds=[*map(float,lo[:2]),*map(float,hi[:2])]))
                elif scene.kind(i)!='CONT':continue
                name=scene.name(i)
                if not(scene.kind(i)=='CONT' or any(w in name for w in ('chair','bench','stool','table','desk','bed_','closet','cupboard','anvil'))):continue
                pose=scene.pose(i);c,s=math.cos(pose[5]),math.sin(pose[5]);rot=np.array([[c,s],[-s,c]])
                local=(vertices[:,:2]-pose[:2])@rot;l,h=local.min(0),local.max(0);points=[]
                for axis in (0,1):
                    # A small container on a broad table needs a standing
                    # candidate beyond its support, not inside the tabletop.
                    for outset in ((44,64,96)if scene.kind(i)=='CONT'and lo[2]>z+32 else(44,64)):
                        for sign in (-1,1):
                            for along in np.linspace(l[1-axis]+(h[1-axis]-l[1-axis])*.2,h[1-axis]-(h[1-axis]-l[1-axis])*.2,3):
                                q=(l+h)/2;q[axis]=(l[axis] if sign<0 else h[axis])+sign*outset;q[1-axis]=along
                                xy=q@rot.T+pose[:2];points.append([*map(float,xy),z+1])
                # A container can be used diagonally between neighbouring
                # furnishings; perpendicular mid-side samples alone miss it.
                for outset in (44,64):
                    for x in (l[0]-outset,h[0]+outset):
                        for y in (l[1]-outset,h[1]+outset):
                            xy=np.array([x,y])@rot.T+pose[:2];points.append([*map(float,xy),z+1])
                jobs.append(dict(ref=i,plugin=scene.origins[i],name=scene.name(i),floor=z,
                                 bed='bed_' in scene.name(i),points=points))
        if entry is None:
            dest=next(struct.unpack('<6f',r['DODT']) for r in scene.live.values() if 'DODT' in r and struct.unpack('<6f',r['DODT'])[2]<-500)
            entry=(dest[0],dest[1],levels[0]+1)
        all_points=[p for j in jobs for p in j['points']]+[entry]
        area=[min(p[0] for p in all_points)-160,max(p[0] for p in all_points)+160,
              min(p[1] for p in all_points)-160,max(p[1] for p in all_points)+160]
        residents=[dict(ref=i,plugin=scene.origins[i]) for i in scene.live if scene.kind(i)=='NPC_']
        parking=stairs['parking'].get('fighters' if key=='fighters_cellar' else key,[])
        cases.append(dict(key=key,cell=cell,nativeDoors=key in('fighters','mages'),reviewUnlockDoors=key in('fighters','mages'),entry=list(entry),entryFloor=min(levels,key=lambda z:abs(z-entry[2])),levels=list(levels),jobs=jobs,obstacles=obstacles,area=area,stairs=stairs.get(key,[]),residents=residents,parking=parking))
    if split_floors:
        split=[]
        for c in cases:
            for level in c['levels']:
                entry=c['entry']
                if abs(entry[2]-level)>18:
                    entry=next(r['points'][-1] for r in c['stairs'] if r['floorTo']==level)
                row={**c,'key':c['key']+'_floor_'+str(level).replace('-','m').replace('.','_'),'entry':entry,'entryFloor':level,
                     'jobs':[j for j in c['jobs'] if j['floor']==level]}
                split.append(row)
            if c['stairs']:
                start=min(c['levels'],key=lambda z:abs(c['entry'][2]-z))
                upper=sorted(z for z in c['levels'] if z>start)
                lower=sorted((z for z in c['levels'] if z<start),reverse=True)
                # Visit the upper chain and the lower chain, then the existing
                # automatic return rewalks the last flight in reverse.
                order=upper+list(reversed(upper[:-1]))+[start]+lower
                jobs=[]
                for z in order:
                    if z==start:point=c['entry']
                    else:point=next(r['points'][-1]for r in c['stairs']if r['floorTo']==z)
                    jobs.append(dict(id='stair_'+str(len(jobs)+1),name='physical stair landing',floor=z,points=[point]))
                split.append({**c,'key':c['key']+'_stairs','jobs':jobs})
        cases=split
    target=output/'tools';target.mkdir(parents=True,exist_ok=True)
    (target/'cities_access_audit_jobs.lua').write_text('return '+lua(cases)+'\n')
    (output/'cities_access_audit_jobs.json').write_text(json.dumps(cases,indent=2)+'\n')
    for name in ('cities_access_audit_player.lua','cities_access_audit_global.lua','cities_access_audit_routes.lua'):shutil.copyfile(ROOT/'tools'/name,target/name)
    (output/'CitiesAccessAudit.omwscripts').write_text('GLOBAL: tools/cities_access_audit_global.lua\nPLAYER: tools/cities_access_audit_player.lua\n')
    return {c['key']:len(c['jobs']) for c in cases}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--plugin',type=Path,default=ROOT/'optional/requiem_cities/Requiem_Cities.omwaddon')
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--cache',type=Path)
    parser.add_argument('--split-floors',action='store_true',help='Separate landing-to-fixture walks from an independent bidirectional stair chain.')
    parser.add_argument('--only',nargs='+',choices=[c[0]for c in CASES],help='Export only the selected current interiors.')
    args=parser.parse_args()
    if args.cache:args.cache.mkdir(parents=True,exist_ok=True);print(export(args.config,args.plugin,args.output,args.cache,args.split_floors,args.only))
    else:
        with tempfile.TemporaryDirectory(prefix='cities-access-') as cache:print(export(args.config,args.plugin,args.output,Path(cache),args.split_floors,args.only))


if __name__=='__main__':main()
