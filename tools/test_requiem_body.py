"""Bounded asset checks for shared female Fit V1; no game acceptance implied."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct
import subprocess
import unittest

import numpy as np
from PIL import Image

from build_dark_seducer_blockout import export_body
from requiem_body import ROOT, deform, jacobian, morph_body, native_copy


class BodyChecks(unittest.TestCase):
    def test_native_roundtrip_and_determinism(self):
        self.assertEqual(native_copy(SOURCE_PATH, TARGET, PROFILE), NATIVE_PATH.read_bytes())
        for expected, actual in zip(TARGET['meshes'], NATIVE['meshes']):
            self.assertEqual(expected['name'], actual['name'])
            self.assertLess(np.max(abs(np.asarray(expected['vertices']) - np.asarray(actual['vertices']))), .0001)

    def test_source_topology_uv_weights_and_bind_survive(self):
        self.assertEqual(SOURCE['bones'], NATIVE['bones'])
        for source, actual in zip(SOURCE['meshes'], NATIVE['meshes']):
            for field in ('faces', 'uv', 'weights'):
                self.assertEqual(source[field], actual[field], (source['name'], field))
            self.assertEqual(source['nativeLayout']['world'], actual['nativeLayout']['world'])
            self.assertEqual([b['inverseBind'] for b in source['nativeLayout']['boneSpheres']],
                             [b['inverseBind'] for b in actual['nativeLayout']['boneSpheres']])
        self.assertEqual(hashlib.sha256(SOURCE_PATH.read_bytes()).hexdigest(), PROFILE['sourceSha256'])

    def test_locks_and_real_volume_changes(self):
        for row in TARGET['meshes']:
            points, original = np.asarray(row['vertices']), np.asarray(row['sourceVertices'])
            if row['name'] in ('Tri Left hand', 'Tri Right Hand', 'Tri Right Foot'):
                self.assertTrue(np.array_equal(points, original), row['name'])
        waist = np.array([[7.5, 4, 90.5], [-7.5, 4, 90.5]])
        self.assertTrue(np.all(abs(deform(waist, PROFILE)[:, 0]) > abs(waist[:, 0])))
        self.assertGreater(TARGET['bodyAsset']['maxDisplacementNativeUnits'], .5)

    def test_broader_frame_and_native_surface_sidedness(self):
        # Shoulder translation and hip width must actually change the frame;
        # larger muscle radii alone did not match the selected drawn build.
        shoulder = np.array([[15., 1., 112.]])
        hip = np.array([[11., 1.2, 74.]])
        self.assertGreater(deform(shoulder, PROFILE)[0, 0] - shoulder[0, 0], 2.9)
        self.assertGreater(deform(hip, PROFILE)[0, 0] / hip[0, 0], 1.24)
        for row in NATIVE['meshes']:
            state = row['renderState']
            self.assertEqual(state, next(m['renderState'] for m in SOURCE['meshes'] if m['name'] == row['name']))
            self.assertEqual(state['oneSided'], row['name'] not in ('Tri Chest 1', 'Tri Groin 1'))

    def test_symmetric_continuous_nonfolding_field(self):
        p = np.concatenate([m['sourceVertices'] for m in TARGET['meshes']])
        mirror = p * [-1, 1, 1]
        self.assertLess(np.max(abs(deform(p, PROFILE) * [-1, 1, 1] - deform(mirror, PROFILE))), 1e-9)
        self.assertGreater(float(np.linalg.det(jacobian(p, PROFILE)).min()), .5)
        edge = np.array([[x, 3, z] for x in (-46, -31, -9.5, 0, 9.5, 31, 46)
                         for z in (11.5, 43.509, 79, 84, 111, 116)])
        self.assertLess(np.max(abs(deform(edge + .00001, PROFILE) - deform(edge - .00001, PROFILE))), .0001)

    def test_knee_and_calf_geometry_gain_without_moving_foot(self):
        # Regression: the old calf-only field vanished at the knee. Inspect
        # actual native part geometry rather than re-evaluating config gains.
        for low, high, minimum in ((42., 45., 1.20), (29., 33., 1.30)):
            spans = []
            for payload in (SOURCE, NATIVE):
                points = np.concatenate([m['vertices'] for m in payload['meshes']
                    if m['name'] in ('Tri Right Knee', 'Tri Right Ankle')])
                section = points[(points[:,2]>=low)&(points[:,2]<=high)&(points[:,0]>0)]
                spans.append(float(np.ptp(section[:,0])))
            self.assertGreater(spans[1]/spans[0], minimum, (low, high, spans))

    def test_landmarks_reach_native_geometry_without_changing_frame_width(self):
        neutral = copy.deepcopy(PROFILE)
        for row in neutral['anatomy']:
            row['amount'] = 0
        previous = morph_body(SOURCE, neutral)
        counts = {}
        for before, after in zip(previous['meshes'], NATIVE['meshes']):
            a, b = np.asarray(before['vertices']), np.asarray(after['vertices'])
            self.assertLess(float(abs(a[:, [0,2]]-b[:, [0,2]]).max()), .00001)
            counts[after['name']] = int(np.count_nonzero(abs(a[:,1]-b[:,1])>.01))
        for name in ('Tri Right Knee', 'Tri Right Ankle', 'Tri Right Upper Arm', 'Tri Chest 0'):
            self.assertGreater(counts[name], 8, (name, counts[name]))
        points = np.concatenate([m['vertices'] for m in NATIVE['meshes'] if m['name']=='Tri Right Knee'])
        old = np.concatenate([m['vertices'] for m in previous['meshes'] if m['name']=='Tri Right Knee'])
        front = (points[:,0]>4)&(points[:,0]<9)&(points[:,2]>42)&(points[:,2]<47)&(old[:,1]>6)
        self.assertGreater(float((points[front,1]-old[front,1]).max()), .2)

    def test_neck_attachment_and_collar_transition(self):
        neck = next(m for m in TARGET['meshes'] if m['name']=='Tri Neck')
        original, target = np.asarray(neck['sourceVertices']), np.asarray(neck['vertices'])
        ring = original[:,2]>=122.5
        self.assertGreater(np.count_nonzero(ring), 20)
        self.assertTrue(np.array_equal(original[ring], target[ring]))
        self.assertGreater(float(np.linalg.norm(target-original,axis=1).max()), .15)
        chest = next(m for m in TARGET['meshes'] if m['name']=='Tri Chest 0')
        other = np.asarray(chest['sourceVertices'])
        distances = np.linalg.norm(original[:,None,:]-other[None,:,:],axis=2)
        pairs = np.argwhere(distances<.00001)
        self.assertGreater(len(pairs), 25)
        self.assertLess(float(np.linalg.norm(target[pairs[:,0]]-np.asarray(chest['vertices'])[pairs[:,1]],axis=1).max()), .0001)

    def test_chest_upper_arm_seams_and_anterior_volume(self):
        chest = next(m for m in TARGET['meshes'] if m['name']=='Tri Chest 0')
        original, current = np.asarray(chest['sourceVertices']), np.asarray(chest['vertices'])
        for side in ('Left','Right'):
            arm = next(m for m in TARGET['meshes'] if m['name']==f'Tri {side} Upper Arm')
            other, target = np.asarray(arm['sourceVertices']), np.asarray(arm['vertices'])
            pairs = np.argwhere(np.linalg.norm(original[:,None,:]-other[None,:,:],axis=2)<.00001)
            self.assertGreater(len(pairs), 60)
            self.assertLess(float(np.linalg.norm(current[pairs[:,0]]-target[pairs[:,1]],axis=1).max()), .0001)
            # Actual anterior surface at the split joint must be filled, rather
            # than a material-only change or uniform enlargement of the arm.
            joint = (abs(other[:,0])>10)&(abs(other[:,0])<13)&(other[:,1]>3)&(other[:,2]>108)&(other[:,2]<111)
            self.assertGreaterEqual(np.count_nonzero(joint), 8)
            self.assertGreater(float(np.median(target[joint,1]-other[joint,1])), .5)

    def test_chest_surface_lower_and_less_projected_with_fixed_back(self):
        chest = next(m for m in TARGET['meshes'] if m['name']=='Tri Chest 0')
        original, current = np.asarray(chest['sourceVertices']), np.asarray(chest['vertices'])
        mound = (abs(original[:,0])>2)&(abs(original[:,0])<8)&(original[:,1]>10)&(original[:,2]>101)&(original[:,2]<106)
        self.assertGreater(np.count_nonzero(mound), 40)
        self.assertLess(float(np.median(current[mound,2]-original[mound,2])), -1.2)
        self.assertLess(float(np.median(current[mound,1]-original[mound,1])), -.5)
        # Central posterior ribcage stays at its source height; the chest
        # lowering must not reach through the body onto the back.
        back = (abs(original[:,0])<8)&(original[:,1]<-2)&(original[:,2]>95)&(original[:,2]<105)
        self.assertLess(float(abs(current[back,2]-original[back,2]).max()), .00001)

    def test_surface_finish_keeps_shape_and_hard_cap_splits(self):
        neutral = copy.deepcopy(PROFILE)
        neutral['surfaceNormals']['enabled'] = False
        before = morph_body(SOURCE, neutral)
        changed = 0
        for old, current in zip(before['meshes'], TARGET['meshes']):
            self.assertEqual(old['vertices'], current['vertices'], current['name'])
            a,b = np.asarray(old['normals']),np.asarray(current['normals'])
            changed += int(np.count_nonzero(np.linalg.norm(a-b,axis=1)>.0001))
            self.assertGreater(float((a*b).sum(1).min()), .95, current['name'])
            p=np.asarray(current['vertices']);f=np.asarray(current['faces'])
            cross=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
            prior=(cross*a[f].mean(1)).sum(1)
            after=(cross*b[f].mean(1)).sum(1)
            self.assertTrue(np.all(after[prior>1e-7]>0),current['name'])
        self.assertGreater(changed, 500)
        chest=next(m for m in TARGET['meshes']if m['name']=='Tri Chest 0')
        p,n=np.asarray(chest['vertices']),np.asarray(chest['normals'])
        original=next(m for m in before['meshes']if m['name']=='Tri Chest 0')
        old=np.asarray(original['normals'])
        pairs=np.argwhere(np.linalg.norm(p[:,None,:]-p[None,:,:],axis=2)<.0001)
        split=(old[pairs[:,0]]*old[pairs[:,1]]).sum(1)<0
        self.assertGreater(np.count_nonzero(split),40)
        self.assertTrue(np.all((n[pairs[split,0]]*n[pairs[split,1]]).sum(1)<0))

    def test_mesh_fairing_rounds_lower_pole_without_root_lift_or_volume_loss(self):
        neutral=copy.deepcopy(PROFILE);neutral['chestRounding']['enabled']=False
        baseline=morph_body(SOURCE,neutral)
        before=next(m for m in baseline['meshes']if m['name']=='Tri Chest 0')
        after=next(m for m in TARGET['meshes']if m['name']=='Tri Chest 0')
        a,b=np.asarray(before['vertices']),np.asarray(after['vertices'])
        delta=np.linalg.norm(b-a,axis=1)
        self.assertGreater(float(delta.max()),.2)
        self.assertLess(float(delta.max()),.6)
        fixed=(abs(a[:,0])<.5)|(abs(a[:,0])>12)|(a[:,1]<0)|(a[:,2]>113)
        self.assertLess(float(delta[fixed].max()),1e-9)
        _,inverse=np.unique(np.round(a,4),axis=0,return_inverse=True)
        old=np.array([a[inverse==i].mean(0)for i in range(inverse.max()+1)])
        new=np.array([b[inverse==i].mean(0)for i in range(inverse.max()+1)])
        faces=inverse[np.asarray(before['faces'])]
        edges={tuple(sorted((int(t[i]),int(t[(i+1)%3]))))for t in faces for i in range(3)if t[i]!=t[(i+1)%3]}
        left,right=np.asarray(list(edges)).T
        ii,jj=np.r_[left,right],np.r_[right,left]
        degree=np.bincount(ii,minlength=len(old))
        region=(abs(old[:,0])>2)&(abs(old[:,0])<9)&(old[:,1]>7)&(old[:,2]>96)&(old[:,2]<104)
        rms=[]
        for points in (old,new):
            average=np.zeros_like(points);np.add.at(average,ii,points[jj]);average/=np.maximum(degree[:,None],1)
            rms.append(float(np.sqrt(np.mean(np.sum((points[region]-average[region])**2,axis=1)))))
        self.assertLess(rms[1],rms[0]*.9)
        def volume(points):
            tri=points[np.asarray(before['faces'])]
            return float(np.einsum('ij,ij->i',tri[:,0],np.cross(tri[:,1],tri[:,2])).sum()/6)
        self.assertLess(abs(volume(b)/volume(a)-1),.01)

    def test_normals_and_geometry_and_bone_culling_bounds(self):
        data = NATIVE_PATH.read_bytes()
        for row in NATIVE['meshes']:
            points = np.asarray(row['vertices'])
            normals = np.asarray(row['normals'])
            self.assertTrue(np.isfinite(points).all() and np.isfinite(normals).all())
            self.assertLess(np.max(abs(np.linalg.norm(normals, axis=1) - 1)), .0001)
            matrix = np.asarray(row['nativeLayout']['world'])
            local = (points - matrix[:3, 3]) @ np.linalg.inv(matrix[:3, :3]).T
            for bound in [{'offset': row['nativeLayout']['boundsOffset']}] + row['nativeLayout']['boneSpheres']:
                test = local
                if 'inverseBind' in bound:
                    bind = bound['inverseBind']
                    test = local[bound['vertexIndices']] @ (np.reshape(bind[:9], (3, 3)) * bind[12]).T + bind[9:12]
                cx, cy, cz, radius = struct.unpack_from('<4f', data, bound['offset'])
                self.assertLess(float(np.linalg.norm(test - [cx, cy, cz], axis=1).max()), radius + .0001)

    def test_self_contained_preview_textures_and_notice(self):
        for row in NATIVE['meshes']:
            path = row['sourceTexture'].replace('\\', '/')
            self.assertTrue(path.startswith('textures/Requiem/bodies/'), path)
            with Image.open(NATIVE_ROOT / path) as image:
                self.assertEqual(image.format, 'DDS')
                self.assertEqual(image.convert('RGBA').getchannel('A').getextrema(), (255, 255))
        notice = NATIVE_ROOT / 'THIRD_PARTY_LICENSES/RobertBodyDerived.txt'
        self.assertEqual(notice.read_bytes(), (ROOT / 'THIRD_PARTY_LICENSES/RobertBodyDerived.txt').read_bytes())
        self.assertIn('Moranar', notice.read_text())


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True)
    parser.add_argument('--body-dir', type=Path, default=ROOT / 'docs/assets/bodies/female_fit_v1')
    parser.add_argument('--native-root', type=Path, default=ROOT / 'optional/requiem_visuals')
    parser.add_argument('--niftest', type=Path)
    args = parser.parse_args()
    SOURCE_PATH, NATIVE_ROOT = args.source, args.native_root
    NATIVE_PATH = NATIVE_ROOT / 'meshes/Requiem/bodies/female_fit_v1.nif'
    PROFILE = json.loads((args.body_dir / 'profile.json').read_text())
    SOURCE = export_body(SOURCE_PATH)
    TARGET, NATIVE = morph_body(SOURCE, PROFILE), export_body(NATIVE_PATH)
    suite = unittest.defaultTestLoader.loadTestsFromTestCase(BodyChecks)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    if result.wasSuccessful() and args.niftest:
        subprocess.run([str(args.niftest), '-q', str(NATIVE_PATH)], check=True)
        print('OpenMW niftest: PASS (parsing only)')
    raise SystemExit(0 if result.wasSuccessful() else 1)
