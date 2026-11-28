"""Consolidate bounded positive receipts without upgrading canonical motion/art status."""
from pathlib import Path
import argparse,hashlib,json
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');study=ROOT/'docs/assets/dark_seducer/frame_fit_v16'
parser=argparse.ArgumentParser();parser.add_argument('--profile-sha',required=True);parser.add_argument('--renderer-sha',required=True);a=parser.parse_args()
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def read(name):return json.loads((study/name).read_text())
def relative(path):return str(path.relative_to(ROOT))
profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json';renderer=ROOT/'tools/blender_dark_seducer_blockout.py';contacts=ROOT/'tools/armor_mesh_contacts.py';checker=ROOT/'tools/check_dark_seducer_construction.py';guard=ROOT/'tools/check_dark_seducer_boot_revision.py'
assert sha(profile)==a.profile_sha and sha(renderer)==a.renderer_sha
files=('scene_verification.json','fit_revision_review.json','material_graph_review.json','geometry_fit_review.json','pose_cloth_fit_review.json','plate_thickness_review.json','source_binding_regression.json','waist_probe_regression.json','strict_ray_regression.json','hem_scope_regression.json','shell_offset_regression.json','plate_finish_regression.json','panel_lap_regression.json','plate_nesting_regression.json','body_input_regression.json','finite_mesh_review.json')
positive=[]
for name in files:
 row=read(name);assert row['status'].startswith('PASS'),(name,row['status'])
 positive.append(dict(file=name,sha256=sha(study/name),status=row['status'],scope=row.get('scope')))
primary=read('qa_primary_execution.json');regression=read('qa_regression_execution.json');execution=read('qa_construction_execution.json');construction=read('skirt_construction_review.json');revision=read('fit_revision_review.json');shell=read('shell_offset_regression.json');thickness=read('plate_thickness_review.json');sections=read('plate_body_fit_sections.json');belt=read('all_belt_contact_review.json');finite=read('finite_mesh_review.json')
assert primary['status'].startswith('PASS') and regression['status'].startswith('PASS')
assert primary['requiredFrozenFitGates']['status']=='PASS' and regression['requiredSourceClothMaps']['status'].startswith('PASS')
assert execution['requiredProtectedPoseGates']['status']=='PASS'
assert execution['requiredAllBeltContactGates']['status']=='PASS'
assert belt['status'].startswith('PASS') and all(belt['poses'][pose]['crossingTrianglePairs']==0 for pose in ('t','stride'))
assert all(sha(Path(path))==pin for path,pin in belt['inputSha256'].items())
poses={}
for pose,data in construction['poses'].items():
 row=data['skirtConstruction'];hip=row['sideHipKnownContacts'];stack=row['actualPlateStack']
 assert stack['status'].startswith('PASS')
 poses[pose]=dict(status=row['status'],hipBodyTrianglePairs=hip['body']['crossingTrianglePairs'],hipClothTrianglePairs=hip['cloth']['crossingTrianglePairs'],hipAllClothTrianglePairs=hip['allClothLayers']['crossingTrianglePairs'],hipArmArmorTrianglePairs=hip['armArmor']['crossingTrianglePairs'],newGarmentBodyTrianglePairs=row['newGarmentToVisibleBody']['crossingTrianglePairs'],newGarmentArmTrianglePairs=row['newGarmentToArmArmor']['crossingTrianglePairs'],continuousClothBodyTrianglePairs=row['actualContinuousClothToVisibleBody']['crossingTrianglePairs'],waistStatus=row['actualWaistbandFit']['status'],outerPanelLapStatus=row['actualOuterPanelLaps']['status'],actualPlateStackStatus=stack['status'],actualPlateStackCrossings={side:value['actualTransverseCrossings']['crossingTrianglePairs'] for side,value in stack['sides'].items()},attachmentStatuses=[attachment['status'] for attachment in row['attachments']],actualRivetAxisDots=[attachment['rivet']['axisNormalAbsoluteDot'] for attachment in row['attachments']])
assert all(poses[pose]['status'].startswith('PASS') for pose in ('t','a','cast'))
for row in revision['results']:
 assert row['status']=='PASS' and all(row['exactFrozenCoordinates'].values())
 for key in ('body','head','allNonFitArmor','frozenBelt'):assert row['groups'][key]['maximumCoordinateErrorNative']==0.
assert sections['physicalGrid']['sameAcrossModels'] and sections['physicalGrid']['coordinateSystem']=='angleDegrees/zNative'
assert all(sha(Path(path))==pin for path,pin in sections['inputSha256'].items())
assert all(sha(study/graph['file'])==graph['sha256'] for graph in sections['graphs'])
plates=shell['positiveRepairedActual']['plates'];assert len(list(study.glob('*.png')))==80 and len(list(study.glob('*.blend')))==7
physical_fields={key:{model:{field:row['statistics'][field] for field in ('bodyGap','garmentGap','outermostSupportGap')} for model,row in plate['models'].items()} for key,plate in sections['plates'].items()}
nesting=read('plate_nesting_regression.json')
visual=read('fabric_visual_review.json')
inspected=visual.get('inspectedImageSha256',{})
assert inspected, 'Visual receipt must enumerate only actually inspected images'
assert all(sha(ROOT/path)==pin for path,pin in inspected.items()), 'Inspected visual inputs changed'
manifest=dict(
 status='PASS bounded protected body-fit authoring gates; canonical full motion '+construction['status']+'; user art acceptance pending',
 scope='V16 authoring evidence only. Sixteen positive receipts retain their own bounded scopes. Declared fit changes only Hip/Skirt coordinates; protected BODY/head/rig/Belt/other armor are exact. All five actual stacks, four stride attachments, twenty rivet axes and all-Belt T/stride contacts are explicit completion witnesses. Canonical full-motion status remains unchanged, and neither contact PASS nor section plots certify global artistic fairness. No native export/game acceptance.',
 frozenSourcePins={relative(path):sha(path) for path in (profile,renderer,contacts,checker,guard)},
 baseline='docs/assets/dark_seducer/frame_fit_v15',
 assetCounts=dict(rawRenders=60,composedSheets=18,physicalDiagnosticGraphs=2,totalTopLevelPng=80,savedBlendScenes=7,historicalAboveBaselinePng=2),
 positiveReceiptCount=len(positive),positiveReceipts=positive,
 canonicalConstruction=dict(file='skirt_construction_review.json',sha256=sha(study/'skirt_construction_review.json'),status=construction['status'],requiredProtectedPoseGates=execution['requiredProtectedPoseGates'],poses=poses),
 requiredAllBeltContactGates=dict(file='all_belt_contact_review.json',sha256=sha(study/'all_belt_contact_review.json'),status=belt['status'],execution=execution['requiredAllBeltContactGates'],crossingEpsilonNative=belt['crossingEpsilonNative'],actualCrossingsByPose={pose:row['crossingTrianglePairs'] for pose,row in belt['poses'].items()},scope=belt['scope']),
 frozenPreservation=dict(file='fit_revision_review.json',sha256=sha(study/'fit_revision_review.json'),changeScope='fit',allowedChangePrefixes=['Hip ','Skirt /'],status=revision['status'],bodyHeadBeltNonFitCoordinateErrorNative=0.,allFivePoses=['t','a','cast','stride','sit'],preserved='BODY/head/Belt/every non-Hip/non-Skirt armor topology, UV, complete weights, shading, visibility and 39-bone rig. Exact coordinates for protected surfaces/rig; no original-underwear visibility exception.',authorizedClothRefit='Owned Skirt coordinates may change to fit under new shells. Existing SOURCE maps/full weights/triangle correspondence/rig ownership independently require source_binding_regression.json and canonical construction checks. Coordinate exclusion is not cloth acceptance.',requiredFrozenFitGates=primary['requiredFrozenFitGates'],requiredSourceClothMaps=regression['requiredSourceClothMaps'],materialScope='Separate actual shader graph and shell-face finish gates; frozen snapshots retain their existing bounded material scope.'),
 physicalShell=dict(closedCores=4,retainedNominalThicknessNative=.4,retainedNominalThicknessMm=5.,actualPairedVertices=sum(row['pairedVerticesMeasured'] for row in plates),actualPairedOffsetRangeNative=[min(row['minimumOffsetNative'] for row in plates),max(row['maximumOffsetNative'] for row in plates)],maximumOffsetFactorApplied=shell['maximumOffsetFactorApplied'],oppositeFaceRayMediansNative=[row['oppositeSurfaceDistanceNative']['median'] for row in thickness['plates']],limits='Actual paired front/inner saved-mesh offsets and closed walls checked with unchanged 1.1 factor. Projected gap rays do not substitute for the physical wall-thickness gate.'),
 physicalBodyFitDiagnostic=dict(file='plate_body_fit_sections.json',sha256=sha(study/'plate_body_fit_sections.json'),status=sections['status'],physicalGrid=sections['physicalGrid'],actualStatisticsNative=physical_fields,commonCoverageComparison={key:row['commonCoverageComparison'] for key,row in sections['plates'].items()},graphs=sections['graphs'],scope=sections['scope']),
 hangerLeafProgress=json.loads(profile.read_text())['geometry']['skirt']['garmentConstruction']['hangerLeafProgress'],
 finiteGeometry=dict(file='finite_mesh_review.json',totalEvaluatedVertices=finite['totalEvaluatedVertexCount'],nonfiniteScalarCount=finite['nonfiniteScalarCount'],checker='reproduce_checks/finite_mesh_scan.py',checkerSha256=sha(study/'reproduce_checks/finite_mesh_scan.py')),
 visualEvidence=dict(file='fabric_visual_review.json',sha256=sha(study/'fabric_visual_review.json'),status=visual['status'],comparisonRecipe='comparison_recipe.json',recipeSha256=sha(study/'comparison_recipe.json'),inspectedImageCount=len(inspected),inspectedImageSha256=inspected,scope='Only explicitly enumerated actual images were inspected. Full output count and comparison-recipe hashes are provenance, not a claim that every image was individually inspected or artistically accepted.'),
 rejectedNestingFixture=dict(scene='docs/assets/dark_seducer/frame_fit_v14/reproduce_checks/rejected_vertex_only_nesting.blend',sha256=sha(ROOT/'docs/assets/dark_seducer/frame_fit_v14/reproduce_checks/rejected_vertex_only_nesting.blend'),negativeCrossingsBySide={side:row['actualTransverseCrossings']['crossingTrianglePairs'] for side,row in nesting['negativeActualVertexOnlyStack']['review']['sides'].items()},positiveFinalFullStackCrossingsBySide={side:row['actualTransverseCrossings']['crossingTrianglePairs'] for side,row in nesting['positiveActualFullStack']['review']['sides'].items()}),
 nativeOpenMW='UNTESTED; no production export or installed-game changes',allQaProcessesClosed=True)
(study/'qa_receipts_manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n')
print(json.dumps({key:manifest[key] for key in ('status','positiveReceiptCount','assetCounts','physicalShell','hangerLeafProgress')},ensure_ascii=False,indent=2))
