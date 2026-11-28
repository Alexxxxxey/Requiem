"""Focused preservation and native geometry checks for the short-wrap trial."""
import argparse,hashlib,json,struct,unittest
from pathlib import Path
import numpy as np
from build_dark_seducer_blockout import export_body
from requiem_body import _native_surface_blocks, underwrap_base
from review_requiem_linen_wraps import pose_points,recipe_matrices
from test_robert_underwear import closed_shell_stats,bed_review_cases,posed_normals
from vanilla_skirt_binding import load_wrap_profile, wrap_native_names
ROOT=Path(__file__).resolve().parents[1]
EXTRA=('Tri Groin 1 Requiem Short Front','Tri Groin 1 Requiem Short Back')
class ShortWrapChecks(unittest.TestCase):
 def test_current_underwear_and_all_native_parts_remain_exact(self):
  old_path=ROOT/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v9/garments.json'
  if GARMENTS is not None:
   old=json.loads(old_path.read_text())
   self.assertEqual(GARMENTS['meshes'][:7],old['meshes']);self.assertEqual(GARMENTS['bones'],old['bones'])
  else:
   self.assertEqual(hashlib.sha256(old_path.read_bytes()).hexdigest(),PROFILE['baseGarmentsSha256'])
  for code in RACES:
   path=f'meshes/Requiem/bodies/robert_frame/{code}_f.nif';before=(BEFORE/path).read_bytes();after=(COMPONENT/path).read_bytes()
   if BASE_PINS:
    existing=_native_surface_blocks(before)['shapes']
    before=underwrap_base(before,BASE_PINS[code],[name for name in CURRENT_PANELS if name in existing])
   a=_native_surface_blocks(before);b=_native_surface_blocks(after)
   self.assertEqual(len(b['records']),len(a['records'])+4*len(EXTRA))
   for i in range(1,len(a['records'])):self.assertEqual(a['records'][i],b['records'][i],(code,i))
   if PROFILE.get('hipTie'):
    reference=ROOT/'docs/assets/bodies/female_fit_v1/robert_short_wrap_v14/native_preview/meshes/Requiem/bodies/robert_frame/im_f.nif'
    first=len(a['records'])
    baseline=_native_surface_blocks(reference.read_bytes())['records'][-8:]
    for side in (0,1):
     underlap=PROFILE.get('frontUnderlap')
     refitted=underlap and any(underlap[field][side] for field in ('extensionDegrees','cornerDrop','clearance'))
     if PROFILE.get('frontPress'):refitted=True
     start=4*side
     if not refitted:
      self.assertEqual(b['records'][first+start:first+start+4],baseline[start:start+4])
    if PROFILE.get('frontUnderlap') and code==RACES[0]:
     self.check_local_front_cut(reference)
   old=export_body(BEFORE/path,expected_mesh_count=None);new=export_body(COMPONENT/path,expected_mesh_count=17+len(EXTRA))
   if PROFILE.get('frontPress') and code=='im':
    previous='robert_front_wrap_v17' if PROFILE.get('rearFall') else 'robert_refined_wrap_v16'
    pins=ROOT/'docs/assets/bodies/female_fit_v1'/previous/'delivery_verification.json'
    if hashlib.sha256((BEFORE/path).read_bytes()).hexdigest()==json.loads(pins.read_text())['shippedSha256'][code]:
     self.check_local_sections(old,new)
   self.assertEqual(old['bones'],new['bones'])
   for expected,actual in zip(old['meshes'][:17],new['meshes'][:17]):
    for field in ('name','vertices','normals','uv','faces','weights','sourceTexture','renderState'):self.assertEqual(expected[field],actual[field])
 def check_local_front_cut(self,reference):
  old={r['name']:r for r in export_body(reference,expected_mesh_count=19)['meshes']}
  config=PROFILE['frontUnderlap']
  for side,row in enumerate(PANELS[:2]):
   panel=row['panel'];name=panel['nativeName'];before=old[name];after=PARTS[name]
   self.assertEqual(before['faces'],after['faces'])
   rows,cols=row['midSurfaceGridShape']
   u=np.linspace(panel['thetaStart'],panel['thetaEnd'],cols)
   v=np.linspace(0,1,rows)
   allowed=(np.abs(u)[None,:]<config['angularWidth']) & (v[:,None]<config['heightFraction'])
   fixed=~allowed.ravel()[row['midSurfaceIndices']]
   original_points=np.asarray(before['vertices']);current_points=np.asarray(after['vertices'])
   np.testing.assert_array_equal(original_points[fixed,2],current_points[fixed,2])
   fixed_xy=fixed
   if PROFILE.get('frontPress'):
    base=json.loads((ROOT/PROFILE['baseProfile']).read_text())
    angle=np.degrees(np.arctan2(original_points[:,0],original_points[:,1]-base['sectionAxisY']))
    lo,_,_,hi=PROFILE['frontPress']['degrees']
    fixed_xy=fixed & ((angle<lo)|(angle>hi))
    if PROFILE.get('rearFall'):
     fixed_xy &= np.abs(angle)<180-PROFILE['rearFall']['fadeFromRearDegrees'][1]
   np.testing.assert_array_equal(original_points[fixed_xy],current_points[fixed_xy])
   for bone in set(before['weights'])|set(after['weights']):
    original=dict(before['weights'].get(bone,[]));current=dict(after['weights'].get(bone,[]))
    self.assertEqual({i:w for i,w in original.items() if fixed[i]}, {i:w for i,w in current.items() if fixed[i]})
   if config['cornerDrop'][side]:
    tip=cols-1 if side==0 else 0
    self.assertGreater(before['vertices'][tip][2]-after['vertices'][tip][2],.4)
 def check_local_sections(self,before,after):
  base=json.loads((ROOT/PROFILE['baseProfile']).read_text())
  pattern=PROFILE['frontPress'];lo,start,end,hi=pattern['degrees']
  prior={row['name']:row for row in before['meshes']}
  for authored,row in zip(PANELS,after['meshes'][17:]):
   old=prior[row['name']]
   for key in ('faces','uv','weights','sourceTexture','renderState'):
    self.assertEqual(old[key],row[key],(row['name'],key))
   p=np.asarray(old['vertices']);q=np.asarray(row['vertices'])
   if 'midSurfaceGridShape' not in authored:
    np.testing.assert_array_equal(p,q)
    np.testing.assert_array_equal(old['normals'],row['normals'])
    continue
   np.testing.assert_array_equal(p[:,2],q[:,2])
   theta=np.degrees(np.arctan2(p[:,0],p[:,1]-base['sectionAxisY']))
   if PROFILE.get('rearFall'):
    if row['name']==EXTRA[1]:
     np.testing.assert_array_equal(p,q)
     np.testing.assert_array_equal(old['normals'],row['normals'])
    fixed=np.abs(theta)<180-PROFILE['rearFall']['fadeFromRearDegrees'][1]
    np.testing.assert_array_equal(p[fixed],q[fixed])
    front=np.abs(theta)<=90
    np.testing.assert_array_equal(np.asarray(old['normals'])[front],np.asarray(row['normals'])[front])
    continue
   away=(theta<lo)|(theta>hi)
   np.testing.assert_array_equal(p[away],q[away])
   # Measure vertical curvature only on columns lying entirely in the
   # pressed section. Rims and partial columns in the feather are excluded.
   rows,cols=authored['midSurfaceGridShape'];count=rows*cols
   central=((theta[:count]>=start)&(theta[:count]<=end)).reshape(rows,cols).all(axis=0)
   curve=[]
   for sample in (p,q):
    radii=np.linalg.norm(sample[:count,:2]-[0,base['sectionAxisY']],axis=1).reshape(rows,cols)
    curvature=np.diff(radii[:,central],n=2,axis=0)
    curve.append(np.mean(np.abs(curvature)))
   self.assertLess(curve[1],.50*curve[0],row['name'])
 def check_rear_profile(self):
  # Horizontal triangle cuts give the actual strict side silhouette,
  # including the off-centre points on the two buttocks and the loose hem.
  heights=np.linspace(69.,80.,111)
  def rear_edge(names):
   tri=np.concatenate([np.asarray(PARTS[n]['vertices'])[PARTS[n]['faces']] for n in names])
   a=tri.reshape(-1,3);b=np.roll(tri,-1,axis=1).reshape(-1,3)
   depths=[]
   for z in heights:
    crosses=(a[:,2]<z)!=(b[:,2]<z)
    start,end=a[crosses],b[crosses]
    fraction=(z-start[:,2])/(end[:,2]-start[:,2])
    depths.append(-(start[:,1]+fraction*(end[:,1]-start[:,1])).min())
   return np.asarray(depths)
  body=rear_edge(('Tri Groin 0','Tri Right Upper Leg','Tri Chest 0'))
  wrap=rear_edge(('Tri Groin 1',*EXTRA[:3]))
  self.assertLessEqual(abs(heights[np.argmax(wrap)]-heights[np.argmax(body)]),.5)
  gap=wrap-body
  def clearance(z):return np.interp(z,heights,gap)
  for z,span in ((72.1,1.4),(77.6,1.8)):
   self.assertLess(abs(clearance(z)-.5*(clearance(z-span)+clearance(z+span))),.16)
  self.assertLess(clearance(69),1.4)
  self.assertGreater(gap.min(),0.)
 def test_two_real_closed_panels_match_native_geometry_and_complete_weights(self):
  reports=[]
  for row,name in zip(PANELS,EXTRA):
   stats=closed_shell_stats(row['vertices'],row['faces'])
   for field in ('geometricBoundaryEdges','nonmanifoldEdges','inconsistentlyOrientedEdges','degenerateFaces'):self.assertEqual(stats[field],0,(name,stats))
   self.assertGreater(stats['signedVolume'],0)
   actual=PARTS[name]
   for field in ('vertices','normals','uv'):np.testing.assert_array_equal(actual[field],np.asarray(row[field],dtype=np.float32))
   self.assertEqual(actual['faces'],row['faces']);self.assertLess(len(actual['faces']),65536);self.assertLess(len(actual['vertices']),65536)
   for bone,entries in row['weights'].items():np.testing.assert_allclose(actual['weights'][bone],np.asarray(entries,dtype=np.float32),rtol=0,atol=1e-7)
   if 'midSurfacePoints' in row:
    count=len(row['midSurfacePoints']);v=np.asarray(row['vertices'])
    thickness=PROFILE['hipTie']['thickness'] if row.get('constructionRole')=='gathered_drape' else PROFILE['shortOuterWrap']['thicknessNative']
    np.testing.assert_allclose(np.linalg.norm(v[:count]-v[count:2*count],axis=1),thickness,rtol=0,atol=1e-10)
   reports.append({'mesh':name,**stats,'vertices':len(row['vertices']),'faces':len(row['faces'])})
  (EVIDENCE/'panel_geometry.json').write_text(json.dumps({'status':'PASS','panels':reports},indent=2)+'\n')
 def test_both_thickness_lanes_and_rims_share_one_normalized_motion_field(self):
  for row in PANELS:
   dense={bone:dict(entries) for bone,entries in row['weights'].items()};totals=np.zeros(len(row['vertices']))
   for bone,entries in dense.items():
    for index,value in entries.items():self.assertGreaterEqual(value,0);totals[index]+=value
   np.testing.assert_allclose(totals,1,rtol=0,atol=1e-8)
   if 'stationGridShape' in row:
    stations, columns=row['stationGridShape']
    for entries in dense.values():
     for station in range(stations):
      root=station*columns
      for index in range(root+1,root+columns):
       self.assertEqual(entries.get(root,0),entries.get(index,0))
    continue
   for i,source in enumerate(row['midSurfaceIndices']):
    for bone,entries in dense.items():self.assertEqual(entries.get(i,0),entries.get(source,0),(row['name'],bone,i))
   if row.get('constructionRole')=='gathered_drape':continue
   columns=row['midSurfaceGridShape'][1]
   if 'splitLap' in PROFILE['shortOuterWrap']:
    thigh = row['panel']['thighBone']
    if 'skirtBinding' in PROFILE:
     self.assertTrue(set(dense) <= set(NATIVE['bones']))
     self.assertIn('Bip01 Spine', dense)
    else:
     self.assertEqual(set(dense), {thigh, 'Bip01 Pelvis', 'Bip01 Spine1'})
    self.assertGreater(max(dense[thigh].get(i, 0) for i in range(columns)), .5)
    continue
   for i in range(columns):
    total=sum(dense.get(bone,{}).get(i,0) for bone in ('Bip01 L Thigh','Bip01 R Thigh'))
    self.assertAlmostEqual(total,1,places=8)
 def test_native_bounds_and_materials(self):
  if PROFILE.get('rearFall'):self.check_rear_profile()
  path=COMPONENT/'meshes/Requiem/bodies/robert_frame/im_f.nif';raw=path.read_bytes();layout=_native_surface_blocks(raw)
  source_properties=layout['shapes']['Tri Groin 1']['properties']
  for name in EXTRA:
   row=PARTS[name];self.assertTrue(row['renderState']['oneSided']);self.assertEqual(layout['shapes'][name]['properties'],source_properties)
   self.assertEqual(row['sourceTexture'],PARTS['Tri Groin 1']['sourceTexture'])
   points=np.asarray(row['vertices']);native=row['nativeLayout']
   if 'skirtBinding' in PROFILE:
    instance=layout['instances'][layout['shapes'][name]['instance']]
    for link,entry in zip(instance['links'],layout['skins'][instance['data']]['palette']):
     values=np.asarray(entry['inverseBind']);matrix=np.eye(4)
     matrix[:3,:3]=values[:9].reshape(3,3)*values[12];matrix[:3,3]=values[9:12]
     bone=layout['nodes'][link]
     np.testing.assert_allclose(np.asarray(NATIVE['bones'][bone]['world'])@matrix,np.eye(4),atol=2e-4,
                                err_msg=f'{name}: {bone} must use the target rest transform')
   for sphere in [dict(offset=native['boundsOffset'])]+native['boneSpheres']:
    target=points
    if 'inverseBind' in sphere:
     bind=sphere['inverseBind'];target=points[sphere['vertexIndices']]@(np.reshape(bind[:9],(3,3))*bind[12]).T+bind[9:12]
    *center,radius=struct.unpack_from('<4f',raw,sphere['offset']);self.assertLessEqual(float(np.linalg.norm(target-center,axis=1).max()),radius+1e-3)
 def test_sampled_motion_keeps_real_panel_triangles(self):
  bank=ROOT/'Animations/xbase_anim/requiem_bed.kf';raw=bank.read_bytes();cases=bed_review_cases(NATIVE,raw,fold_probe=True)
  recipes=json.loads((ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/candidate/form_study_report.json').read_text());recipes={r['pose']:r['recipe'] for r in recipes['formStudy']['poses']}
  cases.extend({'name':name,'matrices':recipe_matrices(NATIVE,recipes[name])} for name in ('a','t','raised','stride','sit'))
  wide=json.loads((ROOT/'tools/body_assets/short_wrap_review_poses_v10.json').read_text())['poses']['wide_stride']
  cases.append({'name':'wide_stride','matrices':recipe_matrices(NATIVE,wide)})
  if PROFILE.get('drapeRefinement'):
   from test_sleep_variants import sampler
   from bake_furniture_contacts import rig_fk
   fk=rig_fk(NATIVE['bones'])
   inverse={name:np.linalg.inv(row['world']) for name,row in NATIVE['bones'].items()}
   loops=[('xbase_anim_female/zz_requiem_walk.kf','walkforward',np.arange(12)/12),
          ('xbase_anim/requiem_chair.kf','requiemchair40',[.5])]
   for source,group,phases in loops:
    channels,keys,at=sampler((ROOT/'Animations'/source).read_bytes())
    start,stop=[keys[group+': '+tag] for tag in ('loop start','loop stop')]
    for phase in phases:
     time=start+phase*(stop-start)
     world=fk({bone:[at(bone,c,time) for c in (0,1)] for bone in channels})
     cases.append(dict(name=f'{group}_{phase:.3f}',group=group,
                       matrices={bone:world[bone]@inverse[bone] for bone in inverse}))
  report=[];tie_report=[]
  for case in cases:
   ordinary=case['name'] in ('a','t','raised','stride','wide_stride') or case.get('group')=='walkforward'
   seated=case.get('group')=='requiemchair40'
   fitted = 'splitLap' in PROFILE['shortOuterWrap']
   posed_panels = []
   if fitted:
    from test_kimodo_run_animation import intersecting_triangles
    skin = np.concatenate([pose_points(row,case['matrices'])[row['faces']] for row in NATIVE['meshes']
                           if row['name'] in ('Tri Chest 0','Tri Groin 0','Tri Right Upper Leg')])
   for authored,name in zip(PANELS[:2],EXTRA[:2]):
    row=PARTS[name];points=pose_points(row,case['matrices']);f=np.asarray(row['faces']);tri=points[f]
    cross=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);area=np.linalg.norm(cross,axis=1);outer=authored['outerFaceCount']
    normals=posed_normals(row,case['matrices'])[f[:outer]].mean(1);cosine=(cross[:outer]*normals).sum(1)/(area[:outer]*np.maximum(np.linalg.norm(normals,axis=1),1e-12))
    self.assertTrue(np.isfinite(points).all());self.assertGreater(float(area.min()),1e-10)
    report.append({'pose':case['name'],'mesh':name,'minimumDoubleArea':float(area.min()),'minimumOuterNormalCosine':float(cosine.min()),'outerFacesOpposingSkinnedNormals':int((cosine<0).sum())})
    if fitted:
     posed_panels.append(tri[:outer])
     hits = {i for i,j in intersecting_triangles(tri[:outer],skin)}
     report[-1]['outerFacesCrossingSkin'] = len(hits)
     if ordinary or seated or case['name']=='sit':
      self.assertFalse(hits,(name,case['name'],len(hits)))
     if case['name'] in ('a','t','raised','stride','wide_stride'):
      self.assertGreaterEqual(float(cosine.min()),0,(name,case['name']))
   if fitted:
    pairs = intersecting_triangles(*posed_panels)
    for side, result in enumerate(report[-2:]):
     result['outerFacesCrossingOtherLap'] = len({pair[side] for pair in pairs})
    self.assertFalse(pairs, ('overlap crosses itself', case['name'], len(pairs)))
   if PROFILE.get('hipTie'):
    pieces={}
    for authored,name in zip(PANELS[2:],EXTRA[2:]):
     row=PARTS[name];points=pose_points(row,case['matrices']);f=np.asarray(row['faces'])
     outer=points[f[:authored.get('outerFaceCount',len(f))]]
     role=authored['constructionRole'];pieces[role]=outer
     hits={a for a,_ in intersecting_triangles(outer,skin)}
     record={'pose':case['name'],'mesh':name,'facesCrossingSkin':len(hits)}
     if ordinary or seated or role!='gathered_drape':
      self.assertFalse(hits,(name,case['name'],len(hits)))
     if role=='gathered_drape':
      overlaps=[len({a for a,_ in intersecting_triangles(outer,lap)}) for lap in posed_panels]
      record['outerFacesCrossingV14Laps']=overlaps
      if ordinary:self.assertEqual(overlaps,[0,0],(name,case['name']))
     tie_report.append(record)
    for tip,authored in zip(('longEnd','shortEnd'),PANELS[-2:]):
     rim=2*(authored['stationGridShape'][1]-1)
     self.assertTrue(any(intersecting_triangles(pieces[tip][:rim],pieces[core]) for core in ('turn','cross')),
                     (tip,case['name'],'unattached root section'))
  if tie_report:
   (EVIDENCE/'hip_tie_motion.json').write_text(json.dumps({'poses':tie_report},indent=2)+'\n')
  (EVIDENCE/'panel_motion.json').write_text(json.dumps({'status':'PASS bounded pose gates; see per-pose contact and orientation diagnostics','bankSha256':hashlib.sha256(raw).hexdigest(),'poses':report,'limits':f'{len(cases)} sampled poses. Crossing counts apply to outer facets only, excluding tucked underwrap contacts.'},indent=2)+'\n')
  self.assertEqual(hashlib.sha256(bank.read_bytes()).hexdigest(),hashlib.sha256(raw).hexdigest())
if __name__=='__main__':
 parser=argparse.ArgumentParser()
 parser.add_argument('--component',type=Path,required=True)
 parser.add_argument('--before-component',type=Path,default=ROOT/'optional/requiem_visuals')
 parser.add_argument('--profile',type=Path,default=ROOT/'tools/body_assets/robert_short_wrap_v10.json')
 parser.add_argument('--panel-dump',type=Path,help='Separate authored panels from build_robert_wrap_trial')
 parser.add_argument('--races',nargs='+',default=['im','de'],help='Third-person variants present in the tested component')
 parser.add_argument('--evidence',type=Path,help='Destination for geometry and motion receipts')
 args=parser.parse_args();COMPONENT=args.component;BEFORE=args.before_component
 RACES=args.races
 delivery=json.loads((ROOT/'tools/body_assets/robert_frame_delivery_v1.json').read_text())
 active=delivery.get('outerWrap',{})
 BASE_PINS=active.get('underwrapSha256')
 CURRENT_PANELS=wrap_native_names(load_wrap_profile(ROOT/active['profile'])) if active else []
 PROFILE=load_wrap_profile(args.profile)
 if 'splitLap' in PROFILE['shortOuterWrap']:
  if not args.panel_dump or not args.evidence:parser.error('A split-lap trial needs --panel-dump and --evidence')
  GARMENTS=None
  PANELS=json.loads(args.panel_dump.read_text())
  EXTRA=wrap_native_names(PROFILE)
  EVIDENCE=args.evidence
 else:
  garment_path=ROOT/PROFILE['compactFit']['garmentsJson']
  GARMENTS=json.loads(garment_path.read_text())
  PANELS=[r for r in GARMENTS['meshes'] if r.get('constructionRole')=='short_outer_wrap_panel']
  EVIDENCE=args.evidence or garment_path.parent
 assert len(PANELS)==len(EXTRA)
 EVIDENCE.mkdir(parents=True,exist_ok=True)
 NATIVE=export_body(COMPONENT/'meshes/Requiem/bodies/robert_frame/im_f.nif',expected_mesh_count=17+len(EXTRA));PARTS={r['name']:r for r in NATIVE['meshes']}
 result=unittest.TextTestRunner(verbosity=2).run(unittest.defaultTestLoader.loadTestsFromTestCase(ShortWrapChecks));raise SystemExit(0 if result.wasSuccessful() else 1)
