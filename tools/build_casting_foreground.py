"""Build an alpha-safe first-person casting core; native particle trails stay intact.

Read-only inputs are pinned vanilla DDS files extracted from Morrowind.bsa.
No external mod or engine resource is patched. Output is Requiem-owned.
"""
from pathlib import Path
import argparse,hashlib,json,math,struct,tempfile
from build_light_wisp import block,string,named,refs
from build_offhand_throw_animation import HEADER
from check_project import library_runner
ROOT=Path(__file__).resolve().parents[1]
SOURCES=json.loads((ROOT/'tools/casting_foreground_sources.json').read_text())


def config():
    with tempfile.TemporaryDirectory(prefix='requiem-core-config-')as tmp:
        path=Path(tmp);script=path/'read.lua';out=path/'values'
        script.write_text("local p=require('scripts.Requiem.balance_config').magicCasting.handParticles;local c=p.foreground\n"
            +"local f=assert(io.open("+repr(str(out))+",'w'));f:write(c.handModel,'\\n',c.centerModel,'\\n',"
            +"p.palmForward,' ',p.palmNormal,' ',c.depth,' ',c.radius,' ',c.alphaCutoff,' ',c.period,' ',c.breathScale);f:close()")
        library_runner()(str(script),True)
        hand,center,values=out.read_text().splitlines();v=list(map(float,values.split()))
        return hand,center,*v


def decode_bc2(data):
    """Standard BC2/DXT3 base level: explicit4-bit alpha and four RGB565 colours."""
    assert data[:4]==b'DDS 'and data[84:88]==b'DXT3'
    height,width=struct.unpack_from('<II',data,12);pixels=[None]*(width*height)
    at=128
    def rgb565(value):return (((value>>11)&31)*255//31,((value>>5)&63)*255//63,(value&31)*255//31)
    for by in range(0,height,4):
        for bx in range(0,width,4):
            alpha,c0,c1,indices=struct.unpack_from('<QHHI',data,at);at+=16
            a,b=rgb565(c0),rgb565(c1)
            colours=[a,b,tuple((2*x+y)//3 for x,y in zip(a,b)),tuple((x+2*y)//3 for x,y in zip(a,b))]
            for i in range(16):
                x,y=bx+i%4,by+i//4
                if x<width and y<height:pixels[y*width+x]=(*colours[(indices>>(2*i))&3],((alpha>>(4*i))&15)*17)
    return width,height,pixels


def coverage(pixels):
    # Additive RGB black can carry opaque alpha. Such texels must not write
    # depth over the first-person fingers. Preserve colour and gate by light.
    return [(r,g,b,max(r,g,b)*a//255)for r,g,b,a in pixels]


def dds(width,height,pixels):
    levels=int(math.log2(max(width,height)))+1
    header=[124,0x2100F,height,width,width*4,0,levels,*([0]*11),
        32,0x41,0,32,0xff0000,0xff00,0xff,0xff000000,0x401008,0,0,0,0]
    out=bytearray(b'DDS '+struct.pack('<31I',*header))
    for _ in range(levels):
        out.extend(bytes(value for r,g,b,a in pixels for value in(b,g,r,a)))
        nw,nh=max(1,width//2),max(1,height//2);next_pixels=[]
        for y in range(nh):
            for x in range(nw):
                samples=[pixels[min(height-1,2*y+dy)*width+min(width-1,2*x+dx)]for dy in(0,1)for dx in(0,1)]
                total=sum(p[3]for p in samples)
                colour=tuple(sum(p[c]*p[3]for p in samples)//total if total else 0 for c in range(3))
                next_pixels.append((*colour,total//4))
        width,height,pixels=nw,nh,next_pixels
    return bytes(out)


def model(position,depth,radius,cutoff,period,breath):
    def obj(name,p=(0,0,0),properties=(),controller=-1):
        return string(name)+struct.pack('<iiH16f',-1,controller,12,*p,1,0,0,0,1,0,0,0,1,1,0,0,0)+refs(properties)+struct.pack('<I',0)
    vertices=[(-radius,-radius,0),(radius,-radius,0),(radius,radius,0),(-radius,radius,0)]
    geo=struct.pack('<HI',4,1)+b''.join(struct.pack('<3f',*p)for p in vertices)
    geo+=struct.pack('<I',1)+struct.pack('<3f',0,0,1)*4
    geo+=struct.pack('<4fIHI',0,0,0,math.sqrt(2)*radius,0,1,1)+struct.pack('<8f',0,1,1,1,1,0,0,0)
    geo+=struct.pack('<HI6HH',2,6,0,1,2,0,2,3,0)
    records=[
        block('NiNode',obj('RequiemCastingCore',properties=(1,))+refs((2,))+refs(())),
        block('NiTexturingProperty',named('RequiemCoreTexture')+struct.pack('<HIIIiIII6x',0,2,7,1,8,0,2,0)+struct.pack('<6I',*([0]*6))),
        block('NiBillboardNode',obj('RequiemCoreFacing',position,controller=9)+refs((3,))+refs(())),
        block('NiTriShape',obj('RequiemCoreQuad',(0,0,depth),(1,5,6,7))+struct.pack('<ii',4,-1)),
        block('NiTriShapeData',geo),
        block('NiAlphaProperty',named('RequiemCoreCoverage')+struct.pack('<HB',4621,int(cutoff))),
        block('NiZBufferProperty',named('RequiemCoreDepth')+struct.pack('<H',3)),
        block('NiMaterialProperty',named('RequiemCoreLight')+struct.pack('<H14f',0,*([0]*9),1,1,1,0,1)),
        block('NiSourceTexture',named('RequiemCorePlaceholder')+struct.pack('<B',1)+string('textures/requiem/casting/vfx_default.dds')+struct.pack('<IIIB',6,2,3,1)),
        block('NiKeyframeController',struct.pack('<iHffffii',-1,12,1,0,0,period,2,10)),
        block('NiKeyframeData',struct.pack('<IIII',0,0,3,1)+b''.join(struct.pack('<ff',t,s)for t,s in((0,1),(period/2,1+breath),(period,1))))]
    return HEADER+struct.pack('<I',len(records))+b''.join(records)+refs((0,))


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('textures',type=Path);parser.add_argument('--check',action='store_true');args=parser.parse_args()
    hand,center,forward,normal,depth,radius,cutoff,period,breath=config()
    def output(name,data):
        p=ROOT/name
        if args.check:assert p.read_bytes()==data,p
        else:p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
    mapping={}
    for name,digest in SOURCES.items():
        raw=(args.textures/name).read_bytes();assert hashlib.sha256(raw).hexdigest()==digest,name
        width,height,pixels=decode_bc2(raw);target='textures/requiem/casting/'+name
        output(target,dds(width,height,coverage(pixels)));mapping[Path(name).stem]=target
    output(hand,model((forward,normal,0),depth,radius,cutoff,period,breath))
    output(center,model((0,0,0),depth,radius,cutoff,period,breath))
    output('scripts/Requiem/casting_core_textures.lua',('-- GENERATED by tools/build_casting_foreground.py; alpha-safe native casting colours.\nreturn {\n'
        +''.join("    ['"+key+"']='"+value+"',\n"for key,value in sorted(mapping.items()))+'}\n').encode())
    print('PASS reproducible foreground cores and',len(mapping),'alpha-safe native textures')


if __name__=='__main__':main()
