"""Prepared V19 source/profile scope audit; no geometry acceptance implied.

An explicit function allow-list replaces V18's false byte-identical-algorithm
precondition. Actual saved-scene numeric guards remain mandatory.
"""
import argparse, ast, copy, hashlib, json, re, sys
from pathlib import Path

ROOT = Path('/Users/aleksey/Code/Requiem/Requiem')
BASE_PROFILE = ROOT / 'tools/body_assets/dark_seducer_frame_fit_v17.json'
BASE_PROFILE_SHA = 'cc9ab871657b43eb8ac259b56d56c1333fd3d27791b0762c0458380eb3d3367c'
BASE_RENDERER_SHA = '5acda70e9e2667a0557d7459132b1488d50189414a9b0e5c6fac95a74351754d'

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()
def value_digest(value): return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()

def differences(a, b, path=()):
    if type(a) != type(b): return [path]
    if isinstance(a, dict):
        return [p for key in sorted(a.keys() | b.keys())
                for p in ([path + (key,)] if key not in a or key not in b
                          else differences(a[key], b[key], path + (key,)))]
    if isinstance(a, list):
        if len(a) != len(b): return [path]
        return [p for i, (x, y) in enumerate(zip(a, b))
                for p in differences(x, y, path + (i,))]
    return [] if a == b else [path]

def path_text(path): return '.'.join(map(str, path))
def path_tuple(text): return tuple(int(x) if x.isdecimal() else x for x in text.split('.'))

class DefaultProfileNormalizer(ast.NodeTransformer):
    def __init__(self, revision=19): self.changed = 0;self.revisions={17,19,int(revision)}
    def visit_Constant(self, node):
        match=re.fullmatch(r'body_assets/dark_seducer_frame_fit_v(\d+)\.json',node.value) if isinstance(node.value,str) else None
        if match and int(match[1]) in self.revisions:
            self.changed += 1
            return ast.copy_location(ast.Constant('body_assets/dark_seducer_frame_fit_CURRENT.json'), node)
        return node

def module_rows(path, revision=19):
    module = ast.parse(path.read_text())
    normalizer = DefaultProfileNormalizer(revision); module = normalizer.visit(module)
    rows = []
    for index, node in enumerate(module.body):
        name = node.name if isinstance(node, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)) else None
        if isinstance(node, ast.Assign) and len(node.targets)==1 and isinstance(node.targets[0],ast.Name):
            name=node.targets[0].id
        rows.append(dict(index=index, name=name, kind=type(node).__name__,
                         literalEmptyDict=isinstance(node,ast.Assign) and isinstance(node.value,ast.Dict) and not node.value.keys,
                         ast=ast.dump(node, include_attributes=False)))
    return rows, normalizer.changed

def review_source(baseline, candidate, allowed_functions, new_functions, new_globals=(),revision=19):
    new_globals=set(new_globals)
    before, before_defaults = module_rows(baseline,revision); after, after_defaults = module_rows(candidate,revision)
    old_names = {r['name'] for r in before if r['name']}
    new_names = {r['name'] for r in after if r['name']} - old_names
    changes = []
    # Strip only explicitly reviewed functions. All remaining module AST nodes,
    # including imports, globals and relative order, must be exact.
    def protected(rows):
        return [r['ast'] for r in rows if r['name'] not in allowed_functions | new_functions | new_globals]
    for r in before:
        if r['name'] in allowed_functions:
            match = next((x for x in after if x['name'] == r['name']), None)
            changes.append(dict(function=r['name'], present=bool(match),
                                changed=bool(match and match['ast'] != r['ast']),
                                beforeAstSha256=hashlib.sha256(r['ast'].encode()).hexdigest(),
                                afterAstSha256=None if match is None else hashlib.sha256(match['ast'].encode()).hexdigest()))
    flags = dict(exactProtectedModuleAst=protected(before) == protected(after),
                 oneNormalizedDefaultEach=before_defaults == after_defaults == 1,
                 declaredFunctionsExist=allowed_functions <= old_names,
                 declaredChangedNodesAreFunctions=all(r['kind'] in ('FunctionDef','AsyncFunctionDef')
                     for r in before if r['name'] in allowed_functions),
                 declaredFunctionsRetained=all(r['present'] for r in changes),
                 exactDeclaredNewNodes=new_names == new_functions | new_globals,
                 addedNodesAreFunctions=all(r['kind'] in ('FunctionDef', 'AsyncFunctionDef')
                                           for r in after if r['name'] in new_functions),
                 newCacheGlobalsAreLiteralEmptyDicts=all(
                     r['kind']=='Assign' and r['literalEmptyDict']
                     for r in after if r['name'] in new_globals))
    return dict(status='PASS bounded AST source scope' if all(flags.values()) else 'FAIL bounded AST source scope',
                flags=flags, allowedChangedFunctions=sorted(allowed_functions),
                declaredNewFunctions=sorted(new_functions), declaredNewCacheGlobals=sorted(new_globals),
                actualNewNamedNodes=sorted(new_names), changes=changes)


def review_prior_revision(profile,prior_profile,renderer,revision,prior_renderer_sha,allow_lower_inlay=False):
    """Additional narrow delta guard; V17 numeric preservation remains separate."""
    match=re.fullmatch(r'dark_seducer_frame_fit_v(\d+)\.json',prior_profile.name)
    assert match and int(match[1])!=int(revision),('Invalid prior revision profile',str(prior_profile))
    prior_revision=int(match[1]);before=json.loads(prior_profile.read_text());after=json.loads(profile.read_text())
    standard=[(x,) for x in('id','revision','status')]
    standard+=[('review',x) for x in('detailViews','canvasPixels','detailCanvasPixels','poseCameras')]
    allowed=[path_tuple('geometry.skirt.sculptedPlates.tiers.1.'+name) for name in('leftBoundary','rightBoundary','authoredChart')]
    if allow_lower_inlay:allowed.append(path_tuple('geometry.skirt.sculptedPlates.inlayOrnament.curvesByTier.1'))
    changed=differences(before,after)
    unexpected=[path_text(path) for path in changed if not any(path[:len(prefix)]==prefix for prefix in standard+allowed)]
    text=renderer.read_text();prior_default=f'body_assets/dark_seducer_frame_fit_v{prior_revision}.json';current_default=f'body_assets/dark_seducer_frame_fit_v{revision}.json'
    assert text.count(current_default) in(0,1)
    normalized=text.replace(current_default,prior_default)
    default_count=normalized.count(prior_default)
    normalized_sha=hashlib.sha256(normalized.encode()).hexdigest()
    flags=dict(onlyDeclaredLowerProfileChanges=not unexpected,onePriorDefaultAfterNormalization=default_count==1,
               rendererExactPriorExceptDefault=normalized_sha==prior_renderer_sha)
    return dict(status='PASS narrow prior-revision delta' if all(flags.values()) else 'FAIL prior-revision delta',
                priorRevision=prior_revision,candidateRevision=int(revision),priorProfile=str(prior_profile.resolve()),
                priorProfileSha256=sha(prior_profile),priorRendererSha256=prior_renderer_sha,
                rendererAfterDefaultNormalizationSha256=normalized_sha,flags=flags,
                allowedProfilePrefixes=[path_text(path) for path in allowed],changedProfilePaths=[path_text(path) for path in changed],
                unexpectedChangedProfilePaths=unexpected,
                scope='Additional exact previous-revision profile and runtime witness. Only declared lower boundary/chart/inlay and existing review metadata may change; numeric/body/upper baseline remains V17.')

def main():
    p = argparse.ArgumentParser()
    p.add_argument('--study-dir', type=Path, required=True)
    p.add_argument('--profile', type=Path, required=True)
    p.add_argument('--renderer', type=Path, default=ROOT/'tools/blender_dark_seducer_blockout.py')
    p.add_argument('--baseline-renderer', type=Path, default=Path(__file__).with_name('baseline_renderer_v17.py'))
    p.add_argument('--profile-sha', required=True); p.add_argument('--renderer-sha', required=True)
    p.add_argument('--revision',type=int,default=19)
    p.add_argument('--prior-profile',type=Path);p.add_argument('--prior-profile-sha');p.add_argument('--prior-renderer-sha')
    p.add_argument('--prior-allow-lower-inlay-curves',action='store_true')
    p.add_argument('--cloth-scope',choices=('frozen','refit'),required=True)
    p.add_argument('--allow-function', action='append', default=[])
    p.add_argument('--new-function', action='append', default=[])
    p.add_argument('--new-global', action='append', default=[])
    p.add_argument('--owned-source', action='append', default=[],help='Exact relative_path=sha256 for newly owned source modules')
    p.add_argument('--profile-change-prefix', action='append', default=[])
    p.add_argument('--output', type=Path)
    a = p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else None)
    assert sha(BASE_PROFILE) == BASE_PROFILE_SHA
    assert sha(a.baseline_renderer) == BASE_RENDERER_SHA
    assert sha(a.profile) == a.profile_sha and sha(a.renderer) == a.renderer_sha
    owned_sources={}
    for entry in a.owned_source:
        relative,pin=entry.rsplit('=',1);path=(ROOT/relative).resolve()
        assert not Path(relative).is_absolute() and path.is_relative_to(ROOT)
        assert sha(path)==pin,('Owned source hash differs',relative)
        owned_sources[str(path)]=pin
    before = json.loads(BASE_PROFILE.read_text()); after = json.loads(a.profile.read_text())
    paths = differences(before, after)
    allowed = [path_tuple(x) for x in a.profile_change_prefix]
    standard = [(x,) for x in ('id', 'revision', 'status')]
    standard += [('review', x) for x in ('detailViews', 'canvasPixels', 'detailCanvasPixels', 'poseCameras')]
    unexpected = [path_text(x) for x in paths if not any(x[:len(pre)] == pre for pre in standard + allowed)]
    immutable = {key: before[key] == after[key]
                 for key in ('bodyJson', 'bodyJsonSha256', 'materials', 'fitChecks', 'constructionChecks')}
    immutable['allNonSkirtGeometryConfig'] = ({k:v for k,v in before['geometry'].items() if k!='skirt'} ==
                                            {k:v for k,v in after['geometry'].items() if k!='skirt'})
    old = before['geometry']['skirt']['sculptedPlates']; new = after['geometry']['skirt']['sculptedPlates']
    immutable['upperLeafConfig'] = old['tiers'][0] == new['tiers'][0]
    immutable['upperInlayCurveConfig'] = old['inlayOrnament']['curvesByTier'][0] == new['inlayOrnament']['curvesByTier'][0]
    rim_lifts=new.get('rimLiftNativeByTier',[new['rimLiftNative']]*len(new['tiers']))
    immutable['upperRolledRimLift']=(old['rimLiftNative']==new['rimLiftNative'] and
        len(rim_lifts)==len(new['tiers']) and rim_lifts[0]==old['rimLiftNative'])
    immutable['upperLegacyFlatRimLiftAndCrown']=(old['rimBand']['liftNative']==new['rimBand']['liftNative'] and
        old['rimBand']['crownNative']==new['rimBand']['crownNative'])
    immutable['globalGridRowsColumns'] = (old['rows'],old['columns']) == (new['rows'],new['columns'])
    immutable['wallThicknessAndShellPolicy'] = all(old.get(k) == new.get(k) for k in
        ('thicknessNative','bevelNative','evenShellOffset','shellRimMaterial'))
    common_old = copy.deepcopy(old['fairBodySurface']); common_new = copy.deepcopy(new['fairBodySurface'])
    common_old['tierNormalOffsetsNative'][1] = None; common_new['tierNormalOffsetsNative'][1] = None
    immutable['upperCommonFairSurfaceAndCurl'] = common_old == common_new
    old_tabard=before['geometry']['skirt']['garmentConstruction']['tailoredTabardSurface']
    new_tabard=after['geometry']['skirt']['garmentConstruction']['tailoredTabardSurface']
    immutable['tabardOtherWidthEntries']=(len(old_tabard['halfWidthsNative'])==len(new_tabard['halfWidthsNative']) and
        all(old_tabard['halfWidthsNative'][index]==new_tabard['halfWidthsNative'][index]
            for index in range(len(old_tabard['halfWidthsNative'])) if index not in (2,3,4)))
    immutable['tabardOtherConstructionSettings']={k:v for k,v in old_tabard.items() if k!='halfWidthsNative'}=={k:v for k,v in new_tabard.items() if k!='halfWidthsNative'}
    old_outer=before['geometry']['skirt']['garmentConstruction']['outerPanels']
    new_outer=after['geometry']['skirt']['garmentConstruction']['outerPanels']
    immutable['outerPanelConstructionExceptDeclaredLift']={k:v for k,v in old_outer.items() if k!='liftNative'}=={k:v for k,v in new_outer.items() if k!='liftNative'}
    reference=after['geometry']['skirt'].get('clothPlateSupportReference')
    immutable['declaredClothModeMatches']=(not reference if a.cloth_scope=='refit' else bool(reference and
        reference.get('profile')==str(BASE_PROFILE.relative_to(ROOT)) and reference.get('sha256')==BASE_PROFILE_SHA))
    sys.path.insert(0,str(ROOT/'tools'))
    from dark_seducer_plate_chart import get_plate_grid_shape
    grid_shapes={label:{str(tier):list(get_plate_grid_shape(detail,tier)) for tier in(0,1)}
                 for label,detail in(('baselineV17',old),('candidate',new))}
    immutable['upperResolvedGridExact']=grid_shapes['baselineV17']['0']==grid_shapes['candidate']['0']
    source = review_source(a.baseline_renderer, a.renderer, set(a.allow_function), set(a.new_function), set(a.new_global),a.revision)
    prior=None
    if a.prior_profile is not None:
        assert a.prior_profile_sha and a.prior_renderer_sha and sha(a.prior_profile)==a.prior_profile_sha
        prior=review_prior_revision(a.profile,a.prior_profile,a.renderer,a.revision,a.prior_renderer_sha,a.prior_allow_lower_inlay_curves)
    else:assert not(a.prior_profile_sha or a.prior_renderer_sha or a.prior_allow_lower_inlay_curves)
    assert a.revision==19 or prior is not None,'Later revisions require the pinned narrow previous-revision witness'
    charts={}
    for tier in new['tiers']:
        if tier.get('authoredChart'):
            setting=tier['authoredChart'];relative=Path(setting['file']);path=(ROOT/relative).resolve()
            assert not relative.is_absolute() and path.is_relative_to(ROOT)
            assert sha(path)==setting['sha256'],('Authored chart hash differs',str(relative))
            charts[str(path)]=setting['sha256']
    immutable['ownedChartPresent']=bool(charts)
    passed = not unexpected and all(immutable.values()) and source['status'].startswith('PASS') and (prior is None or prior['status'].startswith('PASS'))
    result = dict(status='PASS explicit source/profile scope' if passed else 'FAIL explicit source/profile scope',
                  baselineProfile=str(BASE_PROFILE), baselineProfileSha256=BASE_PROFILE_SHA,
                  baselineRenderer=str(a.baseline_renderer), baselineRendererSha256=BASE_RENDERER_SHA,
                  profile=str(a.profile.resolve()), profileSha256=a.profile_sha,
                  renderer=str(a.renderer.resolve()), rendererSha256=a.renderer_sha,
                  clothScope=a.cloth_scope,
                  relativeTierNormalOffsetsAuthorized=('geometry.skirt.sculptedPlates.fairBodySurface.tierNormalOffsetsNative.1' in a.profile_change_prefix),
                  suspensionProgressAuthorized=('geometry.skirt.garmentConstruction.hangerLeafProgress' in a.profile_change_prefix),
                  ownedSourceSha256=owned_sources, authoredChartSha256=charts,
                  allowedProfilePrefixes=a.profile_change_prefix,
                  changedProfilePaths=[path_text(x) for x in paths], unexpectedChangedProfilePaths=unexpected,
                  immutableInputs=immutable, source=source,
                  resolvedPlateGridShapes=grid_shapes,
                  scope='Explicit changed-function review plus immutable config, not byte-identical-algorithm or behavior proof. Actual saved BODY/Belt/head/rig/other armor/upper plate and SOURCE/shell/contact guards remain mandatory.')
    if a.revision!=19 or prior is not None:result.update(candidateRevision=a.revision,priorRevisionScope=prior)
    output = a.output or a.study_dir/'profile_scope_review.json'
    output.parent.mkdir(parents=True, exist_ok=True); output.write_text(json.dumps(result,indent=2)+'\n')
    print(result['status']); raise SystemExit(0 if passed else 1)

if __name__ == '__main__': main()
