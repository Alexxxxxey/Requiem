"""Size and polish the shipped loose gemstones. Requires NumPy and Pillow."""
import argparse
from io import BytesIO
from pathlib import Path
from struct import pack

import numpy as np
from PIL import Image

from build_light_wisp import block, named, object_data, refs, string
from build_offhand_throw_animation import HEADER
from build_requiem_cities_side_room import encode, surfaces

ROOT = Path(__file__).resolve().parents[1]
PREVIEW = ROOT / 'optional/requiem_gem_preview'
# Maximum horizontal span in NIF units. The retail gold_001 coin spans 4.48.
WIDTHS = {
    'amethyst': 2.60, 'blackpearl': 1.80, 'diamond': 2.20, 'emerald': 2.55,
    'garnet': 2.60, 'jade': 3.15, 'moonstone': 3.25, 'onyx': 2.70,
    'pearl': 1.70, 'ruby': 2.45, 'sapphire': 2.50, 'topaz': 2.70,
}
PEARLS = {'pearl', 'blackpearl'}
CABOCHONS = {'jade', 'moonstone', 'onyx'}
# Opacity in the native alpha-blend pass, ordinary first and flawless second.
# Small changes suffice on a stone only a few dozen pixels wide in the world.
OPACITY = {
    'diamond': (.81, .70), 'topaz': (.85, .75), 'amethyst': (.87, .78),
    'sapphire': (.90, .82), 'ruby': (.91, .83), 'emerald': (.92, .85),
    'garnet': (.95, .89), 'moonstone': (.96, .91),
}


def reflection_map(soft):
    """Broad reflections stay legible on small objects, with dark gaps between them."""
    y, x = np.mgrid[-1:1:128j, -1:1:128j]
    u = .88*x + .48*y
    v = -.48*x + .88*y
    spread = 1.4 if soft else 1.0
    key = np.exp(-((u+.22)/(.145*spread))**2 - ((v-.11)/(.48*spread))**4)
    rim = np.exp(-((u-.39)/(.14*spread))**2 - ((v+.19)/(.34*spread))**2)
    cross = np.exp(-((v+.48)/(.10*spread))**2 - ((u+.12)/(.42*spread))**2)
    rgb = (key[..., None]*np.array([248, 249, 255])
           + rim[..., None]*np.array([209, 184, 145])
           + cross[..., None]*np.array([130, 146, 161]))
    return Image.fromarray(np.uint8(np.clip(rgb * (.72 if soft else 1.0), 0, 255)))


def source(texture):
    return block('NiSourceTexture', named('') + pack('<B', 1) + string(texture) + pack('<IIIB', 6, 2, 3, 1))


def finish(path, key, flawless):
    (texture, vertices, faces), = surfaces(path)
    span = np.ptp(vertices[:, :2], axis=0).max()
    if not np.isclose(span, WIDTHS[key], rtol=1e-6):
        vertices[:, :3] = (vertices[:, :3] * (WIDTHS[key] / span)).astype(np.float32)
    if key in PEARLS:
        strength, gloss = (.86, 38) if flawless else (.64, 24)
    elif key in CABOCHONS:
        strength, gloss = (.95, 50) if flawless else (.72, 30)
    else:
        strength, gloss = (1.0, 48) if flawless else (.90, 30)
    color = (strength, strength, strength)
    opacity = OPACITY.get(key, (1.0, 1.0))[int(flawless)]
    # OpenMW uses either the diffuse material or vertex colour for object alpha.
    vertices[:, 11] = opacity
    shape_properties = (1, 4, 6, 9) if opacity < 1.0 else (1, 4, 6)
    material = named(path.stem) + pack('<H14f', 0, 1,1,1, 1,1,1, *color, 0,0,0, gloss,opacity)
    env = 'polish_soft' if key in PEARLS | CABOCHONS else 'polish_cut'
    # TES3 sphere map, environment effect, trilinear filtering. The effect
    # belongs to the node that owns the rendered shape (indices 0, 2 and 7).
    identity = (1,0,0, 0,1,0, 0,0,1)
    effect = object_data('') + refs(()) + pack('<12f5IB4f3h',
        *identity, 0,0,0, 2,3,2,2,8, 0, 1,0,0,0, 0,-75,0)
    records = [
        block('NiNode', object_data(path.stem) + refs((7, 2)) + refs((7,))),
        block('NiMaterialProperty', material),
        block('NiTriShape', object_data(key, shape_properties) + pack('<ii', 3,-1)),
        block('NiTriShapeData', encode([(vertices, faces)], False)),
        block('NiTexturingProperty', named('') + pack('<HIIIiIII6x',0,2,7,1,5,3,2,0) + bytes(24)),
        source(texture),
        block('NiSpecularProperty', named('') + pack('<H', 1)),
        block('NiTextureEffect', effect),
        source('textures\\Requiem\\gems\\' + env + '.png'),
    ]
    if opacity < 1.0:
        # Source alpha / one minus source alpha, normal back-to-front sorting.
        records.append(block('NiAlphaProperty', named('') + pack('<HB', 237, 0)))
    return HEADER + pack('<I', len(records)) + b''.join(records) + refs((0,))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Verify both shipped copies without writing')
    check = parser.parse_args().check

    def publish(rel, data):
        for location in (ROOT, PREVIEW):
            path = location / rel
            if path.exists() and path.read_bytes() == data:
                continue
            if check:
                raise ValueError(f'Stale gemstone asset: {path}')
            path.write_bytes(data)

    for soft, name in ((True, 'polish_soft'), (False, 'polish_cut')):
        output = BytesIO()
        reflection_map(soft).save(output, 'PNG')
        publish(f'textures/Requiem/gems/{name}.png', output.getvalue())
    for key in WIDTHS:
        for quality in ('regular', 'flawless'):
            rel = Path(f'meshes/Requiem/gems/{key}_{quality}.nif')
            publish(rel, finish(ROOT / rel, key, quality == 'flawless'))
    print('Verified 24 loose gemstone meshes and two spherical reflection maps in both data directories.')


if __name__ == '__main__':
    main()
