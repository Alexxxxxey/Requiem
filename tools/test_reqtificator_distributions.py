#!/usr/bin/env python3
"""Verify release checksums, architecture and dependency-free executable formats."""

import argparse
import hashlib
import json
from pathlib import Path
import stat
import struct

from build_reqtificator import MARKER, ROOT, TARGETS, source_manifest


def check_binary(path, system, architecture):
    data = path.read_bytes()
    if system == "windows":
        assert data[:2] == b"MZ", f"Not a Windows executable: {path}"
        header = struct.unpack_from("<I", data, 0x3C)[0]
        assert data[header:header + 4] == b"PE\0\0", f"Missing PE header: {path}"
        machine = struct.unpack_from("<H", data, header + 4)[0]
        assert machine == {"amd64": 0x8664, "arm64": 0xAA64}[architecture], f"Wrong PE CPU: {path}"
    elif system == "linux":
        assert data[:6] == b"\x7fELF\x02\x01", f"Not a little-endian ELF64 executable: {path}"
        assert struct.unpack_from("<H", data, 18)[0] == {"amd64": 62, "arm64": 183}[architecture], f"Wrong ELF CPU: {path}"
        program_offset = struct.unpack_from("<Q", data, 32)[0]
        program_size, program_count = struct.unpack_from("<HH", data, 54)
        types = [struct.unpack_from("<I", data, program_offset + index * program_size)[0] for index in range(program_count)]
        assert 3 not in types, f"ELF requires an external dynamic interpreter: {path}"
    else:
        assert struct.unpack_from("<I", data)[0] == 0xFEEDFACF, f"Not a Mach-O64 executable: {path}"
        assert struct.unpack_from("<I", data, 4)[0] == {"amd64": 0x1000007, "arm64": 0x100000C}[architecture], f"Wrong Mach-O CPU: {path}"


def check_distribution(directory, target):
    system, architecture = target.split("-", 1)
    marker = json.loads((directory / MARKER).read_text())
    assert marker == {"builder": "Requiem Reqtificator", "target": target}, f"Wrong release marker: {directory}"
    assert json.loads((directory / "SOURCE_SHA256.json").read_text()) == source_manifest(), f"Release source differs from the checkout: {directory}"
    listed = {}
    for line in (directory / "SHA256SUMS.txt").read_text().splitlines():
        digest, name = line.split("  ", 1)
        assert name not in listed, f"Duplicate checksum entry: {name}"
        path = directory / name
        assert path.resolve().is_relative_to(directory.resolve()), f"Escaping checksum path: {name}"
        assert not path.is_symlink(), f"Release contains a symlink: {name}"
        assert hashlib.sha256(path.read_bytes()).hexdigest() == digest, f"Checksum mismatch: {name}"
        listed[name] = digest
    actual = {path.relative_to(directory).as_posix() for path in directory.rglob("*") if path.is_file() and path.name != "SHA256SUMS.txt"}
    assert set(listed) == actual, f"Checksum manifest mismatch: {directory}"
    executable = directory / ("Reqtificator.exe" if system == "windows" else "Reqtificator")
    check_binary(executable, system, architecture)
    suffix = {"windows": "cmd", "linux": "sh", "darwin": "command"}[system]
    launcher = directory / f"Run Reqtificator.{suffix}"
    assert launcher.is_file(), f"Missing launcher: {launcher}"
    if system == "windows":
        assert b'"%~dp0Reqtificator.exe" %*' in launcher.read_bytes(), "Windows launcher must preserve arguments"
    else:
        assert launcher.stat().st_mode & stat.S_IXUSR, f"Launcher not executable: {launcher}"
        assert executable.stat().st_mode & stat.S_IXUSR, f"Binary not executable: {executable}"
    assert (directory / "README.md").stat().st_size > 0
    assert b"Permission is hereby granted" in (directory / "licenses/gopher-lua.txt").read_bytes()
    assert b"Go Authors" in (directory / "licenses/go.txt").read_bytes()
    print(f"PASS {target}: executable architecture, launcher, licenses, all checksums")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT / "dist/reqtificator")
    parser.add_argument("--target", action="append", choices=TARGETS)
    args = parser.parse_args()
    for target in dict.fromkeys(args.target or TARGETS):
        check_distribution(args.root / target, target)


if __name__ == "__main__":
    main()
