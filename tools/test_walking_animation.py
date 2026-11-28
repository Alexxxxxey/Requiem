"""Verify the Walking FBX transfer on the unchanged original Robert rig."""
import argparse
import hashlib
import json
import re
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from build_kimodo_run_animation import ROOT, CHANGE, build, periodic
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value
from test_kimodo_run_animation import world_pose
from test_female_locomotion_pack import check_skin
from refine_walk_support import sole_patches
from audit_run_shoulders import metrics, summary
from test_run_shoulders import arm_torso_intersections
from build_walking_pair import fit_walk_arms, WALK_FILE
from test_walking_arm_clearance import contact_trace

BASE = ROOT/'docs/assets/mixamo_walking_20261120'
PROFILE = ROOT/'tools/animation_assets/mixamo_walking_trial.json'
SWING_BASELINE = ROOT/'docs/assets/walking_swing_20261120/before.kf'
FORWARD_REVIEW = ROOT/'docs/assets/walking_stock_male_20261120'


def shoulder_trace(data, reference, bodies, group, degrees):
    """Measure actual FK and retain unrelated channels/relative arm motion."""
    parsed, original = read_kf(data), read_kf(reference)
    channels, old = tracks(parsed), tracks(original)
    clavicles = {'Bip01 '+side+' Clavicle' for side in ('L', 'R')}
    changed = {(n, ci) for n in old for ci in range(3) if old[n][ci] != channels[n][ci]}
    assert changed == ({(n, 0) for n in clavicles} if degrees else set()), changed
    assert next(v for k, v in parsed if k == 'NiTextKeyExtraData') == next(v for k, v in original if k == 'NiTextKeyExtraData')
    keys = animation_keys(parsed)
    a, b = [keys[group+': '+s] for s in ('loop start', 'loop stop')]
    rig = bodies['female']['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    before, after, drops = [], [], []
    for t in np.linspace(a, b, 121):
        worlds = [world_pose(ch, float(t), rig, bind) for ch in (old, channels)]
        measured = [metrics({n[6:]: p[:3, 3].copy() for n, p in w.items() if n.startswith('Bip01 ')}) for w in worlds]
        before.append(measured[0]);after.append(measured[1])
        for side in ('L', 'R'):
            delta = measured[0][side]['clavicle_elevation_degrees']-measured[1][side]['clavicle_elevation_degrees']
            assert abs(delta-degrees) < .03, (side, t, delta)
            drops.append(measured[0][side]['shoulder_height_relative_neck_units']-measured[1][side]['shoulder_height_relative_neck_units'])
            clavicle = 'Bip01 '+side+' Clavicle'
            for part in ('UpperArm', 'Forearm', 'Hand'):
                bone = 'Bip01 '+side+' '+part
                relative = [np.linalg.inv(w[clavicle])@w[bone] for w in worlds]
                assert np.allclose(*relative, atol=2e-5), ('relative arm motion changed', side, part)
    skin = {}
    for sex, body in bodies.items():
        stamps = np.linspace(a, b, 13)[:-1]
        old_hits = arm_torso_intersections(old, body, stamps)
        hits = arm_torso_intersections(channels, body, stamps)
        newly_intersecting = [i for i, (x, y) in enumerate(zip(old_hits, hits)) if x == 0 and y > 0]
        assert not newly_intersecting, (sex, 'new arm/chest contact', newly_intersecting)
        skin[sex] = dict(poses=12, before_triangle_pairs=old_hits, after_triangle_pairs=hits)
    return dict(depression_degrees=degrees, changed_rotation_tracks=sorted(n for n, _ in changed),
        text_root_legs_and_foot_fit_exact=True, relative_arm_motion_preserved=True,
        before=summary(before), after=summary(after), mean_shoulder_drop_native_units=float(np.mean(drops)), skin=skin)


def foot_trace(data, body, stamps, plant, patch_config=None):
    channels = tracks(read_kf(data))
    rig = body['bones']
    bind = {name: np.array(row['world']) for name, row in rig.items()}
    meshes = [row for row in body['meshes'] if 'Foot' in row['name']]
    heights, widths, wrist_offsets = [], [], []
    patch_config = patch_config or json.loads(PROFILE.read_text())['footPlant']
    patches = {side: sole_patches(body, side, patch_config) for side in ('L', 'R')}
    support = {side: [] for side in patches}
    for t in stamps:
        world = world_pose(channels, float(t), rig, bind)
        sides = {'L': [], 'R': []}
        posed_meshes = {}
        for row in meshes:
            vertices = np.array(row['vertices'])
            points = np.column_stack([vertices, np.ones(len(vertices))])
            posed = np.zeros_like(vertices)
            for bone, entries in row['weights'].items():
                entries = np.array(entries)
                ids, weights = entries[:, 0].astype(int), entries[:, 1]
                posed[ids] += (points[ids]@(world[bone]@np.linalg.inv(bind[bone])).T)[:, :3]*weights[:, None]
            for side, mask in [('L', vertices[:, 0] < 0), ('R', vertices[:, 0] >= 0)]:
                if np.any(mask):
                    sides[side].append(posed[mask])
            posed_meshes[row['name']] = posed
        for side, rows in patches.items():
            heel, fore = [np.concatenate([posed_meshes[row['name']][masks[index]]
                for row, _, *masks in rows]).mean(axis=0) for index in (0, 1)]
            weight = np.interp(t/stamps[-1], plant[side]['phases'], plant[side]['weights'])
            forward = fore - heel
            heading = float(np.degrees(np.arctan2(forward[0], forward[1])))
            support[side].append((float(weight), heel[2], fore[2], forward[1], heading))
        heights.append([float(np.concatenate(sides[side])[:, 2].min()) for side in ('L', 'R')])
        widths.append(float(world['Bip01 R Foot'][0, 3]-world['Bip01 L Foot'][0, 3]))
        wrist_offsets.append([sign*(world['Bip01 '+side+' Hand'][0, 3] - world['Bip01 Pelvis'][0, 3])
                              for side, sign in [('L', -1), ('R', 1)]])
    heights = np.array(heights)
    regions = {}
    for side, rows in support.items():
        rows = np.array(rows)
        planted = rows[rows[:, 0] > .999]
        assert len(planted) > 40, (side, 'missing full support')
        regions[side] = dict(full_support_samples=len(planted),
            maximum_heel_forefoot_height_difference=float(abs(planted[:, 1]-planted[:, 2]).max()),
            midstance_patch_height_range=[float(planted[:, 1:3].min()), float(planted[:, 1:3].max())],
            minimum_forefoot_ahead_of_heel=float(rows[:, 3].min()),
            maximum_absolute_sole_heading_degrees=float(abs(rows[:, 4]).max()),
            maximum_heel_rise_outside_full_support=float((rows[rows[:, 0] < .001, 1]-rows[rows[:, 0] < .001, 2]).max()))
    return dict(minimum_sole_height=float(heights.min()),
                maximum_lower_sole_height=float(heights.min(axis=1).max()),
                mean_lower_sole_height=float(heights.min(axis=1).mean()),
                signed_ankle_width_min=float(min(widths)),
                signed_ankle_width_mean=float(np.mean(widths)),
                signed_ankle_width_max=float(max(widths)), heel_forefoot=regions,
                mean_wrist_outward=np.mean(wrist_offsets[:-1], axis=0).tolist())


def forward_bank_checks(reference, body, receipt, art, installed):
    asset = fit_walk_arms(reference, body['bones'], art['forwardWalkFit'])
    if installed:
        directory = ROOT / 'Animations'
        assert asset == (directory / 'xbase_anim_female' / WALK_FILE).read_bytes()
        for path in (directory / 'xbase_anim').glob('*.kf'):
            data = path.read_bytes()
            if b'walkforward: start' in data.lower():
                assert 'walkforward: start' not in animation_keys(read_kf(data)), path
    previous = read_kf(reference)
    old = tracks(previous)
    keys = animation_keys(previous)
    parsed = read_kf(asset)
    channels = tracks(parsed)
    assert animation_keys(parsed) == keys and channels.keys() == old.keys()
    changed = {(n, i) for n in old for i in range(3) if channels[n][i] != old[n][i]}
    arm_tracks = {('Bip01 '+side+' '+part, 0) for side in ('L', 'R') for part in ('UpperArm', 'Forearm')}
    assert changed == arm_tracks, changed
    for name, index in changed:
        rows = channels[name][index][1]
        rotations = [value for _, value, _ in rows]
        assert np.all(np.isfinite(rotations)) and np.allclose(rotations[0], rotations[-1], atol=1e-5), name
        assert np.max(abs(np.linalg.norm(rotations, axis=1)-1)) < 2e-6
    times = np.linspace(0, keys['walkforward: loop stop'], 241)
    feet = foot_trace(asset, body, times, receipt['foot_plant'], art['footPlant'])
    before = foot_trace(reference, body, times, receipt['foot_plant'], art['footPlant'])
    assert abs(feet['signed_ankle_width_mean'] - before['signed_ankle_width_mean']) < 1e-5
    wrist_shift = np.subtract(before['mean_wrist_outward'], feet['mean_wrist_outward'])
    assert np.all(wrist_shift > 1.5), wrist_shift
    assert feet['minimum_sole_height'] > -.03 and feet['maximum_lower_sole_height'] < .03
    for row in feet['heel_forefoot'].values():
        assert row['maximum_heel_forefoot_height_difference'] < .03
        assert row['minimum_forefoot_ahead_of_heel'] > 0 and row['maximum_absolute_sole_heading_degrees'] < 25
    assert not check_skin(asset, body, len(times))['intersections']
    arms = contact_trace(asset, body, len(times))
    assert arms['contact_poses'] == 0, arms['contacts'][:1]
    return dict(male=dict(bank='xbase_anim', source='native'),
                female=dict(bank='xbase_anim_female', sha256=hashlib.sha256(asset).hexdigest(),
                            arm_contacts=arms['contact_poses'], poses=len(times),
                            mean_ankle_distance=feet['signed_ankle_width_mean'], sole=feet['heel_forefoot'],
                            mean_wrist_outward=feet['mean_wrist_outward']))


def main(vanilla, installed=False, backward=False, preserved_file=None):
    base = ROOT/'docs/assets/mixamo_walking_backward_20261120' if backward else BASE
    profile = ROOT/'tools/animation_assets/mixamo_walking_backward_trial.json' if backward else PROFILE
    group, filename = ('walkback', 'zz_requiem_walkback.kf') if backward else ('walkforward', 'zz_requiem_walk.kf')
    art = json.loads(profile.read_text())
    skeleton = json.loads((base/'skeleton.json').read_text())
    motion = np.load(base/'motion.npz')
    bodies = {sex: json.loads((ROOT/path).read_text()) for sex, path in [
        ('female', 'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'),
        ('male', 'docs/assets/run_baseline_robert_20261119/male_body.json')]}
    assert bodies['female']['bones'] == bodies['male']['bones']
    source = vanilla.read_bytes()
    data, receipt = build(motion, skeleton, bodies['female'], source, art=art)
    assert data == (base/(group+'.kf')).read_bytes(), 'non-deterministic Walking build'
    if installed and backward:
        for bank in ('xbase_anim', 'xbase_anim_female'):
            assert data == (ROOT/'Animations'/bank/filename).read_bytes(), bank
    parsed = read_kf(data)
    channels, keys = tracks(parsed), animation_keys(parsed)
    unrelaxed, _ = build(motion, skeleton, bodies['female'], source,
        art=dict(art, clavicleDepressionDegrees=0, upperArmOutwardDegrees=0))
    unrelaxed_channels = tracks(read_kf(unrelaxed))
    raw_source, _ = build(motion, skeleton, bodies['female'], source,
        art=dict(art, clavicleDepressionDegrees=0, upperArmOutwardDegrees=0, footPlant=dict(art['footPlant'], enabled=False)))
    raw_channels = tracks(read_kf(raw_source))
    shoulder_only, _ = build(motion, skeleton, bodies['female'], source, art=dict(art, upperArmOutwardDegrees=0))
    shoulders = shoulder_trace(shoulder_only, unrelaxed, bodies, group, art['clavicleDepressionDegrees'])
    shoulders['scope'] = 'Clavicle stage before optional upper-arm clearance; full arms checked separately'
    if not backward:
        old = read_kf(SWING_BASELINE.read_bytes())
        old_channels = tracks(old)
        assert channels.keys() == old_channels.keys() and keys == animation_keys(old)
        changed = {(n, i) for n in channels for i in range(3) if channels[n][i] != old_channels[n][i]}
        assert changed == {('Bip01', 1), ('Bip01 L Foot', 0), ('Bip01 R Foot', 0)}, changed
        root_keys = lambda ch: [(t, pos[:2]) for t, pos, _ in ch['Bip01'][1][1]]
        assert root_keys(channels) == root_keys(old_channels), 'horizontal travel changed'
    unplanted, _ = build(motion, skeleton, bodies['female'], source, art=dict(art, footPlant=dict(art['footPlant'], enabled=False)))
    unplanted_channels = tracks(read_kf(unplanted))
    changed = {(bone, ci) for bone in channels for ci in range(3) if channels[bone][ci] != unplanted_channels[bone][ci]}
    assert changed == {('Bip01', 1), ('Bip01 L Foot', 0), ('Bip01 R Foot', 0)}, changed
    for t, p, _ in channels['Bip01'][1][1]:
        assert np.allclose(p[:2], boundary_value(unplanted_channels['Bip01'][1], t, ())[:2], atol=2e-5)
    for side in ('L', 'R'):
        foot = 'Bip01 '+side+' Foot'
        for t, value, _ in channels[foot][0][1]:
            weight = np.interp(t/receipt['duration'], receipt['foot_plant'][side]['phases'], receipt['foot_plant'][side]['weights'])
            if weight < 1e-8:
                old = boundary_value(unplanted_channels[foot][0], t, ())
                delta = Rotation.from_quat(np.array(value)[[1, 2, 3, 0]])*Rotation.from_quat(np.array(old)[[1, 2, 3, 0]]).inv()
                assert abs(np.degrees(delta.magnitude())-abs(receipt['foot_plant'][side]['sole_basis_pitch_degrees'])) < .001, ('nonconstant swing calibration', side, t)
    unsupported, _ = build(motion, skeleton, bodies['female'], source, art=dict(art, groundSupport=None))
    original_channels = tracks(read_kf(unsupported))
    for bone, chs in channels.items():
        if bone != 'Bip01':
            assert chs == original_channels[bone], ('ground support changed local pose', bone)
        else:
            assert chs[0] == original_channels[bone][0] and chs[2] == original_channels[bone][2]
            for t, p, _ in chs[1][1]:
                q=boundary_value(original_channels[bone][1],t,())
                assert np.allclose(p[:2],q[:2],atol=2e-5), 'support changed horizontal stride'
    assert {k for k in keys if not k.startswith('soundgen:')} == {group+': '+s for s in ('start', 'loop start', 'loop stop', 'stop')}
    a, b = [keys[group+': '+s] for s in ('loop start', 'loop stop')]
    duration = (art['lastFrame']-art['firstFrame'])/skeleton['fps']
    assert a == 0 and abs(b-duration) < 1e-7
    assert not art['poseRefinementsEnabled'] and art['legLaneOffsetUnits'] == art['kneePoleOutwardUnits'] == 0
    assert not any('Toe' in name for name in channels)
    start, end = [np.array(boundary_value(channels['Bip01'][1], t, ())) for t in (a, b)]
    velocity = float(np.linalg.norm((end-start)[:2])/(b-a))
    assert (end[1]-start[1])*(-1 if backward else 1) > 0 and abs(end[0]-start[0]) < .001
    assert abs(end[2]-start[2]) < 1e-5, 'root height is not closed'
    assert abs(velocity-np.linalg.norm(receipt['native_ground_velocity'])) < 1e-4
    for bone, chs in channels.items():
        for ci, ch in enumerate(chs):
            for _, value, _ in ch[1]:
                assert np.isfinite(value).all()
                if ci == 0:
                    assert abs(np.linalg.norm(value)-1) < 2e-6
            if ch[1] and not (bone == 'Bip01' and ci == 1):
                assert np.allclose(boundary_value(ch, a, ()), boundary_value(ch, b, ()), atol=1e-5), bone
    sounds = [row for kind, block in parsed if kind == 'NiTextKeyExtraData' for row in block[2] if row[1].startswith('SoundGen:')]
    assert len(sounds) == 2 and {v for _, v in sounds} == {'SoundGen: Left', 'SoundGen: Right'}
    assert all(a <= t < b for t, _ in sounds)
    native = read_kf(source)
    native_channels, native_keys = tracks(native), animation_keys(native)
    fa, fb = [native_keys[group+': '+s] for s in ('loop start', 'loop stop')]
    for bone, chs in channels.items():
        if 'Finger' not in bone:
            continue
        for new, old, fallback in zip(chs, native_channels[bone], [(1, 0, 0, 0), (0, 0, 0), (1,)]):
            for i, (t, value, _) in enumerate(new[1]):
                p = 0 if i == len(new[1])-1 else t/duration
                assert np.allclose(value, boundary_value(old, fa+p*(fb-fa), fallback), atol=1e-5), bone
    rig = bodies['female']['bones']
    bind = {name: np.array(row['world']) for name, row in rig.items()}
    phases = np.linspace(0, 1, 121)
    errors = []
    for bone, child in skeleton['direction_children'].items():
        indices = [skeleton['names'].index(skeleton['native_bone_map'][n]) for n in (bone, child)]
        points = motion['posed_joints'][art['firstFrame']:art['lastFrame']+1]
        directions = periodic((points[:, indices[1]]-points[:, indices[0]])@CHANGE.T, phases)
        for phase, expected in zip(phases, directions):
            # Check intended Foot/shoulder changes against explicit source
            # references; retain the strict source threshold elsewhere.
            arm = any(bone.endswith(' '+name) for name in ('Clavicle', 'UpperArm', 'Forearm'))
            tested_channels = raw_channels if bone.endswith(' Foot') else unrelaxed_channels if arm else channels
            world = world_pose(tested_channels, float(phase*b), rig, bind)
            actual = (world[child]-world[bone])[:3, 3]
            errors.append(float(np.degrees(np.arccos(np.clip(actual@expected/np.linalg.norm(actual)/np.linalg.norm(expected), -1, 1)))))
    assert max(errors) < 1, max(errors)
    skin, feet = {}, {}
    for sex, body in bodies.items():
        skin[sex] = check_skin(data, body, 241)
        assert not skin[sex]['intersections'], (sex, skin[sex])
        feet[sex] = foot_trace(data, body, np.linspace(a, b, 241), receipt['foot_plant'], art['footPlant'])
        assert feet[sex]['minimum_sole_height'] > -.03, (sex, feet[sex])
        assert feet[sex]['maximum_lower_sole_height'] < .03, (sex, feet[sex])
        for side, row in feet[sex]['heel_forefoot'].items():
            if not backward:
                assert row['minimum_forefoot_ahead_of_heel'] > 0, (sex, side, 'foot points backward')
                assert row['maximum_absolute_sole_heading_degrees'] < 25, (sex, side, 'sideways swing')
            assert row['maximum_heel_forefoot_height_difference'] < .03, (sex, side, row)
            assert row['midstance_patch_height_range'][0] > -.03 and row['midstance_patch_height_range'][1] < 1, (sex, side, row)
            assert row['maximum_heel_rise_outside_full_support'] > 3, (sex, side, 'toe-off removed', row)
        print('PASS', sex, group, '241 fixed-length leg/skin poses; original source leg pose retained', flush=True)
    before = None
    if not backward:
        old_feet = foot_trace(SWING_BASELINE.read_bytes(), bodies['female'], np.linspace(a, b, 241), receipt['foot_plant'])
        assert all(r['minimum_forefoot_ahead_of_heel'] < -5 for r in old_feet['heel_forefoot'].values()), 'negative control must reproduce both backward-pointing feet'
        before = foot_trace((BASE/'toe_support_before_walkforward.kf').read_bytes(), bodies['female'], np.linspace(a, b, 241), receipt['foot_plant'])
        assert min(row['maximum_heel_forefoot_height_difference'] for row in before['heel_forefoot'].values()) > 4, 'negative control no longer reproduces raised heels'
    preserved = json.loads((preserved_file or BASE/'preserved_before.json').read_text())
    for path, want in preserved.items():
        assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest() == want, path
    assert re.search(r'diagonalsEnabled\s*=\s*false', (ROOT/'scripts/Requiem/balance_config.lua').read_text())
    assert not (ROOT/'Animations/xbase_anim_female/zz_requiem_female_locomotion.kf').exists()
    for body in bodies.values():
        assert hashlib.sha256(Path(body['source']).read_bytes()).hexdigest() == body['sha256']
    imported = json.loads((base/'import_receipt.json').read_text())
    assert hashlib.sha256((Path('/Users/aleksey/Downloads')/imported['source_file']).read_bytes()).hexdigest() == imported['source_sha256']
    report = dict(status='PASS SCOPED WALKING ASSET CONTRACT', installed_identity_checked=installed,
        group=group, kf_sha256=hashlib.sha256(data).hexdigest(), cycle_seconds=b-a,
        stride_native_units=float(np.linalg.norm((end-start)[:2])), native_velocity=velocity,
        maximum_source_direction_error_degrees=max(errors), native_walk_fingers=True,
        visual_ground_support=receipt['visual_ground_support'],
        heel_forefoot_before=before['heel_forefoot'] if before else None, foot_plant=receipt['foot_plant'],
        previous_swing=old_feet['heel_forefoot'] if not backward else None,
        only_foot_pitch_and_root_z_changed_by_ground_fit=True,
        clavicle_depression_degrees=art['clavicleDepressionDegrees'],
        upper_arm_outward_degrees=art.get('upperArmOutwardDegrees', 0),
        shoulders=shoulders,
        original_body_leg_skin=skin, foot_surface=feet, preserved_hashes=preserved,
        native_gameplay='UNTESTED / separate native evidence required',
        limits=['Foot surface and 241 sampled poses do not certify continuous planting or sliding',
                'No native head/outfit/slope/start-stop/user appearance acceptance'])
    if not backward:
        report['finished_banks'] = forward_bank_checks(data, bodies['female'], receipt, art, installed)
    output = base if backward else FORWARD_REVIEW
    output.mkdir(parents=True, exist_ok=True)
    (output/'validation.json').write_text(json.dumps(report, indent=2)+'\n')
    print('PASS deterministic native Walk, source cadence/directions, native finger grip, markers/sounds, unchanged Run/Sprint/jump/config and source inputs')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('vanilla', type=Path)
    parser.add_argument('--installed', action='store_true')
    parser.add_argument('--backward', action='store_true')
    parser.add_argument('--preserved', type=Path, help='Explicit task-entry runtime/config preservation snapshot')
    args = parser.parse_args()
    main(args.vanilla, args.installed, args.backward, args.preserved)
