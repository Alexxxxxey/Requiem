"""Read-only current-profile building fit audit, anchored at paired load doors.

Measures sampled structural floors/ceilings against their exterior roof and LAND.
Results are geometric evidence, not in-game visual/walking acceptance.
Requires NumPy; --figures additionally requires Pillow. Never edits game assets.
"""
import argparse
import csv
from collections import defaultdict
import hashlib
from itertools import combinations
import json
import math
from pathlib import Path
import struct
import subprocess

import numpy as np

from build_property_catalog import config_files, extract, identity, records, text
from build_requiem_cities_side_room import surfaces
from build_ore_placement import split_reference_fields


def rotation(pose):
    x,y,z=pose[3:];cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    return np.array(((cz,sz,0),(-sz,cz,0),(0,0,1)))@np.array(((cy,0,-sy),(0,1,0),(sy,0,cy)))@np.array(((1,0,0),(0,cx,sx),(0,-sx,cx)))


def turn(angle):
    c,s=math.cos(angle),math.sin(angle)
    return np.array(((c,-s),(s,c)))


def case_path(root,relative):
    path=root
    for part in relative.replace('\\','/').split('/'):
        direct=path/part
        if direct.exists():path=direct;continue
        if not path.is_dir():return None
        path=next((p for p in path.iterdir() if p.name.lower()==part.lower()),None)
        if path is None:return None
    return path if path.is_file() else None


class Assets:
    def __init__(self,config,cache):
        self.roots=[Path(x[5:].strip('"')) for x in config.read_text().splitlines() if x.startswith('data=')]
        self.cache=cache;self.cache.mkdir(parents=True,exist_ok=True)
        self.models={};self.sources={};self.archives=[]
        self.tool='/Applications/OpenMW.app/Contents/MacOS/bsatool'
        for line in config.read_text().splitlines():
            if not line.startswith('fallback-archive='):continue
            name=line.split('=',1)[1]
            path=next((p for root in reversed(self.roots) if (p:=case_path(root,name))),None)
            if path is None:raise FileNotFoundError(name)
            listing=subprocess.check_output([self.tool,'list',path],text=True)
            self.archives.append((path,{x.replace('\\','/').lower():x for x in listing.splitlines()}))

    def model(self,relative):
        relative='meshes/'+relative.replace('\\','/').lower()
        if relative in self.models:return self.models[relative]
        path=next((p for root in reversed(self.roots) if (p:=case_path(root,relative))),None)
        origin=str(path) if path else None
        if path is None:
            for archive,index in reversed(self.archives):
                if relative not in index:continue
                stat=archive.stat()
                cache_key=f'{archive.resolve()}:{stat.st_size}:{stat.st_mtime_ns}:{relative}'
                directory=self.cache/hashlib.sha256(cache_key.encode()).hexdigest()[:16]
                directory.mkdir(exist_ok=True)
                if not list(directory.iterdir()):
                    subprocess.run([self.tool,'extract',archive,index[relative],directory],check=True,stdout=subprocess.DEVNULL)
                path=next(p for p in directory.rglob('*') if p.is_file());origin=str(archive)+':'+index[relative];break
        if path is None:raise FileNotFoundError(relative)
        parts=[(tex,v[:,:3].copy(),f) for tex,v,f in surfaces(path,allow_untextured=True) if tex is not None]
        if not parts:raise ValueError('No rendered triangles: '+relative)
        self.models[relative]=parts
        self.sources[relative]={'source':origin,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
        return parts


def extra_data(paths,encoding):
    scales={};lands={}
    for path in paths:
        masters=[]
        for kind,fields,_ in records(path):
            d=dict(fields)
            if kind=='TES3':masters=[text(v,encoding) for k,v in fields if k=='MAST']
            elif kind=='CELL':
                _,refs=split_reference_fields(fields)
                for ref in refs:
                    r=dict(ref)
                    if 'FRMR' in r:scales[identity(struct.unpack('<I',r['FRMR'])[0],masters,path.name)]=struct.unpack('<f',r.get('XSCL',struct.pack('<f',1)))[0]
            elif kind=='LAND' and 'VHGT' in d:
                key=struct.unpack('<ii',d['INTV']);data=d['VHGT'];start=struct.unpack_from('<f',data)[0]
                values=np.array(struct.unpack_from('<4225b',data,4),float).reshape(65,65)
                values[:,0]=start+np.cumsum(values[:,0]);lands[key]=np.cumsum(values,axis=1)*8
    return scales,lands


def terrain(lands,xy):
    result=[]
    for x,y in xy:
        gx,gy=math.floor(x/8192),math.floor(y/8192);a=lands.get((gx,gy))
        if a is None:result.append(float('nan'));continue
        col,row=x/128-gx*64,y/128-gy*64;i,j=math.floor(col),math.floor(row);u,v=col-i,row-j
        sw,se=a[j,i:i+2];nw,ne=a[j+1,i:i+2]
        if (i+j)%2==0:z=sw+(se-sw)*u+(ne-se)*v if u>=v else sw+(ne-nw)*u+(nw-sw)*v
        else:z=sw+(se-sw)*u+(nw-sw)*v if u+v<1 else ne+(nw-ne)*(1-u)+(se-ne)*(1-v)
        result.append(z)
    return np.array(result)


def vertical(tris,xy,limit,highest=False):
    """Batch vertical ray intersections, retaining missing coverage as NaN."""
    a=tris[:,0];u=tris[:,1]-a;v=tris[:,2]-a;det=u[:,0]*v[:,1]-u[:,1]*v[:,0]
    keep=abs(det)>1e-6;a,u,v,det=a[keep],u[keep],v[keep],det[keep]
    bounds=np.stack((a[:,:2],a[:,:2]+u[:,:2],a[:,:2]+v[:,:2]))
    bounds_lo,bounds_hi=bounds.min(0),bounds.max(0)
    out=[]
    for start in range(0,len(xy),32):
        points=xy[start:start+32]
        lo,hi=points.min(0),points.max(0)
        nearby=((bounds_hi>=lo-1e-6)&(bounds_lo<=hi+1e-6)).all(1)
        if not nearby.any():out.extend([float('nan')]*len(points));continue
        aa,uu,vv,dd=a[nearby],u[nearby],v[nearby],det[nearby]
        d=points[:,None,:]-aa[None,:,:2]
        p=(d[:,:,0]*vv[None,:,1]-d[:,:,1]*vv[None,:,0])/dd
        q=(uu[None,:,0]*d[:,:,1]-uu[None,:,1]*d[:,:,0])/dd
        z=aa[None,:,2]+p*uu[None,:,2]+q*vv[None,:,2]
        hit=(p>=-1e-6)&(q>=-1e-6)&(p+q<=1+1e-6)&(z>np.asarray(limit)[start:start+len(points),None])
        value=np.where(hit,z,-np.inf if highest else np.inf)
        value=value.max(1) if highest else value.min(1);value[~np.isfinite(value)]=np.nan;out.extend(value)
    return np.array(out)


def section(tris,z):
    selected=tris[(tris[:,:,2].min(1)<z)&(tris[:,:,2].max(1)>z)];out=[]
    for tri in selected:
        points=[]
        for a,b in zip(tri,np.roll(tri,1,axis=0)):
            if (a[2]>z)!=(b[2]>z):points.append((a+(b-a)*(z-a[2])/(b[2]-a[2])))
        if len(points)==2:out.append(points)
    return np.array(out)


def projected_distance(tris,xy):
    """Distance outside the union of projected triangles; call only for misses."""
    a=np.concatenate([tris[:,j,:2] for j in range(3)])
    b=np.concatenate([tris[:,(j+1)%3,:2] for j in range(3)])
    edge=b-a;den=np.maximum((edge*edge).sum(1),1e-12);result=[]
    for p in xy:
        t=np.clip(((p-a)*edge).sum(1)/den,0,1)
        result.append(float(np.linalg.norm(p-a-edge*t[:,None],axis=1).min()))
    return np.array(result)


def structural(obj):
    rid=obj.get('recordId','');model=obj.get('model','').replace('\\','/').lower()
    return obj.get('type')=='STAT' and (rid.startswith(('in_hlaalu_','in_velothi','in_de_shack_','rqcity_mages_bay')) or
        rid in ('t_de_sethla_i_stairs_m_01','t_de_sethla_i_ceiling_01','t_de_sethla_i_floor_01') or
        (rid.startswith('rqcity_') and any(x in rid for x in ('hall','stair','lucky_','fighters_entry_corner','fighters_wall_post')) and 'table' not in rid) or
        ('/i/' in '/'+model and any(x in rid for x in ('room','hall','stair'))))


def exterior(obj):
    rid=obj.get('recordId','')
    return obj.get('type')=='STAT' and rid.startswith(('ex_hlaalu_b_','ex_hlaalu_tower','ex_velothi_temple','ex_de_shack_',
        'rqcity_balmora_eight_plates','rqcity_balmora_lucky_lockup','rqcity_balmora_outfitter','rqcity_balmora_mages','rqcity_balmora_fighters'))


class Audit:
    def __init__(self,config,output):
        self.config={'path':str(config.resolve()),'sha256':hashlib.sha256(config.read_bytes()).hexdigest()}
        paths,encoding=config_files(config)
        self.objects,self.cells,self.groups,self.content=extract(paths,encoding)
        self.scales,self.lands=extra_data(paths,encoding)
        self.assets=Assets(config,output/'mesh_cache');self.parts={};self.errors=[]

    def placed(self,ref):
        key=ref['refId']
        if key not in self.parts:
            obj=self.objects[ref['recordId']];r=rotation(ref['position']);scale=self.scales.get(key,1)
            self.parts[key]=[(tex,(v*scale)@r.T+ref['position'][:3],f) for tex,v,f in self.assets.model(obj['model'])]
        return self.parts[key]

    def tris(self,ref):return np.concatenate([v[f] for tex,v,f in self.placed(ref)])

    def centre(self,ref):
        v=self.tris(ref).reshape(-1,3)
        return (v.min(0)+v.max(0))/2

    def threshold(self,ref):return float(self.tris(ref)[:,:,2].min())

    def door(self,ref):
        v=self.tris(ref).reshape(-1,3);centre=self.centre(ref)
        # Principal axis of the closed leaf/frame defines its plane; arrival
        # points choose the inward half-plane, not an approximate yaw angle.
        values,vectors=np.linalg.eigh(np.cov((v[:,:2]-centre[:2]).T))
        if values[-1]<values[0]*2:raise ValueError('Ambiguous door plane '+ref['refId'])
        return centre,vectors[:,-1],v[:,2].min()

    def pair(self,street):
        cell=street['destCell'];a=street['destinationPosition']
        choices=[r for r in self.groups[cell] if self.objects.get(r['recordId'],{}).get('type')=='DOOR' and 'destinationPosition'in r and not r.get('destCell')]
        if not choices:raise ValueError('No exterior return door in '+cell)
        return min(choices,key=lambda r:math.dist(a[:3],r['position'][:3]))

    def registration(self,street,inside):
        ec,ew,ez=self.door(street);ic,iw,iz=self.door(inside)
        delta=math.atan2(ew[1],ew[0])-math.atan2(iw[1],iw[0])
        inward=np.array(street['destinationPosition'][:2])-ic[:2]
        outside=np.array(inside['destinationPosition'][:2])-ec[:2]
        if min(np.linalg.norm(inward),np.linalg.norm(outside))<12:raise ValueError('Door approach too short to resolve facing')
        rotations=[turn(delta),turn(delta+math.pi)]
        r=min(rotations,key=lambda r:float((inward@r.T)@outside))
        return r,ec[:2]-ic[:2]@r.T,ez-iz

    def measure(self,room,levels,body,r,offset,dz,spacing,ground_at=None,min_area=8192):
        """Shared floor/ceiling/roof sampler for single-town and world audits."""
        ground_at=ground_at or (lambda xy:terrain(self.lands,xy))
        floor_rows=[]
        for level,triangles in sorted(levels.items()):
            floor=np.array(triangles);area=np.cross(floor[:,1]-floor[:,0],floor[:,2]-floor[:,0])[:,2].sum()/2
            if area<min_area:continue  # individual stair treads are not storeys
            lo,hi=floor.reshape(-1,3).min(0),floor.reshape(-1,3).max(0)
            x=np.arange(math.floor(lo[0]/spacing)*spacing+spacing/2,hi[0],spacing)
            y=np.arange(math.floor(lo[1]/spacing)*spacing+spacing/2,hi[1],spacing)
            if not len(x) or not len(y):continue
            xy=np.array([(a,b)for a in x for b in y]);limit=np.full(len(xy),lo[2]-2.)
            z=vertical(floor,xy,limit);keep=np.isfinite(z);xy,z=xy[keep],z[keep]
            if not len(xy):continue
            ceil=vertical(room,xy,z+2);world_xy=xy@r.T+offset;ground=ground_at(world_xy)
            roof=vertical(body,world_xy,np.full(len(xy),-100000.),highest=True)
            above=np.isfinite(ceil)&np.isfinite(ground)&(ceil+dz>ground+32)
            outside=above&(~np.isfinite(roof));high=above&np.isfinite(roof)&(ceil+dz>roof+24)
            miss_distance=np.zeros(len(xy));miss_distance[outside]=projected_distance(body,world_xy[outside])
            severe=outside&(miss_distance>128)
            floor_rows.append({'localZ':level,'worldFloorZ':round(float(np.median(z)+dz),2),'samples':len(xy),
                'aboveTerrain':int(above.sum()),'outsideRoofFootprint':int(outside.sum()),'ceilingAboveRoof':int(high.sum()),
                'missingCeiling':int((~np.isfinite(ceil)).sum()),'missingGround':int((~np.isfinite(ground)).sum()),'maxRoofOverrun':round(float(np.max((ceil+dz-roof)[high])),2) if high.any() else 0,
                'severeOutside':int(severe.sum()),'maxFootprintMissDistance':round(float(miss_distance.max()),2),
                'roofOver64':int((high&(ceil+dz>roof+64)).sum()),
                'floorTriangles':floor.tolist(),'worldSamples':np.column_stack((world_xy,z+dz)).tolist(),
                'outsideMask':outside.tolist(),'severeMask':severe.tolist(),'highMask':high.tolist(),'roofOutline':section(body,float(np.median(z)+dz+80)).tolist()})
        return floor_rows

    def run(self,spacing=64,cells=None):
        street=defaultdict(list);shells=[]
        for cell,refs in self.groups.items():
            if not cell.startswith('@exterior:'):continue
            for ref in refs:
                obj=self.objects.get(ref['recordId'],{})
                if obj.get('type')=='DOOR' and ref.get('destCell','').startswith('balmora,'):street[ref['destCell']].append(ref)
                if exterior(obj):shells.append(ref)
        results=[]
        for cell,doors in sorted(street.items()):
            if cells and cell not in cells:continue
            row={'cell':cell,'displayName':self.cells[cell]['name'],'cellSource':self.cells[cell]['source'],
                 'status':'UNTESTED native visual','doors':[]}
            try:
                pairs=[(d,self.pair(d))for d in sorted(doors,key=lambda d:d['position'][2])]
                row['doorPairDistances']=[]
                for (a,b),(c,d) in combinations(pairs,2):
                    ec=self.centre(a);ic=self.centre(b);fc=self.centre(c);jc=self.centre(d)
                    outside=float(np.linalg.norm(fc[:2]-ec[:2]));inside=float(np.linalg.norm(jc[:2]-ic[:2]))
                    exterior_rise=self.threshold(c)-self.threshold(a);interior_rise=self.threshold(d)-self.threshold(b)
                    row['doorPairDistances'].append({'street':[a['refId'],c['refId']],
                        'inside':[b['refId'],d['refId']],'exteriorXY':round(outside,2),'interiorXY':round(inside,2),
                        'horizontalDifference':round(inside-outside,2),'exteriorRise':round(exterior_rise,2),
                        'interiorRise':round(interior_rise,2),'riseDifference':round(interior_rise-exterior_rise,2)})
                r,offset,dz=self.registration(*pairs[0]);row['registration']={'rotation':r.tolist(),'offset':offset.tolist(),'dz':dz}
                matched={}
                for d,i in pairs:
                    centre=self.centre(d);ic=self.centre(i);predicted=np.r_[ic[:2]@r.T+offset,ic[2]+dz]
                    candidates=[]
                    for shell in shells:
                        if math.dist(shell['position'][:2],centre[:2])>2500:continue
                        lines=section(self.tris(shell),centre[2])
                        if not len(lines):
                            # A roof hatch can be above every wall cross-section.
                            mesh=self.tris(shell);roof=vertical(mesh,np.array([centre[:2]]),np.array([-100000.]),True)
                            distance=0. if np.isfinite(roof[0]) else float(projected_distance(mesh,np.array([centre[:2]]))[0])
                        else:
                            a=lines[:,0,:2];edge=lines[:,1,:2]-a;den=(edge*edge).sum(1)
                            t=np.clip(((centre[:2]-a)*edge).sum(1)/np.maximum(den,1e-9),0,1)
                            distance=float(np.linalg.norm(centre[:2]-a-edge*t[:,None],axis=1).min())
                        candidates.append((distance,shell))
                    candidates.sort(key=lambda x:x[0])
                    if not candidates or candidates[0][0]>160:raise ValueError('No nearby facade for '+d['refId'])
                    distance,shell=candidates[0];matched[shell['refId']]=shell
                    row['doors'].append({'street':d['refId'],'inside':i['refId'],'shell':shell['refId'],
                        'streetSource':d['source'],'insideSource':i['source'],
                        'insideCentre':ic.tolist(),'streetCentre':centre.tolist(),
                        'shellModel':shell['recordId'],'facadeDistance':round(distance,2),
                        'nextFacadeDistance':round(candidates[1][0],2) if len(candidates)>1 else None,
                        'xyResidual':round(float(np.linalg.norm(predicted[:2]-centre[:2])),2),'zResidual':round(self.threshold(i)+dz-self.threshold(d),2)})
                # The temple is a compound shell: include its touching second
                # building explicitly, rather than treating the entry body alone.
                if cell=='balmora, temple':
                    for shell in shells:
                        if shell['recordId'].startswith('ex_velothi_temple') and any(math.dist(shell['position'][:2],s['position'][:2])<2200 for s in list(matched.values())):matched[shell['refId']]=shell
                walls=[];levels=defaultdict(list)
                for ref in self.groups[cell]:
                    if not structural(self.objects.get(ref['recordId'],{})):continue
                    for tex,v,f in self.placed(ref):
                        tris=v[f];walls.append(tris)
                        if not ('floor'in tex.lower() or 'dirtroad'in tex.lower() or
                                ('velothi'in ref['recordId'] and 'wall_adobe'in tex.lower())):continue
                        n=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0])
                        for tri,normal in zip(tris,n):
                            if normal[2]<=0 or np.ptp(tri[:,2])>1:continue
                            levels[round(float(tri[:,2].mean())/8)*8].append(tri)
                if not walls or not levels:raise ValueError('No supported structural floor meshes')
                room=np.concatenate(walls);body=np.concatenate([self.tris(s)for s in matched.values()])
                floor_rows=self.measure(room,levels,body,r,offset,dz,spacing)
                row['floors']=floor_rows;row['shells']=[{'refId':s['refId'],'recordId':s['recordId']}for s in matched.values()]
                row['doorMismatch']=any(d['xyResidual']>32 or abs(d['zResidual'])>32 for d in row['doors'][1:])
                row['roofMissSamples']=sum(f['outsideRoofFootprint']for f in floor_rows)
                row['roofHighSamples']=sum(f['ceilingAboveRoof']for f in floor_rows)
                row['severeOutside']=sum(f['severeOutside']for f in floor_rows)
                row['roofOver64']=sum(f['roofOver64']for f in floor_rows)
                row['geometricStatus']='REVIEW' if row['doorMismatch'] or row['roofMissSamples'] or row['roofHighSamples'] else 'SAMPLED FIT'
            except (ValueError,FileNotFoundError,KeyError,StopIteration) as e:
                row['error']=str(e);row['geometricStatus']='UNRESOLVED'
            results.append(row)
            print(row['cell'],row['geometricStatus'],row.get('roofMissSamples'),row.get('roofHighSamples'),row.get('error',''),flush=True)
        return {'auditVersion':1,'config':self.config,'content':self.content,'assets':self.assets.sources,'spacing':spacing,
                'limits':{'registrationXYUncertainty':128,'registrationZUncertainty':64,
                          'note':'Coincident door planes are an audit anchor, not proof of canonical room placement. Entry reveals/setbacks can differ. Threshold minimum-Z is not a comparable walking datum for mixed horizontal trapdoors and vertical doors. Floor levels can include landings, not only storeys. Wood-only floors, all windows, player walking and native appearance are not certified.'},'cells':results}


def export(result,output,figures=False):
    (output/'fit.json').write_text(json.dumps(result,ensure_ascii=False,indent=2))
    summary={k:v for k,v in result.items() if k!='cells'};summary['cells']=[]
    for cell in result['cells']:
        row={k:v for k,v in cell.items() if k!='floors'}
        row['floors']=[{k:v for k,v in f.items() if k not in ('floorTriangles','worldSamples','outsideMask','severeMask','highMask','roofOutline')}for f in cell.get('floors',[])]
        summary['cells'].append(row)
    (output/'summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2))
    with (output/'summary.csv').open('w',newline='') as file:
        writer=csv.writer(file);writer.writerow(('cell','geometric_status','street_doors','floor_levels_sampled','max_pair_xy_difference','max_pair_threshold_rise_difference','roof_miss_over128_samples','ceiling_over64_samples','native_visual'))
        for c in result['cells']:
            pairs=c.get('doorPairDistances',[])
            writer.writerow((c['cell'],c['geometricStatus'],len(c['doors']),len(c.get('floors',[])),
                max((abs(p['horizontalDifference'])for p in pairs),default=0),max((abs(p['riseDifference'])for p in pairs),default=0),
                c.get('severeOutside'),c.get('roofOver64'),'UNTESTED'))
    if figures:draw_plans(result,output/'plans.jpg')


def draw_plans(result,path):
    from PIL import Image,ImageDraw,ImageFont
    labels={"balmora, nerano manor":"Поместье Нерано","balmora, hlaalo manor":"Поместье Хлаало",
            "balmora, morag tong guild":"Гильдия Мораг Тонг","balmora, tyravel manor":"Поместье Тиравела"}
    font=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',27)
    small=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',20)
    image=Image.new('RGB',(1840,1570),'#f4f0e8');draw=ImageDraw.Draw(image)
    draw.text((24,14),'Балмора: планы из геометрии моделей',font=font,fill='#222222')
    draw.text((24,54),'Синий — внутренний пол; оранжевый — наружные стены на 80 ед. выше этого пола.',font=small,fill='#333333')
    draw.text((24,83),'Красный — пробы более чем в 128 ед. за проекцией корпуса. Привязка к нижнему входу приближённая.',font=small,fill='#333333')
    cells={c['cell']:c for c in result['cells']}
    for n,(cid,label) in enumerate(labels.items()):
        if cid not in cells:continue
        c=cells[cid];floor=max(c['floors'],key=lambda f:f['severeOutside']);r=np.array(c['registration']['rotation']);offset=np.array(c['registration']['offset'])
        tris=np.array(floor['floorTriangles'])[:,:,:2];outline=np.array(floor['roofOutline'])
        if len(outline):outline=(outline[:,:,:2]-offset)@r
        samples=(np.array(floor['worldSamples'])[:,:2]-offset)@r;mask=np.array(floor['severeMask'])
        anchor=np.array(c['doors'][0]['insideCentre'][:2]);points=np.vstack((tris.reshape(-1,2),anchor))
        if len(outline):points=np.concatenate((points,outline.reshape(-1,2)))
        lo,hi=points.min(0),points.max(0);scale=min(820/max(hi[0]-lo[0],1),590/max(hi[1]-lo[1],1));centre=(lo+hi)/2
        x=20+(n%2)*920;y=140+(n//2)*710
        draw.text((x+12,y),label,font=font,fill='#222222')
        def pixel(a):return (a-centre)*[scale,-scale]+[x+440,y+350]
        for a in np.arange(math.floor(lo[0]/256)*256,hi[0]+1,256):
            p=pixel(np.array(((a,lo[1]),(a,hi[1]))));draw.line([tuple(v)for v in p],fill='#dcd5c8')
        for b in np.arange(math.floor(lo[1]/256)*256,hi[1]+1,256):
            p=pixel(np.array(((lo[0],b),(hi[0],b))));draw.line([tuple(v)for v in p],fill='#dcd5c8')
        for tri in tris:draw.polygon([tuple(p)for p in pixel(tri)],fill='#c7dbe5')
        for line in outline:draw.line([tuple(p)for p in pixel(line)],fill='#b66b17',width=4)
        for p in pixel(samples[mask]):draw.ellipse((p[0]-3,p[1]-3,p[0]+3,p[1]+3),fill='#ad332c')
        p=pixel(anchor);draw.ellipse((p[0]-6,p[1]-6,p[0]+6,p[1]+6),fill='#202020')
        draw.text((x+12,y+655),f"Сетка 256 ед.; пол Z={floor['localZ']}; чёрная точка — нижний вход.",font=small,fill='#555555')
    draw.text((24,1540),'Это расчётные схемы, не скриншоты игры и не окончательная приёмка здания.',font=small,fill='#333333')
    image.save(path,quality=93)


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--config',type=Path,default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    p.add_argument('--output',type=Path,required=True);p.add_argument('--spacing',type=int,default=64)
    p.add_argument('--cells',nargs='+');p.add_argument('--figures',action='store_true');args=p.parse_args()
    if args.spacing<=0:p.error('--spacing must be positive')
    args.output.mkdir(parents=True,exist_ok=True);result=Audit(args.config,args.output).run(args.spacing,args.cells)
    export(result,args.output,args.figures)
    print('Wrote',args.output/'fit.json')


if __name__=='__main__':main()
