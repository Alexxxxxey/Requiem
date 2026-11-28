"""Window a composed animation bank without changing its interpolation."""
import bisect
import copy
import numpy as np

_time_rows={}

def clip_channels(source,start,stop):
    result={}
    for name,channels in source.items():
        result[name]=[]
        for interpolation,rows in channels:
            identity=id(rows)
            if identity not in _time_rows:
                _time_rows[identity]=(rows,[row[0] for row in rows])
            stamps=_time_rows[identity][1]
            lo=max(0,bisect.bisect_left(stamps,start)-1)
            hi=min(len(rows),bisect.bisect_right(stamps,stop)+1)
            result[name].append((interpolation,rows[lo:hi]))
    return result

def in_place(pose):
    result=copy.deepcopy(pose)
    result['Bip01'][1]=np.array([0.,0.,result['Bip01'][1][2]])
    return result
