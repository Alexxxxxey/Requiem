-- Exercise the real equipment owner, public UseItem adapter, contextual action,
-- lockpick preference and GLOBAL probe wear with independent carried tools.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function closure(source,first,last,result,env)
    local a=assert(source:find(first,1,true),first);local b=assert(source:find(last,a+#first,true),last)
    local fn=assert(loadstring(source:sub(a,b-1)..'\nreturn '..result))
    setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local player={id='player',kind='player'};player.object=player
function player:isValid()return true end
local all,events,messages={}, {}, {}
local types={}
for _,kind in ipairs({'Weapon','Armor','Lockpick','Probe','Player'})do
    types[kind]={TYPE={},objectIsInstance=function(o)return o and o.kind==kind:lower() end,
        record=function(o)return o.record end}
end
local nativeWrites=0
local sword={id='sword',kind='weapon',record={type=1}}
local shield={id='shield',kind='armor'}
local equipment={right=sword,left=shield}
local inventory={}
function inventory:getAll(T)
    local rows={}
    for _,item in ipairs(all)do
        if item:isValid() and item.count>0 and item.parentContainer==player
            and (not T or T.objectIsInstance(item))then rows[#rows+1]=item end
    end
    return rows
end
types.Actor={EQUIPMENT_SLOT={CarriedRight='right',CarriedLeft='left',Robe='robe'},
    inventory=function(actor)assert(actor==player);return inventory end,
    getEquipment=function()return equipment end,
    setEquipment=function()nativeWrites=nativeWrites+1;error('tool selection changed native gear')end}
types.Item={itemData=function(o)return o.data end}
local core={l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
local I={}
package.loaded['openmw.types']=types
package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']=player
package.loaded['openmw.ui']={showMessage=function(v)messages[#messages+1]=v end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.balance_config']={combat={equipmentCompatibility={}},creatures={humanoidEquipment={enabled=false}}}
package.loaded['scripts.Requiem.daedra_equipment_rules']={}
package.loaded['scripts.Requiem.elemental_hit_delivery']={}
package.loaded['scripts.Requiem.equipment_compatibility_rules']={robeReplacesArmor=function()return false end}
local tools=dofile('scripts/Requiem/security_tools.lua')
package.loaded['scripts.Requiem.security_tools']=tools
local owner=dofile('scripts/Requiem/equipment_compatibility.lua')
local slots=owner.interface;I.RequiemEquipmentCompatibility=slots
local sequence=0
local function item(kind,id,uses,count)
    sequence=sequence+1
    local o={kind=kind,id=kind..sequence,recordId=id,count=count or 1,parentContainer=player,
        record={id=id,name=id,maxCondition=20,quality=1},data={condition=uses}}
    function o:isValid()return not self.deleted end
    function o:remove(n)self.count=self.count-n;if self.count==0 then self.deleted=true end end
    function o:split(n)
        assert(n>0 and n<self.count);self.count=self.count-n
        local part=item(self.kind,self.recordId,self.data.condition,n)
        part.parentContainer=nil;return part
    end
    function o:moveInto(inv)assert(inv==inventory);self.parentContainer=player end
    all[#all+1]=o;return o
end
local pick=item('lockpick','pick_a',-1,3)
local worn=item('lockpick','pick_a',4)
local better=item('lockpick','pick_b',18)
local probe=item('probe','probe_a',-1,3)
assert(slots.requestEquip(pick) and slots.requestEquip(probe))
assert(slots.getSelectedTool('lockpick')==worn and slots.getSelectedTool('probe')==probe)
assert(slots.isSelectedTool(pick) and slots.isSelectedTool(worn) and not slots.isSelectedTool(better))
assert(equipment.right==sword and equipment.left==shield and nativeWrites==0 and #events==0)
owner.engineHandlers.onUpdate(.1)
local saved=owner.engineHandlers.onSave()
assert(saved.selectedTools.lockpick=='pick_a' and saved.selectedTools.probe=='probe_a')
assert(slots.requestUnequip(pick) and not slots.getSelectedTool('lockpick'))
assert(slots.getSelectedTool('probe')==probe)
owner.engineHandlers.onLoad(saved)
assert(slots.getSelectedTool('lockpick')==worn and slots.getSelectedTool('probe')==probe)
worn.parentContainer=nil
assert(slots.getSelectedTool('lockpick')==pick,'lost worn copy did not resolve next carried copy')
pick.parentContainer=nil;owner.engineHandlers.onUpdate(.1)
pick.parentContainer=player
assert(not slots.getSelectedTool('lockpick'),'later pickup resurrected a cleared slot')
local spent=item('probe','spent',0)
assert(not slots.requestEquip(spent) and slots.getSelectedTool('probe')==probe)
local foreign=item('probe','foreign',10);foreign.parentContainer={}
assert(not slots.requestEquip(foreign))

-- Run the actual public ItemUsage registration. Other actors retain native use.
local handlers={}
local globalSource=read('scripts/Requiem/security_lockpicking_global.lua')
local adapter=closure(globalSource,"if I.ItemUsage and type(I.ItemUsage.addHandlerForType)",
    'local function tryRemove','true',{
    I={ItemUsage={addHandlerForType=function(T,fn)handlers[T]=fn end}},
    Lockpick=types.Lockpick,Probe=types.Probe,Player=types.Player})
function player:sendEvent(name,data)
    if name=='RequiemSecurityToolSelect'then owner.eventHandlers[name](data)
    else events[#events+1]={name=name,data=data}end
end
assert(handlers[types.Lockpick](pick,player)==false)
assert(slots.getSelectedTool('lockpick')==pick)
assert(handlers[types.Lockpick](pick,player)==false and not slots.getSelectedTool('lockpick'))
assert(handlers[types.Probe](spent,player)==false and slots.getSelectedTool('probe')==probe)
assert(handlers[types.Probe](probe,{kind='npc'})==nil)
assert(handlers[types.Probe](foreign,player)==nil)

-- Selected probe bypasses the chooser; one-off choice uses its exact reference
-- without replacing persistent selection, native gear or stance.
local contextSource=read('scripts/Requiem/context_actions_player.lua')
local chosen,closed,reachable=0,0,true
local contextEnv={I=I,self=player,require=function(name)
    if name=='scripts.Requiem.world_focus'then return {withinReach=function()return reachable end}end
    return require(name)
end,validObject=function(o)return o and o:isValid()end,
closeChoice=function()closed=closed+1 end,
trapContextActionEnabled=function()return true end,hasSecurityRootPerk=function()return true end,
hasUsableProbeInInventory=function()return true end,trapAutoEquipProbeEnabled=function()return true end,
openProbeChoice=function()chosen=chosen+1 end}
contextEnv.equippedProbe=closure(contextSource,'local function equippedProbe()',
    'local function probeCondition','equippedProbe',contextEnv)
local requests=closure(contextSource,'local function requestProbeInspection(',
    'local function rebuildProbeChoice','{inspect=requestProbeInspection,choose=equipProbeAndInspect}',contextEnv)
contextEnv.requestProbeInspection=requests.inspect
local action=closure(contextSource,'local function actionContainer(',
    'local function actionTrapDisarm','actionContainer',contextEnv)
local target={position=0,isValid=function()return true end}
action({object=target})
assert(chosen==0 and events[#events].name=='RequiemSecurityContextInspect'
    and events[#events].data.probe==probe)
slots.requestUnequip(probe);action({object=target});assert(chosen==1)
requests.choose({item=probe},target)
assert(closed==1 and events[#events].data.probe==probe and not slots.getSelectedTool('probe'))
local before=#events;reachable=false;requests.choose({item=probe},target)
assert(#events==before,'chooser admitted a stale remote target')

-- Execute the actual initial lockpick scanner with its existing grade choices.
slots.requestEquip(pick)
local choose=closure(read('scripts/Requiem/security_lockpicking_player.lua'),
    'local function chooseTool(', '\nlocal function ', 'chooseTool',{
    I=I,Actor=types.Actor,self=player,Lockpick=types.Lockpick,cfg={debugLogging=false},
    equippedLockpick=function()return nil end,pickInfo=function(o)
        return o and {object=o,recordId=o.recordId,condition=tools.condition(o),toolTier=o==better and 2 or 1,
            quality=o==better and 2 or 1,skeletonKey=false}
    end})
local preferred,weakest,best=choose(1,false)
assert(preferred.object==pick and weakest.object==pick and best.object==better)
slots.requestUnequip(pick);assert(choose(1,false)==nil)

-- GLOBAL condition authority consumes the named carried probe, never the sword
-- or another selected probe. Split a stack before its fractional condition write.
local consume=closure(read('scripts/Requiem/security_hidden_traps_global.lua'),
    'local function consumeProbeUseFallback(', 'local function offerLockpickDisarm',
    'consumeProbeUseFallback',{cfg={enabled=true,debugLogging=false},types=types,
        Actor=types.Actor,Item=types.Item,Probe=types.Probe,lower=string.lower})
local function wear(o,n)consume({player=player,probe=o,recordId=o.recordId,amount=n})end
local requestWear=closure(read('scripts/Requiem/security_hidden_traps_player.lua'),
    'local function consumeInspectionUse(', 'local function getTrap(', 'consumeInspectionUse',{
    cfg={debugLogging=false},core=core,self=player,securitySkill=function()return 25 end,
    rules={probeInspectionWear=function(skill)assert(skill==25);return .5 end},
    probeInfo=function(o)return o.record,20,tools.condition(o),o.recordId end})
assert(requestWear(probe))
local request=events[#events]
assert(request.name=='RequiemHiddenTrapConsumeProbeUseFallback' and request.data.probe==probe
    and request.data.player==player and request.data.amount==.5)
wear(probe,.5)
assert(probe.count==1 and probe.data.condition==19.5)
local intact=0
for _,o in ipairs(inventory:getAll(types.Probe))do
    if o.recordId=='probe_a' and o~=probe then intact=intact+o.count;assert(o.data.condition==-1)end
end
assert(intact==2,'wear changed the entire probe stack')
assert(slots.requestEquip(probe) and slots.getSelectedTool('probe')==probe)
wear(probe,19.5);assert(probe.deleted)
assert(slots.getSelectedTool('probe')~=probe and slots.getSelectedTool('probe').count==2)
local lone=item('probe','last',.5)
slots.requestEquip(lone);wear(lone,.5)
assert(not slots.getSelectedTool('probe'),'spent last probe retained selection')
local untouched=probe.data.condition
wear(foreign,1);assert(foreign.data.condition==10)
wear(spent,1);assert(spent.data.condition==0)
consume({player=player,probe=slots.getSelectedTool('lockpick'),amount=1})
assert(probe.data.condition==untouched)
assert(equipment.right==sword and equipment.left==shield and nativeWrites==0)
report('PASS: independent pick/probe slots, public use, current save/load, worn-copy resolution/loss, selected probe bypass and one-off choice, lockpick priority and exact fractional probe wear/stack split without native hand changes')
