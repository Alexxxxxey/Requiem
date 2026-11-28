"""Audit retained BODY UVs and bake owned skin maps without reading source textures.

UV templates and receipts are generated from mesh coordinates alone.  The only
image input is the separately generated, owned skin tile in the material profile.
Existing UVs, topology, geometry, normals, rig and weights remain read-only.
"""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def cross2(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def islands(row):
    """UV edge-connected face components; coincident UV edges are equivalent."""
    uv = np.asarray(row['uv'])
    faces = np.asarray(row['faces'])
    parent = list(range(len(faces)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    edge_owner = {}
    for i, face in enumerate(faces):
        for a, b in zip(face, np.roll(face, -1)):
            edge = tuple(sorted((tuple(np.round(uv[a], 6)), tuple(np.round(uv[b], 6)))))
            if edge in edge_owner:
                parent[find(i)] = find(edge_owner[edge])
            else:
                edge_owner[edge] = i
    groups = defaultdict(list)
    for i in range(len(faces)):
        groups[find(i)].append(i)
    result = []
    for index, face_ids in enumerate(sorted(groups.values(), key=len, reverse=True)):
        ids = np.unique(faces[face_ids])
        points = np.asarray(row['vertices'])[ids]
        u = uv[ids]
        # Five separate terminal plates per hand, ten per paired-foot mesh.
        nail = ('hand' in row['name'].lower() and len(face_ids) <= 25) or (
            'foot' in row['name'].lower() and len(face_ids) <= 25)
        result.append(dict(index=index, faces=face_ids, faceCount=len(face_ids),
                           uvMin=u.min(0).tolist(), uvMax=u.max(0).tolist(),
                           xyzMin=points.min(0).tolist(), xyzMax=points.max(0).tolist(),
                           region='nailPlate' if nail else 'skin'))
    return result


def raster_triangle(uv, size):
    """Pixel-center barycentrics; PNG top is UV V=1, as Blender samples images."""
    u = np.asarray(uv, float).copy()
    u[:, 1] = 1 - u[:, 1]
    u *= size
    lo = np.maximum(np.floor(u.min(0)).astype(int), 0)
    hi = np.minimum(np.ceil(u.max(0)).astype(int), size - 1)
    den = cross2(u[1] - u[0], u[2] - u[0])
    if abs(den) < 1e-10 or np.any(lo > hi):
        return None
    xx, yy = np.meshgrid(np.arange(lo[0], hi[0]+1)+.5,
                         np.arange(lo[1], hi[1]+1)+.5)
    p = np.stack((xx, yy), -1)
    a, b = cross2(u[1]-p, u[2]-p)/den, cross2(u[2]-p, u[0]-p)/den
    c = 1-a-b
    inside = (a >= -1e-9) & (b >= -1e-9) & (c >= -1e-9)
    y, x = np.where(inside)
    return y+lo[1], x+lo[0], np.stack((a[inside], b[inside], c[inside]), -1)


def audit(body, size):
    owner = np.full((size, size), -1, np.int16)
    position = np.full((size, size, 3), np.nan, np.float32)
    pairs, distant = Counter(), Counter()
    rows = []
    for mi, row in enumerate(body['meshes']):
        if not row['sourceTexture'].replace('\\', '/').endswith('/de_f.dds'):
            continue
        uv, vertices = np.asarray(row['uv']), np.asarray(row['vertices'])
        components = islands(row)
        rows.append(dict(name=row['name'], sourceTextureLabel=row['sourceTexture'],
                         vertices=len(vertices), faces=len(row['faces']),
                         uvMin=uv.min(0).tolist(), uvMax=uv.max(0).tolist(),
                         islands=components))
        for face in row['faces']:
            hit = raster_triangle(uv[face], size)
            if hit is None:
                continue
            y, x, weights = hit
            points = weights @ vertices[face]
            prev = owner[y, x]
            seen = prev >= 0
            distances = np.linalg.norm(points[seen]-position[y[seen], x[seen]], axis=1)
            for other, dist in zip(prev[seen], distances):
                pair = tuple(sorted((body['meshes'][int(other)]['name'], row['name'])))
                pairs[pair] += 1
                if dist > 1:
                    distant[pair] += 1
            new = ~seen
            owner[y[new], x[new]] = mi
            position[y[new], x[new]] = points[new]
    return rows, dict(resolution=size, occupiedPixels=int(np.count_nonzero(owner >= 0)),
                     coverageFraction=float(np.mean(owner >= 0)),
                     intersections=[dict(parts=list(k), samples=n,
                         distantOverOneNative=distant[k]) for k,n in pairs.most_common()],
                     caveat='Raster samples include buried source closures and part overlaps; '
                     'different positions at one UV do not by themselves establish visible texture conflict.')


COLORS = [(165,105,105),(185,145,88),(135,160,92),(80,155,125),(80,142,184),
          (125,114,184),(175,108,165),(200,145,125),(170,180,100),(90,180,180),
          (135,150,200),(190,150,190),(200,175,110),(110,170,145),(150,150,150)]


def template(body, parts, path, size):
    im = Image.new('RGB', (size+480, size), (31, 33, 37))
    draw = ImageDraw.Draw(im)
    draw.rectangle((0,0,size-1,size-1), fill=(237,237,232))
    font_path = '/System/Library/Fonts/Supplemental/Arial.ttf'
    font = ImageFont.truetype(font_path, 24) if Path(font_path).exists() else ImageFont.load_default()
    for index, meta in enumerate(parts):
        row = next(x for x in body['meshes'] if x['name'] == meta['name'])
        uv = np.asarray(row['uv'])
        uv[:,1] = 1-uv[:,1]
        uv *= size
        color = COLORS[index % len(COLORS)]
        for face in row['faces']:
            p = [tuple(uv[i]) for i in face]
            draw.polygon(p, fill=color)
            draw.line(p+[p[0]], fill=tuple(int(c*.7) for c in color), width=1)
        for island in meta['islands']:
            if island['faceCount'] >= 50:
                center = (np.asarray(island['uvMin'])+island['uvMax'])/2
                p = (center[0]*size,(1-center[1])*size)
                draw.text(p,str(index+1),fill='white',font=font,stroke_width=2,stroke_fill='black')
        y=90+index*70
        draw.rectangle((size+20,y,size+48,y+28),fill=color)
        draw.text((size+62,y),f'{index+1}. '+meta['name'].removeprefix('Tri '),font=font,fill='white')
    draw.text((size+20,18),'OWN UV template / frozen BODY7',font=font,fill='white')
    draw.text((size+20,size-140),'Top: V=1 / bottom: V=0',font=font,fill='white')
    draw.text((size+20,size-100),'Mesh/UV only; no source pixels',font=font,fill='white')
    draw.text((size+20,size-60),'Separate small plates = nails',font=font,fill='white')
    im.save(path)


def sample_periodic(tile, u, v):
    h,w = tile.shape[:2]
    x,y = (u%1)*w, (v%1)*h
    x0,y0 = np.floor(x).astype(int)%w,np.floor(y).astype(int)%h
    a,b = (x-np.floor(x))[:,None],(y-np.floor(y))[:,None]
    return ((1-a)*(1-b)*tile[y0,x0]+a*(1-b)*tile[y0,(x0+1)%w]
            +(1-a)*b*tile[(y0+1)%h,x0]+a*b*tile[(y0+1)%h,(x0+1)%w])


def shade(points, normals, name, nail, tiles, lod, tile_mean, cfg, roughness):
    p = points.copy()
    p[:,0] = abs(p[:,0])  # Bilateral shared detail; no mirror-island disagreement.
    n = abs(normals)
    w = n**4
    w /= np.maximum(w.sum(1,keepdims=True),1e-8)
    scale = cfg['tileExtentNative']
    level = min(int(lod), len(tiles)-1)
    blend = min(lod-level,1)
    def filtered(u,v):
        a=sample_periodic(tiles[level],u,v)
        return a if level+1==len(tiles) else (
            (1-blend)*a+blend*sample_periodic(tiles[level+1],u,v))
    detail = (w[:,0,None]*filtered(p[:,1]/scale,p[:,2]/scale)
              +w[:,1,None]*filtered(p[:,0]/scale,p[:,2]/scale)
              +w[:,2,None]*filtered(p[:,0]/scale,p[:,1]/scale))-tile_mean
    macro = (np.sin(p[:,0]*.19+p[:,1]*.11+p[:,2]*.075)
             +.5*np.sin(p[:,0]*.51-p[:,1]*.38+p[:,2]*.22))/1.5
    col = np.asarray(cfg['targetMeanSRGB'])+cfg['tileDetailGain']*detail
    col += cfg['macroVariationAmplitude']*macro[:,None]*np.array([1,.7,.95])
    palm = np.zeros(len(p))
    if 'hand' in name.lower():
        palm = np.clip(-normals[:,2],0,1)*np.clip((p[:,0]-47)/4,0,1)
    elif 'foot' in name.lower():
        palm = np.clip((cfg['solePlaneNativeZ']-p[:,2])/1.2,0,1)*np.clip(-normals[:,2],0,1)
    col += palm[:,None]*cfg['palmSoleToneSRGB']
    radius = cfg['jointRadiusNative']
    elbow = np.exp(-np.sum((p-np.array([29.65,.155,111.17]))**2,1)/(2*radius**2))
    knee = np.exp(-np.sum((p-np.array([8.66,3,43.5]))**2,1)/(2*radius**2))
    col += np.maximum(elbow,knee)[:,None]*cfg['jointToneSRGB']
    rough = roughness+cfg['roughnessVariationAmplitude']*macro
    if nail:
        col += cfg['nailToneSRGB']
        rough[:] = cfg['nailRoughness']
    height = .5+cfg['heightDetailGain']*np.mean(detail,1)
    if nail:
        height = .5+.15*(height-.5)
    return np.clip(col,0,1),np.clip(rough,0,1),np.clip(height,0,1)


def bake(body, parts, cfg, material, tile_path, paths):
    size = cfg['resolution']
    source_image=Image.open(tile_path).convert('RGB')
    tile = np.asarray(source_image,np.float32)/255
    tile_mean = tile.mean((0,1), dtype=np.float64)
    tiles=[tile]
    while min(tiles[-1].shape[:2])>16:
        width=max(8,source_image.width//(2**len(tiles)))
        level_image=source_image.resize((width,width),Image.Resampling.LANCZOS)
        tiles.append(np.asarray(level_image,np.float32)/255)
    color = np.tile(np.asarray(cfg['targetMeanSRGB'],np.float32),(size,size,1))
    rough = np.full((size,size),material['roughness'],np.float32)
    height = np.full((size,size),.5,np.float32)
    priority = np.full((size,size),-np.inf,np.float32)
    valid = np.zeros((size,size),bool)
    for pi,meta in enumerate(parts):
        row = next(x for x in body['meshes'] if x['name']==meta['name'])
        vertices,normals,uv = (np.asarray(row[k],float) for k in ('vertices','normals','uv'))
        nail_faces = {i for c in meta['islands'] if c['region']=='nailPlate' for i in c['faces']}
        for fi,face in enumerate(row['faces']):
            face=np.asarray(face)
            hit = raster_triangle(uv[face],size)
            if hit is None:
                continue
            y,x,bary=hit
            if not len(x):
                continue
            xyz = vertices[face]
            gn=np.cross(xyz[1]-xyz[0],xyz[2]-xyz[0]); gn/=max(np.linalg.norm(gn),1e-9)
            mean=normals[face].mean(0);mean/=max(np.linalg.norm(mean),1e-9)
            # Reverse closures lose to their outward skin; equal-score later
            # parts deterministically own their segment's boundary UV overlap.
            score=float(np.dot(gn,mean))+pi*1e-5
            take=score>priority[y,x]
            if not np.any(take):
                continue
            y,x,bary=y[take],x[take],bary[take]
            point=bary@xyz;normal=bary@normals[face]
            normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-8)
            # A 4K body atlas often has only15–30texels/native while the own
            # tile has125.  Mip before sampling instead of aliasing pore grain
            # into different colours on two otherwise coincident UV seams.
            uv_edges=np.stack((uv[face[1]]-uv[face[0]],uv[face[2]]-uv[face[0]]),axis=1)*size
            xyz_edges=np.stack((xyz[1]-xyz[0],xyz[2]-xyz[0]),axis=1)
            derivative=xyz_edges@np.linalg.inv(uv_edges)
            footprint=float(np.linalg.svd(derivative,compute_uv=False)[0])
            lod=max(0.,np.log2(max(1.,footprint*source_image.width/cfg['tileExtentNative'])))
            c,r,h=shade(point,normal,row['name'],fi in nail_faces,tiles,lod,tile_mean,cfg,material['roughness'])
            color[y,x],rough[y,x],height[y,x]=c,r,h
            priority[y,x]=score;valid[y,x]=True
        print('Baked',row['name'],flush=True)
    # Nearest-neighbour iterative dilation: only fill currently empty texels.
    for _ in range(cfg['paddingPixels']):
        frontier=~valid
        updated=np.zeros_like(valid)
        for dy,dx in ((0,1),(0,-1),(1,0),(-1,0)):
            available=np.roll(valid,(dy,dx),(0,1))&frontier&~updated
            if dy>0:available[:dy]=False
            if dy<0:available[dy:]=False
            if dx>0:available[:,:dx]=False
            if dx<0:available[:,dx:]=False
            color[available]=np.roll(color,(dy,dx),(0,1))[available]
            rough[available]=np.roll(rough,(dy,dx),(0,1))[available]
            height[available]=np.roll(height,(dy,dx),(0,1))[available]
            updated|=available
        valid|=updated
    for array,path in ((color,paths['skinBaseColor']),(rough,paths['skinRoughness']),
                       (height,paths['skinMicroHeight'])):
        Image.fromarray(np.round(array*255).astype(np.uint8)).save(path)
    return dict(sourceTileSha256=sha(tile_path), sourceTileMeanSRGB=tile_mean.tolist(),
                targetBaseSRGB=cfg['targetMeanSRGB'], resolution=size,
                bakedImages={k:dict(path=str(v.relative_to(ROOT)),sha256=sha(v)) for k,v in paths.items()},
                colorMeanSRGB=color[valid].mean(0, dtype=np.float64).tolist(),
                roughnessMean=float(rough[valid].mean(dtype=np.float64)),
                field='Symmetric body-space triplanar own-tile grain plus continuous analytic macro color; '
                      'no baked lighting/AO, nipple/genital paint, or source texture pixels',
                overlaps='Deterministic maximum geometric/supplied-normal agreement; reverse closures lose to outward skin. '
                         'Residual overlapping part UVs share the low-amplitude skin field.',
                paddingPixels=cfg['paddingPixels'])


def run(profile_path, audit_only=False):
    profile=json.loads(profile_path.read_text());cfg=profile['skinBake']
    body_path=ROOT/profile['bodyJson'];before=sha(body_path)
    assert before==profile['bodyJsonSha256']
    body=json.loads(body_path.read_text())
    out=ROOT/profile['textures']['skinBaseColor'];out=out.parent;out.mkdir(parents=True,exist_ok=True)
    parts,coverage=audit(body,cfg['auditResolution'])
    template_path=out/'skin_uv_template.png'
    template(body,parts,template_path,cfg['templateResolution'])
    receipt=dict(status='IMPLEMENTED / bounded UV raster audit; native lighting and final art acceptance UNTESTED',
        sourceBodyPath=str(body_path.relative_to(ROOT)),sourceBodySha256=before,
        sourceBodyUnchanged=True,externalTexturesRead=False,sourceUVRetainedExactly=True,
        uvConvention='Source raw U/V, PNG row0=V1, Blender image sampling; UVs are not flipped in the mesh',
        skinMaterialAtlasCount=1,skinParts=parts,rasterAudit=coverage,
        notes=['Both arms use separate left/right UV strips, with separate nail plate islands.',
               'Lower-body meshes contain both sides; symmetry is represented in the existing UV layout.',
               'Bounding boxes overlap widely; actual triangle overlap is localized around closures/segment joins.',
               'No anatomical features are inferred from the unavailable third-party skin image.'],
        template=dict(path=str(template_path.relative_to(ROOT)),sha256=sha(template_path)))
    if not audit_only:
        keys=('skinBaseColor','skinRoughness','skinMicroHeight')
        paths={k:ROOT/profile['textures'][k] for k in keys}
        receipt['bake']=bake(body,parts,cfg,profile['materials']['skin'],ROOT/cfg['sourceTile'],paths)
        receipt['textureReadback']=texture_readback(body,parts,paths)
    assert sha(body_path)==before
    receipt['toolSha256']=sha(Path(__file__))
    receipt['profileSha256']=sha(profile_path)
    (out/'skin_uv_mapping_receipt.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')
    return receipt


def image_sample(array, uv):
    h,w=array.shape[:2]
    pixel=np.stack((uv[:,0]*w-.5,(1-uv[:,1])*h-.5),axis=-1)
    low=np.floor(pixel).astype(int)
    a,b=(pixel[:,0]-low[:,0]),(pixel[:,1]-low[:,1])
    x0,y0=np.clip(low[:,0],0,w-1),np.clip(low[:,1],0,h-1)
    x1,y1=np.minimum(x0+1,w-1),np.minimum(y0+1,h-1)
    if array.ndim==3:
        a,b=a[:,None],b[:,None]
    return ((1-a)*(1-b)*array[y0,x0]+a*(1-b)*array[y0,x1]
            +(1-a)*b*array[y1,x0]+a*b*array[y1,x1])


def texture_readback(body,parts,paths):
    """Read actual PNG values at shared UV vertices and actual nail triangles.

    This deliberately reports every smooth-normal skin seam, including inherited
    buried closure UV lanes.  It does not relax an error bound by calling every
    inconvenient duplicate invisible.  Native/render visibility remains separate.
    """
    color=np.asarray(Image.open(paths['skinBaseColor']).convert('RGB'),float)
    rough=np.asarray(Image.open(paths['skinRoughness']).convert('L'),float)/255
    groups=defaultdict(list)
    nail_rows=[]
    for meta in parts:
        row=next(x for x in body['meshes']if x['name']==meta['name'])
        f=np.asarray(row['faces']);uv=np.asarray(row['uv'])
        nail_components=[c for c in meta['islands']if c['region']=='nailPlate']
        nail_vertices={int(i)for c in nail_components for i in np.unique(f[c['faces']])}
        colors=image_sample(color,uv)
        for i,p in enumerate(row['vertices']):
            if i not in nail_vertices:
                groups[tuple(np.round(p,4))].append((row['name'],i,
                    np.asarray(row['normals'][i]),uv[i],colors[i]))
        for c in nail_components:
            centers=uv[f[c['faces']]].mean(1)
            nail_rows.append(dict(part=row['name'],island=c['index'],
                colorMeanSRGB255=image_sample(color,centers).mean(0).tolist(),
                roughnessMean=float(image_sample(rough,centers).mean())))
    errors=[];worst=[]
    for position,g in groups.items():
        for i,a in enumerate(g):
            for b in g[i+1:]:
                if np.dot(a[2],b[2])<.99 or np.max(abs(a[3]-b[3]))<1e-5:
                    continue
                error=float(np.max(abs(a[4]-b[4])))
                errors.append(error)
                worst.append(dict(maxRGBChannelError255=error,position=list(position),
                    parts=[a[0],b[0]],vertices=[a[1],b[1]],uv=[a[3].tolist(),b[3].tolist()]))
    worst.sort(key=lambda r:r['maxRGBChannelError255'],reverse=True)
    return dict(status='MEASURED / actual PNG bilinear samples, not a global seam PASS',
        skinSeamPairs=len(errors),positionToleranceNative=.0001,minimumNormalDot=.99,
        skinSeamRGBChannelErrorPercentiles255={str(p):float(np.percentile(errors,p))
            for p in (50,90,95,99,100)},worstSkinSeamPairs=worst[:16],
        seamCaution='Includes inherited closure UV lanes crossing unrelated atlas regions; '
                    'visible outer seams require actual render inspection. Nail-to-skin boundaries '
                    'are a deliberate material boundary and excluded from skin-only seam samples.',
        nailPlates=nail_rows,nailPlateCount=len(nail_rows),
        actualAtlasMeanSRGB255=color.mean((0,1),dtype=np.float64).tolist(),
        roughnessMean=float(rough.mean(dtype=np.float64)),
        uvConvention='PNG top V=1, pixel-center bilinear with clamped atlas boundaries')


def readback_only(profile_path):
    profile=json.loads(profile_path.read_text())
    body_path=ROOT/profile['bodyJson']
    assert sha(body_path)==profile['bodyJsonSha256']
    paths={k:ROOT/profile['textures'][k]for k in ('skinBaseColor','skinRoughness','skinMicroHeight')}
    receipt_path=paths['skinBaseColor'].parent/'skin_uv_mapping_receipt.json'
    receipt=json.loads(receipt_path.read_text())
    for k,p in paths.items():
        assert sha(p)==receipt['bake']['bakedImages'][k]['sha256']
    receipt['textureReadback']=texture_readback(json.loads(body_path.read_text()),receipt['skinParts'],paths)
    receipt['toolSha256']=sha(Path(__file__))
    receipt_path.write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n')
    return receipt


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--profile',type=Path,default=ROOT/'tools/body_assets/body3_surface_v1.json')
    parser.add_argument('--audit-only',action='store_true')
    parser.add_argument('--readback-only',action='store_true')
    args=parser.parse_args()
    result=readback_only(args.profile)if args.readback_only else run(args.profile,args.audit_only)
    print(json.dumps(dict(skinParts=len(result['skinParts']),coverage=result['rasterAudit']['coverageFraction'],
                          bodySha=result['sourceBodySha256'],baked='bake' in result),indent=2))
