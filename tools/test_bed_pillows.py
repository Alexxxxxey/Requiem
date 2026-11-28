"""Verify the full bed catalogue, exact native record edits and real KF/head contact.

Uses the ordinary unmodified Robert references and the actual appended pillow
triangles, including the reversed bed, both sides and both bunk tiers. These
bounded geometry checks do not certify native appearance or every race/head.
"""
import argparse
import json
from pathlib import Path
import struct

import numpy as np

from bed_sleep_study import attach_head, ContactSkin
from bake_furniture_contacts import rig_fk
from build_bed_pillows import PROFILE, ROOT, measured_profiles, fabric_surfaces, native_sources
from build_ingredient_harvest_patch import ADDONS, records
from build_ore_placement import split_reference_fields
from build_requiem_cities_side_room import surfaces
from build_property_catalog import config_files
from requiem_body import _native_surface_blocks
from test_sleep_variants import sampler


def clearance(points, triangles):
    """Vertical distance to the actual upper envelope, including face samples."""
    heights=np.full(len(points),-np.inf)
    for a,b,c in triangles:
        matrix=np.array([b[:2]-a[:2],c[:2]-a[:2]]).T
        if abs(np.linalg.det(matrix))<1e-7:continue
        weights=(points[:,:2]-a[:2])@np.linalg.inv(matrix).T
        inside=(weights.min(1)>=-1e-6)&(weights.sum(1)<=1+1e-6)
        z=a[2]+weights[:,0]*(b[2]-a[2])+weights[:,1]*(c[2]-a[2])
        heights[inside]=np.maximum(heights[inside],z[inside])
    selected=np.isfinite(heights)
    return float(np.min(points[selected,2]-heights[selected])) if selected.any()else None


def check_records(root,before,cfg):
    from build_property_catalog import identity, text
    bed_refs={p['ref'] for p in cfg['placements']}
    changed=set(bed_refs)
    removed={i for p in cfg['placements'] for i in p['pillows']}
    moves=cfg.get('preservedStockRelocations',{})
    changed.update(removed);changed.update(moves)
    owned={m['record'] for m in cfg['models']}
    original_ids={r for m in cfg['models'] for r in m['sourceRecords']}
    results=[]
    for name in [*ADDONS,'optional/requiem_cities/Requiem_Cities.omwaddon']:
        prior=list(records(before/name));after=list(records(root/name))
        masters=[text(v,'ascii')for k,v in after[0].fields if k=='MAST']
        assert [v for k,v in prior[0].fields if k=='MAST']==[v for k,v in after[0].fields if k=='MAST']
        def index(rows):
            return {(r.kind, text(dict(split_reference_fields(r.fields)[0])['NAME'],'cp1251').lower() if r.kind==b'CELL' else next((v for k,v in r.fields if k in ['NAME','INAM']),r.payload)):r for r in rows[1:]}
        a,b=index(prior),index(after);untouched=0;removed_seen=set();moved_seen=set()
        for key,old in a.items():
            new=b[key]
            if old.kind==b'ACTI' and old.rid in owned|original_ids and name in ADDONS:continue
            if old.kind!=b'CELL':
                assert old.raw==new.raw,key;untouched+=1;continue
            oh,ob=split_reference_fields(old.fields);nh,nb=split_reference_fields(new.fields)
            assert oh==nh,key
            new_refs={row[0][1]:row for row in nb}
            for fields in ob:
                raw=fields[0][1];ref=identity(struct.unpack('<I',raw)[0],masters,Path(name).name)
                if ref not in changed:assert new_refs[raw]==fields,(name,key,ref)
                elif ref in bed_refs:
                    assert [(k,v)for k,v in fields if k!='NAME']==[(k,v)for k,v in new_refs[raw]if k!='NAME'],(ref,'bed placement/ownership changed')
                elif ref in moves:
                    assert [(k,v)for k,v in fields if k!='DATA']==[(k,v)for k,v in new_refs[raw]if k!='DATA'],(ref,'collector ownership changed')
        for row in after:
            if row.kind!=b'CELL':continue
            _,blocks=split_reference_fields(row.fields)
            for fields in blocks:
                if fields[0][0]!='FRMR':continue
                d=dict(fields);ref=identity(struct.unpack('<I',fields[0][1])[0],masters,Path(name).name)
                if ref in removed:
                    assert 'DELE' in d and d['NAME'].startswith(b'misc_uni_pillow_'),ref;removed_seen.add(ref)
                elif ref in moves:
                    assert 'DELE' not in d
                    np.testing.assert_allclose(struct.unpack('<6f',d['DATA']),moves[ref],atol=1e-4);moved_seen.add(ref)
        if name in ADDONS:
            assert removed_seen=={p for p in removed if not p.startswith('requiem_cities.')}
            assert moved_seen==set(moves)
            definitions={r.rid:r for r in after if r.kind==b'ACTI'}
            for m in cfg['models']:
                assert definitions[m['record']]
                if not m['reverse']:
                    for rid in m['sourceRecords']:
                        assert dict(definitions[rid].fields)['MODL'].rstrip(b'\0').decode().replace('\\','/').endswith(m['record']+'.nif')
        results.append(dict(addon=name,deletedPillows=len(removed_seen),preservedStockMoves=len(moved_seen),unrelatedRecordsUnchanged=untouched))
    # Resolve actual winning world records with the candidate overlay. This
    # catches last-loaded Cities references undoing core overrides/deletions.
    from build_property_catalog import extract
    paths,enc=config_files(Path.home()/'Library/Preferences/openmw/openmw.cfg')
    paths=[root/p.name if (root/p.name).is_file() else root/'optional/requiem_cities'/p.name if (root/'optional/requiem_cities'/p.name).is_file() else p for p in paths]
    objects,_,groups,_=extract(paths,enc)
    all_refs={r['refId']:r for rows in groups.values()for r in rows}
    for p in cfg['placements']:
        r=all_refs[p['ref']];target=p['record']if p['headYaw']else p['sourceRecord']
        assert r['recordId']==target,(p['ref'],r['recordId'],target)
        assert objects[target]['model'].lower().replace('\\','/').endswith(p['record']+'.nif')
    assert not (removed & set(all_refs)), 'Loose on-bed pillow survived winning load order'
    assert set(moves)<=set(all_refs)
    kolfinna={r.rid:dict(r.fields)for r in records(root/'Requiem.omwaddon')if r.kind==b'ACTI' and r.rid in ['active_kolfinna_bedenable','active_kolfinna_beddisable']}
    assert kolfinna['active_kolfinna_bedenable']['SCRI']!=kolfinna['active_kolfinna_beddisable']['SCRI']
    return results


def audit(root,sources,before,assets):
    cfg=json.loads(PROFILE.read_text());profiles=measured_profiles(root/'bed_surfaces.lua' if (root/'bed_surfaces.lua').exists()else ROOT/'scripts/Requiem/bed_surfaces.lua');geometry=[];contacts=[]
    support=json.loads((ROOT/'tools/animation_assets/furniture_study/sleep_variants_v1.json').read_text())
    bank=next(p.get('bank','requiem_bed.kf')for p in support['supportProfiles']if p['name']==cfg['sleepProfile'])
    ch,keys,at=sampler((assets/'xbase_anim'/bank).read_bytes())
    head_ref=json.loads((ROOT/support['headReference']).read_text())
    for model in cfg['models']:
        path=root/'meshes/Requiem/furniture/beds'/(model['record']+'.nif')
        new=_native_surface_blocks(path.read_bytes(),allow_duplicate_shapes=True);old=_native_surface_blocks((sources/Path(model['source']).name).read_bytes(),allow_duplicate_shapes=True)
        old_surfaces=list(surfaces(sources/Path(model['source']).name,allow_untextured=True))
        new_surfaces=list(surfaces(path,allow_untextured=True))
        assert all(a[0]==b[0]and np.array_equal(a[1],b[1])and (a[0]and 'fabric'in a[0].lower()or np.array_equal(a[2],b[2]))for a,b in zip(old_surfaces,new_surfaces))
        assert all(new['records'][i]==r for i,r in enumerate(old['records'])if old['kinds'][i]in ['NiMaterialProperty','NiTexturingProperty','NiSourceTexture','RootCollisionNode'])
        pillows=new_surfaces[len(old_surfaces):];mat=fabric_surfaces(sources/Path(model['source']).name,model.get('removeFabricComponent'))
        p=profiles['requiem/furniture/beds/'+model['record']+'.nif'];x,y,z,_,width,_=p['values'];sign=-1 if model['reverse']else 1
        expected=len(mat)*(2 if width>=cfg['doubleMinimumHalfWidth']else 1)
        assert len(pillows)==expected
        for texture,vertices,faces in pillows:
            mattress=min(mat,key=lambda m:abs(vertices[:,2].min()-m['high'][2]))
            assert vertices[:,2].min()<mattress['high'][2] and vertices[:,2].max()-mattress['high'][2]<12
            assert np.sign(vertices[:,0].mean())==sign
            source_v=next(surfaces(sources/'misc_com_pillow_01.nif',allow_untextured=True))[1][:,:3]
            np.testing.assert_allclose(np.ptp(vertices[:,:3],axis=0),np.ptp(source_v,axis=0)*[1,1,cfg['verticalScale']],atol=1e-4)
        geometry.append(dict(model=model['record'],pillows=len(pillows),sourceFrameAndCollisionPreserved=True))
        for sex in ['female','male']:
            name='docs/assets/run_baseline_robert_20261119/male_body.json'if sex=='male'else'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
            body=attach_head(json.loads((ROOT/name).read_text()),head_ref,'m'if sex=='male'else'f')
            rig=body['bones'];bind={n:np.array(b['world'])for n,b in rig.items()};fk=rig_fk(rig)
            head=body['meshes'][-1];skin=ContactSkin([head],bind);head_faces=np.array(head['faces'])
            for berth,mattress in enumerate(mat):
                selected=[(vertices,faces)for _,vertices,faces in pillows if abs(vertices[:,2].min()-mattress['high'][2]+cfg['mattressEmbed'])<1e-4]
                pillow_triangles=np.concatenate([vertices[faces]for vertices,faces in selected])
                surface=z if berth==0 else float(__import__('re').search(r'upperZ=([\d.-]+)',p['body'])[1])
                contact=float(p['body'].split(',')[7]) if berth==0 else 0
                offset=max(-80,min(80,round(-contact)))
                for side in ['south','north']:
                    for variant in ['','sleep2']:
                        group='requiembed'+side+variant+'lowpillow'+(('up'if offset>0 else'down')+str(abs(offset))if offset else'')
                        a,b,c=[keys[group+': '+s]for s in ['start','loop start','loop stop']]
                        minimum=1e9;rest=[]
                        for t in sorted(set(np.linspace(a,b,25).tolist()+np.linspace(b,c,17).tolist())):
                            w=fk({n:[at(n,k,t)for k in [0,1]]for n in ch});points=skin(w)
                            # Actual runtime north/south heading and unchanged
                            # per-reference direction; native actor origin is1u
                            # above the physical anchor on the ordinary rig.
                            flip=-1 if side=='south'else 1
                            points[:,:2]*=flip*sign
                            lane=max(0,width-50)*(1 if side=='north'else -1)*sign
                            points+=np.array([x,y+lane,surface+contact+1])
                            samples=np.concatenate([points,points[head_faces].mean(1),(points[head_faces[:,0]]+points[head_faces[:,1]])/2,(points[head_faces[:,1]]+points[head_faces[:,2]])/2,(points[head_faces[:,2]]+points[head_faces[:,0]])/2])
                            gap=clearance(samples,pillow_triangles)
                            if gap is not None:minimum=min(minimum,gap)
                            if t>=b:rest.append(gap)
                        row=dict(model=model['record'],sex=sex,berth=berth+1,group=group,minimumHeadGap=minimum,restHeadGaps=rest)
                        contacts.append(row)
                        assert minimum>=0,(row,'head enters actual pillow')
                        assert all(v is not None and v<4 for v in rest),(row,'head lacks pillow support')
    return dict(scope=__doc__,geometry=geometry,contacts=contacts,records=check_records(root,before,cfg))


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    for name in ['root','sources','before','assets','report']:p.add_argument('--'+name,type=Path,required=True)
    a=p.parse_args();result=audit(a.root,a.sources,a.before,a.assets);a.report.write_text(json.dumps(result,indent=2)+'\n')
    print('PASS',len(result['geometry']),'models,',len(result['contacts']),'real-pillow Robert contact cases, RU/EN record scope')
