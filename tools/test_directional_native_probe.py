"""Validate recorded native directional playback; does not automate the UI."""
import argparse
import json
import math
from pathlib import Path

from build_offhand_throw_animation import read_kf, animation_keys

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT/'docs/assets/directional_jog_20261120'


def main(log, output=None, lifecycle=False):
    text = log.read_text()
    assert 'Lua error' not in text
    assert 'DIRECTIONAL_READY\tfalse' in text, 'expected original female Robert PLAYER'
    assert 'DIRECTIONAL_COMPLETE' in text
    rows = {}
    for line in text.splitlines():
        if 'DIR_SAMPLE ' not in line:
            continue
        raw = line.split('DIR_SAMPLE ', 1)[1].split()
        t = float(raw[0])
        if t > 28:
            continue
        rows.setdefault(raw[1], []).append(dict(t=t, speed=float(raw[2]),
            current_speed=float(raw[3]), group=raw[5], clock=float(raw[6]),
            position=tuple(map(float, raw[7:10]))))
    build = json.loads((BASE/'build_receipt.json').read_text())
    cfg = json.loads((ROOT/'tools/animation_assets/directional_run_trial.json').read_text())
    velocities = {row['key']: receipt['native_velocity']
                  for row, receipt in zip(cfg['clips'], build['clips'])}
    markers = animation_keys(read_kf((BASE/'directional_run.kf').read_bytes()))
    expected = {'idle': 'idle', 'run': 'runforward', 'fast': 'requiemsprintforward',
                'fastDiagonal': 'requiemsprintforward', 'fpBack': 'runback',
                'returnBack': 'requiemjogback', 'armedDiagonal': 'runforwardhh', 'stop': 'idle',
                'releaseDiagonal': 'requiemjogforwardleft'}
    expected.update({row['key']: row['profile']['animationGroup'] for row in cfg['clips']})
    result = {}
    for stage, group in expected.items():
        samples = rows[stage]
        # End of each two-second window, after native turn/ramp/settling.
        end = samples[-1]['t']
        stable = [s for s in samples if s['t'] > end-.6]
        assert len(stable) > 40, stage
        assert {s['group'] for s in stable} == {group}, (stage, {s['group'] for s in stable})
        info = dict(group=group, samples=len(stable), final_speed=stable[-1]['current_speed'])
        if group.startswith('requiemjog'):
            period = markers[group+': loop stop']-markers[group+': loop start']
            elapsed = stable[-1]['t']-stable[0]['t']
            advance = sum((b['clock']-a['clock']+period/2) % period-period/2
                          for a, b in zip(stable, stable[1:]))
            key = ('back' if stage == 'returnBack' else
                   'forwardLeft' if stage == 'releaseDiagonal' else stage)
            want = sum(s['speed'] for s in stable)/len(stable)/velocities[key]
            measured = advance/elapsed
            assert abs(measured-want) < .015, (stage, measured, want)
            a, b = stable[0]['position'], stable[-1]['position']
            dx, dy = b[0]-a[0], b[1]-a[1]
            distance = math.hypot(dx, dy)
            assert distance > 60, (stage, distance)
            if key == 'back':
                assert dy < 0 and abs(dx) < 1, (stage, dx, dy)
            else:
                assert dx*(-1 if key.endswith('Left') else 1) > 0
                assert dy*(1 if key.startswith('forward') else -1) > 0
                assert abs(abs(dx/dy)-1) < .03, (stage, dx, dy)
            info.update(clock_rate=measured, expected_clock_rate=want,
                        observed_horizontal_speed=distance/elapsed)
        result[stage] = info
    report = dict(status='PASS BOUNDED NATIVE PLAYER PROBE', engine='OpenMW 0.51.0',
        body='Unmodified original Robert female Dark Elf; native head and underwear',
        stages=result, lua_errors=0,
        limits=['Private flat-floor fixture with actual Requiem movement/presenter',
                'Private sprint input/resource interface; not full-profile payment proof',
                'Male skin offline only; full equipment/terrain/current-save replay untested',
                'Manual native stills are visual evidence, not continuous foot-plant certification'])
    if lifecycle:
        states = {}
        for line in text.splitlines():
            if 'LIFE_STATE' not in line:
                continue
            raw = line.split('LIFE_STATE', 1)[1].split()
            if float(raw[0]) <= 28:
                states.setdefault(raw[1], []).append(raw)
        checks = {}
        for stage in ('back', 'backLeft', 'backRight', 'fpBack', 'returnBack'):
            samples = states[stage]
            end = float(samples[-1][0])
            stable = [r for r in samples if float(r[0]) > end-.6]
            assert all(r[2]=='false' and r[3]=='BACKWARD' and float(r[4])==0 for r in stable), stage
            checks[stage] = 'Held Sprint rejected; ordinary Run, no Sprint momentum'
        for stage in ('forwardLeft', 'forwardRight', 'backLeft', 'backRight', 'fastDiagonal'):
            samples = states[stage]
            end = float(samples[-1][0])
            stable = [r for r in samples if float(r[0]) > end-.6]
            assert len({r[5] for r in stable}) == 1, (stage, 'custom group replayed during steady input')
            checks[stage] = checks.get(stage, '')+'; stable custom play count'
        assert all(r[2]=='true' for r in states['fastDiagonal']), 'forward diagonal Sprint lost permission'
        assert any('LIFE_FRAME' in l and '\tstop\tfalse\tnil\tidle\t' in l for l in text.splitlines())
        report['lifecycle'] = checks
        report['limits'].append('Inventory opened during motion retained the paused world render pose; visible Idle returned after closing/Stop. Final inventory-after-stop visual capture not completed (CUA unavailable).')
    target = output or BASE/'native_validation/validation.json'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(report, indent=2)+'\n')
    print('PASS native: five directions and advancing clocks, signed diagonal travel, Fast/tail, FP/TP recovery, armed diagonal fallback, idle; no Lua errors')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('log', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--lifecycle', action='store_true')
    args = parser.parse_args()
    main(args.log, args.output, args.lifecycle)
