#!/usr/bin/env python3
"""Six final official apparel links/removal and their original quest mechanics."""
import hashlib
import struct
from pathlib import Path

from build_ingredient_harvest_patch import records
from build_staff_records import ADDONS, ROOT, SOURCE, read_apparel_config, read_apparel_source, read_apparel_values
from test_apparel_enchantment_removal import assert_clear_only
from test_shoe_speech_native_records import assert_only_link

# Source identity, file, raw flag, original ENCH, ENDT and ordered ENAM tuples.
AUTH = {
    'common_shoes_02_surefeet': ('Morrowind.esm', 0, 'surefeet_en_unique',
        (3,0,0,65534), [(83,20,-1,0,0,1,3,3)] * 2),
    "helseth's ring": ('Tribunal.esm', 0x2000, 'helseth_ring_en', (3,0,0,0),
        [(e,-1,-1,0,0,1,n,n) for e,n in ((68,100),(93,100),(99,100),(75,10),(77,10))]),
    "variner's ring": ('Tribunal.esm', 0, 'love_en', (2,32,160,1),
        [(44,-1,-1,1,0,5,1,50)]),
    'mazed_band_end': ('Tribunal.esm', 0, 'mazedband', (2,10,50,0),
        [(137,-1,-1,0,0,120,1,1)]),
    'bm_ring_aesliip': ('Bloodmoon.esm', 0x400, 'bm_aesliip', (3,0,0,0),
        [(79,-1,2,0,0,1,10,10),(81,-1,-1,0,0,1,75,75)]),
    'bm_ring_marksman': ('Bloodmoon.esm', 0, 'deadlyslay_en', (3,0,0,0),
        [(83,23,-1,0,0,1,20,20),(43,-1,-1,0,0,1,20,20)]),
}
PRICES = {'common_shoes_02_surefeet': (2,10), "helseth's ring": (10000,150),
          "variner's ring": (100,100), 'mazed_band_end': (30,150),
          'bm_ring_aesliip': (2500,600), 'bm_ring_marksman': (3000,150)}
SUREFEET_REWARDS = {b'10228523674922289',b'2951510500150015041',
                   b'260551696074030628',b'146275881698113567'}


def main():
    profiles = read_apparel_config()
    assert len(profiles) == 283 and sum('replacement' in p for p in profiles.values()) == 272
    assert profiles['mazed_band_end'] == {'type':8,'enchantment':'mazedband','sourceFile':'Tribunal.esm'}
    chosen = {rid:profiles[rid] for rid in AUTH}
    source = read_apparel_source(SOURCE, chosen)
    masters = [SOURCE.with_name(n) for n in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')]
    before = {p:hashlib.sha256(p.read_bytes()).digest() for p in masters}
    enchants, scripts, infos, evidence = {}, {}, {}, set()
    for path in masters:
        for row in records(path):
            f = dict(row.fields)
            if row.kind == b'ENCH': enchants[row.rid] = row
            elif row.kind == b'SCPT': scripts[f['SCHD'].split(b'\0')[0].lower()] = row
            elif row.kind == b'INFO': infos[f['INAM'].rstrip(b'\0')] = row
            elif row.kind in (b'NPC_',b'CREA',b'CONT'):
                holder=f['NAME'].rstrip(b'\0').lower()
                for expected,item,label in ((b'king hlaalu helseth',b"helseth's ring",'helseth_holder'),
                        (b'almalexia_warrior',b'mazed_band_end','barilzar_holder'),
                        (b'draugr_aesliip',b'bm_ring_aesliip','aesliip_holder'),
                        (b'contain_bm_hollowstump',b'bm_ring_marksman','raven_container')):
                    if holder == expected:
                        assert any(t=='NPCO' and v[4:].rstrip(b'\0').lower()==item for t,v in row.fields)
                        evidence.add(label)
    for rid,(file,flags,ench,endt,payload) in AUTH.items():
        row=source[rid];f=dict(row.fields)
        assert row.flags == flags
        assert struct.unpack_from('<HH',f['CTDT'],8) == PRICES[rid]
        assert f.get('SCRI',b'').rstrip(b'\0').lower() == (b'mazedbandend_script' if rid=='mazed_band_end' else b'')
        assert profiles[rid].get('sourceFile','Morrowind.esm') == file
        original=enchants[ench];ef=dict(original.fields)
        assert struct.unpack('<4i',ef['ENDT']) == endt
        assert [struct.unpack('<Hbb5i',v) for t,v in original.fields if t=='ENAM'] == payload
    # Exact winning book rewards, including expansion journal fixes, stay native.
    for rid in SUREFEET_REWARDS:
        f=dict(infos[rid].fields);result=f['BNAM'].rstrip(b'\0').lower()
        assert f['ONAM'].rstrip(b'\0').lower()==b'baladas demnevanni'
        for item in (b'common_shoes_02_surefeet',b"ondusi's key",b'amulet of admonition',b'second barrier belt'):
            assert b'player->additem "'+item+b'" 1' in result
        assert b'set givenreward to 1' in result
    for rid,stage in ((b'10228523674922289',b'130'),(b'2951510500150015041',b'120'),(b'260551696074030628',b'110')):
        assert b'journal ht_dwemerlaw '+stage in dict(infos[rid].fields)['BNAM'].lower()
    f=dict(infos[b'13713322272732317010'].fields)
    assert f['ONAM'].rstrip(b'\0').lower()==b'narisa adus'
    assert b'journal ms_blackdart 100' in f['BNAM'].lower() and b'player->additem "variner\'s ring" 1' in f['BNAM'].lower()
    f=dict(infos[b'14708102491166918715'].fields);result=f['BNAM'].lower()
    for text in (b'sethealth 0',b'journal bm_draugr 85',b'removeitem bm_ring_aesliip 1',b'player->additem bm_ring_aesliip 1',b'goodbye'):
        assert text in result
    assert 'силы# воли' in f['NAME'].decode('cp1251')
    # Teleport is on-equip, independent of removed native Summon Fabricant.
    script=scripts[b'mazedbandend_script'];text=dict(script.fields)['SCTX'].lower()
    for token in (b'short button',b'short messageon',b'short reset',b'short onpcequip',
                  b'if ( onpcequip == 1 )',b'getjournalindex tr_sothasil == 100',
                  b'set messageon to 2',b'set messageon to 1',b'getbuttonpressed',
                  b'player->positioncell 12, 219, -501, 0 "vivec, high fane"',
                  b'player->positioncell 3976, 4179, 12310, 0 "sotha sil, dome of sotha sil"'):
        assert token in text
    assert text.count(b'player->positioncell 0, -478, -645, 0 "mournhold temple: high chapel"') == 4
    assert b'cast ' not in text and b'addspell' not in text
    assert evidence == {'helseth_holder','barilzar_holder','aesliip_holder','raven_container'}
    prices = read_apparel_values()
    for name in ADDONS:
        rows=list(records(ROOT/name));targets=[r for r in rows if r.kind==b'CLOT' and r.rid in AUTH]
        assert len(targets)==6
        for row in targets:
            if row.rid=='mazed_band_end':
                assert_clear_only(source[row.rid],row,english_copy=name=='Requiem_EN.omwaddon',
                                  expected_value=prices[row.rid])
            else:
                assert_only_link(source[row.rid],row,profiles[row.rid]['replacement'],
                                 english_copy=name=='Requiem_EN.omwaddon',expected_value=prices[row.rid])
        assert not any(r.kind==b'SCPT' and dict(r.fields)['SCHD'].split(b'\0')[0].lower()==b'mazedbandend_script' for r in rows)
        assert not any(r.kind==b'ENCH' and r.rid in {a[2] for a in AUTH.values()} for r in rows)
    assert {p:hashlib.sha256(p.read_bytes()).digest() for p in masters}==before
    print('PASS: six exact official source payloads/prices/flags; Surefeet four winning book rewards, Variner family reward, Aesliip willpower/reward/death, Helseth/Raven/Barilzar holders; Barilzar ENAM-only removal with untouched on-equip teleport/state/three destinations/quest redirect; all3 addon links/native fields and unchanged official masters')


if __name__=='__main__':main()
