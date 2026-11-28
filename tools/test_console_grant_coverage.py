#!/usr/bin/env python3
"""Audit shipped startup routes; behavioral console/consumer models run separately."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def source(name):
    return (ROOT / "scripts" / "Requiem" / name).read_text()


entries = {}
for line in (ROOT / "Requiem.omwscripts").read_text().splitlines():
    if not line.strip() or line.lstrip().startswith("#"):
        continue
    contexts, path = line.split(":", 1)
    path = path.strip()
    assert path not in entries, f"Duplicate active registration: {path}"
    entries[path] = set(context.strip() for context in contexts.split(","))

# A new standalone starter must undergo an explicit startup-provisioning audit.
# The retained balance starters are reports only; ordinary gameplay providers
# such as staff_test_* intentionally remain registered and usable before opt-in.
reports = {
    "armor_balance_test_starter_global.lua",
    "armor_economy_balance_test_starter_global.lua",
    "weapon_blade_balance_test_starter_global.lua",
    "weapon_construction_balance_test_starter_global.lua",
    "weapon_material_balance_test_starter_global.lua",
    "weapon_economy_balance_test_starter_global.lua",
    "weapon_unique_balance_test_starter_global.lua",
}
allowed_starters = reports | {
    "alteration_test_starter_global.lua", "alteration_test_starter_player.lua"
}
for path in entries:
    name = Path(path).name
    if "test_starter" in name or "test_bootstrap" in name:
        assert name in allowed_starters, f"Unaudited active test starter: {path}"
for name in reports:
    text = source(name)
    assert "world.createObject" not in text and ":moveInto(" not in text
    assert ":sendEvent(" not in text, f"Report starter gained gameplay writes: {name}"

required = {
    "alteration_test_starter_global.lua": "GLOBAL",
    "alteration_test_starter_player.lua": "PLAYER",
    "smithing_book_usage_global.lua": "GLOBAL",
    "developer_test_chest_global.lua": "GLOBAL",
    "spell_buying_global.lua": "GLOBAL",
    "staff_test_global.lua": "GLOBAL",
    "staff_test_player.lua": "PLAYER",
}
for name, context in required.items():
    assert context in entries[f"scripts/Requiem/{name}"], (name, context)

global_starter = source("alteration_test_starter_global.lua")
assert not re.search(r"\bonPlayerAdded\s*=", global_starter), "Cumulative grant reattached to player load"
assert "RequiemDeveloperTestGrant=function(data)" in global_starter
assert "actor==world.players[1]" in global_starter

# These normal lifecycle owners may track actors/process a previously
# requested queue, but their grant entry point must only be called by the event.
for name, function in {
    "smithing_book_usage_global.lua": "grantTestingBooks",
    "developer_test_chest_global.lua": "ensureChest",
}.items():
    text = source(name)
    assert "RequiemDeveloperTestGrant=function(data)" in text
    calls = list(re.finditer(r"\b" + function + r"\s*\(", text))
    assert len(calls) == 2, f"Grant call added outside explicit event: {name}"
    assert calls[-1].start() > text.index("RequiemDeveloperTestGrant=function(data)"), name

assert "RequiemDeveloperTestGrant" not in source("spell_buying_global.lua"), "Production lessons depend on a debug grant"

staff = source("staff_test_global.lua")
assert "RequiemStaffTestRequest=request" in staff, "Ordinary staff registry handshake was removed"
assert "local grant=data.grant==true" in staff
for branch in ("originals.enabled", "blanks.enabled", "gems.enabled"):
    assert f"if grant and {branch} then" in staff

player = source("alteration_test_starter_player.lua")
assert "onConsoleCommand=onConsoleCommand" in player
assert "interfaceName='RequiemDeveloperTests'" in player
assert "testsActive=type(data)=='table' and data.testsActive==true" in player
assert re.search(r"if[^\n]*not testsActive[^\n]*then return end", player), "Setup lost explicit console activation check"
assert re.search(r"startingPerkPoints\s*=\s*5\s*,", source("balance_config.lua")), "Normal starter pool changed"

print("PASS: active registration audit, no autonomous cumulative/book/chest grants; ordinary staff registration and five normal starting points retained")
