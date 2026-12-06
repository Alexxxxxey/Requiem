"""Build the invisible, collisionless attachment point for inventory inspection."""
from pathlib import Path
from struct import pack

from build_light_wisp import block, node, object_data, refs, string


def build():
    # Keep a named transform in the optimized scene graph with a stationary
    # keyframe controller. The selected ground mesh is attached here at runtime.
    socket = object_data("InspectionSocket")
    controller_offset = len(string("InspectionSocket")) + 4
    socket = socket[:controller_offset] + pack("<i", 3) + socket[controller_offset + 4:]
    records = [
        node("NiBSAnimationNode", "Inventory Inspection", (1, 2)),
        block("NiNode", socket + refs(()) + refs(())),
        node("RootCollisionNode", "Collision"),
        block("NiKeyframeController", pack("<iHffffii", -1, 12, 1, 0, 0, 1, 1, 4)),
        block("NiKeyframeData", pack("<IIIIffff", 0, 0, 2, 1, 0, 1, 1, 1)),
    ]
    header = b"NetImmerse File Format, Version 4.0.0.2\n" + pack("<II", 0x04000002, len(records))
    return header + b"".join(records) + refs((0,))


if __name__ == "__main__":
    path = Path(__file__).resolve().parents[1] / "meshes/Requiem/ui/inspection_anchor.nif"
    path.write_bytes(build())
