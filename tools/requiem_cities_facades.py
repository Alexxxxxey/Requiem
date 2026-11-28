"""Street elevations of the two Balmora guilds, in the vanilla Hlaalu kit."""
from collections import defaultdict
import math

import numpy as np

from requiem_cities_bay import OUTER_DEPTH, OUTER_RADIUS, SETBACK, WINDOW_ANGLE

from requiem_cities_mages_guild import STOREY_RISE

WALL = 'Tx_hlaalu_wall2_01.tga'
BASE = 'Tx_hlaalu_wall2_03.tga'
EDGE = 'Tx_hlaalu_topedge_02.tga'
REVEAL = 'Tx_hlaalu_sideedge_01.tga'
ROOF = 'Tx_hlaalu_wall2_02.tga'
BAY_X = 266
DOOR_X = -271
SPLICE_Z = 202
# Native Hlaalu houses trim ten units off each side of a right-angle corner.
CORNER_TRIM = 10.
CORNER_REPEAT = 256.


def fit_corner_trims(corners, outline, offsets):
    """Find the native-width corner spans and align each flared band below them."""
    edges = np.roll(corners,-1,axis=0)-corners
    edges /= np.linalg.norm(edges,axis=1)[:,None]
    trims = {}
    for i,corner in enumerate(corners):
        incoming,outgoing = edges[i-1],edges[i]
        turn = incoming[0]*outgoing[1]-incoming[1]*outgoing[0]
        if abs(incoming@outgoing)>.001 or turn<.999:
            continue
        start = corner-CORNER_TRIM*incoming
        end = corner+CORNER_TRIM*outgoing
        across = end-start
        t = (outline-start)@across/(across@across)
        gap = np.linalg.norm(outline-(start+t[:,None]*across),axis=1)
        selected = (gap<.001)&(t>=-.0001)&(t<=1.0001)
        # Follow the full corner's bisector, keeping the wood the same width
        # on both the wall and the wider foundation below its cornice.
        offsets[selected] = outgoing-incoming
        for index in np.flatnonzero(selected & np.roll(selected,-1)):
            trims[int(index)] = np.clip(t[[index,(index+1)%len(t)]],0,1)
    return trims


def lengthwise_shell(common, cut):
    """Insert one storey along the exact wall section, leaving only the real roof."""
    groups = defaultdict(list)
    for tex,parts in common.items():
        vertices = []

        def fan(polygon):
            for k in range(1,len(polygon)-1):
                a,b,c = polygon[[0,k,k+1]]
                if np.linalg.norm(np.cross(b[:3]-a[:3],c[:3]-a[:3])) > 1e-5:
                    vertices.extend((a,b,c))

        for v,faces in parts:
            for face in v[faces]:
                wood_gradient = None
                if tex == REVEAL and np.ptp(face[:,2])>1:
                    # Native corner timber runs along U. Continue its original
                    # mapping through the inserted storey, including the old top.
                    edges=face[1:,:3]-face[0,:3]
                    wood_gradient=np.linalg.lstsq(edges,face[1:,6:8]-face[0,6:8],rcond=None)[0][2]
                fan(cut(face,2,SPLICE_Z,True))
                top = cut(face,2,SPLICE_Z,False)
                if len(top):
                    top[:,2] += STOREY_RISE
                    if wood_gradient is not None:
                        top[:,6:8] += STOREY_RISE*wood_gradient
                    fan(top)
                # The directed intersection of an outward-facing triangle gives
                # the rim in winding order, including the native collision hull.
                lower = face[:,2] <= SPLICE_Z
                if lower.all() or not lower.any():
                    continue
                ends = {}
                for i in range(3):
                    j = (i+1)%3
                    if lower[i] != lower[j]:
                        a,b = face[[i,j]]
                        ends[bool(lower[i])] = a+(b-a)*((SPLICE_Z-a[2])/(b[2]-a[2]))
                left,right = ends[False],ends[True]
                lower_edge=np.array([left,right])
                middle=lower_edge.copy()
                middle[:,2]+=STOREY_RISE/2
                upper_edge=lower_edge.copy()
                upper_edge[:,2]+=STOREY_RISE
                # The original plaster has a dark lip painted along its top.
                # Return through the plaster portion of the UV sheet without
                # introducing another painted roof across the middle of the wall.
                if wood_gradient is not None:
                    middle[:,6:8] += STOREY_RISE/2*wood_gradient
                    upper_edge[:,6:8] += STOREY_RISE*wood_gradient
                elif tex and 'wall2' in tex.lower():
                    middle[:,7]=np.floor(lower_edge[:,7])+.86
                else:
                    middle[:,7]+=.50
                for a,b in ((lower_edge,middle),(middle,upper_edge)):
                    fan(np.array([a[0],a[1],b[1],b[0]]))
        if vertices:
            v,indices=np.unique(vertices,axis=0,return_inverse=True)
            groups[tex].append((v,indices.reshape(-1,3)))
    return groups


class Elevation:
    def __init__(self, groups, vanilla, surfaces):
        self.groups = groups
        self.vanilla = vanilla
        self.surfaces = surfaces
        self.models = {}

    def grid(self, texture, rows, uv=None, solid=True, reverse=False):
        """Rows run from the foot to the crown and left to right across the street."""
        points=np.asarray(rows,dtype=float)
        if texture in (WALL,BASE) and uv is None:
            # Mirror the plaster grain at intervals without wrapping over its
            # painted roof edge. Subdivide tall panels at the turning points.
            dense=[points[0]]
            for a,b in zip(points,points[1:]):
                low,high=a[:,2].mean(),b[:,2].mean()
                for plane in range(math.floor(low/128+1)*128,math.ceil(high/128)*128,128):
                    dense.append(a+(b-a)*((plane-low)/(high-low)))
                dense.append(b)
            points=np.array(dense)
        h,w,_=points.shape
        tangent=np.gradient(points,axis=1)
        rise=np.gradient(points,axis=0)
        normals=np.cross(tangent,rise)
        normals/=np.maximum(np.linalg.norm(normals,axis=2,keepdims=True),1e-9)
        if reverse:
            normals*=-1
        if uv is None:
            length=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points[-1],axis=0),axis=1))]
            uv=np.empty((h,w,2))
            uv[:,:,0]=length/256
            if texture in (WALL,BASE):
                uv[:,:,1]=.14+.72*np.abs((points[:,:,2]/128)%2-1)
            else:
                uv[:,:,1]=-points[:,:,2]/64
        v=np.column_stack((points.reshape(-1,3),normals.reshape(-1,3),
                           np.asarray(uv).reshape(-1,2),np.ones((h*w,4))))
        idx=np.arange(h*w).reshape(h,w)
        a,b,c,d=idx[:-1,:-1],idx[:-1,1:],idx[1:,1:],idx[1:,:-1]
        faces=np.stack((a,b,c,a,c,d),axis=-1).reshape(-1,3)
        if reverse:
            faces=faces[:,::-1]
        self.groups[texture].append((v,faces))
        if solid:
            self.groups[None].append((v,faces))

    def fit(self, model, point, heading=0, scale=(1,1,1), solid=False):
        """Mount an original piece, keeping its UVs, winding and texture names."""
        if model not in self.models:
            self.models[model]=list(self.surfaces(self.vanilla/(model+'.nif')))
        c,s=math.cos(heading),math.sin(heading)
        rot=np.array([[c,-s,0],[s,c,0],[0,0,1]])
        for tex,src,faces in self.models[model]:
            if tex is None and not solid:
                continue
            v=src.copy()
            v[:,:3]=(v[:,:3]*scale)@rot.T+point
            n=(v[:,3:6]/scale)@rot.T
            v[:,3:6]=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
            self.groups[tex].append((v,faces))

    def cornice(self, rows, levels=None):
        """Run the stock horizontal courses along the edge, not its world Z."""
        points=np.asarray(rows,dtype=float)
        along=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points[0],axis=0),axis=1))]/256
        if levels is None:
            across=np.r_[0,np.cumsum(np.mean(np.linalg.norm(np.diff(points,axis=0),axis=2),axis=1))]
            levels=1-across/across[-1]
        uv=np.empty(points.shape[:2]+(2,))
        uv[:,:,0]=along[-1]-along+.0017
        uv[:,:,1]=np.asarray(levels)[:,None]
        self.grid(EDGE,points,uv)

    def pole(self, x,y,z,half_width,radius):
        self.fit('ex_hlaalu_pole_01',(x,y,z),math.pi/2,(radius/11.6,half_width/67.7,radius/11.6))

    def banner(self, texture, x, y, z, width, height):
        """A woven pennant hung on a timber rail, with a separate reverse face."""
        us=np.linspace(0,1,17)
        rows=[]; uv=[]
        for t in np.linspace(1,0,13):
            pts=[]
            for u in us:
                # A gently scalloped top and a pointed hem, without painted shadows.
                fold=(2.7*math.sin(u*5*math.pi)+1.2*math.sin(u*9*math.pi))*(.55+.45*t)
                bottom=height*(1-.13*abs(2*u-1))
                pts.append((x+(u-.5)*width, y+fold-2*t,z-t*bottom))
            rows.append(pts);uv.append([(u,t) for u in us])
        self.grid(texture,rows,uv,solid=False)
        back=np.array(rows);back[:,:,1]+=1
        self.grid(texture,back,uv,solid=False,reverse=True)
        self.pole(x,y+1,z+2,width*.62,4.8)
        # The rod is held out from the wall on two short wooden pegs.
        for dx in (-width*.43,width*.43):
            self.fit('ex_hlaalu_pole_01',(x+dx,y+10,z+1),0,(.25,.19,.25))


def mages_bay(e):
    center=BAY_X+128
    ang=np.linspace(-math.pi/2,math.pi/2,25)
    # Stock first-generation roofs have a raised lip and taper at the outer
    # corners. Sample the actual street edge before fitting the bay roof.
    tris=np.concatenate([v[f,:3] for v,f in e.groups[None]])
    a=tris[:,0];u=tris[:,1]-a;v=tris[:,2]-a
    det=u[:,0]*v[:,1]-u[:,1]*v[:,0]
    up=det>.01
    a,u,v,det=a[up],u[up],v[up],det[up]
    def roof_height(x,y):
        dx,dy=x-a[:,0],y-a[:,1]
        p=(dx*v[:,1]-dy*v[:,0])/det;q=(u[:,0]*dy-u[:,1]*dx)/det
        hits=(p>=-1e-5)&(q>=-1e-5)&(p+q<=1+1e-5)
        return (a[:,2]+u[:,2]*p+v[:,2]*q)[hits].max()
    def arc(radius,depth,z,crown=0):
        row=[]
        for angle in ang:
            x=center+radius*math.sin(angle)
            height=(roof_height(x,-498)+z+crown*math.cos(angle)**2) if crown else z
            row.append((x,-511+SETBACK-depth*math.cos(angle),height))
        return row
    # The rounded corbel starts well above pedestrian clearance. Both floor
    # rims, the parapet and its sloping roof return into the parent shell.
    profile=[(139,12,-53,0),(152,58,-39,0),(167,96,-9,0),(176,116,6,0),
             (179,123,12,0),(179,123,19,0),(OUTER_RADIUS,OUTER_DEPTH,25,0),
             (OUTER_RADIUS,OUTER_DEPTH,222,0),(181,124,229,0),(181,124,236,0),(OUTER_RADIUS,OUTER_DEPTH,241,0),
             (OUTER_RADIUS,OUTER_DEPTH,-20,62),(182,125,-13,62),(182,125,-5,62),
             (174,114,0,62)]
    # Keep the original vertical bay and cornice outline. Its ends are no
    # longer pulled to the house corner; only the corrected texture mapping stays.
    rows=[arc(*p) for p in profile]
    for low,high in ((0,3),(6,7),(10,11)):
        e.grid(WALL,rows[low:high+1])
    for low,high in ((3,6),(7,10),(11,14)):
        e.cornice(rows[low:high+1],(.9995,.6665,.3335,.0005))
    pts=np.array(rows[-1])
    roof=[pts]
    for y,lift in ((-480,46),(-389,13),(-317,-3)):
        roof.append(np.array([(x,y,roof_height(x,y)+lift*math.cos(angle)**2)
                              for (x,_,_),angle in zip(pts,ang)]))
    roof_uv=[[(1.75-(x-48)/232,.45-(y+238)/320) for x,y,z in row] for row in roof]
    e.grid(ROOF,roof,roof_uv)
    # Stations and tangents follow the ellipse rather than a flat row of decals.
    for angle,z in ((0,101),(-WINDOW_ANGLE,361),(0,361),(WINDOW_ANGLE,361)):
        a=math.radians(angle)
        x=center+OUTER_RADIUS*math.sin(a);y=-511+SETBACK-OUTER_DEPTH*math.cos(a)
        heading=math.atan2(OUTER_DEPTH*math.sin(a),OUTER_RADIUS*math.cos(a))
        e.fit('ex_hlaalu_win_01',(x,y-3,z),heading,(1.06,.85,1.10))
    other=-270 if center>0 else 365
    e.fit('ex_hlaalu_win_01',(other,-560,358),scale=(1.12,1,1.12))
    e.fit('ex_hlaalu_win_01',(651,1,361),math.pi/2,(1,1,1))


def close_mages_parent_window(groups,cut):
    """Close the parent facade's old window behind the owned curved niche.

    Its projecting native frame would otherwise poke through the fitted bay.
    Clip the complete render/collision aperture and replace it with plain wall.
    """
    result=defaultdict(list);sample=None;largest=0
    for tex,parts in groups.items():
        triangles=[]
        for v,f in parts:
            for tri in v[f]:
                if tex==WALL and np.ptp(tri[:,1])<.01 and abs(tri[:,1].mean()+510.53)<.01:
                    centre=tri[:,:3].mean(0);area=np.linalg.norm(np.cross(tri[1,:3]-tri[0,:3],tri[2,:3]-tri[0,:3]))
                    if 260<centre[0]<450 and 20<centre[2]<202 and area>largest:sample=tri;largest=area
                pending=[tri];outside=[]
                for axis,lo,hi in ((0,320.,415.),(1,-600.,-450.),(2,20.,200.)):
                    for plane,keep_less in ((lo,False),(hi,True)):
                        rest=[]
                        for poly in pending:
                            discarded=cut(poly,axis,plane,not keep_less)
                            if len(discarded)>=3:outside.append(discarded)
                            retained=cut(poly,axis,plane,keep_less)
                            if len(retained)>=3:rest.append(retained)
                        pending=rest
                for poly in outside:
                    for n in range(1,len(poly)-1):
                        face=poly[[0,n,n+1]]
                        if np.linalg.norm(np.cross(face[1,:3]-face[0,:3],face[2,:3]-face[0,:3]))>1e-6:triangles.append(face)
        if triangles:
            v,idx=np.unique(np.concatenate(triangles),axis=0,return_inverse=True)
            result[tex].append((v,idx.reshape(-1,3)))
    assert sample is not None,'Missing native plain wall beside the old window'
    points=np.array([[320,-510.53,20],[415,-510.53,20],[415,-510.53,200],[320,-510.53,200]])
    mapping=np.linalg.solve(np.column_stack((sample[:,[0,2]],np.ones(3))),sample[:,6:8])
    uv=np.column_stack((points[:,[0,2]],np.ones(4)))@mapping
    v=np.column_stack((points,np.tile((0,-1,0),(4,1)),uv,np.ones((4,4))))
    faces=np.array([[0,1,2],[0,2,3]])
    result[WALL].append((v,faces));result[None].append((v,faces))
    return result


def fighters_portal_body(e):
    """One closed U-shaped volume, including the doorway returns and crown."""
    # The native plinth ends at -529.805. The projecting feet must reach that
    # same footing; closing them at -303 still leaves an unsupported overhang.
    profile=np.array([(-530,105,41),(-303,105,41),(-222,104,38),(-124,99,36),(-57,94,34),
                      (-39,92,34),(264,92,34),(489,92,34),(549,94,38),(572,89,38)])
    inner,back_y,lintel=70,-448,-48
    center=np.linspace(-inner,inner,13)
    foot=lambda x: 582+23*(1-(x/88)**4)

    def jamb(z,side,crown=False):
        w=82 if crown else np.interp(z,profile[:,0],profile[:,1])
        depth=35 if crown else np.interp(z,profile[:,0],profile[:,2])
        offsets=[(inner,-537),(inner+4,-550),(w-5,-521-depth),(w,-536),(w+6,-504)]
        if side<0:
            offsets.reverse()
        return np.array([(DOOR_X+side*x,-537 if crown else y,
                          foot(side*x) if crown else z) for x,y in offsets])

    def rear(front):
        result=front.copy();result[:,:,1]=back_y
        z=front[:,:,2]
        # The rear crown terminates just below the native roof. Keep the real
        # doorway's lintel elevation unchanged instead of leaving tall open fins.
        result[:,:,2]=np.where(z>lintel,
            lintel+(z-lintel)*(524-lintel)/(foot(front[:,:,0]-DOOR_X)-lintel),z)
        return result

    def plaster(rows,reverse=False):
        points=np.asarray(rows)
        seam=np.flatnonzero(np.all(abs(points[:,:,2]+303)<1e-6,axis=1))
        if points[:,:,2].min()<-303 and points[:,:,2].max()>-303 and len(seam):
            i=seam[0]
            plaster(points[:i+1],reverse);plaster(points[i:],reverse)
            return
        along=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points[-1],axis=0),axis=1))]/256
        uv=np.empty(points.shape[:2]+(2,));uv[:,:,0]=along
        if points[:,:,2].max()<=-303:
            # Stock front-foundation V stations, rather than plaster's mirrored
            # grain: the support continues the house's native foundation band.
            uv[:,:,1]=.0005+.999*(-points[:,:,2]-300.34561)/(529.80493-300.34561)
        else:
            uv[:,:,1]=.14+.72*np.abs((points[:,:,2]/128)%2-1)
        # Shared explicit stations keep all adjacent surface edges identical.
        e.grid(WALL,points,uv,reverse=reverse)

    levels=sorted(set(profile[:,0])|{lintel}|set(range(-512,573,128)))
    lower=[z for z in levels if z<=lintel]
    upper=[z for z in levels if z>=lintel]
    fronts={}
    for side in (-1,1):
        front=np.array([jamb(z,side) for z in lower]);back=rear(front)
        plaster(front);plaster(back,True)
        inside=-1 if side<0 else 0
        plaster(np.stack((front[:,inside],back[:,inside]),axis=1),side>0)
        bottom=np.stack((front[0],back[0]))
        e.grid(BASE,bottom,bottom[:,:,:2]/256,reverse=True)
        fronts[side]=front

    front=np.array([np.concatenate((jamb(z,-1),
        np.array([(DOOR_X+x,-537,z) for x in center[1:-1]]),jamb(z,1))) for z in upper])
    crown=np.concatenate((jamb(0,-1,True),
        np.array([(DOOR_X+x,-537,foot(x)) for x in center[1:-1]]),jamb(0,1,True)))
    front=np.concatenate((front,crown[None]))
    back=rear(front);back[-1,:,2]=524
    plaster(front);plaster(back,True)
    for side,column in ((-1,0),(1,-1)):
        outer=0 if side<0 else -1
        full_front=np.concatenate((fronts[side][:-1,outer],front[:,column]))
        full_back=rear(full_front[:,None])[:,0]
        full_back[-1,2]=524
        plaster(np.stack((full_front,full_back),axis=1),side<0)

    # The soffit, side returns and jambs share the same doorway boundary.
    soffit=np.array([[(DOOR_X+x,y,lintel) for x in center] for y in (-537,back_y)])
    e.grid(REVEAL,soffit,soffit[:,:,:2]/256,reverse=True)
    cap=np.tile(crown,(5,1,1))
    for row,y,rise in ((1,-554,7),(2,-554,13),(3,-490,14)):
        cap[row,:,1]=y;cap[row,:,2]+=rise
    cap[4,:,1]=back_y;cap[4,:,2]=524
    e.cornice(cap[:3])
    e.grid(ROOF,cap[2:],cap[2:,:,:2]/np.array([232,-320]))
    for i in (0,-1):
        points=cap[:,i]
        normals=np.tile((-1 if i==0 else 1,0,0),(len(points),1))
        uv=np.column_stack((-points[:,1]/256,.14+.72*(618-points[:,2])/128))
        vertices=np.column_stack((points,normals,uv,np.ones((len(points),4))))
        faces=np.array([(0,k,k+1) for k in range(1,len(points)-1)])
        if i==-1:
            faces=faces[:,::-1]
        e.groups[WALL].append((vertices,faces));e.groups[None].append((vertices,faces))


def fighters_portal(e):
    # In the common shell the opening is on the left. The finished Fighters
    # shell is reflected once, including its collision, about local X.
    fighters_portal_body(e)
    e.pole(DOOR_X,-550,-48,80,11.5)
    for dx in (-57,57):
        e.fit('ex_hlaalu_pole_01',(DOOR_X+dx,-526,-52),scale=(.63,.45,.63))
    for x,z in ((338,358),(136,351)):
        e.fit('ex_hlaalu_win_01',(x,-512,z),scale=(1.06,1,1.06))
    e.fit('ex_hlaalu_win_01',(491,1,361),math.pi/2)


def fit_fighters_shell(groups, cut, alley_only=False):
    """Extend plain wall/roof bands while keeping the doorway and windows rigid.

    The negative-X end gains one native bay; the rear gains128 units to cover
    the existing three-bay interior. Both bands miss all window glass and the
    complete entrance portal. Split at band boundaries so render/collision
    share the exact same continuous, piecewise-affine deformation.
    """
    bands=(((0,-342.,-310.,0.),(2,-303.,-267.,0.),(2,200.,300.,0.)) if alley_only else
           ((0,-32.,32.,-256.),(1,128.,192.,128.)))
    return fit_shell_bands(groups,cut,bands,alley_only)


def fit_shell_bands(groups,cut,bands,alley_only=False,preserve_glass_uv=False):
    """Shared split/remap for both owned guild exteriors, including collision."""
    result=defaultdict(list)
    for tex,parts in groups.items():
        for vertices,faces in parts:
            output=[]
            for tri in vertices[faces]:
                pieces=[tri]
                for axis,lo,hi,amount in bands:
                    if tex and 'glass' in tex.lower() and not alley_only:
                        assert tri[:,axis].max()<=lo or tri[:,axis].min()>=hi, \
                            'Expansion band would distort a window'
                    for plane in (lo,hi):
                        split=[]
                        for poly in pieces:
                            if poly[:,axis].min()<plane<poly[:,axis].max():
                                split.extend((cut(poly,axis,plane,True),
                                              cut(poly,axis,plane,False)))
                            else:
                                split.append(poly)
                        pieces=split
                edges=tri[1:,:3]-tri[0,:3]
                gradient=np.linalg.lstsq(edges,tri[1:,6:8]-tri[0,6:8],rcond=None)[0]
                for poly in pieces:
                    if len(poly)<3:continue
                    poly=poly.copy();old=poly[:,:3].copy()
                    if alley_only:
                        # Keep the low lane-side footing fixed. The plaster
                        # above its native shoulder gains36 units so the end
                        # bay fits, without reducing the ground-level alley.
                        ax=np.clip((-310-poly[:,0])/32,0,1)
                        az=np.clip((poly[:,2]+303)/36,0,1)
                        crown=np.clip((poly[:,2]-200)/100,0,1)
                        if tex and 'glass' in tex.lower():
                            assert not np.any(ax*az>1e-6),'Alley shoulder would move glass'
                        sx=1+(36*az+12*crown)/32 if -342<float(poly[:,0].mean())<-310 else 1
                        cross=-ax if -303<float(poly[:,2].mean())<-267 else 0
                        if 200<float(poly[:,2].mean())<300:cross=cross-(12/100)*ax
                        poly[:,0]-=ax*(36*az+12*crown)
                        poly[:,3]/=sx
                        poly[:,5]-=cross*poly[:,3]
                    for axis,lo,hi,amount in (() if alley_only else bands):
                        # At a split boundary all vertices can be endpoints;
                        # select the region by the polygon centre instead.
                        region=lo+1e-5<float(poly[:,axis].mean())<hi-1e-5
                        fraction=np.clip((poly[:,axis]-lo)/(hi-lo),0,1)
                        if amount<0:fraction=1-fraction
                        poly[:,axis]+=amount*fraction
                        if region:
                            poly[:,3+axis]/=1+abs(amount)/(hi-lo)
                    poly[:,3:6]/=np.maximum(np.linalg.norm(poly[:,3:6],axis=1,keepdims=True),1e-9)
                    if not(preserve_glass_uv and tex and 'glass'in tex.lower()):
                        poly[:,6:8]+=(poly[:,:3]-old)@gradient
                    for i in range(1,len(poly)-1):
                        face=poly[[0,i,i+1]]
                        if np.linalg.norm(np.cross(face[1,:3]-face[0,:3],face[2,:3]-face[0,:3]))>1e-6:
                            output.append(face)
            if output:
                v,indices=np.unique(np.concatenate(output),axis=0,return_inverse=True)
                result[tex].append((v,indices.reshape(-1,3)))
    return result


def guild_elevation(common, vanilla, fighters, surfaces, cut):
    groups=lengthwise_shell(common,cut)
    if not fighters:groups=close_mages_parent_window(groups,cut)
    # The stock plinths flare toward each other at foot height. Draw back just
    # the alley-side edge of each shell so the player's capsule fits at grade.
    for parts in groups.values():
        for vertices,_ in parts:
            x=vertices[:,0]
            fraction=np.clip((-310-x)/105,0,1)
            x+=30*fraction
            n=vertices[:,3:6]
            n[:,0]/=np.where((fraction>0)&(fraction<1),1-30/105,1)
            n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    groups=fit_fighters_shell(groups,cut,alley_only=True)
    if not fighters:
        groups=fit_shell_bands(groups,cut,((1,-400.,-336.,-48.),
            (0,-32.,32.,160.),(1,128.,192.,64.)),preserve_glass_uv=True)
    elevation=Elevation(groups,vanilla,surfaces)
    if fighters:
        fighters_portal(elevation)
        for parts in groups.values():
            for i,(v,faces) in enumerate(parts):
                v=v.copy()
                v[:,0]*=-1;v[:,3]*=-1
                parts[i]=(v,faces[:,::-1])
    else:
        # Add the rigid ellipse/windows after fitting the plain body, keeping
        # their native UV courses as well as their radii and physical size.
        mages_bay(elevation)
    if fighters:
        groups=fit_fighters_shell(groups,cut)
    return groups
