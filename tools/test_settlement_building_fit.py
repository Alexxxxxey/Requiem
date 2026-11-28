"""World-audit boundary, transform and geometry checks; no game writes."""
import math
import unittest

import numpy as np

from audit_balmora_building_fit import Audit,turn,vertical
from audit_settlement_building_fit import (WorldAudit,compact,compose,destination,
    exterior_family,interior_architecture,named_town,world_key,pair_doors)
from test_building_fit import box


class WorldGeometry(unittest.TestCase):
    def test_chained_rooms_preserve_door_transform(self):
        parent=(turn(math.pi/2),np.array((1000.,-400.)),240.)
        local=(turn(-math.pi/4),np.array((30.,80.)),128.)
        point=np.array((200.,50.));r,offset,dz=compose(parent,local)
        expected=(point@local[0].T+local[1])@parent[0].T+parent[1]
        np.testing.assert_allclose(point@r.T+offset,expected);self.assertEqual(dz,368.)
        self.assertAlmostEqual(np.linalg.det(r),1.)

    def test_native_destination_negative_grid_and_pseudo_street(self):
        self.assertEqual(destination({'destinationPosition':[-1,-8193,0]}),'@exterior:-1,-2')
        self.assertEqual(destination({'destCell':'mournhold, great bazaar'}),'mournhold, great bazaar')
        self.assertEqual(world_key('@exterior:-1,-2'),world_key('@exterior:-2,-2'))
        self.assertNotEqual(world_key('mournhold, godsreach'),world_key('mournhold, great bazaar'))

    def test_town_aliases_outskirts_and_dlc(self):
        self.assertEqual(named_town('Wolverine Hall'),'sadrith mora')
        self.assertEqual(named_town('Tower of Tel Fyr, Hall of Fyr'),'tel fyr')
        self.assertEqual(named_town('Caldera, Mining Company Office'),'caldera mining settlement')
        self.assertEqual(named_town('Solstheim, Thirsk'),'thirsk')
        self.assertEqual(named_town('Mournhold, Great Bazaar'),'mournhold')
        self.assertIsNone(named_town('Addamasartus'))

    def test_mutual_pair_crosses_grid_and_rejects_self_or_wrong_address(self):
        front={'refId':'front','cellId':'@exterior:0,0','destCell':'house','position':[8190,0,0],
               'destinationPosition':[10,20,0]}
        back={'refId':'back','cellId':'house','position':[10,30,0],'destinationPosition':[8200,0,0]}
        wrong=dict(front,refId='wrong',destCell='different house')
        loop={'refId':'loop','cellId':'test','destCell':'test','position':[0,0,0],'destinationPosition':[0,0,0]}
        links,_=pair_doors({r['refId']:r for r in (front,back,wrong,loop)})
        self.assertEqual(links,{'front':'back','back':'front'})

    def test_architecture_does_not_treat_clutter_as_shells(self):
        for name in ('Ex_T_Root_01','Ex_Redoran_Window_01','Ex_Common_Awning_01','Ex_Imp_Arrowslit_01'):
            self.assertIsNone(exterior_family({'type':'STAT','model':'x\\'+name+'.NIF'}))
        self.assertEqual(exterior_family({'type':'ACTI','model':'x\\Ex_Colony_House01.NIF'}),'colony')
        self.assertEqual(exterior_family({'type':'STAT','model':'f\\Furn_Ashl_Yurt_01.NIF'}),'yurt')
        self.assertEqual(exterior_family({'type':'STAT','model':'x/Ex_Ashl_Tent_01.nif'}),'yurt')

    def test_supported_interiors_exclude_natural_caves(self):
        for name in ('in_redoran_room_01','in_t_rootroom','in_impsmall_room_01','bm_colony_house01','in_s_longhouse'):
            self.assertTrue(interior_architecture({'type':'STAT','model':'i/'+name+'.nif'}))
        for name in ('in_moldcave_01','in_mudcave_01','in_pycave_01','in_lavacave_01'):
            self.assertFalse(interior_architecture({'type':'STAT','model':'i/'+name+'.nif'}))

    def test_bounds_culling_keeps_distinct_roofs_across_batches(self):
        first=box();second=box()+np.array((1000.,0.,300.))
        xy=np.array([(50,50)]*35+[(1050,50)]*35+[(500,50)]*4,float)
        result=vertical(np.concatenate((first,second)),xy,np.zeros(len(xy)),True)
        np.testing.assert_allclose(result[:35],200);np.testing.assert_allclose(result[35:70],500)
        self.assertTrue(np.isnan(result[70:]).all())

    def test_shared_sampler_preserves_unknown_ground(self):
        audit=Audit.__new__(Audit);room=box();levels={0:room[:2]}
        # box floor triangles face down; reverse them for the walkable surface.
        levels[0]=levels[0][:,::-1]
        result=audit.measure(room,levels,box(),np.eye(2),np.zeros(2),0,32,lambda xy:np.full(len(xy),np.nan))
        self.assertTrue(result);self.assertEqual(result[0]['missingGround'],result[0]['samples'])
        self.assertEqual(result[0]['aboveTerrain'],0)

    def test_narrow_canal_walkway_has_explicit_sampling_area(self):
        audit=Audit.__new__(Audit);room=box()*np.array((.5,1.,1.));levels={0:room[:2,::-1]}
        args=(room,levels,room,np.eye(2),np.zeros(2),0,32,lambda xy:np.zeros(len(xy)))
        self.assertEqual(audit.measure(*args),[])
        result=audit.measure(*args,min_area=4096)
        self.assertTrue(result);self.assertGreater(result[0]['samples'],0)

    def test_compact_results_keep_metrics_not_triangle_payload(self):
        row={'cell':'room','reason':'source not found','floors':[{'samples':12,'floorTriangles':[1],'missingGround':2}]}
        result=compact(row)
        self.assertEqual(result['floors'],[{'samples':12,'missingGround':2}]);self.assertEqual(result['reason'],row['reason'])

    def test_catalogue_keeps_unanchored_named_building(self):
        audit=WorldAudit.__new__(WorldAudit)
        audit.cells={'raven rock, late house':{'interior':True,'name':'Raven Rock, Late House'}}
        audit.roots=set();audit.doors={};audit.by_cell={'raven rock, late house':[]}
        audit.groups={'raven rock, late house':[{'recordId':'house'}]}
        audit.objects={'house':{'type':'STAT','model':'i/bm_colony_house01.nif'}};audit.regions={}
        rows=audit.catalogue();self.assertEqual(len(rows),1)
        self.assertEqual(rows[0]['town'],'raven rock');self.assertEqual(rows[0]['rootEntries'],0)


if __name__=='__main__':unittest.main()
