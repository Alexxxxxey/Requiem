"""Validate continuous cast attachment independently of its authoring formula."""
from pathlib import Path
import argparse,math,struct
from build_bed_animation import read_kf,tracks,animation_keys,boundary_value,add,sub,mul,turn,inverse,scale,length
from build_casting_animation import RIGS,CLIPS,SOCKET_NAME,SOCKET_FILE
from build_casting_glow import settings
from build_offhand_throw_animation import node_transform_offset

parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--previous',type=Path,help='Task snapshot containing RIG.kf; require arm tracks/text keys retained')
args=parser.parse_args()
_,_,offset,bone,gather=settings();assert bone==SOCKET_NAME
maximum=0;count=0
for rig in RIGS:
 root=Path('Animations')/rig
 blocks=read_kf((root/'requiem_casting.kf').read_bytes());bones=tracks(blocks);keys=animation_keys(blocks)
 if args.previous:
  before=read_kf((args.previous/(rig+'.kf')).read_bytes())
  assert animation_keys(before)==keys,'changed release/readiness/loop text keys'
  assert {n:v for n,v in tracks(before).items()if n!=bone}=={n:v for n,v in bones.items()if n!=bone},'changed accepted arm/finger tracks'
 fragment=(root/SOCKET_FILE).read_bytes()
 assert b'BONE'in fragment and b'Bip01 L Hand'in fragment
 assert struct.unpack_from('<3f',fragment,node_transform_offset(fragment,bone))==offset
 # Child names and the BONE marker belong only to this owned attachment.
 assert b'Weapon Bone'not in fragment and b'Camera'not in fragment
 def hand(side,time):
  p,q=(0,0,0),(1,0,0,0)
  for part in('Clavicle','UpperArm','Forearm','Hand'):
   rotation,position,_=clip['Bip01 '+side+' '+part]
   p=add(p,turn(q,boundary_value(position,time,None)));q=mul(q,boundary_value(rotation,time,None))
  return p,q
 for style,family,variant in CLIPS:
  main='requiemcast'+family+('channel'if style=='channel'else'')+variant
  for group,held in((main,False),(main.replace('requiemcast','requiemcast_hold_',1),True)):
   start,stop=(keys[group+': '+key]for key in('start','stop'))
   clip={name:((r[0],[row for row in r[1]if start<=row[0]<=stop]),p,s)for name,(r,p,s)in bones.items()
       if name.endswith((' Clavicle',' UpperArm',' Forearm',' Hand'))}
   socket=(bones[bone][1][0],[row for row in bones[bone][1][1]if start<=row[0]<=stop])
   assert all(a[0]<b[0]for a,b in zip(socket[1],socket[1][1:]))
   # Independent dense in-between samples reject a few static/switching poses.
   for i in range(math.ceil((stop-start)*240)+1):
    time=min(stop,start+i/240)
    actual=boundary_value(socket,time,None)
    lp,lq=hand('L',time);rp,rq=hand('R',time)
    actual=add(lp,turn(lq,actual));left=add(lp,turn(lq,offset));right=add(rp,turn(rq,offset))
    weight=1 if held else max(0,min(1,(time-start)/((keys[main+': ready']-keys[main+': start'])*gather)))
    weight=weight*weight*(3-2*weight)
    expected=add(scale(left,1-weight),scale(add(left,right),.5*weight))if variant=='both'else left
    error=length(sub(actual,expected));maximum=max(maximum,error);count+=1
    assert error<.04,(rig,group,time-start,error)
    # Rigid motion must carry one socket with the actor, never a delayed world point.
    for angle in(-2.2,.7):
     c,s=math.cos(angle),math.sin(angle)
     def rotated(p):return(p[0]*c-p[1]*s+100,p[0]*s+p[1]*c-50,p[2]+12)
     assert abs(length(sub(rotated(actual),rotated(expected)))-error)<1e-10
 print('PASS continuous center socket, unchanged arms/markers, LeftArm fragment:',rig,flush=True)
print('PASS',count,'dense socket samples; max midpoint/gather error',round(maximum,6),'unit')
