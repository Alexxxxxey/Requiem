#!/usr/bin/env python3
"""Build the isolated macOS ARM64 chargen test engine; never install or launch it.

Requires macOS/Apple command-line developer tools, Python >=3.12, system curl,
git and internet access. Everything downloaded, extracted or built stays under
--work-root. The default build tools are installed into that directory's venv;
--cmake and --ninja together use explicitly supplied, version-checked tools.
--prepare-only prepares and verifies inputs and records the configure/build
commands without configuring or compiling. No active app/profile is modified.
"""
import argparse
import datetime
import fcntl
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import subprocess
import sys
import tarfile
import tempfile
import venv
import zipfile

ROOT = Path(__file__).resolve().parents[1]
REVISION = 'f4bec41444'
SOURCE_URL = f'https://codeload.github.com/OpenMW/openmw/tar.gz/{REVISION}'
SOURCE_SHA256 = '364306d8d20c52a019c3a90ca2f1028e32c97341e2927a4e7828cce69ab0b1b4'
DEPS_URL = 'https://github.com/OpenMW/openmw-deps-build/releases/download/2026-02-24/vcpkg-arm64-osx-dynamic-2026-02-24.7z'
DEPS_SHA512 = '7769233294a468f8d0c44301bb313ffc23a58fb3aa6b8c017a6aaa8714eab97e16220bd6468f4c145c72bc0b4bb79ca2d767c95cc2f65f39605e9b280c74685e'
DEPS_FOLDER = 'vcpkg-arm64-osx-dynamic-8306cb2556b92c9bb891b13f4769889838fe3c10'
TRIPLET = 'arm64-osx-dynamic'
CMAKE_VERSION, NINJA_VERSION = '4.4.4', '1.13.2'
PATCHES = (
    ROOT / 'tools/patches/openmw-0.51-chargen-mode-cleanup.patch',
    ROOT / 'tools/patches/openmw-0.51-chargen-cleanup-capability.patch',
    ROOT / 'tools/patches/openmw-0.51-chargen-appearance.patch',
    ROOT / 'tools/patches/openmw-0.51-world-tooltips.patch',
    ROOT / 'tools/patches/openmw-0.51-world-selection.patch',
)
ORIGINAL_HASHES = {
    'apps/openmw/mwworld/player.cpp': 'add922f524d580bd286cbc94d34b52d2ce1b4592df7676c2cef32829440a630f',
    'apps/openmw/mwworld/worldimp.cpp': '47317253566b480ba7ad9da9dc10f99f4626352fb36f6a2d5ed0cbeb0f813bc9',
    'apps/openmw/mwlua/uibindings.hpp': 'e29d20bd9abcf8dc9e38abf4d77028cccb12332c6550668dd83e691661aa7f94',
    'apps/openmw/mwgui/tooltips.hpp': '52d85a8b73fc0a3dd9699b6b85632552e3823d8b19fab9c924e0ba0b2fdd4cd1',
    'apps/openmw/mwgui/tooltips.cpp': '28319935203f736d321413ae9a6ae2fdd0f473581ef2b7daed085f17337cbedd',
    'apps/openmw/mwbase/mechanicsmanager.hpp': 'a71f4e5c268d58df0904126bb9b3c7232007fc9b9b8f7f5684b53c247d68f564',
    'apps/openmw/mwbase/windowmanager.hpp': 'bdb3f089e942f8ba69c1d111daa0129f195d4014496b03614641da4d63018c2a',
    'apps/openmw/mwgui/charactercreation.hpp': '1843b8de3d45d928585022d15f46ce9fc04518b8d4678b94f583f8e0d6ec0e91',
    'apps/openmw/mwgui/charactercreation.cpp': 'ff6542406261972a03d12f9cfc36f8ccdd1eda188ec510a3e9cde13a51717536',
    'apps/openmw/mwgui/windowmanagerimp.cpp': '2de737bc59944705ad605c1272558642aaf569006cfd88cdee0fb2453266fd2a',
    'apps/openmw/mwgui/windowmanagerimp.hpp': 'c7f2caf2eba7f6baea3a9f096763189ac73e64bacd3d4e8cad6bee7565ac5e5b',
    'apps/openmw/mwlua/uibindings.cpp': '2c3f57a2b6ca17d20f1c6b44a7eae4dc14bc66c157e718773937926f6b96fed5',
    'apps/openmw/mwlua/luamanagerimp.hpp': '58dd32fb2459926debf27b05f5cce84a9f1ad3b0d377499a08bf61e1641cb306',
    'apps/openmw/mwlua/luamanagerimp.cpp': 'e5737bd2833a0eb5486f0f1a195d83168a8c75b3a5477fa2ddc0c5de4bb09b7a',
    'apps/openmw/mwmechanics/mechanicsmanagerimp.cpp': '7b729bc26f0ef59cf27ac267120a02497bd4a349eab92b9909dc3084d3f34dc5',
    'apps/openmw/mwmechanics/mechanicsmanagerimp.hpp': '3de8996b92913911ba460b46d3a405d9e6a5dc075e092a6886cbce35e18b9b1f',
}
FETCHED = {
    'recastnavigation': {
        'url': 'https://github.com/OpenMW/recastnavigation/archive/03259f3287ff8330f0d66fcd98d022edddffaa97.zip',
        'sha512': '63db2ac90904764d7f1466d3c95994ec51d777cddd870b70f8ef674c09ed166b3d16ffc4ac1d18d0eab865fda4bf51b6ea17049025b66a338d3cadd0f48dc712',
        'folder': 'recastnavigation-03259f3287ff8330f0d66fcd98d022edddffaa97',
    },
    'yaml-cpp': {
        'url': 'https://github.com/jbeder/yaml-cpp/archive/c2680200486572baf8221ba052ef50b58ecd816e.zip',
        'sha512': '9eb328e37ff547e7f681d64e3a8f268a8a5645cb1c258106d1d9f959eec498dfc7c466690c56f210ad7d5fb95b806a30c87ccbb019cccf5c3c6135cfc3c13fe1',
        'folder': 'yaml-cpp-c2680200486572baf8221ba052ef50b58ecd816e',
    },
}


def digest(path, algorithm='sha256'):
    h = hashlib.new(algorithm)
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def write_json(path, value):
    Path(path).write_text(json.dumps(value, indent=2, ensure_ascii=False) + '\n')


class BuildError(RuntimeError):
    pass


class Runner:
    def __init__(self, logs):
        self.logs = logs
        self.commands = []

    def run(self, command, label, cwd=None):
        command = [str(x) for x in command]
        log = self.logs / f'{len(self.commands) + 1:02d}-{label}.log'
        entry = {'command': command, 'cwd': str(cwd) if cwd else None, 'log': str(log)}
        self.commands.append(entry)
        print(f'{label}: {log}', flush=True)
        with log.open('w') as output:
            result = subprocess.run(command, cwd=cwd, stdout=output, stderr=subprocess.STDOUT)
        entry['exit_code'] = result.returncode
        if result.returncode:
            tail = log.read_text(errors='replace')[-4000:]
            raise BuildError(f'{label} failed ({result.returncode}); see {log}\n{tail}')
        return log.read_text(errors='replace')


def download(path, url, expected, algorithm, runner):
    path = Path(path)
    if path.exists():
        if path.is_symlink() or not path.is_file() or digest(path, algorithm) != expected:
            raise BuildError(f'Cached archive hash/type mismatch: {path}; refusing to replace it')
        return
    part = path.with_name(path.name + '.part')
    if part.exists() or part.is_symlink():
        raise BuildError(f'Incomplete previous download: {part}; inspect/remove it before retrying')
    # Use the macOS system trust store; no Python TLS workaround or --insecure.
    runner.run(['/usr/bin/curl', '--fail', '--location', '--show-error',
                '--proto', '=https', '--proto-redir', '=https', '--tlsv1.2',
                '--connect-timeout', '30', '--max-time', '900',
                '--output', part, url], 'download-' + path.name)
    if digest(part, algorithm) != expected:
        raise BuildError(f'Download hash mismatch: {part}; retained for inspection')
    part.rename(path)


def safe_member(name):
    path = PurePosixPath(name)
    if path.is_absolute() or '..' in path.parts or not path.parts:
        raise BuildError(f'Unsafe archive path: {name}')
    return path


def source_archive_manifest(archive):
    expected, blobs = {}, {}
    with tarfile.open(archive) as tf:
        for member in tf:
            parts = safe_member(member.name).parts
            if parts[0] != f'openmw-{REVISION}':
                raise BuildError(f'Unexpected source archive root: {member.name}')
            if len(parts) == 1:
                continue
            name = '/'.join(parts[1:])
            if member.isdir():
                expected[name] = ('directory', '')
            elif member.isfile():
                data = tf.extractfile(member).read()
                expected[name] = ('file', hashlib.sha256(data).hexdigest())
                if name in ORIGINAL_HASHES:
                    blobs[name] = data
            else:
                raise BuildError(f'Unexpected link/special file in pinned source archive: {name}')
    for name, sha in ORIGINAL_HASHES.items():
        if expected.get(name) != ('file', sha):
            raise BuildError(f'Original source hash mismatch: {name}')
    return expected, blobs


def tree_manifest(root):
    manifest = {}
    for current, directories, files in os.walk(root, followlinks=False):
        for name in directories + files:
            path = Path(current) / name
            relative = path.relative_to(root).as_posix()
            if path.is_symlink():
                manifest[relative] = ('symlink', os.readlink(path))
            elif path.is_dir():
                manifest[relative] = ('directory', '')
            elif path.is_file():
                manifest[relative] = ('file', digest(path))
            else:
                raise BuildError(f'Unexpected special file: {path}')
    return manifest


def validate_tree(root, expected):
    actual = tree_manifest(root)
    changed = sorted(name for name in actual.keys() | expected.keys()
                     if actual.get(name) != expected.get(name))
    if changed:
        raise BuildError(f'Unapproved files/changes in {root}: ' + ', '.join(changed[:12]))


def expected_patches(blobs, runner):
    """Generate every ordered patch-prefix postimage in a disposable fixture.

    Later approved patches may modify a file already changed by an earlier
    patch. A single per-file final hash cannot validate that earlier prefix.
    """
    groups, prefixes, touched = [], [], set()
    if set(blobs) != set(ORIGINAL_HASHES):
        raise BuildError('Pinned original blobs must cover every approved source file')
    with tempfile.TemporaryDirectory(prefix='expected-patches-', dir=runner.logs) as folder:
        temporary = Path(folder)
        for name, data in blobs.items():
            path = temporary / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        prefixes.append({name: ('file', digest(temporary / name)) for name in blobs})
        for patch in PATCHES:
            text = patch.read_text()
            pairs = re.findall(r'^diff --git a/(\S+) b/(\S+)$', text, re.M)
            names = [a for a, b in pairs if a == b and a in ORIGINAL_HASHES]
            if not names or len(names) != len(pairs) or len(names) != len(set(names)):
                raise BuildError(f'Patch contains unexpected paths: {patch}')
            runner.run(['git', 'apply', '--check', patch], 'expected-check-' + patch.stem, temporary)
            runner.run(['git', 'apply', patch], 'expected-apply-' + patch.stem, temporary)
            groups.append((patch, names))
            touched.update(names)
            current = {name: ('file', digest(temporary / name)) for name in blobs}
            if current == prefixes[-1]:
                raise BuildError(f'Approved patch has no source change: {patch.name}')
            prefixes.append(current)
    if touched != set(ORIGINAL_HASHES):
        raise BuildError('Approved patches must change exactly the pinned source files')
    return groups, prefixes


def prepare_source(archive, source, expected, groups, prefixes, runner):
    if not source.exists():
        source.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix='extract-', dir=source.parent) as folder:
            with tarfile.open(archive) as tf:
                tf.extractall(folder, filter='data')
            (Path(folder) / source.name).rename(source)
    if source.is_symlink() or not source.is_dir():
        raise BuildError(f'Isolated source must be an ordinary directory: {source}')
    if len(prefixes) != len(groups) + 1:
        raise BuildError('One exact source snapshot is required per approved patch prefix')
    states = [{**expected, **prefix} for prefix in prefixes]
    if states[0] != expected:
        raise BuildError('The first approved prefix must be the pinned pristine source')
    actual = tree_manifest(source)
    prefix_index = next((i for i, state in enumerate(states) if actual == state), None)
    if prefix_index is None:
        # Find useful diagnostics while rejecting foreign files and mixes of
        # otherwise approved per-file versions BEFORE any source mutation.
        differences = [sorted(name for name in actual.keys() | state.keys()
                              if actual.get(name) != state.get(name)) for state in states]
        closest = min(differences, key=len)
        raise BuildError(f'Partial or foreign patch state: no exact approved prefix in {source}: '
                         + ', '.join(closest[:12]))
    for patch, _ in groups[prefix_index:]:
        runner.run(['git', 'apply', '--check', patch], 'source-check-' + patch.stem, source)
        runner.run(['git', 'apply', patch], 'source-apply-' + patch.stem, source)
    final = states[-1]
    validate_tree(source, final)
    return final


def tools(work, cmake, ninja, runner):
    if bool(cmake) != bool(ninja):
        raise BuildError('--cmake and --ninja must be supplied together')
    if not cmake:
        environment = work / 'venv'
        python = environment / 'bin/python'
        if not python.exists():
            venv.EnvBuilder(with_pip=True).create(environment)
        cmake, ninja = environment / 'bin/cmake', environment / 'bin/ninja'
        # An existing correctly pinned venv needs no pip/network operation.
        query = subprocess.run([python, '-c', 'import importlib.metadata as m; '
                                'print(m.version("cmake")); print(m.version("ninja"))'],
                               text=True, capture_output=True)
        if query.returncode or query.stdout.splitlines() != [CMAKE_VERSION, NINJA_VERSION]:
            runner.run([python, '-m', 'pip', 'install', '--disable-pip-version-check',
                        '--no-input', f'cmake=={CMAKE_VERSION}', f'ninja=={NINJA_VERSION}'], 'pip-build-tools')
    cmake, ninja = Path(cmake).absolute(), Path(ninja).absolute()
    for path, version, label in ((cmake, CMAKE_VERSION, 'cmake'), (ninja, NINJA_VERSION, 'ninja')):
        output = runner.run([path, '--version'], 'version-' + label)
        actual = re.search(r'\b\d+\.\d+(?:\.\d+)?\b', output)
        if not actual or actual.group() != version:
            raise BuildError(f'{label} must be exactly {version}: {path}')
    return cmake, ninja


def prepare_dependencies(work, cmake, runner):
    archive = work / 'vcpkg-arm64-osx-dynamic-2026-02-24.7z'
    download(archive, DEPS_URL, DEPS_SHA512, 'sha512', runner)
    destination = work / 'dependencies'
    dependency = destination / DEPS_FOLDER
    destination.mkdir(exist_ok=True)
    # A checked download does not prove that a reused extracted cache is clean.
    # Compare existing dependencies with a fresh disposable official extraction.
    with tempfile.TemporaryDirectory(prefix='extract-', dir=destination) as folder:
        runner.run([cmake, '-E', 'tar', 'xvf', archive], 'extract-official-dependencies', folder)
        extracted = Path(folder) / DEPS_FOLDER
        if not extracted.is_dir():
            raise BuildError('Unexpected official dependency archive layout')
        if dependency.exists():
            if dependency.is_symlink():
                raise BuildError(f'Non-isolated dependency cache: {dependency}')
            validate_tree(dependency, tree_manifest(extracted))
        else:
            extracted.rename(dependency)
    prefix = dependency / 'installed' / TRIPLET
    for path in (dependency, prefix, dependency / 'scripts/buildsystems/vcpkg.cmake'):
        if not path.exists() or not path.resolve().is_relative_to(work):
            raise BuildError(f'Missing/non-isolated dependency payload: {path}')
    return dependency, prefix


def prepare_fetched(work, source, runner):
    extern = (source / 'extern/CMakeLists.txt').read_text()
    paths = {}
    destination = work / 'fetched'
    destination.mkdir(exist_ok=True)
    for name, item in FETCHED.items():
        declaration = re.search(r'FetchContent_Declare\(' + re.escape(name) + r'\s+(.*?)\n\s*\)', extern, re.S)
        if not declaration or item['url'] not in declaration.group() or ('SHA512=' + item['sha512']) not in declaration.group():
            raise BuildError(f'Pinned {name} differs from official extern/CMakeLists.txt')
        archive = work / f'{name}.zip'
        download(archive, item['url'], item['sha512'], 'sha512', runner)
        path = destination / item['folder']
        with tempfile.TemporaryDirectory(prefix='extract-', dir=destination) as folder:
            with zipfile.ZipFile(archive) as zf:
                for member in zf.infolist():
                    parts = safe_member(member.filename).parts
                    if parts[0] != item['folder'] or (member.external_attr >> 16) & 0o170000 == 0o120000:
                        raise BuildError(f'Unexpected fetched archive entry: {member.filename}')
                zf.extractall(folder)
            extracted = Path(folder) / item['folder']
            if path.exists():
                if path.is_symlink():
                    raise BuildError(f'Non-isolated fetched cache: {path}')
                validate_tree(path, tree_manifest(extracted))
            else:
                extracted.rename(path)
        if path.is_symlink() or not (path / 'CMakeLists.txt').is_file():
            raise BuildError(f'Missing/non-isolated fetched source: {path}')
        paths[name] = path
    return paths


def configure_command(work, source, dependency, prefix, fetched, cmake, ninja):
    switches = ['OPENMW', 'LAUNCHER', 'WIZARD', 'MWINIIMPORTER', 'OPENCS', 'ESSIMPORTER',
                'BSATOOL', 'ESMTOOL', 'NIFTEST', 'NAVMESHTOOL', 'BULLETOBJECTTOOL']
    return [str(cmake), '-S', str(source), '-B', str(work / 'build'), '-G', 'Ninja',
            f'-DCMAKE_MAKE_PROGRAM={ninja}', '-DCMAKE_BUILD_TYPE=Release',
            '-DCMAKE_OSX_ARCHITECTURES=arm64', '-DCMAKE_OSX_DEPLOYMENT_TARGET=14.8',
            '-DCMAKE_POLICY_VERSION_MINIMUM=3.5',
            *[f'-DBUILD_{name}={"ON" if name == "OPENMW" else "OFF"}' for name in switches],
            '-DOPENMW_OSX_DEPLOYMENT=OFF', '-DDEPLOY_QT_TRANSLATIONS=OFF',
            '-DOPENMW_USE_SYSTEM_YAML_CPP=OFF', '-DYAML_CPP_STATIC=ON', '-DOPENMW_UNITY_BUILD=OFF',
            f'-DCMAKE_PREFIX_PATH={prefix}',
            f'-DCMAKE_TOOLCHAIN_FILE={dependency / "scripts/buildsystems/vcpkg.cmake"}',
            f'-DVCPKG_TARGET_TRIPLET={TRIPLET}', f'-DVCPKG_HOST_TRIPLET={TRIPLET}',
            f'-DFETCHCONTENT_SOURCE_DIR_RECASTNAVIGATION={fetched["recastnavigation"]}',
            f'-DFETCHCONTENT_SOURCE_DIR_YAML-CPP={fetched["yaml-cpp"]}']


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--work-root', required=True, type=Path)
    parser.add_argument('--jobs', type=int, default=6)
    parser.add_argument('--prepare-only', action='store_true')
    parser.add_argument('--cmake', type=Path)
    parser.add_argument('--ninja', type=Path)
    args = parser.parse_args()
    if platform.system() != 'Darwin' or platform.machine() != 'arm64':
        parser.error('This build recipe requires native macOS ARM64')
    if sys.version_info < (3, 12):
        parser.error('Python >=3.12 is required for filtered source extraction')
    if args.jobs < 1:
        parser.error('--jobs must be positive')
    work = args.work_root.expanduser().resolve()
    if work in (Path('/'), Path.home(), ROOT) or any(part.endswith('.app') for part in work.parts):
        parser.error('--work-root must be a separate build directory, not a home/repository/app root')
    work.mkdir(parents=True, exist_ok=True)
    # No cache/build directory may redirect these writes outside the work root.
    for name in ('source-unpacked', 'dependencies', 'fetched', 'venv', 'build', 'logs'):
        if not (work / name).resolve().is_relative_to(work):
            parser.error(f'Non-isolated work directory: {work / name}')
    with (work / '.chargen-build.lock').open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            parser.error('Another build helper is already using this work root')
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S.%fZ')
        logs = work / 'logs' / stamp
        logs.mkdir(parents=True)
        runner = Runner(logs)
        provenance = {'status': 'preparing', 'revision': REVISION, 'work_root': str(work),
                      'platform': platform.platform(), 'python': sys.version, 'jobs': args.jobs,
                      'prepare_only': args.prepare_only, 'started_utc': stamp,
                      'helper_sha256': digest(__file__),
                      'patches': {p.name: digest(p) for p in PATCHES},
                      'urls': {'source': SOURCE_URL, 'dependencies': DEPS_URL,
                               **{name: item['url'] for name, item in FETCHED.items()}},
                      'archives': {'source_sha256': SOURCE_SHA256, 'deps_sha512': DEPS_SHA512,
                                   **{name + '_sha512': item['sha512'] for name, item in FETCHED.items()}},
                      'commands': runner.commands}
        try:
            archive = work / f'openmw-{REVISION}.tar.gz'
            download(archive, SOURCE_URL, SOURCE_SHA256, 'sha256', runner)
            expected, blobs = source_archive_manifest(archive)
            groups, prefixes = expected_patches(blobs, runner)
            source = work / 'source-unpacked' / f'openmw-{REVISION}'
            final_manifest = prepare_source(archive, source, expected, groups, prefixes, runner)
            provenance['patched_files_sha256'] = {name: value[1] for name, value in prefixes[-1].items()}
            provenance['approved_source_prefixes'] = [
                {'applied_patches': [p.name for p, _ in groups[:index]],
                 'files_sha256': {name: value[1] for name, value in prefix.items()}}
                for index, prefix in enumerate(prefixes)]
            provenance['patched_source_manifest_sha256'] = hashlib.sha256(
                json.dumps(final_manifest, sort_keys=True).encode()).hexdigest()
            cmake, ninja = tools(work, args.cmake, args.ninja, runner)
            dependency, prefix = prepare_dependencies(work, cmake, runner)
            fetched = prepare_fetched(work, source, runner)
            configure = configure_command(work, source, dependency, prefix, fetched, cmake, ninja)
            build = [str(cmake), '--build', str(work / 'build'), '--target', 'openmw', '--parallel', str(args.jobs)]
            write_json(work / 'configure-command.json', configure)
            write_json(work / 'build-command.json', build)
            provenance.update(configure=configure, build=build)
            if not args.prepare_only:
                provenance['compiler'] = runner.run(['/usr/bin/xcrun', 'clang++', '--version'], 'compiler-version').strip()
                provenance['sdk'] = runner.run(['/usr/bin/xcrun', '--show-sdk-path'], 'sdk-path').strip()
                provenance['build_environment'] = {name: os.environ[name] for name in
                    ('CC', 'CXX', 'SDKROOT', 'MACOSX_DEPLOYMENT_TARGET', 'CMAKE_PREFIX_PATH',
                     'CMAKE_GENERATOR', 'VCPKG_ROOT', 'VCPKG_DEFAULT_TRIPLET') if name in os.environ}
                provenance['status'] = 'configuring'
                write_json(logs / 'provenance.json', provenance)
                runner.run(configure, 'configure')
                provenance['status'] = 'building'
                write_json(logs / 'provenance.json', provenance)
                runner.run(build, 'build')
                validate_tree(source, final_manifest)
            provenance['status'] = 'prepared' if args.prepare_only else 'built'
            print(f'{provenance["status"]}: {work}; no install, app launch or settings change', flush=True)
        except (Exception, KeyboardInterrupt) as error:
            interrupted = isinstance(error, KeyboardInterrupt)
            provenance.update(status='interrupted' if interrupted else 'failed', error=str(error))
            print(f'FAILED: {error}', file=sys.stderr)
            return 130 if interrupted else 1
        finally:
            provenance['finished_utc'] = datetime.datetime.now(datetime.timezone.utc).isoformat()
            write_json(logs / 'provenance.json', provenance)
            write_json(work / 'build-provenance.json', provenance)
    return 0


if __name__ == '__main__':
    sys.exit(main())
