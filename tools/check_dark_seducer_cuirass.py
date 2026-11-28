#!/usr/bin/env python3
"""Read-only, focused cuirass revision review against a saved armor baseline.

Run with Blender, for example:
  blender --background --factory-startup --python-exit-code 1 \
    --python tools/check_dark_seducer_cuirass.py -- \
    --study-dir docs/assets/dark_seducer/frame_fit_v21 \
    --profile tools/body_assets/dark_seducer_frame_fit_v21.json \
    --before-dir docs/assets/dark_seducer/frame_fit_v20 \
    --before-profile tools/body_assets/dark_seducer_frame_fit_v20.json

Only the selected review JSON is written. All five stored poses are compared for
exact protected geometry, weights, rig, materials and visibility. The changed
cuirass receives existing directional coverage, actual transverse contact and
physical-shell probes in T/A/cast; a declared lower ribcage extension also
requires Cuirass contact/shell/binding probes in stride and sit. Actual inner
steel gaps and raw Coons facets receive separate bounded checks. Existing
Head recipes are applied
in memory. No lower-armor contact suite, native delivery, continuous animation
or art-acceptance claim is made.

An explicit geometry.cuirass.foundationOnly=true profile uses the leather
foundation route: all five garment poses, whole-foundation Head probes,
independent original-torso skin transfer, one integral five-opening shell and
exact Hair preservation. Metal/Coons checks are explicitly inapplicable; the
default output is leather_foundation_fit_review.json, never a metal PASS.
An optional breastConformFit declaration additionally checks actual inner
leather clearance in every stored pose and identical rest-T witnesses before/after.
A molded front also compares its outer and lining surfaces in T and raised-arm poses.
"""
import argparse
from collections import Counter
import hashlib
import json
import re
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

sys.path.insert(0,str(Path(__file__).resolve().parent))
import armor_mesh_contacts as contacts
import check_dark_seducer_boot_revision as frozen
import check_dark_seducer_construction as construction
import check_dark_seducer_fit as fit
import check_dark_seducer_neck as neck
import verify_requiem_body_scene as scene_verifier


ROOT=Path(__file__).resolve().parents[1]
POSES=('t','a','cast','stride','sit')
FIT_POSES=('t','a','cast')
EXCLUDED_PREFIXES=('Cuirass','Pauldron','Hair /')


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def serial(value):
    if isinstance(value,(str,bool,int,float)) or value is None:
        return value
    if isinstance(value,dict):
        return {str(key):serial(item) for key,item in value.items()}
    if isinstance(value,(list,tuple)):
        return [serial(item) for item in value]
    if hasattr(value,'tolist'):
        return value.tolist()
    if hasattr(value,'to_list'):
        return value.to_list()
    try:
        return [serial(item) for item in value]
    except TypeError:
        return str(value)


def digest(value):
    return hashlib.sha256(json.dumps(serial(value),sort_keys=True,separators=(',',':')).encode()).hexdigest()


def differences(before,after,prefix=''):
    if isinstance(before,dict) and isinstance(after,dict):
        result=[]
        for key in sorted(before.keys()|after.keys()):
            path=prefix+'.'+key if prefix else key
            if key not in before or key not in after:
                result.append(path)
            else:
                result.extend(differences(before[key],after[key],path))
        return result
    return [] if before==after else [prefix]


def profile_scope(before,after):
    changed=differences(before,after)
    presentation=('id','revision','status','review','lockedFeatures','scope','conceptTarget')
    foundation=scene_verifier.foundation_only(after)
    declared=scene_verifier.foundation_materials(after) if foundation else {key:after['geometry']['cuirass'].get(key) for key in ('steelMaterial','edgeMaterial')}
    baseline_declared=before['geometry']['cuirass']
    baseline_owned={baseline_declared.get(key) for key in ('steelMaterial','edgeMaterial')}
    if baseline_declared.get('foundationOnly'):baseline_owned.update(scene_verifier.foundation_materials(before).values())
    variants={key:name for key,name in declared.items()
        if isinstance(name,str) and name in after['materials']
        and (name not in before['materials'] or name in baseline_owned)}
    variant_origins={key:'baseline cuirass-owned variant' if name in before['materials'] else 'new cuirass-owned variant'
        for key,name in variants.items()}
    inactive_owned={after['geometry']['cuirass'].get(key) for key in ('steelMaterial','edgeMaterial')} & baseline_owned if foundation else set()
    material_prefixes=tuple(prefix+name for name in set(variants.values())|{name for name in inactive_owned if isinstance(name,str)} for prefix in ('materials.','surfaceDetails.'))
    try:
        abdomen_policy=scene_verifier.armor_abdomen_probe_policy(after,before)
    except (AssertionError,KeyError,TypeError,ValueError) as error:
        abdomen_policy=dict(status='FAIL',reason=str(error))
    roi_authorized=abdomen_policy['status'].startswith('PASS') and abdomen_policy.get('declaredLowerExtension',False)
    allowed=lambda path:(path=='geometry.cuirass' or path.startswith('geometry.cuirass.')
        or (foundation and path in ('authoringStage','foundationConcept','foundationConceptSha256'))
        or path=='geometry.shoulders.enabled'
        or (path=='fitChecks.abdomenROI.z' and roi_authorized)
        or any(path==name or path.startswith(name+'.') for name in material_prefixes)
        or any(path==name or path.startswith(name+'.') for name in presentation))
    unexpected=[path for path in changed if not allowed(path)]
    no_shoulders=after['geometry']['shoulders'].get('enabled') is False
    distinct_variants=len(set(variants.values()))==len(variants)
    owner_models={'material':'pebbled_leather_v1','stitchMaterial':None,'hardwareMaterial':'brushed_metal_v1'}
    models={key:dict(actual=after.get('surfaceDetails',{}).get(name,{}).get('surfaceModel'),
        expected=owner_models[key] if foundation else before.get('surfaceDetails',{}).get('Metal' if key=='steelMaterial' else 'Edge',{}).get('surfaceModel'))
        for key,name in variants.items()}
    shared_owner=all(row['actual']==row['expected'] and (foundation or row['expected']=='brushed_metal_v1') for row in models.values())
    return dict(status='PASS' if no_shoulders and distinct_variants and shared_owner and abdomen_policy['status'].startswith('PASS') and not unexpected else 'FAIL',
        changedPaths=changed,unexpectedPaths=unexpected,shouldersExplicitlyDisabled=no_shoulders,
        authoringStage='leather_foundation' if foundation else 'metal_cuirass',
        declaredCuirassMaterialVariants=variants,materialVariantOrigins=variant_origins,
        distinctDeclaredVariants=distinct_variants,
        declaredVariantSurfaceOwners=models,existingBrushedMaterialOwnerRetained=shared_owner if not foundation else None,
        allowedSharedMaterialOwnersRetained=shared_owner,
        authorizedAbdomenCoverageChange=abdomen_policy,
        protected='BODY/head/Hair/lower armor, all non-cuirass materials/surface details, numerical fit/construction thresholds and input references remain exact; only the explicitly declared user-authorized abdomen opening upper boundary may change. Review metadata, cuirass geometry and declared cuirass-only steel/edge variants may change; existing Metal/Edge are never cuirass-owned variants.')


def rna_values(item,exclude=()):
    result={}
    for prop in item.bl_rna.properties:
        key=prop.identifier
        if key=='rna_type' or key in exclude or prop.is_readonly or prop.type not in ('BOOLEAN','INT','FLOAT','STRING','ENUM'):
            continue
        try:
            result[key]=serial(getattr(item,key))
        except (AttributeError,TypeError,ValueError):
            continue
    return result


def material_state(material):
    result=dict(name=material.name,properties=rna_values(material,('name','name_full','is_updated','is_updated_data')),
        custom={key:serial(material[key]) for key in sorted(material.keys()) if key!='_RNA_UI'})
    if material.use_nodes:
        nodes=[]
        for node in material.node_tree.nodes:
            row=dict(name=node.name,type=node.bl_idname,
                properties=rna_values(node,('location','width','height','dimensions','select','show_options','show_preview','show_texture')),
                inputs=[dict(identifier=socket.identifier,value=serial(socket.default_value))
                    for socket in node.inputs if hasattr(socket,'default_value')])
            if hasattr(node,'color_ramp'):
                ramp=node.color_ramp
                row['colorRamp']=dict(properties=rna_values(ramp),elements=[dict(position=e.position,color=list(e.color)) for e in ramp.elements])
            for name in ('mapping','texture_mapping','color_mapping'):
                if hasattr(node,name):row[name]=rna_values(getattr(node,name))
            image=getattr(node,'image',None)
            if image:
                row['image']=dict(name=image.name,filepath=image.filepath,source=image.source,
                    colorspace=image.colorspace_settings.name,
                    packedSha256=hashlib.sha256(bytes(image.packed_file.data)).hexdigest() if image.packed_file else None)
            nodes.append(row)
        result['nodes']=sorted(nodes,key=lambda row:row['name'])
        result['links']=sorted((link.from_node.name,link.from_socket.identifier,link.to_node.name,link.to_socket.identifier)
            for link in material.node_tree.links)
    return result


def material_snapshot():
    """Record actual assigned slots/indices and shader values, not just config."""
    groups={};materials={}
    for name in ('Body reference','Proxy head','Armor'):
        rows={}
        for obj in bpy.data.collections[name].all_objects:
            if obj.type not in frozen.SURFACE_TYPES:
                continue
            slots=[]
            for slot in obj.material_slots:
                material=slot.material
                slots.append(dict(name=material.name if material else None,link=slot.link))
                if material and material.name not in materials:
                    materials[material.name]=digest(material_state(material))
            indices=[poly.material_index for poly in obj.data.polygons] if obj.type=='MESH' else [spline.material_index for spline in obj.data.splines]
            rows[obj.name]=dict(slots=slots,assignmentSha256=digest(indices),
                materialSha256={row['name']:materials[row['name']] for row in slots if row['name']})
        groups[name]=rows
    return groups


def compare_materials(before,after,excluded=()):
    old={name:row for name,row in before.items() if not name.startswith(excluded)}
    new={name:row for name,row in after.items() if not name.startswith(excluded)}
    different=[name for name in old.keys()&new.keys() if old[name]!=new[name]]
    return dict(status='PASS' if old==new else 'FAIL',comparedObjects=len(old.keys()&new.keys()),
        missingObjects=sorted(old.keys()-new.keys()),addedObjects=sorted(new.keys()-old.keys()),changedObjects=sorted(different))


def hair_refit(before,after):
    old={name:row for name,row in before.items() if name.startswith('Hair /')}
    new={name:row for name,row in after.items() if name.startswith('Hair /')}
    rows=[]
    for name in sorted(old.keys()&new.keys()):
        a,b=old[name],new[name]
        unchanged={key:a[key]==b[key] for key in ('topologySha256','shadingSha256','uvSha256','bindingSha256')}
        delta=frozen.maximum_error(a['vertices'],b['vertices'])
        rows.append(dict(object=name,status='PASS dependent refit only' if delta is not None and all(unchanged.values()) else 'FAIL',
            maximumDependentCoordinateChangeNative=delta,unchanged=unchanged))
    passed=old.keys()==new.keys() and bool(rows) and all(row['status'].startswith('PASS') for row in rows)
    return dict(status='PASS dependent obstacle refit' if passed else 'FAIL',objects=rows,
        missingObjects=sorted(old.keys()-new.keys()),addedObjects=sorted(new.keys()-old.keys()),
        scope='Only vertex placement/normals may follow the existing obstacle fitter after Cuirass/Pauldron changes. Hair profile, topology, UVs, complete bindings, material assignment and shader stay frozen. This does not certify hair contact.')


def compare_scene(path,before_path,profile=None):
    before=frozen.snapshot(before_path);old_material=material_snapshot()
    after=frozen.snapshot(path);new_material=material_snapshot()
    groups={key:frozen.compare_surfaces(before['groups'][key],after['groups'][key],0.) for key in ('body','head')}
    groups['allOtherArmor']=frozen.compare_surfaces(
        {name:row for name,row in before['groups']['armor'].items() if not name.startswith(EXCLUDED_PREFIXES)},
        {name:row for name,row in after['groups']['armor'].items() if not name.startswith(EXCLUDED_PREFIXES)},0.)
    groups['rig']=frozen.compare_rigs(before['rigs'],after['rigs'],0.)
    groups['dependentHairRefit']=hair_refit(before['groups']['armor'],after['groups']['armor'])
    if profile is not None and scene_verifier.foundation_only(profile):
        groups['exactFoundationHair']=frozen.compare_surfaces(
            {name:row for name,row in before['groups']['armor'].items() if name.startswith('Hair /')},
            {name:row for name,row in after['groups']['armor'].items() if name.startswith('Hair /')},0.)
    groups['materials']={key:compare_materials(old_material[key],new_material[key],
        ('Cuirass','Pauldron') if key=='Armor' else ()) for key in old_material}
    groups['materials']['status']='PASS' if all(row['status']=='PASS' for row in groups['materials'].values() if isinstance(row,dict)) else 'FAIL'
    cuirass={name:row for name,row in after['groups']['armor'].items() if name.startswith('Cuirass')}
    shoulders=[name for name in after['groups']['armor'] if name.startswith('Pauldron')]
    finite={key:dict(objects=len(rows),vertices=sum(row['evaluatedVertices'] for row in rows.values()),
        nonfiniteVertices=sum(int(np.count_nonzero(~np.isfinite(row['vertices']).all(axis=1))) for row in rows.values()),
        nonfiniteShadingNormals=sum(int(np.count_nonzero(~np.isfinite(row['normals']).all(axis=1))) for row in rows.values()),
        nonfiniteGeometricNormals=sum(int(np.count_nonzero(~np.isfinite(row['faceNormals']).all(axis=1))) for row in rows.values()))
        for key,rows in after['groups'].items()}
    groups['finite']=dict(status='PASS' if all(row['nonfiniteVertices']==row['nonfiniteShadingNormals']==row['nonfiniteGeometricNormals']==0 for row in finite.values()) else 'FAIL',groups=finite)
    groups['assembly']=dict(status='PASS' if cuirass and not shoulders else 'FAIL',cuirassObjects=len(cuirass),pauldronObjects=shoulders)
    return dict(scene=str(path),sha256=after['sha256'],baselineScene=str(before_path),baselineSha256=before['sha256'],
        status='PASS' if all(row['status'].startswith('PASS') for row in groups.values()) else 'FAIL',checks=groups)


def collect():
    graph=bpy.context.evaluated_depsgraph_get()
    source=[fit.evaluated_surface(obj,graph) for obj in bpy.data.collections['Body reference'].all_objects if obj.type=='MESH']
    armor=[fit.evaluated_surface(obj,graph) for obj in bpy.data.collections['Armor'].all_objects if obj.type in frozen.SURFACE_TYPES and not obj.hide_render]
    head=[fit.evaluated_surface(obj,graph) for obj in bpy.data.collections['Proxy head'].all_objects
        if obj.type=='MESH' and obj.name==neck.HEAD_NAME]
    assert len(head)==1,'Missing actual retained head surface'
    cuirass=[row for row in armor if row['name'].startswith('Cuirass')]
    assert cuirass and not any(row['name'].startswith('Pauldron') for row in armor)
    skin=[row for row in source if row['sourcePart'] not in fit.UNDERWEAR]
    assert skin and all(np.isfinite(row['vertices']).all() for row in source+armor+head)
    return source,skin,armor,head,cuirass


def coverage(source,skin,armor,cuirass,settings):
    chest=next(row for row in source if row['sourcePart']=='Tri Chest 0')
    grid=fit.bary_grid(settings['sampleGridDenominator'])
    fronts,backs=fit.SurfaceRays(skin,1),fit.SurfaceRays(skin,-1)
    opening=[row for row in armor if not row['name'].startswith('Hair /')]
    return dict(
        chestCoverage=fit.opening_review(chest,fronts,fit.SurfaceRays(cuirass,1),grid,settings['chestROI'],True,True,settings),
        openBack=fit.opening_review(chest,backs,fit.SurfaceRays(opening,-1),grid,settings['backROI'],False,False,settings),
        openAbdomen=fit.opening_review(chest,fronts,fit.SurfaceRays(opening,1),grid,settings['abdomenROI'],True,False,settings))


def contact_summary(items,maximum):
    pairs=Counter((row['aObject'],row['bObject']) for row in items)
    return dict(crossingTrianglePairs=len(items),objectPairs=[dict(a=a,b=b,count=count) for (a,b),count in pairs.most_common()],
        maximumSegmentLengthNative=max((row['segmentLengthNative'] for row in items),default=0.),examples=items[:maximum])


def contact_review(cuirass,skin,head,profile):
    settings=profile['fitChecks'];epsilon=profile['constructionChecks']['crossingEpsilonNative']
    armor_pack=contacts.pack(cuirass)
    rows={}
    for label,target in (('body',skin),('head',head)):
        hits,candidates,tangencies=contacts.intersections(armor_pack,contacts.pack(target),epsilon)
        visible=[];internal=[]
        if label=='body' and hits:
            construction.FIT_SETTINGS=settings;construction.BODY_RAY_PAD=settings['rayPadNative']
            rays=fit.SurfaceRays(skin)
            for hit in hits:
                (visible if construction.visibility(rays,hit['midpointNative']) else internal).append(hit)
        else:
            visible=hits
        rows[label]=dict(status='PASS no visible transverse crossing' if not visible else 'FAIL',
            raw=contact_summary(hits,settings['maxExamples']),visible=contact_summary(visible,settings['maxExamples']),
            internalOrOccluded=contact_summary(internal,settings['maxExamples']),
            bvhCandidates=candidates,nontransverseOrTangentCandidates=tangencies)
    return dict(status='PASS bounded transverse contact probes' if all(row['status'].startswith('PASS') for row in rows.values()) else 'FAIL',
        crossingEpsilonNative=epsilon,targets=rows,
        scope='Shared actual triangle intersection routine; all raw proper crossings retained. BODY-cap/internal crossings are excluded only by the existing six-cardinal visible-skin witness. Tangencies, containment without transverse crossing and swept motion are not certified.')


def shell_review(cuirass,profile):
    construction.SETTINGS=profile['constructionChecks']
    rows=[];bad=[];sheets=[]
    for row in cuirass:
        obj=bpy.data.objects[row['name']]
        closure=construction.closed([row])
        spacing=profile['constructionChecks']['topologyWeldToleranceNative']
        _,inverse=np.unique(np.rint(row['vertices']/spacing),axis=0,return_inverse=True)
        faces=inverse[row['faces']]
        faces=faces[np.all(np.diff(np.sort(faces,axis=1),axis=1)!=0,axis=1)]
        oriented=Counter()
        for face in faces:
            for a,b in zip(face,np.roll(face,-1)):
                oriented[tuple(sorted((int(a),int(b))))]+=1 if a<b else -1
        inconsistent=sum(value!=0 for value in oriented.values())
        volume=float(np.einsum('ij,ij->i',row['triangles'][:,0],np.cross(row['triangles'][:,1],row['triangles'][:,2])).sum()/6)
        required=obj.type=='MESH' and any(mod.type=='SOLIDIFY' for mod in obj.modifiers)
        valid=bool(len(row['faces'])) and np.isfinite(row['vertices']).all() and bool((row['areas']*2>1e-10).all())
        passed=valid and (not required or (closure['status']=='PASS' and inconsistent==0 and volume>0))
        item=dict(object=obj.name,status='PASS' if passed else 'FAIL',type=obj.type,
            requiredPhysicalShell=required,closure=closure,inconsistentDirectedEdges=inconsistent,
            signedVolumeNativeCubed=volume,minimumDoubleTriangleAreaNative=float(row['areas'].min()*2),
            finiteNondegenerate=bool(valid))
        rows.append(item)
        if not passed:bad.append(obj.name)
        if not required and closure['status']!='PASS':sheets.append(obj.name)
    return dict(status='PASS bounded physical-shell readback' if not bad else 'FAIL',objects=rows,
        nonShellOpenSurfaces=sheets,
        scope='Actual evaluated SOLIDIFY shells must close with consistent oriented edges and positive signed volume at the existing coordinate-weld spacing. Unthickened strap sheets and unfilled cord ends are listed explicitly; they are not declared closed solids.')


def raw_leaf_mesh_review(obj,vertices_override=None):
    """Inspect actual premodifier facets; never fix winding in this reader."""
    mesh=obj.data;mesh.calc_loop_triangles()
    vertices=np.asarray([obj.matrix_world@vertex.co for vertex in mesh.vertices],dtype=float)/fit.S \
        if vertices_override is None else np.asarray(vertices_override,dtype=float)
    assert len(vertices)==len(mesh.vertices),'Facet review requires actual matching mesh topology'
    faces=np.asarray([tuple(face.vertices) for face in mesh.loop_triangles],dtype=int)
    triangles=vertices[faces]
    cross=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0])
    area=np.linalg.norm(cross,axis=1)
    normals=np.divide(cross,area[:,None],out=np.zeros_like(cross),where=area[:,None]>0)
    edges={}
    for index,face in enumerate(faces):
        for a,b in zip(face,np.roll(face,-1)):
            edges.setdefault(tuple(sorted((int(a),int(b)))),[]).append((index,1 if a<b else -1))
    winding=[];opposite=[];dots=[]
    for edge,uses in edges.items():
        if len(uses)==2:
            a,b=uses;dot=float(normals[a[0]]@normals[b[0]]);dots.append(dot)
            if a[1]==b[1]:winding.append(dict(edge=edge,faces=[a[0],b[0]]))
            if dot<-.2:opposite.append(dict(edge=edge,faces=[a[0],b[0]],normalDot=dot))
    degenerates=np.flatnonzero(~np.isfinite(area)|(area<=1e-10))
    nonmanifold=sum(len(uses)>2 for uses in edges.values())
    passed=np.isfinite(vertices).all() and not len(degenerates) and not winding and not opposite and not nonmanifold
    return dict(object=obj.name,status='PASS raw Coons facets' if passed else 'FAIL raw Coons facets',
        rawVertices=len(vertices),rawTriangles=len(faces),minimumDoubleTriangleAreaNative=float(area.min()),
        degenerateFaces=int(len(degenerates)),sharedEdgeWindingErrors=len(winding),nonManifoldEdges=nonmanifold,
        oppositeAdjacentNormalPairs=len(opposite),minimumAdjacentNormalDot=min(dots,default=None),
        oppositeNormalDotThreshold=-.2,positiveAreaEpsilonNative=1e-10,
        examples=dict(degenerateFaces=degenerates[:20].tolist(),winding=winding[:20],oppositeNormals=opposite[:20]))


def raw_coons_review(profile):
    if scene_verifier.foundation_only(profile):return dict(status='NOT APPLICABLE / explicit leather foundation stage; no formed metal leaves')
    panels=profile['geometry']['cuirass'].get('formedLeafPanels',[])
    declared={index for index,panel in enumerate(panels) if panel.get('coonsPatch')}
    expected={f'Cuirass / formed leaf {side} {index}' for index in declared
        for side in ((-1,1) if panels[index].get('mirrored',True) else (1,))}
    objects=[]
    for obj in bpy.data.collections['Armor'].all_objects:
        match=re.fullmatch(r'Cuirass / formed leaf (-?1) (\d+)',obj.name)
        if obj.type=='MESH' and match and int(match.group(2)) in declared:
            objects.append(raw_leaf_mesh_review(obj))
    missing=sorted(expected-{row['object'] for row in objects})
    unexpected=sorted({row['object'] for row in objects}-expected)
    passed=not missing and not unexpected and all(row['status'].startswith('PASS') for row in objects)
    return dict(status=('PASS raw Coons facets' if passed else 'FAIL raw Coons facets') if declared else 'NOT APPLICABLE / no Coons leaf declared',
        objects=objects,missingDeclaredObjects=missing,unexpectedDeclaredObjects=unexpected,
        scope='Only declared Coons formed-leaf raw premodifier native/world triangles; zero degenerates, shared-edge winding errors and adjacent-normal dots below -0.2. Evaluated closure alone cannot certify this surface chart.')


def raw_coons_negative_control(profile,fixture):
    if scene_verifier.foundation_only(profile):return dict(status='NOT APPLICABLE / explicit leather foundation stage; metal fixture not used')
    if not any(panel.get('coonsPatch') for panel in profile['geometry']['cuirass'].get('formedLeafPanels',[])):
        return dict(status='NOT APPLICABLE / no Coons leaf declared')
    assert fixture.is_file(),'Missing retained rejected raw-leaf fixture'
    current=Path(bpy.data.filepath);before=sha(fixture)
    try:
        bpy.ops.wm.open_mainfile(filepath=str(fixture))
        review=raw_coons_review(profile)
        bad=[row for row in review['objects'] if row['sharedEdgeWindingErrors'] or row['oppositeAdjacentNormalPairs'] or row['degenerateFaces']]
        return dict(status='PASS rejected real folded-leaf negative control' if bad else 'FAIL negative fixture was not rejected',
            fixture=str(fixture),fixtureSha256=before,review=review,inputFileUnchanged=sha(fixture)==before)
    finally:
        bpy.ops.wm.open_mainfile(filepath=str(current))


def actual_hem_at_angle(obj,theta):
    """Intersect raw main-plate boundary edges with an actual radial plane."""
    vertices=np.asarray([obj.matrix_world@vertex.co for vertex in obj.data.vertices])/fit.S
    incidence=Counter(tuple(sorted((int(a),int(b)))) for face in obj.data.polygons
        for a,b in zip(face.vertices,(*face.vertices[1:],face.vertices[0])))
    direction=np.array([np.sin(theta),np.cos(theta),0.]);normal=np.array([direction[1],-direction[0],0.])
    points=[]
    for (a,b),count in incidence.items():
        if count!=1:continue
        first,second=vertices[a],vertices[b]
        da=float((first-np.array([0.,1.,0.]))@normal);db=float((second-np.array([0.,1.,0.]))@normal)
        candidates=[]
        if abs(da)<1e-12:candidates.append(first)
        if abs(db)<1e-12:candidates.append(second)
        if da*db<0:candidates.append(first+(second-first)*(da/(da-db)))
        points.extend(point for point in candidates if (point-np.array([0.,1.,point[2]]))@direction>0)
    return min((float(point[2]) for point in points),default=None)


def lower_torso_gap_review(source,cuirass,profile):
    if scene_verifier.foundation_only(profile):return dict(status='NOT APPLICABLE / explicit leather foundation stage; no inner-steel gap acceptance')
    config=profile['geometry']['cuirass'].get('lowerTorsoFit')
    if not config:return dict(status='NOT APPLICABLE / no lowerTorsoFit declaration')
    scene_verifier.armor_abdomen_probe_policy(profile)
    maximum=float(config['maximumInnerGapNative']);assert 0<maximum<=.7,'Do not relax the declared lower-cuirass fit target'
    body=[row for row in source if row['sourcePart'] in ('Tri Chest 0','Tri Groin 0')]
    steel={profile['geometry']['cuirass'].get('steelMaterial','Metal'),'Metal'}
    metal=[row for row in cuirass if bpy.data.objects[row['name']].type=='MESH'
        and set(row['materials'])&steel and any(mod.type=='SOLIDIFY' for mod in bpy.data.objects[row['name']].modifiers)]
    main=bpy.data.objects['Cuirass / continuous closed front']
    solids=[abs(mod.thickness)/fit.S for mod in main.modifiers if mod.type=='SOLIDIFY']
    bevels=[abs(mod.width)/fit.S for mod in main.modifiers if mod.type=='BEVEL']
    margin=max(solids,default=0.)/2+max(bevels,default=0.)
    body_rays=fit.SurfaceRays(body,strict_on_miss=True)
    metal_rays=fit.SurfaceRays(metal,materials=steel,strict_on_miss=True)
    by_name={row['name']:row for row in metal};rows=[];skipped=[]
    angles=config['gapProbeAnglesDegrees'];assert angles and 0 in angles and max(angles)>=60
    for degrees in sorted({side*float(a) for a in angles for side in (-1,1)}):
        theta=np.radians(degrees);direction=np.array([np.sin(theta),np.cos(theta),0.])
        hem=actual_hem_at_angle(main,theta)
        for z in config['gapProbeZ']:
            row=dict(angleDegrees=degrees,zNative=float(z),actualRawHemZNative=hem,physicalWallMarginNative=margin)
            if hem is not None and z<hem+margin:
                skipped.append(dict(**row,reason='Below actual local hem plus measured half-wall/bevel margin'));continue
            origin=np.array([0.,1.,float(z)]);pad=profile['fitChecks']['rayPadNative']
            skin_hit=body_rays.hit(origin+direction*pad,-direction);metal_hit=metal_rays.hit(origin,direction)
            gap=None;dot=None;hit_material=None
            if skin_hit and metal_hit:
                body_radius=float((np.asarray(skin_hit['point'])-origin)@direction)
                metal_radius=float((np.asarray(metal_hit['point'])-origin)@direction)
                gap=metal_radius-body_radius
                dot=float(by_name[metal_hit['object']]['normals'][metal_hit['evaluatedTriangle']]@direction)
                hit_material=by_name[metal_hit['object']]['materials'][metal_hit['evaluatedTriangle']]
            passed=hem is not None and gap is not None and 0<=gap<=maximum and hit_material in steel and dot<-profile['fitChecks']['minimumNormalAxisDot']
            rows.append(dict(**row,status='PASS' if passed else 'FAIL',innerMetalGapNative=gap,
                innerMetalNormalRadialDot=dot,actualInnerMetalMaterial=hit_material,bodyHit=skin_hit,innerMetalHit=metal_hit))
    direction_counts=Counter(row['angleDegrees'] for row in rows)
    requested_directions=sorted({side*float(a) for a in angles for side in (-1,1)})
    all_directions=all(direction_counts[angle]>0 for angle in requested_directions)
    zs=config['gapProbeZ']
    window_covered=bool(zs) and min(zs)<=96 and 101 in zs and all(95<=z<=101 for z in zs)
    passed=bool(rows) and all_directions and window_covered and all(row['status']=='PASS' for row in rows)
    return dict(status='PASS actual lower inner-metal fit probes' if passed else 'FAIL actual lower inner-metal fit probes',
        maximumPermittedInnerGapNative=maximum,measuredProbes=len(rows),skippedBelowActualHem=len(skipped),
        measuredProbesPerDeclaredDirection={str(angle):direction_counts[angle] for angle in requested_directions},
        everyDeclaredDirectionMeasured=all_directions,declaredProbeWindowCoversLowerSectionThrough101=window_covered,
        minimumInnerGapNative=min((row['innerMetalGapNative'] for row in rows if row['innerMetalGapNative'] is not None),default=None),
        maximumInnerGapNative=max((row['innerMetalGapNative'] for row in rows if row['innerMetalGapNative'] is not None),default=None),
        probes=rows,skipped=skipped,bodyRayFallback=body_rays.strict_receipt,metalRayFallback=metal_rays.strict_receipt,
        scope='Rest-T actual evaluated Chest0/Groin0 outer BODY and first physical solidified steel face from inside; inward geometric normal required. No declared fit radius or raw/evaluated paired index acts as the oracle. Only measured local hem/wall exclusions are allowed.')


def breast_conform_gap_review(source,skin,cuirass,profile,config=None):
    """Measure physical entry/exit faces, never relabel outer coverage as fit."""
    if config is None:
        config=profile['geometry']['cuirass'].get('leatherFoundation',{}).get('breastConformFit')
    if not scene_verifier.foundation_only(profile) or not config:
        return dict(status='NOT APPLICABLE / no explicit leather breastConformFit declaration')
    maximum=float(config['maximumInnerFrontGapNative'])
    assert 0<maximum<=.5,'Do not relax the declared breast-conforming inner front-gap target'
    settings=profile['fitChecks'];roi=config['probeROI'];split=float(roi['splitSternumAbsX'])
    assert 0<split<roi['maxAbsX']
    chest=next(row for row in source if row['sourcePart']=='Tri Chest 0')
    main=[row for row in cuirass if row['name']==scene_verifier.FOUNDATION_MAIN]
    assert len(main)==1,'Require the actual integral physical leather shell'
    main=main[0];obj=bpy.data.objects[main['name']]
    assert any(mod.type=='SOLIDIFY' and mod.show_viewport for mod in obj.modifiers),'Require evaluated leather thickness'
    material=scene_verifier.foundation_materials(profile)['material']
    shell_rays=fit.SurfaceRays([main],materials={material},strict_on_miss=True)
    skin_rays=fit.SurfaceRays(skin,1,strict_on_miss=True)
    pad=settings['rayPadNative'];step=settings['rayEpsilonNative'];axis=settings['minimumNormalAxisDot']
    direction=np.array([0.,-1.,0.]);offset=np.array([0.,pad,0.])
    selected=[];rows=[];hidden=0
    for point,receipt in fit.samples(chest,fit.bary_grid(settings['sampleGridDenominator'])):
        if not fit.in_roi(point,roi):continue
        if receipt['kind']=='triangleInterior' and chest['normals'][receipt['evaluatedTriangle']][1]<axis:continue
        selected.append(dict(**receipt,pointNative=point.tolist()))
        origin=point+offset;body_hit=skin_rays.hit(origin,direction)
        if body_hit is None or abs(body_hit['distance']-pad)>settings['visibilityDepthToleranceNative']:
            hidden+=1;continue
        region='left' if point[0]<-split else 'right' if point[0]>split else 'sternum'
        outer=shell_rays.hit(origin,direction);inner=None;outer_dot=None;inner_dot=None
        if outer is not None:
            outer_dot=float(main['normals'][outer['evaluatedTriangle']][1])
            inner=shell_rays.hit(np.asarray(outer['point'])+direction*step,direction)
            if inner is not None:inner_dot=float(main['normals'][inner['evaluatedTriangle']][1])
        second_gap=None if inner is None else float(inner['point'][1]-point[1])
        pair=bool(outer is not None and inner is not None and outer_dot>axis and inner_dot<-axis
            and outer['point'][1]>inner['point'][1])
        signed_gap=second_gap if pair else None
        if outer is None or inner is None:state='missing'
        elif not pair:state='ambiguous'
        elif signed_gap<0:state='behind'
        elif signed_gap>maximum:state='aboveMaximum'
        else:state='withinMaximum'
        nearest_point,nearest_normal,nearest_index,nearest_distance=shell_rays.bvh.find_nearest(Vector(point))
        nearest=None if nearest_index is None else dict(distanceNative=float(nearest_distance),
            pointNative=list(nearest_point),normalY=float(nearest_normal[1]),**shell_rays.receipts[nearest_index])
        rows.append(dict(**receipt,pointNative=point.tolist(),region=region,status='PASS' if state=='withinMaximum' else 'FAIL',
            classification=state,innerFrontGapNative=signed_gap,outerFrontGapNative=None if outer is None else float(outer['point'][1]-point[1]),
            unclassifiedSecondHitFrontGapNative=second_gap if not pair else None,
            outerNormalY=outer_dot,innerNormalY=inner_dot,outerEntryHit=outer,innerExitHit=inner,
            nearestPhysicalShell=nearest))
    def summarize(items):
        gaps=[row['innerFrontGapNative'] for row in items if row['innerFrontGapNative'] is not None]
        distances=[row['nearestPhysicalShell']['distanceNative'] for row in items if row['nearestPhysicalShell'] is not None]
        counts=Counter(row['classification'] for row in items)
        return dict(witnesses=len(items),nodes=sum(row['kind']=='node' for row in items),
            triangleInteriors=sum(row['kind']=='triangleInterior' for row in items),
            classifications={name:counts[name] for name in ('withinMaximum','missing','ambiguous','behind','aboveMaximum')},
            innerFrontGapNative=dict(minimum=min(gaps,default=None),median=float(np.median(gaps)) if gaps else None,
                percentile95=float(np.percentile(gaps,95)) if gaps else None,maximum=max(gaps,default=None)),
            nearestPhysicalShellDistanceNative=dict(minimum=min(distances,default=None),
                median=float(np.median(distances)) if distances else None,maximum=max(distances,default=None)))
    groups={name:summarize([row for row in rows if row['region']==name]) for name in ('left','sternum','right')}
    passed=bool(rows) and all(group['nodes'] and group['triangleInteriors'] for group in groups.values()) \
        and all(row['status']=='PASS' for row in rows)
    return dict(status='PASS actual inner-leather breast fit' if passed else 'FAIL actual inner-leather breast fit',
        roi=roi,maximumPermittedInnerFrontGapNative=maximum,selectedWitnesses=len(selected),hiddenOrInteriorWitnesses=hidden,
        selectedWitnessSha256=digest(selected),visibleWitnessSha256=digest([{key:row[key] for key in
            ('object','kind','pointNative','region','vertex' if row['kind']=='node' else 'evaluatedTriangle',
             *(() if row['kind']=='node' else ('barycentric',)))} for row in rows]),
        summary=summarize(rows),regions=groups,probes=rows,skinRayFallback=skin_rays.strict_receipt,
        leatherRayFallback=shell_rays.strict_receipt,
        scope='Actual evaluated-pose Chest0 nodes/interiors in the declared world-axis ROI, at unchanged density, normal filter and visible-skin tolerance. Actual main-shell front entry must be outward, its next exit inward. Only verified entry/exit pairs enter signed inner +Y gap statistics; raw ambiguous second hits, missing and behind cases remain explicit failures. No clamping or seam/decor substitution. Nearest physical-shell distance is diagnostic only and may hit outer/rim faces; it is not an inner or normal-gap acceptance measure.')


def breast_conform_comparison(study,before_dir,profile,baseline):
    config=profile['geometry']['cuirass'].get('leatherFoundation',{}).get('breastConformFit')
    if not config:return dict(status='NOT APPLICABLE / no explicit leather breastConformFit declaration')
    reviews=[];raw_sheets=[]
    for directory,settings in ((before_dir,baseline),(study,profile)):
        bpy.ops.wm.open_mainfile(filepath=str(directory/'armor_t_pose.blend'));bpy.context.view_layer.update()
        source,skin,armor,head,cuirass=collect()
        reviews.append(breast_conform_gap_review(source,skin,cuirass,settings,config=config))
        raw=raw_leaf_mesh_review(bpy.data.objects[scene_verifier.FOUNDATION_MAIN])
        raw['status']='PASS raw leather-foundation facets' if raw['status'].startswith('PASS') else 'FAIL raw leather-foundation facets'
        raw['scope']='Actual main premodifier native/world triangles only; existing area1e-10 and adjacent-normal−0.2 predicates. No seam, decoration or solidify wall faces.'
        raw_sheets.append(raw)
    before,after=reviews
    same=all(before[key]==after[key] for key in ('selectedWitnessSha256','visibleWitnessSha256'))
    deltas=[]
    if same:
        for old,new in zip(before['probes'],after['probes']):
            if old['innerFrontGapNative'] is not None and new['innerFrontGapNative'] is not None:
                deltas.append(dict(region=new['region'],changeNative=new['innerFrontGapNative']-old['innerFrontGapNative']))
    def delta_summary(rows):
        values=[row['changeNative'] for row in rows]
        return dict(pairedVerifiedWitnesses=len(values),minimumChangeNative=min(values,default=None),
            medianChangeNative=float(np.median(values)) if values else None,maximumChangeNative=max(values,default=None),
            maximumAbsoluteChangeNative=max((abs(value) for value in values),default=None))
    return dict(status='PASS identical-body-witness breast-fit comparison' if same and after['status'].startswith('PASS')
        and raw_sheets[1]['status'].startswith('PASS') else 'FAIL breast-fit comparison',
        sameSelectedAndVisibleBodyWitnesses=same,baseline=before,current=after,
        innerFrontGapDeltaDiagnostic=dict(overall=delta_summary(deltas),
            regions={name:delta_summary([row for row in deltas if row['region']==name]) for name in ('left','sternum','right')},
            scope='Signed current minus baseline inner +Y gaps on identical verified BODY witnesses only; no new preservation or art-acceptance threshold.'),
        rawLeatherFacets=dict(status=raw_sheets[1]['status'],baseline=raw_sheets[0],current=raw_sheets[1]),
        scope='The current declared ROI/target is applied unchanged to both actual rest-T scenes; historical baseline failure remains a measured comparison, not a retroactive regression gate.')


def molded_front_sections(main, chest, profile):
    """Measure the outer face and the lining with independent front rays."""
    rays = fit.SurfaceRays([main], strict_on_miss=True)
    body_rays = fit.SurfaceRays([chest], strict_on_miss=True)
    epsilon = profile['fitChecks']['rayEpsilonNative']
    axis = profile['fitChecks']['minimumNormalAxisDot']
    direction = np.array([0., -1., 0.])
    front_y = max(main['vertices'][:, 1].max(), chest['vertices'][:, 1].max()) + 1.
    sections = []
    failures = []
    thicknesses = []
    clearances = []
    # Fixed native coordinates, independent of the construction profile and cage.
    for z in (98., 101., 103., 104., 105., 107.):
        samples = []
        for x in np.arange(-7.5, 7.51, .25):
            origin = np.array([x, front_y, z])
            outer = rays.hit(origin, direction)
            inner = rays.hit(np.asarray(outer['point']) + epsilon * direction, direction) if outer else None
            body = body_rays.hit(origin, direction)
            if not (outer and inner and body):
                failures.append(dict(x=x, z=z, reason='missing outside/inside/BODY ray hit'))
                continue
            outer_y, inner_y = outer['point'][1], inner['point'][1]
            thickness, clearance = outer_y - inner_y, inner_y - body['point'][1]
            outward = main['normals'][outer['evaluatedTriangle'], 1]
            inward = main['normals'][inner['evaluatedTriangle'], 1]
            if thickness <= epsilon or clearance < 0 or outward <= axis or inward >= -axis:
                failures.append(dict(x=x, z=z, thickness=thickness, clearance=clearance,
                                     outerNormalY=outward, innerNormalY=inward))
            thicknesses.append(thickness)
            clearances.append(clearance)
            samples.append((x, outer_y, inner_y))
        if len(samples) != 61:
            continue
        trace = np.asarray(samples)
        center = trace[30]
        crests = [trace[(trace[:, 0] * side >= 2.5)].max(axis=0)[1:] for side in (-1, 1)]
        outer_crest, inner_crest = np.mean(crests, axis=0)
        sections.append(dict(z=z, centerOuterY=center[1], centerInnerY=center[2],
                             outerCrestY=outer_crest, innerCrestY=inner_crest,
                             outerRelief=outer_crest-center[1], innerRelief=inner_crest-center[2]))
    return dict(status='PASS' if not failures and len(sections)==6 else 'FAIL',
                sections=sections, validRays=len(thicknesses), failures=failures[:10],
                minimumRayThicknessNative=min(thicknesses, default=None),
                maximumRayThicknessNative=max(thicknesses, default=None),
                minimumInnerClearanceNative=min(clearances, default=None),
                maximumInnerClearanceNative=max(clearances, default=None))


def coplanar_molded_overlaps(triangles, normals, epsilon):
    """Broad-phase AABBs include exactly coplanar faces omitted by Blender's BVH."""
    lower, upper = triangles.min(axis=1), triangles.max(axis=1)
    order = np.argsort(lower[:, 2])
    ends = np.searchsorted(lower[order, 2], upper[order, 2] + epsilon, side='right')
    candidates = []
    for position, i in enumerate(order):
        others = order[position + 1:ends[position]]
        close_xy = np.all((lower[others, :2] <= upper[i, :2] + epsilon)
                          & (upper[others, :2] >= lower[i, :2] - epsilon), axis=1)
        others = others[close_xy]
        if len(others):
            candidates.append(np.column_stack((np.full(len(others), i), others)))
    if not candidates:
        return np.empty((0, 2), dtype=int)

    pairs = np.concatenate(candidates)
    found = []
    for first in range(0, len(pairs), 16384):
        batch = pairs[first:first + 16384]
        a, b = triangles[batch[:, 0]], triangles[batch[:, 1]]
        direction = normals[batch[:, 0]]
        distance = np.einsum('nvc,nc->nv', b - a[:, :1], direction)
        parallel = np.abs(np.sum(direction * normals[batch[:, 1]], axis=1)) >= 1.0 - 1e-7
        near = parallel & (np.max(np.abs(distance), axis=1) <= epsilon)
        a, b, direction, batch = a[near], b[near], direction[near], batch[near]
        if not len(batch):
            continue
        # A shared boundary has zero overlap along at least one edge-normal axis.
        edges = np.concatenate((np.roll(a, -1, axis=1) - a, np.roll(b, -1, axis=1) - b), axis=1)
        axes = np.cross(edges, direction[:, None, :])
        axes /= np.maximum(np.linalg.norm(axes, axis=2, keepdims=True), 1e-30)
        projected_a = np.einsum('nvc,nkc->nvk', a, axes)
        projected_b = np.einsum('nvc,nkc->nvk', b, axes)
        overlap = (np.minimum(projected_a.max(axis=1), projected_b.max(axis=1))
                   - np.maximum(projected_a.min(axis=1), projected_b.min(axis=1)))
        found.extend(batch[np.all(overlap > epsilon, axis=1)])
    return np.asarray(found, dtype=int).reshape(-1, 2)


def molded_wall_geometry(main, slots, chest, profile):
    """Inspect actual evaluated triangles, including the inward-facing wall."""
    from mathutils.bvhtree import BVHTree
    panel = profile['geometry']['cuirass']['leatherFoundation']['breastConformFit']['panelTension']
    triangles = main['triangles']
    # Include triangles touching the forming volume even if their centers lie outside.
    lower, upper = triangles.min(axis=1), triangles.max(axis=1)
    scope = ((upper[:, 0] >= -panel['absX'][-1]) & (lower[:, 0] <= panel['absX'][-1])
             & (upper[:, 1] >= panel['y'][0]) & (upper[:, 2] >= panel['z'][0])
             & (lower[:, 2] <= panel['z'][-1]))
    # The two physical walls use the same leather in separate material slots.
    # Rim triangles join the inner mesh to the outer one and touch both vertex sets.
    inner = slots == 1
    from_inner = np.isin(main['faces'], np.unique(main['faces'][inner])).any(axis=1)
    outer = (slots == 0) & ~from_inner
    wall = np.full(len(slots), 'rim', dtype=object)
    wall[outer] = 'outer'
    wall[inner] = 'inner'
    ids = np.flatnonzero(scope)
    counts = Counter(wall[ids])
    bad_area = ids[(~np.isfinite(main['areas'][ids])) | (2 * main['areas'][ids] <= 1e-10)]

    # Evaluate against the independent, deformed torso mesh rather than
    # the construction displacement or interpolated material normals.
    skin = BVHTree.FromPolygons(chest['vertices'].tolist(), chest['faces'].tolist(), all_triangles=True)
    bad_orientation = []
    minimum_dot = 1.
    for i in np.flatnonzero(inner & scope):
        center = triangles[i].mean(axis=0)
        closest, _, _, distance = skin.find_nearest(Vector(center))
        dot = np.dot(np.asarray(closest)-center, main['normals'][i]) / max(distance, 1e-12)
        minimum_dot = min(minimum_dot, float(dot))
        if dot <= 0:
            bad_orientation.append(int(i))

    epsilon = profile['constructionChecks']['crossingEpsilonNative']
    # Give the BVH independent triangle vertices. Shared-index adjacency must
    # not suppress nearby faces that cross beyond their common endpoint.
    points = triangles[ids].reshape(-1, 3)
    face_ids = np.arange(len(points)).reshape(-1, 3)
    tree = BVHTree.FromPolygons(points.tolist(), face_ids.tolist(), all_triangles=True, epsilon=epsilon)
    packed = dict(tree=tree, tri=triangles[ids], ids=ids, names=['main leather'] * len(ids))
    hits, _, _ = contacts.intersections(packed, packed, epsilon)
    pairs = {(min(ids[h['aIndex']], ids[h['bIndex']]), max(ids[h['aIndex']], ids[h['bIndex']])) for h in hits}
    kinds = Counter('/'.join(sorted((wall[a], wall[b]))) for a,b in pairs)
    coplanar = ids[coplanar_molded_overlaps(triangles[ids], main['normals'][ids], epsilon)]
    return dict(status='PASS' if counts['inner'] and counts['outer'] and not len(bad_area)
                and not bad_orientation and not pairs and not len(coplanar) else 'FAIL',
                evaluatedTriangleCounts=dict(counts), degenerateTriangles=len(bad_area),
                minimumDoubleAreaNative=float(2*main['areas'][ids].min()) if len(ids) else None,
                innerFacesOrientedAwayFromTorso=len(bad_orientation), minimumDirectionDotTowardTorso=minimum_dot,
                properTriangleCrossings=len(pairs), crossingWallPairs=dict(kinds), coplanarInteriorOverlaps=len(coplanar),
                examples=dict(degenerate=bad_area[:8].tolist(), facing=bad_orientation[:8],
                              transverse=sorted(pairs)[:8], coplanar=coplanar[:8].tolist()),
                crossingEpsilonNative=epsilon)


def molded_chest_review(study_scene, baseline_scene, profile, baseline):
    """Compare a saved T pose and its in-memory raised-arm pose at matched stations."""
    config = profile['geometry']['cuirass'].get('leatherFoundation', {}).get('breastConformFit', {})
    if not config.get('panelTension'):
        return dict(status='NOT APPLICABLE / no molded front panel')
    # Blender's native BVH omits fully coplanar triangles. Guard our separate
    # broad phase with an overlapping triangle and one sharing only an edge.
    fixture = np.array([[[0.,0.,0.],[2.,0.,0.],[0.,2.,0.]],
                        [[.2,.15,0.],[1.,.2,0.],[.3,1.,0.]],
                        [[2.,0.,0.],[2.,2.,0.],[0.,2.,0.]]])
    fixture_hits = coplanar_molded_overlaps(fixture, np.tile([0.,0.,1.], (3,1)),
                                            profile['constructionChecks']['crossingEpsilonNative'])
    control_ok = {tuple(sorted(pair)) for pair in fixture_hits} == {(0,1)}
    result = {}
    for version, scene in (('baseline', baseline_scene), ('current', study_scene)):
        bpy.ops.wm.open_mainfile(filepath=str(scene))
        rig = bpy.data.objects['Robert reference rig — authoring only']
        old_rig = neck.owner.RIG
        saved_pose = {bone.name:bone.matrix_basis.copy() for bone in rig.pose.bones}
        neck.owner.RIG = rig
        result[version] = {}
        try:
            for pose in ('t', 'raised'):
                if pose == 'raised':
                    neck.owner.apply_form_pose('raised')
                bpy.context.view_layer.update()
                graph = bpy.context.evaluated_depsgraph_get()
                obj = bpy.data.objects[scene_verifier.FOUNDATION_MAIN]
                main = fit.evaluated_surface(obj, graph)
                chest_obj = next(o for o in bpy.data.collections['Body reference'].all_objects
                                 if o.name.endswith(' / Tri Chest 0'))
                chest = fit.evaluated_surface(chest_obj, graph)
                checked = molded_front_sections(main, chest, profile)
                elevations = {}
                for side in ('L','R'):
                    arm = rig.pose.bones[f'Bip01 {side} UpperArm'].matrix.translation
                    hand = rig.pose.bones[f'Bip01 {side} Hand'].matrix.translation
                    span = np.asarray(rig.matrix_world @ hand) - np.asarray(rig.matrix_world @ arm)
                    elevations[side] = float(np.degrees(np.arctan2(span[2], np.linalg.norm(span[:2]))))
                checked['shoulderToWristElevationDegrees'] = elevations
                band = (-10., 10.) if pose == 't' else (35., 55.)
                if not all(band[0] <= value <= band[1] for value in elevations.values()):
                    checked['status'] = 'FAIL unexpected arm pose'
                if version == 'current':
                    evaluated = obj.evaluated_get(graph)
                    mesh = evaluated.to_mesh()
                    try:
                        mesh.calc_loop_triangles()
                        slots = np.asarray([t.material_index for t in mesh.loop_triangles])
                    finally:
                        evaluated.to_mesh_clear()
                    checked['wallGeometry'] = molded_wall_geometry(main, slots, chest, profile)
                result[version][pose] = checked
        finally:
            for name, basis in saved_pose.items():
                rig.pose.bones[name].matrix_basis = basis
            bpy.context.view_layer.update()
            neck.owner.RIG = old_rig
    before_molded = baseline['geometry']['cuirass'].get('leatherFoundation', {}).get('breastConformFit', {}).get('panelTension')
    base_gauge = profile['geometry']['cuirass']['leatherFoundation']['thicknessNative']
    passed = control_ok
    for pose in ('t', 'raised'):
        old, new = result['baseline'][pose], result['current'][pose]
        before_rows = {r['z']:r for r in old['sections']}
        comparisons = []
        for row in new['sections']:
            previous = before_rows.get(row['z'])
            if previous is not None and row['z'] in (103., 104., 105.):
                comparisons.append(dict(z=row['z'], outerReliefChangeNative=row['outerRelief']-previous['outerRelief'],
                                        formedReliefReductionNative=row['innerRelief']-row['outerRelief']))
        new['shapeComparison'] = comparisons
        # The exterior must materially bridge the center while the inner face hugs BODY.
        # Only initial adoption also gates improvement over the preceding plain leather.
        shape_ok = len(comparisons) == 3 and all(r['formedReliefReductionNative'] > base_gauge and
                    (before_molded or r['outerReliefChangeNative'] < -base_gauge) for r in comparisons)
        passed = passed and old['status']=='PASS' and new['status']=='PASS' and new['wallGeometry']['status']=='PASS' and shape_ok
    return dict(status='PASS molded front surfaces' if passed else 'FAIL molded front surfaces',
                coplanarOverlapControl='PASS' if control_ok else 'FAIL', poses=result,
                scope='Actual evaluated main leather on the saved T pose and the existing in-memory raised-arm recipe; fixed front X/Z sections and triangle tests across the configured chest. No native or swept-motion claim.')


def rear_station_review(source,skin,cuirass,profile):
    config=profile['geometry']['cuirass'].get('leatherFoundation',{}).get('rearChecks')
    if not scene_verifier.foundation_only(profile) or not config:
        return dict(status='NOT APPLICABLE / no explicit leather rearChecks stations')
    stations=config['stations'];names=[row['name'] for row in stations]
    assert stations and len(set(names))==len(names),'Require unique named rear witness stations'
    assert {row['expected'] for row in stations}=={'open','covered'},'Rear witnesses must test both opening and leather support'
    settings=profile['fitChecks'];axis=settings['minimumNormalAxisDot'];epsilon=settings['rayEpsilonNative']
    by_name={row['name']:row for row in skin}
    main=[row for row in cuirass if row['name']==scene_verifier.FOUNDATION_MAIN]
    assert len(main)==1
    skin_rays=fit.SurfaceRays(skin,-1,strict_on_miss=True)
    garment_rays=fit.SurfaceRays(main,strict_on_miss=True)
    origin_y=min(float(row['vertices'][:,1].min()) for row in skin)-settings['rayPadNative']
    direction=np.array([0.,1.,0.]);rows=[]
    for station in stations:
        x,z=float(station['x']),float(station['z']);assert np.isfinite([x,z]).all()
        origin=np.array([x,origin_y,z]);body_hit=skin_rays.hit(origin,direction)
        main_hit=garment_rays.hit(origin,direction)
        body_dot=None if body_hit is None else float(by_name[body_hit['object']]['normals'][body_hit['evaluatedTriangle']][1])
        main_dot=None if main_hit is None else float(main[0]['normals'][main_hit['evaluatedTriangle']][1])
        ahead=None if body_hit is None or main_hit is None else float(body_hit['distance']-main_hit['distance'])
        valid_body=body_hit is not None and body_dot<-axis
        covered=main_hit is not None and ahead is not None and ahead>epsilon
        classification='missingBackBody' if body_hit is None else 'unsupportedBackBodyNormal' if not valid_body \
            else 'covered' if covered else 'open'
        passed=valid_body and classification==station['expected'] and (not covered or main_dot<-axis)
        rows.append(dict(name=station['name'],xNative=x,zNative=z,expected=station['expected'],
            status='PASS' if passed else 'FAIL',classification=classification,bodyBackHit=body_hit,
            mainLeatherHit=main_hit,mainLeatherAheadOfBodyNative=ahead,bodyBackNormalY=body_dot,
            mainLeatherNormalY=main_dot))
    return dict(status='PASS explicit rear opening/support stations' if all(row['status']=='PASS' for row in rows)
        else 'FAIL explicit rear opening/support stations',stations=rows,
        counts=dict(total=len(rows),failures=sum(row['status']=='FAIL' for row in rows),
            expectedOpen=sum(row['expected']=='open' for row in rows),expectedCovered=sum(row['expected']=='covered' for row in rows)),
        skinRayFallback=skin_rays.strict_receipt,mainLeatherRayFallback=garment_rays.strict_receipt,
        scope='Explicit rest-T native X/Z design witnesses, independent of the cut formula. +Y rays from outside the full visible BODY back compare actual BACK skin depth with only the physical main leather shell. Missing/unsupported BODY stations fail; covered stations also require an outward back-facing leather entry. Existing ray pad/epsilon/normal thresholds and original central openBack ROI remain unchanged.')


def pre_thickness_vertices(objects):
    """Read actual armature deformation with physical wall modifiers paused."""
    states=[(mod,mod.show_viewport) for obj in objects for mod in obj.modifiers if mod.type in ('SOLIDIFY','BEVEL')]
    result={}
    try:
        for mod,state in states:mod.show_viewport=False
        bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get()
        for obj in objects:
            evaluated=obj.evaluated_get(graph);mesh=evaluated.to_mesh()
            try:
                vertices=np.asarray([evaluated.matrix_world@v.co for v in mesh.vertices],dtype=float)/fit.S
                assert len(vertices)==len(obj.data.vertices),'Premodifier topology changed; raw/posed vertex pairing unavailable'
                result[obj.name]=vertices
            finally:evaluated.to_mesh_clear()
    finally:
        for mod,state in states:mod.show_viewport=state
        bpy.context.view_layer.update()
    return result


def rigid_hardware_pose_review(profile):
    names=scene_verifier.foundation_rigid_hardware_names(profile)
    if not names:return dict(status='NOT APPLICABLE / no explicit rigid rear hardware')
    missing=sorted(names-set(bpy.data.objects.keys()));rows=[]
    objects=[bpy.data.objects[name] for name in sorted(names) if name in bpy.data.objects]
    assert all(obj.type=='MESH' for obj in objects),'Rigid foundation hardware must use actual mesh vertices'
    posed=pre_thickness_vertices(objects);epsilon=profile['constructionChecks']['topologyWeldToleranceNative']
    for obj in objects:
        raw=np.asarray([obj.matrix_world@v.co for v in obj.data.vertices],dtype=float)/fit.S
        pairs=np.triu_indices(len(raw),1)
        rest_distance=np.linalg.norm(raw[pairs[0]]-raw[pairs[1]],axis=1)
        current_distance=np.linalg.norm(posed[obj.name][pairs[0]]-posed[obj.name][pairs[1]],axis=1)
        error=np.abs(current_distance-rest_distance);maximum=float(error.max()) if len(error) else None
        row=dict(object=obj.name,status='PASS rigid hardware distances' if maximum is not None and maximum<=epsilon
            else 'FAIL elastic hardware distances',vertices=len(raw),allVertexPairs=len(error),
            maximumPairDistanceErrorNative=maximum,
            maximumRelativePairDistanceChange=float(np.max(error[rest_distance>epsilon]/rest_distance[rest_distance>epsilon]))
                if (rest_distance>epsilon).any() else None)
        hardware=profile['geometry']['cuirass']['leatherFoundation']['rearHardware']
        if hardware.get('alignUpperFrameToStrap') and obj.name in {
                'Cuirass / leather fastening buckle 0','Cuirass / leather fastening buckle 1'}:
            # The ring stores four equally sampled outer sides, then four
            # inner sides. Check its rear pattern before wrapping through Y.
            # A sheared frame also retains all its distances under rigid motion.
            assert len(raw)>=8 and len(raw)%8==0,'Incomplete rectangular frame rails'
            outer=raw[:len(raw)//2:len(raw)//8][:,[0,2]]
            sides=np.roll(outer,-1,axis=0)-outer
            lengths=np.linalg.norm(sides,axis=1)
            assert np.all(lengths>epsilon),'Collapsed upper frame'
            shear=np.abs(np.sum(sides/lengths[:,None]*np.roll(sides,-1,axis=0),axis=1))
            row['maximumRestCornerShearNative']=float(shear.max())
            if shear.max()>epsilon:row['status']='FAIL sheared upper frame pattern'
        rows.append(row)
    return dict(status='PASS rigid rear hardware in actual pose' if not missing and rows and all(row['status'].startswith('PASS') for row in rows)
        else 'FAIL rigid rear hardware in actual pose',objects=rows,missingObjects=missing,precisionBoundNative=epsilon,
        scope='Actual pre-thickness/bevel armature-deformed vertices for the ten exact declared frames/tongues. Every pairwise distance is compared to stored raw geometry at existing topology weld precision; closed shells and unit axial binding are independent gates. Temporary modifier visibility is restored.')


def posed_main_facet_review(profile):
    config=profile['geometry']['cuirass'].get('leatherFoundation',{}).get('rearUpperSeatBinding',{})
    enabled=config.get('requirePosedFacetContinuity',False)
    assert isinstance(enabled,bool),'Posed main continuity must be explicit boolean'
    if not enabled:return dict(status='NOT APPLICABLE / no explicit posed main continuity gate')
    assert scene_verifier.foundation_only(profile)
    obj=bpy.data.objects[scene_verifier.FOUNDATION_MAIN]
    review=raw_leaf_mesh_review(obj,pre_thickness_vertices([obj])[obj.name])
    review['status']='PASS actual posed main facets' if review['status'].startswith('PASS') else 'FAIL actual posed main facets'
    review['scope']='Actual armature-deformed MAIN before physical wall/bevel, using its actual unchanged triangle indices. Existing raw facet predicates remain exact: area>1e-10, zero shared-edge winding/nonmanifold/opposing-normal pairs below−0.2. No lower gear, BODY or source weights are changed.'
    return review


def frame_leather_contact_review(cuirass,profile):
    config=profile['geometry']['cuirass'].get('leatherFoundation',{}).get('rearHardware',{})
    enabled=config.get('rejectFrameLeatherCrossings',False)
    assert isinstance(enabled,bool),'Frame/leather crossing policy must be explicit boolean'
    if not enabled:return dict(status='NOT APPLICABLE / no explicit frame-ring/leather crossing gate')
    names=scene_verifier.foundation_rigid_hardware_names(profile)
    frames={name for name in names if name.startswith('Cuirass / leather fastening buckle ')}
    supports={scene_verifier.FOUNDATION_MAIN,'Cuirass / rear shoulder strap overlap -1',
        'Cuirass / rear shoulder strap overlap 1','Cuirass / rear horizontal strap overlap'}
    assert len(frames)==5 and frames|supports<={row['name'] for row in cuirass},'Missing exact declared frame rings/leather supports'
    rings=[row for row in cuirass if row['name'] in frames];leather=[row for row in cuirass if row['name'] in supports]
    epsilon=profile['constructionChecks']['crossingEpsilonNative']
    hits,candidates,tangencies=contacts.intersections(contacts.pack(rings),contacts.pack(leather),epsilon)
    return dict(status='PASS frame rings do not cross leather' if not hits else 'FAIL frame rings cross leather',
        crossingEpsilonNative=epsilon,frameRings=sorted(frames),leatherSupports=sorted(supports),
        bvhCandidates=candidates,nontransverseOrTangentCandidates=tangencies,
        **contact_summary(hits,profile['fitChecks']['maxExamples']),
        scope='Exact five actual evaluated closed frame RINGS vsMAIN+three physical leather overlaps, using unchanged proper transverse triangle predicate. Every proper crossing fails, without skin-visibility exclusions. Tongues are separate functional fasteners and are explicitly outside this gate; tangency and containment without transverse crossing remain outside the predicate.')


def horizontal_overlap_bar_review(profile):
    f=profile['geometry']['cuirass'].get('leatherFoundation',{})
    if 'straightHemHalfWidthNative' not in f.get('rearConstruction',{}):
        return dict(status='NOT APPLICABLE / no explicit rounded-panel and full-overlap-bar split')
    name='Cuirass / rear horizontal strap overlap';obj=bpy.data.objects[name]
    assert obj.type=='MESH'
    raw=np.asarray([obj.matrix_world@v.co for v in obj.data.vertices],dtype=float)/fit.S
    actual=pre_thickness_vertices([obj])[name];delta=actual[:,2]-raw[:,2]
    strap=f['rearHardware']['straps'];half=float(strap['barHalfLengthNative']);epsilon=profile['fitChecks']['rayEpsilonNative']
    width_ok=abs(float(raw[:,0].min())+half)<=epsilon and abs(float(raw[:,0].max())-half)<=epsilon
    z_error=max(abs(float(raw[:,2].min())-min(strap['barZ'])),abs(float(raw[:,2].max())-max(strap['barZ'])))
    spread=float(np.ptp(delta));passed=len(raw)>0 and width_ok and z_error<=epsilon and spread<=epsilon
    return dict(status='PASS full horizontal overlap bar' if passed else 'FAIL full horizontal overlap bar',
        vertices=len(raw),declaredHalfLengthNative=half,rawMinimumXNative=float(raw[:,0].min()),
        rawMaximumXNative=float(raw[:,0].max()),fullDeclaredWidthPresent=width_ok,rawEndpointHeightErrorNative=z_error,
        minimumPoseHeightChangeNative=float(delta.min()),maximumPoseHeightChangeNative=float(delta.max()),
        poseHeightChangeRangeNative=spread,maximumAbsolutePoseHeightChangeNative=float(np.max(np.abs(delta))),
        precisionBoundNative=epsilon,
        scope='Every actual horizontal overlay vertex across both full-width rounded ends, not only vertices near nominal straight edge Z. Raw full width and top/bottom extent must match the declared overlay; spread of pose-induced height change must stay within unchanged ray epsilon. Intentional rounded raw tip heights are retained.')


def rear_bar_pose_review(profile):
    f=profile['geometry']['cuirass'].get('leatherFoundation',{});config=f.get('rearBarBinding')
    if not scene_verifier.foundation_only(profile) or not config:
        return dict(status='NOT APPLICABLE / no declared stable rear bar')
    obj=bpy.data.objects[scene_verifier.FOUNDATION_MAIN]
    raw=np.asarray([obj.matrix_world@v.co for v in obj.data.vertices],dtype=float)/fit.S
    incidence=Counter(tuple(sorted((int(a),int(b)))) for polygon in obj.data.polygons
        for a,b in zip(list(polygon.vertices),list(polygon.vertices)[1:]+list(polygon.vertices)[:1]))
    adjacent={}
    for (a,b),count in incidence.items():
        if count==1:adjacent.setdefault(a,[]).append(b);adjacent.setdefault(b,[]).append(a)
    assert adjacent and all(len(row)==2 for row in adjacent.values()),'Malformed actual bar boundary graph'
    pending=set(adjacent);loops=[]
    while pending:
        first=min(pending);loop=[];previous=None;current=first
        while current in pending:
            pending.remove(current);loop.append(current)
            nxt=next(i for i in adjacent[current] if i!=previous);previous,current=current,nxt
        assert current==first,'Nonclosed bar boundary loop';loops.append(loop)
    epsilon=profile['fitChecks']['rayEpsilonNative'];binding_full=float(config['absX'][0])
    xfull=float(f['rearConstruction'].get('straightHemHalfWidthNative',binding_full))
    assert 0<xfull<=binding_full,'Declared straight hem must remain inside the stable bar support'
    targets={'hem':float(f['rearConstruction']['hemZ']),'window':float(f['backWindowBottomZ'])}
    hem=min(loops,key=lambda ids:float(raw[ids,2].min()))
    center_z=float(f['backWindowCenterZ'])
    windows=[ids for ids in loops if ids is not hem and raw[ids,0].min()<0<raw[ids,0].max()
        and raw[ids,2].min()<center_z<raw[ids,2].max() and raw[ids,1].mean()<config['maximumY']]
    assert len(windows)==1,'Missing unique actual central rear-window boundary'
    # The cubic returns to the straight window base at its last endpoint.
    # Binding full-width also supports the rounded corners; the horizontal
    # semantic edge ends at that declared endpoint, before those corners.
    window_half=min(binding_full,float(f['rearWindowContour']['rightCubicSegmentsXZ'][-1][-1][0]))
    selected={};missing=[]
    for name,loop,half in (('hem',hem,xfull),('window',windows[0],window_half)):
        seeds=[i for i in loop if abs(raw[i,0])<half and raw[i,1]<config['maximumY']]
        if not seeds:missing.append(name);continue
        seed=min(seeds,key=lambda i:raw[i,2]);at=loop.index(seed);parts=[];reached=[]
        for sign in (-1,1):
            samples=[dict(vertex=seed)];last=seed;hit=None
            for step in range(1,len(loop)+1):
                nxt=loop[(at+sign*step)%len(loop)]
                if raw[nxt,1]>=config['maximumY']:break
                if abs(raw[nxt,0])>=half:
                    limit=half if raw[nxt,0]>0 else -half
                    t=float((limit-raw[last,0])/(raw[nxt,0]-raw[last,0]))
                    samples.append(dict(edge=[last,nxt],fraction=t));hit=limit;break
                samples.append(dict(vertex=nxt));last=nxt
            parts.append(samples);reached.append(hit)
        if sorted(value for value in reached if value is not None)!=[-half,half]:missing.append(name);continue
        selected[name]=dict(witnesses=list(reversed(parts[0][1:]))+parts[1],halfWidth=half)
    vertices=pre_thickness_vertices([obj])[obj.name]
    rows=[]
    for name,selection in selected.items():
        def positions(points):
            return np.asarray([points[w['vertex']] if 'vertex' in w else
                points[w['edge'][0]]*(1-w['fraction'])+points[w['edge'][1]]*w['fraction']
                for w in selection['witnesses']])
        before=positions(raw);after=positions(vertices)
        if len(after)<3:
            missing.append(name);continue
        design=np.column_stack((after[:,0],np.ones(len(after))))
        slope,intercept=np.linalg.lstsq(design,after[:,2],rcond=None)[0]
        residual=after[:,2]-(design@np.array([slope,intercept]))
        plane=np.column_stack((after[:,:2],np.ones(len(after))))
        plane_residual=after[:,2]-plane@np.linalg.lstsq(plane,after[:,2],rcond=None)[0]
        span=float(np.ptp(after[:,2]));raw_error=float(np.max(np.abs(before[:,2]-targets[name])))
        passed=span<=epsilon and raw_error<=epsilon
        rows.append(dict(edge=name,status='PASS straight rear-bar edge' if passed else 'FAIL bowed rear-bar edge',
            vertices=len(after),semanticHalfWidthNative=selection['halfWidth'],targetRawZNative=targets[name],
            maximumRawHeightErrorNative=raw_error,rawHeightRangeNative=float(np.ptp(before[:,2])),
            posedMinimumZNative=float(after[:,2].min()),posedMaximumZNative=float(after[:,2].max()),
            posedHeightRangeNative=span,maximumRawToPosedHeightChangeNative=float(np.max(np.abs(after[:,2]-before[:,2]))),
            bestFitXZLineSlope=float(slope),maximumXZLineResidualNative=float(np.max(np.abs(residual))),
            maximumBestFitPlaneResidualNative=float(np.max(np.abs(plane_residual)))))
    return dict(status='PASS stable rear-bar boundaries' if not missing and len(rows)==2 and all(row['status'].startswith('PASS') for row in rows)
        else 'FAIL stable rear-bar boundaries',edges=rows,missingFullWidthChains=missing,precisionBoundNative=epsilon,
        scope='Actual source-skinned main boundary vertices within the declared full rear-bar width, before SOLIDIFY thickness only. Complete contiguous rear hem/window chains are followed to both declared width limits without a raw-Z selection filter; edge crossings are interpolated on the actual boundary. Missing/short chains fail. Every selected raw height error and stored-pose height spread uses existing ray epsilon. Best-fit line/plane residuals remain separate diagnostics. All temporary modifier state is restored; BODY, rig and saved scene remain untouched.')


def old_abdomen_coverage_review(source,skin,armor,cuirass,profile,baseline):
    if not (scene_verifier.foundation_only(profile) or profile['geometry']['cuirass'].get('lowerTorsoFit')):return None
    chest=next(row for row in source if row['sourcePart']=='Tri Chest 0')
    opening=[row for row in armor if not row['name'].startswith('Hair /')]
    old=fit.opening_review(chest,fit.SurfaceRays(skin,1),fit.SurfaceRays(opening,1),
        fit.bary_grid(profile['fitChecks']['sampleGridDenominator']),baseline['fitChecks']['abdomenROI'],True,False,profile['fitChecks'])
    return dict(status='DIAGNOSTIC explicitly authorized old-opening coverage change',
        oldROI=baseline['fitChecks']['abdomenROI'],newROI=profile['fitChecks']['abdomenROI'],
        oldOpeningWitnessesNowCovered=old['counts']['failures'],oldOpeningReview=old,
        interpretation='The user requested lower armor here; old opening failures are reported as actual changed coverage, never relabelled as unchanged coverage or used to relax contact tests.')


def binding_review(profile,report):
    rig=bpy.data.objects['Robert reference rig — authoring only'];allowed=set(rig.data.bones)
    declared={row['name']:row for row in report['armorStudy']['wearables']}
    foundation_body=json.loads(fit.resolve(profile['bodyJson']).read_text()) if scene_verifier.foundation_only(profile) else None
    rigid_hardware=scene_verifier.foundation_rigid_hardware_names(profile)
    rows=[];materials={}
    for obj in bpy.data.collections['Armor'].all_objects:
        if not obj.name.startswith('Cuirass'):
            continue
        entry=declared[obj.name];failures=[];source_review=None;rigid_review=None
        if obj.get('armorRole')!='cuirass' or obj.get('binding')!=entry['binding']:
            failures.append('actual role/binding differs from saved build report')
        if obj.hide_render or obj.hide_get() or not obj.visible_shadow:
            failures.append('hidden or shadow-disabled cuirass surface')
        for material in obj.data.materials:
            shader=material.node_tree.nodes.get('Principled BSDF') if material.use_nodes else None
            alpha=shader.inputs.get('Alpha') if shader else None
            transmission=shader.inputs.get('Transmission Weight') if shader else None
            opaque=bool(alpha is not None and not alpha.is_linked and alpha.default_value==1.
                and transmission is not None and not transmission.is_linked and transmission.default_value==0.)
            if material.name not in materials:
                try:
                    scene_verifier.verify_owned_armor_material(material,profile['materials'][material.name],
                        profile.get('surfaceDetails',{}).get(material.name),fit.S)
                    shader_matches=True;shader_error=None
                except (AssertionError,KeyError) as error:
                    shader_matches=False;shader_error=str(error)
                materials[material.name]=dict(opaque=opaque,actualShaderMatchesProfile=shader_matches,
                    shaderReadbackError=shader_error)
            if not opaque:failures.append('cuirass material has unsupported transparency/transmission')
            if not materials[material.name]['actualShaderMatchesProfile']:
                failures.append('actual cuirass shader differs from shared owner/profile')
        if obj.type=='CURVE':
            if not(obj.parent==rig and obj.parent_type=='BONE' and obj.parent_bone in rig.data.bones and obj.parent_bone==entry['bone']):
                failures.append('invalid actual bone-parented curve')
            maximum=None
        else:
            modifiers=[mod for mod in obj.modifiers if mod.type=='ARMATURE']
            names={group.index:group.name for group in obj.vertex_groups}
            if len(modifiers)!=1 or modifiers[0].object!=rig or list(obj.vertex_groups.keys())!=entry['bone']:
                failures.append('actual armature/group palette differs from declaration')
            sums=[]
            for vertex in obj.data.vertices:
                entries=[(names.get(group.group),float(group.weight)) for group in vertex.groups]
                if any(name not in rig.data.bones or not np.isfinite(weight) or not 0<=weight<=1.000001 for name,weight in entries):
                    failures.append('invalid bone or weight');break
                sums.append(sum(weight for name,weight in entries))
            maximum=max((abs(value-1) for value in sums),default=1.)
            if maximum>=1e-6:failures.append('non-unit complete vertex weights')
            if entry['binding']=='rigid_reference_bone' and len(names)!=1:
                failures.append('rigid surface has multiple bone groups')
            if entry['binding']=='source_torso_foundation':
                source_review=scene_verifier.review_source_torso_foundation_binding(obj,profile,
                    foundation_body)
                if not source_review['status'].startswith('PASS'):failures.append('source torso transfer differs from frozen original skin')
            if obj.name in rigid_hardware:
                rigid_review=scene_verifier.review_foundation_rigid_hardware(obj,profile,foundation_body)
                if not rigid_review['status'].startswith('PASS'):failures.append('declared rigid rear hardware differs from original axial binding')
            elif obj.get('frameRigidBone') is not None:
                failures.append('rigid frame metadata outside the declared ten hardware objects')
        rows.append(dict(object=obj.name,status='PASS' if not failures else 'FAIL',binding=entry['binding'],
            actualBones=[group.name for group in obj.vertex_groups] if obj.type=='MESH' else [obj.parent_bone],
            maximumCompleteWeightSumError=maximum,sourceTorsoFoundationReview=source_review,
            rigidHardwareReview=rigid_review,failures=sorted(set(failures))))
    variants=scene_verifier.foundation_materials(profile) if scene_verifier.foundation_only(profile) else {key:profile['geometry']['cuirass'][key] for key in ('steelMaterial','edgeMaterial') if profile['geometry']['cuirass'].get(key)}
    variant_users={key:[obj.name for obj in bpy.context.scene.objects
        if obj.type in frozen.SURFACE_TYPES and any(material.name==name for material in obj.data.materials)]
        for key,name in variants.items()}
    variants_ok=len(set(variants.values()))==len(variants) and all(
        name in profile['materials'] and bool(variant_users[key])
        and all(user.startswith('Cuirass') for user in variant_users[key]) for key,name in variants.items())
    return dict(status='PASS' if rows and len(allowed)==39 and variants_ok and all(row['status']=='PASS' for row in rows) else 'FAIL',
        actualRigBones=len(allowed),objects=rows,opaqueAssignedMaterials=materials,
        declaredCuirassMaterialVariants=variants,declaredVariantActualUsers=variant_users,
        declaredVariantAssignmentsExclusive=variants_ok)


def symmetry(cuirass):
    """Measure actual reflected geometry; no new art tolerance is invented."""
    points=np.concatenate([row['vertices'] for row in cuirass])
    tree=KDTree(len(points))
    for index,point in enumerate(points):tree.insert(Vector(point),index)
    tree.balance();distances=[]
    for point in points:
        _,_,distance=tree.find(Vector((-point[0],point[1],point[2])))
        distances.append(float(distance))
    return dict(status='MEASURED / visual symmetry review required',evaluatedPoints=len(points),
        maximumReflectedNearestVertexDistanceNative=max(distances),medianReflectedNearestVertexDistanceNative=float(np.median(distances)),
        percentile95ReflectedNearestVertexDistanceNative=float(np.percentile(distances,95)),
        scope='Whole actual cuirass union at rest, reflected across X=0. Source-body asymmetry and unequal ornament tessellation remain in the measured values; this is not an automatic art-acceptance bound.')


def negative_controls(source,skin,settings,epsilon):
    """Reject an actual missing chest cover and a separated-contact false hit."""
    class EmptyArmor:
        def hit(self,origin,direction):
            return None
    chest=next(row for row in source if row['sourcePart']=='Tri Chest 0')
    missing=fit.opening_review(chest,fit.SurfaceRays(skin,1),EmptyArmor(),
        fit.bary_grid(settings['sampleGridDenominator']),settings['chestROI'],True,True,settings)
    a=dict(name='negative-control horizontal triangle',triangles=np.asarray([[[-1.,-1.,0.],[1.,-1.,0.],[0.,1.,0.]]]))
    b=dict(name='negative-control transverse triangle',triangles=np.asarray([[[0.,-.5,-1.],[0.,-.5,1.],[0.,.5,.5]]]))
    crossing,_,_=contacts.intersections(contacts.pack([a]),contacts.pack([b]),epsilon)
    separated=dict(name='negative-control separated triangle',triangles=b['triangles']+np.array([3.,0.,0.]))
    miss,_,_=contacts.intersections(contacts.pack([a]),contacts.pack([separated]),epsilon)
    passed=missing['status']=='FAIL' and missing['counts']['failures']>0 and bool(crossing) and not miss
    return dict(status='PASS' if passed else 'FAIL',removedChestCoverExpectedFailure=missing,
        transverseContactDetected=len(crossing),separatedTrianglesFalseCrossings=len(miss),
        crossingEpsilonNative=epsilon,scope='Actual saved chest samples fail without armor; shared contact routine detects a known transverse triangle pair and rejects its separated counterpart. No acceptance threshold is changed.')


def head_pose_review(profile,body):
    """Reuse existing authoring Head recipes/follower, restoring all state."""
    rig=bpy.data.objects['Robert reference rig — authoring only']
    basis={bone.name:bone.matrix_basis.copy() for bone in rig.pose.bones}
    proxies=list(bpy.data.collections['Proxy head'].objects)
    matrices={obj.name:obj.matrix_world.copy() for obj in proxies}
    head_rest=rig.pose.bones['Bip01 Head'].matrix.copy()
    saved_owner=neck.owner.RIG,neck.owner.BODY
    neck.owner.RIG,neck.owner.BODY=rig,body
    rows=[]
    def restore():
        for name,matrix in basis.items():rig.pose.bones[name].matrix_basis=matrix
        for obj in proxies:obj.matrix_world=matrices[obj.name]
        bpy.context.view_layer.update()
    try:
        for name,axis,degrees in neck.POSE_RECIPES:
            restore();neck.owner.rotate_reference_bone('Bip01 Head',axis,degrees)
            delta=rig.pose.bones['Bip01 Head'].matrix@head_rest.inverted()
            for obj in proxies:obj.matrix_world=delta@matrices[obj.name]
            bpy.context.view_layer.update()
            _,skin,_,head,cuirass=collect()
            foundation=scene_verifier.foundation_only(profile)
            targets=cuirass if foundation else [row for row in cuirass if row['name'].startswith('Cuirass / collar')]
            assert targets,'No actual garment in head-clearance diagnostic'
            check=contact_review(targets,skin,head,profile)
            rows.append(dict(pose=name,axis=axis,degrees=degrees,status=check['status'],
                targetScope='whole leather foundation' if foundation else 'collar components',
                actualHeadMatrix=[list(row) for row in rig.pose.bones['Bip01 Head'].matrix],contacts=check))
    finally:
        restore();neck.owner.RIG,neck.owner.BODY=saved_owner
    return dict(status='PASS bounded static Head/garment transverse probes' if all(row['status'].startswith('PASS') for row in rows) else 'FAIL',
        cases=rows,savedSceneModified=False,recipeOwner=str(Path(neck.__file__).resolve()),
        scope='Existing static Head nod +/-15 and yaw +/-30 degrees with the existing Head-delta proxy follower. This is not a swept-motion, native/KF or seam-deformation certification.')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--study-dir',type=Path,required=True)
    parser.add_argument('--profile',type=Path,required=True)
    parser.add_argument('--before-dir',type=Path,required=True)
    parser.add_argument('--before-profile',type=Path,required=True)
    parser.add_argument('--output',type=Path)
    parser.add_argument('--fold-fixture',type=Path,default=ROOT/'docs/assets/dark_seducer/frame_fit_v22/trial_01/cuirass_trial.blend',
        help='Retained rejected raw formed-leaf geometry; used only when Coons panels are declared')
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    study,profile_path,before_dir,before_profile_path=[path.resolve() for path in (args.study_dir,args.profile,args.before_dir,args.before_profile)]
    profile=json.loads(profile_path.read_text());baseline=json.loads(before_profile_path.read_text())
    foundation=scene_verifier.foundation_only(profile)
    report_path=study/'armor_study_report.json';baseline_report_path=before_dir/'armor_study_report.json'
    build=json.loads(report_path.read_text());before_build=json.loads(baseline_report_path.read_text())
    assert build['armorStudy']['profileSha256']==sha(profile_path),'Build/profile mismatch'
    assert before_build['armorStudy']['profileSha256']==sha(before_profile_path),'Baseline build/profile mismatch'
    if foundation:assert build['armorStudy'].get('authoringStage')=='leather_foundation','Require a fresh explicit foundation study report'
    assert build['armorStudy']['bodyJsonSha256']==before_build['armorStudy']['bodyJsonSha256']==profile['bodyJsonSha256']
    source_bundle=neck.input_bundle(profile_path)
    body_path=fit.resolve(profile['bodyJson']);body=source_bundle['body']
    assert sha(body_path)==profile['bodyJsonSha256']
    paths=[profile_path,before_profile_path,report_path,baseline_report_path,body_path,
        Path(__file__).resolve(),ROOT/'tools/blender_dark_seducer_blockout.py',
        *[Path(module.__file__).resolve() for module in (contacts,frozen,construction,fit,neck,scene_verifier)],
        *source_bundle['paths']]
    if foundation:
        assert profile.get('authoringStage')=='leather_foundation'
        concept_path=fit.resolve(profile['foundationConcept'])
        assert sha(concept_path)==profile['foundationConceptSha256'],'Foundation concept source changed'
        paths.append(concept_path)
    scene_names=[f'armor_{pose}_pose.blend' for pose in POSES]
    for name in ('armor_full_body_view.blend','head_review.blend'):
        if (before_dir/name).is_file() and (study/name).is_file():scene_names.append(name)
    paths.extend(directory/name for name in scene_names for directory in (before_dir,study))
    has_coons=not foundation and any(panel.get('coonsPatch') for panel in profile['geometry']['cuirass'].get('formedLeafPanels',[]))
    if has_coons:paths.append(args.fold_fixture.resolve())
    pinned={str(path):sha(path) for path in paths}
    result=dict(status='RUNNING focused cuirass review',scope=profile_scope(baseline,profile),
        authoringStage='leather_foundation' if foundation else 'metal_cuirass',
        retainedSourceBodyReview=source_bundle['bodyReceipt'],retainedSourceHeadReview=source_bundle['sourceReceipt'],
        sceneScaleMetersPerNativeUnit=fit.S,inputs=pinned,protectedStoredScenes=[],posedCuirassChecks=[],
        limits=['Directional chest/back/abdomen probes cover the configured central regions, not every body triangle.',
            'Proper transverse triangle intersections are measured; tangent contact, wholly contained surfaces and swept motion are not certified.',
            'Existing stride/sit lower-armor contact failures are outside this cuirass task; exact lower geometry/rig preservation is checked.',
            'Native OpenMW armor export, production skinning/KF and in-game materials remain UNTESTED.',
            'Art similarity, symmetry and Hair contact require actual visual review without pauldrons.'])
    for name in scene_names:
        row=compare_scene(study/name,before_dir/name,profile);result['protectedStoredScenes'].append(row)
        print(json.dumps(dict(scene=name,protected=row['status'])),flush=True)
    fit_poses=POSES if foundation or profile['geometry']['cuirass'].get('lowerTorsoFit') else FIT_POSES
    for pose in fit_poses:
        path=study/f'armor_{pose}_pose.blend'
        bpy.ops.wm.open_mainfile(filepath=str(path));bpy.context.view_layer.update()
        source,skin,armor,head,cuirass=collect()
        row=dict(pose=pose,coverage=coverage(source,skin,armor,cuirass,profile['fitChecks']),
            contacts=contact_review(cuirass,skin,head,profile),bindings=binding_review(profile,build),
            shells=shell_review(cuirass,profile),directionalCoverageRequired=pose in FIT_POSES,
            breastConformFit=breast_conform_gap_review(source,skin,cuirass,profile),
            rearBarPlanarity=rear_bar_pose_review(profile),
            fullHorizontalOverlapBar=horizontal_overlap_bar_review(profile),
            rigidHardwarePose=rigid_hardware_pose_review(profile),
            frameLeatherContacts=frame_leather_contact_review(cuirass,profile),
            posedMainFacets=posed_main_facet_review(profile))
        if foundation:
            row['foundationAssembly']=scene_verifier.review_leather_foundation_scene(
                list(bpy.data.collections['Armor'].all_objects),profile)
        if pose not in FIT_POSES:
            row['directionalCoverageScope']='Extra stride/sit world-axis opening diagnostics are recorded; unchanged T/A/cast opening gates remain required. Cuirass contact/shell/binding gates are required in every stored pose.'
        if pose=='t':
            result['restSymmetry']=symmetry(cuirass)
            result['rawCoonsPanels']=raw_coons_review(profile)
            result['lowerTorsoInnerMetalFit']=lower_torso_gap_review(source,cuirass,profile)
            result['oldAbdomenOpeningCoverageChange']=old_abdomen_coverage_review(source,skin,armor,cuirass,profile,baseline)
            result['negativeControls']=negative_controls(source,skin,profile['fitChecks'],profile['constructionChecks']['crossingEpsilonNative'])
            result['headPoseChecks']=head_pose_review(profile,body)
            result['rearChecks']=rear_station_review(source,skin,cuirass,profile)
        row['status']='PASS' if (pose not in FIT_POSES or all(check['status'].startswith('PASS') for check in row['coverage'].values())) \
            and all(row[key]['status'].startswith('PASS') for key in ('contacts','bindings','shells')) \
            and row['breastConformFit']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and row['rearBarPlanarity']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and row['fullHorizontalOverlapBar']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and row['rigidHardwarePose']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and row['frameLeatherContacts']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and row['posedMainFacets']['status'].startswith(('PASS','NOT APPLICABLE')) \
            and (not foundation or row['foundationAssembly']['status'].startswith('PASS')) else 'FAIL'
        result['posedCuirassChecks'].append(row)
        print(json.dumps(dict(pose=pose,cuirass=row['status'],coverage={key:value['status'] for key,value in row['coverage'].items()},
            contacts=row['contacts']['status'],shells=row['shells']['status'])),flush=True)
    result['rawCoonsFoldNegativeControl']=raw_coons_negative_control(profile,args.fold_fixture.resolve())
    result['breastConformFit']=breast_conform_comparison(study,before_dir,profile,baseline)
    result['moldedChest']=molded_chest_review(study/'armor_t_pose.blend',before_dir/'armor_t_pose.blend',profile,baseline)
    result['inputFilesUnchanged']=pinned=={str(path):sha(path) for path in paths}
    passed=result['inputFilesUnchanged'] and result['scope']['status']=='PASS' \
        and all(row['status']=='PASS' for row in result['protectedStoredScenes']+result['posedCuirassChecks']) \
        and result['headPoseChecks']['status'].startswith('PASS') and result['negativeControls']['status']=='PASS' \
        and all(result[key]['status'].startswith(('PASS','NOT APPLICABLE'))
            for key in ('rawCoonsPanels','lowerTorsoInnerMetalFit','rawCoonsFoldNegativeControl','breastConformFit','rearChecks','moldedChest'))
    label='leather foundation' if foundation else 'cuirass'
    result['status']=('PASS' if passed else 'FAIL')+f' focused bounded {label} authoring QA'
    output=args.output.resolve() if args.output else study/('leather_foundation_fit_review.json' if foundation else 'cuirass_review.json')
    output.write_text(json.dumps(serial(result),indent=2)+'\n')
    print(json.dumps(dict(status=result['status'],output=str(output),headPoses=result['headPoseChecks']['status'])),flush=True)
    raise SystemExit(0 if passed else 1)


if __name__=='__main__':
    main()
