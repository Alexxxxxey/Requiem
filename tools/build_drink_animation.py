"""Build the player’s consumable gestures and held props from retail assets.

Pass an extracted meshes directory containing xbase_anim*.kf and
the vanilla food and vessel meshes listed below (Morrowind, Tribunal, Bloodmoon). Requires NumPy.
"""
import argparse
from pathlib import Path
from struct import pack
from zlib import adler32

import numpy as np
from build_bed_animation import add, axis, dot, encode_sequence, inverse, mul, scale, sub, turn
from build_casting_animation import RIGS, arm_pose, bone_parent, reference_pose
from build_light_wisp import block, named, node, object_data, refs, string
from build_offhand_throw_animation import HEADER, boundary_value, quaternion_matrix, skeleton_sockets
from build_requiem_cities_side_room import encode, surfaces

ROOT = Path(__file__).resolve().parents[1]
# Highest retained body ring below each stopper, in the retail mesh's units.
RIMS = dict(bargain=11.3, cheap=13.1, standard=11.3, quality=10.5, exclusive=13.1)
LIP = 9.0  # distance from the hand to the lip in the drinking motion
BITE = 6.3
DAB = 8.0


def encode_prop(name, parts):
    records = [None, block('NiMaterialProperty', named('Glass' if name == 'Requiem open flask' else name) +
               pack('<H14f', 0, 1,1,1, 1,1,1, .2,.2,.2, 0,0,0, 24,1))]
    children = []
    for texture, vertices, faces in parts:
        index = len(records)
        children.append(index)
        records.extend((
            block('NiTriShape', object_data(('Label' if 'label' in texture.lower() else 'Glass')
                                             if name == 'Requiem open flask' else Path(texture).stem, (1,index+2)) + pack('<ii',index+1,-1)),
            block('NiTriShapeData', encode([(vertices, faces)], False)),
            block('NiTexturingProperty', named('') + pack('<HIIIiIII6x',0,2,7,1,index+3,3,2,0) + bytes(24)),
            block('NiSourceTexture', named('') + pack('<B',1) + string(texture) + pack('<IIIB',6,2,3,1)),
        ))
    assert children
    records[0] = node('NiNode',name,children)
    return HEADER + pack('<I',len(records)) + b''.join(records) + refs((0,))


def held_bottle(path, rim):
    parts = []
    for texture, vertices, faces in surfaces(path):
        body = 'bottle' in texture.lower() or 'crock' in texture.lower()
        if not body and 'label' not in texture.lower():
            continue
        if body:
            faces = faces[(vertices[faces, 2] <= rim + .08).all(axis=1)]
        if body:
            # Turn the exposed ring inward and down to form an open glass lip.
            ring = vertices[np.abs(vertices[:, 2] - rim) < .07]
            _, indices = np.unique(ring[:, :2].round(3), axis=0, return_index=True)
            ring = ring[indices]
            ring = ring[np.argsort(np.arctan2(ring[:, 1], ring[:, 0]))]
            assert len(ring) >= 6
            rim_faces = []
            strips = []
            for radius, depth in ((1,0), (.72,-.12), (.65,-1.7)):
                strip = ring.copy()
                strip[:, :2] *= radius
                strip[:, 2] += depth
                strip[:, 8:11] *= (1 if radius == 1 else .50 if depth > -1 else .18)
                strips.append(strip)
            for row in (0,1):
                for i in range(len(ring)):
                    a = len(vertices) + row*len(ring) + i
                    b = len(vertices) + row*len(ring) + (i+1)%len(ring)
                    rim_faces.extend(((a,b,b+len(ring)), (a,b+len(ring),a+len(ring))))
            vertices = np.concatenate([vertices, *strips])
            faces = np.concatenate([faces, rim_faces])
        used, remapped = np.unique(faces, return_inverse=True)
        parts.append((texture, vertices[used], remapped.reshape(faces.shape)))
    return encode_prop('Requiem open flask', parts)


# Vintage and Ancient Brandy reuse two of these bottle models.
BEVERAGE_RIMS = {'comberry_wine':11.3, 'comberry_brandy':11.3, 'cyro_brandy':9.1,
                 'cyro_whiskey':6.6, 'local_brew':10.0, 'local_liquor':10.0}

FOODS = ['f/food_kwama_egg_01', 'f/food_kwama_egg_02', 'n/ingred_bread_01',
         'n/ingred_crabmeat_01', 'n/ingred_hound_meat_01', 'n/ingred_durzog_meat_01',
         'n/ingred_rat_meat_01', 'n/ingred_ash_yam_01', 'n/ingred_scrib_jerky_01',
         'n/ingred_scrib_jelly_01', 'n/ingred_scuttle_01',
         *(f'n/ingred_6th_corpusmeat_{i:02}' for i in range(1,8))]
HAND_LIFT = {'rqeat':47, 'rqtaste':36}
HAND_YAW = {'rqeat':-29, 'rqbeverage':-18, 'rqtankard':-18, 'rqperfume':-52, 'rqtaste':-23}


def matrix(rotation):
    return np.array(quaternion_matrix(rotation)).reshape(3,3)


def food_grip(path):
    # Orient the long axis across the fingers. Translate a real point on the
    # crust or skin to the bite marker. Never rebuild or resize the rendered food.
    points = np.concatenate([v[:,:3] for tex,v,_ in surfaces(path,allow_untextured=True) if tex])
    longest = np.ptp(points,axis=0).argmax()
    upright = [axis((0,1,0),-90), axis((1,0,0),90), (1,0,0,0)][longest]
    diagonal = mul(axis((1,0,0),-21),axis((0,1,0),-18)) if path.stem=='ingred_bread_01' else (1,0,0,0)
    lift = matrix(axis((0,1,0),HAND_LIFT['rqeat']))
    rot = lift @ matrix(diagonal) @ matrix(upright)
    height = (points @ matrix(upright).T)[:,2]
    tip = points[height >= max(height)-.1].mean(axis=0)
    return rot, lift @ (0,0,BITE) - rot @ tip


def prop_grips(meshes, outputs):
    # The runtime uses the world's actual VFS model, including loose replacers.
    # An open bottle can be substituted only for the exact retail source used
    # to build it. Both representations use the same rigid socket transform.
    grips = []
    entries = []
    def register(stem, rot, offset, opened=None, rim=None):
        path = meshes/(stem+'.nif')
        name = 'RqUse_'+Path(stem).name
        grips.append((name,rot,offset))
        fields = [f"bone='{name}'"]
        if opened:
            source = path.read_bytes()
            outputs[ROOT/'meshes/Requiem'/(opened+'.nif')] = held_bottle(path,rim)
            fields += [f"open='meshes/Requiem/{opened}.nif'", f'size={len(source)}',
                       f'checksum={adler32(source)}']
        entries.append(f"    ['{stem}.nif']={{"+', '.join(fields)+'},')
    for stem in FOODS:
        register(stem, *food_grip(meshes/(stem+'.nif')))
    for tier,rim in RIMS.items():
        register(f'm/misc_potion_{tier}_01',np.eye(3),(0,0,LIP-rim),'drink_'+tier,rim)
    for name,rim in BEVERAGE_RIMS.items():
        register(f'n/potion_{name}_01',np.eye(3),(0,0,LIP-rim),'beverage_'+name,rim)
    register('n/potion_t_bug_musk_01',np.eye(3),(0,0,DAB-8),'consume_perfume',8)
    # Bloodmoon's lidded stein has a handle on +X and its drinking edge at
    # X=-3.6, Z=11.4. The handle sits towards the fingers during the two sips.
    register('m/beerbarrel',np.eye(3),(-6,0,-7.2))
    outputs[ROOT/'scripts/Requiem/consumable_grips.lua'] = (
        '-- Generated by tools/build_drink_animation.py from world-space grips.\nreturn {\n'
        +'\n'.join(entries)+'\n}\n').encode()
    return grips


def sample(keys, time):
    # Monotone cubic tangents let the wrist carry its speed through intermediate
    # guides, with a genuine hold when the rim reaches the mouth.
    def tangent(i, channel):
        if i == 0 or i == len(keys)-1:
            return 0
        a, b, c = keys[i-1:i+2]
        before = (b[1][channel]-a[1][channel]) / (b[0]-a[0])
        after = (c[1][channel]-b[1][channel]) / (c[0]-b[0])
        return 2*before*after/(before+after) if before*after > 0 else 0

    for i, ((a, first), (b, last)) in enumerate(zip(keys, keys[1:])):
        if time <= b:
            u = (time-a)/(b-a)
            return tuple((1-u)**2*((1+2*u)*x + u*(b-a)*tangent(i,k))
                         + u*u*((3-2*u)*y + (u-1)*(b-a)*tangent(i+1,k))
                         for k,(x,y) in enumerate(zip(first,last)))
    return keys[-1][1]


# Guide coordinates are relative to the mouth. Each clip specifies the point
# on the prop that touches the actor, its own reveal/contact/hide keys and path.
# contact is expressed in actor axes with the prop upright.
GESTURES = {
    'rqdrink': ((0,0,LIP), 'sip', 1.04, 2.04, [(0,(17,2,-33,0)), (.30,(16,11,-22,4)), (.64,(10,12,-7,31)),
                (.88,(1.2,1.8,-.4,66)), (1.04,(0,0,0,82)),
                (1.29,(0,0,0,106)), (1.48,(.2,.3,-.1,99)),
                (1.66,(4,6,-3,58)), (1.96,(15,11,-20,8)), (2.20,(17,2,-33,0))]),
    'rqeat': ((0,0,BITE), 'bite', .94, 1.09, [
        (0,(16,1,-32,0)), (.30,(14,9,-23,4)), (.64,(8,10,-8,12)),
        (.94,(0,0,0,18)), (1.07,(0,0,0,20)), (1.24,(3,5,-3,8)),
        (1.58,(14,7,-20,0)), (1.90,(16,1,-32,0))]),
    'rqbeverage': ((0,0,LIP), 'sip', 1.0, 2.60, [
        (0,(16,2,-33,0)), (.38,(15,13,-21,5)), (.70,(8,9,-7,37)),
        (1.00,(0,0,0,70)), (1.24,(0,0,0,92)), (1.48,(.6,1,-.8,73)),
        (1.68,(0,0,0,80)), (1.91,(0,0,0,104)), (2.13,(2,4,-3,58)),
        (2.46,(13,11,-22,8)), (2.76,(16,2,-33,0))]),
    'rqperfume': ((0,0,DAB), 'dab', .94, 2.22, [
        (0,(18,5,-32,0)), (.38,(18,15,-18,8)), (.67,(13,10,-8,34)),
        (.94,(5.5,-4.0,-6.8,63)), (1.05,(5.5,-4.0,-6.8,68)),
        (1.23,(12,6,-6.2,38)), (1.48,(5.5,-3.2,-7.8,66)), (1.56,(5.5,-3.2,-7.8,69)),
        (1.81,(15,13,-12,24)), (2.12,(18,14,-23,4)), (2.38,(18,5,-32,0))]),
}
# The mug pivots on the edge facing the actor. Its fingers wrap the handle at
# (6,0,7.2) and the near rim is at (-3.6,0,11.4) in the world mesh.
_,action,when,hide,bottle_path = GESTURES['rqbeverage']
GESTURES['rqtankard'] = ((0,-9.6,4.2),action,when,hide,
    [(t,(x,y,z,angle*.48)) for t,(x,y,z,angle) in bottle_path])

# A short lift, a deliberate pause to taste the sample, then an empty hand.
GESTURES['rqtaste'] = ((0,0,3.0), 'taste', .82, 1.04, [
    (0,(16,2,-32,0)), (.28,(14,10,-20,4)), (.57,(8,9,-7,11)),
    (.82,(0,0,0,17)), (1.03,(0,0,0,17)), (1.22,(5,7,-6,9)),
    (1.52,(14,9,-23,2)), (1.76,(16,2,-32,0))])



def drink_bank(source, rig, grips):
    rest, ref, grip = reference_pose(source)
    fp = rig.endswith('.1st')
    beast = 'kna' in rig
    head = ref['Bip01 Head'][0]
    rows, marks, sockets = {}, [], {}
    for side, sign, offset in (('R',1,0), ('L',-1,3)):
        prefix = 'Bip01 '+side+' '
        socket = 'RqDrink'+side
        # The grip centre lies between the thumb and the curled first fingers.
        local_center = (5.9,2.35,0)
        socket_rot = axis((1,0,0), 0 if sign == 1 else 180)
        mirror = matrix(socket_rot)
        nodes = [(socket,(*local_center,*mirror.flat,1))]
        for name,rotation,shift in grips:
            nodes.append((name+side,(*np.add(local_center,mirror @ shift),
                                     *(mirror @ rotation).flat,1)))
        sockets[side] = skeleton_sockets('Requiem consumables',prefix+'Hand',nodes)
        neutral = mul(axis((0,0,1),90), socket_rot)
        # Mouth-relative rim positions. At the sip the bottle pivots on the lip.
        # In first person the rim stays forward of the eye's near plane.
        mouth = add(head,(0,(12 if beast else 8.1)+(5 if fp else 0),1-(2 if fp else 0)))
        for index,(family,(contact,action,when,hide,path)) in enumerate(GESTURES.items()):
            group = family+('right' if sign == 1 else 'left')
            begin = offset+index*6
            duration = path[-1][0]
            target = mouth
            if family == 'rqperfume' and beast:
                # The scent is dabbed below the jaw, behind the projecting muzzle.
                target = sub(target,(0,3.9,0))
            lift = axis((1,0,0), HAND_LIFT.get(family,0))
            yaw = axis((0,0,1), HAND_YAW.get(family,0)*sign)
            if family == 'rqperfume' and fp:
                # The actual collar is below the first-person frustum. Keep
                # the two dabs in its lower side rather than crossing the eye.
                target = add(target,(0,11,4))
            pole = (sign*.95,.8,-.4) if family == 'rqperfume' else (sign*.85,.35,-.65)
            for frame in range(int(np.ceil(duration*30))+1):
                time = min(frame/30,duration)
                x,y,z,angle = sample(path,time)
                rim = add(target,(x*sign,y,z))
                tilt = mul(yaw,axis((1,0,0),angle))
                hand_rot = mul(tilt,mul(lift,neutral))
                center = sub(rim,turn(tilt,contact))
                wrist = sub(center,turn(hand_rot,local_center))
                rotations = arm_pose(rest,ref,side,sub(wrist,ref[prefix+'UpperArm'][0]),0,
                    align_wrist=True,palm_override=hand_rot,elbow_pole=pole)
                for name in rest:
                    if not name.startswith(prefix): continue
                    if name in rotations:
                        parent = bone_parent(name)
                        q = mul(inverse(rotations.get(parent,ref[parent][1])),rotations[name])
                    elif 'Finger' in name:
                        # FP has more finger joints. Mirror the matching retail grip.
                        w,a,b,c = grip[name.replace(' L ',' R ')]
                        q = (w,sign*a,sign*b,c)
                        if family in ('rqeat','rqtaste') and time >= hide:
                            # Release the last morsel at the lips, opening the
                            # fingers before the empty hand moves away.
                            opening = min(1,(time-hide)/.18)
                            q = boundary_value((1,[(0,q,()),(1,rest[name][1],())]),opening,None)
                    else: continue
                    rot,pos,_ = rows.setdefault(name,[[],[],[]])
                    # Enter from the rig's relaxed hand. Open the grip again only
                    # after the visual has disappeared at the hip.
                    engage = max(0,min(1,time/.16,(duration-time)/.16))
                    if engage < 1:
                        q = boundary_value((1,[(0,rest[name][1],()),(1,q,())]),engage,None)
                    if not pos: pos.append((0,rest[name][0],()))
                    if rot and dot(q,rot[-1][1]) < 0: q=scale(q,-1)
                    rot.append((begin+time,q,()))
            marks.extend((begin+t, group+': '+label) for t,label in
                         ((0,'start'),(.16,'bottle' if family=='rqdrink' else 'show'),
                          (when,action),(hide,'stow'),(duration,'stop')))
    marks.sort()
    return encode_sequence(rows,marks), sockets


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    args = parser.parse_args()
    outputs = {}
    grips = prop_grips(args.meshes, outputs)
    for rig, filename in RIGS.items():
        folder = ROOT/'Animations'/rig
        bank, sockets = drink_bank((args.meshes/filename).read_bytes(),rig,grips)
        outputs[folder/'requiem_drink.kf'] = bank
        for side, data in sockets.items():
            name = 'requiem_drink_'+side.lower()+'.nif'
            outputs[folder/name] = data
            if rig == 'xbase_anim.1st':
                outputs[folder.parent/'base_anim_female.1st'/name] = data
    for path, data in outputs.items():
        if args.check:
            assert path.read_bytes() == data, path
        else:
            path.write_bytes(data)
    print(f'{len(outputs)} consumable assets {"verified" if args.check else "written"}')


if __name__ == '__main__':
    main()
