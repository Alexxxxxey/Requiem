#!/usr/bin/env python3
"""Extract Requiem v0.90h Dialogue/Disposition Audit chunks from openmw.log.

Outputs next to the log unless --out-dir is supplied:
  * requiem_dialogue_disposition_audit.json
  * dialogue_disposition_audit.generated.lua
  * dialogue_disposition_summary.csv
  * dialogue_disposition_summary.md

If the log contains multiple complete audit runs, the LAST complete run is used.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from collections import Counter
from pathlib import Path
from typing import Any

TAG = "[Requiem:DialogueAudit]"
BEGIN_RE = re.compile(r"\[Requiem:DialogueAudit\] BEGIN\|(.*)$")
CHECK_BEGIN_RE = re.compile(
    r"\[Requiem:DialogueAudit\] CHECK_BEGIN\|(\d+)\|([^|]*)\|([^|]*)\|([^|]*)\|(\d+)\|(\d+)$"
)
CHECK_CHUNK_RE = re.compile(r"\[Requiem:DialogueAudit\] CHECK_CHUNK\|(\d+)\|(\d+)\|(.*)$")
CHECK_END_RE = re.compile(r"\[Requiem:DialogueAudit\] CHECK_END\|(\d+)$")
END_RE = re.compile(r"\[Requiem:DialogueAudit\] END\|(.*)$")


def parse_kv_pipe(text: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for part in text.split("|"):
        if "=" in part:
            key, value = part.split("=", 1)
            result[key] = value
    return result


def lua_quote(text: str) -> str:
    return json.dumps(text, ensure_ascii=False)


def to_lua(value: Any, indent: int = 0) -> str:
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
        inner = ",\n".join(next_pad + to_lua(v, indent + 1) for v in value)
        return "{\n" + inner + "\n" + pad + "}"
    if isinstance(value, dict):
        if not value:
            return "{}"
        parts = []
        for key in sorted(value.keys(), key=str):
            k = lua_quote(str(key))
            parts.append(f"{next_pad}[{k}] = {to_lua(value[key], indent + 1)}")
        return "{\n" + ",\n".join(parts) + "\n" + pad + "}"
    return lua_quote(str(value))


def load_last_complete_run(log_path: Path) -> tuple[dict[str, str], dict[str, str], list[dict[str, Any]]]:
    runs: list[tuple[dict[str, str], dict[str, str], list[dict[str, Any]]]] = []
    active = False
    begin_meta: dict[str, str] = {}
    end_meta: dict[str, str] = {}
    chunks: dict[int, dict[str, Any]] = {}

    with log_path.open("r", encoding="utf-8", errors="replace") as fh:
        for raw in fh:
            line = raw.rstrip("\r\n")
            m = BEGIN_RE.search(line)
            if m:
                active = True
                begin_meta = parse_kv_pipe(m.group(1))
                end_meta = {}
                chunks = {}
                continue
            if not active:
                continue

            m = CHECK_BEGIN_RE.search(line)
            if m:
                ordinal = int(m.group(1))
                chunks[ordinal] = {
                    "kind": m.group(2),
                    "dialogueId": m.group(3),
                    "infoId": m.group(4),
                    "chunkCount": int(m.group(5)),
                    "byteLength": int(m.group(6)),
                    "chunks": {},
                    "ended": False,
                }
                continue

            m = CHECK_CHUNK_RE.search(line)
            if m:
                ordinal = int(m.group(1))
                chunk_no = int(m.group(2))
                if ordinal in chunks:
                    chunks[ordinal]["chunks"][chunk_no] = m.group(3)
                continue

            m = CHECK_END_RE.search(line)
            if m:
                ordinal = int(m.group(1))
                if ordinal in chunks:
                    chunks[ordinal]["ended"] = True
                continue

            m = END_RE.search(line)
            if m:
                end_meta = parse_kv_pipe(m.group(1))
                expected = int(end_meta.get("exported", end_meta.get("checks", "0")) or 0)
                failed = int(end_meta.get("failed", "0") or 0)
                records: list[dict[str, Any]] = []
                if failed == 0:
                    for ordinal in sorted(chunks):
                        item = chunks[ordinal]
                        if not item["ended"]:
                            raise RuntimeError(f"Audit check {ordinal} has no CHECK_END")
                        expected_chunks = item["chunkCount"]
                        if len(item["chunks"]) != expected_chunks:
                            raise RuntimeError(
                                f"Audit check {ordinal}: expected {expected_chunks} chunks, got {len(item['chunks'])}"
                            )
                        payload_text = "".join(item["chunks"][i] for i in range(1, expected_chunks + 1))
                        actual_bytes = len(payload_text.encode("utf-8"))
                        if actual_bytes != item["byteLength"]:
                            raise RuntimeError(
                                f"Audit check {ordinal}: byte length mismatch expected={item['byteLength']} actual={actual_bytes}"
                            )
                        payload = json.loads(payload_text)
                        records.append(payload)
                    if expected and len(records) != expected:
                        raise RuntimeError(f"Expected {expected} exported checks, reconstructed {len(records)}")
                    runs.append((begin_meta.copy(), end_meta.copy(), records))
                active = False

    if not runs:
        raise RuntimeError("No complete successful Requiem DialogueAudit run found in log")
    return runs[-1]


def condition_flags(check: dict[str, Any]) -> tuple[bool, bool, bool]:
    target = check.get("target") or {}
    conditions = target.get("conditions") or []
    names = {str(c.get("typeName") or "") for c in conditions}
    return ("Journal" in names, "Choice" in names, "PcSpeechcraft" in names)


def write_outputs(out_dir: Path, begin_meta: dict[str, str], end_meta: dict[str, str], records: list[dict[str, Any]]) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)

    payload = {
        "schema": 1,
        "begin": begin_meta,
        "end": end_meta,
        "checks": records,
    }
    json_path = out_dir / "requiem_dialogue_disposition_audit.json"
    json_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")

    lua_path = out_dir / "dialogue_disposition_audit.generated.lua"
    lua_path.write_text(
        "-- Generated by tools/extract_dialogue_disposition_audit.py\n"
        "-- Requiem v0.90h official dialogue disposition audit.\n"
        "return " + to_lua(payload) + "\n",
        encoding="utf-8",
    )

    csv_path = out_dir / "dialogue_disposition_summary.csv"
    with csv_path.open("w", encoding="utf-8", newline="") as fh:
        writer = csv.writer(fh)
        writer.writerow([
            "ordinal", "kind", "dialogue_id", "info_id", "info_index", "disposition",
            "actor_id", "actor_race", "actor_class", "actor_faction", "actor_faction_rank",
            "player_cell", "player_faction", "has_journal_condition", "has_choice_condition",
            "has_pc_speechcraft_condition", "text", "result_script",
        ])
        for check in records:
            target = check.get("target") or {}
            filters = target.get("filters") or {}
            has_journal, has_choice, has_speech = condition_flags(check)
            writer.writerow([
                check.get("ordinal"), check.get("kind"), check.get("dialogueId"), target.get("id"),
                target.get("index"), target.get("disposition"), filters.get("actorId"), filters.get("actorRace"),
                filters.get("actorClass"), filters.get("actorFaction"), filters.get("actorFactionRank"),
                filters.get("playerCell"), filters.get("playerFaction"), has_journal, has_choice, has_speech,
                target.get("text"), target.get("resultScript"),
            ])

    kind_counts = Counter(str(c.get("kind")) for c in records)
    disposition_counts = Counter(int((c.get("target") or {}).get("disposition") or 0) for c in records)
    actor_specific = sum(1 for c in records if ((c.get("target") or {}).get("filters") or {}).get("actorId"))
    journal_condition = sum(1 for c in records if condition_flags(c)[0])
    choice_condition = sum(1 for c in records if condition_flags(c)[1])

    md_lines = [
        "# Morrowind Requiem v0.90h — Dialogue / Disposition Audit",
        "",
        f"Total active official INFO entries with `Disposition > 0`: **{len(records)}**",
        "",
        "## By dialogue type",
        "",
    ]
    for kind in sorted(kind_counts):
        md_lines.append(f"- {kind}: {kind_counts[kind]}")
    md_lines += [
        "",
        "## Disposition thresholds",
        "",
        "| Required disposition | INFO entries |",
        "| ---: | ---: |",
    ]
    for threshold in sorted(disposition_counts):
        md_lines.append(f"| {threshold} | {disposition_counts[threshold]} |")
    md_lines += [
        "",
        "## Useful classification hints",
        "",
        f"- Actor-specific INFO entries: {actor_specific}",
        f"- INFO entries with Journal conditions: {journal_condition}",
        f"- INFO entries with Choice conditions: {choice_condition}",
        "",
        "The CSV is intended for sorting/filtering. The JSON/Lua files preserve full conditions, result scripts, and neighbouring INFO entries.",
    ]
    (out_dir / "dialogue_disposition_summary.md").write_text("\n".join(md_lines) + "\n", encoding="utf-8")

    print(f"Extracted {len(records)} disposition checks")
    print(f"JSON: {json_path}")
    print(f"Lua:  {lua_path}")
    print(f"CSV:  {csv_path}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("log", type=Path, help="OpenMW log containing v0.90h DialogueAudit output")
    parser.add_argument("--out-dir", type=Path, default=None)
    args = parser.parse_args()

    begin_meta, end_meta, records = load_last_complete_run(args.log)
    out_dir = args.out_dir or args.log.parent
    write_outputs(out_dir, begin_meta, end_meta, records)


if __name__ == "__main__":
    main()
