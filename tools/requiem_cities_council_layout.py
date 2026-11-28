"""Historical six-bay Council Club study (superseded 2026-11-15).

Only the withdrawn isolated study uses this layout now. The live builder uses
requiem_cities_council_club to preserve the original room/stair assembly.
Coordinates here remain the historical street0 / cellar-512 proposal.
"""
from requiem_cities_tables import COUNTER_CAP as CAP
TABLE04='rqcity_dining_table_04'
TABLE02='rqcity_dining_table_02'
CELLAR_LEVEL=-2
CELLAR_FLOOR=-512
STORE_BOUNDS=(256,-256,512,0)

def architecture():
    # One native grid, shared by both floors. No scaled or shortened flight.
    yield 'stair', ('in_hlaalu_hall_stairsl', 128, 384, -5, 270)
    # Native upper/lower ports meet at Y=256, on the intermediate -256 level.
    # The second whole flight remains under the old low/unused A1 bay.
    yield 'stair_lower', ('in_hlaalu_hall_stairsl', 128, 128, -261, 180)
    for x, y, name, yaw in ((384, 384, 'side', 0), (640, 384, 'corner', 180),
                           (384, 128, 'side', 180), (640, 128, 'door1', 180)):
        yield 'architecture0', ('in_hlaalu_room_'+name, x, y, 123, yaw)
    for z, group in ((123, 'architecture0'), (-133, 'architecture-1')):
        yield group, ('in_hlaalu_wall', 128, 512, z, 90)
    # Close the exposed west port at both ends of the lower flight.
    for z, group in ((-133, 'architecture-1'), (-389, 'architecture-2')):
        yield group, ('in_hlaalu_wall', 0, 128, z, 0)
    # A1 upstairs is solid low volume under the exterior roof stair, not a room.
    yield 'architecture0', ('in_hlaalu_wall', 256, 128, 123, 0)
    for y in (0, 256):
        yield 'architecture0', ('in_hlaalu_room_post', 256, y, 123, 0)
    yield 'architecture0', ('in_hlaalu_doorjamb_load', 640, 0, 123, 90)
    for x in (0, 128, 256):
        yield 'architecture0', ('in_hlaalu_room_post', x, 512, 123, 0)
    # Original 3x2 cellar core: A1 is the lower flight; B1 opens to the
    # SINGLE extra stock bay B0. No complete third row is added.
    for x, y, name, yaw in ((128, 384, 'corner', 90), (384, 384, 'side', 0),
                           (640, 384, 'corner', 180), (384, 128, 'center', 0),
                           (640, 128, 'corner', 270), (384, -128, 'corner', 0)):
        yield 'architecture-2', ('in_hlaalu_room_'+name, x, y, -389, yaw)
    yield 'architecture-2', ('in_hlaalu_wall', 512, -128, -389, 0)
    yield 'architecture-2', ('in_hlaalu_doorjamb', 384, 0, -389, 270)
    for x, y in ((0, 0), (0, 256), (256, 0), (512, 0), (256, -256), (512, -256)):
        yield 'architecture-2', ('in_hlaalu_room_post', x, y, -389, 0)
    for x, y in ((0, 0),):
        yield 'architecture-1', ('in_hlaalu_room_post', x, y, -133, 0)
    # Opens north into the broad hall, with a full-size leaf and standing space.
    yield 'door', ('in_hlaalu_door', 448, 0, -389, 270)
    yield 'exit', ('in_hlaalu_loaddoor_01', 640, 0, 123, 90)
    # The intermediate landing is not a furnished storey. Native L flights
    # expose side ports there too: close BOTH east ports, not just the west
    # and north ones. A collision centreline alone cannot detect this void.
    for y in (128, 384):
        yield 'architecture-1', ('in_hlaalu_wall', 256, y, -133, 0)
    # Native wall/room/stair corner profiles terminate around these posts.
    # Omitting a post leaves visible open wedges at the floor and timber ends.
    for x, y in ((256, 0), (0, 256), (256, 256), (0, 512), (256, 512)):
        yield 'architecture-1', ('in_hlaalu_room_post', x, y, -133, 0)
    yield 'architecture-2', ('in_hlaalu_room_post', 256, 256, -389, 0)


def props():
    yield 'upper', (TABLE04, 640, 300, 0, 0)
    yield 'upper', (TABLE02, 388, 128, 0, 0)
    for x, y, yaw in ((585, 166, 180), (695, 166, 180),
                      (585, 434, 0), (695, 434, 0), (514, 128, 90)):
        yield 'upper', ('furn_de_p_chair_01', x, y, 0, yaw)
    # Main bar now belongs to the cellar, facing its broad central aisle.
    for x in (320, 384, 448):
        yield 'lower', ('furn_de_bar_01', x, 352, CELLAR_FLOOR, 0)
    for x, yaw in ((288, 180), (480, 0)):
        yield 'lower', (CAP, x, 352, CELLAR_FLOOR, yaw)
    yield 'lower', (TABLE04, 640, 220, CELLAR_FLOOR, 0)
    for x, y, yaw in ((585, 86, 180), (695, 86, 180), (585, 354, 0), (695, 354, 0)):
        yield 'lower', ('furn_de_p_chair_01', x, y, CELLAR_FLOOR, yaw)
    # Study stock is generic. Do not duplicate the live quest crate/owner's loot.
    yield 'lower', ('crate_01_empty', 336, -176, CELLAR_FLOOR, 0)
    yield 'lower', ('com_chest_02_empty', 384, -80, CELLAR_FLOOR, 0)
    yield 'lower', ('barrel_01_empty', 432, -176, CELLAR_FLOOR, 0)

