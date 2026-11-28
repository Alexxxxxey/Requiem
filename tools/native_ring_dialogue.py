"""Requiem-owned INFO text overrides for reviewed equipment descriptions."""
import json
from pathlib import Path
from build_ingredient_harvest_patch import Record, records, sub

SPECS = {
    '5211249121351425077': ('nuccius', 'nuccius'),
    '5054101151312129195': ('nuccius', 'nuccius'),
    '13183303663232616895': ('equity', 'equity'),
    '258030180245451464': ('blackjinx', 'blackjinx'),
}
TOPICS = {'nuccius': ('Водуниус Нуцциус', 'Vodunius Nuccius'),
          'equity': ('Кольцо Справедливости', 'Ring of Equity'),
          'blackjinx': ('Черное Зло', 'Black Jinx')}
NUCCIUS_OLD = (
    'Проблема в том, что оно сосет кровь прямо из тебя, каждый раз когда ты его используешь.',
    'Проблема в том, что оно сосет кровь прямо из тебя, каждый раз, когда ты его используешь.',
)
NUCCIUS_NEW = 'Но пока ты носишь кольцо, запас сил восстанавливается медленнее. Такова цена его чар.'
EQUITY_OLD = 'Но во время боя его можно использовать только один или два раза.'
EQUITY_NEW = 'Оно защищает от магии постоянно, пока вы его носите.'
BLACKJINX_OLD = ('Это @кольцо# может вселять страх в других. Я знаю пару заклинаний, '
                 'которые не так сильны, как это @кольцо#, но все же могут быть полезны.')
BLACKJINX_NEW = ('Пока вы носите это @кольцо#, заклинания Иллюзии и Мистицизма требуют меньше магии. '
                 'Я также знаю пару полезных заклинаний, понижающих боевой дух противника.')
EN_NUCCIUS = (
    '@Unhappy# here? Yes, indeed. If I had 100 drakes, I would be on the next ship to Narsis. '
    'I came here to make my fortune, and all I have is this cursed @ring#. Listen. '
    'Would you give me 100 drakes for it? The @ring# itself is worth more, but it has @cursed enchantments#, '
    'and nobody wants to buy it. Its @fine enchantments# help you run faster while you wear it. '
    'The trouble is that your stamina recovers more slowly while the ring is worn.'
)
EN_TEXT = {
    '5211249121351425077': EN_NUCCIUS,
    '5054101151312129195': EN_NUCCIUS + ' Please! You would be doing me a great @favor#.',
    '13183303663232616895': 'I have a @ring# for you. It is yours now. It will help you if you have to fight another wizard. '
        'It protects you against hostile magic for as long as you wear it.',
    '258030180245451464': 'Yes, this is the @ring#. @Mistress Dratha# will be grateful. '
        'While you wear it, Illusion and Mysticism spells cost less Magicka. '
        'I also know a couple of useful spells that demoralize an opponent. If you wish, I can teach you.',
}
EN_CHOICE = {
    '5211249121351425077': 'Choice "Continue" 80',
    '5054101151312129195': 'Choice "Here are 100 drakes. Give me the ring." 1 "Not interested." 3',
    '258030180245451464': 'Choice "Yes, teach me the spells." 3 "Never mind." 4',
}

SLAVE_BRACER_INFO = '3021613648919731009'
SLAVE_BRACER_TOPIC = 'Мудрость Морроувинда'
SLAVE_BRACER_SOURCE_TEXT = (
    "@Рабство# защищено @законом в Морроувинде#. Во всех остальных провинциях @Империи# @рабство# незаконно. "
    "Но некоторые @Данмеры# все еще защищают свое 'древнее право' иметь @рабов#. "
    "В @Морроувинде# на @рабов# надевают заколдованные кандалы, которые отнимают у них магическую энергию, "
    "чтобы те не могли использовать @магию# для @побега#. Кандалы снять без ключа невозможно. "
    "Император должен положить этому конец, но @Данмеры# утверждают, что это право гарантируется Договором о Перемирии."
)
SLAVE_BRACER_OLD = ('которые отнимают у них магическую энергию, '
                    'чтобы те не могли использовать @магию# для @побега#')
SLAVE_BRACER_NEW = ('которые накладывают Безмолвие, не позволяя им произносить заклинания '
                    'и использовать @магию# для @побега#, пока кандалы надеты')
SLAVE_BRACER_EN = (
    '@Slavery# is protected under @Morrowind law#. In every other province of the @Empire#, @slavery# is illegal. '
    "But some @Dark Elves# still defend their 'ancient right' to own @slaves#. "
    'In @Morrowind#, @slaves# are fitted with enchanted shackles that impose Silence, preventing them from '
    'casting spells and using @magic# to @escape# while the shackles are worn. '
    'The shackles cannot be removed without a key. The Emperor should put an end to this, but the @Dark Elves# '
    'claim that this right is guaranteed by the Armistice.'
)

def read_apparel_name_dialogue_specs():
    """Authored visible text only; raw topics and result logic remain native."""
    data = json.loads(Path(__file__).with_name('apparel_name_dialogue.json').read_text())
    result = {}
    for row in data['rows']:
        rid = row['id']
        if not rid.isascii() or not rid.isdecimal() or rid in result or rid in SPECS:
            raise ValueError('Invalid/duplicate apparel name INFO: '+rid)
        if row['source'] not in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
            raise ValueError('Unexpected apparel dialogue master')
        for field in ('topic', 'speaker', 'originalRu', 'ru', 'en'):
            value = row[field]
            if not isinstance(value, str) or '\0' in value or (not value and field != 'speaker'):
                raise ValueError('Invalid apparel dialogue '+field)
            value.encode('cp1251')
        if row['originalRu'] == row['ru']:
            raise ValueError('Unchanged apparel name response: '+rid)
        result[rid] = row
    if len(result) != 21:
        raise ValueError('Expected exact21 apparel name responses')
    return result

APPAREL_NAME_SPECS = read_apparel_name_dialogue_specs()

def info_id(record):
    if record.kind != b'INFO': return None
    values = [v for t,v in record.fields if t == 'INAM']
    if len(values) != 1: raise ValueError('Expected one native INFO identity')
    return values[0].rstrip(b'\0').decode('ascii')

def topic_id(record):
    if record.kind != b'DIAL': return None
    return dict(record.fields)['NAME'].rstrip(b'\0').decode('cp1251')

def read_slave_bracer_dialogue_source(source):
    """Authenticate the one original Morrowind lore response, including filters."""
    source = Path(source)
    path = (source if source.is_dir() else source.parent) / 'Morrowind.esm'
    current = None; found = None
    for row in records(path):
        if row.kind == b'DIAL': current = row
        if info_id(row) != SLAVE_BRACER_INFO: continue
        if found is not None: raise ValueError('Duplicate Slave Bracer lore INFO')
        if current is None or topic_id(current) != SLAVE_BRACER_TOPIC:
            raise ValueError('Unexpected Slave Bracer lore topic')
        expected_dial = [('NAME', SLAVE_BRACER_TOPIC.encode('cp1251') + b'\0'), ('DATA', b'\0')]
        expected_info = [
            ('INAM', SLAVE_BRACER_INFO.encode('ascii') + b'\0'),
            ('PNAM', b'218317025157419911\0'), ('NNAM', b'7872300952106818731\0'),
            ('DATA', bytes.fromhex('000000001e000000ffffff00')),
            ('NAME', SLAVE_BRACER_SOURCE_TEXT.encode('cp1251')),
            ('SCVR', b'0CsX0nolore'), ('INTV', bytes(4)),
            ('SCVR', b'12sX4Random100'), ('INTV', bytes.fromhex('46000000')),
            ('SCVR', b'2ARX0Dark Elf'), ('INTV', bytes.fromhex('01000000')),
        ]
        if current.fields != expected_dial or current.flags != 0 or current.unknown != 0:
            raise ValueError('Unexpected Slave Bracer lore dialogue header')
        if row.fields != expected_info or row.flags != 0 or row.unknown != 0:
            raise ValueError('Unexpected Slave Bracer lore source text/filters/links')
        found = current, row
    if found is None: raise ValueError('Missing Slave Bracer lore INFO')
    return found

def read_slave_bracer_dialogue_overrides(source, english=False):
    dial, original = read_slave_bracer_dialogue_source(source)
    if SLAVE_BRACER_SOURCE_TEXT.count(SLAVE_BRACER_OLD) != 1:
        raise ValueError('Unexpected Slave Bracer drain clause')
    text = (SLAVE_BRACER_EN if english else
            SLAVE_BRACER_SOURCE_TEXT.replace(SLAVE_BRACER_OLD, SLAVE_BRACER_NEW)).encode('cp1251')
    # Retain source topic identity and every non-text INFO byte, including the
    # original non-NUL-terminated NAME shape and both INFO-list links.
    fields = [(tag, text if tag == 'NAME' else value) for tag, value in original.fields]
    return [(dial, [Record(original.kind, b''.join(sub(tag, value) for tag, value in fields),
                          original.unknown, original.flags)])]

def read_ring_dialogue_sources(source):
    source = Path(source)
    directory = source if source.is_dir() else source.parent
    found, dials = {}, {}
    for name in ('Morrowind.esm','Tribunal.esm','Bloodmoon.esm'):
        path = directory/name
        if not path.is_file(): continue
        current = None; seen = set()
        for row in records(path):
            if row.kind == b'DIAL': current = row
            rid = info_id(row)
            if rid not in SPECS: continue
            if rid in seen: raise ValueError('Duplicate reviewed ring INFO: '+rid)
            seen.add(rid)
            key = SPECS[rid][1]
            if current is None or topic_id(current).lower() != TOPICS[key][0].lower():
                raise ValueError('Unexpected reviewed INFO dialogue group: '+rid)
            if row.flags & 0x20 or any(t == 'DELE' for t,_ in row.fields):
                raise ValueError('Deleted reviewed ring INFO: '+rid)
            found[rid] = row; dials[key] = current
    if set(found) != set(SPECS): raise ValueError('Missing reviewed ring dialogue sources')
    return dials, found

def read_apparel_name_dialogue_sources(source):
    source = Path(source)
    directory = source if source.is_dir() else source.parent
    found, dials, provenance = {}, {}, {}
    for name in ('Morrowind.esm', 'Tribunal.esm', 'Bloodmoon.esm'):
        path = directory/name
        if not path.is_file(): continue
        current = None; seen = set()
        for row in records(path):
            if row.kind == b'DIAL': current = row
            rid = info_id(row)
            if rid not in APPAREL_NAME_SPECS: continue
            spec = APPAREL_NAME_SPECS[rid]
            if rid in seen: raise ValueError('Duplicate apparel name INFO: '+rid)
            seen.add(rid)
            if current is None or topic_id(current).lower() != spec['topic'].lower():
                raise ValueError('Unexpected apparel name dialogue group: '+rid)
            if row.flags & 0x20 or any(t == 'DELE' for t,_ in row.fields):
                raise ValueError('Deleted apparel name INFO: '+rid)
            found[rid] = row; dials[spec['topic']] = current; provenance[rid] = name
    if set(found) != set(APPAREL_NAME_SPECS):
        raise ValueError('Missing apparel name dialogue sources')
    for rid,row in found.items():
        spec = APPAREL_NAME_SPECS[rid]
        values = [v for t,v in row.fields if t == 'NAME']
        speaker = dict(row.fields).get('ONAM', b'').rstrip(b'\0').decode('cp1251')
        if len(values) != 1 or values[0].rstrip(b'\0').decode('cp1251') != spec['originalRu']:
            raise ValueError('Unexpected source apparel name response: '+rid)
        if speaker != spec['speaker'] or provenance[rid] != spec['source']:
            raise ValueError('Unexpected source apparel speaker/master: '+rid)
    return dials, found

def read_apparel_name_dialogue_overrides(source, english=False):
    dials, originals = read_apparel_name_dialogue_sources(source)
    changed = {}
    for rid,row in originals.items():
        text = APPAREL_NAME_SPECS[rid]['en' if english else 'ru'].encode('cp1251')+b'\0'
        fields = [(t, text if t == 'NAME' else v) for t,v in row.fields]
        changed[rid] = Record(row.kind, b''.join(sub(t,v) for t,v in fields), row.unknown, row.flags)
    # Source topic identities remain intact, including in the English variant.
    return [(dial, [changed[rid] for rid,spec in APPAREL_NAME_SPECS.items()
                    if spec['topic'] == topic]) for topic,dial in dials.items()]

def read_ring_dialogue_overrides(source, english=False, include_apparel=False, include_slave_bracers=False):
    dials, originals = read_ring_dialogue_sources(source)
    changed = {}
    for rid,row in originals.items():
        values = [v for t,v in row.fields if t == 'NAME']
        if len(values) != 1: raise ValueError('Expected one reviewed response text')
        old = values[0].rstrip(b'\0').decode('cp1251')
        key = SPECS[rid][1]
        if key == 'nuccius':
            matches = [s for s in NUCCIUS_OLD if s in old]
            if len(matches) != 1: raise ValueError('Unexpected Nuccius curse description')
            new = old.replace(matches[0], NUCCIUS_NEW)
            if dict(row.fields).get('ONAM',b'').rstrip(b'\0').lower() != b'vodunius nuccius':
                raise ValueError('Unexpected Nuccius speaker')
        elif key == 'equity':
            if EQUITY_OLD not in old: raise ValueError('Unexpected Equity use description')
            new = old.replace(EQUITY_OLD, EQUITY_NEW)
            if dict(row.fields).get('ONAM',b'').rstrip(b'\0').lower() != b'edd theman':
                raise ValueError('Unexpected Equity speaker')
        elif key == 'blackjinx':
            if BLACKJINX_OLD not in old: raise ValueError('Unexpected Black Jinx description')
            new = old.replace(BLACKJINX_OLD, BLACKJINX_NEW)
            if dict(row.fields).get('ONAM',b'').rstrip(b'\0').lower() != b'raven omayn':
                raise ValueError('Unexpected Black Jinx speaker')
        if english: new = EN_TEXT[rid]
        fields=[]
        for tag,value in row.fields:
            if tag == 'NAME': value = new.encode('cp1251')+b'\0'
            elif tag == 'BNAM' and english and rid in EN_CHOICE:
                # Translate captions only. The choices/control IDs are source authority.
                import re
                original=value.rstrip(b'\0').decode('cp1251')
                rewritten=re.sub(r'(?m)^Choice [^\r\n]*',lambda _:EN_CHOICE[rid],original)
                if re.sub(r'"[^"]*"','"CAPTION"',original) != re.sub(r'"[^"]*"','"CAPTION"',rewritten):
                    raise ValueError('Unexpected reviewed Choice logic')
                value=rewritten.encode('cp1251')
            fields.append((tag,value))
        changed[rid]=Record(row.kind,b''.join(sub(t,v) for t,v in fields),row.unknown,row.flags)
    groups=[]
    for key in ('nuccius','equity','blackjinx'):
        dial=dials[key]
        if english:
            dial=Record(dial.kind,b''.join(sub(t,TOPICS[key][1].encode('ascii')+b'\0' if t=='NAME' else v)
                                          for t,v in dial.fields),dial.unknown,dial.flags)
        groups.append((dial,[changed[rid] for rid in SPECS if SPECS[rid][1]==key]))
    if include_apparel:
        groups.extend(read_apparel_name_dialogue_overrides(source, english))
    if include_slave_bracers:
        groups.extend(read_slave_bracer_dialogue_overrides(source, english))
    return groups

def build_dialogue_overrides(original_records, groups):
    targets={}; expected={}
    ring=set(SPECS); apparel=set(APPAREL_NAME_SPECS); slave={SLAVE_BRACER_INFO}
    allowed=ring|apparel|slave
    for dial,rows in groups:
        if dial.kind != b'DIAL': raise ValueError('Expected reviewed dialogue header')
        for row in rows:
            rid=info_id(row)
            if rid not in allowed or rid in targets: raise ValueError('Unexpected/duplicate reviewed INFO')
            if rid in APPAREL_NAME_SPECS and topic_id(dial).lower()!=APPAREL_NAME_SPECS[rid]['topic'].lower():
                raise ValueError('Unexpected apparel name target group: '+rid)
            if rid == SLAVE_BRACER_INFO and topic_id(dial) != SLAVE_BRACER_TOPIC:
                raise ValueError('Unexpected Slave Bracer lore target group')
            targets[rid]=row;expected[rid]=topic_id(dial).lower()
    if set(targets) not in (ring, ring|apparel, ring|slave, allowed):
        raise ValueError('Invalid reviewed dialogue scope')
    found=set();result=[];topic=None
    for row in original_records:
        if row.kind==b'DIAL':topic=topic_id(row).lower()
        rid=info_id(row)
        if rid in targets:
            if rid in found or topic!=expected[rid]:raise ValueError('Duplicate/misgrouped reviewed ring INFO: '+rid)
            found.add(rid)
            if rid in APPAREL_NAME_SPECS or rid == SLAVE_BRACER_INFO:
                # An existing Requiem override is authority for its filters,
                # disposition, journal index and scripts. Merge display text only.
                text=dict(targets[rid].fields)['NAME']
                if len([v for t,v in row.fields if t=='NAME'])!=1:
                    raise ValueError('Expected one existing apparel response text')
                if row.flags&0x20 or any(t=='DELE' for t,_ in row.fields):
                    raise ValueError('Deleted existing apparel name INFO: '+rid)
                row=Record(row.kind,b''.join(sub(t,text if t=='NAME' else v) for t,v in row.fields),row.unknown,row.flags)
            else: row=targets[rid]
        result.append(row)
    for dial,rows in groups:
        missing=[row for row in rows if info_id(row) not in found]
        if missing:result.extend([dial]+missing)
    return result
