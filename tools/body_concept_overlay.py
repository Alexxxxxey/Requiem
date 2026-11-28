"""Measured, uniformly registered overlays of an actual body and drawn concepts.

This is an audit plot: project the evaluated mesh, rasterize its silhouette and
place that contour over the unchanged drawing. Never deform either source to
improve agreement. Concept pixels are illustrative, not anatomical ground truth.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FOLDER = ROOT / 'docs/assets/bodies/female_fit_v1/shoulder_study_v3/concept_comparison'
REFERENCE = ROOT / 'docs/assets/character_visuals/body3_b4_reference_v1/color'
MODEL_COLOR = (202, 24, 118)


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def font(size):
    path = Path('/System/Library/Fonts/Supplemental/Arial.ttf')
    return ImageFont.truetype(str(path) if path.exists() else 'DejaVuSans.ttf', size)


def rasterize(view, names=None):
    """Union actual projected triangles; masks are data, not painted anatomy."""
    mask = Image.new('L', tuple(view['canvasPixels']), 0)
    draw = ImageDraw.Draw(mask)
    for part in view['objects']:
        if not part['maskEnabled'] or (names is not None and part['name'] not in names):
            continue
        points = part['vertices2D']
        for face, front in zip(part['faces'], part['facesFrontFacing']):
            if not front and part['kind'] == 'body':
                continue
            draw.polygon([tuple(points[i]) for i in face], fill=255)
    return mask


def transform(mask, scale, dx, dy, size):
    return mask.transform(size, Image.Transform.AFFINE,
        (1 / scale, 0, -dx / scale, 0, 1 / scale, -dy / scale),
        resample=Image.Resampling.BILINEAR)


def center_skin_width(image, x, ys):
    """Visible central waist run, avoiding detached arms in the relaxed drawing.

    Skin-background chroma separation is reviewed manually; bridge at most two
    isolated highlight pixels. Report a median of the narrowest five rows and
    a two-pixel edge uncertainty, rather than an invented whole-body score.
    """
    data = np.asarray(image).astype(int)
    rows = []
    for y in range(*ys):
        rgb = data[y]
        mask = (rgb[:, 0] - rgb[:, 1] > 6) & (rgb[:, 0] > 70)
        source = mask.copy()
        for i in range(x - 130, x + 130):
            if not source[i] and source[i-1] and (source[i+1] or source[i+2]):
                mask[i] = True
        if not mask[x]:
            continue
        left = right = x
        while left > 0 and mask[left-1]:
            left -= 1
        while right < len(mask)-1 and mask[right+1]:
            right += 1
        rows.append({'y': y, 'left': left, 'right': right, 'width': right-left+1})
    picked = sorted(rows, key=lambda row: row['width'])[:5]
    assert len(picked) == 5
    return {'width': float(np.median([r['width'] for r in picked])),
            'selectedRows': picked, 'edgeUncertaintyPixels': 2,
            'method': 'central visible skin, five narrowest rows in explicit waist band'}


def mask_waist_width(mask, x, ys):
    data = np.asarray(mask) > 127
    rows = []
    for y in range(*ys):
        row = data[y]
        if not row[x]:
            continue
        left = right = x
        while left > 0 and row[left-1]:
            left -= 1
        while right < len(row)-1 and row[right+1]:
            right += 1
        rows.append({'y': y, 'left': left, 'right': right, 'width': right-left+1})
    picked = sorted(rows, key=lambda r: r['width'])[:5]
    assert len(picked) == 5
    return {'width': float(np.median([r['width'] for r in picked])), 'selectedRows': picked}


def leg_rows(binary, band, axis, half_width):
    rows = []
    for y in range(*band):
        row = binary[y].copy()
        # Ignore one-pixel pigment highlights without extending skin edges.
        row[1:-1] |= binary[y, :-2] & binary[y, 2:]
        xx = np.flatnonzero(row[max(0, axis-half_width):axis+half_width]) + max(0, axis-half_width)
        groups = np.split(xx, np.where(np.diff(xx) > 1)[0]+1)
        groups = [g for g in groups if len(g) >= 8]
        if len(groups) != 2:
            continue
        rows.append({'y': y, 'widths': [int(g[-1]-g[0]+1) for g in groups],
                     'centerSeparation': float((groups[1][0]+groups[1][-1]-groups[0][0]-groups[0][-1])/2)})
    assert len(rows) >= 5, (band, rows)
    return {'rows': rows, 'meanIndividualWidth': float(np.median([np.mean(r['widths']) for r in rows])),
            'centerSeparation': float(np.median([r['centerSeparation'] for r in rows]))}


def layer(mask):
    # A thin measured contour remains readable over all actual concept colors.
    edge = Image.fromarray(np.maximum(0,
        np.asarray(mask.filter(ImageFilter.MaxFilter(3))).astype(int) -
        np.asarray(mask.filter(ImageFilter.MinFilter(3))).astype(int)).astype('uint8'))
    out = Image.new('RGBA', mask.size, MODEL_COLOR + (0,))
    alpha = Image.fromarray(np.maximum(np.asarray(mask)*0.13,
                                      np.asarray(edge)*0.92).astype('uint8'))
    out.putalpha(alpha)
    return out


def profile_registration_diagnostic(projections, registration, output):
    """Show why one horizontal registration cannot establish a contour defect.

    The three columns use the exact same projected triangles and isotropic
    scale. Only screen translation varies; neither the model nor the drawing
    is edited, posed or stretched to fit another body region.
    """
    output = Path(output)
    data = json.loads(Path(projections).read_text())
    config = json.loads(Path(registration).read_text())
    reference = config['references'][0]
    settings = reference['views']['profile']
    view = data['poses']['t']['views']['profile']
    view['canvasPixels'] = data['canvasPixels']
    anchors = view['anchors']
    scale = ((settings['floorY']-settings['shoulderY']) /
             (anchors['floorAxis2D'][1]-anchors['shoulderAxis2D'][1]))
    dx = settings['axisX']-scale*anchors['floorAxis2D'][0]
    dy = settings['floorY']-scale*anchors['floorAxis2D'][1]
    image_path = REFERENCE/reference['file']
    source = Image.open(image_path).convert('RGBA')
    mask = rasterize(view)
    page = Image.new('RGB', (900, 1120), '#f4f3f6')
    draw = ImageDraw.Draw(page)
    shifts = ((0, 'Ось голени'), (18, 'Центр живота +18 px'), (-9, 'Верх спины −9 px'))
    for index, (shift, label) in enumerate(shifts):
        actual = transform(mask, scale, dx+shift, dy, source.size)
        picture = Image.alpha_composite(source, layer(actual)).crop((990, 65, 1155, 680))
        page.paste(picture.resize((264, 984), Image.Resampling.LANCZOS), (18+index*300, 75))
        draw.text((18+index*300, 20), label, font=font(23), fill='#24212c')
    draw.text((20, 1075), 'Только сдвиг проекции: форма и масштаб не менялись.', font=font(23), fill='#24212c')
    output.parent.mkdir(parents=True, exist_ok=True)
    page.save(output)
    recipe = {'projection': str(projections), 'projectionSha256': digest(projections),
              'registrationSha256': digest(registration), 'reference': str(image_path),
              'referenceSha256': digest(image_path), 'outputSha256': digest(output),
              'uniformScale': scale, 'translationXPixels': [s[0] for s in shifts],
              'literalCrop': [990, 65, 1155, 680], 'displayUniformScale': 1.6,
              'modelGeometryPoseOrReferenceEdited': False,
              'scope': 'Registration sensitivity diagnostic only; no anatomical or pose equivalence claim'}
    output.with_suffix('.json').write_text(json.dumps(recipe, ensure_ascii=False, indent=2)+'\n')
    return recipe


def build(projections, output=None, registration=None):
    """Input schema is shared with the read-only Blender projection exporter."""
    folder = Path(output) if output is not None else FOLDER
    folder.mkdir(parents=True, exist_ok=True)
    config_path = Path(registration) if registration is not None else folder / 'registration.json'
    config = json.loads(config_path.read_text())
    dataset = json.loads(Path(projections).read_text())
    breast_created = dataset.get('breastVolumeCreated', False)
    output = {'date': '2026-11-18',
        'scope': 'Illustrative silhouette comparison only; no model change or anatomical certification',
        'projectionSha256': digest(projections), 'registrationSha256': digest(config_path),
        'alignment': 'One isotropic scale from sole to outer deltoid top, followed by translation only',
        'perPartWarping': False, 'legReposing': False, 'results': [],
        'limits': ['AI drawings are not calibrated projections',
                   'Different leg stance remains visible',
                   'Head is a placeholder and excluded from registration',
                   ('New breast volume is compared through opaque drawn linen; not a calibrated bare contour'
                    if breast_created else 'Breast volume is intentionally absent'),
                   'Linen covers the pelvis; cloth contour is not bare-body volume']}
    for reference in config['references']:
        image_path = REFERENCE / reference['file']
        concept = Image.open(image_path).convert('RGB')
        cards = []
        receipt = {'reference': str(image_path.relative_to(ROOT)), 'sha256': digest(image_path),
                   'pose': reference['pose'], 'views': []}
        for view_name in ('front', 'profile', 'back'):
            settings = reference['views'][view_name]
            view = dataset['poses'][reference['pose']]['views'][view_name]
            view['canvasPixels'] = dataset['canvasPixels']
            anchors = {'floorY': view['anchors']['floorAxis2D'][1],
                       'shoulderY': view['anchors']['shoulderAxis2D'][1],
                       'axisX': view['anchors']['floorAxis2D'][0]}
            scale = ((settings['floorY'] - settings['shoulderY']) /
                     (anchors['floorY'] - anchors['shoulderY']))
            dx = settings['axisX'] - scale * anchors['axisX']
            dy = settings['floorY'] - scale * anchors['floorY']
            mask = transform(rasterize(view), scale, dx, dy, concept.size)
            overlay = Image.alpha_composite(concept.convert('RGBA'), layer(mask)).convert('RGB')
            overlay.save(folder / (reference['id'] + '_' + view_name + '_uncropped.png'))
            crop = tuple(settings['plotCrop'])
            source = overlay.crop(crop)
            resize_scale = 850 / source.height
            target_size = (round(source.width * resize_scale), 850)
            source = source.resize(target_size, Image.Resampling.LANCZOS)
            cards.append((source, settings['label']))
            row = {'view': view_name, 'modelAnchors': anchors, 'conceptAnchors': settings,
                   'scaleXY': [scale, scale], 'translationXY': [dx, dy],
                   'plotCrop': list(crop), 'plotUniformScale': resize_scale}
            if view_name == 'front':
                measured = center_skin_width(concept, round(settings['axisX']),
                                              settings['waistYBand'])
                actual = mask_waist_width(mask, round(settings['axisX']),
                                          settings.get('modelWaistYBand', settings['waistYBand']))
                row['waist'] = {'concept': measured, 'model': actual,
                    'modelMinusConceptPercent': (actual['width'] / measured['width'] - 1) * 100,
                    'registrationShoulderUncertaintyPixels': settings['shoulderYUncertainty'],
                    'quantizedNarrowestRowDeltaPixels': float(np.median([r['y'] for r in measured['selectedRows']]) -
                                                              np.median([r['y'] for r in actual['selectedRows']])),
                    'minimumHeightScope': 'Quantized five-row raster statistic only; a broad near-flat waist has no stable anatomical minimum here. Use exact mesh sections before reshaping.'}
                pixels = np.asarray(concept).astype(int)
                skin = (pixels[:, :, 0]-pixels[:, :, 1] > 6) & (pixels[:, :, 0] > 70)
                model_binary = np.asarray(mask) > 127
                for field, band in settings['legMeasureBands'].items():
                    concept_metric = leg_rows(skin, band, round(settings['axisX']), settings['legMeasureHalfWidth'])
                    model_metric = leg_rows(model_binary, band, round(settings['axisX']), settings['legMeasureHalfWidth'])
                    row[field] = {'concept': concept_metric, 'model': model_metric,
                        'individualWidthDeltaPercent': (model_metric['meanIndividualWidth']/concept_metric['meanIndividualWidth']-1)*100,
                        'centerSeparationRatio': model_metric['centerSeparation']/concept_metric['centerSeparation']}
                if 'armSpanEndpointsX' in settings:
                    bbox = mask.getbbox()
                    span = bbox[2]-bbox[0]
                    ref_span = settings['armSpanEndpointsX'][1]-settings['armSpanEndpointsX'][0]
                    row['armSpan'] = {'conceptPixels': ref_span, 'modelPixels': span,
                                      'deltaPercent': (span/ref_span-1)*100,
                                      'conceptEndpointUncertaintyPixels': 3}
            receipt['views'].append(row)
        page = Image.new('RGB', (1660, 1080), '#f4f3f6')
        draw = ImageDraw.Draw(page)
        draw.text((32, 22), reference['title'], font=font(35), fill='#24212c')
        draw.line((35, 88, 84, 88), fill=MODEL_COLOR, width=5)
        draw.text((98, 73), 'контур текущей 3D-модели', font=font(24), fill='#24212c')
        draw.text((600, 73), 'под ним — исходный рисунок', font=font(24), fill='#24212c')
        for index, (card, label) in enumerate(cards):
            x = index * 550 + (550-card.width)//2
            page.paste(card, (x, 150))
            draw.text((index*550+275, 132), label, anchor='mm', font=font(26), fill='#24212c')
        draw.text((32, 1010), 'Совмещены уровень пола и высота плеч; постановка ног сохранена.',
                  font=font(24), fill='#24212c')
        note = ('Голова пока условная; на рисунке грудь и таз закрыты тканью.' if breast_created
                else 'Голова условная; объём груди ещё не создан; таз закрыт тканью на концепте.')
        draw.text((32, 1046), note,
                  font=font(22), fill='#595363')
        out = folder / ('overlay_' + reference['id'] + '.png')
        page.save(out)
        receipt.update(output=out.name, outputSha256=digest(out))
        if reference['id'] == 't':
            # Keep the entire hand-to-hand contour visible as arm-span evidence.
            # These are literal crops of the same registered image, never a
            # separately scaled arm or silhouette.
            page = Image.new('RGB', (1900, 1080), '#f4f3f6')
            draw = ImageDraw.Draw(page)
            draw.text((32, 22), 'Т-поза · полная ширина рук', font=font(35), fill='#24212c')
            draw.line((35, 88, 84, 88), fill=MODEL_COLOR, width=5)
            draw.text((98, 73), 'контур текущей 3D-модели поверх исходного рисунка',
                      font=font(24), fill='#24212c')
            for index, view_name in enumerate(('front', 'back')):
                settings = reference['views'][view_name]
                source = Image.open(folder / ('t_' + view_name + '_uncropped.png')).convert('RGB')
                source = source.crop(tuple(settings['fullArmPlotCrop']))
                resize_scale = 850 / source.height
                source = source.resize((round(source.width*resize_scale), 850),
                                       Image.Resampling.LANCZOS)
                x = index*950 + (950-source.width)//2
                page.paste(source, (x, 150))
                draw.text((index*950+475, 132), settings['label'], anchor='mm',
                          font=font(26), fill='#24212c')
            draw.text((32, 1010), 'Совмещены уровень пола и высота плеч; руки не растягивались.',
                      font=font(24), fill='#24212c')
            draw.text((32, 1046), 'Рисунок — качественный ориентир. Разница позы кистей входит в размах.',
                      font=font(22), fill='#595363')
            out = folder / 'overlay_t_full_arms.png'
            page.save(out)
            receipt['fullArmOutput'] = out.name
            receipt['fullArmOutputSha256'] = digest(out)
        output['results'].append(receipt)
    (folder / 'comparison_receipt.json').write_text(json.dumps(output, ensure_ascii=False, indent=2)+'\n')
    return output


if __name__ == '__main__':
    build(FOLDER / 'model_projections.json')
