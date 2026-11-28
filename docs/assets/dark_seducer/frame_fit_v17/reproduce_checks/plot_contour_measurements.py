"""Plot registered actual outlines/overlap diagnostics, without paint-over."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
p=argparse.ArgumentParser();p.add_argument('json',type=Path);a=p.parse_args();path=a.json.resolve();r=json.loads(path.read_text());folder=path.parent
font='/System/Library/Fonts/Supplemental/Arial.ttf';title=ImageFont.truetype(font,29);label=ImageFont.truetype(font,22);small=ImageFont.truetype(font,17)
colors=[(54,57,62),(107,165,220),(236,164,86),(178,126,202)]
im=Image.new('RGB',(1440,1120),'#303236');d=ImageDraw.Draw(im)
d.text((24,18),'Перекрытие пластин · реальные поверхности V16 и V17',font=title,fill='white')
d.text((24,60),'Общая сетка физический угол / высота; доли относятся к этой проекции, а не к площади металла.',font=small,fill='#ced1d7')
for row,side in enumerate(('-1','1')):
 data=r['sides'][side];nz=len(data['zNative']);nx=len(data['angleDegrees'])
 for col,model in enumerate(('V16','V17')):
  x=28+col*712;y=116+row*445;v=data['models'][model]
  d.text((x,y),('Слева' if side=='-1' else 'Справа')+' · '+model,font=label,fill='white')
  grid=Image.new('RGB',(nx,nz));grid.putdata([colors[i] for i in v['coverage']]);grid=grid.transpose(Image.Transpose.FLIP_TOP_BOTTOM).resize((610,285),Image.Resampling.NEAREST)
  im.paste(grid,(x+40,y+40));d.rectangle((x+40,y+40,x+650,y+325),outline='#9ca1a9')
  d.text((x+40,y+332),f"{data['angleDegrees'][0]:.1f}°",font=small,fill='#d8dbe1');d.text((x+650,y+332),f"{data['angleDegrees'][-1]:.1f}°",font=small,fill='#d8dbe1',anchor='rt')
  d.text((x+31,y+40),f"{data['zNative'][-1]:.1f}",font=small,fill='#d8dbe1',anchor='rm');d.text((x+31,y+325),f"{data['zNative'][0]:.1f}",font=small,fill='#d8dbe1',anchor='rm')
  d.text((x+40,y+366),f"Общая зона: {v['overlapFractionOfUpperFootprint']*100:.1f}% верхней | {v['overlapFractionOfLowerFootprint']*100:.1f}% нижней",font=small,fill='white')
  gap=v['upperInnerToLowerOuterRadialGapNative'];d.text((x+40,y+394),f"Радиальный зазор слоёв: p50 {gap['p50Native']*12.5:.2f} мм | min {gap['minimumNative']*12.5:.2f} мм" if gap['valid'] else 'Нет общего участка для измерения зазора',font=small,fill='#d8dbe1')
for i,(name,color) in enumerate((('Нет покрытия',colors[0]),('Только верхняя',colors[1]),('Только нижняя',colors[2]),('Обе пластины',colors[3]))):
 x=28+i*350;d.rectangle((x,1030,x+24,1051),fill=color);d.text((x+34,1029),name,font=small,fill='white')
d.text((24,1075),'Диагностика перекрытия; не критерий C1 PASS, контактов, толщины или готовности анимации.',font=small,fill='#ced1d7')
overlap_path=folder/'plate_overlap_footprint.png';im.save(overlap_path)
# Original saved-grid boundaries projected without smoothing, same X/Z or Y/Z scale.
im=Image.new('RGB',(1440,1390),'#303236');d=ImageDraw.Draw(im)
d.text((24,18),'Контуры пластин · границы настоящей сохранённой сетки',font=title,fill='white')
old_colors={'0':'#8eabc8','1':'#bcb1a2'};new_colors={'0':'#63c4ea','1':'#f3b15e'}
for row,side in enumerate(('-1','1')):
 for col,(field,name) in enumerate((('frontXZ','Спереди X/Z'),('profileYZ','Профиль Y/Z'))):
  x=30+col*712;y=110+row*600;models=r['sides'][side]['models'];arrays=[v['contours'][tier][field] for v in models.values() for tier in ('0','1')]
  xs=[p[0] for arr in arrays for p in arr];zs=[p[1] for arr in arrays for p in arr];loX,hiX=min(xs),max(xs);loZ,hiZ=min(zs),max(zs)
  scale=min(580/(hiX-loX),490/(hiZ-loZ));cx=x+340;cy=y+285;midX=(loX+hiX)/2;midZ=(loZ+hiZ)/2
  d.text((x,y),('Слева' if side=='-1' else 'Справа')+' · '+name,font=label,fill='white')
  d.rectangle((x+40,y+45,x+655,y+545),outline='#676d76')
  for model in ('V16','V17'):
   for tier in ('0','1'):
    pts=models[model]['contours'][tier][field];screen=[(cx+(p[0]-midX)*scale,cy-(p[1]-midZ)*scale) for p in pts]
    color=(old_colors if model=='V16' else new_colors)[tier];d.line(screen+[screen[0]],fill=color,width=2 if model=='V16' else 4)
  d.text((x+40,y+560),'Одинаковый масштаб по обеим осям; исходные единицы модели.',font=small,fill='#ced1d7')
for i,(name,color) in enumerate((('V16 верхняя',old_colors['0']),('V16 нижняя',old_colors['1']),('V17 верхняя',new_colors['0']),('V17 нижняя',new_colors['1']))):
 x=28+i*350;d.line((x,1340,x+30,1340),fill=color,width=4);d.text((x+40,1329),name,font=small,fill='white')
outline_path=folder/'plate_contour_projection.png';im.save(outline_path)
r['graphs']=[dict(file=p.name,sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in (overlap_path,outline_path)];r['plotterSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest();path.write_text(json.dumps(r,indent=2)+'\n');print('CONTOUR_GRAPHS_READY',overlap_path,outline_path)
