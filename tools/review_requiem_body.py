#!/usr/bin/env python3
"""Build an opt-in, isolated native body comparison; never edit a game profile.

Private races/BODY/NPC records avoid changing any real character. Probes share
head, race height and native animations. The source retains flat materials;
an optional owned data stage supplies the current model and its own textures.
Source Robert resources remain read-only. No review content is packaged.
"""
import argparse
import hashlib
import json
import plistlib
from pathlib import Path
import shutil
import struct

import numpy as np

from build_dark_seducer_blockout import export_body
from build_ingredient_harvest_patch import Record, records, one, sub, header_count
from build_requiem_cities_side_room import encode_model
from requiem_body import native_copy, DEFAULT_PROFILE, ROOT


def record(kind, fields):
    return Record(kind.encode(), b''.join(sub(k, v) for k, v in fields))


def text(value):
    return value.encode('ascii') + b'\0'


def mac_review_app(engine, root):
    """Distinct UI target, same executable bytes; installed app stays read-only."""
    source = engine.parents[1]
    assert source.name == 'Contents' and source.parent.suffix == '.app'
    target = root / 'Requiem Body Study.app/Contents'
    (target / 'MacOS').mkdir(parents=True, exist_ok=True)
    for name in ('Frameworks', 'Resources', 'PlugIns'):
        if (source / name).exists() and not (target / name).exists():
            (target / name).symlink_to(source / name, target_is_directory=True)
    executable = target / 'MacOS/requiem-body-study'
    # Avoid invalidating macOS's cached code-signature pages on an existing
    # executable vnode, even when the copied bytes are identical.
    staging = executable.with_suffix('.new')
    shutil.copy2(engine, staging)
    staging.replace(executable)
    assert executable.read_bytes() == engine.read_bytes()
    info = plistlib.loads((source / 'Info.plist').read_bytes())
    info.update(CFBundleExecutable='requiem-body-study', CFBundleIdentifier='org.openmw.requiem-body-study',
                CFBundleName='Requiem Body Study', CFBundleDisplayName='Requiem Body Study')
    (target / 'Info.plist').write_bytes(plistlib.dumps(info))
    return executable


def staged_review_player(source):
    """Material close-ups in the same private camera owner, never gameplay."""
    content=source.read_text().replace('temporary materials','surface8 native preview')
    assert content.count('local eyes={front=')==1 and content.count('local target=util.vector3(')==1
    eyes=("fitnative_hand_front={-95,65,72},fitnative_hand_back={-95,-65,72},"
          "fitnative_feet={-65,70,37},fitnative_soles={-65,70,-30},"
          "fitnative_neck_back={-65,-55,125},fitnative_hip_front={-65,75,77},")
    targets=("local nativeTargets={fitnative_hand_front=util.vector3(-95,0,70),"
             "fitnative_hand_back=util.vector3(-95,0,70),fitnative_feet=util.vector3(-65,8,6),"
             "fitnative_soles=util.vector3(-65,8,4),fitnative_neck_back=util.vector3(-65,0,123),"
             "fitnative_hip_front=util.vector3(-65,6,76)}\n")
    content=content.replace('local eyes={front=','local eyes={'+eyes+'front=')
    content=content.replace('local view,label','local view,label\n'+targets)
    return content.replace('local target=util.vector3(','local target=nativeTargets[view.view]or util.vector3(')


def build(args):
    root = args.output.resolve()
    for source in (args.body, args.robert_addon, args.master):
        assert not source.resolve().is_relative_to(root), 'Review output must not contain a source dependency'
    data = root / 'data'
    data.mkdir(parents=True, exist_ok=True)
    native_data_root = getattr(args, 'native_data_root', None)
    replacer = getattr(args, 'body_replacer', None)
    own = native_data_root.resolve() if native_data_root else ROOT / 'optional/requiem_visuals'
    assert not own.resolve().is_relative_to(root), 'Review output must not contain its input data stage'
    current_model = (own/'meshes/Requiem/bodies/robert_frame/de_f.nif' if replacer else
                     own/'meshes/Requiem/bodies/female_fit_v1.nif')
    assert current_model.is_file(), 'Current staged native body is required'
    resource_inputs = []
    for folder in ('meshes/Requiem/bodies', 'textures/Requiem/bodies'):
        assert (own/folder).is_dir(), ('Missing native resource directory', str(own/folder))
        shutil.copytree(own / folder, data / folder, dirs_exist_ok=True)
        resource_inputs.extend({'file':str(path.relative_to(own)),
            'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}
            for path in sorted((own/folder).rglob('*')) if path.is_file())
    profile = json.loads(DEFAULT_PROFILE.read_text())
    original = export_body(args.body)
    assert original['sha256'] == profile['sourceSha256']
    baseline = data / 'meshes/Requiem/bodies/female_source_review.nif'
    baseline_textures = None
    if native_data_root:
        # Keep the unchanged source comparison/floor available even when the
        # new stage only contains actual surface textures. Distinct filenames
        # prevent its flat colors from overriding a staged current material.
        baseline_textures = {}
        for kind in ('skin','cloth'):
            name = 'review_source_'+kind+'.dds'
            if replacer:
                from PIL import Image
                Image.new('RGBA',(32,32),tuple(profile['preview'][kind+'RGBA'])).save(data/'textures/Requiem/bodies'/name)
            else:
                source = ROOT/'optional/requiem_visuals/textures/Requiem/bodies'/('female_fit_'+kind+'_preview.dds')
                shutil.copy2(source, data/'textures/Requiem/bodies'/name)
            baseline_textures[kind] = 'textures\\Requiem\\bodies\\'+name
    baseline.write_bytes(native_copy(args.body, original, profile, texture_paths=baseline_textures))
    shutil.copy2(ROOT / 'THIRD_PARTY_LICENSES/RobertBodyDerived.txt', data / 'RobertBodyDerived.txt')

    source_records = list(records(args.master))
    race = next(r for r in source_records if r.kind == b'RACE' and one(r.fields, 'NAME').lower() == b'dark elf\0')
    npc = next(r for r in source_records if r.kind == b'NPC_' and one(r.fields, 'RNAM').lower() == b'dark elf\0'
               and struct.unpack('<I', one(r.fields, 'FLAG'))[0] & 1)
    parts = [r for r in records(args.robert_addon) if r.kind == b'BODY'
             and one(r.fields, 'FNAM').lower() == b'dark elf\0'
             and one(r.fields, 'BYDT')[2] & 1 and not one(r.fields, 'BYDT')[1]
             and b'.1st' not in one(r.fields, 'NAME')]
    assert len(parts) == 11, len(parts)
    output = []
    for key, model in (('source', 'female_source_review.nif'), ('fit', 'female_fit_v1.nif')):
        if key == 'fit' and replacer:
            keep = {'NAME','FNAM','RNAM','CNAM','BNAM','KNAM','NPDT','FLAG'}
            fields = [(k,text('req_body_fit') if k=='NAME' else text('Requiem Visuals') if k=='FNAM' else v)
                      for k,v in npc.fields if k in keep]+[('AIDT',bytes(12))]
            output.append(record('NPC_',fields))
            # QA-only PLAYER uses the same ordinary Dark Elf BODY registrations.
            output.append(record('NPC_',[(k,text('player') if k=='NAME' else v) for k,v in fields]))
            continue
        if key == 'fit' and args.test_race_addon:
            # Inspect the delivered race/BODY registration, not another copy
            # of it inside the fixture. Only give the unplaced probe a private
            # NPC ID so the existing camera/pose owner can keep using it.
            test_npc = next(r for r in records(args.test_race_addon)
                            if r.kind == b'NPC_' and r.rid == 'req_visual_fit_npc')
            output.append(record('NPC_', [(k, text('req_body_fit') if k == 'NAME' else v)
                                          for k, v in test_npc.fields]))
            continue
        rid = 'req_body_' + key + '_race'
        output.append(record('RACE', [(k, text(rid) if k == 'NAME' else text('Body study ' + key) if k == 'FNAM' else v)
                                      for k, v in race.fields if k != 'NPCS']))
        for i, part in enumerate(parts):
            output.append(record('BODY', [('NAME', text('req_body_' + key + '_part_' + str(i))),
                ('MODL', text('Requiem\\bodies\\' + model)), ('FNAM', text(rid)), ('BYDT', one(part.fields, 'BYDT'))]))
        keep = {'NAME', 'FNAM', 'RNAM', 'CNAM', 'ANAM', 'BNAM', 'KNAM', 'NPDT', 'FLAG'}
        fields = [(k, text('req_body_' + key) if k == 'NAME' else text(key.title()) if k == 'FNAM'
                   else text(rid) if k == 'RNAM' else v) for k, v in npc.fields if k in keep]
        # No faction, spells, script, equipment, services or wander package.
        fields += [('AIDT', bytes(12))]
        output.append(record('NPC_', fields))

    # One owned level floor: top plane and identical native collision plane.
    xyz = np.array([[-1200,-1200,0],[1200,-1200,0],[1200,1200,0],[-1200,1200,0]])
    vertices = np.column_stack((xyz, np.tile([0,0,1], (4,1)), [[0,0],[1,0],[1,1],[0,1]], np.ones((4,4))))
    faces = np.array([[0,1,2],[0,2,3]])
    floor = data / 'meshes/Requiem/bodies/review_floor.nif'
    floor_texture = baseline_textures['cloth'] if baseline_textures else 'textures\\Requiem\\bodies\\female_fit_cloth_preview.dds'
    floor.write_bytes(encode_model({None:[(vertices,faces)], floor_texture:[(vertices,faces)]}, 'Body review floor'))
    output.append(record('STAT', [('NAME', text('req_body_review_floor')), ('MODL', text('Requiem\\bodies\\review_floor.nif'))]))
    output.append(record('CELL', [('NAME', text('Requiem Body Study')), ('DATA', struct.pack('<iii', 1, 0, 0)),
        ('AMBI', struct.pack('<IIIf', 0x00808080, 0x00b0b0b0, 0x00282828, .01)),
        ('FRMR', struct.pack('<I', 1)), ('NAME', text('req_body_review_floor')), ('DATA', struct.pack('<6f', 0,0,0,0,0,0))]))
    hedr = one(source_records[0].fields, 'HEDR')
    header = record('TES3', [('HEDR', hedr[:4]+struct.pack('<I',0)+b'Requiem body review'.ljust(32,b'\0')+
        b'Private source/Fit comparison; never enable in gameplay'.ljust(256,b'\0')+bytes(4)),
        ('MAST', text(args.master.name)), ('DATA', struct.pack('<Q', args.master.stat().st_size))])
    addon = data / 'BodyStudy.omwaddon'
    addon.write_bytes(header_count(header, len(output)).raw + b''.join(r.raw for r in output))
    scripts = data / 'scripts/body_study'
    scripts.mkdir(parents=True, exist_ok=True)
    for name in ('global', 'actor', 'player'):
        source = ROOT / ('tools/body_study_' + name + '.lua')
        target = scripts / (name + '.lua')
        if getattr(args,'first_person_textures',False) and name=='player':
            shutil.copy2(ROOT/'tools/body_study_fp_player.lua',target)
        elif native_data_root and name=='player':
            content=staged_review_player(source)
            if replacer:
                content=content.replace('surface8 native preview','Requiem Visuals / ordinary Robert frame')
            target.write_text(content)
        elif replacer and name=='global':
            content=source.read_text().replace("local enabled=i==2 or view=='front' or view=='back'",
                "local enabled=not view:find('player')and(i==2 or view=='front'or view=='back')")
            content=content.replace("player:sendEvent('BodyStudyView',{view=view,pose=pose,point=point,\n  actor=view:find('fit')and actors[2]or nil})",
                "player:sendEvent('BodyStudyView',{view=view:gsub('player','fit'),pose=pose,point=point,\n  actor=view:find('player')and player or view:find('fit')and actors[2]or nil})")
            target.write_text(content)
        else:
            shutil.copy2(source,target)
    (data / 'BodyStudy.omwscripts').write_text('GLOBAL: scripts/body_study/global.lua\nCUSTOM: scripts/body_study/actor.lua\nPLAYER: scripts/body_study/player.lua\n')
    (data / 'body_review.txt').write_text('playerfront idle 0.0\n' if replacer else 'front idle 0.0\n')
    if getattr(args,'first_person_textures',False):
        (data/'body_review.txt').write_text('playercast requiemcastselfchannelleft 0.575\n')
    engine = args.engine.resolve()
    vfs = engine.parents[1] / 'Resources/resources/vfs-mw'
    cfg = ['replace=data', 'replace=content', 'replace=fallback-archive', 'encoding=win1251',
        f'data="{vfs}"', f'data="{args.master.parent.resolve()}"', f'data="{data}"',
        'fallback-archive=Morrowind.bsa', f'content={args.master.name}', 'content=BodyStudy.omwaddon',
        'content=BodyStudy.omwscripts', 'no-grab=true', 'sound=false']
    if args.test_race_addon:
        cfg.insert(5, f'data="{args.test_race_addon.parent.resolve()}"')
        cfg.insert(cfg.index('content=BodyStudy.omwaddon'), f'content={args.test_race_addon.name}')
    if replacer:
        cfg.insert(5,f'data="{replacer.parent.resolve()}"')
        cfg.insert(cfg.index('content=BodyStudy.omwaddon'),f'content={replacer.name}')
    if getattr(args,'first_person_textures',False):
        cfg.insert(5,f'data="{ROOT}"')
    (root / 'openmw.cfg').write_text('\n'.join(cfg)+'\n')
    (root / 'settings.cfg').write_text('[Video]\nresolution x = 1500\nresolution y = 1000\nwindow mode = 2\nvsync = false\n[Camera]\nfield of view = 45\n[HUD]\ncrosshair = false\n[General]\nscreenshot format = png\n[Shadows]\nenable shadows = false\n')
    if getattr(args,'first_person_textures',False):
        settings=(root/'settings.cfg').read_text().replace('1500','2400').replace('1000','1560').replace('= 45','= 60')
        (root/'settings.cfg').write_text(settings)
    if args.mac_review_app:
        engine = mac_review_app(engine, root)
    report = {'sourceSha256': original['sha256'], 'fitSha256': hashlib.sha256(current_model.read_bytes()).hexdigest(),
        'master': str(args.master), 'npcTemplate': one(npc.fields, 'NAME').decode('cp1251').rstrip('\0'),
        'privateRaces': 1 if args.test_race_addon or replacer else 2, 'bodyPartsPerRace': len(parts), 'sourceModified': False, 'profileModified': False,
        'nativeTestStatus': 'UNTESTED', 'engine': str(engine),
        'nativeDataRoot':str(own.resolve()), 'nativeResourceInputs':resource_inputs,
        'materialComparison':'Source flat / current staged textures; not a controlled material comparison' if native_data_root else 'Both flat preview materials'}
    if args.test_race_addon:
        report['deliveredTestRace'] = 'req_visual_fit'
        report['deliveredAddon'] = str(args.test_race_addon.resolve())
    if replacer:
        report['ordinaryRace']='dark elf'
        report['ordinaryBodyReplacer']=str(replacer)
        report['qaOnlyFemalePlayer']=True
    (root / 'fixture.json').write_text(json.dumps(report, indent=2)+'\n')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--body', type=Path, required=True)
    parser.add_argument('--robert-addon', type=Path, required=True)
    parser.add_argument('--master', type=Path, required=True)
    parser.add_argument('--engine', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--mac-review-app', action='store_true', help='Own temporary app identity; byte-identical engine')
    parser.add_argument('--test-race-addon', type=Path, help='Inspect the delivered playable test race in the existing fixture')
    parser.add_argument('--native-data-root',type=Path,help='Owned staged data root supplying current meshes/Requiem/bodies and textures/Requiem/bodies')
    parser.add_argument('--body-replacer',type=Path,help='Inspect ordinary female PLAYER/NPC with the delivered BODY replacer, no test race')
    parser.add_argument('--first-person-textures',action='store_true',help='Private FP cast/readied texture comparison; existing casting resources, no gameplay')
    build(parser.parse_args())
