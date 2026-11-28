"""Plan and window stations of the Balmora guild's street bay (game units)."""
import math

OUTER_RADIUS = 175
OUTER_DEPTH = 116
WINDOW_ANGLE = 41
# The exterior ellipse begins 22 units behind the ordinary street wall.
SETBACK = 22
INNER_RADIUS = OUTER_RADIUS - 10
INNER_DEPTH = OUTER_DEPTH - 8
ROOM_CENTER = 151
STREET_TILE_Y = -512
BAY_TILES = {
    'rqcity_mages_bay_side': ('in_hlaalu_room_side', 0, 180),
    'rqcity_mages_bay_corner': ('in_hlaalu_room_corner', 256, 270),
}
BAY_MESHES = {name:rf'rqcity\{name}.nif' for name in BAY_TILES}


def projection(x):
    u = (x - ROOM_CENTER) / INNER_RADIUS
    return max(0.0, INNER_DEPTH * math.sqrt(max(0.0, 1-u*u)) - SETBACK)


def window_pose(angle, z):
    a = math.radians(angle)
    x = ROOM_CENTER + INNER_RADIUS * math.sin(a)
    direction = math.atan2(INNER_DEPTH * math.sin(a), INNER_RADIUS * math.cos(a))
    # Mount the back of the stock window inside the plaster. Its visible face
    # points into the room, with clockwise TES3 placement angles.
    return ('ex_hlaalu_win_01', x, STREET_TILE_Y-118-projection(x)+9, z,
            180-math.degrees(direction))
