#!/usr/bin/env python3
"""Generate the optional appearance owner from its isolated source template."""
import argparse
import hashlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path("tools/engine_ui_source/chargen_race_preview.lua")
REGISTRATION = Path("scripts/Requiem/chargen_race_preview.lua")
COMPANION = Path("extras/requiem_engine_ui")
OUTPUT = COMPANION / REGISTRATION


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise ValueError(f"Appearance template anchor changed: {old[:90]!r}")
    return source.replace(old, new, 1)


def generate(source):
    digest = hashlib.sha256(source.encode()).hexdigest()
    result = replace_once(source, "local readySent = false\n", """local readySent = false
local liveAppearance
local appearanceDirty=false
-- Experimental overlay: queued native cleanup belongs to this same owner.
local nativeCleanupPending, nativeCleanupRequested = false, false
local function engineCleanupAvailable()
    local ok, capability = pcall(function() return ui.REQUIEM_CHARGEN_MODE_CLEANUP end)
    return ok and capability == 1
end
""")
    result = replace_once(result, "local function safeFrame()\n", """local function safeFrame()
    require('scripts.RequiemEngineUI.world_tooltips').update()
    require('scripts.RequiemEngineUI.location_discovery').update()
""")
    result = replace_once(result, "engineHandlers={onFrame=safeFrame,onLoad=onLoad,", """engineHandlers={onFrame=safeFrame,onLoad=onLoad,
        onKeyPress=function(event)if liveAppearance then return liveAppearance.onKeyPress(event)end end,""")
    result = replace_once(result, "onInactive=function()leave(true)end", """onInactive=function()
            require('scripts.RequiemEngineUI.world_tooltips').release()
            require('scripts.RequiemEngineUI.location_discovery').release()
            leave(true)
        end""")
    result = replace_once(result, "local function onLoad(data)\n", """local function onLoad(data)
    require('scripts.RequiemEngineUI.world_tooltips').load()
    require('scripts.RequiemEngineUI.location_discovery').load(type(data)=='table' and data.locationDiscovery)
""")
    result = replace_once(result, "    eventHandlers={Requiem_RacePreviewOpen", """    eventHandlers={RequiemActorInteractionState=function(data)
        require('scripts.RequiemEngineUI.world_tooltips').actorState(data)
    end,UiModeChanged=function(data)
        require('scripts.RequiemEngineUI.world_tooltips').changed(data)
    end,Requiem_RacePreviewOpen""")
    result = replace_once(result, "local function destroy()\n", """local function destroy()
    if liveAppearance then liveAppearance.finishPlacement() end
""")
    result = replace_once(result, "local function leave(done)\n", """local function leave(done)
    nativeCleanupPending, nativeCleanupRequested = false, false
    appearanceDirty=false
    if liveAppearance then liveAppearance.reset() end
""")
    result = replace_once(result, "local function ensureLayer()\n", """local function enhancedEditor()
    local ok, api = pcall(function() return ui._requiemChargenAppearance end)
    if not ok or not api or api.version~=1 then return nil end
    if not liveAppearance then
        local editor=require('scripts.RequiemEngineUI.appearance_editor')
        if not editor.available() then return nil end
        liveAppearance=editor.new{getElement=getElement,allowed=function()
            if not active() or not holdAcknowledged or finished() then return false end
            local leveling=I.RequiemLeveling
            if leveling and type(leveling.isGameplayReady)=='function' then
                local read,ready=pcall(leveling.isGameplayReady)
                if not read or ready then return false end
            end
            return true
        end}
    end
    return liveAppearance
end
local function ensureLayer()
""")
    result = replace_once(result, "local function geometry(screen)\n", """local function geometry(screen)
    local editor=enhancedEditor()
    if editor then return editor.geometry(screen) end
""")
    result = replace_once(result, "local function layout(screen)\n", """local function layout(screen)
    local editor=enhancedEditor()
    if editor then
        local current=generation
        return editor.layout{screen=screen,layer=LAYER,detailsPlacement=detailsPlacement,footerPlacement=footerPlacement,
            guard=function()return current==generation and element~=nil and active() and holdAcknowledged end,
            cameraControls=cameraControls,
            invalidate=function()appearanceDirty=true end,resize=function()
                if element then element.layout=layout(viewport());element:update() end
            end}
    end
""")
    result = replace_once(result, "    local current=mode()\n    if phase~='idle'", """    local current=mode()
    if phase=='native' and engineCleanupAvailable()
        and (nativeCleanupPending or current=='ChargenClass') then
        -- Only an acknowledged dock lease may suppress the class hub produced
        -- by this appearance edit. Do not acquire a host/camera over a dialog.
        if not holdAcknowledged then return end
        nativeCleanupPending=true
        resumeNative=false
        if current=='ChargenClass' then
            if not nativeCleanupRequested then
                nativeCleanupRequested=true
                I.UI.removeMode('ChargenClass')
            end
            return -- Removal is queued; observe a later frame before preview.
        end
        if current~=nil then return end -- Console/system/foreign focus wins.
        nativeCleanupPending, nativeCleanupRequested = false, false
    end
    if phase~='idle'""")
    result = replace_once(result, "    local screen=viewport()\n    frameCharacter(screen)\n", """    local editor=enhancedEditor()
    if editor then
        local changed=editor.poll()
        if editor.finished() then leave(true);return end
        if changed or appearanceDirty then appearanceDirty=false;destroy() end
    end
    local screen=viewport()
    -- A queued rebuild may replace the actor. Only the latest verified tuple
    -- may reframe its new bounds or enable the final Continue transaction.
    if not editor or editor.ready() or cameraOwned then frameCharacter(screen) end
""")
    result = replace_once(result, "    readySent=false\n    requestId=nil", """    readySent=false
    nativeCleanupPending, nativeCleanupRequested = false, false
    appearanceDirty=false
    requestId=nil""")
    result = replace_once(result, "    if phase~='idle' and not complete and not finished() then\n", """    local editor=enhancedEditor()
    if editor then editor.load(type(data)=='table' and data.appearanceEditor or nil) end
    if phase~='idle' and not complete and not finished() then
""")
    result = replace_once(result, "        complete=data.complete==true;snapshot=data.snapshot\n", """        complete=data.complete==true;snapshot=data.snapshot
        nativeCleanupPending=phase=='native' and data.nativeCleanupPending==true and engineCleanupAvailable()
""")
    result = replace_once(result, "        elseif phase=='native' or phase=='native-class' then resumeNative=true end\n", """        elseif phase=='native' or phase=='native-class' then
            -- A saved acceptance waits for cleanup/foreign focus, not another
            -- RaceDialog. A request queued before saving must be issued anew.
            resumeNative=not nativeCleanupPending
        end
""")
    result = replace_once(result, "        onSave=function()return {phase=phase,complete=complete,snapshot=snapshot,\n", """        onSave=function()return {phase=phase,complete=complete,snapshot=snapshot,
            locationDiscovery=require('scripts.RequiemEngineUI.location_discovery').save(),
            nativeCleanupPending=nativeCleanupPending,
            appearanceEditor=liveAppearance and liveAppearance.save() or nil,
""")
    # World cards/discovery also work on stock OpenMW; only the appearance
    # controller requires native modal cleanup. Keep the same PLAYER owner.
    fallback = """local engineUi=require('openmw.ui')
local supported,capability=pcall(function()return engineUi.REQUIEM_CHARGEN_MODE_CLEANUP end)
if not supported or capability~=1 then
    local owner=require('scripts.Requiem.native_race_menu')
    local cards=require('scripts.RequiemEngineUI.world_tooltips')
    local locations=require('scripts.RequiemEngineUI.location_discovery')
    local handlers=owner.engineHandlers
    local frame,load,save=handlers.onFrame,handlers.onLoad,handlers.onSave
    handlers.onFrame=function()cards.update();locations.update();frame()end
    handlers.onLoad=function(data)
        cards.load();locations.load(type(data)=='table' and data.locationDiscovery)
        load(data)
    end
    handlers.onSave=function()
        local data=save();data.locationDiscovery=locations.save();return data
    end
    handlers.onInactive=function()cards.release();locations.release()end
    owner.eventHandlers.RequiemActorInteractionState=cards.actorState
    owner.eventHandlers.UiModeChanged=cards.changed
    return owner
end
"""
    return ("-- GENERATED by tools/build_engine_ui_companion.py; do not edit.\n"
            f"-- Appearance template SHA256: {digest}\n" + fallback + result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify the generated overlay without writing")
    args = parser.parse_args()
    expected = generate((ROOT / SOURCE).read_text())
    output = ROOT / OUTPUT
    if args.check:
        if not output.is_file() or output.read_text() != expected:
            parser.error(f"Generated overlay is stale: {OUTPUT}; run {Path(__file__).name}")
        print(f"PASS: generated engine UI overlay matches {SOURCE}")
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(expected)
        print(f"Generated {OUTPUT}")


if __name__ == "__main__":
    main()
