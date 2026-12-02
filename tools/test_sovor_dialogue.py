"""Regression for the two localized Nerano Manor topic overrides."""
from pathlib import Path
import struct

from build_ingredient_harvest_patch import records
from native_ring_dialogue import info_id, topic_id
from sovor_dialogue import KEY_HELD, OFFER, PREFIX, TOPICS

ROOT = Path(__file__).resolve().parents[1]


def check_language(language):
    rows = {}
    topic = None
    for row in records(ROOT / f'Requiem_{language.upper()}.omwaddon'):
        if row.kind == b'DIAL':
            topic = topic_id(row)
        elif row.kind == b'INFO' and topic == TOPICS[language]:
            rid = info_id(row)
            assert rid not in rows
            rows[rid] = row
    assert set(rows) == {KEY_HELD, OFFER, *(PREFIX+s for s in ('po','pn','bo','bn','lv','gt'))}
    for rid, row in rows.items():
        fields = dict(row.fields)
        assert fields['ONAM'].rstrip(b'\0') == b'sovor trandel'
        assert struct.unpack_from('<i', fields['DATA'], 4)[0] == 0
        rules = [v.rstrip(b'\0')[1:].decode('ascii') for k,v in row.fields if k == 'SCVR']
        values = [struct.unpack('<i',v)[0] for k,v in row.fields if k == 'INTV']
        conditions = list(zip(rules, values, strict=True))
        script = fields.get('BNAM', b'').rstrip(b'\0').decode('cp1251').splitlines()
        if rid == KEY_HELD:
            assert conditions == [('5IX2key_neranomanor',0), ('4JX4TG_ManorKey',50)] and not script
            continue
        if rid == OFFER:
            assert conditions == [('4JX4TG_ManorKey',10)] and not script
            assert fields['NNAM'].rstrip(b'\0').decode() == PREFIX+'po'
            continue
        suffix = rid[-2:]
        active = [('4JX3TG_ManorKey',10), ('4JX4TG_ManorKey',50), ('5IX0key_neranomanor',0)]
        resets = [f'Set req_soc_{name} To 0' for name in ('persuade','bribe','intimidate','context')]
        assert script[:4] == resets
        if suffix == 'gt':
            assert conditions == active
            assert script[4:] == ['Set req_soc_context To 1771', {
                'ru':'Choice "[Убедить]" 91 "[Подкупить]" 92 "[Уйти]" 94',
                'en':'Choice "[Persuade]" 91 "[Bribe]" 92 "[Leave]" 94',
            }[language]]
            continue
        active.append(('2sX0req_soc_context',1771))
        choice = {'p':91, 'b':92, 'l':94}[suffix[0]]
        active.append(('1500', choice))
        if suffix != 'lv':
            method = 'persuade' if choice == 91 else 'bribe'
            active.append(('2sX0req_soc_'+method, int(suffix[1]=='o')))
        assert conditions == active
        assert script[4:] == (['RemoveItem key_neranomanor 1', 'Player->AddItem key_neranomanor 1',
                               'Journal TG_ManorKey 50'] if suffix in ('po','bo') else [])
        assert fields['NAME'].rstrip(b'\0')


def test_sovor_dialogue():
    for lang in TOPICS:
        check_language(lang)


if __name__ == '__main__':
    test_sovor_dialogue()
    print('PASS: RU/EN native Sovor INFOs, stage and item guards, menu, both outcomes and key transfer')
