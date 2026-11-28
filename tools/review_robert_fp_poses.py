"""Bake actual FP bind mesh with native Spell parents and shipped casting KF.

Authoring comparison only, not a substitute for native screenshot acceptance.
"""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import struct

import numpy as np

from build_dark_seducer_blockout import export_body
from build_bed_animation import read_kf, tracks, animation_keys, boundary_value
from build_casting_animation import bone_parent
from build_offhand_throw_animation import node_transform_offset

ROOT = Path(__file__).resolve().parents[1]


def matrix(p, q):
    w,x,y,z = np.asarray(q)/np.linalg.norm(q)
    m = np.eye(4)
    m[:3,:3] = ((1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)),
                (2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)),
                (2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)))
    m[:3,3] = p
    return m


def bake(body, base, base_time, own=None, own_time=0):
    world = {}
    def visit(name):
        if name not in world:
            parent = body['bones'][name]['parent']
            previous = visit(parent) if parent else np.eye(4)
            source = own if own and name in own else base
            time = own_time if source is own else base_time
            if name in source:
                rot, pos, _ = source[name]
                local = matrix(boundary_value(pos,time,None),boundary_value(rot,time,None))
            else:
                local = np.asarray(body['bones'][name]['world'])
                if parent:
                    local = np.linalg.inv(np.asarray(body['bones'][parent]['world']))@local
            world[name] = previous@local
        return world[name]
    for name in body['bones']:
        visit(name)
    result = copy.deepcopy(body)
    for row in result['meshes']:
        p, n = np.asarray(row['vertices']), np.asarray(row['normals'])
        new, normals = np.zeros_like(p), np.zeros_like(n)
        total = np.zeros(len(p))
        for bone, weights in row['weights'].items():
            values = np.asarray(weights)
            if not len(values):continue
            ids, w = values[:,0].astype(int),values[:,1]
            delta = world[bone]@np.linalg.inv(np.asarray(body['bones'][bone]['world']))
            new[ids] += (p[ids]@delta[:3,:3].T+delta[:3,3])*w[:,None]
            normals[ids] += (n[ids]@delta[:3,:3].T)*w[:,None]
            np.add.at(total,ids,w)
        assert np.min(total)>.99
        row['vertices'] = (new/total[:,None]).tolist()
        row['normals'] = (normals/np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-10)).tolist()
    return result, world


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--source',type=Path,required=True)
    ap.add_argument('--component',type=Path,required=True)
    ap.add_argument('--output',type=Path,required=True)
    args = ap.parse_args()
    body = export_body(args.component/'meshes/Requiem/bodies/robert_frame/de_f.1st.nif',expected_mesh_count=None)
    original=(args.source/'xbase_anim.1st.kf').read_bytes()
    own_path=ROOT/'Animations/xbase_anim.1st/requiem_casting.kf'
    own_data=own_path.read_bytes()
    base,keys=tracks(read_kf(original)),animation_keys(read_kf(original))
    own,own_keys=tracks(read_kf(own_data)),animation_keys(read_kf(own_data))
    rest=keys['idlespell: start']
    group='requiemcastselfchannelleft'
    time=own_keys[group+': start']+.575*(own_keys[group+': stop']-own_keys[group+': start'])
    skeleton=(args.source/'xbase_anim.1st.nif').read_bytes()
    camera=np.array(struct.unpack_from('<3f',skeleton,node_transform_offset(skeleton,'Camera')))
    poses,views={},{}
    for name,extra,t in (('cast',own,time),('ready',None,0)):
        posed,world=bake(body,base,rest,extra,t)
        eye=(world['Bip01 Head']@np.r_[camera,1])[:3]
        direction=np.array([0,np.cos(.08),-np.sin(.08)])
        poses[name]=posed
        views[name]={'eye':eye.tolist(),'target':(eye+direction).tolist(),'fovDegrees':60}
    report={'poses':poses,'views':views,'nativeGameScreenshot':False,
            'scope':'Actual FP mesh/UV/skin and shipped KF poses; authoring camera/light only',
            'sourceKfSha256':hashlib.sha256(original).hexdigest(),
            'castingKfSha256':hashlib.sha256(own_data).hexdigest(),
            'readyGroup':'idlespell: start','castGroup':group,'castNativeTime':time}
    args.output.write_text(json.dumps(report,separators=(',',':'))+'\n')
    print(json.dumps(views))


if __name__=='__main__':main()
