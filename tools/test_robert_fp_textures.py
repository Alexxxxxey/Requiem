"""Check actual separate nail components and FP-only texture delivery."""
import argparse
import hashlib
import json
from pathlib import Path
import unittest

import numpy as np
from PIL import Image,ImageDraw

from build_dark_seducer_blockout import export_body
from requiem_robert_texture_detail import dds_levels

ROOT=Path(__file__).resolve().parents[1]


def components(mesh):
    parent=list(range(len(mesh['vertices'])))
    def find(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]];i=parent[i]
        return i
    for face in mesh['faces']:
        for index in face[1:]:parent[find(index)]=find(face[0])
    groups={}
    for index in range(len(parent)):groups.setdefault(find(index),[]).append(index)
    return [ids for ids in groups.values() if len(ids)<=20]


class FPChecks(unittest.TestCase):
    def test_all_ten_actual_nail_islands_refined_and_point_toward_free_edge(self):
        native=export_body(COMPONENT/DELIVERY['nativeRoot']/'de_f.1st.nif',expected_mesh_count=None)
        count=0
        with Image.open(COMPONENT/DELIVERY['textureRoot']/'de_f.dds') as im:
            baseline=np.asarray(im.convert('RGB').resize((4096,4096),Image.Resampling.LANCZOS),dtype=float)
        with Image.open(COMPONENT/DELIVERY['textureRoot']/'de_f_hands.dds') as im:
            refined=np.asarray(im.convert('RGB'),dtype=float)
        error=np.abs(refined-baseline).mean(2)
        for mesh in native['meshes']:
            uv=np.asarray(mesh['uv']);vertices=np.asarray(mesh['vertices'])
            nails=components(mesh);self.assertEqual(len(nails),5)
            for ids in nails:
                count+=1
                bounds=np.r_[uv[ids].min(0),uv[ids].max(0)]*2048
                self.assertTrue(any(np.max(np.abs(bounds-island['uv']))<1.1 for island in CFG['nailIslands']))
                weights={bone:sum(w for i,w in rows if i in ids) for bone,rows in mesh['weights'].items()}
                bone=max(weights,key=weights.get);inv=np.linalg.inv(native['bones'][bone]['world'])
                local=vertices[ids]@inv[:3,:3].T+inv[:3,3]
                axis=np.linalg.lstsq(np.c_[uv[ids],np.ones(len(ids))],local[:,0],rcond=None)[0]
                self.assertGreater(axis[0],abs(axis[1]),bone)
                mask=Image.new('1',(4096,4096));draw=ImageDraw.Draw(mask)
                for face in mesh['faces']:
                    if all(i in ids for i in face):draw.polygon([tuple(uv[i]*4096) for i in face],fill=1)
                self.assertGreater(float(error[np.asarray(mask)].mean()),1.,bone)
        self.assertEqual(count,10)

    def test_third_person_and_underwear_dds_remain_exact_v1(self):
        proof=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_hands_feet_v1/installation_verification.json').read_text())
        for row in proof['textures']:
            self.assertEqual(hashlib.sha256((COMPONENT/row['file']).read_bytes()).hexdigest(),row['after'])
        for name,row in DELIVERY['textures'].items():
            if 'loincloth' in name.lower():
                self.assertEqual(hashlib.sha256((COMPONENT/DELIVERY['textureRoot']/name).read_bytes()).hexdigest(),row['sha256'])

    def test_each_fp_resource_uses_native_dxt1_full_mips(self):
        for variant in DELIVERY['variants']:
            code=variant['code'];path=COMPONENT/DELIVERY['textureRoot']/(code+'_f_hands.dds')
            raw=path.read_bytes();levels=list(dds_levels(raw))
            self.assertEqual(len(levels),13);self.assertEqual(levels[0][1:3],(4096,4096))
            body=export_body(COMPONENT/DELIVERY['nativeRoot']/(code+'_f.1st.nif'),expected_mesh_count=None)
            for mesh in body['meshes']:
                self.assertTrue(mesh['sourceTexture'].replace('\\','/').endswith('/'+path.name))


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--component',type=Path,default=ROOT/'optional/requiem_visuals');args=parser.parse_args()
    COMPONENT=args.component
    DELIVERY=json.loads((ROOT/'tools/body_assets/robert_frame_delivery_v1.json').read_text())
    CFG=json.loads((ROOT/DELIVERY['firstPersonTextureProfile']).read_text())
    result=unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(FPChecks))
    raise SystemExit(0 if result.wasSuccessful() else 1)
