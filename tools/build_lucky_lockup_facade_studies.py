"""Rebuild the archived Lucky Lockup street studies from their original short shell."""
import argparse
from collections import defaultdict
from math import cos, pi, sin
from pathlib import Path

import numpy as np

from build_requiem_cities_lucky_exterior import footprint
from build_requiem_cities_side_room import cut, encode_model, surfaces
from requiem_cities_facades import EDGE, ROOF, WALL, Elevation
from requiem_cities_lucky_study import SHELL_MESH

ROOT = Path(__file__).resolve().parents[1]
MESH = Path('meshes') / SHELL_MESH.replace('\\', '/')
STUDIES = ROOT / 'docs/assets/requiem_cities/lucky_lockup_facades'
SHELL = STUDIES / 'short-shell.nif'
CLOTH = r'hf\x\hf_rga_textiles01.dds'


def timber(elevation, start, end, radius):
    """Orient a stock ring-bound Hlaalu pole between its two bearing points."""
    start, end = np.array(start), np.array(end)
    axis = end - start
    length = np.linalg.norm(axis)
    axis = axis / length
    up = [0., 0., 1.] if abs(axis[2]) < .85 else [1., 0., 0.]
    side = np.cross(axis, up)
    side /= np.linalg.norm(side)
    rotation = np.array([side, axis, np.cross(side, axis)])
    scale = np.array([radius/11.6, length/135.4, radius/11.6])
    for texture, source, faces in elevation.models['ex_hlaalu_pole_01']:
        if texture:
            vertices = source.copy()
            vertices[:, :3] = (source[:, :3] * scale) @ rotation + (start + end)/2
            vertices[:, 3:6] = (source[:, 3:6] / scale) @ rotation
            vertices[:, 3:6] /= np.maximum(1.e-9, np.linalg.norm(vertices[:, 3:6], axis=1)[:, None])
            elevation.groups[texture].append((vertices, faces))
            elevation.groups[None].append((vertices, faces))


def split_at_planes(triangle, cuts):
    pieces = [triangle]
    for axis, planes in cuts:
        for plane in planes:
            next_pieces = []
            for polygon in pieces:
                if polygon[:, axis].min() < plane-.001 and polygon[:, axis].max() > plane+.001:
                    for side in (True, False):
                        clipped = cut(polygon, axis, plane, side)
                        if len(clipped) >= 3:
                            next_pieces.append(clipped)
                else:
                    next_pieces.append(polygon)
            pieces = next_pieces
    return pieces


def curve_roof(vertices, faces, start, end, low, high, lift, height, upper):
    """Raise the existing plaster, cornice and roof together, retaining their UVs."""
    length = np.linalg.norm(end-start)
    tangent = (end-start)/length
    inward = tangent[::-1] * [-1, 1]
    relative = vertices[:, :2] - start
    extended = np.column_stack((vertices, relative @ tangent, relative @ inward))
    low, high = low*length, high*length
    cuts = ((12, np.linspace(low, high, 15)), (13, [8., 62., 115., 163.]), (2, [height-90, height-22]))

    def displacement(along, depth, z):
        phase = np.clip((along-low)/(high-low), 0, 1)
        inside = np.clip((depth-8)/155, 0, 1)
        bottom = np.clip((z-height+90)/68, 0, 1)
        stop = 1 if upper else np.clip((height+60-z)/45, 0, 1)
        return lift * np.sin(phase*pi)**2 * (1-inside*inside*(3-2*inside)) * bottom*bottom*(3-2*bottom) * stop

    points = []
    for triangle in extended[faces]:
        along, depth, z = triangle[:, 12], triangle[:, 13], triangle[:, 2]
        outside = (along.max() < low or along.min() > high or depth.min() > 165 or depth.max() < -65
                   or z.max() < height-90 or (not upper and z.min() > height+60))
        if outside:
            points.extend(triangle[:, :12])
            continue
        for piece in split_at_planes(triangle, cuts):
            polygon = piece.copy()
            along, depth, z = polygon[:, 12], polygon[:, 13], polygon[:, 2].copy()
            rise = displacement(along, depth, z)
            du = (displacement(along+.01, depth, z)-rise)/.01
            dd = (displacement(along, depth+.01, z)-rise)/.01
            dz = (displacement(along, depth, z+.01)-rise)/.01
            # Inverse-transpose of the deformation for the stock lighting normals.
            nz = polygon[:, 5]/(1+dz)
            polygon[:, 3:5] -= nz[:, None] * (du[:, None]*tangent + dd[:, None]*inward)
            polygon[:, 5] = nz
            polygon[:, 3:6] /= np.maximum(1e-10, np.linalg.norm(polygon[:, 3:6], axis=1)[:, None])
            polygon[:, 2] += rise
            for i in range(1, len(polygon)-1):
                points.extend(polygon[[0, i, i+1], :12])
    unique, indices = np.unique(np.asarray(points), axis=0, return_inverse=True)
    return unique, indices.reshape(-1, 3)


def window_hood(elevation, start, end):
    tangent = end-start
    tangent /= np.linalg.norm(tangent)
    normal = tangent[::-1] * [1, -1]
    origin = start + .52*(end-start)
    window_z = 246

    def ribbon(width, rise, depth):
        theta = np.linspace(-pi/2, pi/2, 25)
        x = np.r_[-width, -width, width*np.sin(theta), width, width]
        z = np.r_[window_z-49, window_z+9, window_z+23+rise*np.cos(theta), window_z+9, window_z-49]
        return np.column_stack((origin+x[:, None]*tangent+depth*normal, z))

    profile = ((45, 59, 21), (45, 59, 34), (51, 66, 39), (57, 72, 35), (59, 74, 18))
    for lower, upper in zip(profile, profile[1:]):
        elevation.grid(WALL, [ribbon(*lower), ribbon(*upper)])

    def sill(width, depth, height):
        return [[*(origin+tangent*x+normal*depth), window_z+height] for x in (-width, width)]

    elevation.grid(EDGE, [sill(46, 20, -56), sill(60, 37, -53), sill(60, 39, -49), sill(53, 17, -47)])


def awning(elevation):
    xs = np.linspace(100, 461, 25)
    across = (xs-xs[0])/(xs[-1]-xs[0])
    rows, uv = [], []
    for depth in np.linspace(0, 1, 10):
        rows.append([(x, -326-215*depth, 380-52*depth-12*sin(pi*depth)-8*np.sin(pi*u)**2*depth)
                     for x, u in zip(xs, across)])
        uv.append([(.035+.92*u, .675+.050*depth) for u in across])
    elevation.grid(CLOTH, rows, uv, solid=False, reverse=True)
    elevation.grid(CLOTH, np.asarray(rows)-[0, 0, .8], uv, solid=False)
    edge = np.array(rows[-1])
    hem = edge.copy()
    hem[:, 2] -= 20+3*(1-np.cos(across*8*pi))
    hem_uv = [[(.035+.92*u, v) for u in across] for v in (.428, .49)]
    elevation.grid(CLOTH, [edge, hem], hem_uv, solid=False, reverse=True)
    elevation.grid(CLOTH, np.array([edge, hem])+[0, .6, 0], hem_uv, solid=False)
    for x in (111, 450):
        timber(elevation, (x,-320,381), (x,-546,327), 6.4)
        timber(elevation, (x,-325,290), (x,-488,340), 5.3)
        timber(elevation, (x,-328,291), (x,-328,376), 6)
    timber(elevation, (91,-540,325), (471,-540,325), 6.8)
    for x, brace in ((165, -47), (384, 47)):
        timber(elevation, (x,-526,130), (x,-526,325), 7.5)
        timber(elevation, (x,-526,273), (x+brace,-529,326), 4.6)


def porch_arch(elevation, start, end, normal):
    start, end, normal = np.array(start), np.array(end), np.array(normal)
    length = np.linalg.norm(end-start)
    along = (end-start)/length
    half = length/2
    opening = half-18
    spring, top, floor = 265, 379, 123

    def row(offsets, z, depth):
        xy = (start+end)/2 + offsets[:, None]*along + depth*normal
        return np.column_stack((xy, np.zeros(len(offsets))+z))

    theta = np.linspace(-pi/2, pi/2, 29)
    x, z = opening*np.sin(theta), spring+(top-30-spring)*np.cos(theta)
    rim_x, rim_z = (opening+8)*np.sin(theta), spring+(top-21-spring)*np.cos(theta)
    arc = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(z)))]/256
    elevation.grid(ROOF, [row(x,z,-20), row(x,z,1)], uv=[[(u,.35+d/256) for u in arc] for d in (0,21)])
    elevation.grid(WALL, [row(x,z,-20), row(rim_x,rim_z,-20)], reverse=True)
    elevation.grid(WALL, [row(rim_x,rim_z,3), row(rim_x,rim_z,1)])
    elevation.grid(WALL, [row(x,z,1), row(rim_x,rim_z,3)])
    offsets = np.r_[-half, rim_x, half]
    lower = np.r_[spring, rim_z, spring]
    elevation.grid(WALL, [row(offsets,lower,1), row(offsets,top,0)])
    elevation.grid(WALL, [row(offsets,lower,-20), row(offsets,top,-20)], reverse=True)
    for sign in (-1, 1):
        corner = sign*half

        def jamb(z, width, depth):
            return row(np.sort([corner, corner-sign*width]), z, depth)

        profile = [(floor,23,2), (floor+10,24,2), (floor+18,19,0), (spring,18,0)]
        elevation.grid(WALL, [jamb(*r) for r in profile])
        elevation.grid(WALL, [jamb(z,w,-20) for z,w,_ in profile], reverse=True)
        sides = []
        for z, width, depth in profile:
            rim = row(np.repeat(corner-sign*width, 2), z, depth)
            rim[1,:2] -= (20+depth)*normal
            sides.append(rim)
        elevation.grid(WALL, sides, reverse=sign>0)
    elevation.grid(ROOF, [row(offsets,top,-20), row(offsets,top,0)])


def loggia(elevation):
    left, right, front, back = 149, 404, -549, -310
    porch_arch(elevation, (left,front), (right,front), (0,-1))
    porch_arch(elevation, (left,back), (left,front), (-1,0))
    porch_arch(elevation, (right,front), (right,back), (1,0))
    radius = 15
    corners = [(right-radius,front+radius,-pi/2), (right-radius,back-radius,0),
               (left+radius,back-radius,pi/2), (left+radius,front+radius,pi)]
    outline = [(x+radius*cos(a), y+radius*sin(a))
               for x,y,start in corners for a in np.linspace(start,start+pi/2,7)]
    # Break the long front edge into short sections so the roof follows the arch.
    perimeter = []
    for a, b in zip(np.array(outline), np.roll(outline, -1, axis=0)):
        count = max(1, int(np.linalg.norm(b-a)/12))
        perimeter.extend(a+(b-a)*t for t in np.arange(count)/count)
    points = np.array(perimeter)
    tangents = np.roll(points, -1, axis=0)-np.roll(points, 1, axis=0)
    tangents /= np.linalg.norm(tangents, axis=1)[:, None]
    normals = tangents[:, ::-1] * [1, -1]
    rise = 15*np.sin(pi*(points[:,0]-left)/(right-left))**2*np.clip((back-points[:,1])/(back-front),0,1)

    def rim(offset, height):
        points3d = np.column_stack((points+normals*offset, np.zeros(len(points))+height))
        return np.r_[points3d, points3d[:1]]

    sections = [(1,373),(6,381),(7,390+rise),(2,395+rise),(-9,395+rise),(-14,387)]
    for material, lower, upper in zip((WALL,EDGE,WALL,ROOF,ROOF), sections, sections[1:]):
        elevation.grid(material, [rim(*lower), rim(*upper)])
    for z, material, underside in ((386,ROOF,False),(372,WALL,True)):
        ring = rim(-6,z)
        centre = np.repeat([[(left+right)/2,(front+back)/2,z]],len(ring),axis=0)
        uv = [[(x/256,y/256) for x,y,_ in row] for row in (ring,centre)]
        elevation.grid(material, [ring,centre], uv=uv, reverse=underside)


def model(style, source):
    corners = footprint()
    if style == 'canvas':
        curve = (corners[0], corners[1], .04, .97, 69, 397, False)
    else:
        curve = (np.array([150.5,-318.22]), np.array([918.5,-318.22]), 0., .93, 54, 653, True)
    groups = defaultdict(list)
    for texture, vertices, faces in surfaces(SHELL):
        groups[texture].append(curve_roof(vertices, faces, *curve))
    elevation = Elevation(groups, source, surfaces)
    elevation.models['ex_hlaalu_pole_01'] = list(surfaces(source/'ex_hlaalu_pole_01.nif'))
    window_hood(elevation, corners[0], corners[1])
    for edge, fractions in ((0,(.19,.66,.86)),(1,(.08,.49,.85))):
        a, b = corners[edge:edge+2]
        tangent = (b-a)/np.linalg.norm(b-a)
        normal = tangent[::-1]*[1,-1]
        for fraction in fractions:
            xy = a+(b-a)*fraction
            timber(elevation, [*(xy-15*normal),344], [*(xy+35*normal),344], 6.5)
    if style == 'canvas':
        awning(elevation)
    else:
        loggia(elevation)
    return encode_model(groups, 'Lucky Lockup - '+style+' street study')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='directory containing the stock ex_hlaalu_pole_01.nif')
    parser.add_argument('--check', action='store_true', help='compare both study meshes with a fresh build')
    args = parser.parse_args()
    for style in ('canvas', 'loggia'):
        path = STUDIES / style / MESH
        data = model(style, args.source)
        if args.check:
            if path.read_bytes() != data:
                raise SystemExit(f'Study differs from rebuild: {path}')
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
