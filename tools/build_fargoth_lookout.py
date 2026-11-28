"""Build the one-night Fargoth lookout in the three Requiem-owned addons."""
import argparse
import json
import re
import struct
import tempfile
from pathlib import Path

from build_garding_duel import DEFAULT_SOURCE, source_with_text
from build_guild_fences import response, z
from build_ingredient_harvest_patch import ADDONS, ROOT, Record, header_count, records, sub
from check_project import library_runner
from native_ring_dialogue import info_id, topic_id
from native_ring_scripts import script_id

ACCEPT = '88631762947825776'
ENTRY = '1859013980214423307'
ACCEPT_LATE = 'req_fg_accept_tomorrow'
ENTRY_LATE = 'req_fg_night_tomorrow'
QUEST = 'ms_lookout'
TOPIC = 'тайник фаргота'
MISSED = 'req_fg_missed'
REPLY = 'req_fg_missed_reply'
TEXT = {
    'ru': {
        'accept': 'У Фаргота сегодня завелись деньги. Держу пари, как стемнеет, потащит их в свой тайник. Обожди на маяке — оттуда весь @Сейда Нин# как на ладони. Или сам выбери местечко. Главное, разгляди, куда он их сунет.',
        'acceptLate': 'Сегодня уже поздновато. Завтра Фарготу опять заплатят, тогда он и полезет в свою заначку. В сумерках @Сейда Нин# хорошо виден с маяка. Приглядись, куда он понесёт деньги.',
        'entry': 'Сегодня после наступления темноты Фаргот понесёт деньги в тайник. Хрисскар советует наблюдать с маяка в Сейда Нин. Нужно увидеть, куда Фаргот их положит.',
        'entryLate': 'Завтра после наступления темноты Фаргот понесёт деньги в тайник. Хрисскар советует к сумеркам занять место на маяке в Сейда Нин.',
        'watch': 'Пора занять место для наблюдения.',
        'miss': 'Назначенная ночь прошла. Я так и не узнал, куда Фаргот отнёс деньги.',
        'reply': 'Ушёл, значит? Жаль. Больше такой случай нам не подвернётся.',
    },
    'en': {
        'accept': "Fargoth came into some coin today. I'll wager he takes it to his hiding place after dark tonight. Wait up on the lighthouse. You can see all of Seyda Neen from up there. Or pick your own spot. Just see where he puts it.",
        'acceptLate': "Getting late, isn't it? Fargoth comes into a few more drakes tomorrow. That's when he'll go to his hiding place. The lighthouse overlooks Seyda Neen. Be there by dusk tomorrow and see where he takes the money.",
        'entry': "Fargoth will take his money to its hiding place after dark tonight. Hrisskar recommended watching from the lighthouse in Seyda Neen. I need to see where Fargoth puts it.",
        'entryLate': "Fargoth will take his money to its hiding place after dark tomorrow. Hrisskar recommended getting to the Seyda Neen lighthouse by dusk.",
        'watch': 'It is time to take up watch.',
        'miss': 'The appointed night has passed. I never found out where Fargoth took his money.',
        'reply': "Lost him, did you? Pity. We won't get another chance like that.",
    },
}


def timings():
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / 'read.lua'
        out = Path(tmp) / 'timings'
        config = ROOT / 'scripts/Requiem/balance_config.lua'
        path.write_text('local c=dofile(' + json.dumps(str(config)) + ').fargothLookout\n'
                        'local f=assert(io.open(' + json.dumps(str(out)) + ',"w"))\n'
                        'for k,v in pairs(c) do f:write(k," ",tostring(v),"\\n") end\nf:close()')
        library_runner()(path, True)
        return dict(line.split() for line in out.read_text().splitlines())


def source_data(path):
    scripts, infos, topics, first = {}, {}, {}, {}
    topic = ''
    for row in records(path):
        if row.kind == b'SCPT' and script_id(row) in ('lookoutscript', 'treestumpscript'):
            scripts[script_id(row)] = row
        elif row.kind == b'DIAL':
            topic = topic_id(row).lower()
            if topic in (TOPIC, QUEST):
                topics[topic] = row
        elif row.kind == b'INFO' and topic in topics:
            first.setdefault(topic, info_id(row))
            if info_id(row) in (ACCEPT, ENTRY):
                infos[info_id(row)] = row
    if len(scripts) != 2 or len(infos) != 2 or len(topics) != 2:
        raise ValueError('Missing original Fargoth quest records')
    return scripts, infos, topics, first


def native_source(text):
    return text.strip().replace('\n', '\r\n').encode('cp1251') + b'\r\n'


def build_scripts(originals, cfg, words):
    source = dict(originals['lookoutscript'].fields)['SCTX'].decode('cp1251').replace('\r', '')
    # Retain the native waypoints, sneak transitions, pauses and morning Wander.
    declarations = source[:source.index('if ( walkstate == -1 )')]
    route = source[source.index('elseif ( walkstate == 2 )'):]
    start = route.index('elseif ( walkstate == 12 )')
    end = route.index('elseif ( walkstate == 13 )', start)
    vanilla_deposit = route[start:end]
    loot = [line.strip() for line in vanilla_deposit.splitlines()
            if '->additem' in line.lower() or '->removeitem' in line.lower()
            or 'if ( getjournalindex' in line.lower() or 'if ( fargoth->getitemcount' in line.lower()]
    if len(loot) != 6 or 'ring_keley' not in loot[-1]:
        raise ValueError('Unrecognized original Fargoth loot transfer')
    loot = '\n'.join('        ' + line for line in loot + ['endif', 'endif'])
    return_leg = next(line for line in vanilla_deposit.splitlines() if '->AiTravel' in line)
    route = route[:start] + '''elseif ( walkstate == 12 )
    set reqFgWatch.atStump to 1
    set timer to timer + GetSecondsPassed
    if ( timer > @depositSeconds@ )
        set reqFgWatch.atStump to 0
        set reqFgWatch.depositReady to 2
        set fargothwalk to 2
        Fargoth->ForceSneak
''' + return_leg + '''
        set walkstate to 13
    endif

''' + route[end:]
    route = route.replace('@depositSeconds@', cfg['depositSeconds'])
    route = route.replace('set walkstate to -1', 'set reqFgWatch.outing to 0\n\tset walkstate to -1')
    gate = '''if ( walkstate == -1 )
    return
endif
if ( ScriptRunning reqFgWatch == 0 )
    if ( walkstate > 0 )
        Fargoth->ClearForceSneak
        Fargoth->AiWander 512 0 0 60 30 10 0 0 0
        set walkstate to -1
    endif
    return
endif
if ( reqFgWatch.outing == 0 )
    if ( walkstate > 0 )
        Fargoth->ClearForceSneak
        Fargoth->AiWander 512 0 0 60 30 10 0 0 0
        set walkstate to -1
    endif
    return
endif
if ( MenuMode == 1 )
    return
endif
if ( walkstate == 0 )
    set fargothwalk to 1
    set walkstate to 2
'''
    lookout = source_with_text(originals['lookoutscript'], native_source(declarations + gate + route))
    # Opening the container is ordinary loot access. Only witnessing the actual
    # deposit now earns stage 40 (and thus the original gold hand-in dialogue).
    stump = source_with_text(originals['treestumpscript'], native_source(
        'Begin treestumpScript\nshort setonce\nif ( OnActivate == 1 )\n    Activate\nendif\nEnd'))
    source = (ROOT / 'tools/native_scripts/reqFgWatch.mwscript').read_text()
    values = dict(cfg, **words, deposit=loot)
    source = re.sub(r'@(\w+)@', lambda match: values[match[1]], source)
    # OpenMW compiles source. Also describe the actual local-variable layout.
    shorts = re.findall(r'^short (\w+)$', source, re.M)
    floats = re.findall(r'^float (\w+)$', source, re.M)
    names = b''.join(z(n) for n in shorts + floats)
    header = struct.pack('<32sIIIII', b'reqFgWatch', len(shorts), 0, len(floats), 0, len(names))
    watch = Record(b'SCPT', sub('SCHD', header) + sub('SCVR', names) +
                   sub('SCDT', b'') + sub('SCTX', native_source(source)))
    return {script_id(r): r for r in (lookout, stump, watch)}


def rewrite_info(row, words, cutoff, late=False):
    accepted = info_id(row) == ACCEPT
    fields = []
    source_fields = iter(row.fields)
    for tag, value in source_fields:
        if accepted and tag == 'SCVR' and value.rstrip(b'\0') in (b'12fX3GameHour', b'12fX4GameHour'):
            # Rebuild only our time condition, after the original Choice filter.
            if next(source_fields)[0] != 'FLTV':
                raise ValueError('Missing GameHour filter value')
            continue
        if late and tag == 'INAM':
            value = z(ACCEPT_LATE)
        elif late and tag == 'NNAM':
            value = z(ACCEPT)
        elif tag == 'NAME':
            key = ('acceptLate' if late else 'accept') if accepted else 'entry'
            value = z(words[key])
        elif accepted and tag == 'BNAM':
            result = value.rstrip(b'\0').decode('cp1251')
            match = re.search(r'(?i)journal\s+"?ms_lookout"?\s+20\b', result)
            if not match:
                raise ValueError('Unexpected quest acceptance result')
            if late:
                result = result[:match.end()-2] + '21' + result[match.end():]
            if 'startscript reqfgwatch' not in result.lower():
                result = result.rstrip() + '\r\nStartScript reqFgWatch'
            # The Russian master uses a Russian topic ID. Keep it available
            # in English without displaying Cyrillic inside the spoken line.
            if '@Сейда Нин#' not in words['accept'] and 'addtopic' not in result.lower():
                result += '\r\nAddTopic "Сейда Нин"'
            value = z(result)
            fields.extend([sub('SCVR', z('12fX3GameHour' if late else '12fX4GameHour')),
                           sub('FLTV', struct.pack('<f', cutoff))])
        fields.append(sub(tag, value))
    return Record(row.kind, b''.join(fields), row.unknown, row.flags)


def patch(path, sources, cfg, words):
    originals, infos, topics, first = sources
    scripts = build_scripts(originals, cfg, words)
    cutoff = float(cfg['departureHour']) - float(cfg['noticeHours'])
    authored = {QUEST: {ENTRY: rewrite_info(infos[ENTRY], words, cutoff),
                        ENTRY_LATE: response(ENTRY_LATE, words['entryLate'], kind=4, stage=21),
                        MISSED: response(MISSED, words['miss'], kind=4, stage=90, flag='QSTF')},
                TOPIC: {ACCEPT: rewrite_info(infos[ACCEPT], words, cutoff),
                        ACCEPT_LATE: rewrite_info(infos[ACCEPT], words, cutoff, late=True),
                        REPLY: response(REPLY, words['reply'], speaker='hrisskar flat-foot',
                                        filters=[('4JX0MS_Lookout', 90)], next_id=first[TOPIC])}}
    original = list(records(path))
    rows = []
    topic = ''
    for row in original[1:]:
        if row.kind == b'DIAL':
            topic = topic_id(row).lower()
        elif row.kind == b'INFO' and topic in authored and info_id(row) in authored[topic]:
            rid = info_id(row)
            new = authored[topic].pop(rid)
            row = rewrite_info(row, words, cutoff) if rid in (ACCEPT, ENTRY) else new
        elif row.kind == b'SCPT' and script_id(row) in scripts:
            row = scripts.pop(script_id(row))
        rows.append(row)
    rows.extend(scripts.values())
    for topic, missing in authored.items():
        if missing:
            pos = next((i for i, row in enumerate(rows) if row.kind == b'DIAL'
                        and topic_id(row).lower() == topic), None)
            if pos is None:
                rows.extend([topics[topic], *missing.values()])
            else:
                end = pos + 1
                while end < len(rows) and rows[end].kind == b'INFO':
                    end += 1
                rows[end:end] = missing.values()
    return header_count(original[0], len(rows)).raw + b''.join(r.raw for r in rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--source', type=Path, default=DEFAULT_SOURCE)
    args = parser.parse_args()
    sources, cfg = source_data(args.source), timings()
    for name in ADDONS:
        path = ROOT / name
        before = path.read_bytes()
        result = patch(path, sources, cfg, TEXT['en' if '_EN.' in name else 'ru'])
        if result != before:
            if args.check or path.read_bytes() != before:
                raise SystemExit(f'Stale or concurrently edited addon: {name}')
            path.write_bytes(result)
    print('Fargoth lookout records verified in all three addons.')


if __name__ == '__main__':
    main()
