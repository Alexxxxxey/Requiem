import hashlib
from pathlib import Path
import struct
import tempfile
import unittest

import audit_attribute_items as audit


def record(kind,fields,flags=0):
    data=b''.join(tag.encode()+struct.pack('<I',len(value))+value for tag,value in fields)
    return kind.encode()+struct.pack('<III',len(data),0,flags)+data


class AttributeItemAuditTests(unittest.TestCase):
    def test_attribute_effects_do_not_confuse_resource_bonuses(self):
        fields=[('ENAM',struct.pack('<Hbb5i',effect,-1,4,0,0,60,20,20))
                for effect in [17,22,74,79,80,81,82,85]]
        effects=audit.attribute_effects(audit.decode_effects(fields))
        self.assertEqual([e['id'] for e in effects],
                         ['drainattribute','damageattribute','restoreattribute','fortifyattribute','absorbattribute'])
        self.assertTrue(all(e['affectedAttribute']=='speed' for e in effects))
        self.assertTrue(all(e['magnitudeMin']==20 and e['duration']==60 for e in effects))

    def test_winning_overrides_deletions_and_provenance_are_read_only(self):
        with tempfile.TemporaryDirectory() as folder:
            base,patch=Path(folder)/'Base.esm',Path(folder)/'Patch.esp'
            base.write_bytes(record('WEAP',[('NAME',b'Blade\0'),('FNAM',b'Old name\0'),('ENAM',b'native\0')])+
                             record('CLOT',[('NAME',b'Deleted ring\0')]))
            patch.write_bytes(record('WEAP',[('NAME',b'blade\0'),('FNAM',b'New name\0'),('ENAM',b'owned\0')])+
                              record('CLOT',[('NAME',b'deleted ring\0'),('DELE',b'\0'*4)]))
            before=[hashlib.sha256(p.read_bytes()).hexdigest() for p in [base,patch]]
            winning,providers,_,_=audit.extract([base,patch],'cp1251')
            self.assertEqual(winning['WEAP','blade']['enchant'],'owned')
            self.assertEqual(winning['WEAP','blade']['origin'],'Base.esm')
            self.assertEqual(winning['WEAP','blade']['source'],'Patch.esp')
            self.assertEqual(providers['WEAP','blade'],['Base.esm','Patch.esp'])
            self.assertNotIn(('CLOT','deleted ring'),winning)
            self.assertEqual(before,[hashlib.sha256(p.read_bytes()).hexdigest() for p in [base,patch]])

    def test_quest_rewards_are_evidence_not_guaranteed_world_placement(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'Quest.esm'
            path.write_bytes(record('INFO',[('INAM',b'reward-line\0'),
                ('BNAM',b'player->AddItem "quest_potion", 1\n')])+
                record('SCPT',[('SCHD',b'questscript'.ljust(32,b'\0')),
                ('SCTX',b'Begin questscript\nplayer->additem quest_ring 1\nEnd\0')]))
            _,_,scripts,evidence=audit.extract([path],'cp1251')
            self.assertEqual(evidence['quest_potion'][0]['kind'],'INFO')
            self.assertEqual(evidence['quest_ring'][0]['kind'],'SCPT')
            self.assertIn('questscript',scripts)

    def test_cell_name_is_not_the_last_placed_item_name(self):
        with tempfile.TemporaryDirectory() as folder:
            path=Path(folder)/'World.esm'
            path.write_bytes(record('CELL',[('NAME',b'Town, House\0'),
                ('FRMR',struct.pack('<I',1)),('NAME',b'first_item\0'),
                ('FRMR',struct.pack('<I',2)),('NAME',b'last_item\0')]))
            _,_,_,evidence=audit.extract([path],'cp1251')
            self.assertEqual(evidence['first_item'][0]['holder'],'Town, House')
            self.assertEqual(evidence['last_item'][0]['holder'],'Town, House')


if __name__=='__main__':unittest.main()
