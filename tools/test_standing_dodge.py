"""Check packed native Dodge clocks, travel, sole contact and captured limb directions."""
import argparse
from bisect import bisect_left, bisect_right
import json
from pathlib import Path
import numpy as np

from bake_furniture_contacts import rig_fk
from build_directional_run import mirrored_motion
from build_ground_carry import BODIES as SHIELD_BODIES, CHAIN, cycle, foot_phase
from standing_dodge_strafe import ENTRY_INTERVALS, PHASES
from build_kimodo_run_animation import CHANGE, row_foot_floor
from build_standing_dodge import AXES, BODIES, ROOT, SOURCE, directional_config
from shield_spine import heading, wrapped
from build_surface_swim import animation_keys, local_matrix, read_kf, sample, tracks


def check(rig, filename, meshes):
    body = json.loads((ROOT/'docs/assets'/filename).read_text())
    fk = rig_fk(body['bones'])
    distances = directional_config('distance')
    resume_frames = directional_config('runResumeFrame')
    base = ROOT/'Animations'
    def load(name):
        return read_kf((base/name/'requiem_dodge.kf').read_bytes())
    parsed, view = load(rig), load(rig+'.1st')
    keys, channels = animation_keys(parsed), tracks(parsed)
    assert animation_keys(view) == {k:v for k,v in keys.items() if not k.startswith('requiemdodgesword')}
    assert all(n.startswith(('Bip01 R ','Bip01 L ')) for n in tracks(view))
    rows = {n:[ch[1] for ch in values] for n,values in channels.items()}
    for name,(axis,sign) in AXES.items():
        source = SOURCE/name
        skeleton = json.loads((source/'skeleton.json').read_text())
        motion = np.load(source/'motion.npz')
        right_lead = name in ('forward','backward')
        if right_lead:
            motion = mirrored_motion(motion,skeleton)
        hips, joints = motion['root_positions'], motion['posed_joints']
        names, mapped = skeleton['names'], skeleton['native_bone_map']
        group = 'requiemdodge'+name
        a, b = keys[group+': start'], keys[group+': stop']
        assert abs((b-a)-(len(hips)-1)/skeleton['fps'])<1e-6
        armed = keys['requiemdodgesword'+name+': start']
        for t in np.linspace(a,b,13):
            hand = local_matrix(sample(channels['Bip01 R Hand'],armed+t-a))
            knuckles = np.mean([sample(channels['Bip01 R Finger'+i],armed+t-a)[1] for i in ('1','2')],axis=0)
            assert np.dot(hand[:3,:3]@knuckles,hand[:3,3])>.999*np.linalg.norm(knuckles)*np.linalg.norm(hand[:3,3])
        times = np.linspace(a,b,len(hips))
        world = [fk({n:sample(ch,t)[:2] for n,ch in channels.items()}) for t in times]
        root = np.array([frame['Bip01'][:3,3] for frame in world])
        path = (hips-hips[0])@CHANGE.T
        np.testing.assert_allclose(root[:,axis]/root[-1,axis],path[:,axis]/path[-1,axis],atol=2e-5)
        assert abs(sign*root[-1,axis]-distances[name])<1e-4
        assert np.max(np.abs(root[:,1-axis]))<1e-5
        for seg,end in skeleton['direction_children'].items():
            native = np.array([f[end][:3,3]-f[seg][:3,3] for f in world])
            donor = (joints[:,names.index(mapped[end])]-joints[:,names.index(mapped[seg])]) @ CHANGE.T
            cosine = (native*donor).sum(axis=1)/(np.linalg.norm(native,axis=1)*np.linalg.norm(donor,axis=1))
            if right_lead and seg.endswith(('Thigh','Calf')):
                # Only the fore/aft tuck changes when the feet would overtake.
                spread = [min(w['Bip01 R '+n][1,3]-w['Bip01 L '+n][1,3] for n in ('Toe0','Foot'))
                          for w in world]
                cosine = cosine[np.asarray(spread)>=14.]
            assert cosine.min()>.9999,(group,seg,cosine.min())
        if right_lead:
            dense = np.linspace(a,b,round((b-a)*120)+1)
            for t in dense:
                w = fk({n:sample(ch,t)[:2] for n,ch in channels.items()})
                for part,minimum in [('Foot',8.),('Toe0',8.),('Calf',8.),('Hand',35.)]:
                    assert w['Bip01 R '+part][1,3]-w['Bip01 L '+part][1,3]>minimum,(group,t-a,part)
                assert w['Bip01 R Hand'][1,3]>w['Bip01 R UpperArm'][1,3]+5.
            if meshes:
                check_view_lead(view,meshes,dense)
        if body.get('meshes'):
            floor = row_foot_floor(body,rows,times)
            assert abs(floor[0])<.03 and abs(floor[-1])<.04 and floor.min()>-.03 and floor.max()>5,(name,floor)
            apex = int(floor.argmax())
            first_contact = apex + next(i for i, height in enumerate(floor[apex:]) if height <= .03)
            assert resume_frames[name] == first_contact, (name, resume_frames[name], first_contact)
        print(f'{rig} {name}: {b-a:.3f} s, {abs(root[-1,axis]):.2f} units')



def check_shield(rig, filename):
    folder = ROOT/'Animations'/rig
    stock = 'xbase_animkna' if rig=='xbase_animkna' else 'xbase_anim'
    body = json.loads((ROOT/'docs/assets'/filename).read_text())
    fk = rig_fk(body['bones'])
    idle = {}
    for file,group in [('ground','requiemgroundshieldidle'),('front','requiemshieldfrontidle')]:
        bank = read_kf((folder/f'requiem_shield_{file}.kf').read_bytes())
        stamp = animation_keys(bank)[group+': loop start']
        idle.update({n:sample(c,stamp)[:2] for n,c in tracks(bank).items()})
    rest = fk(idle)
    chest = 'Bip01 Spine2'
    bind = np.array(body['bones'][chest]['world'])[:3,:3]
    def headings(w):
        across = w['Bip01 R UpperArm'][:3,3]-w['Bip01 L UpperArm'][:3,3]
        return heading(w[chest][:3,:3] @ bind.T),np.arctan2(across[1],across[0])
    reference = headings(rest)
    file = 'requiem_dodge_shield_straight.kf'
    bank = read_kf((folder/file).read_bytes())
    keys,ch = animation_keys(bank),tracks(bank)
    ordinary = read_kf((folder.parent/stock/'requiem_dodge.kf').read_bytes())
    ordinary_keys,ordinary_root = animation_keys(ordinary),tracks(ordinary)['Bip01']
    for name in ('forward','backward'):
        group = 'requiemdodgeshield'+name
        start,stop = [keys[group+': '+k] for k in ('start','stop')]
        a,b = [ordinary_keys['requiemdodge'+name+': '+k] for k in ('start','stop')]
        assert abs(stop-start-(b-a))<1e-6
        times = np.linspace(start,stop,round((stop-start)*120)+1)
        min_gap,max_turn = float('inf'),0.
        for t in times:
            w = fk({n:sample(c,t)[:2] for n,c in ch.items()})
            gap = min(w['Bip01 L '+part][1,3]-w['Bip01 R '+part][1,3] for part in ('Foot','Toe0','Calf'))
            turn = max(abs(np.degrees(wrapped(x-y))) for x,y in zip(headings(w),reference))
            assert gap>8 and turn<4,(rig,group,t,gap,turn)
            min_gap,max_turn = min(min_gap,gap),max(max_turn,turn)
            np.testing.assert_allclose(w['Bip01'][:2,3],sample(ordinary_root,a+t-start)[1][:2],atol=.0002)
        if body.get('meshes'):
            rows = {n:[values for _,values in c] for n,c in ch.items()}
            floor = row_foot_floor(body,rows,times[::4])
            peak = int(floor.argmax())
            plant = peak+next(i for i,h in enumerate(floor[peak:]) if h<=.03)
            assert floor.min()>-.03 and floor.max()>5 and plant==directional_config('runResumeFrame')[name]
        print(f'{rig} {name}: minimum left lead {min_gap:.1f} units, maximum stance deviation {max_turn:.1f}°')


def check_bow(rig, filename):
    from build_bow_animation import Clip, SOCKET
    folder = ROOT/'Animations'/rig
    fk = rig_fk(json.loads((ROOT/'docs/assets'/filename).read_text())['bones'])
    steps = read_kf((folder/'requiem_dodge_bow.kf').read_bytes())
    donor = read_kf((folder/'requiem_dodge_shield_straight.kf').read_bytes())
    idle = Clip(read_kf((folder/'requiem_bow.kf').read_bytes()), 'idlebow').pose(0)
    for direction in ('forward', 'backward'):
        step = Clip(steps, 'requiemdodgebow'+direction)
        source = Clip(donor, 'requiemdodgeshield'+direction)
        duration = step.end - step.start
        assert abs(duration - (source.end-source.start)) < .00001
        minimum = float('inf')
        for t in np.linspace(0, duration, round(120*duration)+1):
            pose = step.pose(t)
            world = fk({n:v[:2] for n,v in pose.items()})
            left_lead = min(world['Bip01 L '+part][1,3]-world['Bip01 R '+part][1,3]
                            for part in ('Calf','Foot','Toe0'))
            assert left_lead > 8, (rig,direction,t,left_lead)
            minimum = min(minimum,left_lead)
            support = fk({n:v[:2] for n,v in source.pose(t).items()})
            for side in ('L', 'R'):
                for part in ('Foot','Toe0'):
                    joint = 'Bip01 '+side+' '+part
                    np.testing.assert_allclose(world[joint][:3,3],support[joint][:3,3],atol=.04)
            np.testing.assert_allclose(local_matrix(pose[SOCKET]),local_matrix(idle[SOCKET]),atol=.0002)
        print(f'{rig} {direction}: bow Dodge, minimum left lead {minimum:.1f} units')


def check_view_lead(view, meshes, times):
    stock = read_kf((meshes/'xbase_anim.1st.kf').read_bytes())
    source, channels = tracks(stock), tracks(view)
    idle = animation_keys(stock)['idle1h: start']
    neck = np.eye(4)
    for n in CHAIN[:-1]:
        neck = neck @ local_matrix(sample(source[n],idle))
    for t in times:
        hands = []
        for side in ('L','R'):
            joint = neck
            for part in ('Clavicle','UpperArm','Forearm','Hand'):
                joint = joint @ local_matrix(sample(channels[f'Bip01 {side} {part}'],t))
            hands.append(joint[1,3])
        assert hands[1]>hands[0]+25.,('first-person weapon hand',t,hands)


def segment(channels, start, end):
    """Preserve the bracketing keys so interpolation matches the whole bank."""
    result = {}
    for bone, lanes in channels.items():
        result[bone] = []
        for interpolation, keys in lanes:
            lo = max(0, bisect_left(keys,start,key=lambda row:row[0])-1)
            hi = bisect_right(keys,end,key=lambda row:row[0])+1
            result[bone].append((interpolation,keys[lo:hi]))
    return result


def leg_headings(world):
    def position(name):
        return world['Bip01 '+name][:3,3]
    axes = []
    hips = position('R Thigh')-position('L Thigh')
    axes.append((hips[0],hips[1]))
    for side in ('L','R'):
        hip,knee,ankle,toe = [position(side+' '+n) for n in ('Thigh','Calf','Foot','Toe0')]
        bend = knee-hip-(ankle-hip)*((knee[2]-hip[2])/(ankle[2]-hip[2]))
        axes.extend([bend[:2],(toe-ankle)[:2]])
    return np.degrees(np.arctan2(*np.array(axes).T))


def check_strafe(rig, filename, meshes):
    body = json.loads((ROOT/'docs/assets'/filename).read_text())
    fk = rig_fk(body['bones'])
    folder = ROOT/'Animations'/rig
    fitted = read_kf((folder/'requiem_dodge_strafe.kf').read_bytes())
    labels, channels = animation_keys(fitted), tracks(fitted)
    sources = [('carry',folder/'requiem_ground_carry.kf')]
    if meshes:
        sources.append(('native',meshes/(rig+'.kf')))
    distance = directional_config('distance')
    def world(ch,time):
        return fk({n:sample(track,time)[:2] for n,track in ch.items()})
    for family,path in sources:
        bank = read_kf(path.read_bytes())
        times, outgoing = animation_keys(bank), tracks(bank)
        for direction in ('left','right'):
            prefix = 'requiemdodgestep'+family+direction+': '
            group = 'run'+direction+'1h' if family=='native' else 'requiemgroundrun'+direction
            start,loop,end = [times[group+': '+k] for k in ('start','loop start','loop stop')]
            refs = [(f'entry{i:02d}',start+(loop-start)*i/ENTRY_INTERVALS) for i in range(ENTRY_INTERVALS)]
            refs += [(f'phase{i:02d}',loop+(end-loop)*i/PHASES) for i in range(PHASES)]
            if family=='carry':
                refs.append(('stance',times['requiemgroundidle: start']))
            _,_,walking = cycle(bank,group.replace('run','walk'))
            _,_,running = cycle(bank,group)
            for i in range(PHASES):
                support = foot_phase(i/PHASES,walking,running)
                take = int(np.floor(support*PHASES+.5))%PHASES
                for edge in ('','end'):
                    assert labels[prefix+f'{edge}walkphase{i:02d}']==labels[prefix+f'{edge}phase{take:02d}']
            max_drift = 0.
            for label,stamp in refs:
                reference = world({n:outgoing[n] for n in channels},stamp)
                heading = leg_headings(reference)
                if label.startswith('phase'):
                    period = end-loop
                    for half in (-.5,.5):
                        edge = loop+(stamp-loop+half*period/PHASES)%period
                        nearest = world({n:outgoing[n] for n in channels},edge)
                        phase_error = np.abs((leg_headings(nearest)-heading+180)%360-180)
                        assert phase_error.max()<3.5,(rig,family,direction,label,phase_error)
                a,b = labels[prefix+label],labels[prefix+'end'+label]
                assert abs(b-a-29/30)<.00005
                keys = segment(channels,a,b)
                takeoff = world(keys,a)
                for n in channels:
                    np.testing.assert_allclose(takeoff[n][:3,:3],reference[n][:3,:3],atol=.0001)
                    np.testing.assert_allclose(takeoff[n][:3,3]-takeoff['Bip01'][:3,3],
                                               reference[n][:3,3]-reference['Bip01'][:3,3],atol=.002)
                for t in np.linspace(a,b,2*round((b-a)*60)+1):
                    pose = world(keys,t)
                    drift = np.abs((leg_headings(pose)-heading+180)%360-180)
                    max_drift = max(max_drift,drift.max())
                    assert drift.max()<5.,(rig,family,direction,label,t-a,drift)
                    if family=='carry':
                        assert pose['Bip01 R Foot'][1,3]>pose['Bip01 L Foot'][1,3]
                travel = pose['Bip01'][:2,3]-takeoff['Bip01'][:2,3]
                np.testing.assert_allclose(travel, [distance[direction]*AXES[direction][1],0],atol=.002)
            print(f'{rig} {family} {direction}: {len(refs)} entries, max heading drift {max_drift:.2f}°')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path,nargs='?',help='stock KFs for the native armed runs')
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--bow',action='store_true',help='check straight bow steps')
    mode.add_argument('--shield',action='store_true',help='check straight sword-and-shield steps')
    args = parser.parse_args()
    if args.shield or args.bow:
        for rig,filename in SHIELD_BODIES.items():
            (check_bow if args.bow else check_shield)(rig,filename)
        raise SystemExit(0)
    for rig, filename in BODIES.items():
        check(rig, filename, args.meshes)
        check_strafe(rig, filename, args.meshes)
