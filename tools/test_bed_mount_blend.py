"""Blending a pose with itself must not invert its elbow/knee bend planes."""
from pathlib import Path
import json,numpy as np
from bake_furniture_contacts import rig_fk
from bed_sleep_study import blend_anatomical,sample_pose
from build_offhand_throw_animation import read_kf,tracks
ROOT=Path(__file__).resolve().parents[1]
cfg=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text());cfg['contactReachSofteningUnits']={'arms':0,'legs':0}
for rig in ['xbase_anim','xbase_animkna']:
    bones=json.loads((ROOT/'docs/assets/sleep_motion_20261120/rigs'/(rig+'.json')).read_text())['bones'];fk=rig_fk(bones)
    for source in ['sleeping_idle','laying_sleeping']:
        pose=sample_pose(tracks(read_kf((ROOT/'docs/assets/sleep_motion_20261120'/source/rig/'sleep.kf').read_bytes())),0)
        mixed=blend_anatomical(pose,pose,.5,bones,fk,cfg);a,b=fk(pose),fk(mixed);error=max(np.linalg.norm(a[n][:3,3]-b[n][:3,3])for n in bones)
        assert error<1e-3,(rig,source,'identical-pose blend moved a joint',error)
        for side in ['L','R']:
            for upper,middle,end in [('UpperArm','Forearm','Hand'),('Thigh','Calf','Foot')]:
                u,m,e=['Bip01 '+side+' '+n for n in [upper,middle,end]];axis=a[e][:3,3]-a[u][:3,3];axis/=np.linalg.norm(axis)
                av=a[m][:3,3]-a[u][:3,3];bv=b[m][:3,3]-b[u][:3,3];av-=axis*(av@axis);bv-=axis*(bv@axis)
                assert av@bv>0,(rig,source,m,'elbow/knee bend inverted')
        print('PASS',rig,source,'identical pose retained, hinge direction retained; maximum joint change',error)
