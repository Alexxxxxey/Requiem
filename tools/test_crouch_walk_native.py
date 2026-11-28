"""Verify native crouch playback, signed travel and restoration on original Robert."""
import argparse
from collections import defaultdict
import gzip
import json
from pathlib import Path

import numpy as np

from build_crouch_walk import OUTPUT, SOURCE
from build_offhand_throw_animation import read_kf, animation_keys

EXPECTED = {
    'stand': 'idle', 'idle': 'requiemcrouchidle', 'forward': 'requiemcrouchforward',
    'fast': 'requiemcrouchrunforward', 'resumed': 'requiemcrouchforward', 'diagonal': 'requiemcrouchforward',
    'right': 'requiemcrouchrightforward', 'left': 'requiemcrouchleftforward', 'back': 'requiemcrouchback',
    'leftFast': 'requiemcrouchrunleftforward', 'leftResumed': 'requiemcrouchleftforward',
    'rightFast': 'requiemcrouchrunrightforward', 'fastDiagonal': 'requiemcrouchrunforward',
    'backFast': 'requiemcrouchrunback', 'backDiagonal': 'requiemcrouchrunback',
    'idleRunHeld': 'requiemcrouchidle', 'first': 'sneakforward',
    'third': 'requiemcrouchrunforward', 'drawWeapon': 'sneakforwardhh', 'sheathe': 'requiemcrouchrunforward',
    'finalIdle': 'requiemcrouchidle', 'exit': 'idle',
    'ordinaryWalk': 'walkback', 'ordinaryRun': 'runforward', 'ordinaryBack': 'requiemjogback',
}


def check(path, sex):
    log = gzip.decompress(path.read_bytes()).decode() if path.suffix == '.gz' else path.read_text()
    assert 'WALK_COMPLETE' in log and 'Quitting peacefully' in log and ' E]' not in log
    assert log.split('WALK_READY', 1)[1].split()[0] == ('true' if sex == 'male' else 'false')
    keys = animation_keys(read_kf(OUTPUT.read_bytes()))
    clips = json.loads((SOURCE/'build.json').read_text())['clips']
    samples = defaultdict(list)
    idle_starts = defaultdict(list)
    starts = defaultdict(list)
    step_events = defaultdict(list)
    for line in log.splitlines():
        if '\tSIDE_KEY\t' in line and '\tsoundgen\t' in line:
            stage, _, foot, clock = line.split('\tSIDE_KEY\t')[1].split()
            step_events[stage].append((foot, float(clock)))
        if '\tCROUCH_PLAY\t' in line:
            stage, t, group, phase = line.split('\tCROUCH_PLAY\t')[1].split()
            starts[stage].append((float(t), group, float(phase)))
        if '\tCROUCH_IDLE_START\t' in line:
            stage, t = line.split('\tCROUCH_IDLE_START\t')[1].split()
            idle_starts[stage].append(float(t))
        if '\tCROUCH ' in line:
            t, stage, group, clock, x, y, z, speed = line.split('\tCROUCH ')[1].split()
            samples[stage].append((float(t), group, float(clock), float(x), float(y), float(z), float(speed)))
    assert set(samples) == set(EXPECTED)
    results = {}
    for stage, group in EXPECTED.items():
        rows = [r for r in samples[stage] if r[0] - samples[stage][0][0] > .5]
        assert len(rows) >= 12 and {r[1] for r in rows} == {group}, (stage, {r[1] for r in rows})
        values = np.array([[r[0], *r[2:]] for r in rows])
        time, clock, x, y, z, speed = values.T
        assert np.all(abs(z - 1) < .01)
        delta = np.array([x[-1] - x[0], y[-1] - y[0]])
        row = dict(group=group, samples=len(time), mean_speed=round(speed.mean(), 2))
        assert all(t < time[0] for t, _, _ in starts[stage]), (stage, starts[stage])
        if group in ('idle', 'requiemcrouchidle'):
            assert np.linalg.norm(delta) < .02 and speed.max() < .01
            if group == 'requiemcrouchidle':
                assert len(idle_starts[stage]) == 1, (sex, stage, idle_starts[stage])
                period = clips['idle']['duration']
                continuous = np.unwrap(clock*2*np.pi/period)*period/(2*np.pi)
                assert np.max(abs(continuous-continuous[0] - (time-time[0]))) < .035, stage
                row['idle_starts'] = len(idle_starts[stage])
        else:
            axis = {'right': (1,0), 'rightFast': (1,0), 'left': (-1,0), 'leftFast': (-1,0),
                    'leftResumed': (-1,0), 'diagonal': (1,1), 'fastDiagonal': (1,1),
                    'back': (0,-1), 'backFast': (0,-1), 'backDiagonal': (-1,-1),
                    'ordinaryWalk': (0,-1), 'ordinaryBack': (0,-1)}.get(stage, (0,1))
            assert delta @ axis / (np.linalg.norm(delta)*np.linalg.norm(axis)) > .998, (stage, delta)
            assert speed.min() > 0 and np.ptp(clock) > .15
            if stage in ('forward', 'fast', 'backFast', 'backDiagonal', 'ordinaryWalk', 'ordinaryRun', 'ordinaryBack'):
                settled = time >= time[-1] - .9
                travel = np.hypot(np.ptp(x[settled]), np.ptp(y[settled])) / np.ptp(time[settled])
                row['settled_travel_per_second'] = round(float(travel), 2)
                row['settled_actor_speed'] = round(float(np.median(speed[settled])), 2)
            if group.startswith('requiemcrouch'):
                clip = group.removeprefix('requiemcrouch')
                if clip not in clips:  # Native yaw-compensated lateral variant.
                    clip = clip.removesuffix('forward').removesuffix('back')
                a, b = [keys[group + ': loop ' + k] for k in ('start','stop')]
                continuous = np.unwrap((clock-a)*2*np.pi/(b-a)) * (b-a)/(2*np.pi)
                # On a lateral reversal the engine decelerates before turning.
                # Compare clock travel against the integral of measured speed.
                slope = speed/clips[clip]['speed']
                expected = np.cumsum((slope[1:] + slope[:-1])*.5*np.diff(time))
                assert np.max(abs(continuous[1:]-continuous[0]-expected)) < .035, stage
                rate = (continuous[-1]-continuous[0])/(time[-1]-time[0])
                row['clock_rate'] = round(float(rate), 4)
                if stage == 'fast':
                    row['mean_step_seconds'] = round(float((b-a)/(2*rate)), 4)
                if stage in ('leftFast', 'rightFast'):
                    events = [(foot, t) for foot, t in step_events[stage] if a <= t <= b]
                    assert {foot for foot, _ in events} == {'left', 'right'}, (stage, events)
                    assert all(u[0] != v[0] for u, v in zip(events, events[1:])), (stage, events)
                    cues = clips[clip]['footstep_phases']
                    error = max(abs(t - (a + (b-a)*cues[foot[0].upper()])) for foot, t in events)
                    assert error < .025, (stage, error)
                    row['footsteps'] = len(events)
                    row['max_cue_error_clip_seconds'] = round(error, 4)
        results[stage] = row
    assert results['forward']['mean_speed'] < results['fast']['mean_speed'] < results['ordinaryRun']['mean_speed']
    assert .50 < results['fast']['mean_step_seconds'] < .53
    rear = results['backFast']['settled_actor_speed']
    assert results['back']['mean_speed'] < rear < results['ordinaryBack']['settled_actor_speed']
    assert rear < results['backDiagonal']['settled_actor_speed'] < results['fast']['settled_actor_speed']
    # OpenMW applies the character's native movement scale to world travel.
    walk = results['ordinaryWalk']
    scale = walk['settled_travel_per_second'] / walk['settled_actor_speed']
    for stage in ('forward', 'fast', 'backFast', 'backDiagonal', 'ordinaryRun', 'ordinaryBack'):
        row = results[stage]
        assert abs(row['settled_travel_per_second'] / row['settled_actor_speed'] - scale) < .025, stage
    for old, new, direction in [('forward', 'fast', 'forward'), ('fast', 'resumed', 'forward'),
                                ('left', 'leftFast', 'left'), ('leftFast', 'leftResumed', 'left'),
                                ('back', 'backFast', 'back')]:
        t, group, start_phase = starts[new][0]
        assert group == EXPECTED[new]
        last_t, old_group, clock, _, _, _, speed = samples[old][-1]
        run_clip = clips['run' + direction]
        switching_to_run = 'crouchrun' in group
        source = clips[direction] if switching_to_run else run_clip
        offset = run_clip['walk_to_run_phase_offset'] * (1 if switching_to_run else -1)
        loop_start = keys[old_group + ': loop start']
        expected_phase = (clock - loop_start + (t - last_t) * speed / source['speed']) / source['duration'] + offset
        phase_error = abs((start_phase - expected_phase + .5) % 1 - .5)
        assert phase_error < .035, (old, new, start_phase, expected_phase)
        results[new]['gait_change_phase_error'] = round(phase_error, 4)
    return results


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--male', required=True, type=Path)
    parser.add_argument('--female', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    result = {sex: check(getattr(args, sex), sex) for sex in ('male', 'female')}
    args.output.write_text(json.dumps(result, indent=2)+'\n')
    print(f'PASS original Robert, {len(EXPECTED)} stages per sex, group selection, clock and signed travel')
