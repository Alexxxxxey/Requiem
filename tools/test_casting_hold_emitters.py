"""Independently compare lazily packed held-palm emission with actual KF FK."""
from pathlib import Path
import argparse,json,math,shutil,subprocess,tempfile
from build_bed_animation import read_kf,tracks,animation_keys,boundary_value,add,sub,mul,turn
from build_casting_animation import RIGS,FINGER_HOLD_STEPS,unit,length
from check_project import library_runner


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--previous',type=Path,help='Optional pre-change emitter file: require base frames unchanged')
    args=parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='requiem-hold-emitter-')as directory:
        root=Path(directory);output=root/'frames.json';script=root/'export.lua'
        previous=f"out.previous=dofile({str(args.previous)!r})"if args.previous else ''
        script.write_text('''local rigs=require('scripts.Requiem.casting_emitters')
local codec=require('scripts.Requiem.casting_curve_codec')
local out={rigs=rigs,muzzle=require('scripts.Requiem.balance_config').magicCasting.projectiles.muzzle}
for _,rig in pairs(rigs)do
 for _,hold in pairs(rig.holds)do
  for _,side in ipairs({'Left','Right'})do
   local series=hold[side]
   if series then
    assert(not series.frames,'generated hold frames decoded eagerly')
    local decoded=codec.palmFrames(series)
    assert(#decoded==series.count and codec.palmFrames(series)==decoded)
    hold[side]=decoded
   end
  end
 end
end
'''+previous+'''
local function json(value)
 if type(value)=='number'then return string.format('%.17g',value)end
 if type(value)=='boolean'then return tostring(value)end
 if type(value)=='string'then return string.format('%q',value)end
 assert(type(value)=='table')
 local rows={}
 if #value>0 then for _,item in ipairs(value)do rows[#rows+1]=json(item)end;return '['..table.concat(rows,',')..']'end
 for key,item in pairs(value)do rows[#rows+1]=string.format('%q',key)..':'..json(item)end
 return '{'..table.concat(rows,',')..'}'
end
local f=assert(io.open('''+repr(str(output))+''','wb'));f:write(json(out));f:close()
''')
        cli=shutil.which('luajit')
        if cli:subprocess.run([cli,str(script)],check=True,capture_output=True)
        else:library_runner()(str(script),True)
        data=json.loads(output.read_text())
    far,normal=data['muzzle']['palmForward'],data['muzzle']['palmNormal']
    maximum=0;samples=0
    for rig in RIGS:
        block=read_kf((Path('Animations')/rig/'requiem_casting.kf').read_bytes())
        bones,keys=tracks(block),animation_keys(block);meta=data['rigs'][rig]
        if args.previous:
            for field in('anchor','referenceNeck','cameraLocal','groups'):
                assert meta[field]==data['previous'][rig][field],(rig,field,'base emission changed')
        assert len(meta['holds'])==80
        p0,q0=meta['referenceNeck'];q0=unit(q0)
        def point(frame):
            return tuple(frame[0][i]+frame[1][i]*far+frame[2][i]*normal for i in range(3))
        for group,hold in meta['holds'].items():
            start,stop=(keys[group+': '+key]for key in('start','stop'))
            loop={name:((rotation[0],[row for row in rotation[1]if start<=row[0]<=stop]),position)
                  for name,(rotation,position,_)in bones.items()
                  if name.endswith((' Clavicle',' UpperArm',' Forearm',' Hand'))}
            times=sorted({t for rotation,_ in loop.values()for t,_,_ in rotation[1]})
            for side,key in(('L','Left'),('R','Right')):
                if key not in hold:continue
                series=hold[key];assert len(series)==FINGER_HOLD_STEPS+1
                for time in times:
                    p,q=p0,q0
                    for bone in('Clavicle','UpperArm','Forearm','Hand'):
                        rotation,position=loop['Bip01 '+side+' '+bone]
                        p=add(p,turn(q,position[1][0][1]));q=unit(mul(q,unit(boundary_value(rotation,time,None))))
                    actual=add(p,add(tuple(v*far for v in turn(q,(1,0,0))),tuple(v*normal for v in turn(q,(0,1,0)))))
                    frame=max(0,min(len(series)-1,(time-start)/hold['step']))
                    index=min(len(series)-2,math.floor(frame));weight=frame-index
                    a,b=point(series[index]),point(series[index+1])
                    expected=tuple(x*(1-weight)+y*weight for x,y in zip(a,b))
                    error=length(sub(actual,expected));maximum=max(maximum,error);samples+=1
                    assert error<.003,(rig,group,side,time-start,'held socket missed actual palm',error)
        print('PASS packed/lazy held emitters vs independent KF FK:',rig,flush=True)
    print('PASS:',samples,'held palm samples; max socket error',round(maximum,6),'world units')


if __name__=='__main__':main()
