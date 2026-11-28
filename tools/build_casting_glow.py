"""Place owned casting glows at the palm; vanilla BSA and other mods stay read-only."""
from pathlib import Path
import argparse,hashlib,struct,tempfile,shutil,subprocess
from build_offhand_throw_animation import node_transform_offset
from check_project import library_runner

SOURCE_SHA256='e5ac5a648c3d483b751a165a188ad2129bf488f1ac114ec68235dbe59c84e35e'
NODES=('SuperSpray01 Emitter','SuperSpray02 Emitter','SuperSpray01','SuperSpray02')


def settings():
    with tempfile.TemporaryDirectory(prefix='requiem-cast-glow-')as name:
        root=Path(name);script=root/'config.lua';out=root/'config.txt'
        script.write_text("local c=require('scripts.Requiem.balance_config').magicCasting.handParticles\n"
            +"local f=assert(io.open("+repr(str(out))+",'w'));f:write(c.handModel,'\\n',c.centerModel,'\\n',c.palmForward,' ',c.palmNormal,'\\n',c.centerBone,'\\n',c.gatherFraction);f:close()\n")
        executable=shutil.which('luajit')
        if executable:subprocess.run([executable,str(script)],check=True)
        else:library_runner()(str(script),True)
        hand,center,position,bone,gather=out.read_text().splitlines()
        forward,normal=map(float,position.split());return hand,center,(forward,normal,0),bone,float(gather)


def build(source,position):
    assert hashlib.sha256(source).hexdigest()==SOURCE_SHA256,'Expected vanilla meshes/e/hand01.nif'
    data=bytearray(source)
    for name in NODES:
        offset=node_transform_offset(source,name)
        original=struct.unpack_from('<3f',source,offset)
        assert all(abs(a-b)<.00001 for a,b in zip(original,(7.348466873,.641700029,2.020617723)))
        struct.pack_into('<3f',data,offset,*position)
    return bytes(data)


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('source',type=Path);parser.add_argument('--check',action='store_true');args=parser.parse_args()
    source=args.source.read_bytes();hand,center,position,_,_=settings();root=Path(__file__).resolve().parents[1]
    for name,point in((hand,position),(center,(0,0,0))):
        output=root/name;data=build(source,point)
        if args.check:assert output.read_bytes()==data,name
        else:output.parent.mkdir(parents=True,exist_ok=True);output.write_bytes(data)
        print('PASS owned glow asset:',name,point)


if __name__=='__main__':main()
