#!/usr/bin/env python3
"""Compare an immutable pre-pass snapshot with the current single armor owner.

Native records, source hashes and effect data are evidence, not a gameplay test.
The dated baseline is intentionally never overwritten by this command.
"""
import argparse
import csv
import json
from pathlib import Path
import struct
import tempfile

from armor_economy_values import ROOT, BOUND_IDS, read_armor_prices, lua_quote
from build_property_catalog import config_files
from build_ingredient_harvest_patch import one, records
from build_staff_records import ADDONS
from check_project import library_runner


def profiles(root):
    with tempfile.TemporaryDirectory(prefix='requiem-armor-audit-') as raw:
        temp=Path(raw);out=temp/'profiles.json';script=temp/'profiles.lua'
        script.write_text('''package.path=%s..'/?.lua;'..package.path
local b=require('scripts.Requiem.balance_config')
local function encode(v)
 local t=type(v)
 if t=='nil'then return'null'elseif t=='number'or t=='boolean'then return tostring(v)
 elseif t=='string'then return string.format('%%q',v):gsub('\\\n','\\n')end
 assert(t=='table',t);local array,n=true,0
 for k in pairs(v)do n=n+1;if type(k)~='number'then array=false end end
 local s={};if array then for _,x in ipairs(v)do s[#s+1]=encode(x)end;return'['..table.concat(s,',')..']'end
 local keys={};for k in pairs(v)do keys[#keys+1]=k end;table.sort(keys)
 for _,k in ipairs(keys)do s[#s+1]=encode(k)..':'..encode(v[k])end
 return'{'..table.concat(s,',')..'}'
end
local p={}
for family,group in pairs(b.enchantingMvp)do
 if type(group)=='table'then for _,row in ipairs(group.profiles or{})do
  if row.sourceArmorType~=nil then p[row.recordId]={family=family,profile=row}end
 end end
end
for _,row in ipairs(b.channelItems.profiles)do
 if row.sourceKind=='armor'then p[row.recordId]={family='channelItems',profile=row}end
end
local f=assert(io.open(%s,'w'));f:write(encode(p));f:close()
''' % (lua_quote(root),lua_quote(out)))
        library_runner()(script,True)
        return json.loads(out.read_text())


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--root',type=Path,default=ROOT)
    ap.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    ap.add_argument('--before',type=Path,default=ROOT/'docs/data/morrowind_armor/armor_economy_before_20261026.json')
    ap.add_argument('--out',type=Path,default=ROOT/'docs/data/morrowind_armor')
    args=ap.parse_args();before=json.loads(args.before.read_text());old={r['record_id']:r for r in before['rows']}
    current=read_armor_prices(args.root,config_files(args.config)[0]);authored=profiles(args.root)
    native={name:{r.rid:r for r in records(args.root/name)if r.kind==b'ARMO'}for name in ADDONS}
    rows=[]
    for rid,value in sorted(current.values.items()):
        base=old[rid];source=current.sources[rid];meta=current.metadata[rid]
        assert rid not in BOUND_IDS
        assert abs(meta['weight']-base['logical_weight'])<1e-7,(rid,'weight changed')
        for name,items in native.items():
            assert struct.unpack_from('<i',one(items[rid].fields,'AODT',24),8)[0]==value,(rid,name)
        item=authored.get(rid,{});profile=item.get('profile',{})
        rows.append(dict(record_id=rid,name=base['name'],source_master=current.provenance[rid],
            scope=base['scope'],armor_type=base['armor_type'],armor_class=base['class_'],
            quality_AR=base['equivalent_no_shield_ar'],logical_weight=base['logical_weight'],
            source_gold=base['source_value'],native_gold_before=base['native_value'],
            logical_gold_before=base['logical_value'],gold_after=value,
            logical_price_changed=value!=base['logical_value'],
            native_price_changed=value!=base['native_value'],
            effects_before=json.loads(base['effects']),effects_after=profile.get('effects',[]),
            profile_family=item.get('family',base['profile_family']),
            current_channel_profile=profile if item.get('family')=='channelItems'else{},
            learning=profile.get('disenchantable'),script=base['script'],
            price_family=meta['family'],exact_price=meta['exact']))
    assert len(rows)==410
    changed=[r for r in rows if r['logical_price_changed']]
    strength=[r for r in rows if r['effects_before']!=r['effects_after']]
    assert [r['record_id']for r in strength]==['daedric_helm_clavicusvile']
    for path,digest in current.hashes.items():assert before['hashes'][str(path)]==digest
    report={'status':'IMPLEMENTED; numeric TEST / NOT FINAL; native gameplay UNTESTED',
        'method':'Current native AODT prices verified against the actual existing Lua armor economy; immutable pre-pass snapshot and current central profile payloads. No rarity inferred from price/name/flags. See separate rarity evidence.',
        'counts':dict(audited=416,priced=410,bound_excluded=6,explicit_prices=sum(r['exact_price']for r in rows),
                      logical_prices_changed=len(changed),native_prices_changed=sum(r['native_price_changed']for r in rows),
                      stronger_profiles=len(strength)),
        'source_hashes':{str(k):v for k,v in current.hashes.items()},'rows':rows}
    args.out.mkdir(parents=True,exist_ok=True)
    (args.out/'armor_balance_20261026.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    with (args.out/'armor_balance_20261026.csv').open('w',encoding='utf-8-sig',newline='')as f:
        writer=csv.DictWriter(f,fieldnames=list(rows[0]));writer.writeheader()
        for row in rows:
            writer.writerow({k:json.dumps(v,ensure_ascii=False)if isinstance(v,(list,dict))else v for k,v in row.items()})
    current.verify_sources_unchanged()
    print('PASS: '+json.dumps(report['counts'])+';1230 native price observations; all logical weights and master hashes unchanged')


if __name__=='__main__':main()
