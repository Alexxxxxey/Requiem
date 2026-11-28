#!/usr/bin/env python3
"""Read-only winning item attribute audit, with Requiem LOAD normalization.

Includes native attribute buffs, absorption, damage/drain and restoration.
Loaded resources and confirmed acquisition are kept separate. Does not edit
game data, rebalance effects, launch the game or change third-party code.
"""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import json
from pathlib import Path
import re
import struct
import tempfile

from build_property_catalog import config_files, records, text
from check_project import library_runner
from extract_morrowind_enchanted_items import lua

ROOT=Path(__file__).resolve().parents[1]
ATTRIBUTE_IDS={17:'drainattribute',22:'damageattribute',74:'restoreattribute',79:'fortifyattribute',85:'absorbattribute'}
ATTRIBUTES=['strength','intelligence','willpower','agility','speed','endurance','personality','luck']
ITEMS={'WEAP','ARMO','CLOT','BOOK','ALCH'}

def decode_effects(fields):
    result=[]
    for tag,payload in fields:
        if tag!='ENAM':continue
        v=struct.unpack('<Hbb5i',payload)
        row=dict(zip(['nativeId','skillIndex','attributeIndex','range','area','duration','magnitudeMin','magnitudeMax'],v))
        row['id']=ATTRIBUTE_IDS.get(v[0],str(v[0]))
        if 0<=v[2]<len(ATTRIBUTES):row['affectedAttribute']=ATTRIBUTES[v[2]]
        result.append(row)
    return result

def extract(paths,encoding):
    winning={};providers=defaultdict(list);scripts={};evidence=defaultdict(list)
    grant=re.compile(r'\b(additem|placeatpc|placeitem|placeatme)\s*,?\s*(?:"([^"\r\n]+)"|([^\s,;]+))',re.I)
    for path in paths:
        for kind,fields,flags in records(path):
            f=dict(fields)
            def string(tag):return text(f.get(tag,b''),encoding)
            if kind=='SCPT':
                script=text(f.get('SCHD',b'')[:32],encoding).lower();scripts[script]=string('SCTX')
                for match in grant.finditer(scripts[script]):
                    evidence[(match[2] or match[3]).lower()].append({'kind':'SCPT','holder':script,'source':path.name,'action':match[1]})
                continue
            if kind=='INFO':
                for match in grant.finditer(string('BNAM')):
                    evidence[(match[2] or match[3]).lower()].append({'kind':'INFO','holder':string('INAM'),'source':path.name,'action':match[1]})
            if kind in {'NPC_','CREA','CONT','LEVI'}:
                rid=string('NAME').lower()
                for tag,payload in fields:
                    item=text(payload[4:36],encoding).lower() if tag=='NPCO' else text(payload,encoding).lower() if tag=='INAM' else None
                    if item:evidence[item].append({'kind':kind,'holder':rid,'source':path.name})
            elif kind=='CELL':
                # CELL NAME precedes FRMR; subsequent NAMEs are placed objects.
                cell=text(next(value for tag,value in fields if tag=='NAME'),encoding) or '<exterior>'
                placed=False
                for tag,payload in fields:
                    if tag=='FRMR':placed=True
                    elif placed and tag=='NAME':evidence[text(payload,encoding).lower()].append({'kind':'CELL','holder':cell,'source':path.name})
            if kind not in ITEMS|{'ENCH','SPEL'}:continue
            rid=string('NAME').lower()
            if not rid:continue
            key=kind,rid;providers[key].append(path.name)
            if flags&0x20 or 'DELE'in f:winning.pop(key,None);continue
            row={'id':rid,'kind':kind,'name':string('FNAM'),'model':string('MODL'),'icon':string('ITEX'),
                'mwscript':string('SCRI'),'enchant':string('ENAM').lower() if kind in ITEMS-{'ALCH'} else '',
                'source':path.name,'origin':providers[key][0],
                'effects':decode_effects(fields) if kind in {'ENCH','SPEL','ALCH'} else []}
            if kind=='ENCH':row['type']=struct.unpack('<i',f['ENDT'][:4])[0]
            if kind=='BOOK':row['isScroll']=struct.unpack('<i',f['BKDT'][8:12])[0]!=0
            winning[key]=row
    return winning,providers,scripts,evidence

def attribute_effects(effects):
    return [e for e in effects if e.get('id') in ATTRIBUTE_IDS.values()]

def audit(config,output):
    paths,encoding=config_files(config)
    winning,providers,scripts,evidence=extract(paths,encoding)
    tables={'ENCH':'enchantments','ALCH':'potions','BOOK':'books','SPEL':'spells'}
    initial={name:{} for name in list(tables.values())+['ingredients']}
    initial['contentFiles']=[line.strip()[8:].strip('"') for line in config.read_text().splitlines()
                             if line.strip().startswith('content=')]
    for (kind,rid),row in winning.items():
        if kind in tables:initial[tables[kind]][rid]=row
    with tempfile.TemporaryDirectory(prefix='requiem-attribute-items-') as raw:
        folder=Path(raw);inp,out=folder/'records.lua',folder/'runtime.json'
        inp.write_text('return '+lua(initial)+'\n')
        runner=folder/'run.lua'
        runner.write_text('arg={'+lua(str(inp))+','+lua(str(out))+'}\n'+
            'dofile("tools/audit_attribute_items.lua")\n')
        library_runner()(runner,True)
        loaded=json.loads(out.read_text())
    failures=[line for line in loaded['logs'] if re.search(r'ERROR|REGISTER FAILED|ALIAS TARGET MISSING|fail(?:ed|ures)=[1-9]',line)]
    if failures:raise ValueError('Incomplete LOAD replay: '+str(failures))
    found=[];cleared=[];generated=Counter()
    auxiliary={(row['kind'],row['id']) for row in loaded['externalPrerequisites']}
    for kind,name in [('ALCH','potions'),('BOOK','books')]:
        for rid,row in loaded[name].items():
            if (kind,rid) in winning or (name,rid) in auxiliary:continue
            generated[kind]+=1
            winning[kind,rid]={**row,'kind':kind,'origin':'LOAD:Requiem','source':'LOAD:Requiem',
                'effects':[],'mwscript':row.get('mwscript',''),'enchant':row.get('enchant','')}
    stat_script=re.compile(r'\b(?:mod|set)(?:strength|intelligence|willpower|agility|speed|endurance|personality|luck)\b',re.I)
    scripted=[];scripted_spells=[]
    cast=re.compile(r'\b(cast|addspell)\s*,?\s*(?:"([^"\r\n]+)"|([^\s,;]+))',re.I)
    for (kind,rid),original in winning.items():
        if kind not in ITEMS:continue
        row=loaded['potions'].get(rid,original) if kind=='ALCH' else loaded['books'].get(rid,original) if kind=='BOOK' else original
        source=original['effects'] if kind=='ALCH' else initial['enchantments'].get(original['enchant'],{}).get('effects',[])
        effects=row.get('effects',[]) if kind=='ALCH' else loaded['enchantments'].get(row.get('enchant'),{}).get('effects',[])
        raw_effects,final_effects=attribute_effects(source),attribute_effects(effects)
        entry={'id':rid,'name':row['name'],'kind':'scroll' if kind=='BOOK' and row['isScroll'] else kind,
            'origin':original['origin'],'winningSource':original['source'],'providers':providers[kind,rid],
            'enchantment':row.get('enchant',''),'effects':final_effects,'rawEffects':raw_effects,
            'evidence':evidence.get(rid,[])}
        museum=loaded['museumAliases'].get(rid)
        if museum:
            target=winning.get((kind,museum['targetId']))
            entry['museumTarget']=museum['targetId']
            entry['museumTargetAttributeEffects']=attribute_effects(loaded['enchantments'].get(target['enchant'],{}).get('effects',[])) if target else None
        if final_effects:found.append(entry)
        elif raw_effects:cleared.append(entry)
        script=original['mwscript'].lower()
        matches=stat_script.findall(scripts.get(script,''))
        if matches:scripted.append({'id':rid,'script':script,'commands':matches})
        for match in cast.finditer(scripts.get(script,'')):
            spell_id=(match[2] or match[3]).lower()
            payload=attribute_effects(loaded['spells'].get(spell_id,{}).get('effects',[]))
            if payload:scripted_spells.append({'id':rid,'script':script,'command':match[1].lower(),'spell':spell_id,'effects':payload})
    result={'status':'AUDITED / offline LOAD replay; native gameplay UNTESTED',
        'scope':dict(Counter(kind for kind,_ in winning if kind in ITEMS)),
        'generatedRecords':dict(generated),
        'method':{'effects':'Native Fortify/Absorb/Drain/Damage/Restore Attribute; custom pure bonuses are not raw attributes.',
            'loadReplay':'Actual passive compiler, Ten Pace, scroll/potion/alcohol/pure normalization, staff selectors and enabled RequiemSunsDusk LOAD patch; contact lists and other owned selectors projected from central profiles. Inert prerequisite MGEF metadata is stubbed, not a native engine test.',
            'limitations':'Not a running-save dump. External Lua-created items/scripts are not executed. Reviewed external prerequisites for unconditional companion suppression are modeled and listed separately, excluded from item scope. Reference evidence includes overrides/disabled/unreachable holders; it proves a content reference, not guaranteed availability. Bound/native and unused resource templates remain separate from confirmed distribution.'},
        'content':[{'file':p.name,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in paths],
        'scriptRegistrations':initial['contentFiles'],
        'sunsDuskPatchApplied':loaded['sunsDuskPatchApplied'],
        'externalLoadPrerequisites':loaded['externalPrerequisites'],
        'boundArmorTemplatePolicy':{'source':'scripts/Requiem/bound_armor_global.lua',
            'nativeTemplates':['bound_boots','bound_gauntlet_right'],
            'policy':'Requiem generated non-cuirass armor explicitly clears template enchantments; native templates are not equipped by that path.'},
        'projectInputs':{name:hashlib.sha256((ROOT/name).read_bytes()).hexdigest() for name in [
            'tools/audit_attribute_items.py','tools/audit_attribute_items.lua','scripts/Requiem/balance_config.lua',
            'scripts/Requiem/content.lua','scripts/Requiem/channel_scroll_content.lua',
            'scripts/Requiem/potion_catalog_content.lua','scripts/Requiem/potion_replacements.lua','scripts/Requiem/skooma_rules.lua',
            'scripts/Requiem/alcohol_content.lua','scripts/Requiem/pure_bonus_migration.lua',
            'scripts/Requiem/staff_test_content.lua','scripts/Requiem/staff_profiles.lua',
            'scripts/Requiem/consumable_compat.lua','scripts/Requiem/reqtificator_generated.lua',
            'scripts/Requiem/museum_pickup_profiles.lua','scripts/Requiem/bound_armor_global.lua',
            'optional/requiem_suns_dusk/scripts/RequiemSunsDusk/content.lua',
            'optional/requiem_suns_dusk/scripts/RequiemSunsDusk/records.lua',
            'optional/requiem_suns_dusk/scripts/RequiemSunsDusk/balance_config.lua']},
        'findings':found,'clearedByLoad':cleared,'scriptCommands':scripted,'scriptSpellPayloads':scripted_spells,'loadLogs':loaded['logs']}
    output.mkdir(parents=True,exist_ok=True)
    (output/'audit.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
    with (output/'items.csv').open('w',encoding='utf-8-sig',newline='') as stream:
        writer=csv.writer(stream);writer.writerow(['id','name','kind','origin','winner','effect','attribute','min','max','duration','range','contentReferences','museumTarget','museumTargetHasAttributes'])
        for row in found:
            for e in row['effects']:writer.writerow([row['id'],row['name'],row['kind'],row['origin'],row['winningSource'],e['id'],e.get('affectedAttribute',''),e.get('magnitudeMin',e.get('magnitude')),e.get('magnitudeMax',e.get('magnitude')),e.get('duration',0),e.get('range',0),len(row['evidence']),row.get('museumTarget',''),bool(row.get('museumTargetAttributeEffects')) if row.get('museumTarget') else ''])
    with (output/'script_payloads.csv').open('w',encoding='utf-8-sig',newline='') as stream:
        writer=csv.writer(stream);writer.writerow(['item','script','command','spell','effect','attribute','min','max','duration'])
        for row in scripted_spells:
            for e in row['effects']:writer.writerow([row['id'],row['script'],row['command'],row['spell'],e['id'],e.get('affectedAttribute',''),e.get('magnitudeMin'),e.get('magnitudeMax'),e.get('duration')])
    print(json.dumps({'scope':result['scope'],'remaining':dict(Counter(r['kind'] for r in found)),
        'clearedByLoad':dict(Counter(r['kind'] for r in cleared)),'scriptCommands':scripted,
        'scriptSpellPayloads':[{'item':r['id'],'command':r['command'],'spell':r['spell']}for r in scripted_spells]},ensure_ascii=False))
    return result

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--output',type=Path,default=ROOT/'docs/audits/attribute_items')
    args=parser.parse_args();audit(args.config,args.output)
