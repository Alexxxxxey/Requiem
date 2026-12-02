"""Authored replacement for Sovor's Nerano Manor Speechcraft check."""
from pathlib import Path

from build_guild_fences import dial, response
from build_ingredient_harvest_patch import header_count, records
from native_ring_dialogue import info_id, topic_id

KEY_HELD = '16858177242171622480'
OFFER = '2113329412389429573'
TOPICS = {'ru': 'Поместье Нерано', 'en': 'Nerano Manor'}
PREFIX = 'rq9101771'
TEXT = {
    'ru': {
        'held': 'Откуда у вас ключ от верхнего этажа?',
        'work': 'Я служу в поместье. А что?',
        'gt': 'Ключ от верхнего этажа? Вы хоть знаете, что со мной сделает Нерано, если прознает?',
        'choice': 'Choice "[Убедить]" 91 "[Подкупить]" 92 "[Уйти]" 94',
        'po': 'Ладно, берите ключ. Только дайте слово, что Ондрес Нерано об этом не узнает.',
        'bo': 'За такую плату? По рукам. Вот ключ. Только Ондресу ни слова.',
        'pn': 'Нет. Я своим местом дорожу.',
        'bn': 'За такую мелочь я своим местом рисковать не стану.',
        'lv': 'Вот и поговорили.',
    },
    'en': {
        'held': 'Where did you get that key to the upper floor?',
        'work': 'I work at the manor. Why do you ask?',
        'gt': 'The key to the upper floor? Do you know what Nerano would do to me if he found out?',
        'choice': 'Choice "[Persuade]" 91 "[Bribe]" 92 "[Leave]" 94',
        'po': 'Very well. Take the key. Just give me your word that Ondres Nerano will never hear of this.',
        'bo': 'For that much? Done. Here is the key. Not a word to Ondres.',
        'pn': 'No. I mean to keep my job.',
        'bn': 'I am not risking my job for that pittance.',
        'lv': 'Then we understand each other.',
    },
}


def dialogue(language, reset):
    words = TEXT[language]
    speaker = 'sovor trandel'
    active = [('4JX3TG_ManorKey', 10), ('4JX4TG_ManorKey', 50), ('5IX0key_neranomanor', 0)]
    held = response(KEY_HELD, words['held'], speaker=speaker,
                    filters=[('5IX2key_neranomanor', 0), ('4JX4TG_ManorKey', 50)],
                    previous='1627714415913516768', next_id='1936012923220825898')
    # The vanilla D70 line used to start stage 30 and shadow our gate at high disposition.
    work = response(OFFER, words['work'], speaker=speaker, filters=[('4JX4TG_ManorKey', 10)],
                    previous='31884107962239918089', next_id=PREFIX+'po')
    give = '\r\n'.join(['RemoveItem key_neranomanor 1', 'Player->AddItem key_neranomanor 1',
                        'Journal TG_ManorKey 50'])
    suffixes = ['po', 'pn', 'bo', 'bn', 'lv', 'gt']
    rows = [held, work]
    for i, suffix in enumerate(suffixes):
        filters = list(active)
        result = reset
        if suffix == 'gt':
            result += '\r\nSet req_soc_context To 1771\r\n' + words['choice']
        else:
            filters.append(('2sX0req_soc_context', 1771))
            if suffix == 'lv':
                filters.append(('1500', 94))
            else:
                method, choice = ('persuade', 91) if suffix[0] == 'p' else ('bribe', 92)
                success = suffix[1] == 'o'
                filters.extend([('1500', choice), ('2sX0req_soc_'+method, int(success))])
                if success:
                    result += '\r\n' + give
        rows.append(response(PREFIX+suffix, words[suffix], speaker=speaker,
                             previous=PREFIX+suffixes[i-1] if i else OFFER,
                             next_id=PREFIX+suffixes[i+1] if i+1 < len(suffixes) else '1282555263116622708',
                             filters=filters, result=result))
    return [dial(TOPICS[language]), *rows]


def update_addon(path, language, reset):
    """Replace the old generated checks and the two vanilla INFO overrides."""
    path = Path(path)
    original = list(records(path))
    owned = {KEY_HELD, OFFER}
    for prefix in ('rq9101770', PREFIX):
        owned.update(prefix + suffix for suffix in ('po', 'pn', 'bo', 'bn', 'io', 'in', 'lv', 'gt'))
    authored = dialogue(language, reset)
    existing = []
    out = []
    i = 1
    while i < len(original):
        header = original[i]
        i += 1
        if header.kind != b'DIAL' or topic_id(header).casefold() != TOPICS[language].casefold():
            out.append(header)
            continue
        kept = []
        while i < len(original) and original[i].kind == b'INFO':
            rid = info_id(original[i])
            if rid in owned:
                existing.append(original[i])
            else:
                kept.append(original[i])
            i += 1
        if kept:
            out.extend([header, *kept])
    if existing == authored[1:]:
        return
    out.extend(authored)
    rebuilt = header_count(original[0], len(out)).raw + b''.join(r.raw for r in out)
    before = b''.join(r.raw for r in original)
    if rebuilt != before:
        if path.read_bytes() != before:
            raise RuntimeError(f'{path} changed during the dialogue build')
        path.write_bytes(rebuilt)


if __name__ == '__main__':
    from generate_speechcraft_mass import ROOT, RESET_SCRIPT
    for language in TOPICS:
        update_addon(ROOT / f'Requiem_{language.upper()}.omwaddon', language, RESET_SCRIPT)
