"""Measure the exported shield poses, anatomical bends, contact clocks and weapon direction."""
import argparse
import json
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

from bake_furniture_contacts import rig_fk
from build_shield_strafe import BODIES
from build_ground_carry import bank_for
from build_surface_swim import CHAIN, ROOT, animation_keys, local_matrix, sample, tracks
from test_guard_skin_contact import read_mesh
from test_shield_strafe import check_forearm_in_brace, check_forearm_surface, weapon_surface
from test_sleep_variants import sampler


def angle(a,b):
    return np.degrees(Rotation.from_matrix(a.T@b).magnitude())


def check(meshes,rig, crouch_only=False, shield=None):
    family='xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    folder=ROOT/'Animations'/family
    shared=ROOT/'Animations/xbase_anim'
    body=json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    bones=body['bones']
    fk=rig_fk(bones)
    bind={n:np.array(bones[n]['world'])[:3,:3].T for n in CHAIN}
    sources={'actions':[(meshes/(family+'.kf'),['weapononehand','jump1h',*(f'hit{i}' for i in range(1,6))]),
                        (shared/'zz_requiem_running_jump.kf',['requiemjumpforward']),
                        (shared/'zz_requiem_sprint.kf',['requiemsprintforward']),
                        (shared/'requiemsprintforwarddress.kf',['requiemsprintforwarddress']),
                        (shared/'zz_requiem_light_landing.kf',['rqlandlight']),
                        (shared/'zz_requiem_crouch_walk.kf',['rqlandsoft','rqlandhard','requiemsprintstop'])],
             'crouch':[(shared/'requiem_crouch_sword.kf',None)],
             'dodge':[(folder/'requiem_dodge.kf',None)],
             'dodge_strafe':[(folder/'requiem_dodge_shield_strafe.kf',None)]}
    for kind,files in sources.items():
        if crouch_only and kind!='crouch': continue
        dest,dk,pose=sampler((folder/('requiem_shield_'+kind+'.kf')).read_bytes())
        crouch=kind=='crouch'
        if crouch:
            carry=bank_for(folder/'requiem_shield_carry.kf')
            rest=animation_keys(carry)['requiemshieldcarryidle: start']
            grip={n:local_matrix(sample(c,rest)) for n,c in tracks(carry).items()
                  if n.startswith('Bip01 L Finger') or n in ('Bip01 L Hand','Bip01 L Forearm')}
            if shield is not None:
                nodes,*_=read_mesh(meshes/(rig.removeprefix('x')+'.nif'))
                transform=next(v for name,v in nodes.values() if name=='Shield Bone')
                mount=np.eye(4)
                mount[:3,3]=transform[:3]
                mount[:3,:3]=np.reshape(transform[3:12],(3,3))*transform[12]
        if not crouch:
            assert set(dest)==set(CHAIN[3:])
            assert all(key.endswith((': start',': stop')) for key in dk)
        count=0
        worst_bend=0.
        worst_twist=0.
        shoulder_shift=0.
        for path,groups in files:
            base,sk,source=sampler(path.read_bytes())
            if groups is None: groups=[k.split(':')[0] for k in sk if k.endswith(': start')]
            for group in groups:
                label=group.removesuffix('sword')+'armedshield' if crouch else 'requiemshieldalign'+group
                start=sk[group+(': equip start' if group=='weapononehand' else ': start')]
                end=sk[group+(': unequip stop' if group=='weapononehand' else ': stop')]
                offset=dk[label+': start']-start
                assert abs(dk[label+': stop']-offset-end)<.00015,(rig,group)
                if crouch:
                    assert set(base)==set(dest)
                    for key,t in sk.items():
                        if key.startswith(group+':'):
                            assert abs(dk[key.replace(group+':',label+':',1)]-offset-t)<.00015,(rig,key)
                # Body markers include all weapon windows and all 72 side-dodge entrances.
                stamps={t for k,t in sk.items() if k.startswith(group+':') and start<=t<=end}
                stamps.update(np.linspace(start,end,round((end-start)*(60 if crouch else 12))+2))
                observed=(*CHAIN,'Bip01 L Thigh','Bip01 R Thigh','Bip01 L Calf','Bip01 R Calf','Bip01 L Foot','Bip01 R Foot',
                          'Bip01 R Clavicle','Bip01 R UpperArm','Bip01 R Forearm','Bip01 R Hand')
                if crouch:
                    observed+=('Weapon Bone','Bip01 L Clavicle','Bip01 L UpperArm',*grip)
                for t in stamps:
                    donor={n:(source(n,0,t),source(n,1,t)) for n in observed if n in base}
                    patch={n:(pose(n,0,t+offset),pose(n,1,t+offset)) for n in observed if n in dest}
                    original,adjusted=fk(donor),fk({**donor,**patch})
                    chain=[adjusted[n][:3,:3]@bind[n] for n in CHAIN[2:6]]
                    twist=max(abs(Rotation.from_matrix(a.T@b).as_rotvec(degrees=True)[2]) for a,b in zip(chain,chain[1:]))
                    worst_twist=max(worst_twist,twist)
                    a,b='Bip01 Neck','Bip01 Head'
                    bend=angle(adjusted[a][:3,:3]@bind[a],adjusted[b][:3,:3]@bind[b])
                    assert bend<27.2,(rig,group,'neck',t,bend)
                    worst_bend=max(worst_bend,bend)
                    for n in CHAIN[3:]:
                        assert np.allclose(patch[n][1],donor[n][1],atol=.025),(rig,group,n,'anchor')
                    if crouch:
                        for n,reference in grip.items():
                            assert np.allclose(local_matrix((*patch[n],1.)),reference,atol=.0002),(rig,label,t,n)
                        blade=adjusted['Bip01 R Hand'] @ local_matrix((*patch['Weapon Bone'],1.))
                        assert blade[1,1]>.8 and abs(blade[0,1])<.24,(rig,label,t,'reversed blade')
                        if shield is not None:
                            check_forearm_in_brace(adjusted,mount)
                            if body.get('meshes'):
                                check_forearm_surface(body,adjusted,mount,shield)
                        for n in ('Bip01 L Foot','Bip01 R Foot'):
                            assert np.allclose(adjusted[n],original[n],atol=.04),(rig,group,n,t,'foot',np.max(np.abs(adjusted[n]-original[n])))
                    wrist='Bip01 R Hand'
                    turn=angle(original[wrist][:3,:3],adjusted[wrist][:3,:3])
                    assert turn<.35,(rig,group,'weapon alignment',t,turn)
                    shoulder_shift=max(shoulder_shift,np.linalg.norm(adjusted[wrist][:3,3]-original[wrist][:3,3]))
                count+=1
        assert worst_twist<26,(rig,kind,'spinal twist',worst_twist)
        if not crouch:
            assert shoulder_shift<1.5,(rig,kind,'weapon trajectory',shoulder_shift)
        print(f'{rig}: {kind}, {count} groups, maximum spine twist {worst_twist:.1f}°, head bend {worst_bend:.1f}°, maximum hand displacement {shoulder_shift:.1f} units',flush=True)


def check_view(meshes,rig):
    nodes,parents,*_ = read_mesh(meshes/(rig+'.nif'))
    i,transform = next((i,v) for i,(name,v) in nodes.items() if name=='Shield Bone')
    assert nodes[parents[i]][0]=='Bip01 L Hand'
    mount = np.eye(4)
    mount[:3,:3] = np.reshape(transform[3:12],(3,3))*transform[12]
    mount[:3,3] = transform[:3]
    native = bank_for(meshes/'xbase_anim.1st.kf')
    dodge = bank_for(ROOT/'Animations'/rig/'requiem_dodge.kf')
    sources=[(animation_keys(b),tracks(b)) for b in (native,dodge)]
    for file,prefix in [('actions','requiemshieldgrip'),('chops','requiemshieldchop'),('guard','requiemguardshield')]:
        path = ROOT/'Animations'/rig/('requiem_guard.kf' if file=='guard' else 'requiem_shield_'+file+'.kf')
        bank = bank_for(path)
        channels,keys = tracks(bank),animation_keys(bank)
        names = {k.split(':')[0] for k in keys if k.startswith(prefix)}
        if file=='actions':
            assert all(n.startswith('Bip01 L ') for n in channels)
            assert len(names)==26 and all(k.endswith((': start',': stop')) for k in keys)
        for name in names:
            bounds = [t for k,t in keys.items() if k.startswith(name+':')]
            start,end=min(bounds),max(bounds)
            if file=='actions':
                group=name.removeprefix(prefix)
                a,b=('equip start','unequip stop') if group=='weapononehand' else ('start','stop')
                source_keys,original=next((k,c) for k,c in sources if group+': '+a in k)
                origin=source_keys[group+': '+a]
                assert abs((end-start)-(source_keys[group+': '+b]-origin))<1e-5
            for t in np.linspace(start,end,121):
                # The attachment and wrist are both relative to the forearm;
                # movement of their common ancestors cancels in this test.
                wrist=local_matrix(sample(channels['Bip01 L Hand'],t))
                check_forearm_in_brace({'Bip01 L Hand':wrist,'Bip01 L Forearm':np.eye(4)},mount)
                if file=='actions':
                    for part in ('UpperArm','Forearm'):
                        n='Bip01 L '+part
                        assert np.allclose(local_matrix(sample(channels[n],t)),
                                           local_matrix(sample(original[n],origin+t-start)),atol=.001),(rig,name,n)
        print(rig,file,len(names),'first-person shield grips PASS',flush=True)


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--view-skeletons',type=Path,help='also verify the native first-person NIF attachments and armed KF')
    parser.add_argument('--crouch-only',action='store_true',help='check only the Sneak gait bank')
    parser.add_argument('--shield',type=Path,help='check the Sneak forearm against an actual shield mesh')
    args=parser.parse_args()
    shield=weapon_surface(args.shield) if args.shield else None
    for rig in BODIES:
        check(args.meshes,rig,args.crouch_only,shield)
    if args.view_skeletons:
        for rig in ('xbase_anim.1st','xbase_animkna.1st'):
            check_view(args.view_skeletons,rig)
