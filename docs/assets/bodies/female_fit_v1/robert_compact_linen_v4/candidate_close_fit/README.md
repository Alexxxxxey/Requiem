# Rejected close-fit candidate — V4

NOT INSTALLED. This first full-coverage lower candidate retained the body’s
smooth rest normals as its offset directions. Its shell is closed and has
no source-relative outer-face flips at60Hz, but that does **not** establish
skin occlusion. The actual prone entry65 render exposed742 skin pixels in
three inner-leg components (main628pixels). Native-culling material-ID review
and geometric camera rays identify Groin0 faces259,260,35,36 and neighbours,
not the omitted opposite source flap384/816 or an alpha problem.

At face259 the outer cloth is positive~0.015 from the body at rest but lies
−0.00231 behind its posed source face;260 reaches−0.00758. LBS transforms a
rest normal differently from the geometric normal of a triangle spanning a
weight gradient. A shallow depth error can expose a large skin triangle.
Increasing this same scalar offset can worsen it. Do not label this candidate
visually acceptable or count closed-shell/orientation checks as contact PASS.

Saved profile/garments/native Imperial NIF preserve this rejected state.
The frozen Robert body, rig and textures were not changed. The next candidate
must correct own-cloth fit/binding and pass explicit interior-facet occlusion
plus visual review at this pose before installation.
