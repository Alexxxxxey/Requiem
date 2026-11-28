from pathlib import Path
import json,math
r=Path('/private/tmp/lucky-followup-20261117');n=Path('/private/tmp/cities-interiors-20261116/native');out=r/'revert-chimney'
(out/'capture-start.json').write_text(json.dumps(dict(first=max(int(p.stem.replace('screenshot',''))for p in(n/'user/screenshots').glob('screenshot*.png'))+1)))
views=[]
def add(label,eye,target):
 d=[b-a for a,b in zip(eye,target)];views.append(dict(label=label,cell='Balmora, Lucky Lockup',pos=eye,yaw=math.atan2(d[0],d[1]),pitch=-math.atan2(d[2],math.hypot(d[0],d[1]))))
add('restored-kitchen-hearth',[430,180,145],[395,340,130])
add('till-on-worktable',[460,30,135],[550,85,75])
add('restored-wall-chimney-upstairs',[300,230,410],[375,425,420])
add('upper-hall-open-route',[350,-170,430],[70,100,315])
add('window-serving-table',[700,210,400],[834,300,315])
add('entrance-timber-posts',[280,-170,80],[278,-318,50])
add('cleared-rear-corner',[200,260,400],[-80,370,300])
(out/'cameras.json').write_text(json.dumps(views,indent=2)+'\n')
p=n/'data/tools/lucky_visual_views.lua';s=p.read_text();a=s.index('local cameras=');b=s.index('\nlocal index=',a);items=['{cell='+json.dumps(v['cell'])+',label='+json.dumps(v['label'])+',pos=util.vector3('+','.join(map(str,v['pos']))+'),yaw='+str(v['yaw'])+',pitch='+str(v['pitch'])+'}'for v in views];p.write_text(s[:a]+'local cameras={'+','.join(items)+'}'+s[b:]);(n/'data/CitiesInteriorReview.omwscripts').write_text('GLOBAL: tools/lucky_visual_review.lua\nPLAYER: tools/lucky_visual_views.lua\n');Path('/private/tmp/cities-interiors-20261116/allow-main-launch').touch();print('Prepared',len(views),'views')
