#!/usr/bin/env python3
"""Narrow Garding fistfight bridge and RU/EN dialogue in owned OpenMW addons.

Source masters are read-only. OpenMW compiles SCPT.SCTX; preserve legacy
SCHD/SCVR/SCDT and all unrelated records. Lua owns rules, damage and outcomes;
the native bridge receives requests and performs the
existing journal/greeting actions. No quest reward is granted by this tool.
"""
import argparse
import json
from pathlib import Path
import re
import struct

from build_ingredient_harvest_patch import ADDONS, Record, header_count, one, records, sub
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import OFFICIAL_MASTERS, script_id

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = Path.home() / 'Games/The Elder Scrolls III Morrowind GOTY/Data Files/Morrowind.esm'
SCRIPT_IDS = {'gardingscript', 'vivecarenascript'}
REQUEST_GLOBAL = 'req_garding_duel_request'
RESULT_GLOBAL = 'req_garding_duel_result'
GLOBALS = {REQUEST_GLOBAL, RESULT_GLOBAL}
ARENA_BRANCH = re.compile(
    r'(?m)^if \( GetJournalIndex HH_BeroSupport == 50 \)\r?\n'
    r'\tif \( GetDeadCount "Garding" == 0 \)\r?\n'
    r'(?:\t\t[^\r\n]*\r?\n)+'
    r'\tendif\r?\nendif')
DEAD_REWARD = re.compile(
    r'Journal HH_BeroSupport 100\r?\n'
    r'ModPCFacRep 5 "Hlaalu"\r?\nModDisposition -10', re.IGNORECASE)
DEAD_RESULT = 'Journal HH_BeroSupport 200\r\nGoodbye'
DUEL_CELL = 'Vivec, St. Olms Haunted Manor'
PREVIOUS_GREETING_RESULT = f'Set {REQUEST_GLOBAL} to 1\r\nGoodbye'
DUEL_START_RESULT = (f'if ( GetPCCell "{DUEL_CELL}" == 1 )\r\n'
                     f'\tSet {REQUEST_GLOBAL} to 1\r\n\tGoodbye\r\nendif')
DUEL_GREETING_RESULT = DUEL_START_RESULT
# Existing successful speech-check clones must not repeat obsolete promises or
# the dead-champion reward. Failure rows, gate rows and their conditions stay.
CLONE_ORIGINS = {
    f'rq910{number}{suffix}': rid
    for number, rid in (
        ('3896', '60374343133924659'),
        ('3898', '2997320526937610949'),
        ('3899', '124521385026209050'),
        ('3900', '5625214941255225342'),
    )
    for suffix in ('po', 'bo', 'io')
}


def specs(root=ROOT):
    data = json.loads((Path(root) / 'tools/native_garding_duel.json').read_text())
    rows = {}
    for spec in data['rows']:
        rid = spec['id']
        if not rid.isascii() or not rid.isdecimal() or rid in rows:
            raise ValueError('Invalid/duplicate Garding INFO identity')
        if spec['speaker'] not in ('garding', 'dram bero'):
            raise ValueError('Unexpected Garding duel speaker')
        for key in ('topic', 'ru', 'en', 'role'):
            value = spec[key]
            if not isinstance(value, str) or not value or '\0' in value:
                raise ValueError('Invalid Garding dialogue ' + key)
            value.encode('cp1251')
        rows[rid] = spec
    if len(rows) != 13 or len({s['role'] for s in rows.values()}) != 13:
        raise ValueError('Expected thirteen exact Garding/Bero duel responses')
    return rows


def source_records(source, targets):
    source = Path(source)
    directory = source if source.is_dir() else source.parent
    scripts, infos, dials = {}, {}, {}
    for name in OFFICIAL_MASTERS:
        path = directory / name
        if not path.is_file():
            if name == OFFICIAL_MASTERS[0]:
                raise ValueError('Missing original Morrowind.esm')
            continue
        current = None
        seen_scripts, seen_infos = set(), set()
        for row in records(path):
            if row.kind == b'SCPT':
                rid = script_id(row)
                if rid in SCRIPT_IDS:
                    if rid in seen_scripts:
                        raise ValueError('Duplicate Garding bridge source: ' + rid)
                    seen_scripts.add(rid)
                    reject_deleted(row)
                    one(row.fields, 'SCTX')
                    scripts[rid] = row
            elif row.kind == b'DIAL':
                current = row
            elif row.kind == b'INFO':
                rid = info_id(row)
                if rid not in targets:
                    continue
                if rid in seen_infos:
                    raise ValueError('Duplicate Garding dialogue source: ' + rid)
                seen_infos.add(rid)
                reject_deleted(row)
                spec = targets[rid]
                if current is None or topic_id(current).lower() != spec['topic'].lower():
                    raise ValueError('Unexpected Garding dialogue topic: ' + rid)
                if one(row.fields, 'ONAM').rstrip(b'\0').decode('ascii').lower() != spec['speaker']:
                    raise ValueError('Unexpected Garding dialogue speaker: ' + rid)
                one(row.fields, 'NAME')
                infos[rid] = row
                dials[spec['topic']] = current
    if set(scripts) != SCRIPT_IDS or set(infos) != set(targets):
        raise ValueError('Missing reviewed Garding script/dialogue source')
    return scripts, infos, dials


def reject_deleted(row):
    if row.flags & 0x20 or any(tag == 'DELE' for tag, _ in row.fields):
        raise ValueError('Deleted Garding bridge record')


def source_with_text(row, text):
    reject_deleted(row)
    one(row.fields, 'SCTX')
    return Record(row.kind, b''.join(sub(tag, text if tag == 'SCTX' else value)
                                       for tag, value in row.fields), row.unknown, row.flags)


def bridge_scripts(originals, root=ROOT):
    root = Path(root)
    garding = originals['gardingscript']
    source = one(garding.fields, 'SCTX').decode('cp1251')
    compact = re.sub(r'\s+', ' ', source.lower())
    for anchor in ('begin gardingscript', 'short nolore', 'short doonce',
                   'journal hh_berosupport 200', 'if ( getjournalindex hh_berosupport >= 70 )',
                   'if ( onknockout == 1 )', 'if ( gethealth < 70 )'):
        if anchor not in compact:
            raise ValueError('Unexpected original Garding script: ' + anchor)
    # Keep the native local-variable declaration count/order compatible with
    # the preserved SCHD/SCVR; the two new values are global records instead.
    authored = (root / 'tools/native_scripts/gardingScript.mwscript').read_text()
    declarations = lambda text: re.findall(r'(?im)^\s*(short|long|float)\s+(\w+)\s*$', text)
    if declarations(source) != declarations(authored):
        raise ValueError('Garding native local variable layout changed')
    authored = authored.replace('\n', '\r\n').encode('cp1251')
    arena = originals['vivecarenascript']
    source = one(arena.fields, 'SCTX').decode('cp1251')
    matches = list(ARENA_BRANCH.finditer(source))
    if len(matches) != 1:
        raise ValueError('Expected one original Garding arena branch')
    old = matches[0].group()
    for anchor in ('"Garding"->StartCombat Player', '"Garding"->SetFight 100',
                   '"Garding"->PositionCell 1 1 -325 270 "Vivec, Arena Pit"',
                   'Set DuelActive to 1'):
        if anchor not in old:
            raise ValueError('Unexpected original Garding arena start')
    replacement = (root / 'tools/native_scripts/vivecArena_garding_branch.mwscript').read_text().rstrip('\n')
    rewritten = source[:matches[0].start()] + replacement.replace('\n', '\r\n') + source[matches[0].end():]
    return {
        'gardingscript': source_with_text(garding, authored),
        'vivecarenascript': source_with_text(arena, rewritten.encode('cp1251')),
    }


def global_record(rid):
    return Record(b'GLOB', sub('NAME', rid.encode('ascii') + b'\0') +
                  sub('FNAM', b's') + sub('FLTV', struct.pack('<f', 0)))


def rewrite_info(row, spec, language):
    reject_deleted(row)
    fields = row.fields
    original_text = one(fields, 'NAME')
    text = spec[language].encode('cp1251') + (b'\0' if original_text.endswith(b'\0') else b'')
    role = spec['role']
    changed_result = None
    results = [value for tag, value in fields if tag == 'BNAM']
    if len(results) > 1:
        raise ValueError('Duplicate Garding dialogue result')
    if role == 'dead':
        if len(results) != 1:
            raise ValueError('Missing old Garding death reward')
        old = results[0].decode('cp1251')
        if DEAD_REWARD.search(old):
            changed_result = DEAD_REWARD.sub(DEAD_RESULT, old)
        elif DEAD_RESULT not in old:
            raise ValueError('Unexpected Garding death reward script')
    elif role == 'duelGreeting':
        location = one(fields, 'ANAM').rstrip(b'\0').decode('cp1251')
        if location not in ('Vivec, Arena Pit', DUEL_CELL):
            raise ValueError('Unexpected Garding greeting location')
        if len(results) != 1 or results[0].rstrip(b'\0').decode('cp1251') not in (
                'StartCombat Player\r\nGoodbye', PREVIOUS_GREETING_RESULT, DUEL_GREETING_RESULT):
            raise ValueError('Unexpected Garding duel greeting result')
        changed_result = DUEL_GREETING_RESULT
    elif role == 'duelStart':
        previous = ('if ( GetPCCell "Vivec, Arena Pit" == 1 )\r\n'
                    f'\tSet {REQUEST_GLOBAL} to 1\r\n\tGoodbye\r\nendif')
        if results and results[0].rstrip(b'\0').decode('cp1251') not in (DUEL_START_RESULT, previous):
            raise ValueError('Unexpected Garding duel topic result')
        changed_result = DUEL_START_RESULT
    # The English variant also needs readable yes/no choices in these original
    # responses. IDs and Choice control flow are preserved exactly.
    elif language == 'en' and role in ('challenge', 'challengeHortator'):
        if len(results) != 1:
            raise ValueError('Missing Garding challenge choices')
        old = results[0].decode('cp1251')
        def choice(match):
            return 'Choice "Yes." 1 "No, not yet." 2'
        changed_result = re.sub(r'Choice "[^"\r\n]*" 1 "[^"\r\n]*" 2', choice, old)
        if re.sub(r'"[^"\r\n]*"', '"CAPTION"', changed_result) != re.sub(r'"[^"\r\n]*"', '"CAPTION"', old):
            raise ValueError('Garding challenge Choice logic changed')
    output = []
    for tag, value in fields:
        if tag == 'NAME':
            value = text
        elif tag == 'ANAM' and role == 'duelGreeting':
            value = DUEL_CELL.encode('cp1251') + (b'\0' if value.endswith(b'\0') else b'')
        elif tag == 'BNAM' and changed_result is not None:
            value = changed_result.encode('cp1251')
            if results[0].endswith(b'\0') and not value.endswith(b'\0'):
                value += b'\0'
        output.append((tag, value))
    if changed_result is not None and not results:
        output.append(('BNAM', changed_result.encode('cp1251')))
    return Record(row.kind, b''.join(sub(tag, value) for tag, value in output), row.unknown, row.flags)


def patch_records(original, scripts, sources, dials, targets, language):
    if not original or original[0].kind != b'TES3':
        raise ValueError('Owned addon must start with TES3')
    declared = struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0]
    if declared != len(original) - 1:
        raise ValueError('Owned addon record count differs from TES3 header')
    output, found_scripts, found_infos, found_globals = [], set(), set(), set()
    topic = None
    for row in original[1:]:
        if row.kind == b'DIAL':
            topic = topic_id(row)
        if row.kind == b'SCPT' and script_id(row) in SCRIPT_IDS:
            rid = script_id(row)
            if rid in found_scripts:
                raise ValueError('Duplicate owned Garding script')
            found_scripts.add(rid)
            # Preserve an existing owned script's non-source fields as well.
            row = source_with_text(row, one(scripts[rid].fields, 'SCTX'))
        elif row.kind == b'GLOB' and row.rid in GLOBALS:
            rid = row.rid
            if rid in found_globals or row.raw != global_record(rid).raw:
                raise ValueError('Unexpected/duplicate Garding request global')
            found_globals.add(rid)
        elif row.kind == b'INFO':
            rid = info_id(row)
            origin = CLONE_ORIGINS.get(rid, rid)
            if origin in targets:
                if rid in found_infos or topic is None or topic.lower() != targets[origin]['topic'].lower():
                    raise ValueError('Duplicate/misgrouped owned Garding INFO')
                found_infos.add(rid)
                row = rewrite_info(row, targets[origin], language)
        output.append(row)
    for rid in sorted(SCRIPT_IDS - found_scripts):
        output.append(scripts[rid])
    output.extend(global_record(rid) for rid in sorted(GLOBALS - found_globals))
    for topic_name, dial in dials.items():
        missing = [rid for rid, spec in targets.items() if spec['topic'] == topic_name and rid not in found_infos]
        if missing:
            output.append(dial)
            output.extend(rewrite_info(sources[rid], targets[rid], language) for rid in missing)
    header = header_count(original[0], len(output))
    return header.raw + b''.join(row.raw for row in output)


def build(root=ROOT, source=DEFAULT_SOURCE):
    root = Path(root)
    targets = specs(root)
    originals, infos, dials = source_records(source, targets)
    scripts = bridge_scripts(originals, root)
    result = {}
    for name in ADDONS:
        path = root / name
        before = path.read_bytes()
        original = list(records(path))
        if b''.join(row.raw for row in original) != before:
            raise ValueError('Concurrent addon edit while reading: ' + name)
        language = 'en' if name == 'Requiem_EN.omwaddon' else 'ru'
        after = patch_records(original, scripts, infos, dials, targets, language)
        result[path] = before, after
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    outputs = build(args.root, args.source)
    changed = [path for path, (before, after) in outputs.items() if before != after]
    for path, (before, _) in outputs.items():
        if path.read_bytes() != before:
            parser.error('Concurrent addon edit: ' + str(path))
    if args.check and changed:
        parser.error('Stale Garding duel content: ' + ', '.join(path.name for path in changed))
    if not args.check:
        for path in changed:
            before, after = outputs[path]
            if path.read_bytes() != before:
                parser.error('Concurrent addon edit: ' + str(path))
            path.write_bytes(after)
    print('PASS: Garding request/result bridges,13 RU/EN responses and existing speech clones; ' +
          str(len(changed)) + ' addon(s) ' + ('stale' if args.check else 'updated'))


if __name__ == '__main__':
    main()
