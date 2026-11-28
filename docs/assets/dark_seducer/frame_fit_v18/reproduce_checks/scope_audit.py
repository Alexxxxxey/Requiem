"""Pure read-only contour/placement scope audit against the implemented V17 inputs.

This proves a bounded input/code diff, not geometry fit or artistic acceptance.
"""
import argparse,hashlib,json,re,sys
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
BASE=ROOT/'tools/body_assets/dark_seducer_frame_fit_v17.json'
BASE_SHA='cc9ab871657b43eb8ac259b56d56c1333fd3d27791b0762c0458380eb3d3367c'
RENDERER=ROOT/'tools/blender_dark_seducer_blockout.py'
BASE_RENDERER_SHA='5acda70e9e2667a0557d7459132b1488d50189414a9b0e5c6fac95a74351754d'
NORMALIZED_RENDERER_SHA='f70368c0266c5de3cf8e00972a454af763fc14aafd159a6e76da5a90361a3dd9'
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def diff(a,b,path=()):
 if type(a)!=type(b):return [path]
 if isinstance(a,dict):
  out=[]
  for key in sorted(a.keys()|b.keys()):out.extend([path+(key,)] if key not in a or key not in b else diff(a[key],b[key],path+(key,)))
  return out
 if isinstance(a,list):
  if len(a)!=len(b):return [path]
  return [p for i,(x,y) in enumerate(zip(a,b)) for p in diff(x,y,path+(i,))]
 return [] if a==b else [path]
def display(path):return ''.join(('['+str(v)+']') if isinstance(v,int) else ('.' if i else '')+v for i,v in enumerate(path))
def allowed(path,allow_offsets,allow_suspension):
 if path[0] in ('id','revision','status'):return True
 if path[0]=='review' and len(path)>1 and path[1] in ('detailViews','canvasPixels','detailCanvasPixels','poseCameras'):return True
 prefix=('geometry','skirt')
 if path[:2]!=prefix:return False
 if path[2:3]==('clothPlateSupportReference',):return True
 if allow_suspension and path[2:]==('garmentConstruction','hangerLeafProgress'):return True
 plate=prefix+('sculptedPlates',)
 if path[:3]!=plate:return False
 if len(path)>5 and path[3]=='tiers' and path[4] in (0,1) and path[5] in ('leftBoundary','rightBoundary','freeContour','sideSweep'):return True
 if len(path)>=7 and path[3:5]==('smoothRestNesting','tiers') and path[5] in (0,1) and path[6]=='trimHiddenRoot':return True
 return allow_offsets and len(path)>=6 and path[3:6]==('fairBodySurface','tierNormalOffsetsNative',1)
p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path,required=True);p.add_argument('--profile-sha',required=True);p.add_argument('--renderer-sha',required=True);p.add_argument('--cloth-scope',choices=('frozen','refit'),required=True);p.add_argument('--allow-tier-offsets',action='store_true');p.add_argument('--allow-suspension-progress',action='store_true')
a=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else None)
profile_path=a.profile.resolve();study=a.study_dir.resolve();study.mkdir(parents=True,exist_ok=True)
assert sha(BASE)==BASE_SHA and sha(profile_path)==a.profile_sha and sha(RENDERER)==a.renderer_sha
old=json.loads(BASE.read_text());new=json.loads(profile_path.read_text());changes=diff(old,new)
unexpected=[display(path) for path in changes if not allowed(path,a.allow_tier_offsets,a.allow_suspension_progress)]
source=RENDERER.read_text();normalized,n=re.subn(r"default=Path\(__file__\)\.parent/'body_assets/dark_seducer_frame_fit_v(?:17|18)\.json'","default=Path(__file__).parent/'body_assets/dark_seducer_frame_fit_CURRENT.json'",source)
source_normalized_sha=hashlib.sha256(normalized.encode()).hexdigest()
source_bounded=n==1 and source_normalized_sha==NORMALIZED_RENDERER_SHA
cfg=new['geometry']['skirt'];ref=cfg.get('clothPlateSupportReference')
reference_matches=bool(ref and ref.get('profile')==str(BASE.relative_to(ROOT)) and ref.get('sha256')==BASE_SHA)
cloth_mode_matches=reference_matches if a.cloth_scope=='frozen' else not ref
# These comparisons remain unconditional even if a future policy field is added.
immutable={key:old[key]==new[key] for key in ('bodyJson','bodyJsonSha256','materials','fitChecks','constructionChecks')}
old_geo={k:v for k,v in old['geometry'].items() if k!='skirt'};new_geo={k:v for k,v in new['geometry'].items() if k!='skirt'}
immutable['allNonSkirtGeometryConfig']=old_geo==new_geo
assert all(immutable.values()),immutable
passed=not unexpected and source_bounded and cloth_mode_matches
result=dict(status='PASS bounded contour/placement input scope' if passed else 'FAIL bounded contour/placement input scope',baselineProfile=str(BASE),baselineProfileSha256=BASE_SHA,profile=str(profile_path),profileSha256=a.profile_sha,rendererSha256=a.renderer_sha,baselineRendererSha256=BASE_RENDERER_SHA,rendererNormalizedSha256=source_normalized_sha,expectedNormalizedRendererSha256=NORMALIZED_RENDERER_SHA,rendererCodeUnchangedExceptDefault=source_bounded,normalizationPolicy='Only the one parser default profile filename V17/V18 is replaced before comparison. Every other renderer byte must match V17; material/textile/body/casting code changes invalidate this focused scope.',clothScope=a.cloth_scope,clothModeMatches=cloth_mode_matches,pinnedV17ClothSupport=reference_matches,relativeTierNormalOffsetsAuthorized=a.allow_tier_offsets,suspensionProgressAuthorized=a.allow_suspension_progress,immutableInputs=immutable,changedProfilePaths=[display(path) for path in changes],unexpectedChangedProfilePaths=unexpected,scope='Input-scope proof only. With frozen cloth, complete non-Hip actual geometry/UV/full bindings must independently match V17. With refit cloth, exact protected groups and the existing actual SOURCE map suite are required. No contact/art/native PASS follows from this receipt.')
(study/'profile_scope_review.json').write_text(json.dumps(result,indent=2)+'\n');print('PROFILE_SCOPE',result['status'],flush=True)
raise SystemExit(0 if passed else 1)
