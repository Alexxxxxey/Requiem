"""Build the particle-only Shield variant from vanilla meshes/e/magic_hit_s.nif.

Extract the source from the user's Morrowind.bsa with OpenMW bsatool first.
Usage: python3 tools/build_mage_armor_vfx.py /path/to/magic_hit_s.nif
Only the shell's NiAVObject hidden flag changes; particle blocks stay intact.
"""
import hashlib
from pathlib import Path
import struct
import sys

SOURCE_SHA256 = 'fdda8ebf83f4e63a7f1b5cd3990bf75099860f55b282d69ca661ce5f7dd3ca37'


def main():
    source = Path(sys.argv[1]).read_bytes()
    if hashlib.sha256(source).hexdigest() != SOURCE_SHA256:
        raise ValueError('Expected the original Morrowind magic_hit_s.nif')
    # NIF 4.0.0.2: type string, name string, extra-data/controller refs, flags.
    marker = struct.pack('<I', 10) + b'NiTriShape'
    marker += struct.pack('<I', 15) + b'Tri GeoSphere01'
    if source.count(marker) != 1:
        raise ValueError('Expected exactly one Shield shell')
    flags_offset = source.index(marker) + len(marker) + 8
    flags = struct.unpack_from('<H', source, flags_offset)[0]
    if flags != 2:
        raise ValueError('Unexpected shell flags')
    result = bytearray(source)
    struct.pack_into('<H', result, flags_offset, flags | 1)
    output = Path(__file__).resolve().parents[1] / 'meshes/requiem/mage_armor_particles.nif'
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(result)
    print(f'Wrote {output}; shell hidden, particle blocks unchanged')


if __name__ == '__main__':
    main()
