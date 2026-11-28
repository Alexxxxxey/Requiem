"""Author floor-cushion sit/idle/rise through the common contact IK builder."""
import argparse
import hashlib
from pathlib import Path
from build_bed_animation import SOURCES,build
from build_chair_animation import lap_arms

# Lower onto a supporting hand, tuck one leg, then bring in the other.
# Rising is deliberately not reversed entry: brace, uncross/plant each foot,
# bring the weight over those feet, then extend the legs and torso.
TIMES=[(0,'stand'),(.55,'hinge'),(1.15,'crouch'),(1.5,'stepPad'),(1.95,'support'),
       (2.55,'seat'),(3.1,'fold'),(3.7,'rest'),(4.9,'breathe'),(6.1,'rest'),
       (6.55,'brace'),(7.15,'clearRight'),(7.6,'plantRight'),
       (8.2,'clearLeft'),(8.55,'plantLeft'),(9.1,'weight'),(9.75,'push'),(10.15,'collect'),(10.65,'stand')]
KEYS=[(0,'start'),(3.7,'loop start'),(6.1,'loop stop'),(10.65,'stop')]
BLEND='''blending_rules:
  - from: "*"
    to: "requiemcushion*"
    easing: linear
    duration: 0
  - from: "requiemstridechairfront*"
    to: "requiemcushion*"
    easing: sineInOut
    duration: 0.18
'''

def poses(height,ankle_height):
    floor=ankle_height-height
    feet=((-6,27,floor),(11,31,floor))
    rising=(feet[0],(11,18,floor))
    crossed=((9,-15,6),(-9,-13,18))
    brace=((-23,-5,12),(23,-5,12))
    # +Y faces the approach. The physical root is36 in front of the pad;
    # -36 hipY therefore seats the body at the measured pad centre.
    definitions={
        'stand':((0,28,76-height),0,0,None,None,0,0),
        'hinge':((0,23,62-height),0,-22,feet,((-17,27,39-height),(18,30,40-height)),.35,.1),
        'crouch':((0,7,42-height*.45),0,-28,feet,((-23,1,18),(23,10,24-height*.25)),.65,.3),
        'stepPad':((-2,0,34-height*.2),0,-40,((-15,15,14),feet[1]),((-24,2,23),(23,10,25)),1,.5),
        'support':((-2,-17,18),0,-50,((-13,0,11),feet[1]),brace,1,.8),
        'seat':((-2,-30,18),0,-40,(crossed[0],(16,15,14)),brace,1,2.5),
        'fold':((-1,-36,18),0,-34,(crossed[0],(19,-1,23)),brace,1,4),
        'rest':((0,-36,18),0,2,crossed,((-24,-21,25),(24,-21,25)),1,4),
        'breathe':((0,-36,18),0,1,crossed,((-24,-21,25),(24,-21,25)),1,4),
        'brace':((0,-35,18),0,-44,crossed,brace,1,4),
        'clearRight':((-2,-33,18),0,-44,(crossed[0],(16,18,14)),brace,1,2.5),
        'plantRight':((-2,-23,20-height*.1),0,-46,(crossed[0],rising[1]),brace,1,1.8),
        'clearLeft':((1,-15,23-height*.1),0,-50,((-13,16,14),rising[1]),brace,1,.7),
        'plantLeft':((1,-9,26-height*.2),0,-58,rising,brace,1,.25),
        'weight':((0,6,39-height*.25),0,-40,rising,((-20,11,22-height*.1),(20,14,23-height*.1)),.8,.15),
        'push':((0,21,60-height),0,-22,rising,((-17,26,40-height),(18,30,41-height)),.35,.05),
        'collect':((0,27,69-height),0,-8,(feet[0],(11,26,floor+5)),((-16,28,58-height),(17,31,59-height)),.1,.02),
    }
    # Leaning to press on the pad must not roll the knee bend planes down
    # through it. Keep the leg poles in the pad's frame, independently of hips.
    return {name:(*pose,0)for name,pose in definitions.items()}


def clips(ankle_height, pose_targets=poses, prefix='requiemcushion'):
    for height in range(0,41,5):
        definitions=pose_targets(height,ankle_height)
        for correction in range(-80,81,5):
            yield prefix+str(height),definitions,False,correction

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('meshes',type=Path)
    parser.add_argument('--check',action='store_true')
    parser.add_argument('--pose',choices=('pose2','pose3','idle','dress','sidefold'),default='pose2')
    parser.add_argument('--output-root',type=Path)
    args=parser.parse_args()
    from fit_cushion_pose import CushionPose
    rigs=('xbase_anim',) if args.pose=='sidefold' else ('xbase_anim','xbase_animkna')
    for rig in rigs:
        source=(args.meshes/(rig+'.kf')).read_bytes()
        assert hashlib.sha256(source).hexdigest()==SOURCES[rig+'.kf']
        if args.pose == 'sidefold':
            from fit_sidefold_cushion import SideFoldCushionPose
            captured = SideFoldCushionPose()
            groups = [(group, {'stand': poses(height,7)['stand']}, False, offset)
                      for group,height in captured.heights.items() for offset in range(-80,81,5)]
            keys = captured.keys
            timeline = [(0,'stand'),(keys[-1][0],'stand')]
            filename, blending = 'requiem_cushion_sidefold.kf', None
        elif args.pose == 'dress':
            import fit_long_dress_cushion as dress
            captured = dress.LongDressCushionPose(rig)
            groups = clips(captured.ankle_height, captured.targets, 'requiemcushiondress')
            timeline, keys = dress.TIMELINE, KEYS
            filename = 'requiem_cushion_dress.kf'
            blending = BLEND.replace('requiemcushion*', 'requiemcushiondress*')
        else:
            captured=CushionPose(args.pose,rig,source)
            extra=captured.loop_seconds-2.4
            timeline=[(t+(extra if t>=6.1 else extra/2 if name=='breathe' else 0),name) for t,name in TIMES]
            keys=[(t+(extra if t>=6.1 else 0),name) for t,name in KEYS]
            groups = clips(captured.ankle_height)
            filename, blending = 'requiem_cushion.kf', BLEND
        path=(args.output_root or Path(__file__).resolve().parents[1]/'Animations')/rig/filename
        data=build(source,groups,timeline,keys,lap_arms,captured.fit_cycle)
        if args.check:
            assert path.read_bytes()==data,path
            if blending is not None:
                assert path.with_suffix('.yaml').read_text()==blending,path
        else:
            path.parent.mkdir(parents=True,exist_ok=True)
            path.write_bytes(data)
            if blending is not None:
                path.with_suffix('.yaml').write_text(blending)
        print(rig,len(data),'bytes')
