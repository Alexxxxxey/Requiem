#!/usr/bin/env python3
"""Check packaged powder image references and exact original NIF geometry."""
import hashlib
from pathlib import Path
import re
import shutil
import struct
import subprocess

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
KEYS = (
    "diamond", "ruby", "emerald", "pearl", "amethyst", "blackpearl",
    "onyx", "moonstone", "jade", "garnet", "sapphire", "topaz",
)
SOURCE_SHA256 = "37905247f3864f8c2724bd08822ff780d73db2338b6efa115575e95ce6f26d12"
ORIGINAL_TEXTURE = b"textures\\tx_skyrim_flour.dds"


def image_check(path, transparent, minimum):
    with Image.open(path) as image:
        assert image.format == "PNG", path
        width, height = image.size
        assert width == height and width >= minimum and width & (width - 1) == 0, path
        rgba = image.convert("RGBA")
        alpha = rgba.getchannel("A")
        low, high = alpha.getextrema()
        if transparent:
            assert low == 0 and high > 0, f"inventory icon lost transparency/content: {path}"
            assert alpha.getbbox() is not None, f"empty icon: {path}"
        else:
            assert low == high == 255, f"opaque mesh texture acquired transparent holes: {path}"
        assert len(set(rgba.convert("RGB").getdata())) > 4, f"powder shading lost: {path}"
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    catalog = (ROOT / "scripts/Requiem/gem_powder_catalog.lua").read_text()
    actual = re.findall(r"key = '([^']+)', inputId", catalog)
    assert actual == list(KEYS), "visual oracle no longer matches the approved 12 powders"
    for folder, suffix in (("textures", "png"), ("icons", "png"), ("meshes", "nif")):
        packaged = {p.stem for p in (ROOT / folder / "Requiem").glob(f"gem_powder_*.{suffix}")}
        assert packaged == {f"gem_powder_{key}" for key in KEYS}, f"unexpected powder assets in {folder}"
    texture_hashes, icon_hashes, models = set(), set(), []
    for key in KEYS:
        icon = ROOT / f"icons/Requiem/gem_powder_{key}.png"
        texture = ROOT / f"textures/Requiem/gem_powder_{key}.png"
        icon_hashes.add(image_check(icon, transparent=True, minimum=32))
        texture_hashes.add(image_check(texture, transparent=False, minimum=64))
        model = ROOT / f"meshes/Requiem/gem_powder_{key}.nif"
        data = model.read_bytes()
        assert data.startswith(b"NetImmerse File Format, Version 4.0.0.2\n"), model
        reference = f"textures\\Requiem\\gem_powder_{key}.png".encode("ascii")
        assert data.count(reference) == 1 and ORIGINAL_TEXTURE not in data, model
        offset = data.index(reference)
        assert struct.unpack_from("<I", data, offset - 4)[0] == len(reference), model
        restored = data[:offset - 4] + struct.pack("<I", len(ORIGINAL_TEXTURE)) + ORIGINAL_TEXTURE + data[offset + len(reference):]
        assert hashlib.sha256(restored).hexdigest() == SOURCE_SHA256, f"geometry/material changed: {model}"
        assert reference.decode().replace("\\", "/") == texture.relative_to(ROOT).as_posix()
        models.append(model)
    assert len(icon_hashes) == len(KEYS), "some gemstone icons are identical"
    assert len(texture_hashes) == len(KEYS), "some gemstone textures are identical"
    for key in KEYS:
        opacities = []
        for quality in ("regular", "flawless"):
            stem = f"{key}_{quality}"
            icon = ROOT / f"icons/Requiem/gems/{stem}.png"
            image_check(icon, transparent=True, minimum=32)
            texture = ROOT / f"textures/Requiem/gems/{stem}.png"
            with Image.open(texture) as image:
                assert image.format == "PNG"
                image.verify()
            model = ROOT / f"meshes/Requiem/gems/{stem}.nif"
            reference = str(texture.relative_to(ROOT)).replace("/", chr(92)).encode("ascii")
            data = model.read_bytes()
            assert reference in data, model
            material = data.index(b"NiMaterialProperty") + len(b"NiMaterialProperty")
            name_len, = struct.unpack_from("<I", data, material)
            alpha, = struct.unpack_from("<f", data, material + 4 + name_len + 8 + 2 + 13*4)
            assert 0 < alpha <= 1, model
            opacities.append(alpha)
            if alpha < 1:
                prop = data.index(b"NiAlphaProperty") + len(b"NiAlphaProperty")
                assert struct.unpack_from("<IiiHB", data, prop) == (0, -1, -1, 237, 0), model
            else:
                assert b"NiAlphaProperty" not in data, model
            models.append(model)
        if key in {"pearl", "blackpearl", "jade", "onyx"}:
            assert opacities == [1, 1], key
        else:
            assert .65 < opacities[1] < opacities[0] < 1, key
    native = shutil.which("niftest") or "/Applications/OpenMW.app/Contents/MacOS/niftest"
    assert Path(native).is_file(), "OpenMW niftest is required for this visual regression"
    subprocess.run([native, "--quiet", *(str(path) for path in models)], check=True)
    license_text = (ROOT / "THIRD_PARTY_LICENSES/GemPowderVisuals.txt").read_text()
    assert "Tamriel_Data" in license_text and SOURCE_SHA256 in license_text
    print("PASS: 12 distinct transparent icons + 12 opaque shaded textures; 12 exact texture-path-only model clones; 24 loose gemstone models/icons/textures validated; native OpenMW NIF validation and TD provenance")


if __name__ == "__main__":
    main()
