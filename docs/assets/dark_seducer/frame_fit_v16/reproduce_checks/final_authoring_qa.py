"""Final read-only V16 verification orchestration; only evidence writes."""
import argparse
import hashlib
import json
from pathlib import Path
import runpy
import sys
import time
import traceback

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
RENDERER=ROOT/'tools/blender_dark_seducer_blockout.py'
BASE=ROOT/'docs/assets/dark_seducer/frame_fit_v15'
REJECTED=ROOT/'docs/assets/dark_seducer/frame_fit_v12/reproduce_checks'
def digest(path):return hashlib.sha256(path.read_bytes()).hexdigest()
parser=argparse.ArgumentParser()
parser.add_argument('--group',choices=('primary','regression','construction'),required=True)
parser.add_argument('--study-dir',type=Path,required=True)
parser.add_argument('--profile',type=Path,required=True)
parser.add_argument('--profile-sha',required=True)
parser.add_argument('--renderer-sha',required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
STUDY=args.study_dir.resolve();PROFILE=args.profile.resolve()
expected={str(PROFILE):args.profile_sha,str(RENDERER):args.renderer_sha,
 str(ROOT/'tools/armor_mesh_contacts.py'):digest(ROOT/'tools/armor_mesh_contacts.py')}
assert all(digest(Path(path))==value for path,value in expected.items())
groups={
 'primary':[
  ('scene','tools/verify_requiem_body_scene.py',['--armor-study-dir',STUDY,'--armor-profile',PROFILE]),
  ('frozen','tools/check_dark_seducer_boot_revision.py',['--study-dir',STUDY,'--profile',PROFILE,'--change-scope','fit','--before-dir',BASE]),
  ('material','tools/check_dark_seducer_material_graph.py',['--reference-scene',BASE/'armor_a_pose.blend','--reference-profile',ROOT/'tools/body_assets/dark_seducer_frame_fit_v15.json','--scene',STUDY/'armor_a_pose.blend','--profile',PROFILE,'--output',STUDY/'material_graph_review.json']),
  ('rest','tools/check_dark_seducer_fit.py',['--study-dir',STUDY,'--profile',PROFILE]),
  ('selected_pose','tools/check_dark_seducer_fit.py',['--study-dir',STUDY,'--profile',PROFILE,'--pose-only']),
  ('thickness','docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/check_actual_plate_thickness.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_thickness_review.json']),
 ],
 'regression':[
  ('source','docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/test_source_cloth_weights.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'source_binding_regression.json']),
  ('waist','docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/test_waist_probe.py',['--study-dir',STUDY,'--profile',PROFILE,'--output',STUDY/'waist_probe_regression.json']),
  ('strict_ray','tools/test_dark_seducer_strict_rays.py',['--study-dir',STUDY,'--profile',PROFILE,'--output',STUDY/'strict_ray_regression.json']),
  ('hem','tools/test_dark_seducer_hem_scope.py',['--study-dir',STUDY,'--profile',PROFILE,'--output',STUDY/'hem_scope_regression.json']),
  ('shell','tools/test_dark_seducer_shell_offsets.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--rejected-scene',REJECTED/'rejected_plate_miter.blend','--rejected-profile',REJECTED/'rejected_plate_miter_profile.json','--maximum-offset-factor','1.1','--output',STUDY/'shell_offset_regression.json']),
  ('plate_finish','tools/test_dark_seducer_plate_finishes.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_finish_regression.json']),
  ('panel_lap','tools/test_dark_seducer_panel_laps.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'panel_lap_regression.json']),
  ('nesting','tools/test_dark_seducer_plate_nesting.py',['--scene',STUDY/'armor_t_pose.blend','--profile',PROFILE,'--output',STUDY/'plate_nesting_regression.json']),
 ],
 'construction':[
  ('full_construction','tools/check_dark_seducer_construction.py',['--study-dir',STUDY,'--profile',PROFILE,'--groups','skirt','--before-dir',BASE,'--output',STUDY/'skirt_construction_review.json']),
 ],
}
result=dict(group=args.group,status='RUNNING',frozenInputs=expected,checks=[])
output=STUDY/('qa_'+args.group+'_execution.json')
for name,script,parameters in groups[args.group]:
 script=ROOT/script;argv=[str(script),'--',*[str(value) for value in parameters]]
 print('FINAL_QA_START',args.group,name,flush=True);start=time.monotonic();code=0;error=None
 original=sys.argv;sys.argv=argv
 try:
  runpy.run_path(str(script),run_name='__main__')
 except SystemExit as exc:
  code=0 if exc.code is None else int(exc.code)
 except Exception as exc:
  code=1;error=str(exc);traceback.print_exc()
 finally:sys.argv=original
 assert all(digest(Path(path))==value for path,value in expected.items())
 result['checks'].append(dict(name=name,script=str(script),arguments=argv[2:],exitCode=code,
  elapsedSeconds=round(time.monotonic()-start,2),error=error))
 if name=='frozen':
  frozen=json.loads((STUDY/'fit_revision_review.json').read_text())
  exact={row['pose']:all(row['exactFrozenCoordinates'].values()) and row['groups']['frozenBelt']['maximumCoordinateErrorNative']==0. and row['groups']['allNonFitArmor']['maximumCoordinateErrorNative']==0. for row in frozen['results']}
  result['requiredFrozenFitGates']=dict(status='PASS' if frozen['status'].startswith('PASS') and all(exact.values()) else 'FAIL frozen fit groups',exactCoordinatesByPose=exact,
   scope='Only Hip/Skirt forms are excluded by declared V16 fit scope. BODY/head/rig/Belt/other armor must remain exact; cloth SOURCE maps are independently required in the existing source-binding suite.')
 if name=='source':
  source=json.loads((STUDY/'source_binding_regression.json').read_text())
  result['requiredSourceClothMaps']=dict(status=source['status'],receipt='source_binding_regression.json',
   scope='Existing actual full SOURCE cloth weights/maps and negative controls remain required after authorized coordinate refit; coordinate exclusion does not waive them.')
 if name=='full_construction':
  actual=json.loads((STUDY/'skirt_construction_review.json').read_text())
  protected={pose:actual['poses'][pose]['skirtConstruction']['status'].startswith('PASS') for pose in ('t','a','cast')}
  stride=actual['poses']['stride']['skirtConstruction'];hip=stride['sideHipKnownContacts']
  protected.update(strideHipBodyZero=hip['body']['crossingTrianglePairs']==0,
   strideHipArmZero=hip['armArmor']['crossingTrianglePairs']==0,
   strideNewGarmentBodyZero=stride['newGarmentToVisibleBody']['crossingTrianglePairs']==0,
   strideNewGarmentArmZero=stride['newGarmentToArmArmor']['crossingTrianglePairs']==0)
  plate_stacks={pose:actual['poses'][pose]['skirtConstruction']['actualPlateStack']['status'] for pose in ('t','a','cast','stride','sit')}
  protected.update({pose+'ActualPlateStackPass':status.startswith('PASS') for pose,status in plate_stacks.items()})
  stride_attachments=stride['attachments']
  protected['strideFourAttachmentsPass']=len(stride_attachments)==4 and all(row['status']=='PASS' for row in stride_attachments)
  rivet_axes={pose:[row['rivet']['axisNormalAbsoluteDot'] for row in actual['poses'][pose]['skirtConstruction']['attachments']] for pose in ('t','a','cast','stride','sit')}
  protected['allFivePoseRivetAxesPass']=all(len(actual['poses'][pose]['skirtConstruction']['attachments'])==4 and all(row['rivet']['axisNormalAbsoluteDot']>=row['rivet']['minimumAxisNormalDot'] for row in actual['poses'][pose]['skirtConstruction']['attachments']) for pose in ('t','a','cast','stride','sit'))
  result['requiredProtectedPoseGates']=dict(status='PASS' if all(protected.values()) else 'FAIL NEW PROTECTED-POSE REGRESSION',
   checks=protected,strideActualHipBodyPairs=hip['body']['crossingTrianglePairs'],
   strideActualHipArmPairs=hip['armArmor']['crossingTrianglePairs'],
   actualPlateStackStatuses=plate_stacks,strideAttachmentStatuses=[row['status'] for row in stride_attachments],actualRivetAxisDotsByPose=rivet_axes,
   scope='Additional explicit completion witnesses; does not replace or upgrade the canonical overall full-motion FAIL.')
  # The all-Belt witness is bounded completion evidence, not an extra positive QA package.
  helper=STUDY/'reproduce_checks/all_belt_contacts.py'
  assert helper.is_file(),'Preserve the exact bounded all-Belt helper before construction verification'
  helper_pin=digest(helper);original_argv=sys.argv
  sys.argv=[str(helper),'--','--study-dir',str(STUDY),'--profile',str(PROFILE)]
  helper_code=0
  try:runpy.run_path(str(helper),run_name='__main__')
  except SystemExit as exc:helper_code=int(exc.code or 0)
  finally:sys.argv=original_argv
  assert digest(helper)==helper_pin and all(digest(Path(path))==value for path,value in expected.items())
  belt=json.loads((STUDY/'all_belt_contact_review.json').read_text())
  result['requiredAllBeltContactGates']=dict(status='PASS' if helper_code==0 and belt['status'].startswith('PASS') and all(belt['poses'][pose]['crossingTrianglePairs']==0 for pose in ('t','stride')) else 'FAIL actual all-Belt completion witness',
   helper=str(helper),helperSha256=helper_pin,exitCode=helper_code,receipt='all_belt_contact_review.json',receiptSha256=digest(STUDY/'all_belt_contact_review.json'),actualCrossingsByPose={pose:belt['poses'][pose]['crossingTrianglePairs'] for pose in ('t','stride')},
   scope='Canonical pack/intersections and EPS on every actual Belt / versus side core/trim object in saved T/stride. Additional explicit completion witness; does not upgrade canonical full-motion status.')
 output.write_text(json.dumps(result,indent=2)+'\n')
 print('FINAL_QA_RESULT',args.group,name,code,flush=True)
result['status']='PASS execution' if all(row['exitCode']==0 for row in result['checks']) else 'FAIL reported checks; inspect actual receipts'
output.write_text(json.dumps(result,indent=2)+'\n')
print('FINAL_QA_FINISH',args.group,result['status'],flush=True)
raise SystemExit(0 if result['status'].startswith('PASS') else 1)
