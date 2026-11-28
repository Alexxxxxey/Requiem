"""Prepare an isolated native review of the current Council Club study.

Reuses the existing Cities seat admission/sit/rise audit and real chair owner.
Only a temporary profile is written. Does not launch/control a UI, install a
mod, touch normal saves/settings, or register anything in a shipped manifest.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def setting(text, section, key, value):
    pattern = re.compile(r'(?ms)^\['+re.escape(section)+r'\]\s*\n(.*?)(?=^\[|\Z)')
    match = pattern.search(text)
    if not match:
        return text+f'\n[{section}]\n{key} = {value}\n'
    rows = match.group(1)
    entry = re.compile(r'(?m)^'+re.escape(key)+r'\s*=.*$')
    rows = entry.sub(f'{key} = {value}', rows) if entry.search(rows) else rows+f'{key} = {value}\n'
    return text[:match.start(1)]+rows+text[match.end(1):]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, default=Path('/private/tmp/requiem-council-native-20261115'))
    parser.add_argument('--config', type=Path, default=Path.home()/'Library/Preferences/openmw/openmw.cfg')
    args = parser.parse_args(); out = args.output; out.mkdir(parents=True, exist_ok=True)
    study = json.loads((ROOT/'docs/assets/requiem_cities/balmora_council_club_study.json').read_text())
    stage = Path(study['addon']).parent
    jobs = [{'index': i, 'plugin': Path(study['addon']).name} for i, row in enumerate(study['placements'], 1)
            if 'chair' in row['placement'][0]]
    assert len(jobs) == 9
    data = out/'data'; (data/'tools').mkdir(parents=True, exist_ok=True)
    audit = (ROOT/'tools/cities_seating_audit_global.lua').read_text()
    lua_jobs = ','.join('{index='+str(j['index'])+',plugin='+json.dumps(j['plugin'])+'}' for j in jobs)
    audit, count = re.subn(r'(?m)^local jobs=.*$', 'local jobs={'+lua_jobs+'}', audit)
    assert count == 1
    audit = audit.replace('Balmora, Eight Plates', study['cell'])
    for old, new in (
        ('util.vector3(100,700,-261)', 'util.vector3(640,360,0)'),
        ('util.vector3(100,900,-260)', 'util.vector3(640,64,0)'),
        ('util.vector3(100+n*50,1000,-260)', 'util.vector3(600+n*40,360,0)'),
    ):
        assert old in audit, old
        audit = audit.replace(old, new)
    (data/'tools/cities_seating_audit_global.lua').write_text(audit)
    (data/'tools/council_study_observer.lua').write_text('''-- Native player-motion evidence only; no input or position changes.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local last=nil;local elapsed=0
return {engineHandlers={onUpdate=function(dt)
 elapsed=elapsed+dt;if elapsed<.2 then return end;elapsed=0
 local p=self.position
 if not last or (p-last):length()>6 then
  print('COUNCIL_PLAYER',core.getSimulationTime(),tostring(p),types.Actor.isOnGround(self))
  last=p
 end
end}}
''')
    (data/'CouncilStudyAudit.omwscripts').write_text('''GLOBAL: tools/cities_seating_audit_global.lua
GLOBAL: scripts/Requiem/night_rest_global.lua
CUSTOM: scripts/Requiem/chair_actor.lua
CUSTOM: tools/cities_seating_audit_actor.lua
PLAYER: tools/council_study_observer.lua
''')
    lines = ['replace=data', 'replace=content', 'data="/Applications/OpenMW.app/Contents/Resources/resources/vfs-mw"']
    for line in args.config.read_text().splitlines():
        if line.startswith(('data=', 'encoding=', 'fallback-archive=', 'fallback=')):
            lines.append(line)
        elif line.startswith('content=') and Path(line[8:]).suffix.lower() in ('.esm', '.esp', '.omwaddon', '.omwgame'):
            lines.append(line)
    lines.extend((f'data="{stage}"', f'data="{data}"',
                  'content='+Path(study['addon']).name, 'content=CouncilStudyAudit.omwscripts', 'no-grab=true'))
    (out/'openmw.cfg').write_text('\n'.join(lines)+'\n')
    settings_path = args.config.parent/'settings.cfg'
    settings = settings_path.read_text() if settings_path.exists() else ''
    for section, key, value in (('Video', 'resolution x', 1600), ('Video', 'resolution y', 1000),
                                ('Video', 'window mode', 0), ('Video', 'vsync', 'false')):
        settings = setting(settings, section, key, value)
    (out/'settings.cfg').write_text(settings)
    (out/'user').mkdir(exist_ok=True)
    result = {'cell': study['cell'], 'jobs': jobs, 'expectedSeatLive': len(jobs)*2,
              'studySha256': hashlib.sha256(Path(study['addon']).read_bytes()).hexdigest(),
              'originalConfig': {'path': str(args.config), 'sha256': hashlib.sha256(args.config.read_bytes()).hexdigest()},
              'originalSettings': {'path': str(settings_path), 'sha256': hashlib.sha256(settings_path.read_bytes()).hexdigest() if settings_path.exists() else None},
              'profile': str(out), 'status': 'PREPARED / native execution pending',
              'command': ['/Applications/OpenMW.app/Contents/MacOS/openmw', '--config', str(out),
                          '--user-data', str(out/'user'), '--resources', '/Applications/OpenMW.app/Contents/Resources/resources',
                          '--skip-menu', '--start', study['cell'], '--no-grab', '--no-sound']}
    (out/'review.json').write_text(json.dumps(result, ensure_ascii=False, indent=2))
    print(json.dumps(result, ensure_ascii=False))


if __name__ == '__main__': main()
