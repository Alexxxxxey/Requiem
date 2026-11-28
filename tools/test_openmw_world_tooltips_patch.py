#!/usr/bin/env python3
"""Pinned native tooltip branch, lease expiry and local PLAYER API contracts."""
import subprocess
import tempfile
from pathlib import Path
import build_openmw_chargen_test as build
from test_openmw_chargen_appearance_patch import block

ROOT=Path(__file__).resolve().parents[1]
ARCHIVE=Path('/private/tmp/requiem-openmw-chargen-test/openmw-f4bec41444.tar.gz')

def main():
    assert build.digest(ARCHIVE)==build.SOURCE_SHA256
    _,blobs=build.source_archive_manifest(ARCHIVE)
    with tempfile.TemporaryDirectory(prefix='requiem-world-tooltips-') as directory:
        root=Path(directory)
        for name,data in blobs.items():
            p=root/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(data)
        for patch in build.PATCHES:
            subprocess.run(['git','apply','--check',str(patch)],cwd=root,check=True,capture_output=True)
            subprocess.run(['git','apply',str(patch)],cwd=root,check=True,capture_output=True)
        cpp=(root/'apps/openmw/mwgui/tooltips.cpp').read_text()
        old=blobs['apps/openmw/mwgui/tooltips.cpp'].decode()
        header=(root/'apps/openmw/mwgui/tooltips.hpp').read_text()
        assert block(cpp,'if (guiMode)')==block(old,'if (guiMode)'), 'GUI tooltip path changed'
        for name in ['void ToolTips::setFocusObject(', 'bool ToolTips::checkOwned()', 'MyGUI::IntSize ToolTips::getToolTipViaPtr(']:
            assert block(cpp,name)==block(old,name),name
        update=block(cpp,'void ToolTips::update(')
        guard='if (mRequiemWorldTooltipLease > 0)\n                return;'
        assert update.count(guard)==1
        assert update.index('setVisible(false)')<update.index('bool guiMode')<update.index(guard)
        assert update[update.index(guard)+len(guard):] in block(old,'void ToolTips::update(')
        assert 'mRequiemWorldTooltipLease = 0;' in block(cpp,'void ToolTips::clear()')
        wm=(root/'apps/openmw/mwgui/windowmanagerimp.cpp').read_text()
        assert 'isGuiMode() ? MWWorld::Ptr()' in block(wm,'MWWorld::Ptr WindowManager::getRequiemWorldTooltipTarget()')
        api=(root/'apps/openmw/mwlua/uibindings.cpp').read_text()
        local=block(api,'if (context.mType == Context::Local)')
        assert 'api["REQUIEM_WORLD_TOOLTIPS"] = 1;' in local
        assert 'LuaUtil::makeStrictReadOnly(worldTooltips)' in local
        suppress=block(api,'worldTooltips["suppress"] =')
        assert 'const SelfObject& self, bool suppress' in suppress
        assert suppress.count('requireRequiemAppearancePlayer(')==2
        assert 'requireRequiemAppearanceFence' not in suppress
        action=block(suppress,'luaManager->addAction(')
        assert action.index('epoch != luaManager->getRequiemAppearanceWorldGeneration()')<action.index('requireRequiemAppearancePlayer(player)')
        target=block(api,'worldTooltips["getTarget"] =')
        assert 'const SelfObject& self' in target and 'requireRequiemAppearancePlayer(self)' in target
        assert 'return sol::nullopt;' in target and 'return LObject(target);' in target
        # Execute the exact header setter and actual onFrame method, checking
        # renewal, expiry without Lua, explicit release and paused frame dt=0.
        setter=block(header,'void suppressRequiemWorldTooltips(')
        tick=block(cpp,'void ToolTips::onFrame(').replace('ToolTips::','')
        code='''#include <cassert>
struct Lease {int mRequiemWorldTooltipLease=0; float mFrameDuration=0;
'''+setter+'\n'+tick+'''
};
int main(){Lease v; assert(v.mRequiemWorldTooltipLease==0);
 for(int i=0;i<30;++i){v.onFrame(0);v.suppressRequiemWorldTooltips(true);assert(v.mRequiemWorldTooltipLease>0);}
 v.onFrame(0);assert(v.mRequiemWorldTooltipLease>0);
 v.onFrame(0);assert(v.mRequiemWorldTooltipLease==0);
 v.suppressRequiemWorldTooltips(true);v.suppressRequiemWorldTooltips(false);
 assert(v.mRequiemWorldTooltipLease==0);}
'''
        source=root/'lease.cpp';source.write_text(code)
        subprocess.run(['c++','-std=c++17',str(source),'-o',str(root/'lease')],check=True,capture_output=True)
        subprocess.run([str(root/'lease')],check=True)
    print('PASS exact patch series; untouched native tooltip GUI/focus/ownership paths; world-only guard; PLAYER/epoch-safe API; compiled lease renewal/expiry/release including paused frames')

if __name__=='__main__':main()
