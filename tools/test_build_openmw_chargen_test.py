#!/usr/bin/env python3
"""Focused build-helper tests: no downloads/configure/build or app/source writes."""
import difflib
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import build_openmw_chargen_test as build


class PreparationTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory(prefix='requiem-build-helper-test-')
        self.root = Path(self.temporary.name).resolve()
        self.source = self.root / 'source'
        self.source.mkdir()
        logs = self.root / 'logs'
        logs.mkdir()
        self.runner = build.Runner(logs)
        self.original = {name: f'original {name}\n' for name in ('one.cpp', 'two.hpp', 'three.cpp')}
        self.expected = {}
        for name, data in self.original.items():
            (self.source / name).write_text(data)
            self.expected[name] = ('file', hashlib.sha256(data.encode()).hexdigest())
        (self.source / 'unrelated.txt').write_text('unchanged unrelated source\n')
        self.expected['unrelated.txt'] = ('file', build.digest(self.source / 'unrelated.txt'))
        self.images = [dict(self.original)]
        self.prefixes = [{name: self.expected[name] for name in self.original}]
        self.groups = []
        for label, names in [('cleanup', ['one.cpp', 'two.hpp']), ('capability', ['three.cpp']),
                             ('appearance', ['one.cpp', 'three.cpp'])]:
            text = ''
            current = dict(self.images[-1])
            for name in names:
                before = current[name]
                after = before.replace('original', 'patched') if label != 'appearance' else before.replace('patched', 'appearance')
                text += f'diff --git a/{name} b/{name}\n'
                text += ''.join(difflib.unified_diff(before.splitlines(True), after.splitlines(True),
                    fromfile=f'a/{name}', tofile=f'b/{name}'))
                current[name] = after
            path = self.root / f'{label}.patch'
            path.write_text(text)
            self.groups.append((path, names))
            self.images.append(current)
            self.prefixes.append({name: ('file', hashlib.sha256(data.encode()).hexdigest()) for name, data in current.items()})

    def tearDown(self):
        self.temporary.cleanup()

    def prepare(self):
        return build.prepare_source(None, self.source, self.expected, self.groups, self.prefixes, self.runner)

    def test_applies_once_and_accepts_exact_existing_postimages(self):
        final = self.prepare()
        self.assertEqual(final, {**self.expected, **self.prefixes[-1]})
        before = {p.name: p.stat().st_mtime_ns for p in self.source.iterdir()}
        commands_before = len(self.runner.commands)
        self.prepare()
        self.assertEqual(before, {p.name: p.stat().st_mtime_ns for p in self.source.iterdir()})
        self.assertEqual(commands_before, len(self.runner.commands), 'Exact fully patched reuse needs no reverse/apply calls')

    def test_every_complete_ordered_prefix_is_accepted(self):
        for index, image in enumerate(self.images):
            with self.subTest(prefix=index):
                for name, data in image.items():
                    (self.source / name).write_text(data)
                self.runner.commands.clear()
                self.prepare()
                applied = [entry['command'][-1] for entry in self.runner.commands if '--check' not in entry['command']]
                self.assertEqual(applied, [str(p) for p, _ in self.groups[index:]])
                self.assertEqual(build.tree_manifest(self.source), {**self.expected, **self.prefixes[-1]})

    def test_capability_only_is_not_an_approved_prefix(self):
        (self.source / 'three.cpp').write_text(self.images[2]['three.cpp'])
        before = build.tree_manifest(self.source)
        with self.assertRaisesRegex(build.BuildError, 'no exact approved prefix'):
            self.prepare()
        self.assertEqual(build.tree_manifest(self.source), before)
        self.assertEqual(self.runner.commands, [])

    def test_mixed_approved_file_versions_are_rejected(self):
        for name, data in self.images[2].items():
            (self.source / name).write_text(data)
        # Half of patch3, with the overlap file still at patch2's postimage.
        (self.source / 'one.cpp').write_text(self.images[3]['one.cpp'])
        before = build.tree_manifest(self.source)
        with self.assertRaisesRegex(build.BuildError, 'no exact approved prefix'):
            self.prepare()
        self.assertEqual(build.tree_manifest(self.source), before)
        self.assertEqual(self.runner.commands, [])

    def test_untouched_tracked_source_file_is_validated_before_patch(self):
        (self.source / 'unrelated.txt').write_text('foreign tracked change')
        with self.assertRaisesRegex(build.BuildError, 'unrelated.txt'):
            self.prepare()
        self.assertEqual(self.runner.commands, [])

    def test_generated_prefixes_preserve_overlapping_postimages(self):
        hashes = {name: self.expected[name][1] for name in self.original}
        blobs = {name: data.encode() for name, data in self.original.items()}
        with patch.object(build, 'ORIGINAL_HASHES', hashes), patch.object(build, 'PATCHES', tuple(p for p, _ in self.groups)):
            groups, prefixes = build.expected_patches(blobs, self.runner)
        self.assertEqual(groups, self.groups)
        self.assertEqual(prefixes, self.prefixes)
        self.assertNotEqual(prefixes[1]['one.cpp'], prefixes[3]['one.cpp'])
        self.assertNotEqual(prefixes[2]['three.cpp'], prefixes[3]['three.cpp'])

    def test_refuses_partial_patch_before_other_writes(self):
        (self.source / 'one.cpp').write_text('patched one.cpp\n')
        with self.assertRaisesRegex(build.BuildError, 'Partial or foreign'):
            self.prepare()
        self.assertEqual((self.source / 'three.cpp').read_text(), self.original['three.cpp'])
        self.assertEqual(self.runner.commands, [])

    def test_refuses_unrelated_changes_and_additional_files(self):
        (self.source / 'extra.txt').write_text('unapproved')
        with self.assertRaisesRegex(build.BuildError, 'extra.txt'):
            self.prepare()
        self.assertEqual((self.source / 'one.cpp').read_text(), self.original['one.cpp'])
        (self.source / 'extra.txt').unlink()
        (self.source / 'three.cpp').write_text('unapproved')
        with self.assertRaises(build.BuildError):
            self.prepare()

    def test_symlink_is_not_a_regular_source_file(self):
        (self.source / 'one.cpp').unlink()
        (self.source / 'one.cpp').symlink_to(self.source / 'two.hpp')
        with self.assertRaises(build.BuildError):
            self.prepare()

    def test_download_uses_system_tls_and_checks_before_rename(self):
        destination = self.root / 'archive.zip'
        payload = b'verified archive'
        sha = hashlib.sha512(payload).hexdigest()

        def curl(command, label):
            self.assertEqual(command[0], '/usr/bin/curl')
            self.assertIn('--tlsv1.2', command)
            self.assertNotIn('--insecure', command)
            self.assertNotIn('-k', command)
            Path(command[command.index('--output') + 1]).write_bytes(payload)

        with patch.object(self.runner, 'run', side_effect=curl) as call:
            build.download(destination, 'https://example.invalid/archive.zip', sha, 'sha512', self.runner)
            build.download(destination, 'https://example.invalid/archive.zip', sha, 'sha512', self.runner)
            self.assertEqual(call.call_count, 1)
        destination.write_bytes(b'corrupt')
        with patch.object(self.runner, 'run') as call:
            with self.assertRaisesRegex(build.BuildError, 'hash/type mismatch'):
                build.download(destination, 'https://example.invalid/archive.zip', sha, 'sha512', self.runner)
            call.assert_not_called()

    def test_failed_download_is_retained_and_not_retried_implicitly(self):
        destination = self.root / 'bad.zip'

        def corrupt(command, label):
            Path(command[command.index('--output') + 1]).write_bytes(b'wrong bytes')

        with patch.object(self.runner, 'run', side_effect=corrupt) as call:
            for _ in range(2):
                with self.assertRaises(build.BuildError):
                    build.download(destination, 'https://example.invalid/archive.zip', '0' * 64, 'sha256', self.runner)
            self.assertEqual(call.call_count, 1)
        self.assertFalse(destination.exists())
        self.assertTrue(destination.with_name('bad.zip.part').is_file())

    def test_configure_is_relocatable_and_matches_recorded_first_build(self):
        work = self.root / 'different location'
        source = work / 'source-unpacked' / f'openmw-{build.REVISION}'
        deps = work / 'dependencies' / build.DEPS_FOLDER
        prefix = deps / 'installed' / build.TRIPLET
        fetched = {name: work / 'fetched' / item['folder'] for name, item in build.FETCHED.items()}
        command = build.configure_command(work, source, deps, prefix, fetched,
            work / 'venv/bin/cmake', work / 'venv/bin/ninja')
        self.assertIn('-DOPENMW_UNITY_BUILD=OFF', command)
        self.assertNotIn('-Dcollada_dom_DIR=', ' '.join(command))
        self.assertNotIn('/private/tmp/requiem-openmw-chargen-test', ' '.join(command))
        recorded = Path('/private/tmp/requiem-openmw-chargen-test/configure-command.json')
        if recorded.is_file():
            exact = json.loads(recorded.read_text())
            relocated = [s.replace('/private/tmp/requiem-openmw-chargen-test', str(work)) for s in exact]
            self.assertEqual(command, relocated)

    def test_reused_dependency_payload_must_match_official_extraction(self):
        def extract(command, label, folder):
            root = Path(folder) / build.DEPS_FOLDER
            (root / 'scripts/buildsystems').mkdir(parents=True)
            (root / 'scripts/buildsystems/vcpkg.cmake').write_text('official toolchain\n')
            (root / 'installed' / build.TRIPLET).mkdir(parents=True)
            return ''

        with patch.object(build, 'download'), patch.object(self.runner, 'run', side_effect=extract):
            dependency, _ = build.prepare_dependencies(self.root, Path('/mock/cmake'), self.runner)
            build.prepare_dependencies(self.root, Path('/mock/cmake'), self.runner)
            toolchain = dependency / 'scripts/buildsystems/vcpkg.cmake'
            toolchain.write_text('foreign cache mutation')
            with self.assertRaisesRegex(build.BuildError, 'Unapproved files/changes'):
                build.prepare_dependencies(self.root, Path('/mock/cmake'), self.runner)
            self.assertEqual(toolchain.read_text(), 'foreign cache mutation')

    def test_reused_fetched_payload_is_compared_with_hash_checked_zip(self):
        archive = self.root / 'sample.zip'
        with zipfile.ZipFile(archive, 'w') as zf:
            zf.writestr('sample-revision/CMakeLists.txt', 'official source\n')
        pin = {'url': 'https://example.invalid/sample.zip', 'sha512': build.digest(archive, 'sha512'),
               'folder': 'sample-revision'}
        (self.source / 'extern').mkdir()
        (self.source / 'extern/CMakeLists.txt').write_text(
            f'FetchContent_Declare(sample\n URL {pin["url"]}\n URL_HASH SHA512={pin["sha512"]}\n )\n')
        with patch.object(build, 'FETCHED', {'sample': pin}):
            paths = build.prepare_fetched(self.root, self.source, self.runner)
            build.prepare_fetched(self.root, self.source, self.runner)
            (paths['sample'] / 'CMakeLists.txt').write_text('foreign cache mutation')
            with self.assertRaisesRegex(build.BuildError, 'Unapproved files/changes'):
                build.prepare_fetched(self.root, self.source, self.runner)


class PinnedInputTest(unittest.TestCase):
    def test_exact_archive_and_patch_postimages_without_touching_build_source(self):
        archive = Path('/private/tmp/requiem-openmw-chargen-test/openmw-f4bec41444.tar.gz')
        if not archive.is_file():
            self.skipTest('Optional pinned source cache is unavailable; no network used')
        self.assertEqual(build.digest(archive), build.SOURCE_SHA256)
        expected, blobs = build.source_archive_manifest(archive)
        self.assertEqual({name: expected[name][1] for name in blobs}, build.ORIGINAL_HASHES)
        with tempfile.TemporaryDirectory(prefix='requiem-build-pinned-input-') as directory:
            runner = build.Runner(Path(directory))
            groups, prefixes = build.expected_patches(blobs, runner)
            self.assertEqual(len(groups), 5)
            self.assertEqual(len(prefixes), 6)
            self.assertEqual(set(prefixes[-1]), set(build.ORIGINAL_HASHES))
            self.assertEqual(prefixes[0], {name: expected[name] for name in build.ORIGINAL_HASHES})
            self.assertTrue(all(expected[name] != prefixes[-1][name] for name in prefixes[-1]))
            self.assertNotEqual(prefixes[2]['apps/openmw/mwlua/uibindings.cpp'],
                                prefixes[3]['apps/openmw/mwlua/uibindings.cpp'])


if __name__ == '__main__':
    unittest.main()
