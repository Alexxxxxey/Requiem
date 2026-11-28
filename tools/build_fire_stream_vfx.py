"""Build isolated experimental stream VFX from vanilla magic_target_dst.nif.
Source layout: NIF4.0.0.2; validated against OpenMW NiParticleSystemController reader.
No block insertion/removal, texture replacement or collision changes.
"""
import hashlib
import struct
import sys
from pathlib import Path

SOURCE_SHA256='479579ea8936a8ddf7f8cfd950a2f5a9edc62c159a3817ae9983b1ba07b54ef0'

def offsets(data,name):
    marker=struct.pack('<I',len(name))+name.encode()
    start=0
    while True:
        pos=data.find(marker,start)
        if pos<0:return
        yield pos+len(marker)
        start=pos+len(marker)

def build(source):
    assert hashlib.sha256(source).hexdigest()==SOURCE_SHA256, 'Expected vanilla magic_target_dst.nif'
    data=bytearray(source)
    controllers=list(offsets(source,'NiParticleSystemController'))
    assert len(controllers)==2
    # TEST visual tuning: tail/body. NiTimeController header occupies26bytes.
    for offset,size,alpha,life in zip(controllers,(18.,16.),(.35,.25),(.22,.28)):
        base=offset+26
        struct.pack_into('<f',data,base+12*4,alpha) # initial Color4 alpha
        struct.pack_into('<f',data,base+13*4,size)
        struct.pack_into('<f',data,base+69,life) # after reset flag and birth rate
    fade=list(offsets(source,'NiParticleGrowFade'))
    assert len(fade)==1
    struct.pack_into('<2f',data,fade[0]+8,.04,.22)
    # Material opacity also covers render paths that ignore initial particle alpha.
    for offset in offsets(source,'NiMaterialProperty'):
        name_len=struct.unpack_from('<I',source,offset)[0]
        colors=offset+4+name_len+8+2 # NiObjectNET + NiProperty flags
        alpha=struct.unpack_from('<f',source,colors+52)[0]
        assert 0 < alpha <= 1
        struct.pack_into('<f',data,colors+52,alpha*.7)
    return data

if __name__=='__main__':
    output=Path(__file__).resolve().parents[1]/'meshes/requiem/fire_stream.nif'
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_bytes(build(Path(sys.argv[1]).read_bytes()))
    print('Wrote',output)
