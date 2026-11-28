"""Record an explicitly named inspected subset; generated counts are provenance."""
import argparse,hashlib,json
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--profile-sha',required=True);p.add_argument('--renderer-sha',required=True);p.add_argument('--review-notes',type=Path,required=True);p.add_argument('--revision',type=int,default=19);p.add_argument('--visual-baseline-revision',type=int,default=17);a=p.parse_args()
study=a.study_dir.resolve();profile=a.profile.resolve();renderer=ROOT/'tools/blender_dark_seducer_blockout.py';notes_path=a.review_notes.resolve()
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def rel(path):return str(path.relative_to(ROOT))
assert sha(profile)==a.profile_sha and sha(renderer)==a.renderer_sha
build_path=study/'armor_study_report.json';build=json.loads(build_path.read_text());assert build['armorStudy']['profileSha256']==a.profile_sha and build['studyRendererSha256']==a.renderer_sha
recipe_path=study/'comparison_recipe.json';recipe=json.loads(recipe_path.read_text());assert recipe.get('profileSha256',recipe.get('armorProfileSha256'))==a.profile_sha
for sheet in recipe['sheets']:
 assert sha(ROOT/sheet['file'])==sheet['sha256']
 for inp in sheet['inputs']:assert sha(ROOT/inp['file'])==inp['sha256']
paired_path=study/'contour_comparison_render_receipt.json';paired=json.loads(paired_path.read_text());assert paired['inputFilesUnchanged'] and sha(paired_path)==recipe['pairedRenderReceiptSha256']
assert a.revision!=a.visual_baseline_revision
assert set(paired['sourceScenes'])==set(paired['profiles'])=={f'V{a.revision}',f'V{a.visual_baseline_revision}'}
for group in ('sourceScenes','profiles'):
 for row in paired[group].values():assert sha(Path(row['file']))==row['sha256']
for row in paired['views']:assert sha(study/row['file'])==row['sha256']
notes=json.loads(notes_path.read_text());assert notes['status']=='REVIEWED actual final images; user art acceptance pending'
reviewed=notes['reviewedImageSha256'];assert reviewed and notes['method'] and notes['observations']
inspected={}
for name,pin in reviewed.items():
 path=(study/name).resolve();assert path.is_relative_to(study) and path.is_file() and path.suffix.lower()=='.png'
 assert sha(path)==pin,('Inspected image changed',name);inspected[rel(path)]=pin
raw={row['file'] for row in build['formStudy']['views']};sheets={Path(row['file']).name for row in recipe['sheets']};additional={row['file'] for row in paired['views'] if row['model']==f'V{a.revision}'}
assert all((study/name).is_file() for name in raw|additional)
visual=dict(status=notes['status'],method=notes['method'],frozenInputs={rel(profile):a.profile_sha,rel(renderer):a.renderer_sha},comparisonRecipe=dict(file=rel(recipe_path),sha256=sha(recipe_path),inputAndOutputHashesVerified=True),pairedActualRenders=dict(file=rel(paired_path),sha256=sha(paired_path),scope=paired['scope']),buildReport=dict(file=rel(build_path),sha256=sha(build_path)),visualReviewNotes=dict(file=rel(notes_path),sha256=sha(notes_path)),coverage=dict(generatedMainRawRenders=len(raw),generatedSupplementalMatchedRenders=len(additional),generatedComposedSheets=len(sheets),totalTopLevelPng=len(list(study.glob('*.png'))),explicitlyInspectedImageCount=len(inspected),limits='Only listed image hashes establish individual inspection. Generated counts, matched-pair witnesses and sheet inputs are provenance, not an assertion that every image was inspected or artistically accepted.'),inspectedImageSha256=inspected,observations=notes['observations'],scope=f'Bounded visual review of the actual saved V{a.revision} model and comparisons. Calibrated C1 metrology, full motion, native game rendering and user artistic acceptance are not certified.')
(study/'fabric_visual_review.json').write_text(json.dumps(visual,ensure_ascii=False,indent=2)+'\n');print('VISUAL_REVIEW',len(inspected),'named images; user acceptance pending')
