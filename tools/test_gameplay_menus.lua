-- Requiem menu policy with both UiModes callback orders, saved pausing settings,
-- no UiModes installed, and system-mode pause ownership.
local report=print
local saved={inventoryDontPause=true,dialogsDontPause=false,rotateCameraInDialogs=false}
local pause,writes,callbacks,queue={},{},{},{}
local function fire(key)for _,fn in ipairs(callbacks)do queue[#queue+1]=function()fn('SettingsUiModes',key)end end end
local section={get=function(_,key)return saved[key]end,set=function(_,key,value)
 assert(key=='inventoryDontPause' or key=='dialogsDontPause');saved[key]=value;writes[#writes+1]=key;fire(key)end,
 subscribe=function(_,fn)callbacks[#callbacks+1]=fn end}
local I={UI={setPauseOnMode=function(mode,value)pause[mode]=value end}}
local player={bounty=0}
package.loaded['openmw.self']=player
package.loaded['openmw.types']={
    NPC={objectIsInstance=function(actor) return actor.class~=nil end, record=function(actor) return actor end},
    Player={getCrimeLevel=function(actor) assert(actor==player); return player.bounty end},
}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.storage']={playerSection=function(name)assert(name=='SettingsUiModes');return section end}
package.loaded['openmw.core']={sendGlobalEvent=function(event,tag)
    assert(event=='Unpause' and tag=='RequiemGuardArrest','Must not release an independent pause tag')
end}
local ordinary={'Interface','Container','Companion','Journal','Book','Scroll','Dialogue','Barter','Alchemy',
 'Enchanting','SpellBuying','SpellCreation','MerchantRepair','Repair','Recharge','Training','Travel','QuickKeysMenu','LevelUp'}
local system={'MainMenu','Console','Loading','LoadingWallpaper','ChargenRace','Rest','Jail'}
for _,mode in ipairs(system)do pause[mode]=true end
local function uiModesCallback()
 for _,mode in ipairs({'Interface','Container','Journal','Book','Scroll','Alchemy'})do
  I.UI.setPauseOnMode(mode,not saved.inventoryDontPause)
 end
 for _,mode in ipairs({'Dialogue','Barter','Companion','Enchanting','SpellBuying','SpellCreation','MerchantRepair','Training','Travel'})do
  I.UI.setPauseOnMode(mode,not saved.dialogsDontPause)
 end
end
callbacks[#callbacks+1]=uiModesCallback
local controller=dofile('scripts/Requiem/gameplay_menus_player.lua')
local function drain()
 local count=0
 while #queue>0 do count=count+1;assert(count<30,'recursive settings loop');table.remove(queue,1)()end
end
local function verify()
 for _,mode in ipairs(ordinary)do assert(pause[mode]==false,mode)end
 for _,mode in ipairs(system)do assert(pause[mode]==true,mode..' lost pause ownership')end
 assert(saved.rotateCameraInDialogs==false)
end
drain();verify();assert(saved.dialogsDontPause and #writes==1)
-- UiModes settings handler may run before OR after ours; both converge.
for _,reverse in ipairs({false,true})do
 if reverse then callbacks[1],callbacks[2]=callbacks[2],callbacks[1]end
 saved.inventoryDontPause=false;saved.dialogsDontPause=false;fire(nil);drain();verify()
end
-- Stable reapply/load is idempotent; it must not rewrite all user preferences.
local count=#writes;controller.engineHandlers.onInit();controller.engineHandlers.onLoad();drain()
assert(#writes==count);verify()
-- Standalone Requiem sets the public UI policy without fabricating mod settings.
saved={};callbacks={};queue={};writes={};pause={}
for _,mode in ipairs(system)do pause[mode]=true end
controller=dofile('scripts/Requiem/gameplay_menus_player.lua');drain()
assert(next(saved)==nil and #writes==0)
for _,mode in ipairs(ordinary)do assert(pause[mode]==false)end
for _,mode in ipairs(system)do assert(pause[mode]==true)end
report('PASS: gameplay menus unpaused standalone and with UiModes, saved false values corrected, both callback orders converge, idempotent current load; main menu/console/chargen/loading/time-skip pauses retained')

local core=package.loaded['openmw.core']
local tags={ui=true, foreign=true}
local changed=0
core.sendGlobalEvent=function(event,tag)
    assert(tag=='RequiemGuardArrest' and (event=='Pause' or event=='Unpause'))
    tags[tag]=event=='Pause' or nil
    changed=changed+1
end
core.dialogue={CONDITION_TYPE={Alarmed=49,PcCrimeLevel=43},greeting={records={guards={infos={
    {id='short', filterActorClass='guard',conditions={{type=49}},resultScript='StartScript BILL_MT_calc_legit_kills\r\nChoice, "Jail" 2 "Resist" 3'},
    {id='pay',filterActorClass='guard',conditions={{type=43}},resultScript='choice "Заплатить" 1'},
    {id='quest',filterActorClass='guard',conditions={{type=75}},resultScript='Choice "Continue" 1'},
    {id='combat',filterActorClass='guard',conditions={{type=43}},resultScript='; Choice, "unused" 1\nStartCombat Player\nGoodbye'},
}}}}}
local function npc(class) return {class=class,isValid=function() return true end} end
local guard,otherGuard,merchant=npc('guard'),npc('guard'),npc('trader')
I.UI.getMode=function() return I.UI.modes[#I.UI.modes] end
local function mode(stack,actor)
    I.UI.modes=stack
    controller.engineHandlers._onUiModeChanged(false,actor)
end
local function reply(actor,id,kind)
    controller.eventHandlers.DialogueResponse({actor=actor,recordId='guards',infoId=id,type=kind or 'greeting'})
end
local function held()
    assert(tags.ui and tags.foreign)
    return tags.RequiemGuardArrest==true
end
local dialogue={'Dialogue'}
mode(dialogue,guard);reply(guard,'short');assert(not held())
player.bounty=1836
mode(dialogue,merchant);reply(merchant,'quest');assert(not held())
for _,id in ipairs({'quest','combat','unknown'}) do
    mode(dialogue,guard);reply(guard,id);assert(not held(),id)
end
for _,opening in ipairs({'short','pay'}) do
    mode(dialogue,guard); assert(held(),'must pause on native entry before the next pursuit')
    reply(guard,opening)
    local before=changed
    mode(dialogue,guard);reply(guard,opening);reply(merchant,'hello','voice')
    mode({'Dialogue','Console'});mode(dialogue)
    reply(guard,'writ');reply(guard,'resist')
    assert(held() and changed==before,'duplicate entry, nested UI or follow-up released the guard')
    mode({});assert(not held(),'resisting must allow combat after Goodbye')
end
mode(dialogue,guard);mode(dialogue,otherGuard)
reply(guard,'quest');assert(held(),'stale greeting released the new guard')
reply(otherGuard,'short');player.bounty=0;reply(otherGuard,'settled')
assert(not held(),'fine or jail must resume even when Dialogue is still open')
player.bounty=1836
mode(dialogue,guard);reply(guard,'short');mode(dialogue,merchant);assert(not held())
for _,reset in ipairs({'onLoad','onInactive'}) do
    mode(dialogue,guard);reply(guard,'pay');controller.engineHandlers[reset]();assert(not held())
end
tags.RequiemGuardArrest=true -- a restored queued Pause can outlive the old PLAYER instance
controller.engineHandlers.onLoad();assert(not held())
mode(dialogue,guard);reply(guard,'short');mode({'Jail'});assert(not held())
report('PASS: guard arrest pauses on entry, confirms actual choice, survives writ/resist and nested menus; settlement, actor switch, exit and load release only the arrest tag')
