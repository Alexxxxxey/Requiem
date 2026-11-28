"""Consolidate current focused V19 receipts without upgrading motion/art status."""
import argparse,hashlib,json
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');BASE=ROOT/'docs/assets/dark_seducer/frame_fit_v17'
p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--profile-sha',required=True);p.add_argument('--renderer-sha',required=True);p.add_argument('--chart-helper-sha',required=True);p.add_argument('--chart-baker-sha',required=True);p.add_argument('--cloth-scope',choices=('frozen','refit'),required=True);p.add_argument('--allow-tier-offsets',action='store_true');p.add_argument('--allow-suspension-progress',action='store_true');p.add_argument('--qa-processes-closed',action='store_true');p.add_argument('--visual-receipt',default='fabric_visual_review.json');p.add_argument('--revision',type=int,default=19);p.add_argument('--visual-baseline-revision',type=int,default=17)
a=p.parse_args();study=a.study_dir.resolve();profile=a.profile.resolve();renderer=ROOT/'tools/blender_dark_seducer_blockout.py'
assert a.qa_processes_closed,'Run only after every relevant QA process has actually completed'
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def read(name):return json.loads((study/name).read_text())
def pin_receipt(data):
 pins=data.get('inputSha256',data.get('pinnedInputSha256',data.get('frozenInputs',{})))
 assert all(sha(Path(path))==value for path,value in pins.items()),'Receipt inputs changed'
 return pins
assert sha(profile)==a.profile_sha and sha(renderer)==a.renderer_sha
assert sha(ROOT/'tools/dark_seducer_plate_chart.py')==a.chart_helper_sha and sha(ROOT/'tools/bake_dark_seducer_plate_chart.py')==a.chart_baker_sha
scope=read('profile_scope_review.json');assert scope['status'].startswith('PASS') and scope['profileSha256']==a.profile_sha and scope['rendererSha256']==a.renderer_sha
assert scope['clothScope']==a.cloth_scope and scope['relativeTierNormalOffsetsAuthorized']==a.allow_tier_offsets and scope['suspensionProgressAuthorized']==a.allow_suspension_progress
assert scope['source']['status'].startswith('PASS') and all(scope['source']['flags'].values()) and all(scope['immutableInputs'].values())
assert scope['ownedSourceSha256'].get(str(ROOT/'tools/dark_seducer_plate_chart.py'))==a.chart_helper_sha
assert scope['ownedSourceSha256'].get(str(ROOT/'tools/bake_dark_seducer_plate_chart.py'))==a.chart_baker_sha
assert all(sha(Path(path))==pin for path,pin in {**scope['ownedSourceSha256'],**scope['authoredChartSha256']}.items())
primary=read('qa_primary_execution.json');plates_exec=read('qa_plates_execution.json');motion_exec=read('qa_construction_execution.json');finite_exec=read('qa_finite_execution.json')
for execution in (primary,plates_exec,motion_exec,finite_exec):
 assert execution['status'].startswith('PASS focused'),execution['status'];execution_pins=pin_receipt(execution)
 assert execution_pins.get(str(profile))==a.profile_sha and execution_pins.get(str(renderer))==a.renderer_sha
 assert all(check['acceptedBoundedOutcome'] for check in execution['checks'])
 assert execution['clothScope']==a.cloth_scope and execution['relativeTierNormalOffsetsAuthorized']==a.allow_tier_offsets and execution['suspensionProgressAuthorized']==a.allow_suspension_progress
assert primary['requiredExactFrozenGates']['status']=='PASS'
assert primary['requiredExactUpperPlateGates']['status']=='PASS' and primary['requiredOwnedChartGates']['status']=='PASS'
if a.cloth_scope=='refit':assert primary['requiredRefitSourceGates']['status'].startswith('PASS')
else:assert primary['requiredFrozenSourceMetadata']['status']=='PASS'
assert motion_exec['requiredProtectedPoseGates']['status']=='PASS' and motion_exec['requiredAllBeltContactGates']['status']=='PASS'
freeze_file='plate_revision_review.json' if a.cloth_scope=='frozen' else 'fit_revision_review.json'
positive_files=['profile_scope_review.json','scene_verification.json',freeze_file,'upper_plate_preservation_review.json','authored_chart_regression.json','plate_thickness_review.json','shell_offset_regression.json','plate_finish_regression.json','plate_nesting_regression.json','finite_mesh_review.json']
if a.cloth_scope=='refit':positive_files.append('source_binding_regression.json')
positive=[]
for name in positive_files:
 row=read(name);assert row['status'].startswith('PASS'),(name,row['status']);receipt_pins=pin_receipt(row)
 if name=='profile_scope_review.json':assert row['profileSha256']==a.profile_sha and row['rendererSha256']==a.renderer_sha
 elif name=='scene_verification.json':assert row['armorProfileSha256']==a.profile_sha
 else:assert receipt_pins.get(str(profile))==a.profile_sha,(name,'Not bound to current candidate profile')
 positive.append(dict(file=name,sha256=sha(study/name),status=row['status'],scope=row.get('scope')))
assert len(positive)==(11 if a.cloth_scope=='refit' else 10)
owned=read('authored_chart_regression.json');assert not owned['smokeOnly'] and not owned['componentOnly'] and owned['actualChart']['status'].startswith('PASS') and owned['actualAnalyticWall']['status'].startswith('PASS') and owned['actualAnalyticWall']['savedScene']['status'].startswith('PASS') and owned['actualAnalyticWall']['savedScene']['surfaceProjection']['status'].startswith('PASS')
frozen=read(freeze_file)
for row in frozen['results']:
 keys=('body','head','allNonPlateArmor') if a.cloth_scope=='frozen' else ('body','head','allNonFitArmor','frozenBelt')
 assert row['status']=='PASS' and all(row['groups'][key]['maximumCoordinateErrorNative']==0. for key in keys)
 assert all(obj['maximumNativeTranslationOrMatrixComponentError']==0. for obj in row['groups']['rig']['objects'])
construction=read('skirt_construction_review.json');pin_receipt(construction);assert construction['inputSha256'][str(profile)]==a.profile_sha
baseline=json.loads((BASE/'skirt_construction_review.json').read_text())
def pose_counts(row):
 hip=row['sideHipKnownContacts'];return dict(status=row['status'],hipBodyTrianglePairs=hip['body']['crossingTrianglePairs'],hipPrimaryClothTrianglePairs=hip['cloth']['crossingTrianglePairs'],hipAllClothTrianglePairs=hip['allClothLayers']['crossingTrianglePairs'],hipArmArmorTrianglePairs=hip['armArmor']['crossingTrianglePairs'],newGarmentBodyTrianglePairs=row['newGarmentToVisibleBody']['crossingTrianglePairs'],newGarmentArmTrianglePairs=row['newGarmentToArmArmor']['crossingTrianglePairs'],continuousClothBodyTrianglePairs=row['actualContinuousClothToVisibleBody']['crossingTrianglePairs'],newAttachmentLiningTrianglePairs=row['newAttachmentToContinuousCloth']['crossingTrianglePairs'],outerPanelLapTrianglePairs=row['actualOuterPanelLaps']['crossingTrianglePairs'],waistStatus=row['actualWaistbandFit']['status'],actualPlateStackStatus=row['actualPlateStack']['status'],attachmentStatuses=[v['status'] for v in row['attachments']],rivetAxisDots=[v['rivet']['axisNormalAbsoluteDot'] for v in row['attachments']])
poses={pose:pose_counts(data['skirtConstruction']) for pose,data in construction['poses'].items()};before={pose:pose_counts(data['skirtConstruction']) for pose,data in baseline['poses'].items()}
assert set(poses)=={'t','a','cast','stride','sit'} and all(poses[pose]['status'].startswith('PASS') for pose in ('t','a','cast'))
for pose in poses:assert poses[pose]['actualPlateStackStatus'].startswith('PASS')
belt=read('all_belt_contact_review.json');belt_pins=pin_receipt(belt);assert belt_pins.get(str(profile))==a.profile_sha;assert belt['status'].startswith('PASS') and all(v['crossingTrianglePairs']==0 for v in belt['poses'].values())
shell=read('shell_offset_regression.json');thickness=read('plate_thickness_review.json');nesting=read('plate_nesting_regression.json');finite=read('finite_mesh_review.json');sc= shell['positiveRepairedActual']['plates']
contour_path=study/'plate_contour_measurements.json';contours=read('plate_contour_measurements.json') if contour_path.is_file() else None
if contours is not None:
 assert contours['status'].startswith('MEASURED');pin_receipt(contours);assert contours['inputSha256'][str(profile)]==a.profile_sha
 for graph in contours.get('graphs',[]):assert sha(study/graph['file'])==graph['sha256']
visual=read(a.visual_receipt);images=visual.get('inspectedImageSha256',{});assert images,'Explicit individually inspected images are required; counts alone do not establish inspection'
assert all(sha(ROOT/path)==pin for path,pin in images.items())
build=read('armor_study_report.json');assert build['armorStudy']['profileSha256']==a.profile_sha and build['studyRendererSha256']==a.renderer_sha
raw=build['formStudy']['views'];assert raw and all((study/row['file']).is_file() for row in raw)
recipe_path=study/'comparison_recipe.json';recipe=json.loads(recipe_path.read_text()) if recipe_path.is_file() else None
sheets=recipe['sheets'] if recipe else []
# Recipe sheets are structured entries; compare actual image existence by each
# entry's output name only when present, otherwise retain exact recipe hash.
paired_path=study/'contour_comparison_render_receipt.json';paired=json.loads(paired_path.read_text());assert paired['inputFilesUnchanged']
assert a.revision!=a.visual_baseline_revision and set(paired['sourceScenes'])==set(paired['profiles'])=={f'V{a.revision}',f'V{a.visual_baseline_revision}'}
for group in ('sourceScenes','profiles'):
 for row in paired[group].values():assert sha(Path(row['file']))==row['sha256']
for row in paired['views']:assert sha(study/row['file'])==row['sha256']
asset_counts=dict(rawRenders=len(raw),supplementalMatchedRenders=sum(row['model']==f'V{a.revision}' for row in paired['views']),historicalMatchedBaselineRenders=sum(row['model']==f'V{a.visual_baseline_revision}' for row in paired['views']),composedSheets=len(sheets),totalTopLevelPng=len(list(study.glob('*.png'))),savedBlendScenes=len(list(study.glob('*.blend'))),additionalContourGraphs=len(contours.get('graphs',[])) if contours else 0)
assert asset_counts['savedBlendScenes']==7
profile_cfg=json.loads(profile.read_text());nominal=profile_cfg['geometry']['skirt']['sculptedPlates']['thicknessNative']
manifest=dict(status='PASS focused contour/placement gates; canonical full motion '+construction['status']+'; user art acceptance UNTESTED',scope=f'V{a.revision} authoring only. Complete current plate/contour checks and protected pose witnesses are separate from canonical full-motion FAIL, measured overlap and artistic acceptance. No native export or game acceptance.',frozenSourcePins={str(path.relative_to(ROOT)):sha(path) for path in (profile,renderer,ROOT/'tools/armor_mesh_contacts.py',ROOT/'tools/check_dark_seducer_construction.py',ROOT/'tools/check_dark_seducer_boot_revision.py',ROOT/'tools/dark_seducer_plate_chart.py',ROOT/'tools/bake_dark_seducer_plate_chart.py')},baseline='docs/assets/dark_seducer/frame_fit_v17',clothScope=a.cloth_scope,scopeAudit=dict(file='profile_scope_review.json',sha256=sha(study/'profile_scope_review.json'),algorithmChangeScope=scope['source'],ownedSourceSha256=scope['ownedSourceSha256'],authoredChartSha256=scope['authoredChartSha256'],changedProfilePaths=scope['changedProfilePaths'],relativeTierNormalOffsetsAuthorized=a.allow_tier_offsets,suspensionProgressAuthorized=a.allow_suspension_progress),positiveReceiptCount=len(positive),positiveReceipts=positive,assetCounts=asset_counts,frozenPreservation=dict(file=freeze_file,sha256=sha(study/freeze_file),status=frozen['status'],requiredExactFrozenGates=primary['requiredExactFrozenGates'],clothPolicy='All non-Hip saved geometry, complete weights, UVs and rig are exactly frozen' if a.cloth_scope=='frozen' else 'Owned Skirt coordinates may refit through existing owner; BODY/head/rig/Belt/other armor remain exact. Actual SOURCE map/weight/negative controls are separately required.',sourceBindingReceipt='source_binding_regression.json' if a.cloth_scope=='refit' else 'Preserved with every non-Hip full-binding/UV/topology snapshot'),physicalShell=dict(nominalNative=nominal,nominalMillimeters=nominal*12.5,closedCoreCount=len(nesting['positiveActualFullStack']['actualClosedCores']),pairedVertexCount=sum(row['pairedVerticesMeasured'] for row in sc),actualPairedOffsetRangeNative=[min(row['minimumOffsetNative'] for row in sc),max(row['maximumOffsetNative'] for row in sc)],maximumOffsetFactorApplied=shell['maximumOffsetFactorApplied'],oppositeFaceRayMediansNative=[row['oppositeSurfaceDistanceNative']['median'] for row in thickness['plates']],scope='Actual saved closed shells, paired offsets and unchanged1.1 factor with original rejected fixture. Rays are bounded witnesses, not uniform signed-thickness proof at acute tips.'),canonicalConstruction=dict(file='skirt_construction_review.json',sha256=sha(study/'skirt_construction_review.json'),status=construction['status'],**{f'actualV{a.revision}PoseCounts':poses},baselineV17PoseCounts=before,requiredProtectedPoseGates=motion_exec['requiredProtectedPoseGates'],scope='Actual counts for both versions are retained; full-motion FAIL is not relabeled as inherited/unchanged or converted into a PASS.'),allBeltContactGates=dict(file='all_belt_contact_review.json',sha256=sha(study/'all_belt_contact_review.json'),status=belt['status'],requiredWitness=motion_exec['requiredAllBeltContactGates'],crossingEpsilonNative=belt['crossingEpsilonNative']),pairedActualRenderWitness=dict(file='contour_comparison_render_receipt.json',sha256=sha(paired_path),status=paired['status'],scope=paired['scope']),actualContourDiagnostic=(dict(file='plate_contour_measurements.json',sha256=sha(study/'plate_contour_measurements.json'),status=contours['status'],graphs=contours.get('graphs',[]),scope=contours['scope']) if contours else dict(status='NOT RUN optional projected-overlap diagnostic; local artistic junction comparison is separate')),finiteGeometry=dict(file='finite_mesh_review.json',sha256=sha(study/'finite_mesh_review.json'),totalEvaluatedVertices=finite['totalEvaluatedVertexCount'],nonfiniteScalarCount=finite['nonfiniteScalarCount']),visualEvidence=dict(file=a.visual_receipt,sha256=sha(study/a.visual_receipt),status=visual['status'],individuallyInspectedImageCount=len(images),inspectedImageSha256=images,comparisonRecipeSha256=sha(recipe_path) if recipe else None,scope='Only explicitly enumerated hashes prove which images were inspected. Generated counts/recipes do not imply every image was inspected, motion passed or user accepted the art.'),notRepeatedChecks=dict(bodyInputNegativeControls='NOT RERUN: frozen identical BODY input and current scene/source readback plus exact protected rig/geometry. V17 controls remain historical evidence only.',materialGraphNegativeControls='NOT RERUN: exact protected module AST outside explicitly allowed lower-chart/rim/inlay functions and identical material config; current actual shell face assignments/negative controls rerun. V17 shader-negative tests are historical only.',unrelatedSourceAndTextileAlgorithms='Explicit AST/source/config scope, exact saved protected BODY/head/Belt/rig/other armor AND upper plates, plus exact legacy V17 leaf path replace the old byte-equivalence precondition. Refit mode additionally runs complete actual SOURCE maps/weights. New loader/inverse controls and physical sampler diagnostic are separate; canonical whole garment/waist/laps remain measured in all five poses.'),nativeOpenMW='UNTESTED; no production/game export implied',allQaProcessesClosed=True)
if a.revision!=19:
 prior=scope['priorRevisionScope'];assert scope['candidateRevision']==a.revision and prior['status'].startswith('PASS') and all(prior['flags'].values())
 assert sha(Path(prior['priorProfile']))==prior['priorProfileSha256']
 manifest.update(candidateRevision=a.revision,visualBaselineRevision=a.visual_baseline_revision,priorRevisionScope=prior)
(study/'qa_receipts_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n');print(json.dumps({k:manifest[k] for k in ('status','positiveReceiptCount','assetCounts','physicalShell')},indent=2))
