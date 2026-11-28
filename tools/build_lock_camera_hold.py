"""Build the first-person lock camera hold for OpenMW's additional animation sources."""
import argparse
import struct
from pathlib import Path

from build_offhand_throw_animation import HEADER, block, i32, string, u32


def build():
    # The FP neck controller adds look pitch and crouch height after animation
    # sampling. Give it the vanilla FP neck's local resting translation every
    # frame, leaving rotation unkeyed so OpenMW reapplies the installed pose
    # rotation before adding pitch. Other torso, root and arm bones have no track.
    group = "requiemlockcamerahold"
    bone = "Bip01 Neck"
    neck_translation = (10.430884, -0.003935, 0.0)
    keys = struct.pack("<f", 0) + string(group + ": start") + struct.pack("<f", 1) + string(group + ": stop")
    return b"".join((
        HEADER, u32(5),
        block("NiSequenceStreamHelper", string("") + i32(1) + i32(3)),
        block("NiTextKeyExtraData", i32(2) + u32(0) + u32(2) + keys),
        block("NiStringExtraData", i32(-1) + u32(len(bone) + 4) + string(bone)),
        block("NiKeyframeController", struct.pack("<iHffffii", -1, 0x000c, 1, 0, 0, 1, -1, 4)),
        block("NiKeyframeData", u32(0) + u32(1) + u32(1) + struct.pack("<ffff", 0, *neck_translation) + u32(0)),
        u32(1), i32(0),
    ))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify the packaged animations")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1] / "Animations"
    for skeleton in ("xbase_anim.1st", "xbase_animkna.1st"):
        path = root / skeleton / "requiem_lock_camera_hold.kf"
        if args.check:
            if path.read_bytes() != build():
                raise SystemExit(f"Stale lock camera animation: {path}")
        else:
            path.write_bytes(build())
