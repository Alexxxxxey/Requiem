#!/usr/bin/env python3
"""Package the isolated arm64 chargen engine; never alter the installed app.

The base bundle supplies its existing resources/frameworks. The copied openmw
is replaced/relinked; the copied former launcher/main is re-signed against the
changed app identity. No build dependencies enter the archive.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import stat
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
APP_NAME = "OpenMW Requiem UI Test.app"
APP_ID = "org.openmw.requiem-ui-test.world-selection-v1"
TARGET = "f4bec41444"
BASE_BINARY_SHA256 = "a596bbc0fc1482e7ee805e586f97b1a37c23f4d4616303277dc48471834a5008"
PATCHES = tuple(ROOT / "tools/patches" / name for name in (
    "openmw-0.51-chargen-mode-cleanup.patch",
    "openmw-0.51-chargen-cleanup-capability.patch",
    "openmw-0.51-chargen-appearance.patch",
    "openmw-0.51-world-tooltips.patch",
    "openmw-0.51-world-selection.patch",
))
BUNDLED_RPATH = "@executable_path/../Frameworks"
MARKER = b"REQUIEM_CHARGEN_MODE_CLEANUP"
APPEARANCE_MARKER = b"REQUIEM_CHARGEN_APPEARANCE"
APPEARANCE_API_MARKER = b"_requiemChargenAppearance"
REQUIRED_MARKERS = (MARKER, APPEARANCE_MARKER, APPEARANCE_API_MARKER, b"REQUIEM_WORLD_TOOLTIPS", b"_requiemWorldTooltips", b"REQUIEM_WORLD_SELECTION", b"setSelectionPoint")
APP_ZIP = "OpenMW_Requiem_UI_Test_macOS_arm64.zip"
COMPANION_ZIP = "Requiem_Engine_UI_Companion.zip"
RESOURCE_VERSION_PATH = "Contents/Resources/resources/version"
NOTICE = """OpenMW Requiem UI Test — macOS arm64

Отдельная экспериментальная сборка OpenMW f4bec41444 world_selection_v1 с пятью приложенными
патчами. Приложение запускает тестовый движок напрямую. Установленная OpenMW
не изменена; данные игры, настройки профиля и сохранения в архив не входят.
Применение патчей и проверка --version не подтверждают поведение меню в игре:
native gameplay/UI UNTESTED. Дополнение Requiem Engine UI распространяется
отдельным архивом; порядок подключения описан в его README.md.

Separate experimental OpenMW f4bec41444 world_selection_v1 build with five included patches.
The app launches the test engine directly. The installed OpenMW is unchanged;
game data, user settings and saves are not included. --version/signature checks
do not establish in-game UI correctness: native gameplay/UI UNTESTED.
The optional Requiem Engine UI companion has its own archive and README.md.

LICENSE and exact patches: app Contents/Resources/RequiemUITest/.
Provenance and validation hashes: manifest.json.
"""


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def resource_version_data(path):
    """Validate only the small generated version stamp, never an asset tree."""
    path = Path(path)
    if not path.is_file() or path.stat().st_size > 1024:
        raise ValueError("Resource version stamp must be a regular file of at most 1024 bytes")
    data = path.read_bytes()
    try:
        lines = data.decode("ascii").splitlines()
    except UnicodeDecodeError as error:
        raise ValueError("Resource version stamp must be plain ASCII text") from error
    if (len(lines) != 3 or not lines[0].startswith("0.51")
            or any(value not in (10, 13) and not 32 <= value <= 126 for value in data)):
        raise ValueError("Resource version stamp must contain three plaintext lines starting with 0.51")
    return data


def run(arguments):
    # A developer's DYLD overrides must not conceal an unbundled dependency.
    environment = {k: v for k, v in os.environ.items() if not k.startswith("DYLD_")}
    completed = subprocess.run([str(a) for a in arguments], check=True,
                               capture_output=True, text=True, env=environment, timeout=60)
    return completed.stdout.strip()


def libraries(output):
    return [line.strip().split(" (compatibility version", 1)[0]
            for line in output.splitlines() if " (compatibility version" in line]


def rpaths(output):
    result, pending = [], False
    for line in output.splitlines():
        if line.strip() == "cmd LC_RPATH":
            pending = True
        elif pending and line.strip().startswith("path "):
            match = re.fullmatch(r"\s*path (.+) \(offset \d+\)\s*", line)
            if not match:
                raise ValueError(f"Cannot parse LC_RPATH: {line}")
            if match[1] not in result:
                result.append(match[1])
            pending = False
    return result


def entries(root):
    """Enumerate symlink objects without traversing their directory targets."""
    root = Path(root)
    result = []
    for directory, dirs, files in os.walk(root, followlinks=False):
        result.extend(Path(directory) / name for name in dirs + files)
    return sorted(result, key=lambda p: p.relative_to(root).as_posix())


def snapshot(root):
    result = {}
    for item in entries(root):
        key = item.relative_to(root).as_posix()
        if item.is_symlink():
            result[key] = ("link", os.readlink(item))
        elif item.is_file():
            result[key] = ("file", stat.S_IMODE(item.stat().st_mode), sha256(item))
        elif not item.is_dir():
            raise ValueError(f"Unsupported bundle entry: {item}")
    return result


def check_links(root):
    root = Path(root).resolve()
    for item in entries(root):
        if item.is_symlink():
            target = item.resolve(strict=True)
            if not target.is_relative_to(root):
                raise ValueError(f"Bundle symlink escapes its app: {item} -> {target}")
            if os.path.isabs(os.readlink(item)):
                raise ValueError(f"Absolute bundle symlink is not relocatable: {item}")


def bundled_library(reference, frameworks):
    """Resolve an exact existing name, never guess a different ABI/version."""
    if reference.startswith(("/System/Library/", "/usr/lib/")):
        return reference
    parts = Path(reference).parts
    framework = next((i for i, part in enumerate(parts) if part.endswith(".framework")), None)
    relative = Path(*parts[framework:]) if framework is not None else Path(reference).name
    frameworks = Path(frameworks).resolve()
    candidate = frameworks / relative
    if not candidate.is_file():
        raise ValueError(f"Required library absent from copied Frameworks: {reference} ({candidate})")
    resolved = candidate.resolve(strict=True)
    if not resolved.is_relative_to(frameworks):
        raise ValueError(f"Library escapes copied Frameworks: {reference}")
    return "@rpath/" + resolved.relative_to(frameworks).as_posix()


def relink(binary, frameworks, runner=run):
    before = libraries(runner(["/usr/bin/otool", "-L", binary]))
    if not before:
        raise ValueError("No Mach-O library load commands found")
    changes = [(old, bundled_library(old, frameworks)) for old in before]
    old_rpaths = rpaths(runner(["/usr/bin/otool", "-l", binary]))
    command = ["/usr/bin/install_name_tool"]
    for old, new in changes:
        if old != new:
            command.extend(["-change", old, new])
    for old in old_rpaths:
        command.extend(["-delete_rpath", old])
    command.extend(["-add_rpath", BUNDLED_RPATH, binary])
    runner(command)
    final = libraries(runner(["/usr/bin/otool", "-L", binary]))
    final_rpaths = rpaths(runner(["/usr/bin/otool", "-l", binary]))
    if final != [new for _, new in changes] or final_rpaths != [BUNDLED_RPATH]:
        raise ValueError("Relink verification failed: stale library reference or rpath")
    return {"libraries": final, "rpaths": final_rpaths,
            "changes": [{"from": old, "to": new} for old, new in changes if old != new]}


def write_zip(output, root, selected, prefix=""):
    """Stable ZIP metadata, retaining executable bits and relative symlinks."""
    root, output = Path(root), Path(output)
    if output.exists():
        raise ValueError(f"Refusing to replace archive: {output}")
    selected = sorted(set(Path(p) for p in selected), key=lambda p: p.relative_to(root).as_posix())
    with zipfile.ZipFile(output, "x", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for item in selected:
            name = prefix + item.relative_to(root).as_posix()
            mode = item.lstat().st_mode
            if stat.S_ISLNK(mode):
                data = os.fsencode(os.readlink(item))
            elif stat.S_ISDIR(mode):
                name += "/"
                data = b""
            elif stat.S_ISREG(mode):
                data = item.read_bytes()
            else:
                raise ValueError(f"Unsupported ZIP input: {item}")
            info = zipfile.ZipInfo(name, (2020, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = mode << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, data)
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None:
            raise ValueError(f"ZIP integrity check failed: {output}")


def package(binary, base_app, out, source_root, *, entitlements=None,
            make_zip=False, companion_root=None, resource_version=None, runner=run,
            expected_base_hash=BASE_BINARY_SHA256, patches=PATCHES):
    binary, base_app, out, source_root = [Path(p).resolve() for p in (binary, base_app, out, source_root)]
    if out.exists():
        raise ValueError(f"Output must be a new directory: {out}")
    if out.is_relative_to(base_app) or out.is_relative_to(source_root) or binary.is_relative_to(out):
        raise ValueError("Output must not overlap source inputs or the installed app")
    if not binary.is_file() or not base_app.is_dir() or not (source_root / "LICENSE").is_file():
        raise ValueError("Missing compiled binary, base app or explicit source-root/LICENSE")
    resource_version = Path(resource_version).resolve() if resource_version is not None else None
    version_stamp = resource_version_data(resource_version) if resource_version is not None else None
    version_stamp_sha = hashlib.sha256(version_stamp).hexdigest() if version_stamp is not None else None
    if not all(Path(p).is_file() for p in patches) or len(patches) != len(PATCHES):
        raise ValueError("All five exact UI experiment patches must be present")
    base_binary = base_app / "Contents/MacOS/openmw"
    if sha256(base_binary) != expected_base_hash:
        raise ValueError("Installed base openmw does not match the pinned SHA-256")
    binary_bytes = binary.read_bytes()
    for marker in REQUIRED_MARKERS:
        if marker not in binary_bytes:
            raise ValueError(f"Compiled binary lacks required capability/API marker: {marker.decode()}")
    architecture = runner(["/usr/bin/lipo", "-archs", binary]).split()
    if architecture != ["arm64"]:
        raise ValueError(f"Expected the isolated arm64-only build, got {architecture}")
    if entitlements is not None:
        entitlements = Path(entitlements).resolve()
        with entitlements.open("rb") as handle:
            if not isinstance(plistlib.load(handle), dict):
                raise ValueError("Entitlements must be a plist dictionary")
    companion = Path(companion_root).resolve() if companion_root is not None else None
    if companion is not None and (not make_zip or not companion.is_dir()):
        raise ValueError("--companion-root requires an existing directory and --zip")
    if companion is not None and (out.is_relative_to(companion) or companion.is_relative_to(out)):
        raise ValueError("Output and companion source must not overlap")

    source_hash = sha256(binary)
    base_snapshot = snapshot(base_app)
    check_links(base_app)
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".requiem-ui-package-", dir=out.parent) as temporary:
        staging = Path(temporary) / "distribution"
        staging.mkdir()
        app = staging / APP_NAME
        shutil.copytree(base_app, app, symlinks=True)
        replacement = app / "Contents/MacOS/openmw"
        replacement.unlink()  # Never write through a copied executable symlink.
        shutil.copy2(binary, replacement)
        replacement.chmod(0o755)
        linking = relink(replacement, app / "Contents/Frameworks", runner)
        plist_path = app / "Contents/Info.plist"
        with plist_path.open("rb") as handle:
            plist = plistlib.load(handle)
        plist.update(CFBundleIdentifier=APP_ID, CFBundleName="OpenMW Requiem UI Test",
                     CFBundleDisplayName="OpenMW Requiem UI Test", CFBundleExecutable="openmw")
        with plist_path.open("wb") as handle:
            plistlib.dump(plist, handle, sort_keys=True)
        version_metadata = None
        if version_stamp is not None:
            version_target = app / RESOURCE_VERSION_PATH
            if not version_target.is_file() or version_target.is_symlink():
                raise ValueError("Expected the copied base resource version stamp to be a regular file")
            original_stamp_sha = sha256(version_target)
            # A tarball build has no git hashes, unlike the installed bundle.
            # Match its GENERATED version metadata before signing. This does
            # not replace resources, scripts or any other base-game assets.
            version_target.write_bytes(version_stamp)
            version_metadata = {"path": RESOURCE_VERSION_PATH,
                                "source_sha256": version_stamp_sha,
                                "packaged_sha256": sha256(version_target),
                                "base_sha256": original_stamp_sha}
        provenance = app / "Contents/Resources/RequiemUITest"
        provenance.mkdir()
        shutil.copy2(source_root / "LICENSE", provenance / "LICENSE")
        for patch in patches:
            shutil.copy2(patch, provenance / Path(patch).name)
        launcher = app / "Contents/MacOS/openmw-launcher"
        if not launcher.is_file() or launcher.is_symlink():
            raise ValueError("Expected a regular copied openmw-launcher executable")
        launcher_before = sha256(launcher)
        # The base launcher was the old bundle main executable: its signature
        # sealed the original Info.plist. Now it is a nested standalone tool,
        # so refresh only this copied signature before sealing the new app.
        runner(["/usr/bin/codesign", "--force", "--sign", "-", "--timestamp=none",
                "--identifier", APP_ID + ".launcher", launcher])
        command = ["/usr/bin/codesign", "--force", "--sign", "-", "--timestamp=none"]
        if entitlements is not None:
            command.extend(["--entitlements", entitlements])
        # Signing the app signs its new main executable. Do not use --deep to
        # re-sign or mutate copied framework/library/launcher executables.
        runner(command + [app])
        runner(["/usr/bin/codesign", "--verify", "--deep", "--strict", app])
        runner(["/usr/bin/codesign", "--verify", "--strict", replacement])
        version_output = runner([replacement, "--version"])
        # Normal shutdown also emits clocked debug lines. Keep only stable
        # version evidence so identical inputs still produce identical ZIPs.
        version = "\n".join(line.strip() for line in version_output.splitlines()
                            if line.startswith(("OpenMW version ", "Revision:")))
        if not version.startswith("OpenMW version 0.51"):
            raise ValueError(f"Unexpected engine --version output: {version_output!r}")
        check_links(app)
        copied_snapshot = snapshot(app)
        if version_metadata is not None and sha256(app / RESOURCE_VERSION_PATH) != version_stamp_sha:
            raise ValueError("Copied resource version stamp no longer matches the generated input")
        allowed = {"Contents/MacOS/openmw", "Contents/MacOS/openmw-launcher",
                   "Contents/Info.plist", "Contents/_CodeSignature/CodeResources"}
        if version_stamp is not None:
            allowed.add(RESOURCE_VERSION_PATH)
        for name in base_snapshot.keys() | copied_snapshot.keys():
            if name in allowed or name.startswith("Contents/Resources/RequiemUITest/"):
                continue
            if base_snapshot.get(name) != copied_snapshot.get(name):
                raise ValueError(f"Unexpected copied bundle change outside test scope: {name}")
        manifest = {
            "schema": 2, "experiment": "world_selection_v1", "openmw_revision": TARGET, "app_name": APP_NAME, "app_id": APP_ID,
            "required_capabilities": {"ui.REQUIEM_CHARGEN_MODE_CLEANUP": 1,
                                      "ui.REQUIEM_CHARGEN_APPEARANCE": 1,
                                      "ui._requiemWorldTooltips.version": 1,
                                      "ui._requiemWorldTooltips.selectionVersion": 1,
                                      "ui.REQUIEM_WORLD_SELECTION": 1,
                                      "ui._requiemChargenAppearance.version": 1},
            "base_binary_sha256": expected_base_hash, "pinned_base_binary_sha256": BASE_BINARY_SHA256,
            "source_binary_sha256": source_hash, "packaged_binary_sha256": sha256(replacement),
            "copied_launcher_signature": {"path": "Contents/MacOS/openmw-launcher",
                                           "before_sha256": launcher_before, "after_sha256": sha256(launcher)},
            "architecture": architecture, "linking": linking,
            "license_sha256": sha256(provenance / "LICENSE"),
            "patches": [{"name": Path(p).name, "sha256": sha256(p)} for p in patches],
            "entitlements_sha256": sha256(entitlements) if entitlements else None,
            "resource_version": version_metadata,
            "validation": {"version": version, "codesign_verify": "PASS",
                           "copied_dependencies_unchanged": True, "native_gameplay_ui": "UNTESTED"},
            "scope": "Five patches: native chargen cleanup/capability, queued early appearance API, world-tooltip lease and scoped third-person interaction ray; separate test app; copied former main launcher re-signed; no installed app, profile or save edits",
        }
        if companion is not None:
            companion_files = []
            for item in entries(companion):
                relative = item.relative_to(companion)
                if any(p.startswith(".") or p == "__pycache__" for p in relative.parts):
                    continue
                if item.is_symlink():
                    raise ValueError(f"Companion source must not contain symlinks: {item}")
                if item.is_file():
                    companion_files.append(item)
            if not companion_files:
                raise ValueError("Companion has no package files")
            manifest["companion"] = [{"path": p.relative_to(companion).as_posix(), "sha256": sha256(p)}
                                     for p in companion_files]
            write_zip(staging / COMPANION_ZIP, companion, companion_files, prefix="RequiemEngineUI/")
        (staging / "manifest.json").write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
        (staging / "README.txt").write_text(NOTICE)
        if make_zip:
            write_zip(staging / APP_ZIP, staging, [app, *entries(app), staging / "manifest.json", staging / "README.txt"])
        if sha256(binary) != source_hash or snapshot(base_app) != base_snapshot:
            raise ValueError("A read-only source input changed during packaging")
        if resource_version is not None and sha256(resource_version) != version_stamp_sha:
            raise ValueError("The generated source resource version stamp changed during packaging")
        staging.rename(out)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True, type=Path)
    parser.add_argument("--base-app", type=Path, default=Path("/Applications/OpenMW.app"))
    parser.add_argument("--out", required=True, type=Path, help="New distribution directory")
    parser.add_argument("--source-root", required=True, type=Path, help="Exact upstream checkout/archive tree containing LICENSE")
    parser.add_argument("--entitlements", type=Path, help="Optional explicit main-executable entitlements plist")
    parser.add_argument("--resource-version", type=Path,
                        help="Exact generated Resources/resources/version stamp from the compiled app; metadata only")
    parser.add_argument("--zip", action="store_true", dest="make_zip")
    parser.add_argument("--companion-root", type=Path, help="Optional separate extras/requiem_engine_ui ZIP; requires --zip")
    args = parser.parse_args()
    try:
        manifest = package(**vars(args))
    except subprocess.CalledProcessError as error:
        details = (error.stderr or error.stdout or "").strip()
        parser.exit(1, f"Packaging failed: {error}\n{details}\n")
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Packaging failed: {error}\n")
    print(f"Created {args.out / APP_NAME}\n{manifest['validation']['version']}")
    print(f"Native gameplay/UI: UNTESTED; packaged engine SHA256 {manifest['packaged_binary_sha256']}")
    for name in (APP_ZIP, COMPANION_ZIP):
        archive = args.out / name
        if archive.is_file():
            print(f"{archive}\nSHA256 {sha256(archive)}")


if __name__ == "__main__":
    main()
