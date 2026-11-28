import hashlib,json
from pathlib import Path
import numpy as np
from body_study_wraps import make_pelvic_linen_shell,SkinSurface
from bake_furniture_contacts import rig_fk
from test_sleep_variants import sampler
from review_requiem_linen_wraps import pose_points
root=Path.cwd();pp=root/'tools/body_assets/robert_compact_linen_v4.json';p=json.loads(pp.read_text());bp=root/p['compactFit']['bodyJson'];raw=bp.read_bytes();b=json.loads(raw);before=json.dumps(b);m=make_pelvic_linen_shell(b,p);skin={name:next(x for x in b['meshes']if x['name']==name)for name in ['Tri Groin 0','Tri Right Upper Leg']};n=m['sourceSurfaceVertexCount'];rows={}
for name,offset in [('inner',n),('outer',0)]:
 row=dict(m,vertices=m['vertices'][offset:offset+n]);row['weights']={bone:[[i-offset,w]for i,w in e if offset<=i<offset+n]for bone,e in m['weights'].items()};rows[name]=row
fk=rig_fk(b['bones']);inverse={name:np.linalg.inv(np.array(x['world']))for name,x in b['bones'].items()};kf=root/'Animations/xbase_anim/requiem_bed.kf';kr=kf.read_bytes();ch,keys,at=sampler(kr);sf=np.array(skin['Tri Groin 0']['faces']);excluded=m['sourceTopologyCleanup']['removedOppositeDuplicateFlapFaces'];keep=np.array([i for i in range(len(sf))if i not in excluded]);lf=np.array(skin['Tri Right Upper Leg']['faces']);results=[]
for side in ['south','north']:
 for suffix in ['','sleep2']:
  group='requiembed'+side+suffix;start,a,z,stop=[keys[group+': '+x]for x in ['start','loop start','loop stop','stop']];times=np.unique(np.r_[np.linspace(a,z,31),start,a,z,stop,start+2.4,start+4.9666665,stop-2.4,stop-4.9666665]);times=times[(times>=start)&(times<=stop)];records={name:{'pelvis':[],'near_upper_leg':[]}for name in rows};limiting={}
  for t in times:
   world=fk({name:[at(name,c,float(t))for c in [0,1]]for name in ch});matrices={name:world[name]@inverse[name]for name in inverse};sp=pose_points(skin['Tri Groin 0'],matrices);lp=pose_points(skin['Tri Right Upper Leg'],matrices);tri=np.concatenate((sp[sf[keep]],lp[lf]));lo=tri.min(1);hi=tri.max(1);normals=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);normals/=np.linalg.norm(normals,axis=1)[:,None];ref=np.array([np.array(x['barycentric'])@sp[sf[x['face']]]for x in m['sourceSurfaceLineage']])
   for sheet,row in rows.items():
    posed=pose_points(row,matrices)
    for i,q in enumerate(posed):
     bound=max(.2**2,float(np.sum((q-ref[i])**2)))+1e-12;box=np.maximum(np.maximum(lo-q,q-hi),0);ids=np.flatnonzero((box*box).sum(1)<=bound);near,bary,dist=SkinSurface.closest_on_triangles(q,tri[ids])
     for part,mask in [('pelvis',ids<len(keep)),('near_upper_leg',ids>=len(keep))]:
      candidate=np.flatnonzero(mask)
      if not len(candidate):continue
      best=int(candidate[np.argmin(dist[candidate])]);face=int(ids[best]);distance=float(np.sqrt(dist[best]));
      if part=='near_upper_leg' and distance>.2:continue
      signed=float((q-near[best])@normals[face]);records[sheet][part].append(signed);key=sheet+'_'+part
      if key not in limiting or signed<limiting[key]['signedGap']:
       limiting[key]={'signedGap':signed,'timeFromStart':float(t-start),'baseVertex':i,'closestSourceFace':int(keep[face])if part=='pelvis'else int(face-len(keep)),'euclideanGap':distance,'restSourcePoint':m['sourceSurfaceLineage'][i]['sourcePoint']}
  summary={'group':group,'representativePoseSamples':len(times),'loopSamples':31,'surfaceVerticesPerSample':n,'surfaces':{sheet:{part:{'samples':len(values),'minimumSignedGap':float(min(values))if values else None,'negativeBeyond1e-5':int((np.array(values)<-1e-5).sum()),'signedGapPercentiles':np.percentile(values,[0,1,5,50,95,100]).tolist()if values else [],'limiting':limiting.get(sheet+'_'+part)}for part,values in parts.items()}for sheet,parts in records.items()}};results.append(summary);print(json.dumps(summary),flush=True)
assert bp.read_bytes()==raw and json.dumps(b)==before and kf.read_bytes()==kr and json.loads(pp.read_text())['lowerLoincloth']==p['lowerLoincloth']
report={'status':'READ-ONLY representative closest-source contact audit; assess signs perpart','lowerConfig':p['lowerLoincloth'],'sourceBodySha256':hashlib.sha256(raw).hexdigest(),'sourceKfSha256':hashlib.sha256(kr).hexdigest(),'bodyFileAndDictionaryUnchanged':True,'lowerConfigUnchanged':True,'excludedZeroVolumeOppositeSourceFlapFaces':excluded,'nearUpperLegContactRadius':.2,'scope':'31loop samples plus representativeentry/rise/start/stop from4groups; exactclosestpelvis triangle and anyclosestUpperLegsurface within.2native; no global containment claim','groups':results};out=root/'docs/assets/bodies/female_fit_v1/robert_compact_linen_v4/lower_contact_final.json';out.write_text(json.dumps(report,indent=2)+'\n');print('CONTACT AUDIT SAVED',out,flush=True)
