"""Independent garment-only boundaries and exposed-region coverage checks."""
import argparse
import copy
from collections import Counter
import hashlib
import json
from pathlib import Path
import struct
import unittest

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

from build_dark_seducer_blockout import export_body
from requiem_body import _native_surface_blocks, underwrap_base
from vanilla_skirt_binding import load_wrap_profile, wrap_native_names
import tempfile
from review_requiem_linen_wraps import recipe_matrices,pose_points

ROOT=Path(__file__).resolve().parents[1]


def combined_clothes():
    """Independent concatenation, without the native writer's merge helper."""
    result={}
    for native_name,groups in (('Tri Chest 1',('chest',)),('Tri Groin 1',('hips','knot'))):
        merged={key:[] for key in ('vertices','normals','uv','faces')}
        merged['weights']={}
        for piece in GARMENTS['meshes']:
            if piece['garmentGroup'] not in groups:continue
            offset=len(merged['vertices'])
            for key in ('vertices','normals','uv'):merged[key].extend(piece[key])
            merged['faces'].extend([[i+offset for i in face] for face in piece['faces']])
            for bone,entries in piece['weights'].items():
                merged['weights'].setdefault(bone,[]).extend([[i+offset,value] for i,value in entries])
        result[native_name]=merged
    return result


def pelvic_panel(garments=None):
    return next((row for row in (garments or GARMENTS)['meshes']
                 if row.get('constructionRole')=='pelvic_linen_shell'),None)


def panel_support(native,panel,matrices):
    """Actual posed body triangles at the emitted panel's source coordinates."""
    meshes={row['name']:row for row in native['meshes']};cache={}
    points=[];normals=[]
    for ref in panel['sourceSurfaceLineage']:
        name=ref.get('bodyMesh',panel['sourceSkinMesh'])
        if name not in cache:
            row=meshes[name];cache[name]=(row,pose_points(row,matrices),posed_normals(row,matrices))
        row,posed,normal=cache[name];face=row['faces'][ref['face']];bary=np.asarray(ref['barycentric'])
        points.append(bary@posed[face]);normals.append(bary@normal[face])
    normals=np.asarray(normals)
    normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-12)
    return np.asarray(points),normals


def pelvic_skin_triangles(native,matrices):
    return np.concatenate([pose_points(row,matrices)[np.asarray(row['faces'])]
        for row in native['meshes'] if row['name'] in ('Tri Groin 0','Tri Right Upper Leg')])


def body_skin_triangles(native,matrices):
    return np.concatenate([pose_points(row,matrices)[np.asarray(row['faces'])]
        for row in native['meshes'] if row['name'] not in ('Tri Chest 1','Tri Groin 1')])


def external_vertex_coverage(native,matrices,points,directions,cloth):
    covered=ray_hits(points,cloth,directions,maximum=500,front_facing=True)
    hidden=np.zeros(len(points),bool)
    if (~covered).any():
        hidden[~covered]=ray_hits(points[~covered],body_skin_triangles(native,matrices),
                                  directions[~covered],maximum=500,front_facing=True)
    return covered|hidden,covered,hidden


def pelvic_ray_inputs(native,panel):
    skin=next(row for row in native['meshes'] if row['name']=='Tri Groin 0')
    rest=np.asarray(skin['vertices'])
    roi=(abs(rest[:,0])<2.8)&(rest[:,1]>4)&(rest[:,2]>70)&(rest[:,2]<77.5)
    boundary=np.zeros(len(rest),bool)
    for loop in panel['openingLoops']:
        if loop['kind'] not in ('left_leg','right_leg'):continue
        distance=cKDTree(np.asarray(loop['baseSourcePoints'])).query(rest)[0]
        boundary|=distance<1e-5
    undefined=np.linalg.norm(geometric_vertex_normals(skin,rest,(384,816)),axis=1)<.5
    interior=roi&~boundary&~undefined
    return roi,interior,np.flatnonzero(roi&boundary).tolist(),np.flatnonzero(roi&undefined).tolist()


def undefined_pelvic_camera_guard(native,matrices,indices):
    body=pelvic_skin_triangles(native,matrices)
    skin=next(row for row in native['meshes'] if row['name']=='Tri Groin 0')
    cloth=next(row for row in native['meshes'] if row['name']=='Tri Groin 1')
    body_points=pose_points(skin,matrices);triangles=pose_points(cloth,matrices)[np.asarray(cloth['faces'])]
    result=[]
    for index in indices:
        rays=[]
        for axis in ((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1),(.7,1,.2),(-.7,1,.2)):
            direction=matrices['Bip01 Pelvis'][:3,:3]@np.asarray(axis);direction/=np.linalg.norm(direction)
            point=body_points[index][None]
            hidden=bool(ray_hits(point,body,direction,maximum=500,front_facing=True)[0])
            covered=bool(ray_hits(point,triangles,direction,maximum=500,front_facing=True)[0])
            rays.append({'localViewAxis':axis,'bodySelfOccluded':hidden,'clothOccluded':covered})
        result.append({'sourceVertex':index,'views':rays,
                       'visibleUncoveredViews':sum(not r['bodySelfOccluded'] and not r['clothOccluded'] for r in rays)})
    return result


def camera_facet_coverage(native,matrices,face_ids,barycentric,local_view,known=None,
                          *,skin_name='Tri Groin 0',cloth_name='Tri Groin 1',
                          view_bone='Bip01 Pelvis',source_samples=None):
    """Orthographic visible-skin depth guard matching the linen reviewer.

    Missing cloth counts only when a front-facing selected skin facet is not
    hidden by the other actual actor surfaces. All miss identities are kept.
    """
    skin=next(row for row in native['meshes'] if row['name']==skin_name)
    lower=next(row for row in native['meshes'] if row['name']==cloth_name)
    if source_samples is not None:
        face_ids=[r['face'] for r in source_samples]
    posed=pose_points(skin,matrices);triangles=posed[np.asarray(skin['faces'])[face_ids]]
    face_normals=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0])
    view=matrices[view_bone][:3,:3]@np.asarray(local_view);view/=np.linalg.norm(view)
    barycentric=np.asarray(barycentric)
    if source_samples is None:
        points=np.einsum('bi,fij->fbj',barycentric,triangles).reshape(-1,3)
        parent=np.repeat(face_ids,len(barycentric)).tolist()
        facing=np.repeat((face_normals@view)>1e-10,len(barycentric))
    else:
        points=np.einsum('fi,fij->fj',np.asarray([r['barycentric'] for r in source_samples]),triangles)
        parent=list(face_ids);facing=(face_normals@view)>1e-10
    if known is not None:
        source=posed[np.asarray(skin['faces'][known['sourceFace']])]
        point=np.asarray(known['referenceBarycentric'])@source
        points=np.vstack((points,point));parent.append(known['sourceFace'])
        n=np.cross(source[1]-source[0],source[2]-source[0])
        facing=np.r_[facing,n@view>1e-10]
    cloth=pose_points(lower,matrices)[np.asarray(lower['faces'])]
    covered=ray_hits(points,cloth,view,maximum=500,front_facing=True)
    other=np.concatenate([pose_points(row,matrices)[np.asarray(row['faces'])]
                           for row in native['meshes'] if row['name']!=cloth_name])
    hidden=np.zeros(len(points),bool);pending=facing&~covered
    if pending.any():hidden[pending]=ray_hits(points[pending],other,view,maximum=500,front_facing=True)
    exposed=pending&~hidden
    result={'sourceSamples':len(points),'frontFacingSourceSamples':int(facing.sum()),
            'clothCoveredFrontSamples':int((covered&facing).sum()),
            'otherActorOccludedClothMisses':int(hidden.sum()),'visibleUncoveredSamples':int(exposed.sum()),
            'visibleUncoveredSourceFaces':sorted({parent[i] for i in np.flatnonzero(exposed)}),
            'misses':[{'sourceFace':parent[i],'posedPoint':points[i].tolist()} for i in np.flatnonzero(exposed)]}
    if known is not None:
        occluded=bool(ray_hits(points[-1:],other,view,maximum=500,front_facing=True)[0])
        result['knownReference']={'sourceFace':known['sourceFace'],'frontFacing':bool(facing[-1]),
                                  'otherActorOccluded':occluded,'lowerOccluded':bool(covered[-1])}
    return result


def bed_review_cases(native,raw,fold_probe=False):
    """The existing bed KF/FK math, shared by front and rear camera audits."""
    from test_sleep_variants import sampler
    from bake_furniture_contacts import rig_fk
    channels,keys,at=sampler(raw)
    fk=rig_fk(native['bones'])
    inverse={name:np.linalg.inv(np.asarray(row['world'])) for name,row in native['bones'].items()}
    cases=[]
    for style,group in (('prone_side','requiembedsouth'),('supine','requiembedsouthsleep2')):
        start,loop_start,loop_stop,stop=[keys[group+': '+key] for key in ('start','loop start','loop stop','stop')]
        phases=[('entry65',start+.65*(loop_start-start)),
                ('loop_mid',(loop_start+loop_stop)/2),('rise65',loop_stop+.65*(stop-loop_stop))]
        if fold_probe and style=='prone_side':phases.append(('body_fold_probe',min(start+149/30,loop_start)))
        for phase,stamp in phases:
            world=fk({name:[at(name,c,stamp) for c in (0,1)] for name in channels})
            matrices={name:world[name]@inverse[name] for name in inverse}
            cases.append(dict(name=style+'_'+phase,group=group,time=float(stamp),matrices=matrices))
    return cases


def bed_patch_camera_report(native,reference,bank,bank_raw=None):
    """Replay the six reviewer poses through the existing KF/FK utilities."""
    raw=Path(bank).read_bytes() if bank_raw is None else bank_raw
    barycentric=[[i/9,j/9,(9-i-j)/9] for i in range(1,9) for j in range(1,9-i)]
    barycentric.append([1/3]*3);poses=[]
    for case in bed_review_cases(native,raw):
        for view,axis in (('oblique',[.55,.8,.2]),('underhem',[-.4,.35,-.85])):
            row=camera_facet_coverage(native,case['matrices'],reference['knownVisibleFaceIds'],
                                      barycentric,axis,reference)
            row.update(case=case['name'],group=case['group'],time=case['time'],view=view)
            poses.append(row)
    return {'scope':'Dense15proven-source-facet patch, six actual KF reviewer poses and two orthographic views; actual other actor surfaces depth-occlude selected skin',
            'sourceSamplesPerFace':len(barycentric),'bankSha256':hashlib.sha256(raw).hexdigest(),
            'historicalReferenceBankSha256':reference['animationSha256'],'poses':poses}


def rear_camera_report(native,raw,neutral_recipe):
    skin=next(row for row in native['meshes'] if row['name']=='Tri Groin 0')
    centroids=np.asarray(skin['vertices'])[np.asarray(skin['faces'])].mean(1)
    selected=np.flatnonzero((abs(centroids[:,0])<4.5)&(centroids[:,1]<-2)&
                            (centroids[:,2]>73)&(centroids[:,2]<81.2))
    barycentric=[[1/3]*3,[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]]
    cases=bed_review_cases(native,raw,fold_probe=True)
    cases.append(dict(name='neutral_a',group=None,time=None,matrices=recipe_matrices(native,neutral_recipe)))
    poses=[]
    for case in cases:
        for view,axis in (('rear',[0,-1,.15]),('rear_left',[-.65,-.8,.2]),('rear_right',[.65,-.8,.2])):
            row=camera_facet_coverage(native,case['matrices'],selected,barycentric,axis)
            row.update(case=case['name'],group=case['group'],time=case['time'],view=view);poses.append(row)
    return {'scope':'Actual source-body rear central facet ROI, three pelvis-relative rear views; six bed reviewer poses, exact source-fold frame and neutral A',
            'sourceSelection':'Native source facet centroids absX<4.5, Y<-2, 73<Z<81.2',
            'sourceFaces':selected.tolist(),'samplesPerSourceFace':len(barycentric),
            'bankSha256':hashlib.sha256(raw).hexdigest(),'poses':poses}


def rear_envelope_sections(native,neutral_recipe):
    matrices=recipe_matrices(native,neutral_recipe);report=[]
    xs=np.linspace(-4,4,21)
    for z in (74.5,75.75,77):
        profiles={}
        for name in ('Tri Groin 0','Tri Groin 1'):
            mesh=next(row for row in native['meshes'] if row['name']==name)
            triangles=pose_points(mesh,matrices)[np.asarray(mesh['faces'])];segments=[]
            for triangle in triangles:
                crossings=[]
                for a,b in ((0,1),(1,2),(2,0)):
                    if (triangle[a,2]-z)*(triangle[b,2]-z)<0:
                        crossings.append(triangle[a]+(triangle[b]-triangle[a])*
                                         (z-triangle[a,2])/(triangle[b,2]-triangle[a,2]))
                if len(crossings)==2:segments.append(crossings)
            segments=np.asarray(segments);curve=[]
            for x in xs:
                valid=(np.minimum(segments[:,0,0],segments[:,1,0])<=x)&\
                      (np.maximum(segments[:,0,0],segments[:,1,0])>=x)&\
                      (abs(segments[:,1,0]-segments[:,0,0])>1e-10)
                line=segments[valid]
                y=line[:,0,1]+(x-line[:,0,0])*(line[:,1,1]-line[:,0,1])/(line[:,1,0]-line[:,0,0])
                curve.append(float(y.min()))
            profiles[name]={'rearY':curve,'cleftDepth':curve[10]-(curve[0]+curve[-1])/2}
        report.append({'nativeHeight':z,'lateralX':xs.tolist(),'profiles':profiles})
    return report


def side_speck_camera_report(native,raw,reference):
    """Known image-proven seam specks and their mirrored source facets."""
    parents=sorted({r['face'] for r in reference['hits']})
    source_faces=sorted(set(parents+[i-431 for i in parents]))
    barycentric=[[i/9,j/9,(9-i-j)/9] for i in range(1,9) for j in range(1,9-i)]+[[1/3]*3]
    cases=bed_review_cases(native,raw);poses=[]
    for case in cases:
        for view,axis in (('rear_underhem_left',[-.4,-.35,-.85]),
                          ('rear_underhem_right',[.4,-.35,-.85]),('rear_oblique',[.55,-.8,.2])):
            row=camera_facet_coverage(native,case['matrices'],source_faces,barycentric,axis)
            row.update(case=case['name'],time=case['time'],view=view);poses.append(row)
    known=[];case=next(r for r in cases if r['name']==reference['case'])
    for hit in reference['hits']:
        selected=dict(sourceFace=hit['face'],referenceBarycentric=hit['barycentric'])
        row=camera_facet_coverage(native,case['matrices'],[],[[1/3]*3],[-.4,-.35,-.85],selected)
        row.update(sourceFace=hit['face'],originalPixel=hit['pixel']);known.append(row)
    return {'scope':'Eight seam source facets (four image-proven and four mirrors),29samples each,18rear/underhem bed views; six exact historical pixel witnesses',
            'historicalNativeSha256':reference['nativeSha'],'sourceFaces':source_faces,
            'bankSha256':hashlib.sha256(raw).hexdigest(),'poses':poses,'knownPixels':known}


def panel_coverage_and_orientation(native,panel,matrices):
    cloth=next(row for row in native['meshes'] if row['name']=='Tri Groin 1')
    count=panel['sourceSurfaceFaceCount'];faces=np.asarray(cloth['faces'])[:count]
    support,normals=panel_support(native,panel,matrices)
    posed=pose_points(cloth,matrices);outer=posed[faces]
    source=support[faces]
    skin=next(row for row in native['meshes'] if row['name']==panel['sourceSkinMesh'])
    parent_faces=np.asarray(skin['faces'])[panel['sourceSurfaceFaceIndices']]
    source_parent=pose_points(skin,matrices)[parent_faces]
    expected=np.cross(source_parent[:,1]-source_parent[:,0],source_parent[:,2]-source_parent[:,0])
    actual=np.cross(outer[:,1]-outer[:,0],outer[:,2]-outer[:,0])
    source_clipped=np.cross(source[:,1]-source[:,0],source[:,2]-source[:,0])
    clipped_area=np.linalg.norm(source_clipped,axis=1)
    actual_area=np.linalg.norm(actual,axis=1)
    length=np.linalg.norm(expected,axis=1)*actual_area
    valid=length>1e-10;cosine=(expected*actual).sum(1)/np.maximum(length,1e-20)
    parents=np.asarray(panel['sourceSurfaceFaceIndices'])
    selected=np.arange(count)
    if panel.get('surfaceRefinement'):
        # Contact rays are diagnostic. Refinement adds density to the same
        # original support facets, so keep one deterministic child per parent;
        # orientation and area checks below still inspect every actual face.
        selected=np.sort(np.unique(parents,return_index=True)[1])
    body_points=source[selected].mean(1);direction=expected[selected].copy()
    direction/=np.maximum(np.linalg.norm(direction,axis=1)[:,None],1e-12)
    closed=posed[np.asarray(cloth['faces'])]
    valid_direction=((np.linalg.norm(expected,axis=1)>1e-10)&(clipped_area>1e-10))[selected]
    covered=ray_hits(body_points,closed,direction,maximum=5,front_facing=True)
    hidden=np.zeros(len(covered),bool)
    misses=~covered&valid_direction
    if misses.any():hidden[misses]=ray_hits(body_points[misses],body_skin_triangles(native,matrices),
                                           direction[misses],maximum=500,front_facing=True)
    exposed=misses&~hidden
    flips=(cosine<0)&valid
    bridge=np.asarray(panel.get('rearBridge',{}).get('rearwardDisplacement',[0]*len(support)))
    bridge_faces=(bridge[faces]>.01).any(1)
    return {'panelSamples':len(selected),'panelSourceFacetsTotal':count,
        'panelDiagnosticRaySelection':'One earliest child per original source parent' if len(selected)<count else 'Every clipped source facet',
        'panelUncovered':int(exposed.sum()),
        'panelRawClothUncovered':int(misses.sum()),'panelBodySelfOccluded':int(hidden.sum()),
        'panelRawClothMissOwnFaces':selected[misses].tolist(),
        'panelRawClothMissSourceFaces':parents[selected][misses].tolist(),
        'panelUndefinedSourceDirections':int((~valid_direction).sum()),
        'panelMissSourceFaces':parents[selected][exposed].tolist(),
        'panelMissOwnFaces':selected[exposed].tolist(),
        'panelOccludedSourceFaces':parents[selected][hidden].tolist(),
        'outerFaces':count,'sourceDegenerateFaces':int((~valid).sum()),
        'sourceRelativeCollapsedFaces':int(((clipped_area>1e-10)&(actual_area<1e-10)).sum()),
        'sourceRelativeOuterFaceFlips':int(((cosine<0)&valid).sum()),
        'sourceRelativeFlippedOwnFaces':np.flatnonzero(flips).tolist(),
        'sourceRelativeFlippedSourceFaces':parents[flips].tolist(),
        'sourceRelativeFlipsOutsideRearBridge':int((flips&~bridge_faces).sum()),
        'sourceRelativeFlipsInsideRearBridge':int((flips&bridge_faces).sum()),
        'minimumSourceRelativeNormalDot':float(cosine[valid].min()) if valid.any() else None}


def closed_shell_stats(points,faces):
    """Geometric weld audit independent of authoring topology bookkeeping."""
    points=np.asarray(points);faces=np.asarray(faces,dtype=int)
    parent=np.arange(len(points))
    def find(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]];i=parent[i]
        return i
    for a,b in cKDTree(points).query_pairs(1e-4):
        a,b=find(a),find(b)
        if a!=b:parent[b]=a
    welded=np.asarray([find(i) for i in range(len(points))]);triangles=welded[faces]
    directed=Counter((int(a),int(b)) for face in triangles for a,b in zip(face,np.roll(face,-1)))
    undirected=Counter()
    for (a,b),count in directed.items():undirected[tuple(sorted((a,b)))]+=count
    xyz=points[faces];area=np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1)
    volume=float(np.einsum('ij,ij->i',xyz[:,0],np.cross(xyz[:,1],xyz[:,2])).sum()/6)
    return {'geometricBoundaryEdges':sum(count==1 for count in undirected.values()),
        'nonmanifoldEdges':sum(count!=2 for count in undirected.values()),
        'inconsistentlyOrientedEdges':sum(directed[(a,b)]!=directed[(b,a)] for a,b in undirected),
        'degenerateFaces':int((area<1e-10).sum()),'signedVolume':volume}


def paired_surface_stats(mesh,count,face_count):
    points=np.asarray(mesh['vertices']);faces=np.asarray(mesh['faces'])
    normals=np.asarray(mesh['normals']);uv=np.asarray(mesh['uv'])
    dimensions=len(points)==2*count and len(faces)==2*face_count
    weights={bone:dict(entries) for bone,entries in mesh['weights'].items()}
    exact_weights=dimensions and all(
        {i:value for i,value in values.items() if i<count}==
        {i-count:value for i,value in values.items() if i>=count} for values in weights.values())
    pairs={'dimensions':dimensions,'coincidentPositions':dimensions and np.array_equal(points[:count],points[count:]),
        'oppositeNormals':dimensions and np.array_equal(normals[:count],-normals[count:]),
        'identicalUV':dimensions and np.array_equal(uv[:count],uv[count:]),
        'identicalWeights':exact_weights,
        'oppositeFaces':dimensions and np.array_equal(faces[:face_count],faces[face_count:,::-1]-count)}
    # Count actual geometric opening loops independently of source metadata.
    parent=np.arange(count)
    def find(i):
        while parent[i]!=i:parent[i]=parent[parent[i]];i=parent[i]
        return i
    for a,b in cKDTree(points[:count]).query_pairs(1e-4):
        a,b=find(a),find(b)
        if a!=b:parent[b]=a
    welded=np.asarray([find(i) for i in range(count)])
    edges=Counter(tuple(sorted((int(a),int(b)))) for face in welded[faces[:face_count]]
                  for a,b in zip(face,np.roll(face,-1)))
    graph={}
    for (a,b),n in edges.items():
        if n==1:graph.setdefault(a,set()).add(b);graph.setdefault(b,set()).add(a)
    pending=set(graph);components=[]
    while pending:
        todo=[pending.pop()];component=set(todo)
        while todo:
            for other in graph[todo.pop()]:
                if other in pending:pending.remove(other);component.add(other);todo.append(other)
        components.append(len(component))
    pairs.update(logicalOpeningSizes=sorted(components),
                 irregularBoundaryVertices=sum(len(v)!=2 for v in graph.values()),
                 nonmanifoldOuterEdges=sum(n>2 for n in edges.values()))
    return pairs


def ray_hits(points,triangles,direction=(0,1,0),maximum=15,front_facing=False):
    a,b,c=triangles[:,0],triangles[:,1],triangles[:,2]
    edge1,edge2=b-a,c-a;direction=np.asarray(direction)
    result=[]
    for index,point in enumerate(points):
        ray=direction[index] if direction.ndim==2 else direction
        pv=np.cross(ray,edge2);det=(edge1*pv).sum(1)
        safe=np.where(abs(det)>1e-10,det,1)
        tv=point-a;u=(tv*pv).sum(1)/safe;q=np.cross(tv,edge1)
        v=(q*ray).sum(1)/safe;t=(edge2*q).sum(1)/safe
        facing=(det<-1e-10) if front_facing else (abs(det)>1e-10)
        valid=facing&(u>=-1e-6)&(v>=-1e-6)&(u+v<=1+1e-6)&(t>1e-5)&(t<maximum)
        result.append(bool(valid.any()))
    return np.asarray(result)


def posed_normals(mesh,matrices):
    original=np.asarray(mesh['normals']);result=np.zeros_like(original)
    for bone,rows in mesh['weights'].items():
        if not rows:continue
        a=np.asarray(rows);ids=a[:,0].astype(int)
        result[ids]+=(original[ids]@matrices[bone][:3,:3].T)*a[:,1,None]
    return result/np.maximum(np.linalg.norm(result,axis=1)[:,None],1e-10)


def geometric_vertex_normals(mesh,posed,excluded_faces=()):
    """Area-weighted actual posed facets, independent of shader normals."""
    faces=np.asarray(mesh['faces']);keep=np.ones(len(faces),dtype=bool)
    if excluded_faces:keep[list(excluded_faces)]=False
    faces=faces[keep];triangles=np.asarray(posed)[faces]
    normal=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0])
    result=np.zeros_like(posed)
    for column in range(3):np.add.at(result,faces[:,column],normal)
    return result/np.maximum(np.linalg.norm(result,axis=1)[:,None],1e-12)


def posterior_top_edge_report(native,garments,recipes):
    """Actual native upper core vertices, using the existing posed skinning.

    The rear sample is selected once in rest space. Core grid metadata only
    locates its final row; no fitting/height or binding function is reused.
    A vertical span measures levelness, while a fitted-line residual separates
    curvature from a uniformly tilted straight edge.
    """
    cloth=next(row for row in native['meshes'] if row['name']=='Tri Chest 1')
    core=next(row for row in garments['meshes'] if row['name']=='Chest linen continuous wrap')
    rows,columns=core['midSurfaceGridShape']
    top=np.arange((rows-1)*columns,rows*columns)
    points=np.asarray(cloth['vertices'])[top]
    directions=points[:,:2]-[0,.75]
    cosine=directions[:,1]/np.linalg.norm(directions,axis=1)
    selected=(cosine<-.15)&(abs(points[:,0])<=12)
    indices=top[selected]
    centre=abs(points[selected,0])<1
    report={}
    for pose in ('t','a','raised'):
        actual=pose_points(cloth,recipe_matrices(native,recipes[pose]))[indices]
        x,z=actual[:,0],actual[:,2]
        design=np.column_stack((np.ones(len(x)),x))
        residual=z-design@np.linalg.lstsq(design,z,rcond=None)[0]
        report[pose]={'samples':len(z),'leftSamples':int((x<-2).sum()),
                      'rightSamples':int((x>2).sum()),'minimumZ':float(z.min()),
                      'maximumZ':float(z.max()),'heightSpan':float(np.ptp(z)),
                      'centreBackMinimumZ':float(z[centre].min()),
                      'centreBackMaximumZ':float(z[centre].max()),
                      'maximumDeviationFromStraightLine':float(abs(residual).max())}
    return report


def sampled_skin_clearance(native,garments,recipes,pose_override=None,matrix_override=None):
    """Nearest actual skin triangles at matched inner-cloth material samples.

    This diagnostic does not use the fitting radius/projection routines. The
    signed distance uses the nearest skin triangle's interpolated normal and
    is only an indicator at open seams/concavities, not collision acceptance.
    """
    meshes={row['name']:row for row in native['meshes']}
    report={}
    for group,slot,skin_names,poses in (
        ('chest','Tri Chest 1',('Tri Chest 0',),('a','raised')),
        ('hips','Tri Groin 1',('Tri Groin 0','Tri Right Upper Leg'),('a',))):
        core=next((row for row in garments['meshes'] if row['name']==group.title()+' linen continuous wrap'),None)
        if core is None:continue  # V4 has a body-following pelvic shell, not a skirt grid.
        rows,columns=core['midSurfaceGridShape'];count=rows*columns
        # The native core preserves outer grid, inner grid, then thickness
        # walls. Sample the inner lane at equal material fractions in V2/V3.
        rr=np.rint(np.linspace(.12,.9,6)*(rows-1)).astype(int)
        cc=np.rint(np.arange(24)/24*(columns-1)).astype(int)
        indices=(count+rr[:,None]*columns+cc).ravel()
        for pose in poses if pose_override is None else pose_override:
            matrices=(matrix_override[pose] if matrix_override is not None
                      else recipe_matrices(native,recipes[pose]))
            points=pose_points(meshes[slot],matrices)[indices]
            rest_points=np.asarray(meshes[slot]['vertices'])[indices]
            triangles=[];normals=[]
            for name in skin_names:
                skin=meshes[name];faces=np.asarray(skin['faces'])
                triangles.extend(pose_points(skin,matrices)[faces])
                normals.extend(posed_normals(skin,matrices)[faces])
            triangles=np.asarray(triangles);normals=np.asarray(normals)
            a,b,c=triangles[:,0],triangles[:,1],triangles[:,2]
            ab,ac=b-a,c-a
            aa=(ab*ab).sum(1);bb=(ab*ac).sum(1);ccdot=(ac*ac).sum(1)
            determinant=aa*ccdot-bb*bb
            distances=[];signed=[];nearest_points=[]
            for point in points:
                ap=point-a;d=(ap*ab).sum(1);e=(ap*ac).sum(1)
                v=(ccdot*d-bb*e)/np.maximum(determinant,1e-20)
                w=(aa*e-bb*d)/np.maximum(determinant,1e-20)
                bary=np.column_stack((1-v-w,v,w))
                positions=[np.einsum('ni,nij->nj',bary,triangles)]
                coefficients=[bary]
                for i,j in ((0,1),(1,2),(2,0)):
                    delta=triangles[:,j]-triangles[:,i]
                    u=np.clip(((point-triangles[:,i])*delta).sum(1)/np.maximum((delta*delta).sum(1),1e-20),0,1)
                    bc=np.zeros((len(triangles),3));bc[:,i]=1-u;bc[:,j]=u
                    positions.append(triangles[:,i]+u[:,None]*delta);coefficients.append(bc)
                positions=np.stack(positions,axis=1);coefficients=np.stack(coefficients,axis=1)
                squared=((positions-point)**2).sum(2)
                squared[(bary<0).any(1)|(determinant<1e-20),0]=np.inf
                face,candidate=np.unravel_index(squared.argmin(),squared.shape)
                nearest=positions[face,candidate];normal=coefficients[face,candidate]@normals[face]
                normal/=max(np.linalg.norm(normal),1e-12)
                distances.append(float(np.sqrt(squared[face,candidate])))
                signed.append(float((point-nearest)@normal))
                nearest_points.append(nearest.tolist())
            distance=np.asarray(distances);sign=np.asarray(signed)
            report[group+'_'+pose]={'samples':len(points),'minimumDistance':float(distance.min()),
                'medianDistance':float(np.median(distance)),'percentile90Distance':float(np.percentile(distance,90)),
                'maximumDistance':float(distance.max()),'minimumSignedNormalGap':float(sign.min()),
                'signedGapBelowMinus0_01':int((sign<-.01).sum()),
                'negativeSamples':[{'nativeCoreVertex':int(indices[i]),'restPoint':rest_points[i].tolist(),
                    'posedPoint':points[i].tolist(),'nearestSkinPoint':nearest_points[i],
                    'signedNormalGap':float(sign[i])} for i in np.flatnonzero(sign<-.01)]}
    return report


def posed_coverage(native):
    parts={row['name']:row for row in native['meshes']}
    chest=parts['Tri Chest 0'];uv=np.asarray(chest['uv'])*2048
    targets=np.minimum(np.linalg.norm(uv-[900,350],axis=1),np.linalg.norm(uv-[1145,350],axis=1))<15
    pelvis=parts['Tri Groin 0'];p=np.asarray(pelvis['vertices'])
    pelvic=(abs(p[:,0])<2.8)&(p[:,1]>4)&(p[:,2]>70)&(p[:,2]<77.5)
    thigh=parts['Tri Right Upper Leg'];tp=np.asarray(thigh['vertices']);tn=np.asarray(thigh['normals'])
    thigh_roi=(abs(tp[:,0])<8)&(tp[:,1]>3.5)&(tp[:,2]>67.8)&(tp[:,2]<70)&(tn[:,1]>.4)
    report={}
    panel=pelvic_panel() if 'GARMENTS' in globals() else None
    if panel is not None:
        _,interior,boundary_ids,undefined_ids=pelvic_ray_inputs(native,panel)
        active=interior[pelvic]
    for name in ('t','a','raised','stride','sit'):
        matrices=recipe_matrices(native,RECIPES[name])
        chest_cloth=parts['Tri Chest 1'];hip_cloth=parts['Tri Groin 1']
        ct=pose_points(chest_cloth,matrices)[np.asarray(chest_cloth['faces'])]
        ht=pose_points(hip_cloth,matrices)[np.asarray(hip_cloth['faces'])]
        cr=ray_hits(pose_points(chest,matrices)[targets],ct)
        pelvic_points=pose_points(pelvis,matrices)
        smooth=posed_normals(pelvis,matrices)[pelvic]
        normal=geometric_vertex_normals(pelvis,pelvic_points,(384,816))[pelvic] if panel is not None else smooth
        geometric_coverage=ray_hits(pelvic_points[pelvic],ht,normal)
        if panel is not None:
            pr,interior_cloth,interior_hidden=external_vertex_coverage(native,matrices,
                pelvic_points[pelvic][active],normal[active],ht)
        else:pr=geometric_coverage
        smooth_coverage=ray_hits(pelvic_points[pelvic],ht,smooth)
        # Guard the anterior patch where the earlier hem visibly cut the thigh.
        # An inner-thigh normal can leave through the open leg hem even when
        # cloth covers the front; it is not a closed-garment containment test.
        # The seated hem intentionally rises above this upper-thigh patch;
        # pelvic modesty there is guarded separately by the hidden liner.
        tr=ray_hits(pose_points(thigh,matrices)[thigh_roi],ht,(0,1,0)) if name!='sit' and panel is None else np.array([],dtype=bool)
        report[name]={'chestSamples':int(len(cr)),'chestUncovered':int((~cr).sum()),
                      'pelvicSamples':int(pelvic.sum()),'pelvicUncovered':int((~pr).sum()),
                      'thighSamples':int(len(tr)),'thighUncovered':int((~tr).sum())}
        if panel is not None:
            report[name].update(panel_coverage_and_orientation(native,panel,matrices))
            camera=undefined_pelvic_camera_guard(native,matrices,undefined_ids)
            report[name].update(pelvicNormalMode='Actual posed interior incident facets;38originalpoints retained, exact leg rims/undefined opposedflap classified separately',
                pelvicInteriorSamples=int(active.sum()),pelvicBoundarySourceVertices=boundary_ids,
                pelvicUndefinedGeometrySourceVertices=undefined_ids,
                pelvicUndefinedCameraGuard=camera,
                pelvicUndefinedCameraExposures=sum(row['visibleUncoveredViews'] for row in camera),
                pelvicInteriorRawClothUncovered=int((~interior_cloth).sum()),
                pelvicInteriorBodySelfOccluded=int(interior_hidden.sum()),
                pelvicInteriorRawClothMissSourceVertices=np.flatnonzero(pelvic)[active][~interior_cloth].tolist(),
                pelvicInteriorBodySelfOccludedSourceVertices=np.flatnonzero(pelvic)[active][interior_hidden].tolist(),
                pelvicSmoothNormalUncovered=int((~smooth_coverage).sum()),
                pelvicGeometryRayDiagnosticMisses=np.flatnonzero(pelvic)[~geometric_coverage].tolist(),
                pelvicMissSourceVertices=np.flatnonzero(pelvic)[active][~pr].tolist(),
                pelvicSmoothMissSourceVertices=np.flatnonzero(pelvic)[~smooth_coverage].tolist())
    return report


class UnderwearChecks(unittest.TestCase):
    def test_all_skin_native_records_and_fp_assets_are_exact(self):
        for file,parts in SKIN.items():
            native=_native_surface_blocks((MODEL_ROOT/file).read_bytes())
            for name,blocks in parts.items():
                for index,expected in blocks.items():
                    self.assertEqual(hashlib.sha256(native['records'][int(index)]).hexdigest(),expected,(file,name,index))
        if REVISION>=4:
            for file,blocks in UPPER.items():
                native=_native_surface_blocks((MODEL_ROOT/file).read_bytes())
                mutable=set()
                if 'Tri Chest 1' in PROFILE.get('modifiedNativeSlots',[]):
                    shape=native['shapes']['Tri Chest 1']
                    mutable={shape['geometry'],shape['instance'],native['instances'][shape['instance']]['data']}
                for index,expected in blocks.items():
                    if int(index) in mutable:continue
                    if REVISION<5 and int(index) not in (2,3,4,5):continue
                    self.assertEqual(hashlib.sha256(native['records'][int(index)]).hexdigest(),expected,
                                     (file,'Unchanged upper assembly/shared property',index))
        if REVISION>=5:
            for file,blocks in NON_LOWER.items():
                native=_native_surface_blocks((MODEL_ROOT/file).read_bytes())
                mutable=set()
                if 'Tri Chest 1' in PROFILE.get('modifiedNativeSlots',[]):
                    shape=native['shapes']['Tri Chest 1']
                    mutable={shape['geometry'],shape['instance'],native['instances'][shape['instance']]['data']}
                for index,expected in blocks.items():
                    if int(index) in mutable:continue
                    self.assertEqual(hashlib.sha256(native['records'][int(index)]).hexdigest(),expected,
                                     (file,'Unchanged non-lower native record',index))
        if 'Tri Chest 1' in PROFILE.get('modifiedNativeSlots',[]):
            before=json.loads((EVIDENCE/'previous_v6_native_body.json').read_text())
            current=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
            old=next(r for r in before['meshes'] if r['name']=='Tri Chest 1')
            new=next(r for r in current['meshes'] if r['name']=='Tri Chest 1')
            points=np.asarray(old['vertices']);radial=points[:,:2]-[0.,PROFILE['sectionAxisY']]
            mask=radial[:,1]/np.maximum(np.linalg.norm(radial,axis=1),1e-12)>.4
            self.assertGreater(int(mask.sum()),1000)
            for field in ('vertices','normals'):
                np.testing.assert_array_equal(np.asarray(new[field])[mask],np.asarray(old[field])[mask],err_msg='Preserved anterior upper '+field)
            for bone in set(old['weights'])|set(new['weights']):
                previous=np.zeros(len(points));actual=np.zeros(len(points))
                for i,w in old['weights'].get(bone,[]):previous[i]=w
                for i,w in new['weights'].get(bone,[]):actual[i]=w
                np.testing.assert_array_equal(actual[mask],previous[mask],err_msg='Preserved anterior upper binding '+bone)
        for file,expected in BEFORE.items():
            if file.endswith('.dds') or file.endswith('.1st.nif') or file.endswith('.omwaddon'):
                self.assertEqual(hashlib.sha256((COMPONENT/file).read_bytes()).hexdigest(),expected,file)

    def test_clothes_have_the_selected_compact_shape_and_new_texture(self):
        texture=COMPONENT/FIT['nativeTexture']
        dds=texture.read_bytes()
        self.assertEqual(dds[:4],b'DDS ')
        self.assertEqual(dds[84:88],b'DXT1')
        resolution=FIT['nativeTextureResolution']
        self.assertEqual(struct.unpack_from('<II',dds,12),(resolution,resolution))
        self.assertEqual(struct.unpack_from('<I',dds,28)[0],int(np.log2(resolution))+1)
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        for row in native['meshes']:
            if row['name'] not in ('Tri Chest 1','Tri Groin 1'):continue
            self.assertEqual(row['sourceTexture'].replace('\\','/'),FIT['nativeTexture'])
            self.assertTrue(row['renderState']['oneSided'])
            self.assertGreater(len(row['vertices']),300 if REVISION>=4 else 1000)
        meshes=GARMENTS['meshes'];self.assertEqual(len(meshes),sum(map(len,PROFILE['nativeGarmentLayout'].values())) if REVISION>=4 else 10)
        for row in meshes:
            z=np.asarray(row['vertices'])[:,2]
            if row['garmentGroup']=='chest':self.assertLess(float(np.ptp(z)),11)
            if row['name']=='Hips linen continuous wrap':
                self.assertLess(float(np.ptp(z)),18 if CONCEPT_FIT else 14)

    def test_native_clothes_match_all_authored_pieces_and_complete_weights(self):
        expected=combined_clothes()
        for variant in DELIVERY['variants']:
            native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/(variant['code']+'_f.nif'))
            meshes={row['name']:row for row in native['meshes']}
            for name,wanted in expected.items():
                actual=meshes[name]
                for key in ('vertices','normals','uv'):
                    np.testing.assert_allclose(actual[key],np.asarray(wanted[key],dtype=np.float32),
                                               rtol=0,atol=1e-6,err_msg=(variant['code'],name,key))
                np.testing.assert_array_equal(actual['faces'],wanted['faces'])
                bones={bone for bone,entries in wanted['weights'].items() if entries}
                self.assertEqual({bone for bone,entries in actual['weights'].items() if entries},bones)
                for bone in bones:
                    target=dict(wanted['weights'][bone]);observed=dict(actual['weights'][bone])
                    self.assertEqual(set(observed),set(target),(variant['code'],name,bone))
                    indices=sorted(target)
                    np.testing.assert_allclose([observed[i] for i in indices],
                                               np.asarray([target[i] for i in indices],dtype=np.float32),
                                               rtol=0,atol=1e-7,err_msg=(variant['code'],name,bone))

    def test_concept_front_back_heights_and_raised_hip_edge(self):
        if not CONCEPT_FIT:self.skipTest('Front/back boundary revision belongs to concept-fit V2')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        meshes={row['name']:row for row in native['meshes']}
        # The first own piece in each native slot is the continuous core.
        # Inspect decoded native positions, not the garment height function.
        chest_core=next(row for row in GARMENTS['meshes'] if row['name']=='Chest linen continuous wrap')
        hip_core=pelvic_panel() if REVISION>=4 else next(row for row in GARMENTS['meshes'] if row['name']=='Hips linen continuous wrap')
        chest=np.asarray(meshes['Tri Chest 1']['vertices'])[:len(chest_core['vertices'])]
        hips=np.asarray(meshes['Tri Groin 1']['vertices'])[:len(hip_core['vertices'])]
        centre=abs(chest[:,0])<1
        front=float(chest[centre&(chest[:,1]>.75),2].max())
        back=float(chest[centre&(chest[:,1]<.75),2].max())
        self.assertGreaterEqual(front,106.2);self.assertLessEqual(front,107.5)
        self.assertGreaterEqual(back,104);self.assertLessEqual(back,105.3)
        self.assertGreater(front-back,1.2)
        hip_top=float(hips[:,2].max())
        self.assertGreaterEqual(hip_top,82);self.assertLessEqual(hip_top,84.2)
        hip_front=hips[(abs(hips[:,0])<1)&(hips[:,1]>.75)]
        self.assertGreater(len(hip_front),2)
        # The current frozen body's navel is around native Z85; the raised
        # cloth remains below it rather than becoming an abdominal belt.
        self.assertLess(float(hip_front[:,2].max()),85)

    def test_posterior_upper_edge_is_level_in_neutral_a_pose(self):
        if REVISION<3:self.skipTest('Level posterior edge belongs to closer-fit V3')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        current=posterior_top_edge_report(native,GARMENTS,RECIPES)
        before=json.loads((EVIDENCE/'before_native_body.json').read_text())
        prior_garments=BASELINE_GARMENTS
        previous=posterior_top_edge_report(before,prior_garments,RECIPES)
        (REPORTS/'posterior_edge.json').write_text(json.dumps({
            'scope':'Actual native core upper-row rest posterior cos<-.15 and absX<=12; neutral A levelness, other poses reported',
            'maximumAllowedNeutralAHeightSpan':.05,
            'raisedPose':'Report natural arm-follow deformation; a rigid horizontal raised edge is not required',
            BASELINE_PHASE:previous,'current':current},indent=2)+'\n')
        # Clearance is reported independently and is not a collision gate:
        # convex bridges and intentional textile folds have nonzero spacing.
        (REPORTS/'sampled_skin_clearance.json').write_text(json.dumps({
            'scope':'144 matched inner-core material samples per region/pose, actual nearest skin triangles; diagnostics only',
            'signedDistanceLimitations':'Interpolated nearest-skin normal sign is approximate near open seams/concavities; not global intersection acceptance',
            BASELINE_PHASE:sampled_skin_clearance(before,prior_garments,RECIPES),
            'current':sampled_skin_clearance(native,GARMENTS,RECIPES)},indent=2)+'\n')
        # The posterior source-follow refit changes the static rest cut to
        # retain the requested straight boundary in neutral A. T/raised then
        # follow the skin naturally rather than fixing the band to the torso.
        height_pose='a' if PROFILE['chestBinding'].get('posteriorArmRetention') else 't'
        self.assertAlmostEqual(current[height_pose]['centreBackMinimumZ'],104.8,places=3)
        self.assertAlmostEqual(current[height_pose]['centreBackMaximumZ'],104.8,places=3)
        for pose in ('a','raised'):
            row=current[pose]
            self.assertGreaterEqual(row['samples'],20)
            self.assertGreater(row['leftSamples'],5);self.assertGreater(row['rightSamples'],5)
        self.assertLessEqual(current['a']['heightSpan'],.05,current['a'])
        # A real displaced native edge vertex must break the levelness gate.
        cloth=next(row for row in native['meshes'] if row['name']=='Tri Chest 1')
        core=next(row for row in GARMENTS['meshes'] if row['name']=='Chest linen continuous wrap')
        rows,columns=core['midSurfaceGridShape'];first=(rows-1)*columns
        back=next(i for i in range(first,rows*columns)
                  if abs(cloth['vertices'][i][0])<1 and cloth['vertices'][i][1]<.75)
        cloth['vertices'][back][2]+=2
        negative=posterior_top_edge_report(native,GARMENTS,RECIPES)
        self.assertGreater(negative['a']['heightSpan'],.05)

    def test_chest_and_pelvis_stay_covered_in_five_existing_poses(self):
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        report=posed_coverage(native)
        (REPORTS/'posed_coverage.json').write_text(json.dumps(report,indent=2)+'\n')
        for pose,row in report.items():
            self.assertGreater(row['chestSamples'],20);self.assertGreater(row['pelvicSamples'],10)
            if pose!='sit' and REVISION<4:self.assertGreater(row['thighSamples'],0)
            self.assertEqual(row['chestUncovered'],0,(pose,row))
            self.assertEqual(row['pelvicUncovered'],0,(pose,row))
            self.assertEqual(row['thighUncovered'],0,(pose,row))
            if REVISION>=4:
                panel=pelvic_panel()
                expected_samples=len(set(panel['sourceSurfaceFaceIndices'])) if panel.get('surfaceRefinement') else panel['sourceSurfaceFaceCount']
                self.assertEqual(row['panelSamples'],expected_samples)
                self.assertEqual(row['panelSourceFacetsTotal'],panel['sourceSurfaceFaceCount'])
                self.assertEqual(row['pelvicInteriorSamples'],33)
                self.assertEqual(row['pelvicBoundarySourceVertices'],[41,67,292,318])
                self.assertEqual(row['pelvicUndefinedGeometrySourceVertices'],[252])
                self.assertEqual(row['pelvicUndefinedCameraExposures'],0,row)
                # Retain all850 matched source-facet ray misses as contact
                # diagnostics. They are not a global intersection certificate;
                # visible interior/body coverage has its separate strict gates.
                self.assertEqual(row['sourceRelativeFlipsOutsideRearBridge'] if REVISION>=5 else
                                 row['sourceRelativeOuterFaceFlips'],0,(pose,row))
                self.assertEqual(row['sourceRelativeCollapsedFaces'],0,(pose,row))
        # Removing real cloth faces must expose the guarded skin samples.
        broken=next(row for row in native['meshes'] if row['name']=='Tri Chest 1')
        broken['vertices']=(np.asarray(broken['vertices'])+[0,-40,0]).tolist()
        negative=posed_coverage(native)
        self.assertGreater(negative['a']['chestUncovered'],0)

    def test_chest_clearance_samples_do_not_cut_skin_in_a_and_raised(self):
        if REVISION<3:self.skipTest('Tighter-fit contact regression belongs to V3')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        current=sampled_skin_clearance(native,GARMENTS,RECIPES)
        # Reproduce the rejected rigid-posterior binding on real native
        # vertices/weights. The static source shape and all skin stay exact.
        # Moving rear/side arm mass to Spine2 must expose the raised cut.
        broken=copy.deepcopy(native)
        cloth=next(row for row in broken['meshes'] if row['name']=='Tri Chest 1')
        posterior=np.asarray(cloth['vertices'])[:,1]<=.75
        redirected=np.zeros(len(posterior));weights={}

        def arm_descendant(bone):
            while bone:
                if bone in ('Bip01 L Clavicle','Bip01 R Clavicle'):return True
                bone=broken['bones'][bone]['parent']
            return False

        for bone,entries in cloth['weights'].items():
            kept=[];redirect_arm=arm_descendant(bone)
            for index,value in entries:
                if redirect_arm and posterior[index]:redirected[index]+=value
                else:kept.append([index,value])
            weights[bone]=kept
        target=dict(weights.get('Bip01 Spine2',[]))
        for index,value in enumerate(redirected):
            if value>0:target[index]=target.get(index,0)+float(value)
        weights['Bip01 Spine2']=[[index,value] for index,value in sorted(target.items())]
        cloth['weights']=weights
        negative=sampled_skin_clearance(broken,GARMENTS,RECIPES)
        report={'scope':'Bounded144nativeinner-core samples perA/raisedpose; no global cloth/skin collision claim',
            'minimumAllowedSignedNormalGap':-.01,
            'current':{pose:current['chest_'+pose] for pose in ('a','raised')},
            'rejectedRigidPosteriorBindingControl':negative['chest_raised']}
        (REPORTS/'chest_clearance_gate.json').write_text(json.dumps(report,indent=2)+'\n')
        for pose in ('a','raised'):
            row=current['chest_'+pose]
            self.assertEqual(row['samples'],144)
            self.assertEqual(row['signedGapBelowMinus0_01'],0,(pose,row))
        self.assertGreater(negative['chest_raised']['signedGapBelowMinus0_01'],0)
        self.assertLess(negative['chest_raised']['minimumSignedNormalGap'],-.01)

    def test_lower_body_side_coverage_is_closed_or_hidden(self):
        if REVISION>=4:
            native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
            cloth=next(row for row in native['meshes'] if row['name']=='Tri Groin 1')
            panel=pelvic_panel();count=panel['sourceSurfaceVertexCount'];outer_faces=panel['outerFaceCount']
            points=np.asarray(cloth['vertices']);faces=np.asarray(cloth['faces'])
            thin=PROFILE.get('lowerLoincloth',{}).get('mode')=='thin_paired'
            if thin:
                self.assertEqual(panel['surfaceMode'],'thin_paired')
                self.assertTrue(panel['pairedBackfaces']);self.assertFalse(panel['thicknessGeometry'])
                self.assertEqual(panel['wallVertexCount'],0)
                paired=copy.deepcopy(cloth)
                for field in ('vertices','normals','uv'):paired[field]=paired[field][:2*count]
                paired['faces']=paired['faces'][:2*outer_faces]
                paired['weights']={bone:[[i,w] for i,w in entries if i<2*count] for bone,entries in paired['weights'].items()}
                stats=paired_surface_stats(paired,count,outer_faces)
                for name in ('dimensions','coincidentPositions','oppositeNormals','identicalUV','identicalWeights','oppositeFaces'):
                    self.assertTrue(stats[name],(name,stats))
                self.assertEqual(len(stats['logicalOpeningSizes']),3,stats)
                self.assertEqual(stats['irregularBoundaryVertices'],0,stats)
                self.assertEqual(stats['nonmanifoldOuterEdges'],0,stats)
                triangles=points[faces[:outer_faces]]
                normal=np.cross(triangles[:,1]-triangles[:,0],triangles[:,2]-triangles[:,0])
                normal/=np.linalg.norm(normal,axis=1)[:,None]
                midpoint=triangles.mean(1);all_triangles=points[faces]
                for side in (-1,1):
                    self.assertTrue(ray_hits(midpoint+normal*side*.1,all_triangles,
                                             -normal*side,maximum=.2,front_facing=True).all())
                broken=copy.deepcopy(paired)
                broken['faces']=faces[:outer_faces].tolist()
                self.assertFalse(paired_surface_stats(broken,count,outer_faces)['dimensions'])
                reversed_inner=np.asarray(paired['faces']).copy();reversed_inner[outer_faces:]=reversed_inner[outer_faces:,::-1]
                broken['faces']=reversed_inner.tolist()
                self.assertFalse(paired_surface_stats(broken,count,outer_faces)['oppositeFaces'])
                stats['scope']='Intentional zero-thickness paired opaque surface; exact front/back parity and three logical openings, no positive-volume claim'
            else:
                stats=closed_shell_stats(points,faces)
                for name in ('geometricBoundaryEdges','nonmanifoldEdges','inconsistentlyOrientedEdges','degenerateFaces'):
                    self.assertEqual(stats[name],0,(name,stats))
                self.assertGreater(stats['signedVolume'],0)
                self.assertGreater(float(np.linalg.norm(points[:count]-points[count:2*count],axis=1).min()),.001)
                missing=np.concatenate((faces[:outer_faces],faces[2*outer_faces:]))
                self.assertGreater(closed_shell_stats(points,missing)['geometricBoundaryEdges'],0)
                reversed_inner=faces.copy();reversed_inner[outer_faces:2*outer_faces]=reversed_inner[outer_faces:2*outer_faces,::-1]
                self.assertGreater(closed_shell_stats(points,reversed_inner)['inconsistentlyOrientedEdges'],0)
            (REPORTS/'lower_closed_shell.json').write_text(json.dumps(stats,indent=2)+'\n')
            layout=_native_surface_blocks((MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif').read_bytes())
            properties=layout['shapes']['Tri Groin 1']['properties']
            self.assertNotIn('NiAlphaProperty',[layout['kinds'][i] for i in properties])
            materials=[layout['records'][i] for i in properties if layout['kinds'][i]=='NiMaterialProperty']
            self.assertEqual(len(materials),1);self.assertEqual(struct.unpack('<f',materials[0][-4:])[0],1)
            with Image.open(COMPONENT/FIT['nativeTexture']) as texture:
                self.assertEqual(texture.convert('RGBA').getchannel('A').getextrema(),(255,255))
            return
        core=next(m for m in GARMENTS['meshes'] if m['name']=='Hips linen continuous wrap')
        liner=next(m for m in GARMENTS['meshes'] if m.get('constructionRole')=='inner_liner')
        tri=np.asarray(core['vertices'])[np.asarray(core['faces'])]
        points=np.asarray(liner['vertices']);front=points[:,1]>=.75
        positive=ray_hits(points[front],tri,(0,1,0));negative=ray_hits(points[~front],tri,(0,-1,0))
        self.assertTrue(positive.all(),int((~positive).sum()))
        self.assertTrue(negative.all(),int((~negative).sum()))

    def test_simple_pelvic_panel_has_broad_sides_and_three_body_openings(self):
        if REVISION<4:self.skipTest('Simple pelvic garment belongs to V4')
        panel=pelvic_panel();self.assertIsNotNone(panel)
        self.assertEqual([row['garmentGroup'] for row in GARMENTS['meshes']],['chest']*3+['hips']*(1+len(PROFILE.get('pelvicOverlaps',[]))))
        self.assertNotIn('inner_liner',[row.get('constructionRole') for row in GARMENTS['meshes']])
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        identity={name:np.eye(4) for name in native['bones']}
        support,_=panel_support(native,panel,identity)
        self.assertEqual(len(support),panel['sourceSurfaceVertexCount'])
        self.assertGreater(panel['sourceSurfaceFaceCount'],200)
        for point,ref in zip(support,panel['sourceSurfaceLineage']):
            np.testing.assert_allclose(point,ref['sourcePoint'],rtol=0,atol=1e-5)
            self.assertEqual(ref['bodyMesh'],'Tri Groin 0')
            self.assertAlmostEqual(sum(ref['barycentric']),1,places=8)
            self.assertGreaterEqual(min(ref['barycentric']),-1e-10)
        openings=panel['openingLoops'];self.assertEqual(len(openings),3)
        self.assertEqual({row['kind'] for row in openings},{'waist','left_leg','right_leg'})
        for loop in openings:
            self.assertGreater(len(loop['baseVertexIndices']),10)
            points=support[loop['baseVertexIndices']]
            np.testing.assert_allclose(points,loop['baseSourcePoints'],rtol=0,atol=1e-5)
            if loop['kind']=='waist':
                self.assertGreater(float(points[:,2].min()),82)
            else:
                self.assertLess(float(points[:,2].min()),75)
                self.assertGreater(float(points[:,0].mean())*(1 if loop['kind']=='right_leg' else -1),3)
        # Reject a string-like lateral connection: the accepted panel covers
        # a broad skin interval on each flank, independent of its triangle count.
        for side in (-1,1):
            flank=support[(support[:,0]*side>8)&(abs(support[:,1]-.75)<3)]
            self.assertGreater(len(flank),8)
            self.assertGreater(float(np.ptp(flank[:,2])),4)
        skin=next(row for row in native['meshes'] if row['name']=='Tri Groin 0')
        vertices=np.asarray(skin['vertices']);faces=np.asarray(skin['faces'])
        # These frozen source facets are the opposite coincident flap, not
        # visible surfaces discarded to improve a result.
        flap_a,flap_b=vertices[faces[384]],vertices[faces[816]]
        for point in flap_a:self.assertLess(float(np.linalg.norm(flap_b-point,axis=1).min()),1e-4)
        cross_a=np.cross(flap_a[1]-flap_a[0],flap_a[2]-flap_a[0])
        cross_b=np.cross(flap_b[1]-flap_b[0],flap_b[2]-flap_b[0])
        self.assertLess(float(cross_a@cross_b),0)
        roi=(abs(vertices[:,0])<2.8)&(vertices[:,1]>4)&(vertices[:,2]>70)&(vertices[:,2]<77.5)
        normal=geometric_vertex_normals(skin,vertices,(384,816))
        defined=np.linalg.norm(normal,axis=1)>.5
        self.assertEqual(np.flatnonzero(roi&~defined).tolist(),[252])
        self.assertEqual(np.flatnonzero((faces==252).any(1)).tolist(),[384,816])
        agreement=(normal[roi&defined]*np.asarray(skin['normals'])[roi&defined]).sum(1)
        self.assertGreater(float(agreement.min()),0)
        if REVISION>=5:
            # These extreme lateral source triangles were stable in V4.
            # Keep their actual native shape/full binding rather than adding
            # new fine triangles across the thigh/pelvis bending seam.
            before=json.loads((EVIDENCE/'before_native_body.json').read_text())
            old_panel=pelvic_panel(BASELINE_GARMENTS)
            current_cloth=next(r for r in native['meshes'] if r['name']=='Tri Groin 1')
            old_cloth=next(r for r in before['meshes'] if r['name']=='Tri Groin 1')
            current_points=np.asarray(current_cloth['vertices']);old_points=np.asarray(old_cloth['vertices'])
            old_weights={bone:dict(entries) for bone,entries in old_cloth['weights'].items()}
            current_weights={bone:dict(entries) for bone,entries in current_cloth['weights'].items()}
            for source_face in (160,359,360,413,423,591,790,791,844,854):
                current_faces=np.flatnonzero(np.asarray(panel['sourceSurfaceFaceIndices'])==source_face)
                old_faces=np.flatnonzero(np.asarray(old_panel['sourceSurfaceFaceIndices'])==source_face)
                self.assertGreater(len(old_faces),0)
                self.assertEqual(len(current_faces),len(old_faces),('Stable lateral source facet subdivided',source_face))
                old_triangles=np.asarray(old_cloth['faces'])[old_faces]
                old_centres=old_points[old_triangles].mean(1)
                for face_index in current_faces:
                    triangle=current_cloth['faces'][face_index]
                    old_indices=old_triangles[np.linalg.norm(old_centres-current_points[triangle].mean(0),axis=1).argmin()]
                    for index in triangle:
                        nearest=old_indices[np.linalg.norm(old_points[old_indices]-current_points[index],axis=1).argmin()]
                        np.testing.assert_array_equal(current_points[index],old_points[nearest],err_msg=str(source_face))
                        self.assertEqual({bone:entries.get(index,0) for bone,entries in current_weights.items() if entries.get(index,0)},
                                         {bone:entries.get(int(nearest),0) for bone,entries in old_weights.items() if entries.get(int(nearest),0)},source_face)

    def test_rear_wrap_bridges_the_cleft_and_covers_rear_camera_views(self):
        if REVISION<5:self.skipTest('Rear drape belongs to V5')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        before=json.loads((EVIDENCE/'before_native_body.json').read_text())
        current=rear_envelope_sections(native,RECIPES['a'])
        previous=rear_envelope_sections(before,RECIPES['a'])
        old_depth=np.asarray([row['profiles']['Tri Groin 1']['cleftDepth'] for row in previous])
        new_depth=np.asarray([row['profiles']['Tri Groin 1']['cleftDepth'] for row in current])
        reduction=1-float(abs(new_depth).mean()/abs(old_depth).mean())
        envelope={'scope':'Independent actual native neutral-A horizontal triangle intersections, rear envelope across X[-4,4]; centre depression relative to flanks',
            'maximumAbsoluteCleftDepth':.25,'minimumMeanDepthReduction':.8,
            'beforeV4':previous,'current':current,'meanAbsoluteDepthReduction':reduction,
            'unchangedV4NegativeControlFailsMaximumDepth':bool((abs(old_depth)>.25).any())}
        (REPORTS/'rear_envelope_sections.json').write_text(json.dumps(envelope,indent=2)+'\n')
        path=ROOT/FIT.get('bedAnimation','Animations/xbase_anim/requiem_bed.kf');raw=path.read_bytes()
        rear=rear_camera_report(native,raw,RECIPES['a'])
        rear['nativeFileSha256']=hashlib.sha256((MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif').read_bytes()).hexdigest()
        (REPORTS/'rear_camera_coverage.json').write_text(json.dumps(rear,indent=2)+'\n')
        speck_reference=json.loads((EVIDENCE/'side_speck_reference.json').read_text())
        specks=side_speck_camera_report(native,raw,speck_reference)
        specks['nativeFileSha256']=rear['nativeFileSha256']
        (REPORTS/'side_speck_camera_coverage.json').write_text(json.dumps(specks,indent=2)+'\n')
        np.testing.assert_allclose(
            [r['profiles']['Tri Groin 0']['rearY'] for r in current],
            [r['profiles']['Tri Groin 0']['rearY'] for r in previous],rtol=0,atol=1e-6)
        self.assertTrue((abs(new_depth)<=.25).all(),envelope)
        self.assertGreaterEqual(reduction,.8,envelope)
        self.assertGreater(float(abs(old_depth).mean()),1,envelope)
        self.assertTrue(envelope['unchangedV4NegativeControlFailsMaximumDepth'])
        self.assertEqual(len(rear['sourceFaces']),130)
        self.assertEqual(len(rear['poses']),24)
        for row in rear['poses']:
            with self.subTest(case=row['case'],view=row['view'],scope='rear_source_skin_coverage'):
                self.assertEqual(row['sourceSamples'],520)
                self.assertEqual(row['visibleUncoveredSamples'],0,row)
        self.assertEqual(len(specks['poses']),18)
        self.assertEqual(len(specks['knownPixels']),6)
        self.assertEqual(len(specks['sourceFaces']),8)
        for row in specks['poses']+specks['knownPixels']:
            with self.subTest(case=row.get('case','known_pixel'),view=row.get('view'),scope='lateral_seam_skin_coverage'):
                self.assertGreater(row['frontFacingSourceSamples'],0,row)
                self.assertEqual(row['visibleUncoveredSamples'],0,row)
                if 'knownReference' in row:self.assertTrue(row['knownReference']['frontFacing'])
        self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),rear['bankSha256'],
                         'Animation bank changed during rear coverage check')

    def test_actual_bed_kf_lower_coverage_and_source_relative_face_orientation(self):
        if REVISION<4:self.skipTest('Actual bed regression belongs to V4 lower garment')
        from test_sleep_variants import sampler
        from bake_furniture_contacts import rig_fk
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        panel=pelvic_panel();path=ROOT/FIT.get('bedAnimation','Animations/xbase_anim/requiem_bed.kf')
        raw=path.read_bytes();channels,keys,at=sampler(raw)
        fk=rig_fk(native['bones']);inverse={name:np.linalg.inv(np.asarray(row['world'])) for name,row in native['bones'].items()}
        pelvis=next(row for row in native['meshes'] if row['name']=='Tri Groin 0')
        cloth=next(row for row in native['meshes'] if row['name']=='Tri Groin 1')
        chest=next(row for row in native['meshes'] if row['name']=='Tri Chest 0')
        upper=next(row for row in native['meshes'] if row['name']=='Tri Chest 1')
        uv=np.asarray(chest['uv'])*2048
        upper_roi=np.minimum(np.linalg.norm(uv-[900,350],axis=1),np.linalg.norm(uv-[1145,350],axis=1))<15
        before=json.loads((EVIDENCE/'before_native_body.json').read_text())
        self.assertEqual(before['bones'],native['bones'])
        historical_upper=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4/before_native_body.json').read_text()) if REVISION>=5 else before
        self.assertEqual(historical_upper['bones'],native['bones'])
        before_upper=next(row for row in historical_upper['meshes'] if row['name']=='Tri Chest 1')
        rest=np.asarray(pelvis['vertices'])
        modesty=(abs(rest[:,0])<2.8)&(rest[:,1]>4)&(rest[:,2]>70)&(rest[:,2]<77.5)
        _,interior,boundary_ids,undefined_ids=pelvic_ray_inputs(native,panel)
        active=interior[modesty]
        report=[];entry_reference_matrices=None
        for direction in ('south','north'):
            for style in ('','sleep2'):
                group='requiembed'+direction+style
                start,loop_start,loop_stop,stop=[keys[group+': '+key] for key in ('start','loop start','loop stop','stop')]
                samples=[('stand_start',start),('entry_35pct',start+.35*(loop_start-start)),
                    ('entry_fold_probe',min(start+2.4,loop_start)),
                    ('entry_skin_collapse_probe',min(start+149/30,loop_start)),
                    ('entry65_visible_patch_probe',start+.65*(loop_start-start)),
                    ('entry_70pct',start+.70*(loop_start-start)),('sleep_start',loop_start),
                    ('sleep_mid',(loop_start+loop_stop)/2),('sleep_stop',loop_stop),
                    ('rise_mid',(loop_stop+stop)/2),('stand_stop',stop)]
                for phase,stamp in samples:
                    world=fk({name:[at(name,c,stamp) for c in (0,1)] for name in channels})
                    matrices={name:world[name]@inverse[name] for name in inverse}
                    if group=='requiembedsouth' and phase=='entry65_visible_patch_probe':
                        entry_reference_matrices=matrices
                    row=panel_coverage_and_orientation(native,panel,matrices)
                    pelvic_points=pose_points(pelvis,matrices)
                    points=pelvic_points[modesty]
                    normals=geometric_vertex_normals(pelvis,pelvic_points,(384,816))[modesty]
                    smooth_normals=posed_normals(pelvis,matrices)[modesty]
                    cloth_points=pose_points(cloth,matrices)
                    outer=cloth_points[np.asarray(cloth['faces'])[:panel['outerFaceCount']]]
                    all_cloth=cloth_points[np.asarray(cloth['faces'])]
                    hits=ray_hits(points,all_cloth,normals,maximum=5)
                    accepted,interior_cloth,interior_hidden=external_vertex_coverage(native,matrices,
                        points[active],normals[active],all_cloth)
                    outer_hits=ray_hits(points,outer,normals,maximum=5)
                    smooth_hits=ray_hits(points,all_cloth,smooth_normals,maximum=5)
                    upper_points=pose_points(chest,matrices)[upper_roi]
                    upper_normals=posed_normals(chest,matrices)[upper_roi]
                    upper_triangles=pose_points(upper,matrices)[np.asarray(upper['faces'])]
                    upper_hits=ray_hits(upper_points,upper_triangles,upper_normals,maximum=5)
                    old_upper_triangles=pose_points(before_upper,matrices)[np.asarray(before_upper['faces'])]
                    old_upper_hits=ray_hits(upper_points,old_upper_triangles,upper_normals,maximum=5)
                    camera=undefined_pelvic_camera_guard(native,matrices,undefined_ids)
                    row.update(group=group,phase=phase,nativeTime=float(stamp),
                        pelvicSamples=int(len(hits)),pelvicUncovered=int((~accepted).sum()),
                        pelvicInteriorRawClothUncovered=int((~interior_cloth).sum()),
                        pelvicInteriorBodySelfOccluded=int(interior_hidden.sum()),
                        pelvicInteriorRawClothMissSourceVertices=np.flatnonzero(modesty)[active][~interior_cloth].tolist(),
                        pelvicInteriorBodySelfOccludedSourceVertices=np.flatnonzero(modesty)[active][interior_hidden].tolist(),
                        pelvicInteriorSamples=int(active.sum()),
                        pelvicBoundarySourceVertices=boundary_ids,
                        pelvicUndefinedGeometrySourceVertices=undefined_ids,
                        pelvicUndefinedCameraGuard=camera,
                        pelvicUndefinedCameraExposures=sum(r['visibleUncoveredViews'] for r in camera),
                        pelvicOuterOnlyUncovered=int((~outer_hits).sum()),
                        pelvicSmoothNormalUncovered=int((~smooth_hits).sum()),
                        pelvicGeometryRayDiagnosticMisses=np.flatnonzero(modesty)[~hits].tolist(),
                        pelvicMissSourceVertices=np.flatnonzero(modesty)[active][~accepted].tolist(),
                        pelvicSmoothMissSourceVertices=np.flatnonzero(modesty)[~smooth_hits].tolist(),
                        upperSamples=int(len(upper_hits)),upperUncovered=int((~upper_hits).sum()),
                        beforeV3UpperUncovered=int((~old_upper_hits).sum()))
                    report.append(row)
        original=np.asarray(cloth['faces']).copy();wrong=original.copy()
        wrong[:panel['outerFaceCount']]=wrong[:panel['outerFaceCount'],::-1]
        cloth['faces']=wrong.tolist()
        reversed_outer=panel_coverage_and_orientation(native,panel,matrices)
        cloth['faces']=original.tolist()
        reference_path=EVIDENCE/'visible_crotch_reference.json'
        if REVISION>=5:reference_path=ROOT/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4/visible_crotch_reference.json'
        reference=json.loads(reference_path.read_text())
        visible_report=bed_patch_camera_report(native,reference,path,bank_raw=raw)
        native_sha=hashlib.sha256((MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif').read_bytes()).hexdigest()
        visible_report['nativeFileSha256']=native_sha
        negative=copy.deepcopy(native)
        removed=next(row for row in negative['meshes'] if row['name']=='Tri Groin 1')
        removed['vertices']=(np.asarray(removed['vertices'])+[1000,1000,1000]).tolist()
        missing_lower=camera_facet_coverage(negative,entry_reference_matrices,
            reference['knownVisibleFaceIds'],[[1/3]*3],reference['cameraDirectionLocal'],reference)
        visible_report['removedLowerNegativeControl']=missing_lower
        (REPORTS/'visible_patch_all_bed_views.json').write_text(json.dumps(visible_report,indent=2)+'\n')
        (REPORTS/'actual_bed_kf.json').write_text(json.dumps({
            'scope':'44 static actual-KF poses, two flat-bed sleep styles and two directions, entry/loop/rise plus known2.4s,149/30sandvisibleentry65folds; not all continuous motion or placements',
            'animation':str(path.relative_to(ROOT)),'animationSha256':hashlib.sha256(raw).hexdigest(),
            'nativeFileSha256':native_sha,
            'skinning':'Existing test_sleep_variants.sampler + bake_furniture_contacts.rig_fk + common pose_points',
            'faceOrientation':'Actual outer triangles compared to their actual posed source-body parent faces; V5 deliberate rear-bridge agreement is diagnostic inside actual moved faces, while outside-region flips and any actual cloth collapse remain failures',
            'pelvicCoverage':'Same 38 source vertices retained; 33 interior incident-geometric-normal rays require cloth or actual external body occlusion, four exact leg-rim vertices and252 undefined opposed flap classified separately,252 has eight-view camera occlusion guard; all raw shader/geometric-normal misses retained',
            'upperCoverage':'38 unchanged skin-UV samples, outward posed native normals, all upper garment faces; V3 native geometry/weights are the negative control',
            'contactLimit':'Coverage and source-relative orientation do not prove zero cloth/body or mattress intersections',
            'sourceFacetRays':'Diagnostic only: every clipped source facet, or one deterministic child per original source parent on refined panels. All actual faces retain full orientation/area checks. Preserve raw misses and external body occlusion identities; not certified zero contact. Visible patch camera depth and interior vertex coverage remain strict gates.',
            'reversedOuterFaceControl':reversed_outer,
            'poses':report},indent=2)+'\n')
        for row in report:
            with self.subTest(group=row['group'],phase=row['phase'],scope='upper'):
                self.assertEqual(row['upperSamples'],38)
                self.assertEqual(row['upperUncovered'],0,row)
            with self.subTest(group=row['group'],phase=row['phase'],scope='actual_source_facets'):
                expected_samples=len(set(panel['sourceSurfaceFaceIndices'])) if panel.get('surfaceRefinement') else panel['sourceSurfaceFaceCount']
                self.assertEqual(row['panelSamples'],expected_samples)
                self.assertEqual(row['panelSourceFacetsTotal'],panel['sourceSurfaceFaceCount'])
                self.assertEqual(row['sourceRelativeFlipsOutsideRearBridge'] if REVISION>=5 else
                                 row['sourceRelativeOuterFaceFlips'],0,row)
                self.assertEqual(row['sourceRelativeCollapsedFaces'],0,row)
            with self.subTest(group=row['group'],phase=row['phase'],scope='pelvic_interior'):
                self.assertEqual(row['pelvicSamples'],38)
                self.assertEqual(row['pelvicInteriorSamples'],33)
                self.assertEqual(row['pelvicBoundarySourceVertices'],[41,67,292,318])
                self.assertEqual(row['pelvicUndefinedGeometrySourceVertices'],[252])
                self.assertEqual(row['pelvicUndefinedCameraExposures'],0,row)
                self.assertEqual(row['pelvicUncovered'],0,row)
        self.assertGreater(reversed_outer['sourceRelativeOuterFaceFlips'],0)
        self.assertGreater(max(row['beforeV3UpperUncovered'] for row in report),0)
        self.assertEqual(visible_report['bankSha256'],hashlib.sha256(raw).hexdigest())
        self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),hashlib.sha256(raw).hexdigest(),
                         'Animation bank changed during the check; rerun against one stable snapshot')
        self.assertEqual(len(visible_report['poses']),12)
        for row in visible_report['poses']:
            with self.subTest(case=row['case'],view=row['view'],scope='known_visible_source_patch'):
                self.assertEqual(row['visibleUncoveredSamples'],0,row)
        self.assertGreater(missing_lower['visibleUncoveredSamples'],0,missing_lower)
        self.assertTrue(missing_lower['knownReference']['frontFacing'])
        self.assertFalse(missing_lower['knownReference']['otherActorOccluded'])
        self.assertFalse(missing_lower['knownReference']['lowerOccluded'])


    def test_actual_pelvic_strips_are_closed_and_share_unchanged_base_binding(self):
        overlays=PROFILE.get('pelvicOverlaps',[])
        if not overlays:self.skipTest('Actual separate strips belong to V8')
        baseline=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v7/garments.json').read_text())
        for previous,current in zip(baseline['meshes'],GARMENTS['meshes']):
            self.assertEqual(previous,current,'V7 base and entire upper must stay exact')
        base=pelvic_panel();points=np.asarray(base['vertices']);faces=np.asarray(base['faces'])
        base_weights={bone:dict(entries) for bone,entries in base['weights'].items()}
        strips=[row for row in GARMENTS['meshes'] if row.get('constructionRole')=='pelvic_overlap_strip']
        self.assertEqual(len(strips),len(overlays));self.assertEqual(len(strips),3)
        report=[]
        for strip in strips:
            stats=closed_shell_stats(strip['vertices'],strip['faces'])
            for field in ('geometricBoundaryEdges','nonmanifoldEdges','inconsistentlyOrientedEdges','degenerateFaces'):
                self.assertEqual(stats[field],0,(strip['name'],field,stats))
            self.assertGreater(stats['signedVolume'],0)
            count=len(strip['baseSurfacePoints']);v=np.asarray(strip['vertices'])
            support=np.asarray(strip['baseSurfacePoints'])
            inner_distance=np.linalg.norm(v[count:2*count]-support,axis=1)
            outer_distance=np.linalg.norm(v[:count]-support,axis=1)
            if report:
                self.assertGreater(float(inner_distance.min()),report[-1]['maximumOuterBaseOffsetNative'])
            measured=np.linalg.norm(v[:count]-v[count:2*count],axis=1)
            if strip['overlay'].get('softEdge'):
                edge=strip['overlay']['softEdge'];rim=edge['rimThicknessNative'];crown=strip['overlay']['thicknessNative']
                self.assertGreaterEqual(float(measured.min()),rim-1e-10)
                self.assertLessEqual(float(measured.max()),crown+1e-10)
                self.assertAlmostEqual(float(measured.min()),rim,places=9)
                self.assertAlmostEqual(float(measured.max()),crown,places=9)
                self.assertGreater(int(((measured>rim+1e-4)&(measured<crown-1e-4)).sum()),50)
            else:
                np.testing.assert_allclose(measured,strip['overlay']['thicknessNative'],rtol=0,atol=1e-10)
            weights={bone:dict(entries) for bone,entries in strip['weights'].items()}
            maximum_error=0.
            for index,source in enumerate(strip['midSurfaceIndices']):
                ref=strip['baseSurfaceTransfer'][source];bary=np.asarray(ref['barycentric']);face=faces[ref['baseFace']]
                self.assertGreaterEqual(float(bary.min()),-1e-12);self.assertAlmostEqual(float(bary.sum()),1,places=10)
                np.testing.assert_allclose(strip['baseSurfacePoints'][source],bary@points[face],rtol=0,atol=1e-10)
                for bone in set(base_weights)|set(weights):
                    expected=sum(float(t)*base_weights.get(bone,{}).get(int(i),0.) for i,t in zip(face,bary))
                    maximum_error=max(maximum_error,abs(expected-weights.get(bone,{}).get(index,0.)))
            self.assertLess(maximum_error,1e-10)
            report.append({'mesh':strip['name'],**stats,'maximumBaseFullWeightError':maximum_error,
                'thicknessNative':strip['overlay']['thicknessNative'],
                'minimumInnerBaseOffsetNative':float(inner_distance.min()),
                'maximumOuterBaseOffsetNative':float(outer_distance.max()),
                'vertices':len(v),'faces':len(strip['faces'])})
        (REPORTS/'actual_strip_geometry.json').write_text(json.dumps({'baseAndUpperExactV7':True,
            'strips':report,'scope':'Actual solid geometry and full base binding; posed art is checked separately'},indent=2)+'\n')

    def test_actual_strip_outer_surfaces_keep_orientation_in_bed_and_standard_poses(self):
        strips=[row for row in GARMENTS['meshes'] if row.get('constructionRole')=='pelvic_overlap_strip']
        if not strips:self.skipTest('Actual separate strips belong to V8')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        cloth=next(row for row in native['meshes'] if row['name']=='Tri Groin 1')
        bank=ROOT/'Animations/xbase_anim/requiem_bed.kf';raw=bank.read_bytes()
        cases=bed_review_cases(native,raw,fold_probe=True)
        cases.extend({'name':name,'matrices':recipe_matrices(native,RECIPES[name])}
                     for name in ('a','t','raised','stride','sit'))
        base=pelvic_panel();base_faces=np.asarray(base['faces']);report=[]
        for case in cases:
            posed=pose_points(cloth,case['matrices']);offset=len(base['vertices'])
            for strip in strips:
                references=strip['baseSurfaceTransfer'];indices=np.asarray([base_faces[r['baseFace']] for r in references])
                bary=np.asarray([r['barycentric'] for r in references])
                support=np.einsum('ni,nij->nj',bary,posed[indices]);faces=np.asarray(strip['faces'][:strip['outerFaceCount']])
                a=posed[offset:offset+len(references)][faces];b=support[faces]
                actual=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);expected=np.cross(b[:,1]-b[:,0],b[:,2]-b[:,0])
                area=np.linalg.norm(actual,axis=1);reference_area=np.linalg.norm(expected,axis=1)
                cosine=(actual*expected).sum(1)/np.maximum(area*reference_area,1e-20)
                # Inspect every native float32 facet, including tiny clipped
                # intersections; no strip faces may collapse or invert.
                resolved=reference_area>1e-10
                self.assertTrue(resolved.all(),strip['name'])
                row={'pose':case['name'],'strip':strip['name'],'outerFaces':len(faces),
                    'minimumDoubleArea':float(area.min()),'unresolvedBaseFaces':int((~resolved).sum()),
                    'collapsedResolvedFaces':int(((area<1e-10)&resolved).sum()),
                    'flippedResolvedFaces':int(((cosine<=0)&resolved).sum()),
                    'minimumResolvedNormalCosine':float(cosine[resolved].min())}
                self.assertEqual(row['collapsedResolvedFaces'],0,row);self.assertEqual(row['flippedResolvedFaces'],0,row)
                report.append(row);offset+=len(strip['vertices'])
        self.assertEqual(hashlib.sha256(bank.read_bytes()).hexdigest(),hashlib.sha256(raw).hexdigest())
        (REPORTS/'actual_strip_pose_orientation.json').write_text(json.dumps({'bankSha256':hashlib.sha256(raw).hexdigest(),
            'nativeFileSha256':native['sha256'],'poses':report,
            'scope':'Every emitted native outer facet in12 sampled poses; no skipped faces; not global surface intersection or native gameplay certification'},indent=2)+'\n')

    def test_upper_posterior_skin_follow_in_actual_bed_poses(self):
        if not PROFILE.get('chestBinding',{}).get('posteriorArmRetention'):
            self.skipTest('Posterior upper source follow is opt-in')
        native=export_body(MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif')
        previous=json.loads((EVIDENCE/'previous_v6_native_body.json').read_text())
        reference=json.loads((EVIDENCE/'upper_skin_reference.json').read_text())
        source=ROOT/reference['sourceGarments']
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(),reference['sourceGarmentsSha256'])
        samples=reference['samples'];self.assertGreaterEqual(len(samples),40)
        bank=ROOT/FIT.get('bedAnimation','Animations/xbase_anim/requiem_bed.kf');raw=bank.read_bytes()
        cases=bed_review_cases(native,raw)
        views=((0,-1,.15),(.5,-1,.15),(-.5,-1,.15))
        reports=[];old_exposed=0
        for case in cases:
            for axis in views:
                kwargs=dict(skin_name='Tri Chest 0',cloth_name='Tri Chest 1',
                            view_bone='Bip01 Spine2',source_samples=samples)
                current=camera_facet_coverage(native,case['matrices'],[],[],axis,**kwargs)
                old=camera_facet_coverage(previous,case['matrices'],[],[],axis,**kwargs)
                old_exposed+=old['visibleUncoveredSamples']
                reports.append({'case':case['name'],'view':axis,'current':current,'beforeV6':old})
                with self.subTest(case=case['name'],view=axis):
                    self.assertEqual(current['visibleUncoveredSamples'],0,current)
        self.assertGreater(old_exposed,0,'Original V6 upper must fail the new posterior gate')
        matrices={r['name']:r['matrices'] for r in cases}
        matrices.update({name:recipe_matrices(native,RECIPES[name]) for name in ('a','raised')})
        clearance=sampled_skin_clearance(native,GARMENTS,{},pose_override=tuple(matrices),matrix_override=matrices)
        report={'scope':reference['scope'],'nativeFileSha256':hashlib.sha256((MODEL_ROOT/DELIVERY['nativeRoot']/'im_f.nif').read_bytes()).hexdigest(),
                'bankSha256':hashlib.sha256(raw).hexdigest(),'sourceSamples':len(samples),'cameraViews':reports,
                'beforeV6VisibleUncovered':old_exposed,'innerCoreClearance144PerPose':clearance,
                'limits':'Bounded18posterior depth views and144inner-core samples in6bed+A/raisedposes; not global continuous-motion or native material certification.'}
        (REPORTS/'upper_posterior_bed_coverage.json').write_text(json.dumps(report,indent=2)+'\n')
        for pose,row in clearance.items():
            with self.subTest(pose=pose,scope='inner_upper_core'):
                self.assertEqual(row['signedGapBelowMinus0_01'],0,row)
        self.assertEqual(hashlib.sha256(bank.read_bytes()).hexdigest(),report['bankSha256'])


if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--component',type=Path,default=ROOT/'optional/requiem_visuals')
    parser.add_argument('--delivery-profile',type=Path,default=ROOT/'tools/body_assets/robert_frame_delivery_v1.json')
    parser.add_argument('--test-name',help='One focused unittest method; omitted runs the complete garment suite')
    parser.add_argument('--evidence',type=Path,help='Write new diagnostics here without replacing historical fixtures')
    args=parser.parse_args()
    COMPONENT=args.component
    DELIVERY=json.loads(args.delivery_profile.read_text())
    PROFILE=json.loads((ROOT/DELIVERY['underwearProfile']).read_text())
    scratch=tempfile.TemporaryDirectory()
    MODEL_ROOT=COMPONENT
    wrap=DELIVERY.get('outerWrap')
    if wrap:
        # V9 coverage/negative controls describe the retained underwear alone.
        # Recover it from the actual shipped NIF and verify its pinned bytes.
        MODEL_ROOT=Path(scratch.name)
        trial=load_wrap_profile(ROOT/wrap['profile'])
        names=wrap_native_names(trial)
        for race,sha in wrap['underwrapSha256'].items():
            path=Path(DELIVERY['nativeRoot'])/(race+'_f.nif')
            (MODEL_ROOT/path).parent.mkdir(parents=True,exist_ok=True)
            (MODEL_ROOT/path).write_bytes(underwrap_base((COMPONENT/path).read_bytes(),sha,names))
    FIT=PROFILE['compactFit'];REVISION=int(PROFILE['id'].rsplit('_v',1)[-1]);CONCEPT_FIT=REVISION>=2
    garment_path=ROOT/FIT['garmentsJson'];EVIDENCE=garment_path.parent
    REPORTS=args.evidence or (Path(scratch.name) if wrap else EVIDENCE)
    REPORTS.mkdir(exist_ok=True,parents=True)
    GARMENTS=json.loads(garment_path.read_text())
    BEFORE=json.loads((EVIDENCE/'before_hashes.json').read_text());SKIN=json.loads((EVIDENCE/'skin_blocks_before.json').read_text())
    UPPER=json.loads((EVIDENCE/'upper_blocks_before.json').read_text()) if REVISION>=4 else None
    NON_LOWER=json.loads((EVIDENCE/'all_non_lower_records_before.json').read_text()) if REVISION>=5 else None
    prior_path=ROOT/PROFILE['upperBaselineGarments']['path'] if REVISION>=4 else ROOT/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v2/garments.json'
    BASELINE_GARMENTS=json.loads(prior_path.read_text()) if REVISION>=3 else None
    # V5+ retain the V4 coverage and rear-drape negative-control fixture.
    # A later art iteration must not relabel that fixture as its direct prior.
    BASELINE_PHASE='beforeV'+(prior_path.parent.name.rsplit('_v',1)[-1] if BASELINE_GARMENTS is not None else str(REVISION-1))
    report=json.loads((ROOT/FIT['poseRecipes']).read_text())
    RECIPES={r['pose']:r['recipe'] for r in report['formStudy']['poses']}
    suite=unittest.TestSuite([UnderwearChecks(args.test_name)]) if args.test_name else unittest.defaultTestLoader.loadTestsFromTestCase(UnderwearChecks)
    result=unittest.TextTestRunner(verbosity=2).run(suite)
    raise SystemExit(0 if result.wasSuccessful() else 1)
