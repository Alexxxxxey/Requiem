"""Focused read-only V18 contour/paired-placement QA; only evidence writes.

Full canonical motion FAIL is retained; its protected completion gates are
separate. Refit mode requires the actual SOURCE suite, never a cloth waiver.
"""
import argparse,hashlib,json,runpy,sys,time,traceback
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');HERE=Path(__file__).resolve().parent
RENDERER=ROOT/'tools/blender_dark_seducer_blockout.py';BASE=ROOT/'docs/assets/dark_seducer/frame_fit_v17'
REJECTED=ROOT/'docs/assets/dark_seducer/frame_fit_v12/reproduce_checks'
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
p=argparse.ArgumentParser();p.add_argument('--group',choices=('primary','plates','construction','finite'),required=True);p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--profile-sha',required=True);p.add_argument('--renderer-sha',required=True);p.add_argument('--cloth-scope',choices=('frozen','refit'),required=True);p.add_argument('--allow-tier-offsets',action='store_true');p.add_argument('--allow-suspension-progress',action='store_true')
a=p.parse_args(sys.argv[sys.argv.index('--')+1:]);STUDY=a.study_dir.resolve();PROFILE=a.profile.resolve()
expected={str(PROFILE):a.profile_sha,str(RENDERER):a.renderer_sha,str(ROOT/'tools/armor_mesh_contacts.py'):sha(ROOT/'tools/armor_mesh_contacts.py')}
assert all(sha(Path(path))==value for path,value in expected.items())
common=['--study-dir',STUDY,'--profile',PROFILE,'--profile-sha',a.profile_sha,'--renderer-sha',a.renderer_sha]
scope_args=common+['--cloth-scope',a.cloth_scope]+(['--allow-tier-offsets'] if a.allow_tier_offsets else [])+(['--allow-suspension-progress'] if a.allow_suspension_progress else [])
freeze_scope='plate' if a.cloth_scope=='frozen' else 'fit';freeze_file='plate_revision_review.json' if freeze_scope=='plate' else 'fit_revision_review.json'
groups={
 'primary':[
  ('profile_scope',HERE/'scope_audit.py',scope_args),
  ('scene',ROOT/'tools/verify_requiem_body_scene.py',['--armor-study-dir',STUDY,'--armor-profile',PROFILE]),
  ('frozen',ROOT/'tools/check_dark_seducer_boot_revision.py',['--study-dir',STUDY,'--profile',PROFILE,'--change-scope',freeze_scope,'--before-dir',BASE]),
 ]+([('source',ROOT/'docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/test_source_cloth_weights.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'source_binding_regression.json'])] if a.cloth_scope=='refit' else []),
 'plates':[
  ('thickness',ROOT/'docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/check_actual_plate_thickness.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_thickness_review.json']),
  ('shell',ROOT/'tools/test_dark_seducer_shell_offsets.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--rejected-scene',REJECTED/'rejected_plate_miter.blend','--rejected-profile',REJECTED/'rejected_plate_miter_profile.json','--maximum-offset-factor','1.1','--output',STUDY/'shell_offset_regression.json']),
  ('plate_finish',ROOT/'tools/test_dark_seducer_plate_finishes.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_finish_regression.json']),
  ('nesting',ROOT/'tools/test_dark_seducer_plate_nesting.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_nesting_regression.json']),
 ],
 'construction':[
  ('full_construction',ROOT/'tools/check_dark_seducer_construction.py',['--study-dir',STUDY,'--profile',PROFILE,'--groups','skirt','--before-dir',BASE,'--output',STUDY/'skirt_construction_review.json']),
  ('all_belt',HERE/'all_belt_contacts.py',['--study-dir',STUDY,'--profile',PROFILE]),
 ],
 'finite':[('finite',HERE/'finite_mesh_scan.py',common)],
}
result=dict(group=a.group,status='RUNNING focused V18 QA',clothScope=a.cloth_scope,relativeTierNormalOffsetsAuthorized=a.allow_tier_offsets,suspensionProgressAuthorized=a.allow_suspension_progress,frozenInputs=expected,checks=[],scope='Current focused contour/placement evidence with explicit cloth mode. Profile/renderer scope, exact protected groups, physical shells, complete core/trim contacts and full canonical motion are separate receipts. No test acceptance threshold is changed.')
out=STUDY/('qa_'+a.group+'_execution.json')
def protected_pose_gates(actual):
 protected={pose:actual['poses'][pose]['skirtConstruction']['status'].startswith('PASS') for pose in ('t','a','cast')}
 stride=actual['poses']['stride']['skirtConstruction'];hip=stride['sideHipKnownContacts']
 protected.update(strideHipBodyZero=hip['body']['crossingTrianglePairs']==0,strideHipArmZero=hip['armArmor']['crossingTrianglePairs']==0,strideNewGarmentBodyZero=stride['newGarmentToVisibleBody']['crossingTrianglePairs']==0,strideNewGarmentArmZero=stride['newGarmentToArmArmor']['crossingTrianglePairs']==0)
 stacks={pose:actual['poses'][pose]['skirtConstruction']['actualPlateStack']['status'] for pose in ('t','a','cast','stride','sit')}
 protected.update({pose+'ActualPlateStackPass':status.startswith('PASS') for pose,status in stacks.items()})
 attachments=stride['attachments'];protected['strideFourAttachmentsPass']=len(attachments)==4 and all(row['status']=='PASS' for row in attachments)
 axes={pose:[row['rivet']['axisNormalAbsoluteDot'] for row in actual['poses'][pose]['skirtConstruction']['attachments']] for pose in ('t','a','cast','stride','sit')}
 protected['allTwentyRivetAxesPass']=all(len(actual['poses'][pose]['skirtConstruction']['attachments'])==4 and all(row['rivet']['axisNormalAbsoluteDot']>=row['rivet']['minimumAxisNormalDot'] for row in actual['poses'][pose]['skirtConstruction']['attachments']) for pose in ('t','a','cast','stride','sit'))
 return dict(status='PASS' if all(protected.values()) else 'FAIL protected pose regression',checks=protected,actualPlateStackStatuses=stacks,strideAttachmentStatuses=[row['status'] for row in attachments],actualRivetAxisDotsByPose=axes,scope='Explicit bounded completion witnesses only; canonical full-motion status below is retained exactly.')
def frozen_source_metadata_witness():
 import bpy
 keys=('sourceClothVertexMap','sourceClothReference','sourceClothBinding','sourceClothHemRow','sourceClothSampleMap')
 rows=[]
 for pose in ('t','a','cast','stride','sit'):
  pair=[];paths=[BASE/f'armor_{pose}_pose.blend',STUDY/f'armor_{pose}_pose.blend'];pins={str(p):sha(p) for p in paths}
  for path in paths:
   bpy.ops.wm.open_mainfile(filepath=str(path))
   pair.append({o.name:{key:o.get(key) for key in keys} for o in bpy.data.collections['Armor'].objects if o.name.startswith('Skirt /')})
  assert pair[0] and any(value['sourceClothVertexMap'] for value in pair[0].values()),'Missing mapped actual cloth control'
  assert all(sha(Path(path))==pin for path,pin in pins.items())
  rows.append(dict(pose=pose,equal=pair[0]==pair[1],beforeSha256=hashlib.sha256(json.dumps(pair[0],sort_keys=True).encode()).hexdigest(),afterSha256=hashlib.sha256(json.dumps(pair[1],sort_keys=True).encode()).hexdigest(),inputSha256=pins))
 return dict(status='PASS' if all(row['equal'] for row in rows) else 'FAIL source-cloth metadata changed',actualSourceMetadataKeys=list(keys),poses=rows,scope='Additional actual saved Skirt custom SOURCE maps/references in each pose. Existing frozen guard separately checks full weights, UVs, topology and geometry.')
for name,script,params in groups[a.group]:
 print('FOCUSED_QA_START',a.group,name,flush=True);start=time.monotonic();code=0;error=None;argv=[str(script),'--',*[str(value) for value in params]];old_argv=sys.argv;sys.argv=argv
 try:runpy.run_path(str(script),run_name='__main__')
 except SystemExit as exc:code=0 if exc.code is None else int(exc.code)
 except Exception as exc:code=1;error=str(exc);traceback.print_exc()
 finally:sys.argv=old_argv
 assert all(sha(Path(path))==value for path,value in expected.items())
 accepted=code==0 and error is None
 if name=='frozen' and (STUDY/freeze_file).is_file():
  receipt=json.loads((STUDY/freeze_file).read_text());exact={}
  keys=('body','head','allNonPlateArmor') if freeze_scope=='plate' else ('body','head','allNonFitArmor','frozenBelt')
  for row in receipt['results']:
   flags={key:row['groups'][key]['maximumCoordinateErrorNative']==0. and row['groups'][key]['status']=='PASS' for key in keys}
   flags['rig']=row['groups']['rig']['status']=='PASS' and all(obj['maximumNativeTranslationOrMatrixComponentError']==0. for obj in row['groups']['rig']['objects'])
   exact[row['pose']]=flags
  ok=receipt['status'].startswith('PASS') and set(exact)=={'t','a','cast','stride','sit'} and all(all(v.values()) for v in exact.values())
  result['requiredExactFrozenGates']=dict(status='PASS' if ok else 'FAIL exact protected coordinate/rig gate',receipt=freeze_file,changeScope=freeze_scope,exactByPose=exact,scope='Tolerance PASS is insufficient: actual coordinates and rig numeric values must be exactly0.0. Full topology/UV/shading/binding/visibility equality comes from the standard saved-surface guard.')
  accepted=accepted and ok
  if a.cloth_scope=='frozen':
   metadata=frozen_source_metadata_witness();result['requiredFrozenSourceMetadata']=metadata;accepted=accepted and metadata['status']=='PASS'
 if name=='source' and (STUDY/'source_binding_regression.json').is_file():
  receipt=json.loads((STUDY/'source_binding_regression.json').read_text());result['requiredRefitSourceGates']=dict(status=receipt['status'],receipt='source_binding_regression.json',scope='Authorized Skirt coordinate changes do not waive actual complete SOURCE maps, triangle correspondence and full-weight negative controls.');accepted=accepted and receipt['status'].startswith('PASS')
 if name=='full_construction' and (STUDY/'skirt_construction_review.json').is_file() and error is None:
  receipt=json.loads((STUDY/'skirt_construction_review.json').read_text());assert receipt['inputSha256'].get(str(PROFILE))==a.profile_sha and all(sha(Path(path))==value for path,value in receipt['inputSha256'].items());gates=protected_pose_gates(receipt);result['requiredProtectedPoseGates']=gates;result['canonicalFullMotionStatus']=receipt['status']
  # Exit1 from the unchanged full checker remains documented as full-motion
  # FAIL. It may coexist with completed bounded gates, never replace them.
  accepted=code in (0,1) and receipt['status'] in ('PASS','FAIL') and gates['status']=='PASS'
  result['canonicalExitCode']=code;result['canonicalOverallWasNotUpgraded']=True
 if name=='all_belt' and (STUDY/'all_belt_contact_review.json').is_file():
  receipt=json.loads((STUDY/'all_belt_contact_review.json').read_text());ok=receipt['status'].startswith('PASS') and all(receipt['poses'][pose]['crossingTrianglePairs']==0 for pose in ('t','stride'))
  result['requiredAllBeltContactGates']=dict(status='PASS' if ok else 'FAIL actual all-Belt gate',receipt='all_belt_contact_review.json',crossingsByPose={pose:receipt['poses'][pose]['crossingTrianglePairs'] for pose in ('t','stride')},helperSha256=sha(script),scope=receipt['scope']);accepted=accepted and ok
 result['checks'].append(dict(name=name,script=str(script),scriptSha256=sha(script),arguments=argv[2:],exitCode=code,acceptedBoundedOutcome=accepted,error=error,elapsedSeconds=round(time.monotonic()-start,2)))
 out.write_text(json.dumps(result,indent=2)+'\n');print('FOCUSED_QA_RESULT',a.group,name,code,'boundedAccepted',accepted,flush=True)
 if name=='profile_scope' and not accepted:break
passed=all(row['acceptedBoundedOutcome'] for row in result['checks'])
result['status']=('PASS focused '+a.group+' gates' if passed else 'FAIL focused '+a.group+' gates')
if a.group=='construction':result['status']+='; canonical full motion '+result.get('canonicalFullMotionStatus','NOT COMPLETED')
out.write_text(json.dumps(result,indent=2)+'\n');print('FOCUSED_QA_FINISH',a.group,result['status'],flush=True);raise SystemExit(0 if passed else 1)
