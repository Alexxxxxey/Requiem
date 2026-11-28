import argparse,json,runpy,sys
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem');sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_boot_revision as c
parser=argparse.ArgumentParser();parser.add_argument('--study-dir',type=Path,required=True);parser.add_argument('--profile',type=Path,required=True)
a=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
old_path=ROOT/'docs/assets/dark_seducer/frame_fit_v15/armor_t_pose.blend'
new_path=a.study_dir.resolve()/'armor_t_pose.blend'
profile=a.profile.resolve()
pins={str(p):c.sha(p) for p in (old_path,new_path,profile)}
old,new=c.snapshot(old_path),c.snapshot(new_path)
tolerance=json.loads(profile.read_text())['constructionChecks']['rigidEdgeToleranceNative']
groups={key:c.compare_surfaces(old['groups'][key],new['groups'][key],tolerance) for key in ('body','head')}
groups['allNonFitArmor']=c.compare_surfaces(c.frozen_armor(old['groups']['armor'],'fit'),c.frozen_armor(new['groups']['armor'],'fit'),tolerance)
groups['rig']=c.compare_rigs(old['rigs'],new['rigs'],tolerance)
a={k:v for k,v in old['groups']['armor'].items() if k.startswith('Belt /')}
b={k:v for k,v in new['groups']['armor'].items() if k.startswith('Belt /')}
assert a,'Missing frozen main belt'
groups['frozenBelt']=c.compare_surfaces(a,b,tolerance)
for key in ('body','head','allNonFitArmor','frozenBelt'):
 groups[key]['exactCoordinates']=groups[key]['maximumCoordinateErrorNative']==0.0
groups['rig']['exactCoordinates']=all(row['maximumNativeTranslationOrMatrixComponentError']==0.0 for row in groups['rig']['objects'])
unchanged=all(c.sha(Path(p))==pin for p,pin in pins.items());assert unchanged
passed=all(v['status']=='PASS' and v.get('exactCoordinates',True) for v in groups.values())
result=dict(status='PASS exact bounded T frozen groups' if passed else 'FAIL exact bounded T frozen groups',inputSha256=pins,groups=groups,inputFilesUnchanged=unchanged,scope='Existing frozen geometry/UV/full-weight/shading/visibility/rig owner in declared V16 fit scope on T only. Only Hip/Skirt may change; frozen Belt/other armor exact. SOURCE cloth maps require the existing source-binding suite below; not all-five/native/contact acceptance.')
output=new_path.parent/'t_frozen_trial.json';output.write_text(json.dumps(result,indent=2)+'\n')
for name,row in groups.items():print('T_FROZEN',name,row['status'],row.get('maximumCoordinateErrorNative'),row.get('exactCoordinates'),flush=True)
script=ROOT/'docs/assets/dark_seducer/frame_fit_v10/reproduce_checks/test_source_cloth_weights.py'
original=sys.argv;sys.argv=[str(script),'--','--scene',str(new_path),'--profile',str(profile),'--output',str(new_path.parent/'source_binding_trial.json')]
source_code=0
try:runpy.run_path(str(script),run_name='__main__')
except SystemExit as exc:source_code=int(exc.code or 0)
finally:sys.argv=original
source=json.loads((new_path.parent/'source_binding_trial.json').read_text());result['sourceClothMapReview']=dict(exitCode=source_code,status=source['status'],receipt='source_binding_trial.json');passed=passed and source_code==0 and source['status'].startswith('PASS');result['status']='PASS exact bounded T frozen fit groups and SOURCE cloth maps' if passed else 'FAIL bounded T frozen fit/source checks';result['inputFilesUnchanged']=all(c.sha(Path(p))==pin for p,pin in pins.items());assert result['inputFilesUnchanged'];output.write_text(json.dumps(result,indent=2)+'\n');raise SystemExit(0 if passed else 1)
