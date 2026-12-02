#!/usr/bin/env python3
from __future__ import annotations

import argparse
import csv
import json
import struct
import shutil
from collections import Counter
from pathlib import Path

import sovor_dialogue

ROOT = Path(__file__).resolve().parents[1]

# ESM3 helpers ---------------------------------------------------------------
def enc_text(s: str, encoding: str) -> bytes:
    # The audit came from the user's localized ESM3 load order, so its strings
    # should already be representable in the matching legacy code page.
    return str(s or '').encode(encoding)

def ztext(s: str, encoding: str) -> bytes:
    return enc_text(s, encoding) + b'\0'

def sub(name: str, payload: bytes) -> bytes:
    assert len(name) == 4
    return name.encode('ascii') + struct.pack('<I', len(payload)) + payload

def record(name: str, payload: bytes, flags: int = 0) -> bytes:
    assert len(name) == 4
    return name.encode('ascii') + struct.pack('<III', len(payload), 0, flags) + payload

def dial(topic: str, encoding: str) -> bytes:
    return record('DIAL', sub('NAME', ztext(topic, encoding)) + sub('DATA', b'\x00'))

OP_CHAR = {
    'Equal': '0', 'NotEqual': '1', 'Greater': '2',
    'GreaterEqual': '3', 'Less': '4', 'LessEqual': '5',
}

# OpenMW ESM::DialogueCondition function numbers (API v129 / ESM3).
# 0..73 use the generic "1NN" form. 74+ use special legacy encodings.
FUNC_BY_NAME = {
    'FacReactionLowest': 0, 'FacReactionHighest': 1, 'RankRequirement': 2,
    'Reputation': 3, 'Health_Percent': 4, 'PcReputation': 5, 'PcLevel': 6,
    'PcHealthPercent': 7, 'PcMagicka': 8, 'PcFatigue': 9, 'PcStrength': 10,
    'PcBlock': 11, 'PcArmorer': 12, 'PcMediumArmor': 13, 'PcHeavyArmor': 14,
    'PcBluntWeapon': 15, 'PcLongBlade': 16, 'PcAxe': 17, 'PcSpear': 18,
    'PcAthletics': 19, 'PcEnchant': 20, 'PcDestruction': 21, 'PcAlteration': 22,
    'PcIllusion': 23, 'PcConjuration': 24, 'PcMysticism': 25, 'PcRestoration': 26,
    'PcAlchemy': 27, 'PcUnarmored': 28, 'PcSecurity': 29, 'PcSneak': 30,
    'PcAcrobatics': 31, 'PcLightArmor': 32, 'PcShortBlade': 33,
    'PcMarksman': 34, 'PcMercantile': 35, 'PcSpeechcraft': 36,
    'PcHandToHand': 37, 'PcGender': 38, 'PcExpelled': 39,
    'PcCommonDisease': 40, 'PcBlightDisease': 41, 'PcClothingModifier': 42,
    'PcCrimeLevel': 43, 'SameGender': 44, 'SameRace': 45, 'SameFaction': 46,
    'FactionRankDifference': 47, 'Detected': 48, 'Alarmed': 49, 'Choice': 50,
    'PcIntelligence': 51, 'PcWillpower': 52, 'PcAgility': 53, 'PcSpeed': 54,
    'PcEndurance': 55, 'PcPersonality': 56, 'PcLuck': 57, 'PcCorprus': 58,
    'Weather': 59, 'PcVampire': 60, 'Level': 61, 'Attacked': 62,
    'TalkedToPc': 63, 'PcHealth': 64, 'CreatureTarget': 65, 'FriendHit': 66,
    'Fight': 67, 'Hello': 68, 'Alarm': 69, 'Flee': 70, 'ShouldAttack': 71,
    'Werewolf': 72, 'PcWerewolfKills': 73, 'Global': 74, 'Local': 75,
    'Journal': 76, 'Item': 77, 'Dead': 78, 'NotId': 79, 'NotFaction': 80,
    'NotClass': 81, 'NotRace': 82, 'NotCell': 83, 'NotLocal': 84,
}


def cond_variable(c: dict) -> str:
    name = c.get('typeName')
    if name in ('Global', 'Local', 'NotLocal'):
        return str(c.get('variableName') or '')
    if name == 'NotCell':
        return str(c.get('cellName') or c.get('recordId') or '')
    if name in ('Journal', 'Item', 'Dead', 'NotId', 'NotFaction', 'NotClass', 'NotRace'):
        return str(c.get('recordId') or '')
    return str(c.get('variableName') or c.get('recordId') or '')


def condition_rule(index: int, c: dict, encoding: str) -> bytes:
    name = str(c.get('typeName') or '')
    fn = int(c.get('type') if c.get('type') is not None else FUNC_BY_NAME[name])
    op = OP_CHAR[str(c.get('operatorName'))]
    var = cond_variable(c)
    value = c.get('value', 0)
    if isinstance(value, bool):
        value = int(value)
    is_float = isinstance(value, float) and not float(value).is_integer()

    idx = chr(ord('0') + index)
    if fn == 74:  # Global
        vtype = 'f' if is_float else ('s' if -32768 <= int(value) <= 32767 else 'l')
        prefix = idx + '2' + vtype + 'X'
    elif fn == 75:  # Local
        vtype = 'f' if is_float else ('s' if -32768 <= int(value) <= 32767 else 'l')
        prefix = idx + '3' + vtype + 'X'
    elif fn == 76:
        prefix = idx + '4JX'
    elif fn == 77:
        prefix = idx + '5IX'
    elif fn == 78:
        prefix = idx + '6DX'
    elif fn == 79:
        prefix = idx + '7XX'
    elif fn == 80:
        prefix = idx + '8FX'
    elif fn == 81:
        prefix = idx + '9CX'
    elif fn == 82:
        prefix = idx + 'ARX'
    elif fn == 83:
        prefix = idx + 'BLX'
    elif fn == 84:
        vtype = 'f' if is_float else ('s' if -32768 <= int(value) <= 32767 else 'l')
        prefix = idx + 'C' + vtype + 'X'
    else:
        if not (0 <= fn <= 73):
            raise ValueError(f'Unsupported condition function {fn} ({name})')
        prefix = idx + '1' + f'{fn:02d}'

    out = sub('SCVR', enc_text(prefix + op + var, encoding) + b'\0')
    if is_float:
        out += sub('FLTV', struct.pack('<f', float(value)))
    else:
        out += sub('INTV', struct.pack('<i', int(value)))
    return out


def info(*, info_id: str, prev: str, next_: str, disposition: int, text: str,
         encoding: str, filters: dict, conditions: list[dict], result: str = '') -> bytes:
    rank = filters.get('actorFactionRank')
    gender = filters.get('actorGender')
    pcrank = filters.get('playerFactionRank')
    rank = -1 if rank is None else int(rank)
    if gender is None:
        gender = -1
    elif isinstance(gender, str):
        gender = {'male': 0, 'female': 1}.get(gender.casefold(), -1)
    else:
        gender = int(gender)
    pcrank = -1 if pcrank is None else int(pcrank)

    payload = bytearray()
    payload += sub('INAM', ztext(info_id, 'ascii'))
    payload += sub('PNAM', ztext(prev or '', 'ascii'))
    payload += sub('NNAM', ztext(next_ or '', 'ascii'))
    payload += sub('DATA', struct.pack('<iibbbx', 0, int(disposition), rank, gender, pcrank))

    field_map = [
        ('actorId', 'ONAM'), ('actorRace', 'RNAM'), ('actorClass', 'CNAM'),
        ('actorFaction', 'FNAM'), ('playerCell', 'ANAM'), ('playerFaction', 'DNAM'),
    ]
    for key, subname in field_map:
        value = filters.get(key)
        if value not in (None, ''):
            payload += sub(subname, ztext(str(value), encoding))

    payload += sub('NAME', ztext(text or '', encoding))
    for idx, c in enumerate(conditions):
        payload += condition_rule(idx, c, encoding)
    if result:
        payload += sub('BNAM', ztext(result, encoding))
    return record('INFO', bytes(payload))


def append_records(path: Path, records: list[bytes]) -> None:
    blob = path.read_bytes()
    if blob[:4] != b'TES3' or blob[16:20] != b'HEDR':
        raise RuntimeError(f'{path}: unexpected ESM3 header')
    hedr_size = struct.unpack_from('<I', blob, 20)[0]
    if hedr_size != 300:
        raise RuntimeError(f'{path}: HEDR size {hedr_size}, expected 300')
    count_off = 24 + 296
    old_count = struct.unpack_from('<I', blob, count_off)[0]
    out = bytearray(blob)
    struct.pack_into('<I', out, count_off, old_count + len(records))
    out += b''.join(records)
    path.write_bytes(out)


# Mass generation -----------------------------------------------------------
METHOD_CHOICE = {'persuade': 91, 'bribe': 92, 'intimidate': 93, 'leave': 94}
GLOBALS = {
    'persuade': 'req_soc_persuade',
    'bribe': 'req_soc_bribe',
    'intimidate': 'req_soc_intimidate',
}
RESET_SCRIPT = '\r\n'.join([
    'Set req_soc_persuade To 0',
    'Set req_soc_bribe To 0',
    'Set req_soc_intimidate To 0',
    'Set req_soc_context To 0',
])

RU_TEXT = {
    'gate': 'Собеседник не хочет говорить об этом при нынешнем отношении к вам. Можно попытаться повлиять на его решение.',
    'persuade_label': '[Убедить]',
    'bribe_label': '[Подкупить]',
    'intimidate_label': '[Запугать]',
    'leave_label': '[Уйти]',
    'persuade_fail': 'Ваши доводы не производят впечатления.',
    'bribe_fail': 'Этого недостаточно, чтобы купить согласие.',
    'intimidate_fail': 'Собеседник не поддается угрозам.',
    'leave': 'Вы решаете не давить на собеседника.',
}


def load_relationship_topics(csv_path: Path) -> set[str]:
    out = set()
    with csv_path.open(encoding='utf-8-sig', newline='') as f:
        for row in csv.DictReader(f):
            if row.get('category') == 'relationship_tier':
                out.add(str(row.get('topic_id') or '').casefold())
    return out


def load_overrides(path: Path) -> dict:
    if not path.exists():
        return {'byInfoId': {}, 'byTopic': {}}
    return json.loads(path.read_text(encoding='utf-8'))


def apply_override(entry: dict, override: dict | None) -> dict:
    methods = {'persuade': True, 'bribe': True, 'intimidate': True}
    enabled = True
    if override:
        if 'enabled' in override:
            enabled = bool(override['enabled'])
        for m, v in (override.get('methods') or {}).items():
            if m in methods:
                methods[m] = bool(v)
    return {'enabled': enabled, 'methods': methods}


def lua_quote(s: str) -> str:
    # JSON string syntax is accepted by Lua for the escapes we emit here.
    return json.dumps(str(s), ensure_ascii=False)


def make_compact_source(audit_path: Path, out_path: Path) -> list[dict]:
    raw = json.loads(audit_path.read_text(encoding='utf-8'))
    out = []
    for r in raw['checks']:
        if r.get('kind') != 'topic':
            continue
        t = r['target']
        idx = int(t['index'])
        nxt = ''
        for n in r.get('neighbours') or []:
            if int(n.get('index', -999)) == idx + 1:
                nxt = str(n.get('id') or '')
                break
        out.append({
            'dialogueId': r.get('dialogueId'),
            'dialogueName': r.get('dialogueName'),
            'nextInfoId': nxt,
            'target': {
                'id': t.get('id'),
                'disposition': t.get('disposition'),
                'filters': t.get('filters') or {},
                'conditions': t.get('conditions') or [],
                'text': t.get('text') or '',
                'resultScript': t.get('resultScript') or '',
            },
        })
    out_path.write_text(json.dumps({'schema': 1, 'topics': out}, ensure_ascii=False, indent=2), encoding='utf-8')
    return out


def generate(root: Path, source_path: Path, classification_path: Path, overrides_path: Path, lang: str, base_addon: Path | None = None) -> dict:
    if lang != 'ru':
        raise RuntimeError('v0.91 mass generator currently requires a matching-language audit; only RU source is bundled in this build')
    encoding = 'cp1251'
    if base_addon is not None:
        shutil.copy2(base_addon, root / 'Requiem_RU.omwaddon')
    source = json.loads(source_path.read_text(encoding='utf-8'))['topics']
    relationship_topics = load_relationship_topics(classification_path)
    overrides = load_overrides(overrides_path)
    by_info = overrides.get('byInfoId') or {}
    by_topic = overrides.get('byTopic') or {}

    generated_records: list[bytes] = []
    barriers = []
    skipped_relationship = 0
    skipped_override = 0
    categories = Counter()

    # Topic category lookup is used only for diagnostics/runtime logging.
    cat_by_topic = {}
    with classification_path.open(encoding='utf-8-sig', newline='') as f:
        for row in csv.DictReader(f):
            cat_by_topic[str(row.get('topic_id') or '').casefold()] = str(row.get('category') or '')

    ordinal = 0
    for entry in source:
        topic_id = str(entry.get('dialogueId') or '')
        topic_name = str(entry.get('dialogueName') or topic_id)
        topic_key = topic_id.casefold()
        target = entry['target']
        source_info_id = str(target['id'])

        # Relationship tiers stay vanilla as a whole topic, including their D30
        # entries: Speechcraft should not turn friendship rewards/tone into gates.
        if topic_key in relationship_topics:
            skipped_relationship += 1
            continue

        merged = {}
        if topic_key in by_topic:
            merged.update(by_topic[topic_key])
        if source_info_id in by_info:
            # Info override wins over topic override, including nested methods.
            info_ov = by_info[source_info_id]
            if 'enabled' in info_ov:
                merged['enabled'] = info_ov['enabled']
            methods = dict((merged.get('methods') or {}))
            methods.update(info_ov.get('methods') or {})
            if methods:
                merged['methods'] = methods
        policy = apply_override(entry, merged)
        if not policy['enabled']:
            skipped_override += 1
            continue

        ordinal += 1
        # Reserve the retired held-key check's ordinal to keep all later INFO IDs stable.
        if source_info_id == sovor_dialogue.KEY_HELD:
            skipped_override += 1
            continue
        context = ordinal
        base = f'rq91{ordinal:05d}'
        ids = {
            'persuade_ok': base + 'po', 'persuade_no': base + 'pn',
            'bribe_ok': base + 'bo', 'bribe_no': base + 'bn',
            'intimidate_ok': base + 'io', 'intimidate_no': base + 'in',
            'leave': base + 'lv', 'gate': base + 'gt',
        }
        methods = policy['methods']
        category = cat_by_topic.get(topic_key, 'generic') if int(target['disposition']) > 30 else 'generic_disposition'
        categories[category] += 1

        barriers.append({
            'key': f'b{ordinal:05d}',
            'context': context,
            'topic': topic_name,
            'sourceInfoId': source_info_id,
            'requiredDisposition': int(target['disposition']),
            'gateInfoId': ids['gate'],
            'category': category,
            'methods': methods,
            'success': {m: ids[m + '_ok'] for m in ('persuade','bribe','intimidate') if methods[m]},
        })

        if source_info_id == sovor_dialogue.OFFER:
            assert ids['gate'] == sovor_dialogue.PREFIX + 'gt' and not methods['intimidate']
            generated_records.extend(row.raw for row in sovor_dialogue.dialogue(lang, RESET_SCRIPT))
            continue

        generated_records.append(dial(topic_name, encoding))

        # Original conditions are copied literally. For response branches we
        # deliberately remove the original Choice condition: the gate itself
        # already proved that context, then stores a unique req_soc_context before
        # opening our nested Choice menu.
        gate_conditions = list(target.get('conditions') or [])
        branch_base_conditions = [c for c in gate_conditions if c.get('typeName') != 'Choice']
        filters = dict(target.get('filters') or {})
        original_script = str(target.get('resultScript') or '')
        original_text = str(target.get('text') or '')

        entries = []
        for method in ('persuade', 'bribe', 'intimidate'):
            if methods[method]:
                entries.append((ids[method + '_ok'], method, True))
                entries.append((ids[method + '_no'], method, False))
        entries.append((ids['leave'], 'leave', None))
        entries.append((ids['gate'], 'gate', None))

        ordered_ids = [x[0] for x in entries]
        prev = source_info_id
        for i, (iid, method, outcome) in enumerate(entries):
            next_id = ordered_ids[i + 1] if i + 1 < len(ordered_ids) else str(entry.get('nextInfoId') or '')
            conds = []
            result = ''
            text = ''
            if method == 'gate':
                conds = list(gate_conditions)
                labels = []
                if methods['persuade']:
                    labels += [lua_quote(RU_TEXT['persuade_label']), str(METHOD_CHOICE['persuade'])]
                if methods['bribe']:
                    labels += [lua_quote(RU_TEXT['bribe_label']), str(METHOD_CHOICE['bribe'])]
                if methods['intimidate']:
                    labels += [lua_quote(RU_TEXT['intimidate_label']), str(METHOD_CHOICE['intimidate'])]
                labels += [lua_quote(RU_TEXT['leave_label']), str(METHOD_CHOICE['leave'])]
                # MWScript wants regular quotes, JSON emits compatible quoted strings.
                result = '\r\n'.join([
                    'Set req_soc_persuade To 0',
                    'Set req_soc_bribe To 0',
                    'Set req_soc_intimidate To 0',
                    f'Set req_soc_context To {context}',
                    'Choice ' + ' '.join(labels),
                ])
                text = RU_TEXT['gate']
            else:
                conds = list(branch_base_conditions)
                conds.append({'type': 74, 'typeName': 'Global', 'operatorName': 'Equal', 'value': context, 'variableName': 'req_soc_context'})
                if method == 'leave':
                    conds.append({'type': 50, 'typeName': 'Choice', 'operatorName': 'Equal', 'value': METHOD_CHOICE['leave']})
                    text = RU_TEXT['leave']
                    result = RESET_SCRIPT
                else:
                    conds.append({'type': 50, 'typeName': 'Choice', 'operatorName': 'Equal', 'value': METHOD_CHOICE[method]})
                    conds.append({'type': 74, 'typeName': 'Global', 'operatorName': 'Equal', 'value': 1 if outcome else 0, 'variableName': GLOBALS[method]})
                    if outcome:
                        text = original_text
                        # Reset bridge state first; original Bethesda result script
                        # remains byte-for-byte text after it.
                        result = RESET_SCRIPT + (('\r\n' + original_script) if original_script else '')
                    else:
                        text = RU_TEXT[method + '_fail']
                        result = RESET_SCRIPT

            generated_records.append(info(
                info_id=iid, prev=prev, next_=next_id, disposition=0,
                text=text, encoding=encoding, filters=filters,
                conditions=conds, result=result,
            ))
            prev = iid

    addon = root / 'Requiem_RU.omwaddon'
    append_records(addon, generated_records)

    # Generated runtime lookup. Keep source info/topic metadata for field debugging.
    out_lua = root / 'scripts/Requiem/speechcraft_mass_data.lua'
    lines = [
        '-- Morrowind Requiem v0.91 MASS SPEECHCRAFT',
        '-- AUTO-GENERATED. Edit speechcraft_mass_overrides.json and rerun the generator.',
        'local barriers = {',
    ]
    for b in barriers:
        methods = ', '.join(f'{m} = {str(v).lower()}' for m,v in b['methods'].items())
        succ = ', '.join(f'{m} = {lua_quote(v)}' for m,v in b['success'].items())
        lines += [
            f'    [{lua_quote(b["gateInfoId"].lower())}] = {{',
            f'        key = {lua_quote(b["key"])}, context = {b["context"]},',
            f'        topic = {lua_quote(b["topic"])}, sourceInfoId = {lua_quote(b["sourceInfoId"])},',
            f'        category = {lua_quote(b["category"])}, requiredDisposition = {b["requiredDisposition"]},',
            f'        methods = {{ {methods} }},',
            f'        success = {{ {succ} }},',
            '    },',
        ]
    lines += ['}', 'local bySuccess = {}', 'for _, barrier in pairs(barriers) do',
              '    for method, infoId in pairs(barrier.success) do',
              '        bySuccess[string.lower(infoId)] = { barrier = barrier, method = method }',
              '    end', 'end', 'return { barriers = barriers, byGate = barriers, bySuccess = bySuccess }', '']
    out_lua.write_text('\n'.join(lines), encoding='utf-8')

    csv_path = root / 'SPEECHCRAFT_MASS_BARRIERS_v0.91.csv'
    with csv_path.open('w', encoding='utf-8-sig', newline='') as f:
        w = csv.DictWriter(f, fieldnames=[
            'barrier_key', 'context', 'topic', 'source_info_id', 'required_disposition',
            'category', 'persuade', 'bribe', 'intimidate', 'gate_info_id'
        ])
        w.writeheader()
        for b in barriers:
            w.writerow({
                'barrier_key': b['key'], 'context': b['context'], 'topic': b['topic'],
                'source_info_id': b['sourceInfoId'], 'required_disposition': b['requiredDisposition'],
                'category': b['category'], 'persuade': int(b['methods']['persuade']),
                'bribe': int(b['methods']['bribe']), 'intimidate': int(b['methods']['intimidate']),
                'gate_info_id': b['gateInfoId'],
            })

    report = {
        'sourceTopicDispositionInfos': len(source),
        'generatedBarriers': len(barriers),
        'excludedRelationshipTierInfos': skipped_relationship,
        'disabledByOverrides': skipped_override,
        'generatedEsmRecords': len(generated_records),
        'categories': dict(categories),
        'relationshipTopicsExcluded': len(relationship_topics),
        'language': lang,
    }
    (root / 'SPEECHCRAFT_MASS_GENERATION_v0.91.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    return report


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', type=Path, default=ROOT)
    ap.add_argument('--audit', type=Path, default=Path('/mnt/data/dialogue_audit_090h/requiem_dialogue_disposition_audit.json'))
    ap.add_argument('--source', type=Path, default=None)
    ap.add_argument('--classification', type=Path, default=None)
    ap.add_argument('--overrides', type=Path, default=None)
    ap.add_argument('--base-addon', type=Path, default=None)
    args = ap.parse_args()
    root = args.root
    source = args.source or (root / 'tools/speechcraft_source_ru.json')
    if not source.exists():
        make_compact_source(args.audit, source)
    classification = args.classification or (root / 'SPEECHCRAFT_SPECIAL_TOPICS_CLASSIFICATION_v0.90i.csv')
    overrides = args.overrides or (root / 'tools/speechcraft_mass_overrides.json')
    base_addon = args.base_addon or (root / 'tools/Requiem_RU.pre_v0.91.omwaddon')
    report = generate(root, source, classification, overrides, 'ru', base_addon=base_addon)
    print(json.dumps(report, ensure_ascii=False, indent=2))

if __name__ == '__main__':
    main()
