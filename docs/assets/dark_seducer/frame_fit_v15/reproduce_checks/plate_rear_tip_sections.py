"""Extract exact saved hip-grid slices with Blender; plot with Pillow separately.

Blender: --python SCRIPT -- --study-dir DIR --profile PROFILE
Pillow Python: SCRIPT --plot-only --study-dir DIR
No art/clearance threshold is introduced; the measured diagnostic is not a gate.
"""
import argparse,hashlib,json,math,sys
from pathlib import Path
ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()

def arguments():
 p=argparse.ArgumentParser();p.add_argument('--study-dir',type=Path,required=True);p.add_argument('--profile',type=Path);p.add_argument('--plot-only',action='store_true')
 argv=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:]
 return p.parse_args(argv)

def extract(args):
 import bpy,numpy as np
 study=args.study_dir.resolve();profile=args.profile.resolve();baseline=ROOT/'docs/assets/dark_seducer/frame_fit_v14';before_profile=ROOT/'tools/body_assets/dark_seducer_frame_fit_v14.json'
 sources={'V14':(baseline/'armor_t_pose.blend',before_profile),'V15':(study/'armor_t_pose.blend',profile)}
 pins={str(path):sha(path) for scene,p in sources.values() for path in (scene,p)}
 result=dict(status='MEASURED actual saved front-grid sections; no new acceptance threshold',scope='Fixed V14 screenshot ROI at lower leaf row40/column26 plus exact adjacent grid curves. Straight segments between actual stored evaluated vertices; no curve fitting or picture deformation. Source-grid turns/second differences are bounded diagnostics, not complete shape, thickness, contact, native or art acceptance.',inputSha256=pins,checkerSha256=sha(Path(__file__)),rows=57,columns=49,roi=dict(screenshotRow=40,screenshotColumn=26,acrossColumns=[20,32],lengthRows=[32,46],turnColumns=[18,34]),models={})
 for label,(scene,p) in sources.items():
  cfg=json.loads(p.read_text())['geometry']['skirt'];detail=cfg['sculptedPlates'];nr=detail['rows'];nc=detail['columns'];N=nr*nc;assert (nr,nc)==(57,49)
  bpy.ops.wm.open_mainfile(filepath=str(scene));graph=bpy.context.evaluated_depsgraph_get();model=dict(scene=str(scene),profile=str(p),nominalThicknessNative=detail['thicknessNative'],sides={})
  for side in (-1,1):
   fronts={}
   for tier in (0,1):
    obj=bpy.data.objects[f'Hip {side} / curved leaf {tier}'];evaluated=obj.evaluated_get(graph);mesh=evaluated.to_mesh()
    try:
     values=np.asarray([evaluated.matrix_world@v.co for v in mesh.vertices],dtype=float)/.0125;assert len(values)==2*N and np.all(np.isfinite(values));fronts[tier]=values[:N].reshape(nr,nc,3)
    finally:evaluated.to_mesh_clear()
   v=fronts[1];center=cfg['centerY']*np.exp(-cfg['taperRate']*np.maximum(0.,(cfg['z'][1]-v[...,2])/cfg['depthSpan']));radius=np.sqrt(v[...,0]**2+(v[...,1]-center)**2)
   a=v[40,1:-1]-v[40,:-2];b=v[40,2:]-v[40,1:-1];turn=np.rad2deg(np.arccos(np.clip(np.sum(a*b,axis=1)/(np.linalg.norm(a,axis=1)*np.linalg.norm(b,axis=1)),-1.,1.)))
   dd=radius[40,2:]-2*radius[40,1:-1]+radius[40,:-2];local=turn[17:34];maximum=int(np.argmax(local))+18
   tip=fronts[0][-1,nc//2];nearest=int(np.argmin(np.linalg.norm(v.reshape(-1,3)-tip,axis=1)))
   model['sides'][str(side)]=dict(upperTipNative=tip.tolist(),nearestLowerGrid=[int(nearest//nc),int(nearest%nc)],screenshotPointNative=v[40,26].tolist(),screenshotTurnDegrees=float(turn[25]),screenshotRadialSecondDifferenceNative=float(dd[25]),maximumSectionTurnDegrees=float(local.max()),maximumSectionTurnColumn=maximum,across=dict(row=40,x=[-1+2*c/(nc-1) for c in range(20,33)],radiusNative=radius[40,20:33].tolist(),pointsNative=v[40,20:33].tolist()),length=dict(column=26,x=[r/(nr-1) for r in range(32,47)],radiusNative=radius[32:47,26].tolist(),pointsNative=v[32:47,26].tolist()))
  result['models'][label]=model
 assert all(sha(Path(path))==value for path,value in pins.items());result['inputFilesUnchanged']=True
 (study/'plate_rear_tip_sections.json').write_text(json.dumps(result,indent=2)+'\n');print('ACTUAL_SECTIONS_EXTRACTED',flush=True)

def plot(args):
 from PIL import Image,ImageDraw,ImageFont
 study=args.study_dir.resolve();path=study/'plate_rear_tip_sections.json';r=json.loads(path.read_text());assert all(sha(Path(p))==v for p,v in r['inputSha256'].items());assert r['checkerSha256']==sha(Path(__file__))
 W,H=1440,1080;image=Image.new('RGB',(W,H),'#303236');d=ImageDraw.Draw(image)
 font='/System/Library/Fonts/Supplemental/Arial.ttf';title=ImageFont.truetype(font,31);label=ImageFont.truetype(font,23);small=ImageFont.truetype(font,18)
 d.text((26,20),'Пластины · срезы реальной поверхности под остриём',font=title,fill='white')
 colors={'V14':'#f2ad63','V15':'#7bc8f6'}
 for i,(key,color) in enumerate(colors.items()):d.line((28+i*230,82,80+i*230,82),fill=color,width=4);d.text((90+i*230,69),key,font=label,fill='white')
 for row,side in enumerate((1,-1)):
  for col,axis in enumerate(('across','length')):
   x0=28+col*710;y0=128+row*418;L=x0+82;T=y0+54;R=x0+672;B=y0+327
   side_name='Справа' if side==1 else 'Слева';axis_name='поперечный срез' if axis=='across' else 'продольный срез'
   d.text((x0,y0),side_name+' · '+axis_name,font=label,fill='white')
   datasets={name:r['models'][name]['sides'][str(side)][axis] for name in colors}
   ys=[v for data in datasets.values() for v in data['radiusNative']];xs=next(iter(datasets.values()))['x'];xmin,xmax=min(xs),max(xs);ymin,ymax=min(ys),max(ys);pad=max((ymax-ymin)*.1,.02);ymin-=pad;ymax+=pad
   def xy(x,y):return (L+(x-xmin)/(xmax-xmin)*(R-L),B-(y-ymin)/(ymax-ymin)*(B-T))
   for tick in range(5):
    value=ymin+(ymax-ymin)*tick/4;y=xy(xmin,value)[1];d.line((L,y,R,y),fill='#55585e',width=1);d.text((L-9,y),f'{value:.2f}',anchor='rm',font=small,fill='#c9cbd0')
   for tick in range(5):
    value=xmin+(xmax-xmin)*tick/4;x=xy(value,ymin)[0];d.text((x,B+8),f'{value:.2f}',anchor='mt',font=small,fill='#c9cbd0')
   d.rectangle((L,T,R,B),outline='#999ca3',width=1)
   for name,color in colors.items():
    data=datasets[name];points=[xy(x,y) for x,y in zip(data['x'],data['radiusNative'])];d.line(points,fill=color,width=4)
    for x,y in points:d.ellipse((x-3,y-3,x+3,y+3),fill=color)
   d.text((L,T-24),'Радиус поверхности, ед.',font=small,fill='#c9cbd0')
   caption='Положение по ширине' if axis=='across' else 'Положение по длине'
   d.text(((L+R)/2,B+35),caption,anchor='mt',font=small,fill='#c9cbd0')
 d.text((28,985),'Прямые отрезки соединяют реальные вершины; график без сглаживания.',font=small,fill='#c9cbd0')
 d.text((28,1017),'Одинаковые срезы сохранённых T-поз. Это диагностика формы, а не проверка всех анимаций.',font=small,fill='#c9cbd0')
 graph=study/'plate_rear_tip_sections.png';image.save(graph);r['graphSha256']=sha(graph);r['graphCanvasPixels']=[W,H];r['plotMethod']='Straight polyline segments connecting actual extracted source-grid radial coordinates. Per-panel axes shared across V14/V15; no curve smoothing or artistic drawing.';path.write_text(json.dumps(r,indent=2)+'\n');print('ACTUAL_SECTIONS_GRAPH_READY',flush=True)

if __name__=='__main__':
 args=arguments();plot(args) if args.plot_only else extract(args)
