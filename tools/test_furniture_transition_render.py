"""Check live rendered silhouettes at deferred furniture transfers.

Inputs are opt-in OpenMW FM_VISIBLE logs, not reconstructed KF poses. The
measurement is the upper silhouette projected onto the fixed camera's target
plane. Supply the fixture's vertical scan step. It supplements skin/pose review.
"""
import argparse
import json
from pathlib import Path


def visible_rows(path):
    cases={}
    for line in path.read_text().splitlines():
        if '\tFM_VISIBLE\t'not in line:continue
        row=line.split('\t')[1:]
        cases.setdefault(int(row[1]),[]).append(dict(time=float(row[2]),phase=row[4],rootZ=float(row[9]),top=float(row[10])))
    return cases


def transfers(path):
    result=[]
    cases=visible_rows(path)
    for case,rows in sorted(cases.items()):
        for i in range(1,len(rows)):
            if rows[i]['phase']not in ('placing','exit')or abs(rows[i]['rootZ']-rows[i-1]['rootZ'])<=10:continue
            window=rows[i-1:i+4]
            assert len(window)>=4,(case,'missing rendered samples after physical move')
            base=window[0]['top']
            result.append(dict(case=case,phase=rows[i]['phase'],rootMove=rows[i]['rootZ']-rows[i-1]['rootZ'],
                               maximumProjectedShift=max(abs(x['top']-base)for x in window),samples=window))
    return result


def placement_support(path):
    """Keep neutral placement separate from subsequent authored gait motion."""
    result=[]
    for case,rows in sorted(visible_rows(path).items()):
        placing=[r for r in rows if r['phase']=='placing']
        assert len(placing)>=4,(case,'missing neutral placement samples')
        moves=[b['rootZ']-a['rootZ'] for a,b in zip(placing,placing[1:])]
        result.append(dict(case=case,samples=len(placing),
                           maximumProjectedShift=max(abs(r['top']-placing[0]['top'])for r in placing),
                           secondaryRootLift=sorted([0,0]+moves,reverse=True)[1]))
    return result


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--after',type=Path,required=True)
    p.add_argument('--before',type=Path)
    p.add_argument('--output',type=Path)
    p.add_argument('--cases',type=int,default=8,help='number of two-rig fixture cases (4 for cushions)')
    p.add_argument('--scan-step',type=float,default=6,help='vertical ray spacing used by the fixture')
    p.add_argument('--support-before',type=Path,help='negative control for a late tabletop/capsule lift')
    a=p.parse_args();after=transfers(a.after)
    assert len(after)==2*a.cases and {(x['case'],x['phase'])for x in after}=={(c,s)for c in range(1,a.cases+1)for s in ('placing','exit')},'need every configured two-rig entry/exit case'
    assert all(x['maximumProjectedShift']<=12 for x in after),after
    report=dict(status=f'TESTED native rendered silhouette /{2*a.cases} transfers',verticalScanStep=a.scan_step,tolerance=12,
                scope='Projected upper silhouette at the physical transfer; not a full skin/body or all-placement certificate.',after=after)
    if a.before:
        before=transfers(a.before)
        # The old missing-sidecar case must actually reproduce both user
        # reports, otherwise a quiet/incomplete fixture is not a control.
        for phase in ('placing','exit'):
            assert any(x['phase']==phase and x['maximumProjectedShift']>=24 for x in before),(phase,'negative control did not reproduce pop')
        report['before']=before
    if a.support_before:
        support=placement_support(a.after);before_support=placement_support(a.support_before)
        assert len(support)==a.cases,'need every configured PLAYER support case'
        assert all(x['maximumProjectedShift']<=2*a.scan_step and x['secondaryRootLift']<=4 for x in support),support
        assert any(x['maximumProjectedShift']>=24 and x['secondaryRootLift']>=10 for x in before_support),'control must reproduce the secondary physical lift and rendered pop'
        report['placementSupport']=dict(tolerance=2*a.scan_step,secondaryLiftTolerance=4,after=support,before=before_support)
    if a.output:a.output.write_text(json.dumps(report,indent=2)+'\n')
    print('PASS',2*a.cases,'native rendered transfers; maximum projected shift',max(x['maximumProjectedShift']for x in after),'at',a.scan_step,'unit scan resolution')
    if a.before:print('PASS negative control: old rules reproduce both upward entry and downward exit pops')
    if a.support_before:print('PASS PLAYER tabletop support: all neutral placements within',2*a.scan_step,'units; old rules reproduce the late collision lift')
