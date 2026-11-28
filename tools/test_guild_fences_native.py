"""Verify real own-addon dialogue/journal structure and exact unrelated bytes."""
import hashlib
import json
from pathlib import Path
import re
import struct
import tempfile

from build_guild_fences import ROOT, DEFAULT_SOURCE, ADDONS, RETIRED_INFO_IDS, config, source_facts, groups, source_reply_groups, merge_groups, patch, build
from build_ingredient_harvest_patch import records, one
from native_ring_dialogue import info_id, topic_id


def parse(data):
    with tempfile.TemporaryDirectory() as directory:
        p=Path(directory)/'test.omwaddon';p.write_bytes(data)
        return list(records(p))


cfg=config();texts=json.loads((ROOT/'tools/native_guild_fences.json').read_text())
original_hash=hashlib.sha256(DEFAULT_SOURCE.read_bytes()).digest()
first=source_facts(DEFAULT_SOURCE,cfg)
assert [p['minimumRank'] for p in cfg['profiles']]==[2,4,6]
for language in ('ru','en'):
    authored=merge_groups(groups(cfg,texts,language,first)+source_reply_groups(DEFAULT_SOURCE,texts,language))
    assert len({topic_id(d).lower() for d,_ in authored})==len(authored),'Repeated owned topic header'
    rows={info_id(r):r for _,entries in authored for r in entries}
    assert len(rows)==16 and not RETIRED_INFO_IDS.intersection(rows)
    assert '1537992043127627951' not in rows,'Original recruitment reply overridden'
    for row in rows.values():
        for tag,value in row.fields:
            if tag in ('PNAM','NNAM'):
                assert value.rstrip(b'\0').decode('ascii') not in RETIRED_INFO_IDS
    source_row=next(r for r in records(DEFAULT_SOURCE) if r.kind==b'INFO' and info_id(r)=='6024184862763024602')
    edited=rows['6024184862763024602']
    assert [(t,v) for t,v in edited.fields if t!='NAME']==[(t,v) for t,v in source_row.fields if t!='NAME']
    assert edited.flags==source_row.flags and edited.unknown==source_row.unknown
    if language=='ru':
        assert one(edited.fields,'NAME').rstrip(b'\0')==one(source_row.fields,'NAME').rstrip(b'\0').replace(b'%PCRank %PCName','чужеземец'.encode('cp1251'))
    for p in cfg['profiles']:
        base='req_fence_'+p['key'];leader=rows[base+'_leader'];trade=rows[base+'_trade'];rumor=rows[base+'_rumor']
        for row,speaker in [(leader,p['leaderId']),(trade,p['recordId']),(rumor,p['informantId'])]:
            assert one(row.fields,'ONAM').rstrip(b'\0').decode('ascii')==speaker
            assert struct.unpack('<ii4b',one(row.fields,'DATA'))[4]==p['minimumRank']-1
            assert one(row.fields,'DNAM').rstrip(b'\0').decode('ascii')==cfg['faction']
        assert one(leader.fields,'SCVR').rstrip(b'\0')==b'01390'
        assert one(leader.fields,'INTV')==struct.pack('<i',0)
        assert not any(t=='BNAM' for t,_ in trade.fields),'Trade response writes discovery'
        result=one(leader.fields,'BNAM').decode('cp1251')
        assert 'Journal "'+p['questId']+'" '+str(cfg['stage']) in result
        assert 'AddTopic "'+cfg['guildTopic'][language]+'"' in result
        assert any(t=='SCVR' and v.rstrip(b'\0')==('14JX3'+p['questId']).encode('ascii') for t,v in trade.fields)
        assert one(rumor.fields,'SCVR').rstrip(b'\0')==('04JX3'+p['questId']).encode('ascii')
        assert one(rows[base+'_known'].fields,'QSTF')==b'\x01'
        assert struct.unpack_from('<i',one(rows[base+'_known'].fields,'DATA'),4)[0]==cfg['stage']
        # Neither the leader's answer nor the journal spoils any fence identity.
        hidden=['Ладия','Ладией','Элмусса','Элмуссой','Натессе','Ladia','Elmussa','Natesse']
        for field in ('leader','journal'):
            assert not any(name.lower() in texts[p['key']][field][language].lower() for name in hidden)
    for _,entries in authored:
        for row in entries:
            text=one(row.fields,'NAME').rstrip(b'\0').decode('cp1251')
            assert not re.search(r'(?i)\b(?:игрок\w*|player)\b|%PCName',text)
            assert len(info_id(row))<32

for path,(before,after) in build().items():
    old,new=parse(before),parse(after)
    language='en' if path.name=='Requiem_EN.omwaddon' else 'ru'
    authored=merge_groups(groups(cfg,texts,language,first)+source_reply_groups(DEFAULT_SOURCE,texts,language))
    own_ids={info_id(r) for _,entries in authored for r in entries}|RETIRED_INFO_IDS
    own_topics={topic_id(d).lower() for d,_ in authored}
    def unrelated(rows):
        result=[];index=1
        while index<len(rows):
            row=rows[index]
            if row.kind==b'DIAL' and topic_id(row).lower() in own_topics:
                end=index+1
                while end<len(rows) and rows[end].kind==b'INFO':end+=1
                others=[r for r in rows[index+1:end] if info_id(r) not in own_ids]
                if others:result.extend([row.raw]+[r.raw for r in others])
                index=end
            else:
                assert not (row.kind==b'INFO' and info_id(row) in own_ids)
                result.append(row.raw);index+=1
        return result
    assert unrelated(old)==unrelated(new),'Unrelated record/order changed'
    assert not any(r.kind==b'INFO' and info_id(r) in RETIRED_INFO_IDS for r in new),'Rejected public intro retained'
    assert [r.raw for r in old if r.kind==b'NPC_']==[r.raw for r in new if r.kind==b'NPC_'],'NPC replacer fields overwritten'
    assert one(old[0].fields,'HEDR')[:296]==one(new[0].fields,'HEDR')[:296]
    assert [(k,v) for k,v in old[0].fields if k!='HEDR']==[(k,v) for k,v in new[0].fields if k!='HEDR']
    assert struct.unpack_from('<I',one(new[0].fields,'HEDR'),296)[0]==len(new)-1
    assert patch(new,authored,cfg)==after,'Not idempotent'
assert hashlib.sha256(DEFAULT_SOURCE.read_bytes()).digest()==original_hash
print('PASS guild fence native: RU/EN, ranks2/4/6, city-only hints, rejected public intro absent, original recruitment untouched, natural address with preserved native filters,16 INFOs, idempotence, all3 addon unrelated/NPC preservation; native gameplay UNTESTED')
