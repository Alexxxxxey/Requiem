"""Build a Requiem-only centred Fire/Shock bolt VFX from vanilla Morrowind.bsa.

The stock Destruction bolt emits particles sideways. That works for an engine
projectile which owns/rotates the effect, but looks like a veering projectile
when Requiem repositions a world VFX each frame. Keep its size and textures;
only pin particle motion and both emitters to the model origin.
"""

import hashlib
import struct
import sys
from pathlib import Path


SOURCE_SHA256 = "479579ea8936a8ddf7f8cfd950a2f5a9edc62c159a3817ae9983b1ba07b54ef0"
MODEL = "meshes/requiem/elemental_bolt_straight.nif"


def marker_offsets(data, name):
    marker = struct.pack("<I", len(name)) + name.encode()
    start = 0
    while (offset := data.find(marker, start)) >= 0:
        yield offset + len(marker)
        start = offset + len(marker)


def build(source):
    assert hashlib.sha256(source).hexdigest() == SOURCE_SHA256, "Expected vanilla magic_target_dst.nif"
    data = bytearray(source)
    controllers = list(marker_offsets(source, "NiParticleSystemController"))
    assert len(controllers) == 2
    for marker, expected_count in zip(controllers, (12, 112)):
        # NiTimeController header is 26 bytes in this exact NIF. First six
        # floats are speed and angular variations. Initial particles follow
        # the count/valid-count pair 111 bytes after those fields.
        base = marker + 26
        count, valid = struct.unpack_from("<HH", source, base + 111)
        assert count == expected_count and 0 < valid <= count
        assert struct.unpack_from("<f", source, base)[0] > 0
        struct.pack_into("<6f", data, base, *([0.0] * 6))
        for index in range(count):
            velocity = base + 115 + index * 40
            struct.pack_into("<3f", data, velocity, 0.0, 0.0, 0.0)

    for name in ("tail Emitter", "body Emitter", "tail", "body"):
        nodes = list(marker_offsets(source, name))
        assert len(nodes) == 1
        translation = nodes[0] + 4 + 4 + 2  # extra-data, controller, flags
        assert any(abs(v) > 0.01 for v in struct.unpack_from("<3f", source, translation))
        struct.pack_into("<3f", data, translation, 0.0, 0.0, 0.0)
    return bytes(data)


if __name__ == "__main__":
    output = Path(__file__).resolve().parents[1] / MODEL
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(build(Path(sys.argv[1]).read_bytes()))
    print("Wrote", output)
