#!/usr/bin/env python3
"""Measure outdoor combat using an isolated copy of an OpenMW game and the current graphics settings."""
import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile


FIXTURE = Path(__file__).resolve().with_name("outdoor_combat_benchmark")
OPPONENTS = {"hounds": "nix-hound", "guards": "imperial guard"}
GUARD_WEAPONS = ("imperial broadsword", "imperial broadsword", "steel spear")


def default_paths():
    home = Path.home()
    if sys.platform == "darwin":
        return (home / "Library/Preferences/openmw", home / "Library/Application Support/openmw",
                "/Applications/OpenMW.app/Contents/MacOS/openmw")
    if os.name == "nt":
        profile = home / "Documents/My Games/OpenMW"
        return profile, profile, shutil.which("openmw") or r"C:\Program Files\OpenMW\openmw.exe"
    profile = Path(os.environ.get("XDG_CONFIG_HOME", home / ".config")) / "openmw"
    data = Path(os.environ.get("XDG_DATA_HOME", home / ".local/share")) / "openmw"
    return profile, data, shutil.which("openmw") or "openmw"


def copy_navmesh(source, dest):
    # The source may have an active SQLite journal. Take a consistent read-only snapshot.
    if source.is_file():
        source_db = sqlite3.connect(source.resolve().as_uri() + "?mode=ro", uri=True)
        try:
            dest_db = sqlite3.connect(dest)
            try:
                source_db.backup(dest_db)
            finally:
                dest_db.close()
        finally:
            source_db.close()


def run(args):
    if not (FIXTURE / "RqFrames.omwscripts").is_file():
        raise ValueError(f"benchmark scripts missing from {FIXTURE}")
    config = args.config.expanduser().resolve()
    if config.is_dir():
        config /= "openmw.cfg"
    if not config.is_file() or config.name != "openmw.cfg":
        raise ValueError(f"expected a profile directory or openmw.cfg: {config}")
    source_data = args.user_data.expanduser().resolve()
    save = args.save
    if save is None:
        save = max((source_data / "saves").glob("*/*.omwsave"),
                   key=lambda p: p.stat().st_mtime_ns, default=None)
        if save is None:
            raise ValueError("no saves found; pass --save PATH")
    save = save.expanduser().resolve(strict=True)
    if not save.is_file():
        raise ValueError(f"expected an OpenMW save file: {save}")
    engine = shutil.which(os.fspath(args.engine.expanduser()))
    if not engine:
        raise ValueError(f"OpenMW executable not found: {args.engine}")
    output = args.output.expanduser().resolve()
    if any(output.is_relative_to(path) for path in (config.parent, source_data)):
        raise ValueError("use an output directory outside the live OpenMW profile and user data")
    output.mkdir(parents=True, exist_ok=False)
    print(f"Save: {save}\nOpponents: {args.opponents}\nResults: {output}", flush=True)

    with tempfile.TemporaryDirectory(prefix="requiem-combat-") as temp:
        private = Path(temp)
        profile = private / "profile"
        profile.mkdir()
        fixture = private / "benchmark-data"
        shutil.copytree(FIXTURE, fixture)
        weapons = GUARD_WEAPONS if args.opponents == "guards" else ()
        (fixture / "scripts/rqperf/scenario.lua").write_text(
            'return {record=' + json.dumps(OPPONENTS[args.opponents]) +
            ', weapons={' + ', '.join(map(json.dumps, weapons)) + '}}\n', encoding="utf-8")
        user_data = private / "user"
        slot = user_data / "saves/benchmark" / save.name
        slot.parent.mkdir(parents=True)
        shutil.copy2(save, slot)
        copy_navmesh(source_data / "navmesh.db", user_data / "navmesh.db")
        for name in ("settings.cfg", "input_v3.xml", "global_storage.bin", "player_storage.bin", "shaders.yaml"):
            source = config.parent / name
            if source.is_file():
                shutil.copy2(source, profile / name)
        # OpenMW resolves the original config's includes and relative mod paths
        # itself. The final config directory is its private write destination.
        (profile / "openmw.cfg").write_text("content=RqFrames.omwscripts\n", encoding="utf-8")
        command = [engine, "--replace=config", "--config", str(config.parent), "--config", str(profile),
                   "--user-data", str(user_data), "--data", str(fixture), "--skip-menu=0",
                   "--load-savegame", str(slot), "--no-grab"]
        env = dict(os.environ, OPENMW_OSG_STATS_FILE=str(output / "osg-frames.txt"),
                   OPENMW_OSG_STATS_LIST="frame_rate;engine;update;rendering;event")
        (output / "run.json").write_text(json.dumps({
            "engine": engine, "profile": str(config), "save": str(save), "opponents": args.opponents,
            "save_size": save.stat().st_size, "save_mtime_ns": save.stat().st_mtime_ns,
            "navmesh_snapshot": (user_data / "navmesh.db").is_file(),
            "settings": (profile / "settings.cfg").read_text() if (profile / "settings.cfg").exists() else None,
        }, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        try:
            with (output / "engine-output.log").open("wb") as stream:
                result = subprocess.run(command, cwd=Path(engine).resolve().parent, env=env,
                                        stdout=stream, stderr=subprocess.STDOUT, timeout=args.timeout)
        finally:
            if (profile / "openmw.log").is_file():
                shutil.copy2(profile / "openmw.log", output / "openmw.log")
        if result.returncode:
            raise ValueError(f"OpenMW exited with status {result.returncode}; see {output}")
    return output


def summarize(output, opponents):
    log = output / "openmw.log"
    if not log.is_file():
        log = output / "engine-output.log"
    phases = {}
    complete = False
    phase = None
    targets = {}
    peak_targets = {}
    guard_hands = {"crowd": {}, "crowdSwing": {}}
    with log.open(encoding="utf-8", errors="replace") as stream:
        for line in stream:
            if "RQFRAME invalid " in line:
                raise ValueError(f"{line.strip()}; see {output}")
            phase_marker = re.search(r"RQFRAME phase (\w+) ", line)
            if phase_marker:
                phase = phase_marker.group(1)
                targets = {}
                complete = phase == "done"
            foe = re.search(r"RQFOE (\S+) engaged=(true|false)", line)
            if foe and phase:
                targets[foe.group(1)] = foe.group(2) == "true"
                peak_targets[phase] = max(peak_targets.get(phase, 0), sum(targets.values()))
                if opponents == "guards" and phase in guard_hands:
                    hand = re.search(r"guard=(\d+) hand=(.+)$", line)
                    if hand:
                        guard_hands[phase].setdefault(int(hand[1]), set()).add(hand[2].strip().lower())
            match = re.search(r"RQFRAME summary (\w+) (.+)$", line)
            if match:
                stage, fields = match.groups()
                phases[stage] = dict(re.findall(r"(\w+)=([\d.]+)", fields))
    expected = ("idle", "normal", "crowd", "crowdSwing")
    required = {"n", "avgfps", "p50ms", "p95ms", "p99ms", "maxms", "hits", "over"}
    if not complete or any(not required.issubset(phases.get(stage, {})) or int(phases[stage]["n"]) <= 0
                           for stage in expected):
        raise ValueError(f"benchmark did not complete all outdoor gameplay phases; see {log}")
    if any(int(phases[stage]["hits"]) == 0 for stage in ("normal", "crowdSwing")):
        raise ValueError(f"missing player attack animation hit keys in a swing phase; see {log}")
    if any(peak_targets.get(stage, 0) < 2 for stage in ("crowd", "crowdSwing")):
        raise ValueError(f"fewer than two benchmark enemies confirmed a combat target in a crowd phase; see {log}")
    trace = output / "osg-frames.txt"
    if not trace.exists() or trace.stat().st_size == 0:
        raise ValueError(f"OpenMW did not write the raw frame trace at {trace}")
    report = {name: {key: (int(value) if value.isdigit() else float(value))
                     for key, value in phases[name].items()} for name in expected}
    for name in expected:
        report[name]["peak_reported_combat_targets"] = peak_targets.get(name, 0)
        report[name]["over_budget_fraction"] = report[name]["over"] / report[name]["n"]
    summary = {"opponents": opponents, **report}
    if opponents == "guards":
        wanted = {slot: [weapon] for slot, weapon in enumerate(GUARD_WEAPONS, 1)}
        confirmed = True
        for stage, hands in guard_hands.items():
            observed = {slot: sorted(weapons) for slot, weapons in hands.items()}
            report[stage]["guard_right_hands"] = observed
            confirmed = confirmed and observed == wanted
        summary["expected_guard_right_hands"] = dict(enumerate(GUARD_WEAPONS, 1))
        summary["guard_loadout_confirmed"] = confirmed
    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    if opponents == "guards" and not summary["guard_loadout_confirmed"]:
        raise ValueError(f"guard right hands missing or changed in a measured phase; see {output / 'summary.json'}")
    for name in expected:
        row = report[name]
        print(f"{name}: {row['avgfps']:.1f} FPS average, {row['p99ms']:.2f} ms p99, "
              f"{row['maxms']:.2f} ms worst, {row['over_budget_fraction']:.1%} over 16.67 ms")


def main():
    profile, data, engine = default_paths()
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, default=profile, help="active profile directory or its openmw.cfg")
    parser.add_argument("--user-data", type=Path, default=data, help="source directory for saves and navmesh.db")
    parser.add_argument("--save", type=Path, help="exterior save (default: most recently modified save)")
    parser.add_argument("--opponents", choices=OPPONENTS, default="hounds", help="three nix-hounds (default) or imperial guards")
    parser.add_argument("--engine", type=Path, default=Path(engine), help="OpenMW executable")
    parser.add_argument("--output", type=Path, default=Path("benchmark-results") / datetime.now().strftime("%Y%m%d-%H%M%S"),
                        help="new directory for raw trace, game log and summary")
    parser.add_argument("--timeout", type=int, default=240, help="maximum engine runtime in seconds (default: 240)")
    args = parser.parse_args()
    if args.timeout <= 0:
        parser.error("--timeout must be positive")
    try:
        output = run(args)
        summarize(output, args.opponents)
    except (OSError, sqlite3.Error, ValueError, subprocess.TimeoutExpired) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")


if __name__ == "__main__":
    main()
