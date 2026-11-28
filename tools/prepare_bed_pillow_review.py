"""Prepare the existing opt-in furniture viewer for integrated bed pillows.

Fresh isolated OpenMW world; no normal cfg/save writes. Both review actors
use ordinary Robert (female/male Dunmer), without the optional body variant.
N/B change bed, R changes actor, V changes view and P changes motion phase.
"""
import argparse
import json
from pathlib import Path
import re
import shutil

from build_bed_pillows import PROFILE, ROOT
from build_offhand_throw_animation import read_kf, animation_keys
from build_settlement_schedules import render


def prepare(candidate,output,config,variant,side=False):
    cfg=json.loads(PROFILE.read_text());rows=[]
    for entry in cfg['placements']:
        model=next(m for m in cfg['models']if m['record']==entry['record'])
        from build_bed_pillows import measured_profiles
        for berth in ([1,2] if 'upperZ='in measured_profiles()[model['source']]['body']else[1]):
            rows.append(dict(master=entry['ref'].split(':')[0],index=int(entry['ref'].split(':')[1],16),cell=entry['cell'],
                             record=entry['record'],kind='bed',variant=variant,berth=berth,
                             poseOnly=True,stripEquipment=True,restLoop=True))
    data=output/'data';scripts=data/'scripts/furniture_audit';scripts.mkdir(parents=True,exist_ok=True)
    (scripts/'manifest.lua').write_text('local rows='+render(rows)+"\nrows.actorRecords={'brara morvayn','tuls valen'}\nrows.simulationScale=1\nreturn rows\n")
    for rig in ['xbase_anim','xbase_animkna']:
        keys=animation_keys(read_kf((candidate/'Animations'/rig/'requiem_bed_lowpillow.kf').read_bytes()))
        poses={}
        for key,start in keys.items():
            if not key.endswith(': start'):continue
            group=key[:-7];a,b,end=[keys[group+': '+k]for k in ['loop start','loop stop','stop']]
            times=[start,start+(a-start)*.25,start+(a-start)*.5,start+(a-start)*.75,a,(a+b)/2,b,b+(end-b)/3,b+2*(end-b)/3,end]
            poses[group]={'progress':[(t-start)/(end-start)for t in times]}
        from audit_furniture_placements import chunk_lua
        (scripts/(rig+'.lua')).write_text(chunk_lua('return '+render(poses)+'\n'))
    for name in ['global','actor','player']:
        shutil.copy2(ROOT/'tools'/('furniture_review_'+name+'.lua'),scripts/(name+'.lua'))
    if side:
        path=scripts/'global.lua';source=path.read_text();source=source.replace('=1,1,1,1,false,nil','=1,1,1,3,false,nil');path.write_text(source)
        path=scripts/'player.lua';source=path.read_text();source=source.replace('{180,160,220}','{0,155,18}');path.write_text(source)
    own_profiles=data/'scripts/Requiem';own_profiles.mkdir(parents=True,exist_ok=True)
    shutil.copy2(candidate/'bed_surfaces.lua',own_profiles/'bed_surfaces.lua')
    (data/'FurnitureAudit.omwscripts').write_text('GLOBAL: scripts/furniture_audit/global.lua\nCUSTOM: scripts/furniture_audit/actor.lua\nPLAYER: scripts/furniture_audit/player.lua\n')
    lines=['replace=data','replace=content','data="/Applications/OpenMW.app/Contents/Resources/resources/vfs-mw"']
    for line in config.read_text().splitlines():
        if not line.startswith(('data=','content=','encoding=','fallback-archive=')):continue
        if line.startswith('content=')and(line.lower().endswith('.omwscripts')or line.split('=',1)[1]in ['RequiemVisuals.omwaddon','RequiemBretonV4Preview.omwaddon']):continue
        lines.append(line)
    lines += [f'data="{candidate}"']
    if (candidate/'optional/requiem_cities').is_dir():
        lines.append(f'data="{candidate / "optional/requiem_cities"}"')
    lines += [f'data="{data}"','content=FurnitureAudit.omwscripts','no-grab=true']
    (output/'openmw.cfg').write_text('\n'.join(lines)+'\n')
    settings=(config.parent/'settings.cfg').read_text()
    for key,value in [('resolution x','1280'),('resolution y','720'),('window mode','0')]:
        settings=re.sub(re.escape(key)+r' = \d+',key+' = '+value,settings)
    (output/'settings.cfg').write_text(settings)
    (output/'review.json').write_text(json.dumps(dict(scope=__doc__,cases=rows,variant=variant,actors=['brara morvayn','tuls valen'],ordinaryRobert=True,sideView=side),indent=2)+'\n')
    print('Prepared',len(rows),'placed berths; N/B beds, R female/male, V view, P entry/rest/rise.')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--candidate',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--variant',type=int,choices=[1,2],default=2)
    p.add_argument('--side',action='store_true',help='Start with a low side camera on view3')
    a=p.parse_args();prepare(a.candidate,a.output,a.config,a.variant,a.side)
