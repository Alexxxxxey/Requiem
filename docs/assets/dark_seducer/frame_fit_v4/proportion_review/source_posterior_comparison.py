"""Full CC0 female source center-posterior contour; read-only pinned inputs.

This finite art witness compares the V4 neck/eye-height span with the untouched
CC0 female source. It does not prescribe clinically ideal neck anatomy.

  python3 source_posterior_comparison.py --source-dir /path/to/mpfb-source \
      --output /tmp/source_posterior_comparison.json
"""
import argparse,json,gzip,hashlib
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser(description=__doc__)
p.add_argument('--source-dir',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
args=p.parse_args();ROOT=args.source_dir;OUT=args.output
input_hashes={
 'base.obj':'8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c',
 'caucasian-female-young.target.gz':'e9d6212373ac5f1e2c596fa145e363385f4d169c3c6c88ede3bab93b681af041',
}
digest=lambda path:hashlib.sha256(path.read_bytes()).hexdigest()
for name,expected in input_hashes.items():
 assert digest(ROOT/name)==expected,('Pinned source mismatch',name)
vertices=[];faces=[];group=''
for line in (ROOT/'base.obj').read_text().splitlines():
 row=line.split()
 if not row:continue
 if row[0]=='v':vertices.append(list(map(float,row[1:4])))
 elif row[0]=='g':group=row[1]
 elif row[0]=='f' and group=='body':
  ids=[int(x.split('/')[0])-1 for x in row[1:]]
  faces.extend((ids[0],ids[j],ids[j+1]) for j in range(1,len(ids)-1))
v=np.array(vertices)
for line in gzip.open(ROOT/'caucasian-female-young.target.gz','rt'):
 row=line.split()
 if len(row)==4 and not row[0].startswith('#'):v[int(row[0])]+=np.array(list(map(float,row[1:])))
tri=v[np.array(faces)];a=tri[:,0];u=tri[:,1]-a;w=tri[:,2]-a;det=u[:,0]*w[:,1]-u[:,1]*w[:,0]
ok=np.abs(det)>1e-12;a=a[ok];u=u[ok];w=w[ok];det=det[ok]
def rear_at(height):
 qx=-a[:,0];qy=height-a[:,1]
 b=(qx*w[:,1]-qy*w[:,0])/det;c=(u[:,0]*qy-u[:,1]*qx)/det
 valid=(b>=-1e-8)&(c>=-1e-8)&(b+c<=1+1e-8)
 z=a[:,2]+u[:,2]*b+w[:,2]*c
 assert valid.any(),height
 return float(z[valid].min())
scale=8.5;chin=123.1681457244873;origin=5.7863;offset=-1.
native_to_source=lambda z:(z-chin)/scale+origin
source_to_native=lambda y:(y-origin)*scale+chin
# Same landmark conventions as actual V4 QA: rear cap-.05 to eye height.
lo=native_to_source(122.606903-.05);hi=6.7949
ys=np.linspace(lo,hi,401);rear=np.array([rear_at(y) for y in ys]);chord=np.linspace(rear[0],rear[-1],len(rear));gap=rear-chord;ret=rear-np.minimum.accumulate(rear)
physical_ids=np.unique(np.asarray(faces).reshape(-1));headh=float(v[physical_ids,1].max()-v[732,1]);maxgap=float(gap.max());maxret=float(ret.max())
result=dict(source='Full CC0 female-young MakeHuman body physical faces; macro1.0',sourceCommit='9de0707fdc88438d7c53a1a2ac7937d9221e2431',inputSha256=input_hashes,method='Exact un-subdivided triangle intersection on source X0, minimum AP sourceZ. Same lower-height/eye-height witness as V4, but no BODY/head join deformation.',notClinicalOrUniversalAnatomy=True,sourceLowerY=lo,sourceUpperY=hi,sourceHeadHeight=headh,scaleNative=scale,maximumChordInwardGapSource=maxgap,maximumChordInwardGapNative=maxgap*scale,maximumChordInwardGapRelativeHead=maxgap/headh,maximumForwardReturnSource=maxret,maximumForwardReturnNative=maxret*scale,maximumForwardReturnRelativeHead=maxret/headh,maximumChordGapNativeZ=source_to_native(float(ys[gap.argmax()])),endpointRearNativeY=(rear[[0,-1]]*scale+offset).tolist(),sourcePosteriorCurve=[dict(sourceY=float(y),sourceRearAP=float(z),nativeZ=source_to_native(float(y)),nativeRearY=float(z*scale+offset)) for y,z in zip(ys,rear)],limitations='Un-subdivided exact source comparator; actual V4 surface uses subdivision and an owned BODY join. Absolute chord changes with witness span and head size; it does not by itself establish an unnatural nape.')
assert all(digest(ROOT/name)==expected for name,expected in input_hashes.items())
OUT.write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:v for k,v in result.items() if k!='sourcePosteriorCurve'},indent=2))
