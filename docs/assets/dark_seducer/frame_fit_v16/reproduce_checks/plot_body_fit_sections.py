"""Render registered actual-geometry diagnostics; no image retouching or geometry edits."""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont

parser=argparse.ArgumentParser();parser.add_argument('json',type=Path)
a=parser.parse_args();path=a.json.resolve();r=json.loads(path.read_text());folder=path.parent
font='/System/Library/Fonts/Supplemental/Arial.ttf'
title=ImageFont.truetype(font,31);label=ImageFont.truetype(font,23);small=ImageFont.truetype(font,17)
colors={'BODY':'#bd96dc','Cloth/belt':'#79b575','upper front':'#d6e4ff','upper inner':'#67c5df','lower front':'#f7ba73','lower inner':'#d88137'}
# Identical X/Y physical axes and identical framing for both models at every section.
row_stride=662;footer_y=151+len(r['physicalGrid']['sectionHeightsNative'])*row_stride+10
image=Image.new('RGB',(1520,footer_y+78),'#303236');d=ImageDraw.Draw(image)
d.text((25,20),'Посадка пластин · реальные сечения V15 и V16',font=title,fill='white')
for index,(name,color) in enumerate(colors.items()):
 x=25+(index%3)*500;y=73+(index//3)*29
 d.line((x,y+11,x+45,y+11),fill=color,width=4);d.text((x+55,y),name,font=small,fill='white')
for row,z in enumerate(r['physicalGrid']['sectionHeightsNative']):
 for col,model in enumerate(('V15','V16')):
  x0=20+col*750;y0=151+row*row_stride;L=x0+69;T=y0+44;side=536;R=L+side;B=T+side;lim=19.
  d.text((x0+32,y0),f'{model} · высота Z = {z:g}',font=label,fill='white')
  def xy(point):return (L+(point[0]+lim)/(2*lim)*side,B-(point[1]+lim)/(2*lim)*side)
  for value in (-15,-10,-5,0,5,10,15):
   x,y=xy((value,value));d.line((x,T,x,B),fill='#4d5055');d.line((L,y,R,y),fill='#4d5055')
   d.text((x,B+7),str(value),font=small,fill='#aeb2b9',anchor='mt');d.text((L-8,y),str(value),font=small,fill='#aeb2b9',anchor='rm')
  for name,segments in r['horizontalSections'][model][str(float(z))].items():
   key=name if name in ('BODY','Cloth/belt') else ('upper ' if '/0 ' in name else 'lower ')+name.split()[-1]
   for segment in segments:d.line([xy(v) for v in segment],fill=colors[key],width=2)
  d.rectangle((L,T,R,B),outline='#999ca3')
  d.text((L,B+32),'X/Y: исходные единицы, одинаковый масштаб',font=small,fill='#c4c7cd')
d.text((25,footer_y),'Точные пересечения сохранённых треугольников T-позы. BODY, ткань/ремень, обе поверхности обоих слоёв металла.',font=small,fill='#c4c7cd')
d.text((25,footer_y+30),'Новая форма не аппроксимируется исходной оболочкой; линии не дорисованы. Эти срезы не являются критерием PASS.',font=small,fill='#c4c7cd')
sections_path=folder/'plate_body_fit_sections.png';image.save(sections_path)

image=Image.new('RGB',(2080,1950),'#303236');d=ImageDraw.Draw(image)
d.text((25,20),'Зазоры V15 и V16 · общая физическая сетка угол / высота',font=title,fill='white')
d.text((25,66),'Общая шкала 0–37.5 мм; синий = отрицательный зазор; серый = нет покрытия лучом.',font=small,fill='#c4c7cd')
columns=(('V15','bodyGap','V15 · до BODY'),('V16','bodyGap','V16 · до BODY'),('V15','outermostSupportGap','V15 · до BODY / ткани / ремня'),('V16','outermostSupportGap','V16 · до BODY / ткани / ремня'))
def color(value):
 if value is None:return (58,61,67)
 mm=value*12.5
 if mm<0:return (65,130,220)
 t=min(1.,mm/37.5);return (int(65+180*t),int(175-85*t),int(140-85*t))
for row,plate in enumerate(r['plates'].values()):
 side='Слева' if plate['side']<0 else 'Справа';tier='верхняя' if plate['tier']==0 else 'нижняя'
 for col,(model,field,caption) in enumerate(columns):
  x=25+col*515;y=113+row*428
  d.text((x,y),side+' · '+tier,font=label,fill='white');d.text((x,y+31),caption,font=small,fill='#d5d8df')
  nx=len(plate['angleDegrees']);nz=len(plate['zNative']);data=plate['models'][model]
  grid=Image.new('RGB',(nx,nz));grid.putdata([color(v) for v in data['fields'][field]])
  grid=grid.transpose(Image.Transpose.FLIP_TOP_BOTTOM).resize((451,287),Image.Resampling.NEAREST)
  image.paste(grid,(x+38,y+61));d.rectangle((x+38,y+61,x+489,y+348),outline='#898d95')
  for value,frac in ((plate['angleDegrees'][0],0.),(plate['angleDegrees'][-1],1.)):
   d.text((x+38+frac*451,y+354),f'{value:.1f}°',font=small,fill='#c4c7cd',anchor='lt' if frac==0. else 'rt')
  for value,frac in ((plate['zNative'][-1],0.),(plate['zNative'][0],1.)):
   d.text((x+31,y+61+frac*287),f'{value:.1f}',font=small,fill='#c4c7cd',anchor='rm')
  stats=data['statistics'][field]
  statline=(f"p50 {stats['p50Native']*12.5:.1f} | p95 {stats['p95Native']*12.5:.1f} | max {stats['maximumNative']*12.5:.1f} мм" if stats['valid'] else 'нет общих попаданий')
  d.text((x+38,y+381),statline,font=small,fill='white')
d.text((25,1844),'Радиальные зазоры по реальным фронтальной и внутренней поверхностям; начало лучей одинаково для обеих моделей.',font=small,fill='#c4c7cd')
d.text((25,1874),'Нижняя пластина может перекрывать пространство между ногами: удалённый BODY здесь не означает плохую посадку.',font=small,fill='#c4c7cd')
d.text((25,1904),'Изменение площадей покрытия видно серым. Сравнение общих лучей дополнительно сохранено в JSON; новых порогов PASS нет.',font=small,fill='#c4c7cd')
gaps_path=folder/'plate_body_fit_gap_maps.png';image.save(gaps_path)
r['graphs']=[dict(file=p.name,sha256=hashlib.sha256(p.read_bytes()).hexdigest()) for p in (sections_path,gaps_path)]
r['plotterSha256']=hashlib.sha256(Path(__file__).read_bytes()).hexdigest();path.write_text(json.dumps(r,indent=2)+'\n')
print('PAIRED_BODY_FIT_GRAPHS_READY',sections_path,gaps_path)
