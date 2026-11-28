"""Verify the owned native-stage bridge and exact unrelated record preservation."""
from pathlib import Path
import tempfile

from build_chargen_name_prompt import (
    ROOT, SCRIPT_ID, BIRTH_HOLD, CLASS_HOLD, OLD_BIRTH_STAGES, OLD_HEADER,
    STAGED_HEADER, REVIEW_MESSAGES, birth_stages, review_stages, tutorial_stage,
    rewrite_birthsign_source, rewrite_review_source, rewrite_records,
    rewrite_menu_source, MENU_MESSAGES,
)
from build_ingredient_harvest_patch import Record, records, sub
from native_ring_scripts import script_id


def refusal(function):
    try:
        function()
    except ValueError:
        return
    raise AssertionError('Malformed native bridge accepted')


for language in ('ru', 'en'):
    path = ROOT / f'Requiem_{language.upper()}.omwaddon'
    current = list(records(path))
    native = next(r for r in current if r.kind == b'SCPT' and script_id(r) == SCRIPT_ID)
    source = dict(native.fields)['SCTX']
    text = source.decode('cp1251')
    canonical = birth_stages(language)
    assert text.count(BIRTH_HOLD) == 1 and text.count(canonical) == 1
    assert text.index(BIRTH_HOLD) < text.index('if ( menumode == 1 )')
    assert 'EnableBirthMenu' not in text and 'CharGen Birth.wav' in canonical
    assert 'if ( timer > 1 )' in canonical
    assert 'set State to 14' in canonical and 'set State to 13' in canonical
    review = review_stages(language)
    assert text.count(review) == 1 and tutorial_stage(language) not in text
    assert 'EnableStatReviewMenu' not in text
    assert review.count('Say "vo\\Misc\\CharGen Class2.wav", "' + REVIEW_MESSAGES[language] + '"') == 1
    assert review.index('set State to 16') < review.index('elseif ( State == 16 )') < review.index('set State to 17')
    assert review.index('elseif ( State == 17 )') < review.index('EnableStatsMenu')
    assert review.count('if ( timer > 1 )') == 2 and review.count('if ( SayDone == 1 )') == 3
    assert review.count('MessageBox') == 1, 'only the existing Stats tutorial may ask for acknowledgement'
    # The original tutorial body, buttons and subsequent paper stages remain
    # byte-identical. Only its numeric state moves15->17 after the voice.
    assert tutorial_stage(language, state=17).replace('State == 17', 'State == 15', 1) == tutorial_stage(language)
    before_review = text.replace(review, tutorial_stage(language), 1).encode('cp1251')
    assert rewrite_review_source(before_review, language, 'cp1251') == source
    assert rewrite_review_source(source, language, 'cp1251') == source
    assert rewrite_menu_source(source, language, 'cp1251') == source
    assert text.count(MENU_MESSAGES[language]) == 2 and '^ActionInventory' not in text
    assert before_review.split(b'elseif ( State == 15 )', 1)[0] == source.split(b'elseif ( State == 15 )', 1)[0]
    assert before_review.split(b'elseif ( State == 18 )', 1)[1] == source.split(b'elseif ( State == 18 )', 1)[1]
    # Reconstruct the previous owned bridge and prove the upgrader changes
    # exactly the one inserted hold and the authenticated12/14 stage region.
    old = text.replace(BIRTH_HOLD, '', 1).replace(canonical, OLD_BIRTH_STAGES, 1).replace(
        STAGED_HEADER, OLD_HEADER, 1).encode('cp1251')
    transformed = rewrite_birthsign_source(old, language, 'cp1251')
    assert transformed == source
    assert rewrite_birthsign_source(source, language, 'cp1251') == source
    # Exercise both native-region upgrades together at the record layer.
    old_record_source = old.replace(review.encode('cp1251'), tutorial_stage(language).encode('cp1251'), 1)
    fixture = Record(native.kind, b''.join(sub(tag, old_record_source if tag == 'SCTX' else value)
                                           for tag, value in native.fields), native.unknown, native.flags)
    sentinel = Record(b'BOOK', sub('NAME', b'unrelated_book\0'), 71, 0x400)
    with tempfile.TemporaryDirectory(prefix='requiem-chargen-stage-') as directory:
        output = Path(directory) / 'fixture.omwaddon'
        output.write_bytes(rewrite_records([sentinel, fixture, sentinel], language))
        after = list(records(output))
    assert after[0].raw == after[2].raw == sentinel.raw
    assert after[1].kind == fixture.kind and after[1].unknown == fixture.unknown and after[1].flags == fixture.flags
    assert [(tag, value) for tag, value in after[1].fields if tag != 'SCTX'] == [
        (tag, value) for tag, value in fixture.fields if tag != 'SCTX']
    assert dict(after[1].fields)['SCTX'] == source
    assert rewrite_records(current, language) == path.read_bytes()
    export = (ROOT / f'CharGenClassNPC_v0.38_{language.upper()}.mwscript.txt').read_text()
    assert export.count(canonical) == export.count(BIRTH_HOLD) == 1
    assert export.count(review) == 1
    assert rewrite_birthsign_source(export.encode(), language, 'utf-8') == export.encode()
    assert rewrite_review_source(export.encode(), language, 'utf-8') == export.encode()
    assert rewrite_menu_source(export.encode(), language, 'utf-8') == export.encode()
    refusal(lambda: rewrite_birthsign_source(old.replace(CLASS_HOLD.encode(), b''), language, 'cp1251'))
    refusal(lambda: rewrite_birthsign_source(old.replace(b'timer > 0.25', b'timer > 0.75'), language, 'cp1251'))
    refusal(lambda: rewrite_birthsign_source(source + BIRTH_HOLD.encode(), language, 'cp1251'))
    refusal(lambda: rewrite_review_source(before_review.replace(b'EnableStatsMenu', b'EnableInventoryMenu'), language, 'cp1251'))
    refusal(lambda: rewrite_review_source(source.replace(b'CharGen Class2.wav', b'CharGen Class3.wav'), language, 'cp1251'))
    refusal(lambda: rewrite_review_source(source + review.encode('cp1251'), language, 'cp1251'))
    refusal(lambda: rewrite_review_source(source + b'\nelseif ( State == 16 )\n', language, 'cp1251'))
    refusal(lambda: rewrite_review_source(source + b'\nEnableStatReviewMenu\n', language, 'cp1251'))

print('PASS: original birth/seal speech and timers, automatic16->17 without review UI, held native13 stage, RU/EN sources, exact tutorial/other SCPT fields/records, idempotence and malformed-stage refusal')

# The dock's initial race gate now offers the Requiem review without ever
# creating a native RaceDialog. This does not change the later native editor.
from build_chargen_name_prompt import (
    RACE_SCRIPT_ID, RACE_PREVIEW_COMMENT, RACE_COMMAND, RACE_STAGE,
    rewrite_race_source, rewrite_race_record, read_race_record,
)
from build_ingredient_harvest_patch import header_count

master_path = Path.home() / 'Games/The Elder Scrolls III Morrowind GOTY/Data Files/Morrowind.esm'
master_race = read_race_record(master_path) if master_path.is_file() else None
for language in ('ru', 'en'):
    current = list(records(ROOT / f'Requiem_{language.upper()}.omwaddon'))
    native = next(r for r in current if r.kind == b'SCPT' and script_id(r) == RACE_SCRIPT_ID)
    source = dict(native.fields)['SCTX']
    text = source.decode('cp1251')
    assert text.count(RACE_PREVIEW_COMMENT) == 1 and not RACE_COMMAND.search(text)
    original_source = source.replace(RACE_PREVIEW_COMMENT.encode(), b'EnableRaceMenu', 1)
    assert rewrite_race_source(original_source, language, 'cp1251') == source
    assert rewrite_race_source(source, language, 'cp1251') == source
    # Only the real EnableRaceMenu line is removed from the owned localized
    # source; all gates/timers/states/voices before and after it stay identical.
    original_stage = list(RACE_STAGE.finditer(original_source.decode('cp1251')))[0]
    new_stage = list(RACE_STAGE.finditer(text))[0]
    assert original_source.decode('cp1251')[:original_stage.start()] == text[:new_stage.start()]
    assert original_source.decode('cp1251')[original_stage.end():] == text[new_stage.end():]
    assert new_stage[1].replace(RACE_PREVIEW_COMMENT, 'EnableRaceMenu', 1) == original_stage[1]
    assert rewrite_race_record(native, language).raw == native.raw
    assert 'timer >= 1.5' in text and 'set state to 40' in text and 'set State to 50' in text
    assert 'EnablePlayerControls' in text and text.count('CharGenDock') == 3
    export = ROOT / f'CharGenRaceNPC_v0.38_{language.upper()}.mwscript.txt'
    assert export.read_bytes() == text.encode('utf-8')
    assert rewrite_race_source(export.read_bytes(), language, 'utf-8') == export.read_bytes()
    if master_race:
        assert [(tag, value) for tag, value in native.fields if tag != 'SCTX'] == [
            (tag, value) for tag, value in master_race.fields if tag != 'SCTX']
        assert native.unknown == master_race.unknown and native.flags == master_race.flags
        assert rewrite_race_record(master_race, language).raw == native.raw
    # First-time insertion adjusts only TES3's record count; all unrelated
    # records (including the class-stage owner) remain byte-identical.
    without_race = [r for r in current if r is not native]
    without_race[0] = header_count(without_race[0], len(without_race) - 1)
    seed = Record(native.kind, b''.join(sub(tag, original_source if tag == 'SCTX' else value)
                                       for tag, value in native.fields), native.unknown, native.flags)
    with tempfile.TemporaryDirectory(prefix='requiem-native-race-stage-') as directory:
        path = Path(directory) / 'fixture.omwaddon'
        path.write_bytes(rewrite_records(without_race, language, seed))
        after = list(records(path))
    assert len(after) == len(current)
    assert [r.raw for r in after[1:-1]] == [r.raw for r in without_race[1:]]
    assert after[-1].raw == native.raw
    assert rewrite_records(after, language, seed) == b''.join(r.raw for r in after)
    old_header, new_header = dict(without_race[0].fields), dict(after[0].fields)
    assert {k:v for k,v in old_header.items() if k != 'HEDR'} == {k:v for k,v in new_header.items() if k != 'HEDR'}
    assert old_header['HEDR'][:296] == new_header['HEDR'][:296]
    refusal(lambda: rewrite_race_source(original_source.replace(b'set state to 40', b'set state to 42'), language, 'cp1251'))
    refusal(lambda: rewrite_race_source(source + b'\nEnableRaceMenu\n', language, 'cp1251'))
    refusal(lambda: rewrite_race_source(source + RACE_PREVIEW_COMMENT.encode(), language, 'cp1251'))
    refusal(lambda: rewrite_records(current + [native], language, seed))
print('PASS: preview-first native race gate, original speech/timer/control flow, owned RU/EN exports and SCPT-field/unrelated-record preservation')
if not master_race:
    print('SKIP: original race-master comparison unavailable; owned source/record checks still passed')
