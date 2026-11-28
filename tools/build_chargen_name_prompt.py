#!/usr/bin/env python3
"""Keep the owned localized native race/class/birthsign stage bridge current.

OpenMW compiles SCPT.SCTX. Preserve SCHD/SCVR/SCDT and every other record,
including later paper tutorial messages and every button literal. The class bridge,
restored seal speech and initial race-menu command are the owned changes. The
original review window is skipped automatically. The native race/appearance
editor is opened once by the ordinary PLAYER route, or replaced by the optional
patched-engine appearance editor through the same held handoff. The
state18 menu tutorial uses the actual remapped native Inventory action.
"""
import argparse
from pathlib import Path
import re

from build_ingredient_harvest_patch import Record, records, sub, header_count
from native_ring_scripts import script_id

ROOT = Path(__file__).resolve().parents[1]
SCRIPT_ID = 'chargenclassnpc'
RACE_SCRIPT_ID = 'chargenracenpc'
# Authenticated marker already present in our owned RU/EN scripts. The PLAYER
# now chooses ordinary native entry or the optional editor; no binary rebuild
# is needed when changing that route.
RACE_PREVIEW_COMMENT = '; Requiem opens the full-body review before native appearance editing.'
RACE_STAGE = re.compile(r'(?ims)(^elseif\s*\(\s*state\s*==\s*30\s*\).*?)(?=^elseif\s*\(\s*state\s*==\s*40\s*\))')
RACE_COMMAND = re.compile(r'(?im)^([ \t]*)EnableRaceMenu[ \t]*(\r?)$')
RACE_SAY = re.compile(r'(?im)^(\s*say\s*,?\s*"([^"\r\n]+)"\s*,\s*)"([^"\r\n]*)"')
RACE_EN_MESSAGES = {
    'chargendock1.wav': "You finally arrived, but our records don't show from where.",
    'chargendock2.wav': "Great. I'm sure you'll fit right in. Follow me up to the office, and they'll finish your release.",
    'chargendock3.wav': 'Head on in.',
}
MESSAGES = {
    'ru': 'Введите название вашего класса. Специализацию, избранные характеристики и навыки '
          'вы выберете позже в редакторе Requiem.',
    'en': 'Enter your class name. You will choose your specialization, favored attributes, '
          'and skills later in the Requiem editor.',
}
MESSAGE = re.compile(rb'(?im)^[ \t]*MessageBox[ \t]+"([^"\r\n]*)"[ \t]+"([^"\r\n]*)"')
BIRTH_MESSAGES = {
    'ru': 'Очень хорошо. В письме, которое мы получили ранее, упоминалось о том, '
          'что вы родились под определенным знаком. Под каким?',
    'en': 'Very good. The letter that preceded you mentioned you were born under a certain sign. '
          'And what would that be?',
}
REVIEW_MESSAGES = {
    'ru': 'Интересно. Теперь, перед тем, как я поставлю печать на эти бумаги, '
          'подтвердите правильность информации.',
    'en': 'Interesting. Now before I stamp these papers, make sure this information is correct.',
}
STATS_MESSAGES = {
    'ru': 'Теперь у вас есть меню Параметров, где вы всегда можете просмотреть информацию, '
          'касающуюся вас.',
    'en': 'You now have a Stats menu where you can always review information about yourself.',
}
CONTINUE_BUTTONS = {'ru': 'Продолжить', 'en': 'Done'}
MENU_MESSAGES = {
    'ru': 'Нажмите ^ActionMenuMode, чтобы открыть меню. Выберите нужный раздел. '
          'Закончив, закройте меню той же клавишей.',
    'en': 'Press ^ActionMenuMode to open the menus. Choose the section you need. '
          'When finished, close the menu with the same key.',
}
OLD_MENU_MESSAGES = {
    'ru': (
        'Press B to use your menus. When you are done with them, press B again to close them.',
        'Щелкните правой кнопкой, чтобы воспользоваться вашими меню. Когда закончите, '
        'нажмите ее еще раз, чтобы убрать меню.',
    ),
    'en': (
        'Press B to use your menus. When you are done with them, press B again to close them.',
        'Right click to use your menus. When you are done, right click again to close them.',
    ),
}
MENU_STAGE = re.compile(rb'(?ims)(^elseif\s*\(\s*state\s*==\s*18\s*\).*?)(?=^elseif\s*\(\s*state\s*==\s*20\s*\))')
OLD_HEADER = '; Standard native class hub + post-chargen Requiem mechanics editor.'
STAGED_HEADER = '; Native class name, staged Requiem class choices and original-step birthsign.'
CLASS_HOLD = '''; GLOBAL/PLAYER bridge owns the standard ChargenClass UI while held here.
if ( State == 11 )
    return
endif
'''
BIRTH_HOLD = '''
; GLOBAL/PLAYER owns the Requiem sign picker at the original birthsign step.
if ( State == 13 )
    return
endif
'''
OLD_BIRTH_STAGES = '''elseif ( State == 12 )
    if ( SayDone == 1 )
        set timer to timer + GetSecondsPassed
        if ( timer > 0.25 )
            ; Native Birthsign is intentionally skipped; Requiem applies it later.
            set State to 14
            set timer to 0
        endif
    endif

elseif ( State == 14 )
    if ( SayDone == 1 )
        set State to 15
    endif

'''


def birth_stages(language):
    # Match the native SayDone -> one second -> birth speech -> SayDone menu
    # timing. Only the native menu command is replaced by our held state13.
    return '''elseif ( State == 12 )
    if ( SayDone == 1 )
        set timer to timer + GetSecondsPassed
        if ( timer > 1 )
            Say "vo\\Misc\\CharGen Birth.wav", "%s"
            set State to 14
            set timer to 0
        endif
    endif

elseif ( State == 14 )
    if ( SayDone == 1 )
        set State to 13
    endif

''' % BIRTH_MESSAGES[language]


def rewrite_birthsign_source(source, language, encoding):
    """Upgrade only the authenticated class/birthsign handoff, idempotently."""
    text = source.decode(encoding)
    if OLD_HEADER in text:
        text = text.replace(OLD_HEADER, STAGED_HEADER, 1)
    if text.count(STAGED_HEADER) != 1:
        raise ValueError('Expected one staged native chargen header')
    if text.count(CLASS_HOLD) != 1:
        raise ValueError('Expected one native class hold')
    held = CLASS_HOLD + BIRTH_HOLD
    if held not in text:
        if 'if ( State == 13 )' in text:
            raise ValueError('Unexpected native birthsign hold')
        text = text.replace(CLASS_HOLD, held, 1)
    canonical = birth_stages(language)
    if canonical not in text:
        if text.count(OLD_BIRTH_STAGES) != 1:
            raise ValueError('Unexpected native birthsign stages')
        text = text.replace(OLD_BIRTH_STAGES, canonical, 1)
    if text.count(canonical) != 1 or text.count(BIRTH_HOLD) != 1:
        raise ValueError('Duplicate native birthsign bridge')
    return text.encode(encoding)


def tutorial_stage(language, state=15):
    # The existing owned tutorial body is preserved verbatim, merely moving
    # back to its original state17 after the restored speech has finished.
    return '''elseif ( State == %d )
    if ( SayDone == 1 )
        set timer to timer + GetSecondsPassed
        if ( timer > 1 )
            set timer to 0
            EnableStatsMenu
            EnablePlayerControls
            StartScript RaceCheck
            MessageBox "%s" "%s"
            set state to 18
        endif
    endif

''' % (state, STATS_MESSAGES[language], CONTINUE_BUTTONS[language])


def review_stages(language):
    # Original state15 voice/timer and state17 tutorial timing remain native.
    # State16 waits for the actual voice completion, then proceeds without
    # EnableStatReviewMenu or another player acknowledgement.
    return '''elseif ( State == 15 )
    if ( SayDone == 1 )
        set timer to timer + GetSecondsPassed
        if ( timer > 1 )
            Say "vo\\Misc\\CharGen Class2.wav", "%s"
            set State to 16
            set timer to 0
        endif
    endif

elseif ( State == 16 )
    if ( SayDone == 1 )
        ; Continue after the original seal speech without a review window.
        set State to 17
    endif

''' % REVIEW_MESSAGES[language] + tutorial_stage(language, state=17)


def rewrite_review_source(source, language, encoding):
    """Restore only the authenticated owned15 tutorial region, idempotently."""
    text = source.decode(encoding)
    if text.count(STAGED_HEADER) != 1 or 'EnableStatReviewMenu' in text:
        raise ValueError('Unexpected native seal/review bridge')
    canonical, old = review_stages(language), tutorial_stage(language)
    if canonical not in text:
        if text.count(old) != 1 or 'elseif ( State == 16 )' in text or 'elseif ( State == 17 )' in text:
            raise ValueError('Unexpected native seal speech stages')
        text = text.replace(old, canonical, 1)
    if (text.count(canonical) != 1 or old in text
            or any(text.count(f'elseif ( State == {state} )') != 1 for state in (15, 16, 17))):
        raise ValueError('Duplicate native seal speech bridge')
    return text.encode(encoding)


def rewrite_bridge_source(source, language, encoding):
    source = rewrite_source(source, language, encoding)
    source = rewrite_birthsign_source(source, language, encoding)
    source = rewrite_review_source(source, language, encoding)
    return rewrite_menu_source(source, language, encoding)


def rewrite_menu_source(source, language, encoding):
    """Replace only the two authenticated state18 menu instructions."""
    stages = list(MENU_STAGE.finditer(source))
    messages = list(MESSAGE.finditer(source))
    if len(stages) != 1 or len(messages) != 6:
        raise ValueError('Expected one native class menu tutorial stage')
    stage = stages[0]
    body = re.sub(rb'\s+', b'', MESSAGE.sub(b'MESSAGE', stage[1])).lower()
    if body != b'elseif(state==18)if(xbox==1)messageelsemessageendifsetstateto20':
        raise ValueError('Unexpected class menu tutorial control flow')
    selected = messages[2:4]
    for index, match in enumerate(selected):
        if not (stage.start() <= match.start() < match.end() <= stage.end()):
            raise ValueError('Class menu message is outside state18')
        if match[1].decode(encoding) not in (OLD_MENU_MESSAGES[language][index], MENU_MESSAGES[language]):
            raise ValueError('Unexpected class menu tutorial text')
    replacement = MENU_MESSAGES[language].encode(encoding)
    for match in reversed(selected):
        source = source[:match.start(1)] + replacement + source[match.end(1):]
    return source


def rewrite_source(source, language, encoding):
    messages = list(MESSAGE.finditer(source))
    if len(messages) != 6:
        raise ValueError('Expected the class introduction and five existing tutorial messages')
    first = messages[0]
    # Authenticate the paused native class bridge, not an unrelated six-box script.
    for anchor in (b'begin CharGenClassNPC', b'if ( State == 9 )',
                   b'if ( State == 11 )', b'elseif ( State == 10 )',
                   b'set rwbutton to -1', b'set State to 9'):
        if anchor not in source:
            raise ValueError('Unexpected class bridge source: ' + anchor.decode('ascii'))
    if source.index(b'elseif ( State == 10 )') > first.start():
        raise ValueError('Class introduction is outside its expected native stage')
    return source[:first.start(1)] + MESSAGES[language].encode(encoding) + source[first.end(1):]


def rewrite_race_source(source, language, encoding):
    """Keep the original speech/timer gates; suppress only its first race menu."""
    text = source.decode(encoding)
    compact = re.sub(r'\s+', '', '\n'.join(line.split(';', 1)[0] for line in text.splitlines())).lower()
    for anchor in ('beginchargenracenpc', 'shortstate', 'floattimer', 'if(menumode==1)',
                   'elseif(state==40)', 'if(timer>=1.5)', 'enableplayercontrols',
                   'setstateto50', 'endchargenracenpc'):
        if anchor not in compact:
            raise ValueError('Unexpected native race source: ' + anchor)
    stages = list(RACE_STAGE.finditer(text))
    if len(stages) != 1:
        raise ValueError('Expected one original race state30 gate')
    stage = stages[0]
    body = re.sub(r'\s+', '', '\n'.join(line.split(';', 1)[0] for line in stage[1].splitlines())).lower()
    before = 'elseif(state==30)if(saydone==1)enableracemenusetstateto40endif'
    after = 'elseif(state==30)if(saydone==1)setstateto40endif'
    if body == before and text.count(RACE_PREVIEW_COMMENT) == 0 and len(RACE_COMMAND.findall(text)) == 1:
        rewritten = RACE_COMMAND.sub(lambda m: m[1] + RACE_PREVIEW_COMMENT + m[2], stage[1])
        text = text[:stage.start()] + rewritten + text[stage.end():]
    elif body != after or text.count(RACE_PREVIEW_COMMENT) != 1 or RACE_COMMAND.search(text):
        raise ValueError('Unexpected race preview handoff')
    voices = list(RACE_SAY.finditer(text))
    names = [match[2].replace('\\', '/').split('/')[-1].lower() for match in voices]
    if len(voices) != 3 or set(names) != set(RACE_EN_MESSAGES):
        raise ValueError('Unexpected dock race speech set')
    if language == 'en':
        text = RACE_SAY.sub(lambda m: m[1] + '"' + RACE_EN_MESSAGES[
            m[2].replace('\\', '/').split('/')[-1].lower()] + '"', text)
    return text.encode(encoding)


def rewrite_race_record(record, language):
    if script_id(record) != RACE_SCRIPT_ID or record.flags & 0x20:
        raise ValueError('Unexpected or deleted native race script')
    if sum(tag == 'SCTX' for tag, _ in record.fields) != 1:
        raise ValueError('Expected one native race source')
    return Record(record.kind, b''.join(sub(tag, rewrite_race_source(value, language, 'cp1251')
                                         if tag == 'SCTX' else value)
                                       for tag, value in record.fields), record.unknown, record.flags)


def read_race_record(source):
    """Read official master precedence without editing any source dependency."""
    source = Path(source)
    directory = source if source.is_dir() else source.parent
    if not (directory / 'Morrowind.esm').is_file():
        raise ValueError('Race bootstrap needs an original Morrowind.esm directory')
    result = None
    for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
        path = directory / name
        if not path.is_file():
            continue
        matches = [record for record in records(path)
                   if record.kind == b'SCPT' and script_id(record) == RACE_SCRIPT_ID]
        if len(matches) > 1:
            raise ValueError('Duplicate native race script in ' + name)
        if matches:
            result = matches[0]
    if result is None:
        raise ValueError('Missing original CharGenRaceNPC')
    return result


def rewrite_records(original, language, race_script=None):
    output, seen = [], 0
    for record in original:
        if record.kind == b'SCPT' and script_id(record) == SCRIPT_ID:
            seen += 1
            fields = record.fields
            if record.flags & 0x20 or sum(tag == 'SCTX' for tag, _ in fields) != 1:
                raise ValueError('Deleted or malformed native class script')
            record = Record(record.kind, b''.join(
                sub(tag, rewrite_bridge_source(value, language, 'cp1251')
                    if tag == 'SCTX' else value)
                for tag, value in fields), record.unknown, record.flags)
        output.append(record)
    if seen != 1:
        raise ValueError('Expected exactly one owned CharGenClassNPC script')
    if race_script is not None:
        race_indexes = [i for i, record in enumerate(output)
                        if record.kind == b'SCPT' and script_id(record) == RACE_SCRIPT_ID]
        if len(race_indexes) > 1:
            raise ValueError('Duplicate owned CharGenRaceNPC script')
        if race_indexes:
            i = race_indexes[0]
            output[i] = rewrite_race_record(output[i], language)
        else:
            output.append(rewrite_race_record(race_script, language))
            output[0] = header_count(output[0], len(output) - 1)
    return b''.join(record.raw for record in output)


def build(root, source=None):
    result = {}
    bootstrap = read_race_record(source) if source is not None else None
    for language in ('ru', 'en'):
        addon = root / f'Requiem_{language.upper()}.omwaddon'
        before = addon.read_bytes()
        original = list(records(addon))
        if b''.join(record.raw for record in original) != before:
            raise ValueError('Addon changed while reading: ' + str(addon))
        owned_race = [record for record in original
                      if record.kind == b'SCPT' and script_id(record) == RACE_SCRIPT_ID]
        if len(owned_race) > 1:
            raise ValueError('Duplicate owned CharGenRaceNPC script')
        race = owned_race[0] if owned_race else bootstrap
        if race is None:
            raise ValueError('Missing owned CharGenRaceNPC; bootstrap with --source Morrowind.esm')
        result[addon] = (before, rewrite_records(original, language, race))
        class_export = root / f'CharGenClassNPC_v0.38_{language.upper()}.mwscript.txt'
        before = class_export.read_bytes()
        result[class_export] = (before, rewrite_bridge_source(before, language, 'utf-8'))
        export = root / f'CharGenRaceNPC_v0.38_{language.upper()}.mwscript.txt'
        race_source = dict(rewrite_race_record(race, language).fields)['SCTX'].decode('cp1251').encode('utf-8')
        result[export] = (export.read_bytes() if export.exists() else b'', race_source)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--source', type=Path, help='Original master directory for first race-script bootstrap only')
    args = parser.parse_args()
    output = build(args.root, args.source)
    for path, (before, after) in output.items():
        if (path.read_bytes() if path.exists() else b'') != before:
            raise ValueError('Concurrent edit: ' + str(path))
        if args.check and before != after:
            raise ValueError('Stale native chargen bridge: ' + str(path))
    if not args.check:
        for path, (before, after) in output.items():
            if (path.read_bytes() if path.exists() else b'') != before:
                raise ValueError('Concurrent edit: ' + str(path))
            if before != after:
                path.write_bytes(after)
    print('PASS: preview-first race gate, name-only class introduction, native-stage birthsign and seal speech '
          + ('verified' if args.check else 'updated') + ' in RU/EN addons and exports')


if __name__ == '__main__':
    main()
