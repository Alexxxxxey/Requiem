"""Centre the vanilla Icy Shard mesh around its actual crystal core.

This creates a Requiem-owned copy; the vanilla BSA and other mods stay read-only.
"""

import hashlib
import struct
import sys
from pathlib import Path


SOURCE_SHA256 = "0635992e0930d965ca2ba7345d9cdf9ab87f99a08891e3d571402f070656f2be"
MODEL = "meshes/requiem/elemental_bolt_frost_centered.nif"


def node_translation(data, name):
    marker = struct.pack("<I", len(name)) + name.encode()
    offset = data.find(marker)
    assert offset >= 0 and data.find(marker, offset + len(marker)) < 0, name
    return offset + len(marker) + 4 + 4 + 2  # extra-data, controller, flags


def build(source):
    assert hashlib.sha256(source).hexdigest() == SOURCE_SHA256, "Expected vanilla magic_target_frost.nif"
    data = bytearray(source)
    root = node_translation(source, "magic_target_frost.NIF")
    core = node_translation(source, "GeoSphere01")
    assert struct.unpack_from("<3f", source, root) == (0.0, 0.0, 0.0)
    centre = struct.unpack_from("<3f", source, core)
    assert 0.1 < centre[2] < 5.0
    struct.pack_into("<3f", data, root, *(-axis for axis in centre))
    return bytes(data)


if __name__ == "__main__":
    output = Path(__file__).resolve().parents[1] / MODEL
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(build(Path(sys.argv[1]).read_bytes()))
    print("Wrote", output)
