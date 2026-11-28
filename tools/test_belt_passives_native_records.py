#!/usr/bin/env python3
"""Forty-one reviewed belt links, with actual apparel builder and isolated native sources."""
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import Record, header_count, records, sub
from build_staff_records import build, build_apparel_overrides, read_apparel_config, read_apparel_source
from test_apparel_enchantment_removal import APPAREL, clothing, with_fields
from test_shoe_speech_native_records import assert_only_link


# Source identities and approved private targets are independent of the exporter.
BELTS = {
    'first barrier belt': ('first barrier_en', 'requiem_belt_first_barrier_en'),
    'second barrier belt': ('second barrier_en', 'requiem_belt_second_barrier_en'),
    'third barrier belt': ('third barrier_en', 'requiem_belt_third_barrier_en'),
    'brawlers_belt': ('shield_en', 'requiem_belt_brawlers_en'),
    "hunter's belt": ('second barrier_en', 'requiem_belt_hunters_en'),
    'champion belt': ('third barrier_en', 'requiem_belt_champion_en'),
    'feather belt': ('feather_en', 'requiem_belt_feather_en'),
    'blood belt': ('blood gift_en', 'requiem_belt_blood_en'),
    'belt of vigor': ('vigor_en', 'requiem_belt_vigor_en'),
    "belt of orc's strength": ("orc's strength_en", 'requiem_belt_orc_strength_en'),
    'belt of charisma': ('charisma_en', 'requiem_belt_charisma_en'),
    'belt of feet of notorgo': ('feet of notorgo_en', 'requiem_belt_notorgo_en'),
    'belt of fortitude': ('fortitude_en', 'requiem_belt_fortitude_en'),
    'belt of iron will': ('iron will_peakstar_en', 'requiem_belt_iron_will_en'),
    'belt of nimbleness': ('nimbleness_en', 'requiem_belt_nimbleness_en'),
    'belt of wisdom': ('wisdom_en', 'requiem_belt_wisdom_en'),
    "bugharz's belt": ("orc's strength_en", 'requiem_belt_bugharz_en'),
    "herder's belt": ('first barrier_en', 'requiem_belt_herders_en'),
    'khan belt': ('fourth barrier_en', 'requiem_belt_khan_en'),
    'hortatorbelt': ('hortatorbelt_uniq', 'requiem_belt_hortator_en'),
    'artifact_belt_of_heartfire': ('ward of uthol', 'requiem_belt_heartfire_art_en'),
    'belt of heartfire': ('ward of uthol', 'requiem_belt_heartfire_en'),
    'extravagant_belt_hf': ('ward of uthol', 'requiem_belt_heartfire_ext_en'),
    "belt of balyna's soothing balm": ("balyna's soothing balm_en", 'requiem_belt_balyna_en'),
    'life belt': ("veloth's benison_en", 'requiem_belt_life_en'),
    'hearth belt': ('hearth heal_en', 'requiem_belt_hearth_en'),
    'belt_goval': ('belt_goval_en', 'requiem_belt_ralen_en'),
    'peakstar_belt_unique': ('iron will_peakstar_en', 'requiem_belt_peakstar_en'),
    "watcher's belt": ('sanctuary_en', 'requiem_belt_watchers_en'),
    "father's belt": ("father's hand_en", 'requiem_belt_fathers_en'),
    'belt of the armor of god': ('armor of god_en', 'requiem_belt_armor_god_en'),
    "malipu_ataman's_belt": ('malipu-ataman_en', 'requiem_belt_malipu_en'),
    'belt of free action': ('free action_en', 'requiem_belt_free_action_en'),
    'belt of jack of trades': ('jack of trades_en', 'requiem_belt_jack_trades_en'),
    'belt of northern knuck knuck': ('knuckle luck_en', 'requiem_belt_knuck_knuck_en'),
    'bone guard belt': ('bone guard_en', 'requiem_belt_bone_guard_en'),
    "founder's belt": ("founder's belt_en", 'requiem_belt_founders_en'),
    'linus_iulus_stendarran_belt': ('stendarran blessing_en', 'requiem_belt_linus_en'),
    'scamp slinker belt': ('summon scamp_en', 'requiem_belt_scamp_slinker_en'),
    'seizing': ('seizing_en', 'requiem_belt_seizing_en'),
    'stendarran belt': ('stendarran blessing_en', 'requiem_belt_stendarran_en'),
}


def denied(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('invalid belt assignment/source accepted')


def main():
    profiles = read_apparel_config()
    assert len(profiles) == 283 and sum('replacement' in p for p in profiles.values()) == 272
    assert {rid for rid, p in profiles.items() if 'replacement' not in p} == set(APPAREL)
    assignments = {rid: target for rid, (_, target) in BELTS.items()}
    source = {rid: clothing(rid, 3, enchant, localized=True)
              for rid, (enchant, _) in BELTS.items()}
    for rid, (enchant, target) in BELTS.items():
        expected = {'type': 3, 'enchantment': enchant, 'replacement': target}
        if rid == 'belt_goval':
            expected['sourceFile'] = 'Tribunal.esm'
        assert profiles[rid] == expected
    # Current source ENCHs have unrelated users, including unreviewed belts,
    # restoration_shirt, jewelry and shields. Their payloads and links are not ours.
    foreign = []
    for index, enchant in enumerate(dict.fromkeys(enchant for enchant, _ in BELTS.values())):
        foreign.extend([
            Record(b'ENCH', sub('NAME', enchant.encode() + b'\0')
                   + sub('ENDT', struct.pack('<4i', 2, 13, 65, 0)), 37, 0x400),
            clothing('foreign-ring-' + str(index), 8, enchant, localized=True),
            clothing('foreign-belt-' + str(index), 3, enchant, localized=True),
            Record(b'ARMO', sub('NAME', f'foreign-shield-{index}\0'.encode())
                   + sub('ENAM', enchant.encode() + b'\0')),
        ])
    foreign.extend([clothing("unreviewed-first-barrier-belt", 3, 'first barrier_en', localized=True),
                    clothing('restoration_shirt', 2, 'vigor_en', localized=True),
                    Record(b'WEAP', sub('NAME', b'first barrier belt\0')
                           + sub('ENAM', b'first barrier_en\0'))])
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
            assert len(result) == len(original) + (len(BELTS) if mode == 'missing' else 0)
            assert [row.raw for row in result if not (row.kind == b'CLOT' and row.rid in BELTS)] == foreign_bytes
            for row in result:
                if row.kind == b'CLOT' and row.rid in BELTS:
                    before = source[row.rid] if mode == 'missing' else next(r for r in current if r.rid == row.rid)
                    assert_only_link(before, row, assignments[row.rid], english_copy=english and mode == 'missing')
            assert [row.raw for row in build_apparel_overrides(result, source, english, assignments)] == [r.raw for r in result]
    assert {rid: row.raw for rid, row in source.items()} == source_bytes
    rid = 'first barrier belt'
    one_source, one_assignment = {rid: source[rid]}, {rid: assignments[rid]}
    denied(lambda: build_apparel_overrides([], one_source))  # Belt magic is never cleared implicitly.
    denied(lambda: build_apparel_overrides([], {}, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], one_source, assignments={rid: ''}))
    denied(lambda: build_apparel_overrides([source[rid], source[rid]], one_source, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([clothing(rid, 1, 'first barrier_en')], one_source, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], {rid: clothing(rid, 2, 'first barrier_en')}, assignments=one_assignment))
    duplicate = with_fields(source[rid], source[rid].fields + [('ENAM', b'wrong\0')])
    denied(lambda: build_apparel_overrides([duplicate], one_source, assignments=one_assignment))
    denied(lambda: build_apparel_overrides([], {rid: with_fields(source[rid], source[rid].fields, flags=0x20)},
                                          assignments=one_assignment))
    header = Record(b'TES3', sub('HEDR', bytes(300)))
    with tempfile.TemporaryDirectory(prefix='requiem-belt-native-') as directory:
        path = Path(directory) / 'fixture.omwaddon'
        def write(rows, target=path):
            target.write_bytes(header_count(header, len(rows)).raw + b''.join(row.raw for row in rows))
        tribunal = path.with_name('Tribunal.esm')
        write([source['belt_goval']], tribunal)
        write([row for key, row in source.items() if key != 'belt_goval'])
        selected = {key: profiles[key] for key in BELTS}
        assert {key: row.raw for key, row in read_apparel_source(path, selected).items()} == source_bytes
        for rows in ([source[rid], source[rid]], [clothing(rid, 3, 'wrong_en')],
                     [clothing(rid, 1, 'first barrier_en')], [clothing(rid, 4, 'first barrier_en')]):
            write(rows)
            denied(lambda: read_apparel_source(path, {rid: profiles[rid]}))
        goval = 'belt_goval'
        goval_profile = {goval: profiles[goval]}
        # Exact master ownership: no fallback to a plausible same-ID record in
        # the provided base file when the explicitly named DLC source is absent.
        write([source[goval]])
        tribunal.unlink()
        try:
            read_apparel_source(path, goval_profile)
        except (ValueError, FileNotFoundError):
            pass
        else:
            raise AssertionError('missing Tribunal source silently fell back to base')
        write([], tribunal)
        denied(lambda: read_apparel_source(path, goval_profile))
        for bad in (clothing(goval, 3, 'wrong_en'), clothing(goval, 1, 'belt_goval_en'),
                    clothing(goval, 4, 'belt_goval_en')):
            write([bad], tribunal)
            denied(lambda: read_apparel_source(path, goval_profile))
        write([source[goval], source[goval]], tribunal)
        denied(lambda: read_apparel_source(path, goval_profile))
        write([source[goval]], tribunal)
        assert read_apparel_source(path, goval_profile)[goval].raw == source_bytes[goval]
        # A different base record must not shadow the reviewed DLC source.
        write([clothing(goval, 3, 'wrong_base_source_en')])
        assert read_apparel_source(path, goval_profile)[goval].raw == source_bytes[goval]
        for file in ('../Tribunal.esm', 'foreign.esm', 'nested/Tribunal.esm'):
            invalid = {goval: dict(profiles[goval], sourceFile=file)}
            denied(lambda: read_apparel_source(path, invalid))
        write(foreign)
        assert build(path, {}, {}) == path.read_bytes()
        data = build(path, {}, {}, apparel=source, apparel_assignments=assignments)
        path.write_bytes(data)
        parsed = list(records(path))
        assert len(parsed) == 1 + len(foreign) + len(BELTS)
        assert struct.unpack_from('<I', dict(parsed[0].fields)['HEDR'], 296)[0] == len(parsed) - 1
        assert [row.raw for row in parsed[1:1 + len(foreign)]] == foreign_bytes
        assert build(path, {}, {}, apparel=source, apparel_assignments=assignments) == data
    print('PASS: forty-one private belt links only; aliases/shared ENCH and foreign belt/ring/shield/shirt users preserved; '
          'native fields/quests/locales, exact Morrowind/Tribunal source authentication without fallback, '
          'class/deletion/duplicate guards, header/default builder and idempotence')


if __name__ == '__main__':
    main()
