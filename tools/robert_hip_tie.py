"""Shape the bias-cut top layer and a tied pair of cloth ends on the two fitted hip panels."""
import json

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter, maximum_filter

from body_study_wraps import ROOT, physical_grid_uv, shell, vertex_normals


class LapSurface:
    """Rest positions and the complete V14 skin field on one open skirt panel."""

    def __init__(self, panel, axis_y):
        self.panel = panel
        self.axis_y = axis_y
        rows, columns = panel['midSurfaceGridShape']
        self.rows, self.columns = rows, columns
        count = rows * columns
        self.points = np.array(panel['vertices'][:count]).reshape(rows, columns, 3)
        self.angles = np.unwrap(np.arctan2(self.points[:, :, 0], self.points[:, :, 1] - axis_y), axis=1)
        self.weights = {}
        for bone, entries in panel['weights'].items():
            dense = np.zeros(count)
            for index, weight in entries:
                if index < count:
                    dense[index] = weight
            self.weights[bone] = dense

    def sample(self, u, v):
        x, y = np.clip([u, v], 0., 1.) * [self.columns - 1, self.rows - 1]
        i, j = min(int(x), self.columns - 2), min(int(y), self.rows - 2)
        dx, dy = x-i, y-j
        a = j*self.columns+i
        if dx <= dy:
            ids = [a, a+self.columns, a+self.columns+1]
            bary = np.array([1-dy, dy-dx, dx])
        else:
            ids = [a, a+self.columns+1, a+1]
            bary = np.array([1-dx, dy, dx-dy])
        p = bary @ self.points.reshape(-1, 3)[ids]
        weights = {bone: float(bary @ field[ids]) for bone, field in self.weights.items()}
        weights = {bone: value for bone, value in weights.items() if value > 0}
        return p, (weights, {'bodyMesh': self.panel['panel']['nativeName'], 'sourcePoint': p.tolist(),
                             'sourceIndices': ids, 'barycentric': bary.tolist()})

    def at_angle_height(self, theta, z):
        # Invert the local sheet coordinates; each circumferential row has
        # independent slant and hem height. The tie sits inside its left lap.
        vs = np.linspace(0, 1, self.rows)
        us = np.linspace(0, 1, self.columns)
        by_row = [np.interp(theta, angles, us) for angles in self.angles]
        heights = [np.interp(u, us, row[:, 2]) for u, row in zip(by_row, self.points)]
        v = np.interp(z, heights, vs)
        return self.sample(np.interp(v, vs, by_row), v)


def radial(point, axis_y):
    d = np.array([point[0], point[1]-axis_y, 0.])
    return d / np.linalg.norm(d)


class OuterClothSurface:
    """Outermost radial hit on the source cloth with its exact triangle and weights."""

    def __init__(self, hip, axis_y):
        triangles, sources = [], []
        self.bones = sorted({b for p in hip for b in p['weights']})
        self.fields = []
        self.names, self.faces = [], []
        self.axis_y = axis_y
        for part, mesh in enumerate(hip):
            points = np.asarray(mesh['vertices']); faces = np.asarray(mesh['faces'][:mesh['outerFaceCount']])
            dense = np.zeros((len(points),len(self.bones)))
            for b, values in mesh['weights'].items():
                i, w = np.asarray(values).T
                dense[i.astype(int), self.bones.index(b)] = w
            self.faces.append(faces); self.fields.append(dense); self.names.append(mesh.get('panel', {}).get('nativeName', mesh['name']))
            triangles.extend(points[faces]); sources.extend((part,f) for f in range(len(faces)))
        self.tri = np.array(triangles)
        self.refs = np.array(sources)
        self.low = self.tri[:,:,2].min(1); self.high = self.tri[:,:,2].max(1)

    def sample(self, angle, z):
        direction = np.array([np.sin(angle),np.cos(angle)])
        tangent = np.array([direction[1],-direction[0]])
        ids = np.flatnonzero((self.low <= z) & (self.high >= z))
        tri = self.tri[ids]
        xy = tri[:,:,:2] - [0.,self.axis_y]
        h, y = xy @ tangent, tri[:,:,2] - z
        den = (h[:,1]-h[:,0])*(y[:,2]-y[:,0])-(h[:,2]-h[:,0])*(y[:,1]-y[:,0])
        with np.errstate(divide='ignore',invalid='ignore'):
            a = (h[:,2]*y[:,0]-h[:,0]*y[:,2])/den
            b = (h[:,0]*y[:,1]-h[:,1]*y[:,0])/den
        bary = np.column_stack((1-a-b,a,b))
        mask = (bary >= -1.e-8).all(1) & np.isfinite(bary).all(1)
        if not mask.any():
            return None
        valid = np.flatnonzero(mask)
        dist = np.sum((xy[valid]@direction)*bary[valid],axis=1)
        win = valid[dist.argmax()]
        if dist.max() <= 0:
            return None
        part,face = self.refs[ids[win]]
        row = self.faces[part][face]
        coeff = np.maximum(bary[win],0.); coeff /= coeff.sum()
        p = coeff @ tri[win]
        w = coeff @ self.fields[part][row]
        return p, ({b:float(v) for b,v in zip(self.bones,w) if v>0},
                   {'bodyMesh':self.names[part], 'sourcePoint':p.tolist(), 'sourceIndices':row.tolist(),
                    'barycentric':coeff.tolist()})


class TieSupport:
    def __init__(self, laps, waist, config):
        self.laps, self.waist, self.config = laps, waist, config
        self.axis_y = laps[0].axis_y

    def at_angle_height(self, theta, z):
        conf = self.config
        right = np.clip(.5+.5*np.sin(theta)/conf['centreBlendWidth'], 0., 1.)
        right = right*right*(3-2*right)
        supports = []
        for lap, factor in zip(self.laps, (1-right,right)):
            if factor > 0:
                theta_lap = theta+2*np.pi*round((lap.angles.mean()-theta)/(2*np.pi))
                p, record = lap.at_angle_height(theta_lap,z)
                supports.append((factor,p,record))
        lo, hi = conf['waistBlendRange']; blend = np.clip((z-lo)/(hi-lo),0.,1.)
        blend = blend*blend*(3-2*blend)
        if blend:
            waist = self.waist.sample(theta,z)
            if waist:
                supports = [(f*(1-blend),p,ref) for f,p,ref in supports if blend<1.]
                supports.append((blend,*waist))
        radius = sum(f*np.linalg.norm(p[:2]-[0.,self.axis_y]) for f,p,_ in supports)
        point = np.array([radius*np.sin(theta),self.axis_y+radius*np.cos(theta),z])
        weights, refs = {}, []
        for factor,p,(weights_in,ref) in supports:
            for b,w in weights_in.items():
                weights[b] = weights.get(b,0.)+factor*w
            refs.append(dict(ref, fraction=float(factor)))
        return point,(weights,{'sourcePoint':point.tolist(),'sources':refs})


def tapered_band(coordinates, limits):
    outer_start, inner_start, inner_end, outer_end = limits
    entering = np.clip((coordinates-outer_start)/(inner_start-outer_start),0.,1.)
    leaving = np.clip((outer_end-coordinates)/(outer_end-inner_end),0.,1.)
    return (.5-.5*np.cos(np.pi*entering))*(.5-.5*np.cos(np.pi*leaving))


def change_shell_radius(panel, base, mid, xy, radii, change):
    direction = np.concatenate((xy/radii[:, :, None], np.zeros((*radii.shape, 1))),axis=2)
    offset = (change[:, :, None]*direction).reshape(-1, 3)
    points = np.asarray(panel['vertices']) + offset[panel['midSurfaceIndices']]
    panel['midSurfacePoints'] = (mid.reshape(-1, 3) + offset).tolist()
    panel['vertices'] = points.tolist()
    panel['normals'] = vertex_normals(points, panel['faces'], base['normalEpsilon']).tolist()
    for point, transfer in zip(points, panel['skinTransfer']):
        transfer['distance'] = float(np.linalg.norm(point-transfer['sourcePoint']))


def press_front_sections(panels, base, pattern):
    """Lay the centre fronts flatter along the warp, retaining the cut, UVs and skin field."""
    for panel, name in zip(panels, ('leftLap', 'rightLap', 'drape')):
        section = pattern[name]
        rows, columns = panel['midSurfaceGridShape']
        mid = np.asarray(panel['midSurfacePoints']).reshape(rows, columns, 3)
        xy = mid[:, :, :2] - [0., base['sectionAxisY']]
        radii = np.linalg.norm(xy, axis=2)
        angles = np.degrees(np.arctan2(xy[:, :, 0], xy[:, :, 1]))
        across = tapered_band(angles, pattern['degrees'])

        # A fabric column runs on the bias on the two shorter laps. Work along
        # that column to keep its hem, seam and attached waist points distinct.
        t = np.linspace(0., 1., rows)[:, None]
        chord = (radii[0] - section['hemInset'])*(1-t) + radii[-1]*t
        target = chord + section['crown'] * np.sin(np.pi*t)
        change = (target-radii) * section['strength'] * across
        change_shell_radius(panel, base, mid, xy, radii, change)


def hang_rear_sections(panels, skin, base, pattern):
    """Let the back fall from the convex seat of the body toward its shortened hem."""
    from scipy.interpolate import RegularGridInterpolator

    def ease(value):
        return .5-.5*np.cos(np.pi*np.clip(value,0.,1.))

    azimuth = np.linspace(*pattern['angularSamples'])
    heights = np.linspace(*pattern['heightSamples'])
    anatomy = np.array([[skin.section_radius(theta, z) for theta in np.radians(azimuth)]
                        for z in heights])
    anatomy = gaussian_filter(anatomy, pattern['bodySmoothing'], mode='nearest')
    # Starting at the waist and working down, the fabric can clear a lower
    # section of skin when following it would turn the cloth under the seat.
    rise = heights[:,None]*pattern['fallSlope']
    hanging_radius = np.maximum.accumulate((anatomy-rise)[::-1],axis=0)[::-1]+rise
    seat = RegularGridInterpolator((heights,azimuth),hanging_radius,bounds_error=True)
    full, end = pattern['fadeFromRearDegrees']
    low, high = pattern['waistFadeHeight']
    hem, free = pattern['hemFadeHeight']
    # The right underpanel stays on its verified thigh fit through the stride.
    for name, panel in (('leftLap',panels[0]),('drape',panels[2])):
        section = pattern[name]
        mid = np.asarray(panel['midSurfacePoints']).reshape(*panel['midSurfaceGridShape'],3)
        xy = mid[:,:,:2]-[0.,base['sectionAxisY']]
        radii = np.linalg.norm(xy,axis=2)
        theta = (np.degrees(np.arctan2(xy[:,:,0],xy[:,:,1]))+360.)%360.
        z = mid[:,:,2]
        affected = ease((end-np.abs(theta-180.))/(end-full))*ease((high-z)/(high-low))
        support = seat(np.stack((z,np.clip(theta,azimuth[0],azimuth[-1])),axis=-1))
        change = affected*section['strength']*(support+section['room']-radii)
        expansion = pattern['hemExpansion']+(1-pattern['hemExpansion'])*ease((z-hem)/(free-hem))
        change = np.minimum(change,0.) + np.maximum(change,0.)*expansion
        change_shell_radius(panel, base, mid, xy, radii, change)


def refined_drape_radius(minimum, old_support, detail, angles, refinement):
    """Fair the two marked sectors against actual lower cloth, with a clearance bound."""
    from scipy.optimize import minimize
    from scipy.sparse import diags, eye, kron

    def sector(parameters):
        centre, width = np.radians(parameters)
        distance = np.arctan2(np.sin(angles-centre),np.cos(angles-centre))
        return np.where(abs(distance)<width, np.cos(np.pi*.5*distance/width)**2, 0.)

    flank, front = sector(refinement['flankDegrees']), sector(refinement['frontDegrees'])
    affected = np.maximum(flank, front)
    nr, nc = minimum.shape
    # Bending across the free hem and waist has a free endpoint. Around the
    # body it is periodic. A lower bound protects the actual V14 overlap.
    circ = diags([1.,-2.,1.],[-1,0,1],shape=(nc,nc),format='lil')
    circ[0,-1]=1.; circ[-1,0]=1.
    vertical = diags([1.,-2.,1.],[0,1,2],shape=(nr-2,nr))
    angular=kron(eye(nr),circ.tocsr(),format='csr')
    radial=kron(vertical,eye(nc),format='csr')
    bending=(angular.T@angular*refinement['angularBend']
             + radial.T@radial*refinement['verticalBend']).tocsr()
    floor = minimum.ravel()+refinement['surfaceRoom']
    def objective(x):
        displacement=x-floor
        curvature=bending@x
        return (.5*(displacement@displacement+x@curvature),displacement+curvature)
    solution=minimize(objective,np.maximum(floor,old_support.ravel()),method='L-BFGS-B',jac=True,
                      bounds=list(zip(floor,[None]*len(floor))),options={'ftol':2.e-10,'maxiter':500})
    if not solution.success:
        raise ValueError('Could not fair the skirt over the right hip: '+solution.message)
    support = old_support + affected*(solution.x.reshape(nr,nc)-old_support)
    relief = 1-np.maximum(flank*(1-refinement['flankFoldScale']),front*(1-refinement['frontFoldScale']))
    result = support + detail*relief
    # Two small moving contact patches at the front lip. Preserve the cloth's
    # original weights when either leg moves under it during the walk.
    degrees = np.degrees(np.arctan2(np.sin(angles), np.cos(angles)))
    height = np.linspace(0., 1., nr)[:,None]
    for patch in refinement['lapClearance']:
        result += (patch['distance'] * tapered_band(degrees, patch['degrees'])
                   * tapered_band(height, patch['heightFraction']))
    return result


def draped_layer(support, envelope, base, config, piece, refinement=None):
    nu, nv = config['drapeGrid']
    required, measured_radius, details, anchors, points, directions = [], [], [], [], [], []
    theta0 = np.radians(config['anchorDegrees'])
    for t in np.linspace(0, 1, nv+1):
        for delta in np.linspace(0., 2*np.pi, nu+1):
            angle = theta0 + delta
            spread = abs(np.sin(delta*.5)) ** config['fallPower']
            low, high = [near+(far-near)*spread for near, far in
                         (config['lowerHeight'],config['upperHeight'])]
            z = low+t*(high-low)
            p, reference = support.at_angle_height(angle,z)
            direction = radial(p,support.axis_y)
            inner_support = envelope.sample(angle,z)
            radius = np.linalg.norm(p[:2]-[0.,support.axis_y])
            measured = np.linalg.norm(inner_support[0][:2]-[0.,support.axis_y]) if inner_support else radius
            required.append(max(radius,measured)+config['surfaceRoom'])
            measured_radius.append(measured)
            height = 0.
            height += config['selvageRelief']*np.exp(-(t*(high-low)/config['selvageWidth'])**2)
            for fold in config['folds']:
                centre = fold['fraction'] + fold['sag']*np.sin(delta)
                height += fold['relief']*(.56+.44*spread)*np.exp(-((t-centre)/fold['width'])**2)
            points.append(p); directions.append(direction); details.append(height); anchors.append(reference)
    # Carry the visible fabric smoothly over the abrupt ends of the original
    # V14 laps. Filter its support radius in both pattern directions and spread
    # the excess needed to clear any protruding underlying face.
    original = np.array(required).reshape(nv+1,nu+1)[:,:-1]
    smooth = gaussian_filter(original, config['envelopeSmoothing'],mode=('nearest','wrap'))
    missing = np.maximum(original-smooth,0.)
    padding = maximum_filter(missing,size=config['envelopePadding'],mode=('nearest','wrap'))
    support_radius = np.maximum(original, smooth + gaussian_filter(padding,(.55,1.),mode=('nearest','wrap')))
    if refinement:
        angles=theta0+np.arange(nu)*2*np.pi/nu
        shaped=refined_drape_radius(np.asarray(measured_radius).reshape(nv+1,nu+1)[:,:-1],support_radius,
                                    np.asarray(details).reshape(nv+1,nu+1)[:,:-1],angles,refinement)
        radius=np.column_stack((shaped,shaped[:,0])).ravel()
    else:
        radius=np.column_stack((support_radius,support_radius[:,0])).ravel()+details
    points = np.array(points); directions=np.array(directions)
    axis = np.column_stack((np.zeros(len(points)),np.full(len(points),support.axis_y),points[:,2]))
    inner = axis+radius[:,None]*directions
    outer = inner+config['thickness']*directions
    # The only circumferential seam is hidden under the tied ends. Both
    # borders share one thickness wall all the way across the front and back.
    mesh = shell(piece['name'],'hip_drape',np.array(outer),np.array(inner),None,nu+1,nv+1,
                 None,base,closed=True,anchors=anchors)
    mesh.update(panel=piece,constructionRole='gathered_drape')
    return mesh


def folded_strip(lap, base, config, piece):
    # Controls describe the pattern about the knot: along the hip, vertical,
    # outward, full fabric width, half folded depth and roll in degrees.
    control = np.asarray(piece['points'])
    lengths = np.r_[0., np.cumsum(np.linalg.norm(np.diff(control[:, :3], axis=0), axis=1))]
    stations = np.linspace(0., lengths[-1], config['stripSegments']+1)
    samples = PchipInterpolator(lengths, control)(stations)
    theta0 = np.radians(config['anchorDegrees'])
    seat, _ = lap.at_angle_height(theta0, config['knotHeight'])
    radius = np.linalg.norm(seat[:2] - [0., lap.axis_y])
    centers, depths, anchors = [], [], []
    for along, up, lift, *_ in samples:
        p, anchor = lap.at_angle_height(theta0+along/radius, config['knotHeight']+up)
        direction = radial(p, lap.axis_y)
        centers.append(p+lift*direction)
        depths.append(direction)
        anchors.append(anchor)
    centers = np.asarray(centers)
    n = config['crossSegments']
    section = np.linspace(0., 2*np.pi, n+1)
    points, weights = [], {}
    for i, ((_, _, _, width, half_depth, twist), tangent) in enumerate(zip(samples, np.gradient(centers, axis=0))):
        tangent = tangent / np.linalg.norm(tangent)
        across = np.cross(depths[i], tangent)
        across /= np.linalg.norm(across)
        normal = np.cross(tangent, across)
        c, s = np.cos(np.radians(twist)), np.sin(np.radians(twist))
        ax, ay = c*across + s*normal, -s*across + c*normal
        # Press the fabric flatter near its selvages. Curl the margins inward,
        # leaving a shallow longitudinal valley down the exposed strip face.
        x = np.cos(section)
        y = np.sin(section)
        cross = (.5*width*x[:, None]*ax + (half_depth*y + .16*width*x*x)[:, None]*ay)
        points.extend(centers[i]+cross)
        for bone, weight in anchors[i][0].items():
            weights.setdefault(bone, []).extend([[i*(n+1)+j, weight] for j in range(n+1)])
    grid = np.array(points).reshape(len(stations), n+1, 3)
    uv = physical_grid_uv(grid, base['tileExtentNative']).tolist()
    faces = []
    for i in range(len(stations)-1):
        for j in range(n):
            a=i*(n+1)+j
            faces.extend([[a,a+1,a+n+2], [a,a+n+2,a+n+1]])
    for i in (0, len(stations)-1):
        centre = len(points)
        points.append(grid[i,:n].mean(0)); uv.append(np.mean(uv[i*(n+1):i*(n+1)+n], axis=0).tolist())
        for bone, weight in anchors[i][0].items():
            weights[bone].append([centre, weight])
        for j in range(n):
            a = i*(n+1)+j
            faces.append([centre,a+1,a] if i==0 else [centre,a,a+1])
    return {'name': piece['name'], 'garmentGroup': 'hip_tie', 'material':'linen', 'panel':piece,
            'constructionRole': piece['role'], 'vertices':np.asarray(points).tolist(), 'faces':faces,
            'normals':vertex_normals(points,faces,base['normalEpsilon']).tolist(), 'uv':uv, 'weights':weights,
            'stationGridShape':[len(stations),n+1], 'stationAnchors':[ref for _,ref in anchors],
            'thicknessGeometry':True, 'renderState':{'oneSided':True,'faceDrawMode':1}}


def make_tied_drapery(panels, base, config, refinement=None):
    laps = [LapSurface(p,base['sectionAxisY']) for p in panels]
    if panels[0]['panel']['thighBone'] != 'Bip01 L Thigh':
        raise ValueError('The tie must sit on the anatomical left hip')
    path = ROOT / base['compactFit']['garmentsJson']
    hip = [p for p in json.loads(path.read_text())['meshes'] if p['garmentGroup'] == 'hips']
    support = TieSupport(laps, OuterClothSurface(hip,base['sectionAxisY']), config)
    envelope = OuterClothSurface(panels+hip,base['sectionAxisY'])
    return ([draped_layer(support,envelope,base,config,config['drape'],refinement)]
            + [folded_strip(support,base,config,piece) for piece in config['strips']])
