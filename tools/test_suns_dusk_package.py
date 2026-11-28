#!/usr/bin/env python3
"""Optional gameplay package boundary; optional read-only installed record audit."""
import argparse
import hashlib
import re
import struct
from pathlib import Path

import package_test
from test_optional_ui_package import package_fixture, require_failure

ROOT = Path(__file__).resolve().parents[1]
OPTIONAL = 'optional/requiem_suns_dusk'


def check_package():
    names = package_test.collect_files()
    package_test.check_registration(names)
    selected, source, count = package_test.select_data_root(names, OPTIONAL)
    assert source == ROOT / OPTIONAL and count == 2
    assert 'RequiemSunsDusk.omwscripts' in selected and 'README.md' in selected
    assert all(not name.startswith(('optional/', 'scripts/Requiem/')) for name in selected)
    assert not any(name.endswith(('.omwaddon', '.esp', '.esm')) for name in selected)
    imports = re.compile(r"require\s*\(\s*['\"]([^'\"]+)")
    for path in (source / 'scripts').rglob('*.lua'):
        for module in imports.findall(path.read_text()):
            if module.startswith('openmw.'):
                continue
            assert module.startswith(('scripts.Requiem.', 'scripts.RequiemSunsDusk.')), module
            relative = Path(*module.split('.')).with_suffix('.lua')
            assert (source / relative).is_file() or (ROOT / relative).is_file(), module
    core = (ROOT / 'scripts/Requiem/suns_dusk_compat_player.lua').read_text()
    assert 'scripts.RequiemSunsDusk.' not in core
    assert 'forceNeedsDebuffsOnly' not in (ROOT / 'scripts/Requiem/balance_config.lua').read_text()
    assert 'RequiemSunsDuskGameplay' in core
    assert 'worldPrompts' in core and 'RequiemSunsDusk' not in (ROOT / 'Requiem.omwscripts').read_text()
    assert not (ROOT / 'scripts/RequiemSunsDusk').exists()
    with package_fixture() as (_, _config):
        sample = package_test.collect_files()
        flat, root, count = package_test.select_data_root(sample, 'optional/requiem_ui')
        assert flat == ['RequiemUI.omwscripts', 'scripts/RequiemUI/ui.lua'] and count == 1
        assert root.name == 'requiem_ui'
        for bad in ('../outside', '/tmp/outside', 'optional/unknown'):
            require_failure(lambda: package_test.select_data_root(sample, bad),
                            'Not a declared' if bad == 'optional/unknown' else 'Invalid')
    print('PASS: standalone manifest/paths, shared packager, core/optional boundary and imports')


def audit_installed(directory):
    addon = (directory / "Sun's Dusk.omwaddon").read_bytes()
    food = (directory / 'scripts/SunsDusk/lib/foodBuffs.lua').read_bytes()
    policy = (ROOT / OPTIONAL / 'scripts/RequiemSunsDusk/records.lua').read_text()
    assert hashlib.sha256(addon).hexdigest() in policy, 'Unreviewed addon'
    assert hashlib.sha256(food).hexdigest() in policy, 'Unreviewed generated food catalogue'
    found, offset = {'SPEL': set(), 'ALCH': set()}, 0
    while offset < len(addon):
        kind, size, _, _ = struct.unpack_from('<4sIII', addon, offset)
        body = addon[offset + 16:offset + 16 + size]
        offset += 16 + size
        kind = kind.decode()
        if kind not in found:
            continue
        sub, index = {}, 0
        while index < len(body):
            tag, size = struct.unpack_from('<4sI', body, index)
            sub[tag] = body[index + 8:index + 8 + size]
            index += 8 + size
        if b'ENAM' in sub:
            found[kind].add(sub[b'NAME'].split(b'\0')[0].decode())
    food_ids = set(re.findall(r'\["(sd[-_][^"]+)"\]\s*=', food.decode()))
    for field, expected in [('spells', found['SPEL']), ('potions', found['ALCH'] | food_ids)]:
        rows = re.search(r'\b' + field + r' = \{(.*?)\n    \}', policy, re.S).group(1)
        actual = re.findall(r"'([^']+)'", rows)
        assert len(actual) == len(set(actual)) and set(actual) == expected, field
    print('PASS: installed addon/food hashes and complete 159 spell + 199 potion identity coverage')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--sun-dusk', type=Path)
    args = parser.parse_args()
    check_package()
    if args.sun_dusk:
        audit_installed(args.sun_dusk)
