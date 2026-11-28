"""Synthetic load-order tests plus the user's five-cell runtime ownership audit."""
import json
from pathlib import Path
import struct
import tempfile
import unittest
from types import SimpleNamespace
import build_property_catalog as b

def sub(tag,data): return tag.encode()+struct.pack('<I',len(data))+data

def record(tag,fields):
    data=b''.join(sub(k,v) for k,v in fields)
    return tag.encode()+struct.pack('<III',len(data),0,0)+data

def cell(name,fields):
    return record('CELL',[('NAME',name.encode()+b'\0'),('DATA',struct.pack('<Iii',1,0,0))]+fields)

def header(masters=()):
    return record('TES3',[(k,v) for m in masters for k,v in [('MAST',m.encode()+b'\0'),('DATA',b'\0'*8)]])

class CatalogTests(unittest.TestCase):
    def test_master_override_deletion_move_and_owner_reset(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp);base=p/'Base.esm';patch=p/'Patch.esp'
            base.write_bytes(header()+record('CONT',[('NAME',b'chest\0')])+cell('House',[
                ('FRMR',struct.pack('<I',1)),('NAME',b'chest\0'),('ANAM',b'old owner\0'),
                ('FRMR',struct.pack('<I',2)),('NAME',b'chest\0'),
                ('FRMR',struct.pack('<I',3)),('NAME',b'chest\0')]))
            patch.write_bytes(header(['Base.esm'])+cell('House',[
                ('FRMR',struct.pack('<I',0x1000001)),('NAME',b'chest\0'),('CNAM',b'guild\0'),('INDX',struct.pack('<i',2)),
                ('FRMR',struct.pack('<I',0x1000002)),('NAME',b'chest\0'),('DELE',b'\0'*4),
                ('MVRF',struct.pack('<I',0x1000003)),('CNDT',struct.pack('<ii',4,5)),
                ('FRMR',struct.pack('<I',0x1000003)),('NAME',b'chest\0')]))
            objects,cells,refs,manifest=b.extract([base,patch],'cp1251')
            self.assertEqual(len(refs['house']),1)
            self.assertNotIn('ownerNpcId',refs['house'][0])
            self.assertEqual(refs['house'][0]['factionRank'],2)
            self.assertEqual(refs['@exterior:4,5'][0]['refId'],'base.esm:000003')
            with self.assertRaises(ValueError): b.extract([patch],'cp1251')
    def test_malformed_data_rejected(self):
        with self.assertRaises(ValueError): list(b.subs(b'NAME'+struct.pack('<I',9)+b'x'))
    def test_stale_review_survives_but_does_not_authorize(self):
        root=Path(__file__).resolve().parents[1]
        rules=json.loads((root/'tools/property_rules.json').read_text())
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp);plugin=p/'Base.esm';plugin.write_bytes(header()+cell('House',[]))
            cfg=p/'openmw.cfg';cfg.write_text('data="'+str(p)+'"\ncontent=Base.esm\n')
            reviews=p/'reviews.json'
            reviews.write_text(json.dumps({'house':{'kind':'RESIDENCE','access':'PRIVATE','ownerNpcIds':[],
                'factionId':'','reviewStatus':'REVIEWED','sourceFingerprint':'obsolete','notes':'Keep my decision'}}))
            before=reviews.read_bytes()
            b.generate(SimpleNamespace(config=cfg,rules=root/'tools/property_rules.json',overrides=reviews,
                output=p/'out',lua_output=p/'catalog.lua'))
            row=json.loads((p/'out/catalog.json').read_text())['house']
            self.assertEqual(row['reviewStatus'],'STALE_REVIEW')
            self.assertEqual(row['access'],'UNKNOWN')
            self.assertEqual(row['notes'],'Keep my decision')
            self.assertEqual(reviews.read_bytes(),before)
    def test_training_not_business_and_token_boundaries(self):
        rules=json.loads((Path(__file__).resolve().parents[1]/'tools/property_rules.json').read_text())
        c={'name':"Balmora, Caius Cosades' House",'npcs':[{'services':['Training'],'recordId':'caius cosades','nameMatch':'FULL'}],'ownership':{}}
        r=b.propose(c,rules);self.assertEqual((r['kind'],r['access']),('RESIDENCE','PRIVATE'))
        c['name']='Dinner Cavern';self.assertEqual(b.propose(c,rules)['kind'],'UNKNOWN')
    def test_rest_review_is_independent_and_fingerprint_guarded(self):
        root=Path(__file__).resolve().parents[1]
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp);plugin=p/'Base.esm';plugin.write_bytes(header()+cell('House',[]))
            cfg=p/'openmw.cfg';cfg.write_text('data="'+str(p)+'"\ncontent=Base.esm\n')
            review=p/'reviews.json';review.write_text('{}')
            args=SimpleNamespace(config=cfg,rules=root/'tools/property_rules.json',overrides=review,
                output=p/'out',lua_output=p/'catalog.lua')
            b.generate(args)
            fingerprint=json.loads((p/'out/interior_facts.json').read_text())['cells']['house']['fingerprint']
            for fp,policy,status in [(fingerprint,'RESTRICTED','REVIEWED'),('obsolete','UNKNOWN','STALE_REVIEW')]:
                review.write_text(json.dumps({'house':{'rest':{'policy':'RESTRICTED','sourceFingerprint':fp}}}))
                before=review.read_bytes();b.generate(args)
                row=json.loads((p/'out/catalog.json').read_text())['house']
                self.assertEqual((row['restPolicy'],row['restReviewStatus']),(policy,status))
                self.assertEqual(row['reviewStatus'],'PROPOSED')
                self.assertEqual(review.read_bytes(),before)
    def test_rest_scope_and_unchanged_access_reviews(self):
        root=Path(__file__).resolve().parents[1]
        rows=json.loads((root/'docs/property/generated/catalog.json').read_text())
        reviews=json.loads((root/'docs/property/manual_reviews.json').read_text())
        facts=json.loads((root/'docs/property/generated/interior_facts.json').read_text())['cells']
        for cid,review in reviews.items():
            if 'rest' not in review:continue
            self.assertEqual(review['rest']['sourceFingerprint'],facts[cid]['fingerprint'])
            self.assertEqual(rows[cid]['restPolicy'],review['rest']['policy'])
        self.assertEqual(sum(r['reviewStatus']=='REVIEWED' for r in rows.values()),64)
        self.assertEqual(rows["seyda neen, fargoth's house"]['restPolicy'],'RESTRICTED')
        self.assertEqual(rows['caldera, shenk\'s shovel']['restPolicy'],'NATIVE')
    def test_live_pelagiad_merchant_review(self):
        root=Path(__file__).resolve().parents[1]
        cid='pelagiad, mebestien ence: trader'
        fact=json.loads((root/'docs/property/generated/interior_facts.json').read_text())['cells'][cid]
        row=json.loads((root/'docs/property/generated/catalog.json').read_text())[cid]
        self.assertEqual((row['kind'],row['access'],row['reviewStatus']),('SHOP','MIXED','REVIEWED'))
        self.assertEqual(row['sourceFingerprint'],fact['fingerprint'])
        self.assertEqual(row['ownerNpcIds'],['mebestian ence'])
        self.assertEqual(set(row['residentNpcIds']),{'mebestian ence','imperial guard'})
        self.assertTrue(any(n['recordId']=='mebestian ence' and 'Barter' in n['services'] for n in fact['npcs']))
        self.assertEqual(tuple(sum(o['refs'] for o in fact['ownership'][cat]) for cat in ['doors','containers','loose_items']),(1,23,119))
    def test_generated_count_and_reviewed_aldruhn(self):
        root=Path(__file__).resolve().parents[1]
        facts=json.loads((root/'docs/property/generated/interior_facts.json').read_text())['cells']
        rows=json.loads((root/'docs/property/generated/catalog.json').read_text())
        self.assertEqual(set(facts),set(rows))
        self.assertTrue(all(r['reviewStatus']=='REVIEWED' for cid,r in rows.items() if cid.startswith('ald-ruhn,')))
        self.assertEqual(rows['ald-ruhn, venim manor private quarters']['access'],'PRIVATE')
        self.assertEqual(rows['ald-ruhn, sarethi manor']['access'],'MIXED')
        # Independent expected readings from the user-supplied OpenMW run.
        expected={"balmora, caius cosades' house":(1,4,29),
                  'balmora, clagius clanler: outfitter':(2,15,90),
                  'balmora, dralasa nithryon: pawnbroker':(1,16,72),
                  'balmora, guild of mages':(3,20,137),
                  'balmora, eight plates':(5,17,147)}
        for cid,counts in expected.items():
            self.assertEqual(tuple(sum(o['refs'] for o in facts[cid]['ownership'].get(cat,[])) for cat in ['doors','containers','loose_items']),counts,cid)
if __name__=='__main__': unittest.main()
