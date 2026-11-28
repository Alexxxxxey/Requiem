from pathlib import Path
import json,math,re
r=Path('/private/tmp/lucky-followup-20261117');n=Path('/private/tmp/cities-interiors-20261116/native')
views=[]
def add(label,eye,target,cell='Balmora, Lucky Lockup'):
 d=[b-a for a,b in zip(eye,target)];views.append(dict(label=label,cell=cell,pos=eye,yaw=math.atan2(d[0],d[1]),pitch=-math.atan2(d[2],math.hypot(d[0],d[1]))))
add('till-on-worktable',[460,30,135],[550,85,75])
add('kitchen-and-hearth',[410,160,145],[465,300,110])
add('chimney-first-ceiling',[380,250,160],[450,350,248])
add('worktable-aisle',[470,130,135],[570,120,65])
add('pantry-stock',[650,250,135],[835,350,50])
add('lower-entry-right-post',[300,-180,65],[406,-318,35])
add('lower-entry-left-post',[230,-180,65],[150,-318,35])
add('upper-entry-posts',[280,-170,390],[278,-318,300])
add('pantry-door-base',[560,240,80],[662,321,20])
add('rental-door-base',[-50,200,335],[-144,137,275])
add('cleared-round-table-corner',[200,260,400],[-80,370,300])
add('new-front-dining',[270,-260,400],[80,-140,310])
add('window-serving-table',[700,210,400],[834,300,315])
add('upper-hall-spread',[350,-170,430],[70,100,315])
add('chimney-second-ceiling',[360,260,400],[450,350,505])
add('chimney-third-ceiling',[360,270,630],[450,350,747])
# One exterior camera: shell local origin is resolved from the generated CELL reference.
import sys
sys.path.insert(0,str(Path.cwd()/'tools'))
from build_property_catalog import records
from build_ore_placement import split_reference_fields
import struct
for kind,fields,_ in records(r/'stage/Requiem_Cities.omwaddon'):
 if kind!='CELL':continue
 _,refs=split_reference_fields(fields)
 for row in map(dict,refs):
  if row.get('NAME',b'').rstrip(b'\0')==b'rqcity_balmora_lucky_lockup':
   pose=struct.unpack('<6f',row['DATA']);print('exterior shell',pose)
   # Native CELL clockwise yaw; mirror the model placement transform.
   x,y,z=pose[:3];a=pose[5];c,s=math.cos(a),math.sin(a)
   def world(p):return [x+c*p[0]+s*p[1],y-s*p[0]+c*p[1],z+p[2]]
   add('roof-outlet',world([200,100,900]),world([450,350,700]),'Balmora')
old=json.loads(Path('/private/tmp/lucky-correction-20261117/all-cameras.json').read_text());views.extend(old[14:22])
(r/'cameras.json').write_text(json.dumps(views,indent=2)+'\n')
p=n/'openmw.cfg';s=re.sub(r'data="/private/tmp/lucky-[^"]+/stage"','data="'+str(r/'stage')+'"',p.read_text());p.write_text(s)
p=n/'data/tools/lucky_visual_views.lua';s=p.read_text();a=s.index('local cameras=');b=s.index('\nlocal index=',a);items=['{cell='+json.dumps(v['cell'])+',label='+json.dumps(v['label'])+',pos=util.vector3('+','.join(map(str,v['pos']))+'),yaw='+str(v['yaw'])+',pitch='+str(v['pitch'])+'}'for v in views];p.write_text(s[:a]+'local cameras={'+','.join(items)+'}'+s[b:]);(n/'data/CitiesInteriorReview.omwscripts').write_text('GLOBAL: tools/lucky_visual_review.lua\nPLAYER: tools/lucky_visual_views.lua\n');Path('/private/tmp/cities-interiors-20261116/allow-main-launch').touch();print('Prepared',len(views),'views')
