"""Build integrated original-shaped pillows through existing bed records/profiles.

Read-only vanilla sources; owned NIF copies retain original nodes, materials
and collision blocks. Original bed IDs keep scripts/permissions; reversed
head ends use owned variants. Only measured on-mattress pillows are removed. No blanket
MISC override, new gameplay script, external-mod edit or save migration.
"""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import struct

import numpy as np

from build_ingredient_harvest_patch import ADDONS, Record, header_count, records, sub
from build_offhand_throw_animation import Reader
from build_ore_placement import split_reference_fields
from build_property_catalog import config_files, identity, text
from build_requiem_cities_side_room import encode, surfaces
from build_light_wisp import block, named, object_data, refs, string
from requiem_body import _native_surface_blocks
from bed_pillow_records import patch_city_record

ROOT = Path(__file__).resolve().parents[1]
PROFILE = ROOT/'tools/animation_assets/furniture_study/bed_pillows_v1.json'
SURFACES = ROOT/'scripts/Requiem/bed_surfaces.lua'
BEGIN = '-- BEGIN generated built-in pillow pilot'
END = '-- END generated built-in pillow pilot'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def measured_profiles(path=SURFACES):
    out = {}
    for model, body in re.findall(r"\['([^']+)'\]\s*=\s*\{([^}]+)\}", path.read_text()):
        cells = body.split(',')
        out[model] = dict(values=[float(v.strip()) for v in cells[:6]],
                          kind=cells[6].strip().strip("'"), body=body)
    return out


def connected(faces, count):
    groups = [{i} for i in range(count)]
    for face in faces:
        merged = set().union(*(groups[int(i)] for i in face))
        for i in merged:
            groups[i] = merged
    return sorted({tuple(sorted(g)) for g in groups}, key=lambda g:g[0])


def fabric_surfaces(path, remove=None):
    out = []
    for texture, vertices, faces in surfaces(path, allow_untextured=True):
        if not texture or 'fabric' not in texture.lower():
            continue
        for index, ids in enumerate(connected(faces, len(vertices))):
            if index == remove or len(ids) < 8:
                continue
            points = vertices[list(ids), :3]
            out.append(dict(low=points.min(0).tolist(), high=points.max(0).tolist()))
    return sorted(out, key=lambda r:r['high'][2])


def without_faces(raw, removed):
    """Keep original vertex/normal/colour/UV/match bytes; drop one pillow island."""
    reader = Reader(raw)
    assert reader.string() == 'NiTriShapeData'
    count, has_vertices = reader.take('HI')
    assert has_vertices
    reader.pos += count*12
    if reader.take('I'):
        reader.pos += count*12
    reader.pos += 16
    if reader.take('I'):
        reader.pos += count*16
    uv_sets, has_uv = reader.take('HI')
    if has_uv:
        reader.pos += count*8*(uv_sets & 63)
    start = reader.pos
    triangles, indices = reader.take('HI')
    assert indices == triangles*3
    faces = [reader.take('3H') for _ in range(triangles)]
    kept = [f for f in faces if not set(f)<=removed]
    assert kept and all(not set(f)&removed for f in kept)
    return raw[:start]+struct.pack('<HI', len(kept), len(kept)*3)+b''.join(struct.pack('<3H', *f) for f in kept)+raw[reader.pos:]


def root_children(raw, new_children):
    reader = Reader(raw)
    assert reader.string() == 'NiNode'
    reader.string(); reader.take('iiH'); reader.take('13f'); reader.take('3f')
    properties = reader.take('I')
    reader.pos += properties*4
    assert reader.take('I') == 0
    start = reader.pos
    children = [reader.take('i') for _ in range(reader.take('I'))]
    return raw[:start]+refs([*children,*new_children])+raw[reader.pos:]


def build_model(source, pillow_source, specification, cfg, bed_profile, sleep_profile):
    original = source.read_bytes()
    parsed = _native_surface_blocks(original,allow_duplicate_shapes=True)
    blocks = list(parsed['records'])
    remove = specification.get('removeFabricComponent')
    flattened = list(surfaces(source, allow_untextured=True))
    removed = []
    for shape, (texture, vertices, faces) in zip(parsed['shapes'].values(), flattened):
        if remove is None or not texture or 'fabric' not in texture.lower():
            continue
        components = connected(faces, len(vertices))
        assert remove < len(components)
        ids = set(components[remove])
        assert vertices[list(ids),2].max() > vertices[list(components[0]),2].max()+4
        index = shape['geometry']
        blocks[index] = without_faces(blocks[index], ids)
        removed.append(index)
    mattresses = fabric_surfaces(source, remove)
    expected = 2 if 'upperZ=' in bed_profile['body'] else 1
    assert len(mattresses) == expected, (source, mattresses)
    pillow_parts = list(surfaces(pillow_source, allow_untextured=True))
    assert len(pillow_parts) == 1 and pillow_parts[0][0]
    texture, raw_vertices, faces = pillow_parts[0]
    low, high = raw_vertices[:,:3].min(0), raw_vertices[:,:3].max(0)
    center = (low+high)/2
    assert 2/3<=cfg['verticalScale']<=1, 'Keep at least two thirds of the original pillow thickness'
    pillow_blocks = _native_surface_blocks(pillow_source.read_bytes())
    material = next(r for r,k in zip(pillow_blocks['records'],pillow_blocks['kinds']) if k=='NiMaterialProperty')
    material_index = len(blocks)
    blocks.append(material)
    children, bearings = [], []
    x, y, z, yaw, half_width, _ = bed_profile['values']
    assert yaw == 0, 'Pilot targets use the model X axis'
    sign = -1 if specification['reverse'] else 1
    for berth, mattress in enumerate(mattresses):
        surface = round(mattress['high'][2],3)
        lanes=[-half_width*cfg['doubleCenterFraction'],half_width*cfg['doubleCenterFraction']] if half_width>=cfg['doubleMinimumHalfWidth'] else [0]
        for lane in lanes:
          target = np.array([sign*(x-sleep_profile['headTargetXY'][0]),sign*(y+lane),0.])
          bottom = mattress['high'][2]-cfg['mattressEmbed']
          sizes=(high-low)*np.array([1,1,cfg['verticalScale']])
          top=bottom+sizes[2];target[2]=(bottom+top)/2
          vertices = raw_vertices.copy()
          vertices[:,:3] = (vertices[:,:3]-center)*np.array([sign,sign,cfg['verticalScale']])+target
          normals = vertices[:,3:6]/np.array([sign,sign,cfg['verticalScale']])
          vertices[:,3:6] = normals/np.linalg.norm(normals,axis=1)[:,None]
          i = len(blocks); children.append(i)
          blocks.extend([
            block('NiTriShape', object_data('Requiem pillow '+str(berth+1)+' lane '+str(lane),(material_index,i+2))+struct.pack('<ii',i+1,-1)),
            block('NiTriShapeData', encode([(vertices,faces)],False)),
            block('NiTexturingProperty',named('')+struct.pack('<HIIIiIII6x',0,2,7,1,i+3,3,2,0)+bytes(24)),
            block('NiSourceTexture',named('')+struct.pack('<B',1)+string(texture)+struct.pack('<IIIB',6,2,3,1)),
          ])
          bearings.append(dict(berth=berth+1,lane=lane,center=target.tolist(),size=sizes.tolist(),top=top,surfaceZ=surface,mattress=mattress))
    # Existing sources have identity record-zero transforms; do not silently
    # reinterpret a future nonidentity root when appending model-space meshes.
    root_reader = Reader(blocks[0]);root_reader.string();root_reader.string();root_reader.take('iiH')
    assert np.allclose(root_reader.take('13f'), [0,0,0,1,0,0,0,1,0,0,0,1,1])
    blocks[0] = root_children(blocks[0], children)
    header = parsed['header'][:-4]+struct.pack('<I',len(blocks))
    output = header+b''.join(blocks)+parsed['footer']
    changed = {0,*removed}
    assert all(blocks[i] == raw for i,raw in enumerate(parsed['records']) if i not in changed)
    return output, dict(sourceSha256=digest(original),sha256=digest(output),
                        removedPillowGeometryBlocks=removed,originalBlocks=len(parsed['records']),
                        originalCollisionAndMaterialsUnchanged=True,originalPillowSize=(high-low).tolist(),verticalScale=cfg['verticalScale'],bearings=bearings)


def write_support(pillow_source,cfg,sleep_profile):
    """Conservative measured upper hull for both entry sides and double lanes.

    Use the actual original pillow shape, not a flat box. The union also covers
    its offset from the existing actor lane on each reviewed double model.
    """
    from scipy.spatial import ConvexHull
    _,v,_=next(surfaces(pillow_source,allow_untextured=True))
    points=v[:,:3].copy();lo,hi=points.min(0),points.max(0)
    points[:,:2]-=(lo[:2]+hi[:2])/2
    points[:,0]=-points[:,0]+sleep_profile['headTargetXY'][0]
    points[:,2]=(points[:,2]-lo[2])*cfg['verticalScale']-cfg['mattressEmbed']
    balance=(ROOT/'scripts/Requiem/balance_config.lua').read_text()
    actor_half=float(re.search(r'singleHalfWidth\s*=\s*([\d.]+)',balance)[1])
    offsets={0.}
    profiles=measured_profiles()
    for model in cfg['models']:
        half=profiles[model['source']]['values'][4]
        if half>=cfg['doubleMinimumHalfWidth']:
            delta=half*cfg['doubleCenterFraction']-max(0,half-actor_half)
            offsets.update([-delta,delta])
    variants=[]
    for flip in [-1,1]:
        for offset in sorted(offsets):
            q=points.copy();q[:,1]=flip*q[:,1]+offset;variants.append(q)
    hull=ConvexHull(np.concatenate(variants))
    planes=hull.equations[hull.equations[:,2]>1e-6]
    out=dict(source='m/misc_com_pillow_01.nif',sourceSha256=digest(pillow_source.read_bytes()),
             verticalScale=cfg['verticalScale'],originalSize=(hi-lo).tolist(),
             actorLanePillowOffsets=sorted(offsets),upperPlanes=planes.tolist(),bounds=[np.concatenate(variants)[:,:2].min(0).tolist(),np.concatenate(variants)[:,:2].max(0).tolist()])
    path=ROOT/sleep_profile['pillow']['meshSurface'];path.write_text(json.dumps(out,indent=2)+'\n')
    return path


def native_sources(paths, encoding, wanted_cells):
    definitions, headers, placements = {}, {}, {}
    for path in paths:
        masters = []
        for row in records(path):
            fields = row.fields
            if row.kind == b'TES3':
                masters = [text(v,encoding) for k,v in fields if k=='MAST']
            elif row.kind == b'ACTI':
                definitions[row.rid] = row
            elif row.kind == b'CELL':
                header, refs_ = split_reference_fields(fields)
                cid = text(dict(header).get('NAME',b''),encoding).lower()
                if cid not in wanted_cells:
                    continue
                headers[cid] = [f for f in header if f[0]!='NAM0']
                for values in refs_:
                    assert values[0][0] == 'FRMR', 'Moved references need explicit review'
                    rid = identity(struct.unpack('<I',values[0][1])[0],masters,path.name)
                    # Preserve the original placement facts for idempotent
                    # rebuilds after our own deletion overrides are installed.
                    # A deleted local Cities pillow has no master placement
                    # to inherit. Keep its NAME identity; the surveyed DATA
                    # comes from the canonical authoring plan below.
                    if 'DELE' not in dict(values) or rid not in placements:
                        placements[rid] = (cid, values)
    return definitions, headers, placements


def pillow_on_bed(bed, pillow, mattresses, cfg, height_range=None):
    b, p = dict(bed), dict(pillow)
    position = np.array(struct.unpack('<6f',b['DATA']))
    point = np.array(struct.unpack('<6f',p['DATA'])[:3])-position[:3]
    from scipy.spatial.transform import Rotation
    local = point@Rotation.from_euler('XYZ',-position[3:]).as_matrix()
    scale = struct.unpack('<f',b['XSCL'])[0] if 'XSCL'in b else 1
    local /= scale
    lo_z, hi_z = height_range or cfg['candidateHeightRange']
    margin = cfg['candidateMargin']
    return any(all(m['low'][i]-margin<=local[i]<=m['high'][i]+margin for i in [0,1]) and
               lo_z<=local[2]-m['high'][2]<=hi_z for m in mattresses)


def patch_addon(original, definitions, headers, edits, model_paths, cfg, english=False):
    masters = [v.rstrip(b'\0').decode('ascii').lower() for k,v in original[0].fields if k=='MAST']
    rows = list(original[1:])
    own = {m['record'] for m in cfg['models']}
    source_models = {rid:m['record'] for m in cfg['models'] if not m['reverse'] for rid in m['sourceRecords']}
    own.update(source_models)
    rows = [r for r in rows if not (r.kind==b'ACTI' and r.rid in own)]
    targets=[(rid,rid,model) for rid,model in source_models.items()]
    # Keep the pilot aliases in the authored catalogue, but normally preserve
    # original base IDs (including Kolfinna's two different scripted beds).
    targets += [(m['record'],m['sourceRecords'][0],m['record']) for m in cfg['models']]
    for rid,source_record,model in targets:
        source = definitions[source_record]
        fields = [(k, rid.encode()+b'\0' if k=='NAME' else
                   model_paths[model].replace('/','\\').encode()+b'\0' if k=='MODL' else
                   b'Bed\0' if k=='FNAM' and english else v) for k,v in source.fields]
        rows.insert(next((i for i,r in enumerate(rows) if r.kind==b'DIAL'),len(rows)),
                    Record(b'ACTI',b''.join(sub(k,v) for k,v in fields),source.unknown,source.flags))
    grouped = defaultdict(dict)
    for refid,(cid,fields) in edits.items():
        owner,number = refid.split(':')
        if owner not in masters:
            raise ValueError('Missing source master '+owner)
        native = ((masters.index(owner)+1)<<24)|int(number,16)
        grouped[cid][native] = [('FRMR',struct.pack('<I',native)),*fields[1:]]
    for cid,pending in grouped.items():
        index = next((i for i,r in enumerate(rows) if r.kind==b'CELL' and text(dict(split_reference_fields(r.fields)[0]).get('NAME',b''),'cp1251').lower()==cid),None)
        prior = rows[index] if index is not None else Record(b'CELL',b'')
        if index is None:
            header,blocks = headers[cid],[]
        else:
            header,blocks = split_reference_fields(prior.fields)
        blocks = [pending.pop(struct.unpack('<I',b[0][1])[0],b) if b[0][0]=='FRMR' else b for b in blocks]
        fields = header+[f for b in [*blocks,*pending.values()] for f in b]
        row = Record(b'CELL',b''.join(sub(k,v) for k,v in fields),prior.unknown,prior.flags)
        if index is None:rows.insert(next((i for i,r in enumerate(rows) if r.kind==b'DIAL'),len(rows)),row)
        else:rows[index]=row
    return header_count(original[0],len(rows)).raw+b''.join(r.raw for r in rows)




def patch_cities(path, destination, cfg):
    original=list(records(path));masters=[text(v,'ascii')for k,v in original[0].fields if k=='MAST']
    rows=[patch_city_record(r,masters,cfg)for r in original[1:]]
    destination.parent.mkdir(parents=True,exist_ok=True)
    destination.write_bytes(header_count(original[0],len(rows)).raw+b''.join(r.raw for r in rows))


def build(args):
    cfg = json.loads(PROFILE.read_text()); profiles = measured_profiles()
    sleep = next(p for p in json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())['supportProfiles'] if p['name']==cfg['sleepProfile'])
    paths,encoding = config_files(args.config)
    write_support(args.sources/Path(cfg['pillowSource']).name,cfg,sleep)
    definitions,headers,placements = native_sources(paths,encoding,{p['cell'] for p in cfg['placements']})
    output=args.output;models={};model_paths={};aliases=[];edits={};audit=[]
    for entry in cfg['models']:
        source=args.sources/Path(entry['source']).name
        data,receipt=build_model(source,args.sources/Path(cfg['pillowSource']).name,entry,cfg,profiles[entry['source']],sleep)
        relative='Requiem/furniture/beds/'+entry['record']+'.nif'
        destination=output/'meshes'/relative;destination.parent.mkdir(parents=True,exist_ok=True);destination.write_bytes(data)
        models[entry['record']] = receipt;model_paths[entry['record']]=relative
        body=re.sub(r",\s*pillow='[^']+'",'',profiles[entry['source']]['body'])
        fields=body.split(',');fields[2]=' '+str(receipt['bearings'][0]['surfaceZ']);body=','.join(fields)
        upper=next((b for b in receipt['bearings']if b['berth']==2),None)
        if upper:
            body=re.sub(r'upperZ=[\d.-]+','upperZ='+str(upper['surfaceZ']),body)
        if entry['reverse']:
            fields=body.split(',')
            fields[0]=' '+str(-float(fields[0]));fields[1]=' '+str(-float(fields[1]));fields[3]=' 180'
            body=','.join(fields)
        aliases.append("    ['"+relative.lower()+"'] = {"+body+", pillow='"+sleep['suffix']+"', fixedHead=true},")
    for entry in cfg['placements']:
        cid,bed=placements[entry['ref']];assert cid==entry['cell']
        current=text(dict(bed)['NAME'],encoding).lower();assert current in [entry['sourceRecord'],entry['record']]
        target=entry['record'] if entry['headYaw'] else entry['sourceRecord']
        if current!=target and not entry['ref'].startswith('requiem_cities.'):
            edits[entry['ref']] = (cid,[(k,target.encode()+b'\0' if k=='NAME' else v) for k,v in bed])
        spec=next(m for m in cfg['models'] if m['record']==entry['record'])
        mattresses=fabric_surfaces(args.sources/Path(spec['source']).name,spec.get('removeFabricComponent'))
        for pid in entry['pillows']:
            pcid,pillow=placements[pid];rid=text(dict(pillow)['NAME'],encoding).lower()
            assert pcid==cid and rid in ['misc_uni_pillow_01','misc_uni_pillow_02']
            # The authoring survey retains the last placed transform. After
            # installation, a DELE-only Cities row no longer has that DATA;
            # an inherited vanilla position may belong to its old layout.
            # This is build input, not saved-game migration or runtime fallback.
            pillow=[(k,v)for k,v in pillow if k!='DATA']+[('DATA',struct.pack('<6f',*entry['pillowPositions'][pid]))]
            reviewed=entry.get('embeddedPillows',{}).get(pid,{})
            assert pillow_on_bed(bed,pillow,mattresses,cfg,reviewed.get('originHeightRange')),(entry,pid)
            if not pid.startswith('requiem_cities.'):
                edits[pid]=(cid,[(k,dict(pillow)[k]) for k in ['FRMR','NAME']]+[('DELE',bytes(4))])
        audit.append(dict(entry,model=model_paths[entry['record']],bearings=models[entry['record']]['bearings']))
    for refid,position in cfg.get('preservedStockRelocations',{}).items():
        cid,fields=placements[refid]
        edits[refid]=(cid,[(k,struct.pack('<6f',*position)if k=='DATA'else v)for k,v in fields])
    aliases_text=BEGIN+'\n'+'\n'.join(aliases)+'\n'+END
    existing=SURFACES.read_text()
    updated=re.sub(re.escape(BEGIN)+r'.*?'+re.escape(END),aliases_text,existing,flags=re.S) if BEGIN in existing else existing.rsplit('}',1)[0]+aliases_text+'\n}\n'
    if args.install:
        SURFACES.write_text(updated)
    else:
        (output/'bed_surfaces.lua').write_text(updated)
    addon_receipts=[]
    for name in ADDONS:
        source=ROOT/name;before=source.read_bytes()
        result=patch_addon(list(records(source)),definitions,headers,edits,model_paths,cfg,name=='Requiem_EN.omwaddon')
        dest=ROOT/name if args.install else output/name
        if args.install and source.read_bytes()!=before:raise ValueError('Concurrent addon edit: '+name)
        dest.write_bytes(result);addon_receipts.append(dict(file=name,beforeSha256=digest(before),sha256=digest(result)))
    city='optional/requiem_cities/Requiem_Cities.omwaddon'
    patch_cities(ROOT/city,(ROOT if args.install else output)/city,cfg)
    # The RU translation's only dependency is Cities; retain its contents and
    # refresh that dependency's native file-size metadata.
    ru='optional/requiem_cities/Requiem_Cities_RU.omwaddon'
    translated=list(records(ROOT/ru));fields=[];master=None
    for k,v in translated[0].fields:
        if k=='MAST':master=text(v,'ascii').lower()
        if k=='DATA' and master=='requiem_cities.omwaddon':v=struct.pack('<Q',((ROOT if args.install else output)/city).stat().st_size)
        fields.append((k,v))
    header=Record(b'TES3',b''.join(sub(k,v)for k,v in fields),translated[0].unknown,translated[0].flags)
    dest=(ROOT if args.install else output)/ru;dest.write_bytes(header.raw+b''.join(r.raw for r in translated[1:]))
    report=dict(status='IMPLEMENTED / NATIVE VISUAL ACCEPTANCE UNTESTED',models=models,placements=audit,
                deletedLoosePillows=sum(len(p['pillows'])for p in cfg['placements']),addons=addon_receipts,
                scope='All 35 ordinary bed models in the installed world, including DLC and Cities. Original reference IDs, scripts, ownership and transforms retained. Four collector pillows relocated to existing floor stacks; other portable/quest pillows and hammocks untouched.')
    args.report.parent.mkdir(parents=True,exist_ok=True);args.report.write_text(json.dumps(report,indent=2)+'\n')
    print('Built',len(models),'models;',len(audit),'beds;',report['deletedLoosePillows'],'reviewed loose pillows removed.')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--sources',type=Path,required=True)
    p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--report',type=Path,required=True)
    p.add_argument('--install',action='store_true')
    args=p.parse_args()
    if args.install and args.output.resolve()!=ROOT:p.error('Installation must use the repository root')
    build(args)
