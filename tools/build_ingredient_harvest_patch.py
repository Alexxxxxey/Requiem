#!/usr/bin/env python3
"""Build narrow native harvest overrides; never modify source masters.

OpenMW 0.51's LOAD API cannot edit CONT/LEVI. Keep native resolution, depletion,
save/load and respawn; only the approved sources get dedicated levelled lists.
Balance comes from alchemyMvp.harvesting in balance_config.lua, not this tool.
"""
import argparse
from dataclasses import dataclass
from functools import reduce
import math
from pathlib import Path
import shutil
import struct
import subprocess
import tempfile

from build_property_catalog import config_files, subs
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
ADDONS = ('Requiem.omwaddon', 'Requiem_RU.omwaddon', 'Requiem_EN.omwaddon')
PEARL_LIST = 'req_harvest_pearl'
PEARL = 'ingred_pearl_01'
BLACK_PEARL = 'ab_ingmine_blackpearl_01'
SHELLS = ('kollop_01_pearl', 'kollop_02_pearl', 'kollop_03_pearl')

# IDs are source metadata. Numeric harvest balance lives only in balance_config.
FAMILIES = {
    'wickwheat': ('ingred_wickwheat_01', 'random_wickwheat', tuple(f'flora_wickwheat_{n:02}' for n in range(1, 5))),
    'marshmerrow': ('ingred_marshmerrow_01', 'random_marshmerrow', tuple(f'flora_marshmerrow_{n:02}' for n in range(1, 4))),
    'kresh': ('ingred_kresh_fiber_01', 'random_kresh_fiber', tuple(f'flora_kreshweed_{n:02}' for n in range(1, 4))),
    'trama': ('ingred_trama_root_01', 'random_trama_root', tuple(f'contain_trama_shrub_{n:02}' for n in range(1, 7)) + tuple(f'tramaroot_{n:02}' for n in range(1, 6))),
    'coprinus': ('ingred_coprinus_01', 'random_coprinus', tuple(f'flora_bc_mushroom_{n:02}' for n in range(6, 9))),
    'scathecraw': ('ingred_scathecraw_01', 'random_scathecraw', ('flora_rm_scathecraw_01', 'flora_rm_scathecraw_02')),
    'russula': ('ingred_russula_01', 'random_russula', tuple(f'flora_bc_mushroom_{n:02}' for n in range(1, 6))),
    'chokeweed': ('ingred_chokeweed_01', 'random_chokeweed', ('flora_chokeweed_02',)),
    'saltrice': ('ingred_saltrice_01', 'random_saltrice', ('flora_saltrice_01', 'flora_saltrice_02')),
    'stoneflower': ('ingred_stoneflower_petals_01', 'random_stoneflower_petals', ('flora_stoneflower_01', 'flora_stoneflower_02')),
    'heather': ('ingred_heather_01', 'random_heather', ('flora_heather_01',)),
    'roobrush': ('ingred_roobrush_01', 'random_roobrush', ('flora_roobrush_02',)),
}
TARGETS = {rid: (key, original) for key, (_, original, ids) in FAMILIES.items() for rid in ids}
TARGETS.update({rid: ('pearl', 'random_pearl') for rid in SHELLS})
OWN_LISTS = {f'req_harvest_{key}' for key in FAMILIES} | {PEARL_LIST}

# Localized display metadata, not numeric balance. Base/RU retain winning source
# names; the English addon must not inherit CP1251 names from a Russian ESM.
EN_FAMILY_NAMES = {
    'wickwheat': 'Wickwheat', 'marshmerrow': 'Marshmerrow', 'kresh': 'Kreshweed',
    'trama': 'Trama Shrub', 'coprinus': 'Violet Coprinus',
    'scathecraw': 'Scathecraw Plant', 'russula': 'Luminous Russula',
    'chokeweed': 'Chokeweed', 'saltrice': 'Saltrice', 'stoneflower': 'Stoneflower',
    'heather': 'Heather', 'roobrush': 'Roobrush',
}
EN_NAMES = {rid: EN_FAMILY_NAMES[key] for rid, (key, _) in TARGETS.items() if key != 'pearl'}
EN_NAMES.update({rid: 'Trama Root' for rid in FAMILIES['trama'][2] if rid.startswith('tramaroot_')})
EN_NAMES.update(dict(zip(SHELLS, ('Large Kollop', 'Kollop', 'Small Kollop'))))


@dataclass(frozen=True)
class Record:
    kind: bytes
    payload: bytes
    unknown: int = 0
    flags: int = 0

    @property
    def raw(self):
        return struct.pack('<4sIII', self.kind, len(self.payload), self.unknown, self.flags) + self.payload

    @property
    def fields(self):
        return list(subs(self.payload))

    @property
    def rid(self):
        names = [value for tag, value in self.fields if tag == 'NAME']
        if len(names) != 1 or not names[0].endswith(b'\0'):
            raise ValueError(f'{self.kind!r}: invalid record NAME')
        return names[0][:-1].decode('ascii').lower()


def records(path):
    with Path(path).open('rb') as stream:
        while header := stream.read(16):
            if len(header) != 16:
                raise ValueError(f'{path}: truncated record header')
            kind, size, unknown, flags = struct.unpack('<4sIII', header)
            payload = stream.read(size)
            if len(payload) != size:
                raise ValueError(f'{path}: truncated {kind!r}')
            yield Record(kind, payload, unknown, flags)


def sub(tag, value):
    return tag.encode('ascii') + struct.pack('<I', len(value)) + value


def zstring(value):
    return value.encode('ascii') + b'\0'


def integer(value, name, minimum, maximum):
    if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or int(value) != value or not minimum <= value <= maximum:
        raise ValueError(f'{name} must be an integer from {minimum} to {maximum}')
    return int(value)


def read_balance(root):
    """Evaluate trusted repo Lua through the existing runtime and export only numbers."""
    root = Path(root)
    with tempfile.TemporaryDirectory(prefix='requiem-harvest-balance-') as directory:
        directory = Path(directory)
        output = directory / 'harvest.tsv'
        script = directory / 'export.lua'
        # Paths are literals in Lua, never interpolated into shell commands.
        import json
        script.write_text("""local config=dofile(%s)
local cfg=assert(config.alchemyMvp.harvesting, 'missing alchemyMvp.harvesting')
assert(type(cfg)=='table' and type(cfg.plantChances)=='table' and type(cfg.pearls)=='table')
local out=assert(io.open(%s, 'wb'))
local function emit(key, value)
    assert(type(value)=='number', 'harvest balance must be numeric: '..key)
    out:write(key, '\\t', string.format('%%.17g', value), '\\n')
end
emit('maxCount', cfg.maxCount)
for key, value in pairs(cfg.plantChances) do
    assert(type(key)=='string' and key:match('^[a-z]+$'), 'invalid harvest family key')
    emit('plant.'..key, value)
end
emit('pearl.ordinary', cfg.pearls.ordinaryChance)
emit('pearl.black', cfg.pearls.blackChance)
emit('flawlessPercent', config.crafting.gemstoneQuality.flawlessPercent)
out:close()
""" % (json.dumps(str(root / 'scripts/Requiem/balance_config.lua')), json.dumps(str(output))))
        executable = shutil.which('luajit')
        if executable:
            subprocess.run([executable, str(script)], check=True)
        else:
            library_runner()(script, True)
        values = {}
        for line in output.read_text().splitlines():
            key, value = line.split('\t')
            values[key] = float(value)
    expected = {'maxCount', 'flawlessPercent', 'pearl.ordinary', 'pearl.black'} | {f'plant.{key}' for key in FAMILIES}
    if set(values) != expected:
        raise ValueError('Harvest balance family keys differ from the approved catalog')
    integer(values['maxCount'], 'maxCount', 1, 1)
    for key, value in values.items():
        if key != 'maxCount':
            values[key] = integer(value, key, 0, 100)
    if values['pearl.ordinary'] + values['pearl.black'] > 100:
        raise ValueError('Combined pearl chances exceed 100%')
    return values


def one(fields, tag, size=None):
    found = [value for name, value in fields if name == tag]
    if len(found) != 1 or (size is not None and len(found[0]) != size):
        raise ValueError(f'Expected exactly one {tag}' + (f' of size {size}' if size else ''))
    return found[0]


def read_sources(paths):
    """Last source record wins; omit our generated overrides on subsequent builds."""
    containers, lists = {}, {}
    original_lists = {original for _, original in TARGETS.values()}
    excluded = {name.lower() for name in ADDONS}
    for path in paths:
        if Path(path).name.lower() in excluded:
            continue
        for rec in records(path):
            if rec.kind not in (b'CONT', b'LEVI'):
                continue
            rid = rec.rid
            table = containers if rec.kind == b'CONT' else lists
            if rid not in (TARGETS if rec.kind == b'CONT' else original_lists):
                continue
            if rec.flags & 0x20 or any(tag == 'DELE' for tag, _ in rec.fields):
                table.pop(rid, None)
            else:
                table[rid] = rec
    if set(containers) != set(TARGETS):
        raise ValueError('Missing approved harvest sources: ' + ', '.join(sorted(set(TARGETS) - set(containers))))
    for rid, rec in containers.items():
        fields = rec.fields
        one(fields, 'FNAM')
        flags = struct.unpack('<I', one(fields, 'FLAG', 4))[0]
        if not flags & 1:
            raise ValueError(f'{rid}: source is not organic')
        if any(tag == 'SCRI' and value.rstrip(b'\0') for tag, value in fields):
            raise ValueError(f'{rid}: scripted sources are outside the approved scope')
        if not one(fields, 'MODL').rstrip(b'\0'):
            raise ValueError(f'{rid}: missing source model')
        capacity = struct.unpack('<f', one(fields, 'CNDT', 4))[0]
        if not math.isfinite(capacity) or capacity < 0:
            raise ValueError(f'{rid}: invalid capacity')
        contents = [value for tag, value in fields if tag == 'NPCO']
        if len(contents) != 1 or len(contents[0]) != 36:
            raise ValueError(f'{rid}: unexpected source inventory')
        count, item = struct.unpack('<i32s', contents[0])
        if count <= 0 or item.rstrip(b'\0').decode('ascii').lower() != TARGETS[rid][1]:
            raise ValueError(f'{rid}: source contents differ from the audited family')
    for key, (ingredient, original, _) in FAMILIES.items():
        validate_original_list(lists.get(original), ingredient, original)
    validate_original_list(lists.get('random_pearl'), PEARL, 'random_pearl')
    return containers


def validate_original_list(rec, ingredient, rid):
    if rec is None:
        raise ValueError(f'{rid}: missing original source list')
    fields = rec.fields
    one(fields, 'DATA', 4)
    chance = one(fields, 'NNAM', 1)[0]
    if chance > 100:
        raise ValueError(f'{rid}: invalid source chance-none')
    count = struct.unpack('<I', one(fields, 'INDX', 4))[0]
    entries = [value.rstrip(b'\0').decode('ascii').lower() for tag, value in fields if tag == 'INAM']
    levels = [value for tag, value in fields if tag == 'INTV']
    if not entries or len(entries) != count or len(levels) != count or set(entries) != {ingredient}:
        raise ValueError(f'{rid}: source list is no longer dedicated to {ingredient}')
    if any(len(value) != 2 or struct.unpack('<H', value)[0] != 1 for value in levels):
        raise ValueError(f'{rid}: source list has unexpected level requirements')


def list_record(rid, chance_none, entries):
    if len(rid.encode('ascii')) > 31:
        raise ValueError('Harvest list ID does not fit the native NPCO field')
    payload = sub('NAME', zstring(rid)) + sub('DATA', struct.pack('<I', 1))
    payload += sub('NNAM', bytes([chance_none])) + sub('INDX', struct.pack('<I', len(entries)))
    for item in entries:
        payload += sub('INAM', zstring(item)) + sub('INTV', struct.pack('<H', 1))
    return Record(b'LEVI', payload)


def container_record(source, list_id, count, localized_name=None):
    contents = struct.pack('<i32s', count, list_id.encode('ascii'))
    fields = source.fields
    def replacement(tag, value):
        if tag == 'NPCO':
            return contents
        if tag == 'FNAM' and localized_name is not None:
            return zstring(localized_name)
        return value
    payload = b''.join(sub(tag, replacement(tag, value)) for tag, value in fields)
    return Record(b'CONT', payload, source.unknown, source.flags)


def patch_records(containers, values, localized_names=None):
    output = []
    def patched(rid, list_id):
        name = localized_names[rid] if localized_names is not None else None
        return container_record(containers[rid], list_id, int(values['maxCount']), name)
    for key, (ingredient, _, ids) in FAMILIES.items():
        list_id = f'req_harvest_{key}'
        output.append(list_record(list_id, 100 - values[f'plant.{key}'], [ingredient]))
        output.extend(patched(rid, list_id) for rid in ids)
    output.append(pearl_record(values))
    output.extend(patched(rid, PEARL_LIST) for rid in SHELLS)
    return output


def owned(rec):
    if rec.kind == b'LEVI':
        return rec.rid in OWN_LISTS
    if rec.kind == b'CONT' and rec.rid in TARGETS:
        contents = [value for tag, value in rec.fields if tag == 'NPCO']
        if len(contents) == 1 and len(contents[0]) == 36:
            _, item = struct.unpack('<i32s', contents[0])
            return item.rstrip(b'\0').decode('ascii').lower() in OWN_LISTS
    return False


def header_count(header, count):
    if header.kind != b'TES3':
        raise ValueError('Addon must start with TES3')
    fields = header.fields
    one(fields, 'HEDR', 300)
    payload = b''.join(sub(tag, value[:296] + struct.pack('<I', count) if tag == 'HEDR' else value) for tag, value in fields)
    return Record(header.kind, payload, header.unknown, header.flags)


def append_patch(path, patch):
    original = list(records(path))
    if not original or any(rec.kind == b'TES3' for rec in original[1:]):
        raise ValueError(f'{path}: invalid TES3 header sequence')
    declared = struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0]
    if declared != len(original) - 1:
        raise ValueError(f'{path}: header record count differs from actual records')
    retained = [rec for rec in original[1:] if not owned(rec)]
    header = require_oaab(header_count(original[0], len(retained) + len(patch)))
    return header.raw + b''.join(rec.raw for rec in retained + patch)


def require_oaab(header):
    """Append the new master without shifting any existing reference indices."""
    masters = [value.rstrip(b'\0').decode('ascii').lower()
               for tag, value in header.fields if tag == 'MAST']
    if 'oaab_data.esm' in masters:
        return header
    # ESM3 master sizes are informational; zero keeps the build reproducible.
    payload = header.payload + sub('MAST', zstring('OAAB_Data.esm')) + sub('DATA', struct.pack('<Q', 0))
    return Record(header.kind, payload, header.unknown, header.flags)


def pearl_record(values):
    ordinary, black = values['pearl.ordinary'], values['pearl.black']
    flawless = values['flawlessPercent']
    weights = {
        PEARL: ordinary * (100 - flawless),
        'requiem_gem_pearl_flawless': ordinary * flawless,
        BLACK_PEARL: black * (100 - flawless),
        'requiem_gem_blackpearl_flawless': black * flawless,
    }
    divisor = reduce(math.gcd, weights.values()) or 1
    entries = [rid for rid, weight in weights.items() for _ in range(weight // divisor)]
    return list_record(PEARL_LIST, 100 - ordinary - black, entries)


def build(root, sources):
    root = Path(root)
    values = read_balance(root)
    containers = read_sources(sources)
    patch = patch_records(containers, values)
    english_patch = patch_records(containers, values, EN_NAMES)
    # Validate every output before writing any of the existing addon files.
    result = {root / name: append_patch(root / name, english_patch if name == 'Requiem_EN.omwaddon' else patch)
              for name in ADDONS}
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append', help='Explicit source file(s) in winning order, instead of --config')
    parser.add_argument('--check', action='store_true', help='Check generated addon bytes without writing')
    args = parser.parse_args()
    paths = args.source if args.source else config_files(args.config)[0]
    outputs = build(args.root, paths)
    changed = [path for path, data in outputs.items() if not path.is_file() or path.read_bytes() != data]
    if args.check and changed:
        parser.error('Harvest outputs are stale: ' + ', '.join(path.name for path in changed))
    if not args.check:
        for path in changed:
            path.write_bytes(outputs[path])
    print(f'PASS: 41 approved CONT, 13 dedicated LEVI per addon including OAAB pearls; {len(changed)} files ' + ('stale' if args.check else 'updated'))


if __name__ == '__main__':
    main()
