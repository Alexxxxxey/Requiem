#!/usr/bin/env python3
"""Build a flat-root install ZIP from this checkout, never from an old archive."""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def relative_package_path(value, label, *, allow_empty=False):
    """Keep manifest and Lua VFS paths inside their declared data roots."""
    if allow_empty and value == "":
        return ""
    if (not isinstance(value, str) or not value or "\\" in value or ":" in value or "\x00" in value
            or any(not part or part.startswith(".") for part in value.split("/"))):
        raise ValueError(f"Invalid {label}: {value!r}")
    return value


def collect_files():
    config = json.loads((ROOT / "tools/package_manifest.json").read_text())
    selected = set()
    for value in config["directories"] + config["files"]:
        relative_package_path(value, "package input")
        path = ROOT / value
        if not path.exists():
            raise ValueError(f"Missing package input: {value}")
        candidates = path.rglob("*") if path.is_dir() else [path]
        for item in candidates:
            relative = item.relative_to(ROOT)
            if any(part.startswith(".") or part in config["exclude_components"] for part in relative.parts):
                continue
            if item.suffix in config["exclude_suffixes"]:
                continue
            if item.is_symlink() or any(parent.is_symlink() for parent in item.parents if parent != ROOT):
                raise ValueError(f"Symlink is not a package input: {relative}")
            if item.is_file():
                selected.add(relative.as_posix())
    return sorted(selected)


def check_registration(names):
    config = json.loads((ROOT / "tools/package_manifest.json").read_text())
    roots = config.get("script_data_roots", [
        {"directory": "", "registration": "Requiem.omwscripts"},
    ])
    if not isinstance(roots, list) or not roots:
        raise ValueError("script_data_roots must contain at least one data root")
    packaged = set(names)
    paths, manifests = {}, set()
    for entry in roots:
        if not isinstance(entry, dict):
            raise ValueError(f"Invalid script data root: {entry!r}")
        directory = relative_package_path(entry.get("directory"), "script data root", allow_empty=True)
        registration = relative_package_path(entry.get("registration"), "registration file")
        if not registration.endswith(".omwscripts"):
            raise ValueError(f"Invalid registration file: {registration}")
        prefix = directory + "/" if directory else ""
        manifest = prefix + registration
        if manifest in manifests:
            raise ValueError(f"Duplicate registration file: {manifest}")
        manifests.add(manifest)
        if manifest not in packaged:
            raise ValueError(f"Registration file missing from package: {manifest}")
        for line in (ROOT / manifest).read_text().splitlines():
            line = line.split("#", 1)[0].strip()
            if not line:
                continue
            context, separator, path = line.partition(":")
            path = path.strip()
            if not context.strip() or not separator or not path.endswith(".lua"):
                raise ValueError(f"Invalid registration in {manifest}: {line}")
            relative_package_path(path, "registered VFS path")
            if path in paths:
                raise ValueError(f"Duplicate omwscripts path {path}: {paths[path]} and {manifest}")
            packaged_path = prefix + path
            if packaged_path not in packaged:
                raise ValueError(f"Registered script missing from package: {packaged_path} ({manifest})")
            paths[path] = manifest
    return len(paths)


def select_data_root(names, directory):
    """Export one declared optional data root with install paths at ZIP root."""
    relative_package_path(directory, "standalone data root")
    config = json.loads((ROOT / "tools/package_manifest.json").read_text())
    entry = next((e for e in config.get("script_data_roots", []) if e["directory"] == directory), None)
    if entry is None:
        raise ValueError(f"Not a declared optional data root: {directory}")
    prefix = directory + "/"
    selected = [name[len(prefix):] for name in names if name.startswith(prefix)]
    if entry["registration"] not in selected:
        raise ValueError("Standalone registration missing from package")
    count = sum(bool(line.split("#", 1)[0].strip())
                for line in (ROOT / directory / entry["registration"]).read_text().splitlines())
    return selected, ROOT / directory, count


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--name", help="ZIP basename, e.g. Requiem_PROPERTY_DEBUG_TEST.zip")
    parser.add_argument("--list", action="store_true", help="Print the manifest without creating a ZIP")
    parser.add_argument("--data-root", help="Export one optional data root declared in package_manifest.json")
    args = parser.parse_args()
    names = collect_files()
    count = check_registration(names)
    source_root = ROOT
    if args.data_root:
        names, source_root, count = select_data_root(names, args.data_root)
    if args.list:
        print("\n".join(names))
        print(f"{len(names)} files; {count} registered scripts")
        return
    if not args.name or Path(args.name).name != args.name or not args.name.endswith(".zip"):
        parser.error("--name must be a ZIP basename without directories")
    output = ROOT / "dist" / args.name
    output.parent.mkdir(exist_ok=True)
    if output.exists():
        parser.error(f"Refusing to replace existing archive: {output}")
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=output.parent, suffix=".tmp", delete=False) as handle:
            temporary = Path(handle.name)
        with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for name in names:
                # Stable order, timestamp and permissions; same inputs yield the same ZIP.
                info = zipfile.ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                info.create_system = 3
                info.external_attr = 0o100644 << 16
                archive.writestr(info, (source_root / name).read_bytes())
        with zipfile.ZipFile(temporary) as archive:
            if archive.testzip() is not None or archive.namelist() != names:
                raise ValueError("ZIP integrity/manifest check failed")
            for name in names:
                if archive.read(name) != (source_root / name).read_bytes():
                    raise ValueError(f"Checkout changed during packaging: {name}")
        temporary.rename(output)
        print(f"{output}\n{len(names)} files; {count} registrations; integrity and byte parity OK")
        print("SHA256 " + hashlib.sha256(output.read_bytes()).hexdigest())
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()


if __name__ == "__main__":
    main()
