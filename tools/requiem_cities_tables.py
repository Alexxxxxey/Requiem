"""Shared Requiem Cities furniture profiles and closed dining meshes."""
from collections import Counter,defaultdict

ROUND_TABLE='rqcity_eight_plates_round_table'
ROUND_TABLE_RISE=10
COUNTER_CAP='rqcity_eight_plates_counter_cap'
COUNTER_MESHES={COUNTER_CAP:r'rqcity\eight_plates_counter_cap.nif'}
TABLE_MESHES={
    'rqcity_dining_table_02':r'rqcity\rqcity_dining_table_02.nif',
    'rqcity_dining_table_04':r'rqcity\rqcity_dining_table_04.nif',
    ROUND_TABLE:r'rqcity\eight_plates_round_table.nif',
}


def dining_table(source,raise_top=0):
    import numpy as np
    from build_requiem_cities_side_room import surfaces,encode_model
    groups=defaultdict(list);positions=[];triangles=[];textures=[];offset=0
    for tex,v,f in surfaces(source):
        if not tex:continue
        groups[tex].append((v,f));positions.extend(v[:,:3]);triangles.extend(f+offset)
        textures.extend([tex]*len(f));offset+=len(v)
    xyz,indices=np.unique(np.round(positions,4),axis=0,return_inverse=True)
    faces=indices[np.array(triangles)];edges=defaultdict(list)
    for n,face in enumerate(faces):
        for a,b in zip(face,np.roll(face,-1)):edges[tuple(sorted((int(a),int(b))))].append((int(a),int(b),textures[n]))
    boundary={key:rows[0] for key,rows in edges.items() if len(rows)==1}
    while boundary:
        _,(first,current,texture)=boundary.popitem();loop=[first,current];materials=[texture]
        while current!=first:
            match=next(((key,row) for key,row in boundary.items() if current in key),None)
            if match is None:raise ValueError('Open/nonmanifold native table boundary')
            key,(a,b,tex)=match;boundary.pop(key);current=b if a==current else a
            loop.append(current);materials.append(tex)
        loop=loop[:-1]
        # Fill the opening in reverse winding to its adjacent original face.
        points=xyz[loop[::-1]];centre=points.mean(0)
        normal=sum((np.cross(a-centre,b-centre) for a,b in zip(points,np.roll(points,-1,axis=0))),np.zeros(3))
        length=np.linalg.norm(normal)
        if length<1e-8:raise ValueError('Degenerate table opening')
        normal/=length;axes=np.argsort(abs(normal))[:2]
        # Native openings are the tabletop underside and small joinery ends.
        rows=np.column_stack((np.vstack((centre,points)),np.tile(normal,(len(points)+1,1)),
                              np.vstack((centre,points))[:,axes]/64,np.ones((len(points)+1,4))))
        fs=np.array([(0,n+1,(n+1)%len(points)+1) for n in range(len(points))])
        groups[Counter(materials).most_common(1)[0][0]].append((rows,fs))
    if raise_top:
        for parts in groups.values():
            for v,f in parts:v[:,:3]=np.round(v[:,:3],4)
        low,high=min(v[:,2].min() for parts in groups.values() for v,f in parts),max(v[:,2].max() for parts in groups.values() for v,f in parts)
        scale=1+raise_top/(high-low)
        for parts in groups.values():
            for v,f in parts:
                v[:,2]=low+(v[:,2]-low)*scale
                v[:,5]/=scale;v[:,3:6]/=np.linalg.norm(v[:,3:6],axis=1)[:,None]
    for tex,parts in list(groups.items()):groups[None].extend(parts)
    return encode_model(groups,'Requiem Cities closed dining table')


def counter_cap():
    from build_requiem_cities_inn_hall import box
    from build_requiem_cities_side_room import encode_model
    groups=defaultdict(list)
    box(groups,(0,-32,-33.02),(1.5,32,33.02),'Tx_wood_oldwood.tga',64)
    return encode_model(groups,'Eight Plates counter end panel')


if __name__=='__main__':
    import argparse
    from pathlib import Path
    from requiem_cities_lucky_study import ROUND,SMALL,TABLE_MESHES as LUCKY_MESHES
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path)
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    source={p.name.lower():p for p in args.source.iterdir()}
    meshes={**TABLE_MESHES,**LUCKY_MESHES,**COUNTER_MESHES}
    native={'rqcity_dining_table_02':'02','rqcity_dining_table_04':'04',ROUND:'06',SMALL:'05',ROUND_TABLE:'06'}
    root=Path(__file__).resolve().parents[1]/'optional/requiem_cities/meshes'
    for base,path in meshes.items():
        result=counter_cap() if base==COUNTER_CAP else dining_table(source['furn_de_table_'+native[base]+'.nif'],ROUND_TABLE_RISE if base==ROUND_TABLE else 0)
        target=root/path.replace('\\','/')
        if args.check:assert target.read_bytes()==result,base
        else:target.write_bytes(result)
        print('PASS',base)
