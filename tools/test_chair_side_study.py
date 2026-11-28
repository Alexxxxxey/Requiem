"""Verify the scoped human side-entry trial and its real Robert leg skin."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np

from chair_side_study import ROOT, apply, extract_group
from build_bed_animation import cycle_periods
from build_offhand_throw_animation import read_kf, tracks, animation_keys, boundary_value
from test_kimodo_run_animation import intersecting_triangles, world_pose


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--base', type=Path, required=True)
    p.add_argument('--trial', type=Path, required=True)
    p.add_argument('--profile', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    a = p.parse_args();a.output.mkdir(parents=True, exist_ok=True)
    base, trial = a.base.read_bytes(), a.trial.read_bytes()
    rebuilt, receipt = apply(base, a.profile)
    assert rebuilt == trial, 'trial does not rebuild from the preserved base'
    old, new = read_kf(base), read_kf(trial)
    ot, nt = tracks(old), tracks(new)
    ok, nk = animation_keys(old), animation_keys(new)
    assert set(ok) == set(nk)
    assert cycle_periods(old) == cycle_periods(new)
    assert all(np.max(np.abs(v)) < 1e-7 for _,v,_ in nt['Bip01'][1][1]), 'collision-root translation must stay zero'
    cfg = json.loads(a.profile.read_text())
    expected = {'requiemchair'+s+str(cfg['seatHeight'])+suffix for s in cfg['routes']
                for suffix in ['', *['up'+str(i) for i in range(5,81,5)], *['down'+str(i) for i in range(5,81,5)]]}
    assert set(receipt['groups']) == expected
    for key in ok:
        if key.split(': ')[0] not in expected: assert ok[key] == nk[key], key
    ranges = [(ok[g+': start'], ok[g+': start']+9) for g in expected]
    for name, chs in nt.items():
        for ci, ch in enumerate(chs):
            for t, value, _ in ch[1]:
                assert np.isfinite(value).all()
                if ci == 0: assert abs(np.linalg.norm(value)-1) < 2e-6
            # Apart from new entries/retimed loop/rise within their own slots,
            # all pre-existing curve keys must remain numerically identical.
            before = [row for row in ot[name][ci][1] if not any(lo-.0001 <= row[0] < hi-.0001 for lo, hi in ranges)]
            after = [row for row in ch[1] if not any(lo-.0001 <= row[0] < hi-.0001 for lo, hi in ranges)]
            assert len(before) == len(after), (name, ci)
            for x, y in zip(before, after):
                assert x[0] == y[0]
                assert abs(np.dot(x[1], y[1])) > 1-2e-6 if ci == 0 else np.allclose(x[1],y[1],atol=1e-6)
    for g in expected:
        for marker in ('start','loop start','loop stop','stop'):
            for name in nt:
                for ci in (0,1):
                    if not nt[name][ci][1]: continue
                    x = ok[g+': '+marker];y = nk[g+': '+marker]
                    period = cycle_periods(old).get(name)
                    if period: x %= period;y %= period
                    v, w = np.array(boundary_value(ot[name][ci],x,None)),np.array(boundary_value(nt[name][ci],y,None))
                    assert abs(np.dot(v,w)) > 1-2e-5 if ci == 0 else np.allclose(v,w,atol=.005), (g,marker,name,ci)
    body = json.loads((ROOT/cfg['bodyReference']).read_text());rig = body['bones']
    bind = {n:np.array(b['world']) for n,b in rig.items()};inv = {n:np.linalg.inv(b) for n,b in bind.items()}
    meshes = []
    for row in body['meshes']:
        if not any(n in row['name'] for n in ['Upper Leg','Knee','Ankle','Foot']): continue
        v=np.array(row['vertices']);f=np.array(row['faces']);left=v[:,0]<0
        meshes.append((row,np.column_stack([v,np.ones(len(v))]),f[left[f].all(axis=1)],f[(~left[f]).all(axis=1)]))
    skin = []
    for side in cfg['routes']:
        group = 'requiemchair'+side+str(cfg['seatHeight'])
        extracted = extract_group(trial,group)
        (a.output/(side+'.kf')).write_bytes(extracted)
        ch=tracks(read_kf(extracted));keys=animation_keys(read_kf(extracted))
        for t in np.linspace(0,keys[group+': stop'],181):
            world=world_pose(ch,t,rig,bind);lt=[];rt=[]
            for row,v,lf,rf in meshes:
                posed=np.zeros((len(v),3))
                for n,weights in row['weights'].items():
                    e=np.array(weights);idx=e[:,0].astype(int)
                    posed[idx]+=(v[idx]@(world[n]@inv[n]).T)[:,:3]*e[:,1,None]
                lt.append(posed[lf]);rt.append(posed[rf])
            hits=intersecting_triangles(np.concatenate(lt),np.concatenate(rt))
            assert not hits, ('Robert leg-skin intersection',side,float(t),len(hits))
        skin.append(dict(side=side,poses=181,intersection_poses=0))
    result=dict(status='TESTED OFFLINE / NATIVE PLAYBACK PENDING',deterministic=True,changed_groups=len(expected),
                unaffected_curve_keys='PASS',all_boundary_poses='PASS',finite_normalized='PASS',root_and_period_contract='PASS',
                skin=skin,output_sha256=hashlib.sha256(trial).hexdigest())
    (a.output/'validation.json').write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps(result,indent=2))


if __name__=='__main__': main()
