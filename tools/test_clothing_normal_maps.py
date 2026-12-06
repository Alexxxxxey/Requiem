"""Check normal-map coverage from shipped clothing records and worn NIF materials."""
import struct
from pathlib import Path

from PIL import Image

from build_clothing_fitting_records import ADDONS, ROOT
from build_ingredient_harvest_patch import records
from requiem_body import Reader, _native_surface_blocks


def worn_meshes(addon):
    models = {}
    equipped_parts = set()
    for record in records(addon):
        if record.kind == b'BODY':
            model = dict(record.fields).get('MODL', b'').rstrip(b'\0')
            models[record.rid] = Path(model.decode('cp1251').replace('\\', '/'))
        elif record.kind == b'CLOT' or (record.kind == b'ARMO' and record.rid == 'req_ash_road_headwrap'):
            for tag, value in record.fields:
                if tag in ('BNAM', 'CNAM'):
                    equipped_parts.add(value.rstrip(b'\0').decode('cp1251').lower())
    return {ROOT / 'meshes' / model for part, model in models.items()
            if part in equipped_parts and model.parts and model.parts[0].lower() == 'requiem'}


def base_textures(mesh):
    layout = _native_surface_blocks(mesh.read_bytes(), allow_duplicate_shapes=True)
    for shape in layout['shapes'].values():
        for index in shape['properties']:
            if layout['kinds'][index] != 'NiTexturingProperty':
                continue
            prop = Reader(layout['records'][index])
            prop.string()
            prop.string()
            _, _, _, _, count = prop.take('iiHII')
            if not count or not prop.take('I'):
                continue
            source_index = prop.take('i')
            assert layout['kinds'][source_index] == 'NiSourceTexture', mesh
            source = Reader(layout['records'][source_index])
            source.string()
            source.string()
            source.take('ii')
            if not source.take('B'):
                continue
            path = Path(source.string().replace('\\', '/'))
            if path.parts[0].lower() == 'textures':
                path = Path(*path.parts[1:])
            if path.parts[0].lower() == 'requiem':
                yield ROOT / 'textures' / path


def test_clothing_normal_maps():
    meshes = set().union(*(worn_meshes(ROOT / addon) for addon in ADDONS))
    assert meshes, 'No worn Requiem clothing meshes found'
    textures = {path for mesh in meshes for path in base_textures(mesh)}
    assert textures, 'No Requiem clothing base textures found'
    for diffuse in sorted(textures):
        assert diffuse.is_file(), diffuse
        normal = diffuse.with_name(diffuse.stem + '_n.dds')
        assert normal.is_file(), f'Missing normal map for {diffuse}'
        with normal.open('rb') as stream:
            header = stream.read(128)
        with Image.open(normal) as image:
            assert image.format == 'DDS', normal
            assert struct.unpack_from('<I', header, 28)[0] == max(image.size).bit_length(), normal
            image.load()


if __name__ == '__main__':
    test_clothing_normal_maps()
    print('PASS: worn Requiem clothing base textures have readable DDS normal maps and mipmaps.')
