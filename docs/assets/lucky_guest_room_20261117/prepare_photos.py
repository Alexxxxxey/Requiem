from pathlib import Path
import json,math,re
from requiem_cities_lucky_study import angled
r=Path('/private/tmp/lucky-open-stair-20261117');n=Path('/private/tmp/cities-interiors-20261116/native');views=[]
def add(label,eye,target):
 d=[b-a for a,b in zip(eye,target)];views.append(dict(label=label,cell='Balmora, Lucky Lockup',pos=eye,yaw=math.atan2(d[0],d[1]),pitch=-math.atan2(d[2],math.hypot(d[0],d[1]))))
add('counter-left-native-end',[200,-55,120],[290,16,45]);add('counter-right-native-end',[570,-55,120],[479,16,45])
add('guest-room-front',(*angled(-.14,1.78),425),(*angled(-.55,0),310))
add('guest-room-rear',(*angled(-.14,-.78),425),(*angled(-.55,.7),310))
add('guest-room-through-door',(*angled(.35,.5),390),(*angled(-.7,.5),315))
add('personal-chest-in-owner-room',[760,250,640],[720,360,550])
add('open-upper-stair-entry',[550,300,410],[534,150,365])
old=json.loads(Path('/private/tmp/lucky-correction-20261117/all-cameras.json').read_text());views.extend(old[14:22]);(r/'cameras.json').write_text(json.dumps(views,indent=2)+'\n')
(r/'capture-start.json').write_text(json.dumps(dict(first=max(int(p.stem.replace('screenshot',''))for p in(n/'user/screenshots').glob('screenshot*.png'))+1)))
p=n/'data/tools/lucky_visual_views.lua';s=p.read_text();a=s.index('local cameras=');b=s.index('\nlocal index=',a);items=['{cell='+json.dumps(v['cell'])+',label='+json.dumps(v['label'])+',pos=util.vector3('+','.join(map(str,v['pos']))+'),yaw='+str(v['yaw'])+',pitch='+str(v['pitch'])+'}'for v in views];p.write_text(s[:a]+'local cameras={'+','.join(items)+'}'+s[b:]);(n/'data/CitiesInteriorReview.omwscripts').write_text('GLOBAL: tools/lucky_visual_review.lua\nPLAYER: tools/lucky_visual_views.lua\n');Path('/private/tmp/cities-interiors-20261116/allow-main-launch').touch();print('Prepared',len(views),'views')
