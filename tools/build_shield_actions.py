"""Fit the sword-and-shield spine through crouches, sword actions, jumps and dodges."""
import argparse
import json
from bisect import bisect_left
from operator import itemgetter
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

from build_armed_crouch import crop
from build_ground_carry import append_frame, bank_for, cycle
from build_guard_animation import braced_wrist
from build_female_locomotion_pack import compose
from build_offhand_throw_animation import boundary_value
from build_shield_strafe import BODIES
from build_surface_swim import CHAIN, ROOT, animation_keys, encode_sequence, sample, tracks


def rotations(track, stamps):
    keys = track[0][1]
    if not keys:
        return Rotation.identity(len(stamps))
    times = [k[0] for k in keys]
    quats = np.roll(np.array([k[1] for k in keys]),-1,axis=1)
    if len(keys)==1:
        return Rotation.from_quat(np.repeat(quats,len(stamps),axis=0))
    return Slerp(times,Rotation.from_quat(quats))(np.clip(stamps,times[0],times[-1]))


def arc(a,b,fraction):
    return a * Rotation.from_rotvec((a.inv()*b).as_rotvec()*fraction)


def fit(channels, bind, stamps, crouch):
    root, pelvis, spine, thorax, ribs, neck, head = CHAIN
    world = {}
    parent = Rotation.identity()
    for name in CHAIN:
        parent = world[name] = parent * rotations(channels[name],stamps)
    basis = {n:r*bind[n].inv() for n,r in world.items()}
    # In crouches the lower spine can fold through the hips. Move the entire
    # arc, then express the two thigh sockets in the new pelvis/spine frame.
    base = basis[pelvis if crouch else spine]
    shoulder = basis[neck]
    if crouch:
        shoulder = arc(shoulder,basis[head],.33)
    cervical = (shoulder.inv()*basis[head]).as_rotvec()
    magnitude = np.linalg.norm(cervical,axis=1,keepdims=True)
    threshold, span = np.radians([12.,15.])
    limited = np.minimum(magnitude,threshold)+span*np.tanh(np.maximum(0.,magnitude-threshold)/span)
    eyes = shoulder * Rotation.from_rotvec(cervical * limited/np.maximum(magnitude,1e-12))
    frames = {thorax:arc(base,shoulder,.53 if crouch else .35),
              ribs:arc(base,shoulder,.80 if crouch else .70),neck:shoulder,head:eyes}
    if crouch:
        frames[spine]=arc(base,shoulder,.25)
    else:
        # Keep the moving shoulder pivot over the same point during a sword
        # swing. Tilting both thoracic frames together preserves their spacing
        # in rotation and keeps the weapon's reach through the contact frame.
        original = np.zeros((len(stamps),3))
        fitted = np.zeros_like(original)
        for parent_joint,child_joint in ((thorax,ribs),(ribs,neck)):
            bone = sampled(channels[child_joint][1],stamps,(0.,0.,0.))
            original += world[parent_joint].apply(bone)
            fitted += (frames[parent_joint]*bind[parent_joint]).apply(bone)
        axis = np.cross(fitted,original)
        length = np.linalg.norm(axis,axis=1,keepdims=True)
        tilt = np.arctan2(length,(fitted*original).sum(axis=1,keepdims=True))
        align = Rotation.from_rotvec(axis * tilt/np.maximum(length,1e-12))
        for joint in (thorax,ribs):
            frames[joint] = align*frames[joint]
    parent = world[pelvis if crouch else spine]
    result = {}
    for name in CHAIN:
        if name in frames:
            child = frames[name]*bind[name]
            result[name] = parent.inv()*child
            parent = child
    socket_changes = {}
    if crouch:
        for pivot,children in ((spine,('Bip01 L Thigh','Bip01 R Thigh','Bip01 Tail')),
                               (neck,('Bip01 L Clavicle','Bip01 R Clavicle'))):
            adjustment = (frames[pivot]*bind[pivot]).inv()*world[pivot]
            for name in children:
                if name in channels:
                    result[name] = adjustment*rotations(channels[name],stamps)
                    socket_changes[name]=adjustment
    return result,socket_changes


def sampled(channel,times,default):
    mode,keys = channel
    def at(t):
        i=bisect_left(keys,t,key=itemgetter(0))
        return boundary_value((mode,keys[max(0,i-1):i+1]),t,default)
    return np.array([at(t) for t in times])


def quaternion_keys(times,rotation):
    quats=rotation.as_quat()
    # KF uses wxyz and continuous signs between keys.
    signs=np.where(np.sum(quats[1:]*quats[:-1],axis=1)<0,-1.,1.)
    quats[1:]*=np.cumprod(signs)[:,None]
    return [(t,tuple(q),()) for t,q in zip(times,np.roll(quats,1,axis=1))]


def fit_crouch_shield(clip, source, name, carry, bind, times):
    channels, keys = carry
    gait = 'idle' if 'idle' in name or 'turn' in name else 'run' if 'run' in name else 'walk'
    rest = keys['requiemshieldcarryidle: start']
    stamps = np.full(times.shape, rest)
    if gait != 'idle':
        loop, period, feet = cycle(source,name)
        start = keys['requiemshieldcarry'+gait+': loop start']
        stamps = start + ((times-loop)/period-feet['left'])%1
    local = times-times[0]
    neck,ribs = CHAIN[-2],CHAIN[-3]
    clav,upper = 'Bip01 L Clavicle','Bip01 L UpperArm'
    # Attach the relaxed shoulder to the fitted rib cage. Turning the head
    # independently must not pull the grip around with the neck.
    neck_local = rotations([(1,clip[neck][0])],local)
    shoulder = neck_local.inv()*bind[ribs].inv()*bind[neck]
    for bone,track in channels.items():
        q,p,s = sample(track,rest)
        clip[bone] = [[(t,v,()) for t in (0.,local[-1])] for v in (q,p,s)]
    cq,cp,_ = sample(channels[clav],rest)
    clip[clav][0] = quaternion_keys(local,shoulder*Rotation.from_quat(np.roll(cq,-1)))
    clip[clav][1] = [(t,tuple(p),()) for t,p in zip(local,shoulder.apply(cp))]
    arm = rotations(channels[upper],stamps)
    if gait!='idle' and loop>times[0]:
        # Enter the lateral stride smoothly from its kneeling carry.
        blend = np.clip((times-times[0])/(loop-times[0]),0,1)
        arm = arc(rotations(channels[upper],[rest]),arm,(blend*blend*(3-2*blend))[:,None])
    clip[upper][0] = quaternion_keys(local,arm)


def build(source, groups, bind, carry=None):
    crouch = carry is not None
    keys,channels=animation_keys(source),tracks(source)
    events=next(block[2] for kind,block in source if kind=='NiTextKeyExtraData')
    rows,labels,offset={},[],0.
    for name in groups:
        native=name=='weapononehand'
        start=keys[name+(': equip start' if native else ': start')]
        end=keys[name+(': unequip stop' if native else ': stop')]
        dest=name.removesuffix('sword')+'armedshield' if crouch else 'requiemshieldalign'+name
        # Include source knots and exact segment boundaries as well as mid-stride poses.
        controls = list(CHAIN)
        if crouch:
            controls.extend(n for n in channels if n.endswith((' Thigh',' Clavicle',' Tail')))
        knots={t for n in controls for _,keys_ in channels[n][:2] for t,_,_ in keys_ if start<t<end}
        knots.update(t for t,_ in events if start<=t<=end)
        times=np.unique(np.r_[np.linspace(start,end,round((end-start)*(120 if crouch else 60))+1),list(knots)])
        local=times-start
        angles,sockets=fit(channels,bind,times,crouch)
        if crouch:
            clip={n:crop(ch,start,end) for n,ch in channels.items()}
        else:
            clip={n:[[],[],[]] for n in angles}
        for n,r in angles.items():
            clip[n][0]=quaternion_keys(local,r)
            if n in sockets or not crouch:
                points=sampled(channels[n][1],times,(0.,0.,0.))
                if n in sockets:
                    points=sockets[n].apply(points)
                if np.allclose(points,points[0],atol=1e-7,rtol=0.):
                    clip[n][1]=[(t,tuple(points[0]),()) for t in (0.,end-start)]
                else:
                    clip[n][1]=[(t,tuple(v),()) for t,v in zip(local,points)]
        if crouch:
            fit_crouch_shield(clip,source,name,carry,bind,times)
        for n,track in clip.items():
            out=rows.setdefault(n,[[],[],[]])
            for lane,entries in zip(out,track):
                lane.extend((t+offset,v,extra) for t,v,extra in entries)
        if crouch:
            for t,lines in events:
                if start<=t<=end:
                    for label in lines.lower().splitlines():
                        if label.startswith(name+':') or label.startswith(('soundgen:','sound:')):
                            labels.append((offset+t-start,label.replace(name+':',dest+':',1)))
        else:
            labels.extend(((offset,dest+': start'),(offset+end-start,dest+': stop')))
        offset+=end-start+.125
    return encode_sequence(rows,sorted(labels))


def view_grip_bank(bank, groups, closed):
    keys,channels = animation_keys(bank),tracks(bank)
    left = {n:c for n,c in channels.items() if n.startswith('Bip01 L ')}
    rows,labels,offset = {},[],0.
    for group in groups:
        start = keys[group+(': equip start' if group=='weapononehand' else ': start')]
        stop = keys[group+(': unequip stop' if group=='weapononehand' else ': stop')]
        duration = stop-start
        # Native view tracks are linear. Keep their knots, sampling the
        # corrected wrist between knots during fast hits and weapon releases.
        moving = {n:[(1,k) for k in crop(c,start,stop)] for n,c in left.items() if n not in closed}
        stamps = {t for c in moving.values() for _,k in c for t,_,_ in k}
        stamps.update(np.linspace(0,duration,round(duration*60)+1))
        for t in sorted(stamps):
            pose = {n:sample(c,t) for n,c in moving.items()}
            wrist = pose['Bip01 L Hand']
            wrist[0] = braced_wrist(wrist[0],wrist[1])
            append_frame(rows,offset+t,{**pose,**closed})
        name = 'requiemshieldgrip'+group
        labels.extend(((offset,name+': start'),(offset+duration,name+': stop')))
        offset += duration+.125
    return encode_sequence(rows,labels)


def variants(meshes,rig):
    if rig.endswith('.1st'):
        # Both views use the common native weapon bank and their own dodge.
        native = bank_for(meshes/'xbase_anim.1st.kf')
        keys = animation_keys(native)
        groups = [k.split(':')[0] for k in keys if k.endswith('1h: start')]
        groups += ['weapononehand','hit1','hit2','hit3','knockdown','knockout']
        closed = {n:sample(c,keys['idle1h: start']) for n,c in tracks(native).items() if n.startswith('Bip01 L Finger')}
        dodge = bank_for(ROOT/'Animations'/rig/'requiem_dodge.kf')
        steps = [k.split(':')[0] for k in animation_keys(dodge) if k.endswith(': start')]
        yield 'requiem_shield_actions.kf',compose([view_grip_bank(native,groups,closed),view_grip_bank(dodge,steps,closed)],.125)
        return
    folder=ROOT/'Animations'/rig
    shared=ROOT/'Animations/xbase_anim'
    body=json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())['bones']
    bind={n:Rotation.from_matrix(np.array(body[n]['world'])[:3,:3]) for n in CHAIN}
    stock='xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    source=bank_for(meshes/(stock+'.kf'))
    actions=[build(source,['weapononehand','jump1h',*(f'hit{i}' for i in range(1,6))],bind)]
    # A straight running takeoff can select the common running jump with a shield.
    for filename,groups in (
        ('zz_requiem_running_jump',['requiemjumpforward']),
        ('zz_requiem_sprint',['requiemsprintforward']),
        ('requiemsprintforwarddress',['requiemsprintforwarddress']),
        ('zz_requiem_light_landing',['rqlandlight']),
        ('zz_requiem_crouch_walk',['requiemsprintstop','rqlandsoft','rqlandhard']),
    ):
        actions.append(build(bank_for(shared/(filename+'.kf')),groups,bind))
    yield 'requiem_shield_actions.kf',compose(actions,.125)
    # Keep the forward one-handed grip when replacing the free arm with the shield.
    crouch=bank_for(shared/'requiem_crouch_sword.kf')
    groups=[k.split(':')[0] for k in animation_keys(crouch) if k.endswith(': start')]
    carry=bank_for(folder/'requiem_shield_carry.kf')
    yield 'requiem_shield_crouch.kf',build(crouch,groups,bind,(tracks(carry),animation_keys(carry)))
    base=bank_for(ROOT/'Animations'/stock/'requiem_dodge.kf')
    groups=[k.split(':')[0] for k in animation_keys(base) if k.endswith(': start')]
    yield 'requiem_shield_dodge.kf',build(base,groups,bind)
    side=bank_for(folder/'requiem_dodge_shield_strafe.kf')
    groups=[k.split(':')[0] for k in animation_keys(side) if k.endswith(': start')]
    yield 'requiem_shield_dodge_strafe.kf',build(side,groups,bind)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    for rig in ('xbase_anim','xbase_animkna','xbase_anim.1st','xbase_animkna.1st'):
        for name,data in variants(args.meshes,rig):
            path=ROOT/'Animations'/rig/name
            if args.check:
                assert data==path.read_bytes(),path
            else:
                path.write_bytes(data)
            print(rig,name,len(data),flush=True)
