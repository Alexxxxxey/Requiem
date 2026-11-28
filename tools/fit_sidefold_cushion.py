"""Load the Kimodo cushion take after fitting the hands and feet to Robert."""
from pathlib import Path

import numpy as np


class SideFoldCushionPose:
    def __init__(self):
        source = Path(__file__).parent / 'animation_assets/furniture_study/dress_sidefold/robert.npz'
        with np.load(source) as data:
            self.fps = int(data['fps'])
            labels = ('start', 'loop start', 'loop stop', 'stop')
            self.keys = [(int(frame) / self.fps, label) for frame, label in zip(data['markers'], labels)]
            self.bones = data['bones'].tolist()
            self.pelvis = self.bones.index('Bip01 Pelvis')
            self.heights = {f'requiemcushionsidefold{h}': int(h) for h in data['heights']}
            self.curves = {name: (data[f'rotations{h}'].tolist(), data[f'positions{h}'].tolist(),
                                  data[f'pelvis{h}'].tolist()) for name, h in self.heights.items()}

    def fit_cycle(self, group, _standing_frames):
        rotations, rest_positions, pelvis_positions = self.curves[group]
        frames = []
        for frame, orientations in enumerate(rotations):
            positions = rest_positions.copy()
            positions[self.pelvis] = pelvis_positions[frame]
            frames.append((frame / self.fps, dict(zip(self.bones, zip(positions, orientations)))))
        return frames
