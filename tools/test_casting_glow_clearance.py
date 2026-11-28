"""Check bright casting-core clearance from independent finger-segment proxies.

This geometric check does not certify arbitrary skins or every loose particle.
Native visual acceptance remains separate.
"""
from pathlib import Path
import sys,math
sys.path.insert(0,'tools')
from build_bed_animation import *
from build_casting_animation import RIGS,CLIPS,SOCKET_NAME
from build_casting_foreground import config

def hand(bones,side,time):
 p,q=(0,0,0),(1,0,0,0)
 for part in('Clavicle','UpperArm','Forearm','Hand'):
  rotation,position,_=bones['Bip01 '+side+' '+part]
  p=add(p,turn(q,boundary_value(position,time,None)));q=mul(q,boundary_value(rotation,time,None))
 return p,q

def fingers(bones,side,time):
 for digit in range(5):
  names=sorted([n for n in bones if n.startswith('Bip01 '+side+' Finger'+str(digit))],key=lambda n:len(n))
  if not names:continue
  p,q=(0,0,0),(1,0,0,0);points=[]
  for n in names:
   rotation,position,_=bones[n];offset=boundary_value(position,time,None)
   p=add(p,turn(q,offset));q=mul(q,boundary_value(rotation,time,None));points.append(p)
  points.append(add(p,turn(q,(length(offset),0,0))))
  yield from zip(points,points[1:])

def distance(point,a,b):
 ab=sub(b,a);ap=sub(point,a);d=sum(x*x for x in ab);t=max(0,min(1,sum(x*y for x,y in zip(ap,ab))/d))
 return length(sub(point,add(a,scale(ab,t))))

_,_,forward,normal,_,radius,_,_,breath=config()
minimum=999;worst=None;samples=0
# Half-unit finger-radius proxy; the visible core uses its circular radius,
# not the transparent corners of its camera-facing quad.
required=radius*(1+breath)+.5
for rig in RIGS:
 blocks=read_kf((Path('Animations')/rig/'requiem_casting.kf').read_bytes());all_bones=tracks(blocks);keys=animation_keys(blocks)
 for style,family,variant in CLIPS:
  main='requiemcast'+family+('channel'if style=='channel'else'')+variant
  for group,held in((main,False),(main.replace('requiemcast','requiemcast_hold_',1),True)):
   start,stop=(keys[group+': '+key]for key in('start','stop'))
   bones={name:((r[0],[row for row in r[1]if start<=row[0]<=stop]),p,s)for name,(r,p,s)in all_bones.items()}
   times=[keys[main+': ready']]if not held else[start+(stop-start)*i/84 for i in range(85)]
   for t in times:
    side='L'if variant.startswith('left')else'R'
    if variant=='both':
     lp,lq=hand(bones,'L',t)
     socket=boundary_value(bones[SOCKET_NAME][1],t,None)
     center=add(lp,turn(lq,socket))
     probes=[]
     for s in('L','R'):
      p,q=hand(bones,s,t);probes.append((s,turn(inverse(q),sub(center,p))))
    else:probes=[(side,(forward,normal,0))]
    for s,point in probes:
     d=min(distance(point,a,b)for a,b in fingers(bones,s,t));samples+=1
     if d<minimum:minimum,worst=d,(rig,group,s,t-start)
     assert d>required,(rig,group,s,t-start,'core intersects finger proxy',d,required)
     # Fire Storm's FP composition deliberately leaves extra space around the
     # glow; merely clearing its solid core still looked crowded in motion.
     if rig.endswith('.1st')and family=='ritual'and style=='release'and variant=='both':
      assert d>6.5,(rig,group,s,t-start,'Fire Storm FP fingers crowd the glow',d)
 print('PASS ready/held core-finger clearance:',rig,flush=True)
print('PASS',samples,'hand samples; minimum',round(minimum,4),'required',round(required,4),'world units; worst',worst)
