from pathlib import Path
from build_requiem_cities_lucky_hall import model
from build_requiem_cities_lucky_exterior import model as exterior
r=Path('/private/tmp/lucky-followup-20261117');source=r/'source';dest=r/'stage/meshes/rqcity';dest.mkdir(parents=True,exist_ok=True)
(dest/'balmora_lucky_hall_study.nif').write_bytes(model(source));(dest/'balmora_lucky_guest_wing.nif').write_bytes(exterior(source,source/'tr_ex_hla_chimney_01.nif'));print('Rebuilt straight flue and aligned roof outlet')
