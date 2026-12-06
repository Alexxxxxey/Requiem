"""Offline Kimodo experiment through public APIs; does not install game assets.

Keep upstream Kimodo/kimodo.cpp checkouts and model weights outside Requiem.
The optional native GGUF text encoder avoids loading an 8B PyTorch model into
Apple unified memory. Motion generation still uses NVIDIA's official model.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--kimodo-root', type=Path, required=True)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--prompt', default='A person runs forward at a steady pace.')
    p.add_argument('--model', default='Kimodo-SOMA-RP-v1.2')
    p.add_argument('--device', choices=('cpu', 'mps', 'cuda'), default='cpu')
    p.add_argument('--duration', type=float, default=4)
    p.add_argument('--steps', type=int, default=100)
    p.add_argument('--seed', type=int, default=42)
    p.add_argument('--threads', type=int, default=8)
    p.add_argument('--encoder', type=Path)
    p.add_argument('--text-weights', type=Path)
    p.add_argument('--embedding', type=Path)
    p.add_argument('--constraints', type=Path)
    p.add_argument('--post-process', action='store_true')
    p.add_argument('--constraints-only', action='store_true', help='Pose in-betweening without a text encoder')
    args = p.parse_args()
    if not 0 < args.duration <= 10 or args.steps < 2 or args.threads < 1:
        p.error('duration must be in (0,10], steps >= 2 and threads >= 1')
    if args.constraints_only and not args.constraints:
        p.error('--constraints-only requires --constraints')
    if not args.constraints_only and args.embedding is None and (args.encoder is None or args.text_weights is None):
        p.error('supply --embedding or both --encoder and --text-weights')

    sys.dont_write_bytecode = True
    sys.path.insert(0, str(args.kimodo_root.resolve()))
    import numpy as np
    import torch
    from kimodo import load_model
    from kimodo.exports.bvh import save_motion_bvh
    from kimodo.exports.motion_io import save_kimodo_npz
    from kimodo.sanitize import sanitize_text
    from kimodo.tools import seed_everything

    torch.set_num_threads(args.threads)
    if args.device == 'mps' and not torch.backends.mps.is_available():
        raise RuntimeError('Apple MPS is unavailable in this process')
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=True)
    prompt = '' if args.constraints_only else sanitize_text(args.prompt)
    (out/'prompt.txt').write_text(prompt)
    receipt = {'prompt': prompt, 'model': args.model, 'device': args.device,
               'duration_seconds': args.duration, 'steps': args.steps,
               'seed': args.seed, 'threads': args.threads,
               'post_processing': args.post_process, 'retargeted_to_morrowind': False}
    receipt['conditioning']='pose constraints only' if args.constraints_only else 'text and optional constraints'
    started = time.monotonic()
    embedding = args.embedding
    if args.constraints_only:
        embedding=out/'empty_text.f32'
        np.zeros(4096,dtype='<f4').tofile(embedding)
    elif embedding is None:
        embedding = out/'prompt.f32'
        receipt['native_encoder'] = str(args.encoder.resolve())
        receipt['native_text_weights'] = str(args.text_weights.resolve())
        env = dict(os.environ, KIMODO_BACKEND='cpu',
                   KIMODO_THREADS=str(args.threads), KIMODO_PROFILE='1')
        print('Encoding prompt with the native compact text encoder', flush=True)
        subprocess.run([str(args.encoder), str(args.text_weights),
                        str(out/'prompt.txt'), str(embedding)], check=True, env=env)
    vector = np.fromfile(embedding, dtype='<f4')
    if vector.shape != (4096,) or not np.isfinite(vector).all() or (not args.constraints_only and not np.any(vector)):
        raise ValueError('Expected one finite, nonzero 4096-value LLM2Vec embedding')
    receipt['embedding_sha256'] = hashlib.sha256(embedding.read_bytes()).hexdigest()
    receipt['embedding_file'] = str(embedding.resolve())
    receipt['encoding_seconds'] = round(time.monotonic()-started, 3)

    class CachedEncoder:
        def __call__(self, texts):
            single = isinstance(texts, str)
            requested = [texts] if single else texts
            if any(text.strip() not in (prompt, '') for text in requested):
                raise ValueError('Cached embedding belongs to a different prompt')
            values = np.stack([vector if text.strip() else np.zeros_like(vector)
                               for text in requested])[:, None, :]
            tensor = torch.from_numpy(values.copy())
            return (tensor[0], 1) if single else (tensor, [1]*len(requested))

    print('Loading official motion model on CPU', flush=True)
    model = load_model(args.model, device='cpu', text_encoder=CachedEncoder())
    constraint_lst=[]
    if args.constraints:
        # SOMA77 -> SOMA30 conversion creates intermediate float64 rigs.
        # Resolve on CPU before moving public model/constraints to MPS.
        from kimodo.constraints import load_constraints_lst
        model.float()
        # Passing dtype here would also cast frame and joint indices to floats.
        constraint_lst = load_constraints_lst(str(args.constraints), model.skeleton)
        constraint_bytes=args.constraints.read_bytes()
        (out/'constraints.json').write_bytes(constraint_bytes)
        receipt['constraints_sha256']=hashlib.sha256(constraint_bytes).hexdigest()
    if args.device != 'cpu':
        # Public PyTorch conversion handles float64 skeleton buffers, which
        # Apple MPS cannot store. No upstream functions or files are patched.
        model.float().to(args.device)
        model.device = torch.device(args.device)
        for constraint in constraint_lst:
            constraint.skeleton.float()
            constraint.to(device=model.device)
    receipt['load_seconds'] = round(time.monotonic()-started-receipt['encoding_seconds'], 3)
    frames = round(args.duration*model.fps)
    seed_everything(args.seed)
    generated_at = time.monotonic()
    print(f'Generating {frames} frames on {args.device}', flush=True)
    result = model(prompt, frames, num_denoising_steps=args.steps,
                   constraint_lst=constraint_lst,
                   post_processing=args.post_process, return_numpy=True)
    if args.device == 'mps':
        torch.mps.synchronize()
    receipt['generation_seconds'] = round(time.monotonic()-generated_at, 3)
    for name in ('posed_joints', 'local_rot_mats', 'root_positions'):
        if not np.isfinite(result[name]).all():
            raise ValueError(f'Nonfinite generated channel: {name}')
    save_kimodo_npz(str(out/'motion.npz'), result)
    save_motion_bvh(out/'motion.bvh', torch.as_tensor(result['local_rot_mats']),
                    torch.as_tensor(result['root_positions']), skeleton=model.output_skeleton.cpu(),
                    fps=model.fps, standard_tpose=True)
    (out/'skeleton.json').write_text(json.dumps({
        'names': model.output_skeleton.bone_order_names,
        'parents': model.output_skeleton.joint_parents.cpu().tolist(),
        'fps': model.fps}, indent=2)+'\n')
    receipt.update(status='GENERATED', frames=frames, fps=model.fps,
                   joints=int(result['posed_joints'].shape[-2]),
                   total_seconds=round(time.monotonic()-started, 3))
    (out/'receipt.json').write_text(json.dumps(receipt, indent=2)+'\n')
    print(json.dumps(receipt, indent=2), flush=True)


if __name__ == '__main__':
    main()
