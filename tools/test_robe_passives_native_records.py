#!/usr/bin/env python3
"""All twenty-nine official robe links: authenticated sources and narrow native edits."""
import hashlib
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import (ADDONS, EN_NAMES, ROOT, SOURCE, build,
                                build_apparel_overrides, read_apparel_config,
                                read_apparel_source, read_apparel_values, read_apparel_names)
from test_apparel_enchantment_removal import APPAREL, clothing, with_fields
from test_shoe_speech_native_records import approved_name, assert_only_link


# Independent reviewed identities, original ENCH links and private replacements.
ROBES = {
    'flameguard robe': ('flameguard_en', 'requiem_robe_flameguard_en'),
    'frostguard robe': ('frostguard_en', 'requiem_robe_frostguard_en'),
    'shockguard robe': ('shockguard_en', 'requiem_robe_shockguard_en'),
    'poisonguard robe': ('poisonguard_en', 'requiem_robe_poisonguard_en'),
    'magickguard robe': ('magickguard_en', 'requiem_robe_magickguard_en'),
    'flameeater robe': ('flameeater robe_en', 'requiem_robe_flameeater_en'),
    'frosteater robe': ('frosteater robe_en', 'requiem_robe_frosteater_en'),
    'shockeater robe': ('shockeater robe_en', 'requiem_robe_shockeater_en'),
    'poisoneater robe': ('poisoneater robe_en', 'requiem_robe_poisoneater_en'),
    'hortatorrobe': ('hortatorrobe_uniq', 'requiem_robe_hortator_en'),
    "veloth's robe": ("veloth's benison_en", 'requiem_robe_veloth_en'),
    'robe of st roris': ('stroris_en', 'requiem_robe_st_roris_en'),
    'extravagant_robe_01_red': ('redasrobe_en', 'requiem_robe_redas_en'),
    'robe of burdens': ('burden_en', 'requiem_robe_burdens_en'),
    'robe of trials': ('helljoint_en', 'requiem_robe_trials_en'),
    'weeping robe': ('weeping wound_en', 'requiem_robe_weeping_en'),
    "adusamsi's_robe": ("medusa's gaze_en", 'requiem_robe_adusamsi_en'),
    'robe_of_erur_dan': ('wit-weaver_en', 'requiem_robe_erur_dan_en'),
    'extravagant_robe_02_elanande': ('robe_elanande_en', 'requiem_robe_elanande_en'),
    'hort_ledd_robe_unique': ('hort_ledd_shield', 'requiem_robe_hort_ledd_en'),
    'flamemirror robe': ('flamemirror robe_en', 'requiem_robe_flamemirror_en'),
    'frostmirror robe': ('frostmirror robe_en', 'requiem_robe_frostmirror_en'),
    'shockmirror robe': ('shockmirror robe_en', 'requiem_robe_shockmirror_en'),
    'poisonmirror robe': ('poisonmirror robe_en', 'requiem_robe_poisonmirror_en'),
    "exquisite_robe_drake's pride": ('drakespride_en_uniq', 'requiem_robe_drake_en'),
    'mantle of woe': ('mantle_woe_en', 'requiem_robe_woe_en'),
    'bm_nordic01_robe_whitewalk': ('whitewalker_en', 'requiem_robe_whitewalker_en'),
    'robe_lich_unique': ('robe_lich_en', 'requiem_robe_lich_en'),
    'robe_lich_unique_x': ('robe_lich_en', 'requiem_robe_lich_en'),
}
NAMES = {
    'flameguard robe': 'Flameguard Robe',
    'frostguard robe': 'Frostguard Robe',
    'shockguard robe': 'Shockguard Robe',
    'poisonguard robe': 'Poisonguard Robe',
    'magickguard robe': 'Magickguard Robe',
    'flameeater robe': 'Flameeater Robe',
    'frosteater robe': 'Frosteater Robe',
    'shockeater robe': 'Shockeater Robe',
    'poisoneater robe': 'Poisoneater Robe',
    'hortatorrobe': 'Robe of the Hortator',
    "veloth's robe": "Veloth's Robe",
    'robe of st roris': 'Robe of St. Roris',
    'extravagant_robe_01_red': 'Redas Robe of Deeds',
    'robe of burdens': 'Robe of Burdens',
    'robe of trials': 'Robe of Trials',
    'weeping robe': 'Weeping Robe',
    "adusamsi's_robe": "Adusamsi's Robe",
    'robe_of_erur_dan': 'Robe of Erur-Dan the Wise',
    'extravagant_robe_02_elanande': "Elanande's Robe",
    'hort_ledd_robe_unique': 'Robe of Hort-Ledd',
    'flamemirror robe': 'Flamemirror Robe',
    'frostmirror robe': 'Frostmirror Robe',
    'shockmirror robe': 'Shockmirror Robe',
    'poisonmirror robe': 'Poisonmirror Robe',
    "exquisite_robe_drake's pride": "Robe of the Drake's Pride",
    'mantle of woe': 'Mantle of Woe',
    'bm_nordic01_robe_whitewalk': 'Whitewalker',
    'robe_lich_unique': 'Robe of the Lich',
    'robe_lich_unique_x': 'Robe of the Lich',
}
DLC_ROBES = {
    'extravagant_robe_02_elanande': 'Tribunal.esm',
    'robe_lich_unique': 'Tribunal.esm',
    'robe_lich_unique_x': 'Tribunal.esm',
    'mantle of woe': 'Bloodmoon.esm',
    'bm_nordic01_robe_whitewalk': 'Bloodmoon.esm',
}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid robe assignment/source accepted')


def actual_addons(profiles, assignments):
    """The installed official source is read-only; check all three own addons."""
    if not SOURCE.is_file():
        return False
    masters = {SOURCE.with_name(profile.get('sourceFile', SOURCE.name)) for profile in profiles.values()}
    before_masters = {path: hashlib.sha256(path.read_bytes()).digest() for path in masters}
    # Independent complete census, rather than just checking that configured IDs
    # happen to exist. Official source evidence remains read-only and unedited.
    official = {}
    for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
        for row in records(SOURCE.with_name(name)):
            if row.kind != b'CLOT':
                continue
            fields = dict(row.fields)
            if struct.unpack_from('<i', fields['CTDT'])[0] == 4 and fields.get('ENAM'):
                official[row.rid] = (name, fields['ENAM'].rstrip(b'\0').decode('ascii').lower())
            else:
                official.pop(row.rid, None)
    assert len(official) == 29 and set(official) == set(ROBES)
    assert {name: sum(origin == name for origin, _ in official.values()) for name in
            ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')} == {
                'Morrowind.esm': 24, 'Tribunal.esm': 3, 'Bloodmoon.esm': 2}
    for rid, (origin, enchant) in official.items():
        assert origin == DLC_ROBES.get(rid, 'Morrowind.esm') and enchant == ROBES[rid][0]
    source = read_apparel_source(SOURCE, profiles)
    assert dict(source['robe_lich_unique_x'].fields)['SCRI'].rstrip(b'\0').lower() == b'museumrobelich'
    with tempfile.TemporaryDirectory(prefix='requiem-robes-installed-') as directory:
        prices = read_apparel_values()
        names = read_apparel_names()
        for name in ADDONS:
            path = ROOT / name
            parsed = list(records(path))
            assert parsed[0].kind == b'TES3'
            assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
            selected = [row for row in parsed if row.kind == b'CLOT' and row.rid in ROBES]
            assert len(selected) == len(ROBES) and {row.rid for row in selected} == set(ROBES)
            for row in selected:
                assert_only_link(source[row.rid], row, assignments[row.rid],
                                 english_copy=name == 'Requiem_EN.omwaddon',
                                 expected_value=prices[row.rid],
                                 expected_name=approved_name(names, row.rid, name == 'Requiem_EN.omwaddon'))
            # Reapplying the reviewed links must preserve the entire byte stream,
            # including all old weapon/apparel/native ENCH records and positions.
            copy = Path(directory) / name
            data = path.read_bytes()
            copy.write_bytes(data)
            assert build(copy, {}, {}, name == 'Requiem_EN.omwaddon', apparel=source,
                         apparel_assignments=assignments) == data
    assert {path: hashlib.sha256(path.read_bytes()).digest() for path in masters} == before_masters
    return True


def main():
    profiles = read_apparel_config()
    assert len(ROBES) == 29 and len({target for _, target in ROBES.values()}) == 28
    assert len(profiles) == 283 and sum('replacement' in p for p in profiles.values()) == 272
    assert {rid for rid, p in profiles.items() if 'replacement' not in p} == set(APPAREL)
    assert {rid for rid, p in profiles.items() if p['type'] == 4} == set(ROBES)
    assignments = {rid: target for rid, (_, target) in ROBES.items()}
    source = {rid: clothing(rid, 4, enchant, localized=True)
              for rid, (enchant, _) in ROBES.items()}
    for rid, (enchant, target) in ROBES.items():
        expected = {'type': 4, 'enchantment': enchant, 'replacement': target}
        if rid in DLC_ROBES:
            expected['sourceFile'] = DLC_ROBES[rid]
        assert profiles[rid] == expected
        assert EN_NAMES[rid] == NAMES[rid]
        assert len(target.encode('ascii')) < 32
    # Native shared ENCHs, foreign robe/ring users and same-ID other types stay
    # byte-identical. The builder owns only these exact CLOT.ENAM links.
    foreign = []
    for index, (enchant, _) in enumerate(ROBES.values()):
        foreign.extend([
            Record(b'ENCH', sub('NAME', enchant.encode() + b'\0')
                   + sub('ENDT', struct.pack('<4i', 2, 17, 85, 0))
                   + sub('ENAM', struct.pack('<Hbb5i', 90, -1, -1, 0, 0, 10, 20, 40)), 37, 0x400),
            clothing('foreign-robe-' + str(index), 4, enchant, localized=True),
            clothing('foreign-ring-' + str(index), 8, enchant, localized=True),
        ])
    foreign.extend([clothing('unreviewed-robe-lich', 4, 'robe_lich_en', localized=True),
                    clothing('unreviewed-flamemirror', 4, 'flamemirror robe_en', localized=True),
                    Record(b'WEAP', sub('NAME', b'flameguard robe\0')
                           + sub('ENAM', b'flameguard_en\0'))])
    foreign_bytes = [row.raw for row in foreign]
    source_bytes = {rid: row.raw for rid, row in source.items()}
    for mode in ('missing', 'native', 'cleared', 'private'):
        current = []
        for rid, row in source.items():
            if mode == 'native':
                current.append(row)
            elif mode == 'cleared':
                current.append(with_fields(row, [(t, v) for t, v in row.fields if t != 'ENAM']))
            elif mode == 'private':
                current.append(with_fields(row, [(t, assignments[rid].encode() + b'\0' if t == 'ENAM' else v)
                                                  for t, v in row.fields]))
        original = foreign[:2] + current + foreign[2:]
        for english in (False, True):
            result = build_apparel_overrides(original, source, english, assignments)
            assert len(result) == len(original) + (len(ROBES) if mode == 'missing' else 0)
            assert [row.raw for row in result if not (row.kind == b'CLOT' and row.rid in ROBES)] == foreign_bytes
            for row in result:
                if row.kind == b'CLOT' and row.rid in ROBES:
                    before = source[row.rid] if mode == 'missing' else next(r for r in current if r.rid == row.rid)
                    assert_only_link(before, row, assignments[row.rid], english_copy=english and mode == 'missing')
            assert [row.raw for row in build_apparel_overrides(result, source, english, assignments)] == [
                row.raw for row in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    rid = 'flameguard robe'
    one_source, one_assignment = {rid: source[rid]}, {rid: assignments[rid]}
    denied(lambda: build_apparel_overrides([], one_source))  # No implicit removal from robes.
    denied(lambda: build_apparel_overrides([], {}, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], one_source, assignments={rid: ''}))
    denied(lambda: build_apparel_overrides([source[rid], source[rid]], one_source, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], {rid: with_fields(source[rid], source[rid].fields, kind=b'WEAP')},
                                          assignments=one_assignment))
    for kind in (0, 2, 7):
        denied(lambda: build_apparel_overrides([], {rid: clothing(rid, kind, 'flameguard_en')},
                                              assignments=one_assignment))
    for kind in (0, 1, 2, 3, 5, 6, 7, 8, 9):
        denied(lambda: build_apparel_overrides([clothing(rid, kind, 'flameguard_en')], one_source,
                                              assignments=one_assignment))
    duplicate = with_fields(source[rid], source[rid].fields + [('ENAM', b'wrong\0')])
    denied(lambda: build_apparel_overrides([duplicate], one_source, assignments=one_assignment))
    for deleted in (with_fields(source[rid], source[rid].fields, flags=0x20),
                    with_fields(source[rid], source[rid].fields + [('DELE', bytes(4))])):
        denied(lambda: build_apparel_overrides([], {rid: deleted}, assignments=one_assignment))
        denied(lambda: build_apparel_overrides([deleted], one_source, assignments=one_assignment))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    selected = {key: profiles[key] for key in ROBES}
    with tempfile.TemporaryDirectory(prefix='requiem-robe-native-') as directory:
        path = Path(directory) / 'Morrowind.esm'
        def write(rows, target=path):
            target.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
        write([row for key, row in source.items() if key not in DLC_ROBES])
        for name in ('Tribunal.esm', 'Bloodmoon.esm'):
            write([source[key] for key, master in DLC_ROBES.items() if master == name], path.with_name(name))
        assert {key: row.raw for key, row in read_apparel_source(path, selected).items()} == source_bytes
        # Each DLC robe must authenticate against its master even if a same-ID
        # Morrowind record exists. Never fall back to the base-game copy.
        for dlc_rid, master in DLC_ROBES.items():
            dlc_profile = {dlc_rid: profiles[dlc_rid]}
            dlc_path = path.with_name(master)
            write([source[dlc_rid]])
            write([], dlc_path)
            denied(lambda: read_apparel_source(path, dlc_profile))
            write([clothing(dlc_rid, 4, 'wrong_en')], dlc_path)
            denied(lambda: read_apparel_source(path, dlc_profile))
            write([source[dlc_rid]], dlc_path)
            assert read_apparel_source(path, dlc_profile)[dlc_rid].raw == source[dlc_rid].raw
            denied(lambda: read_apparel_source(path, {dlc_rid: {
                **profiles[dlc_rid], 'sourceFile': 'external.esm'}}))
        for rows in ([source[rid], source[rid]], [], [clothing(rid, 4, 'wrong_en')], [duplicate],
                     [with_fields(source[rid], source[rid].fields, flags=0x20)],
                     [with_fields(source[rid], source[rid].fields + [('DELE', bytes(4))])]):
            write(rows)
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        for kind in (0, 1, 2, 3, 5, 6, 7, 8, 9):
            write([clothing(rid, kind, 'flameguard_en')])
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        write(foreign)
        assert build(path, {}, {}) == path.read_bytes()
        for english in (False, True):
            write(foreign)
            data = build(path, {}, {}, english, apparel=source, apparel_assignments=assignments)
            path.write_bytes(data)
            parsed = list(records(path))
            assert len(parsed) == 1 + len(foreign) + len(ROBES)
            assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
            assert [row.raw for row in parsed[1:1 + len(foreign)]] == foreign_bytes
            for row in parsed[-len(ROBES):]:
                assert_only_link(source[row.rid], row, assignments[row.rid], english_copy=english)
            assert build(path, {}, {}, english, apparel=source, apparel_assignments=assignments) == data
    installed = actual_addons(selected, assignments)
    print('PASS: all29 official robe links and28 private ENCHs; source/shared ENCH/foreign users, native fields/quest/body order/locales, '
          'source/type/deletion/duplicate guards, header/default builder and idempotence'
          + ('; complete official master census and all3 own addons verified' if installed else '; installed source unavailable'))


if __name__ == '__main__':
    main()
