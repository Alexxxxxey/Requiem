"""Check the shipped armed jumps against their original motion and lateral ground gait."""
import argparse
import json
from pathlib import Path

import numpy as np

from build_swim_thrust import axis_rotation
from build_armed_jump import DONORS, LEGS, MARKERS, ROOT, SHIELD_BODIES, bank_for
from bake_furniture_contacts import rig_fk
from build_surface_swim import animation_keys, local_matrix, sample, tracks, unit
from standing_dodge_strafe import sole_points
from test_ground_carry import check_posed_arm_clearance
from test_guard_skin_contact import read_mesh
from test_shield_strafe import check_forearm_in_brace, intersecting_triangles, weapon_surface


def bearings(world):
    vectors = []
    for thigh,calf,foot,toe in LEGS.values():
        hip,knee,ankle,pad = (world[n][:3,3] for n in (thigh,calf,foot,toe))
        bend = knee-hip-(ankle-hip)*((knee[2]-hip[2])/(ankle[2]-hip[2]))
        vectors.extend((pad-ankle,bend))
    xy = np.array(vectors)[:,:2]
    return xy/np.linalg.norm(xy,axis=1)[:,None]


def check_landing_foot(world, grounded, direction):
    foot = 'Bip01 '+direction[0].upper()+' Foot'
    footprint = grounded[foot][:2,3]-grounded['Bip01'][:2,3]
    assert np.linalg.norm(world[foot][:2,3]-footprint)<.15,(direction,'touchdown misses gait plant')


def check(rig, sword=None):
    body = json.loads((ROOT/'docs/assets'/SHIELD_BODIES[rig]).read_text())
    fk = rig_fk(body['bones'])
    path = ROOT/'Animations'/rig
    jump_folder = path.with_name('xbase_anim') if rig=='xbase_anim_female' else path
    bank = bank_for(jump_folder/'requiem_armed_jump.kf')
    carry = bank_for(path/'requiem_ground_carry.kf')
    keys,clips = animation_keys(bank),tracks(bank)
    ground_keys,ground = animation_keys(carry),tracks(carry)
    idle = ground_keys['requiemgroundidle: start']
    elbow,wrist = 'Bip01 R Forearm','Bip01 R Hand'
    rest_elbow = sample(ground[elbow],idle)
    upper_axis,fore_axis = unit(rest_elbow[1]),unit(sample(ground[wrist],idle)[1])
    bent = local_matrix(rest_elbow)[:3,:3]
    hinge = unit(np.cross(upper_axis,bent @ fore_axis))
    straight = axis_rotation(hinge,-np.arccos(upper_axis @ bent @ fore_axis)) @ bent
    soles = {s:sole_points(body,foot,toe) for s,(_,_,foot,toe) in LEGS.items()}
    def world(ch,t):
        return fk({n:sample(v,t)[:2] for n,v in ch.items() if n in body['bones']})

    for group,source in DONORS.items():
        base = 'requiemjump'+group
        donor = bank_for(ROOT/'Animations/xbase_anim'/f'zz_requiem_{source}_jump.kf')
        markers = np.array([animation_keys(donor)[base+': '+k] for k in MARKERS])
        for direction in (('','left','right') if group in ('forward','walk') else ('',)):
            name = base+direction+'armed'
            stamps = np.array([keys[name+': '+k] for k in MARKERS])
            assert np.allclose(stamps-stamps[0],markers,atol=1e-6),name
            frames = np.linspace(0,markers[-1],48)
            surface_poses = []
            for t in frames+stamps[0]:
                w = world(clips,t)
                wrist = w['Bip01 R Hand'][:3,3]
                knuckles = np.mean([w['Bip01 R Finger'+i][:3,3] for i in ('1','2')],axis=0)
                forearm = wrist-w['Bip01 R Forearm'][:3,3]
                assert unit(knuckles-wrist) @ unit(forearm) > np.cos(np.radians(1)), (name,t,'bent wrist')
                local = local_matrix(sample(clips[elbow],t))[:3,:3]
                fore = local @ fore_axis
                angle = np.arccos(np.clip(upper_axis @ fore,-1.,1.))
                hinge_only = axis_rotation(hinge,angle) @ straight
                deviation = np.degrees(np.arccos(np.clip((np.trace(hinge_only.T @ local)-1)/2,-1.,1.)))
                assert abs(hinge @ fore)<.005 and np.cross(upper_axis,fore) @ hinge>0,(name,t,'elbow plane')
                assert deviation<(27 if group=='back' else 13 if group=='forward' else 1),(name,t,'forearm twist',deviation)
                socket = w['Bip01 R Hand'] @ local_matrix(sample(clips['Weapon Bone'],t))
                if sword is not None and body.get('meshes'):
                    w['Weapon Bone'] = socket
                    surface_poses.append((t,w))
                axis = socket[:3,1]
                for joint in ('Head','Neck','Spine2','L Hand'):
                    delta = w['Bip01 '+joint][:3,3]-socket[:3,3]
                    closest = np.clip(delta@axis,2,70)*axis
                    assert np.linalg.norm(delta-closest)>16,(name,joint,'blade clearance')
            if surface_poses:
                edge = sword[sword[:,:,1].min(axis=1)>9.]
                check_posed_arm_clearance(body,surface_poses,sides=('R',),sword=sword,blade=edge)
            if not direction:
                original = tracks(donor)
                for t in frames:
                    a,b = world(original,t),world(clips,t+stamps[0])
                    for n in original:
                        if n in body['bones'] and not n.startswith('Bip01 R Finger') and n not in (
                                'Bip01 R UpperArm','Bip01 R Forearm','Bip01 R Hand','Weapon Bone'):
                            assert np.allclose(a[n],b[n],atol=.001),(name,n)
                    assert np.allclose(a['Bip01 R UpperArm'][:3,3],b['Bip01 R UpperArm'][:3,3],atol=.001)
                    # Running opens the shoulder slightly for rib clearance.
                    # The hand still follows the donor swing in the fore/aft axis.
                    hand = 'Bip01 R Hand'
                    reach = a[hand][:3,3]-a['Bip01 R UpperArm'][:3,3]
                    shift = b[hand][:3,3]-a[hand][:3,3]
                    assert abs(shift[1])<.03,(name,t,'changed arm swing')
                    limit = 2*np.sin(np.radians(9.1 if group=='back' else 11.1)/2)*np.linalg.norm(reach) if group in ('forward','back') else 0
                    assert np.linalg.norm(shift)<limit+.03,name
                continue
            gait = 'requiemground'+('walk' if group=='walk' else 'run')+direction
            first,last = (ground_keys[gait+': loop '+k] for k in ('start','stop'))
            facing = bearings(world(clips,stamps[0]))
            poses = (bearings(world(ground,t)) for t in np.linspace(first,last,48,endpoint=False))
            assert min(np.max(abs(v-facing)) for v in poses)<.002,(name,'takeoff')
            for t in frames:
                w=world(clips,t+stamps[0])
                assert np.allclose(w['Bip01'][:2,3],0.,atol=.001),name
                assert np.max(abs(bearings(w)-facing))<.008,(name,'airborne turn')
            w=world(clips,stamps[2])
            check_landing_foot(w,world(ground,ground_keys[gait+': '+direction+' plant']),direction)
            height = {s:w[foot][2,3]+min(soles[s]@w[foot][2,:3]) for s,(_,_,foot,_) in LEGS.items()}
            lead = direction[0].upper()
            assert abs(height[lead])<.2 and height['R' if lead=='L' else 'L']>4,(name,height)


def check_shield(rig, body_path, meshes, blade, plate):
    body = json.loads((ROOT/'docs/assets'/body_path).read_text())
    fk = rig_fk(body['bones'])
    bank = bank_for(ROOT/'Animations'/rig/'requiem_shield_jump.kf')
    keys, channels = animation_keys(bank),tracks(bank)
    soles = {s:sole_points(body,foot,toe) for s,(_,_,foot,toe) in LEGS.items()}
    gait_bank=bank_for(ROOT/'Animations'/rig/'requiem_shield_strafe.kf')
    gait_keys,gait_channels=animation_keys(gait_bank),tracks(gait_bank)
    if plate is not None:
        nodes = read_mesh(meshes/(rig.removeprefix('x')+'.nif'))[0]
        transform = next(v for n,v in nodes.values() if n=='Shield Bone')
        socket = np.eye(4)
        socket[:3,3], socket[:3,:3] = transform[:3],np.reshape(transform[3:12],(3,3))
    for family,dirs in (('standing',('',)),('walk',('','left','right','back')),
                        ('forward',('','left','right')),('back',('',))):
        source = bank_for(ROOT/'Animations/xbase_anim'/f'zz_requiem_{DONORS[family]}_jump.kf')
        native = animation_keys(source)
        for d in dirs:
            base = 'requiemjump'+family
            name = base+d+'shield'
            marks = np.array([keys[name+': '+m] for m in MARKERS])
            assert np.allclose(marks-marks[0],[native[base+': '+m] for m in MARKERS],atol=2e-6),name
            body_poses = []
            for t in np.unique(np.r_[marks,np.linspace(marks[0],marks[-1],45)]):
                pose = {n:sample(c,t)[:2] for n,c in channels.items()}
                world = fk(pose)
                assert np.max(abs(world['Bip01'][:2,3]))<.002,(name,'double root travel')
                for side in ('R','L'):
                    wrist = world['Bip01 '+side+' Hand'][:3,3]
                    assert wrist[2]<world['Bip01 '+side+' UpperArm'][2,3]-10,(name,'grip lifted over shoulder')
                if t==marks[2]:
                    height = {s:world[foot][2,3]+min(soles[s]@world[foot][2,:3]) for s,(_,_,foot,_) in LEGS.items()}
                    assert abs(min(height.values()))<.25,(name,'contact',height)
                    if d in ('left','right'):
                        gait='requiemgroundshield'+('walk' if family=='walk' else 'run')+d
                        plant=gait_keys[gait+': '+d+' plant']
                        grounded=fk({n:sample(c,plant)[:2] for n,c in gait_channels.items()})
                        check_landing_foot(world,grounded,d)
                        lead = d[0].upper()
                        assert height[lead]<.25 and height['L' if lead=='R' else 'R']>4,(name,'landing foot',height)
                if plate is not None:
                    check_forearm_in_brace(world,socket)
                    sword = world['Bip01 R Hand'] @ local_matrix(pose['Weapon Bone'])
                    mount = world['Bip01 L Hand'] @ socket
                    assert not intersecting_triangles(blade@sword[:3,:3].T+sword[:3,3],
                                                      plate@mount[:3,:3].T+mount[:3,3]),(name,'shield rim',t)
                    if body.get('meshes'):
                        world['Weapon Bone'] = sword
                        body_poses.append((t,world))
            if body_poses:
                check_posed_arm_clearance(body,body_poses,sides=(),sword=blade)
    print(rig,'nine shield jump groups, both grips and landing feet PASS')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--meshes',type=Path)
    parser.add_argument('--sword',type=Path)
    parser.add_argument('--shield',type=Path)
    args = parser.parse_args()
    if any((args.meshes,args.sword,args.shield)) and not all((args.meshes,args.sword,args.shield)):
        parser.error('pass the native mesh directory, sword and shield together')
    blade = weapon_surface(args.sword) if args.sword else None
    for rig in SHIELD_BODIES:
        check(rig,blade)
    print('PASS all eight armed jumps on three rigs: elbow hinge, straight wrist, grip clearance, foot contacts and timing')
    plate = weapon_surface(args.shield) if args.shield else None
    for rig,body_path in SHIELD_BODIES.items():
        check_shield(rig,body_path,args.meshes,blade,plate)
