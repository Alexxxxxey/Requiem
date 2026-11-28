"""Independent native-parent FK checks for armed left casts (original meshes required)."""
from pathlib import Path
import argparse,math,struct
from build_bed_animation import read_kf,tracks,animation_keys,boundary_value,add,sub,mul,turn,dot
from build_casting_animation import RIGS,FAMILIES,STYLES,STANCE_VARIANTS,node_transform_offset,length


def original_frame(base,overlay,group,camera):
    bones,keys=base;extra,extra_keys=overlay
    def sample(name):
        own=name in extra and group+': start' in extra_keys
        source,clock=(extra,extra_keys)if own else(bones,keys)
        rotation,position,_=source[name];time=clock[group+': start']
        return boundary_value(position,time,None),boundary_value(rotation,time,None)
    q=(1,0,0,0)
    for name in ('Bip01','Bip01 Pelvis','Bip01 Spine','Bip01 Spine1','Bip01 Spine2','Bip01 Neck'):
        _,rotation=sample(name);q=mul(q,rotation)
    head,rotation=sample('Bip01 Head')
    eye=add(head,turn(rotation,camera))if camera is not None else(0,0,0)
    return q,eye


def palm(bones,time,parent):
    p,q=(0,0,0),(1,0,0,0)
    for part in ('Clavicle','UpperArm','Forearm','Hand'):
        rotation,position,_=bones['Bip01 L '+part]
        p=add(p,turn(q,position[1][0][1]));q=mul(q,boundary_value(rotation,time,None))
    native,eye=parent
    return turn(native,sub(p,eye)),mul(native,q)


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('meshes',type=Path);args=parser.parse_args()
    output=Path(__file__).resolve().parents[1]/'Animations'
    for rig,filename in RIGS.items():
        raw=read_kf((args.meshes/filename).read_bytes());base=tracks(raw),animation_keys(raw)
        name='xbase_animkna.1st.kf'if rig=='xbase_animkna.1st'else'xbase_anim_female.kf'if rig=='xbase_anim_female'else None
        overlay_raw=read_kf((args.meshes/name).read_bytes())if name else None
        overlay=(tracks(overlay_raw),animation_keys(overlay_raw))if overlay_raw else({}, {})
        camera=None
        if rig.endswith('.1st'):
            beast=rig=='xbase_animkna.1st';data=(args.meshes/('xbase_animkna.1st.nif'if beast else'xbase_anim.1st.nif')).read_bytes()
            camera=struct.unpack_from('<3f',data,node_transform_offset(data,'Head'if beast else'Camera'))
        native=original_frame(base,overlay,'idlespell',camera)
        raw=read_kf((output/rig/'requiem_casting.kf').read_bytes());bones,keys=tracks(raw),animation_keys(raw)
        errors=[];old_errors=[];angles=[]
        for variant,stance in STANCE_VARIANTS.items():
            armed=original_frame(base,overlay,stance,camera)
            for style in STYLES:
                for family in FAMILIES:
                    group='requiemcast'+family+('channel'if style=='channel'else'')
                    normal,corrected=(keys[group+v+': start']for v in('left',variant))
                    for t in (0,.22,.65,.92,1.3,1.6):
                        expected,eq=palm(bones,normal+t,native);actual,aq=palm(bones,corrected+t,armed)
                        previous,_=palm(bones,normal+t,armed)
                        errors.append((length(sub(actual,expected)),variant,family,style,t))
                        old_errors.append(length(sub(previous,expected)))
                        cosine=abs(dot(eq,aq))/math.sqrt(dot(eq,eq)*dot(aq,aq))
                        angles.append((math.degrees(2*math.acos(min(1,cosine))),variant,family,style,t))
        first=rig.endswith('.1st')
        assert max(errors)[0] < (.001 if first else 1.0),(rig,'stance hand mismatch',max(errors))
        assert max(angles)[0] < (1 if first else 12),(rig,'stance palm mismatch',max(angles))
        assert max(old_errors)>5,(rig,'regression fixture no longer exposes parent drift')
        print('PASS:',rig,'max position error',max(errors),'max angle error',max(angles),'uncorrected',round(max(old_errors),3),flush=True)
        held_errors=[]
        for variant,stance in STANCE_VARIANTS.items():
            armed=original_frame(base,overlay,stance,camera)
            for style in STYLES:
                for family in FAMILIES:
                    group='requiemcast_hold_'+family+('channel'if style=='channel'else'')
                    normal,corrected=(keys[group+v+': start']for v in('left',variant))
                    for t in(0,.7,1.4,2.1,2.8):
                        expected,_=palm(bones,normal+t,native);actual,_=palm(bones,corrected+t,armed)
                        held_errors.append((length(sub(actual,expected)),variant,family,style,t))
        assert max(held_errors)[0] < (.25 if first else 1.5),(rig,'held stance drift',max(held_errors))
        print('PASS:',rig,'held stance max position error',max(held_errors),flush=True)



if __name__=='__main__':main()
