#!/usr/bin/env python3
"""Read-only source cloth binding audit with actual normalized-wrong controls."""
import argparse
import json
from pathlib import Path
import sys
import bpy
import bmesh
ROOT=Path(__file__).resolve().parents[5]
sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_fit as fit


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--scene',type=Path,required=True)
    parser.add_argument('--profile',type=Path,required=True)
    parser.add_argument('--output',type=Path,required=True)
    args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    paths=[args.scene.resolve(),args.profile.resolve()]
    pins={str(p):fit.sha256(p) for p in paths}
    profile=json.loads(paths[1].read_text())
    bpy.ops.wm.open_mainfile(filepath=str(paths[0]))
    main=bpy.data.objects['Skirt / continuous opaque cloth']
    outer=bpy.data.objects['Skirt / overlapping outer panel 0']
    positive_main=fit.source_cloth_binding_review(main,profile)
    positive_outer=fit.source_cloth_binding_review(outer,profile)
    assert positive_main['status']==positive_outer['status']=='PASS'
    vertex=next(v for v in main.data.vertices if any(g.weight>.05 and main.vertex_groups[g.group].name!='Bip01 Pelvis' for g in v.groups))
    original={main.vertex_groups[g.group].name:g.weight for g in vertex.groups}
    for group in main.vertex_groups:group.remove([vertex.index])
    main.vertex_groups['Bip01 Pelvis'].add([vertex.index],1.,'REPLACE')
    normalized_wrong=fit.source_cloth_binding_review(main,profile)
    assert normalized_wrong['status']=='FAIL' and normalized_wrong['failingVertices']>=1
    for group in main.vertex_groups:group.remove([vertex.index])
    for name,value in original.items():main.vertex_groups[name].add([vertex.index],value,'REPLACE')
    restored=fit.source_cloth_binding_review(main,profile)
    assert restored['status']=='PASS'
    original_ref=outer['sourceClothReference'];outer['sourceClothReference']='BODY'
    try:
        wrong_layer_reference=fit.source_cloth_binding_review(outer,profile)
    except AssertionError as error:
        wrong_layer_reference=dict(status='FAIL invalid source-surface contract rejected',reason=str(error))
    else:
        assert wrong_layer_reference['status']=='FAIL' and wrong_layer_reference['failingVertices']>=1
    finally:
        outer['sourceClothReference']=original_ref
    wrong_diagonal=None
    if outer.get('sourceClothVertexMap') is not None:
        original_mesh=outer.data;temporary=original_mesh.copy();outer.data=temporary
        try:
            working=bmesh.new();working.from_mesh(temporary)
            edge=next(edge for edge in working.edges if len(edge.link_faces)==2
                and all(len(face.verts)==3 for face in edge.link_faces)
                and len(set(vertex for face in edge.link_faces for vertex in face.verts))==4)
            rotated=bmesh.ops.rotate_edges(working,edges=[edge],use_ccw=False)
            assert rotated['edges'],'Negative diagonal control did not rotate an edge'
            working.to_mesh(temporary);working.free();temporary.update();bpy.context.view_layer.update()
            wrong_diagonal=fit.source_cloth_binding_review(outer,profile)
            assert wrong_diagonal['status']=='FAIL'
            assert wrong_diagonal['actualLiningVertexMap']['unmatchedOrReversedSourceTriangles']>=2
        finally:
            outer.data=original_mesh;bpy.data.meshes.remove(temporary);bpy.context.view_layer.update()
        assert fit.source_cloth_binding_review(outer,profile)['status']=='PASS'
    assert all(fit.sha256(Path(n))==d for n,d in pins.items())
    result=dict(status='PASS full source cloth weights and actual negative controls',
        checkerSha256=fit.sha256(Path(__file__)),fitCheckerSha256=fit.sha256(Path(fit.__file__)),
        inputSha256=pins,positiveBodyReference=positive_main,positiveLiningReference=positive_outer,
        negativeNormalizedWrongWeights=dict(status='PASS rejected normalized wrong weights',
            mutatedVertex=vertex.index,review=normalized_wrong),
        negativeWrongLayerReference=dict(status='PASS rejected wrong source surface',review=wrong_layer_reference),
        negativeActualOtherDiagonal=None if wrong_diagonal is None else
            dict(status='PASS rejected actual alternate panel diagonal while preserving complete weights',review=wrong_diagonal),
        restoredOriginalWeights=restored,inputFilesUnchanged=True,
        scope='Mutations only in loaded memory; the saved BLEND/profile are never changed. Full-field accuracy is independent of normalization and source-surface choice.')
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print('SOURCE_CLOTH_REGRESSION',result['status'],flush=True)

if __name__=='__main__':main()
