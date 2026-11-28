"""Bake moving-turn support against travel, using the central movement profile."""
import copy
import json
import tempfile
from functools import lru_cache
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
from bake_furniture_contacts import rig_fk, fit_pose_targets
from check_project import library_runner
from bed_sleep_study import sample_pose


@lru_cache(maxsize=1)
def movement_profiles():
    root=Path(__file__).resolve().parents[1]
    with tempfile.TemporaryDirectory(prefix='requiem-turn-travel-') as folder:
        script,result=Path(folder)/'export.lua',Path(folder)/'values.txt'
        script.write_text('local c=dofile('+json.dumps(str(root/'scripts/Requiem/balance_config.lua'))+').movement.crouchWalkAnimation\n'
            'local f=assert(io.open('+json.dumps(str(result))+',"w"))\n'
            'for _,mode in ipairs({"sneakWalking","sneakRunning"}) do local t=c.sourceTurn[mode]\n'
            'f:write(mode," ",mode=="sneakWalking" and c.nativeVelocity.forward or c.runVelocity.forward," ",t.entrySeconds," ",t.plantScale," ",t.plantSeconds," ",t.recoverSeconds,"\\n") end\nf:close()\n')
        library_runner()(script,True)
        return {r[0]:dict(zip(('velocity','entry','plant','hold','recover'),map(float,r[1:])))
            for r in (line.split()for line in result.read_text().splitlines())}


def speed_scale(t,profile):
    entry,plant,hold,recover=[profile[k]for k in ('entry','plant','hold','recover')]
    if t<entry:
        q=max(0.,t/entry)
        return 1+(plant-1)*q*q*(3-2*q)
    q=np.clip((t-hold)/(recover-hold),0,1)
    return float(plant+(1-plant)*q*q*(3-2*q))


def distance(t,profile):
    """Exact integral of the owner's cubic entry/plant/recovery speed scale."""
    entry,plant,hold,recover=[profile[k]for k in ('entry','plant','hold','recover')]
    q=np.clip(t/entry,0,1)
    value=entry*(q+(plant-1)*(q**3-.5*q**4))
    value+=max(0.,min(t,hold)-entry)*plant
    width=recover-hold;q=np.clip((t-hold)/width,0,1)
    value+=width*(plant*q+(1-plant)*(q**3-.5*q**4))
    value+=max(0.,t-recover)
    return float(value*profile['velocity'])


def support_anchor(phase,steps,duration,profile):
    """Aim each plant around the middle of its travel, with a smooth swing."""
    stances=[(0,steps[0][0])]+[(a[1],b[0])for a,b in zip(steps,steps[1:])]+[(steps[-1][1],1)]
    anchors=[.5*(distance(a*duration,profile)+distance(b*duration,profile))for a,b in stances]
    for i,(start,stop,_)in enumerate(steps):
        if phase<=start:return anchors[i]
        if phase<stop:
            q=(phase-start)/(stop-start);q=q*q*(3-2*q)
            return anchors[i]*(1-q)+anchors[i+1]*q
    return anchors[-1]


def fit_travel(samples,rig,record,spec,profile,heading_degrees,sign):
    """Keep planted ankles fixed in the modelled world while the actor travels.

    The existing heading bin selects the native travel direction. Root yaw
    compensation is applied by its usual packer after this anatomical fit.
    """
    fk=rig_fk(rig['bones']);duration=record['samples'][-1][0]
    direction=Rotation.from_euler('z',sign*heading_degrees,degrees=True).apply([0.,1.,0.])
    # Fit legs more densely than the carried torso/arms. Their nlerp midway
    # between sparse IK keys otherwise bows a planted ankle off its path.
    names=samples[0][1]
    channels={n:[(1,[(t,tuple(p[n][i]),())for t,p in samples])for i in (0,1)]for n in names}
    times=np.linspace(0,duration,round(duration*spec['travelSampleFps'])+1)
    samples=[(float(t),sample_pose(channels,float(t)))for t in times]
    output=[]
    for t,source in samples:
        phase=t/duration
        q=np.clip(t/spec['entrySeconds'],0,1);r=np.clip((duration-t)/spec['exitSeconds'],0,1)
        blend=float(q*q*(3-2*q)*r*r*(3-2*r))
        if blend<1e-9:
            output.append((t,source));continue
        frame=copy.deepcopy(source);world=fk(frame);targets={};poles={}
        for side in ('L','R'):
            foot,knee=f'Bip01 {side} Foot',f'Bip01 {side} Calf'
            offset=(distance(t,profile)-support_anchor(phase,record['steps'][side],duration,profile))*blend
            targets[foot]=world[foot][:3,3]-direction*offset
            poles[foot]=world[knee][:3,3]
        maximum=float('inf')
        for side in ('L','R'):
            hip,knee,ankle=[world[f'Bip01 {side} {part}'][:3,3]for part in ('Thigh','Calf','Foot')]
            reach=np.linalg.norm(knee-hip)+np.linalg.norm(ankle-knee)-.025
            target=targets[f'Bip01 {side} Foot'];xy=np.linalg.norm(target[:2]-hip[:2])
            assert xy<reach,(heading_degrees,side,t,'travel exceeds horizontal leg reach')
            allowed=target[2]+np.sqrt(reach*reach-xy*xy)-(hip[2]-frame['Bip01'][1][2])
            maximum=min(maximum,allowed)
        softness=spec['reachBlendUnits']*blend
        height=frame['Bip01'][1][2]
        frame['Bip01'][1]=np.array(frame['Bip01'][1],dtype=float)
        frame['Bip01'][1][2]=-softness*np.logaddexp(-height/softness,-maximum/softness)
        frame,limited=fit_pose_targets(frame,rig['bones'],fk,targets,poles,anatomical=True)
        assert not limited,(heading_degrees,t,'limited travel support')
        output.append((t,frame))
    return output
