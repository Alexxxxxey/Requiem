"""Compose a female native bank using the shared Mixamo/Robert retargeter."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from build_kimodo_run_animation import build,ROOT
from build_offhand_throw_animation import read_kf,tracks,animation_keys,boundary_value
from build_bed_animation import encode_sequence
PROFILE=ROOT/'tools/animation_assets/female_locomotion_pack.json'

def native_jump(data,cfg):
    parsed=read_kf(data);ch=tracks(parsed);keys=animation_keys(parsed);group='requiemfemalejump'
    apex,land,stop=[keys[group+': '+k]for k in ['apex','land','stop']]
    hold=cfg['nativeJumpHoldSeconds'];blend=cfg['nativeJumpContactBlendSeconds'];rows={}
    for bone,channels in ch.items():
        rows[bone]=[]
        for channel in channels:
            if not channel[1]:rows[bone].append([]);continue
            sample=lambda t:boundary_value(channel,t,())
            start=[(t,v,e)for t,v,e in channel[1]if t<apex]
            start.extend([(apex,sample(apex),()),(apex+hold,sample(apex),())])
            start.extend((apex+hold+blend+t-land,v,e)for t,v,e in channel[1]if t>=land)
            rows[bone].append(start)
    duration=apex+hold+blend+stop-land
    keys=[(0.,'jump: start'),(apex,'jump: loop start'),(apex+hold,'jump: loop stop'),(duration,'jump: stop')]
    return encode_sequence(rows,keys)

def compose(assets,gap):
    rows={};keys=[];offset=0.
    for data in assets:
        source=read_kf(data);channels=tracks(source);text=animation_keys(source)
        # animation_keys maps duplicate SoundGen to one stamp; preserve every
        # sound directly from the parsed text-key block when composing clips.
        text_rows=next(value[2] for kind,value in source if kind=='NiTextKeyExtraData')
        for bone,chs in channels.items():
            target=rows.setdefault(bone,[[],[],[]])
            for dest,ch in zip(target,chs):dest.extend((t+offset,v,e)for t,v,e in ch[1])
        keys.extend((t+offset,k)for t,k in text_rows)
        offset+=max(text.values())+gap
    return encode_sequence(rows,sorted(keys))

def build_pack(vanilla,write=False):
    cfg=json.loads(PROFILE.read_text());source=ROOT/cfg['sourceDirectory'];rig=json.loads((ROOT/cfg['bodyReference']).read_text())
    assets=[];receipts=[]
    for row in cfg['clips']:
        folder=source/row['source'];art=cfg['defaults']|row['profile']
        data,receipt=build(np.load(folder/'motion.npz'),json.loads((folder/'skeleton.json').read_text()),rig,vanilla,art=art)
        receipt.update(source_motion_sha256=hashlib.sha256((folder/'motion.npz').read_bytes()).hexdigest(),kf_sha256=hashlib.sha256(data).hexdigest())
        assets.append(data);receipts.append(receipt)
        if row['source']=='jump':assets.append(native_jump(data,cfg))
        if write:
            (folder/'clip.kf').write_bytes(data);(folder/'build_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    data=compose(assets,cfg['clipGapSeconds'])
    receipt=dict(status=cfg['status'],output=cfg['output'],native_bank='xbase_anim_female only',kf_sha256=hashlib.sha256(data).hexdigest(),clips=receipts,
        native_jump='same source; held apex loop; finite contact/recovery; native lifecycle retained',
        shared_bank_modified=False,gameplay_speeds_changed=False,first_person_sources_modified=False)
    if write:
        (ROOT/cfg['output']).write_bytes(data);(source/'build_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n')
    return data,receipt

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--vanilla',type=Path,required=True);a=p.parse_args()
    data,r=build_pack(a.vanilla.read_bytes(),write=True);print(json.dumps({k:v for k,v in r.items()if k!='clips'},indent=2))
