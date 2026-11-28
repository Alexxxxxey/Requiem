"""Check the shoulder trial's actual FK, limited scope and original skin."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from audit_run_shoulders import metrics
from build_kimodo_run_animation import ROOT, build
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value
from test_kimodo_run_animation import world_pose, intersecting_triangles

BASE = ROOT/'docs/assets/run_shoulders_20261119/relaxed_v1'
CLAVICLES = {'Bip01 '+s+' Clavicle' for s in ('L', 'R')}


def arm_torso_intersections(channels, body, stamps):
    rig = body['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    meshes = []
    for row in body['meshes']:
        kind = ('torso' if 'Chest' in row['name'] else 'arm' if any(
            word in row['name'].lower() for word in ('forearm', 'wrist', 'hand')) else None)
        if kind:
            vertices = np.column_stack([row['vertices'], np.ones(len(row['vertices']))])
            meshes.append((kind, row, vertices))
    result = []
    for t in stamps:
        world = world_pose(channels, float(t), rig, bind)
        shapes = {'arm': [], 'torso': []}
        for kind, row, vertices in meshes:
            posed = np.zeros((len(vertices), 3))
            for bone, entries in row['weights'].items():
                entries = np.array(entries)
                ids, weights = entries[:, 0].astype(int), entries[:, 1]
                posed[ids] += (vertices[ids]@(world[bone]@np.linalg.inv(bind[bone])).T)[:, :3]*weights[:, None]
            shapes[kind].append(posed[np.array(row['faces'])])
        result.append(len(intersecting_triangles(np.concatenate(shapes['arm']),
                                               np.concatenate(shapes['torso']))))
    return result


def main(vanilla):
    female = json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json').read_text())
    male = json.loads((ROOT/'docs/assets/run_baseline_robert_20261119/male_body.json').read_text())
    assert male['bones'] == female['bones']
    rig = female['bones']
    bind = {n: np.array(v['world']) for n, v in rig.items()}
    result = {}
    for label, kind, group, expected_sha in (
        ('run', 'slow', 'runforward', '4e88dd4b654c40c84d606e07fc918ef0c1b2041abf1afa394d32417908f89a9c'),
        ('sprint', 'fast', 'requiemsprintforward', '210b6526f4f33a7cc7930c93e5efd673962b064cb62b7a5085e23dbade59268b')):
        art = json.loads((ROOT/('tools/animation_assets/mixamo_'+kind+'_run_relaxed_shoulders.json')).read_text())
        folder = ROOT/('docs/assets/mixamo_'+kind+'_run_20261119')
        motion, skeleton = np.load(folder/'motion.npz'), json.loads((folder/'skeleton.json').read_text())
        original = (BASE/('before_'+label+'.kf')).read_bytes()
        assert hashlib.sha256(original).hexdigest() == expected_sha
        unrelaxed, _ = build(motion, skeleton, female, vanilla.read_bytes(),
                             art=dict(art, clavicleDepressionDegrees=0.))
        assert unrelaxed == original, 'default authoring changed the accepted baseline'
        data, receipt = build(motion, skeleton, female, vanilla.read_bytes(), art=art)
        assert data == (BASE/(label+'.kf')).read_bytes(), 'candidate is not deterministic'
        old_kf, new_kf = read_kf(original), read_kf(data)
        changed_blocks = [(a[0], b[0]) for a, b in zip(old_kf, new_kf) if a != b]
        assert len(old_kf) == len(new_kf) and changed_blocks == [
            ('NiKeyframeData', 'NiKeyframeData')]*2, changed_blocks
        old, new = tracks(old_kf), tracks(new_kf)
        assert set(old) == set(new)
        assert next(v for k, v in old_kf if k == 'NiTextKeyExtraData') == next(v for k, v in new_kf if k == 'NiTextKeyExtraData')
        changed = {(n, ci) for n in old for ci in range(3) if old[n][ci] != new[n][ci]}
        assert changed == {(n, 0) for n in CLAVICLES}, changed
        keys = animation_keys(new_kf)
        start, a, b, stop = [keys[group+': '+s] for s in ('start', 'loop start', 'loop stop', 'stop')]
        for n in CLAVICLES:
            assert [t for t, _, _ in old[n][0][1]] == [t for t, _, _ in new[n][0][1]]
            for t in (start, stop):
                assert boundary_value(old[n][0], t, ()) == boundary_value(new[n][0], t, ())
            for t, q, _ in new[n][0][1]:
                assert np.isfinite(q).all() and abs(np.linalg.norm(q)-1) < 1e-6
            assert np.allclose(boundary_value(new[n][0], a, ()), boundary_value(new[n][0], b, ()), atol=1e-5)
        depression, fades, shoulder_drops = [], [], []
        for t in np.unique(np.r_[np.linspace(start, a, 61), np.linspace(a, b, 241), np.linspace(b, stop, 61)]):
            worlds = [world_pose(ch, float(t), rig, bind) for ch in (old, new)]
            measured = [metrics({n[6:]: p[:3, 3] for n, p in w.items() if n.startswith('Bip01 ')}) for w in worlds]
            for n in old:
                if not any(n.startswith('Bip01 '+s+' ') for s in ('L', 'R')):
                    assert np.allclose(worlds[0][n], worlds[1][n], atol=1e-8), n
            for side in ('L', 'R'):
                delta = measured[0][side]['clavicle_elevation_degrees']-measured[1][side]['clavicle_elevation_degrees']
                if a <= t <= b:
                    depression.append(delta)
                    assert abs(delta-art['clavicleDepressionDegrees']) < .025, (label, side, t, delta)
                    shoulder_drops.append(measured[0][side]['shoulder_height_relative_neck_units']-
                                          measured[1][side]['shoulder_height_relative_neck_units'])
                else:
                    fades.append(delta)
                    assert -.015 < delta < art['clavicleDepressionDegrees']+.025
                c = 'Bip01 '+side+' Clavicle'
                for n in ('UpperArm', 'Forearm', 'Hand'):
                    bone = 'Bip01 '+side+' '+n
                    relative = [np.linalg.inv(w[c])@w[bone] for w in worlds]
                    assert np.allclose(*relative, atol=2e-5), ('arm swing changed', label, bone)
                for n in ('Thigh', 'Calf', 'Foot', 'Toe0'):
                    bone = 'Bip01 '+side+' '+n
                    assert np.allclose(worlds[0][bone], worlds[1][bone], atol=1e-8), ('foot/leg changed', label, bone)
        skin = {}
        stamps = np.linspace(a, b, 13)[:-1]
        for sex, body in (('male', male), ('female', female)):
            before = arm_torso_intersections(old, body, stamps)
            after = arm_torso_intersections(new, body, stamps)
            new_collision_frames = [i for i, (x, y) in enumerate(zip(before, after)) if x == 0 and y > 0]
            skin[sex] = dict(samples=12, before_triangle_pairs=before, after_triangle_pairs=after,
                             newly_intersecting_frames=new_collision_frames)
            assert not new_collision_frames, (label, sex, skin[sex])
        result[label] = dict(kf_sha256=hashlib.sha256(data).hexdigest(), cycle_seconds=b-a,
            stride_units=receipt['stride_units'], native_root_velocity=receipt['native_root_velocity'],
            measured_clavicle_depression_degrees=[float(min(depression)), float(max(depression))],
            mean_shoulder_joint_drop_units=float(np.mean(shoulder_drops)),
            only_two_clavicle_rotation_tracks_changed=True, exact_original_text_markers=True,
            controller_metadata_preserved=True,
            arm_motion_in_shoulder_frame_preserved=True, root_legs_grounding_torso_neck_unchanged=True,
            native_endpoints_preserved=True, arm_torso_skin=skin)
        print('PASS', label, '4-degree shoulder-only trial; unchanged timing/stride/root/legs/relative arm motion; sampled original Robert skin', flush=True)
    report = dict(status='PASS SCOPED OFFLINE POSTURE CONTRACT', clips=result,
        native_gameplay='UNTESTED', limitations=['No full-head/equipment/native visual acceptance',
            '12 loop poses per body/clip for hands/forearms versus chest; not continuous whole-body collision proof'])
    (BASE/'validation.json').write_text(json.dumps(report, indent=2)+'\n')
    return report


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('vanilla', type=Path)
    main(p.parse_args().vanilla)
