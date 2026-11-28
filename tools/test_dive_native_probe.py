"""Validate instrumented cliff-water cases; does not launch/control OpenMW."""
import argparse
import hashlib
import json
from pathlib import Path


def main(log, output, male):
    text=log.read_text()
    assert 'DIVE_COMPLETE'in text,'incomplete native study'
    assert not any(' E]'in line for line in text.splitlines()),'native error in retained log'
    rows={name:[]for name in ('deep','shallow','dry','fall','camera')}
    for line in text.splitlines():
        if 'DIVE_READY'in line:
            args=line.split('DIVE_READY')[1].split()
            assert args[1]==('true'if male else'false'),'wrong original Robert sex'
        if 'DIVE_SAMPLE 'not in line:continue
        a=line.split('DIVE_SAMPLE ')[1].split();assert len(a)==10,a
        rows[a[0]].append(dict(time=float(a[1]),y=float(a[2]),z=float(a[3]),ground=a[4]=='true',
            swimming=a[5]=='true',group=a[6],phase=a[7],clock=float(a[8]),active=a[9]))
    results={}
    for name,samples in rows.items():
        assert len(samples)>80,('missing native case',name)
        custom=[r for r in samples if r['group']=='requiemdive']
        swimming=[r for r in samples if r['swimming']]
        if name in ('deep','camera'):
            visible=[r for r in custom if r['active']=='requiemdive'and r['clock']>=0]
            assert len(visible)>10 and max(r['clock']for r in visible)>.65,(name,'missing/short/frozen native Dive')
            assert swimming and max(r['z']for r in samples)>520,(name,'no actual jump/water entry')
            assert all(r['group']=='nil'and r['active'].startswith('swim')for r in swimming),(name,'stale Dive in water')
            if name=='camera':
                assert any(r['clock']<0 for r in custom),'FP latent phase not covered'
                assert visible[0]['clock']>.1,'TP return restarted Dive from zero'
        else:
            assert not custom,(name,'incorrect native Dive selection')
            if name in ('shallow','dry'):
                assert any(r['group']=='requiemjumpforward'for r in samples),(name,'regular running jump lost')
            else:
                assert swimming and not any(r['group']=='requiemjumpforward'for r in samples),'ledge fall was treated as actual jump'
        results[name]=dict(samples=len(samples),dive_samples=len(custom),swimming_samples=len(swimming),
            maximum_physical_z=max(r['z']for r in samples),minimum_physical_z=min(r['z']for r in samples),
            final_active=samples[-1]['active'],dive_clock_range=[min(r['clock']for r in custom),max(r['clock']for r in custom)]if custom else None)
    report=dict(status='PASS SCOPED NATIVE CLIFF DIVE',original_robert_sex='male'if male else'female',
        log_sha256=hashlib.sha256(log.read_bytes()).hexdigest(),cases=results,
        limits=['Private OpenMW0.51 water/platform fixture with actual movement owner and original Robert',
            'Readiness/input/resource boundaries; not full-profile payment/damage/current-save or native art proof',
            'No screenshot/continuous bone-surface/equipment/terrain/cell-boundary certification'])
    output.parent.mkdir(parents=True,exist_ok=True);output.write_text(json.dumps(report,indent=2)+'\n')
    print('PASS native',report['original_robert_sex'],'high/deep jump->Dive->Swim, shallow/dry/fall exclusions and FP/TP recovery')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('log',type=Path)
    p.add_argument('--output',required=True,type=Path);p.add_argument('--male',action='store_true')
    a=p.parse_args();main(a.log,a.output,a.male)
