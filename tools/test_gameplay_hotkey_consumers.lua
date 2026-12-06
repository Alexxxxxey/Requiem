-- Actual movement bridge, ability selector and aiming consumers. Engine input
-- is modeled; menu text entry and native event ordering need an in-game check.
local report=print
local common=require('scripts.Requiem.guard_common')
local actions,menu,paused,finished,stance={},nil,false,true,1
local paperReady=false
local self={controls={use=0},ATTACK_TYPE={NoAttack=0}}
local fatigue={current=100}
local Actor={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1},
    getStance=function()return stance end,getEquipment=function()return {recordId='bow'}end,
    stats={dynamic={fatigue=function()return fatigue end}},
    getSelectedSpell=function()return {id='test-ability'}end}
local Player={isCharGenFinished=function()return finished end,
    objectIsInstance=function(o)return o==self end}
self.type=Player
local interfaces={UI={getMode=function()return menu end,getModes=function()return menu and {menu}or {}end}}
interfaces.RequiemLeveling={isGameplayReady=function()return finished or paperReady end}
local scale,fov=1,1
package.loaded['openmw.input']={KEY={G=34,F8=65},
    getBooleanActionValue=function(key)return actions[key]==true end,
    isKeyPressed=function()return false end,isMouseButtonPressed=function()return false end}
package.loaded['openmw.storage']={playerSection=function()return {get=function()end}end}
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    l10n=function()return function(key)return key end end,
    getSimulationTimeScale=function()return scale end,
    sendGlobalEvent=function(name,value)assert(name=='SetSimulationTimeScale');scale=value end}
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.self']=self
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC={},Weapon={TYPE={MarksmanBow=9,MarksmanCrossbow=10},
    objectIsInstance=function()return true end,record=function()return {id='bow',type=9}end}}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.camera']={getFieldOfView=function()return fov end,
    getBaseFieldOfView=function()return 1 end,setFieldOfView=function(value)fov=value end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.gameplay_input']=nil
local input=require('scripts.Requiem.gameplay_input')
local bridge=dofile('scripts/Requiem/sprint_input.lua')
local keys={common.guardActionKey,common.sprintActionKey,'Run',common.dodgeActionKey}
local heldGetters={'isGuardPressed','isCustomPressed','isRunPressed','isDodgePressed'}
local edgeGetters={'isGuardJustPressed','isCustomJustPressed','isRunJustPressed','isDodgeJustPressed'}
local function setHeld(value)for _,key in ipairs(keys)do actions[key]=value end end
local function frame()bridge.engineHandlers.onFrame()end
do
    local menuReads,keyReads=0,0
    input.registerCastingAction(common.quickCastActionKey)
    local rawInput=package.loaded['openmw.input']
    local readKey,getMode=rawInput.getBooleanActionValue,interfaces.UI.getMode
    local movementKeys={}
    for _,key in ipairs(keys)do movementKeys[key]=true end
    rawInput.getBooleanActionValue=function(key)
        if movementKeys[key] then keyReads=keyReads+1 end
        return readKey(key)
    end
    interfaces.UI.getMode=function()menuReads=menuReads+1;return getMode()end
    for _=1,60 do frame() end
    report(('Movement input over 60 idle frames: %d UI mode reads, %d movement key reads'):format(menuReads,keyReads))
    assert(menuReads==60 and keyReads==240,'each frame samples movement and menu state once')
    interfaces.UI.getMode=getMode
    rawInput.getBooleanActionValue=readKey
end
local function expect(value)
    for index,key in ipairs(keys)do
        assert(bridge.interface[heldGetters[index]]()==value,'wrong held state for '..key)
        assert(bridge.interface[edgeGetters[index]]()==value,'wrong edge state for '..key)
    end
end
frame();setHeld(true);frame();expect(true)
for _,mode in ipairs({'ChargenName','ChargenRace','ChargenClassCreate','ChargenBirth','Inventory',
    'Container','Barter','Journal','Console','Dialogue','QuickKeysMenu','RequiemPerks','Alchemy','RequiemSmithing'})do
    -- The menu opens after the bridge's onFrame: live getters must reject the
    -- already cached press without waiting for another input frame.
    menu=mode;expect(false)
    frame();expect(false)
    menu=nil;frame();expect(false) -- Holding through close must not resume.
    setHeld(false);frame();expect(false)
    setHeld(true);frame();expect(true)
end
for _,boundary in ipairs({'pause','chargen'})do
    if boundary=='pause'then paused=true else finished=false end
    assert(bridge.interface.isMenuNavigationAllowed()==(boundary=='chargen'),
        'native UI navigation must separate tutorial completion from actual menu/pause exclusion')
    expect(false);frame();expect(false)
    paused=false;finished=true;frame();expect(false)
    setHeld(false);frame();setHeld(true);frame();expect(true)
end
finished=false;paperReady=false;frame();expect(false)
paperReady=true;frame();expect(false)
setHeld(false);frame();setHeld(true);frame();expect(true)
assert(not finished,'ordinary bridge still depended on native completion')
menu='Inventory';frame();expect(false);menu=nil;frame();expect(false)
setHeld(false);frame();setHeld(true);frame();expect(true)
report('PASS: actual Guard/Sprint/Run/Dodge bridge rejects menus immediately and requires release/repress after menu, pause or chargen; native UI keeps its earlier tutorial permissions')

local def={id='test-ability',spellId='test-ability',mode='toggleState',nameKey='TestAbility'}
package.loaded['scripts.Requiem.ability_catalog']={all=function()return {def}end,
    get=function(id)return id==def.id and def or nil end,
    getBySpellId=function(id)return id==def.spellId and def or nil end}
local ability=dofile('scripts/Requiem/ability_system.lua')
local function abilityFrame()ability.engineHandlers.onFrame()end
stance=2
actions[common.abilityActionKey]=false;abilityFrame()
menu='ChargenClassCreate';actions[common.abilityActionKey]=true
self.controls.use=7;abilityFrame()
assert(not ability.interface.isToggleActive(def.id) and self.controls.use==7)
menu=nil;abilityFrame();assert(not ability.interface.isToggleActive(def.id))
actions[common.abilityActionKey]=false;abilityFrame()
actions[common.abilityActionKey]=true;abilityFrame();assert(ability.interface.isToggleActive(def.id))
menu='Console';abilityFrame();menu=nil;abilityFrame()
assert(ability.interface.isToggleActive(def.id),'menu transition toggled the active ability')
actions[common.abilityActionKey]=false;abilityFrame()
actions[common.abilityActionKey]=true;abilityFrame();assert(not ability.interface.isToggleActive(def.id))
report('PASS: actual ability hotkey ignores class-name/console input, preserves toggle state and does not defer activation')

stance=1
interfaces.RequiemPerks={getMarksmanStatus=function()return {eagleEye=true,marksmanFocus=true}end}
local aim=dofile('scripts/Requiem/marksman_aim_player.lua')
actions[common.guardActionKey]=false;aim.engineHandlers.onFrame(0)
actions[common.guardActionKey]=true;aim.engineHandlers.onFrame(0)
assert(fov<1 and scale<1,'fallback Guard input did not start ranged focus')
menu='Inventory';aim.engineHandlers.onFrame(0)
assert(fov==1 and scale==1,'menu did not restore FOV/time scale')
menu=nil;aim.engineHandlers.onFrame(0)
assert(fov==1 and scale==1,'held Guard restarted focus after closing the menu')
actions[common.guardActionKey]=false;aim.engineHandlers.onFrame(0)
actions[common.guardActionKey]=true;aim.engineHandlers.onFrame(0)
assert(fov<1 and scale<1)
aim.engineHandlers.onInactive()
assert(fov==1 and scale==1)
report('PASS: actual Marksman direct-input fallback cancels focus in a live menu and cannot resume until release/repress')
