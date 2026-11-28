"""Reviewed ring response text only: master precedence, native IDs and quest logic."""
import hashlib,re
from build_ingredient_harvest_patch import Record,records,sub
from build_staff_records import ROOT,SOURCE,ADDONS
from native_ring_dialogue import (SPECS,TOPICS,EN_TEXT,NUCCIUS_NEW,EQUITY_NEW,BLACKJINX_OLD,BLACKJINX_NEW,EN_CHOICE,
    read_ring_dialogue_sources,read_ring_dialogue_overrides,build_dialogue_overrides,info_id,topic_id)

masters=[SOURCE.with_name(n) for n in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')]
hashes={p:hashlib.sha256(p.read_bytes()).digest() for p in masters}
dials,originals=read_ring_dialogue_sources(SOURCE)
assert set(originals)==set(SPECS)
# Authenticate actual sources and the quest/choice authority, not a parallel payload.
assert b'HT_EddieRing 100' in dict(originals['13183303663232616895'].fields)['BNAM']
assert dict(originals['5211249121351425077'].fields)['BNAM']==b'Choice "\xcf\xf0\xee\xe4\xee\xeb\xe6\xe8\xf2\xfc" 80'
assert b' 1 ' in dict(originals['5054101151312129195'].fields)['BNAM']
black=dict(originals['258030180245451464'].fields)
assert black['PNAM']==b'1801015442259206251\0' and black['NNAM']==b'22039284382638715866\0'
assert b'Journal HT_BlackJinx 100' in black['BNAM'] and b'Player->RemoveItem Ring_BlackJinx_uniq 1' in black['BNAM']
assert b'AddItem Ring_BlackJinx_uniq 1' in black['BNAM'] and black['BNAM'].endswith(b' 4')
for english in (False,True):
    groups=read_ring_dialogue_overrides(SOURCE,english)
    expected={info_id(row):row for _,rows in groups for row in rows}
    for dial,rows in groups:
        key=SPECS[info_id(rows[0])][1]
        assert topic_id(dial)==TOPICS[key][1 if english else 0]
        assert dial.flags==dials[key].flags and dial.unknown==dials[key].unknown
        assert [(t,v) for t,v in dial.fields if t!='NAME']==[(t,v) for t,v in dials[key].fields if t!='NAME']
        for row in rows:
            rid=info_id(row);old=originals[rid];new=dict(row.fields)
            assert (row.kind,row.flags,row.unknown)==(old.kind,old.flags,old.unknown)
            ignored={'NAME'}|({'BNAM'} if english and rid in EN_CHOICE else set())
            assert [(t,v) for t,v in row.fields if t not in ignored]==[(t,v) for t,v in old.fields if t not in ignored]
            text=new['NAME'].rstrip(b'\0').decode('cp1251')
            assert text==(EN_TEXT[rid] if english else dict(old.fields)['NAME'].rstrip(b'\0').decode('cp1251').replace(
                'Проблема в том, что оно сосет кровь прямо из тебя, каждый раз когда ты его используешь.',NUCCIUS_NEW).replace(
                'Проблема в том, что оно сосет кровь прямо из тебя, каждый раз, когда ты его используешь.',NUCCIUS_NEW).replace(
                'Но во время боя его можно использовать только один или два раза.',EQUITY_NEW).replace(BLACKJINX_OLD,BLACKJINX_NEW))
            assert '5%' not in text and '25%' not in text and '15%' not in text
            if english and rid in EN_CHOICE:
                shape=lambda s:re.sub(r'"[^"]*"','"CAPTION"',s.decode('cp1251').rstrip('\0'))
                assert shape(new['BNAM'])==shape(dict(old.fields)['BNAM'])
    sentinel=Record(b'BOOK',sub('NAME',b'unrelated\0'))
    built=build_dialogue_overrides([sentinel],groups)
    assert len(built)==8 and built[0].raw==sentinel.raw
    assert [r.raw for r in build_dialogue_overrides(built,groups)]==[r.raw for r in built]
    for name in ADDONS:
        if (name=='Requiem_EN.omwaddon')!=english:continue
        found={};topic=None
        for row in records(ROOT/name):
            if row.kind==b'DIAL':topic=topic_id(row)
            rid=info_id(row)
            if rid in expected:
                assert rid not in found and topic==TOPICS[SPECS[rid][1]][1 if english else 0]
                assert row.raw==expected[rid].raw;found[rid]=row
        assert set(found)==set(SPECS)
assert hashes=={p:hashlib.sha256(p.read_bytes()).digest() for p in masters}
print('PASS: exact4 reviewed RU/EN INFO IDs/3DIAL groups, source master precedence, text-only responses/EN Choice captions, PNAM/NNAM/conditions/quest/reward logic, all3 addons and idempotence')
