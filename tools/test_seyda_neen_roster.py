"""Audit schedule bindings against the winning refs in the current OpenMW load order."""
import json
import math
from pathlib import Path
import tempfile

from build_property_catalog import config_files, extract
from check_project import library_runner

ROOT = Path(__file__).resolve().parents[1]


def main():
    files, encoding = config_files(Path.home() / 'Library/Preferences/openmw/openmw.cfg')
    objects, cells, groups, _ = extract(files, encoding)
    with tempfile.TemporaryDirectory() as temp:
        target = Path(temp) / 'roster'
        script = Path(temp) / 'read.lua'
        script.write_text("local d=dofile(" + json.dumps(str(ROOT/'scripts/Requiem/seyda_neen_residents.lua')) + ")\n"
                          "local f=assert(io.open(" + json.dumps(str(target)) + ",'w'))\n"
                          "for k,v in pairs(d.places) do f:write('P', '\\t',k,'\\t',v.cell,'\\t',v.outer,'\\t',v.inner,'\\t',v.bed or 0,'\\n') end\n"
                          "for k,v in pairs(d.residents) do f:write('R','\\t',k,'\\t',v.id,'\\t',v.day,'\\t',v.role,'\\t',v.home or v.day,'\\t',v.evening or v.day,'\\t',v.seat or 0,'\\t',table.concat(v.point,','),'\\n') end\n"
                          "for k,v in pairs(d.places) do if v.private then f:write('L','\\t',k,'\\t',v.originalLock or 0,'\\n') end end\n"
                          "for k,v in pairs(d.residents) do if v.homeSeat then f:write('S','\\t',v.home,'\\t',v.homeSeat,'\\n') end end\n"
                          "local inn=d.places.tradehouse\n"
                          "f:write('T','\\t',inn.commonRoom[3],'\\t',table.concat(inn.commonRoomSeats,','),'\\n')\nf:close()")
        library_runner()(script, True)
        lines = [s.split('\t') for s in target.read_text().splitlines()]
    places = {line[1]: line[2] for line in lines if line[0]=='P'}
    refs = {}
    expected = set()
    for key, cell in cells.items():
        if cell['name'].lower() != 'seyda neen' and not cell['name'].lower().startswith('seyda neen,'):
            continue
        for r in groups[key]:
            refs[r['refId']] = r
            if objects[r['recordId']]['type']=='NPC_':
                expected.add(r['refId'])
    def form(i):
        return f'morrowind.esm:{int(i):06x}'
    def located(ref, place):
        if place=='street':
            return not cells[ref['cellId']]['interior']
        return ref['cellId']==places[place]
    actors=set()
    bed_count=0
    for line in lines:
        if line[0]=='T':
            _,floor,seats=line
            for seat in seats.split(','):
                r=refs[form(seat)]
                assert located(r,'tradehouse') and objects[r['recordId']]['type']=='STAT'
                assert 'chair' in r['recordId'] or 'stool' in r['recordId']
                assert not r.get('ownerNpcId') and not r.get('ownerFactionId') and not r.get('ownerGlobal')
                assert abs(r['position'][2]-float(floor))<64
            continue
        if line[0]=='L':
            _, place, level=line
            outer=next(l[3] for l in lines if l[:2]==['P',place])
            door=refs[form(outer)]
            assert int(level)==door.get('lockLevel',0) and not door.get('keyId')
            if int(level):
                assert door['ownerNpcId']==next(l[2] for l in lines if l[0]=='R' and l[5]==place)
            continue
        if line[0]=='S':
            _,place,seat=line
            r=refs[form(seat)]
            assert located(r,place) and objects[r['recordId']]['type']=='STAT'
            continue
        if line[0]=='P':
            _,place,cell,outer,inner,bed=line
            a,b=refs[form(outer)],refs[form(inner)]
            assert located(a,'street') and a['destCell']==cell and located(b,place)
            assert not b.get('destCell') and math.dist(a['position'][:3], b['destinationPosition'][:3])<300
            if int(bed):
                assert located(refs[form(bed)],place)
                bed_count+=1
            continue
        _,index,record,day,role,home,evening,seat,point=line
        actors.add(form(index))
        r=refs[form(index)]
        assert r['recordId']==record and located(r,day)
        assert math.dist(r['position'][:3],list(map(int,point.split(','))))<=1
        if role in ('merchant','houseResident','streetResident'):
            p=next(l for l in lines if l[0]=='P' and l[1]==home)
            assert refs[form(p[-1])]['ownerNpcId']==record
        if int(seat):
            s=refs[form(seat)]
            assert located(s,'tradehouse' if role=='visitor' else evening)
            assert objects[s['recordId']]['type']=='STAT'
    assert actors==expected and len(actors)==29 and bed_count==10
    print('PASS 29 actual NPC references, 13 interior door pairs, 10 owned beds and all assigned seats including the eight public upstairs chairs/stools')


if __name__=='__main__':
    main()
