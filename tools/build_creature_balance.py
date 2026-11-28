#!/usr/bin/env python3
"""Build approved creature stats and native combat GMSTs; source content is read-only."""
import argparse
import json
import math
from pathlib import Path
import struct
import tempfile

from build_ingredient_harvest_patch import ADDONS, Record, header_count, integer, one, records, sub
from build_property_catalog import config_files
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]
# Audited source identities/localization, not balance values.
EN_NAMES = {'nix-hound': 'Nix-Hound', 'nix-hound blighted': 'Blighted Nix-Hound'}
NATIVE_FIELDS = ('health', 'fatigue', 'speed', 'attackMin', 'attackMax', 'flee', 'fight', 'scale')
COMBAT_GMSTS = {
    'fcombatdelaynpc': ('fCombatDelayNPC', 'npcBase'),
    'fcombatdelaycreature': ('fCombatDelayCreature', 'creatureBase'),
    'fhandtohandreach': ('fHandToHandReach', 'handToHandReach'),
}
DELAYS = {rid: name for rid, (name, field) in COMBAT_GMSTS.items() if field != 'handToHandReach'}
DAEDRA_EN_NAMES = {
    'scamp': 'Scamp', 'flameAtronach': 'Flame Atronach', 'frostAtronach': 'Frost Atronach',
    'stormAtronach': 'Storm Atronach', 'clannfear': 'Clannfear', 'hunger': 'Hunger',
    'wingedTwilight': 'Winged Twilight', 'daedroth': 'Daedroth', 'dremora': 'Dremora',
    'goldenSaint': 'Golden Saint', 'darkSeducer': 'Dark Seducer', 'ogrim': 'Ogrim',
}
# Native display-name exceptions, not a second profile/encounter classifier.
DAEDRA_NAME_EXCEPTIONS = {'dremora_lord': 'Dremora Lord', 'ogrim titan': 'Ogrim Titan'}


def read_balance(root):
    with tempfile.TemporaryDirectory(prefix='requiem-creature-config-') as directory:
        output = Path(directory) / 'balance.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text("""package.path=%s..'/?.lua;'..package.path
local config=dofile(%s)
package.loaded['scripts.Requiem.balance_config']=config
local rules=require('scripts.Requiem.creature_balance_rules')
local out=assert(io.open(%s,'wb'))
local function emit(id,key,value)
    assert(type(value)=='number',id..'.'..key..' must be numeric')
    out:write(id,'\\t',key,'\\t',string.format('%%.17g',value),'\\n')
end
for id,entry in pairs(assert(config.creatures.byRecordId)) do
    local _,animal=rules.animalProfile(id)
    for _,key in ipairs({'health','fatigue','speed','attackMin','attackMax','flee','fight','scale'}) do
        local value=entry[key]
        if animal and (key=='health' or key=='fatigue') then value=animal[key] end
        if animal and (key=='attackMin' or key=='attackMax') then value=animal.damage end
        emit(id,key,value)
    end
end
emit('@delay','npcBase',config.combat.nativeAttackDelay.npcBase)
emit('@delay','creatureBase',config.combat.nativeAttackDelay.creatureBase)
emit('@delay','handToHandReach',config.combat.handToHand.reach)
out:close()
""" % (json.dumps(str(root)), json.dumps(str(Path(root) / 'scripts/Requiem/balance_config.lua')), json.dumps(str(output))))
        library_runner()(script, True)
        rows = {}
        for line in output.read_text().splitlines():
            rid, key, value = line.split('\t')
            rows.setdefault(rid, {})[key] = float(value)
    delays = rows.pop('@delay')
    validate(rows, delays)
    return rows, delays


def read_animal_balance(root):
    """Resolve the exact official cohort through the runtime's single Lua owner."""
    with tempfile.TemporaryDirectory(prefix='requiem-animal-native-config-') as directory:
        output = Path(directory) / 'animals.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text("""package.path=%s..'/?.lua;'..package.path
local config=dofile(%s)
package.loaded['scripts.Requiem.balance_config']=config
local out=assert(io.open(%s,'wb'))
local cfg=config.creatures.animalBalance
if cfg and cfg.enabled==true then
    local rules=require('scripts.Requiem.creature_balance_rules')
    local aiSources={}
    for _,name in ipairs({'smallAnimals','cliffRacers'}) do
        local ai=config.creatures[name]
        if ai and ai.enabled==true then
            for id,profileName in pairs(assert(ai.profilesByRecordId)) do
                assert(cfg.sourceProfiles[id], name..' AI source is outside the approved animal cohort: '..id)
                assert(not aiSources[id], 'duplicate animal AI source: '..id)
                local profile=assert(ai.profiles[profileName], 'missing '..name..' AI profile: '..tostring(profileName))
                assert((profile.nativeAI==true and profile.nativeFight==nil and profile.nativeFlee==nil)
                    or type(profile.nativeFight)=='number' and type(profile.nativeFlee)=='number',
                    name..' AI native Fight/Flee must be numeric: '..id)
                aiSources[id]=profile
            end
        end
    end
    for id,source in pairs(assert(cfg.sourceProfiles)) do
        assert(not (cfg.excludedRecords or {})[id], 'excluded animal source: '..id)
        local descriptor,profile=rules.animalProfile(id)
        assert(descriptor and profile, 'unresolved animal source: '..id)
        local behavior=aiSources[id]
        out:write(id,'\\t',source.family,'\\t',source.variant or '', '\\t',
            tostring(profile.level),'\\t',tostring(profile.health),'\\t',
            tostring(profile.fatigue),'\\t',tostring(profile.naturalArmor),'\\t',
            tostring(profile.damage),'\\t',source.englishName or '', '\\t',
            behavior and (behavior.nativeFight~=nil and tostring(behavior.nativeFight) or 'source') or '', '\\t',
            behavior and behavior.nativeFlee~=nil and tostring(behavior.nativeFlee) or '', '\\t',
            source.nativeStrengthMinimum and tostring(source.nativeStrengthMinimum) or '', '\\t',
            behavior and behavior.nativeScale~=nil and tostring(behavior.nativeScale) or '', '\\n')
    end
end
out:close()
""" % (json.dumps(str(root)), json.dumps(str(Path(root) / 'scripts/Requiem/balance_config.lua')), json.dumps(str(output))))
        library_runner()(script, True)
        profiles = {}
        for line in output.read_text().splitlines():
            rid, family, variant, level, health, fatigue, armor, damage, english_name, fight, flee, strength_minimum, scale = line.split('\t')
            profiles[rid] = {'family': family, 'variant': variant, 'level': float(level),
                             'health': float(health), 'fatigue': float(fatigue),
                             'naturalArmor': float(armor), 'damage': float(damage),
                             'englishName': english_name}
            if fight == 'source':
                profiles[rid]['nativeAI'] = True
            elif fight or flee:
                profiles[rid].update(nativeFight=float(fight), nativeFlee=float(flee))
            if strength_minimum:
                profiles[rid]['nativeStrengthMinimum'] = float(strength_minimum)
            if scale:
                profiles[rid]['scale'] = float(scale)
    validate_animals(profiles)
    return profiles


def validate_animals(profiles):
    for rid, profile in profiles.items():
        if not rid or rid != rid.lower() or '\x00' in rid:
            raise ValueError(f'Invalid exact animal source: {rid}')
        if not profile.get('family') or profile.get('variant', '') not in ('', 'blighted'):
            raise ValueError(f'{rid}: invalid animal family/variant')
        for key in ('level', 'health', 'fatigue', 'damage', 'naturalArmor'):
            integer(profile[key], f'{rid}.{key}', 1 if key in ('level', 'health') else 0, 0x7fffffff)
        if 'nativeFight' in profile or 'nativeFlee' in profile:
            for key in ('nativeFight', 'nativeFlee'):
                integer(profile.get(key), f'{rid}.{key}', 0, 100)
        if 'nativeStrengthMinimum' in profile:
            integer(profile['nativeStrengthMinimum'], f'{rid}.nativeStrengthMinimum', 1, 0x7fffffff)
        if 'scale' in profile:
            value = profile['scale']
            if isinstance(value, bool) or not isinstance(value, (int, float)) or not math.isfinite(value) or value <= 0:
                raise ValueError(f'{rid}.scale: expected a finite positive scale')
        # English localization is reviewed source metadata, never guessed from IDs.
        if profile.get('englishName'):
            profile['englishName'].encode('ascii')


def validate(profiles, delays):
    if set(profiles) != set(EN_NAMES):
        raise ValueError('Creature targets must match the two audited Nix-Hound records')
    for rid, profile in profiles.items():
        if set(profile) != set(NATIVE_FIELDS):
            raise ValueError(f'{rid}: unexpected native fields')
        for key in NATIVE_FIELDS:
            if key == 'scale':
                value = profile[key]
                if isinstance(value, bool) or not math.isfinite(value) or value <= 0:
                    raise ValueError(f'{rid}.scale: expected a finite positive scale')
            else:
                integer(profile[key], f'{rid}.{key}', 1 if key == 'health' else 0,
                        100 if key in ('flee', 'fight') else 0x7fffffff)
        if profile['attackMin'] > profile['attackMax']:
            raise ValueError(f'{rid}: attackMin exceeds attackMax')
    if set(delays) != {field for _, field in COMBAT_GMSTS.values()}:
        raise ValueError('Missing native combat values')
    for key, value in delays.items():
        if key == 'handToHandReach':
            if isinstance(value, bool) or not isinstance(value, (int, float)):
                raise ValueError(f'{key}: expected a finite positive native Float')
            try:
                native_value = struct.unpack('<f', struct.pack('<f', value))[0]
            except (OverflowError, struct.error) as error:
                raise ValueError(f'{key}: expected a finite positive native Float') from error
            if not math.isfinite(value) or not math.isfinite(native_value) or native_value <= 0:
                raise ValueError(f'{key}: expected a finite positive native Float')
        elif isinstance(value, bool) or not math.isfinite(value) or not -0.9 <= value <= 10:
            raise ValueError(f'{key}: unsupported native delay')


def read_daedra_balance(root):
    """Flatten only explicitly approved native sources; runtime-only aliases skip."""
    with tempfile.TemporaryDirectory(prefix='requiem-daedra-native-config-') as directory:
        output = Path(directory) / 'daedra.tsv'
        script = Path(directory) / 'export.lua'
        script.write_text("""local config=dofile(%s)
local out=assert(io.open(%s,'wb'))
local cfg=config.creatures.daedraBalance
if cfg and cfg.enabled==true then
    for id,source in pairs(assert(cfg.sourceProfiles)) do
        if source.native~=false then
            local profile=assert(assert(cfg.families[source.family])[source.tier])
            out:write(id,'\\t',source.family,'\\t',source.tier,'\\t',
                tostring(profile.level),'\\t',tostring(profile.health),'\\t',source.englishName or '', '\\n')
        end
    end
end
out:close()
""" % (json.dumps(str(Path(root) / 'scripts/Requiem/balance_config.lua')), json.dumps(str(output))))
        library_runner()(script, True)
        profiles = {}
        for line in output.read_text().splitlines():
            rid, family, tier, level, health, english_name = line.split('\t')
            profiles[rid] = {'family': family, 'tier': tier, 'level': float(level),
                             'health': float(health), 'englishName': english_name}
    validate_daedra(profiles)
    return profiles


def validate_daedra(profiles):
    for rid, profile in profiles.items():
        if not rid or rid != rid.lower() or rid in EN_NAMES or '\x00' in rid:
            raise ValueError(f'Invalid exact Daedra source: {rid}')
        if profile['family'] not in DAEDRA_EN_NAMES or profile['tier'] not in ('base', 'potent', 'superior'):
            raise ValueError(f'{rid}: unknown Daedra family/tier')
        integer(profile['level'], f'{rid}.level', 1, 0x7fffffff)
        integer(profile['health'], f'{rid}.health (native CREA requires integer Health)', 1, 0x7fffffff)
        if profile.get('englishName'):
            profile['englishName'].encode('ascii')


def read_sources(paths, daedra_profiles=None, animal_profiles=None):
    daedra_profiles = daedra_profiles or {}
    animal_profiles = animal_profiles or {}
    if set(daedra_profiles) & (set(animal_profiles) | set(EN_NAMES)):
        raise ValueError('Animal and Daedra source cohorts overlap')
    expected = set(EN_NAMES) | set(daedra_profiles) | set(animal_profiles)
    sources = {}
    for path in paths:
        if Path(path).name.lower() in {name.lower() for name in ADDONS}:
            continue
        for rec in records(path):
            if rec.kind != b'CREA' or rec.rid not in expected:
                continue
            if rec.flags & 0x20 or any(tag == 'DELE' for tag, _ in rec.fields):
                sources.pop(rec.rid, None)
            else:
                sources[rec.rid] = rec
    if set(sources) != expected:
        raise ValueError('Missing approved creature source records: ' + ', '.join(sorted(expected - set(sources))))
    for rid, rec in sources.items():
        native_type = struct.unpack_from('<i', one(rec.fields, 'NPDT', 96))[0]
        if native_type != (1 if rid in daedra_profiles else 0):
            raise ValueError(f'{rid}: unexpected native creature type')
        if rid in animal_profiles and struct.unpack_from('<i', one(rec.fields, 'NPDT', 96), 40)[0] <= 0:
            raise ValueError(f'{rid}: corpse/nonliving animal source cannot be balanced')
        one(rec.fields, 'AIDT', 12)
        one(rec.fields, 'FNAM')
        if rid in EN_NAMES and one(rec.fields, 'MODL').rstrip(b'\0').decode('ascii').lower().replace('/', '\\') != 'r\\nixhound.nif':
            raise ValueError(f'{rid}: unexpected creature model')
    return sources


def creature_record(source, profile, english=False):
    fields = []
    for tag, value in source.fields:
        if tag == 'XSCL':
            continue
        if tag == 'NPDT':
            stats = list(struct.unpack('<24i', value))
            if 'level' in profile:
                stats[1] = int(profile['level'])
            stats[6], stats[10], stats[12] = int(profile['speed']), int(profile['health']), int(profile['fatigue'])
            stats[17:23] = [int(profile['attackMin']), int(profile['attackMax'])] * 3
            value = struct.pack('<24i', *stats)
        elif tag == 'AIDT':
            value = value[:2] + bytes([int(profile['fight']), int(profile['flee'])]) + value[4:]
        elif tag == 'FNAM' and english:
            value = EN_NAMES[source.rid].encode('ascii') + b'\0'
        fields.append(sub(tag, value))
    fields.append(sub('XSCL', struct.pack('<f', profile['scale'])))
    return Record(source.kind, b''.join(fields), source.unknown, source.flags)


def animal_record(source, profile, english=False):
    """Approved animal stats plus explicitly opted-in native AI and scale."""
    fields = []
    for tag, value in source.fields:
        if tag == 'XSCL' and 'scale' in profile:
            continue
        if tag == 'NPDT':
            stats = list(struct.unpack('<24i', value))
            stats[1], stats[10], stats[12] = int(profile['level']), int(profile['health']), int(profile['fatigue'])
            if 'nativeStrengthMinimum' in profile:
                stats[2] = max(stats[2], int(profile['nativeStrengthMinimum']))
            stats[17:23] = [int(profile['damage'])] * 6
            value = struct.pack('<24i', *stats)
        elif tag == 'AIDT' and 'nativeFight' in profile:
            value = value[:2] + bytes([int(profile['nativeFight']), int(profile['nativeFlee'])]) + value[4:]
        elif tag == 'FNAM' and english and profile.get('englishName'):
            value = profile['englishName'].encode('ascii') + b'\0'
        fields.append(sub(tag, value))
    if 'scale' in profile:
        fields.append(sub('XSCL', struct.pack('<f', profile['scale'])))
    return Record(source.kind, b''.join(fields), source.unknown, source.flags)


def daedra_record(source, profile, english=False):
    fields = []
    for tag, value in source.fields:
        if tag == 'NPDT':
            stats = list(struct.unpack('<24i', value))
            stats[1], stats[10] = int(profile['level']), int(profile['health'])
            value = struct.pack('<24i', *stats)
        elif tag == 'FNAM' and english:
            name = profile.get('englishName') or DAEDRA_NAME_EXCEPTIONS.get(source.rid)
            if not name:
                try:
                    value.decode('ascii')  # OAAB/TD already supply English names.
                except UnicodeDecodeError:
                    name = DAEDRA_EN_NAMES[profile['family']]
            if name:
                value = name.encode('ascii') + b'\0'
        fields.append(sub(tag, value))
    return Record(source.kind, b''.join(fields), source.unknown, source.flags)


def append_patch(path, sources, profiles, delays, english=False, daedra_profiles=None, animal_profiles=None):
    validate(profiles, delays)
    daedra_profiles = daedra_profiles or {}
    animal_profiles = dict(animal_profiles or {})
    for rid, profile in animal_profiles.items():
        if profile.get('nativeAI'):
            fight, flee = one(sources[rid].fields, 'AIDT', 12)[2:4]
            animal_profiles[rid] = dict(profile, nativeFight=fight, nativeFlee=flee)
    if set(daedra_profiles) & (set(animal_profiles) | set(profiles)):
        raise ValueError('Animal and Daedra source cohorts overlap')
    original = list(records(path))
    if not original or original[0].kind != b'TES3':
        raise ValueError('Missing TES3 header')
    declared = struct.unpack_from('<I', one(original[0].fields, 'HEDR', 300), 296)[0]
    if declared != len(original) - 1:
        raise ValueError('Invalid addon record count')
    hounds = {}
    for rid, profile in profiles.items():
        hounds[rid] = dict(profile)
        if rid in animal_profiles:
            animal = animal_profiles[rid]
            hounds[rid].update(level=animal['level'], health=animal['health'], fatigue=animal['fatigue'],
                               attackMin=animal['damage'], attackMax=animal['damage'])
    replacements = {(b'CREA', rid): creature_record(sources[rid], hounds[rid], english) for rid in sorted(hounds)}
    for rid in sorted(set(animal_profiles) - set(hounds)):
        replacements[b'CREA', rid] = animal_record(sources[rid], animal_profiles[rid], english)
    for key, (name, field) in COMBAT_GMSTS.items():
        replacements[b'GMST', key] = Record(b'GMST', sub('NAME', name.encode('ascii') + b'\0')
                                            + sub('FLTV', struct.pack('<f', delays[field])))
    for rid in sorted(daedra_profiles):
        replacements[b'CREA', rid] = daedra_record(sources[rid], daedra_profiles[rid], english)
    output, seen = [], set()
    for rec in original[1:]:
        key = (rec.kind, rec.rid) if rec.kind in (b'CREA', b'GMST') else None
        if key in replacements:
            if key in seen:
                raise ValueError(f'Duplicate owned creature/combat record: {key}')
            seen.add(key)
            # Existing owned creatures retain unrelated equipment/script fields.
            if rec.kind == b'CREA' and rec.rid in daedra_profiles:
                output.append(daedra_record(rec, daedra_profiles[rec.rid], english))
            elif rec.kind == b'CREA' and rec.rid in animal_profiles and rec.rid not in hounds:
                output.append(animal_record(rec, animal_profiles[rec.rid], english))
            else:
                output.append(replacements[key])
        else:
            output.append(rec)
    output.extend(rec for key, rec in replacements.items() if key not in seen)
    return header_count(original[0], len(output)).raw + b''.join(rec.raw for rec in output)


def build(root, paths):
    profiles, delays = read_balance(root)
    daedra_profiles = read_daedra_balance(root)
    animal_profiles = read_animal_balance(root)
    sources = read_sources(paths, daedra_profiles, animal_profiles)
    return {Path(root) / name: append_patch(Path(root) / name, sources, profiles, delays,
                                           name == 'Requiem_EN.omwaddon', daedra_profiles, animal_profiles) for name in ADDONS}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--config', type=Path, default=Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    parser.add_argument('--source', type=Path, action='append')
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    before = {args.root / name: (args.root / name).read_bytes() for name in ADDONS}
    paths = args.source if args.source else config_files(args.config)[0]
    output = build(args.root, paths)
    for path, data in output.items():
        if path.read_bytes() != before[path]:
            raise ValueError(f'Addon changed during generation: {path}')
        if args.check and data != before[path]:
            raise ValueError(f'Stale creature/combat records: {path}')
    if not args.check:
        for path, data in output.items():
            path.write_bytes(data)
    print('PASS: approved creature profiles and three native combat GMSTs ' + ('verified' if args.check else 'built')
          + ' in all three addons')


if __name__ == '__main__':
    main()
