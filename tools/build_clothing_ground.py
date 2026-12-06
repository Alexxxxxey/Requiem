"""Build folded clothing from current worn NIFs. Pass worn mesh paths explicitly.

--icon renders an inventory DDS from the unfolded garment. --preview renders
the exported ground NIFs to a review directory. Requires NumPy, SciPy, Pillow.
"""
import argparse
from collections import defaultdict
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, minimum_filter
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import ConvexHull

from build_clothing_fitting_records import ROOT
from build_requiem_cities_side_room import encode_model, surfaces


def unit(rows):
    return rows / np.maximum(np.linalg.norm(rows, axis=-1, keepdims=True), 1e-12)


def bend(distance, height, radius):
    """Continue a sheet through a semicircle and back parallel to its surface."""
    angle = np.clip(distance / radius, 0, np.pi)
    along = np.minimum(distance, 0) + (radius + height) * np.sin(angle)
    along -= np.maximum(distance - radius * np.pi, 0)
    return along, (radius + height) * np.cos(angle) - radius


def folded(points, low, high, stem):
    x, y, z = points.T
    length = high[2] - low[2]
    down = high[2] - z
    # Flatten the hollow garment. Leave shallow ridges and some fullness across
    # the bias so that cuffs, bindings, apron panels and fasteners stay visible.
    width = x * (1.13 + .025 * np.cos(down / 12))
    height = .105 * y + .44*np.sin(.40*x + down*.049) + .25*np.cos(.21*x - down*.12)
    if stem == 'headwrap':
        # Lay the hood on its cheek, closing the face opening between the two
        # cloth layers. The crown bands stay on top and the neck end folds under.
        width = 1.18*y + .45*np.sin(down*.24)
        height = -.19*x + .25*np.sin(y*.57 + down*.11)
        along, height = bend(down-.12*width-11.3, height, 1.95)
        return np.column_stack((width, 11.3+along+.12*width, height))
    # Tuck long sleeves towards the waist on two oblique fold lines.
    if max(abs(low[0]), high[0]) > 24:
        side = np.sign(width)
        ax, ay = .934, -.357
        distance = ax*abs(width) + ay*down - 15.6
        along, height = bend(distance, height, 2.45)
        width = width + side*ax*(along-distance)
        down = down + ay*(along-distance)
    # The hem goes underneath. Bias the fold slightly so the stacked edges show.
    axis = .095 if stem in ('pants', 'trousers', 'robert_pants') else -.065
    ay = np.sqrt(1-axis*axis)
    fold_line = length * (.47 if length > 85 else .51)
    distance = axis*width + ay*down - fold_line
    along, height = bend(distance, height, 3.25)
    return np.column_stack((width+axis*(along-distance), down+ay*(along-distance), height))


def clustered(vertices, faces, spacing):
    """Collapse only adjacent vertices in the same grid cell on a source panel."""
    edges = np.vstack((faces[:, :2], faces[:, 1:], faces[:, ::2]))
    # Coincident UV seams and edges shared across material blocks must not drift.
    ordered, counts = np.unique(np.sort(edges, axis=1), return_counts=True, axis=0)
    border = np.zeros(len(vertices), dtype=bool)
    border[ordered[counts == 1]] = True
    cell = np.floor(vertices[:, :3] / spacing)
    a, b = edges.T
    # Keep creases, texture discontinuities and opposite faces of narrow trim.
    same = (cell[a] == cell[b]).all(1) & ((vertices[a, 3:6]*vertices[b, 3:6]).sum(1) > .91)
    same &= (abs(vertices[a, 6:8]-vertices[b, 6:8]).max(1) < .14)
    same &= ~(border[a] | border[b])
    graph = coo_matrix((np.ones(same.sum()), (a[same], b[same])), shape=(len(cell), len(cell)))
    count, group = connected_components(graph, directed=False)
    mean = np.zeros((count, vertices.shape[1]))
    np.add.at(mean, group, vertices)
    mean /= np.bincount(group)[:, None]
    tri = group[faces]
    tri = tri[(tri != np.roll(tri, 1, axis=1)).all(1)]
    used, remap = np.unique(tri, return_inverse=True)
    return mean[used], remap.reshape(-1, 3)


def ground_parts(source, worn):
    points = np.concatenate([v[:, :3] for _, v, _ in worn])
    low, high = points.min(0), points.max(0)
    shoes = source.stem in ('boots', 'shoes')
    spacing = .62 if shoes else 1.05
    # The hip wrap and its return facing sit particularly close together.
    if source.stem == 'wrapped':
        spacing = .45
    parts = []
    for texture, vertices, faces in worn:
        v, f = clustered(vertices, faces, spacing)
        if not len(f):
            continue
        p = v[:, :3].copy()
        if shoes:
            side = np.sign(p[:, 0].mean())
            angle = -.11*side
            cs, sn = np.cos(angle), np.sin(angle)
            rotation = np.array([[cs, -sn, 0], [sn, cs, 0], [0, 0, 1]])
            v[:, :3] = (p-[side*11, 6, 0]) @ rotation.T + [side*(7.8 if source.parent.name == 'AshRoad' else 5.7), side*1.5, 0]
            v[:, 3:6] = unit(v[:, 3:6] @ rotation.T)
        else:
            def deform(q):
                return folded(q, low, high, source.stem)
            v[:, :3] = deform(p)
            # Transport the original shading normals through the same bends.
            jac = np.stack([(deform(p+.005*d)-deform(p-.005*d))/.01 for d in np.eye(3)], axis=2)
            v[:, 3:6] = unit(np.linalg.solve(jac.transpose(0, 2, 1), v[:, 3:6, None])[:, :, 0])
        parts.append((texture, v, f))
        if shoes and Path(texture.replace('\\', '/')).stem in ('leather', 'oiled_hide'):
            # Leather shoe bodies are open at the ankle. Give the empty shoe
            # an inner leather surface, seated inside the existing rolled rim.
            inner = v.copy()
            inner[:, :3] -= .16*v[:, 3:6]
            inner[:, 3:6] *= -1
            inner[:, 8:11] *= .52
            parts.append((texture, inner, f[:, ::-1]))
    points = np.concatenate([v[:, :3] for _, v, _ in parts])
    origin = (points.min(0)+points.max(0))/2
    origin[2] = points[:, 2].min()
    if not shoes:
        # A sleeve that projects past the stack hangs down onto the table.
        # Estimate support from the underside across all panels together.
        grid_origin = points[:, :2].min(0)-3
        xy = (points[:, :2]-grid_origin).round().astype(int)
        grid = np.full(xy.max(0)+4, np.inf)
        np.minimum.at(grid, tuple(xy.T), points[:, 2]-origin[2])
        nearest = distance_transform_edt(~np.isfinite(grid), return_distances=False, return_indices=True)
        support = gaussian_filter(minimum_filter(grid[tuple(nearest)], size=3), 1.7)
        gradient = np.gradient(support)
    for _, v, _ in parts:
        if not shoes:
            xy = (v[:, :2]-grid_origin).T
            v[:, 2] -= .87*map_coordinates(support, xy, order=1)
            for axis in (0, 1):
                v[:, 3+axis] += .87*map_coordinates(gradient[axis], xy, order=1)*v[:, 5]
        v[:, :3] -= origin
    if not shoes:
        # Translate the whole stack onto its lowest point. Clamping individual
        # vertices to the table makes the facing, hem and lining coplanar.
        floor = min(v[:, 2].min() for _, v, _ in parts)
        for _, v, _ in parts:
            v[:, 2] -= floor
            v[:, 3:6] = unit(v[:, 3:6])
    return parts


def collision(parts):
    # A separate convex pickup surface keeps small folds and individual stitches
    # out of collision traversal. Each shoe has its own hull and pick target.
    cloud = np.concatenate([v[:, :3] for _, v, _ in parts])
    hull = ConvexHull(cloud)
    points, indices = np.unique(hull.simplices, return_inverse=True)
    faces = indices.reshape(-1, 3)
    v = cloud[points]
    a, b, c = v[faces].transpose(1, 0, 2)
    reverse = (np.cross(b-a, c-a)*hull.equations[:, :3]).sum(1) < 0
    faces[reverse] = faces[reverse, ::-1]
    return v, faces


@lru_cache(maxsize=24)
def diffuse(texture):
    with Image.open(ROOT / texture.replace('\\', '/')) as im:
        im.thumbnail((512, 512), Image.Resampling.LANCZOS)
        return np.array(im.convert('RGB'))


def render(parts, direction, size=384, two_sided=True):
    """Orthographic textured render, with a depth test and transparent surround."""
    eye = unit(np.array(direction))
    right = unit(np.cross([0, 0, 1], eye))
    up = np.cross(eye, right)
    basis = np.stack((right, -up, eye)).T
    bounds = np.concatenate([v[:, :3] @ basis for _, v, _ in parts])
    scale = size*.90/max(np.ptp(bounds[:, :2], axis=0))
    centre = (bounds[:, :2].min(0)+bounds[:, :2].max(0))*.5
    depth = np.full((size, size), -np.inf)
    pixels = np.zeros((size, size, 4), dtype=np.uint8)
    for tex, vertices, faces in parts:
        screen = vertices[:, :3] @ basis
        screen[:, :2] = (screen[:, :2]-centre)*scale + size*.5
        normals = unit(vertices[:, 3:6])
        light = .71 + .42*np.maximum(normals @ unit(-.42*right+.63*up+.65*eye), 0)
        light += .12*np.maximum(normals @ unit(.8*right+.3*up-.4*eye), 0)
        attrs = np.column_stack((vertices[:, 6:8], light[:, None]*vertices[:, 8:11]))
        texels = diffuse(tex)
        for start in range(0, len(faces), 192):
            tri = faces[start:start+192]
            pos = screen[tri]
            lower = np.maximum(0, np.floor(pos[:, :, :2].min(1))).astype(int)
            upper = np.minimum(size-1, np.ceil(pos[:, :, :2].max(1))).astype(int)
            box = upper-lower+1
            area = box.prod(1)
            owner = np.repeat(np.arange(len(tri)), area)
            index = np.arange(len(owner))-np.repeat(np.cumsum(area)-area, area)
            x = lower[owner, 0] + index % box[owner, 0]
            y = lower[owner, 1] + index // box[owner, 0]
            a, b, c = pos.transpose(1, 0, 2)
            ab, ac = b-a, c-a
            det = ab[:, 0]*ac[:, 1] - ab[:, 1]*ac[:, 0]
            valid = (abs(det) > 1e-8) if two_sided else (det < -1e-8)
            divisor = np.where(valid, det, 1)[owner]
            dx, dy = x+.5-a[owner, 0], y+.5-a[owner, 1]
            wb = (dx*ac[owner, 1]-dy*ac[owner, 0])/divisor
            wc = (dy*ab[owner, 0]-dx*ab[owner, 1])/divisor
            wa = 1-wb-wc
            hit = valid[owner] & (np.minimum(np.minimum(wa, wb), wc) >= 0)
            z = wa*a[owner, 2] + wb*b[owner, 2] + wc*c[owner, 2]
            hit &= z > depth[y, x]
            if not hit.any():
                continue
            x, y, z = x[hit], y[hit], z[hit]
            np.maximum.at(depth, (y, x), z)
            visible = z == depth[y, x]
            weights = np.stack((wa[hit], wb[hit], wc[hit]), axis=1)[visible]
            sample = np.einsum('ij,ijk->ik', weights, attrs[tri[owner[hit][visible]]])
            tx, ty = ((sample[:, :2] % 1) * texels.shape[1::-1]).astype(int).T
            pixels[y[visible], x[visible], :3] = np.clip(texels[ty, tx]*sample[:, 2:], 0, 255)
            pixels[y[visible], x[visible], 3] = 255
    return Image.fromarray(pixels)


def build(source, icon, preview):
    worn = list(surfaces(source))
    parts = ground_parts(source, worn)
    groups = defaultdict(list)
    for texture, v, f in parts:
        groups[texture].append((v, f))
    shoes = source.stem in ('boots', 'shoes')
    if shoes:
        for side in (-1, 1):
            groups[None].append(collision([p for p in parts if np.sign(p[1][:, 0].mean()) == side]))
    else:
        groups[None].append(collision(parts))
    ground = source.with_stem(source.stem+'_ground')
    ground.write_bytes(encode_model(groups, source.stem, material='Clothing', collision_name='Pickup', two_sided=not shoes))
    if icon:
        image = render(worn, (.17, 1, .12))
        target = ROOT / 'icons' / source.resolve().relative_to(ROOT/'meshes').with_suffix('.dds')
        target.parent.mkdir(parents=True, exist_ok=True)
        image.resize((64, 64), Image.Resampling.LANCZOS).save(target)
    if preview:
        preview.mkdir(parents=True, exist_ok=True)
        direction = (.48, .85, .62) if shoes else (-.44, .75, .91)
        render([(t, v, f) for t, v, f in surfaces(ground) if t], direction, two_sided=not shoes).save(
            preview / f'{source.parent.name}_{source.stem}.png')
    print(ground, sum(len(f) for _, _, f in parts), flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('worn', type=Path, nargs='+')
    parser.add_argument('--icon', action='store_true')
    parser.add_argument('--preview', type=Path)
    args = parser.parse_args()
    for mesh in args.worn:
        build(mesh, args.icon, args.preview)
