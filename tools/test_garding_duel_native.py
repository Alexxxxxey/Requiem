"""Garding native handshake, actual masters, exact scope and reproducible addons.

The command model exercises authored MWScript decisions, not the native engine
compiler. RU/EN quest interaction in OpenMW remains an acceptance check.
"""
import hashlib
from pathlib import Path
import re
import struct
import tempfile

from build_garding_duel import (
    ADDONS, ARENA_BRANCH, DUEL_GREETING_RESULT, CLONE_ORIGINS, DEFAULT_SOURCE,
    DUEL_START_RESULT, DUEL_CELL, GLOBALS, REQUEST_GLOBAL, RESULT_GLOBAL, ROOT, SCRIPT_IDS,
    bridge_scripts, build, global_record, patch_records, rewrite_info,
    source_records, source_with_text, specs,
)
from build_ingredient_harvest_patch import Record, one, records, sub
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import OFFICIAL_MASTERS, script_id


def failure(function):
    try:
        function()
    except ValueError:
        return
    raise AssertionError('Unexpected native Garding source accepted')


def parse(data):
    with tempfile.TemporaryDirectory(prefix='requiem-garding-native-test-') as directory:
        path = Path(directory) / 'fixture.omwaddon'
        path.write_bytes(data)
        return list(records(path))


def run_bridge(source, *, quest=50, result=0, death=0, at_manor=True, changed=0):
    """Execute real authored source for the small native bridge instruction set."""
    variables = {'quest': quest, RESULT_GLOBAL: result, REQUEST_GLOBAL: 0,
                 'duelactive': 1, 'doonce': 0, 'fight': 100}
    actions, stack = [], []

    def condition(expression):
        expression = expression.strip().removeprefix('(').removesuffix(')').strip()
        substitutions = {
            'GetJournalIndex HH_BeroSupport': variables['quest'],
            f'GetPCCell "{DUEL_CELL}"': int(at_manor),
            'GetDeadCount "Garding"': int(bool(death)),
            'CellChanged': changed,
            'OnDeath': death,
            'doOnce': variables['doonce'],
            RESULT_GLOBAL: variables[RESULT_GLOBAL],
        }
        for old, new in substitutions.items():
            expression = expression.replace(old, str(new))
        assert re.fullmatch(r'[\d\s<>=!.-]+', expression), expression
        return bool(eval(expression, {'__builtins__': {}}, {}))

    for raw in source.splitlines():
        line = raw.split(';', 1)[0].strip()
        if not line or re.match(r'(?i)^(begin|end|short|long|float)\b', line):
            continue
        if line.lower().startswith('if '):
            parent = all(stack)
            stack.append(parent and condition(line[3:]))
            continue
        if line.lower() == 'endif':
            assert stack
            stack.pop()
            continue
        if not all(stack):
            continue
        if line.lower() == 'return':
            break
        if match := re.fullmatch(r'Set (\w+) to (\d+)', line, re.IGNORECASE):
            variables[match[1].lower()] = int(match[2])
        elif match := re.fullmatch(r'Journal HH_BeroSupport (\d+)', line, re.IGNORECASE):
            variables['quest'] = int(match[1])
            actions.append(('Journal', int(match[1])))
        elif match := re.fullmatch(r'SetFight (\d+)', line, re.IGNORECASE):
            variables['fight'] = int(match[1])
        elif line in ('StopCombat', 'ForceGreeting'):
            actions.append((line,))
        elif line.startswith('PositionCell '):
            actions.append((line,))
        else:
            raise AssertionError('Unmodeled native bridge command: ' + line)
    return variables, actions


masters = [DEFAULT_SOURCE.parent / name for name in OFFICIAL_MASTERS]
hashes = {path: hashlib.sha256(path.read_bytes()).digest() for path in masters}
targets = specs()
original_scripts, original_infos, dials = source_records(DEFAULT_SOURCE, targets)
scripts = bridge_scripts(original_scripts)
assert set(scripts) == SCRIPT_IDS and len(targets) == 13 and len(dials) == 4

# Keep the existing resident NPCs in their authored manor. No new CELL/NPC_
# placement override or copy is needed, so installed appearance/location data
# is not replaced by a scripted Arena teleport.
residents = {}
for row in records(DEFAULT_SOURCE):
    if row.kind != b'CELL':
        continue
    fields = row.fields
    name = next((value.rstrip(b'\0').decode('cp1251') for tag, value in fields if tag == 'NAME'), '')
    if name != DUEL_CELL:
        continue
    resident = None
    for tag, value in fields:
        if tag == 'FRMR':
            resident = None
        elif tag == 'NAME':
            resident = value.rstrip(b'\0').decode('cp1251').lower()
        elif tag == 'DATA' and len(value) == 24 and resident in ('garding', 'dram bero'):
            residents[resident] = struct.unpack('<6f', value)[:3]
assert set(residents) == {'garding', 'dram bero'}
assert sum((a-b)**2 for a, b in zip(residents['garding'], residents['dram bero'])) < 1024**2

for rid, changed in scripts.items():
    old = original_scripts[rid]
    assert (changed.kind, changed.unknown, changed.flags) == (old.kind, old.unknown, old.flags)
    assert [(tag, value) for tag, value in changed.fields if tag != 'SCTX'] == [
        (tag, value) for tag, value in old.fields if tag != 'SCTX']

old_arena = one(original_scripts['vivecarenascript'].fields, 'SCTX').decode('cp1251')
new_arena = one(scripts['vivecarenascript'].fields, 'SCTX').decode('cp1251')
old_match, new_match = list(ARENA_BRANCH.finditer(old_arena)), list(ARENA_BRANCH.finditer(new_arena))
assert len(old_match) == 1 and not new_match
replacement = (ROOT / 'tools/native_scripts/vivecArena_garding_branch.mwscript').read_text().rstrip('\n').replace('\n', '\r\n')
assert new_arena == old_arena[:old_match[0].start()] + replacement + old_arena[old_match[0].end():]
assert '"Garding"->' not in new_arena and 'HH_BeroSupport' not in new_arena
for other in ('B5_VenimHort', 'HR_Archmaster', 'MG_Guildmaster', 'IL_Grandmaster', 'HR_CowardDisgrace'):
    assert other in new_arena

native = one(scripts['gardingscript'].fields, 'SCTX').decode('cp1251')
assert 'OnKnockout' not in native and 'GetHealth' not in native
assert 'StartCombat' not in native and native.count('Journal HH_BeroSupport 70') == 1
assert DUEL_CELL in native and 'Vivec, Arena Pit' not in native
assert 'PositionCell' not in native and not re.search(r'(?im)^\s*Set\s+DuelActive\b', native)
state, actions = run_bridge(native, result=1)
assert state['quest'] == 70 and state['fight'] == 0 and state['duelactive'] == 1
assert state[RESULT_GLOBAL] == 0 and actions == [('StopCombat',), ('Journal', 70), ('ForceGreeting',)]
for terminal in (2, 3):
    for at_manor in (True, False):
        state, actions = run_bridge(native, result=terminal, at_manor=at_manor)
        assert state['quest'] == 50 and state['fight'] == 0 and state['duelactive'] == 1
        assert state[RESULT_GLOBAL] == 0 and actions == [('StopCombat',)]
state, actions = run_bridge(native, result=1, at_manor=False)
assert state['quest'] == 50 and state[RESULT_GLOBAL] == 1 and not actions
state, actions = run_bridge(native)
assert state['quest'] == 50 and not actions, 'No automatic low-Health/knockout reward'
for at_manor in (True, False):
    for quest in (0, 10, 50, 70):
        state, actions = run_bridge(native, quest=quest, death=1, at_manor=at_manor)
        assert state['quest'] == 200 and ('Journal', 200) in actions
for quest in (100, 200):
    state, actions = run_bridge(native, quest=quest, death=1)
    assert state['quest'] == quest and not any(action[0] == 'Journal' for action in actions)
state, actions = run_bridge(native, quest=10, result=1)
assert state['quest'] == 10 and not any(action[0] == 'Journal' for action in actions)
state, actions = run_bridge(native, quest=70, changed=1)
assert not actions, 'Garding already stays at home; completed quest must not teleport him'

for language in ('ru', 'en'):
    for rid, spec in targets.items():
        old = original_infos[rid]
        new = rewrite_info(old, spec, language)
        assert (new.kind, new.unknown, new.flags) == (old.kind, old.unknown, old.flags)
        edited = {'NAME', 'BNAM'}
        if spec['role'] == 'duelGreeting':
            edited.add('ANAM')
            assert one(old.fields, 'ANAM').rstrip(b'\0').decode('cp1251') == 'Vivec, Arena Pit'
            assert one(new.fields, 'ANAM').rstrip(b'\0').decode('cp1251') == DUEL_CELL
        assert [(tag, value) for tag, value in new.fields if tag not in edited] == [
            (tag, value) for tag, value in old.fields if tag not in edited]
        assert one(new.fields, 'NAME').rstrip(b'\0').decode('cp1251') == spec[language]
        assert rewrite_info(new, spec, language).raw == new.raw
        role = spec['role']
        result = dict(new.fields).get('BNAM', b'').rstrip(b'\0').decode('cp1251')
        if role == 'dead':
            assert result == 'Journal HH_BeroSupport 200\r\nGoodbye'
            assert 'ModPCFacRep' not in result and ' 100' not in result
        elif role == 'duelGreeting':
            assert result == DUEL_GREETING_RESULT and 'StartCombat' not in result
        elif role == 'duelStart':
            assert result == DUEL_START_RESULT
        elif role == 'rules':
            assert result == 'Journal HH_BeroSupport 50'
        elif role == 'reminder':
            assert not result
        elif language == 'ru':
            assert dict(new.fields).get('BNAM') == dict(old.fields).get('BNAM')
        elif role in ('challenge', 'challengeHortator'):
            assert result == 'Choice "Yes." 1 "No, not yet." 2'
        assert '@Арене#' not in spec[language] and 'Arena' not in spec[language]
        assert '%PCName' not in spec[language], 'test player name must not leak into this dialogue'
        assert not re.search(r'(?i)\b(?:игрок\w*|player)\b',spec[language])

for path, (before, after) in build().items():
    original, changed = parse(before), parse(after)
    assert patch_records(changed, scripts, original_infos, dials, targets,
                         'en' if path.name == 'Requiem_EN.omwaddon' else 'ru') == after
    assert struct.unpack_from('<I', one(changed[0].fields, 'HEDR', 300), 296)[0] == len(changed) - 1
    assert [(tag, value) for tag, value in changed[0].fields if tag != 'HEDR'] == [
        (tag, value) for tag, value in original[0].fields if tag != 'HEDR']
    assert one(changed[0].fields, 'HEDR')[:296] == one(original[0].fields, 'HEDR')[:296]
    seen_scripts, seen_globals, seen_infos, seen_clones = set(), set(), set(), set()
    for old, new in zip(original[1:], changed[1:len(original)]):
        rid = info_id(old) if old.kind == b'INFO' else None
        if rid in targets or rid in CLONE_ORIGINS:
            edited = {'NAME', 'BNAM'}
            if targets[CLONE_ORIGINS.get(rid, rid)]['role'] == 'duelGreeting':
                edited.add('ANAM')
                assert one(new.fields, 'ANAM').rstrip(b'\0').decode('cp1251') == DUEL_CELL
            assert [(tag, value) for tag, value in new.fields if tag not in edited] == [
                (tag, value) for tag, value in old.fields if tag not in edited]
        elif old.kind == b'SCPT' and script_id(old) in SCRIPT_IDS:
            assert [(tag, value) for tag, value in new.fields if tag != 'SCTX'] == [
                (tag, value) for tag, value in old.fields if tag != 'SCTX']
        else:
            assert old.raw == new.raw, 'Unrelated addon record changed'
    topic = None
    for row in changed[1:]:
        if row.kind == b'DIAL':
            topic = topic_id(row)
        elif row.kind == b'SCPT' and script_id(row) in SCRIPT_IDS:
            rid = script_id(row)
            assert rid not in seen_scripts and row.raw == scripts[rid].raw
            seen_scripts.add(rid)
        elif row.kind == b'GLOB' and row.rid in GLOBALS:
            assert row.rid not in seen_globals and row.raw == global_record(row.rid).raw
            seen_globals.add(row.rid)
        elif row.kind == b'INFO' and info_id(row) in targets | CLONE_ORIGINS:
            rid = info_id(row)
            origin = CLONE_ORIGINS.get(rid, rid)
            assert topic == targets[origin]['topic']
            collection = seen_clones if rid in CLONE_ORIGINS else seen_infos
            assert rid not in collection
            collection.add(rid)
            assert one(row.fields, 'NAME').rstrip(b'\0').decode('cp1251') == targets[origin][
                'en' if path.name == 'Requiem_EN.omwaddon' else 'ru']
            if targets[origin]['role'] == 'dead':
                result = one(row.fields, 'BNAM').decode('cp1251')
                assert 'Journal HH_BeroSupport 200' in result and 'ModPCFacRep' not in result
                if rid in CLONE_ORIGINS:
                    for reset in ('req_soc_persuade', 'req_soc_bribe', 'req_soc_intimidate', 'req_soc_context'):
                        assert reset in result
    assert seen_scripts == SCRIPT_IDS and seen_globals == GLOBALS and seen_infos == set(targets)
    if path.name == 'Requiem_RU.omwaddon':
        assert seen_clones == set(CLONE_ORIGINS)

# Refuse changed arena starts/local layouts rather than overwrite a competing
# source silently. The source masters and existing addon files remain untouched.
bad = dict(original_scripts)
bad['vivecarenascript'] = source_with_text(bad['vivecarenascript'],
    one(bad['vivecarenascript'].fields, 'SCTX').replace(b'"Garding"->SetFight 100', b'"Garding"->SetFight 90'))
failure(lambda: bridge_scripts(bad))
bad = dict(original_scripts)
bad['gardingscript'] = source_with_text(bad['gardingscript'],
    one(bad['gardingscript'].fields, 'SCTX').replace(b'short doOnce', b'long doOnce'))
failure(lambda: bridge_scripts(bad))
dead = original_infos['60374343133924659']
bad = Record(dead.kind, b''.join(sub(tag, b'UnexpectedReward' if tag == 'BNAM' else value)
                               for tag, value in dead.fields))
failure(lambda: rewrite_info(bad, targets['60374343133924659'], 'ru'))
greeting = original_infos['10379288102025131413']
bad = Record(greeting.kind, b''.join(sub(tag, b'Unexpected Cell\0' if tag == 'ANAM' else value)
                                   for tag, value in greeting.fields))
failure(lambda: rewrite_info(bad, targets['10379288102025131413'], 'ru'))
assert {path: hashlib.sha256(path.read_bytes()).digest() for path in masters} == hashes
print('PASS: manor-only request/result/greeting cell, no Garding arena branch/teleport/DuelActive writes,13 RU/EN responses without meta address/test-name substitution,12 speech clones, other arena/SCPT/filter/reward preservation, all3 addon bytes/idempotence and read-only masters')
