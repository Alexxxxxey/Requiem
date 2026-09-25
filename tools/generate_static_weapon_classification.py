#!/usr/bin/env python3
"""Generate Requiem's explicit weapon tempering overlay from an OpenMW log.

Input rows are emitted by equipment_static_classifier_export_global.lua.
The output is static Lua data; no model matching is performed in gameplay.
"""
from __future__ import annotations
import argparse
import re
from pathlib import Path

TAG='[Requiem:StaticWeaponClassify]'
PAIR_RE=re.compile(r'([^|=]+)=([^|]*)')

def pct_decode(value: str) -> str:
    def repl(m: re.Match[str]) -> str:
        return chr(int(m.group(1), 16))
    return re.sub(r'%([0-9A-Fa-f]{2})', repl, value)

def lua_string(value: str) -> str:
    return "'" + value.replace('\\','\\\\').replace("'","\\'").replace('\r','\\r').replace('\n','\\n') + "'"

def parse(log: Path):
    rows=[]
    end=None
    for raw in log.read_text(errors='replace').splitlines():
        if TAG not in raw: continue
        msg=raw.split(TAG,1)[1].strip()
        if msg.startswith('MATCH|'):
            data={k:pct_decode(v) for k,v in PAIR_RE.findall(msg[6:])}
            rows.append(data)
        elif msg.startswith('END|'):
            end={k:pct_decode(v) for k,v in PAIR_RE.findall(msg[4:])}
    return rows,end

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('log')
    ap.add_argument('--out', default='scripts/Requiem/equipment_static_classification.lua')
    ns=ap.parse_args()
    rows,end=parse(Path(ns.log))
    if end is None:
        raise SystemExit('No complete [Requiem:StaticWeaponClassify] export found')
    rows.sort(key=lambda r:r.get('id',''))
    lines=[
        '-- Morrowind Requiem generated static weapon classification',
        '-- Source: exact OpenMW WeaponRecord model + weapon type audit.',
        '-- Runtime gameplay performs NO model-based material inference.',
        '',
        'return {',
        '    version = 1,',
        "    generatedFrom = 'v0.96z81da-model-export',",
        '    items = {',
    ]
    for r in rows:
        rid=r['id']
        fields=[
            "kind = 'weapon'",
            "sourceGroup = 'base'",
            f"material = {lua_string(r.get('material','basic'))}",
            f"temperMaterial = {lua_string(r.get('temperMaterial') or r.get('material','basic'))}",
            'supported = true',
            'upgradeable = true',
            'craftable = false',
            'policyReviewed = true',
            "materialState = 'known'",
            "smithingPolicy = 'temper_only'",
            'staticModelMatch = true',
            f"modelMatchBase = {lua_string(r.get('base',''))}",
            f"model = {lua_string(r.get('model',''))}",
            f"weaponType = {int(r.get('weaponType') or 0)}",
        ]
        if r.get('materialPerk'):
            fields.append(f"materialPerk = {lua_string(r['materialPerk'])}")
        req=[x for x in r.get('requiredPerks','').split(',') if x]
        if req:
            fields.append('requiredPerks = { '+', '.join(lua_string(x) for x in req)+' }')
        if r.get('maxTier'):
            try: fields.append(f"maxTier = {int(float(r['maxTier']))}")
            except ValueError: pass
        if r.get('multiplier'):
            try: fields.append(f"multiplier = {float(r['multiplier']):g}")
            except ValueError: pass
        if r.get('scripted') == 'true':
            fields.append('preserveRecordId = true')
        lines.append(f"        [{lua_string(rid)}] = {{ {', '.join(fields)} }},")
    lines += ['    },','}','']
    Path(ns.out).write_text('\n'.join(lines))
    print(f"generated={len(rows)} out={ns.out} export={end}")

if __name__=='__main__':
    main()
