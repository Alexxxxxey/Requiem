-- Actual actor owner and GLOBAL bridge: explicit perk ownership, central
-- multiplier, publication/request delivery and current-save reconstruction.
-- Engine actor objects and the perk framework interface are API mocks.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = assert(balance.perks.marksman.staggeringThrow)
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local function load(path,modules)
    local f=assert(loadfile(path))
    setfenv(f,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}))
    return f()
end
local Player,NPC={},{}
local Weapon={TYPE={MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11},
    objectIsInstance=function(item)return item and item.record~=nil end,
    record=function(item)return item.record end}
NPC.objectIsInstance=function(actor)return actor.type==NPC or actor.type==Player end
NPC.record=function(actor)return {id=actor.id,name=actor.id}end
NPC.stats={skills={marksman=function(actor)return {base=actor.skill,modified=actor.skill}end}}
local Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
    getEquipment=function(actor)return actor.weapon end,
    getStance=function(actor)return actor.stance or 0 end}
local types={Actor=Actor,Player=Player,NPC=NPC,Weapon=Weapon}
local events,activeActors={},{}
local function actor(id,kind,skill)
    local a={id=id,type=kind,skill=skill or 0,valid=true,received={},
        ATTACK_TYPE={NoAttack=0},controls={use=0,run=true}}
    function a:isValid()return self.valid end
    function a:sendEvent(name,data)self.received[#self.received+1]={name=name,data=data}end
    return a
end
local core={sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
local function owner(a)
    local interfaces={RequiemLeveling={getSkillBase=function()return a.skill end},
        RequiemPerks={getMarksmanStatus=function()return a.rawStatus end}}
    return load('scripts/Requiem/marksman_perk_effects.lua',{
        ['openmw.core']=core,['openmw.interfaces']=interfaces,['openmw.self']=a,
        ['openmw.types']=types,['scripts.Requiem.balance_config']=balance,
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
        ['scripts.Requiem.marksman_weapon_class']={classify=function(item)
            return item.class,item.record.id,'explicit-test-profile'
        end},
    })
end
local function bridge()
    return load('scripts/Requiem/marksman_perk_bridge_global.lua',{
        ['openmw.world']={activeActors=activeActors},
    })
end
local player=actor('player',Player,100)
local npc=actor('npc',NPC,100)
local receiver=actor('receiver',NPC,0)
activeActors[1],activeActors[2],activeActors[3]=player,npc,receiver
local global=bridge()
local function drain()
    local pending=events;events={}
    for _,event in ipairs(pending)do
        local fn=assert(global.eventHandlers[event.name],event.name)
        fn(event.data)
    end
end
local function last(a,source)
    for i=#a.received,1,-1 do
        local event=a.received[i]
        assert(event.name=='RequiemMarksmanActorOffenseSnapshot')
        if event.data.actor==source then return event.data.status end
    end
end
local function check(status,enabled,multiplier)
    assert(status.staggeringThrow==enabled)
    near(status.thrownStaggerForceMultiplier,multiplier)
end

-- Skill alone grants neither a player nor an NPC this perk. A player-local
-- profile event cannot replace framework ownership, even while it is pending.
local p,n=owner(player),owner(npc)
check(p.interface.getStatus(),false,1)
check(n.interface.getStatus(),false,1)
p.eventHandlers.RequiemMarksmanSetActorPerks({staggeringThrow=true})
check(p.interface.getStatus(),false,1)
p.engineHandlers.onActive();n.engineHandlers.onActive();drain()
check(last(receiver,player),false,1);check(last(receiver,npc),false,1)
player.rawStatus={skill=100,rangedCombatTraining=true,damageMultiplier=1.44,
    rangedFatigueMultiplier=.6,rangedFatigueReduction=.4,ammoArmorPenetrationMultiplier=2,
    quickShot=true,rapidReload=true,powerShot=true,stunningPrecision=true,
    staggeringThrow=false,thrownStaggerForceMultiplier=999}
p.engineHandlers.onUpdate(.1);drain()
check(last(receiver,player),false,1)
player.rawStatus.staggeringThrow=true
p.engineHandlers.onUpdate(.1);drain()
local st=assert(last(receiver,player));check(st,true,cfg.staggerForceMultiplier)
near(st.damageMultiplier,1.44);near(st.rangedFatigueMultiplier,.6)
near(st.ammoArmorPenetrationMultiplier,2)
assert(st.quickShot and st.rapidReload and st.powerShot and st.stunningPrecision)
local before=#events;p.engineHandlers.onUpdate(.1);assert(#events==before,'unchanged status republished')

-- Only the central number is authoritative; changing it changes the publication
-- signature even when framework ownership and all unrelated bonuses stay fixed.
local originalMultiplier=cfg.staggerForceMultiplier
cfg.staggerForceMultiplier=originalMultiplier+.5
p.engineHandlers.onUpdate(.1);assert(#events==1);drain()
check(last(receiver,player),true,cfg.staggerForceMultiplier)
cfg.staggerForceMultiplier=originalMultiplier
p.engineHandlers.onUpdate(.1);drain()
player.rawStatus.staggeringThrow=false
p.engineHandlers.onUpdate(.1);drain();check(last(receiver,player),false,1)
player.rawStatus.staggeringThrow=true
p.engineHandlers.onUpdate(.1);drain()

-- Explicit NPC flags are sanitized, persist across a fresh actor script, and
-- are never inherited from another actor or a caller-supplied numeric bonus.
n.eventHandlers.RequiemMarksmanSetActorPerks({rangedCombatTraining=true,preciseAim=true,
    quickShot=true,rapidReload=true,powerShot=true,stunningPrecision=true,
    staggeringThrow=true,thrownStaggerForceMultiplier=999})
drain();st=assert(last(receiver,npc));check(st,true,cfg.staggerForceMultiplier)
near(st.damageMultiplier,balance.perks.marksman.rangedCombatTraining.damageMultiplier
    *balance.perks.marksman.preciseAim.damageMultiplier)
assert(st.quickShot and st.rapidReload and st.powerShot and st.stunningPrecision)
local saved=n.engineHandlers.onSave()
assert(saved.npcPerks.staggeringThrow==true and saved.npcPerks.thrownStaggerForceMultiplier==nil)
n=owner(npc);check(n.interface.getStatus(),false,1)
n.engineHandlers.onLoad(saved);drain();check(last(receiver,npc),true,cfg.staggerForceMultiplier)
n.eventHandlers.RequiemMarksmanSetActorPerks({staggeringThrow='true',thrownStaggerForceMultiplier=999})
drain();check(last(receiver,npc),false,1)
n.eventHandlers.RequiemMarksmanSetActorPerks({staggeringThrow=true})
drain();n.eventHandlers.RequiemMarksmanSetActorPerks({clear=true});drain()
check(n.interface.getStatus(),false,1)
assert(n.engineHandlers.onSave().npcPerks.staggeringThrow==false)

-- Bow/crossbow classification and Ranger movement consume their existing flags;
-- owning the throwing perk does not free Heavy ranged movement or change class.
player.stance=1;player.controls.use=1
player.weapon={record={id='bow',type=Weapon.TYPE.MarksmanBow},class='heavy'}
player.controls.run=true;p.engineHandlers.onUpdate(.1);drain()
assert(player.controls.run==false and last(receiver,player).equippedClass=='heavy')
player.rawStatus.ranger=true;player.weapon.class='light';player.controls.run=true
p.engineHandlers.onUpdate(.1);drain();assert(player.controls.run==true)
player.weapon={record={id='crossbow',type=Weapon.TYPE.MarksmanCrossbow},class='heavy'}
player.controls.run=true;p.engineHandlers.onUpdate(.1);drain()
assert(player.controls.run==false and last(receiver,player).equippedClass=='heavy')
player.weapon={record={id='thrown',type=Weapon.TYPE.MarksmanThrown}}
player.controls.run=true;p.engineHandlers.onUpdate(.1);drain();assert(player.controls.run==true)
player.stance=0;player.controls.use=0

-- Late victims request the same two-field snapshot. GLOBAL reload drops only
-- its derived cache; local actors restore/recompute authoritative ownership.
receiver.received={}
global.eventHandlers.RequiemMarksmanActorOffenseRequest({actor=receiver})
check(last(receiver,player),true,cfg.staggerForceMultiplier)
check(last(receiver,npc),false,1)
global.engineHandlers.onLoad({})
receiver.received={};global.eventHandlers.RequiemMarksmanActorOffenseRequest({actor=receiver})
assert(#receiver.received==0,'GLOBAL retained stale pre-load ownership')
local playerSave=p.engineHandlers.onSave()
player.rawStatus.staggeringThrow=false
p=owner(player);p.engineHandlers.onLoad({npcPerks={staggeringThrow=true}})
n.engineHandlers.onLoad(n.engineHandlers.onSave());drain()
check(last(receiver,player),false,1);check(last(receiver,npc),false,1)
assert(playerSave.npcPerks.staggeringThrow==false,'player ownership was saved as an NPC profile')
receiver.received={};npc.valid=false
global.eventHandlers.RequiemMarksmanActorOffenseRequest({actor=receiver})
assert(last(receiver,npc)==nil and last(receiver,player),'request retained an invalid actor')
global.engineHandlers.onNewGame()
receiver.received={};global.eventHandlers.RequiemMarksmanActorOffenseRequest({actor=receiver})
assert(#receiver.received==0)
report('PASS Marksman actor/bridge: owned throwing flag/config multiplier, no skill-only or NPC auto grants, unchanged bonuses/Ranger/Bow/Xbow, publish signature, broadcast/request, explicit NPC save/load and player recomputation')
