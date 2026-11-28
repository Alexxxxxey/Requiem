#!/usr/bin/env python3
"""Isolated packager contracts; fake tool outputs do not claim a native build."""
import json
import os
from pathlib import Path
import plistlib
import stat
import tempfile
import unittest
import zipfile

import package_openmw_chargen_test as package


class FakeTools:
    def __init__(self):
        self.loads = ["/private/tmp/deps/libthing.1.dylib", "@rpath/QtCore.framework/Versions/Current/QtCore",
                      "/usr/lib/libSystem.B.dylib"]
        self.paths = ["/private/tmp/deps/lib", "@loader_path/temporary"]
        self.calls = []

    def __call__(self, arguments):
        args = [str(value) for value in arguments]
        self.calls.append(args)
        if args[0].endswith("lipo"):
            return "arm64"
        if args[:2] == ["/usr/bin/otool", "-L"]:
            return args[-1] + ":\n" + "\n".join("\t" + p + " (compatibility version 1.0.0, current version 1.0.0)" for p in self.loads)
        if args[:2] == ["/usr/bin/otool", "-l"]:
            return "\n".join("Load command 1\n cmd LC_RPATH\n cmdsize 48\n path " + p + " (offset 12)" for p in self.paths)
        if args[0].endswith("install_name_tool"):
            index = 1
            while index < len(args) - 1:
                action = args[index]
                if action == "-change":
                    old, new = args[index + 1:index + 3]
                    self.loads = [new if p == old else p for p in self.loads]
                    index += 3
                elif action == "-delete_rpath":
                    self.paths.remove(args[index + 1]); index += 2
                elif action == "-add_rpath":
                    self.paths.append(args[index + 1]); index += 2
                else:
                    raise AssertionError(args)
            binary = Path(args[-1])
            binary.write_bytes(binary.read_bytes() + b" relinked")
            return ""
        if args[0].endswith("codesign"):
            if "--verify" not in args:
                app = Path(args[-1])
                if app.is_file():
                    assert app.name == 'openmw-launcher' and '--identifier' in args
                    app.write_bytes(app.read_bytes() + b" standalone signed")
                    return ""
                binary = app / "Contents/MacOS/openmw"
                binary.write_bytes(binary.read_bytes() + b" signed")
                (app / "Contents/_CodeSignature/CodeResources").write_text("new signature")
            return ""
        if args[-1] == "--version":
            return "OpenMW version 0.51.0\nRevision: f4bec41444\n[12:34:56.001 *] Quitting peacefully."
        raise AssertionError(args)


class PackagerTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="requiem-package-contract-")
        self.root = Path(self.temp.name)
        self.base = self.root / "Base.app"
        for directory in ("MacOS", "Frameworks/QtCore.framework/Versions/A", "Resources", "_CodeSignature"):
            (self.base / "Contents" / directory).mkdir(parents=True, exist_ok=True)
        self.base_binary = self.base / "Contents/MacOS/openmw"
        self.base_binary.write_bytes(b"original engine")
        (self.base / "Contents/MacOS/openmw-launcher").write_bytes(b"original launcher")
        (self.base / "Contents/Resources/defaults.cfg").write_text("unchanged defaults")
        (self.base / 'Contents/Resources/resources').mkdir()
        (self.base / package.RESOURCE_VERSION_PATH).write_bytes(b'0.51.0\nbase-revision\nbase-revision\n')
        (self.base / 'Contents/Resources/resources/untouched.txt').write_text('unchanged asset')
        (self.base / "Contents/_CodeSignature/CodeResources").write_text("original signature")
        self.frameworks = self.base / "Contents/Frameworks"
        (self.frameworks / "libthing.1.2.dylib").write_bytes(b"exact ABI library")
        (self.frameworks / "libthing.1.dylib").symlink_to("libthing.1.2.dylib")
        (self.frameworks / "QtCore.framework/Versions/A/QtCore").write_bytes(b"exact Qt binary")
        (self.frameworks / "QtCore.framework/Versions/Current").symlink_to("A", target_is_directory=True)
        with (self.base / "Contents/Info.plist").open("wb") as handle:
            plistlib.dump({"CFBundleIdentifier": "org.openmw.openmw", "CFBundleExecutable": "openmw-launcher"}, handle)
        self.binary = self.root / "compiled/openmw"
        self.binary.parent.mkdir()
        self.binary.write_bytes(b"compiled " + b" ".join(package.REQUIRED_MARKERS))
        self.binary.chmod(0o755)
        self.source = self.root / "source"
        self.source.mkdir()
        (self.source / "LICENSE").write_text("upstream GNU GPL license fixture")
        self.companion = self.root / "companion"
        (self.companion / "scripts/Requiem").mkdir(parents=True)
        (self.companion / "scripts/Requiem/preview.lua").write_text("-- generated fixture")
        (self.companion / "README.md").write_text("load after Requiem")
        self.original = package.snapshot(self.base)
        self.original_binary = self.binary.read_bytes()

    def tearDown(self):
        self.assertEqual(package.snapshot(self.base), self.original, "base bundle was modified")
        self.assertEqual(self.binary.read_bytes(), self.original_binary, "compiled source binary was modified")
        self.temp.cleanup()

    def build(self, name="result", **kwargs):
        return package.package(self.binary, self.base, self.root / name, self.source,
                               expected_base_hash=package.sha256(self.base_binary),
                               runner=kwargs.pop("runner", FakeTools()), **kwargs)

    def test_full_scope_signing_and_reproducible_archives(self):
        tools = FakeTools()
        manifest = self.build(make_zip=True, companion_root=self.companion, runner=tools)
        output = self.root / "result"
        app = output / package.APP_NAME
        self.assertEqual(manifest["source_binary_sha256"], package.sha256(self.binary))
        self.assertEqual(manifest['schema'], 2)
        self.assertEqual(manifest['experiment'], 'world_selection_v1')
        self.assertEqual(manifest['required_capabilities'], {
            'ui.REQUIEM_CHARGEN_MODE_CLEANUP': 1, 'ui.REQUIEM_CHARGEN_APPEARANCE': 1,
            'ui._requiemChargenAppearance.version': 1, 'ui._requiemWorldTooltips.version': 1,
            'ui._requiemWorldTooltips.selectionVersion': 1, 'ui.REQUIEM_WORLD_SELECTION': 1})
        self.assertEqual(len(manifest['patches']), 5)
        self.assertNotEqual(manifest["packaged_binary_sha256"], manifest["source_binary_sha256"])
        self.assertEqual(manifest["validation"]["native_gameplay_ui"], "UNTESTED")
        self.assertIsNone(manifest['resource_version'])
        self.assertEqual(manifest['validation']['version'], 'OpenMW version 0.51.0\nRevision: f4bec41444')
        self.assertEqual(manifest["linking"]["rpaths"], [package.BUNDLED_RPATH])
        self.assertEqual(manifest["linking"]["libraries"][:2],
                         ["@rpath/libthing.1.2.dylib", "@rpath/QtCore.framework/Versions/A/QtCore"])
        with (app / "Contents/Info.plist").open("rb") as handle:
            plist = plistlib.load(handle)
        self.assertEqual(plist["CFBundleIdentifier"], package.APP_ID)
        self.assertEqual(package.APP_ID, 'org.openmw.requiem-ui-test.world-selection-v1')
        self.assertEqual(plist['CFBundleDisplayName'], 'OpenMW Requiem UI Test')
        self.assertEqual(plist["CFBundleExecutable"], "openmw")
        signs = [args for args in tools.calls if "--sign" in args]
        self.assertEqual(len(signs), 2)
        self.assertTrue(signs[0][-1].endswith('/Contents/MacOS/openmw-launcher'))
        self.assertEqual(Path(signs[1][-1]).name, package.APP_NAME)
        self.assertEqual(Path(signs[0][-1]).parents[2], Path(signs[1][-1]))
        self.assertTrue(all("--deep" not in args for args in signs))
        launcher = manifest['copied_launcher_signature']
        self.assertEqual(launcher['before_sha256'], package.sha256(self.base/'Contents/MacOS/openmw-launcher'))
        self.assertEqual(launcher['after_sha256'], package.sha256(app/'Contents/MacOS/openmw-launcher'))
        self.assertNotEqual(launcher['before_sha256'], launcher['after_sha256'])
        with zipfile.ZipFile(output / package.APP_ZIP) as archive:
            root = package.APP_NAME + "/Contents/"
            link = archive.getinfo(root + "Frameworks/libthing.1.dylib")
            self.assertTrue(stat.S_ISLNK(link.external_attr >> 16))
            self.assertEqual(archive.read(link), b"libthing.1.2.dylib")
            self.assertTrue(archive.getinfo(root + "MacOS/openmw").external_attr >> 16 & 0o111)
            for patch in package.PATCHES:
                self.assertEqual(archive.read(root + "Resources/RequiemUITest/" + patch.name), patch.read_bytes())
            self.assertEqual(json.loads(archive.read("manifest.json")), manifest)
            self.assertFalse(any("source/" in name or "compiled/" in name for name in archive.namelist()))
        with zipfile.ZipFile(output / package.COMPANION_ZIP) as archive:
            self.assertEqual(archive.namelist(), ["RequiemEngineUI/README.md", "RequiemEngineUI/scripts/Requiem/preview.lua"])
        self.build("second", make_zip=True, companion_root=self.companion)
        self.assertEqual(package.sha256(output / package.APP_ZIP), package.sha256(self.root / "second" / package.APP_ZIP))
        with self.assertRaisesRegex(ValueError, "new directory"):
            self.build()

    def test_missing_exact_library_aborts_without_artifact(self):
        tools = FakeTools()
        tools.loads[0] = "/private/tmp/deps/libthing.9.dylib"
        with self.assertRaisesRegex(ValueError, "Required library absent"):
            self.build(runner=tools)
        self.assertFalse((self.root / "result").exists())
        self.assertFalse(any("--sign" in args for args in tools.calls))

    def test_pin_and_scope_rejections(self):
        with self.assertRaisesRegex(ValueError, "pinned SHA-256"):
            package.package(self.binary, self.base, self.root / "result", self.source, runner=FakeTools())
        with self.assertRaisesRegex(ValueError, "overlap"):
            package.package(self.binary, self.base, self.base / "result", self.source, runner=FakeTools())
        self.assertFalse((self.base / "result").exists())

    def test_external_framework_link_rejected_before_copy(self):
        outside = self.root / "foreign.dylib"
        outside.write_text("foreign")
        link = self.frameworks / "external.dylib"
        link.symlink_to(outside)
        try:
            with self.assertRaisesRegex(ValueError, "escapes its app"):
                self.build()
        finally:
            link.unlink()
        self.assertFalse((self.root / "result").exists())

    def test_previous_cleanup_only_binary_is_rejected(self):
        self.binary.write_bytes(b'old engine ' + package.MARKER)
        try:
            tools = FakeTools()
            with self.assertRaisesRegex(ValueError, 'REQUIEM_CHARGEN_APPEARANCE'):
                self.build(runner=tools)
            self.assertEqual(tools.calls, [])
            self.assertFalse((self.root / 'result').exists())
        finally:
            self.binary.write_bytes(self.original_binary)

    def test_namespace_api_marker_is_required_beside_capabilities(self):
        self.binary.write_bytes(package.MARKER + b' ' + package.APPEARANCE_MARKER)
        try:
            with self.assertRaisesRegex(ValueError, '_requiemChargenAppearance'):
                self.build()
        finally:
            self.binary.write_bytes(self.original_binary)

    def test_old_two_patch_manifest_cannot_package_new_test(self):
        with self.assertRaisesRegex(ValueError, 'All five exact'):
            self.build(patches=package.PATCHES[:2])
        self.assertFalse((self.root / 'result').exists())

    def test_copied_framework_mutation_is_rejected(self):
        tools = FakeTools()
        def mutate_framework(args):
            result = tools(args)
            if '--sign' in args and Path(args[-1]).is_dir():
                (Path(args[-1])/'Contents/Frameworks/libthing.1.2.dylib').write_bytes(b'forbidden framework change')
            return result
        with self.assertRaisesRegex(ValueError, 'Unexpected copied bundle change'):
            self.build(runner=mutate_framework)
        self.assertFalse((self.root / 'result').exists())

    def test_explicit_generated_resource_version_is_copied_before_signing(self):
        stamp = self.root / 'generated-version'
        stamp.write_bytes(b'0.51.0\n\n\n')
        tools = FakeTools()
        observed = []
        def check_stamp(args):
            if '--sign' in args:
                target = Path(args[-1])
                app = target if target.is_dir() else target.parents[2]
                self.assertEqual((app / package.RESOURCE_VERSION_PATH).read_bytes(), stamp.read_bytes())
                observed.append(target.name)
            return tools(args)
        manifest = self.build(resource_version=stamp, make_zip=True, runner=check_stamp)
        output = self.root / 'result'
        copied = output / package.APP_NAME / package.RESOURCE_VERSION_PATH
        metadata = manifest['resource_version']
        self.assertEqual(metadata['source_sha256'], package.sha256(stamp))
        self.assertEqual(metadata['packaged_sha256'], package.sha256(copied))
        self.assertEqual(metadata['base_sha256'], package.sha256(self.base / package.RESOURCE_VERSION_PATH))
        self.assertNotEqual(metadata['base_sha256'], metadata['packaged_sha256'])
        self.assertEqual(observed, ['openmw-launcher', package.APP_NAME])
        with zipfile.ZipFile(output / package.APP_ZIP) as archive:
            self.assertEqual(archive.read(package.APP_NAME + '/' + package.RESOURCE_VERSION_PATH), stamp.read_bytes())
        self.assertEqual(stamp.read_bytes(), b'0.51.0\n\n\n')

    def test_invalid_resource_version_rejected_before_tools_or_output(self):
        stamp = self.root / 'invalid-version'
        for payload in (b'0.51.0\n', b'0.51.0\na\nb\nc\n', b'0.52.0\n\n\n',
                        b'0.51.0\n\x00\n\n', b'0.51.0\n\xff\n\n', b'0.51.0\n' + b'a' * 1024 + b'\n\n'):
            with self.subTest(payload=payload[:25]):
                stamp.write_bytes(payload)
                tools = FakeTools()
                with self.assertRaises(ValueError):
                    self.build(resource_version=stamp, runner=tools)
                self.assertEqual(tools.calls, [])
                self.assertFalse((self.root / 'result').exists())

    def test_resource_version_exception_does_not_allow_other_asset_mutation(self):
        stamp = self.root / 'generated-version'
        stamp.write_bytes(b'0.51.0\n\n\n')
        tools = FakeTools()
        def mutate_asset(args):
            result = tools(args)
            if '--sign' in args and Path(args[-1]).is_dir():
                (Path(args[-1])/'Contents/Resources/resources/untouched.txt').write_text('forbidden')
            return result
        with self.assertRaisesRegex(ValueError, 'Unexpected copied bundle change.*untouched.txt'):
            self.build(resource_version=stamp, runner=mutate_asset)
        self.assertFalse((self.root / 'result').exists())

    def test_copied_version_must_stay_exactly_equal_to_generated_stamp(self):
        stamp = self.root / 'generated-version'
        stamp.write_bytes(b'0.51.0\n\n\n')
        tools = FakeTools()
        def mutate_stamp(args):
            result = tools(args)
            if '--sign' in args and Path(args[-1]).is_dir():
                (Path(args[-1])/package.RESOURCE_VERSION_PATH).write_bytes(b'0.51.0\nforeign\nforeign\n')
            return result
        with self.assertRaisesRegex(ValueError, 'no longer matches the generated input'):
            self.build(resource_version=stamp, runner=mutate_stamp)
        self.assertFalse((self.root / 'result').exists())


if __name__ == "__main__":
    unittest.main()
