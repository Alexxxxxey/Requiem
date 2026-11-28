"""Prepared regression controls for the owned chart loader/physical inverse.

Run in Blender only against final pinned inputs. Tiny isolated fixture files
are written below this reproduction folder and removed on exit. No model,
profile, runtime chart or source file is changed.
"""
import argparse,copy,hashlib,importlib.util,json,math,sys,tempfile
from pathlib import Path
import numpy as np

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(ROOT/'tools'))
import dark_seducer_plate_chart as chart_owner

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def load_module(path,name):
    spec=importlib.util.spec_from_file_location(name,path);module=importlib.util.module_from_spec(spec)
    sys.modules[name]=module;spec.loader.exec_module(module);return module

def reject(name,fn,expected=(AssertionError,)):
    try:fn()
    except expected as exc:return dict(name=name,status='PASS rejected negative control',exception=type(exc).__name__,reason=str(exc)[:350])
    raise AssertionError(('Negative control was accepted',name))

def fixture_detail():
    cut=dict(sideSweep=.25,leftBoundary=[[-.4,84],[-.4,82],[-.4,78],[-.4,76]],
             rightBoundary=[[.4,84],[.4,82],[.4,78],[.4,76]])
    return dict(rows=5,columns=5,endHalfAngle=.004,tiers=[copy.deepcopy(cut),copy.deepcopy(cut)],
                smoothRestNesting=dict(tiers=[{},dict(trimHiddenRoot=dict(startProgress=.02,unchangedAfterProgress=.12))]))

def fixture_data(detail):
    definition=chart_owner.cut_definition(detail,1);values=chart_owner.boundary_grid(definition)
    return dict(format='requiem-formed-plate-chart-v1',sourceCutDigest=chart_owner.cut_definition_sha256(definition),
                sourceCutDefinition=definition,progress=chart_owner.cut_progress(definition).tolist(),
                relativeAngleZNative=values.tolist())

def triangle_samples(values):
    nr,nc=values.shape[:2];faces=[]
    for r in range(nr-1):
        for c in range(nc-1):
            a=r*nc+c;b=a+nc;d=b+1;e=a+1;faces.extend(((a,b,d),(a,d,e)))
    faces=np.asarray(faces,int);tri=values.reshape(-1,2)[faces]
    u,v=np.meshgrid(np.linspace(0.,1.,nr),np.linspace(-1.,1.,nc),indexing='ij')
    uv=np.stack((u,v),axis=-1).reshape(-1,2)[faces]
    weights=np.array([.2,.3,.5])
    return np.sum(tri*weights[None,:,None],axis=1),np.sum(uv*weights[None,:,None],axis=1)

def helper_controls(main,fixture_dir=None):
    detail=fixture_detail();data=fixture_data(detail);definition=chart_owner.cut_definition(detail,1)
    values,review=chart_owner.validate_chart_data(data,definition)
    rows=[]
    def changed(name,mutate):
        bad=copy.deepcopy(data);mutate(bad)
        rows.append(reject(name,lambda:chart_owner.validate_chart_data(bad,definition)))
    changed('wrongFormat',lambda d:d.update(format='unknown'))
    changed('staleCutDigest',lambda d:d.update(sourceCutDigest='0'*64))
    changed('mismatchedCutMetadata',lambda d:d['sourceCutDefinition'].update(sideSweep=.75))
    changed('wrongProgress',lambda d:d['progress'].__setitem__(1,.26))
    changed('wrongGridShape',lambda d:d['relativeAngleZNative'].pop())
    changed('nonfiniteInterior',lambda d:d['relativeAngleZNative'][2][2].__setitem__(0,float('nan')))
    changed('changedBoundary',lambda d:d['relativeAngleZNative'][0][2].__setitem__(0,.025))
    changed('collapsedCell',lambda d:d['relativeAngleZNative'][2].__setitem__(2,d['relativeAngleZNative'][2][1]))
    def invert(d):
        grid=d['relativeAngleZNative'];grid[2][2],grid[3][3]=grid[3][3],grid[2][2]
    changed('invertedInteriorPatch',invert)
    with tempfile.TemporaryDirectory(prefix='_unit_chart_',dir=HERE if fixture_dir is None else fixture_dir) as name:
        path=Path(name)/'chart.json';payload=json.dumps(data,allow_nan=False).encode();path.write_bytes(payload)
        setting=dict(file=str(path.relative_to(ROOT)),sha256=hashlib.sha256(payload).hexdigest())
        detail['tiers'][1]['authoredChart']=setting
        chart_owner._FILE_CACHE.clear();main.HIP_PHYSICAL_CHART_CACHE.clear()
        loaded,_=chart_owner.load_authored_chart(detail,1);assert np.array_equal(loaded,values)
        points,expected=triangle_samples(values)
        inverse=main.hip_physical_chart_parameters(detail,1,points)
        error=float(abs(inverse-expected).max());assert error<1e-11,('Synthetic barycentric inverse mismatch',error)
        # First row is construction progress.02 but sampling t0: this catches
        # an accidental return to outline-progress rather than row-index UV.
        root=main.hip_physical_chart_parameters(detail,1,values[0,2][None,:])[0]
        assert abs(root[0])<1e-11 and abs(root[1])<1e-11,('Wrong row-index semantics',root.tolist())
        outside=np.array([[-2.,80.]])
        rows.append(reject('strictOutsideInverse',lambda:main.hip_physical_chart_parameters(detail,1,outside)))
        extrapolated,inside=main.hip_physical_chart_parameters(detail,1,outside,strict=False)
        assert not inside.any() and np.any((extrapolated[:,1]<-1.)|(extrapolated[:,1]>1.)),('Outside point silently clamped',extrapolated.tolist())
        rows.append(reject('nonfiniteInverse',lambda:main.hip_physical_chart_parameters(detail,1,[[float('nan'),80.]])))
        # Warm both loader and inverse caches, then alter only the declared
        # cut. Cached results must never bypass the fresh definition check.
        stale=copy.deepcopy(detail);stale['tiers'][1]['leftBoundary'][1][0]-=.1
        rows.append(reject('warmLoaderStaleCut',lambda:chart_owner.load_authored_chart(stale,1)))
        rows.append(reject('warmInverseStaleCut',lambda:main.hip_physical_chart_parameters(stale,1,points[:1])))
        wrong=copy.deepcopy(detail);wrong['tiers'][1]['authoredChart']['sha256']='0'*64
        rows.append(reject('wrongFileHash',lambda:chart_owner.load_authored_chart(wrong,1)))
        absolute=copy.deepcopy(detail);absolute['tiers'][1]['authoredChart']['file']=str(path)
        rows.append(reject('absoluteResourcePath',lambda:chart_owner.load_authored_chart(absolute,1)))
        escaped=copy.deepcopy(detail);escaped['tiers'][1]['authoredChart']['file']='../../v19_outside_forbidden.json'
        rows.append(reject('escapedResourcePath',lambda:chart_owner.load_authored_chart(escaped,1)))
        # Even after a warm cache, changing file bytes must hit the hash gate.
        path.write_bytes(payload+b' ')
        rows.append(reject('warmCacheChangedFileBytes',lambda:chart_owner.load_authored_chart(detail,1)))
    chart_owner._FILE_CACHE.clear();main.HIP_PHYSICAL_CHART_CACHE.clear()
    return dict(status='PASS owned loader/inverse controls',positiveFixture=review,
                syntheticInverseSampleCount=len(points),maximumSyntheticUvError=error,
                negativeControlCount=len(rows),negativeControls=rows)

def legacy_path_equality(main,baseline,old):
    main.ARMOR_PROFILE=old;baseline.ARMOR_PROFILE=old;rows=[]
    cfg=old['geometry']['skirt']
    for side in(-1,1):
        for tier in(0,1):
            left=baseline.concept_hip_leaf_rows(side,tier,cfg);right=main.concept_hip_leaf_rows(side,tier,cfg)
            same=bool(np.array_equal(left,right));assert same,('V17 legacy leaf changed',side,tier)
            old_normals=baseline.hip_leaf_normals(left)
            new_normals=main.hip_leaf_normals(right,f'Hip {side} / leaf {tier}')
            assert np.array_equal(old_normals,new_normals),('V17 legacy normals changed',side,tier)
            rows.append(dict(side=side,tier=tier,exactLeafCoordinates=True,maximumCoordinateErrorNative=float(abs(left-right).max())))
    return dict(status='PASS exact V17 legacy leaf path',results=rows)

def multi_knot_offset_controls(main,profile):
    detail=copy.deepcopy(profile['geometry']['skirt']['sculptedPlates'])
    active=detail['fairBodySurface']['tierNormalOffsetsNative'][1]
    if isinstance(active,dict) and len(active['heightNative'])>2:
        setting=copy.deepcopy(active);active_setting=True
    else:
        setting=dict(heightNative=[70.,75.,80.,85.],offsetNative=[.2,.2,.1,-.05]);active_setting=False
    detail['fairBodySurface']['tierNormalOffsetsNative'][1]=setting
    heights=np.asarray(setting['heightNative'],float);offsets=np.asarray(setting['offsetNative'],float)
    angles=np.linspace(.4,2.5,13)
    def signed(z_values,configuration=None):
        z=np.asarray(z_values,float).reshape(-1);angle=np.resize(angles,len(z))
        chart=np.zeros((len(z),1,4));chart[:,0,0]=angle;chart[:,0,1]=z
        current=copy.deepcopy(detail) if configuration is None else configuration
        base_cfg=copy.deepcopy(current);base_cfg['fairBodySurface']['tierNormalOffsetsNative'][1]=0.
        unit_cfg=copy.deepcopy(current);unit_cfg['fairBodySurface']['tierNormalOffsetsNative'][1]=1.
        base=main.hip_fair_body_rows(chart,base_cfg,1)[0][:,0]
        direction=main.hip_fair_body_rows(chart,unit_cfg,1)[0][:,0]-base
        actual=main.hip_fair_body_rows(chart,current,1)[0][:,0]
        return np.einsum('ij,ij->i',actual-base,direction)
    at_knots=signed(heights);knot_error=float(abs(at_knots-offsets).max())
    precision=float(np.spacing(max(1.,float(abs(offsets).max()))))*64
    assert knot_error<=precision,('Multi-knot exact value mismatch',knot_error,precision)
    exterior=signed([heights[0]-1.,heights[-1]+1.]);assert np.max(abs(exterior-offsets[[0,-1]]))<=precision
    tail=copy.deepcopy(detail);tail['fairBodySurface']['tierNormalOffsetsNative'][1]=dict(heightNative=heights[-2:].tolist(),offsetNative=offsets[-2:].tolist())
    z=np.linspace(heights[-2],heights[-1]+1.,97);chart=np.zeros((len(z),1,4));chart[:,0,0]=np.resize(angles,len(z));chart[:,0,1]=z
    multi=main.hip_fair_body_rows(chart,detail,1)[0];old_two=main.hip_fair_body_rows(chart,tail,1)[0]
    assert np.array_equal(multi,old_two),'Multi-knot last span changed the original two-knot path'
    slopes=[]
    h=float(np.min(np.diff(heights)))*1e-4
    for knot in heights:
        centre=signed([knot])[0]
        coarse=float(np.max(abs((signed([knot-h,knot+h])-centre)/h)))
        fine=float(np.max(abs((signed([knot-h*.5,knot+h*.5])-centre)/(h*.5))))
        roundoff=precision/(h*.5)
        assert fine<=coarse*.60+roundoff,('Offset join is not converging to C1 zero slope',float(knot),coarse,fine,roundoff)
        slopes.append(dict(heightNative=float(knot),coarseOneSidedSlopeMax=coarse,fineOneSidedSlopeMax=fine,roundoffSlopeBound=roundoff))
    negatives=[]
    for name,mutate in (
        ('mismatchedMultiKnotLengths',lambda v:v['offsetNative'].pop()),
        ('duplicateMultiKnotHeight',lambda v:v['heightNative'].__setitem__(1,v['heightNative'][0])),
        ('nonfiniteMultiKnotOffset',lambda v:v['offsetNative'].__setitem__(1,float('nan'))),
        ('nonfiniteMultiKnotHeight',lambda v:v['heightNative'].__setitem__(1,float('inf'))),
    ):
        bad=copy.deepcopy(detail);mutate(bad['fairBodySurface']['tierNormalOffsetsNative'][1])
        negatives.append(reject(name,lambda:signed([heights[1]],bad)))
    return dict(status='PASS optional multi-knot normal-offset controls',actualProfileUsesMultiKnot=active_setting,
                knotCount=len(heights),maximumKnotValueErrorNative=knot_error,
                exactOriginalTwoKnotLastSpan=True,lastSpanCoordinateCount=int(multi.size),
                c1JoinMeasurements=slopes,negativeControls=negatives,
                scope='Production fair-surface calls: authored knot/clamp values, exact original two-knot last span and converging zero one-sided slopes; malformed/duplicate/nonfinite inputs rejected. No new contact/art threshold.')

def wall_snapshot(obj,mesh):
    from collections import Counter
    from check_dark_seducer_boot_revision import canonical_face
    polygons=sorted((canonical_face(poly.vertices),int(poly.material_index)) for poly in mesh.polygons)
    incidence=Counter()
    for poly in mesh.polygons:
        ids=list(poly.vertices)
        for a,b in zip(ids,ids[1:]+ids[:1]):incidence[tuple(sorted((int(a),int(b))))]+=1
    return dict(vertices=np.asarray([vertex.co[:] for vertex in mesh.vertices]),
                polygons=polygons,edges=sorted(tuple(sorted(edge.vertices)) for edge in mesh.edges),
                materialNames=[value.name if value else None for value in mesh.materials],
                groupNames=[group.name for group in obj.vertex_groups],
                groupRows=[tuple(sorted((int(group.group),float(group.weight)) for group in vertex.groups)) for vertex in mesh.vertices],
                uv={layer.name:[tuple(point.uv) for point in layer.data] for layer in mesh.uv_layers},
                closedEdgeIncidence2=bool(incidence) and all(value==2 for value in incidence.values()))

def wall_contract(before,after,normals,nominal,check_groups=True,rest_baked=None):
    normal=np.asarray(normals).reshape(-1,3);count=len(normal)
    old=before['vertices'];new=after['vertices']
    assert len(old)==len(new)==count*2
    expected_outer=old[:count] if rest_baked is None else rest_baked['vertices'][:count]
    expected_inner=(np.asarray(old[:count]-normal*(nominal*.0125),dtype=np.float32).astype(float)
                    if rest_baked is None else rest_baked['vertices'][count:])
    flags=dict(outerCoordinatesExact=bool(np.array_equal(expected_outer,new[:count])),
               analyticInnerStoredCoordinatesExact=bool(np.array_equal(expected_inner,new[count:])),
               closedTopologyExact=[row[0] for row in before['polygons']]==[row[0] for row in after['polygons']] and before['edges']==after['edges'],
               materialSlotsAndPolygonAssignmentsExact=before['materialNames']==after['materialNames'] and before['polygons']==after['polygons'],
               uvLayersExact=before['uv']==after['uv'],closedEdgeIncidence2=after['closedEdgeIncidence2'],
               allCoordinatesFinite=bool(np.isfinite(new).all()),
               analyticNormalsFiniteAndUnit=bool(np.isfinite(normal).all() and np.max(abs(np.linalg.norm(normal,axis=1)-1.))<1e-12))
    if check_groups:flags['fullVertexGroupsExact']=before['groupNames']==after['groupNames'] and before['groupRows']==after['groupRows']
    vectors=(new[:count]-new[count:])/.0125;lengths=np.linalg.norm(vectors,axis=1)
    return dict(status='PASS full analytic paired-wall contract' if all(flags.values()) else 'FAIL analytic paired-wall contract',
                flags=flags,pairedVertices=count,nominalThicknessNative=nominal,
                maximumOuterCoordinateErrorNative=float(abs(expected_outer-new[:count]).max()/.0125),
                maximumStoredInnerCoordinateErrorNative=float(abs(expected_inner-new[count:]).max()/.0125),
                maximumAnalyticVectorErrorNative=float(np.linalg.norm(vectors-normal*nominal,axis=1).max()),
                minimumPairedOffsetNative=float(lengths.min()),maximumPairedOffsetNative=float(lengths.max()),
                scope=('Every inner coordinate must exactly equal the correctly rounded float32 analytic offset; no loose vector/thickness tolerance. Old inner coordinates intentionally differ.' if rest_baked is None else
                       'Exact stored outer and inner coordinates after the unchanged canonical attachment rest-bake on the protected V17 rig. The pre-bake component separately proves every full .40 analytic offset exactly; no numeric tolerance replaces either comparison.'))

def triangle_distances64(point,triangles):
    """Independent point-to-triangle distances without float32 BVH arithmetic."""
    triangles=np.asarray(triangles,dtype=np.float64);point=np.asarray(point,dtype=np.float64)
    a,b,c=np.moveaxis(triangles,1,0);ab=b-a;ac=c-a;ap=point-a
    normal=np.cross(ab,ac);area2=np.einsum('ij,ij->i',normal,normal)
    assert np.isfinite(triangles).all() and np.isfinite(point).all() and np.all(area2>0.)
    signed=np.einsum('ij,ij->i',ap,normal)
    u=np.einsum('ij,ij->i',np.cross(ap,ac),normal)/area2
    v=np.einsum('ij,ij->i',np.cross(ab,ap),normal)/area2
    inside=(u>=0.)&(v>=0.)&(u+v<=1.)
    result=np.full(len(triangles),np.inf);result[inside]=abs(signed[inside])/np.sqrt(area2[inside])
    for start,end in((a,b),(b,c),(c,a)):
        edge=end-start;fraction=np.einsum('ij,ij->i',point-start,edge)/np.einsum('ij,ij->i',edge,edge)
        closest=start+np.clip(fraction,0.,1.)[:,None]*edge
        result=np.minimum(result,np.linalg.norm(point-closest,axis=1))
    return result


def triangle_distance_controls():
    triangle=np.array([[[0.,0.,0.],[1.,0.,0.],[0.,1.,0.]]]);rows=[]
    for name,point,wanted in(
        ('interiorOnSurface',[.25,.25,0.],0.),
        ('normalSeparation',[.25,.25,2.],2.),
        ('outsideCoplanarBeyondVertex',[2.,0.,0.],1.),
        ('outsideCoplanarBeyondEdge',[.5,-1.,0.],1.),
    ):
        actual=float(triangle_distances64(point,triangle)[0]);assert actual==wanted,(name,actual,wanted)
        rows.append(dict(name=name,actualDistance=actual,expectedDistance=wanted))
    return dict(status='PASS independent float64 triangle-distance controls',measurements=rows,
                scope='Surface, normal-distance and coplanar outside-edge/vertex cases; no BVH nearest-distance value is used for acceptance.')


def physical_projection_guard(main,profile,include_negative_controls=False):
    """Validate points against the real raw outer mesh, not a UV remapping."""
    import bpy
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    cfg=profile['geometry']['skirt'];detail=cfg['sculptedPlates'];curves=detail['inlayOrnament']['curvesByTier'][1]
    coordinates=[]
    for curve in curves:
        if curve.get('coordinateSpace')!='relativeAngleZNative':continue
        count=curve.get('samples',detail['inlayOrnament']['samples'])
        coordinates.extend(main.hip_leaf_bezier(t,curve['controls']) for t in np.linspace(0.,1.,count))
    coordinates=np.asarray(coordinates);assert len(coordinates)>0
    results=[];negative_rows=[]
    for side in(-1,1):
        name=f'Hip {side} / leaf 1';core_name=f'Hip {side} / curved leaf 1';core=bpy.data.objects[core_name]
        lower=main.concept_hip_leaf_rows(side,1,cfg);normal=main.hip_leaf_normals(lower,name)
        count=lower.shape[0]*lower.shape[1];mesh=core.data;mesh.calc_loop_triangles()
        faces=np.asarray([tuple(triangle.vertices) for triangle in mesh.loop_triangles if all(index<count for index in triangle.vertices)],int)
        vertices=np.asarray([vertex.co[:] for vertex in mesh.vertices[:count]])/.0125
        tree=BVHTree.FromPolygons(vertices.tolist(),faces.tolist(),all_triangles=True)
        # Ray/BVH positions use float32 native coordinates. This numerical
        # bound derives from the actual input magnitude, not a balance/contact
        # tolerance and cannot conceal the old~.209-native remap separation.
        ulp=float(np.spacing(np.float32(max(1.,float(abs(vertices).max())))));bound=ulp*8
        center=side*(math.pi/2-detail['tiers'][1]['sideSweep'])
        target_chart=np.zeros((len(coordinates),1,4));target_chart[:,0,0]=center+side*coordinates[:,0];target_chart[:,0,1]=coordinates[:,1]
        target=main.hip_fair_body_rows(target_chart,detail,1)[0][:,0]
        points,field=main.hip_physical_surface_sample(name,lower,normal,detail,1,coordinates)
        def inspect(sample):
            distances=[];reported=[]
            for point in sample:
                hit,_,index,distance=tree.find_nearest(Vector(point));assert hit is not None
                reported.append(float(distance))
                # BVH supplies a candidate face only. Its float32 closest-point
                # distance loses precision on the dense acute triangles; the
                # independent float64 distance to that actual triangle is the
                # membership witness, with the original bound left unchanged.
                distances.append(float(triangle_distances64(point,vertices[faces[index:index+1]])[0]))
            delta=sample-target;along=np.einsum('ij,ij->i',delta,field)
            tangent=np.linalg.norm(delta-field*along[:,None],axis=1)
            lengths=np.linalg.norm(field,axis=1)
            flags=dict(finitePointsAndNormals=bool(np.isfinite(sample).all() and np.isfinite(field).all()),
                       unitNormals=bool(abs(lengths-1.).max()<1e-12),
                       actualOuterTriangleMembership=max(distances)<=bound,
                       onlyAnalyticNormalDisplacement=float(tangent.max())<=bound,
                       withinExistingNormalRayPad=float(abs(along).max())<=detail['attachmentProbeNative']+bound)
            return dict(status='PASS actual outer projection' if all(flags.values()) else 'FAIL physical projection contract',flags=flags,
                        samples=len(sample),float32UlpNative=ulp,numericalBoundNative=bound,
                        maximumDistanceToActualOuterTrianglesNative=max(distances),
                        unusedFloat32BVHReportedDistanceMaximumNative=max(reported),
                        maximumTangentialDriftNative=float(tangent.max()),maximumNormalProjectionNative=float(abs(along).max()))
        review=inspect(points);assert review['status'].startswith('PASS'),(side,review)
        values,_=chart_owner.load_authored_chart(detail,1);nr,nc=values.shape[:2]
        grid_ids=np.arange(count).reshape(nr,nc)
        boundary_ids=np.concatenate((grid_ids[0],grid_ids[1:,-1],grid_ids[-1,-2::-1],grid_ids[-2:0:-1,0]))
        boundary_coordinates=values.reshape(-1,2)[boundary_ids]
        exact_boundary,_=main.hip_physical_surface_sample(name,lower,normal,detail,1,boundary_coordinates,vertex_indices=boundary_ids)
        assert np.array_equal(exact_boundary,vertices[boundary_ids]),'Exact authored boundary API changed actual core vertex positions'
        review['exactBoundaryVertexSamples']=len(boundary_ids);review['exactBoundaryCoordinatesPreserved']=True
        review['side']=side;results.append(review)
        if include_negative_controls:
            outside=coordinates[:1].copy();outside[:,0]-=100.
            negative_rows.append(dict(side=side,**reject('outsidePhysicalProjection',lambda:main.hip_physical_surface_sample(name,lower,normal,detail,1,outside))))
            invalid,_,valid=main.hip_physical_surface_sample(name,lower,normal,detail,1,outside,strict=False)
            assert not valid.any() and np.isnan(invalid).all(),'Outside surface point was silently clamped'
            negative_rows.append(dict(side=side,**reject('nonfinitePhysicalProjection',lambda:main.hip_physical_surface_sample(name,lower,normal,detail,1,[[float('nan'),80.]]))))
            wrong_boundary=boundary_coordinates[:1].copy();wrong_boundary[:,0]+=.001
            negative_rows.append(dict(side=side,**reject('mismatchedExactBoundaryCoordinate',lambda:main.hip_physical_surface_sample(name,lower,normal,detail,1,wrong_boundary,vertex_indices=boundary_ids[:1]))))
            negative_rows.append(dict(side=side,**reject('outOfRangeExactBoundaryIndex',lambda:main.hip_physical_surface_sample(name,lower,normal,detail,1,boundary_coordinates[:1],vertex_indices=[count]))))
            original_name=core.name;core.name=f'QA temporarily missing source {side}'
            try:negative_rows.append(dict(side=side,**reject('missingActualCore',lambda:main.hip_physical_surface_sample(name,lower,normal,detail,1,coordinates[:1]))))
            finally:core.name=original_name
            bad=points.copy();bad[0]+=field[0]*.20;rejected=inspect(bad)
            assert rejected['status'].startswith('FAIL'),'Detached point was accepted as an actual outer hit'
            negative_rows.append(dict(side=side,name='detachedPointOnOldRemapScale',status='PASS negative rejected',flags=rejected['flags']))
            old_mesh=core.data;replacement=old_mesh.copy();core.data=replacement
            try:
                refreshed,_=main.hip_physical_surface_sample(name,lower,normal,detail,1,coordinates[:1])
                assert main.HIP_PHYSICAL_SURFACE_CACHE[core_name]['mesh'] is replacement
                assert float(abs(refreshed-points[:1]).max())<=bound,'Identical replacement mesh changed actual hit'
                negative_rows.append(dict(side=side,name='cacheRefreshesOnMeshReplacement',status='PASS fresh actual mesh used'))
            finally:
                core.data=old_mesh;main.HIP_PHYSICAL_SURFACE_CACHE.clear();bpy.data.meshes.remove(replacement)
    return dict(status='PASS actual core surface projection',results=results,negativeControls=negative_rows,
                scope='Current physical curve centres lie on actual outer triangles and move only along analytic normal rays. Outside targets rejected/no clamp; cache replacement checked. Numerical bound is8actualfloat32ULPs, not gameplay/contact/art acceptance.')

def actual_analytic_wall(main,baseline,profile,saved_scene=None,profile_sha=None):
    """Check the intentional new inner wall, preserving old outer/topology.

    An immutable old constructor supplies the same-row outer and closed mesh
    topology. The production wall helper receives seeded vertex groups, so
    this also exercises preservation of actual deform data during baking.
    """
    import bpy
    scene_path=ROOT/'docs/assets/dark_seducer/frame_fit_v17/armor_t_pose.blend'
    pin=sha(scene_path);bpy.ops.wm.open_mainfile(filepath=str(scene_path))
    baseline_bindings={side:wall_snapshot(bpy.data.objects[f'Hip {side} / curved leaf 1'],bpy.data.objects[f'Hip {side} / curved leaf 1'].data) for side in(-1,1)}
    rig=bpy.data.objects['Robert reference rig — authoring only']
    materials={value.name:value for value in bpy.data.materials};collections={'Armor':bpy.data.collections['Armor']}
    for owner in(main,baseline):
        owner.ARMOR_PROFILE=profile;owner.MATERIALS=materials;owner.COLLECTIONS=collections;owner.RIG=rig
    cfg=profile['geometry']['skirt'];detail=cfg['sculptedPlates'];nominal=float(detail['thicknessNative'])
    results=[];expected={};negative_rows=[]
    for side in(-1,1):
        lower=main.concept_hip_leaf_rows(side,1,cfg);normal=main.hip_leaf_normals(lower,f'Hip {side} / leaf 1')
        original=baseline.concept_hip_plate(f'Hip {side} / QA immutable paired source 1',lower,None,side,cfg)
        count=len(original.data.vertices)
        first=original.vertex_groups.new(name='QA wall source A');second=original.vertex_groups.new(name='QA wall source B')
        for index in range(count):
            weight=.2+.6*index/max(1,count-1);first.add([index],weight,'REPLACE');second.add([index],1.-weight,'REPLACE')
        bpy.context.view_layer.update();graph=bpy.context.evaluated_depsgraph_get();evaluated=original.evaluated_get(graph);mesh=evaluated.to_mesh()
        try:before=wall_snapshot(original,mesh)
        finally:evaluated.to_mesh_clear()
        shell=next(modifier for modifier in original.modifiers if modifier.type=='SOLIDIFY')
        main.hip_analytic_paired_wall(original,lower,normal,shell,detail)
        after=wall_snapshot(original,original.data);contract=wall_contract(before,after,normal,nominal)
        assert contract['status'].startswith('PASS'),(side,contract)
        assert not any(modifier.type=='SOLIDIFY' for modifier in original.modifiers)
        contract.update(side=side,seededFullDeformGroups=True);results.append(contract)
        core_name=f'Hip {side} / curved leaf 1';previous=bpy.data.objects.get(core_name)
        if previous is not None:previous.name=f'QA immutable baseline core source {side}'
        original.name=core_name
        for label,mutate in (
            ('sameThicknessWrongDirection',lambda data:data['vertices'].__setitem__(count,np.asarray(before['vertices'][0]+normal.reshape(-1,3)[0]*(nominal*.0125),dtype=np.float32))),
            ('halfThickness',lambda data:data['vertices'].__setitem__(count,np.asarray(before['vertices'][0]-normal.reshape(-1,3)[0]*(nominal*.0125*.5),dtype=np.float32))),
            ('movedOuter',lambda data:data['vertices'][0].__setitem__(0,float(data['vertices'][0,0]+.0125))),
        ):
            bad=copy.deepcopy(after);mutate(bad);review=wall_contract(before,bad,normal,nominal)
            assert review['status'].startswith('FAIL'),('Analytic wall negative accepted',label)
            negative_rows.append(dict(side=side,name=label,status='PASS negative rejected',flags=review['flags']))
        # The delivered builder evaluates the initial Pelvis ARMATURE even at
        # rest before replacing it with the final constant DQ palette. Blender
        # roundoff from that real transform must be reproduced, never waived.
        # Invoke the unchanged canonical attachment owner on this isolated
        # component rather than duplicating or approximating its algorithm.
        original.vertex_groups.clear()
        original.vertex_groups.new(name='Bip01 Pelvis').add(list(range(len(original.data.vertices))),1.,'REPLACE')
        reference=original.modifiers.new('Reference bone only','ARMATURE');reference.object=rig
        isolated=bpy.data.collections.new(f'QA analytic wall rest bake {side}');bpy.context.scene.collection.children.link(isolated)
        for linked in list(original.users_collection):linked.objects.unlink(original)
        isolated.objects.link(original)
        binding=baseline_bindings[side]
        palette={binding['groupNames'][index]:weight for index,weight in binding['groupRows'][0]}
        main.COLLECTIONS={'Armor':isolated};main.HIP_PLATE_BINDINGS={(side,1):palette}
        try:main.skin_hip_attachments()
        finally:main.COLLECTIONS=collections
        actual=bpy.data.objects[core_name];rest_baked=wall_snapshot(actual,actual.data)
        for linked in list(actual.users_collection):linked.objects.unlink(actual)
        collections['Armor'].objects.link(actual);bpy.data.collections.remove(isolated)
        expected[side]=(before,normal,rest_baked)
        contract['canonicalRestBakeMaximumCoordinateDeltaNative']=float(abs(after['vertices']-rest_baked['vertices']).max()/.0125)
        contract['canonicalRestBakeOwner']='Unchanged skin_hip_attachments on exact V17 rig, with original Pelvis reference modifier'
    assert sha(scene_path)==pin
    main.HIP_PHYSICAL_SURFACE_CACHE.clear()
    component_projection=physical_projection_guard(main,profile,include_negative_controls=True)
    saved=None
    if saved_scene is not None:
        scene_pin=sha(saved_scene);bpy.ops.wm.open_mainfile(filepath=str(saved_scene))
        assert bpy.context.scene.get('armorStudyProfileSha256')==profile_sha,('Actual saved wall profile differs',str(saved_scene))
        rows=[]
        for side in(-1,1):
            obj=bpy.data.objects[f'Hip {side} / curved leaf 1'];after=wall_snapshot(obj,obj.data);before,normal,rest_baked=expected[side]
            review=wall_contract(before,after,normal,nominal,check_groups=False,rest_baked=rest_baked)
            old_binding=baseline_bindings[side]
            old_rows=old_binding['groupRows'];new_rows=after['groupRows']
            assert old_rows and all(row==old_rows[0] for row in old_rows),'Expected actual V17 constant lower-leaf palette'
            exact_binding=(old_binding['groupNames']==after['groupNames'] and len(new_rows)==len(after['vertices']) and
                           all(row==old_rows[0] for row in new_rows))
            assert exact_binding,('Actual saved lower leaf source palette changed',side)
            review['actualV17FullVertexGroupsExact']=exact_binding;review['side']=side
            review['baselineV17BindingVertexCount']=len(old_rows);review['actualBindingVertexCount']=len(new_rows)
            review['bindingScope']='Actual V17 palette first proved uniform across ALL old vertices; identical full names/weights then required on EVERY new vertex. Density may differ; no sampled or truncated comparison.'
            assert review['status'].startswith('PASS'),('Actual saved analytic wall differs',side,review)
            rows.append(review)
        assert sha(saved_scene)==scene_pin
        saved_projection=physical_projection_guard(main,profile)
        saved=dict(status='PASS actual saved lower cores use full analytic wall',scene=str(saved_scene),sceneSha256=scene_pin,results=rows,surfaceProjection=saved_projection)
    return dict(status='PASS full analytic paired-wall contract',baselineScene=str(scene_path),baselineSceneSha256=pin,
                constructorResults=results,negativeControls=negative_rows,componentSurfaceProjection=component_projection,savedScene=saved,
                scope='Outer coordinates, closed topology, materials, UVs and seeded groups retained; every new inner vertex is a full analytic normal offset. Actual saved T additionally matches the analytic wall and V17 lower bindings. Inner geometry is intentionally corrected, never claimed unchanged. Existing four-shell,1.1, contact and motion checks remain mandatory.')

def actual_chart(main,profile):
    main.ARMOR_PROFILE=profile;detail=profile['geometry']['skirt']['sculptedPlates'];cfg=profile['geometry']['skirt']
    values,review=chart_owner.load_authored_chart(detail,1)
    readback=[]
    for side in(-1,1):
        actual=main.sculpted_hip_chart(side,1,cfg,progress_values=chart_owner.cut_progress(chart_owner.cut_definition(detail,1)))
        center=side*(math.pi/2-detail['tiers'][1]['sideSweep'])
        recovered=np.stack(((actual[:,:,0]-center)*side,actual[:,:,1]),axis=-1)
        error=float(abs(recovered-values).max());assert error<1e-12
        readback.append(dict(side=side,maximumRelativeChartReadbackError=error))
    points,expected=triangle_samples(values);inverse=main.hip_physical_chart_parameters(detail,1,points)
    error=float(abs(inverse-expected).max());assert error<1e-7,('Actual chart inverse row-index UV mismatch',error)
    reconstructed=np.asarray([main.hip_leaf_chart_sample(values,t,q) for t,q in inverse])
    # The sampler is bilinear while inverse lookup uses the fixed triangles.
    # Retain the actual discrepancy as a measured diagnostic, not an invented
    # art/contact threshold or a substitute for actual finish/shell checks.
    def fair(coords):
        chart=np.zeros((len(coords),1,4));chart[:,0,0]=math.pi/2-detail['tiers'][1]['sideSweep']+coords[:,0];chart[:,0,1]=coords[:,1]
        return main.hip_fair_body_rows(chart,detail,1)[0][:,0]
    distances=np.linalg.norm(fair(reconstructed)-fair(points),axis=1)
    diagnostic=dict(scope='MEASURED UNUSED triangle-inverse/bilinear-sampler route; current physical inlays use actual core projection, tested separately',
                    maximumAngleErrorRadians=float(abs(reconstructed[:,0]-points[:,0]).max()),
                    maximumHeightErrorNative=float(abs(reconstructed[:,1]-points[:,1]).max()),
                    maximumFairSurfaceErrorNative=float(distances.max()),medianFairSurfaceErrorNative=float(np.median(distances)))
    # All currently authored physical curve centre samples must stay in cut.
    curves=detail['inlayOrnament']['curvesByTier'][1];curve_rows=[]
    actual_rows=main.concept_hip_leaf_rows(1,1,cfg)
    for curve in curves:
        if curve.get('coordinateSpace')!='relativeAngleZNative':continue
        count=curve.get('samples',detail['inlayOrnament']['samples'])
        p=np.asarray([main.hip_leaf_bezier(t,curve['controls']) for t in np.linspace(0.,1.,count)])
        uv=main.hip_physical_chart_parameters(detail,1,p)
        assert np.isfinite(uv).all()
        centres=np.asarray([main.hip_leaf_chart_sample(actual_rows,t,q) for t,q in uv])
        deviations=np.linalg.norm(centres-fair(p),axis=1)
        curve_rows.append(dict(name=curve['name'],samples=count,status='PASS physical centre samples inside fixed cut',
                              unusedBilinearCentreToAnalyticTargetMaximumNative=float(deviations.max()),
                              unusedBilinearCentreToAnalyticTargetMedianNative=float(np.median(deviations)),
                              centreDistanceScope='UNUSED bilinear route diagnostic; current placement is actual core projection with its own guard'))
    assert curve_rows,'Expected actual physical lower-inlay controls'
    return dict(status='PASS actual authored chart/inverse readback',loader=review,sideReadback=readback,
                triangleSampleCount=len(points),maximumUvError=error,physicalSamplerDiagnostic=diagnostic,
                actualPhysicalInlayCurves=curve_rows,
                scope='Actual pinned lower chart, strict inverse, row-index sampling and curve centre inclusion. Full-width decoration, closed shells, SOURCE, contacts and artistic match require their own checks.')

def main():
    p=argparse.ArgumentParser();p.add_argument('--profile',type=Path,required=True);p.add_argument('--profile-sha',required=True)
    p.add_argument('--renderer-sha',required=True);p.add_argument('--chart-helper-sha',required=True)
    p.add_argument('--output',type=Path,required=True);p.add_argument('--smoke-only',action='store_true');p.add_argument('--component-only',action='store_true');p.add_argument('--scene',type=Path)
    p.add_argument('--fixture-dir',type=Path)
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
    assert not(a.smoke_only and a.component_only)
    assert a.smoke_only or a.component_only or a.scene is not None,'Final guard requires actual saved T scene'
    renderer=ROOT/'tools/blender_dark_seducer_blockout.py';helper=ROOT/'tools/dark_seducer_plate_chart.py'
    baseline_path=HERE/'baseline_renderer_v17.py';old_path=ROOT/'tools/body_assets/dark_seducer_frame_fit_v17.json'
    assert sha(a.profile)==a.profile_sha and sha(renderer)==a.renderer_sha and sha(helper)==a.chart_helper_sha
    pins={str(path.resolve()):sha(path) for path in(a.profile,renderer,helper,baseline_path,old_path,Path(__file__))}
    profile=json.loads(a.profile.read_text());old=json.loads(old_path.read_text())
    if not a.smoke_only:
        setting=profile['geometry']['skirt']['sculptedPlates']['tiers'][1]['authoredChart'];path=(ROOT/setting['file']).resolve()
        assert path.is_relative_to(ROOT) and sha(path)==setting['sha256'];pins[str(path)]=setting['sha256']
        baseline_scene=ROOT/'docs/assets/dark_seducer/frame_fit_v17/armor_t_pose.blend';pins[str(baseline_scene)]=sha(baseline_scene)
    if a.scene is not None:pins[str(a.scene.resolve())]=sha(a.scene)
    production=load_module(renderer,'v19_actual_chart_owner');baseline=load_module(baseline_path,'v19_baseline_chart_owner')
    fixture_dir=None if a.fixture_dir is None else a.fixture_dir.resolve()
    if fixture_dir is not None:assert fixture_dir.is_dir() and fixture_dir.is_relative_to(ROOT)
    controls=helper_controls(production,fixture_dir);legacy=legacy_path_equality(production,baseline,old)
    offset_controls=multi_knot_offset_controls(production,profile);distance_controls=triangle_distance_controls()
    actual=None if a.smoke_only else actual_chart(production,profile)
    analytic_wall=None if a.smoke_only else actual_analytic_wall(production,baseline,profile,a.scene,a.profile_sha)
    assert all(sha(Path(path))==pin for path,pin in pins.items()),'Chart test inputs changed during run'
    result=dict(status=('PASS prepared loader/inverse smoke only' if a.smoke_only else 'PASS authored-chart component controls only' if a.component_only else 'PASS owned authored-chart regression'),
                inputSha256=pins,inputFilesUnchanged=True,smokeOnly=a.smoke_only,componentOnly=a.component_only,
                loaderInverseControls=controls,legacyPath=legacy,multiKnotOffsetControls=offset_controls,triangleDistanceControls=distance_controls,actualChart=actual,actualAnalyticWall=analytic_wall,
                scope='New owned loader/physical inverse and analytic paired-wall contract with negative fixtures. Existing four-shell/1.1/contact/SOURCE/native/art checks remain separate. Smoke/component-only modes cannot satisfy final QA; intentional lower inner-wall correction is tested explicitly.')
    a.output.write_text(json.dumps(result,indent=2)+'\n');print(result['status'],flush=True)

if __name__=='__main__':main()
