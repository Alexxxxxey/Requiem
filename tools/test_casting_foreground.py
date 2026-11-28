"""Check first-person core visibility assets without a game or image libraries."""
from pathlib import Path
import struct,hashlib
from build_casting_foreground import decode_bc2,coverage,dds,model,config,SOURCES,ROOT
from build_offhand_throw_animation import HEADER,node_transform_offset
# A known BC2 block: white/black endpoints; independent explicit alpha nibbles.
header=bytearray(128);header[:4]=b'DDS ';struct.pack_into('<II',header,12,4,4);header[84:88]=b'DXT3'
indices=sum((i%4)<<(2*i)for i in range(16));alpha=sum(i<<(4*i)for i in range(16))
w,h,p=decode_bc2(header+struct.pack('<QHHI',alpha,65535,0,indices))
assert(w,h)==(4,4)and p[0]==(255,255,255,0)and p[1]==(0,0,0,17)
assert p[2]==(170,170,170,34)and p[3]==(85,85,85,51)
assert coverage([(0,0,0,255),(255,128,0,255),(128,64,0,128)])==[(0,0,0,0),(255,128,0,255),(128,64,0,64)]
hand,center,forward,normal,depth,radius,cutoff,period,breath=config()
for name in SOURCES:
 data=(ROOT/'textures/requiem/casting'/name).read_bytes();height,width=struct.unpack_from('<II',data,12)
 assert data[:4]==b'DDS 'and data[84:88]==bytes(4)
 pixels=[struct.unpack_from('<BBBB',data,128+i*4)for i in range(width*height)]
 assert any(a>cutoff for b,g,r,a in pixels),name
 assert any(a==0 for b,g,r,a in pixels),name
 assert all(a<=max(r,g,b)for b,g,r,a in pixels),name
 assert all(a==0 for b,g,r,a in pixels if not(r or g or b)),'black quad can hide fingers'
hand,center,forward,normal,depth,radius,cutoff,period,breath=config()
for name,position in((hand,(forward,normal,0)),(center,(0,0,0))):
 data=(ROOT/name).read_bytes();assert data==model(position,depth,radius,cutoff,period,breath)
 assert struct.unpack_from('<I',data,len(HEADER))[0]==11
 assert struct.unpack_from('<3f',data,node_transform_offset(data,'RequiemCoreFacing'))==position
 assert struct.unpack_from('<3f',data,node_transform_offset(data,'RequiemCoreQuad'))==(0,0,depth)
 # Alpha-tested depth writes: transparent/black corners cannot cover fingers.
 def flags(name):
  marker=struct.pack('<I',len(name))+name.encode();at=data.index(marker)+len(marker)+8
  return struct.unpack_from('<H',data,at)[0]
 assert flags('RequiemCoreCoverage')==4621 and flags('RequiemCoreDepth')==3
 assert b'Bip01'not in data and b'Weapon Bone'not in data
print('PASS BC2 colours/alpha,35 no-black-depth texture masks, core geometry/depth, shared colour override and reproducible assets')
