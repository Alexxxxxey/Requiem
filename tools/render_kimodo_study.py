"""Render the source SOMA motion or native KF on the unmodified Robert bind."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys


def native_preview(asset, previous, output, labels=('Reference', 'Candidate'), seconds=0, view='front', full_clip=False, scene=None, body_reference=None, comparison_spacing=.96):
    """Offline skinning of actual source vertices/weights; never a game capture."""
    import numpy as np
    from audit_kimodo_run_width import REFERENCE, multiply, rigid_inverse, sample_world
    from build_offhand_throw_animation import animation_keys, read_kf, tracks
    reference=body_reference or REFERENCE
    body_bytes = reference.read_bytes()
    body = json.loads(body_bytes)
    rig = body['bones']
    bind = {name: row['world'] for name, row in rig.items()}
    local = {name: multiply(rigid_inverse(bind[row['parent']]), bind[name])
             if row['parent'] else bind[name] for name, row in rig.items()}
    inv_bind = {name: np.linalg.inv(matrix) for name, matrix in bind.items()}
    combined, faces, offset, side_masks = [], [], 0, []
    for row in body['meshes']:
        vertices = np.array(row['vertices'])
        combined.append(vertices)
        faces.extend((np.array(row['faces'])+offset).tolist())
        # Combined Robert leg parts contain both real legs; no mirroring/morph.
        is_leg = any(part in row['name'] for part in ['Upper Leg', 'Knee', 'Ankle', 'Foot'])
        side_masks.extend(np.where(vertices[:, 0] < 0, -1, 1) if is_leg else np.zeros(len(vertices)))
        offset += len(vertices)
    source = np.concatenate(combined)
    side_masks = np.array(side_masks)
    runs, receipt = [], {'scope': 'OFFLINE KF preview; original Robert bind/weights; not native OpenMW footage',
                         'body_reference':str(reference),
                         'body_reference_sha256': hashlib.sha256(body_bytes).hexdigest(), 'clips': []}
    assets = [previous, asset] if previous else [asset]
    receipt.update(view=view, non_cyclic=full_clip,
                   timing='non-cyclic full clip' if full_clip else 'shared real-time interval' if seconds else 'normalized loop phase',
                   preview_seconds=seconds or None)
    if previous: receipt['comparison_spacing_m']=comparison_spacing
    for clip_index, path in enumerate(assets):
        data = path.read_bytes()
        parsed = read_kf(data)
        channels, keys = tracks(parsed), animation_keys(parsed)
        suffix = ': start' if full_clip else ': loop start'
        groups = [key[:-len(suffix)] for key in keys if key.endswith(suffix)]
        assert len(groups) == 1, groups
        a, b = [keys[groups[0]+': '+key] for key in (['start', 'stop'] if full_clip else ['loop start', 'loop stop'])]
        frames, separating_gaps = [], []
        phases = np.arange(round(seconds*30))/(30*(b-a)) if seconds else np.linspace(0, 1, 49)
        if not full_clip and not seconds: phases=phases[:-1]
        for phase in phases:
            stamp = a+min(phase, 1)*(b-a) if full_clip else a+(phase % 1)*(b-a)
            world = {name: np.array(value) for name, value in
                     sample_world(rig, local, channels, stamp, matrices=True).items()}
            posed, index = np.zeros_like(source), 0
            for row, vertices in zip(body['meshes'], combined):
                count = len(vertices)
                h = np.column_stack([vertices, np.ones(count)])
                weights_sum = np.zeros(count)
                for bone, weights in row['weights'].items():
                    entries = np.array(weights)
                    ids, weights = entries[:, 0].astype(int), entries[:, 1]
                    transform = world[bone]@inv_bind[bone]
                    posed[index+ids] += (h[ids]@transform.T)[:, :3]*weights[:, None]
                    weights_sum[ids] += weights
                assert np.max(abs(weights_sum-1)) < 2e-4, row['name']
                index += count
            posed[:, :2] -= world['Bip01'][:2, 3]
            # A positive X separating gap proves these sampled leg surfaces
            # cannot intersect, without relying on nearest-vertex distance.
            separating_gaps.append(float(posed[side_masks == 1, 0].min()-posed[side_masks == -1, 0].max()))
            posed *= .0125
            if len(assets) == 2:
                shift = (-.5 if clip_index == 0 else .5)*comparison_spacing
                # The front camera looks down -Y, so screen-left is +X.
                # Keep the reference on screen-left under its label in each view.
                posed[:, 1 if view == 'side' else 0] += -shift if view == 'front' else shift
            frames.append(posed)
        runs.append(np.array(frames))
        receipt['clips'].append(dict(file=str(path), sha256=hashlib.sha256(data).hexdigest(),
                                      loop_seconds=b-a, sampled_phases=len(phases),
                                      label=labels[clip_index] if previous else labels[-1],
                                      min_leg_x_separating_gap_units=min(separating_gaps)))
    all_vertices = np.concatenate(runs, axis=1)
    all_faces = np.concatenate([np.array(faces)+i*len(source) for i in range(len(assets))])
    np.savez_compressed(output/'preview_mesh.npz', vertices=all_vertices, faces=all_faces,
                        native=np.array(True), native_view=np.array(view),
                        study_scene=np.array(scene.read_text() if scene else '{}'))
    if scene: receipt['study_scene']=json.loads(scene.read_text())
    (output/'preview_receipt.json').write_text(json.dumps(receipt, indent=2)+'\n')
    return receipt


def native_gallery(out, receipt, compare):
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf', 20)
    frames = []
    for path in sorted((out/'frames').glob('*.png')):
        frame = Image.open(path).convert('RGB')
        draw = ImageDraw.Draw(frame)
        draw.text((16, 12), 'Robert original | OFFLINE KF preview | not game footage', font=font, fill='white')
        if compare:
            draw.text((frame.width//4, 44), receipt['clips'][0].get('label', 'Reference'), font=font, anchor='mt', fill='white')
            draw.text((3*frame.width//4, 44), receipt['clips'][-1].get('label', 'Candidate'), font=font, anchor='mt', fill='white')
        elif receipt['clips'][-1].get('label') not in (None,'','Candidate'):
            draw.text((16,44),receipt['clips'][-1]['label'],font=font,fill='white')
        frames.append(frame)
    # GIF timestamps have10ms resolution. A constant16ms delay is truncated
    # to10ms by the encoder and would falsely speed up a48-frame run cycle.
    ticks = (receipt.get('preview_seconds') or receipt['clips'][-1]['loop_seconds'])*100
    duration = [10*(round((i+1)*ticks/len(frames))-round(i*ticks/len(frames)))
                for i in range(len(frames))]
    gif_frames = [frame.resize((900, 540)).quantize(colors=128) for frame in frames]
    gif_frames[0].save(out/'preview.gif', save_all=True, append_images=gif_frames[1:], duration=duration, loop=0)
    receipt.update(gif_frames=len(frames), gif_cycle_ms=sum(duration))
    (out/'preview_receipt.json').write_text(json.dumps(receipt, indent=2)+'\n')
    frames[len(frames)//3].save(out/'poster.png')
    sheet = Image.new('RGB', (1200, 1080), '#22262b')
    for i in range(6):
        frame = frames[i*len(frames)//6].resize((600, 360))
        sheet.paste(frame, ((i%2)*600, (i//2)*360))
    sheet.save(out/'contact.png')


def main():
    blender_stage = '--blender-stage' in sys.argv
    arguments = sys.argv[sys.argv.index('--')+1:] if blender_stage else None
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--blender-stage', action='store_true')
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--kimodo-root', type=Path)
    p.add_argument('--native-kf', type=Path)
    p.add_argument('--body-reference',type=Path,help='Read-only raw body JSON; default original female Robert reference')
    p.add_argument('--compare-kf', type=Path)
    p.add_argument('--reference-label', default='Reference')
    p.add_argument('--candidate-label', default='Candidate')
    p.add_argument('--comparison-seconds', type=float, default=0)
    p.add_argument('--comparison-spacing', type=float, default=.96, help='Rendered meters between comparison origins; widen for furniture approaches')
    p.add_argument('--full-clip', action='store_true', help='Preview start through stop without cyclic wrapping')
    p.add_argument('--scene', type=Path, help='Offline furniture boxes in rendered meters')
    p.add_argument('--native-view', choices=('front', 'side', 'back','top'), default='front')
    p.add_argument('--blender', default='/Applications/Blender.app/Contents/MacOS/Blender')
    args = p.parse_args(arguments)
    import numpy as np
    out = args.output.resolve()
    if not blender_stage:
        if args.native_kf:
            out.mkdir(parents=True, exist_ok=True)
            receipt = native_preview(args.native_kf.resolve(), args.compare_kf.resolve() if args.compare_kf else None, out,
                                     (args.reference_label, args.candidate_label), args.comparison_seconds, args.native_view, args.full_clip, args.scene, args.body_reference, args.comparison_spacing)
            subprocess.run([args.blender, '--background', '--factory-startup', '--python', str(Path(__file__).resolve()),
                            '--', '--blender-stage', '--output', str(out)], check=True)
            native_gallery(out, receipt, bool(args.compare_kf))
            print('Saved offline Robert KF preview', flush=True)
            return
        if args.kimodo_root is None:
            p.error('--kimodo-root is required')
        sys.dont_write_bytecode = True
        sys.path.insert(0, str(args.kimodo_root.resolve()))
        import torch
        from kimodo.skeleton import SOMASkeleton77
        from kimodo.viz.soma_skin import SOMASkin
        motion = np.load(out/'motion.npz')
        skin = SOMASkin(SOMASkeleton77())
        with torch.inference_mode():
            vertices = skin.skin(torch.from_numpy(motion['global_rot_mats']).float(),
                                 torch.from_numpy(motion['posed_joints']).float(),
                                 rot_is_global=True).numpy()
        root = motion['root_positions']
        vertices[:, :, 0] -= root[:, None, 0]
        vertices[:, :, 2] -= root[:, None, 2]
        vertices = vertices[:, :, [0, 2, 1]]
        vertices[:, :, 1] *= -1
        faces = skin.faces.numpy()
        np.savez_compressed(out/'preview_mesh.npz', vertices=vertices[::2], faces=faces)
        subprocess.run([args.blender, '--background', '--factory-startup',
                        '--python', str(Path(__file__).resolve()), '--',
                        '--blender-stage', '--output', str(out)], check=True)
        from PIL import Image, ImageDraw
        frames = []
        for path in sorted((out/'frames').glob('*.png')):
            image = Image.open(path).convert('RGB')
            ImageDraw.Draw(image).text((14, 14), 'Kimodo SOMA | local Mac trial | not a game animation', fill='#eeeeee')
            frames.append(image)
        frames[0].save(out/'preview.gif', save_all=True, append_images=frames[1:],
                       duration=67, loop=0)
        frames[len(frames)//3].save(out/'poster.jpg', quality=92)
        print('Saved preview.gif and poster.jpg', flush=True)
        return

    import bpy
    from mathutils import Vector
    data = np.load(out/'preview_mesh.npz')
    vertices, faces = data['vertices'], data['faces']
    native = bool(data.get('native', False))
    native_view = str(data.get('native_view', 'front'))
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    mesh = bpy.data.meshes.new('Robert native KF' if native else 'SOMA generated motion')
    mesh.from_pydata(vertices[0].tolist(), [], faces.tolist())
    actor = bpy.data.objects.new('Robert original' if native else 'SOMA preview body', mesh)
    bpy.context.collection.objects.link(actor)
    actor.color = (.22, .48, .65, 1)
    for face in mesh.polygons:
        face.use_smooth = True
    def update(scene):
        mesh.vertices.foreach_set('co', vertices[scene.frame_current-1].reshape(-1))
        mesh.update()
    bpy.app.handlers.frame_change_pre.append(update)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.012))
    bpy.context.object.color = (.11, .13, .16, 1)
    study_scene=json.loads(str(data.get('study_scene','{}')))
    bpy.context.object.location.z=study_scene.get('floorHeight',-.012)
    for row in study_scene.get('boxes',[]):
        bpy.ops.mesh.primitive_cube_add(size=1,location=row['center'])
        obj=bpy.context.object
        obj.name=row['name']
        obj.scale=row['size']
        obj.color=tuple(row.get('color',[.38,.24,.12,1]))
    for row in study_scene.get('surfaces',[]):
        surface=bpy.data.meshes.new(row['name'])
        surface.from_pydata(row['vertices'],[],row['faces']);surface.update()
        obj=bpy.data.objects.new(row['name'],surface);bpy.context.collection.objects.link(obj)
        obj.color=tuple(row.get('color',[.7,.65,.5,1]))
    native_camera = {'front': (0, 5, .72), 'side': (5, 0, .72), 'back': (0, -5, .72),'top':(0,0,5)}[native_view]
    bpy.ops.object.camera_add(location=native_camera if native else (3.3, -5, 2.7))
    camera = bpy.context.object
    camera.rotation_euler = (Vector((0, 0, .65 if native else .95))-camera.location).to_track_quat('-Z', 'Y').to_euler()
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = 2.1 if native else 2.45
    if native and study_scene:
        flat=vertices.reshape(-1,3)
        if study_scene.get('boxes'):
            bounds=[]
            for row in study_scene['boxes']:
                center,size=np.array(row['center']),np.array(row['size'])
                bounds.extend([center-size/2,center+size/2])
            flat=np.concatenate([flat,np.array(bounds)])
        low,high=flat.min(axis=0),flat.max(axis=0)
        target=Vector(((low[0]+high[0])/2,(low[1]+high[1])/2,(low[2]+high[2])/2))
        offset=Vector({'front':(0,5,0),'side':(5,0,0),'back':(0,-5,0),'top':(0,0,5)}[native_view])
        camera.location=target+offset
        camera.rotation_euler=(target-camera.location).to_track_quat('-Z','Y').to_euler()
        # Blender's orthographic scale is the horizontal span at this aspect.
        horizontal=1 if native_view=='side' else 0
        camera.data.ortho_scale=max(2.1,float(high[2]-low[2])*(1200/720)*1.15,
                                    float(high[horizontal]-low[horizontal])*1.12)
    scene = bpy.context.scene
    scene.camera = camera
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.light = 'STUDIO'
    scene.display.shading.color_type = 'OBJECT'
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.display.shading.background_type = 'WORLD'
    scene.world.color = (.055, .065, .08)
    scene.render.resolution_x = 1200 if native else 600
    scene.render.resolution_y = 720 if native else 600
    scene.render.resolution_percentage = 100
    scene.render.fps = 15
    scene.frame_start, scene.frame_end = 1, len(vertices)
    scene.render.image_settings.file_format = 'PNG'
    (out/'frames').mkdir(exist_ok=True)
    scene.render.filepath = str(out/'frames/frame-')
    bpy.ops.render.render(animation=True)


if __name__ == '__main__':
    main()
