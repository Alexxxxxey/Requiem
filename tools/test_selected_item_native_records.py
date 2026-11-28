#!/usr/bin/env python3
"""Fourteen selected charged apparel sources: authentic links and inert data scope."""
import csv
import hashlib
import io
import json
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import records
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_apparel_overrides, read_apparel_config, read_apparel_source)
from build_staff_records import read_apparel_values, read_apparel_names
from native_ring_dialogue import APPAREL_NAME_SPECS
from test_apparel_enchantment_removal import clothing, with_fields
from test_shoe_speech_native_records import approved_name, assert_only_link

EXPECTED = {
    'amulet of levitating': ('levitate_en', 'requiem_amulet_levitation_en', 'Amulet of Levitating', 10, 225, 45),
    'amulet of water walking': ('water walking_en', 'requiem_amulet_waterwalk_en', 'Amulet of Water Walking', 2, 15, 3),
    'amulet of almsivi intervention': ('almsivi intervention_en', 'requiem_amulet_almsivi_en', 'Amulet of Almsivi Intervention', 63, 40, 8),
    'amulet of divine intervention': ('divine intervention_en', 'requiem_amulet_divine_en', 'Amulet of Divine Intervention', 62, 40, 8),
    'amulet of mark': ('mark_en', 'requiem_amulet_mark_en', 'Amulet of Mark', 60, 90, 18),
    'amulet of recall': ('recall_en', 'requiem_amulet_recall_en', 'Amulet of Recall', 61, 90, 18),
    'amulet of ashamanu (unique)': ("ashamanu's blessing", 'requiem_amulet_ashamanu_en', 'Amulet of Ashamanu', 70, 530, 106),
    'hawkshaw ring': ("tevral's hawkshaw_en", 'requiem_ring_hawkshaw_en', 'Hawkshaw Ring', 66, 25, 5),
    "ondusi's key": ("ondusi's open door_en", 'requiem_ring_ondusi_en', "Ondusi's Key", 13, 75, 15),
    "adusamsi's_ring": ('divine intervention_en', 'requiem_ring_adusamsi_en', "Adusamsi's Ring", 62, 40, 8),
    'detect_enchantment_ring': ('detect enchantment_en', 'requiem_ring_detect_ench_en', 'Ring of Detect Enchantment', 65, 250, 50),
    'mark_ring': ('markring_en', 'requiem_ring_mark_en', 'Ring of Mark', 60, 90, 18),
    'recall_ring': ('recallring_en', 'requiem_ring_recall_en', 'Ring of Recall', 61, 90, 18),
    'ring of telekinesis_unique': ('telekinesis_en', 'requiem_ring_distant_hand_en', 'Ring of Far-Reaching', 59, 30, 6),
}
LEARNABLE = {
    'amulet of almsivi intervention': 'item_almsivi',
    'amulet of divine intervention': 'item_divine',
    'amulet of mark': 'item_mark',
    'amulet of recall': 'item_recall',
    'amulet of water walking': 'item_waterwalking',
    'hawkshaw ring': 'item_open_novice',
    'mark_ring': 'item_mark',
}
HELD = {'amulet of levitating', 'amulet of water walking',
        'detect_enchantment_ring', 'ring of telekinesis_unique'}
RING_SOURCES = {'hawkshaw ring': (2, 10), "ondusi's key": (20, 10),
                "adusamsi's_ring": (30,150), 'detect_enchantment_ring': (30,150),
                'mark_ring': (100,150), 'recall_ring': (100,150),
                'ring of telekinesis_unique': (51,150)}
RING_STYLES = {
    'hawkshaw ring': (b'c\\C_Ring_common02.NIF\0',b'c\\tx_ring_common02.tga\0'),
    "ondusi's key": (b'c\\C_Ring_common02.NIF\0',b'c\\tx_ring_common02.tga\0'),
    "adusamsi's_ring": (b'c\\C_Ring_expensive_3.NIF\0',b'c\\tx_ring_expensive03.tga\0'),
    'detect_enchantment_ring': (b'c\\C_Ring_expensive_3.NIF\0',b'c\\tx_ring_expensive03.tga\0'),
    'mark_ring': (b'c\\C_Ring_expensive_1.NIF\0',b'c\\tx_ring_expensive01.tga\0'),
    'recall_ring': (b'c\\C_Ring_expensive_3.NIF\0',b'c\\tx_ring_expensive03.tga\0'),
    'ring of telekinesis_unique': (b'c\\C_Ring_expensive_3.NIF\0',b'c\\tx_ring_expensive03.tga\0'),
}
SOURCE_EFFECTS = {
    'hawkshaw ring': [(66,-1,-1,0,0,10,10,10)],
    "ondusi's key": [(13,-1,-1,1,0,1,50,50)],
    "adusamsi's_ring": [(62,-1,-1,0,0,1,1,1)],
    'detect_enchantment_ring': [(65,-1,-1,0,0,10,100,100)],
    'mark_ring': [(60,-1,-1,0,0,1,1,1)],
    'recall_ring': [(61,-1,-1,0,0,1,1,1)],
    'ring of telekinesis_unique': [(59,-1,-1,0,0,5,25,25)],
}
ONDUSI_REWARDS = {
    '10228523674922289': ('Bloodmoon.esm', b'Journal HT_DwemerLaw 100\r\nJournal HT_DwemerLaw 130', 5),
    '2951510500150015041': ('Bloodmoon.esm', b'Journal HT_ChroniclesNchuleft 100\r\nJournal HT_DwemerLaw 120', 5),
    '260551696074030628': ('Bloodmoon.esm', b'Journal HT_FireAndFaith 100\r\nJournal HT_DwemerLaw 110', 5),
    '146275881698113567': ('Morrowind.esm', b'Set givenReward to 1', 4),
}
ADUSAMSI_ESCAPE = {'16233134641241211382':45,'2359534103050821244':40,'2318122080290229899':50}
ADUSAMSI_REWARDS = {'217524727150644157':55,'55971413168782832':50}
ADUSAMSI_MISSING = '5088270721782021269'
DETECT_GRANTS = {'12249215252745012615','1578829326764123625'}
DISTANT_REWARDS = {'215353838119514689':100,'8193242452988327024':105}
UTILITY_INFO_IDS = set(ADUSAMSI_ESCAPE) | set(ADUSAMSI_REWARDS) | {ADUSAMSI_MISSING} | DETECT_GRANTS | set(DISTANT_REWARDS)


def main():
    config = read_apparel_config()
    assert len(config) == 283 and sum('replacement' in p for p in config.values()) == 272
    selected = {rid: config[rid] for rid in EXPECTED}
    targets = {rid: value[1] for rid, value in EXPECTED.items()}
    assert len(set(targets.values())) == 14
    for rid, (original, private, name, *_rest) in EXPECTED.items():
        assert selected[rid] == {'type': 8 if rid in RING_SOURCES else 9,
                                 'enchantment': original, 'replacement': private}
        assert EN_NAMES[rid] == name and len(private) <= 31
    sources = {rid: clothing(rid, 8 if rid in RING_SOURCES else 9, value[0], localized=True)
               for rid, value in EXPECTED.items()}
    foreign = [clothing('foreign_' + str(i), 8 if rid in RING_SOURCES else 9, value[0], localized=True)
               for i, (rid, value) in enumerate(EXPECTED.items())]
    foreign += [clothing('amulet of health', 9, 'requiem_amulet_health_en', localized=True)]
    for english in (False, True):
        result = build_apparel_overrides(foreign, sources, english, targets)
        assert [r.raw for r in result[:len(foreign)]] == [r.raw for r in foreign]
        assert {r.rid for r in result[len(foreign):]} == set(EXPECTED)
        for row in result[len(foreign):]:
            assert_only_link(sources[row.rid], row, targets[row.rid], english_copy=english)
        assert [r.raw for r in build_apparel_overrides(result, sources, english, targets)] == [r.raw for r in result]
    # Wrong source type/link never acquires a channel by a similar display name.
    for kind in (0, 2):
        wrong = {rid: clothing(rid, kind, value[0]) for rid, value in EXPECTED.items()}
        try:
            build_apparel_overrides([], wrong, assignments=targets)
        except ValueError:
            pass
        else:
            raise AssertionError('wrong clothing subtype accepted')
    if SOURCE.is_file():
        masters = [SOURCE.with_name(n) for n in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm')]
        master_hashes = {p:hashlib.sha256(p.read_bytes()).digest() for p in masters}
        source = read_apparel_source(SOURCE, selected)
        native_enchants = {r.rid: r for r in records(SOURCE) if r.kind == b'ENCH' and r.rid in
                           {value[0] for value in EXPECTED.values()}}
        for rid, (original, private, _name, effect_id, charge, cost) in EXPECTED.items():
            assert source[rid].kind == b'CLOT' and source[rid].flags == (0x400 if rid == 'ring of telekinesis_unique' else 0)
            assert 'SCRI' not in dict(source[rid].fields)
            fields = dict(native_enchants[original].fields)
            assert struct.unpack('<4i', fields['ENDT']) == (2, cost, charge, 1)
            effects = [struct.unpack('<Hbb5i', field) for tag, field in native_enchants[original].fields if tag == 'ENAM']
            assert len(effects) == (2 if rid == 'amulet of ashamanu (unique)' else 1)
            assert effects[0][0] == effect_id
            if rid == 'amulet of ashamanu (unique)':
                assert effects == [(70,-1,-1,0,0,1,1,1), (75,-1,-1,0,0,5,5,5)]
            elif rid in RING_SOURCES:
                assert effects == SOURCE_EFFECTS[rid] and charge == 5 * cost
                value, capacity = RING_SOURCES[rid]
                fields = dict(source[rid].fields)
                assert fields['CTDT'] == struct.pack('<ifHH',8,0.1,value,capacity)
                assert (fields['MODL'],fields['ITEX']) == RING_STYLES[rid]
            elif rid not in HELD:
                assert effects == [(effect_id,-1,-1,0,0,1,1,1)]
                assert charge == 5 * cost
        # Source quest precedence is official-master order, not whichever base
        # dialogue happened to be read first. Approved display-name prose may
        # override responses, but never their conditions or result scripts.
        rewards, utility_infos, hawk_lists, mark_lists = {}, {}, set(), set()
        adusamsi_holder = False
        for master in masters:
            for row in records(master):
                fields = dict(row.fields)
                if row.kind == b'INFO':
                    info_id = fields['INAM'].rstrip(b'\0').decode('ascii')
                    if info_id in ONDUSI_REWARDS:
                        rewards[info_id] = (master.name,row)
                    if info_id in UTILITY_INFO_IDS:
                        utility_infos[info_id] = (master.name,row)
                elif master == SOURCE and row.kind == b'NPC_' and fields['NAME'].rstrip(b'\0').lower() == b'llaren terano':
                    assert any(t == 'NPCO' and v[4:].rstrip(b'\0').lower() == b"adusamsi's_ring" for t,v in row.fields)
                    adusamsi_holder = True
                elif master == SOURCE and row.kind == b'LEVI':
                    if any(t == 'INAM' and v.rstrip(b'\0').lower() == b'hawkshaw ring' for t,v in row.fields):
                        hawk_lists.add(row.rid)
                    if any(t == 'INAM' and v.rstrip(b'\0').lower() == b'mark_ring' for t,v in row.fields):
                        mark_lists.add(row.rid)
        assert hawk_lists == {'l_m_enchantitem_hlaalu_rank0','l_m_rings'}
        assert mark_lists == {'random_loot_special'} and adusamsi_holder
        assert set(rewards) == set(ONDUSI_REWARDS)
        reward_tail = (b'Player->AddItem "ondusi\'s key" 1\r\n'
                       b'Player->AddItem "amulet of admonition" 1\r\n'
                       b'Player->AddItem "second barrier belt" 1\r\n'
                       b'Player->AddItem "common_shoes_02_surefeet" 1')
        for info_id,(master_name,prefix,conditions) in ONDUSI_REWARDS.items():
            winning_name,row = rewards[info_id]
            fields = dict(row.fields)
            assert winning_name == master_name
            assert fields['ONAM'].rstrip(b'\0').lower() == b'baladas demnevanni'
            assert fields['BNAM'].startswith(prefix) and fields['BNAM'].endswith(reward_tail)
            assert b'Set givenReward to 1' in fields['BNAM']
            assert sum(t == 'SCVR' for t,v in row.fields) == conditions
            assert any(t == 'SCVR' and b'givenReward' in v for t,v in row.fields)
        assert set(utility_infos) == UTILITY_INFO_IDS
        for info_id,(master_name,row) in utility_infos.items():
            assert master_name == 'Morrowind.esm'
            fields = dict(row.fields)
            result = fields['BNAM'].lower()
            response = fields['NAME'].decode('cp1251').lower().replace('@','').replace('#','')
            if info_id in ADUSAMSI_ESCAPE:
                assert fields['ONAM'].rstrip(b'\0').lower() == b'adusamsi assurnarairan'
                assert b'player->removeitem "adusamsi\'s_ring" 1' in result
                assert b'journal ic27_oracle_a '+str(ADUSAMSI_ESCAPE[info_id]).encode() in result
                assert result.endswith(b'goodbye\r\ndisable')
                assert 'божественное вмешательство' in response
                assert any(t == 'SCVR' and b"adusamsi's_ring" in v.lower() for t,v in row.fields)
            elif info_id in ADUSAMSI_REWARDS:
                assert fields['ONAM'].rstrip(b'\0').lower() == b'lalatia varian'
                assert b'journal ic27_oracle '+str(ADUSAMSI_REWARDS[info_id]).encode() in result
                assert b'player->additem "adusamsi\'s_ring" 1' in result and result.endswith(b'goodbye')
            elif info_id == ADUSAMSI_MISSING:
                assert result == b'goodbye'
                assert any(t == 'SCVR' and b"adusamsi's_ring" in v.lower() for t,v in row.fields)
            elif info_id in DETECT_GRANTS:
                # The actual source uses an unquoted identifier, not a quoted alias.
                assert result == b'journal ic18_silver_staff 1\r\nplayer->additem detect_enchantment_ring 1\r\nplayer->additem gold_001 100'
                assert 'определения зачарованного' in response
            elif info_id in DISTANT_REWARDS:
                assert fields['ONAM'].rstrip(b'\0').lower() == b'big helende'
                assert b'player->additem "ring of telekinesis_unique" 1' in result
                assert b'journal "tg_ebonystaff" '+str(DISTANT_REWARDS[info_id]).encode() in result
                assert b'setpccrimelevel 0' in result and result.endswith(b'payfinethief')
                if info_id == '215353838119514689':
                    assert b'player->removeitem "ebony staff caper" 1' in result and b'player->additem "gold_001" 250' in result
                    assert 'на расстоянии' in response
                else:
                    assert 'хватать вещи' in response
        with tempfile.TemporaryDirectory(prefix='requiem-selected-item-') as directory:
            prices = read_apparel_values()
            names = read_apparel_names()
            for name in ADDONS:
                path = ROOT / name
                rows = list(records(path))
                assert struct.unpack_from('<I', dict(rows[0].fields)['HEDR'], 296)[0] == len(rows) - 1
                matches = [row for row in rows if row.kind == b'CLOT' and row.rid in EXPECTED]
                assert len(matches) == 14
                for row in matches:
                    assert_only_link(source[row.rid], row, targets[row.rid],
                                     english_copy=name == 'Requiem_EN.omwaddon',
                                     expected_value=prices[row.rid],
                                     expected_name=approved_name(names, row.rid, name == 'Requiem_EN.omwaddon'))
                # Private ENCH/MGEF are LOAD-owned; no duplicate active payload enters the addon.
                assert not any(row.kind in (b'ENCH', b'MGEF') and row.rid in targets.values() for row in rows)
                protected_info_ids = set(ONDUSI_REWARDS) | UTILITY_INFO_IDS
                # Only the two Kaye detection-ring grant responses have an
                # approved name correction. Every other selected-item quest
                # INFO remains absent; conditions/reward scripts stay exact.
                assert set(APPAREL_NAME_SPECS) & protected_info_ids == DETECT_GRANTS
                name_infos = [row for row in rows if row.kind == b'INFO'
                              and dict(row.fields)['INAM'].rstrip(b'\0').decode('ascii') in protected_info_ids]
                assert len(name_infos) == len(DETECT_GRANTS)
                assert {dict(row.fields)['INAM'].rstrip(b'\0').decode('ascii')
                        for row in name_infos} == DETECT_GRANTS
                for row in name_infos:
                    info_id = dict(row.fields)['INAM'].rstrip(b'\0').decode('ascii')
                    original = utility_infos[info_id][1]
                    assert (row.kind, row.unknown, row.flags) == (
                        original.kind, original.unknown, original.flags)
                    assert [(tag, value) for tag, value in row.fields if tag != 'NAME'] == [
                        (tag, value) for tag, value in original.fields if tag != 'NAME']
                    text = APPAREL_NAME_SPECS[info_id]['en' if name == 'Requiem_EN.omwaddon' else 'ru']
                    assert [value for tag, value in row.fields if tag == 'NAME'] == [text.encode('cp1251') + b'\0']
                copy = Path(directory) / name
                copy.write_bytes(path.read_bytes())
                assert build(copy, {}, {}, name == 'Requiem_EN.omwaddon', apparel=source,
                             apparel_assignments=targets) == path.read_bytes()
        assert {p:hashlib.sha256(p.read_bytes()).digest() for p in masters} == master_hashes
    reviews = json.loads((ROOT / 'tools/morrowind_enchanted_item_reviews.json').read_text())
    data = (ROOT / 'docs/data/morrowind_enchanted_items/amulet_review_20261020.csv').read_bytes()
    assert data.startswith(b'\xef\xbb\xbf')
    rows = list(csv.DictReader(io.StringIO(data.decode('utf-8-sig'))))
    assert len(rows) == 81 and all(row['review_status'] == 'IMPLEMENTED' for row in rows)
    data = (ROOT / 'docs/data/morrowind_enchanted_items/ring_review_20261022.csv').read_bytes()
    assert data.startswith(b'\xef\xbb\xbf')
    ring_rows = list(csv.DictReader(io.StringIO(data.decode('utf-8-sig'))))
    assert len(ring_rows) == 135 and sum(r['review_status'] == 'IMPLEMENTED' for r in ring_rows) == 131
    assert sum(r['review_status'] == 'UNREVIEWED' for r in ring_rows) == 4
    rows += [row for row in ring_rows if row['id'] in RING_SOURCES]
    for row in rows:
        if row['id'] not in EXPECTED:
            continue
        original, private, *_rest = EXPECTED[row['id']]
        assert row['enchantment_id'] == original and row['requiem_enchantment_id'] == private
        assert row['native_cast_type'] == 'on_use'
        assert row['proposed_mode'] == ('held_channel' if row['id'] in HELD else 'release')
        entry = reviews[row['id']]
        assert entry['reviewStatus'] == 'REVIEWED' and entry['balanceProfile'] == 'channelItems'
        key = LEARNABLE.get(row['id'])
        assert entry['disenchantable'] is (key is not None)
        assert entry['disenchantReason'] == ('reviewed-ordinary-active' if key else 'channel-item')
        assert entry['teachesArchetypes'] == ([key] if key else [])
        assert entry['artifact'] == entry['questItem'] == 'unknown'
        if row['id'] in RING_SOURCES:
            assert row['review_status'] == 'IMPLEMENTED'
            assert entry['classification'] == ('channel_ring' if row['id'] in HELD else 'release_ring')
    print('PASS: fourteen authenticated charged CLOT links, exact Ring8 fields/styles/Distant Hand0x400, original native payloads, winning Ondusi/Adusamsi/Detect/Distant rewards and promised functions, source lists, private LOAD ownership, all3 addons, idempotence and review81 amulets/131 rings')


if __name__ == '__main__':
    main()
