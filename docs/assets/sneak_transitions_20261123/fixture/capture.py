from pathlib import Path
import subprocess,time,shutil,ctypes as C,json,sys
r=Path('/private/tmp/rq-sneak-walk-bend-20261122/native')
cg=C.CDLL('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics');cf=C.CDLL('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')
cg.CGEventCreateKeyboardEvent.argtypes=[C.c_void_p,C.c_uint16,C.c_bool];cg.CGEventCreateKeyboardEvent.restype=C.c_void_p
cg.CGEventPostToPid.argtypes=[C.c_int,C.c_void_p];cf.CFRelease.argtypes=[C.c_void_p]
def photo(pid,shots):
 before=set(shots.glob('*.png'))
 for down in [True,False]:
  e=cg.CGEventCreateKeyboardEvent(None,111,down);cg.CGEventPostToPid(pid,e);cf.CFRelease(e);time.sleep(.025)
 deadline=time.monotonic()+.5
 while time.monotonic()<deadline:
  new=sorted(set(shots.glob('*.png'))-before)
  if new:return str(new[-1])
  time.sleep(.01)
 return None
for sex in sys.argv[1:] or ['Female','Male']:
 shutil.copyfile(Path('docs/assets/walking_refinement_20261120/native/fixture')/(sex+'WalkProbe.omwaddon'),r/'data/SlowRunProbe.omwaddon')
 schedule=[0.94, 1.03, 1.12, 1.22, 1.35, 1.52, 1.8, 2.15, 2.23, 2.32, 2.43, 2.57, 2.75, 2.94, 3.03, 3.12, 3.22, 3.35, 3.52, 3.8, 4.15, 4.23, 4.32, 4.43, 4.57, 4.75]
 saved=[];cursor=0;shots=r/'screenshots';shots.mkdir(exist_ok=True);seen=set(shots.glob('*.png'));log=r/(sex+'.log')
 with log.open('w') as f,log.open() as read:
  p=subprocess.Popen([str(r/'Review.app/Contents/MacOS/walking-review')],stdout=f,stderr=subprocess.STDOUT);start=time.monotonic()
  while p.poll() is None and time.monotonic()-start<110:
   for line in read.readlines():
    if '\tCROUCH ' not in line or cursor>=len(schedule):continue
    vals=line.split('\tCROUCH ')[1].split();t=float(vals[0])
    if t>=schedule[cursor]:
     path=photo(p.pid,shots);cursor+=1
     if path:saved.append({'time':t,'stage':vals[1],'path':path})
   time.sleep(.004)
  if p.poll() is None:p.terminate();p.wait(timeout=6)
 assert p.returncode==0 and 'WALK_COMPLETE' in log.read_text(),log
 assert len(saved)>=24,(sex,'too few native captures',len(saved))
 (r/(sex+'-frames.json')).write_text(json.dumps(saved));print(sex,'completed',len(saved),flush=True)
