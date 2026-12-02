"""Pack an imagegen-authored local detail pass into owned Robert DDS copies.

Original dependency DDS, UVs and geometry remain read-only. Only DXT1 blocks
touching the declared hand/foot UV support are replaced, including mip levels.
"""
import hashlib
import io
import json
from pathlib import Path
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def load_profile(path):
    path = ROOT / path
    cfg = json.loads(path.read_text())
    for key, pin in (('bodyJson', 'bodyJsonSha256'), ('guide', 'guideSha256')):
        assert sha(ROOT / cfg[key]) == cfg[pin], key
    return cfg


def uv_support(body, cfg):
    size = cfg['resolution']
    support, protected = (Image.new('L', (size, size)) for _ in range(2))
    draw = (ImageDraw.Draw(support), ImageDraw.Draw(protected))
    for mesh in body['meshes']:
        if 'loincloth' in mesh['sourceTexture'].lower():
            continue
        target = mesh['name'] in cfg['parts']
        points = np.asarray(mesh['uv']) * size
        for face in mesh['faces']:
            draw[0 if target else 1].polygon([tuple(points[i]) for i in face], fill=255)
    # Fade inside source islands; never modify a shared torso/wrist/ankle island.
    mask = np.asarray(support.filter(ImageFilter.MinFilter(cfg['insetKernel']))
                      .filter(ImageFilter.GaussianBlur(cfg['edgeFeather'])), dtype=float) / 255
    mask *= np.asarray(support) > 0
    mask[np.asarray(protected) > 0] = 0
    # Protect every complete top-level compression block that contains another
    # body part, so compression cannot leak a change into its otherwise exact UV.
    forbidden = np.asarray(protected).reshape(size//4, 4, size//4, 4).max(axis=(1, 3)) > 0
    mask[np.repeat(np.repeat(forbidden, 4, axis=0), 4, axis=1)] = 0
    return mask


def luminance(image):
    return np.asarray(image, dtype=float) @ np.array([.2126, .7152, .0722])


def blurred(values, radius):
    return np.asarray(Image.fromarray(np.uint8(np.clip(values, 0, 255)))
                      .filter(ImageFilter.GaussianBlur(radius)), dtype=float)


def authoring_field(reference, cfg, body):
    with Image.open(ROOT/cfg['guide']) as im:
        guide = im.convert('RGB').resize(reference.size, Image.Resampling.LANCZOS)
    old = luminance(reference)
    new = luminance(guide)
    old_low = blurred(old, cfg['detailRadius'])
    # Only the authored small/medium-scale luminance change is transferred.
    # Each race retains its own RGB pigment and broad painted lighting.
    delta = (new - blurred(new, cfg['detailRadius'])) - (old - old_low)
    delta = np.clip(delta, -cfg['maxReferenceDelta'], cfg['maxReferenceDelta'])
    return delta * cfg['strength'], old_low, uv_support(body, cfg)


def compose(source, field, cfg):
    delta, reference_low, mask = field
    base = np.asarray(source, dtype=float)
    local = blurred(luminance(source), cfg['detailRadius'])
    race_gain = np.clip(local / np.maximum(reference_low, 1), *cfg['raceGainRange'])
    change = delta * race_gain * mask
    result = np.uint8(np.clip(np.rint(base + change[..., None]), 0, 255))
    assert np.array_equal(result[mask == 0], np.uint8(base)[mask == 0])
    return Image.fromarray(result)


def dds_levels(raw):
    assert raw[:4] == b'DDS ' and raw[84:88] == b'DXT1'
    height, width = struct.unpack_from('<II', raw, 12)
    levels = struct.unpack_from('<I', raw, 28)[0]
    offset = 128
    for index in range(levels):
        w, h = max(1, width >> index), max(1, height >> index)
        length = max(1, (w+3)//4) * max(1, (h+3)//4) * 8
        yield index, w, h, offset, length
        offset += length
    assert offset == len(raw)


def patch_dds(raw, candidate, mask):
    result = bytearray(raw)
    support = Image.fromarray(np.uint8(mask > 0)*255)
    proof = []
    for index, width, height, offset, length in dds_levels(raw):
        im = candidate.resize((width, height), Image.Resampling.LANCZOS)
        encoded = io.BytesIO()
        im.save(encoded, format='DDS', pixel_format='DXT1')
        blocks = encoded.getvalue()[128:]
        assert len(blocks) == length
        # Include the downsampling footprint before selecting lower-level blocks.
        coverage = support.resize((width, height), Image.Resampling.LANCZOS)
        a = np.asarray(coverage) > 0
        bh, bw = max(1, (height+3)//4), max(1, (width+3)//4)
        padded = np.zeros((bh*4, bw*4), bool)
        padded[:height, :width] = a
        selected = padded.reshape(bh, 4, bw, 4).any(axis=(1, 3)).ravel()
        original = np.frombuffer(raw[offset:offset+length], np.uint8).reshape(-1, 8)
        updated = np.frombuffer(blocks, np.uint8).reshape(-1, 8)
        packed = original.copy()
        packed[selected] = updated[selected]
        assert np.array_equal(packed[~selected], original[~selected])
        result[offset:offset+length] = packed.tobytes()
        proof.append({'level': index, 'size': [width, height],
                      'changedBlocks': int(np.any(packed != original, axis=1).sum()),
                      'allowedBlocks': int(selected.sum()),
                      'outsideAllowedBlocksIdentical': True})
    return bytes(result), proof


def build_textures(source_root, output_root, delivery, profile_path):
    cfg = load_profile(profile_path)
    reference_path = source_root / delivery['textures'][cfg['referenceTexture']]['source']
    assert sha(reference_path) == delivery['textures'][cfg['referenceTexture']]['sha256']
    with Image.open(reference_path) as im:
        reference = im.convert('RGB')
    assert reference.size == (cfg['resolution'],)*2
    body = json.loads((ROOT/cfg['bodyJson']).read_text())
    field = authoring_field(reference, cfg, body)
    rows = []
    for name in cfg['textures']:
        path = source_root / delivery['textures'][name]['source']
        assert sha(path) == delivery['textures'][name]['sha256']
        with Image.open(path) as im:
            source = im.convert('RGB')
        candidate = compose(source, field, cfg)
        raw, proof = patch_dds(path.read_bytes(), candidate, field[2])
        target = output_root / delivery['textureRoot'] / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(raw)
        with Image.open(target) as im:
            diff = np.abs(np.asarray(im.convert('RGB'), dtype=float)-np.asarray(source))
        rows.append({'file': name, 'sourceSha256': sha(path), 'sha256': sha(target),
                     'meanAbsoluteRgbChange': float(diff.mean()), 'mips': proof})
    return {'id': cfg['id'], 'profile': str(profile_path),
            'profileSha256': sha(ROOT/profile_path), 'guideSha256': cfg['guideSha256'],
            'parts': cfg['parts'], 'textures': rows, 'sourceFilesModified': False,
            'nativeVisualAcceptance': 'UNTESTED'}


def encode_dds(image, *, pixel_format='DXT1'):
    """Full mip chain; the optional DXT5 path retains hair-card alpha."""
    assert pixel_format in ('DXT1', 'DXT5')
    raw = io.BytesIO()
    image.save(raw, format='DDS', pixel_format=pixel_format)
    header = bytearray(raw.getvalue()[:128])
    count = max(image.size).bit_length()
    struct.pack_into('<I', header, 8, struct.unpack_from('<I', header, 8)[0] | 0x20000)
    struct.pack_into('<I', header, 28, count)
    struct.pack_into('<I', header, 108, 0x401008)
    chunks = []
    for index in range(count):
        size = (max(1, image.width >> index), max(1, image.height >> index))
        level = image.resize(size, Image.Resampling.LANCZOS)
        buf = io.BytesIO()
        level.save(buf, format='DDS', pixel_format=pixel_format)
        chunks.append(buf.getvalue()[128:])
    return bytes(header)+b''.join(chunks)


def build_first_person_textures(output_root, delivery, profile_path):
    cfg = load_profile(profile_path)
    assert sha(ROOT/cfg['nailGuide']) == cfg['nailGuideSha256']
    size, old_size = cfg['resolution'], cfg['sourceResolution']
    scale = size / old_size
    body = json.loads((ROOT/cfg['bodyJson']).read_text())
    with Image.open(output_root/delivery['textureRoot']/cfg['referenceTexture']) as im:
        reference = im.convert('RGB').resize((size, size), Image.Resampling.LANCZOS)
    with Image.open(ROOT/cfg['guide']) as im:
        guide = im.convert('RGB')
    authored = reference.copy()
    for index, box in enumerate((cfg['crop'], cfg['mirroredCrop'])):
        x0, y0, x1, y1 = [round(value*scale) for value in box]
        patch = guide.transpose(Image.Transpose.FLIP_LEFT_RIGHT) if index else guide
        authored.paste(patch.resize((x1-x0, y1-y0), Image.Resampling.LANCZOS), (x0, y0))
    # Nails are ten separate real mesh components/UV islands, not finger pads.
    # Pack each authored plate onto its measured native island independently.
    with Image.open(ROOT/cfg['nailGuide']) as im:
        nails = im.convert('RGB')
    for island in cfg['nailIslands']:
        x0,y0,x1,y1 = [round(value*scale) for value in island['uv']]
        authored.paste(nails.crop(island['guide']).resize((x1-x0,y1-y0),Image.Resampling.LANCZOS),(x0,y0))
    old, new = luminance(reference), luminance(authored)
    low = blurred(old, cfg['detailRadius'])
    delta = (new-blurred(new, cfg['detailRadius']))-(old-low)
    delta = np.clip(delta, -cfg['maxReferenceDelta'], cfg['maxReferenceDelta'])*cfg['strength']
    field = delta, low, uv_support(body, cfg)
    rows = []
    for variant in delivery['variants']:
        name = variant['code']+'_f.dds'
        source = output_root/delivery['textureRoot']/name
        with Image.open(source) as im:
            image = im.convert('RGB').resize((size, size), Image.Resampling.LANCZOS)
        target_name = variant['code']+cfg['filenameSuffix']
        target = output_root/delivery['textureRoot']/target_name
        target.write_bytes(encode_dds(compose(image, field, cfg)))
        rows.append({'file': str(target.relative_to(output_root)), 'sha256': sha(target),
                     'bodyTextureSha256': sha(source), 'resolution': size, 'mips': size.bit_length()})
    return {'id': cfg['id'], 'profile': str(profile_path), 'profileSha256': sha(ROOT/profile_path),
            'guideSha256': cfg['guideSha256'], 'nailGuideSha256':cfg['nailGuideSha256'],
            'nailIslands':cfg['nailIslands'], 'textures': rows, 'nativeVisualAcceptance': 'UNTESTED'}
