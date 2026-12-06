"""Measure foot contacts on the exported third-person KF, including its root travel."""
import json
import re

import numpy as np

from build_fist_gaits import source
from build_ground_carry import BODIES
from build_ground_chops import ROOT, rig_fk, standing_pose
from test_fist_gaits import pose_at


def check(rig, bank, distance):
    skeleton = BODIES[rig] if rig.endswith('female') else 'sleep_motion_20261120/rigs/'+rig+'.json'
    bones = json.loads((ROOT/'docs/assets'/skeleton).read_text())['bones']
    fk = rig_fk(bones)
    keys, channels, _ = source(ROOT/'Animations'/bank/'requiem_forward_lunge.kf')
    for shield in (False, True):
        group = 'requiemforwardlunge'+('shield' if shield else '')+': '
        start, plant, end = [keys[group+key] for key in ('start','plant','stop')]
        assert plant-start == end-plant == 1
        stance, _ = standing_pose(bank, shield)
        base = {n:v[:2] for n,v in stance.items()}
        lead, rear = ('L','R') if shield else ('R','L')
        names = ['Bip01','Bip01 '+lead+' Foot','Bip01 '+rear+' Foot']
        path = []
        for t in np.linspace(start,end,161):
            w = fk({**base, **pose_at(channels,t)})
            path.append([w[n][:3,3] for n in names])
        root, front, back = np.moveaxis(np.asarray(path),1,0)
        np.testing.assert_allclose(root[80]-root[0],[0,distance,0],atol=.02)
        assert np.max(np.linalg.norm(root[80:]-root[80],axis=1)) < .02
        assert np.max(np.linalg.norm(back[:81]-back[0],axis=1)) < .15
        assert np.max(np.linalg.norm(front[80:]-front[80],axis=1)) < .15
        for foot, segment in [(front,slice(0,81)),(back,slice(80,None))]:
            swing = foot[segment]
            assert min(np.diff(swing[:,1])) > -.06
            lift = swing[:,2] - swing[0,2] > 1
            assert np.count_nonzero(np.diff(lift)) == 2  # one takeoff and landing
        print(rig, group.rstrip(), 'root %.1f, lead %.1f, trailing foot %.1f' %
              (root[80,1]-root[0,1],front[80,1]-front[0,1],back[-1,1]-back[80,1]))


if __name__ == '__main__':
    config = (ROOT/'scripts/Requiem/balance_config.lua').read_text()
    distance = float(re.search(r'^\s*forwardPowerLungeDistance\s*=\s*([\d.]+)',config,re.M)[1])
    for rig in ('xbase_anim','xbase_anim_female','xbase_animkna'):
        check(rig, 'xbase_animkna' if rig.endswith('kna') else 'xbase_anim', distance)
