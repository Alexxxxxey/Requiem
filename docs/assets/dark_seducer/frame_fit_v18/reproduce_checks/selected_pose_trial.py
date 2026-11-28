"""Bounded V18 selected-pose trial invoking the unchanged canonical construction owner.

Not a replacement for its final all-five stored-pose run. Only evidence writes.
"""
import argparse
import json
from pathlib import Path
import sys
import bpy

ROOT=Path('/Users/aleksey/Code/Requiem/Requiem')
sys.path.insert(0,str(ROOT/'tools'))
import check_dark_seducer_construction as c
import check_dark_seducer_fit as fit

p=argparse.ArgumentParser()
p.add_argument('--study-dir',type=Path,required=True)
p.add_argument('--profile',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
p.add_argument('--poses',default='t,a,cast')
a=p.parse_args(sys.argv[sys.argv.index('--')+1:])
study=a.study_dir.resolve();profile_path=a.profile.resolve()
profile=json.loads(profile_path.read_text())
c.SETTINGS=profile['constructionChecks'];c.FIT_SETTINGS=profile['fitChecks']
c.EPS=c.SETTINGS['crossingEpsilonNative']
poses=a.poses.split(',');assert poses and set(poses)<={'t','a','cast','stride'}
assert poses[0]=='t','Initialize all actual construction references from T before any other pose'
baseline=ROOT/'docs/assets/dark_seducer/frame_fit_v17'
paths=[profile_path,*(study/f'armor_{pose}_pose.blend' for pose in poses),
 *(baseline/f'armor_{pose}_pose.blend' for pose in poses)]
pins={str(path):fit.sha256(path) for path in paths}
result=dict(status='RUNNING bounded selected-pose trial',profile=str(profile_path),
 inputSha256=pins,canonicalCheckerSha256=fit.sha256(Path(c.__file__)),
 scope='Exact canonical skirt_construction function and current thresholds on selected authoring poses, with actual T references initialized first. Full raw pose FAIL remains FAIL; fixing an arm regression does not establish complete moving cloth acceptance. Not all-five stored-motion, native or art acceptance.',poses={})
rest={}
for pose in poses:
 bpy.ops.wm.open_mainfile(filepath=str(baseline/f'armor_{pose}_pose.blend'))
 _,source,armor=c.collect_scene();contacts=c.skirt_side_contacts(source,armor)
 bpy.ops.wm.open_mainfile(filepath=str(study/f'armor_{pose}_pose.blend'))
 _,source,armor=c.collect_scene()
 result['poses'][pose]=c.skirt_construction(source,armor,pose,rest,profile,contacts)
 a.output.resolve().write_text(json.dumps(result,indent=2)+'\n')
 row=result['poses'][pose];hip=row['sideHipKnownContacts']
 print('SELECTED_POSE_TRIAL',pose,row['status'],
  'HipBODY',hip['body']['crossingTrianglePairs'],
  'HipCloth',hip['cloth']['crossingTrianglePairs'],
  'HipAllCloth',hip['allClothLayers']['crossingTrianglePairs'],
  'HipArm',hip['armArmor']['crossingTrianglePairs'],
  'newBODY',row['newGarmentToVisibleBody']['crossingTrianglePairs'],
  'newLining',row['newAttachmentToContinuousCloth']['crossingTrianglePairs'],
  'newArm',row['newGarmentToArmArmor']['crossingTrianglePairs'],
  'liningBODY',row['actualContinuousClothToVisibleBody']['crossingTrianglePairs'],
  'outerLaps',row['actualOuterPanelLaps']['crossingTrianglePairs'],flush=True)
result['inputFilesUnchanged']=all(fit.sha256(Path(path))==pin for path,pin in pins.items())
assert result['inputFilesUnchanged']
passed=all(row['status'].startswith('PASS') for row in result['poses'].values())
result['status']='PASS bounded selected-pose trial' if passed else 'FAIL bounded selected-pose trial'
a.output.resolve().write_text(json.dumps(result,indent=2)+'\n')
raise SystemExit(0 if passed else 1)
