"""Write the visual receipt only after an explicit bounded visual review note."""
from pathlib import Path
import argparse,hashlib,json
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');study=ROOT/'docs/assets/dark_seducer/frame_fit_v16'
p=argparse.ArgumentParser();p.add_argument('--profile-sha',required=True);p.add_argument('--renderer-sha',required=True);p.add_argument('--review-notes',type=Path,required=True);a=p.parse_args()
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def relative(path):return str(path.relative_to(ROOT))
profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v16.json';renderer=ROOT/'tools/blender_dark_seducer_blockout.py';recipe=study/'comparison_recipe.json';report=study/'armor_study_report.json'
expected={relative(profile):a.profile_sha,relative(renderer):a.renderer_sha};assert all(sha(ROOT/path)==value for path,value in expected.items())
r=json.loads(recipe.read_text());build=json.loads(report.read_text());notes_path=a.review_notes.resolve();notes=json.loads(notes_path.read_text())
assert r['armorProfileSha256']==a.profile_sha and build['armorStudy']['profileSha256']==a.profile_sha and build['studyRendererSha256']==a.renderer_sha
for sheet in r['sheets']:
 assert sha(ROOT/sheet['file'])==sheet['sha256']
 for inp in sheet['inputs']:assert sha(ROOT/inp['file'])==inp['sha256']
sheets={Path(sheet['file']).name for sheet in r['sheets']};graphs={'plate_body_fit_sections.png','plate_body_fit_gap_maps.png'}
images={path.name:path for path in study.glob('*.png')};raw=set(images)-sheets-graphs
covered={Path(inp['file']).name for sheet in r['sheets'] for inp in sheet['inputs'] if (ROOT/inp['file']).parent==study}
extra=sorted(raw-covered)
assert len(sheets)==18 and len(raw)==60 and len(images)==80 and len(list(study.glob('*.blend')))==7
assert notes['status']=='REVIEWED actual final images; user art acceptance pending'
reviewed=notes['reviewedImageSha256']
assert reviewed, 'Explicit visual notes must enumerate the actual inspected subset'
inspected={}
for name,pin in reviewed.items():
 path=(study/name).resolve()
 assert path.is_relative_to(study) and path.suffix.lower()=='.png' and path.is_file(), ('Expected an actual final study PNG',name)
 assert sha(path)==pin, ('Inspected image changed',name)
 inspected[relative(path)]=pin
assert notes['observations'] and notes['method']
visual=dict(status=notes['status'],method=notes['method'],frozenInputs=expected,
 comparisonRecipe=dict(file=relative(recipe),sha256=sha(recipe),allInputAndOutputHashesVerified=True),
 buildReport=dict(file=relative(report),sha256=sha(report)),
 visualReviewNotes=dict(file=str(notes_path),sha256=sha(notes_path)),
 coverage=dict(generatedRawRenders=60,generatedComposedSheets=18,generatedPhysicalDiagnosticGraphs=2,totalGeneratedTopLevelPng=80,rawRepresentedInGeneratedSheets=len(raw&covered),rawNotRepresentedInGeneratedSheets=extra,explicitlyInspectedImageCount=len(inspected),explicitlyInspectedTopLevelImages=sorted(name for name in reviewed if (study/name).resolve().parent==study),explicitlyInspectedNestedImages=sorted(name for name in reviewed if (study/name).resolve().parent!=study),limits='Generated counts and verified comparison inputs establish provenance only. Inspection is limited to the named subset and its stated viewing resolution; no all-80-image inspection or artistic acceptance is implied.'),
 observations=notes['observations'],
 scope='Actual final authoring renders and shared physical angle/Z diagnostic review. Global surface fairness remains a visual judgement, not a consequence of contact PASS. Protected frozen geometry and authorized SOURCE cloth refit are independently checked. No native export, installed-game render, native animation, complete moving clearance or user art acceptance is certified.',
 inspectedImageSha256=inspected)
(study/'fabric_visual_review.json').write_text(json.dumps(visual,ensure_ascii=False,indent=2)+'\n');print('VISUAL_REVIEW',len(inspected),'explicitly inspected images',visual['status'])
