"""Offline optical-field checks. Optionally supply the two packed source masks."""
import sys
import unittest
from pathlib import Path
import numpy as np

from model import Mesh
from skyline import HEIGHT, SLOPE, WIDTH, rays
from villages import inset_frame


class FacadeTests(unittest.TestCase):
    def test_azimuth_wrap_depth_and_winding(self):
        # A 100 m wall across the U seam, with unequal heights at the two ends.
        width,height = 192,72
        face = np.array([[[100.,-11.,-23.],[100.,-11.,23.],[100.,30.,23.]],
                         [[100.,-11.,-23.],[100.,30.,23.],[100.,17.,-23.]]])
        hit,depth = rays(face,width,height)
        reverse,dist = rays(face[:,::-1],width,height)
        np.testing.assert_equal(hit,reverse)
        np.testing.assert_allclose(depth,dist,atol=1.e-8)
        angles = (np.arange(width)+.5)*2*np.pi/width
        active = np.cos(angles)>np.cos(np.arctan2(23.,100.))
        self.assertTrue(active[[0,-1]].all())
        self.assertTrue(np.all(hit[:,:,~active]<0))
        self.assertTrue(np.all(hit[1:]<0))
        slope = ((np.arange(height)+.5)/height-.5)*SLOPE
        radius = 100./np.cos(angles[active])
        y = slope[:,None]*radius
        inside = (y>=-11.)&(y<=23.5+6.5*100.*np.tan(angles[active])/23.)
        np.testing.assert_equal(hit[0][:,active]>=0,inside)
        np.testing.assert_allclose(depth[0][:,active][inside],np.broadcast_to(radius,y.shape)[inside])

    def test_first_intersection_beats_the_tallest_silhouette(self):
        # In the same range band a lower ridge can occlude a far taller office.
        barrier = np.array([[100.,-30.,-30.],[100.,-30.,30.],[100.,30.,0.]])
        peak = barrier*2
        peak[2,1] = 108.
        hit,depth = rays(np.array([peak,barrier,peak*3,peak*8,barrier*.2]),128,80)
        self.assertEqual(list(hit[:,40,0]),[1,2,3])
        self.assertTrue(np.all(np.diff(depth[:,40,0])>0))
        self.assertEqual(hit[0,70,0],0)
        self.assertFalse(np.any(hit==4))

    def test_radial_edges_and_a_plane_across_the_origin(self):
        # Do not lose a terrain face whose footprint encloses the observer.
        triangle = np.array([[-650.,-30.,-800.],[700.,-30.,-800.],[0.,-30.,760.]])
        radial = np.array([[100.,-35.,0.],[100.,44.,0.],[170.,2.,0.]])
        hit,depth = rays(np.array([triangle,radial]),128,80)
        self.assertTrue(np.all(hit[0,18,:]==0))
        self.assertTrue(np.all(np.isfinite(depth[0,18,:])))
        self.assertFalse(np.any(hit[:,40:]>=0))

    def test_each_window_uses_two_triangles_and_unit_coordinates(self):
        for material in (29,32):
            mesh = Mesh()
            inset_frame(mesh,np.array([0.,2.]),np.array([1.,0.]),1.5,3.,1.,[.2,.3,.4],material)
            faces = mesh.arrays()
            self.assertEqual(faces["i"].shape,(2,3))
            np.testing.assert_allclose(faces["uv"],(faces["p"][:,:2]+[.75,-3.])/[1.5,1.])
            self.assertTrue(np.all(faces["c"][:,3]==material))


def inspect(frontage,probe):
    raw = np.fromfile(frontage,dtype="u1").reshape(256,512,4)
    means = []
    for i in range(8):
        y,x = (i//4)*128,(i%4)*128
        mask = raw[y:y+128,x:x+128]
        # Offline filtering needs exactly periodic boundaries on every channel.
        np.testing.assert_equal(mask[:32],mask[96:])
        np.testing.assert_equal(mask[:,:32],mask[:,96:])
        mean = mask[16:112,16:112].mean((0,1))/255.
        assert .025<mean[1]<.95 and 0.<mean[3]<=.9
        means.append(mean.round(4).tolist())
    assert len(set(map(tuple,means)))==8
    print("Wall, glass, trim and room means",means)
    layers = np.fromfile(probe,dtype="u1").reshape(3,HEIGHT,WIDTH,4)
    assert layers.nbytes<=1024**2
    assert np.all(layers[:,:,:,:3]<=layers[:,:,:,3:])
    for panel in layers:
        # Coverage is multisampled. Empty sky contributes no reflected light.
        assert np.all(np.ptp(panel,axis=(0,1))>15)
        assert 0<np.mean(panel[:,:,3])/255.<.95
    print("Layered skyline",layers.shape,"raw bytes",layers.nbytes)


if __name__=="__main__":
    if sys.argv[1:2]==["--fields"]:
        inspect(*(Path(s) for s in sys.argv[2:4]))
        del sys.argv[1:4]
    unittest.main()
