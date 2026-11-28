from pathlib import Path
import subprocess,time,shutil,ctypes as C,json,sys
r=Path(__file__).parent/'native'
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
 schedule=[0.95, 1.05, 1.15, 1.25, 1.35, 1.45, 1.55, 1.65, 1.75, 1.85, 1.95, 2.1, 2.3, 4.25, 4.4, 4.55, 4.7, 4.9, 5.1, 12.85, 12.95, 13.05, 13.15, 13.25, 13.35, 13.45, 13.55, 13.65, 13.75, 13.85, 14.0, 14.2, 16.15, 16.3, 16.45, 16.6, 16.8, 17.0]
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
 assert len(saved)>=30,(sex,'too few native captures',len(saved))
 (r/(sex+'-frames.json')).write_text(json.dumps(saved));print(sex,'completed',len(saved),flush=True)
