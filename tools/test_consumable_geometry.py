"""Check rendered consumable scale and the perfume arm sweep against Robert bodies."""
import argparse
import json
from pathlib import Path
from struct import unpack_from

import numpy as np

from build_boxing_idle import BODIES, rig_fk
from build_drink_animation import BEVERAGE_RIMS, FOODS, RIGS, RIMS, ROOT
from build_fist_gaits import source
from build_offhand_throw_animation import node_transform_offset
from build_requiem_cities_side_room import surfaces
from test_fist_gaits import intersecting_triangles, pose_at, skin_surface


def check_sizes(meshes):
    bottles = [(f'm/misc_potion_{name}_01', 'drink_'+name, rim) for name,rim in RIMS.items()]
    bottles += [(f'n/potion_{name}_01', 'beverage_'+name, rim) for name,rim in BEVERAGE_RIMS.items()]
    bottles.append(('n/potion_t_bug_musk_01', 'consume_perfume', 8))
    # Every retained retail face must have the same XYZ in the opened mesh.
    for stem,prop,rim in bottles:
        opened = {tex: v[:,:3][f] for tex,v,f in surfaces(ROOT/'meshes/Requiem'/(prop+'.nif'))}
        for tex,v,f in surfaces(meshes/(stem+'.nif')):
            if tex not in opened:
                assert not any(word in tex.lower() for word in ('label','bottle','crock')), tex
                continue
            if 'label' not in tex.lower():
                f = f[(v[f,2]<=rim+.08).all(axis=1)]
            assert np.allclose(v[:,:3][f], opened[tex][:len(f)], atol=1e-5), stem
    for folder in [*RIGS,'base_anim_female.1st']:
        for side in 'rl':
            data = (ROOT/'Animations'/folder/f'requiem_drink_{side}.nif').read_bytes()
            for stem in [*FOODS,'m/beerbarrel',*(entry[0] for entry in bottles)]:
                bone = 'RqUse_'+Path(stem).name+side.upper()
                xform = unpack_from('<13f',data,node_transform_offset(data,bone))
                rotation = np.reshape(xform[3:12],(3,3))
                assert xform[12]==1 and np.allclose(rotation.T@rotation,np.eye(3),atol=1e-5)
                assert np.isclose(np.linalg.det(rotation),1), (folder,bone)


def check_contact(meshes,rig):
    from build_bed_animation import add, mul, turn
    from build_casting_animation import bone_parent, reference_pose

    _,ref,_ = reference_pose((meshes/RIGS[rig]).read_bytes())
    folder = ROOT/'Animations'/rig
    keys,tracks,_ = source(folder/'requiem_drink.kf')
    first = rig.endswith('.1st')
    mouth = np.array(ref['Bip01 Head'][0])+[0,(12 if 'kna' in rig else 8.1)+(5 if first else 0),-1 if first else 1]
    loaf = np.concatenate([v[:,:3] for tex,v,_ in surfaces(meshes/'n/ingred_bread_01.nif') if tex])
    for side,letter in [('right','R'),('left','L')]:
        data = (folder/f'requiem_drink_{letter.lower()}.nif').read_bytes()
        for family,stem,points,limit in [
                ('rqeat','ingred_bread_01',loaf,1.45),
                ('rqtankard','beerbarrel',np.array([[-3.6,0,11.4]]),.18),
                ('rqbeverage','potion_local_brew_01',np.array([[0,0,10.0]]),.18),
                ('rqdrink','misc_potion_quality_01',np.array([[0,0,10.5]]),.18)]:
            group = family+side+': '
            phases = [keys[group+('bite' if family=='rqeat' else 'sip')]]
            if family in ('rqbeverage','rqtankard'):
                phases.append(keys[group+'start']+1.91)
            xf = unpack_from('<13f',data,node_transform_offset(data,'RqUse_'+stem+letter))
            held = points @ np.reshape(xf[3:12],(3,3)).T + xf[:3]
            for t in phases:
                local = pose_at(tracks,t)
                world = dict(ref)
                for joint in ('Clavicle','UpperArm','Forearm','Hand'):
                    name = 'Bip01 '+letter+' '+joint
                    pos,q = world[bone_parent(name)]
                    rot,delta = local[name]
                    world[name] = (add(pos,turn(q,delta)),mul(q,rot))
                hand,q = world[name]
                transformed = np.array([add(hand, turn(q,p)) for p in held])
                gap = np.linalg.norm(transformed-mouth,axis=1).min()
                assert gap<limit, (rig,side,family,'contact',gap)


def check_perfume(meshes, rig):
    body = json.loads((ROOT/'docs/assets'/BODIES[rig]).read_text())
    fk = rig_fk(body['bones'])
    torso = skin_surface(body, ('chest','neck','groin'))
    base = {}
    for stock in dict.fromkeys(('xbase_anim.kf', RIGS[rig])):
        keys,channels,_ = source(meshes/stock)
        base.update(pose_at(channels,keys['idle: start']))
    keys,channels,_ = source(ROOT/'Animations'/rig/'requiem_drink.kf')
    flask = np.concatenate([v[:,:3][f] for _,v,f in surfaces(ROOT/'meshes/Requiem/consume_perfume.nif')])
    # Allow contact at the opening. The wider body of the vial must stay outside.
    flask = flask[(flask[:,:,2]<6).all(axis=1)]
    for side,letter in [('right','R'),('left','L')]:
        sockets = (ROOT/'Animations'/rig/f'requiem_drink_{letter.lower()}.nif').read_bytes()
        xf = unpack_from('<13f',sockets,node_transform_offset(sockets,'RqUse_potion_t_bug_musk_01'+letter))
        held = flask @ np.reshape(xf[3:12],(3,3)).T + xf[:3]
        arm = skin_surface(body,tuple(side+' '+part for part in ('hand','wrist','forearm')))
        tracks = {n:k for n,k in channels.items() if n.startswith('Bip01 '+letter+' ')}
        start,stop = [keys['rqperfume'+side+': '+label] for label in ('start','stop')]
        for t in np.linspace(start,stop,round((stop-start)*60)+1):
            world = fk({**base, **pose_at(tracks,t)})
            chest = torso(world)
            hits = intersecting_triangles(arm(world),chest)
            assert not hits,(rig,side,round(t-start,3),len(hits))
            if keys['rqperfume'+side+': show'] <= t < keys['rqperfume'+side+': stow']:
                hand = world['Bip01 '+letter+' Hand']
                assert not intersecting_triangles(held @ hand[:3,:3].T + hand[:3,3], chest), (
                    rig,side,round(t-start,3),'vial through torso')
        print(f'{rig}: {side} perfume sweep clear at 60 Hz',flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    meshes = parser.parse_args().meshes
    check_sizes(meshes)
    for rig in RIGS:
        check_contact(meshes,rig)
    for rig in ('xbase_anim_female','xbase_anim'):
        check_perfume(meshes,rig)
