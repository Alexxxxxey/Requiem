#!/usr/bin/env python3
"""The new viewport lease affects only native interaction, never spell aim."""
import subprocess
import tempfile
from pathlib import Path
import build_openmw_chargen_test as build
from test_openmw_chargen_appearance_patch import block

ROOT=Path(__file__).resolve().parents[1]
ARCHIVE=Path('/private/tmp/requiem-openmw-chargen-test/openmw-f4bec41444.tar.gz')
def main():
    _,blobs=build.source_archive_manifest(ARCHIVE)
    with tempfile.TemporaryDirectory(prefix='requiem-selection-contract-') as directory:
        root=Path(directory)
        for name,data in blobs.items():
            p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
        for patch in build.PATCHES:
            subprocess.run(['git','apply',str(patch)],cwd=root,check=True,capture_output=True)
        world=(root/'apps/openmw/mwworld/worldimp.cpp').read_text()
        old=blobs['apps/openmw/mwworld/worldimp.cpp'].decode()
        assert block(world,'MWWorld::Ptr World::getFocusObject()')==block(old,'MWWorld::Ptr World::getFocusObject()')
        assert block(world,'void World::castSpell(')==block(old,'void World::castSpell('),'spell aim changed'
        ray=block(world,'MWWorld::Ptr World::getFocusObject(float')
        assert block(ray,'if (MWBase::Environment::get().getWindowManager()->isGuiMode())')==block(old[old.index('MWWorld::Ptr World::getFocusObject(float'):],'if (MWBase::Environment::get().getWindowManager()->isGuiMode())')
        assert 'isRequiemInteractionFocus()' in ray and 'Mode::ThirdPerson' in ray
        assert 'MWLua::RequiemInteractionFocus selectionScope;' in block(world,'void World::updateFocusObject()')
        player=(root/'apps/openmw/mwworld/player.cpp').read_text()
        before=blobs['apps/openmw/mwworld/player.cpp'].decode()
        activation=block(player,'void Player::activate()')
        assert activation.replace('        MWLua::RequiemInteractionFocus selectionScope;\n','')==block(before,'void Player::activate()')
        lua=(root/'apps/openmw/mwlua/luamanagerimp.cpp').read_text()
        assert 'tickRequiemSelectionPoint();' in block(lua,'void LuaManager::synchronizedUpdateUnsafe()')
        assert 'clearRequiemSelectionPoint();' in block(lua,'void LuaManager::clear()')
        ui=(root/'apps/openmw/mwlua/uibindings.cpp').read_text()
        setter=block(ui,'worldTooltips["setSelectionPoint"]')
        assert setter.count('requireRequiemAppearancePlayer(')==2 and 'getRequiemAppearanceWorldGeneration()' in setter
        assert 'std::isfinite' in setter and 'point->x() > 1' in setter and 'point->y() < 0' in setter
        helpers=ui[ui.index('    namespace\n    {'):ui.index('    namespace\n    {\n        class RequiemAppearanceError')]
        header=(root/'apps/openmw/mwlua/uibindings.hpp').read_text()
        scope=block(header,'class RequiemInteractionFocus')+';'
        code='#include <cassert>\nnamespace MWLua {\n'+scope+'\n'+helpers+'\n}\n'+'''int main(){
 float x=0,y=0;
 assert(!MWLua::getRequiemSelectionPoint(x,y));
 assert(!MWLua::isRequiemInteractionFocus());
 {MWLua::RequiemInteractionFocus outer;
  assert(MWLua::isRequiemInteractionFocus());
  try {MWLua::RequiemInteractionFocus inner;throw 1;}catch(int){}
  assert(MWLua::isRequiemInteractionFocus());}
 assert(!MWLua::isRequiemInteractionFocus());
 MWLua::sRequiemSelectionX=.6f;MWLua::sRequiemSelectionY=.4f;
 MWLua::sRequiemSelectionLease=2;
 assert(MWLua::getRequiemSelectionPoint(x,y)&&x==.6f&&y==.4f);
 MWLua::tickRequiemSelectionPoint();assert(MWLua::getRequiemSelectionPoint(x,y));
 MWLua::tickRequiemSelectionPoint();assert(!MWLua::getRequiemSelectionPoint(x,y));
 MWLua::sRequiemSelectionLease=2;MWLua::clearRequiemSelectionPoint();
 assert(!MWLua::getRequiemSelectionPoint(x,y));}
'''
        source=root/'selection.cpp';source.write_text(code)
        subprocess.run(['c++','-std=c++17',str(source),'-o',str(root/'selection')],check=True,capture_output=True)
        subprocess.run([str(root/'selection')],check=True)
    print('PASS: exact five-patch series, unchanged spell/range/GUI paths, native activation guards, PLAYER/epoch/finite-point validation and compiled scoped two-frame lease')
if __name__=='__main__':main()
