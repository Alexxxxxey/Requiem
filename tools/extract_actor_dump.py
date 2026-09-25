#!/usr/bin/env python3
"""Extract Morrowind Requiem ActorDB JSON chunks from openmw.log.

Usage:
    python tools/extract_actor_dump.py /path/to/openmw.log

Outputs next to the log unless --out-dir is supplied:
    requiem_actor_database.json
    actors.generated.lua
    requiem_actor_database_summary.txt

The parser is streaming: it reconstructs and renders one actor at a time.
The in-game dumper emits NPCs first, then creatures, both sorted by record ID.
"""

from __future__ import annotations

import argparse
import json
import re
from collections import Counter
from pathlib import Path
from typing import Any, TextIO

INLINE_CONTINUATION_RE = re.compile(r"\[\d{2}:\d{2}:\d{2}\.\d{3} \*\] ")

MARKER = "[Requiem:ActorDB]"
BEGIN = MARKER + " ACTOR_BEGIN|"
CHUNK = MARKER + " ACTOR_CHUNK|"
END = MARKER + " ACTOR_END|"
FINAL = MARKER + " END|"
SOURCE_END = MARKER + " SOURCE_SCAN_END|"


def marker_payload(line: str, marker: str) -> str | None:
    pos = line.find(marker)
    if pos < 0:
        return None
    return line[pos + len(marker):].rstrip("\r\n")


def lua_quote(value: str) -> str:
    return json.dumps(value, ensure_ascii=False)


PREFERRED_KEYS: dict[str, list[str]] = {
    "root": [
        "kind", "id", "name", "race", "class", "level", "creatureType",
        "baseCreature", "flags", "appearance", "attributes", "skills",
        "resources", "ai", "faction", "social", "economy", "creature",
        "inventory", "equipment", "magic", "travel", "mwscript",
        "perks", "tags", "combat", "custom",
    ],
    "flags": [
        "autocalc", "essential", "persistent", "respawning", "male", "biped",
        "canWalk", "canSwim", "canFly", "canUseWeapons",
    ],
    "appearance": ["model", "head", "hair", "bloodType"],
    "attributes": [
        "strength", "intelligence", "willpower", "agility", "speed",
        "endurance", "personality", "luck",
    ],
    "skills": [
        "block", "armorer", "mediumarmor", "heavyarmor", "bluntweapon",
        "longblade", "axe", "spear", "athletics", "enchant", "destruction",
        "alteration", "illusion", "conjuration", "mysticism", "restoration",
        "alchemy", "unarmored", "security", "sneak", "acrobatics",
        "lightarmor", "shortblade", "marksman", "mercantile", "speechcraft",
        "handtohand", "combat", "magic", "stealth",
    ],
    "resources": ["health", "magicka", "fatigue"],
    "ai": ["hello", "fight", "flee", "alarm"],
    "faction": ["memberships", "reputation", "primary", "rank"],
    "social": ["baseDisposition", "custom"],
    "economy": ["baseGold", "services"],
    "creature": ["soulValue", "attacks"],
    "inventory": ["status", "resolvedBefore", "resolvedAfter", "entries"],
    "magic": ["spells", "powers", "abilities", "diseases", "blights", "curses"],
}


def ordered_items(obj: dict[str, Any], context: str | None) -> list[tuple[str, Any]]:
    preferred = PREFERRED_KEYS.get(context or "", [])
    seen = set(preferred)
    items: list[tuple[str, Any]] = []
    for key in preferred:
        if key in obj:
            items.append((key, obj[key]))
    for key in sorted(obj):
        if key not in seen:
            items.append((key, obj[key]))
    return items


def lua_key(key: str) -> str:
    if key and (key[0].isalpha() or key[0] == "_") and all(c.isalnum() or c == "_" for c in key):
        return key
    return f"[{lua_quote(key)}]"


def lua_value(value: Any, indent: int = 0, context: str | None = None) -> str:
    pad = "    " * indent
    next_pad = "    " * (indent + 1)

    if value is None:
        return "nil"
    if value is True:
        return "true"
    if value is False:
        return "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, str):
        return lua_quote(value)
    if isinstance(value, list):
        if not value:
            return "{}"
        parts = [lua_value(item, indent + 1) for item in value]
        return "{\n" + "\n".join(f"{next_pad}{part}," for part in parts) + f"\n{pad}}}"
    if isinstance(value, dict):
        if not value:
            return "{}"
        lines = []
        for key, item in ordered_items(value, context):
            child_context = key if key in PREFERRED_KEYS else None
            rendered = lua_value(item, indent + 1, child_context)
            lines.append(f"{next_pad}{lua_key(key)} = {rendered},")
        return "{\n" + "\n".join(lines) + f"\n{pad}}}"
    raise TypeError(type(value))


class OutputWriter:
    def __init__(self, out_dir: Path) -> None:
        self.json_path = out_dir / "requiem_actor_database.json"
        self.lua_path = out_dir / "actors.generated.lua"
        self.summary_path = out_dir / "requiem_actor_database_summary.txt"
        self.json_file: TextIO = self.json_path.open("w", encoding="utf-8", newline="\n")
        self.lua_file: TextIO = self.lua_path.open("w", encoding="utf-8", newline="\n")
        self.current_kind: str | None = None
        self.first_in_section = True

        self.json_file.write('{\n  "schemaVersion": 2,\n')

        self.lua_file.write("-- GENERATED by Morrowind Requiem tools/extract_actor_dump.py\n")
        self.lua_file.write("-- Canonical official NPC + creature character-sheet snapshot.\n")
        self.lua_file.write("-- Values are the final resolved runtime values from the active load order,\n")
        self.lua_file.write("-- but record membership is restricted to Morrowind/Tribunal/Bloodmoon IDs.\n")
        self.lua_file.write("-- Inventory rows marked resolved-snapshot must be reviewed before treating\n")
        self.lua_file.write("-- them as authored/static inventory because levelled entries may resolve.\n\n")
        self.lua_file.write("return {\n")
        self.lua_file.write("    schemaVersion = 2,\n")

    def _open_section(self, kind: str) -> None:
        section = "npcs" if kind == "npc" else "creatures"
        if self.current_kind is not None:
            self._close_section(json_has_next=True)
        self.current_kind = kind
        self.first_in_section = True
        self.json_file.write(f'  "{section}": {{\n')
        self.lua_file.write(f"    {section} = {{\n")

    def _close_section(self, *, json_has_next: bool) -> None:
        if self.current_kind is None:
            return
        self.json_file.write("\n  }")
        if json_has_next:
            self.json_file.write(",\n")
        else:
            self.json_file.write("\n")
        self.lua_file.write("    },\n")
        self.current_kind = None

    def write_record(self, record: dict[str, Any]) -> None:
        kind = str(record.get("kind", ""))
        if kind not in {"npc", "creature"}:
            raise ValueError(f"Unknown actor kind: {kind!r}")
        if self.current_kind != kind:
            self._open_section(kind)

        record_id = str(record.get("id", ""))
        if not self.first_in_section:
            self.json_file.write(",\n")
        self.first_in_section = False
        self.json_file.write("    ")
        self.json_file.write(json.dumps(record_id, ensure_ascii=False))
        self.json_file.write(": ")
        self.json_file.write(json.dumps(record, ensure_ascii=False, indent=2).replace("\n", "\n    "))

        rendered = lua_value(record, 3, "root")
        self.lua_file.write(f"        [{lua_quote(record_id)}] = {rendered},\n")

    def close(self) -> None:
        # Expected order is NPC -> creature. If a section is absent, write an empty one.
        if self.current_kind is None:
            self.json_file.write('  "npcs": {},\n  "creatures": {}\n')
            self.lua_file.write("    npcs = {},\n    creatures = {},\n")
        elif self.current_kind == "npc":
            self._close_section(json_has_next=True)
            self.json_file.write('  "creatures": {}\n')
            self.lua_file.write("    creatures = {},\n")
        else:
            self._close_section(json_has_next=False)
        self.json_file.write("}\n")
        self.lua_file.write("}\n")
        self.json_file.close()
        self.lua_file.close()


def parse_meta(payload: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for part in payload.split("|"):
        if "=" in part:
            key, value = part.split("=", 1)
            out[key] = value
    return out


def extract(log_path: Path, out_dir: Path) -> tuple[dict[str, int], dict[str, str], dict[str, str], Counter[str]]:
    writer = OutputWriter(out_dir)
    active: dict[str, Any] | None = None
    final_meta: dict[str, str] = {}
    source_meta: dict[str, str] = {}
    counts = {"total": 0, "npc": 0, "creature": 0, "autocalc": 0}
    inventory_states: Counter[str] = Counter()

    try:
        with log_path.open("r", encoding="utf-8", errors="replace") as handle:
            for line_no, line in enumerate(handle, 1):
                payload = marker_payload(line, SOURCE_END)
                if payload is not None:
                    source_meta.update(parse_meta(payload))
                    continue

                payload = marker_payload(line, BEGIN)
                if payload is not None:
                    parts = payload.split("|", 4)
                    if len(parts) != 5:
                        raise ValueError(f"Malformed ACTOR_BEGIN at log line {line_no}: {payload!r}")
                    if active is not None:
                        raise ValueError(
                            f"Nested ACTOR_BEGIN at line {line_no}; previous actor {active['record_id']!r} not closed"
                        )
                    kind, record_id, ordinal, chunk_count, json_length = parts
                    active = {
                        "kind": kind,
                        "record_id": record_id,
                        "ordinal": int(ordinal),
                        "chunk_count": int(chunk_count),
                        "json_length": int(json_length),
                        "chunks": {},
                        "begin_line": line_no,
                    }
                    continue

                payload = marker_payload(line, CHUNK)
                if payload is not None:
                    parts = payload.split("|", 3)
                    if len(parts) != 4:
                        raise ValueError(f"Malformed ACTOR_CHUNK at log line {line_no}")
                    kind, record_id, chunk_index, data = parts
                    if active is None or kind != active["kind"] or record_id != active["record_id"]:
                        raise ValueError(f"ACTOR_CHUNK without matching ACTOR_BEGIN for {kind}:{record_id} at line {line_no}")
                    active["chunks"][int(chunk_index)] = data
                    continue

                payload = marker_payload(line, END)
                if payload is not None:
                    parts = payload.split("|", 3)
                    if len(parts) < 2:
                        raise ValueError(f"Malformed ACTOR_END at line {line_no}")
                    kind, record_id = parts[0], parts[1]
                    if active is None or kind != active["kind"] or record_id != active["record_id"]:
                        raise ValueError(f"ACTOR_END without matching ACTOR_BEGIN for {kind}:{record_id} at line {line_no}")

                    expected = active["chunk_count"]
                    chunks = active["chunks"]
                    missing = [i for i in range(1, expected + 1) if i not in chunks]
                    if missing:
                        raise ValueError(
                            f"Missing chunks for {kind}:{record_id} (started at line {active['begin_line']}): {missing}"
                        )

                    raw = "".join(chunks[i] for i in range(1, expected + 1))
                    raw = INLINE_CONTINUATION_RE.sub("", raw)
                    if len(raw.encode("utf-8")) != active["json_length"]:
                        raise ValueError(
                            f"Length mismatch for {kind}:{record_id}: expected {active['json_length']}, got {len(raw.encode('utf-8'))}"
                        )

                    obj = json.loads(raw)
                    writer.write_record(obj)
                    counts["total"] += 1
                    counts[kind] += 1
                    if obj.get("flags", {}).get("autocalc"):
                        counts["autocalc"] += 1
                    inventory_states[str(obj.get("inventory", {}).get("status", "missing"))] += 1
                    active = None
                    continue

                payload = marker_payload(line, FINAL)
                if payload is not None:
                    final_meta.update(parse_meta(payload))

        if active is not None:
            raise ValueError(f"Log ended with incomplete actor {active['kind']}:{active['record_id']}")
        if counts["total"] == 0:
            raise ValueError("No Requiem ActorDB records found in the log")
    except Exception:
        writer.close()
        raise
    else:
        writer.close()

    return counts, final_meta, source_meta, inventory_states


def write_summary(
    path: Path,
    counts: dict[str, int],
    final_meta: dict[str, str],
    source_meta: dict[str, str],
    inventory_states: Counter[str],
) -> None:
    with path.open("w", encoding="utf-8", newline="\n") as out:
        out.write("Morrowind Requiem Actor Database Dump Summary\n")
        out.write("Source policy: official actor IDs from Morrowind.esm + Tribunal.esm + Bloodmoon.esm\n")
        out.write(f"Records extracted: {counts['total']}\n")
        out.write(f"NPCs: {counts['npc']}\n")
        out.write(f"Creatures: {counts['creature']}\n")
        out.write(f"Autocalc actors: {counts['autocalc']}\n")
        if source_meta:
            out.write("Official source scan: " + json.dumps(source_meta, ensure_ascii=False, sort_keys=True) + "\n")
        if final_meta:
            out.write("Log final metadata: " + json.dumps(final_meta, ensure_ascii=False, sort_keys=True) + "\n")
        out.write("\nInventory states:\n")
        for key, n in inventory_states.most_common():
            out.write(f"  {key}: {n}\n")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path)
    parser.add_argument("--out-dir", type=Path)
    args = parser.parse_args()

    log_path = args.log.resolve()
    out_dir = (args.out_dir or log_path.parent).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    counts, final_meta, source_meta, inventory_states = extract(log_path, out_dir)
    summary_path = out_dir / "requiem_actor_database_summary.txt"
    write_summary(summary_path, counts, final_meta, source_meta, inventory_states)

    print(f"Extracted {counts['total']} actors ({counts['npc']} NPCs, {counts['creature']} creatures)")
    print(out_dir / "requiem_actor_database.json")
    print(out_dir / "actors.generated.lua")
    print(summary_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
