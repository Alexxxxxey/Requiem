#!/usr/bin/env python3
"""Check the opt-in UI boundary and package paths without launching OpenMW."""
from contextlib import contextmanager
import json
from pathlib import Path
import re
import struct
import tempfile

import package_test


ROOT = Path(__file__).resolve().parents[1]
OPTIONAL = Path("optional/requiem_ui")
REQUIRE = re.compile(r"\brequire\s*(?:\(\s*)?['\"]([^'\"]+)['\"]")
YAML_KEY = re.compile(r"^([A-Za-z][A-Za-z0-9_]*):", re.MULTILINE)


def require_failure(fn, message):
    try:
        fn()
    except ValueError as error:
        assert message in str(error), str(error)
    else:
        raise AssertionError(f"Invalid package accepted; expected {message}")


@contextmanager
def package_fixture():
    previous = package_test.ROOT
    with tempfile.TemporaryDirectory(prefix="requiem-ui-package-") as folder:
        base = Path(folder).resolve()
        files = {
            "Requiem.omwscripts": "PLAYER: scripts/Requiem/core.lua\n",
            "scripts/Requiem/core.lua": "return {}\n",
            "optional/requiem_ui/RequiemUI.omwscripts": "PLAYER: scripts/RequiemUI/ui.lua\n",
            "optional/requiem_ui/scripts/RequiemUI/ui.lua": "return {}\n",
        }
        config = {
            "directories": ["scripts", "optional"],
            "files": ["Requiem.omwscripts"],
            "exclude_components": ["__pycache__"],
            "exclude_suffixes": [".pyc"],
            "script_data_roots": [
                {"directory": "", "registration": "Requiem.omwscripts"},
                {"directory": "optional/requiem_ui", "registration": "RequiemUI.omwscripts"},
            ],
        }
        for name, value in files.items():
            path = base / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(value)
        (base / "tools").mkdir()
        (base / "tools/package_manifest.json").write_text(json.dumps(config))
        package_test.ROOT = base
        try:
            yield base, config
        finally:
            package_test.ROOT = previous


def test_package_roots():
    with package_fixture() as (base, config):
        names = package_test.collect_files()
        assert package_test.check_registration(names) == 2
        assert "optional/requiem_ui/scripts/RequiemUI/ui.lua" in names
        assert "scripts/RequiemUI/ui.lua" not in names, "Optional files were flattened into core"
        require_failure(lambda: package_test.check_registration(
            [name for name in names if name != "optional/requiem_ui/scripts/RequiemUI/ui.lua"]
            + ["scripts/RequiemUI/ui.lua"]),
            "Registered script missing from package: optional/requiem_ui/scripts/RequiemUI/ui.lua")
        require_failure(lambda: package_test.check_registration(
            [name for name in names if name != "optional/requiem_ui/RequiemUI.omwscripts"]),
            "Registration file missing from package")

        companion = base / "optional/requiem_ui/RequiemUI.omwscripts"
        companion.write_text("PLAYER: scripts/Requiem/core.lua\n")
        require_failure(lambda: package_test.check_registration(names), "Duplicate omwscripts path")
        for path in ("../scripts/escape.lua", "/tmp/escape.lua", "scripts/../escape.lua",
                     "scripts\\escape.lua", "C:/escape.lua"):
            companion.write_text(f"PLAYER: {path}\n")
            require_failure(lambda: package_test.check_registration(names), "Invalid registered VFS path")

        # A legacy manifest still checks its original root registration only.
        config.pop("script_data_roots")
        (base / "tools/package_manifest.json").write_text(json.dumps(config))
        assert package_test.check_registration(names) == 1
        config["directories"].append("../outside")
        (base / "tools/package_manifest.json").write_text(json.dumps(config))
        require_failure(package_test.collect_files, "Invalid package input")

    with package_fixture() as (base, _):
        (base / "scripts/Requiem/linked.lua").symlink_to(base / "scripts/Requiem/core.lua")
        require_failure(package_test.collect_files, "Symlink is not a package input")


def test_checkout_boundary():
    names = package_test.collect_files()
    count = package_test.check_registration(names)
    assert count > 3
    config = json.loads((ROOT / "tools/package_manifest.json").read_text())
    assert {entry["directory"] for entry in config["script_data_roots"]} == {
        "", OPTIONAL.as_posix(), "optional/requiem_hud", "optional/requiem_suns_dusk"}
    assert "optional" in config["directories"]

    # Optional Lua is physically outside the core data root's scripts namespace.
    core_files = sorted((ROOT / "scripts/Requiem").rglob("*.lua"))
    forbidden = (
        "scripts.RequiemHUD", "scripts.RequiemUI", "scripts.Requiem.favorites_", "favoritesActionKey",
        "favoritesBindingSettingKey", "MorrowindRequiem_FavoritesAction",
        "MorrowindRequiem_FavoritesBinding", "RequiemUI_FavoritesAction",
    )
    for path in core_files:
        source = path.read_text()
        for value in forbidden:
            assert value not in source, f"Core references optional UI: {path.relative_to(ROOT)}: {value}"
    core_registration = (ROOT / "Requiem.omwscripts").read_text()
    assert "favorites_" not in core_registration and "RequiemUI" not in core_registration
    for language in ("ru", "en"):
        keys = YAML_KEY.findall((ROOT / f"l10n/Requiem/{language}.yaml").read_text())
        assert not any(key.startswith(("Favorites", "SettingsFavorites")) for key in keys)

    data = ROOT / OPTIONAL
    manifest = (data / "RequiemUI.omwscripts").read_text()
    registrations = []
    for line in manifest.splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        context, _, path = line.partition(":")
        assert context.strip() in {"MENU", "PLAYER"}, "Convenience UI added a gameplay/global owner"
        registrations.append(path.strip())
    assert set(registrations) == {
        "scripts/RequiemUI/settings_menu.lua",
        "scripts/RequiemUI/favorites_player.lua",
        "scripts/RequiemUI/navigation_player.lua",
    }
    assert len(registrations) == len(set(registrations)) == 3

    own_modules = set()
    core_helpers = set()
    used_favorites_keys = set()
    native_quickkeys_owners = []
    for path in (data / "scripts/RequiemUI").rglob("*.lua"):
        own_modules.add(path.relative_to(data).as_posix())
        source = path.read_text()
        for obsolete in ("favoritesActionKey", "favoritesBindingSettingKey",
                         "RequiemUI_FavoritesAction", "RequiemUI_FavoritesBinding"):
            assert obsolete not in source, f"Companion retained a second Favorites opener: {path.name}: {obsolete}"
        if re.search(r"\bregisterWindow\s*\(\s*I\.UI\.WINDOW\.QuickKeys\b", source):
            native_quickkeys_owners.append(path.name)
        assert not re.search(r"\bl10n\s*\(\s*['\"]Requiem['\"]", source), (
            f"Companion still uses the core localization domain: {path.name}")
        used_favorites_keys.update(re.findall(r"['\"]((?:SettingsFavorites|Favorites)[A-Za-z0-9_]+)['\"]", source))
        for module in REQUIRE.findall(source):
            if module.startswith("openmw."):
                continue
            assert module.startswith(("scripts.RequiemUI.", "scripts.Requiem.")), (
                f"Unexpected dependency implementation import: {module}")
            vfs = Path(*module.split(".")).with_suffix(".lua")
            winning = data / vfs
            if not winning.is_file():
                winning = ROOT / vfs
                if module.startswith("scripts.Requiem."):
                    core_helpers.add(module)
            assert winning.is_file(), f"Unresolved overlay import: {module} ({path.name})"
            assert vfs.as_posix() in names or (OPTIONAL / vfs).as_posix() in names
    assert own_modules == {
        f"scripts/RequiemUI/{name}.lua" for name in (
            "common", "settings_menu", "favorites_player", "favorites_catalog", "favorites_menu",
            "favorites_bindings", "navigation_player", "navigation_menu", "menu_closer")
    }
    assert {"scripts.Requiem.perk_text_layout", "scripts.Requiem.item_picker_ui"} <= core_helpers
    catalog_source = (data / "scripts/RequiemUI/favorites_catalog.lua").read_text()
    assert "I.RequiemEquipmentCompatibility" in catalog_source and "Actor.setEquipment" not in catalog_source, (
        "Favorites must request unequip from the existing equipment owner")
    assert not (ROOT / "scripts/RequiemUI").exists()
    assert not list((ROOT / "scripts/Requiem").glob("favorites_*.lua"))
    assert native_quickkeys_owners == ["favorites_player.lua"], (
        "Native QuickKeys replacement must belong to exactly one optional PLAYER host")
    assert not any(re.search(r"\bregisterWindow\s*\([^\n]*\.QuickKeys\b", path.read_text())
                   for path in core_files), "Core must leave the native QuickKeys window unchanged"

    backdrop = "textures/RequiemUI/navigation_cross.png"
    assert (OPTIONAL / backdrop).as_posix() in names, "Navigation backdrop missing from optional package"
    image = (data / backdrop).read_bytes()
    assert image[:8] == b"\x89PNG\r\n\x1a\n" and image[12:16] == b"IHDR"
    assert struct.unpack(">IIBB", image[16:26]) == (512, 512, 8, 6), "Backdrop must retain RGBA transparency"

    localized = []
    for language in ("ru", "en"):
        keys = YAML_KEY.findall((data / f"l10n/RequiemUI/{language}.yaml").read_text())
        assert len(keys) == len(set(keys)), f"Duplicate {language} companion locale keys"
        localized.append(set(keys))
    assert localized[0] == localized[1], "Companion RU/EN keys differ"
    assert {"FavoritesTitle", "FavoritesNoBinding"} <= localized[0]
    assert localized[0].isdisjoint({"FavoritesCapturePrompt", "FavoritesAssign", "FavoritesDuplicateKey"})
    assert not any(key.startswith("SettingsFavorites") for key in localized[0]), (
        "Companion still advertises the removed custom Favorites opener")
    close_modes = re.findall(r"\bid='([A-Za-z]+)'", (data / "scripts/RequiemUI/common.lua").read_text())
    assert len(close_modes) == 19
    assert {"CloseMode" + mode for mode in close_modes} <= localized[0]
    assert {"SettingsCloseActionName", "SettingsCloseActionDescription", "SettingsCloseName",
            "SettingsCloseDescription", "SettingsCloseKeyName", "SettingsCloseKeyDescription",
            "SettingsCloseModesName", "SettingsCloseModesDescription"} <= localized[0]
    assert used_favorites_keys <= localized[0], (
        f"Missing companion labels: {sorted(used_favorites_keys - localized[0])}")
    print(f"PASS: core-only UI exclusion, opt-in overlay/imports, RU/EN parity; {count} registrations")


if __name__ == "__main__":
    test_package_roots()
    test_checkout_boundary()
