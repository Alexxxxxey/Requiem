#!/usr/bin/env python3
"""Check the proposed native patch without touching an OpenMW checkout/app.

The dependency remains read-only. Source application is checked only in a
TemporaryDirectory, against an explicitly supplied source tree or the optional
local audit cache. No network, game session or full engine build is used.
"""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PATCH = ROOT / 'tools/patches/openmw-0.51-chargen-mode-cleanup.patch'
TARGET = 'f4bec41444'
BASE = 'apps/openmw/mwgui/'
SOURCE_HASHES = {
    'charactercreation.hpp': '1843b8de3d45d928585022d15f46ce9fc04518b8d4678b94f583f8e0d6ec0e91',
    'charactercreation.cpp': 'ff6542406261972a03d12f9cfc36f8ccdd1eda188ec510a3e9cde13a51717536',
    'windowmanagerimp.cpp': '2de737bc59944705ad605c1272558642aaf569006cfd88cdee0fb2453266fd2a',
}
AUDIT_CACHE = Path('/private/tmp/requiem-native-ui-audit-20261030') / TARGET


def function(source, signature):
    start = source.index(signature)
    opening = source.index('{', start)
    depth = 1
    end = opening + 1
    while depth:
        depth += (source[end] == '{') - (source[end] == '}')
        end += 1
    return source[start:end]


def inspect_patch():
    text = PATCH.read_text()
    paths = re.findall(r'^diff --git a/(\S+) b/(\S+)$', text, re.M)
    assert paths == [(BASE + name, BASE + name) for name in SOURCE_HASHES]
    assert not re.search(r'^(new|deleted) file mode', text, re.M)
    added = '\n'.join(line[1:] for line in text.splitlines() if line.startswith('+') and not line.startswith('+++'))
    assert 'void onGuiModeRemoved(GuiMode mode);' in added
    assert added.count('mCharGen->onGuiModeRemoved(mode);') == 2
    assert 'if (removed && mCharGen)' in added and 'removed = true;' in added
    for forbidden in ('selectRace(', 'setPlayerRace(', 'eventDone(', 'mCreationStage', 'mPlayerAttributes', 'mPlayerSkillValues'):
        assert forbidden not in added, forbidden
    # Recover the hunk post-image, including closing braces held as context.
    post = '\n'.join(line[1:] for line in text.splitlines()
                     if line[:1] in (' ', '+') and not line.startswith('+++'))
    method = function(post, 'void CharacterCreation::onGuiModeRemoved(GuiMode mode)')
    assert re.findall(r'case (GM_\w+):', method) == ['GM_Race', 'GM_Class']
    assert method.count('->setVisible(false);') == 2
    assert 'if (mRaceDialog)' in method and 'if (mClassChoiceDialog)' in method
    return method


def compile_method(method):
    compiler = shutil.which('clang++') or shutil.which('c++')
    if not compiler:
        print('SKIP: C++ compiler unavailable; native method execution not claimed')
        return
    harness = r'''
#include <algorithm>
#include <cassert>
#include <memory>
#include <vector>
namespace MWGui {
enum GuiMode { GM_Race, GM_Class, GM_Name, GM_ClassCreate, GM_Birth, GM_MainMenu, GM_Alchemy };
struct Dialog {
    bool visible = true, modal = true;
    unsigned closes = 0, commits = 0;
    void setVisible(bool value) {
        if (visible && !value) { modal = false; ++closes; }
        visible = value;
    }
};
struct CharacterCreation {
    std::unique_ptr<Dialog> mRaceDialog = std::make_unique<Dialog>();
    std::unique_ptr<Dialog> mClassChoiceDialog = std::make_unique<Dialog>();
    void onGuiModeRemoved(GuiMode mode);
};
METHOD
// A small independent stack model: the actual patch call sites are checked
// against the original source below when that read-only source is available.
struct Stack {
    CharacterCreation& creation;
    bool cleanup;
    unsigned notifications = 0;
    std::vector<GuiMode> modes;
    void notify(GuiMode mode) {
        ++notifications;
        if (cleanup) creation.onGuiModeRemoved(mode);
    }
    void pop() {
        if (modes.empty()) return;
        auto mode = modes.back(); modes.pop_back(); notify(mode);
    }
    void remove(GuiMode mode) {
        if (!modes.empty() && modes.back() == mode) { pop(); return; }
        auto end = std::remove(modes.begin(), modes.end(), mode);
        bool removed = end != modes.end(); modes.erase(end, modes.end());
        if (removed) notify(mode);
    }
};
}
int main() {
    using namespace MWGui;
    // Counterexample: changing/removing a mode alone leaves its modal behind.
    CharacterCreation old; Stack broken{old, false}; broken.modes = {GM_Class};
    broken.pop(); assert(broken.modes.empty() && old.mClassChoiceDialog->visible && old.mClassChoiceDialog->modal);
    CharacterCreation current; Stack fixed{current, true};
    fixed.modes = {GM_Race}; fixed.pop();
    assert(!current.mRaceDialog->visible && !current.mRaceDialog->modal && current.mRaceDialog->closes == 1);
    assert(current.mRaceDialog->commits == 0 && current.mClassChoiceDialog->visible);
    fixed.modes = {GM_Class}; fixed.pop();
    assert(!current.mClassChoiceDialog->visible && !current.mClassChoiceDialog->modal);
    // A foreign menu covering the race editor does not remove its race mode.
    CharacterCreation overlay; Stack over{overlay, true}; over.modes = {GM_Race, GM_MainMenu};
    over.pop(); assert(overlay.mRaceDialog->visible && overlay.mRaceDialog->modal && overlay.mRaceDialog->closes == 0);
    // Removing a covered race mode closes it once; absent modes are untouched.
    over.modes = {GM_Race, GM_MainMenu}; auto before = over.notifications;
    over.remove(GM_Class); assert(over.notifications == before);
    over.remove(GM_Race); assert(over.notifications == before + 1 && !overlay.mRaceDialog->modal);
    over.remove(GM_Race); assert(over.notifications == before + 1);
    // Top removal delegates to pop and must not perform cleanup twice.
    CharacterCreation top; Stack topStack{top, true}; topStack.modes = {GM_Class};
    topStack.remove(GM_Class); assert(topStack.notifications == 1 && top.mClassChoiceDialog->closes == 1);
    // Real native acceptance removes dialog ownership before pop: no stale access.
    CharacterCreation accepted; accepted.mRaceDialog.reset(); accepted.mClassChoiceDialog.reset();
    accepted.onGuiModeRemoved(GM_Race); accepted.onGuiModeRemoved(GM_Class);
    // The other native creation steps stay outside this narrowly scoped change.
    CharacterCreation other;
    for (auto mode : {GM_Name, GM_ClassCreate, GM_Birth, GM_MainMenu, GM_Alchemy}) other.onGuiModeRemoved(mode);
    assert(other.mRaceDialog->visible && other.mClassChoiceDialog->visible);
}
'''.replace('METHOD', method)
    with tempfile.TemporaryDirectory(prefix='requiem-chargen-cleanup-method-') as directory:
        path = Path(directory)
        (path / 'check.cpp').write_text(harness)
        subprocess.run([compiler, '-std=c++17', '-Wall', '-Wextra', '-pedantic', str(path / 'check.cpp'), '-o', str(path / 'check')], check=True, capture_output=True)
        subprocess.run([str(path / 'check')], check=True)
    print('PASS: exact added C++ method compiles/runs; orphan counterexample, scoped modal cleanup, no accept, foreign overlay and null ownership')


def check_source(source_root):
    if source_root is None:
        print('SKIP: exact OpenMW sources unavailable; source application/build not claimed')
        return
    source_root = Path(source_root)
    source_files = {}
    for name, expected in SOURCE_HASHES.items():
        full = source_root / BASE / name
        path = full if full.is_file() else source_root / name
        assert path.is_file(), path
        data = path.read_bytes()
        assert hashlib.sha256(data).hexdigest() == expected, f'{path}: expected unchanged {TARGET} source'
        source_files[name] = data
    with tempfile.TemporaryDirectory(prefix='requiem-chargen-cleanup-apply-') as directory:
        root = Path(directory)
        for name, data in source_files.items():
            path = root / BASE / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        # Apply ONLY to these disposable copies, never to source_root or the app.
        subprocess.run(['git', 'apply', '--check', str(PATCH)], cwd=root, check=True, capture_output=True)
        subprocess.run(['git', 'apply', str(PATCH)], cwd=root, check=True, capture_output=True)
        header = (root / BASE / 'charactercreation.hpp').read_text()
        implementation = (root / BASE / 'charactercreation.cpp').read_text()
        wm = (root / BASE / 'windowmanagerimp.cpp').read_text()
        assert 'void onGuiModeRemoved(GuiMode mode);' in header
        method = function(implementation, 'void CharacterCreation::onGuiModeRemoved(GuiMode mode)')
        assert method == inspect_patch()
        pop = function(wm, 'void WindowManager::popGuiMode(bool forceExit)')
        assert pop.count('mCharGen->onGuiModeRemoved(mode);') == 1
        assert pop.index('mGuiModes.pop_back();') < pop.index('mCharGen->onGuiModeRemoved(mode);') < pop.index('updateVisible();')
        removal = function(wm, 'void WindowManager::removeGuiMode(GuiMode mode)')
        assert removal.count('mCharGen->onGuiModeRemoved(mode);') == 1
        assert removal.index('popGuiMode();') < removal.index('return;') < removal.index('bool removed = false;')
        assert 'if (removed && mCharGen)' in removal
        assert removal.index('if (removed && mCharGen)') < removal.index('updateVisible();')
        # The native acceptance and stage progression bodies are byte-for-byte unchanged.
        original = source_files['charactercreation.cpp'].decode()
        for signature in ('void CharacterCreation::selectRace()',
                          'void CharacterCreation::onRaceDialogDone(WindowBase* parWindow)',
                          'void CharacterCreation::onClassChoice(int index)',
                          'void CharacterCreation::handleDialogDone(CSE currentStage, int nextMode)'):
            assert function(original, signature) == function(implementation, signature), signature
    for name, data in source_files.items():
        full = source_root / BASE / name
        path = full if full.is_file() else source_root / name
        assert path.read_bytes() == data, f'Read-only source changed: {path}'
    print(f'PASS: git apply --check and temporary application against exact {TARGET}; original source untouched, native accept/stage bodies unchanged')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-root', type=Path, help='Read-only OpenMW source tree or flat audit-source directory')
    args = parser.parse_args()
    source_root = args.source_root or os.environ.get('REQUIEM_OPENMW_SOURCE')
    if source_root is None and AUDIT_CACHE.is_dir():
        source_root = AUDIT_CACHE
    method = inspect_patch()
    compile_method(method)
    check_source(source_root)
    print('PASS: review-only patch checks; full OpenMW build/live GUI remains UNTESTED')


if __name__ == '__main__':
    main()
