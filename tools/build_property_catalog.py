#!/usr/bin/env python3
"""Read TES3 content in OpenMW cfg order; keep facts, proposals and manual review separate.
No game files are modified. Fail closed on unresolved masters and malformed data.
"""
import argparse
from collections import Counter, defaultdict
import csv
import hashlib
import json
from pathlib import Path
import re
import struct

SERVICES = ['Weapon','Armor','Clothing','Books','Ingredients','Picks','Probes','Lights',
            'Apparatus','RepairItem','Misc','Spells','MagicItems','Potions','Training',
            'Spellmaking','Enchanting','Repair']
PORTABLE = {'WEAP','ARMO','CLOT','BOOK','INGR','LOCK','PROB','LIGH','APPA','REPA','MISC','ALCH'}
OBJECT_TYPES = PORTABLE | {'NPC_','CREA','DOOR','CONT','ACTI','STAT','LEVC','LEVI'}
KINDS = {'RESIDENCE','SHOP','TAVERN','MANOR','FACTION_HALL','SERVICE','DUNGEON','OTHER','UNKNOWN'}
ACCESS = {'PUBLIC','PRIVATE','FACTION','MIXED','UNKNOWN'}

def subs(data):
    offset = 0
    while offset < len(data):
        if len(data)-offset < 8:
            raise ValueError('Truncated TES3 subrecord header')
        tag, size = struct.unpack_from('<4sI',data,offset)
        offset += 8
        if offset+size > len(data):
            raise ValueError('Truncated TES3 subrecord '+repr(tag))
        yield tag.decode('ascii'), data[offset:offset+size]
        offset += size

def records(path):
    with path.open('rb') as f:
        while header := f.read(16):
            if len(header) != 16:
                raise ValueError('Truncated record header: '+str(path))
            tag, size, _, flags = struct.unpack('<4sIII',header)
            data = f.read(size)
            if len(data) != size:
                raise ValueError('Truncated record: '+str(path))
            yield tag.decode('ascii'), list(subs(data)), flags

def text(value,encoding):
    return value.rstrip(b'\0').decode(encoding)

def config_files(config):
    dirs, names, encoding = [], [], 'cp1251'
    for raw in config.read_text().splitlines():
        line = raw.strip()
        if line.startswith('data='):
            dirs.append(Path(line[5:].strip('"')))
        elif line.startswith('encoding='):
            encoding = line.split('=',1)[1].replace('win','cp')
        elif line.startswith('content='):
            name = line[8:]
            if Path(name).suffix.lower() in {'.esm','.esp','.omwaddon','.omwgame'}:
                names.append(name)
        elif line.startswith(('config=','data-local=')):
            raise ValueError('Included configs/data-local require an explicit flattened cfg')
    paths = []
    for name in names:
        found = None
        for directory in reversed(dirs):
            if not directory.is_dir():
                continue
            found = next((p for p in directory.iterdir() if p.name.lower()==name.lower()),None)
            if found:
                break
        if not found:
            raise FileNotFoundError(name)
        paths.append(found)
    if not paths:
        raise ValueError('No TES3 content in config')
    return paths,encoding

def identity(number,masters,filename):
    parent,index = number >> 24, number & 0xffffff
    if parent > len(masters):
        raise ValueError('Invalid FRMR master index')
    return (masters[parent-1].lower() if parent else filename.lower())+':'+format(index,'06x')

def extract(paths,encoding):
    objects,cells,refs,manifest = {},{},{},[]
    loaded = set()
    for path in paths:
        masters = []
        manifest.append({'file':path.name,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
        for kind, entries, flags in records(path):
            fields = dict(entries)
            if kind == 'TES3':
                masters = [text(v,encoding) for k,v in entries if k=='MAST']
                missing = [m for m in masters if m.lower() not in loaded]
                if missing:
                    raise ValueError('Missing/out-of-order masters for '+path.name+': '+str(missing))
            elif kind in OBJECT_TYPES:
                rid = text(fields.get('NAME',b''),encoding).lower()
                if not rid:
                    raise ValueError('Object without ID')
                if 'DELE' in fields or flags & 0x20:
                    objects.pop(rid,None)
                    continue
                obj = {'recordId':rid,'type':kind,'name':text(fields.get('FNAM',b''),encoding),
                       'model':text(fields.get('MODL',b''),encoding),'source':path.name}
                if kind == 'NPC_':
                    mask = struct.unpack_from('<I',fields['AIDT'],8)[0] if 'AIDT' in fields else 0
                    services = [s for i,s in enumerate(SERVICES) if mask & (1<<i)]
                    if 'DODT' in fields:
                        services.append('Travel')
                    barter_bits = sum(1<<i for i in list(range(11))+[12,13])
                    if mask & barter_bits:
                        services.append('Barter')
                    obj.update(classId=text(fields.get('CNAM',b''),encoding).lower(),
                               factionId=text(fields.get('ANAM',b''),encoding).lower(),services=sorted(services))
                objects[rid] = obj
            elif kind == 'CELL':
                split = next((i for i,(k,_) in enumerate(entries) if k in {'FRMR','MVRF'}),len(entries))
                header = dict(entries[:split])
                name = text(header.get('NAME',b''),encoding)
                bits,x,y = struct.unpack('<Iii',header['DATA'])
                cid = name.lower() if bits & 1 else '@exterior:'+str(x)+','+str(y)
                cells[cid] = {'cellId':cid,'name':name,'interior':bool(bits & 1),
                              'source':path.name,'deleted':'DELE' in header or bool(flags & 0x20)}
                current,moved = None,None
                def flush():
                    if current is not None:
                        # FRMR records replace the whole reference, rather than field-merge.
                        refs[current['refId']] = current
                for tag,value in entries[split:]:
                    if tag == 'MVRF':
                        flush(); current=None
                        moved = {'refId':identity(struct.unpack('<I',value)[0],masters,path.name)}
                    elif tag == 'CNDT' and moved is not None:
                        mx,my = struct.unpack('<ii',value)
                        moved['cellId']='@exterior:'+str(mx)+','+str(my)
                    elif tag == 'FRMR':
                        flush()
                        refid=identity(struct.unpack('<I',value)[0],masters,path.name)
                        if moved and (moved['refId']!=refid or 'cellId' not in moved):
                            raise ValueError('Invalid MVRF/FRMR pair')
                        current={'refId':refid,'cellId':moved['cellId'] if moved else cid,
                                 'source':path.name,'recordId':'','count':1}
                        moved=None
                    elif current is not None:
                        strings={'NAME':'recordId','ANAM':'ownerNpcId','CNAM':'ownerFactionId',
                                 'BNAM':'ownerGlobal','DNAM':'destCell','KNAM':'keyId'}
                        if tag in strings:
                            current[strings[tag]]=text(value,encoding).lower()
                        elif tag in {'INDX','NAM9','FLTV'}:
                            current[{'INDX':'factionRank','NAM9':'count','FLTV':'lockLevel'}[tag]]=struct.unpack('<i',value)[0]
                        elif tag in {'DATA','DODT'}:
                            current['position' if tag=='DATA' else 'destinationPosition']=list(struct.unpack('<6f',value))
                        elif tag=='DELE':
                            current['deleted']=True
                flush()
        loaded.add(path.name.lower())
    grouped=defaultdict(list)
    for ref in refs.values():
        if not ref.get('deleted') and ref['count']>0:
            grouped[ref['cellId']].append(ref)
    return objects,cells,grouped,manifest

def tokens(value):
    return set(re.findall(r'[^\W_]+',value.lower().replace("'s",''),flags=re.UNICODE))

def summarize(cell,refs,objects,rules):
    out=dict(cell,refs=[],npcs=[],doors=[],ownership={},unknownRecordIds=[])
    groups=defaultdict(Counter)
    for ref in sorted(refs,key=lambda r:r['refId']):
        obj=objects.get(ref['recordId'])
        if not obj:
            out['unknownRecordIds'].append(ref['recordId']); continue
        out['refs'].append(dict(ref,type=obj['type']))
        if obj['type']=='NPC_':
            candidate=tokens(obj['name']) | tokens(obj['recordId'])
            candidate={t for t in candidate if len(t)>=rules['minimumNameTokenCharacters'] and t not in rules['ignoredNameTokens']}
            cellwords=tokens(cell['name'])
            full=any(tokens(v) and tokens(v)<=cellwords for v in [obj['name'],obj['recordId']])
            out['npcs'].append(dict(obj,refId=ref['refId'],nameMatch='FULL' if full else 'PARTIAL' if candidate & cellwords else 'NONE'))
        if obj['type']=='DOOR':
            out['doors'].append(ref)
        if obj['type']=='DOOR': category='doors'
        elif obj['type']=='CONT': category='containers'
        elif obj['type'] in PORTABLE: category='loose_items'
        elif obj['type'] in {'ACTI','STAT'}:
            words=tokens(' '.join([obj['recordId'],obj['name'],obj['model']]))
            if words & set(rules['bedTokens']): category='beds'
            elif words & set(rules['furnitureTokens']): category='furniture'
            else: continue
        else: continue
        owner=(ref.get('ownerNpcId',''),ref.get('ownerFactionId',''),ref.get('factionRank',-2))
        groups[category][owner]+=1
    for cat,count in sorted(groups.items()):
        out['ownership'][cat]=[{'ownerNpcId':o[0],'factionId':o[1],'factionRank':o[2],'refs':n} for o,n in sorted(count.items())]
    out['fingerprint']=hashlib.sha256(json.dumps(out,sort_keys=True,ensure_ascii=False).encode()).hexdigest()
    return out

def propose(cell,rules):
    name=cell['name'].lower(); evidence=[]; kind='UNKNOWN'; access='UNKNOWN'
    for rule in rules['kindRules']:
        matches=[t for t in rule['tokens'] if re.search(r'(?<!\w)'+re.escape(t)+r'(?!\w)',name)]
        if matches:
            kind,access=rule['kind'],rule['access']; evidence.append('name:'+matches[0]); break
    business=[n for n in cell['npcs'] if set(n['services']) & set(rules['businessServices'])]
    owners=[n['recordId'] for n in cell['npcs'] if n['nameMatch']=='FULL']
    if kind=='UNKNOWN' and business:
        kind='SHOP'; access='UNKNOWN'; evidence.append('service NPC; public access requires review')
    if kind=='SHOP' and any(o['ownerNpcId'] for o in cell['ownership'].get('beds',[])):
        access='MIXED'; evidence.append('shop + personally owned bed; zoning unreviewed')
    return {'kind':kind,'access':access,'ownerNpcIds':sorted(set(owners)),
            'factionId':'','reviewStatus':'PROPOSED','notes':'; '.join(evidence) or 'Insufficient evidence'}

def lua(value):
    if isinstance(value,str):
        # JSON escapes are not valid Lua 5.1 for controls; generated strings here contain no controls.
        if any(ord(c)<32 for c in value): raise ValueError('Control character in Lua output')
        return json.dumps(value,ensure_ascii=False)
    if isinstance(value,bool): return 'true' if value else 'false'
    if isinstance(value,list): return '{'+','.join(lua(x) for x in value)+'}'
    if isinstance(value,dict): return '{'+','.join('['+lua(k)+']='+lua(v) for k,v in sorted(value.items()))+'}'
    return str(value)

def generate(args):
    paths,encoding=config_files(args.config)
    rules=json.loads(args.rules.read_text())
    objects,cells,refs,manifest=extract(paths,encoding)
    facts={cid:summarize(c,refs[cid],objects,rules) for cid,c in sorted(cells.items()) if c['interior'] and not c['deleted']}
    reviews=json.loads(args.overrides.read_text()) if args.overrides.exists() else {}
    unknown=set(reviews)-set(facts)
    if unknown: raise ValueError('Overrides for missing cells: '+str(sorted(unknown)))
    catalog={}
    for cid,fact in facts.items():
        row=propose(fact,rules)
        if cid in reviews:
            review=reviews[cid]
            if 'kind' not in review and 'rest' not in review:
                raise ValueError('Empty manual review '+cid)
            # Rest admission is reviewed independently of general access/watch.
            # A rest-only review must never promote a proposed access policy.
            if 'kind' in review:
                if review['kind'] not in KINDS or review['access'] not in ACCESS or review['reviewStatus']!='REVIEWED':
                    raise ValueError('Invalid manual review '+cid)
                if any(o not in objects or objects[o]['type']!='NPC_' for o in review['ownerNpcIds']):
                    raise ValueError('Unknown NPC owner in '+cid)
                row.update({k:v for k,v in review.items() if k!='rest'})
                if review.get('sourceFingerprint')!=fact['fingerprint']:
                    row['reviewStatus']='STALE_REVIEW';row['access']='UNKNOWN'
            rest=review.get('rest')
            if rest:
                if rest['policy'] not in {'RESTRICTED','NATIVE'}:
                    raise ValueError('Invalid rest review '+cid)
                fresh=rest.get('sourceFingerprint')==fact['fingerprint']
                row['restPolicy']=rest['policy'] if fresh else 'UNKNOWN'
                row['restReviewStatus']='REVIEWED' if fresh else 'STALE_REVIEW'
        row['residentNpcIds']=sorted({n['recordId'] for n in fact['npcs']})
        catalog[cid]=row
    args.output.mkdir(parents=True,exist_ok=True)
    dump={'schemaVersion':1,'encoding':encoding,'content':manifest,
          'limitations':['content only: scripts, saves, runtime enabled state and rented beds are not evaluated',
                         'furniture is heuristic; ownership is not access permission'],
          'cells':facts}
    (args.output/'interior_facts.json').write_text(json.dumps(dump,ensure_ascii=False,indent=2)+'\n')
    (args.output/'catalog.json').write_text(json.dumps(catalog,ensure_ascii=False,indent=2)+'\n')
    with (args.output/'catalog_review.csv').open('w',newline='') as f:
        writer=csv.writer(f);writer.writerow(['cellId','kind','access','reviewStatus','owners','faction','notes','restPolicy','restReviewStatus'])
        for cid,r in catalog.items(): writer.writerow([cid,r['kind'],r['access'],r['reviewStatus'],','.join(r['ownerNpcIds']),r['factionId'],r['notes'],r.get('restPolicy','UNKNOWN'),r.get('restReviewStatus','UNREVIEWED')])
    args.lua_output.parent.mkdir(parents=True,exist_ok=True)
    args.lua_output.write_text('-- Generated by build_property_catalog.py; consumers enforce only their reviewed policies.\nreturn '+lua({'schemaVersion':1,'content':manifest,'cells':catalog})+'\n')
    print(json.dumps({'interiors':len(facts),'reviews':dict(Counter(r['reviewStatus'] for r in catalog.values())),
                      'unknownRecords':sum(len(c['unknownRecordIds']) for c in facts.values()),'contentFiles':len(paths)}))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--rules',type=Path,default=Path('tools/property_rules.json'))
    p.add_argument('--overrides',type=Path,default=Path('docs/property/manual_reviews.json'))
    p.add_argument('--output',type=Path,default=Path('docs/property/generated'))
    p.add_argument('--lua-output',type=Path,default=Path('scripts/Requiem/property_catalog_data.lua'))
    generate(p.parse_args())
if __name__=='__main__': main()
