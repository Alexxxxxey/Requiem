"""Check the exported fatigue KF in actor coordinates, including the shared spine/leg hierarchy."""
import json

import numpy as np

from build_ground_carry import BODIES
from build_surface_swim import ROOT, animation_keys, read_kf, sample, tracks
from bake_furniture_contacts import rig_fk


def check(rig, reference):
    bones = json.loads((ROOT/'docs/assets'/reference).read_text())['bones']
    fk = rig_fk(bones)
    data = read_kf((ROOT/'Animations'/rig/'requiem_low_fatigue.kf').read_bytes())
    channels = tracks(data)
    keys = animation_keys(data)
    start, contact, release, end = [keys['requiemlowfatigue: '+k] for k in ('start','loop start','loop stop','stop')]

    def world(t):
        return fk({n:sample(c,t)[:2] for n,c in channels.items()})

    neutral = world(start)
    braced = world(contact)
    shoulders = []
    for t in np.linspace(start, end, round((end-start)*60)+1):
        pose = world(t)
        for side in ('L', 'R'):
            prefix = 'Bip01 '+side+' '
            foot = prefix+'Foot'
            assert np.max(abs(pose[foot][:3,3]-neutral[foot][:3,3])) < .04, (rig,t,foot)
            assert np.allclose(pose[foot][:3,:3],neutral[foot][:3,:3],atol=.003), (rig,t,foot)
            if contact <= t <= release:
                hand = prefix+'Hand'
                assert np.allclose(pose[hand][:3,3],braced[hand][:3,3],atol=.04), (rig,t,hand)
        if contact <= t <= release:
            shoulders.append(pose['Bip01 L UpperArm'][2,3])
    assert np.ptp(shoulders) > 1., rig


for rig, reference in BODIES.items():
    check(rig, reference)
print('Fatigue pose: planted feet, steady wrists and a breathing shoulder on all three rigs.')
