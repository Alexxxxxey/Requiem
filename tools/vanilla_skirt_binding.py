"""Project a retail skirt's actual NiSkinData weights onto an authored wrap shell."""
import hashlib
import json

import numpy as np

from body_study_wraps import ROOT, SkinSurface, make_short_outer_panel
from build_offhand_throw_animation import Reader
from build_requiem_cities_side_room import surfaces
from requiem_body import _native_surface_blocks


def load_wrap_profile(path):
    trial = json.loads(path.read_text())
    if 'geometryProfile' in trial:
        reference = (ROOT / trial['geometryProfile']).read_bytes()
        if hashlib.sha256(reference).hexdigest() != trial['geometrySha256']:
            raise ValueError('The skirt binding requires its reviewed geometry profile')
        trial = {**load_wrap_profile(ROOT / trial['geometryProfile']), **trial}
    return trial


def wrap_native_names(profile):
    pieces = list(profile['shortOuterWrap']['panels'])
    detail = profile.get('hipTie')
    if detail:
        pieces += [detail['drape'], *detail['strips']]
    return [piece['nativeName'] for piece in pieces]


def build_wrap_panels(trial, base, body, skirt_nif=None, direct=False):
    surface = SkinSurface(body, dict(base, skinParts=base['upperSkinParts']))
    pattern = trial['shortOuterWrap']
    if 'frontUnderlap' in trial:
        pattern = dict(pattern,frontUnderlap=trial['frontUnderlap'])
    panels = [make_short_outer_panel(body, None, surface, pattern, panel, base)
              for panel in pattern['panels']]
    binding = trial.get('skirtBinding')
    if binding:
        if skirt_nif is None:
            raise ValueError(f"Pass --skirt-nif with {binding['archivePath']} extracted from Morrowind.bsa")
        apply_skirt_binding(panels, body, skirt_nif, binding, base['sectionAxisY'], direct)
    elif skirt_nif is not None or direct:
        raise ValueError('Choose a profile with a retail skirt binding')
    if trial.get('hipTie'):
        from robert_hip_tie import hang_rear_sections, make_tied_drapery, press_front_sections
        panels += make_tied_drapery(panels, base, trial['hipTie'], trial.get('drapeRefinement'))
        if 'frontPress' in trial:
            press_front_sections(panels[:3], base, trial['frontPress'])
        if 'rearFall' in trial:
            hang_rear_sections(panels[:3], surface, base, trial['rearFall'])
    return panels


def donor_surface(path, body, binding):
    raw = path.read_bytes()
    if hashlib.sha256(raw).hexdigest() != binding['sourceSha256']:
        raise ValueError(f"Expected the retail mesh from {binding['archivePath']}")
    layout = _native_surface_blocks(raw)
    shape = layout['shapes'][binding['shape']]
    instance = layout['instances'][shape['instance']]
    palette = layout['skins'][instance['data']]['palette']
    pivots, weights = {}, {}
    for link, entry in zip(instance['links'], palette):
        bone = layout['nodes'][link]
        b = np.array(entry['inverseBind'])
        pivots[bone] = np.linalg.solve(b[:9].reshape(3, 3) * b[12], -b[9:12])
        weights[bone] = entry['rows']

    # Some stock NIFs store non-1 true words for the vertex array.
    reader = Reader(layout['records'][shape['geometry']])
    assert reader.string() == 'NiTriShapeData'
    count, present = reader.take('HI')
    assert present
    points = np.frombuffer(reader.data, '<f4', count * 3, reader.pos).reshape(count, 3)
    index = list(layout['shapes']).index(binding['shape'])
    _, _, faces = list(surfaces(path, allow_untextured=True))[index]

    # Align native rest axes through the named hips and spine. The transforms
    # attached to vanilla shape nodes can orient the skirt horizontally.
    target = {bone: np.asarray(body['bones'][bone]['world'])[:3, 3] for bone in pivots}
    def basis(joints):
        right = joints['Bip01 R Thigh'] - joints['Bip01 L Thigh']
        right /= np.linalg.norm(right)
        up = joints['Bip01 Spine'] - joints['Bip01 Pelvis']
        front = np.cross(up, right)
        front /= np.linalg.norm(front)
        return np.column_stack((right, front, np.cross(right, front)))
    pelvis = 'Bip01 Pelvis'
    points = (points - pivots[pelvis]) @ basis(pivots) @ basis(target).T + target[pelvis]
    mesh = dict(name=binding['shape'], vertices=points, faces=faces, weights=weights)
    return SkinSurface({'meshes': [mesh]}, {'skinParts': [binding['shape']], 'transferCandidateCount': 8})


def sample_weights(surface, mesh, height_offset):
    points = np.array(mesh['midSurfacePoints'])
    points[:, 2] += height_offset
    return [surface.transfer(point)[0] for point in points]


def transfer_weights(mesh, samples, fraction):
    count = len(mesh['midSurfacePoints'])
    original = {bone: dict(entries) for bone, entries in mesh['weights'].items()}
    bones = sorted(set(original) | {bone for row in samples for bone in row})
    sources = mesh['midSurfaceIndices']
    result = {}
    for bone in bones:
        entries = original.get(bone, {})
        field = (np.array([entries.get(i, 0.) for i in range(count)]) * (1 - fraction)
                 + np.array([row.get(bone, 0.) for row in samples]) * fraction)
        rows = [[i, float(field[source])] for i, source in enumerate(sources) if field[source] > 0.]
        if rows:
            result[bone] = rows
    mesh['weights'] = result


def apply_skirt_binding(meshes, body, path, binding, section_axis_y, direct=False):
    surface = donor_surface(path, body, binding)
    blend = binding['blend']
    for index, mesh in enumerate(meshes):
        samples = sample_weights(surface, mesh, binding['sourceHeightOffset'])
        # Each duplicate on the inside, rim and UV seam uses the same field.
        if direct:
            fraction = 1.
        else:
            points = np.array(mesh['midSurfacePoints'])
            angle = np.degrees(np.arctan2(abs(points[:, 0]), points[:, 1] - section_axis_y))
            table = blend['panels'][index]
            fraction = np.array([np.interp(meridian, blend['angles'],
                                           [np.interp(z, blend['heights'], row) for row in table])
                                 for meridian, z in zip(angle, points[:, 2])])
        transfer_weights(mesh, samples, fraction)
        mesh['bindingAdjustment'] = {'method': 'Retail skirt bind-space barycentric transfer',
                                     'sourceSha256': binding['sourceSha256'],
                                     'meanDonorFraction': float(np.mean(fraction))}
