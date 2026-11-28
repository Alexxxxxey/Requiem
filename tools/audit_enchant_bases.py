#!/usr/bin/env python3
"""Read-only native enchanting-base/soul snapshot; optional output under /tmp.

The companion Lua artifact contains native public enum values and capacities
converted from TES3 tenths. Actual eligibility must be checked by enchanting_rules.
"""
import argparse
from collections import Counter
import json
from pathlib import Path
import struct
import tempfile
from build_ingredient_harvest_patch import records
from check_project import library_runner
ROOT=Path(__file__).resolve().parents[1]
SOURCE=Path('/Users/aleksey/Games/The Elder Scrolls III Morrowind GOTY/Data Files')
OFFICIAL=('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')

def string(v): return v.split(b'\0')[0].decode('cp1251')
def native_capacity(record):
    fields=dict(record.fields)
    tag,fmt,offset={b'WEAP':('WPDT','<H',20),b'ARMO':('AODT','<i',16),
                    b'CLOT':('CTDT','<H',10)}[record.kind]
    return struct.unpack_from(fmt,fields[tag],offset)[0]/10
def lua(v):
    if isinstance(v,dict): return '{'+','.join('['+lua(str(k))+']='+lua(x) for k,x in v.items())+'}'
    if isinstance(v,list): return '{'+','.join(map(lua,v))+'}'
    if isinstance(v,str): return json.dumps(v,ensure_ascii=False)
    if v is True: return 'true'
    if v is False: return 'false'
    if v is None: return 'nil'
    return str(v)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--out',type=Path,default=Path('/tmp/requiem-enchant-comparison'))
    args=parser.parse_args(); args.out.mkdir(parents=True,exist_ok=True)
    # Read real Lua modules so additional approved craft-gap records are automatic.
    metadata=args.out/'base-metadata.tsv'
    with tempfile.TemporaryDirectory(prefix='req-enchant-base-metadata-') as folder:
        script=Path(folder)/'metadata.lua'
        script.write_text("package.path="+lua(str(ROOT/'?.lua'))+"..';'..package.path\n"
            "local f=assert(io.open("+lua(str(metadata))+",'w'))\n"
            "for id,v in pairs(require('scripts.Requiem.equipment_set_manifest').items)do "
            "f:write('manifest\\t',id,'\\t',tostring(v.craftable),'\\t',v.material or '', '\\n')end\n"
            "for id,v in pairs(require('scripts.Requiem.equipment_database').items)do "
            "if v.artifact then f:write('artifact\\t',id,'\\n')end end\n"
            "for id,v in pairs(require('scripts.Requiem.balance_config').enchantingMvp.staffs.bases)do "
            "f:write('staff\\t',id,'\\t',v.capacity,'\\n')end\nf:close()\n")
        library_runner()(script,True)
    craftable={};artifact=set();staffs={}
    for line in metadata.read_text().splitlines():
        row=line.split('\t')
        if row[0]=='manifest': craftable[row[1]]=row[2]=='true'
        elif row[0]=='artifact': artifact.add(row[1])
        elif row[0]=='staff': staffs[row[1]]=float(row[2])
    foreign=set(k for k,v in craftable.items() if v)
    winners={};creatures={};first={};refs=Counter();gems={};gmsts={};source_capacity={}
    masterpaths=[SOURCE/x for x in OFFICIAL]
    # Only explicitly approved craftable dependency records enter this audit.
    dependency_paths=[Path('/Users/aleksey/Games/mods/Tamriel Data (SD) 44537 26.08 2026-08-23T18-34Z 9AnoA0Zl/00 Data Files/Tamriel_Data.esm'),Path('/Users/aleksey/Games/mods/OAAB_Data-49042-2-6-2-1780155954/00 Core/OAAB_Data.esm')]
    for path in masterpaths+dependency_paths+[ROOT/'Requiem.omwaddon']:
        official=path.name in OFFICIAL
        for r in records(path):
            if r.kind in (b'WEAP',b'ARMO',b'CLOT'):
                fields=dict(r.fields);rid=string(fields['NAME']).lower()
                if official: source_capacity[rid]=native_capacity(r)
                if official or rid in winners or rid in foreign:
                    first.setdefault(rid,path.name)
                    winners[rid]=(path.name,r)
            elif r.kind==b'CREA' and (official or (path.name=='Requiem.omwaddon' and r.rid in creatures)):
                fields=dict(r.fields);rid=string(fields['NAME']).lower()
                data=fields['NPDT']; soul=struct.unpack_from('<i',data,52)[0]
                if soul>0: creatures[rid]={'id':rid,'power':soul,'soulValue':soul,'name':string(fields.get('FNAM',fields['NAME'])),'source':creatures.get(rid,{}).get('source',path.name),'winningSource':path.name,'mwscript':string(fields.get('SCRI',b'')),'baseHealth':struct.unpack_from('<i',data,40)[0]}
            elif r.kind==b'MISC' and official:
                fields=dict(r.fields);rid=string(fields['NAME']).lower()
                if rid.startswith('misc_soulgem_'):
                    gems[rid]={'id':rid,'name':string(fields.get('FNAM',fields['NAME'])),'baseValue':struct.unpack_from('<i',fields['MCDT'],4)[0],'source':path.name}
            elif r.kind==b'GMST' and path.name in (*OFFICIAL,'Requiem.omwaddon'):
                fields=dict(r.fields);rid=string(fields['NAME']).lower()
                if rid=='fsoulgemmult': gmsts[rid]=struct.unpack('<f',fields['FLTV'])[0]
            if official:
                if r.kind==b'CELL':
                    in_ref=False
                    for tag,v in r.fields:
                        if tag=='FRMR': in_ref=True
                        elif tag=='NAME' and in_ref:
                            refs[string(v).lower()]+=1
                elif r.kind in (b'NPC_',b'CREA',b'CONT'):
                    for tag,v in r.fields:
                        if tag=='NPCO': refs[string(v[4:]).lower()]+=1
                elif r.kind in (b'LEVI',b'LEVC'):
                    for tag,v in r.fields:
                        if tag in ('INAM','CNAM'): refs[string(v).lower()]+=1
    result=[]
    for rid,(path,r) in sorted(winners.items()):
        f=dict(r.fields); tag={b'WEAP':'WPDT',b'ARMO':'AODT',b'CLOT':'CTDT'}[r.kind];data=f[tag]
        capacity=native_capacity(r)
        if r.kind==b'WEAP': subtype=struct.unpack_from('<H',data,8)[0];kind='weapon';value=struct.unpack_from('<I',data,4)[0]
        elif r.kind==b'ARMO': subtype=struct.unpack_from('<i',data)[0];kind='armor';value=struct.unpack_from('<i',data,8)[0]
        else: subtype=struct.unpack_from('<i',data)[0];kind='clothing';value=struct.unpack_from('<H',data,10)[0]
        row={'id':rid,'kind':kind,'type':subtype,'enchantCapacity':capacity,'enchant':string(f.get('ENAM',b'')),'mwscript':string(f.get('SCRI',b'')),'name':string(f.get('FNAM',f['NAME'])),'source':first[rid],'winningSource':path,'craftable':craftable.get(rid,False),'artifact':rid in artifact,'nativeValue':value,'nativeReferences':refs[rid], 'availability':'craftable' if craftable.get(rid) else 'native-reference' if refs[rid] else 'unknown'}
        if rid in staffs: row['requiemStaffCapacity']=staffs[rid]
        result.append(row)
    for rid,soul in creatures.items():
        soul['nativeReferences']=refs[rid]
        soul['availability']='native-reference' if refs[rid] else 'unknown'
    for gem in gems.values():
        gem['captureCapacity']=gem['baseValue']*gmsts['fsoulgemmult']
        gem['nativeReferences']=refs[gem['id']]
    # Keep original-master offset/unit guards independent of Requiem's current
    # material rebalance. Winning addon capacities above are actual current data.
    by_id={row['id']:row for row in result}
    expected_capacity={'exquisite_ring_01':120,'daedric_towershield':225,
        'daedric claymore':21,'daedric_boots':26.3,'cephalopod_helm':100}
    for rid,expected in expected_capacity.items():
        assert abs(source_capacity[rid]-expected)<1e-8,(rid,source_capacity[rid],expected)
    assert len(by_id)==len(result),'Duplicate winning item identities'
    assert all(row['source'] in OFFICIAL or craftable.get(row['id']) for row in result),'Unapproved dependency import'
    assert creatures['mudcrab']['power']==5 and creatures['mudcrab']['baseHealth']>0
    assert creatures['golden saint']['power']==400 and creatures['golden saint']['baseHealth']>0
    assert gems['misc_soulgem_grand']['captureCapacity']==600
    out={'records':result,'souls':sorted(creatures.values(),key=lambda v:(v['power'],v['id'])),'gems':list(gems.values()),'metadata':{'nativeCapacityDivisor':10,'officialSources':list(OFFICIAL),'otherSources':'Only explicitly craftable equipment_set_manifest gap fills','availabilityNote':'References prove native distribution membership, not unrestricted acquisition; quest-only and reachable owners need manual review. Script additem-only bases may be unknown. Raw reference counts are evidence counts, not unique winning placed copies.','soulNote':'Soul strength is native CREA.NPDT soulValue; Requiem creature/daedra runtime stat rebalance does not replace it. BaseHealth=0 corpses are excluded as capture examples; unknown/generated summons are separate.','nativeSoulGemMultiplier':gmsts['fsoulgemmult']}}
    (args.out/'bases.json').write_text(json.dumps(out,ensure_ascii=False,indent=2)+'\n')
    (args.out/'bases.lua').write_text('return '+lua(out)+'\n')
    print('Native records',len(result),'positive souls',len(creatures),'external craft imports',sum(x['source'] not in OFFICIAL for x in result))
    print('Soul powers',sorted({x['power'] for x in creatures.values()}))
if __name__=='__main__':main()
