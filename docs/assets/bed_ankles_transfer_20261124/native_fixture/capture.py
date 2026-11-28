from pathlib import Path
import subprocess,time,re,json,shutil
from PIL import Image,ImageOps
b=Path('/private/tmp/requiem-bed-followup-20261124');profile=b/'native-review'
cfg=(profile/'openmw.cfg').read_text();cfg+='data="'+str(b/'candidate')+'"\ncontent=BodyProbe.omwaddon\n';(profile/'openmw.cfg').write_text('\n'.join(dict.fromkeys(cfg.splitlines()))+'\n')
settings=profile/'settings.cfg';s=settings.read_text();s=re.sub(r'resolution x = .*','resolution x = 1000',s);s=re.sub(r'resolution y = .*','resolution y = 700',s);settings.write_text(s)
report=[]
for sex in ['Female','Male']:
 shutil.copyfile(Path('docs/assets/walking_refinement_20261120/native/fixture')/(sex+'WalkProbe.omwaddon'),profile/'data/BodyProbe.omwaddon')
 shots=b/('native-'+sex);shots.mkdir(exist_ok=True);dest=b/(sex+'.log');saved=[];window=None;last=0
 with dest.open('w')as f:
  proc=subprocess.Popen(['/Applications/OpenMW.app/Contents/MacOS/openmw','--config',str(profile),'--user-data',str(profile/'user'),'--new-game','--skip-menu','--start',"Caldera, Shenk's Shovel",'--no-grab'],stdout=f,stderr=subprocess.STDOUT);start=time.monotonic()
  try:
   while proc.poll()is None and time.monotonic()-start<65:
    source=dest.read_text(errors='replace');frames=re.findall(r'FM_FRAME\s+1\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)',source)
    if frames:
     stamp,dt,phase,group,clock=frames[-1]
     if window is None:
      ids=subprocess.check_output(['/private/tmp/requiem-pillows-rollout-20261121/window-id',str(proc.pid)],text=True).split();window=min(map(int,ids))if ids else None
     interval=.06 if phase in ['placing','step','exit']else .4
     if window and time.monotonic()-last>interval:
      last=time.monotonic();tmp=shots/'capture.png';subprocess.run(['/usr/sbin/screencapture','-x','-o','-l',str(window),str(tmp)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL);out=shots/(stamp+'_'+phase+'.jpg');Image.open(tmp).convert('RGB').save(out,quality=88);tmp.unlink();saved.append(dict(time=float(stamp),phase=phase,file=str(out)))
    if 'FM_ALL_DONE' in source:break
    time.sleep(.01)
  finally:
   if proc.poll()is None:proc.terminate()
   proc.wait(timeout=8)
 source=dest.read_text();done=re.findall(r'FM_ALL_DONE\s+(\S+)',source);phases=re.findall(r'FM_PHASE\s+(\S+)',source)
 result=dict(sex=sex,done=done,phases=phases,captures=saved);report.append(result);(b/'native.json').write_text(json.dumps(report,indent=2)+'\n');print(sex,done,phases,len(saved),flush=True)
 assert done==['PASS']and all(x in phases for x in ['walk','turn','placing','step','enter','resting','rise','exit','idle'])
