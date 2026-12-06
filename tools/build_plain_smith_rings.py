"""Build the six plain smith's rings and their finger-bone attachment meshes.

Ring coordinates: XY finger cross section, +Y dorsal, Z along the finger.
Robert male/female Dunmer bind-mesh sections at Finger1 +1.32..1.88 agree.
First-person sections follow the skinned finger in the fist and spell poses.
"""
import math
from pathlib import Path
from struct import pack

import numpy as np
from PIL import Image

from build_light_wisp import block, named, object_data, refs
from build_offhand_throw_animation import HEADER
from build_requiem_cities_side_room import encode
from finish_loose_gems import source

ROOT = Path(__file__).resolve().parents[1]
MODEL = ROOT / 'meshes/Requiem/smith_rings'
TEXTURE = ROOT / 'textures/Requiem/smith_rings'
# Metal, base sRGB, full band width, metal thickness in game units.
METALS = {
    'copper': ((169, 91, 62), .36, .12),
    'iron': ((90, 86, 82), .41, .105),
    'silver': ((187, 194, 198), .28, .135),
    'steel': ((143, 151, 155), .26, .15),
    'gold': ((185, 149, 96), .40, .12),
    'ebony': ((49, 47, 54), .49, .15),
}
# Sixteen radii from three cross sections of the animated first-person
# index finger. Angle zero faces bone +Z on the right, and angles increase
# toward dorsal -Y. The left hand mirrors the measured transverse profile.
FP_SECTION_X = (0.95, 1.20, 1.45)
FP_RADII = (
    (.690,.691,.735,.750,.749,.760,.824,.780,.700,.638,.590,.609,.681,.690,.740,.698),
    (.680,.669,.718,.713,.726,.733,.786,.746,.655,.630,.584,.601,.704,.705,.745,.695),
    (.658,.631,.665,.652,.674,.691,.752,.710,.636,.645,.598,.614,.711,.701,.732,.692),
)
# Third-person Robert index fingers, sampled at the same angles on both bodies.
TP_SECTION_X = (1.32, 1.60, 1.88)
TP_RADII = (
    (.685,.647,.696,.664,.698,.719,.820,.782,.687,.691,.594,.597,.674,.665,.744,.698),
    (.682,.649,.675,.641,.674,.697,.776,.741,.680,.701,.605,.609,.685,.675,.746,.706),
    (.663,.631,.642,.611,.641,.651,.755,.689,.673,.691,.614,.620,.696,.680,.749,.710),
)


def band_profile(metal):
    if metal in ('silver', 'steel'):
        return [(.5+.5*math.cos(t), .5*math.sin(t)) for t in np.arange(16)*math.tau/16]
    profile = [(0,-.38),(.10,-.48),(.26,-.5),(.74,-.5),(1,-.38)]
    if metal == 'ebony':
        profile.extend([(.80,-.31),(.71,-.10),(1.15,0),(.71,.10),(.80,.31)])
    return profile + [(1,.38),(.74,.50),(.26,.50),(.10,.48),(0,.38)]


def geometry(metal):
    _, width, thickness = METALS[metal]
    profile = band_profile(metal)
    closed = metal not in ('copper', 'iron')
    sections = 96
    # Copper has a visible opening; the pointed ends of the iron band overlap.
    gap = {'copper': .43, 'iron': -.32}.get(metal, 0)
    vertices, uv, faces = [], [], []
    for i in range(sections + int(not closed)):
        t = i / sections
        angle = math.pi/2 + gap/2 + t*(math.tau-gap)
        end = min(t, 1-t)
        tip = max(0, 1-end/.075)**2 if not closed else 0
        face = max(0, math.sin(angle))**18
        hammer = .008*(math.sin(13*angle+.4) + .48*math.sin(23*angle))
        for j, (outer, across) in enumerate(profile):
            radial = .84 + thickness*outer + hammer*outer
            z = width*across
            if metal == 'copper':
                z *= 1-.72*tip
                radial -= thickness*outer*.40*tip
            elif metal == 'iron':
                overlap = abs(gap)/(math.tau-gap)
                if end < overlap:
                    fraction = .04+.92*end/overlap
                    # The outside end laps over the scarf on the inside end.
                    radial = .84 + thickness*(fraction*outer if t>.5 else 1-fraction+fraction*outer)
                    radial += .008 if t<.5 else 0
            elif metal == 'steel':
                z *= 1+.97*face
                radial += .040*outer*face
            x, y = radial*math.cos(angle), radial*math.sin(angle)
            if metal == 'steel':
                y = min(y, .946)  # small flattened striking face
            vertices.append((x,y,z))
            uv.append((t, j/len(profile)))
    n = len(profile)
    for i in range(sections):
        nxt = ((i+1) % sections if closed else i+1)*n
        for j in range(n):
            k = (j+1) % n
            a,b,c,d = i*n+j, nxt+j, nxt+k, i*n+k
            faces.extend(((a,b,c),(a,c,d)))
    if not closed:
        for i, reverse in ((0,False),(sections,True)):
            ix = i*n
            middle = len(vertices)
            vertices.append(np.mean(vertices[ix:ix+n],axis=0))
            uv.append((i/sections,.5))
            for j in range(n):
                tri = (middle,ix+j,ix+(j+1)%n)
                faces.append(tri[::-1] if reverse else tri)
    return np.array(vertices), np.array(faces), np.array(uv)


def fitted(points, view, side):
    px, py, axial = points.T
    sign = 1 if side == 'r' else -1
    if view == 'tp':
        stations, radii, cy, cz = TP_SECTION_X, TP_RADII, -.333, .109
    else:
        stations, radii, cy, cz = FP_SECTION_X, FP_RADII, -.15, -.015

    distance = np.hypot(px, py)
    angle = np.arctan2(py, sign*px)
    samples = np.arange(len(radii[0])) * math.tau / len(radii[0])
    near, middle, far = [np.interp(angle, samples, row, period=math.tau) for row in radii]
    x = stations[1] + axial
    fraction = (x-stations[1])/(stations[2]-stations[1])
    bore = middle + np.where(fraction < 0, middle-near, far-middle)*fraction
    # Change the inside contour while preserving the thickness and relief.
    scale = (bore + distance - .84)/distance
    return np.column_stack((x, cy-py*scale, sign*cz+px*scale))


def model(metal, points, faces, uv):
    a,b,c = points[faces].transpose(1,0,2)
    normals = np.zeros_like(points)
    cross = np.cross(b-a,c-a)
    assert np.min(np.linalg.norm(cross,axis=1)) > 1e-8
    for col in faces.T:
        np.add.at(normals,col,cross)
    normals /= np.linalg.norm(normals,axis=1)[:,None]
    vertices = np.column_stack((points,normals,uv,np.ones((len(uv),4))))
    gloss = 21 if metal=='iron' else 45
    material = named(metal)+pack('<H14f',0,1,1,1,1,1,1,.75,.73,.68,0,0,0,gloss,1)
    env = object_data('')+refs(())+pack('<12f5IB4f3h',1,0,0,0,1,0,0,0,1,0,0,0,
                                       2,3,2,2,8,0,1,0,0,0,0,-75,0)
    records = [
        block('NiNode',object_data('Ring')+refs((7,2))+refs((7,))),
        block('NiMaterialProperty',material),
        block('NiTriShape',object_data(metal,(1,4,6))+pack('<ii',3,-1)),
        block('NiTriShapeData',encode([(vertices,faces)],False)),
        block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,5,3,2,0)+bytes(24)),
        source('textures\\Requiem\\smith_rings\\'+metal+'.png'),
        block('NiSpecularProperty',named('')+pack('<H',1)),
        block('NiTextureEffect',env),
        source('textures\\Requiem\\smith_rings\\reflection.png'),
    ]
    return HEADER + pack('<I', len(records)) + b''.join(records) + refs((0,))


def main():
    MODEL.mkdir(parents=True,exist_ok=True)
    TEXTURE.mkdir(parents=True,exist_ok=True)
    y,x = np.mgrid[0:128,0:256]
    rng = np.random.default_rng(942)
    for metal,(color,_,_) in METALS.items():
        grain = 1+.026*np.sin(x*math.tau/256*11 + .6*np.sin(y*.22)) + rng.normal(0,.012,x.shape)
        Image.fromarray((grain[:,:,None]*color).clip(0,255).astype('uint8')).save(TEXTURE/(metal+'.png'))
        points,faces,uv = geometry(metal)
        ground = points.copy()
        ground[:,2] -= ground[:,2].min()
        (MODEL/(metal+'.nif')).write_bytes(model(metal,ground,faces,uv))
        for view in ('tp', 'fp'):
            for side in ('l','r'):
                (MODEL/f'{metal}_{view}_{side}.nif').write_bytes(model(metal,fitted(points,view,side),faces,uv))
    y,x = np.mgrid[-1:1:128j,-1:1:128j]
    reflection = 27*np.exp(-((x+.38)/.18)**2-(y/.68)**4) + 17*np.exp(-((x-.52)/.13)**2)
    Image.fromarray(np.uint8(reflection)).convert('RGB').save(TEXTURE/'reflection.png')


if __name__ == '__main__':
    main()
