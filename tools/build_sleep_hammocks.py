"""Build Requiem's four rope slings. Only textures are referenced from Morrowind."""
import argparse
import math
from pathlib import Path
from struct import pack

from build_light_wisp import block, named, node, object_data, refs, string


def unit(v):
    length = math.sqrt(sum(a*a for a in v))
    return tuple(a / length for a in v)


def cross(a, b):
    return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])


class Surface:
    def __init__(self):
        self.vertices, self.uvs, self.faces = [], [], []

    def vertex(self, xyz, uv):
        self.vertices.append(xyz)
        self.uvs.append(uv)
        return len(self.vertices)-1

    def quad(self, a, b, c, d):
        self.faces.extend(((a,b,c),(a,c,d)))

    def pole(self, a, b, radius, sides=8):
        axis = unit(tuple(y-x for x,y in zip(a,b)))
        tangent = unit(cross(axis, (0,0,1) if abs(axis[2])<.9 else (0,1,0)))
        bitangent = cross(axis,tangent)
        first = len(self.vertices)
        length = math.dist(a,b)
        for j, point in enumerate((a,b)):
            for i in range(sides+1):
                angle = 2*math.pi*i/sides
                xyz = tuple(p+radius*(math.cos(angle)*t+math.sin(angle)*v) for p,t,v in zip(point,tangent,bitangent))
                self.vertex(xyz,(i/sides,j*length/(radius*6)))
        for i in range(first,first+sides):
            self.quad(i,i+1,i+sides+2,i+sides+1)

    def encode(self):
        normals = [[0.,0.,0.] for _ in self.vertices]
        for a,b,c in self.faces:
            va,vb,vc = (self.vertices[i] for i in (a,b,c))
            n = cross(tuple(y-x for x,y in zip(va,vb)),tuple(y-x for x,y in zip(va,vc)))
            for i in (a,b,c):
                for j in range(3):
                    normals[i][j] += n[j]
        count=len(self.vertices)
        vectors=lambda rows:b''.join(pack('<3f',*v) for v in rows)
        radius=max(math.dist(p,(0,0,0)) for p in self.vertices)
        return (pack('<HI',count,1)+vectors(self.vertices)+pack('<I',1)+vectors(unit(n) for n in normals)
                +pack('<4fIHI',0,0,0,radius,0,1,1)+b''.join(pack('<2f',*uv) for uv in self.uvs)
                +pack('<HI',len(self.faces),3*len(self.faces))+b''.join(pack('<3H',*f) for f in self.faces)+pack('<H',0))


def build(number):
    framed=number in (2,28)
    bottom,hook,span={2:(-23,34,124),28:(-24,33,124),29:(-34,37,181),30:(-49,22,141)}[number]
    cloth,cord,wood,metal,collision=(Surface() for _ in range(5))

    def sling(t,v):
        return (100*t,(47-12*t*t)*v,bottom+34*t*t+5*v*v*(1-t*t))

    for i in range(17):
        for j in range(9):
            t,v=i/8-1,j/4-1
            cloth.vertex(sling(t,v),(i/4,j/4))
            if i and j:
                a=i*9+j
                cloth.quad(a-10,a-1,a,a-9)
    # Give the cloth a visible underside when approached from the deck.
    top=list(cloth.faces)
    count=len(cloth.vertices)
    for (x,y,z),uv in zip(cloth.vertices[:],cloth.uvs[:]):
        cloth.vertex((x,y,z-.5),uv)
    cloth.faces.extend((c+count,b+count,a+count) for a,b,c in top)
    for side in (-1,1):
        wood.pole((100*side,-37,bottom+34),(100*side,37,bottom+34),2.1)
        ring=(span*side,0,hook)
        for j in range(-3,4):
            cord.pole(sling(side,j/3),ring,1.0,6)
        # Iron attachment ring lies in the long vertical plane.
        points=[(ring[0]+side*(4+4*math.cos(i*math.pi/6)),0,hook+4*math.sin(i*math.pi/6)) for i in range(12)]
        for i in range(12):
            metal.pole(points[i-1],points[i],1.0,6)
        for i in range(16):
            cord.pole(sling(i/8-1,side),sling((i+1)/8-1,side),1.25,6)
        if framed:
            for y in (-38,38):
                wood.pole((side*104,y,-38),ring,4.5)
            wood.pole((side*104,-43,-37),(side*104,43,-37),4.0)
    if framed:
        wood.pole((-104,0,-36),(104,0,-36),4.0)

    # Keep the contact plane at the actual low part of the sling. The cords
    # and overhead hooks never lift a standing actor capsule above the sleeper.
    for x,y,uv in ((-96,-41,(0,0)),(96,-41,(1,0)),(96,41,(1,1)),(-96,41,(0,1))):
        collision.vertex((x,y,bottom+2),uv)
    collision.quad(0,1,2,3)

    records=[None,None]
    children=[]
    material=len(records)
    records.append(block('NiMaterialProperty',named('Woven')+pack('<H14f',0,.8,.8,.8,1,1,1,0,0,0,0,0,0,0,1)))
    for name,surf,tex in (('Web',cloth,'tx_rope_woven_01'),('Lashings',cord,'tx_rope_heavy_01'),
                          ('Wood',wood,'tx_wood_swirlwood' if number==2 else 'tx_wood_weathered10'),
                          ('Iron',metal,'tx_metal_strip_02')):
        idx=len(records)
        children.append(idx)
        records.extend((block('NiTriShape',object_data(name,(material,idx+2))+pack('<ii',idx+1,-1)),
                        block('NiTriShapeData',surf.encode()),
                        block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,idx+3,3,2,0)+pack('<6I',*([0]*6))),
                        block('NiSourceTexture',named('')+pack('<B',1)+string('textures/'+tex+'.dds')+pack('<IIIB',6,2,3,1))))
    idx=len(records)
    records.extend((block('NiTriShape',object_data('Support')+pack('<ii',idx+1,-1)),block('NiTriShapeData',collision.encode())))
    records[1]=node('RootCollisionNode','Collision',(idx,))
    records[0]=node('NiNode','Requiem sleeping sling',(*children,1))
    return b'NetImmerse File Format, Version 4.0.0.2\n'+pack('<II',0x04000002,len(records))+b''.join(records)+refs((0,))


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    dest=Path(__file__).resolve().parents[1]/'meshes/f'
    if not args.check: dest.mkdir(exist_ok=True)
    for number in (2,28,29,30):
        path=dest/f'active_de_bed_{number:02}.nif'
        data=build(number)
        if args.check: assert path.read_bytes()==data,path
        else: path.write_bytes(data)
