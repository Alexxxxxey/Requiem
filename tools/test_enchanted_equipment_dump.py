import copy
import csv
import json
from pathlib import Path
import struct
import tempfile
import unittest
from extract_morrowind_enchanted_items import read_records, extract
from extract_enchanted_equipment_dump import parse_log, MARKER

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'docs/data/morrowind_enchanted_items'

class ExportTests(unittest.TestCase):
    def test_source_and_csv_coverage(self):
        data = json.loads((SOURCE/'catalog.json').read_text())
        self.assertEqual(data['audit']['byRecordType'], {'WEAP':315,'ARMO':83,'CLOT':309,'BOOK':129})
        rows = []
        for name in ['equipment.csv','scrolls.csv']:
            with (SOURCE/name).open(encoding='utf-8-sig',newline='') as f:
                rows.extend(csv.DictReader(f))
        self.assertEqual(len(rows),836)
        self.assertEqual({r['id'].lower() for r in rows},set(data['items']))
        for row in rows:
            item=data['items'][row['id'].lower()]
            self.assertEqual(json.loads(row['enchantment']),item['enchantment'])
            self.assertEqual(json.loads(row['baseRecord']),item['baseRecord'])
            self.assertFalse(item['requiem']['disenchantable'])
        self.assertEqual(data['audit']['missingEnchantmentIds'],[])
        self.assertEqual(data['audit']['unknownEffectIds'],[])

    def test_truncated_records(self):
        for blob in [b'TES3',struct.pack('<4sIII',b'TES3',10,0,0)+b'ab',
                     struct.pack('<4sIII',b'TES3',9,0,0)+b'NAME'+struct.pack('<I',5)+b'x']:
            with tempfile.TemporaryDirectory() as d:
                path=Path(d)/'Morrowind.esm';path.write_bytes(blob)
                with self.assertRaises(ValueError):list(read_records(path))

    def test_duplicate_and_missing_enchantment(self):
        def sub(tag,v):return tag.encode()+struct.pack('<I',len(v))+v
        def rec(tag,entries):
            b=b''.join(sub(k,v) for k,v in entries)
            return struct.pack('<4sIII',tag.encode(),len(b),0,0)+b
        item=rec('CLOT',[('NAME',b'ring\0'),('CTDT',struct.pack('<ifHH',8,1.,1,1)),('ENAM',b'missing\0')])
        for n,pattern in [(1,'Missing ENCH'),(2,'Duplicate')]:
            header=rec('TES3',[('HEDR',struct.pack('<fI32s256sI',1.3,1,b'',b'',n))])
            with tempfile.TemporaryDirectory() as d:
                p=Path(d)/'Morrowind.esm';p.write_bytes(header+item*n)
                with self.assertRaisesRegex(ValueError,pattern):extract(p)

    def test_log_integrity(self):
        expected={'source':{'file':'Morrowind.esm'},'items':{'ring':{'baseRecord':{'recordType':'CLOT'}}}}
        begin={'schemaVersion':1,'source':expected['source'],'count':1}
        row={'id':'ring','recordType':'CLOT','enchantment':{'effects':{},'effectCount':0}}
        lines=[('BEGIN',begin),('ITEM',row),('END',{'count':1,'failed':0})]
        def run(entries):
            with tempfile.TemporaryDirectory() as d:
                p=Path(d)/'log';p.write_text('\n'.join('time '+MARKER+a+'|'+json.dumps(v) for a,v in entries))
                return parse_log(p,expected)
        self.assertEqual(run(lines)['items']['ring']['enchantment']['effects'],[])
        for invalid in [lines[:-1],lines[:2]+lines[1:],lines+[('BEGIN',begin)],
                        lines[:1]+[('END',{'count':0,'failed':0})],
                        lines[:1]+[('ERROR',{'id':'ring'})]]:
            with self.assertRaises(ValueError):run(invalid)

if __name__=='__main__':unittest.main()
