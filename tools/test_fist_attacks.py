"""Check the shipped punch poses, contact timing and direction on all five rigs."""
import argparse
import json
from pathlib import Path

import numpy as np

from bake_furniture_contacts import rig_fk
from build_casting_animation import RIGS, bone_parent
from build_fist_gaits import source
from build_ground_carry import BODIES, ROOT
from build_surface_swim import local_matrix
from test_fist_gaits import pose_at, skin_surface
from test_kimodo_run_animation import intersecting_triangles


def check(meshes, rig):
    folder = ROOT/'Animations'/rig
    keys, channels, _ = source(folder/'requiem_fist_attacks.kf')
    view = rig.endswith('.1st')
    for n in channels:
        assert n.startswith(('Bip01 L ', 'Bip01 R ')) or (
            not view and n in ('Bip01 Spine1', 'Bip01 Spine2')), (rig, n)
    base_path = meshes/RIGS[rig] if view else folder/'requiem_boxing_idle.kf'
    base_keys, base_tracks, _ = source(base_path)
    base = pose_at(base_tracks, base_keys['idlehh: start'])
    if not view:
        body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
        fk = rig_fk(body['bones'])
        if body.get('meshes'):
            arms = skin_surface(body, ('forearm', 'wrist', 'hand'))
            chest = skin_surface(body, ('chest', 'groin'))
    else:
        def fk(pose):
            world = {}
            def joint(n):
                if n not in world:
                    par = bone_parent(n)
                    local = local_matrix(pose[n])
                    world[n] = joint(par) @ local if par else local
                return world[n]
            for side in ('R', 'L'):
                joint('Bip01 '+side+' Hand')
            return world

    def equal(t, u):
        for n, (r, p) in pose_at(channels, t).items():
            s, q = pose_at({n: channels[n]}, u)[n]
            assert abs(np.dot(r, s)) > .99999 and np.allclose(p, q, atol=1e-5), (rig, n, t, u)

    for side, offset, other in [('right', 0, 16), ('left', 16, 0)]:
        def stamp(label):
            return keys['requiemfistpunch'+side+': '+label]
        impact = stamp('reach')
        for label in ('short combo end', 'short opener end', 'short charged end', 'power contact'):
            equal(impact, stamp(label))
        equal(impact, other)
        equal(stamp('poised'), other+.5)
        equal(stamp('carry'), other+3.5)
        for u in np.linspace(0, 1, 21):
            for prep, short in [(0, 6), (3.5, 8)]:
                equal(offset+prep+u, offset+(short+u if u <= .5 else 10+1-u))
        def world(t):
            return fk({**base, **pose_at(channels, offset+t)})
        active = 'R' if side=='right' else 'L'
        def extension(pose, arm):
            prefix = 'Bip01 '+arm+' '
            return (pose[prefix+'Hand']-pose[prefix+'UpperArm'])[1, 3]
        compact, wide, hit = [world(t) for t in (.5, 1.26, 2.)]
        if not view:
            def shoulder_line(pose):
                span = pose['Bip01 R UpperArm'][:2,3]-pose['Bip01 L UpperArm'][:2,3]
                return np.arctan2(span[1], span[0])
            delta = shoulder_line(wide)-shoulder_line(compact)
            backswing = np.degrees(np.arctan2(np.sin(delta), np.cos(delta)))
            directed_turn = -backswing if side=='right' else backswing
            assert 40 < directed_turn < 47, (rig, side, 'power torso turn', directed_turn)
            print(f'{rig} {side}: power torso turn {directed_turn:.1f} degrees')
        depth = extension(compact, active)-extension(wide, active)
        advance = extension(hit, active)-extension(compact, active)
        print(f'{rig} {side}: extra backswing {depth:.1f}, forward travel {advance:.1f}')
        assert depth > 5 and advance > 7, (rig, side, depth, advance)
        def elbow_angle(t):
            w = world(t)
            shoulder, elbow, hand = [w['Bip01 '+active+' '+bone][:3,3]
                                     for bone in ('UpperArm', 'Forearm', 'Hand')]
            a, b = shoulder-elbow, hand-elbow
            return np.rad2deg(np.arccos(np.clip(a@b/(np.linalg.norm(a)*np.linalg.norm(b)), -1, 1)))

        for end in ('reach', 'power contact', 'short combo end', 'short opener end', 'short charged end'):
            t = stamp(end)-offset
            assert 173.5 <= elbow_angle(t) <= 177, (rig, side, end, elbow_angle(t))
            assert elbow_angle(t-.08) > 168, (rig, side, end, 'approach')
        assert elbow_angle(2.04) > 170, (rig, side, 'return')
        other_arm = 'L' if active=='R' else 'R'
        assert hit['Bip01 '+active+' Hand'][1,3] > hit['Bip01 '+other_arm+' Hand'][1,3]+7
        if not view and body.get('meshes'):
            segments = [(0., 5.5), (6., 7.5), (8., 9.5), (10., 11.5)]
            for t in np.concatenate([np.linspace(a, b, round((b-a)*48)+1) for a,b in segments]):
                pose = world(t)
                assert not intersecting_triangles(arms(pose), chest(pose)), (rig, side, t, 'forearm or fist through torso')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes', type=Path)
    args = parser.parse_args()
    for name in RIGS:
        check(args.meshes, name)
