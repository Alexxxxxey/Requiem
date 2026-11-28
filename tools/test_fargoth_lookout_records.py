"""Check both real acceptance choices and the one-shot deposit in each shipping addon."""
import struct
from build_fargoth_lookout import (ACCEPT, ACCEPT_LATE, ADDONS, DEFAULT_SOURCE, ENTRY,
                                   ENTRY_LATE, MISSED, QUEST, REPLY, ROOT, TEXT, TOPIC,
                                   info_id, records, script_id, source_data, timings, topic_id)


def conditions(row):
    fields = row.fields
    return [(value.rstrip(b'\0').decode(), fields[i+1][0], fields[i+1][1])
            for i, (tag, value) in enumerate(fields) if tag == 'SCVR']


def main():
    cfg = timings()
    cutoff = float(cfg['departureHour']) - float(cfg['noticeHours'])
    originals, source_infos, _, _ = source_data(DEFAULT_SOURCE)
    vanilla = dict(originals['lookoutscript'].fields)['SCTX'].lower()
    for name in ADDONS:
        words = TEXT['en' if '_EN.' in name else 'ru']
        groups, scripts = {}, {}
        topic = ''
        for row in records(ROOT / name):
            if row.kind == b'DIAL':
                topic = topic_id(row).lower()
                if topic in (QUEST, TOPIC):
                    assert topic not in groups
                    groups[topic] = {}
            elif row.kind == b'INFO' and topic in groups:
                rid = info_id(row)
                assert rid not in groups[topic]
                groups[topic][rid] = row
            elif row.kind == b'SCPT':
                scripts[script_id(row)] = dict(row.fields)['SCTX'].lower()
        for rid, stage, op, key in ((ACCEPT,20,'4','accept'), (ACCEPT_LATE,21,'3','acceptLate')):
            row = groups[TOPIC][rid]
            fields = dict(row.fields)
            expected = conditions(source_infos[ACCEPT]) + [('12fX'+op+'GameHour', 'FLTV', struct.pack('<f', cutoff))]
            assert conditions(row) == expected
            assert fields['ONAM'].rstrip(b'\0') == b'hrisskar flat-foot'
            assert fields['NAME'].rstrip(b'\0').decode('cp1251') == words[key]
            result = fields['BNAM'].rstrip(b'\0').decode('cp1251').lower().replace('"', '').splitlines()
            expected_result = [f'journal ms_lookout {stage}', 'startscript reqfgwatch']
            if '_EN.' in name:
                expected_result.append('addtopic сейда нин')
            assert result == expected_result
        for rid, stage in ((ENTRY,20), (ENTRY_LATE,21), (MISSED,90)):
            fields = dict(groups[QUEST][rid].fields)
            assert struct.unpack_from('<i',fields['DATA'],4)[0] == stage
            assert ('QSTF' in fields) == (stage == 90)
        assert conditions(groups[TOPIC][REPLY])[0][2] == struct.pack('<i',90)
        route, watch = scripts['lookoutscript'], scripts['reqfgwatch']
        # Native Wait only wakes for departure. No second quest choice can
        # hold the hours menu open while Fargoth is walking.
        assert watch.count(b'wakeuppc') == 1 and watch.count(b'messagebox') == 1
        assert b'getbuttonpressed' not in watch
        assert [line.strip() for line in route.splitlines() if b'->aitravel' in line] == [
            line.strip() for line in vanilla.splitlines() if b'->aitravel' in line]
        for line in (b'"flora_treestump_unique"->additem "gold_001" 300',
                     b'"flora_treestump_unique"->additem "pick_journeyman_01" 1',
                     b'if ( getjournalindex "ms_fargothring" == 100 )',
                     b'if ( fargoth->getitemcount "ring_keley" > 0 )',
                     b'"flora_treestump_unique"->additem "ring_keley" 1', b'fargoth->removeitem "ring_keley" 1'):
            assert line in vanilla and watch.count(line) == 1 and line not in route
        assert b'journal' not in scripts['treestumpscript']
    print('PASS all three native lookout variants, acceptance time filters, journal and single loot owner')


if __name__ == '__main__':
    main()
