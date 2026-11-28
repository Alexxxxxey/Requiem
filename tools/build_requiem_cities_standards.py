"""Draw the Cities guild pennants. The architecture itself uses native textures."""
from pathlib import Path
import argparse
import io
import math
import struct

import numpy as np
from PIL import Image, ImageDraw

TEXTURES=('fighters_standard.dds','mages_standard.dds')


def standard(fighters):
    w,h=256,512
    rng=np.random.default_rng(264 if fighters else 319)
    y,x=np.mgrid[:h,:w]
    # Irregular warp, alternating weft and slightly sun-faded dyed linen.
    base=(94,39,33) if fighters else (41,53,79)
    grain=rng.normal(0,2.5,(h,w)) + rng.normal(0,2,(1,w)) + rng.normal(0,2,(h,1))
    weave=2.3*np.cos(math.pi*x)+2.1*np.cos(math.pi*y)+1.5*np.cos((x+y)*math.pi/2)
    wear=3*np.sin(x/19+y/84)+2*np.cos(y/41)
    dye=np.asarray(base)[None,None,:]+(grain+weave+wear)[:,:,None]
    mask=Image.new('L',(w*3,h*3))
    draw=ImageDraw.Draw(mask)
    def line(points,width=2,value=215):
        draw.line([(round(3*a),round(3*b)) for a,b in points],fill=value,width=round(width*3),joint='curve')
    def polygon(points,value=215):
        draw.polygon([(round(3*a),round(3*b)) for a,b in points],fill=value)
    def diamond(cx,cy,r):
        polygon([(cx,cy-r),(cx+r*.65,cy),(cx,cy+r),(cx-r*.65,cy)])
    for edge in (9,17):
        line([(edge,13),(edge,h-30),(128,h-13),(w-edge,h-30),(w-edge,13)],2 if edge==9 else 1)
    for y0 in range(41,475,22):
        for xx in (13,243):
            line([(xx-1,y0+3),(xx+1,y0)],1,154)
    line([(24,30),(232,30)],1.4)
    if fighters:
        # Two curved, double-edged guild blades with forged guards and pommels.
        for mirror in (False,True):
            def side(points):
                return [(256-a if mirror else a,b) for a,b in points]
            polygon(side([(47,119),(68,137),(176,274),(168,280),(61,151)]))
            line(side([(57,139),(160,265)]),1.8,50)
            line(side([(156,285),(163,282),(180,266),(186,259)]),5)
            line(side([(173,276),(194,302)]),7)
            for k in (3,9,15):
                line(side([(173+k*.7,280+k),(180+k*.7,277+k)]),1.5,60)
            diamond(62 if mirror else 194,305,7)
        line([(72,127),(86,153),(112,174),(128,181),(144,174),(170,153),(184,127)],4)
        diamond(128,134,10)
    else:
        # A lid, iris and three hanging stars embroider the Mages Guild eye.
        for sign,depth in ((-1,34),(1,29)):
            pts=[(45+i*166/64,202+sign*depth*math.sin(math.pi*i/64)) for i in range(65)]
            line(pts,5)
        draw.ellipse((3*106,3*179,3*150,3*224),outline=220,width=10)
        polygon([(128,183),(134,201),(128,222),(122,201)])
        for xx,drop in ((91,21),(128,39),(165,21)):
            line([(xx,233),(xx,233+drop)],2)
            diamond(xx,240+drop,5)
        diamond(128,141,8)
    for cy,r in ((379,4),(398,7),(421,3)):
        diamond(128,cy,r)
    matte=np.asarray(mask.resize((w,h),Image.Resampling.LANCZOS),float)/255
    thread=np.array((198,161,100) if fighters else (184,175,137))[None,None,:]+(grain+weave)[:,:,None]*1.7
    rgb=dye*(1-matte[:,:,None])+thread*matte[:,:,None]
    return Image.fromarray(np.clip(rgb,0,255).astype('uint8'))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,default=Path(__file__).resolve().parents[1]/'optional/requiem_cities/textures/rqcity')
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    for i,name in enumerate(TEXTURES):
        image=standard(i==0)
        levels=[]
        while True:
            packed=io.BytesIO()
            image.save(packed,format='DDS',pixel_format='DXT1')
            data=packed.getvalue()
            if not levels:
                header=bytearray(data[:128])
            levels.append(data[128:])
            if image.size==(1,1):
                break
            image=image.resize(tuple(max(1,n//2) for n in image.size),Image.Resampling.LANCZOS)
        struct.pack_into('<I',header,8,struct.unpack_from('<I',header,8)[0]|0x20000)
        struct.pack_into('<I',header,28,len(levels))
        struct.pack_into('<I',header,108,0x401008)
        (args.output/name).write_bytes(header+b''.join(levels))


if __name__=='__main__':
    main()
