"""Review one unchanged Run on raw male/female Robert; no runtime writes."""
import argparse,hashlib,json
from pathlib import Path
from build_dark_seducer_blockout import export_body
from build_offhand_throw_animation import read_kf,tracks,animation_keys
from build_bed_animation import encode_sequence
from test_female_locomotion_pack import check_skin
ROOT=Path(__file__).resolve().parents[1]
FEMALE=ROOT/'docs/assets/bodies/female_fit_v1/robert_frame_study_v1/source_body.json'
ASSET=ROOT/'Animations/xbase_anim/zz_requiem_kimodo_run.kf'
OUTPUT=ROOT/'docs/assets/run_baseline_robert_20261119'
MALE_SHA='0abe4a933dc8cc55e35db2e3c0c1b8168ce60e262a513c45e900405adea71362'

def audit(output=OUTPUT, asset=ASSET):
    output=Path(output);output.mkdir(parents=True,exist_ok=True)
    reference=FEMALE.read_bytes();assert hashlib.sha256(reference).hexdigest()=='2aca01bf91297b00c886c26bf8d99feb964c133d611c7d6bd68e327a8f87fa56'
    female=json.loads(reference);source=Path(female['source']);male_source=source.with_name('de_m.nif')
    # The default17-part female reader contract is retained and checked.
    exported=json.loads(json.dumps(export_body(source)))
    assert exported['bones']==female['bones'] and exported['meshes']==female['meshes']
    male=export_body(male_source,expected_mesh_count=16);assert male['sha256']==MALE_SHA
    assert male['bones']==female['bones'],'Different rigs require a distinct review'
    (output/'male_body.json').write_text(json.dumps(male,separators=(',',':'))+'\n')
    asset=Path(asset).resolve()
    raw=asset.read_bytes();sha=hashlib.sha256(raw).hexdigest();parsed=read_kf(raw);channels=tracks(parsed);keys=animation_keys(parsed)
    a,b=[keys['runforward: '+key]for key in ['loop start','loop stop']]
    # Review the running cycle separately from historical native entrance/exit
    # transitions. Original channel samples are retained, not rebuilt/retargeted.
    loop=encode_sequence({n:[x[1]for x in ch]for n,ch in channels.items()},
        [(a,'runforward: start'),(a,'runforward: loop start'),(b,'runforward: loop stop'),(b,'runforward: stop')])
    results={sex:check_skin(loop,body,241)for sex,body in [('male',male),('female',female)]}
    assert not any(row['intersections']for row in results.values())
    report=dict(status='OFFLINE BASELINE / NO RUNTIME CHANGE',asset=str(asset.relative_to(ROOT))if asset.is_relative_to(ROOT)else str(asset),asset_sha256=sha,
        loop_seconds=b-a,source_frames=22,source_fps=30,bind_rigs_identical=True,
        body_sources={'male':dict(nif_sha256=male['sha256'],meshes=16,body_reference='male_body.json'),
                     'female':dict(nif_sha256=female['sha256'],meshes=17,body_reference=str(FEMALE.relative_to(ROOT)))},
        skin=results,scope='Original meshes, sparse weights and bind; full locomotion loop only; exact leg-triangle SAT at241 samples per body',
        limitations=['Offline body/leg review, not native footage','No ground-contact/sliding, torso/hand contact, equipment, transition or native gameplay certification'],
        installed_asset_unchanged=hashlib.sha256(asset.read_bytes()).hexdigest()==sha,
        source_dependencies_unchanged=hashlib.sha256(source.read_bytes()).hexdigest()==female['sha256'] and hashlib.sha256(male_source.read_bytes()).hexdigest()==MALE_SHA)
    assert report['installed_asset_unchanged']and report['source_dependencies_unchanged']
    (output/'audit.json').write_text(json.dumps(report,indent=2)+'\n')
    print('PASS shared raw Robert rig;16 male/17 female parts;482 loop leg-skin poses; source/runtime unchanged')
    return report

if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--output',type=Path,default=OUTPUT);p.add_argument('--asset',type=Path,default=ASSET);a=p.parse_args();audit(a.output,a.asset)
