#!/usr/bin/env python3
"""Build self-contained Reqtificator distributions; Python is developer-only."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
MODULE = ROOT / "tools" / "reqtificator"
TARGETS = (
    "windows-amd64", "windows-arm64",
    "linux-amd64", "linux-arm64",
    "darwin-amd64", "darwin-arm64",
)
MARKER = ".reqtificator-distribution.json"


def host_target():
    systems = {"Windows": "windows", "Linux": "linux", "Darwin": "darwin"}
    machines = {"x86_64": "amd64", "amd64": "amd64", "aarch64": "arm64", "arm64": "arm64"}
    system = systems.get(platform.system())
    machine = machines.get(platform.machine().lower())
    target = f"{system}-{machine}"
    if target not in TARGETS:
        raise ValueError("Unsupported build host; select an explicit --target")
    return target


def go_command(argument):
    candidate = argument or os.environ.get("GO") or shutil.which("go")
    if candidate is None and Path("/usr/local/go/bin/go").is_file():
        candidate = "/usr/local/go/bin/go"
    if not candidate or not Path(candidate).is_file():
        raise ValueError("Go compiler not found; developers can specify --go PATH")
    return str(Path(candidate).resolve())


def run_go(go, arguments, environment, *, capture=False, cwd=MODULE):
    return subprocess.run(
        [go, *arguments], cwd=cwd, env=environment, check=True,
        text=True, stdout=subprocess.PIPE if capture else None,
    )


def source_manifest():
    paths = sorted(MODULE.rglob("*.go")) + [MODULE / "go.mod", MODULE / "go.sum", MODULE / "README.md"]
    return {
        path.relative_to(MODULE).as_posix(): hashlib.sha256(path.read_bytes()).hexdigest()
        for path in paths
    }


def snapshot_sources(destination):
    manifest = source_manifest()
    for name, expected in manifest.items():
        data = (MODULE / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError("Reqtificator source changed while taking a snapshot; rerun the build")
        target = destination / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    if manifest != source_manifest():
        raise ValueError("Reqtificator source changed while taking a snapshot; rerun the build")
    return manifest


def lua_license(go, environment):
    result = run_go(go, ["list", "-m", "-json", "github.com/yuin/gopher-lua"], environment, capture=True)
    module = json.loads(result.stdout)
    source = Path(module["Dir"]) / "LICENSE"
    if not source.is_file():
        raise ValueError(f"Missing gopher-lua distribution license: {source}")
    return source.read_bytes()


def go_license(go, environment):
    result = run_go(go, ["env", "GOROOT"], environment, capture=True)
    source = Path(result.stdout.strip()) / "LICENSE"
    if not source.is_file():
        raise ValueError(f"Missing Go distribution license: {source}")
    return source.read_bytes()


def write_launchers(directory, system):
    if system == "windows":
        content = (
            '@echo off\r\n'
            '"%~dp0Reqtificator.exe" %*\r\n'
            'set "REQTIFICATOR_STATUS=%ERRORLEVEL%"\r\n'
            'if "%~1"=="" pause\r\n'
            'exit /b %REQTIFICATOR_STATUS%\r\n'
        )
        (directory / "Run Reqtificator.cmd").write_bytes(content.encode("ascii"))
    else:
        content = (
            '#!/bin/sh\n'
            'reqtificator_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd) || exit 1\n'
            '"$reqtificator_dir/Reqtificator" "$@"\n'
            'reqtificator_status=$?\n'
        )
        if system == "darwin":
            content += (
                'if [ "$#" -eq 0 ] && [ -t 0 ]; then\n'
                '  printf "\\nPress Enter to close / Enter — закрыть: "\n'
                '  read -r reqtificator_reply\n'
                'fi\n'
            )
        content += 'exit "$reqtificator_status"\n'
        suffix = "command" if system == "darwin" else "sh"
        path = directory / f"Run Reqtificator.{suffix}"
        path.write_text(content, encoding="utf-8")
        path.chmod(0o755)


def checksums(directory):
    files = sorted(path for path in directory.rglob("*") if path.is_file() and path.name != "SHA256SUMS.txt")
    lines = [f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.relative_to(directory).as_posix()}" for path in files]
    (directory / "SHA256SUMS.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


def install_distribution(stage, destination, force):
    if destination.is_symlink():
        raise ValueError(f"Distribution destination must not be a symlink: {destination}")
    if destination.exists():
        if not force:
            raise ValueError(f"Distribution already exists; use --force to replace it: {destination}")
        marker = destination / MARKER
        if not marker.is_file() or json.loads(marker.read_text()).get("builder") != "Requiem Reqtificator":
            raise ValueError(f"Refusing to replace a directory not produced by this builder: {destination}")
        # Only release folders bearing our marker may be replaced; generated game data is elsewhere.
        shutil.rmtree(destination)
    stage.rename(destination)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--all", action="store_true", help="Build all six supported OS/CPU targets")
    selection.add_argument("--target", action="append", choices=TARGETS, help="Select target; repeat for multiple targets")
    parser.add_argument("--out", type=Path, default=ROOT / "dist" / "reqtificator", help="Release directories, not a game data directory")
    parser.add_argument("--go", help="Developer Go compiler path")
    parser.add_argument("--force", action="store_true", help="Replace only a release directory produced by this builder")
    parser.add_argument("--skip-tests", action="store_true", help="Use only after the current source has passed go test ./...")
    args = parser.parse_args(argv)
    try:
        targets = list(TARGETS) if args.all else list(dict.fromkeys(args.target or [host_target()]))
        go = go_command(args.go)
        if not (MODULE / "go.mod").is_file():
            raise ValueError(f"Reqtificator Go module is missing: {MODULE}")
        environment = os.environ.copy()
        # Tests execute on the build host even when the caller previously used
        # GOOS/GOARCH for another cross-compile. Each release sets these explicitly.
        environment.pop("GOOS", None)
        environment.pop("GOARCH", None)
        environment["CGO_ENABLED"] = "0"
        environment.setdefault("GOCACHE", str(Path(tempfile.gettempdir()) / "requiem-go-build-cache"))
        license_text = lua_license(go, environment)
        compiler_license = go_license(go, environment)
        args.out.mkdir(parents=True, exist_ok=True)
        # Every OS/CPU release compiles the same source snapshot, even if an
        # editor changes the working tree while later cross-compiles are running.
        with tempfile.TemporaryDirectory(prefix="requiem-reqtificator-source-") as source_temporary:
            source_directory = Path(source_temporary)
            manifest = snapshot_sources(source_directory)
            if not args.skip_tests:
                run_go(go, ["test", "./..."], environment)
                if manifest != source_manifest():
                    raise ValueError("Reqtificator source changed during tests; rerun the build")
            for target in targets:
                system, architecture = target.split("-", 1)
                destination = args.out / target
                if destination.exists() and not args.force:
                    raise ValueError(f"Distribution already exists; use --force to replace it: {destination}")
                with tempfile.TemporaryDirectory(prefix=f".{target}-", dir=args.out) as temporary:
                    stage = Path(temporary) / target
                    stage.mkdir()
                    binary = stage / ("Reqtificator.exe" if system == "windows" else "Reqtificator")
                    target_environment = dict(environment, GOOS=system, GOARCH=architecture)
                    run_go(go, ["build", "-mod=readonly", "-trimpath", "-buildvcs=false", "-ldflags=-s -w", "-o", str(binary.resolve()), "."], target_environment, cwd=source_directory)
                    binary.chmod(0o755)
                    write_launchers(stage, system)
                    shutil.copyfile(source_directory / "README.md", stage / "README.md")
                    (stage / "licenses").mkdir()
                    (stage / "licenses" / "gopher-lua.txt").write_bytes(license_text)
                    (stage / "licenses" / "go.txt").write_bytes(compiler_license)
                    (stage / MARKER).write_text(json.dumps({"builder": "Requiem Reqtificator", "target": target}, indent=2) + "\n", encoding="utf-8")
                    (stage / "SOURCE_SHA256.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")
                    checksums(stage)
                    install_distribution(stage, destination, args.force)
                print(f"{target}: {destination}", flush=True)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Reqtificator build failed: {error}\n")


if __name__ == "__main__":
    main()
