"""Native startup tutorial text, exact control flow/legacy bytes and own writer."""
import hashlib
from pathlib import Path
import re
import tempfile

from build_ingredient_harvest_patch import Record, records, sub
from build_staff_records import SOURCE, ROOT, build_script_overrides, build_tutorials
from native_ring_scripts import (MESSAGE, MESSAGES, SCRIPT_ID, STUFF_SCRIPT_ID, STUFF_MESSAGE,
                                 DAGGER_SCRIPT_ID, DAGGER_MESSAGES, STATS_SCRIPT_ID, STATS_MESSAGES,
                                 LOCKPICK_MESSAGES, STUFF_RU_MESSAGES, STUFF_EN_MESSAGES,
                                 localized_tutorial, localized_stuff_tutorial,
                                 localized_dagger_tutorial, localized_stats_tutorial,
                                 read_ring_script_overrides, read_startup_script_overrides, script_id)


def failure(function):
    try:
        function()
    except ValueError:
        return
    raise AssertionError('Malformed or unrelated native source was accepted')


def script_shape(source):
    # Ignore only the message/button literals. Every command, variable, branch,
    # indent, spacing, CRLF and trailing byte remains part of the comparison.
    return MESSAGE.sub(lambda match: match[1] + '"MESSAGE"' + match[3] + '"BUTTON"', source)


master_paths = [SOURCE.parent / name for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm')]
before = {path: hashlib.sha256(path.read_bytes()).hexdigest() for path in master_paths}
by_master = {path.name: {script_id(record): record for record in records(path) if record.kind == b'SCPT'}
             for path in master_paths}
originals = {}
for path in master_paths:
    originals.update(by_master[path.name])
original = originals[SCRIPT_ID]
# The installed official stack resolves this script from Tribunal, not the base
# game's earlier version. Authenticate that exact baseline and its added gate.
base = by_master['Morrowind.esm'][SCRIPT_ID]
tribunal = by_master['Tribunal.esm'][SCRIPT_ID]
assert original.raw == tribunal.raw and original.raw != base.raw
assert SCRIPT_ID not in by_master['Bloodmoon.esm']
assert 'GetButtonPressed' not in dict(base.fields)['SCTX'].decode('cp1251')
original_source = dict(original.fields)['SCTX'].decode('cp1251')
assert 'set state to 5' in original_source and 'if ( state == 5 )' in original_source
assert 'if ( GetButtonPressed != -1 )' in original_source
assert len(dict(original.fields)['SCDT']) == 855 and len(dict(base.fields)['SCDT']) == 856
assert not re.search(r'(?im)^\s*(?:cast|modcurrenthealth|modhealth)\b', original_source)
assert 'OnPCEquip' not in original_source
azura = originals['ringazurascript']
assert 'Cast "hand of azura" Player' in dict(azura.fields)['SCTX'].decode('cp1251')

for english in (False, True):
    language = 'en' if english else 'ru'
    overrides = read_ring_script_overrides(SOURCE, english)
    assert set(overrides) == {SCRIPT_ID} and 'ringazurascript' not in overrides
    changed = overrides[SCRIPT_ID]
    assert changed.kind == original.kind and changed.flags == original.flags and changed.unknown == original.unknown
    assert [(key, value) for key, value in changed.fields if key != 'SCTX'] == [
        (key, value) for key, value in original.fields if key != 'SCTX']
    source = dict(changed.fields)['SCTX'].decode('cp1251')
    assert source != original_source and script_shape(source) == script_shape(original_source)
    assert 'set state to 5' in source and 'if ( GetButtonPressed != -1 )' in source
    actual = [match[2] for match in MESSAGE.finditer(source)]
    assert actual == list(MESSAGES[language])
    assert not any(re.search(r'\d', message) for message in actual), 'Tutorial hardcodes numeric balance'
    assert all('^ActionReadyMagic' in actual[index] for index in (3,4))
    assert all('^ActionMenuMode' in actual[index] and 'Quick Cast' in actual[index] for index in (1,2))
    assert ('с оружием в руках' if not english else 'weapon in hand') in actual[1]
    assert ('Сотворение заклинаний' if not english else 'Spell Casting') in actual[1]
    assert ('при отпускании' if not english else 'Release to cast') in actual[3]
    assert ('потоковое' if not english else 'concentration') in actual[3]
    assert actual[0] == ('Теперь вам доступно меню Магии.' if not english else 'Your Magic menu is now available.')
    assert not any(('перк' if not english else 'perk') in message.lower() for message in actual), (
        'The Magic tutorial must not promise spell choices for mastery perks')
    assert not any(('кольц' if not english else 'ring') in message.lower() for message in actual), (
        'The startup Magic tutorial no longer teaches wearing/removing a constant-effect ring')
    if english:
        assert source.isascii()
    # The existing native builder preserves script position, unrelated record
    # bytes and compiled fields; repeated builds cannot append a second script.
    sentinel = Record(b'BOOK', sub('NAME', b'unrelated_book\0'))
    stream = [sentinel, original, azura]
    written = build_script_overrides(stream, overrides)
    assert written[0].raw == sentinel.raw and written[1].raw == changed.raw and written[2].raw == azura.raw
    assert [row.raw for row in build_script_overrides(written, overrides)] == [row.raw for row in written]
    assert [row.raw for row in build_script_overrides([sentinel, azura], overrides)] == [
        sentinel.raw, azura.raw, changed.raw]

    startup = read_startup_script_overrides(SOURCE, english)
    startup_ids = {SCRIPT_ID, STUFF_SCRIPT_ID, DAGGER_SCRIPT_ID, STATS_SCRIPT_ID}
    assert set(startup) == startup_ids
    stuff_original = originals[STUFF_SCRIPT_ID]
    stuff = startup[STUFF_SCRIPT_ID]
    assert stuff.kind == stuff_original.kind and stuff.flags == stuff_original.flags and stuff.unknown == stuff_original.unknown
    assert [(tag, value) for tag, value in stuff.fields if tag != 'SCTX'] == [
        (tag, value) for tag, value in stuff_original.fields if tag != 'SCTX']
    original_stuff_source = dict(stuff_original.fields)['SCTX'].decode('cp1251')
    stuff_source = dict(stuff.fields)['SCTX'].decode('cp1251')
    shape = lambda text: STUFF_MESSAGE.sub(lambda m: m[1]+'"MESSAGE"'+m[3]+'"BUTTON"',text)
    assert shape(stuff_source) == shape(original_stuff_source), 'Pickup gates, variables and every non-message byte must survive'
    stuff_messages = [match[2] for match in STUFF_MESSAGE.finditer(stuff_source)]
    assert stuff_messages == list(STUFF_EN_MESSAGES if english else STUFF_RU_MESSAGES)
    assert stuff_messages[3] == LOCKPICK_MESSAGES[language]
    assert ('Мелкие хитрости' if not english else 'Cheap Tricks') in stuff_messages[3]
    assert ('Башни' if not english else 'Tower') in stuff_messages[3]
    assert '^ActionActivate' in stuff_messages[3]
    assert ('По умолчанию' if not english else 'By default') in stuff_messages[3]
    assert ('в окне взлома' if not english else 'lockpicking window') in stuff_messages[3]
    assert ('меню снаряжения' if not english else 'Inventory menu') not in stuff_messages[3]
    assert ('категории' if not english else 'category') in stuff_messages[0]
    assert ('Сырое мясо' if not english else 'Raw meat') in stuff_messages[1]
    assert ('опьянение' if not english else 'intoxication') in stuff_messages[4]
    assert ('Магические свитки' if not english else 'magical scrolls') in stuff_messages[5]
    if english:
        assert stuff_source.isascii(), 'All messages in the new EN override must be localized'
    else:
        old_messages = [match[2] for match in STUFF_MESSAGE.finditer(original_stuff_source)]
        assert stuff_messages[2] == old_messages[2], 'Correct finite-light instruction remains intact'
    for rid,localize,expected,pattern in (
        (DAGGER_SCRIPT_ID,localized_dagger_tutorial,DAGGER_MESSAGES,STUFF_MESSAGE),
        (STATS_SCRIPT_ID,localized_stats_tutorial,STATS_MESSAGES,MESSAGE),
    ):
        original_record,changed=originals[rid],startup[rid]
        assert (changed.kind,changed.unknown,changed.flags)==(original_record.kind,original_record.unknown,original_record.flags)
        assert [(tag,value) for tag,value in changed.fields if tag!='SCTX']==[
            (tag,value) for tag,value in original_record.fields if tag!='SCTX']
        original_text=dict(original_record.fields)['SCTX'].decode('cp1251')
        changed_text=dict(changed.fields)['SCTX'].decode('cp1251')
        normalize=lambda value:pattern.sub(lambda m:m[1]+'"MESSAGE"'+m[3]+'"BUTTON"',value)
        assert normalize(changed_text)==normalize(original_text), 'Native pickup/equip/permissions and all non-message bytes survive'
        messages=[match[2] for match in pattern.finditer(changed_text)]
        assert messages==list(expected[language])
        assert changed.raw==localize(original_record,english).raw
        if rid==DAGGER_SCRIPT_ID:
            assert all('^ActionReadyItem' in messages[index] for index in (2,3))
            assert ('силов' if not english else 'power attack') in messages[2]
            assert ('автоматически' if not english else 'automatically') in messages[2]
            assert ('запаса сил' if not english else 'Fatigue') in messages[2]
        else:
            assert all('^ActionMenuMode' in messages[index] for index in (1,2))
        if english:assert changed_text.isascii()
    stream = [sentinel, original, azura, stuff_original]
    written = build_script_overrides(stream, startup)
    assert [row.raw for row in written] == [sentinel.raw, startup[SCRIPT_ID].raw, azura.raw, stuff.raw,
                                         startup[DAGGER_SCRIPT_ID].raw,startup[STATS_SCRIPT_ID].raw]
    assert [row.raw for row in build_script_overrides(written, startup)] == [row.raw for row in written]

failure(lambda: localized_tutorial(azura))
failure(lambda: localized_stuff_tutorial(azura))
failure(lambda: localized_dagger_tutorial(azura))
failure(lambda: localized_stats_tutorial(azura))
failure(lambda: localized_tutorial(Record(original.kind, sub('SCHD', dict(original.fields)['SCHD']))))
failure(lambda: localized_tutorial(Record(original.kind, b''.join(sub(tag, b'Begin CharGen_ring_keley\nEnd' if tag == 'SCTX' else value)
                                                                  for tag, value in original.fields))))
with tempfile.TemporaryDirectory(prefix='requiem-ring-tutorial-') as directory:
    duplicate = Path(directory) / 'Morrowind.esm'
    duplicate.write_bytes(original.raw + original.raw)
    failure(lambda: read_ring_script_overrides(duplicate))
    duplicate.write_bytes(base.raw)
    (Path(directory) / 'Tribunal.esm').write_bytes(tribunal.raw)
    assert dict(read_ring_script_overrides(directory)[SCRIPT_ID].fields)['SCDT'] == dict(tribunal.fields)['SCDT']
    # Last official override wins without assuming Tribunal forever owns it.
    later = Record(original.kind, original.payload, 77, original.flags)
    (Path(directory) / 'Bloodmoon.esm').write_bytes(later.raw)
    assert read_ring_script_overrides(duplicate)[SCRIPT_ID].unknown == 77
assert {path: hashlib.sha256(path.read_bytes()).hexdigest() for path in master_paths} == before
with tempfile.TemporaryDirectory(prefix='requiem-startup-tutorial-writer-') as directory:
    for name in ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon'):
        original_addon = list(records(ROOT/name))
        generated = build_tutorials(ROOT/name, SOURCE, name == 'Requiem_EN.omwaddon')
        path = Path(directory)/name;path.write_bytes(generated)
        revised = list(records(path))
        unrelated = lambda rows: [row.raw for row in rows[1:] if script_id(row) not in startup_ids]
        assert unrelated(revised) == unrelated(original_addon), 'The scoped writer must not rebuild other dirty records'
        assert build_tutorials(path, SOURCE, name == 'Requiem_EN.omwaddon') == generated
        assert {script_id(row) for row in revised if row.kind==b'SCPT'} >= startup_ids
print('PASS: RU/EN discrete melee/power, lock activation, Quick Cast/settings, food/alcohol/scroll and remapped-menu tutorials; native gates/legacy bytes, Azura story, untouched other records and scoped builder idempotence')
