"""Fit a licensed MakeHuman MHCLO hairstyle to the explicitly selected V4 head.

Inputs are read-only. Uses original head vertex correspondence, retaining the
full MHCLO barycentric anchors and dimensional offsets before head fitting.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from scipy.interpolate import RBFInterpolator
ROOT=Path(__file__).resolve().parents[1]
def prepare(asset,controls):
 data=np.load(controls);p=data['full'];source=data['source'];dest=data['target'];_,unique=np.unique(np.round(source,7),axis=0,return_index=True);fitter=RBFInterpolator(source[unique],dest[unique],neighbors=64,smoothing=1e-7)
 lines=asset.with_suffix('.mhclo').read_text().splitlines();assert any('explicitly released as CC0' in x for x in lines);scales={};anchors=[];offsets=[]
 for line in lines:
  v=line.split()
  if not v or v[0].startswith('#'):continue
  if v[0] in ('x_scale','y_scale','z_scale'):
   axis={'x_scale':0,'y_scale':2,'z_scale':1}[v[0]];scales[axis]=abs(p[int(v[1]),axis]-p[int(v[2]),axis])/float(v[3])
  elif v[0].isdigit() and len(v)==9:anchors.append((list(map(int,v[:3])),list(map(float,v[3:6]))));offsets.append([float(v[6]),-float(v[8]),float(v[7])])
  elif v[0].isdigit() and len(v)==1:anchors.append(([int(v[0])]*3,[1,0,0]));offsets.append([0,0,0])
 hair=np.asarray([np.asarray(weights)@p[ids] for ids,weights in anchors])+np.asarray(offsets)*[scales[i] for i in range(3)];fit=fitter(hair)
 uv=[];faces=[];source_v=0
 for line in asset.read_text().splitlines():
  v=line.split()
  if not v:continue
  if v[0]=='v':source_v+=1
  elif v[0]=='vt':uv.append(list(map(float,v[1:3])))
  elif v[0]=='f':faces.append([[int(i.split('/')[0])-1,int(i.split('/')[1])-1] for i in v[1:]])
 assert source_v==len(fit)==len(anchors);assert np.isfinite(fit).all()
 return {'status':'Fitted draft; appearance and motion require review','license':'CC0-1.0','sourceAsset':str(asset),'sourceFiles':{n.name:hashlib.sha256(n.read_bytes()).hexdigest() for n in asset.parent.iterdir() if n.is_file()},'fitControls':str(controls),'fitControlsSha256':hashlib.sha256(controls.read_bytes()).hexdigest(),'vertices':fit.tolist(),'uv':uv,'faces':faces,'headControlPoints':len(unique),'method':'MHCLO anchors and dimensional offsets on the original MPFB face; local RBF fit to its matching authoritative V4 skin vertices; head/body not changed'}
if __name__=='__main__':
 parser=argparse.ArgumentParser();parser.add_argument('--asset',type=Path,required=True);parser.add_argument('--controls',type=Path,required=True);parser.add_argument('--output',type=Path,required=True);args=parser.parse_args();out=prepare(args.asset,args.controls);args.output.parent.mkdir(parents=True,exist_ok=True);args.output.write_text(json.dumps(out));print(len(out['vertices']),'hair vertices;',len(out['faces']),'source faces')
