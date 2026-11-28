#!/usr/bin/env python3
"""Build an opt-in playable body-test race; source masters remain read-only."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

from build_ingredient_harvest_patch import Record, records, one, sub, header_count

ROOT = Path(__file__).resolve().parents[1]
RACE = 'req_visual_fit'
NPC = 'req_visual_fit_npc'
MODEL = 'Requiem\\bodies\\female_fit_v1.nif'
OUTPUT = ROOT / 'optional/requiem_visuals'
TEXT = {
    'RU': ('Тест тела Requiem', 'Тестовая модель тела',
           'Рабочее тело Requiem Visuals. Выберите женский пол для осмотра новой модели. '
           'Мужской вариант, головы и волосы — стандартные данмерские. '
           'Тест внешности: расовые способности Requiem не добавлены.'),
    'EN': ('Requiem Body Test', 'Body Test Model',
           'Work-in-progress Requiem Visuals body. Select Female to inspect the new model. '
           'The male body, heads and hair are standard Dark Elf assets. '
           'Appearance test: Requiem racial traits are not added.'),
}


def ztext(value):
    return value.encode('cp1251') + b'\0'


def make(kind, fields):
    return Record(kind.encode(), b''.join(sub(k, v) for k, v in fields))


def clone_id(source):
    prefix = 'b_n_dark elf_'
    assert source.startswith(prefix), source
    result = 'req_vfit_' + source[len(prefix):].replace(' ', '_')
    assert len(result) < 32, result
    return result


def payload(source_records, language):
    race = next(r for r in source_records if r.kind == b'RACE' and r.rid.lower() == 'dark elf')
    # Exclude vampire/nonselectable parts and clothing BODY records. Both
    # sexes retain normal head/hair choices; the
    # male fallback references vanilla meshes, never the third-party Robert VFS.
    parts = [r for r in source_records if r.kind == b'BODY'
             and dict(r.fields).get('FNAM', b'').lower() == b'dark elf\0'
             and one(r.fields, 'BYDT')[1] == 0 and one(r.fields, 'BYDT')[3] == 0
             and not one(r.fields, 'BYDT')[2] & 2]
    mapping = {r.rid.lower(): clone_id(r.rid.lower()) for r in parts}
    title, npc_name, description = TEXT[language]
    radt = bytearray(one(race.fields, 'RADT', 140))
    flags = struct.unpack_from('<I', radt, 136)[0]
    struct.pack_into('<I', radt, 136, flags | 1)  # native playable flag
    output = [make('RACE', [(k, ztext(RACE) if k == 'NAME' else ztext(title) if k == 'FNAM'
                            else ztext(description) if k == 'DESC' else bytes(radt) if k == 'RADT' else v)
                           for k, v in race.fields if k != 'NPCS'])]
    for part in parts:
        data = one(part.fields, 'BYDT')
        female_body = data[2] & 1 and data[0] >= 2
        output.append(make('BODY', [(k, ztext(mapping[part.rid.lower()]) if k == 'NAME'
                                    else ztext(RACE) if k == 'FNAM'
                                    else ztext(MODEL) if k == 'MODL' and female_body else v)
                                   for k, v in part.fields]))
    template = next(r for r in source_records if r.kind == b'NPC_'
                    and one(r.fields, 'RNAM').lower() == b'dark elf\0'
                    and struct.unpack('<I', one(r.fields, 'FLAG'))[0] & 1)
    fields = []
    for k, v in template.fields:
        if k not in ('NAME', 'FNAM', 'RNAM', 'CNAM', 'BNAM', 'KNAM', 'NPDT', 'FLAG'):
            continue
        if k == 'NAME': v = ztext(NPC)
        elif k == 'FNAM': v = ztext(npc_name)
        elif k == 'RNAM': v = ztext(RACE)
        elif k in ('BNAM', 'KNAM'): v = ztext(mapping[v.rstrip(b'\0').decode('ascii').lower()])
        fields.append((k, v))
    fields.append(('AIDT', bytes(12)))  # no services/aggression/wander packages
    output.append(make('NPC_', fields))
    return output


def build(master, output=OUTPUT):
    master, output = Path(master).resolve(), Path(output).resolve()
    assert not master.is_relative_to(output), 'Output must not contain the source master'
    source = list(records(master))
    model = output / 'meshes/Requiem/bodies/female_fit_v1.nif'
    assert model.is_file(), 'Build the shared body resource first'
    output.mkdir(parents=True, exist_ok=True)
    generated = []
    for language in TEXT:
        content = payload(source, language)
        hedr = one(source[0].fields, 'HEDR', 300)
        header = make('TES3', [('HEDR', hedr[:4] + struct.pack('<I', 0)
                              + b'Requiem Visuals'.ljust(32, b'\0')
                              + b'Optional body-test race and unplaced NPC'.ljust(256, b'\0') + bytes(4)),
                             ('MAST', ztext(master.name)),
                             ('DATA', struct.pack('<Q', master.stat().st_size))])
        name = f'Requiem_Visuals_Test_{language}.omwaddon'
        (output / name).write_bytes(header_count(header, len(content)).raw + b''.join(r.raw for r in content))
        generated.append(name)
    receipt = {'raceId': RACE, 'npcId': NPC, 'status': 'IMPLEMENTED / native acceptance pending',
               'femaleBody': MODEL, 'femaleBodySha256': hashlib.sha256(model.read_bytes()).hexdigest(),
               'sourceMaster': master.name, 'sourceMasterSha256': hashlib.sha256(master.read_bytes()).hexdigest(),
               'sourceModified': False, 'existingRecordsOverridden': False,
               'requiresRobertEsp': False, 'newScripts': [], 'addons': generated,
               'gameplay': 'Visual test only; native Dark Elf baseline, no Requiem racial trait profile'}
    (output / 'metadata').mkdir(exist_ok=True)
    (output / 'metadata/test_race.json').write_text(json.dumps(receipt, indent=2) + '\n')
    print(json.dumps(receipt, indent=2))
    return receipt


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--master', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=OUTPUT)
    args = parser.parse_args()
    build(args.master, args.output)
