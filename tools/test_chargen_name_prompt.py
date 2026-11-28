"""Prove class introduction/menu text edits preserve native bridge semantics."""
from pathlib import Path
import tempfile

from build_chargen_name_prompt import (
    MESSAGE, MESSAGES, MENU_MESSAGES, OLD_MENU_MESSAGES, ROOT, SCRIPT_ID,
    rewrite_records, rewrite_source, rewrite_menu_source,
)
from build_ingredient_harvest_patch import Record, records, sub
from native_ring_scripts import script_id


def failure(function):
    try:
        function()
    except ValueError:
        return
    raise AssertionError('Unexpected or malformed chargen source accepted')


for language in ('ru', 'en'):
    path = ROOT / f'Requiem_{language.upper()}.omwaddon'
    original = list(records(path))
    target = next(row for row in original if row.kind == b'SCPT' and script_id(row) == SCRIPT_ID)
    source = dict(target.fields)['SCTX']
    first = list(MESSAGE.finditer(source))[0]
    # A different old message exercises the rewrite even after the addon was built.
    old_source = source[:first.start(1)] + b'Old native class instructions: 5+5 / 3+3.' + source[first.end(1):]
    fixture = Record(target.kind, b''.join(sub(tag, old_source if tag == 'SCTX' else value)
                                          for tag, value in target.fields), target.unknown, target.flags)
    sentinel = Record(b'BOOK', sub('NAME', b'unrelated_book\0'), 77, 0x400)
    with tempfile.TemporaryDirectory(prefix='requiem-chargen-prompt-') as directory:
        result = Path(directory) / 'fixture.omwaddon'
        result.write_bytes(rewrite_records([sentinel, fixture, sentinel], language))
        changed = list(records(result))
    assert changed[0].raw == changed[2].raw == sentinel.raw
    assert changed[1].kind == fixture.kind and changed[1].unknown == fixture.unknown and changed[1].flags == fixture.flags
    assert [(tag, value) for tag, value in changed[1].fields if tag != 'SCTX'] == [
        (tag, value) for tag, value in fixture.fields if tag != 'SCTX']
    new_source = dict(changed[1].fields)['SCTX']
    old_match, new_match = list(MESSAGE.finditer(old_source))[0], list(MESSAGE.finditer(new_source))[0]
    # The independent name rewriter still changes exactly its first literal.
    name_only = rewrite_source(old_source, language, 'cp1251')
    name_match = list(MESSAGE.finditer(name_only))[0]
    assert name_only[:name_match.start(1)] == old_source[:old_match.start(1)]
    assert name_only[name_match.end(1):] == old_source[old_match.end(1):]
    assert new_source[:new_match.start(1)] == old_source[:old_match.start(1)]
    assert new_source == rewrite_menu_source(name_only, language, 'cp1251')
    assert new_match[1].decode('cp1251') == MESSAGES[language]
    messages = list(MESSAGE.finditer(new_source))
    assert [m[1].decode('cp1251') for m in messages[2:4]] == [MENU_MESSAGES[language]] * 2
    # Stats/papers/button text remains exact; no broad translation/rewrite.
    old_messages = list(MESSAGE.finditer(old_source))
    assert [messages[index][1] for index in (1, 4, 5)] == [old_messages[index][1] for index in (1, 4, 5)]
    assert [m[2] for m in messages] == [m[2] for m in old_messages]
    menu_old = new_source
    for index in (3, 2):
        match = list(MESSAGE.finditer(menu_old))[index]
        menu_old = menu_old[:match.start(1)] + OLD_MENU_MESSAGES[language][index-2].encode('cp1251') + menu_old[match.end(1):]
    assert rewrite_menu_source(menu_old, language, 'cp1251') == new_source
    assert rewrite_menu_source(new_source, language, 'cp1251') == new_source
    failure(lambda: rewrite_menu_source(menu_old.replace(b'if ( Xbox == 1 )', b'if ( Xbox == 0 )'), language, 'cp1251'))
    failure(lambda: rewrite_menu_source(menu_old.replace(b'set state to 20', b'set state to 21'), language, 'cp1251'))
    failure(lambda: rewrite_menu_source(menu_old.replace(OLD_MENU_MESSAGES[language][1].encode('cp1251'), b'Unexpected controls'), language, 'cp1251'))
    assert rewrite_records(changed, language) == b''.join(row.raw for row in changed)
    assert rewrite_records(original, language) == path.read_bytes(), 'Owned addon prompt is stale'
    export = ROOT / f'CharGenClassNPC_v0.38_{language.upper()}.mwscript.txt'
    assert rewrite_source(export.read_bytes(), language, 'utf-8') == export.read_bytes(), 'Export prompt is stale'
    assert rewrite_menu_source(export.read_bytes(), language, 'utf-8') == export.read_bytes(), 'Export menu instructions are stale'
    failure(lambda: rewrite_records([fixture, fixture], language))
    failure(lambda: rewrite_records([sentinel], language))
    failure(lambda: rewrite_source(old_source.replace(b'if ( State == 11 )', b'if ( State == 42 )'), language, 'cp1251'))
    failure(lambda: rewrite_source(old_source[:old_match.end()], language, 'cp1251'))

print('PASS: RU/EN class introduction/remapped-menu literals, exact native flow/papers/button/record preservation, idempotence and malformed-source refusal')
