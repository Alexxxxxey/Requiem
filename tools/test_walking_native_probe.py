"""Read an instrumented OpenMW Walking trial log; no game control or launch."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

ENDS = dict(idle=2, walk=8, run=11, walkAfterRun=16, stop=18,
            fpWalk=21, tpWalk=24, finalIdle=26)
BACKWARD_ENDS = dict(idle=2, walk=5, walkBack=8, run=11,
    walkAfterRun=14, backAfterForward=17, stop=19, fpBack=22, tpBack=25, finalIdle=27)


def main(path, output, male, backward=False, stock_forward=False):
    text = path.read_text()
    assert 'WALK_COMPLETE' in text, 'native probe did not complete'
    assert not any(' E]' in line for line in text.splitlines()), 'native errors; inspect the log'
    marker = next(line.split('WALK_READY')[1].strip() for line in text.splitlines() if 'WALK_READY' in line)
    assert marker == ('true' if male else 'false'), ('wrong original Robert sex', marker)
    ends = BACKWARD_ENDS if backward else ENDS
    rows = {name: [] for name in ends}
    for line in text.splitlines():
        if 'WALK_SAMPLE ' not in line:
            continue
        values = line.split('WALK_SAMPLE ')[1].split()
        assert len(values) == 11, values
        t, stage, group = float(values[0]), values[1], values[2]
        if ends[stage]-1.2 < t < ends[stage]-.15:
            rows[stage].append((t, group, *map(float, values[3:])))
    result = {}
    for stage, samples in rows.items():
        assert len(samples) > 20, ('missing stable stage', stage, len(samples))
        rearward = stage in ('walkBack', 'backAfterForward', 'fpBack', 'tpBack')
        first_person = stage in ('fpWalk', 'fpBack')
        group = 'idle' if stage in ('idle', 'stop', 'finalIdle') else 'runforward' if stage == 'run' else 'walkback' if rearward else 'walkforward'
        assert {row[1] for row in samples} == {group}, (stage, {row[1] for row in samples})
        numbers = np.array([[row[0], *row[2:]] for row in samples])
        # t / Walk speed / current speed / clock / loop a / loop b / x y z
        expected_speed = 0 if group == 'idle' else 245.502581 if group == 'runforward' else 130
        # The existing speed adapter approaches the native stat through float
        # feedback; retain measured ranges rather than demanding bit-exact130.
        assert np.max(abs(numbers[:, 2]-expected_speed)) < max(.015, expected_speed*.002), (stage, numbers[:, 2])
        assert np.max(abs(numbers[:, 8]-1)) < .01, 'missing floor/falling fixture'
        row = dict(samples=len(samples), group=group, current_speed_range=[numbers[:, 2].min().item(), numbers[:, 2].max().item()])
        if group in ('walkforward', 'walkback'):
            assert np.max(abs(numbers[:, 1]-130)) < .26
            native_male_walk = stock_forward and male and not rearward and not first_person
            if first_person:
                a, b = (210.400009, 211.400009) if rearward else (209.066666, 210.066666)
            elif native_male_walk:
                a, b = 149.066666, 150.066666
            else:
                a, b = 0, 37/30 if rearward else 29/30
            assert np.max(abs(numbers[:, 4]-a)) < 1e-5 and np.max(abs(numbers[:, 5]-b)) < 1e-5, (stage, 'wrong asset/bank keys')
            assert np.all((numbers[:, 3] >= a-.001) & (numbers[:, 3] <= b+.001))
            clock = np.unwrap((numbers[:, 3]-a)*2*np.pi/(b-a))*(b-a)/(2*np.pi)
            rate = float(np.polyfit(numbers[:, 0], clock, 1)[0])
            native_velocity = 154.06388855 if native_male_walk else 93.789220324 if rearward else 131.4983995
            expected_rate = None if first_person else 130/native_velocity
            assert rate > .8, (stage, 'frozen walking clock', rate)
            if expected_rate:
                assert abs(rate-expected_rate) < .015, (stage, rate, expected_rate)
            assert (numbers[-1, 7]-numbers[0, 7])*(-1 if rearward else 1) > 50, (stage, 'wrong/no signed physics travel')
            row.update(loop=[a, b], measured_clock_rate=rate,
                       measured_world_y_rate=float(np.polyfit(numbers[:, 0], numbers[:, 7], 1)[0]))
        result[stage] = row
    report = dict(status='PASS SCOPED NATIVE WALKING PLAYBACK',
        original_robert_sex='male' if male else 'female',
        third_person_forward_source='native' if stock_forward and male else 'Walking FBX',
        log_sha256=hashlib.sha256(path.read_bytes()).hexdigest(), stages=result,
        limits=['Private OpenMW0.51 flat-floor profile with original Robert body and real Requiem movement owner',
                'Private resource/readiness/input boundaries; not full-profile payment or save replay',
                'Animation clocks, groups and physics only; no native visual/foot-surface capture',
                'Gear, terrain, other directions/rigs, continuous sliding and user appearance acceptance remain untested'])
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2)+'\n')
    print('PASS native', report['original_robert_sex'], 'forward/backward Walking' if backward else 'Walking/Run/Walk', 'Stop->Idle and FP/TP; advancing source-time clock; no engine/Lua errors')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('log', type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--male', action='store_true')
    parser.add_argument('--backward', action='store_true')
    parser.add_argument('--stock-forward', action='store_true', help='Expect the original third-person forward Walk on a male actor')
    args = parser.parse_args()
    main(args.log, args.output, args.male, args.backward, args.stock_forward)
