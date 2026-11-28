"""Compare shipped packed parent curves to original native keys and midpoints.

Usage: python3 tools/test_casting_parent_references.py EXTRACTED_MESHES
"""
import base64
import bisect
import math
import re
import struct
import sys
from pathlib import Path
from build_casting_animation import SOURCES,BEAST_FP_SHA256,FEMALE_SHA256,boundary_value,dot,length,read_kf,sub,tracks,unit
import hashlib

root=Path(__file__).resolve().parents[1]
source_dir=Path(sys.argv[1])
largest_position=largest_rotation=0
samples=0
for suffix,filename in [('human','xbase_anim.kf'),('beast','xbase_animkna.kf'),('female','xbase_anim_female.kf'),
                        ('first','xbase_anim.1st.kf'),('firstbeast','xbase_animkna.1st.kf')]:
    source=(source_dir/filename).read_bytes()
    expected_hash=BEAST_FP_SHA256 if suffix=='firstbeast' else FEMALE_SHA256 if suffix=='female' else SOURCES[filename]
    assert hashlib.sha256(source).hexdigest()==expected_hash
    native=tracks(read_kf(source))
    generated=(root/f'scripts/Requiem/casting_parents_{suffix}.lua').read_text()
    rows=re.findall(r"bones\['([^']+)'\]=\{rotation=decode\('([^']+)'\),position=decode\('([^']+)'\)\}",generated)
    assert len(rows)==(7 if suffix.startswith('first') else 6)
    for name,rotation,position in rows:
        for is_rotation,encoded,channel in [(True,rotation,native[name][0]),(False,position,native[name][1])]:
            decoded=base64.b64decode(encoded,validate=True)
            unpacked=list(struct.iter_unpack('<f4h' if is_rotation else '<f3i',decoded))
            values=[(t,tuple(v/(32767 if is_rotation else 4096)for v in v),())for t,*v in unpacked]
            times=[r[0]for r in values]
            assert all(a<b for a,b in zip(times,times[1:]))
            original_times=[r[0]for r in channel[1]]
            for time in original_times+[(a+b)*.5 for a,b in zip(original_times,original_times[1:])]:
                i=min(len(values)-1,max(1,bisect.bisect_left(times,time)))
                packed=boundary_value((1,values[i-1:i+1]),time,None)if len(values)>1 else values[0][1]
                expected=boundary_value(channel,time,None)
                if is_rotation:
                    packed,expected=unit(packed),unit(expected)
                    error=min(length(sub(packed,expected)),length(tuple(a+b for a,b in zip(packed,expected))))
                    assert error<.0001,(suffix,name,time,'quaternion',error)
                    largest_rotation=max(largest_rotation,math.degrees(2*math.acos(min(1,abs(dot(packed,expected))))))
                else:
                    error=length(sub(packed,expected));assert error<.004,(suffix,name,time,'position',error)
                    largest_position=max(largest_position,error)
                samples+=1
print(f'PASS: {samples} native key/midpoint samples; max position error {largest_position:.6f} units, rotation {largest_rotation:.6f} degrees')
