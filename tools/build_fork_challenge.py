#!/usr/bin/env python3
"""Retire native equip-at-death checks; keep the original shrine reward owner."""
import argparse
import json
from pathlib import Path
import re
import struct

from build_ingredient_harvest_patch import ADDONS, Record, header_count, one, records, sub
from build_garding_duel import DEFAULT_SOURCE, source_with_text
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import OFFICIAL_MASTERS, script_id

ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = {'da_forkscript', 'da_bullnetchscript', 'daedrasheogorath'}
TOPIC = 'da_sheogorath'


def content(root=ROOT):
    data = json.loads((Path(root) / 'tools/native_fork_challenge.json').read_text())
    assert len(data['journal']) == 3
    for row in data['journal'] + [data['goal']]:
        for language in ('ru', 'en'):
            row[language].encode('cp1251')
            assert '"' not in row[language] and '\0' not in row[language]
    return data


def sources(source=DEFAULT_SOURCE):
    directory = Path(source).parent
    scripts, infos, dial = {}, {}, None
    for master in OFFICIAL_MASTERS:
        path = directory / master
        if not path.exists():
            if master == OFFICIAL_MASTERS[0]:
                raise ValueError('Missing Morrowind source master')
            continue
        topic = ''
        for row in records(path):
            if row.kind == b'SCPT' and script_id(row) in SCRIPTS:
                scripts[script_id(row)] = row
            elif row.kind == b'DIAL':
                topic = topic_id(row).lower()
                if topic == TOPIC:
                    dial = row
            elif row.kind == b'INFO' and topic == TOPIC:
                infos[info_id(row)] = row
    if set(scripts) != SCRIPTS or dial is None:
        raise ValueError('Missing Fork quest source scripts/journal')
    return scripts, infos, dial


def scripts_for(originals, data, language):
    result = {}
    for rid in ('da_forkscript', 'da_bullnetchscript'):
        source = one(originals[rid].fields, 'SCTX').decode('cp1251')
        if '"netch_giant_unique"->OnDeath' not in source or 'Journal "DA_Sheogorath" 55' not in source:
            raise ValueError('Unexpected original Fork death check: ' + rid)
        if rid == 'da_forkscript' and 'OnPCEquip' not in source:
            raise ValueError('Missing original equip check')
        declaration = 'Short OnPCEquip\r\n' if rid == 'da_forkscript' else ''
        text = ('Begin ' + rid + '\r\n' + declaration +
                '; Requiem audits every damaging contact and owns stages55/60 in Lua.\r\n'
                '; Keep the original script identity and local-variable layout only.\r\nEnd\r\n')
        result[rid] = source_with_text(originals[rid], text.encode('cp1251'))
    original = originals['daedrasheogorath']
    source = one(original.fields, 'SCTX').decode('cp1251')
    anchor = '\t\t\t\tJournal "DA_Sheogorath", 10\t\t;give journal entry'
    if source.count(anchor) != 1:
        raise ValueError('Unexpected shrine quest start')
    source = source.replace(anchor, anchor + '\r\n\t\t\t\tMessageBox "' + data['goal'][language] + '"')
    if language == 'en':
        def translate(match):
            filename = match[2].split('\\')[-1]
            return match[1] + data['say_en'][filename] + '"'
        source, count = re.subn(r'(Player->Say "([^"\r\n]+)", ")[^"\r\n]*"', translate, source)
        if count != 3:
            raise ValueError('Unexpected shrine speech count')
        source = source.replace('Копье Горькой Милости было добавлено к вашему снаряжению.', data['reward_en'])
    result['daedrasheogorath'] = source_with_text(original, source.encode('cp1251'))
    return result


def journal(row, spec, language):
    text = spec[language].encode('cp1251')
    original = one(row.fields, 'NAME')
    if original.endswith(b'\0'):
        text += b'\0'
    return Record(row.kind, b''.join(sub(tag, text if tag == 'NAME' else value)
                                   for tag, value in row.fields), row.unknown, row.flags)


def patch(original, scripted, infos, dial, data, language):
    if original[0].kind != b'TES3' or struct.unpack_from('<I', one(original[0].fields, 'HEDR'), 296)[0] != len(original)-1:
        raise ValueError('Invalid owned addon header')
    specs = {row['id']: row for row in data['journal']}
    output, seen_scripts, seen_infos = [], set(), set()
    for row in original[1:]:
        if row.kind == b'SCPT' and script_id(row) in scripted:
            rid = script_id(row)
            if rid in seen_scripts:
                raise ValueError('Duplicate owned script: ' + rid)
            seen_scripts.add(rid)
            row = source_with_text(row, one(scripted[rid].fields, 'SCTX'))
        elif row.kind == b'INFO' and info_id(row) in specs:
            rid = info_id(row)
            if rid in seen_infos:
                raise ValueError('Duplicate owned journal entry: ' + rid)
            seen_infos.add(rid)
            row = journal(row, specs[rid], language)
        output.append(row)
    output.extend(scripted[rid] for rid in sorted(SCRIPTS-seen_scripts))
    missing = [rid for rid in specs if rid not in seen_infos]
    if missing:
        output.append(dial)
        output.extend(journal(infos[rid], specs[rid], language) for rid in missing)
    return header_count(original[0], len(output)).raw + b''.join(row.raw for row in output)


def build(root=ROOT, source=DEFAULT_SOURCE):
    root = Path(root)
    data = content(root)
    originals, infos, dial = sources(source)
    result = {}
    for name in ADDONS:
        path = root/name
        before = path.read_bytes()
        rows = list(records(path))
        if b''.join(row.raw for row in rows) != before:
            raise ValueError('Concurrent addon edit')
        language = 'en' if name == 'Requiem_EN.omwaddon' else 'ru'
        after = patch(rows, scripts_for(originals, data, language), infos, dial, data, language)
        result[path] = before, after
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    output = build(args.root, args.source)
    changed = [path for path,(before,after) in output.items() if before != after]
    for path,(before,_) in output.items():
        if path.read_bytes() != before:
            parser.error('Concurrent addon edit: ' + str(path))
    if args.check and changed:
        parser.error('Stale Fork quest: ' + ', '.join(path.name for path in changed))
    if not args.check:
        for path in changed:
            before,after = output[path]
            if path.read_bytes() != before:
                parser.error('Concurrent addon edit: ' + str(path))
            path.write_bytes(after)
    print('PASS: Fork-only quest, inert original death/equip checks, RU/EN shrine/journal; ' +
          str(len(changed)) + ' addon(s) ' + ('stale' if args.check else 'updated'))


if __name__ == '__main__':
    main()
