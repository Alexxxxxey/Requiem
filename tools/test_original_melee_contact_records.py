#!/usr/bin/env python3
"""Authenticate the approved original payloads and test link-only composition.

All addon outputs stay in temporary directories; original masters and production
addons remain read-only. Native gameplay is outside this parser/model check.
"""
import hashlib
import json
import re
from pathlib import Path
import struct
import tempfile

import build_staff_records as staff
import build_melee_handling as handling
from build_ingredient_harvest_patch import Record, records, one, sub, header_count

EXPECTED_IDS = frozenset('''adamantium_shortsword_db
ane_teria_mace_unique
axe_queen_of_bats_unique
bipolar blade
bipolar blade_x
bm frostgore
bm ice longsword_fg_unique
bm nordic silver axe_ber
bm nordic silver axe_spurius
bm nordic silver battleaxe_ber
bm nordic silver claymore_ber
bm nordic silver longsword_ber
bm nordic_longsword_tracker
bm reaver battle axe
bm winterwound dagger
bm_axe_heartfang_unique
bm_ebonylongsword_s
bm_hunterspear_unique
bm_mace_aevar_uni
bm_nordic_silver_lgswd_bloodska
bm_saber_seasplitter
claymore_agustas
claymore_iceblade_unique_x
cleaverstfelms
clutterbane
daedric dagger_mtas
daedric dagger_soultrap
daedric warhammer_ttgd
daedric warhammer_ttgd_x
daedric_crescent_unique
dagger of judgement
dagger_fang_unique_x
dagoth dagger
dwarven axe_soultrap
dwarven halberd_soultrap
dwarven mace_salandas
dwe_jinksword_curse_unique
ebony scimitar_her
ebony shortsword_soscean
ebony spear_hrce_unique
ebony war axe_elanande
erur_dan_spear_unique
gravedigger
karpal's friend
katana_goldbrand_unique_x
king's_oath
king's_oath_pc
lightofday_unique
mace of molag bal_unique_x
mace of slurring
mace of slurring_x
nerevarblade_01_flame
nordic claymore_stormfang
racerbeak
silver axe of paralysis
silver dagger_hanin cursed
silver spear_uvenim
silver staff of paralysis
silver sword of paralysis
steel spear snow prince
stendar_hammer_unique
stendar_hammer_unique_x
sword of almalexia
warhammer_rammekald_unique
we_stormforge
we_temreki
wind of ahaz'''.splitlines())
REVIEWED_IDS = {
    'nerevarblade_01_flame': 'trueflame', 'sword of almalexia': 'hopesfire',
    'bm_mace_aevar_uni': 'aevar', 'daedric warhammer_ttgd': 'veloth',
    'cleaverstfelms': 'felms', 'glass claymore_magebane': 'magebane',
    'daedric_crescent_unique': 'crescent', 'warhammer_crusher_unique': 'skullcrusher',
    'longsword_umbra_unique': 'umbra', 'stendar_hammer_unique': 'stendarr',
    'spear_mercy_unique': 'bitter_mercy', 'we_shimsil': 'shimsil',
    'we_illkurok': 'illkurok', 'we_stormforge': 'stormforge',
    'conoon_chodala_axe_unique': 'conoon', "airan_ahhe's_spirit_spear_uniq": 'spirit_spear',
    'widowmaker_unique': 'widowmaker', 'we_temreki': 'temreki',
    'daedric dagger_mtas': 'black_hands', 'ane_teria_mace_unique': 'ane_teria',
    'axe_queen_of_bats_unique': 'queen_bats', 'bipolar blade': 'bipolar',
    'mace of slurring': 'slurring', 'bm_hunterspear_unique': 'hunterspear',
    'steel spear snow prince': 'snow_prince', 'bm_axe_heartfang_unique': 'heartfang',
    'gravedigger': 'gravedigger', 'nordic claymore_stormfang': 'stormfang',
    'warhammer_rammekald_unique': 'rammekald', 'bm frostgore': 'frostgore',
    'lightofday_unique': 'lightofday', 'bm_nordic_silver_lgswd_bloodska': 'bloodskal',
    'bm_saber_seasplitter': 'seasplitter', "king's_oath": 'kings_oath',
    "king's_oath_pc": 'kings_oath_pc', 'glass dagger_symmachus_unique': 'symmachus',
    'ebony spear_blessed_unique': 'blessed_spear', 'fury': 'fury', 'greed': 'greed',
    'war_axe_airan_ammu': 'airan_ammu', 'bm_hunter_battleaxe_unique': 'hunter_axe',
    'sunder': 'sunder', 'keening': 'keening', 'fork_horripilation_unique': 'fork',
    'solvistapp': 'solvistapp', 'claymore_agustas': 'agustas', 'wind of ahaz': 'wind_ahaz',
    'clutterbane': 'clutterbane', 'racerbeak': 'racerbeak', "karpal's friend": 'karpal',
    'dagoth dagger': 'dagoth_dagger',
    'adamantium_shortsword_db': 'adamantium_wounds', 'bm_ebonylongsword_s': 'shadowsting',
    'bm ice longsword_fg_unique': 'stalhrim_flame', 'ebony scimitar_her': 'her_scimitar',
    'ebony shortsword_soscean': 'soscean', 'ebony war axe_elanande': 'elanande',
    'dwarven mace_salandas': 'suldreni', 'imperial shortsword severio': 'severio',
    'bm nordic silver longsword_cft': 'clanblade', 'silver spear_uvenim': 'uvenim',
    'bm reaver battle axe': 'blood_axe', 'bm winterwound dagger': 'winterwound',
    'dagger of judgement': 'judgement', 'dwe_jinksword_curse_unique': 'flawed_jinksword',
    'ebony spear_hrce_unique': 'veloth_malison', 'erur_dan_spear_unique': 'erud_dan_spear',
    'silver dagger_hanin cursed': 'ancient_silver_dagger', 'daedric dagger_bar': 'daedric_bite',
    'bm nordic_longsword_tracker': 'tracker_sword', 'bm nordic silver axe_spurius': 'spurius_axe',
    'bm nordic silver axe_ber': 'berserker_axe', 'bm nordic silver battleaxe_ber': 'berserker_battleaxe',
    'bm nordic silver claymore_ber': 'berserker_claymore', 'bm nordic silver longsword_ber': 'berserker_longsword',
    'daedric dagger_soultrap': 'souldrinker', 'dwarven axe_soultrap': 'dwemer_soul_axe',
    'dwarven halberd_soultrap': 'bthuangth_scythe', 'silver axe of paralysis': 'silver_fatigue_axe',
    'silver staff of paralysis': 'silver_fatigue_staff', 'silver sword of paralysis': 'silver_fatigue_sword',
}
SKULLCRUSHER = 'warhammer_crusher_unique'
NEW_SOURCE_OVERRIDES = {SKULLCRUSHER, 'sunder', 'keening', 'fork_horripilation_unique'}
CASTING_STAFFS = {
    'bm_ebony_staff_necro': 'requiem_staff_flesh_channel_en',
    'lucky_break': 'requiem_staff_lucky_break_en',
}


def changed(row, tag, value):
    return Record(row.kind, b''.join(sub(key, value if key == tag else old)
                                   for key, old in row.fields), row.unknown, row.flags)


def reject(function, *args):
    try:
        function(*args)
    except ValueError:
        return
    raise AssertionError('Unauthenticated original melee payload was accepted')


def content_profiles():
    with tempfile.TemporaryDirectory(prefix='requiem-original-content-facts-') as directory:
        output = Path(directory) / 'effects.tsv'
        script = Path(directory) / 'effects.lua'
        script.write_text('local c=dofile(%s)\nlocal f=assert(io.open(%s,"w"))\n'
                          'for _,p in ipairs(c.profiles)do\n'
                          ' f:write("profile\\t",p.recordId,"\\t",p.cost,"\\t",p.charge,"\\t",tostring(p.isAutocalc),"\\n")\n'
                          ' f:write("source\\t",p.recordId,"\\t",p.sourceEnchantmentId,"\\t",p.sourceENDTHex,"\\t",table.concat(p.sourceEffectBytesHex,","),"\\t",p.sourceWeaponType,"\\t",p.sourceFile,"\\t",p.sourceEnchantmentFile,"\\t",p.enchantmentId,"\\n")\n'
                          ' for _,e in ipairs(p.effects)do f:write("effect\\t",p.recordId,"\\t",e.id,"\\t",e.range,"\\t",e.area,"\\t",e.duration,"\\t",e.magnitudeMin,"\\t",e.magnitudeMax,"\\t",e.affectedSkill or "","\\t",e.affectedAttribute or "","\\n")end\n'
                          'end\nf:close()\n' % (json.dumps(str(staff.ROOT / 'scripts/Requiem/melee_on_strike_sources.lua')), json.dumps(str(output))))
        staff.library_runner()(script, True)
        result = {}
        for line in output.read_text().splitlines():
            tag, rid, *fields = line.split('\t')
            if tag == 'profile':
                cost, charge, auto = fields
                result[rid] = {'cost': int(cost), 'charge': int(charge), 'auto': auto == 'true', 'effects': []}
            elif tag == 'source':
                enchantment, endt, effects, weapon_type, source_file, enchant_file, private_id = fields
                result[rid]['source'] = {
                    'family': 'original', 'sourceEnchantmentId': enchantment,
                    'sourceENDTHex': endt, 'sourceEffectBytesHex': effects.split(','),
                    'sourceWeaponType': int(weapon_type), 'sourceFile': source_file,
                    'sourceEnchantmentFile': enchant_file,
                }
                result[rid]['privateId'] = private_id
            else:
                effect, range_id, area, duration, lo, hi, skill, attribute = fields
                result[rid]['effects'].append((effect, skill, attribute, *(int(v) for v in (range_id, area, duration, lo, hi))))
        return result


def main():
    assignments, visuals, elemental, profiles = staff.read_config()
    metadata = content_profiles()
    originals = {rid: facts['source'] for rid, facts in metadata.items()}
    effective_originals = {rid: p for rid, p in profiles.items() if p.get('family') == 'original'}
    reviewed = {rid: p for rid, p in profiles.items() if p.get('family') == 'reviewed'}
    staff_sources = {rid: p for rid, p in profiles.items() if p.get('family') == 'staff'}
    projectile_sources = {rid: p for rid, p in profiles.items() if p.get('family') == 'projectile'}
    assert len(EXPECTED_IDS) == 67 and set(originals) == EXPECTED_IDS
    assert len(assignments) == 370 and len(set(assignments.values())) == 370
    assert len(elemental) == 111 and len(profiles) == 205
    assert len(projectile_sources) == 56
    assert set(reviewed) == set(REVIEWED_IDS)
    assert len(effective_originals) == 8 and set(effective_originals) == EXPECTED_IDS - set(reviewed)
    assert all(rid.endswith('_x') for rid in effective_originals), 'unreviewed nonmuseum official melee remains'
    assert set(staff_sources) == set(CASTING_STAFFS)
    for rid, enchant in CASTING_STAFFS.items():
        assert assignments[rid] == enchant and staff_sources[rid]['sourceWeaponType'] == 5
        assert struct.unpack_from('<i', bytes.fromhex(staff_sources[rid]['sourceENDTHex']))[0] == 2
    assert all(effective_originals[rid] == originals[rid] for rid in effective_originals)
    for rid, key in REVIEWED_IDS.items():
        assert assignments[rid] == 'requiem_unique_' + key + '_en'
        if rid in originals:
            assert {key: value for key, value in reviewed[rid].items() if key != 'family'} == {
                key: value for key, value in originals[rid].items() if key != 'family'}
            assert assignments[rid] != metadata[rid]['privateId'], 'reviewed source kept old transport-only link'
    weights = {rid: p['nativeWeight'] for rid, p in reviewed.items() if 'nativeWeight' in p}
    assert weights == {SKULLCRUSHER: 1.0}
    masters = [staff.SOURCE.with_name(name) for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
    paths = masters + [staff.ROOT / name for name in staff.ADDONS]
    hashes = {path: hashlib.sha256(path.read_bytes()).hexdigest() for path in paths}
    weapons, enchants, weapon_files, enchant_files = {}, {}, {}, {}
    for path in masters:
        for row in records(path):
            if row.kind == b'WEAP':
                weapons[row.rid] = row;weapon_files[row.rid] = path.name
            elif row.kind == b'ENCH':
                enchants[row.rid] = row;enchant_files[row.rid] = path.name
    native_strike = set()
    native_projectiles = set()
    for rid, weapon in weapons.items():
        weapon_type = struct.unpack_from('<H', one(weapon.fields, 'WPDT', 32), 8)[0]
        eid = next((v.rstrip(b'\0').decode('ascii').lower() for tag, v in weapon.fields if tag == 'ENAM'), '')
        if eid and weapon_type in (11, 12, 13):
            native_projectiles.add(rid)
        if weapon_type > 8:
            continue
        if eid and struct.unpack_from('<i', one(enchants[eid].fields, 'ENDT', 16))[0] == 1:
            native_strike.add(rid)
    assert native_strike - (set(assignments) - EXPECTED_IDS) == EXPECTED_IDS, 'remaining official strike source omitted or broadened'
    assert native_projectiles == set(projectile_sources), 'official projectile source omitted or broadened'
    staff.validate_original_sources(weapons, enchants, originals, weapon_files, enchant_files)
    assert len({p['sourceEnchantmentId'] for p in originals.values()}) == 55
    assert sum(rid.endswith('_x') for rid in originals) == 8
    assert sum(struct.unpack('<4i', bytes.fromhex(p['sourceENDTHex']))[3] != 0
               for p in originals.values()) == 40
    assert originals['silver staff of paralysis']['sourceWeaponType'] == 5
    api = Path('/Applications/OpenMW.app/Contents/Resources/resources/lua_api/openmw/core.lua').read_text()
    native_ids = re.findall(r'^-- @field #number \w+ "([^"]+)"$',
                           api.split('-- @type MagicEffectId\n', 1)[1].split('\n--- Possible', 1)[0], re.M)
    assert len(native_ids) == 143 and native_ids[14] == 'firedamage' and native_ids[58] == 'soultrap'
    attributes = ['strength', 'intelligence', 'willpower', 'agility', 'speed', 'endurance', 'personality', 'luck']
    skills = ['block', 'armorer', 'mediumarmor', 'heavyarmor', 'bluntweapon', 'longblade', 'axe', 'spear',
              'athletics', 'enchant', 'destruction', 'alteration', 'illusion', 'conjuration', 'mysticism',
              'restoration', 'alchemy', 'unarmored', 'security', 'sneak', 'acrobatics', 'lightarmor',
              'shortblade', 'marksman', 'mercantile', 'speechcraft', 'handtohand']
    assert set(metadata) == EXPECTED_IDS
    for rid, facts in metadata.items():
        original = enchants[originals[rid]['sourceEnchantmentId']]
        _, cost, charge, auto = struct.unpack('<4i', one(original.fields, 'ENDT'))
        assert (facts['cost'], facts['charge'], facts['auto']) == (cost, charge, auto != 0), rid
        actual = []
        for tag, value in original.fields:
            if tag == 'ENAM':
                effect, skill, attribute, *numbers = struct.unpack('<Hbb5i', value)
                actual.append((native_ids[effect], skills[skill] if skill >= 0 else '',
                               attributes[attribute] if attribute >= 0 else '', *numbers))
        assert facts['effects'] == actual, rid + ': canonical LOAD payload differs from original binary effects'

    # Every native numeric field is authenticated, including cost/charge/flags,
    # skills/attributes, ranges, areas, durations and random magnitude bounds.
    rid = 'clutterbane';profile = originals[rid];eid = profile['sourceEnchantmentId']
    for offset in range(0, 16, 4):
        payload = bytearray(one(enchants[eid].fields, 'ENDT'))
        payload[offset] ^= 1
        reject(staff.validate_original_sources, weapons,
               {**enchants, eid: changed(enchants[eid], 'ENDT', bytes(payload))},
               {rid: profile}, weapon_files, enchant_files)
    for offset in (0, 2, 3, 4, 8, 12, 16, 20):
        effect = bytearray(next(v for tag, v in enchants[eid].fields if tag == 'ENAM'))
        effect[offset] ^= 1
        original = enchants[eid]
        fields = list(original.fields)
        first = next(i for i, (tag, _) in enumerate(fields) if tag == 'ENAM')
        fields[first] = ('ENAM', bytes(effect))
        mutant = Record(original.kind, b''.join(sub(tag, value) for tag, value in fields), original.unknown, original.flags)
        reject(staff.validate_original_sources, weapons, {**enchants, eid: mutant},
               {rid: profile}, weapon_files, enchant_files)
    reject(staff.validate_original_sources, weapons, enchants, {rid: profile},
           {**weapon_files, rid: 'OAAB_Data.esm'}, enchant_files)
    reject(staff.validate_original_sources, weapons, enchants, {rid: profile}, weapon_files,
           {**enchant_files, eid: 'Tamriel_Data.esm'})
    reject(staff.validate_original_sources,
           {**weapons, rid: changed(weapons[rid], 'ENAM', b'foreign_shared_en\0')},
           enchants, {rid: profile}, weapon_files, enchant_files)

    sources = staff.read_source(staff.SOURCE, assignments, visuals, elemental, profiles)
    targets = handling.read_targets()
    assert not ({'sunder','keening','fork_horripilation_unique'} & set(targets)), 'bespoke quest items gained handling normalization'
    enrolled = EXPECTED_IDS | set(reviewed) | set(staff_sources) | set(projectile_sources)
    added_overrides = NEW_SOURCE_OVERRIDES | set(projectile_sources)
    with tempfile.TemporaryDirectory(prefix='requiem-original-contact-test-') as directory:
        for name in staff.ADDONS:
            path = Path(directory) / name
            installed = list(records(staff.ROOT / name))
            assert sum(row.kind == b'WEAP' for row in installed) in (530, 586)
            # Reconstruct the link-only pre-review state in a temporary fixture:
            # Seventy-seven reviewed melee and two casting staffs retain their
            # original/transport-only links;
            # Skullcrusher, three bespoke quest overrides and all56 projectile
            # overrides are absent.
            # This proves reviewed precedence instead of only checking an already
            # up-to-date addon against an idempotent no-op build.
            baseline = []
            for row in installed[1:]:
                if row.kind == b'WEAP' and row.rid in added_overrides:
                    continue
                if row.kind == b'WEAP' and row.rid in (reviewed | staff_sources):
                    prior = metadata[row.rid]['privateId'] if row.rid in originals else profiles[row.rid]['sourceEnchantmentId']
                    row = changed(row, 'ENAM', prior.encode() + b'\0')
                baseline.append(row)
            initial = [header_count(installed[0], len(baseline)), *baseline]
            path.write_bytes(b''.join(row.raw for row in initial))
            result = staff.build(path, sources, assignments, name == 'Requiem_EN.omwaddon', visuals, weights)
            path.write_bytes(result)
            actual = list(records(path))
            before = {row.rid: row for row in initial[1:] if row.kind == b'WEAP'}
            after = {row.rid: row for row in actual[1:] if row.kind == b'WEAP'}
            missing = enrolled - set(before)
            assert missing == added_overrides and len(before) == 526 and len(after) == 586
            assert len(after) == len(before) + len(missing)
            assert len(actual) == len(initial) + len(missing)
            assert actual[0].raw == header_count(initial[0], len(actual)-1).raw
            assert [(r.kind, r.rid if r.kind == b'WEAP' else r.raw) for r in actual[1:len(initial)]] == [
                (r.kind, r.rid if r.kind == b'WEAP' else r.raw) for r in initial[1:]], 'record order changed'
            for index, old in enumerate(initial[1:], 1):
                if old.kind == b'WEAP' and old.rid in enrolled:
                    new = after[old.rid]
                    assert one(new.fields, 'ENAM') == assignments[old.rid].encode() + b'\0'
                    assert [(k, v) for k, v in new.fields if k != 'ENAM'] == [(k, v) for k, v in old.fields if k != 'ENAM']
                    assert new.flags == old.flags and new.unknown == old.unknown
                else:
                    assert actual[index].raw == old.raw, 'unrelated record changed'
            for rid in missing:
                new, old = after[rid], sources[rid]
                ignored = {'ENAM', 'WPDT', 'FNAM'} if name == 'Requiem_EN.omwaddon' else {'ENAM', 'WPDT'}
                assert [(k, v) for k, v in new.fields if k not in ignored] == [(k, v) for k, v in old.fields if k not in ignored]
                expected_data=one(old.fields, 'WPDT')
                if rid == SKULLCRUSHER:
                    expected_data=struct.pack('<f', 1.0) + expected_data[4:]
                assert one(new.fields, 'WPDT') == expected_data
                assert new.flags == old.flags and new.unknown == old.unknown
                if name == 'Requiem_EN.omwaddon':
                    assert one(new.fields, 'FNAM') == staff.EN_NAMES[rid].encode() + b'\0'
            assert staff.build(path, sources, assignments, name == 'Requiem_EN.omwaddon', visuals, weights) == result
            assert handling.patch(path, weapons, targets, name == 'Requiem_EN.omwaddon',
                                  handling.read_english_names(staff.ROOT / handling.NAMES_FILE)) == result, 'handling builder undid private contact links'
    assert all(hashlib.sha256(path.read_bytes()).hexdigest() == digest for path, digest in hashes.items()), 'production/source file modified'
    print('PASS:67 immutable original source payloads/55 ENCH/8 museums/40 autocalc/physical staff; effective8 museum originals+81 reviewed sources/80weapons+2castingstaffs+56projectiles/370 assignments/205 profiles; full original official strike/projectile coverage; ENDT/effect/source-winner mismatch rejection; reviewed precedence77 melee+2staff links+4old/56projectile sourceoverrides526to586WEAP,Skullweight1only; bespokeSunderKeeningForknativeWPDT/scripts/flags preserved; names/header/master/order/unrelated records,handling composition/idempotence; production/sources read-only')


if __name__ == '__main__':
    main()
