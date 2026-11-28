#!/usr/bin/env python3
"""Check generated overlay provenance and its exclusion from the main package."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

import build_engine_ui_companion as builder
import package_test


def main():
    root = Path(__file__).resolve().parents[1]
    source = (root / builder.SOURCE).read_text()
    overlay = (root / builder.OUTPUT).read_text()
    assert overlay == builder.generate(source)
    assert hashlib.sha256(source.encode()).hexdigest() in overlay
    assert "REQUIEM_CHARGEN_MODE_CLEANUP" not in source, "Core acquired the experimental branch"
    assert "extras/requiem_engine_ui" not in (root / "Requiem.omwscripts").read_text()
    assert (root / "Requiem.omwscripts").read_text().count(builder.REGISTRATION.as_posix()) == 1
    companion = root / builder.COMPANION
    own_modules = {"appearance_controller", "appearance_editor", "appearance_selection", "appearance_view", "presentation_config", "world_tooltips", "world_card_model", "world_selection", "location_discovery"}
    assert {path.relative_to(companion).as_posix() for path in companion.rglob("*.lua")} == {
        builder.REGISTRATION.as_posix(), *(f"scripts/RequiemEngineUI/{name}.lua" for name in own_modules)}
    assert "_requiemChargenAppearance" not in source
    assert builder.SOURCE.as_posix() not in package_test.collect_files()
    assert "native_race_menu" in (root / builder.REGISTRATION).read_text()
    keys = []
    for language in ("ru", "en"):
        locale = (companion / f"l10n/RequiemEngineUI/{language}.yaml").read_text()
        keys.append(set(re.findall(r"^([A-Za-z][A-Za-z0-9_]*):", locale, re.MULTILINE)))
    assert keys[0] == keys[1]
    assert {"AppearanceTitle", "AppearancePending", "AppearanceError", "AppearanceRetry"} <= keys[0]
    assert not list(companion.rglob("*.omwscripts")) and not list(companion.rglob("*.omwaddon"))
    manifest = json.loads((root / "tools/package_manifest.json").read_text())
    assert all(entry["directory"] != builder.COMPANION.as_posix() for entry in manifest["script_data_roots"])
    assert not any(path.startswith("extras/") for path in package_test.collect_files())
    assert overlay.count("interfaceName='RequiemRacePreview'") == 1
    assert overlay.count('RequiemActorInteractionState=function(data)') == 1
    assert "world_tooltips').actorState(data)" in overlay
    for hook in ('update()', 'save()', "load(type(data)=='table' and data.locationDiscovery)", 'release()'):
        assert "location_discovery')." + hook in overlay
    assert overlay.count("I.UI.removeMode('ChargenClass')") == 1
    # Fail explicitly when a core anchor drifts, rather than silently publishing
    # an overlay whose cleanup branch is absent or inserted at the wrong owner.
    try:
        builder.generate(source.replace("local readySent = false", "local readySent=false"))
    except ValueError:
        pass
    else:
        raise AssertionError("A changed core anchor was silently accepted")
    subprocess.run([sys.executable, str(root / "tools/build_engine_ui_companion.py"), "--check"], check=True)
    print("PASS: generated provenance, single existing PLAYER/VFS path, explicit drift rejection and main-package exclusion")


if __name__ == "__main__":
    main()
