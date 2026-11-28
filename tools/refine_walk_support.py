"""Opt-in walking foot roll on actual Robert sole patches; no runtime owner."""
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial.transform import Rotation
from scipy.optimize import brentq


def fit_turn_soles(body, poses, fk, cfg, mirrored=False):
    """Calibrate the sole basis, then bound heel rise on non-cyclic support.

    Uses the same real Robert sole regions as ordinary Walk. Swing retains
    the source roll; only the foot carrying weight gets the extra heel cap.
    """
    descriptors={}
    for side in ('L','R'):
        patches=sole_patches(body,side,cfg)
        counts=[sum(int(row[index].sum())for row in patches)for index in (2,3)]
        regions=[{},{}]
        for mesh,vertices,heel,fore in patches:
            for bone,entries in mesh['weights'].items():
                entries=np.asarray(entries);ids=entries[:,0].astype(int);weights=entries[:,1]
                inverse=np.linalg.inv(np.asarray(body['bones'][bone]['world']))
                local=np.column_stack([vertices[ids],np.ones(len(ids))])@inverse.T
                for index,mask in enumerate((heel,fore)):
                    chosen=mask[ids]
                    if chosen.any():
                        regions[index].setdefault(bone,np.zeros(4))
                        regions[index][bone]+=(local[chosen]*weights[chosen,None]).sum(axis=0)/counts[index]
        descriptors[side]=regions
    def geometry(world,side):
        return [sum((world[bone]@v)[:3]for bone,v in region.items())for region in descriptors[side]]
    def axis(world,side):
        foot='Bip01 '+side+' Foot'
        frame=world[foot][:3,:3]@np.asarray(body['bones'][foot]['world'])[:3,:3].T
        value=frame[:,0].copy();value[2]=0;return value/np.linalg.norm(value)
    def correction(world,side,target):
        heel,fore=geometry(world,side);foot='Bip01 '+side+' Foot'
        regions=descriptors[side]
        local=regions[0].get(foot,np.zeros(4))-regions[1].get(foot,np.zeros(4))
        rotating=world[foot][:3,:3]@local[:3];fixed=heel-fore-rotating
        lateral=axis(world,side)
        def error(angle):
            v=fixed+Rotation.from_rotvec(lateral*angle).apply(rotating)
            return np.arctan2(v[2],np.linalg.norm(v[:2]))-np.radians(target)
        grid=np.radians(np.linspace(-cfg['maxCorrectionDegrees'],cfg['maxCorrectionDegrees'],49))
        roots=[]
        for a,b in zip(grid,grid[1:]):
            if error(a)*error(b)<=0:roots.append(brentq(error,a,b))
        assert roots,(side,'turn sole correction outside authoring range')
        return min(roots,key=abs)
    ref_side=cfg['calibrationSide']
    if mirrored:ref_side='L'if ref_side=='R'else'R'
    index=round(cfg['calibrationPhase']*(len(poses)-1))
    baseline=correction(fk(poses[index]),ref_side,0)
    for pose in poses:
        world=fk(pose)
        for side in ('L','R'):
            foot='Bip01 '+side+' Foot';rotation=Rotation.from_rotvec(axis(world,side)*baseline).as_matrix()@world[foot][:3,:3]
            parent=world[body['bones'][foot]['parent']][:3,:3]
            pose[foot][0]=Rotation.from_matrix(parent.T@rotation).as_quat(scalar_first=True)
        world=fk(pose)
        points={s:geometry(world,s)for s in ('L','R')}
        floor=min(p[2]for pair in points.values()for p in pair)
        for side,(heel,fore)in points.items():
            pitch=np.degrees(np.arctan2(heel[2]-fore[2],np.linalg.norm(heel[:2]-fore[:2])))
            if pitch<=cfg['maxSupportPitchDegrees']:continue
            height=min(heel[2],fore[2])-floor
            weight=np.clip((cfg['blendSupportBandUnits']-height)/(cfg['blendSupportBandUnits']-cfg['fullSupportBandUnits']),0,1)
            weight=weight*weight*(3-2*weight)
            if weight==0:continue
            angle=correction(world,side,cfg['maxSupportPitchDegrees'])*weight
            foot='Bip01 '+side+' Foot';rotation=Rotation.from_rotvec(axis(world,side)*angle).as_matrix()@world[foot][:3,:3]
            parent=world[body['bones'][foot]['parent']][:3,:3]
            pose[foot][0]=Rotation.from_matrix(parent.T@rotation).as_quat(scalar_first=True)
    return float(np.degrees(baseline))


def sole_patches(body, side, cfg):
    """Heel and ball-of-foot skin regions in the original body bind."""
    result = []
    sign = -1 if side == 'L' else 1
    for mesh in body['meshes']:
        if 'foot' not in mesh['name'].lower():
            continue
        vertices = np.array(mesh['vertices'])
        mask = vertices[:, 0]*sign > 0
        y = vertices[mask, 1]
        heel = mask & (vertices[:, 1] <= np.percentile(y, cfg['heelYPercentile']))
        fore = mask & (vertices[:, 1] >= np.percentile(y, cfg['forefootYMinPercentile'])) & (vertices[:, 1] <= np.percentile(y, cfg['forefootYMaxPercentile']))
        heel &= vertices[:, 2] <= np.percentile(vertices[heel, 2], cfg['soleZPercentile'])
        fore &= vertices[:, 2] <= np.percentile(vertices[fore, 2], cfg['soleZPercentile'])
        assert heel.any() and fore.any()
        result.append((mesh, vertices, heel, fore))
    assert result
    return result


def flatten_walk_stance(body, rotations, positions, phase, duration, cfg):
    """Level heel/forefoot during midstance; retain heel-strike/toe-off ramps."""
    report = {}
    for side in ('L', 'R'):
        foot = 'Bip01 '+side+' Foot'
        patches = sole_patches(body, side, cfg)
        counts = [sum(int(row[index].sum()) for row in patches) for index in (2, 3)]
        means = [np.zeros((len(phase), 3)), np.zeros((len(phase), 3))]
        foot_local = [np.zeros(3), np.zeros(3)]
        for mesh, vertices, heel, fore in patches:
            for bone, entries in mesh['weights'].items():
                entries = np.array(entries)
                ids, weights = entries[:, 0].astype(int), entries[:, 1]
                inverse = np.linalg.inv(np.array(body['bones'][bone]['world']))
                local = (np.column_stack([vertices[ids], np.ones(len(ids))])@inverse.T)[:, :3]
                transformed = np.einsum('tij,nj->tni', rotations[bone], local)+positions[bone][:, None, :]
                for index, mask in enumerate((heel, fore)):
                    chosen = mask[ids]
                    if chosen.any():
                        means[index] += (transformed[:, chosen]*weights[chosen][None, :, None]).sum(axis=1)/counts[index]
                        if bone == foot:
                            foot_local[index] += (local[chosen]*weights[chosen, None]).sum(axis=0)/counts[index]
        # Use periodic foot motion relative to linear actor travel to identify
        # the single support interval, including one crossing the loop seam.
        y = positions[foot][:, 1]
        distance = y[-1]-y[0]
        local_y = y-phase*distance
        local_y[-1] = local_y[0]
        speed = CubicSpline(phase, local_y, bc_type='periodic')(phase, 1)/duration+distance/duration
        # Support is the slow foot in the direction of travel. Backward Walk
        # has negative root Y; comparing raw negative speeds selects swing.
        assert abs(distance) > 1e-6, 'walking support expects nonzero travel'
        contact = speed[:-1]*np.sign(distance) <= abs(distance)/duration*cfg['stanceVelocityFraction']
        starts = np.flatnonzero(contact & ~np.roll(contact, 1))
        assert len(starts) == 1, (side, 'expected one periodic walking support interval', starts)
        start = int(starts[0])
        count = 0
        while count < len(contact) and contact[(start+count) % len(contact)]:
            count += 1
        span = count/len(contact)
        progress = ((phase-start/len(contact)) % 1)/span
        smooth = lambda x: np.clip(x, 0, 1)**2*(3-2*np.clip(x, 0, 1))
        weight = np.where(progress <= 1, smooth(progress/cfg['entryFraction'])*smooth((1-progress)/cfg['exitFraction']), 0)
        weight[-1] = weight[0]
        # Solve actual skinned heel-vs-forefoot height, including calf weights.
        # A horizontal lateral axis changes pitch without changing foot yaw.
        bind_rotation = np.array(body['bones'][foot]['world'])[:3, :3]
        foot_frame = rotations[foot]@bind_rotation.T
        if cfg.get('useFootLateralAxis', False):
            # The transverse axis stays well defined when the toes point down
            # at lift-off. A projected forward vector can reverse there.
            axis = foot_frame[:, :, 0].copy()
            axis[:, 2] = 0
        else:
            forward = np.einsum('tij,j->ti', foot_frame, [0., 1., 0.])
            axis = np.column_stack([forward[:, 1], -forward[:, 0], np.zeros(len(phase))])
        lengths = np.linalg.norm(axis, axis=1)
        assert np.all(lengths > 1e-6), (side, 'undefined horizontal pitch axis')
        axis /= lengths[:, None]
        difference = np.einsum('tij,j->ti', rotations[foot], foot_local[0]-foot_local[1])
        aa = difference[:, 2]
        bb = np.cross(axis, difference)[:, 2]
        cc = means[0][:, 2]-means[1][:, 2]-aa
        radius = np.hypot(aa, bb)
        assert np.all(radius > 1e-6)
        assert not np.any((abs(cc) > radius+1e-6) & (weight > .999)), 'midstance sole cannot be levelled'
        origin = np.arctan2(bb, aa)
        delta = np.arccos(np.clip(-cc/radius, -1, 1))
        wrap = lambda x: (x+np.pi) % (2*np.pi)-np.pi
        choices = np.column_stack([wrap(origin+delta), wrap(origin-delta)])
        angle = choices[np.arange(len(phase)), np.argmin(abs(choices), axis=1)]
        limit = np.radians(cfg['maxPitchDegrees'])
        clamped = (abs(angle) > limit) & (weight > .999)
        assert not clamped.any(), (side, 'midstance correction exceeds the configured pitch limit')
        # FBX Foot->Toe direction is not Robert's sole plane. Calibrate that
        # constant pitch mismatch through the entire cycle, including swing;
        # levelling only planted feet leaves the opposite toe pointed into
        # the floor and makes global grounding lift the supporting sole.
        baseline = float(np.median(angle[weight > .999])) if cfg['calibrateSwingPitch'] else 0.
        baseline += np.radians(cfg['swingDorsiflexDegrees'])
        assert abs(baseline) < limit
        applied = baseline+(np.clip(angle, -limit, limit)-baseline)*weight
        rotations[foot] = Rotation.from_rotvec(axis*applied[:, None]).as_matrix()@rotations[foot]
        report[side] = dict(stance_start_phase=start/len(contact), stance_fraction=span,
            phases=phase.tolist(), weights=weight.tolist(), applied_pitch_degrees=np.degrees(applied).tolist(),
            maximum_pitch_degrees=float(np.max(abs(np.degrees(applied)))),
            sole_basis_pitch_degrees=float(np.degrees(baseline)),
            full_support_samples=int(np.count_nonzero(weight > .999)))
    return report
