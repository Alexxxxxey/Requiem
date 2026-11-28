"""Check shipped run geometry channels and native root-motion contract."""
import json
import argparse
import re
from pathlib import Path
import sys

import numpy as np
from scipy.spatial.transform import Rotation
from scipy.spatial import cKDTree

from build_kimodo_run_animation import build, ROOT, CHANGE, periodic, selected_trial
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value


def world_pose(channels, stamp, rig, bind):
    world = {}

    def pose(name):
        if name in world:
            return world[name]
        parent = rig[name]['parent']
        local = np.linalg.inv(bind[parent])@bind[name] if parent else bind[name].copy()
        if name in channels:
            q = boundary_value(channels[name][0], stamp, None)
            p = boundary_value(channels[name][1], stamp, None)
            if q is not None:
                local[:3, :3] = Rotation.from_quat(np.array(q)[[1, 2, 3, 0]]).as_matrix()
            if p is not None:
                local[:3, 3] = p
        world[name] = pose(parent)@local if parent else local
        return world[name]

    for name in rig:
        pose(name)
    return world


def intersecting_triangles(left, right):
    """Sphere/AABB broad phase, then triangle SAT including coplanar axes."""
    ca, cb = left.mean(axis=1), right.mean(axis=1)
    ra = np.linalg.norm(left-ca[:, None], axis=2).max(axis=1)
    rb = np.linalg.norm(right-cb[:, None], axis=2).max(axis=1)
    neighbors = cKDTree(cb).query_ball_point(ca, ra+rb.max())
    ia = np.repeat(np.arange(len(left)), [len(row) for row in neighbors])
    ib = np.array([i for row in neighbors for i in row], dtype=int)
    if not len(ia):
        return []
    a, b = left[ia], right[ib]
    possible = np.all((a.min(axis=1) <= b.max(axis=1)+1e-6)
                      &(b.min(axis=1) <= a.max(axis=1)+1e-6), axis=1)
    a, b, ia, ib = a[possible], b[possible], ia[possible], ib[possible]
    if not len(a):
        return []
    ea, eb = np.roll(a, -1, axis=1)-a, np.roll(b, -1, axis=1)-b
    na, nb = np.cross(ea[:, 0], ea[:, 1]), np.cross(eb[:, 0], eb[:, 1])
    axes = np.concatenate([na[:, None], nb[:, None],
        np.cross(ea[:, :, None], eb[:, None, :]).reshape(-1, 9, 3),
        np.cross(na[:, None], ea), np.cross(nb[:, None], eb)], axis=1)
    lengths = np.linalg.norm(axes, axis=2)
    axes /= np.maximum(lengths[:, :, None], 1e-12)
    pa, pb = np.einsum('pvi,pai->pav', a, axes), np.einsum('pvi,pai->pav', b, axes)
    separated = ((pa.max(axis=2) < pb.min(axis=2)-1e-6)
                 |(pb.max(axis=2) < pa.min(axis=2)-1e-6))&(lengths > 1e-10)
    hit = ~separated.any(axis=1)
    return list(zip(ia[hit].tolist(), ib[hit].tolist()))


def main(vanilla, shipped=None, compare=None, trial=None, profile=None):
    source = vanilla.read_bytes()
    selected_motion, selected_profile = selected_trial()
    trial = trial or selected_motion
    motion = np.load(trial/'motion.npz')
    skeleton = json.loads((trial/'skeleton.json').read_text())
    art = json.loads((profile or selected_profile).read_text())
    output, receipt = build(motion, skeleton,
                            json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text()), source, art=art)
    shipped = shipped or ROOT/'Animations/xbase_anim/zz_requiem_kimodo_run.kf'
    assert output == shipped.read_bytes(), 'shipped asset differs from deterministic build'
    old, new = read_kf(source), read_kf(output)
    ot, nt = tracks(old), tracks(new)
    ok, nk = animation_keys(old), animation_keys(new)
    group = art.get('animationGroup', 'runforward')
    assert {k for k in nk if ': ' in k and not k.lower().startswith('soundgen:')} == {
        group+': '+s for s in ('start', 'loop start', 'loop stop', 'stop')}
    assert not any('Toe' in n for n in nt), 'toe helpers are absent in native actor rigs'
    a, b = [nk[group+': '+s] for s in ('loop start', 'loop stop')]
    old_a, old_b = [ok['runforward: '+s] for s in ('loop start', 'loop stop')]
    channel = nt['Bip01'][1]
    p0, p1 = [np.array(boundary_value(channel, t, ())) for t in (a, b)]
    velocity = np.linalg.norm((p1-p0)[:2])/(b-a)
    assert abs(velocity-receipt['native_root_velocity']) < .001
    old_y0 = boundary_value(ot['Bip01'][1], ok['runforward: start'], ())[1]
    for t in np.linspace(0, a, 12):
        y = boundary_value(channel, t, ())[1]
        old_y = boundary_value(ot['Bip01'][1], ok['runforward: start']+t, ())[1]-old_y0
        # Original TCB entrance sampled into 60Hz linear keys.
        assert abs(y-old_y) < .05, (t, y, old_y)
    for bone, channels in nt.items():
        for ci, ch in enumerate(channels):
            for time, value, _ in ch[1]:
                assert np.isfinite(value).all(), bone
                if ci == 0: assert abs(np.linalg.norm(value)-1) < 2e-6, bone
            if bone != 'Bip01' and ch[1]:
                va, vb = (boundary_value(ch, t, ()) for t in (a, b))
                assert np.allclose(va, vb, atol=1e-5), bone
    # Reconstruct the written KF, independently of the author's IK layout.
    # A longer stride must not lengthen legs or disconnect either hip branch.
    body = json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    rig = body['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    limb_pairs = [(f'Bip01 {s} {x}', f'Bip01 {s} {y}') for s in ['L', 'R']
                  for x, y in [('Thigh', 'Calf'), ('Calf', 'Foot')]]
    leans, yaw = [], {'L': [], 'R': []}
    gait = {s: {'knee_flex': [], 'thigh_forward': [], 'ankle_height': []} for s in ['L', 'R']}
    previous_kf = read_kf(compare.read_bytes()) if compare else None
    previous = tracks(previous_kf) if previous_kf else None
    source_timing = art.get('timingMode') == 'source'
    source_channels = nt
    depression = art.get('clavicleDepressionDegrees', 0.)
    if depression:
        # Explicit shoulder art changes the arm's global directions. Keep the
        # original source-direction test strict on the unrelaxed reference;
        # the separate posture contract checks the exact intended correction.
        unrelaxed, _ = build(motion, skeleton, body, source,
                            art=dict(art, clavicleDepressionDegrees=0.))
        source_channels = tracks(read_kf(unrelaxed))
    if source_timing:
        source_duration = (art['lastFrame']-art['firstFrame'])/skeleton['fps']
        assert abs((b-a)-source_duration) < 2e-7, 'original source cadence lost'
        assert not art['poseRefinementsEnabled'] and receipt['effective_stride_gain'] == 1
        assert abs((p1-p0)[1]-receipt['stride_units']) < 2e-5
        balance = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
        if art.get('movementMode') == 'sprint':
            ratio = float(re.search(r'playerRunSpeedMultiplier\s*=\s*([\d.]+)', balance)[1])\
                *float(re.search(r'sprintSpeedMultiplier\s*=\s*([\d.]+)', balance)[1])
            configured_velocity = float(re.search(r'sprintAnimation\s*=\s*\{.*?nativeVelocity\s*=\s*([\d.]+)', balance, re.S)[1])
            configured_group = re.search(r'sprintAnimation\s*=\s*\{.*?group\s*=\s*\x27([^\x27]+)', balance, re.S)[1]
            assert configured_group == group and abs(configured_velocity-velocity) < .001
        else:
            ratio = float(re.search(r'ordinaryRun\s*=\s*\{\s*playerSpeedMultiplier\s*=\s*([\d.]+)', balance)[1])
        # Current native neutral Walk is130 (GMST100..200, neutral Speed30).
        # The real adapter/inversion and ramp are exercised by the Lua suite.
        assert abs(130*ratio-velocity) < .001, 'ordinary Run and source KF calibration disagree'
        assert abs(receipt['stride_units']/(130*ratio)-source_duration) < 1e-7
        print('PASS original source cadence %.6fs at neutral %s %.6f units/s; no pose/stride refinement' %
              (source_duration, art.get('movementMode', 'Run'), 130*ratio))
    widths, knee_widths = [], []
    outward = {s: [] for s in ['L', 'R']}
    sagittal_errors = []
    direction_errors = []
    source_directions = {}
    for bone, child in skeleton.get('direction_children', {}).items():
        indices = [skeleton['names'].index(skeleton['native_bone_map'][name]) for name in [bone, child]]
        points = motion['posed_joints'][art['firstFrame']:art['lastFrame']+1]
        source_directions[bone] = periodic((points[:, indices[1]]-points[:, indices[0]])@CHANGE.T,
                                           np.linspace(0, 1, 121))
    if previous:
        previous_keys = animation_keys(previous_kf)
        previous_group = group if group+': loop start' in previous_keys else 'runforward'
        previous_a, previous_b = [previous_keys[previous_group+': '+s] for s in ('loop start', 'loop stop')]
        for name in nt:
            if source_timing:
                # This revision retimes the original full pose and root travel;
                # it must never slip an IK/style change into that retiming.
                for ci, (new_ch, old_ch) in enumerate(zip(nt[name], previous[name])):
                    if depression and name.endswith(' Clavicle') and ci == 0:
                        continue
                    assert new_ch[0] == old_ch[0]
                    assert [v for _, v, _ in new_ch[1]] == [v for _, v, _ in old_ch[1]], ('pose changed', name)
            elif not any(' '+s+' '+part in name for s in ['L', 'R'] for part in ['Thigh', 'Calf', 'Foot']):
                # Historical width correction retains exact non-leg channels.
                assert nt[name] == previous[name], ('unexpected channel change', name)
    for index, (phase, stamp) in enumerate(zip(np.linspace(0, 1, 121), np.linspace(a, b, 121))):
        world = world_pose(nt, stamp, rig, bind)
        source_world = world_pose(source_channels, stamp, rig, bind) if depression else world
        pose = world.__getitem__
        previous_stamp = previous_a+phase*(previous_b-previous_a) if previous and source_timing else stamp
        prev_world = world_pose(previous, previous_stamp, rig, bind) if previous else None
        for bone, directions in source_directions.items():
            child = skeleton['direction_children'][bone]
            actual = (source_world[child]-source_world[bone])[:3, 3]
            expected = directions[index]
            error = float(np.degrees(np.arccos(np.clip(actual@expected/np.linalg.norm(actual)/np.linalg.norm(expected), -1, 1))))
            direction_errors.append(error)
        widths.append(pose('Bip01 R Foot')[0, 3]-pose('Bip01 L Foot')[0, 3])
        knee_widths.append(pose('Bip01 R Calf')[0, 3]-pose('Bip01 L Calf')[0, 3])
        for x, y in limb_pairs:
            assert abs(np.linalg.norm((pose(x)-pose(y))[:3, 3])-np.linalg.norm((bind[x]-bind[y])[:3, 3])) < 2e-4
        trunk = (pose('Bip01 Spine2')-pose('Bip01 Pelvis'))[:3, 3]
        leans.append(np.degrees(np.arctan2(trunk[1], trunk[2])))
        for side in ['L', 'R']:
            hip, knee, ankle = [pose('Bip01 '+side+' '+s)[:3, 3] for s in ['Thigh', 'Calf', 'Foot']]
            upper, lower = knee-hip, ankle-knee
            outward[side].append((1 if side == 'R' else -1)*(ankle[0]-hip[0]))
            gait[side]['knee_flex'].append(float(np.degrees(np.arccos(np.clip(upper@lower/np.linalg.norm(upper)/np.linalg.norm(lower), -1, 1)))))
            gait[side]['thigh_forward'].append(float(np.degrees(np.arctan2(upper[1], -upper[2]))))
            gait[side]['ankle_height'].append(float(ankle[2]))
            foot, toe = ['Bip01 '+side+' '+s for s in ('Foot', 'Toe0')]
            forward = (pose(toe)-pose(foot))[:3, 3]
            if np.linalg.norm(forward[:2]) > .7*np.linalg.norm(forward):
                yaw[side].append(abs(np.degrees(np.arctan2(forward[0], forward[1]))))
            if prev_world:
                old_foot = prev_world[foot]
                assert np.allclose(pose('Bip01 '+side+' Thigh')[:3, 3],
                                   prev_world['Bip01 '+side+' Thigh'][:3, 3], atol=2e-4)
                assert np.allclose(pose(foot)[:3, :3], old_foot[:3, :3], atol=2e-4), (side, phase)
                error = float(np.max(abs(pose(foot)[1:3, 3]-old_foot[1:3, 3])))
                sagittal_errors.append(error)
                assert error < .025, ('forward/vertical ankle drift', side, phase, error)
    if art['poseRefinementsEnabled']:
        assert 2 < np.mean(leans) < 12, leans
        assert all(np.mean(values) < 15 for values in yaw.values()), yaw
        for side, measurements in gait.items():
            assert max(measurements['knee_flex']) > 100, (side, measurements)
            assert 45 < max(measurements['thigh_forward']) < 70, (side, measurements)
            assert max(measurements['ankle_height']) > 40, (side, measurements)
        assert min(widths) > 11 and min(knee_widths) > 10, (min(widths), min(knee_widths))
        assert 14 < np.mean(widths) < 16, np.mean(widths)
        assert abs(np.mean(outward['L'])-np.mean(outward['R'])) < .1, outward
        assert all(r['reach_limited_samples'] == 0 for r in receipt['lateral_refinement'].values())
    if direction_errors:
        assert max(direction_errors) < 2, ('source joint direction mismatch', max(direction_errors))
        print('PASS source limb/torso directions%s: maximum %.5f degrees difference' %
              (' on unrelaxed reference; explicit clavicle correction checked separately' if depression else '', max(direction_errors)))
    # Check real unmodified Robert leg surfaces, including entrance and exit.
    # Positive separation by an X plane is sufficient to exclude intersection
    # at these samples, unlike a nearest-vertex distance assertion.
    inverse_bind = {name: np.linalg.inv(matrix) for name, matrix in bind.items()}
    leg_meshes = []
    for row in body['meshes']:
        if any(part in row['name'] for part in ['Upper Leg', 'Knee', 'Ankle', 'Foot']):
            vertices = np.array(row['vertices'])
            faces = np.array(row['faces'])
            left = vertices[:, 0] < 0
            assert np.all(left[faces].all(axis=1)|(~left[faces]).all(axis=1)), row['name']
            leg_meshes.append((row, np.column_stack([vertices, np.ones(len(vertices))]), left,
                               faces[left[faces].all(axis=1)], faces[(~left[faces]).all(axis=1)]))
    skin_gaps = []
    exact_poses = 0
    for stamp in np.linspace(nk[group+': start'], nk[group+': stop'], 241):
        world = world_pose(nt, stamp, rig, bind)
        left_edges, right_edges = [], []
        left_triangles, right_triangles = [], []
        for row, vertices, left, left_faces, right_faces in leg_meshes:
            posed = np.zeros((len(vertices), 3))
            for bone, entries in row['weights'].items():
                entries = np.array(entries)
                ids, weights = entries[:, 0].astype(int), entries[:, 1]
                posed[ids] += (vertices[ids]@(world[bone]@inverse_bind[bone]).T)[:, :3]*weights[:, None]
            left_edges.append(posed[left, 0].max())
            right_edges.append(posed[~left, 0].min())
            left_triangles.append(posed[left_faces])
            right_triangles.append(posed[right_faces])
        skin_gaps.append(min(right_edges)-max(left_edges))
        if skin_gaps[-1] <= 0:
            exact_poses += 1
            hits = intersecting_triangles(np.concatenate(left_triangles), np.concatenate(right_triangles))
            assert not hits, ('Robert leg-surface intersection', float(stamp), len(hits), hits[:3])
    print('PASS recovery metrics '+json.dumps({s:{k:round(max(v), 2) for k,v in values.items()} for s,values in gait.items()}))
    print('PASS lateral joint centers: ankle width min/mean %.3f/%.3f; knee minimum %.3f; outward L/R %.3f/%.3f' %
          (min(widths), np.mean(widths), min(knee_widths), np.mean(outward['L']), np.mean(outward['R'])))
    print('PASS original Robert leg surfaces:241 full-clip poses, X gap minimum %.6f units; triangle SAT used for%d overlapping projections' % (min(skin_gaps), exact_poses))
    if previous:
        print('PASS previous-KF %s, hip anchors and foot orientation retained; max forward/vertical ankle drift %.6f units' %
              ('non-clavicle local pose/root values at matched loop phase' if depression else
               'all pose/root values at matched loop phase' if source_timing else 'root/non-leg channels', max(sagittal_errors)))
    print('PASS native FK: constant leg lengths; forward trunk %.2f degrees; projected foot yaw L/R %.2f/%.2f degrees' %
          (np.mean(leans), np.mean(yaw['L']), np.mean(yaw['R'])))
    print('PASS deterministic KF; native markers/bones; normalized finite tracks; closed local loop; configured native forward velocity and vanilla entrance')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vanilla', type=Path)
    parser.add_argument('--asset', type=Path)
    parser.add_argument('--compare', type=Path)
    parser.add_argument('--trial', type=Path)
    parser.add_argument('--profile', type=Path)
    args = parser.parse_args()
    main(args.vanilla, args.asset, args.compare, args.trial, args.profile)
