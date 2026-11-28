#!/usr/bin/env python3
"""Read-only actual sewn-panel lap clearance and real mesh crossing control."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

import bpy
from mathutils import Vector
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_construction as construction
import check_dark_seducer_fit as fit


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def actual_panels():
    _,_,armor=construction.collect_scene()
    return {int(match[1]):surface for surface in armor
        if (match:=re.match(r'^Skirt / overlapping outer panel (\d+)$',surface['name']))}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene',type=Path,required=True)
    parser.add_argument('--profile',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    paths=[args.scene.resolve(),args.profile.resolve()]
    pins={str(path):digest(path) for path in paths}
    profile=json.loads(paths[1].read_text())
    construction.SETTINGS=profile['constructionChecks']
    construction.FIT_SETTINGS=profile['fitChecks']
    construction.EPS=construction.SETTINGS['crossingEpsilonNative']
    bpy.ops.wm.open_mainfile(filepath=str(paths[0]))
    panels=actual_panels()
    assert set(panels)==set(range(profile['geometry']['skirt']['garmentConstruction']['outerPanels']['count']))
    positive=construction.skirt_outer_panel_laps(panels,profile)
    assert positive is not None and positive['status']=='PASS'
    first=bpy.data.objects['Skirt / overlapping outer panel 0']
    target=bpy.data.objects['Skirt / overlapping outer panel 1']
    first_map=json.loads(first['sourceClothVertexMap'])
    target_map=json.loads(target['sourceClothVertexMap'])
    a_lookup={source:index for index,source in enumerate(first_map)}
    b_lookup={source:index for index,source in enumerate(target_map)}
    shared=set(a_lookup)&set(b_lookup)
    candidates=[source for source in shared
        if 75 < first.data.vertices[a_lookup[source]].co.z/fit.S < 80]
    assert candidates, 'Expected actual neighbouring lap vertices'
    source=min(candidates,key=lambda source:abs(first.data.vertices[a_lookup[source]].co.z/fit.S-77.5))
    index=b_lookup[source]
    world=first.matrix_world@first.data.vertices[a_lookup[source]].co
    radial=Vector((world.x,world.y,0.));radial.normalize()
    displaced=world+radial*(.5*fit.S)
    original=target.data
    temporary=original.copy();target.data=temporary
    try:
        before=temporary.vertices[index].co.copy()
        temporary.vertices[index].co=target.matrix_world.inverted()@displaced
        temporary.update();bpy.context.view_layer.update()
        changed=actual_panels()
        closed=construction.closed([changed[1]])
        assert closed['status']=='PASS', 'Control must retain an actual closed panel'
        negative=construction.skirt_outer_panel_laps(changed,profile)
        assert negative['status']=='FAIL' and negative['crossingTrianglePairs']>0, 'Actual pierced neighbouring panel accepted'
        delta=dict(object=target.name,sourceLiningVertex=source,actualRawVertex=index,
            originalLocalNative=(np.asarray(before)/fit.S).tolist(),
            alteredLocalNative=(np.asarray(temporary.vertices[index].co)/fit.S).tolist(),
            retainedRawVertexCount=len(temporary.vertices),retainedRawPolygonCount=len(temporary.polygons),
            closedActualPanel=closed)
    finally:
        target.data=original;bpy.data.meshes.remove(temporary);bpy.context.view_layer.update()
    restored=construction.skirt_outer_panel_laps(actual_panels(),profile)
    assert restored['status']=='PASS'
    unchanged=all(digest(Path(path))==pin for path,pin in pins.items())
    assert unchanged
    result=dict(status='PASS actual sewn-panel laps and real crossed-edge negative control',
        checkerSha256=digest(Path(__file__)),canonicalCheckerSha256=digest(Path(construction.__file__)),
        inputSha256=pins,positiveActualClosedPanelPairs=positive,
        negativeActualPiercedNeighbour=dict(status='PASS rejected actual closed-panel vertex displacement',
            mutation=delta,review=negative),restoredActualClosedPanelPairs=restored,
        inputFilesUnchanged=unchanged,
        scope='The same canonical outer-panel lap gate used by full construction, over actual saved/evaluated meshes. One temporary real vertex is pushed through an adjacent lap while retaining closed topology. No profile/scene saved, threshold changed, or full/native/moving acceptance inferred.')
    args.output.resolve().write_text(json.dumps(result,indent=2)+'\n')
    print('PANEL_LAP_REGRESSION',result['status'],flush=True)


if __name__=='__main__':main()
