#!/usr/bin/env python3
"""Extract v0.92a raw WEAP/ARMO records from openmw.log.

The resulting JSON keeps the exact final active-load-order record bytes in
base64 so the next generator can patch only WPDT/AODT Value and preserve every
other subrecord byte-for-byte.
"""
from __future__ import annotations
import argparse, base64, json, re
from pathlib import Path

TAG='[Requiem:EconomySource]'
BEGIN_RE=re.compile(r'RECORD_BEGIN\|(\d+)\|kind=([^|]+)\|id=([^|]+)\|source=([^|]+)\|bytes=(\d+)\|b64=(\d+)')
CHUNK_RE=re.compile(r'RECORD_CHUNK\|(\d+)\|(\d+)\|(.+)$')
END_RE=re.compile(r'RECORD_END\|(\d+)')

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('log')
    ap.add_argument('--out',default='equipment_economy_source_v0.92a.json')
    ns=ap.parse_args()
    records={}
    active={}
    chunks={}
    for raw_line in Path(ns.log).read_text(errors='replace').splitlines():
        if TAG not in raw_line: continue
        msg=raw_line.split(TAG,1)[1].strip()
        m=BEGIN_RE.search(msg)
        if m:
            idx=int(m.group(1))
            active[idx]={
                'kind':m.group(2),'id':m.group(3),'source':m.group(4),
                'bytes':int(m.group(5)),'b64':int(m.group(6)),
            }
            chunks[idx]={}
            continue
        m=CHUNK_RE.search(msg)
        if m:
            idx,seq=int(m.group(1)),int(m.group(2))
            chunks.setdefault(idx,{})[seq]=m.group(3).strip()
            continue
        m=END_RE.search(msg)
        if m:
            idx=int(m.group(1)); meta=active.pop(idx,None)
            if not meta: raise SystemExit(f'RECORD_END without begin: {idx}')
            b64=''.join(v for k,v in sorted(chunks.pop(idx,{}).items()))
            if len(b64)!=meta['b64']: raise SystemExit(f'b64 length mismatch {idx}: {len(b64)} != {meta["b64"]}')
            blob=base64.b64decode(b64,validate=True)
            if len(blob)!=meta['bytes']: raise SystemExit(f'byte length mismatch {idx}: {len(blob)} != {meta["bytes"]}')
            meta['rawBase64']=b64
            records[meta['id']]=meta
    out={'schemaVersion':1,'records':records,'count':len(records)}
    Path(ns.out).write_text(json.dumps(out,ensure_ascii=False,separators=(',',':')))
    print(f'extracted={len(records)} -> {ns.out}')

if __name__=='__main__': main()
