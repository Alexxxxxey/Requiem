"""Read-only FP support-finger contact/enclosure check against a native haft.

Supply a NIF4.0.0.2 skinned first-person body, extracted official KF directory,
weapon NIF and its convex grip shape name. No body/weapon data is redistributed.
This supplements native visual review; it does not certify arbitrary meshes.
"""
import argparse
import itertools
import math
import re
import struct
from pathlib import Path
from build_offhand_throw_animation import HEADER, Reader
from build_bed_animation import (add, animation_keys, boundary_value, dot,
    inverse, length, mul, read_kf, scale, sub, tracks, turn, unit)
from build_casting_animation import bone_parent


def read_mesh(path):
    data=path.read_bytes();records=[]
    assert data.startswith(HEADER), 'Only NIF4.0.0.2 fixtures are supported'
    for match in re.finditer(rb'[\x06-\x40]\x00\x00\x00Ni[A-Z][A-Za-z0-9]+',data):
        reader=Reader(data);reader.pos=match.start();kind=reader.string()
        if re.fullmatch('Ni[A-Za-z0-9]+',kind):records.append((match.start(),kind))
    assert len(records)==struct.unpack_from('<I',data,len(HEADER))[0]
    nodes,parents,instances,skins,shapes,geometry={},{},{},{},{},{}
    for index,(offset,kind) in enumerate(records):
        reader=Reader(data);reader.pos=offset;assert reader.string()==kind
        if kind in ('NiNode','NiTriShape'):
            name=reader.string();_,controller,_=reader.take('iiH')
            transform=reader.take('f'*13);reader.take('fff')
            count=reader.take('I');reader.pos+=4*count
            nodes[index]=(name,transform)
            if reader.take('I'):continue  # Body skeleton bounds are not geometry.
            if kind=='NiTriShape':shapes[index]=reader.take('ii')
            else:
                count=reader.take('I');children=reader.take('i'*count)
                if count==1:children=(children,)
                for child in children:parents[child]=index
            if kind=='NiTriShape':assert controller==-1, 'Animated fixture geometry is unsupported'
        elif kind=='NiTriShapeData':
            count=reader.take('H');assert reader.take('I')
            vertices=[reader.take('fff') for _ in range(count)]
            if reader.take('I'):reader.pos+=12*count
            reader.take('ffff')
            if reader.take('I'):reader.pos+=16*count
            uv_count=reader.take('H')&63
            if reader.take('I'):reader.pos+=8*count*uv_count
            triangle_count=reader.take('H');assert reader.take('I')==3*triangle_count
            geometry[index]=(vertices,[reader.take('HHH') for _ in range(triangle_count)])
        elif kind=='NiSkinInstance':
            link,root,count=reader.take('iiI');links=reader.take('i'*count)
            instances[index]=(link,root,links if count>1 else (links,))
        elif kind=='NiSkinData':
            transform=reader.take('f'*13);count=reader.take('I');assert reader.take('i')==-1
            assert transform==(1,0,0,0,1,0,0,0,1,0,0,0,1), 'Nonidentity skin transform needs an explicit fixture'
            bones=[]
            for _ in range(count):
                bind=reader.take('f'*13);reader.take('ffff');weight_count=reader.take('H')
                bones.append((bind,[reader.take('Hf') for _ in range(weight_count)]))
            end=records[index+1][0] if index+1<len(records) else len(data)-8
            assert reader.pos==end, 'Unexpected skin-data layout'
            skins[index]=bones
    return nodes,parents,instances,skins,shapes,geometry


def skin_point(transform,point):
    # NiSkinData stores rotation before translation; NiAVObject does the reverse.
    return tuple(transform[9+i]+transform[12]*sum(transform[3*i+j]*point[j] for j in range(3)) for i in range(3))


def static_point(nodes,parents,index,point):
    name,transform=nodes[index]
    # OpenMW resets a record-zero NiNode root's non-Bip01 transform.
    if index!=0 or name.lower()=='bip01':
        point=tuple(transform[i]+transform[12]*sum(transform[3+3*i+j]*point[j] for j in range(3)) for i in range(3))
    return static_point(nodes,parents,parents[index],point) if index in parents else point


def hull_planes(vertices):
    planes=[]
    for a,b,c in itertools.combinations(vertices,3):
        ab,ac=sub(b,a),sub(c,a)
        normal=tuple(ab[(i+1)%3]*ac[(i+2)%3]-ab[(i+2)%3]*ac[(i+1)%3] for i in range(3))
        if length(normal)<1e-6:continue
        normal=unit(normal);offset=-dot(normal,a);distances=[dot(normal,p)+offset for p in vertices]
        if max(distances)>1e-4:
            if min(distances)<-1e-4:continue
            normal=scale(normal,-1);offset=-offset
        if not any(length(sub(normal,n))<1e-4 and abs(offset-d)<1e-4 for n,d in planes):
            planes.append((normal,offset))
    assert len(planes)>=4, 'Grip fixture must be a convex solid'
    return planes


def intersects(triangle,planes):
    # Clip the rendered triangle against the solid, inset by .01 game unit to
    # allow numerical contact. This catches edges/faces even with no vertex inside.
    polygon=triangle
    for normal,offset in planes:
        clipped=[]
        for a,b in zip(polygon,polygon[1:]+polygon[:1]):
            da,db=dot(normal,a)+offset+.01,dot(normal,b)+offset+.01
            if da<=0:clipped.append(a)
            if (da<0)!=(db<0):clipped.append(add(a,scale(sub(b,a),da/(da-db))))
        polygon=clipped
        if len(polygon)<3:return False
    return True


def animated_pose(bones,time):
    world={'Bip01 Neck':((0,0,0),(1,0,0,0))}
    def fk(name):
        if name not in world:
            rotation,position,_=bones[name]
            pp,pq=fk(bone_parent(name))
            world[name]=(add(pp,turn(pq,boundary_value(position,time,None))),mul(pq,boundary_value(rotation,time,None)))
        return world[name]
    return fk


def finger_enclosure(fk,name,tip_extent,weapon_inverse,origin):
    points=[]
    for suffix in ('','1','2'):
        p,q=fk(name+suffix)
        points.append(turn(weapon_inverse,sub(p,origin)))
    points.append(turn(weapon_inverse,sub(add(p,turn(q,(tip_extent,0,0))),origin)))
    # Signed winding around the actual shaft axis, including the rendered
    # distal phalanx's extent. Empty space alone does not establish a grip.
    angles=[math.atan2(p[2],p[0]) for p in points]
    winding=sum(math.atan2(math.sin(b-a),math.cos(b-a)) for a,b in zip(angles,angles[1:]))
    _,hand_q=fk('Bip01 L Hand')
    toward_palm=turn(mul(inverse(hand_q),q),(1,0,0))[0]
    return math.degrees(winding),toward_palm


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body',type=Path,required=True)
    parser.add_argument('--meshes',type=Path,required=True)
    parser.add_argument('--weapon',type=Path,required=True)
    parser.add_argument('--shape',required=True,help='Convex shaft/grip NiTriShape name')
    parser.add_argument('--family',choices=('axe','greatsword'),required=True)
    parser.add_argument('--animations',type=Path,default=Path(__file__).resolve().parents[1]/'Animations')
    args=parser.parse_args()
    nodes,parents,_,_,shapes,geometry=read_mesh(args.weapon)
    index=next(i for i in shapes if nodes[i][0]==args.shape)
    vertices,_=geometry[shapes[index][0]]
    planes=hull_planes([static_point(nodes,parents,index,p) for p in vertices])
    nodes,_,instances,skins,shapes,geometry=read_mesh(args.body)
    reference=read_kf((args.meshes/'xbase_anim.1st.kf').read_bytes())
    native=tracks(reference);source_time=animation_keys(reference)['idle2c: start']
    attachment=boundary_value(native['Weapon Bone'][0],source_time,None)
    offset=boundary_value(native['Weapon Bone'][1],source_time,None)
    checked=0
    for rig in ('xbase_anim.1st','xbase_animkna.1st'):
        blocks=read_kf((args.animations/rig/'requiem_guard.kf').read_bytes())
        bones=tracks(blocks);time=animation_keys(blocks)['requiemguard'+args.family+': stop']
        fk=animated_pose(bones,time);rp,rq=fk('Bip01 R Hand')
        origin=add(rp,turn(rq,offset));weapon_inverse=inverse(mul(rq,attachment))
        for index,(payload,skin) in shapes.items():
            if skin==-1:continue
            bind=skins[instances[skin][0]]
            links=instances[skin][2]
            if not any(nodes[n][0].startswith('Bip01 L Finger1') for n in links):continue
            vertices,triangles=geometry[payload]
            posed=[(0,0,0) for _ in vertices];members=[{} for _ in vertices]
            for node,(transform,weights) in zip(links,bind):
                name=nodes[node][0];p,q=fk(name)
                for vertex,weight in weights:
                    posed[vertex]=add(posed[vertex],scale(add(p,turn(q,skin_point(transform,vertices[vertex]))),weight))
                    members[vertex][name]=weight
            posed=[turn(weapon_inverse,sub(p,origin)) for p in posed]
            for digit in ('1','2','3','4'):
                selected={i for i,m in enumerate(members) if sum(w for n,w in m.items() if n.startswith('Bip01 L Finger'+digit))>.5}
                relevant=[t for t in triangles if any(i in selected for i in t)]
                assert relevant, (rig,digit,'Missing finger surface')
                crossed=[t for t in relevant if intersects([posed[i] for i in t],planes)]
                assert not crossed,(rig,args.family,'L Finger'+digit,len(crossed),'skin triangles penetrate haft',crossed[:4])
                distal='Bip01 L Finger'+digit+'2'
                transform,weights=next(b for node,b in zip(links,bind) if nodes[node][0]==distal)
                tip_extent=max(skin_point(transform,vertices[i])[0] for i,w in weights if w>.5)
                winding,toward_palm=finger_enclosure(fk,'Bip01 L Finger'+digit,tip_extent,weapon_inverse,origin)
                minimum=(160 if digit=='4' else 180) if args.family=='greatsword' else (135 if digit=='4' else 160)
                assert winding>=minimum,(rig,args.family,digit,'finger hovers without enclosing haft',winding)
                assert toward_palm<-.65,(rig,args.family,digit,'distal finger does not return toward palm',toward_palm)
                gap=min(max(dot(n,posed[i])+d for n,d in planes) for i,w in weights if w>.5)
                assert gap<.4,(rig,args.family,digit,'distal finger leaves the grip',gap)
                print(rig,args.family,'finger'+digit,'wrap',round(winding,1),'degrees, distal gap',round(gap,3))
                checked+=len(relevant)
    print('PASS',args.family,args.body.name,checked,'support-finger triangles against actual haft, both FP assets')


if __name__=='__main__':main()
