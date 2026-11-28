"""Build an additive short-wrap fitting overlay from the selected Visuals body."""
import argparse
import hashlib
import json
from pathlib import Path

from body_study_wraps import ROOT
from requiem_body import append_owned_cloth_shapes, underwrap_base
from vanilla_skirt_binding import build_wrap_panels, load_wrap_profile

VISUALS = ROOT / 'optional/requiem_visuals'
PROFILE = ROOT / 'tools/body_assets/robert_short_wrap_v13.json'


def build(profile_path, output, races, panel_dump=None, *, skirt_nif=None, direct=False):
    trial = load_wrap_profile(profile_path)
    base = json.loads((ROOT / trial['baseProfile']).read_text())
    delivery = json.loads((ROOT / 'tools/body_assets/robert_frame_delivery_v1.json').read_text())
    if (trial['baseProfile'], trial['baseGarmentsSha256']) != (
            delivery['underwearProfile'], delivery['underwearGarmentsSha256']):
        raise ValueError('This fitting pattern requires the selected V9 linen.')
    receipt = json.loads((VISUALS / 'metadata/robert_frame_replacer.json').read_text())
    if receipt['underwear']['garmentsSha256'] != trial['baseGarmentsSha256']:
        raise ValueError('The delivered body uses another underwrap.')
    models = {model['raceCode']: model for model in receipt['models']}
    if not set(races) <= models.keys():
        raise ValueError(f'Unknown body variant. Available codes are {sorted(models)}')
    raw = (ROOT / base['compactFit']['bodyJson']).read_bytes()
    if hashlib.sha256(raw).hexdigest() != base['sourceBodySha256']:
        raise ValueError('The reference body differs from the fitted shape.')
    body = json.loads(raw)
    meshes = build_wrap_panels(trial, base, body, skirt_nif, direct)
    shapes = [dict(mesh, name=mesh['panel']['nativeName']) for mesh in meshes]
    previews = {}
    for race in races:
        relative = Path(models[race]['model'])
        target = output / relative
        if target.resolve().is_relative_to(VISUALS.resolve()):
            raise ValueError('Choose a separate output folder for the fitting overlay.')
        source = (VISUALS / relative).read_bytes()
        if hashlib.sha256(source).hexdigest() != models[race]['sha256']:
            raise ValueError(f'Unexpected source body at {relative}')
        model = models[race]
        if 'underwrapSha256' in model:
            source = underwrap_base(source, model['underwrapSha256'], receipt['outerWrap']['nativeParts'])
        previews[target] = append_owned_cloth_shapes(source, shapes, bind_bones=body['bones'])
    for target, payload in previews.items():
        target.parent.mkdir(parents=True, exist_ok=True)
        temporary = target.with_suffix('.nif.tmp')
        temporary.write_bytes(payload)
        temporary.replace(target)
    if panel_dump:
        panel_dump.write_text(json.dumps(meshes, separators=(',', ':')) + '\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--races', nargs='+', default=['im', 'de'])
    parser.add_argument('--profile', type=Path, default=PROFILE)
    parser.add_argument('--panel-dump', type=Path)
    parser.add_argument('--skirt-nif', type=Path, help='Retail worn skirt extracted from the local game archive')
    parser.add_argument('--direct', action='store_true', help='Apply the entire sampled donor field for comparison')
    args = parser.parse_args()
    build(args.profile, args.output, args.races, args.panel_dump, skirt_nif=args.skirt_nif, direct=args.direct)
