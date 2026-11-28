#!/usr/bin/env python3
"""Check approved weapon links/visuals and exact unrelated-byte preservation."""
from pathlib import Path
import struct
import tempfile
from build_staff_records import (ROOT, SOURCE, ADDONS, build_config, read_config, read_source,
                                 validate_elemental_sources, validate_standard_sources,
                                 validate_original_sources,
                                 roster, build, EN_NAMES)
from build_ingredient_harvest_patch import Record, header_count, records, sub

SANGUINE = 'shortbow of sanguine sureflight'
GOLDBRAND = 'katana_goldbrand_unique'
ELTONBRAND = 'katana_bluebrand_unique'
RAZOR = "mehrunes'_razor_unique"
MOLAG_BAL = 'mace of molag bal_unique'
SCOURGE = 'daedric_scourge_unique'
CHRYSAMERE = 'claymore_chrysamere_unique'
WATER_SPEAR = 'water spear'
CONTACT_WEAPONS = {GOLDBRAND: 'requiem_goldbrand_en', ELTONBRAND: 'requiem_eltonbrand_en',
                   RAZOR: 'requiem_mehrunes_razor_en', MOLAG_BAL: 'requiem_molag_bal_en',
                   SCOURGE: 'requiem_scourge_en'}
ARTIFACT_WEAPONS = {**CONTACT_WEAPONS, CHRYSAMERE: 'requiem_chrysamere_en'}
PROTECTED_WEAPONS = {'katana_goldbrand_unique_x', 'mace of molag bal_unique_x', 'claymore_chrysamere_unique_x'}
BOWS = {'ebony_bow_auriel', 'bonebiter_bow_unique', SANGUINE}
BOUND_WEAPONS = {
    'demon tanto': ('requiem_demon_tanto_en', 'bound dagger_en', 0),
    'devil tanto': ('requiem_devil_tanto_en', 'devil tanto_en', 0),
    'devil_tanto_tgamg': ('requiem_devil_tanto_anareren_en', 'devil tanto_en', 0),
    'fiend tanto': ('requiem_fiend_tanto_en', 'fiend_tanto_en', 0),
    'demon katana': ('requiem_demon_katana_en', 'bound longsword_en', 1),
    'devil katana': ('requiem_devil_katana_en', 'devil katana_en', 1),
    'fiend katana': ('requiem_fiend_katana_en', 'fiend_katana_en', 1),
    'demon mace': ('requiem_demon_mace_en', 'bound mace_en', 3),
    'devil spear': ('requiem_devil_spear_en', 'devil spear_en', 6),
    'fiend spear': ('requiem_fiend_spear_en', 'fiend_spear_en', 6),
    'fiend spear_dae_cursed': ('requiem_fiend_spear_cursed_en', 'fiend_spear_en', 6),
    'fiend battle axe': ('requiem_fiend_battleaxe_en', 'fiend_battleaxe_en', 8),
}
EXCLUDED_BOUND_WEAPONS = {
    'demon longbow', 'devil longbow', 'fiend longbow', 't_bre_uni_azramace',
    't_com_steel_battleaxe_demon', 't_com_steel_battleaxe_devil',
    't_com_steel_mace_devil', 't_com_steel_mace_fiend', 't_com_steel_spear_demon',
}
STANDARD_MELEE_WEAPONS = {
    'daunting mace': ('weariness_en', [20]),
    'spirit-eater': ('gash spirit [ranged]_en', [19]),
    "mephala's teacher": ("mephala's teacher_en", [16, 20]),
}
APPROVED_ONHIT_SOURCE_GROUPS = {
    ('wound_en', 18): ('battle axe of wounds', 'gavel of the ordinator', 'sword of white woe',
                      'warhammer of wounds'),
    ('cruel viper_en', 27): ('cruel viperblade', 'cruel vipersword', 'silver viperaxe',
                            'silver viperskewer', 'silver viperslayer', 'steel viperaxe',
                            'steel viperblade', 'steel vipercleaver', 'steel vipermace',
                            'steel vipermauler', 'steel viperscythe', 'steel viperskewer',
                            'steel viperslayer', 'steel vipersword'),
    ('dire viper_en', 27): ('dire viperblade', 'dire vipersword', 'glass poisonsword',
                           'silver viperblade', 'silver vipersword'),
    ('paralysis_en', 45): ('dwemer jinksword', 'glass jinkblade', 'steel jinkblade', 'steel jinksword'),
    ('viper_en', 27): ('iron viperskewer', 'iron viperslayer', 'iron vipersword'),
    ('sting_en', 27): ('last wish', 'spiderbite'),
    ('light_ens', 41): ('spear_of_light',),
    ('wild viper_en', 27): ('wild viperblade', 'wild vipersword'),
}
APPROVED_ONHIT_WEAPONS = {rid: (enchant, [effect])
                         for (enchant, effect), ids in APPROVED_ONHIT_SOURCE_GROUPS.items() for rid in ids}
STANDARD_MELEE_WEAPONS.update(APPROVED_ONHIT_WEAPONS)
APPROVED_SELF_ONUSE_WEAPONS = {
    'steel blade of heaven': ('blade of heaven', [10], [0]),
    "saint's black sword": ("saint's black sword_en", [77, 75], [0, 0]),
}
STANDARD_MELEE_WEAPONS.update({rid: (enchant, effects)
                              for rid, (enchant, effects, _) in APPROVED_SELF_ONUSE_WEAPONS.items()})
APPROVED_DAMAGE_ONUSE_WEAPONS = {
    'iron viperaxe': ('viper_enu', [27], 1),
    'iron viperblade': ('viper_enu', [27], 1),
    'iron vipercleaver': ('viper_enu', [27], 1),
    'iron vipermauler': ('viper_enu', [27], 1),
    'steel poisonsword': ('poisonbloom_en', [27], 2),
    'war axe of wounds': ('wound_enu', [18], 2),
}
STANDARD_MELEE_WEAPONS.update({rid: (enchant, effects)
                              for rid, (enchant, effects, _) in APPROVED_DAMAGE_ONUSE_WEAPONS.items()})
APPROVED_LAST_DAMAGE_WEAPONS = {
    'glass netch dagger': ('netch Venom_en', [23], [1], 'on_strike'),
    'imperial netch blade': ('netch Venom_en', [23], [1], 'on_strike'),
    'iron spider dagger': ('spider venom_en', [23], [1], 'on_strike'),
    'steel spider blade': ('spider venom_en', [23], [1], 'on_strike'),
    'steel jinkblade of the aegis': ('steel jinkblade of the aegis_en', [45, 117], [1, 0], 'on_strike'),
    'merisan club': ('rest of st. merris_en', [77], [0], 'on_use'),
}
STANDARD_MELEE_WEAPONS.update({rid: (enchant, effects)
                              for rid, (enchant, effects, _, _) in APPROVED_LAST_DAMAGE_WEAPONS.items()})
CONSTANT_MELEE_WEAPONS = {
    'steel broadsword of hewing': ('dynamic hewing_en', 5, 1),
    'steel claymore of hewing': ('dynamic hewing_en', 5, 2),
    'steel dagger of swiftblade': ('dynamic swiftblade_en', 22, 0),
    'steel spear of impaling thrust': ('dynamic impaling thrust_en', 7, 6),
    'steel war axe of deep biting': ('dynamic deep biting_en', 6, 7),
    'steel warhammer of smiting': ('dynamic smiting_en', 4, 4),
}
REVIEWED_UNIQUES = {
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
CASTING_STAFFS = {
    'bm_ebony_staff_necro': 'requiem_staff_flesh_channel_en',
    'lucky_break': 'requiem_staff_lucky_break_en',
}


def inputs():
    assignments, visuals, elemental, standard = read_config()
    source = read_source(SOURCE, assignments, visuals, elemental, standard)
    assert len(APPROVED_ONHIT_WEAPONS) == 35 and len(assignments) == 370
    assert len(elemental) == 111 and len(standard) == 205 and set(assignments) <= set(source)
    original_contacts = {rid: profile for rid, profile in standard.items() if profile.get('family') == 'original'}
    reviewed = {rid: profile for rid, profile in standard.items() if profile.get('family') == 'reviewed'}
    staff_sources = {rid: profile for rid, profile in standard.items() if profile.get('family') == 'staff'}
    projectiles = {rid: profile for rid, profile in standard.items() if profile.get('family') == 'projectile'}
    assert len(original_contacts) == 8 and all(rid.endswith('_x') for rid in original_contacts)
    assert set(reviewed) == set(REVIEWED_UNIQUES) and len(reviewed) == 81
    assert set(staff_sources) == set(CASTING_STAFFS)
    assert len(projectiles) == 56
    assert {kind: sum(p['sourceWeaponType'] == kind for p in projectiles.values())
            for kind in (11, 12, 13)} == {11: 19, 12: 25, 13: 12}
    assert {element: sum(p['element'] == element for p in projectiles.values())
            for element in ('firedamage', 'frostdamage', 'shockdamage')} == {
                'firedamage': 13, 'frostdamage': 27, 'shockdamage': 16}
    for rid in projectiles:
        assert assignments[rid].startswith('requiem_proj_') and rid in EN_NAMES
    for rid, enchant in CASTING_STAFFS.items():
        assert assignments[rid] == enchant and staff_sources[rid]['sourceWeaponType'] == 5
        assert struct.unpack_from('<i', bytes.fromhex(staff_sources[rid]['sourceENDTHex']))[0] == 2
    assert set(standard) == set(STANDARD_MELEE_WEAPONS) | set(CONSTANT_MELEE_WEAPONS) | set(original_contacts) | set(reviewed) | set(staff_sources) | set(projectiles)
    for rid, key in REVIEWED_UNIQUES.items():
        assert assignments[rid] == 'requiem_unique_' + key + '_en'
        assert rid in EN_NAMES
    assert {rid: p['nativeWeight'] for rid, p in reviewed.items() if 'nativeWeight' in p} == {
        'warhammer_crusher_unique': 1.0}
    assert len(STANDARD_MELEE_WEAPONS) == 52 and len(CONSTANT_MELEE_WEAPONS) == 6
    expected_profiles = {}
    for rid, (enchant, effects) in STANDARD_MELEE_WEAPONS.items():
        profile = {'sourceEnchantmentId': enchant, 'sourceEffectIds': effects}
        if rid in APPROVED_ONHIT_WEAPONS:
            profile['sourceCastType'] = 'on_strike'
        elif rid in APPROVED_SELF_ONUSE_WEAPONS:
            profile.update(sourceCastType='on_use', sourceEffectRanges=APPROVED_SELF_ONUSE_WEAPONS[rid][2])
        elif rid in APPROVED_DAMAGE_ONUSE_WEAPONS:
            profile['sourceCastType'] = 'on_use'
        elif rid in APPROVED_LAST_DAMAGE_WEAPONS:
            ranges, cast_type = APPROVED_LAST_DAMAGE_WEAPONS[rid][2:]
            profile['sourceCastType'] = cast_type
            if 0 in ranges:
                profile['sourceEffectRanges'] = ranges
        expected_profiles[rid] = profile
    expected_profiles.update({rid: {'sourceEnchantmentId': enchant, 'sourceEffectIds': [83],
                                   'sourceEffectRanges': [0], 'sourceSkillIds': [skill],
                                   'sourceCastType': 'on_use'}
                              for rid, (enchant, skill, _) in CONSTANT_MELEE_WEAPONS.items()})
    assert {rid: profile for rid, profile in standard.items()
            if rid not in original_contacts and rid not in reviewed and rid not in staff_sources and rid not in projectiles} == expected_profiles
    assert visuals == {SANGUINE: 'steel longbow'}
    assert assignments[SANGUINE] == 'requiem_sanguine_sureflight_en'
    assert assignments[GOLDBRAND] == 'requiem_goldbrand_en' and EN_NAMES[GOLDBRAND] == 'Goldbrand'
    assert assignments[ELTONBRAND] == 'requiem_eltonbrand_en' and EN_NAMES[ELTONBRAND] == 'Eltonbrand'
    assert assignments[RAZOR] == 'requiem_mehrunes_razor_en' and EN_NAMES[RAZOR] == "Mehrunes' Razor"
    assert assignments[MOLAG_BAL] == 'requiem_molag_bal_en' and EN_NAMES[MOLAG_BAL] == 'Mace of Molag Bal'
    assert assignments[SCOURGE] == 'requiem_scourge_en' and EN_NAMES[SCOURGE] == 'Scourge'
    assert assignments[CHRYSAMERE] == 'requiem_chrysamere_en' and EN_NAMES[CHRYSAMERE] == 'Chrysamere'
    assert assignments[WATER_SPEAR] == 'requiem_water_spear_en' and EN_NAMES[WATER_SPEAR] == 'Water Spear'
    assert PROTECTED_WEAPONS & set(assignments) == {'katana_goldbrand_unique_x', 'mace of molag bal_unique_x'}, 'unexpected museum transport scope'
    assert not ((PROTECTED_WEAPONS - set(original_contacts)) & set(assignments))
    assert not (EXCLUDED_BOUND_WEAPONS & set(assignments)), 'out-of-scope Bound weapon enrolled'
    for rid, (private_enchant, original_enchant, _) in BOUND_WEAPONS.items():
        assert assignments[rid] == private_enchant, rid
        assert dict(source[rid].fields)['ENAM'] == original_enchant.encode('ascii') + b'\0', rid
        assert rid in EN_NAMES, rid + ': missing EN localization'
    assert roster() == assignments, 'existing roster() API must remain an assignment dictionary'
    for rid in assignments:
        if rid in elemental or rid in standard:
            continue  # Authenticated against original ENCH/type/effect above.
        expected_type = (BOUND_WEAPONS[rid][2] if rid in BOUND_WEAPONS else
                         9 if rid in BOWS else 0 if rid == RAZOR else 3 if rid in {MOLAG_BAL, SCOURGE}
                         else 6 if rid == WATER_SPEAR else 2 if rid == CHRYSAMERE
                         else 1 if rid in CONTACT_WEAPONS else 5)
        assert struct.unpack_from('<H', dict(source[rid].fields)['WPDT'], 8)[0] == expected_type, rid
    return assignments, visuals, source


def check_case(path, source, assignments, visuals, english):
    initial = list(records(path))
    old = {r.rid: r for r in initial[1:] if r.kind == b'WEAP' and r.rid in assignments}
    result = build(path, source, assignments, english, visuals)
    path.write_bytes(result)
    actual = list(records(path))
    assert struct.unpack_from('<I', dict(actual[0].fields)['HEDR'], 296)[0] == len(actual)-1
    def stream_token(record):
        if record.kind == b'WEAP' and record.rid in assignments:
            return ('approved', record.rid)
        return record.raw
    expected_order = [stream_token(record) for record in initial[1:]]
    expected_order.extend(('approved', rid) for rid in assignments if rid not in old)
    assert [stream_token(record) for record in actual[1:]] == expected_order, 'existing record stream positions changed'
    target = [r for r in actual[1:] if r.kind == b'WEAP' and r.rid in assignments]
    assert len(target) == len(assignments)
    for record in target:
        rid = record.rid
        before = old.get(rid, source[rid])
        allowed = {'ENAM'} | ({'MODL', 'ITEX'} if rid in visuals else set())
        if english and rid not in old:
            allowed.add('FNAM')
            assert dict(record.fields)['FNAM'] == EN_NAMES[rid].encode('ascii') + b'\0'
        assert dict(record.fields)['ENAM'] == assignments[rid].encode('ascii') + b'\0'
        assert record.unknown == before.unknown and record.flags == before.flags
        assert [(t, v) for t, v in record.fields if t not in allowed] == [
            (t, v) for t, v in before.fields if t not in allowed
        ], rid + ': unrelated subrecord changed'
        if rid in visuals:
            template = dict(source[visuals[rid]].fields)
            for tag in ('MODL', 'ITEX'):
                assert dict(record.fields)[tag] == template[tag], rid + ': wrong visual template'
            assert dict(record.fields)['WPDT'] == dict(before.fields)['WPDT'], 'do not copy template combat fields'
    assert [r.raw for r in initial[1:] if not (r.kind == b'WEAP' and r.rid in assignments)] == [
        r.raw for r in actual[1:] if not (r.kind == b'WEAP' and r.rid in assignments)
    ], 'unrelated records changed'
    other_targets = set(assignments) - {SANGUINE}
    if other_targets <= set(old) and all(
        dict(old[rid].fields).get('ENAM') == assignments[rid].encode('ascii') + b'\0'
        for rid in other_targets
    ):
        assert [r.raw for r in initial[1:] if not (r.kind == b'WEAP' and r.rid == SANGUINE)] == [
            r.raw for r in actual[1:] if not (r.kind == b'WEAP' and r.rid == SANGUINE)
        ], 'non-Sanguine record stream changed'
    assert build(path, source, assignments, english, visuals) == result, 'repeat build must be byte-identical'
    return result


def source_fixtures(directory, header, source, assignments, visuals):
    # Existing source records retain every non-approved byte, including RU names.
    path = directory / 'source-only.omwaddon'
    path.write_bytes(header_count(header, len(source)).raw + b''.join(r.raw for r in source.values()))
    check_case(path, source, assignments, visuals, False)
    managed = [record for record in records(path)
               if record.kind == b'WEAP' and record.rid in assignments and record.rid != SANGUINE]

    # Existing managed weapons may be interleaved with unrelated records.
    # Preserve that full stream, then append only the missing Sanguine override.
    interleaved = [managed[0], source[visuals[SANGUINE]], *managed[1:]]
    path = directory / 'interleaved.omwaddon'
    path.write_bytes(header_count(header, len(interleaved)).raw + b''.join(r.raw for r in interleaved))
    check_case(path, source, assignments, visuals, False)

    # A duplicate approved weapon must fail instead of being silently collapsed.
    duplicate = [managed[0], source[visuals[SANGUINE]], managed[0]]
    path = directory / 'duplicate-approved.omwaddon'
    path.write_bytes(header_count(header, len(duplicate)).raw + b''.join(r.raw for r in duplicate))
    try:
        build(path, source, assignments, False, visuals)
    except ValueError as error:
        assert 'Duplicate approved weapon:' in str(error), str(error)
    else:
        raise AssertionError('duplicate approved weapon was accepted')

    # Missing targets are copied from source; only EN additionally gets names.
    template = source[visuals[SANGUINE]]
    for english in (False, True):
        path = directory / ('fallback-en.omwaddon' if english else 'fallback-ru.omwaddon')
        path.write_bytes(header_count(header, 1).raw + template.raw)
        check_case(path, source, assignments, visuals, english)

    # Existing localized overrides win over source for every non-approved field.
    for rid in (SANGUINE, *ARTIFACT_WEAPONS, *BOUND_WEAPONS):
        original = source[rid]
        custom_fields = [(tag, b'Existing localized name\0' if tag == 'FNAM' else value)
                         for tag, value in original.fields if tag != 'SCRI']
        custom_fields.append(('SCRI', b'preserve_existing_script\0'))
        custom = Record(b'WEAP', b''.join(sub(t, v) for t, v in custom_fields),
                        original.unknown, original.flags)
        path = directory / ('existing-' + rid + '.omwaddon')
        path.write_bytes(header_count(header, 1).raw + custom.raw)
        check_case(path, source, assignments, visuals, True)

    # Reject accidental broad visual edits and incomplete visual input.
    for wrong_visuals, wrong_source in [
        ({'ebony_bow_auriel': 'steel longbow'}, source),
        (visuals, {rid: row for rid, row in source.items() if rid != 'steel longbow'}),
    ]:
        try:
            build(path, wrong_source, assignments, True, wrong_visuals)
        except ValueError:
            pass
        else:
            raise AssertionError('invalid visual scope/input was accepted')


def contact_weapon_scope_fixture(directory, header, source, assignments, visuals):
    # Original shared ENCH stay byte-identical. Approved museum contacts gain
    # only a private link retaining their original payload, scripts and fields.
    protected = [r for r in records(SOURCE)
                 if r.kind == b'ENCH' and r.rid in {
                     'goldbrand', 'bluebrand', "mehrune's razor_en", 'mace of molag bal_en',
                     'curse of scourge', 'chrysamere_en'}]
    protected += [r for r in records(SOURCE.with_name('Tribunal.esm'))
                  if r.kind == b'WEAP' and r.rid in PROTECTED_WEAPONS]
    assert {(r.kind, r.rid) for r in protected} == {
        (b'WEAP', 'katana_goldbrand_unique_x'),
        (b'WEAP', 'mace of molag bal_unique_x'),
        (b'WEAP', 'claymore_chrysamere_unique_x'),
        (b'ENCH', 'goldbrand'), (b'ENCH', 'bluebrand'),
        (b'ENCH', "mehrune's razor_en"), (b'ENCH', 'mace of molag bal_en'),
        (b'ENCH', 'curse of scourge'),
        (b'ENCH', 'chrysamere_en'),
    }
    museum = next(r for r in protected if r.rid == 'katana_goldbrand_unique_x')
    assert dict(museum.fields)['ENAM'] == dict(source[GOLDBRAND].fields)['ENAM'] == b'goldbrand\0'
    assert dict(source[ELTONBRAND].fields)['ENAM'] == b'bluebrand\0'
    assert dict(source[RAZOR].fields)['ENAM'] == b"mehrune's razor_en\0"
    assert dict(source[SCOURGE].fields)['ENAM'] == b'curse of scourge\0'
    chrysamere_museum = next(r for r in protected if r.rid == 'claymore_chrysamere_unique_x')
    assert dict(chrysamere_museum.fields)['ENAM'] == dict(source[CHRYSAMERE].fields)['ENAM'] == b'chrysamere_en\0'
    assert dict(chrysamere_museum.fields)['SCRI'] == b'MuseumChrysamere\0'
    molag_museum = next(r for r in protected if r.rid == 'mace of molag bal_unique_x')
    assert dict(molag_museum.fields)['ENAM'] == dict(source[MOLAG_BAL].fields)['ENAM'] == b'mace of molag bal_en\0'
    assert dict(molag_museum.fields)['SCRI'] == b'MuseumMaceMolagBal\0'
    stream = [protected[0], *(source[rid] for rid in ARTIFACT_WEAPONS), *protected[1:]]
    path = directory / 'contact-weapons-exact-source.omwaddon'
    path.write_bytes(header_count(header, len(stream)).raw + b''.join(r.raw for r in stream))
    check_case(path, source, assignments, visuals, False)
    actual = {(r.kind, r.rid): r for r in list(records(path))[1:]}
    for before in protected:
        after = actual[before.kind, before.rid]
        if before.kind == b'WEAP' and before.rid in assignments:
            assert dict(after.fields)['ENAM'] == assignments[before.rid].encode('ascii') + b'\0'
            assert [(tag, value) for tag, value in after.fields if tag != 'ENAM'] == [
                (tag, value) for tag, value in before.fields if tag != 'ENAM']
            assert after.flags == before.flags and after.unknown == before.unknown
        else:
            assert after.raw == before.raw, 'shared ENCH/passive museum changed'
    for rid, enchantment in ARTIFACT_WEAPONS.items():
        changed = actual[b'WEAP', rid]
        assert dict(changed.fields)['ENAM'] == enchantment.encode('ascii') + b'\0'
        assert [(t, v) for t, v in changed.fields if t != 'ENAM'] == [
            (t, v) for t, v in source[rid].fields if t != 'ENAM'
        ], rid + ': visual/combat/script/source identity changed'


def explicit_profile_export_fixture(directory):
    # Future reviewed contact weapons must use the same export path. Sorting
    # config keys also keeps the append order deterministic across Lua states.
    root = directory / 'profile-export'
    path = root / 'scripts/Requiem/balance_config.lua'
    path.parent.mkdir(parents=True)
    path.write_text("""return {
        staffTest={roster={},chrysamere={recordId='fixture-chrys',enchantmentId='fixture-chrys-en'},
            luckyBreak={recordId='lucky_break',enchantmentId='fixture-staff-en',
                sourceEnchantmentId='lucky_break_en',sourceWeaponType=5,
                sourceFile='Bloodmoon.esm',sourceEnchantmentFile='Bloodmoon.esm',
                sourceENDTHex='0200000026000000be00000000000000',
                sourceEffectBytesHex={'4f00ff0700000000000000001e0000000100000032000000'}},
            waterSpear={recordId='water spear',enchantmentId='fixture-water-en'},
            boundWeaponItems={{recordId='fixture-bound-z',enchantmentId='fixture-bound-z-en'},
                {recordId='fixture-bound-a',enchantmentId='fixture-bound-a-en'}}},
        enchantingMvp={bowOnStrike={
            auriel={recordId='fixture-sun',enchantmentId='fixture-sun-en'},
            bonebiter={recordId='fixture-bone',enchantmentId='fixture-bone-en'}},
            standardMelee={profiles={{recordId='daunting mace',sourceEnchantmentId='original-drain-en',
                sourceEffectIds={20},sourceCastType='on_strike',enchantmentId='requiem_std_fixture_drain_en'},
                {recordId="mephala's teacher",sourceEnchantmentId='original-mixed-en',
                sourceEffectIds={16,20},sourceEffectRanges={0,0},sourceCastType='on_use',
                enchantmentId='requiem_std_fixture_mixed_en'}}},
            constantMelee={profiles={{recordId='steel broadsword of hewing',sourceEnchantmentId='original-skill-en',
                sourceEffectIds={83},sourceEffectRanges={0},sourceSkillIds={5},sourceCastType='on_use',
                enchantmentId='requiem_std_fixture_constant_en'}}},
            elementalMelee={profiles={{recordId='fixture-elemental',sourceEnchantmentId='original-fire-en',
                element='firedamage',enchantmentId='requiem_elem_fixture_en'}}},
            projectileEnchantments={profiles={{recordId='flame arrow',enchantmentId='requiem_proj_fixture_en',
                element='firedamage',englishName='Flame Arrow',sourceWeaponType=12,
                sourceEnchantmentId='flame_en',sourceFile='Morrowind.esm',sourceEnchantmentFile='Morrowind.esm',
                sourceENDTHex='01000000010000000a00000001000000',
                sourceEffectBytesHex={'0e00ffff0100000000000000010000000100000004000000'}}}},
            weaponOnStrike={
                zeta={recordId='fixture-z',enchantmentId='fixture-z-en'},
                alpha={recordId='fixture-a',enchantmentId='fixture-a-en'},
                middle={nativeStrike=true,recordId='fixture-m',enchantmentId='fixture-m-en'}}},
        combat={rangedHandling={sanguineBow={recordId='shortbow of sanguine sureflight',
            enchantmentId='fixture-sanguine-en',templateId='steel longbow'}}}}
    """)
    assignments, visuals = build_config(root)
    assert list(assignments) == ['lucky_break', 'fixture-chrys', 'water spear', 'fixture-sun', 'fixture-bone', 'fixture-a',
                                 'fixture-m', 'fixture-z', SANGUINE, 'fixture-bound-z', 'fixture-bound-a',
                                 'fixture-elemental', 'daunting mace', "mephala's teacher", 'steel broadsword of hewing', 'flame arrow']
    assert [assignments[rid] for rid in ['fixture-a', 'fixture-m', 'fixture-z']] == [
        'fixture-a-en', 'fixture-m-en', 'fixture-z-en']
    assert visuals == {SANGUINE: 'steel longbow'}
    assert read_config(root)[2] == {'fixture-elemental': {
        'sourceEnchantmentId': 'original-fire-en', 'element': 'firedamage'}}
    assert read_config(root)[3] == {
        'lucky_break': {'family': 'staff', 'sourceEnchantmentId': 'lucky_break_en',
                       'sourceWeaponType': 5, 'sourceFile': 'Bloodmoon.esm',
                       'sourceEnchantmentFile': 'Bloodmoon.esm',
                       'sourceENDTHex': '0200000026000000be00000000000000',
                       'sourceEffectBytesHex': ['4f00ff0700000000000000001e0000000100000032000000']},
        'flame arrow': {'family': 'projectile', 'sourceEnchantmentId': 'flame_en',
                        'sourceWeaponType': 12, 'sourceFile': 'Morrowind.esm',
                        'sourceEnchantmentFile': 'Morrowind.esm', 'element': 'firedamage',
                        'sourceENDTHex': '01000000010000000a00000001000000',
                        'sourceEffectBytesHex': ['0e00ffff0100000000000000010000000100000004000000']},
        'daunting mace': {'sourceEnchantmentId': 'original-drain-en', 'sourceEffectIds': [20],
                         'sourceCastType': 'on_strike'},
        "mephala's teacher": {'sourceEnchantmentId': 'original-mixed-en', 'sourceEffectIds': [16, 20],
                              'sourceEffectRanges': [0, 0], 'sourceCastType': 'on_use'},
        'steel broadsword of hewing': {'sourceEnchantmentId': 'original-skill-en', 'sourceEffectIds': [83],
                                     'sourceEffectRanges': [0], 'sourceSkillIds': [5], 'sourceCastType': 'on_use'}}

    # Duplicate enrolment must still fail across the old and new export owners.
    config = path.read_text()
    for old, new, reason in (
            ('sourceWeaponType=5', 'sourceWeaponType=6', 'type/file'),
            ('0200000026000000be00000000000000', '0100000026000000be00000000000000', 'facts')):
        path.write_text(config.replace(old, new))
        try:
            build_config(root)
        except ValueError as error:
            assert 'Invalid authenticated staff source ' + reason in str(error), str(error)
        else:
            raise AssertionError('invalid original staff cast type/weapon type accepted')
    for old, new, reason in (
            ('sourceWeaponType=12', 'sourceWeaponType=9', 'type/file'),
            ('01000000010000000a00000001000000', '02000000010000000a00000001000000', 'facts'),
            ("element='firedamage',englishName=", "element='poison',englishName=", 'effect/name')):
        path.write_text(config.replace(old, new))
        try:
            build_config(root)
        except ValueError as error:
            assert 'Invalid projectile source ' + reason in str(error) or (
                reason == 'effect/name' and 'Invalid projectile effect/name' in str(error)), str(error)
        else:
            raise AssertionError('invalid projectile source/type/effect accepted')
    path.write_text(config.replace("recordId='fixture-bound-a'", "recordId='fixture-a'"))
    try:
        build_config(root)
    except ValueError as error:
        assert 'Duplicate staff or ENCH assignment' in str(error)
    else:
        raise AssertionError('duplicate Bound source across export owners was accepted')
    path.write_text(config.replace("enchantmentId='fixture-bound-a-en'", "enchantmentId='fixture-a-en'"))
    try:
        build_config(root)
    except ValueError as error:
        assert 'Duplicate staff or ENCH assignment' in str(error)
    else:
        raise AssertionError('duplicate private Bound ENCH was accepted')
    path.write_text(config.replace("sourceCastType='on_strike'", "sourceCastType='on_touch'"))
    try:
        build_config(root)
    except ValueError as error:
        assert 'Unknown original standard melee cast type' in str(error)
    else:
        raise AssertionError('unknown original standard melee cast type was accepted')
    for invalid_ranges in ('{0}', '{0,3}'):
        path.write_text(config.replace('sourceEffectRanges={0,0}', 'sourceEffectRanges=' + invalid_ranges))
        try:
            build_config(root)
        except ValueError as error:
            assert 'Invalid original standard melee effect ranges' in str(error)
        else:
            raise AssertionError('invalid original standard melee effect ranges were accepted')
    for invalid_skills in ('{-2}', '{27}', '{5,5}'):
        path.write_text(config.replace('sourceSkillIds={5}', 'sourceSkillIds=' + invalid_skills))
        try:
            build_config(root)
        except ValueError as error:
            assert 'Invalid original standard melee skill IDs' in str(error)
        else:
            raise AssertionError('invalid original standard melee skill IDs were accepted')


def bound_weapon_scope_fixture(directory, header, source, assignments, visuals):
    # Preserve native ENCH independently of the weapon overrides. In particular,
    # the dagger ENCH is also used by an external amulet, and may not be replaced.
    native_enchants = {values[1] for values in BOUND_WEAPONS.values()}
    protected = [record for record in records(SOURCE)
                 if (record.kind == b'ENCH' and record.rid in native_enchants)
                 or (record.kind == b'WEAP' and record.rid in EXCLUDED_BOUND_WEAPONS)]
    assert {record.rid for record in protected if record.kind == b'ENCH'} == native_enchants
    assert {record.rid for record in protected if record.kind == b'WEAP'} == {
        'demon longbow', 'devil longbow', 'fiend longbow'}
    amulet = Record(b'CLOT', sub('NAME', b'fixture-shared-dagger-amulet\0')
                    + sub('ENAM', b'bound dagger_en\0'))
    protected.append(amulet)
    # TD records are intentionally absent from the builder's source/master set.
    # Even an existing foreign override must remain byte-identical and excluded.
    for rid in sorted(EXCLUDED_BOUND_WEAPONS - {'demon longbow', 'devil longbow', 'fiend longbow'}):
        protected.append(Record(b'WEAP', sub('NAME', rid.encode('ascii') + b'\0')
                                + sub('FNAM', b'Preserve external weapon\0')
                                + sub('ENAM', b'preserve_external_enchant\0'), flags=0x400))
    authored = [source[rid] for rid in BOUND_WEAPONS]
    assert source['devil_tanto_tgamg'].flags == 0x400, 'quest flag reference changed'
    assert dict(source['fiend spear_dae_cursed'].fields)['SCRI'] == b'BILL_MarksDaedraSummon\0'
    for english in (False, True):
        path = directory / ('bound-exact-en.omwaddon' if english else 'bound-exact-ru.omwaddon')
        # Interleaving catches accidental record reordering and ENCH broad edits.
        stream = [protected[0], *authored, *protected[1:]]
        path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
        check_case(path, source, assignments, visuals, english)
        actual = {(record.kind, record.rid): record for record in list(records(path))[1:]}
        for before in protected:
            assert actual[before.kind, before.rid].raw == before.raw, before.rid + ': out-of-scope record changed'
        for before in authored:
            changed = actual[b'WEAP', before.rid]
            assert [(tag, value) for tag, value in changed.fields if tag != 'ENAM'] == [
                (tag, value) for tag, value in before.fields if tag != 'ENAM'
            ], before.rid + ': native damage/weight/value/model/icon/script/name changed'
            assert changed.flags == before.flags and changed.unknown == before.unknown
        assert [(tag, value) for tag, value in next(records(path)).fields if tag in ('MAST', 'DATA')] == [
            (tag, value) for tag, value in header.fields if tag in ('MAST', 'DATA')
        ], 'Morrowind-only weapons must not change addon masters'


def elemental_native_scope_fixture(directory, header, source, assignments, visuals):
    _, _, profiles, _ = read_config()
    native = list(records(SOURCE))
    enchantments = {row.rid: row for row in native if row.kind == b'ENCH'}
    # Independent source coverage, not a mirror of the config's explicit list:
    # every pure single-element native melee weapon, including both Use ranges,
    # except already-reviewed Goldbrand and the converted Staff native type.
    expected, excluded = {}, []
    for row in native:
        if row.kind != b'WEAP':
            continue
        fields = dict(row.fields)
        enchant_id = fields.get('ENAM', b'').rstrip(b'\0').decode('ascii').lower()
        enchant = enchantments.get(enchant_id)
        if not enchant:
            continue
        effects = [value for tag, value in enchant.fields if tag == 'ENAM']
        if len(effects) != 1 or struct.unpack_from('<H', effects[0])[0] not in (14, 15, 16):
            continue
        kind = struct.unpack_from('<H', fields['WPDT'], 8)[0]
        if kind <= 8 and kind != 5 and row.rid != GOLDBRAND:
            expected[row.rid] = row
        else:
            excluded.append(row)
    assert len(expected) == 111 and set(expected) == set(profiles), 'elemental source coverage changed'
    assert sum(struct.unpack_from('<i', dict(enchantments[profiles[rid]['sourceEnchantmentId']].fields)['ENDT'])[0] == 2
               for rid in profiles) == 12, 'Touch/Target activated weapon sources lost'
    for rid in expected:
        assert assignments[rid].startswith('requiem_elem_')
    assert EN_NAMES['banhammer_unique'] == 'Banhammer'
    assert EN_NAMES['claymore_iceblade_unique'] == 'Ice Blade of the Monarch'
    assert EN_NAMES['cloudcleaver_unique'] == 'Cloudcleaver'
    assert EN_NAMES['dagger_fang_unique'] == 'Fang of Haynekhtnamet'
    assert EN_NAMES['dwarven war axe_redas'] == "Redas' Axe"
    assert EN_NAMES['stormkiss'] == 'Stormkiss'
    ordinary = set(expected) - {'banhammer_unique', 'claymore_iceblade_unique', 'cloudcleaver_unique',
                                'dagger_fang_unique', 'dwarven war axe_redas', 'stormkiss'}
    assert all(EN_NAMES[rid] == rid.title() for rid in ordinary), 'ordinary EN source name changed'
    native_enchants = {value['sourceEnchantmentId'] for value in profiles.values()}
    protected = [row for row in native if (row.kind == b'ENCH' and row.rid in native_enchants)
                 or (row.kind == b'CLOT' and dict(row.fields).get('ENAM', b'').rstrip(b'\0').decode('ascii').lower()
                     in native_enchants)]
    # Skip Goldbrand only here: its managed private assignment already has its
    # own preservation model, while all ranged/converted-source copies stay raw.
    protected += [row for row in excluded if row.rid not in assignments]
    assert {row.rid for row in protected if row.kind == b'CLOT'} == {
        'sparkbolt ring', 'ring of lightning bolt', "st. sotha's judgement"}
    path = directory / 'elemental-source-and-shared-consumers.omwaddon'
    stream = [protected[0], *expected.values(), *protected[1:]]
    path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
    check_case(path, source, assignments, visuals, False)
    actual = {(row.kind, row.rid): row for row in list(records(path))[1:]}
    for before in protected:
        assert actual[before.kind, before.rid].raw == before.raw, before.rid + ': shared/ranged source changed'
    for rid, before in expected.items():
        changed = actual[b'WEAP', rid]
        assert [(tag, value) for tag, value in changed.fields if tag != 'ENAM'] == [
            (tag, value) for tag, value in before.fields if tag != 'ENAM'
        ], rid + ': elemental conversion changed native/localized fields'
        assert dict(changed.fields)['FNAM'].decode('cp1251').rstrip('\0'), 'native localized name lost'
        assert changed.flags == before.flags and changed.unknown == before.unknown


def elemental_validation_fixture(directory):
    _, _, profiles, _ = read_config()
    source = {row.rid: row for row in records(SOURCE) if row.kind == b'WEAP'}
    enchants = {row.rid: row for row in records(SOURCE) if row.kind == b'ENCH'}
    rid = 'iron shardblade'  # Actual native CastOnUse/Touch is intentionally eligible.
    profile = {rid: profiles[rid]}
    enchant_id = profiles[rid]['sourceEnchantmentId']
    weapon, enchant = source[rid], enchants[enchant_id]
    def changed(row, tag, value):
        return Record(row.kind, b''.join(sub(key, value if key == tag else old)
                      for key, old in row.fields), row.unknown, row.flags)
    validate_elemental_sources(source, enchants, profiles)
    def rejects(weapons, enchantments, selected=profile):
        try:
            validate_elemental_sources(weapons, enchantments, selected)
        except ValueError:
            return
        raise AssertionError('invalid native elemental source was accepted')
    rejects({}, enchants)
    rejects(source, {})
    rejects(source, enchants, {rid: {**profile[rid], 'sourceEnchantmentId': 'wrong source'}})
    rejects(source, enchants, {rid: {**profile[rid], 'element': 'firedamage'}})
    for kind in (5, 9, 10, 11, 12, 13):
        data = bytearray(dict(weapon.fields)['WPDT']);struct.pack_into('<H', data, 8, kind)
        rejects({rid: changed(weapon, 'WPDT', bytes(data))}, enchants)
    rejects({rid: Record(weapon.kind, weapon.payload, weapon.unknown, weapon.flags | 0x20)}, enchants)
    rejects({rid: changed(weapon, 'ENAM', b'wrong_original\0')}, enchants)
    rejects(source, {enchant_id: changed(enchant, 'ENDT', struct.pack('<4i', 3, 1, 5, 1))})
    effect = dict(enchant.fields)['ENAM']
    rejects(source, {enchant_id: Record(enchant.kind, enchant.payload + sub('ENAM', effect))})
    wrong = bytearray(effect);struct.pack_into('<i', wrong, 4, 0)
    rejects(source, {enchant_id: changed(enchant, 'ENAM', bytes(wrong))})
    header = next(records(SOURCE))
    path = directory / 'readonly-native-source.esm'
    rows = [weapon, enchant]
    path.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
    original = path.read_bytes();path.chmod(0o444)
    try:
        loaded = read_source(path, {rid: 'requiem_elem_fixture_en'}, {}, profile)
        assert loaded[rid].raw == weapon.raw and path.read_bytes() == original, 'source was modified'
    finally:
        path.chmod(0o644)
    path.write_bytes(header_count(header, 3).raw + weapon.raw + enchant.raw + weapon.raw)
    try:
        read_source(path, {rid: 'requiem_elem_fixture_en'}, {}, profile)
    except ValueError as error:
        assert 'Duplicate original source record:' in str(error)
    else:
        raise AssertionError('duplicate original source WEAP was accepted')


def standard_melee_native_scope_fixture(directory, header, source, assignments, visuals):
    _, _, _, profiles = read_config()
    profiles = {rid: profile for rid, profile in profiles.items() if profile.get('family') not in ('original', 'reviewed', 'staff', 'projectile')}
    native = list(records(SOURCE))
    native_enchants = {profile['sourceEnchantmentId'].lower() for profile in profiles.values()}
    excluded_ids = {'dwarven axe_soultrap', 'daedric dagger_soultrap', 'dwarven halberd_soultrap',
                    "karpal's friend", 'dagoth dagger',
                    'axe_queen_of_bats_unique', 'daedric_crescent_unique', 'dwe_jinksword_curse_unique',
                    'erur_dan_spear_unique', 'racerbeak', 'silver dagger_hanin cursed'}
    protected = [row for row in native if row.kind == b'ENCH' and row.rid in native_enchants
                 or row.kind == b'WEAP' and row.rid in excluded_ids]
    assert {row.rid for row in protected if row.kind == b'WEAP'} == excluded_ids
    assert {row.rid for row in protected if row.kind == b'ENCH'} == native_enchants
    assert not (excluded_ids & set(STANDARD_MELEE_WEAPONS)), 'transport-only sources gained reviewed balance profiles'
    enchantments = {row.rid: row for row in native if row.kind == b'ENCH'}
    for rid in APPROVED_ONHIT_WEAPONS:
        original_enchant = enchantments[profiles[rid]['sourceEnchantmentId'].lower()]
        assert struct.unpack_from('<i', dict(original_enchant.fields)['ENDT'])[0] == 1, rid + ': expected native strike source'
        assert all(struct.unpack('<Hbb5i', value)[3] in (1, 2)
                   for tag, value in original_enchant.fields if tag == 'ENAM'), rid + ': unexpected Self source'
    for rid, (_, _, expected_range) in APPROVED_DAMAGE_ONUSE_WEAPONS.items():
        original_enchant = enchantments[profiles[rid]['sourceEnchantmentId'].lower()]
        assert struct.unpack_from('<i', dict(original_enchant.fields)['ENDT'])[0] == 2, rid + ': expected native manual source'
        assert [struct.unpack('<Hbb5i', value)[3] for tag, value in original_enchant.fields if tag == 'ENAM'] == [expected_range]
    for rid, (_, _, expected_ranges, cast_type) in APPROVED_LAST_DAMAGE_WEAPONS.items():
        original_enchant = enchantments[profiles[rid]['sourceEnchantmentId'].lower()]
        assert struct.unpack_from('<i', dict(original_enchant.fields)['ENDT'])[0] == (1 if cast_type == 'on_strike' else 2)
        assert [struct.unpack('<Hbb5i', value)[3] for tag, value in original_enchant.fields if tag == 'ENAM'] == expected_ranges
    for rid, (_, skill, weapon_type) in CONSTANT_MELEE_WEAPONS.items():
        original_enchant = enchantments[profiles[rid]['sourceEnchantmentId'].lower()]
        assert struct.unpack_from('<i', dict(original_enchant.fields)['ENDT'])[0] == 2, rid
        assert [struct.unpack('<Hbb5i', value)[:4] for tag, value in original_enchant.fields if tag == 'ENAM'] == [(83, skill, -1, 0)], rid
        assert struct.unpack_from('<H', dict(source[rid].fields)['WPDT'], 8)[0] == weapon_type, rid
    originals = [source[rid] for rid in profiles]
    assert all(not row.flags and not any(tag == 'SCRI' for tag, _ in row.fields)
               for row in originals), 'reviewed ordinary source metadata changed'
    for english in (False, True):
        path = directory / ('standard-melee-en.omwaddon' if english else 'standard-melee-ru.omwaddon')
        stream = [protected[0], *originals, *protected[1:]]
        path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
        check_case(path, source, assignments, visuals, english)
        actual = {(row.kind, row.rid): row for row in list(records(path))[1:]}
        for before in protected:
            after = actual[before.kind, before.rid]
            if before.kind == b'WEAP' and before.rid in assignments:
                assert dict(after.fields)['ENAM'] == assignments[before.rid].encode('ascii') + b'\0'
                assert [(tag, value) for tag, value in after.fields if tag != 'ENAM'] == [
                    (tag, value) for tag, value in before.fields if tag != 'ENAM']
                assert after.flags == before.flags and after.unknown == before.unknown
            else:
                assert after.raw == before.raw, before.rid + ': protected source changed'
        for before in originals:
            changed = actual[b'WEAP', before.rid]
            assert [(tag, value) for tag, value in changed.fields if tag != 'ENAM'] == [
                (tag, value) for tag, value in before.fields if tag != 'ENAM'
            ], before.rid + ': standard melee conversion changed native/localized fields'
            assert changed.flags == before.flags and changed.unknown == before.unknown
        assert [(tag, value) for tag, value in next(records(path)).fields if tag in ('MAST', 'DATA')] == [
            (tag, value) for tag, value in header.fields if tag in ('MAST', 'DATA')
        ], 'Morrowind-only standard melee weapons must not change addon masters'


def standard_melee_validation_fixture(directory):
    _, _, _, profiles = read_config()
    profiles = {rid: profile for rid, profile in profiles.items() if profile.get('family') not in ('original', 'reviewed', 'staff', 'projectile')}
    source = {row.rid: row for row in records(SOURCE) if row.kind == b'WEAP'}
    enchants = {row.rid: row for row in records(SOURCE) if row.kind == b'ENCH'}
    validate_standard_sources(source, enchants, profiles)
    rid = "mephala's teacher"  # Mixed Frost/Drain Fatigue is explicitly reviewed, never auto-enrolled.
    profile = {rid: profiles[rid]}
    enchant_id = profiles[rid]['sourceEnchantmentId']
    weapon, enchant = source[rid], enchants[enchant_id]
    def changed(row, tag, value):
        return Record(row.kind, b''.join(sub(key, value if key == tag else old)
                      for key, old in row.fields), row.unknown, row.flags)
    def rejects(weapons, enchantments, selected=profile):
        try:
            validate_standard_sources(weapons, enchantments, selected)
        except ValueError:
            return
        raise AssertionError('invalid native standard melee source was accepted')
    rejects({}, enchants)
    rejects(source, {})
    rejects(source, enchants, {rid: {**profile[rid], 'sourceEnchantmentId': 'wrong source'}})
    rejects(source, enchants, {rid: {**profile[rid], 'sourceEffectIds': [16]}})
    rejects(source, enchants, {rid: {**profile[rid], 'sourceEffectIds': [20, 16]}})
    rejects(source, enchants, {rid: {**profile[rid], 'sourceEffectIds': [16, 19]}})
    for kind in (5, 9, 10, 11, 12, 13):
        data = bytearray(dict(weapon.fields)['WPDT']);struct.pack_into('<H', data, 8, kind)
        rejects({rid: changed(weapon, 'WPDT', bytes(data))}, enchants)
    rejects({rid: Record(weapon.kind, weapon.payload, weapon.unknown, weapon.flags | 0x20)}, enchants)
    rejects({rid: changed(weapon, 'ENAM', b'wrong_original\0')}, enchants)
    rejects(source, {enchant_id: changed(enchant, 'ENDT', struct.pack('<4i', 3, 1, 5, 1))})
    rejects(source, {enchant_id: Record(enchant.kind, enchant.payload, enchant.unknown, enchant.flags | 0x20)})
    effect = next(value for tag, value in enchant.fields if tag == 'ENAM')
    rejects(source, {enchant_id: Record(enchant.kind, enchant.payload + sub('ENAM', effect))})
    for index, format_, value in ((1, '<b', 0), (2, '<b', 0), (4, '<i', 0)):
        wrong = bytearray(effect);struct.pack_into(format_, wrong, index, value)
        rejects(source, {enchant_id: changed(enchant, 'ENAM', bytes(wrong))})
    rejects(source, {enchant_id: changed(enchant, 'ENAM', effect[:-1])})
    # New approved sources must remain native strikes; the three earlier
    # reviewed manual sources deliberately retain their source cast-type rules.
    strike_rid = 'steel jinkblade'
    strike_profile = {strike_rid: profiles[strike_rid]}
    strike_enchant_id = strike_profile[strike_rid]['sourceEnchantmentId']
    strike_enchant = enchants[strike_enchant_id]
    for wrong_type in (0, 2, 3):
        rejects(source, {**enchants, strike_enchant_id: changed(
            strike_enchant, 'ENDT', struct.pack('<4i', wrong_type, 1, 5, 1))}, strike_profile)
    for manual_rid in APPROVED_DAMAGE_ONUSE_WEAPONS:
        manual_profile = {manual_rid: profiles[manual_rid]}
        manual_enchant_id = manual_profile[manual_rid]['sourceEnchantmentId']
        manual_enchant = enchants[manual_enchant_id]
        rejects(source, {**enchants, manual_enchant_id: changed(
            manual_enchant, 'ENDT', struct.pack('<4i', 1, 1, 5, 1))}, manual_profile)
        rejects(source, enchants, {manual_rid: {**profiles[manual_rid], 'sourceEnchantmentId':
            'wound_en' if manual_rid == 'war axe of wounds' else 'viper_en'}})
    # Preserve the established read_source API for old callers; new sources
    # additionally authenticate their explicit original effect sequence.
    header = next(records(SOURCE))
    path = directory / 'readonly-standard-native-source.esm'
    rows = [weapon, enchant]
    path.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
    original = path.read_bytes();path.chmod(0o444)
    try:
        loaded = read_source(path, {rid: 'requiem_std_fixture_en'}, {}, {}, profile)
        assert loaded[rid].raw == weapon.raw and path.read_bytes() == original, 'source was modified'
    finally:
        path.chmod(0o644)


def utility_weapon_sources_fixture(directory, header, source, assignments, visuals):
    _, _, _, profiles = read_config()
    native = list(records(SOURCE))
    enchants = {row.rid: row for row in native if row.kind == b'ENCH'}
    original_ids = {'blade of heaven', "saint's black sword_en", "vivec's kiss_en"}
    protected = [enchants[rid] for rid in sorted(original_ids)]
    selected = [source[rid] for rid in (*APPROVED_SELF_ONUSE_WEAPONS, WATER_SPEAR)]
    for english in (False, True):
        path = directory / ('utility-source-en.omwaddon' if english else 'utility-source-ru.omwaddon')
        stream = [protected[0], *selected, *protected[1:]]
        path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
        check_case(path, source, assignments, visuals, english)
        actual = {(row.kind, row.rid): row for row in list(records(path))[1:]}
        for before in protected:
            assert actual[before.kind, before.rid].raw == before.raw, before.rid + ': original shared ENCH changed'
        for before in selected:
            assert [(tag, value) for tag, value in actual[b'WEAP', before.rid].fields if tag != 'ENAM'] == [
                (tag, value) for tag, value in before.fields if tag != 'ENAM'
            ], before.rid + ': physical/source fields changed'
    # Self is permitted only by exact per-effect source review. Dropping that
    # explicit review must retain the ordinary non-Self rejection.
    for rid in (*APPROVED_SELF_ONUSE_WEAPONS, 'steel jinkblade of the aegis', 'merisan club'):
        selected_profile = dict(profiles[rid]);selected_profile.pop('sourceEffectRanges')
        try:
            validate_standard_sources(source, enchants, {rid: selected_profile})
        except ValueError:
            pass
        else:
            raise AssertionError(rid + ': unapproved Self source accepted')
        selected_profile = {**profiles[rid], 'sourceEffectRanges': [1] * len(profiles[rid]['sourceEffectIds'])}
        try:
            validate_standard_sources(source, enchants, {rid: selected_profile})
        except ValueError:
            pass
        else:
            raise AssertionError(rid + ': mismatched exact Self range accepted')
    # The held-channel assignment authenticates its original source using the
    # same validator, without enrolling it as an ordinary on-hit archetype.
    weapon = source[WATER_SPEAR];enchant = enchants["vivec's kiss_en"]
    native_header = next(records(SOURCE))
    path = directory / 'water-channel-original-source.esm'
    def changed(row, tag, value):
        return Record(row.kind, b''.join(sub(key, value if key == tag else old)
                      for key, old in row.fields), row.unknown, row.flags)
    def load(weapon_row, enchant_row):
        path.write_bytes(header_count(native_header, 2).raw + weapon_row.raw + enchant_row.raw)
        return read_source(path, {WATER_SPEAR: 'requiem_water_spear_en'}, {}, {})
    assert load(weapon, enchant)[WATER_SPEAR].raw == weapon.raw
    data = bytearray(dict(weapon.fields)['WPDT']);struct.pack_into('<H', data, 8, 0)
    wrong_range = bytearray(dict(enchant.fields)['ENAM']);struct.pack_into('<i', wrong_range, 4, 1)
    wrong_effect = bytearray(dict(enchant.fields)['ENAM']);struct.pack_into('<H', wrong_effect, 0, 75)
    for weapon_row, enchant_row in (
        (changed(weapon, 'WPDT', bytes(data)), enchant),
        (changed(weapon, 'ENAM', b'wrong_original\0'), enchant),
        (weapon, changed(enchant, 'ENDT', struct.pack('<4i', 2, 1, 5, 1))),
        (weapon, changed(enchant, 'ENAM', bytes(wrong_range))),
        (weapon, changed(enchant, 'ENAM', bytes(wrong_effect))),
    ):
        try:
            load(weapon_row, enchant_row)
        except ValueError:
            pass
        else:
            raise AssertionError('invalid original Water Spear source was accepted')


def constant_melee_source_validation_fixture(source):
    _, _, _, profiles = read_config()
    enchants = {row.rid: row for row in records(SOURCE) if row.kind == b'ENCH'}
    def changed(row, tag, value):
        return Record(row.kind, b''.join(sub(key, value if key == tag else old)
                      for key, old in row.fields), row.unknown, row.flags)
    def rejects(rid, profile, enchantments=enchants):
        try:
            validate_standard_sources(source, enchantments, {rid: profile})
        except ValueError:
            return
        raise AssertionError(rid + ': incorrect original skill/Self/type metadata accepted')
    for rid in CONSTANT_MELEE_WEAPONS:
        profile = profiles[rid]
        enchant_id = profile['sourceEnchantmentId']
        enchant = enchants[enchant_id]
        validate_standard_sources(source, enchants, {rid: profile})
        absent_skill = dict(profile);absent_skill.pop('sourceSkillIds')
        rejects(rid, absent_skill)
        rejects(rid, {**profile, 'sourceSkillIds': [-1]})
        rejects(rid, {**profile, 'sourceSkillIds': [0]})
        absent_self = dict(profile);absent_self.pop('sourceEffectRanges')
        rejects(rid, absent_self)
        rejects(rid, {**profile, 'sourceEffectRanges': [1]})
        rejects(rid, profile, {**enchants, enchant_id: changed(
            enchant, 'ENDT', struct.pack('<4i', 1, 1, 5, 1))})
        effect = bytearray(dict(enchant.fields)['ENAM']);struct.pack_into('<b', effect, 3, 0)
        rejects(rid, profile, {**enchants, enchant_id: changed(enchant, 'ENAM', bytes(effect))})


def reviewed_unique_source_and_weight_fixture(directory, header, source, assignments):
    _, _, _, profiles = read_config()
    selected = {rid: profile for rid, profile in profiles.items()
                if profile.get('family') in ('reviewed', 'staff', 'projectile')}
    enchants, weapon_files, enchant_files = {}, {}, {}
    for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
        for row in records(SOURCE.with_name(name)):
            if row.kind == b'WEAP':
                weapon_files[row.rid] = name
            elif row.kind == b'ENCH':
                enchants[row.rid] = row
                enchant_files[row.rid] = name
    validate_original_sources(source, enchants, selected, weapon_files, enchant_files)
    # Authenticate reviewed CE/on-use and expansion staff sources as strictly
    # as original strikes, without admitting staff to ordinary melee profiles.
    for rid in selected:
        p = selected[rid]
        for key, value in (
                ('sourceEnchantmentId', 'foreign enchantment'),
                ('sourceENDTHex', '00' * 16),
                ('sourceEffectBytesHex', ['00' * 24]),
                ('sourceWeaponType', (p['sourceWeaponType'] + 1) % 9),
                ('sourceFile', 'Other.esm'), ('sourceEnchantmentFile', 'Other.esm')):
            try:
                validate_original_sources(source, enchants, {rid: {**p, key: value}},
                                          weapon_files, enchant_files)
            except ValueError:
                pass
            else:
                raise AssertionError(rid + ': reviewed unique source accepted changed ' + key)
    rid = 'warhammer_crusher_unique'
    path = directory / 'reviewed-unique-weight.omwaddon'
    stream = [source[rid], source['longsword_umbra_unique']]
    path.write_bytes(header_count(header, len(stream)).raw + b''.join(row.raw for row in stream))
    picked = {key: assignments[key] for key in selected}
    weights = {key: p['nativeWeight'] for key, p in selected.items() if 'nativeWeight' in p}
    first = build(path, source, picked, False, weights=weights)
    path.write_bytes(first)
    actual = {row.rid: row for row in records(path) if row.kind == b'WEAP'}
    for key in selected:
        old, new = source[key], actual[key]
        assert dict(new.fields)['ENAM'] == picked[key].encode('ascii') + b'\0'
        before, after = dict(old.fields)['WPDT'], dict(new.fields)['WPDT']
        if key == rid:
            assert struct.unpack_from('<f', after)[0] == 1.0 and after[4:] == before[4:]
        else:
            assert after == before, key + ': another unique weight/damage/Speed/Reach changed'
        assert [(tag, value) for tag, value in old.fields if tag not in ('ENAM', 'WPDT')] == [
            (tag, value) for tag, value in new.fields if tag not in ('ENAM', 'WPDT')]
        assert old.flags == new.flags and old.unknown == new.unknown
    assert build(path, source, picked, False, weights=weights) == first
    for invalid in ({rid: 0}, {rid: -1}, {'foreign weapon': 1}):
        try:
            build(path, source, picked, weights=invalid)
        except ValueError:
            pass
        else:
            raise AssertionError('invalid native weight override accepted')


def projectile_native_scope_fixture(directory, header, source, assignments):
    _, _, _, profiles = read_config()
    profiles = {rid: profile for rid, profile in profiles.items() if profile.get('family') == 'projectile'}
    weapons, enchants, other, scripts = {}, {}, {}, []
    for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
        for row in records(SOURCE.with_name(name)):
            if row.kind == b'WEAP':
                weapons[row.rid] = row
            elif row.kind == b'ENCH':
                enchants[row.rid] = row
            elif row.kind in (b'CLOT', b'ARMO'):
                other[row.kind, row.rid] = row
            elif row.kind == b'SCPT' and dict(row.fields)['SCHD'][:32].rstrip(b'\0').lower() == b'replenishammoshock':
                scripts.append(row)
    expected = {rid for rid, row in weapons.items()
                if struct.unpack_from('<H', dict(row.fields)['WPDT'], 8)[0] in (11, 12, 13)
                and dict(row.fields).get('ENAM', b'').rstrip(b'\0')}
    assert len(expected) == 56 and set(profiles) == expected, 'official projectile source omitted or scope broadened'
    assert len(scripts) == 1 and b'centurion_projectile_dart_shock' in dict(scripts[0].fields)['SCTX']
    ench_ids = {p['sourceEnchantmentId'] for p in profiles.values()}
    assert len(ench_ids) == 33
    protected = [enchants[eid] for eid in sorted(ench_ids)]
    protected.extend(row for rid, row in weapons.items() if rid not in profiles
                     and dict(row.fields).get('ENAM', b'').rstrip(b'\0').decode('ascii').lower() in ench_ids)
    protected.extend(row for row in other.values()
                     if dict(row.fields).get('ENAM', b'').rstrip(b'\0').decode('ascii').lower() in ench_ids)
    protected.extend(scripts)
    picked = {rid: assignments[rid] for rid in profiles}
    for english in (False, True):
        path = directory / ('projectile-scope-en.omwaddon' if english else 'projectile-scope-ru.omwaddon')
        path.write_bytes(header_count(header, len(protected)).raw + b''.join(row.raw for row in protected))
        check_case(path, source, picked, {}, english)
        actual = list(records(path))[1:]
        assert [row.raw for row in actual[:len(protected)]] == [row.raw for row in protected], 'shared source ENCH/weapon/script changed'
        copied = {row.rid: row for row in actual[len(protected):]}
        assert set(copied) == expected
        for rid, row in copied.items():
            before = source[rid]
            allowed = {'ENAM', 'FNAM'} if english else {'ENAM'}
            assert [(k, v) for k, v in row.fields if k not in allowed] == [
                (k, v) for k, v in before.fields if k not in allowed], rid + ': projectile physical/price/assets/script changed'
            assert row.flags == before.flags and row.unknown == before.unknown


def main():
    assignments, visuals, source = inputs()
    with tempfile.TemporaryDirectory(prefix='requiem-staff-patch-test-') as directory:
        directory = Path(directory)
        for name in ADDONS:
            current = (ROOT / name).read_bytes()
            path = directory / name
            path.write_bytes(current)
            result = check_case(path, source, assignments, visuals, name == 'Requiem_EN.omwaddon')
            assert result == current, name + ': patch must be up to date'
        header = next(records(ROOT / ADDONS[0]))
        source_fixtures(directory, header, source, assignments, visuals)
        contact_weapon_scope_fixture(directory, header, source, assignments, visuals)
        explicit_profile_export_fixture(directory)
        bound_weapon_scope_fixture(directory, header, source, assignments, visuals)
        elemental_native_scope_fixture(directory, header, source, assignments, visuals)
        elemental_validation_fixture(directory)
        standard_melee_native_scope_fixture(directory, header, source, assignments, visuals)
        standard_melee_validation_fixture(directory)
        utility_weapon_sources_fixture(directory, header, source, assignments, visuals)
        constant_melee_source_validation_fixture(source)
        reviewed_unique_source_and_weight_fixture(directory, header, source, assignments)
        projectile_native_scope_fixture(directory, header, source, assignments)
    print("PASS: 32 roster staffs +2 reviewed expansion casting staffs + Auriel/Bonebiter/Sanguine + exact Goldbrand/Eltonbrand/Mehrunes' Razor/Molag Bal/Scourge/Chrysamere links; original shared ENCH and museum fields preserved; Sanguine steel model/icon only; "
          '12 Morrowind-only Bound links, shared ENCH/amulet/TD exclusions, quest flags/scripts; '
          '111 exact elemental melee links/source ENCH+effect validation; all shared ENCH/clothing/ranged protected; '
          '52 standard contacts +6 constants +8 original museum transport-only +81 reviewed sources/80 weapons; exact original source facts/skills/Self ranges,81 reviewed link precedence including bothKingOath forms/original Use/CE/physical staff,Skullcrusher native weight1 only; '
          'Water Spear held-channel exact original type/effect/range authentication; '
          '56 official projectile links/33 shared source ENCH; fixed source scope and source byte auth; native projectile fields/localization and Centurion replenishment script preserved; '
          'all3 addon headers, stable stream positions, duplicate rejection, idempotence, '
          'RU/EN source fallback and unrelated bytes preserved')


if __name__ == '__main__':
    main()
