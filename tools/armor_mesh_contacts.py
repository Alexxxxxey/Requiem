"""Shared actual native-space mesh contacts for authoring and read-only QA.

The same triangle intersection routine is used without generator shortcuts;
callers explicitly supply their existing transverse-contact epsilon.
"""
import numpy as np
from mathutils.bvhtree import BVHTree

def pack(rows):
    tri = np.concatenate([r['triangles'] for r in rows])
    names = [r['name'] for r in rows for _ in r['triangles']]
    ids = [i for r in rows for i in range(len(r['triangles']))]
    pts = tri.reshape((-1, 3))
    faces = np.arange(len(pts)).reshape((-1, 3))
    tree = BVHTree.FromPolygons(pts.tolist(), faces.tolist(), all_triangles=True)
    return dict(tri=tri, names=names, ids=ids, tree=tree)

def intersections(pa, pb, epsilon):
    EPS = float(epsilon)
    pairs = pa['tree'].overlap(pb['tree'])
    if not pairs:
        return ([], 0, 0)
    pairs = np.array(pairs, dtype=int)
    x = pa['tri'][pairs[:, 0]]
    y = pb['tri'][pairs[:, 1]]
    nx = np.cross(x[:, 1] - x[:, 0], x[:, 2] - x[:, 0])
    ny = np.cross(y[:, 1] - y[:, 0], y[:, 2] - y[:, 0])
    nx /= np.maximum(np.linalg.norm(nx, axis=1), 1e-30)[:, None]
    ny /= np.maximum(np.linalg.norm(ny, axis=1), 1e-30)[:, None]
    dx = np.einsum('nij,nj->ni', x - y[:, 0, None], ny)
    dy = np.einsum('nij,nj->ni', y - x[:, 0, None], nx)
    proper = (dx.min(1) < -EPS) & (dx.max(1) > EPS) & (dy.min(1) < -EPS) & (dy.max(1) > EPS)
    tangent = int(np.count_nonzero(~proper))
    pairs = pairs[proper]
    x = x[proper]
    y = y[proper]
    if not len(pairs):
        return ([], int(len(proper)), tangent)
    hits = []

    def segment(start, end, tri):
        d = end - start
        e1 = tri[:, 1] - tri[:, 0]
        e2 = tri[:, 2] - tri[:, 0]
        q = np.cross(d, e2)
        det = np.einsum('ij,ij->i', e1, q)
        ok = abs(det) > 1e-12
        inv = np.divide(1.0, det, out=np.zeros_like(det), where=ok)
        tv = start - tri[:, 0]
        u = np.einsum('ij,ij->i', tv, q) * inv
        qq = np.cross(tv, e1)
        v = np.einsum('ij,ij->i', d, qq) * inv
        t = np.einsum('ij,ij->i', e2, qq) * inv
        ok &= (u >= -1e-07) & (v >= -1e-07) & (u + v <= 1 + 1e-07) & (t >= -1e-07) & (t <= 1 + 1e-07)
        return np.where(ok[:, None], start + t[:, None] * d, np.nan)
    for aa, bb in ((x, y), (y, x)):
        for i, j in ((0, 1), (1, 2), (2, 0)):
            hits.append(segment(aa[:, i], aa[:, j], bb))
    hit = np.stack(hits, axis=1)
    out = []
    for k, ij in enumerate(pairs):
        pp = hit[k][np.isfinite(hit[k]).all(1)]
        if len(pp) < 2:
            continue
        dist = np.linalg.norm(pp[:, None] - pp[None], axis=2)
        ii, jj = np.unravel_index(dist.argmax(), dist.shape)
        length = float(dist[ii, jj])
        if length <= EPS:
            continue
        out.append(dict(aIndex=int(ij[0]), bIndex=int(ij[1]), aObject=pa['names'][ij[0]], aTriangle=pa['ids'][ij[0]], bObject=pb['names'][ij[1]], bTriangle=pb['ids'][ij[1]], midpointNative=((pp[ii] + pp[jj]) * 0.5).tolist(), segmentLengthNative=length))
    return (out, int(len(proper)), tangent)

