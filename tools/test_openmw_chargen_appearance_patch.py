#!/usr/bin/env python3
"""Check the isolated appearance patch; never modify an OpenMW checkout/app.

The optional pinned source archive is read only. All patch application and C++
contract execution use disposable copies. No network, full build or game runs.
"""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PATCHES = [ROOT / 'tools/patches' / f'openmw-0.51-chargen-{name}.patch'
           for name in ('mode-cleanup', 'cleanup-capability', 'appearance')]
ARCHIVE = Path('/private/tmp/requiem-openmw-chargen-test/openmw-f4bec41444.tar.gz')
ARCHIVE_SHA256 = '364306d8d20c52a019c3a90ca2f1028e32c97341e2927a4e7828cce69ab0b1b4'
HASHES = {
    'apps/openmw/mwbase/mechanicsmanager.hpp': 'a71f4e5c268d58df0904126bb9b3c7232007fc9b9b8f7f5684b53c247d68f564',
    'apps/openmw/mwbase/windowmanager.hpp': 'bdb3f089e942f8ba69c1d111daa0129f195d4014496b03614641da4d63018c2a',
    'apps/openmw/mwgui/charactercreation.cpp': 'ff6542406261972a03d12f9cfc36f8ccdd1eda188ec510a3e9cde13a51717536',
    'apps/openmw/mwgui/charactercreation.hpp': '1843b8de3d45d928585022d15f46ce9fc04518b8d4678b94f583f8e0d6ec0e91',
    'apps/openmw/mwgui/windowmanagerimp.cpp': '2de737bc59944705ad605c1272558642aaf569006cfd88cdee0fb2453266fd2a',
    'apps/openmw/mwgui/windowmanagerimp.hpp': 'c7f2caf2eba7f6baea3a9f096763189ac73e64bacd3d4e8cad6bee7565ac5e5b',
    'apps/openmw/mwlua/luamanagerimp.cpp': 'e5737bd2833a0eb5486f0f1a195d83168a8c75b3a5477fa2ddc0c5de4bb09b7a',
    'apps/openmw/mwlua/luamanagerimp.hpp': '58dd32fb2459926debf27b05f5cce84a9f1ad3b0d377499a08bf61e1641cb306',
    'apps/openmw/mwlua/uibindings.cpp': '2c3f57a2b6ca17d20f1c6b44a7eae4dc14bc66c157e718773937926f6b96fed5',
    'apps/openmw/mwmechanics/mechanicsmanagerimp.cpp': '7b729bc26f0ef59cf27ac267120a02497bd4a349eab92b9909dc3084d3f34dc5',
    'apps/openmw/mwmechanics/mechanicsmanagerimp.hpp': '3de8996b92913911ba460b46d3a405d9e6a5dc075e092a6886cbce35e18b9b1f',
}


def block(source, signature):
    start = source.index(signature)
    opening = source.index('{', start)
    depth, end = 1, opening + 1
    while depth:
        depth += (source[end] == '{') - (source[end] == '}')
        end += 1
    return source[start:end]


def source_contract(original, current):
    cpp = current['apps/openmw/mwlua/uibindings.cpp']
    added = '\n'.join(line[1:] for line in PATCHES[2].read_text().splitlines()
                      if line.startswith('+') and not line.startswith('+++'))
    for forbidden in ('buildPlayer();', 'spells().clear', 'getSpells().clear', 'setPosition(', 'rotateObject(',
                      'setStaticPosition(', 'setBirthSign(', 'setPlayerClass(', 'spawnDialog('):
        assert forbidden not in block(cpp, 'sol::table initRequiemAppearanceApi('), forbidden
    registration = block(cpp, 'sol::table registerUiApi(')
    local = block(registration, 'if (context.mType == Context::Local)')
    assert 'api["REQUIEM_CHARGEN_APPEARANCE"] = 1;' in local
    assert 'api["_requiemChargenAppearance"] = initRequiemAppearanceApi(context);' in local
    api = block(cpp, 'sol::table initRequiemAppearanceApi(')
    assert 'api["version"] = 1;' in api and 'return LuaUtil::makeStrictReadOnly(api);' in api
    for name in ('begin', 'get', 'races', 'choices', 'apply', 'finish'):
        declaration = re.search(r'api\["' + name + r'"\] = (.*?)(?:\{)', api, re.S).group()
        assert 'const SelfObject& self' in declaration, name
    for name in ('apply', 'finish'):
        method = block(api, 'api["' + name + '"] =')
        assert method.count('manager->addAction(') == 1
        assert method.count('requireRequiemAppearanceFence(') == 2
        assert method.index('requireRequiemAppearanceSession(') < method.index('requireRequiemAppearanceFence(')
        action = block(method, 'manager->addAction(')
        assert action.index('session->matches(') < action.index('requireRequiemAppearanceFence(player)')
        assert action.index('getRequiemAppearanceWorldGeneration()') < action.index('requireRequiemAppearanceFence(player)')
    apply = block(api, 'api["apply"] =')
    assert 'selection.mRace, selection.mMale, selection.mHead, selection.mHair, false);' in apply
    assert apply.index('syncRequiemRace(false)') < apply.index('session->mStatus = "applied"')
    finish = block(api, 'api["finish"] =')
    assert finish.count('requiemAppearanceIsCurrent(') == 2
    assert finish.index('syncRequiemRace(true)') < finish.index('session->mStatus = "finished"')
    assert 'session->mOpen = false;' in finish
    fence = block(cpp, 'void requireRequiemAppearanceFence(')
    for anchor in ('sCharGenState', 'isRequiemRaceEditingAvailable()', '"chargen dock guard"',
                   '"chargenracenpc"', 'getIntVar(script, "state") != 41', 'containsMode(mode)'):
        assert anchor in fence, anchor
    getter = block(api, 'api["get"] =')
    assert getter.index('requireRequiemAppearanceSession(') < getter.index('requireRequiemAppearancePlayer(')
    assert 'requiemAppearanceActual(lua, player)' in getter
    clear = block(current['apps/openmw/mwlua/luamanagerimp.cpp'], 'void LuaManager::clear()')
    assert clear.index('++mRequiemAppearanceWorldGeneration;') < clear.index('LuaUi::clearGameInterface();')
    assert 'mActionQueue.clear()' not in clear
    synchronized = block(current['apps/openmw/mwlua/luamanagerimp.cpp'], 'void LuaManager::synchronizedUpdateUnsafe()')
    assert synchronized.index('playerScripts->onFrame(frameDuration)') < synchronized.index('applyDelayedActions();')
    assert '\n        applyDelayedActions();\n' in synchronized
    assert 'std::uint64_t mRequiemAppearanceWorldGeneration = 0;' in current['apps/openmw/mwlua/luamanagerimp.hpp']
    mechanics = current['apps/openmw/mwmechanics/mechanicsmanagerimp.cpp']
    setter = block(mechanics, 'void MechanicsManager::setPlayerRace(')
    assert 'if (rebuildStats)\n            buildPlayer();' in setter
    assert setter.count('buildPlayer();') == 1 and 'mRaceSelected = true;' in setter
    assert 'bool rebuildStats = true' in current['apps/openmw/mwbase/mechanicsmanager.hpp']
    assert 'bool rebuildStats = true' in current['apps/openmw/mwmechanics/mechanicsmanagerimp.hpp']
    assert block(mechanics, 'void MechanicsManager::buildPlayer()') == block(
        original['apps/openmw/mwmechanics/mechanicsmanagerimp.cpp'], 'void MechanicsManager::buildPlayer()')
    creation = current['apps/openmw/mwgui/charactercreation.cpp']
    for signature in ('void CharacterCreation::selectRace()', 'void CharacterCreation::onRaceDialogDone(',
                      'void CharacterCreation::handleDialogDone('):
        assert block(creation, signature) == block(original['apps/openmw/mwgui/charactercreation.cpp'], signature)
    sync = block(creation, 'void CharacterCreation::syncRequiemRace(')
    assert 'if (finish)\n            mCreationStage = CSE_RaceChosen;' in sync
    assert 'pushGuiMode' not in sync and 'setPlayerRace' not in sync
    assert added.count('++mRequiemAppearanceWorldGeneration;') == 1
    print('PASS: local-player API, queued+execution fences, paused-safe action route, current-state ACK, final-only stage, native defaults and unchanged native acceptance')


HARNESS = r'''
#include <algorithm>
#include <cassert>
#include <cstdint>
#include <set>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>
namespace Misc {
template<class T> struct NotNullPtr {
    T* value;
    T* operator->() const {return value;}
    operator T*() const {return value;}
};
}
namespace ESM {
struct RefId {
    std::string value;
    static RefId stringRefId(std::string v) { return {v}; }
    std::string serializeText() const { return value; }
    bool empty() const { return value.empty(); }
    bool operator==(const RefId& other) const { return value == other.value; }
    bool operator!=(const RefId& other) const { return !(*this == other); }
};
struct BodyPart {
    enum MeshPart {MP_Head=0, MP_Hair=1, MP_Chest=3};
    enum {BPF_Female=1, BPF_NotPlayable=2, MT_Skin=0, MT_Clothing=1};
    struct {unsigned mFlags=0, mType=MT_Skin, mPart=MP_Head;} mData;
    RefId mRace; bool firstPerson=false;
};
bool isFirstPersonBodyPart(const BodyPart& p) { return p.firstPerson; }
struct NPC {
    RefId mRace, mHead, mHair; bool male=true;
    bool isMale() const {return male;} void setIsMale(bool value) {male=value;}
};
}
namespace MWWorld {
struct Locals {
    ESM::RefId script=ESM::RefId::stringRefId("chargenracenpc"); int state=41;
    ESM::RefId getScriptId() const {return script;}
    int getIntVar(const ESM::RefId&, const std::string&) const {return state;}
};
struct RefData { Locals locals; Locals& getLocals() {return locals;} };
struct NPCRef {ESM::NPC* mBase;};
struct Ptr {
    NPCRef* ref=nullptr; RefData* data=nullptr;
    bool isEmpty() const {return ref==nullptr;}
    bool operator==(const Ptr& p) const {return ref==p.ref;}
    bool operator!=(const Ptr& p) const {return !(*this==p);}
    template<class T> NPCRef* get() const {return ref;}
    RefData& getRefData() const {return *data;}
};
namespace Globals {constexpr int sCharGenState=0;}
}
namespace MWGui {
enum GuiMode {GM_Name,GM_Race,GM_Class,GM_ClassPick,GM_ClassCreate,GM_ClassGenerate,GM_Birth,GM_Review,GM_Alchemy};
struct CharacterCreation {
    enum CSE {CSE_NotStarted,CSE_NameChosen,CSE_RaceChosen,CSE_ClassChosen};
    CSE mCreationStage=CSE_NameChosen; ESM::RefId mPlayerRaceId;
    bool isRequiemRaceEditingAvailable() const;
    void syncRequiemRace(bool finish);
};
}
namespace MWBase {
struct World {
    ESM::NPC npc{{"breton"},{"face1"},{"hair1"},true}, guardRecord;
    MWWorld::NPCRef npcRef{&npc}, guardRef{&guardRecord};
    MWWorld::RefData data, guardData;
    float chargenState=0; bool guardPresent=true; unsigned renders=0;
    int skill=25, resource=100, spellCount=3, inventoryCount=7, equipmentCount=2;
    int position=123, rotation=456;
    MWWorld::Ptr getPlayerPtr() {return {&npcRef,&data};}
    MWWorld::Ptr searchPtr(const ESM::RefId&,bool,bool) {return guardPresent?MWWorld::Ptr{&guardRef,&guardData}:MWWorld::Ptr{};}
    float getGlobalFloat(int) {return chargenState;}
    World& getStore() {return *this;}
    void insert(const ESM::NPC& value) {npc=value;}
    void renderPlayer() {++renders;}
};
struct WindowManager {
    bool stageAvailable=true; std::set<MWGui::GuiMode> modes;
    bool isRequiemRaceEditingAvailable() const {return stageAvailable;}
    bool containsMode(MWGui::GuiMode mode) const {return modes.count(mode)!=0;}
};
struct Environment {
    World world; WindowManager windows;
    static Environment& get() {static Environment e; return e;}
    Misc::NotNullPtr<World> getWorld() {return {&world};}
    Misc::NotNullPtr<WindowManager> getWindowManager() {return {&windows};}
};
}
namespace MWMechanics {
struct MechanicsManager {
    bool mRaceSelected=false,mUpdatePlayer=false; unsigned rebuilds=0;
    void buildPlayer() {++rebuilds;auto w=MWBase::Environment::get().getWorld();w->skill=0;w->spellCount=0;w->resource=1;w->equipmentCount=0;}
    void setPlayerRace(const ESM::RefId&,bool,const ESM::RefId&,const ESM::RefId&,bool rebuildStats=true);
};
MECHANICS_METHOD
}
namespace MWGui {
CREATION_AVAILABLE
CREATION_SYNC
}
namespace MWLua {
struct Object {MWWorld::Ptr ptr;MWWorld::Ptr ptrOrEmpty() const {return ptr;}};
ERROR_CLASS;
SESSION_STRUCT;
PART_MATCHER
REQUIRE_PLAYER
REQUIRE_FENCE
IS_CURRENT
}
int main() {
    using namespace MWLua;
    RequiemAppearanceSession s;
    s.begin("session1",7);auto first=s.queue("one");
    assert(s.matches("session1",first,7));
    auto second=s.queue("two");assert(!s.matches("session1",first,7));assert(s.matches("session1",second,7));
    assert(!s.matches("session1",second,8));
    try {s.queue("two");assert(false);}catch(const RequiemAppearanceError&){}
    s.fail("appearance-head-unavailable","bad");assert(s.mOpen&&s.mStatus=="error");
    auto retry=s.queue("three");assert(s.mStatus=="pending"&&s.mErrorCode.empty());
    s.begin("session2",8);assert(!s.matches("session1",retry,7));assert(s.mRequestId.empty());
    s.queue("four");s.mStatus="finishing";
    try {s.queue("five");assert(false);}catch(const RequiemAppearanceError&){}
    s.mStatus="finished";s.mOpen=false;assert(!s.matches("session2",s.mGeneration,8));
    s.begin("session3",9);s.fail("appearance-stage-closed","stage");assert(!s.mOpen);
    ESM::BodyPart part;part.mRace={"breton"};
    assert(requiemAppearancePartMatches(part,{"breton"},true,ESM::BodyPart::MP_Head));
    assert(!requiemAppearancePartMatches(part,{"breton"},false,ESM::BodyPart::MP_Head));
    part.mData.mFlags=ESM::BodyPart::BPF_Female;
    assert(requiemAppearancePartMatches(part,{"breton"},false,ESM::BodyPart::MP_Head));
    part.mData.mFlags|=ESM::BodyPart::BPF_NotPlayable;
    assert(!requiemAppearancePartMatches(part,{"breton"},false,ESM::BodyPart::MP_Head));
    part.mData.mFlags=0;part.firstPerson=true;
    assert(!requiemAppearancePartMatches(part,{"breton"},true,ESM::BodyPart::MP_Head));
    part.firstPerson=false;part.mData.mType=ESM::BodyPart::MT_Clothing;
    assert(!requiemAppearancePartMatches(part,{"breton"},true,ESM::BodyPart::MP_Head));
    part.mData.mType=ESM::BodyPart::MT_Skin;
    assert(!requiemAppearancePartMatches(part,{"orc"},true,ESM::BodyPart::MP_Head));
    assert(!requiemAppearancePartMatches(part,{"breton"},true,ESM::BodyPart::MP_Hair));
    auto& environment=MWBase::Environment::get();auto& w=environment.world;auto& wm=environment.windows;
    Object player{w.getPlayerPtr()};requireRequiemAppearanceFence(player);
    auto rejects=[&](){try{requireRequiemAppearanceFence(player);return false;}catch(const RequiemAppearanceError&){return true;}};
    w.chargenState=-1;assert(rejects());w.chargenState=0;
    wm.stageAvailable=false;assert(rejects());wm.stageAvailable=true;
    w.guardPresent=false;assert(rejects());w.guardPresent=true;
    w.guardData.locals.state=40;assert(rejects());w.guardData.locals.state=42;assert(rejects());w.guardData.locals.state=41;
    w.guardData.locals.script={"unrelated"};assert(rejects());w.guardData.locals.script={"chargenracenpc"};
    wm.modes.insert(MWGui::GM_Race);assert(rejects());wm.modes.clear();
    wm.modes.insert(MWGui::GM_Alchemy);assert(!rejects());wm.modes.clear();
    try {requireRequiemAppearanceFence(Object{{&w.guardRef,&w.guardData}});assert(false);}catch(const RequiemAppearanceError&){}
    MWMechanics::MechanicsManager mechanics;
    mechanics.setPlayerRace({"orc"},false,{"femalehead"},{"femalehair"},false);
    assert(w.npc.mRace.value=="orc"&&!w.npc.isMale()&&w.renders==1);
    assert(mechanics.mRaceSelected&&mechanics.mUpdatePlayer&&mechanics.rebuilds==0);
    assert(w.skill==25&&w.resource==100&&w.spellCount==3&&w.inventoryCount==7&&w.equipmentCount==2);
    assert(w.position==123&&w.rotation==456);
    mechanics.mRaceSelected=false;mechanics.setPlayerRace({"orc"},false,{"femalehead"},{"femalehair"},false);
    assert(mechanics.mRaceSelected&&w.renders==1&&mechanics.rebuilds==0);
    mechanics.setPlayerRace({"orc"},false,{"femalehead"},{"femalehair"});
    assert(mechanics.rebuilds==1&&w.skill==0&&w.spellCount==0);
    MWGui::CharacterCreation creation;creation.syncRequiemRace(false);
    assert(creation.mPlayerRaceId.value=="orc"&&creation.mCreationStage==MWGui::CharacterCreation::CSE_NameChosen);
    creation.syncRequiemRace(true);assert(creation.mCreationStage==MWGui::CharacterCreation::CSE_RaceChosen);
    creation.mCreationStage=MWGui::CharacterCreation::CSE_ClassChosen;
    try{creation.syncRequiemRace(false);assert(false);}catch(const std::runtime_error&){}
    s.mAppliedRace="orc";s.mAppliedMale=false;s.mAppliedHead="femalehead";s.mAppliedHair="femalehair";
    assert(requiemAppearanceIsCurrent(s,w.getPlayerPtr()));
    w.npc.mHair={"different"};assert(!requiemAppearanceIsCurrent(s,w.getPlayerPtr()));
}
'''


def compile_contract(current, directory):
    compiler = shutil.which('clang++') or shutil.which('c++')
    if not compiler:
        print('SKIP: C++ compiler unavailable; executable contract not claimed')
        return
    cpp = current['apps/openmw/mwlua/uibindings.cpp']
    creation = current['apps/openmw/mwgui/charactercreation.cpp']
    values = {
        'ERROR_CLASS': block(cpp, 'class RequiemAppearanceError'),
        'SESSION_STRUCT': block(cpp, 'struct RequiemAppearanceSession'),
        'PART_MATCHER': block(cpp, 'bool requiemAppearancePartMatches('),
        'REQUIRE_PLAYER': block(cpp, 'MWWorld::Ptr requireRequiemAppearancePlayer('),
        'REQUIRE_FENCE': block(cpp, 'void requireRequiemAppearanceFence('),
        'IS_CURRENT': block(cpp, 'bool requiemAppearanceIsCurrent('),
        'CREATION_AVAILABLE': block(creation, 'bool CharacterCreation::isRequiemRaceEditingAvailable() const'),
        'CREATION_SYNC': block(creation, 'void CharacterCreation::syncRequiemRace('),
        'MECHANICS_METHOD': block(current['apps/openmw/mwmechanics/mechanicsmanagerimp.cpp'], 'void MechanicsManager::setPlayerRace('),
    }
    code = HARNESS
    for key, value in values.items():
        code = code.replace(key, value)
    path = directory / 'appearance-contract.cpp'
    executable = directory / 'appearance-contract'
    path.write_text(code)
    result = subprocess.run([compiler, '-std=c++17', '-Wall', '-Wextra', '-pedantic', str(path), '-o', str(executable)],
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stderr
    subprocess.run([executable], check=True)
    print('PASS: exact C++ session/coalescing/world-load guard, native part filters, strict lease fence, no-reset setter/default caller, stage sync and stale-actual contracts execute')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-archive', type=Path, default=ARCHIVE)
    args = parser.parse_args()
    text = PATCHES[2].read_text()
    paths = re.findall(r'^diff --git a/(\S+) b/(\S+)$', text, re.M)
    assert paths == [(name, name) for name in sorted(HASHES)]
    assert 'new file mode' not in text and 'deleted file mode' not in text
    if not args.source_archive.is_file():
        print('PASS: eleven-file appearance patch scope; exact source/compiled contract SKIP (pinned archive unavailable)')
        return
    archive_hash = hashlib.sha256(args.source_archive.read_bytes()).hexdigest()
    assert archive_hash == ARCHIVE_SHA256, 'Unexpected pinned archive'
    with tarfile.open(args.source_archive) as archive:
        originals = {name: archive.extractfile('openmw-f4bec41444/' + name).read() for name in HASHES}
    assert {name: hashlib.sha256(data).hexdigest() for name, data in originals.items()} == HASHES
    with tempfile.TemporaryDirectory(prefix='requiem-appearance-contract-') as directory:
        root = Path(directory)
        for name, data in originals.items():
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
        for patch in PATCHES:
            subprocess.run(['git', 'apply', '--check', str(patch)], cwd=root, check=True, capture_output=True)
            subprocess.run(['git', 'apply', str(patch)], cwd=root, check=True, capture_output=True)
        current = {name: (root / name).read_text() for name in HASHES}
        source_contract({name: data.decode() for name, data in originals.items()}, current)
        compile_contract(current, root)
    assert hashlib.sha256(args.source_archive.read_bytes()).hexdigest() == archive_hash
    print('PASS: all three patches apply to exact pinned originals in temporary copies; active source/app untouched; full build/live game separate')


if __name__ == '__main__':
    main()
