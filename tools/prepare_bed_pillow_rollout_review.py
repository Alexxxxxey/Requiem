"""Isolated, automated ordinary-Robert review of every installed bed model.

Uses the existing furniture viewer/owner. Samples every placed model/head-end
combination and bunk tier, with empty furniture and both loop variants/sexes.
Also reads all planned native references to verify winning record resolution.
Does not touch normal configuration, saves, dependency files or gameplay state.
"""
import argparse,json
from pathlib import Path
from prepare_bed_pillow_review import prepare
from build_bed_pillows import PROFILE,ROOT,measured_profiles
from build_settlement_schedules import render


def build(candidate,output,config,seconds=2,only_refs=None):
    prepare(candidate,output,config,2)
    cfg=json.loads(PROFILE.read_text());profiles=measured_profiles();models={m['record']:m for m in cfg['models']}
    chosen={}
    for p in cfg['placements']:
        if only_refs and p['ref'] not in only_refs:continue
        m=models[p['record']]
        for berth in ([1,2]if 'upperZ=' in profiles[m['source']]['body']else[1]):
            chosen.setdefault((p['ref']if only_refs else m['source'],p['headYaw'],berth),dict(master=p['ref'].split(':')[0],index=int(p['ref'].split(':')[1],16),cell=p['cell'],record=p['record'],kind='bed',berth=berth,poseOnly=True,stripEquipment=True,restLoop=True))
    rows=[]
    for empty,rig,variant in [(True,1,1),(False,1,1),(False,2,2)]:
        rows.extend(dict(row,emptyBed=empty,rig=rig,variant=variant)for row in chosen.values())
    scripts=output/'data/scripts/furniture_audit'
    source='local rows='+render(rows)+"\nrows.actorRecords={'brara morvayn','tuls valen'}\nrows.simulationScale=1\nreturn rows\n"
    (scripts/'manifest.lua').write_text(source)
    audit={'beds':[dict(master=p['ref'].split(':')[0],index=int(p['ref'].split(':')[1],16),cell=p['cell'],record=p['record'])for p in cfg['placements']],
           'deleted':[dict(master=ref.split(':')[0],index=int(ref.split(':')[1],16))for p in cfg['placements']for ref in p['pillows']]}
    (scripts/'world_manifest.lua').write_text('return '+render(audit)+'\n')
    global_path=scripts/'global.lua';s=global_path.read_text()
    s=s.replace('local actors,started,pending={},false,true','local actors,started,pending={},false,true\nlocal readyAt=nil;local elapsed=0;local worldChecked=false')
    s=s.replace("onUpdate=function()","onUpdate=function(dt)\n elapsed=elapsed+dt\n if readyAt and elapsed-readyAt>"+str(seconds)+" then\n  readyAt=nil\n  if cursor<#rows then cursor=cursor+1;pending=true else print('BP_REVIEW_DONE',#rows);readyAt=nil end\n end",1)
    s=s.replace('local row=rows[cursor];if not row then return end','local row=rows[cursor];if not row then return end\n rig=row.rig or rig\n if not worldChecked then\n  worldChecked=true\n  local audit=require(\'scripts.furniture_audit.world_manifest\');local beds,deleted=0,0\n  for _,r in ipairs(audit.beds)do\n   world.getCellByName(r.cell):getAll();local ref=object(r.index,r.master)\n   assert(ref and ref:isValid(),r.cell)\n   local model=require(\'openmw.types\').Activator.record(ref).model:lower():gsub(\'\\\\\',\'/\')\n   assert(model:find(r.record..\'.nif\',1,true),r.record..\' \'..model);beds=beds+1\n  end\n  for _,r in ipairs(audit.deleted)do local ok,ref=pcall(object,r.index,r.master);assert(not ok or not ref or not ref:isValid(),r.master..\':\'..r.index);deleted=deleted+1 end\n  print(\'BP_WORLD_PASS\',beds,deleted)\n end')
    s=s.replace('a:sendEvent(\'FReviewMoved\',{})',"if rows[cursor].emptyBed then a.enabled=false;readyAt=elapsed;print('BP_CAPTURE',cursor,'empty') else a:sendEvent('FReviewMoved',{})end")
    s=s.replace('eventHandlers={FReviewAction=',"eventHandlers={FReviewReady=function(d)readyAt=elapsed;print('BP_CAPTURE',cursor,d.group)end,FReviewAction=")
    global_path.write_text(s)
    actor=scripts/'actor.lua';s=actor.read_text().replace("print('FREVIEW_READY',job.serial,group,", "core.sendGlobalEvent('FReviewReady',{group=group});print('FREVIEW_READY',job.serial,group,")
    actor.write_text(s)
    # Use the existing collision-aware furniture camera for every room.
    player=scripts/'player.lua';s=player.read_text().replace('view.rotation,1,dt,false,offset','view.rotation,1,dt,false,offset');player.write_text(s)
    (output/'review.json').write_text(json.dumps(dict(cases=rows,ordinaryRobert=True,worldAudit=audit),indent=2)+'\n')
    print('Automated',len(rows),'native views;',len(chosen),'placed model/head/berth cases.')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--candidate',type=Path,required=True);p.add_argument('--output',type=Path,required=True)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--seconds',type=float,default=2)
    p.add_argument('--only-ref',action='append',help='Optional exact references for a placed follow-up')
    a=p.parse_args();build(a.candidate,a.output,a.config,a.seconds,a.only_ref)
