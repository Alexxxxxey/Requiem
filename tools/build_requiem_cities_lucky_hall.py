"""Fit the three-bay Hlaalu bend between the Lucky Lockup’s two modular wings."""
import argparse
from collections import defaultdict
from pathlib import Path

import numpy as np

from build_requiem_cities_lucky_exterior import check as check_exterior, model as exterior_model
from build_requiem_cities_inn_hall import box, fan
from build_requiem_cities_side_room import cut, encode_model, surfaces
from requiem_cities_lucky_study import angled, mitre, straight, FLOOR, MESH, SHELL_MESH, ROUND, SMALL, TABLE_MESHES

OUTPUT = Path(__file__).resolve().parents[1] / 'optional/requiem_cities/meshes' / MESH.replace(chr(92), '/')


def connector_point(x,y,row,left):
    v = row+.5-y/FLOOR
    start,end = (angled(0,v),mitre(v)) if left else (mitre(v),straight(0,v))
    t = 1+x/128 if left else x/128
    return np.asarray(start)*(1-t)+np.asarray(end)*t


def model(source):
    # Like OAAB room 26, the joint turns between the two stock grids.
    # Split the native tile at its middle so the front and rear walls follow
    # the actual exterior mitre, with an unmodified depth at both open ends.
    groups=defaultdict(list)
    for row in (-1,0,1):
        name='in_hlaalu_room_center' if row==0 else 'in_hlaalu_room_side'
        for texture,vertices,faces in surfaces(source/(name+'.nif')):
            src=vertices.copy()
            if row==1:
                src[:,[0,1,3,4]] *= -1
            for left in (True,False):
                pieces=[tri for face in src[faces] for tri in fan(cut(face,0,0,left))]
                if not pieces:
                    continue
                v,indices=np.unique(np.concatenate(pieces),axis=0,return_inverse=True)
                mapped=v.copy()
                for i,vertex in enumerate(v):
                    x,y=vertex[:2]
                    here=connector_point(x,y,row,left)
                    gradient=np.column_stack((connector_point(x+1,y,row,left)-here,
                                              connector_point(x,y+1,row,left)-here))
                    normal=np.r_[np.linalg.solve(gradient.T,vertex[3:5]),vertex[5]]
                    mapped[i,:2]=here
                    mapped[i,3:6]=normal/max(1e-9,np.linalg.norm(normal))
                mapped[:,2]+=123
                for level in (0,1):
                    placed=mapped.copy()
                    placed[:,2]+=level*FLOOR
                    groups[texture].append((placed,indices.reshape(-1,3)))

    # The square chase meets the masonry behind the hearth and the outlet
    # in the exterior roof. It stays against the rear wall on both upper floors.
    x,y=straight(.88,-1)
    box(groups,(x-18,y-39,FLOOR),(x+18,y-8,3*FLOOR-10),'Tx_hlaalu_wall2_01.tga')
    return encode_model(groups,'Lucky Lockup - three-bay interior bend')


def check_connector(path):
    from build_requiem_cities_eight_plates import ray
    for solid in (True,False):
        tris=np.concatenate([v[f,:3] for tex,v,f in surfaces(path) if (tex is None)==solid])
        for level in (0,1):
            for row in (-1,0,1):
                for x in (-127,-60,60,127):
                    xy=connector_point(x,0,row,x<0)
                    hits=ray(tris,np.r_[xy,level*FLOOR+56],np.array([0.,0.,-1.]))
                    assert hits and abs(hits[0][0]-56)<.02,(solid,row,level,xy)


from requiem_cities_tables import dining_table


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='directory with the extracted vanilla room, stair and table NIFs')
    parser.add_argument('--check', action='store_true')
    parser.add_argument('--chimney', type=Path, help='Tamriel Data tr_ex_hla_chimney_01.nif')
    args = parser.parse_args()
    resources = {OUTPUT: model(args.source),
                 OUTPUT.parent/Path(SHELL_MESH.replace(chr(92),'/')).name:
                     exterior_model(args.source, args.chimney or args.source/'tr_ex_hla_chimney_01.nif')}
    for base, native in ((ROUND, 'furn_de_table_06.nif'), (SMALL, 'furn_de_table_05.nif')):
        path = OUTPUT.parent / TABLE_MESHES[base].split('\\')[-1]
        resources[path] = dining_table(args.source / native)
    for path, data in resources.items():
        if args.check:
            if path.read_bytes() != data:
                raise SystemExit(f'Shipped mesh differs from rebuild: {path}')
        else:
            path.write_bytes(data)
    if args.check:
        check_exterior(OUTPUT.parent / Path(SHELL_MESH.replace(chr(92),'/')).name, args.source)
        check_connector(OUTPUT)
