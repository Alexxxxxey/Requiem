from pathlib import Path
import shutil,json
r=Path('/private/tmp/rq-sneak-idle-blend-20261123');native=Path('/private/tmp/rq-sneak-walk-bend-20261122/native');p=native/'data/scripts/slow_run/player.lua';shutil.copyfile(p,r/'before-player.lua');s=p.read_text()
stages=[('idle',1,0,False,0),('slow',2.2,1,False,0),('stopSlow',3,0,False,0),('fast',4.2,1,True,0),('stopFast',5,0,True,0),('slowAgain',5.7,1,False,0),('toggleFast',6.4,1,True,0),('toggleSlow',7,1,False,0),('idleRunHeld',7.7,0,True,0),('fastPrep',8.5,1,True,0),('quarterRight',8.6,1,True,15.708),('quarterRightFinish',9.2,1,True,0),('halfRight',9.4,1,True,15.708),('halfRightFinish',10.6,1,True,0),('quarterLeft',10.7,1,True,-15.708),('quarterLeftFinish',11.3,1,True,0),('halfLeft',11.5,1,True,-15.708),('halfLeftFinish',12.7,1,True,0),('fast_pause',13.1,1,True,0),('fast_resume',13.8,1,True,0),('fast_rest',14.4,0,True,0)]
text='local stages={\n'+',\n'.join("{name='%s',endTime=%s,stand=false,move=%s,run=%s,rate=%s}"%(n,t,m,str(run).lower(),rate)for n,t,m,run,rate in stages)+'}\n'
a=s.index('local stages={');b=s.index('local pauseFired',a);s=s[:a]+text+s[b:];s=s.replace('util.vector3(-220,110,85)','util.vector3(-240,70,85)');p.write_text(s)
# Reuse the owned, isolated Review.app; its native configuration already loads
# original Robert0.3 and the repository, with smooth animation transitions on.
(r/'stages.json').write_text(json.dumps(stages,indent=2)+'\n')
s=Path('/private/tmp/rq-sneak-walk-bend-20261122/capture.py').read_text();a=s.index(' schedule=');b=s.index('\n saved=[]',a)
times=[.94,1.03,1.12,1.22,1.35,1.52,1.8,2.15,2.23,2.32,2.43,2.57,2.75,2.94,3.03,3.12,3.22,3.35,3.52,3.8,4.15,4.23,4.32,4.43,4.57,4.75]
s=s[:a]+' schedule='+repr(times)+s[b:];s=s.replace("assert len(saved)>=30", "assert len(saved)>=24")
(r/'capture.py').write_text(s)
print('Prepared bounded idle/Walk/Run routing, quarter/half turns and actual pause on ordinary Robert')
