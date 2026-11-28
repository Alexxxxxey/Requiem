"""Build Requiem's emissive wisp as a Morrowind 4.0.0.2 NIF."""
import math
from pathlib import Path
from struct import pack


def string(value):
    raw = value.encode("ascii")
    return pack("<I", len(raw)) + raw


def block(kind, payload):
    return string(kind) + payload


def named(name):
    return string(name) + pack("<ii", -1, -1)  # no extra data or controller


def refs(indices):
    return pack("<I", len(indices)) + b"".join(pack("<i", i) for i in indices)


def object_data(name, properties=()):
    identity = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    transform = pack("<H16f", 0xC, 0, 0, 0, *identity, 1, 0, 0, 0)
    return named(name) + transform + refs(properties) + pack("<I", 0)


def node(kind, name, children=()):
    return block(kind, object_data(name) + refs(children) + refs(()))


def glow_geometry():
    # A billboard rotates in view space, so its plane is XY.
    vertices = [(-10, -10, 0), (10, -10, 0), (10, 10, 0), (-10, 10, 0)]
    data = pack("<HI", 4, 1) + b"".join(pack("<3f", *v) for v in vertices)
    data += pack("<I", 1) + pack("<3f", 0, 0, 1) * 4
    data += pack("<4fIHI", 0, 0, 0, math.sqrt(200), 0, 1, 1)
    data += pack("<8f", 0, 1, 1, 1, 1, 0, 0, 0)
    return data + pack("<HI6HH", 2, 6, 0, 1, 2, 0, 2, 3, 0)


def glow_texture():
    # Uncompressed BGRA DDS. Sample the same continuous profile for every mip.
    size = 128
    levels = size.bit_length()
    header = [124, 0x2100F, size, size, size * 4, 0, levels, *([0] * 11),
              32, 0x41, 0, 32, 0xff0000, 0xff00, 0xff, 0xff000000,
              0x401008, 0, 0, 0, 0]
    pixels = bytearray()
    for level in range(levels):
        width = size >> level
        for y in range(width):
            for x in range(width):
                dx, up = 2 * (x + 0.5) / width - 1, 1 - 2 * (y + 0.5) / width
                # The white centre tapers upward. A separate broader falloff
                # gives a soft pearl halo even when the wisp is far away.
                core = math.exp(-((dx / 0.14) ** 2 + (up / (0.24 if up > 0 else 0.16)) ** 2))
                halo = math.exp(-7 * (dx * dx + up * up))
                alpha = min(1, core * 1.8 + halo * 0.43)
                if math.hypot(dx, up) >= 1:
                    alpha = 0
                pixels.extend((255, round(239 + 16 * core), round(227 + 28 * core), round(255 * alpha)))
    return b"DDS " + pack("<31I", *header) + pixels


def build():
    # An explicit collision tree with no geometry keeps the wisp out of
    # targeting, movement, and third-person camera rays.
    records = [
        node("NiNode", "Light Wisp", (1, 2)),
        node("NiBillboardNode", "Glow", (4,)),
        node("RootCollisionNode", "Collision", (3,)),
        node("NiNode", "Empty"),
        block("NiTriShape", object_data("Flame", (6, 7, 8, 9)) + pack("<ii", 5, -1)),
        block("NiTriShapeData", glow_geometry()),
        block("NiMaterialProperty", named("Glow") + pack("<H14f", 0, *([0] * 9), 1, 1, 1, 0, 1)),
        block("NiTexturingProperty", named("") + pack("<HIIIiIII6x", 0, 2, 7, 1, 10, 0, 2, 0)
              + pack("<6I", *([0] * 6))),
        block("NiAlphaProperty", named("") + pack("<HB", 13, 0)),  # SRC_ALPHA + ONE
        block("NiZBufferProperty", named("") + pack("<H", 13)),  # LEQUAL, no depth writes
        block("NiSourceTexture", named("") + pack("<B", 1) + string("textures/requiem/light_wisp.dds")
              + pack("<IIIB", 6, 2, 3, 1)),
    ]
    header = b"NetImmerse File Format, Version 4.0.0.2\n" + pack("<II", 0x04000002, len(records))
    return header + b"".join(records) + refs((0,))


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    (root / "meshes/Requiem/light_wisp.nif").write_bytes(build())
    (root / "textures/Requiem/light_wisp.dds").write_bytes(glow_texture())
