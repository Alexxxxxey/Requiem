"""Validate native low-cliff, Swim bridge and zero-air-steering study logs."""
import argparse
import hashlib
import json
from pathlib import Path


def main(log, output, male, stop_only=False):
    text = log.read_text()
    assert 'STUDY_COMPLETE' in text, 'incomplete native study'
    assert not any(' E]' in line for line in text.splitlines()), 'native/Lua error'
    names = ('stop',) if stop_only else ('standing', 'low', 'reverse', 'deep', 'idle', 'turn', 'shallow', 'camera')
    cases = {name: [] for name in names}
    ready, witnesses = set(), set()
    for line in text.splitlines():
        if 'STUDY_READY' in line:
            a = line.split('STUDY_READY')[1].split()
            assert a[1] == ('true' if male else 'false'), 'wrong original Robert sex'
            assert list(map(float, a[2:])) == [0, 0], 'native air-control GMST not loaded'
            ready.add(a[0])
        if 'STUDY_WITNESS' in line:
            a = line.split('STUDY_WITNESS')[1].split()
            if a[2] == '0': witnesses.add(a[0])
        if 'STUDY_SAMPLE ' not in line: continue
        a = line.split('STUDY_SAMPLE ')[1].split()
        assert len(a) == 12, a
        cases[a[0]].append(dict(t=float(a[1]), x=float(a[2]), y=float(a[3]), z=float(a[4]),
            ground=a[5] == 'true', swimming=a[6] == 'true', group=a[7], phase=a[8],
            clock=float(a[9]), active=a[10], yaw=float(a[11])))
    # The stream has 12 columns: case + time/XYZ + flags + owner/phase/clock + active/yaw.
    if stop_only:
        rows = cases['stop']
        assert ready == {'stop'} and witnesses == {'stop'}
        bridge = [r for r in rows if r['phase'] == 'surface']
        assert len(bridge) > 3 and all(r['swimming'] for r in bridge), 'no native bridge'
        assert rows[-1]['group'] == 'nil' and rows[-1]['active'] == 'idleswim', 'stale forward Swim after stop'
        output.write_text(json.dumps(dict(status='PASS SCOPED NATIVE STOP DURING SURFACE BRIDGE',
            original_robert_sex='male' if male else 'female',
            log_sha256=hashlib.sha256(log.read_bytes()).hexdigest(), surface_samples=len(bridge),
            final_active=rows[-1]['active']), indent=2)+'\n')
        print('PASS native stop during Dive-to-Swim returns to idle swimming')
        return
    return validate(cases, ready, witnesses, text, log, output, male)


def validate(cases, ready, witnesses, text, log, output, male):
    assert ready == set(cases) and witnesses == set(cases), (ready, witnesses)
    result = {}
    for name, rows in cases.items():
        assert len(rows) > 80, ('missing native case', name)
        dives = [r for r in rows if r['group'] == 'requiemdive']
        bridge = [r for r in rows if r['phase'] == 'surface']
        if name in ('deep', 'low', 'idle', 'turn', 'camera'):
            assert len(dives) > 10 and len(bridge) > 10, ('missing Dive/bridge', name)
            assert all(r['swimming'] and r['active'] == r['group'] for r in bridge), name
            assert .30 < bridge[-1]['t']-bridge[0]['t'] < .49, ('bridge duration', name)
            assert bridge[-1]['clock']-bridge[0]['clock'] > .3, ('frozen bridge', name)
            assert any(r['t'] > bridge[-1]['t'] and r['group'] == 'nil' and
                       (r['active'].startswith('swim') or r['active'] == 'idleswim') for r in rows), name
            pending = [r for r in rows if r['swimming'] and r['group'] == 'requiemdive']
            assert all(0 < bridge[0]['t']-r['t'] < .05 for r in pending), ('stale Dive after water flag', name)
            if name == 'low': assert 128 <= rows[0]['z'] < 132, 'not a half-height cliff'
            if name == 'idle': assert bridge[0]['group'] == 'requiemdive_idleswim'
        else:
            assert not dives and not bridge, ('incorrect Dive/bridge', name)
        if name in ('standing', 'reverse'):
            airborne = [r for r in rows if not r['ground'] and not r['swimming']]
            assert len(airborne) > 25, ('no real flight', name)
            assert max(r['x'] for r in airborne)-min(r['x'] for r in airborne) < .01, 'midair strafe'
            if name == 'standing':
                assert max(r['y'] for r in airborne)-min(r['y'] for r in airborne) < .01, 'stationary launch moved'
                assert any(r['ground'] and abs(r['x']) > 5 for r in rows), 'ground controls did not return'
            else:
                assert airborne[-1]['y']-airborne[0]['y'] > 100, 'reverse input removed launch inertia'
                assert max(r['yaw'] for r in airborne)-min(r['yaw'] for r in airborne) > 2, 'camera/body never turned'
        result[name] = dict(samples=len(rows), dive_samples=len(dives), surface_samples=len(bridge),
                            surface_seconds=bridge[-1]['t']-bridge[0]['t'] if bridge else None)
    report = dict(status='PASS SCOPED NATIVE', original_robert_sex='male' if male else 'female',
        log_sha256=hashlib.sha256(log.read_bytes()).hexdigest(), cases=result,
        limits=['Private OpenMW 0.51 fixture, original Robert; production fall GMSTs but isolated resource/input boundary',
                'No full-profile/current-save/equipment/natural-terrain or visual user acceptance claim'])
    output.write_text(json.dumps(report, indent=2)+'\n')
    print('PASS native low cliff, moving/idle Dive-to-Swim, camera, shallow exclusion; standing/moving inertial flight with opposing input and yaw; original Robert', report['original_robert_sex'])


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('log', type=Path)
    p.add_argument('--output', required=True, type=Path)
    p.add_argument('--male', action='store_true')
    p.add_argument('--stop-only', action='store_true')
    a = p.parse_args()
    main(a.log, a.output, a.male, a.stop_only)
