-- Exercise the real PLAYER owner and its service policy. Native purchase and
-- progression are independent owners; this fixture only models their contract.
local report = print
local events, messages, replacements, removed = {}, {}, {}, {}
local remaining, available = 5, true
local readout = {updates=0,hides=0,visible=false}
function readout.update(status)
    readout.updates = readout.updates + 1
    readout.visible = status ~= nil
    readout.remaining = status and status.remaining
end
function readout.hide() readout.hides = readout.hides + 1; readout.visible = false end
local UI = {modes={}}
function UI.getMode() return UI.modes[#UI.modes] end
function UI.getWindowsForMode(mode)
    assert(mode=='SpellCreation')
    return {SpellCreationDialog='SpellCreationDialog'}
end
function UI.registerWindow(window, show, hide)
    assert(window=='SpellCreationDialog' and not replacements[window])
    replacements[window] = {show=show,hide=hide}
end
function UI.removeMode(mode)
    removed[#removed+1] = mode
    for index=#UI.modes,1,-1 do
        if UI.modes[index]==mode then table.remove(UI.modes,index) end
    end
end
local function forbidden() error('Service admission must not replace native transactions or change progression') end
local statusCalls = 0
local I = {UI=UI,RequiemLeveling={getTrainingStatus=function()
    statusCalls=statusCalls+1
    if not available then return nil end
    return {level=4,used=5-remaining,limit=5,remaining=remaining}
end,addSkillXp=forbidden,setCharacterLevel=forbidden}}
package.loaded['openmw.interfaces'] = I
package.loaded['openmw.core'] = {l10n=function(domain)
    assert(domain=='Requiem')
    return setmetatable({}, {__call=function(_,key,args)
        return {key=key,args=args}
    end})
end,pause=forbidden,sendGlobalEvent=forbidden}
package.loaded['openmw.ui'] = {showMessage=function(message) messages[#messages+1]=message end}
package.loaded['openmw.self'] = {}
package.loaded['openmw.types'] = {}
package.loaded['scripts.Requiem.debug_log'] = {print=function() end,enabled=function() return false end}
package.loaded['scripts.Requiem.training_status_ui'] = readout
package.loaded['scripts.Requiem.dialogue_facing_relay'] = {new=function()
    return {changed=function(data) events[#events+1]=data end,update=function() end,clear=function() end}
end}
local host = dofile('scripts/Requiem/dialogue_service_redirect.lua')
local update = host.engineHandlers.onUpdate
local function modes(stack, event)
    local old = UI.getMode()
    UI.modes = stack
    host.eventHandlers.UiModeChanged(event or {oldMode=old,newMode=UI.getMode(),arg='trainer'})
end
host.engineHandlers.onInit()
update()
assert(replacements.SpellCreationDialog and statusCalls==0)
assert(not readout.visible and #removed==0)
-- Replacement callbacks run inside engine UI machinery and do no work there.
replacements.SpellCreationDialog.show('mage'); replacements.SpellCreationDialog.hide()
assert(#removed==0 and #messages==0)

-- Opening/cancelling and switching teachers never consumes a lesson.
modes({'Dialogue','Training'})
assert(UI.getMode()=='Training' and readout.visible and readout.remaining==5)
for _=1,5 do update() end
assert(remaining==5 and #removed==0 and #messages==0)
modes({'Dialogue'}); assert(not readout.visible)
modes({'Dialogue','Training'}); assert(readout.remaining==5)

-- The fifth paid native lesson still has its native progress/rest to finish.
remaining=0;update()
assert(UI.getMode()=='Training' and readout.remaining==0 and #removed==0)
modes({'Dialogue','Training','MainMenu'}); assert(not readout.visible)
modes({'Dialogue','Training'})
assert(UI.getMode()=='Training' and readout.visible and #removed==0,
    'Foreign overlay must not revoke an admitted fifth lesson')
modes({'Dialogue'}); assert(not readout.visible)
modes({'Dialogue','Training'})
assert(UI.getMode()=='Dialogue' and not readout.visible and removed[#removed]=='Training')
assert(messages[#messages].key=='TrainingLimitReached' and messages[#messages].args.limit=='5')
local messageCount=#messages
for _=1,10 do update() end
assert(#messages==messageCount, 'Denied attempt must not spam notifications')

-- At processed admission, unavailable gameplay cannot keep Training open.
-- Native entry itself precedes this event: do not mistake this model for a
-- synchronous purchase veto inside OpenMW's input dispatcher.
available=false;modes({'Dialogue','Training'})
assert(UI.getMode()=='Dialogue' and messages[#messages].key=='TrainingUnavailable')
available=true;remaining=5;modes({'Dialogue','Training'})
assert(UI.getMode()=='Training' and readout.remaining==5)
host.engineHandlers.onInactive(); assert(not readout.visible)
UI.modes={};update()
-- Loading preserves authority: no local allowance is restored by the UI.
remaining=0;host.engineHandlers.onLoad({});modes({'Dialogue','Training'})
assert(UI.getMode()=='Dialogue' and messages[#messages].key=='TrainingLimitReached')

-- Delayed native entry remains present until Lua processes it. The policy
-- must read the latest allowance at that point, not reuse a prior admission.
remaining=1;UI.modes={'Dialogue'};update()
local previousRemovals=#removed
UI.modes={'Dialogue','Training'}
assert(UI.getMode()=='Training' and #removed==previousRemovals)
remaining=0
host.eventHandlers.UiModeChanged({oldMode='Dialogue',newMode='Training',arg='trainer'})
assert(UI.getMode()=='Dialogue' and messages[#messages].key=='TrainingLimitReached')

-- Do not remove a foreign top mode because of a delayed Training event.
messageCount=#messages
modes({'Dialogue','Console'}, {oldMode='Dialogue',newMode='Training',arg='trainer'})
assert(UI.getMode()=='Console' and #messages==messageCount)

-- Hidden editor is blocked through every entry, including controller/script.
modes({'Dialogue','SpellCreation'})
assert(UI.getMode()=='Dialogue' and messages[#messages].key=='SpellCreationUnavailable')
modes({'SpellCreation'})
assert(UI.getMode()==nil and removed[#removed]=='SpellCreation')
modes({'Dialogue','SpellCreation','Console'})
assert(UI.getMode()=='Console')
modes({'Dialogue','SpellCreation'})
assert(UI.getMode()=='Dialogue')
assert(not readout.visible)
-- Event interception must preserve the pre-existing service routes.
local smith,enchant=0,0
I.RequiemSmithingUpgrade={openServiceHub=function(data)
    assert(data.serviceActor=='trainer');smith=smith+1
end}
I.RequiemEnchanting={openService=function(data)
    assert(data.serviceActor=='trainer');enchant=enchant+1
end}
modes({'Dialogue','MerchantRepair'});update()
assert(smith==1 and UI.getMode()=='Dialogue')
modes({'Dialogue','Enchanting'});update()
assert(enchant==1 and UI.getMode()=='Dialogue')
report('PASS: service host admission, fifth-lesson completion, overlays/reopening/load, read-only counter, SpellCreation suppression and existing craft routes')
