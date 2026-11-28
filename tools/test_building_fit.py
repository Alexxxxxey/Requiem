"""Independent geometry fixtures for the read-only building-fit audit."""
import math
import unittest

import numpy as np

from audit_balmora_building_fit import Audit, projected_distance, terrain, turn, vertical


def box():
    v=np.array(((0,0,0),(100,0,0),(100,100,0),(0,100,0),
                (0,0,200),(100,0,200),(100,100,200),(0,100,200)),float)
    f=np.array(((0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),
                (1,2,6),(1,6,5),(2,3,7),(2,7,6),(3,0,4),(3,4,7)))
    return v[f]


class Geometry(unittest.TestCase):
    def test_roof_and_outside(self):
        z=vertical(box(),np.array(((50,50),(150,50))),np.array((1,1)),highest=True)
        self.assertEqual(z[0],200);self.assertTrue(math.isnan(z[1]))

    def test_floor_is_not_ceiling(self):
        z=vertical(box(),np.array(((50,50),)),np.array((2,)))
        self.assertEqual(z[0],200)

    def test_above_roof_is_missing(self):
        self.assertTrue(math.isnan(vertical(box(),np.array(((50,50),)),np.array((201,)))[0]))

    def test_protrusion_distance(self):
        np.testing.assert_allclose(projected_distance(box(),np.array(((150,50),(150,150)))),(50,math.sqrt(5000)))

    def test_native_terrain_both_diagonals_and_negative_cell(self):
        x,y=np.meshgrid(np.arange(65),np.arange(65));lands={(-1,-1):2*x+3*y}
        xy=np.array(((-8192+40,-8192+70),(-8192+170,-8192+70),(-8192+170,-8192+100)))
        expected=2*(xy[:,0]+8192)/128+3*(xy[:,1]+8192)/128
        np.testing.assert_allclose(terrain(lands,xy),expected)
        # A nonplanar shared corner distinguishes the alternating diagonals;
        # a flat/sloped plane alone would also pass with the wrong diagonal.
        heights=np.zeros((65,65));heights[1,1]=128
        xy=np.array(((-8192+96,-8192+32),(-8192+32,-8192+96),
                     (-8192+224,-8192+32),(-8192+224,-8192+96)))
        np.testing.assert_allclose(terrain({(-1,-1):heights},xy),(32,32,32,32))

    def test_missing_terrain_remains_unknown(self):
        self.assertTrue(math.isnan(terrain({},np.array(((0,0),)))[0]))

    def test_door_registration_rotation_and_facing(self):
        audit=Audit.__new__(Audit);angle=math.radians(90);r=turn(angle);offset=np.array((600.,-900.))
        ic=np.array((15.,25.,100.));ec=np.r_[ic[:2]@r.T+offset,300.]
        width=np.array((1.,0.));inward=np.array((0.,80.))
        inside={'destinationPosition':np.r_[ec[:2]-inward@r.T,0.]}
        street={'destinationPosition':np.r_[ic[:2]+inward,0.]}
        audit.door=lambda ref:(ec,width@r.T,250.) if ref is street else (ic,width,50.)
        actual,shift,dz=audit.registration(street,inside)
        np.testing.assert_allclose(actual,r,atol=1e-10);np.testing.assert_allclose(shift,offset);self.assertEqual(dz,200.)
        self.assertAlmostEqual(np.linalg.det(actual),1.)


if __name__=='__main__':unittest.main()
