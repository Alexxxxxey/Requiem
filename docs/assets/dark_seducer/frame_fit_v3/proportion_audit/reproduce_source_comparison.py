"""Full CC0 female reference comparison; only the requested report is written, source assets and model are read-only."""
import argparse
import gzip
import hashlib
import json
from pathlib import Path

import numpy as np


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


p = argparse.ArgumentParser(description=__doc__)
p.add_argument('--source-dir', type=Path, required=True)
p.add_argument('--measurements', type=Path, required=True)
p.add_argument('--body-json', type=Path, required=True)
p.add_argument('--output', type=Path, required=True)
p.add_argument('--chin-source-vertex', type=int, default=732,
               help='Retained source chin landmark: extracted head vertex1123 maps to source732')
p.add_argument('--candidate-scale', type=float, default=8.5)
a = p.parse_args()
base_path = a.source_dir / 'base.obj'
target_path = a.source_dir / 'caucasian-female-young.target.gz'
inputs = [base_path, target_path, a.measurements, a.body_json]
before = {str(path): sha(path) for path in inputs}
assert sha(base_path) == '8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
assert sha(target_path) == 'e9d6212373ac5f1e2c596fa145e363385f4d169c3c6c88ede3bab93b681af041'

vertices, groups, group = [], {}, ''
for line in base_path.read_text().splitlines():
    if line.startswith('v '):
        vertices.append([float(x) for x in line.split()[1:4]])
    elif line.startswith('g '):
        group = line[2:]
        groups.setdefault(group, set())
    elif line.startswith('f '):
        groups[group].update(int(x.split('/')[0])-1 for x in line.split()[1:])
vertices = np.asarray(vertices)
for line in gzip.decompress(target_path.read_bytes()).decode().splitlines():
    if line.strip() and not line.startswith('#'):
        row = line.split()
        vertices[int(row[0])] += np.asarray([float(x) for x in row[1:4]])

physical = vertices[sorted(groups['body'])]  # Exclude every helper and joint cube.
joint = lambda name: vertices[sorted(groups[name])].mean(axis=0)
source_clavicle = float(np.mean([joint('joint-l-clavicle')[1], joint('joint-r-clavicle')[1]]))
source_foot, source_crown = float(physical[:, 1].min()), float(physical[:, 1].max())
source_chin = float(vertices[a.chin_source_vertex, 1])
head_height, stature = source_crown-source_chin, source_crown-source_foot
ratio = (source_chin-source_clavicle)/head_height

model = json.loads(a.measurements.read_text())
body = json.loads(a.body_json.read_text())
neck = np.asarray(next(row for row in body['meshes'] if row['name'] == 'Tri Neck')['vertices'])
rim = np.unique(np.round(neck[neck[:, 2] > 122.5], 6), axis=0)
attachment = float(np.median(rim[:, 2]))
factor = (model['innerClavicleHeightZ']-model['footZ'])/(source_clavicle-source_foot)
candidate_height = head_height*a.candidate_scale
candidate_chin = model['innerClavicleHeightZ']+ratio*candidate_height
result = dict(
    source='Same CC0 MakeHuman base + female-young1.0, body faces only; no helper bounds',
    notUniversalAnatomicalStandard=True,
    sourceFootY=source_foot, sourceChinY=source_chin, sourceCrownY=source_crown,
    sourceHeadHeight=head_height, sourceStature=stature,
    sourceHeadCounts=stature/head_height, sourceChinToClaviclePerHead=ratio,
    affineToFrozenBodyFootAndClavicleNative=factor,
    matchedHeadHeightNative=head_height*factor,
    matchedChinZ=model['innerClavicleHeightZ']+(source_chin-source_clavicle)*factor,
    candidateEightHead=dict(uniformScaleNative=a.candidate_scale,
        headHeightNative=candidate_height, chinZ=candidate_chin,
        recutSourceYAtBodyAttachment=source_chin+(attachment-candidate_chin)/a.candidate_scale),
    definitions=dict(chinSourceVertex=a.chin_source_vertex,
        sourceClavicleY=source_clavicle, bodyAttachmentMedianZ=attachment,
        clavicle='Mean of left/right inner clavicle joint helpers; rig landmark, not a clinical neck-length measure'),
    inputSha256={path.name: sha(path) for path in inputs},
    sourceSceneSha256=model['sourceSceneSha256'], inputFilesUnchanged=True)
assert before == {str(path): sha(path) for path in inputs}
a.output.parent.mkdir(parents=True, exist_ok=True)
a.output.write_text(json.dumps(result, indent=2)+'\n')
print(a.output)
