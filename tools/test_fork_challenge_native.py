"""Own-addon preservation and real native Fork quest sources, not an engine run."""
import hashlib
from pathlib import Path
import re
import struct
import tempfile

from build_fork_challenge import (
    ROOT, ADDONS, DEFAULT_SOURCE, SCRIPTS, build, content, patch, scripts_for, sources,
)
from build_ingredient_harvest_patch import one, records
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import OFFICIAL_MASTERS, script_id


def parse(data):
    with tempfile.TemporaryDirectory(prefix='requiem-fork-test-') as directory:
        path = Path(directory)/'test.omwaddon'
        path.write_bytes(data)
        return list(records(path))


masters = [DEFAULT_SOURCE.parent/name for name in OFFICIAL_MASTERS
           if (DEFAULT_SOURCE.parent/name).is_file()]
hashes = {p: hashlib.sha256(p.read_bytes()).digest() for p in masters}
data = content()
originals, infos, dial = sources()
specs = {row['id']: row for row in data['journal']}
stages = {'21163218724510171': 10, '32230109952487810069': 55, '3241313976635626984': 60}
for name, spec in specs.items():
    assert struct.unpack_from('<i', one(infos[name].fields, 'DATA'), 4)[0] == stages[name]
    for language in ('ru', 'en'):
        assert not re.search(r'(?i)\b(?:игрок\w*|player)\b|%PCName', spec[language])

for language in ('ru', 'en'):
    scripted = scripts_for(originals, data, language)
    for rid, row in scripted.items():
        old = originals[rid]
        assert row.kind == old.kind and row.unknown == old.unknown and row.flags == old.flags
        assert [(k,v) for k,v in row.fields if k != 'SCTX'] == [(k,v) for k,v in old.fields if k != 'SCTX']
        text = one(row.fields, 'SCTX').decode('cp1251')
        oldtext = one(old.fields, 'SCTX').decode('cp1251')
        declarations = lambda s: [(k.lower(),v.lower()) for k,v in
            re.findall(r'(?im)^\s*(short|long|float)\s+(\w+)\s*$', s)]
        assert declarations(text) == declarations(oldtext)
        if rid != 'daedrasheogorath':
            assert 'Journal' not in text and 'OnDeath' not in text
            assert 'GetJournalIndex' not in text and 'if (' not in text
        else:
            goal_line = '\r\n\t\t\t\tMessageBox "' + data['goal'][language] + '"'
            assert text.count(goal_line) == 1
            assert text.lower().count('netch_giant_unique') == 1, 'only the original named enable belongs in the shrine'
            # Verify all original gameplay statements, topic IDs and audio paths.
            if language == 'ru':
                assert text.replace(goal_line, '') == oldtext
            else:
                def mask(s):
                    s = re.sub(r'(Player->Say "[^"\r\n]+", ")[^"\r\n]*"', r'\1SPEECH"', s)
                    return re.sub(r'MessageBox "[^"\r\n]*"', 'MessageBox "CAPTION"', s)
                assert mask(text.replace(goal_line, '')) == mask(oldtext)
            for line in ('"Netch_Giant_UNIQUE"->enable', 'player->RemoveItem "fork_horripilation_unique" 1',
                         'player->AddItem "spear_mercy_unique" 1', 'Journal "DA_Sheogorath" 70'):
                assert line in text
            assert len(re.findall('Player->Say "Vo', text)) == 3
            if language == 'en':
                assert 'мортал' not in text and not re.search(r'[А-Яа-яЁё]', re.sub(r'AddTopic "[^"]+"', '', text))

for path, (before, after) in build().items():
    old, new = parse(before), parse(after)
    language = 'en' if path.name == 'Requiem_EN.omwaddon' else 'ru'
    scripted = scripts_for(originals, data, language)
    assert patch(new, scripted, infos, dial, data, language) == after
    assert len(new) >= len(old)
    assert one(old[0].fields, 'HEDR')[:296] == one(new[0].fields, 'HEDR')[:296]
    assert [(k,v) for k,v in old[0].fields if k != 'HEDR'] == [(k,v) for k,v in new[0].fields if k != 'HEDR']
    assert struct.unpack_from('<I', one(new[0].fields, 'HEDR'), 296)[0] == len(new)-1
    for a,b in zip(old[1:],new[1:len(old)]):
        if a.kind == b'SCPT' and script_id(a) in SCRIPTS:
            assert [(k,v) for k,v in a.fields if k != 'SCTX'] == [(k,v) for k,v in b.fields if k != 'SCTX']
        elif a.kind == b'INFO' and info_id(a) in specs:
            assert [(k,v) for k,v in a.fields if k != 'NAME'] == [(k,v) for k,v in b.fields if k != 'NAME']
        else:
            assert a.raw == b.raw, 'Unrelated addon record changed'
    seen_scripts, seen_infos = set(), set()
    topic = ''
    for row in new[1:]:
        if row.kind == b'DIAL':
            topic = topic_id(row).lower()
        elif row.kind == b'SCPT' and script_id(row) in SCRIPTS:
            rid = script_id(row)
            assert rid not in seen_scripts
            seen_scripts.add(rid)
            assert one(row.fields,'SCTX') == one(scripted[rid].fields,'SCTX')
        elif row.kind == b'INFO' and info_id(row) in specs:
            rid = info_id(row)
            assert rid not in seen_infos and topic == 'da_sheogorath'
            seen_infos.add(rid)
            assert one(row.fields, 'NAME').rstrip(b'\0').decode('cp1251') == specs[rid][language]
    assert seen_scripts == SCRIPTS and seen_infos == set(specs)

assert {p: hashlib.sha256(p.read_bytes()).digest() for p in masters} == hashes
print('PASS Fork native: retired both equip/death writers, exact native shrine/reward/audio/topic/locals preservation, RU/EN objective/journal10/55/60, all3 addon scope/idempotence and read-only masters; native compiler/gameplay UNTESTED')
