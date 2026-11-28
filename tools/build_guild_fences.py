#!/usr/bin/env python3
"""Own native referral/rumor/trade dialogue; never override an NPC or master."""
import argparse
import json
from pathlib import Path
import re
import struct
import tempfile

from build_ingredient_harvest_patch import ADDONS, Record, records, sub, header_count
from build_garding_duel import DEFAULT_SOURCE
from native_ring_dialogue import info_id, topic_id
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
# Retire the explicitly rejected authored record from our own addon builds.
# This is content cleanup, not save-state migration or topic unlearning.
RETIRED_INFO_IDS = {'req_fence_pelagiad_intro'}


def config(root=ROOT):
    with tempfile.TemporaryDirectory(prefix='requiem-guild-fences-') as directory:
        out=Path(directory)/'config.tsv'
        lua=Path(directory)/'read.lua'
        lua.write_text('local c=dofile('+json.dumps(str(Path(root)/'scripts/Requiem/balance_config.lua'))+').economy.guildFences\n'
            'local f=assert(io.open('+json.dumps(str(out))+',"w"))\n'
            'f:write(c.factionId,"\\t",c.discoveryStage,"\\t",c.topic.ru,"\\t",c.topic.en,"\\t",c.guildTopic.ru,"\\t",c.guildTopic.en,"\\n")\n'
            'for _,p in ipairs(c.profiles)do f:write(p.key,"\\t",p.recordId,"\\t",p.leaderId,"\\t",p.informantId,"\\t",p.minimumRank,"\\t",p.questId,"\\n")end\nf:close()')
        library_runner()(lua,True)
        rows=[line.split('\t') for line in out.read_text().splitlines()]
    faction,stage,ru,en,guild_ru,guild_en=rows[0]
    profiles=[]
    for key,npc,leader,informant,rank,quest in rows[1:]:
        rank=int(rank)
        assert 1<=rank<=10 and re.fullmatch('[a-z]+',key)
        assert len(quest.encode('ascii'))<32
        profiles.append(dict(key=key,recordId=npc,leaderId=leader,informantId=informant,
                             minimumRank=rank,questId=quest))
    assert len(profiles)==3 and len({p['recordId'] for p in profiles})==3
    return dict(faction=faction,stage=int(stage),topic={'ru':ru,'en':en},
                guildTopic={'ru':guild_ru,'en':guild_en},profiles=profiles)


def z(value):return value.encode('cp1251')+b'\0'
def dial(name,kind=0):return Record(b'DIAL',sub('NAME',z(name))+sub('DATA',bytes([kind])))
def response(rid,text,*,kind=0,stage=0,speaker=None,rank=None,faction=None,
             filters=(),result=None,previous='',next_id='',flag=None):
    data=struct.pack('<ii4b',kind,stage,-1,-1,rank-1 if rank is not None else -1,0)
    fields=[('INAM',z(rid)),('PNAM',z(previous)),('NNAM',z(next_id)),('DATA',data)]
    if speaker:fields.append(('ONAM',z(speaker)))
    if faction:fields.append(('DNAM',z(faction)))
    fields.append(('NAME',z(text)))
    for index,(condition,value) in enumerate(filters):
        fields.extend([('SCVR',z(str(index)+condition)),('INTV',struct.pack('<i',value))])
    if result:fields.append(('BNAM',z(result)))
    if flag:fields.append((flag,b'\x01'))
    return Record(b'INFO',b''.join(sub(t,v) for t,v in fields))


def source_facts(source,cfg):
    wanted={p[k] for p in cfg['profiles'] for k in ('recordId','leaderId','informantId')}
    found={};first={};topic=''
    for r in records(source):
        if r.kind==b'NPC_':
            fields=dict(r.fields);rid=fields['NAME'].rstrip(b'\0').decode('cp1251').lower()
            if rid in wanted:found[rid]=fields
        elif r.kind==b'DIAL':topic=topic_id(r)
        elif r.kind==b'INFO':first.setdefault(topic.lower(),info_id(r))
    assert set(found)==wanted,'Missing exact guild contact/leader/informant'
    for p in cfg['profiles']:
        for key in ('recordId','leaderId'):
            assert found[p[key]]['ANAM'].rstrip(b'\0').decode('ascii').lower()==cfg['faction']
    return first


def source_reply_groups(source,texts,language):
    specs={p['id']:p for p in texts.get('sourceReplies',[])}
    out=[];found=set();topic=None
    for row in records(source):
        if row.kind==b'DIAL':topic=row
        elif row.kind==b'INFO' and info_id(row) in specs:
            spec=specs[info_id(row)];fields=dict(row.fields)
            assert topic_id(topic)==spec['topic']
            assert fields['ONAM'].rstrip(b'\0').decode('ascii')==spec['speaker']
            assert '%PCRank %PCName' in fields['NAME'].decode('cp1251')
            edited=Record(row.kind,b''.join(sub(t,z(spec[language]) if t=='NAME' else v)
                                            for t,v in row.fields),row.unknown,row.flags)
            out.append((topic,[edited]));found.add(info_id(row))
    assert found==set(specs),'Missing exact reviewed guild response'
    return out


def groups(cfg,texts,language,first):
    fence_rows=[];rumor_rows=[];journals=[]
    for p in cfg['profiles']:
        key=p['key'];text=texts[key];base='req_fence_'+key
        eligible=[('1390',0)]  # Native Function_PcExpelled39 ==0, speaker's guild.
        discovered=('4JX3'+p['questId'],cfg['stage']) # Journal >= discovery stage.
        result=('if ( GetJournalIndex "'+p['questId']+'" < '+str(cfg['stage'])+' )\r\n'
                'Journal "'+p['questId']+'" '+str(cfg['stage'])+'\r\nendif\r\n'
                'AddTopic "'+cfg['guildTopic'][language]+'"')
        fence_rows.append(response(base+'_leader',text['leader'][language],speaker=p['leaderId'],
            rank=p['minimumRank'],faction=cfg['faction'],filters=eligible,result=result))
        fence_rows.append(response(base+'_trade',text['trade'][language],speaker=p['recordId'],
            rank=p['minimumRank'],faction=cfg['faction'],filters=eligible+[discovered]))
        rumor_rows.append(response(base+'_rumor',text['rumor'][language],speaker=p['informantId'],
            rank=p['minimumRank'],faction=cfg['faction'],filters=[discovered]))
        journals.append((dial(p['questId'],4),[
            response(base+'_name',text['title'][language],kind=4,flag='QSTN'),
            response(base+'_known',text['journal'][language],kind=4,stage=cfg['stage'],flag='QSTF')]))
    def link(rows,tail=''):
        ids=[info_id(r) for r in rows];out=[]
        for i,r in enumerate(rows):
            out.append(Record(r.kind,b''.join(sub(t,z(ids[i-1] if i else '') if t=='PNAM'
                else z(ids[i+1] if i+1<len(ids) else tail) if t=='NNAM' else v) for t,v in r.fields)))
        return out
    return [(dial(cfg['topic'][language]),link(fence_rows)),
            (dial(cfg['guildTopic'][language]),link(rumor_rows,first.get(cfg['guildTopic'][language].lower(),'')))]+[
                (d,link(rows)) for d,rows in journals]


def merge_groups(authored):
    # A text-only original INFO override can share the new rumor's topic.
    # Emit one header for that topic; preserve each original INFO's own links.
    result=[];positions={}
    for header,rows in authored:
        key=topic_id(header).lower()
        if key in positions:result[positions[key]][1].extend(rows)
        else:positions[key]=len(result);result.append((header,list(rows)))
    return result


def patch(original,authored,cfg):
    own={info_id(r) for _,rows in authored for r in rows}|RETIRED_INFO_IDS
    fence_topics={v.lower() for v in cfg['topic'].values()}|{p['questId'] for p in cfg['profiles']}
    guild_topics={v.lower() for v in cfg['guildTopic'].values()}
    out=[];i=1
    while i<len(original):
        row=original[i]
        if row.kind!=b'DIAL':
            assert not (row.kind==b'INFO' and info_id(row) in own),'Misgrouped guild INFO'
            out.append(row);i+=1;continue
        end=i+1
        while end<len(original) and original[end].kind==b'INFO':end+=1
        entries=original[i+1:end];topic=topic_id(row).lower()
        ours=[r for r in entries if info_id(r) in own]
        if topic in fence_topics:
            assert len(ours)==len(entries),'Unrelated INFO in owned guild topic'
        elif topic in guild_topics and ours:
            others=[r for r in entries if info_id(r) not in own]
            if others:out.extend([row]+others)
        else:
            assert not ours,'Unexpected guild INFO topic'
            out.extend(original[i:end])
        i=end
    for d,rows in authored:out.extend([d]+rows)
    return header_count(original[0],len(out)).raw+b''.join(r.raw for r in out)


def build(root=ROOT,source=DEFAULT_SOURCE):
    root=Path(root);cfg=config(root)
    texts=json.loads((root/'tools/native_guild_fences.json').read_text())
    assert set(texts)-{'sourceReplies'}=={p['key'] for p in cfg['profiles']}
    for entry in (texts[p['key']] for p in cfg['profiles']):
        for row in entry.values():
            for value in row.values():
                z(value)
                assert not re.search(r'(?i)\b(?:игрок\w*|player)\b|%PCName',value)
    for row in texts.get('sourceReplies',[]):
        for language in ('ru','en'):
            z(row[language])
            assert not re.search(r'(?i)\b(?:игрок\w*|player)\b|%PC\w*',row[language])
    first=source_facts(source,cfg);out={}
    for name in ADDONS:
        path=root/name;before=path.read_bytes();original=list(records(path))
        assert b''.join(r.raw for r in original)==before,'Concurrent addon edit'
        language='en' if name=='Requiem_EN.omwaddon' else 'ru'
        authored=merge_groups(groups(cfg,texts,language,first)+source_reply_groups(source,texts,language))
        out[path]=(before,patch(original,authored,cfg))
    return out


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,default=ROOT)
    parser.add_argument('--source',type=Path,default=DEFAULT_SOURCE)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args();out=build(args.root,args.source)
    changed=[p for p,(before,after) in out.items() if before!=after]
    for path,(before,_) in out.items():assert path.read_bytes()==before,'Concurrent addon edit'
    if args.check and changed:parser.error('Stale guild fence dialogue: '+', '.join(p.name for p in changed))
    if not args.check:
        for path in changed:
            before,after=out[path];assert path.read_bytes()==before,'Concurrent addon edit';path.write_bytes(after)
    print('PASS guild fence native dialogue: '+str(len(changed))+' addons '+('stale' if args.check else 'updated'))


if __name__=='__main__':main()
