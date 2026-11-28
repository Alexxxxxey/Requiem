"""Fit an approved offline side study into the existing chair bank.

Authoring only: the ordinary chair owner/group/support-height contract stays.
Keep the seated loop. Optional contact trajectories fit both legs after
mirroring; the matched reverse exit can replace an intersecting old rise.
Preserve original standing and seated boundary poses before playback.
"""
import hashlib
import json
import math
from bisect import bisect_left
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_bed_animation import cycle_periods, encode_sequence, turn, inverse
from build_offhand_throw_animation import animation_keys, boundary_value, read_kf, tracks

ROOT = Path(__file__).resolve().parents[1]


def extract_group(bank, group, fps=60):
    """Flatten the bank's periodic controllers for bounded native/skin review."""
    parsed = read_kf(bank)
    channels, keys, periods = tracks(parsed), animation_keys(parsed), cycle_periods(parsed)
    a, b = keys[group+': start'], keys[group+': stop']
    times = sorted(set(np.linspace(a, b, math.ceil((b-a)*fps)+1).tolist()
                       +[t for k, t in keys.items() if k.startswith(group+': ')]))
    rows = {}
    for name, chs in channels.items():
        rows[name] = []
        for ch in chs:
            stamps=[r[0]for r in ch[1]]
            def value(t):
                i=bisect_left(stamps,t);window=ch[1][max(0,i-1):i+1]or ch[1][-1:]
                return boundary_value((ch[0],window),t,None)
            rows[name].append([(t-a, value(t % periods[name] if name in periods else t), ())
                               for t in times] if ch[1] else [])
    text = [(t-a, k) for k, t in keys.items() if k.startswith(group+': ')]
    return encode_sequence(rows, sorted(text))


def apply(bank, config):
    cfg = json.loads(config.read_text())
    study = ROOT/cfg['studyDirectory']
    raw = (study/'generated/robert.kf').read_bytes()
    parsed = read_kf(bank)
    original, keys, cycles = tracks(parsed), animation_keys(parsed), cycle_periods(parsed)
    source = read_kf(raw)
    incoming, source_keys = tracks(source), animation_keys(source)
    duration = max(source_keys.values())-min(source_keys.values())
    target = json.loads((study/'targets.json').read_text())
    receipt = json.loads((study/'generated/robert.json').read_text())
    assert target['profile']['seatHeight'] == cfg['seatHeight']
    scale = receipt['source_to_native_scale']
    center = target['seat_center_soma']
    seat = np.array([-center[0]*scale+receipt['lateral_origin_units'],
                     center[2]*scale, center[1]*scale-receipt['ground_offset']])
    translation = np.array([0., -cfg['rootForward'], 0.])-seat
    rig = json.loads((ROOT/cfg['bodyReference']).read_text())['bones']
    bind = {n: np.array(b['world']) for n, b in rig.items()}
    local_bind = {n: np.linalg.inv(bind[b['parent']])@bind[n] if b['parent'] else bind[n]
                  for n, b in rig.items()}

    def sample(channels, name, channel, stamp, periodic=False):
        if periodic and name in cycles:
            stamp %= cycles[name]
        return boundary_value(channels[name][channel], stamp, None)

    def rotations(channels, stamp, periodic=False):
        world = {}

        def joint(name):
            if name not in world:
                q = sample(channels, name, 0, stamp, periodic) if name in channels else None
                r = Rotation.from_quat(np.array(q)[[1, 2, 3, 0]]).as_matrix() if q is not None else local_bind[name][:3, :3]
                parent = rig[name]['parent']
                world[name] = joint(parent)@r if parent else r
            return world[name]

        for name in incoming:
            joint(name)
        return world

    neutral = rotations(original, keys['requiemchairright'+str(cfg['seatHeight'])+': start'], True)
    reflection = np.diag([-1., 1., 1.])
    times = np.linspace(0., duration, math.ceil(duration*cfg['sampleFps'])+1)
    prepared = {}
    contact_fits = []
    root_q = sample(incoming, 'Bip01', 0, 0)
    for route in cfg['routes']:
        sequence = []
        for stamp in times:
            world = rotations(incoming, stamp)
            desired = {}
            for name in incoming:
                other = name.replace(' L ', ' R ') if ' L ' in name else name.replace(' R ', ' L ')
                delta = world[other]@neutral[other].T if route == 'left' else world[name]@neutral[name].T
                desired[name] = reflection@delta@reflection@neutral[name] if route == 'left' else world[name]
            pose = {}
            for name in incoming:
                parent = rig[name]['parent']
                r = desired[parent].T@desired[name] if parent else desired[name]
                q = Rotation.from_matrix(r).as_quat()[[3, 0, 1, 2]]
                p = sample(incoming, name, 1, stamp)
                if name == 'Bip01 Pelvis':
                    # Move from the study's floor/mean-origin frame to the
                    # game's seat-root frame, then mirror in actor world X.
                    world_p = np.array(turn(root_q, p))+translation
                    if route == 'left': world_p[0] *= -1
                    p = turn(inverse(root_q), world_p)
                pose[name] = (q, p)
            sequence.append(pose)
        if cfg.get('contactTrajectory'):
            from bake_furniture_contacts import fit_trajectory
            sequence, fitted = fit_trajectory(sequence,times,rig,cfg['contactTrajectory'],route=='left')
            assert fitted['reach_limited_samples']==0, fitted
            contact_fits.append(fitted)
        prepared[route] = sequence

    rows = {name: [list(ch[1]) for ch in channels] for name, channels in original.items()}
    updates = {}
    groups = []
    for group in [key[:-7] for key in keys if key.endswith(': start')]:
        route = next((r for r in cfg['routes'] if group == 'requiemchair'+r+str(cfg['seatHeight'])
                      or group.startswith('requiemchair'+r+str(cfg['seatHeight'])+'up')
                      or group.startswith('requiemchair'+r+str(cfg['seatHeight'])+'down')), None)
        if route is None: continue
        start, old_a, old_b, old_stop = [keys[group+': '+k] for k in ('start', 'loop start', 'loop stop', 'stop')]
        new_a, new_b = start+duration, start+duration+old_b-old_a
        rise_duration = cfg.get('riseSeconds', old_stop-old_b)
        new_stop = new_b+rise_duration
        # Every chair base already has a nine-second slot. No neighbouring
        # group or cyclic limb period moves when this entry grows by0.507s.
        next_start = min((t for k, t in keys.items() if k.endswith(': start') and t > start), default=start+9)
        assert new_stop < next_start
        updates.update({group+': loop start': new_a, group+': loop stop': new_b, group+': stop': new_stop})
        groups.append(group)
        suffix = group[len('requiemchair'+route+str(cfg['seatHeight'])):]
        offset = 0 if not suffix else int(suffix[2:]) if suffix.startswith('up') else -int(suffix[4:])
        correction = np.array(turn(inverse(root_q), (0, 0, offset)))
        for name, channels in original.items():
            if offset and name != 'Bip01 Pelvis': continue
            for ci in (0, 1):
                if ci == 1 and name != 'Bip01 Pelvis': continue
                channel = channels[ci]
                if not channel[1]: continue
                entry = []
                first = np.array(sample(original, name, ci, start, True))
                last = np.array(sample(original, name, ci, old_a, True))

                def mix(a, b, weight):
                    if ci == 0 and np.dot(a, b) < 0: b = -b
                    v = (1-weight)*a+weight*b
                    return v/np.linalg.norm(v) if ci == 0 else v

                for stamp, pose in zip(times, prepared[route]):
                    value = pose[name][ci] if name in pose else sample(original, name, ci, start+stamp, True)
                    value = np.array(value)
                    if ci == 1: value = value+correction
                    blend = min(1., stamp/cfg['entryBlendSeconds']);blend *= blend*(3-2*blend)
                    value = mix(first, value, blend)
                    settle = max(0., min(1., (stamp-duration+cfg['seatedBlendSeconds'])/cfg['seatedBlendSeconds']))
                    settle *= settle*(3-2*settle)
                    value = mix(value, last, settle)
                    entry.append((start+float(stamp), tuple(value), ()))
                period = cycles.get(name)
                a = old_a % period if period else old_a
                last_original = old_b if cfg.get('riseFromEntry') else old_stop
                b = last_original % period if period else last_original
                suffix = [(start+duration+t-a, v, e) for t, v, e in channel[1] if a < t <= b]
                if cfg.get('riseFromEntry'):
                    # Use the same furniture-cleared footprint in reverse.
                    # Preserve the seated loop, not its old intersecting exit.
                    if not suffix or abs(suffix[-1][0]-new_b)>.001:
                        suffix.append((new_b, tuple(last), ()))
                    suffix += [(new_b+(new_a-t)*rise_duration/duration, v, e)
                               for t,v,e in reversed(entry[:-1])]
                elif not suffix or abs(suffix[-1][0]-new_stop) > .001:
                    suffix.append((new_stop, tuple(sample(original, name, ci, old_stop, True)), ()))
                rows[name][ci] = [row for row in rows[name][ci] if not start-.0001 <= row[0] < next_start-.0001]+entry+suffix
    for channels in rows.values():
        for ci, ch in enumerate(channels):
            ch.sort(key=lambda row: row[0])
            if ci == 0:
                for i in range(1, len(ch)):
                    if np.dot(ch[i-1][1], ch[i][1]) < 0:
                        t, v, e = ch[i];ch[i] = (t, tuple(-np.array(v)), e)
    text = [(updates.get(key, stamp), key) for key, stamp in keys.items()]
    output = encode_sequence(rows, sorted(text), cycles)
    return output, dict(status=cfg['status'], rig=cfg['rig'], groups=groups,
                        entry_seconds=duration, original_loop_and_rise_preserved=not cfg.get('riseFromEntry',False),
                        rise_from_entry=cfg.get('riseFromEntry',False),rise_seconds=rise_duration,
                        contact_fits=contact_fits,
                        study_kf_sha256=hashlib.sha256(raw).hexdigest(),
                        base_bank_sha256=hashlib.sha256(bank).hexdigest(),
                        config_sha256=hashlib.sha256(config.read_bytes()).hexdigest(),
                        output_sha256=hashlib.sha256(output).hexdigest(),
                        scope='One human tier, both sides/all support corrections; no runtime controller changes')
