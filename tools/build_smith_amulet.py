"""Assemble smith amulets using one set of body and clothing fits."""
import json
from math import tau
from pathlib import Path
from struct import pack

import numpy as np
from PIL import Image
from scipy.spatial import Delaunay

from build_light_wisp import block, named, object_data, refs
from build_offhand_throw_animation import HEADER
from build_requiem_cities_side_room import encode
from finish_loose_gems import source
from requiem_robert_texture_detail import encode_dds

ROOT = Path(__file__).resolve().parents[1]
FITS = ROOT / 'tools/body_assets/amulet_clothing_fits.json'
MODELS = ROOT / 'meshes/Requiem/smith_amulets'


def normalize(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def tube(path, radius):
    tangent = normalize(np.roll(path, -1, axis=0) - np.roll(path, 1, axis=0))
    axis = np.eye(3)[np.argmin(np.max(np.abs(tangent), axis=0))]
    side = normalize(np.cross(tangent, axis))
    up = np.cross(tangent, side)
    steps = 10
    angle = np.arange(steps) * tau / steps
    offset = side[:, None] * np.cos(angle)[:, None] + up[:, None] * np.sin(angle)[:, None]
    points = (path[:, None] + radius * offset).reshape(-1, 3)
    faces, uv = [], []
    for i in range(len(path)):
        for j in range(steps):
            a = i * steps + j
            b = i * steps + (j + 1) % steps
            c = ((i + 1) * steps + (j + 1) % steps) % len(points)
            d = ((i + 1) * steps + j) % len(points)
            faces.extend(((a, b, c), (a, c, d)))
            uv.append((i / len(path), j / steps))
    return points, np.array(faces), np.array(uv)


def crescent():
    # Two circular arcs meet at the horns. The small inner loop is a punched eye.
    radius, shift = 1.58, 1.30
    angle = np.deg2rad(63)
    tip_x, tip_z = radius * np.cos(angle), radius * np.sin(angle)
    inner = np.hypot(tip_x - shift, tip_z)
    start = np.arctan2(-tip_z, tip_x - shift)
    outer_arc = np.linspace(angle, tau - angle, 48)
    inner_arc = np.linspace(start, -tau - start, 32)[1:-1]
    outline = np.vstack((radius * np.column_stack((np.cos(outer_arc), np.sin(outer_arc))),
                         [shift, 0] + inner * np.column_stack((np.cos(inner_arc), np.sin(inner_arc)))))
    eye = np.array([-.57, 1.04])
    angle = -np.arange(24) * tau / 24
    hole = eye + .21 * np.column_stack((np.cos(angle), np.sin(angle)))
    vertices = np.vstack((outline, hole))
    middle = vertices[Delaunay(vertices).simplices].mean(axis=1)
    def inside(polygon):
        x, y = middle.T
        mask = np.zeros(len(x), bool)
        for (x1,y1),(x2,y2) in zip(polygon,np.roll(polygon,-1,axis=0)):
            if y1 != y2:
                mask ^= ((y1 > y) != (y2 > y)) & (x < x1 + (y-y1)*(x2-x1)/(y2-y1))
        return mask
    tris = Delaunay(vertices).simplices[inside(outline) & ~inside(hole)]
    contours = [np.arange(len(outline)), np.arange(len(outline),len(vertices))]
    edges, counts = np.unique(np.sort(tris[:, [0,1,1,2,2,0]].reshape(-1,2),axis=1),axis=0,return_counts=True)
    boundary = {tuple(sorted((i,j))) for loop in contours for i,j in zip(loop,np.roll(loop,-1))}
    assert set(map(tuple,edges[counts==1])) == boundary
    # Gravity places the centre of mass directly below the suspension hole.
    t = vertices[tris]
    area = np.abs(np.linalg.det(t[:,1:] - t[:,:1]))
    cx, cz = np.average(t.mean(1),axis=0,weights=area)-eye
    down = normalize(np.array([cx,cz]))
    vertices = (vertices-eye) @ np.array([[-down[1],-down[0]],[down[0],-down[1]]])
    x,z = vertices.T
    halves = [np.column_stack((x, np.full(len(x), y), z)) for y in (0.,.20)]
    faces = [*tris, *(tris[:,::-1]+len(x))]
    for loop in contours:
        for i,j in zip(loop,np.roll(loop,-1)):
            faces.extend(((i,j+len(x),j),(i,i+len(x),j+len(x))))
    return np.vstack(halves), np.asarray(faces), np.tile(vertices*.27+.5,(2,1))


# Each pendant is authored once, with its suspension eye at the origin.
# Designs receive no clothing data. The shared assembly places the pendant.
PENDANTS = {'crescent': ('Copper crescent', crescent)}


def geometry(fit, ground=False, design='crescent'):
    path = np.array(fit['cord'])
    theta = np.arange(len(path))*tau/len(path)
    anchor, slope = fit['anchor'], fit['slope']
    if ground:
        # Undone from the neck and laid on a surface; keep the eye at z=104.4
        # in this working frame before rotating the entire necklace flat.
        path = np.column_stack((4.9*np.sin(theta),np.full(len(theta),.44),113-8*np.cos(theta)))
        anchor, slope = 0., 0.
    cord = tube(path,.115)
    label, make_pendant = PENDANTS[design]
    p,f,uv = make_pendant()
    eye_height = 104.4 if ground else fit.get('eye_height', 104.4)
    p[:,1] += anchor + slope*p[:,2]
    p[:,2] += eye_height
    angle = np.arange(36)*tau/36
    # Bail in the sagittal plane, through the eye and around the horizontal cord.
    z = eye_height + .44*(1+np.cos(angle))
    y = anchor + .10 + (path[0,1]-anchor-.10)*(1+np.cos(angle))/2 + .34*np.sin(angle)
    link = tube(np.column_stack((np.zeros(len(z)), y, z)),.065)
    return [('Leather',cord),(label,(p,f,uv)),('Copper link',link)]


def native(groups, fit, ground):
    rows = [None]
    shapes = []
    inv = np.linalg.inv(fit['bind'])
    for label,(p,faces,uv) in groups:
        if ground:
            p = np.column_stack((p[:,0],p[:,2]-112,-p[:,1]+.68))
        else:
            p = p@inv[:3,:3].T + inv[:3,3]
        a,b,c = p[faces].transpose(1,0,2)
        n = np.zeros_like(p)
        for col in faces.T:
            np.add.at(n,col,np.cross(b-a,c-a))
        verts = np.column_stack((p,normalize(n),uv,np.ones((len(p),4))))
        metal = label != 'Leather'
        shine = .72 if metal else .06
        material = named(label)+pack('<H14f',0,1,1,1,1,1,1,shine,shine,shine,0,0,0,36 if metal else 5,1)
        ix = len(rows)
        shapes.append(ix)
        tex = 'smith_amulets\\' + ('copper.dds' if metal else 'cord.dds')
        rows += [block('NiTriShape',object_data(label,(ix+2,ix+3,ix+5))+pack('<ii',ix+1,-1)),
                 block('NiTriShapeData',encode([(verts,faces)],False)),
                 block('NiMaterialProperty',material),
                 block('NiTexturingProperty',named('')+pack('<HIIIiIII6x',0,2,7,1,ix+4,3,2,0)+bytes(24)),
                 source('textures\\Requiem\\'+tex),block('NiSpecularProperty',named('')+pack('<H',int(metal)))]
    rows[0] = block('NiNode',object_data('Crescent amulet')+refs(shapes)+refs(()))
    return HEADER+pack('<I',len(rows))+b''.join(rows)+refs((0,))


if __name__ == '__main__':
    fits = json.loads(FITS.read_text())
    for design in PENDANTS:
        worn_dir = MODELS/design
        worn_dir.mkdir(parents=True, exist_ok=True)
        for key,fit in fits.items():
            (worn_dir/(key+'.nif')).write_bytes(native(geometry(fit,design=design),fit,False))
        fit = fits['bare_f']
        (MODELS/(design+'.nif')).write_bytes(native(geometry(fit,ground=True,design=design),fit,True))
    texture_dir = ROOT / 'textures/Requiem/smith_amulets'
    y,x = np.mgrid[:64,:128]
    leather = np.sin(x*tau/16+y*tau/32) + .36*np.cos(x*tau/8)
    hammer = np.cos(x*tau/32+.8*np.sin(y*tau/32)) * np.sin(y*tau/16+.6*np.cos(x*tau/64))
    for name,color,relief,depth in [('cord',(72,45,33),leather,.21),
                                   ('copper',(169,91,62),hammer,.11)]:
        grain = 1 + (.08 if name == 'cord' else .025)*relief
        diffuse = Image.fromarray((grain[:,:,None]*color).astype('uint8'))
        dx = (np.roll(relief,-1,1)-np.roll(relief,1,1))*depth
        dy = (np.roll(relief,-1,0)-np.roll(relief,1,0))*depth
        normals = normalize(np.stack((-dx,dy,np.ones_like(dx)),axis=-1))
        normal = Image.fromarray(np.uint8((normals+1)*127.5))
        (texture_dir/(name+'.dds')).write_bytes(encode_dds(diffuse))
        (texture_dir/(name+'_n.dds')).write_bytes(encode_dds(normal))
