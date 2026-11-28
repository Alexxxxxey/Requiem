"""Blender-only material probe of actual classified shoulder closure faces.

No geometry, weights, normals, source visibility or backface shaders change.
The material label is diagnostic evidence, not a replacement body material.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0,str(Path(__file__).resolve().parent))
from body_study_shoulders import _joint_data

ROOT=Path(__file__).resolve().parents[1]
S=.0125


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--body-json',type=Path,required=True)
    p.add_argument('--scenes',type=Path,required=True)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--profile',type=Path,default=ROOT/'tools/body_assets/female_fit_shoulder_study_v3.json')
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
    output=a.output.resolve()
    assert not output.is_relative_to(ROOT/'optional')
    assert not output.is_relative_to(ROOT/'tools')
    output.mkdir(parents=True,exist_ok=True)
    body=json.loads(a.body_json.read_text())
    data=_joint_data(body,json.loads(a.profile.read_text())['jointFit'])
    cap_faces={}
    offset=0
    for kind,row in enumerate(data['chosen']):
        ids=np.flatnonzero(data['caps'] & (data['kinds']==kind))-offset
        if len(ids):cap_faces[row['name']]=ids.tolist()
        offset+=len(row['faces'])
    assert sum(map(len,cap_faces.values()))==62
    checks=[]
    for pose in ('t','mid','a','raised'):
        scene_path=a.scenes/('shoulder_'+pose+'_pose.blend')
        bpy.ops.wm.open_mainfile(filepath=str(scene_path))
        scene=bpy.context.scene
        for name,ids in cap_faces.items():
            obj=next(obj for obj in scene.objects if obj.name.endswith(' / '+name))
            mat=obj.data.materials[0].copy()
            mat.name='Actual classified shoulder closures — magenta probe'
            mat.diffuse_color=(.9,0,.9,1)
            shader=mat.node_tree.nodes.get('Principled BSDF')
            for link in list(shader.inputs['Base Color'].links):mat.node_tree.links.remove(link)
            shader.inputs['Base Color'].default_value=(.9,0,.9,1)
            obj.data.materials.append(mat)
            for i in ids:obj.data.polygons[i].material_index=len(obj.data.materials)-1
        camera=scene.camera
        target=Vector((0,0,106))*S
        for view,eye in (('front',(0,260,106)),('back',(0,-260,106))):
            camera.location=Vector(eye)*S
            camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
            path=output/('caps_'+pose+'_'+view+'.png')
            scene.render.filepath=str(path)
            bpy.ops.render.render(write_still=True)
            im=bpy.data.images.load(str(path),check_existing=False)
            rgb=np.asarray(im.pixels[:]).reshape(-1,4)[:,:3]
            r,g,b=rgb.T
            distinct=(r>.05)&(b>.05)&(g<.5*np.minimum(r,b))
            count=int(distinct.sum())
            bpy.data.images.remove(im)
            checks.append({'file':path.name,'sha256':sha(path),'pose':pose,'view':view,
                'distinctMagentaPixels':count,'sceneSha256':sha(scene_path)})
    receipt={'scope':'Material-only actual closure-face visibility probe in selected Blender poses; not all-animation certification',
        'inputJson':str(a.body_json.resolve()),'inputJsonSha256':sha(a.body_json),
        'profileSha256':sha(a.profile),'probeSourceSha256':sha(Path(__file__)),
        'sourceCapFacesByPart':cap_faces,'sourceClosureFaceCount':62,
        'sourceGeometryWeightsNormalsAndBackfaceShadersRetained':True,
        'pixelCriterion':'Loaded render linear RGB: R/B > .05 and G < .5 * min(R,B); original body/background is neutral',
        'checks':checks,'totalDistinctMagentaPixels':sum(row['distinctMagentaPixels'] for row in checks),
        'conclusion':'No distinct exposed cap label in selected views' if not any(row['distinctMagentaPixels'] for row in checks) else 'Cap-labelled pixels observed; inspect images',
        'nativeAnimation':'UNTESTED'}
    (output/'cap_probe_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    print('SHOULDER_CAP_PROBE_DONE',receipt['totalDistinctMagentaPixels'],output,flush=True)


if __name__=='__main__':main()
