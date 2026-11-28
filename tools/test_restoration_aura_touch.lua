-- Touch Aura records, target-owned family replacement and timed actor healing.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local a=balance.restorationHealing.healingAura1
local b=balance.restorationHealing.healingAura2
assert(balance.magicCasting.touchRange==320)
assert(a.healthPerSecond==.2 and b.healthPerSecond==2)
assert(a.durationSeconds==1200 and b.durationSeconds==1200)
assert(a.touchBaseCost==50 and b.touchBaseCost==125)
local cases={{a.touchSpellId,'apprentice',50,.30},{b.touchSpellId,'expert',125,.60}}
local source=assert(io.open('scripts/Requiem/content.lua')):read('*a')
local definition=assert(source:match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local content={magicEffects={records={restorehealth={}}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1}}
local chunk=assert(loadstring(definition..'\nreturn registerCuratedRestorationSpell'))
setfenv(chunk,setmetatable({content=content,balance=balance,
    LPreferred=function(key)return key end},{__index=_G}))
local register=chunk()
for _,row in ipairs(cases) do
    local id,rank,cost,preparation=unpack(row)
    assert(catalog.get(id).rank==rank and catalog.get(id).school=='restoration')
    local profile=assert(profiles.get(id))
    assert(profile.type=='release' and profile.targetEffect=='healing-aura'
        and profile.delivery=='touch' and profile.deferTargetCost
        and profile.prepareTime==preparation and profile.quickCast.enabled
        and profiles.empoweredDefinition(profile))
    assert(profile.exclusiveGroup==a.family)
    assert(balance.magicCasting.channelAnimation.profiles[profile.animationProfile].group=='requiemcastaimed')
    assert(register(catalog.get(id)))
    local record=assert(content.spells.records[id])
    assert(record.cost==cost and #record.effects==1 and
        record.effects[1].range==content.RANGE.Touch and
        record.effects[1].duration==1200)
    assert(content.magicEffects.records[record.effects[1].id].onTouch)
end

local vec={}
vec.__index={length=function(v)return math.abs(v.x) end}
vec.__sub=function(x,y)return setmetatable({x=x.x-y.x},vec) end
local function point(x)return setmetatable({x=x},vec) end
local paused=false
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    magic={effects={records={restorehealth={hitStatic='VFX_Restore',particle='heal.dds'}}}}}
local types={Player={objectIsInstance=function(x)return x.kind=='player' end},
    Actor={objectIsInstance=function(x)return x.kind=='player' or x.kind=='npc' or x.kind=='creature' end,
        isDead=function(x)return x.dead==true end,
        activeSpells=function(x)return x.active end,
        stats={dynamic={health=function(x)return x.health end}}},
    Static={record=function()return {model='restore.nif'} end}}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={}
local healingStub={
    canReceiveHealing=function(x)return x.category=='living' and not x.dead end,
    restore=function(x,amount)
        if x.category~='living' or x.dead or x.health.current<=0 then return 0 end
        local value=math.min(amount,x.health.base-x.health.current)
        x.health.current=x.health.current+value
        return value
    end}
healingStub.apply=function(x,amount,respite)
    return healingStub.restore(x,amount),0
end
package.loaded['scripts.Requiem.restoration_healing']=healingStub
package.loaded['openmw.animation']={addVfx=function(_,_,options)
    assert(options.loop and options.vfxId=='requiem_restoration_healing_actor_particles')
end,removeVfx=function(_,id)assert(id=='requiem_restoration_healing_actor_particles') end}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
package.loaded['scripts.Requiem.surface_light_global']={} -- separate projectile family
package.loaded['scripts.Requiem.projectile_delivery']={
    launch=function()end,collision=function()end,expired=function()end,
    update=function()end,reset=function()end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['openmw.world']={vfx={spawn=function()end}}
local family=require('scripts.Requiem.restoration_aura_state')
local nextActiveId=0
local function target(kind,category,x)
    local t={kind=kind,category=category,position=point(x),valid=true,
        health={current=40,base=100,modifier=0}}
    function t:isValid()return self.valid end
    t.active=setmetatable({},{__index={
        add=function(self,payload)
            assert(payload.ignoreSpellAbsorption and payload.ignoreReflect and payload.ignoreResistances)
            nextActiveId=nextActiveId+1
            self[#self+1]={id=payload.id,activeSpellId=nextActiveId}
        end,
        remove=function(self,id)
            for index,entry in ipairs(self) do
                if entry.activeSpellId==id then table.remove(self,index);return end
            end
            error('missing active Aura source')
        end}})
    package.loaded['openmw.self']=t
    t.script=dofile('scripts/Requiem/restoration_healing_actor.lua')
    t.script.engineHandlers.onInit()
    function t:sendEvent(name,data)
        local handler=self.script.eventHandlers[name]
        if handler then handler(data) end
    end
    return t
end
local caster={kind='player',position=point(0),valid=true,events={}}
caster.cell={isInSameSpace=function()return true end}
function caster:isValid()return self.valid end
function caster:sendEvent(_,data)self.events[#self.events+1]=data end
local global=dofile('scripts/Requiem/targeted_spells_global.lua')
local function cast(id,t,power)
    local before=#caster.events
    global.eventHandlers.RequiemTargetedSpellCast({actor=caster,target=t,
        hitPosition=t and t.position,spellId=id,token=before+1,
        restorationPower=power})
    assert(#caster.events==before+1)
    return caster.events[#caster.events].result
end
local function sole(t,id)
    assert(#t.active==1 and t.active[1].id==id)
    local saved=t.script.engineHandlers.onSave().state
    assert(saved and saved.spellId==id)
    return saved
end
local npc=target('npc','living',100)
assert(cast(a.touchSpellId,npc)=='APPLIED')
assert(sole(npc,a.touchSpellId).remaining==1200)
npc.script.engineHandlers.onUpdate(1)
assert(math.abs(npc.health.current-40.2)<.00001)
assert(cast(a.touchSpellId,npc)=='APPLIED') -- equal-rank refresh
assert(sole(npc,a.touchSpellId).remaining==1200)
assert(cast(b.touchSpellId,npc)=='APPLIED') -- stronger replaces
assert(sole(npc,b.touchSpellId).remaining==1200)
assert(cast(a.touchSpellId,npc)=='STRONGER_ACTIVE')
assert(sole(npc,b.touchSpellId).remaining==1200)
npc.script.engineHandlers.onUpdate(1)
assert(math.abs(npc.health.current-42.2)<.00001)
assert(cast(b.touchSpellId,npc)=='APPLIED') -- same strength refreshes once
assert(sole(npc,b.touchSpellId).remaining==1200)
local saved=npc.script.engineHandlers.onSave()
npc.script.engineHandlers.onLoad(saved)
npc.script.engineHandlers.onUpdate(1)
assert(math.abs(npc.health.current-44.2)<.00001)
assert(sole(npc,b.touchSpellId).remaining==1199)
paused=true
npc.script.engineHandlers.onUpdate(3)
assert(sole(npc,b.touchSpellId).remaining==1199)
paused=false
npc.position=point(10000) -- Touch range is required only at application.
npc.script.engineHandlers.onUpdate(1)
assert(math.abs(npc.health.current-46.2)<.00001)
for _,fps in ipairs({30,60,144}) do
    local creature=target('creature','living',100)
    assert(cast(b.touchSpellId,creature)=='APPLIED')
    for _=1,fps do creature.script.engineHandlers.onUpdate(1/fps) end
    assert(math.abs(creature.health.current-42)<.00001)
end
local empoweredTarget=target('npc','living',100)
assert(cast(b.touchSpellId,empoweredTarget,
    {healingMultiplier=2.5,respiteEnabled=false})=='APPLIED')
assert(sole(empoweredTarget,b.touchSpellId).healthPerSecond==5)
empoweredTarget.script.engineHandlers.onUpdate(1)
assert(math.abs(empoweredTarget.health.current-45)<.00001)
for _,category in ipairs({'undead','vampire','daedra','construct'}) do
    local invalid=target('npc',category,100)
    assert(cast(a.touchSpellId,invalid)=='INVALID_CATEGORY' and #invalid.active==0)
    assert(cast(b.touchSpellId,invalid)=='INVALID_CATEGORY' and #invalid.active==0)
end
local edge=target('npc','living',balance.magicCasting.touchRange)
assert(cast(a.touchSpellId,edge)=='APPLIED')
local distant=target('npc','living',balance.magicCasting.touchRange+1)
assert(cast(a.touchSpellId,distant)=='OUT_OF_RANGE')
local dead=target('npc','living',100);dead.dead=true
assert(cast(b.touchSpellId,dead)=='INVALID_TARGET')
local changing=target('creature','living',100)
assert(cast(b.touchSpellId,changing)=='APPLIED')
changing.category='undead';changing.script.engineHandlers.onUpdate(.1)
assert(#changing.active==0 and changing.script.engineHandlers.onSave().state==nil)
-- The target, not the caster, owns the family: a second caster refreshes one source.
local secondCaster={kind='player',position=point(0),valid=true,events={},cell=caster.cell,
    isValid=caster.isValid,sendEvent=caster.sendEvent}
local original=caster
caster=secondCaster
local shared=target('npc','living',100)
assert(cast(a.touchSpellId,shared,{healingMultiplier=1.25,respiteEnabled=true})=='APPLIED')
assert(sole(shared,a.touchSpellId).healthPerSecond==.25)
assert(sole(shared,a.touchSpellId).respiteEnabled==true)
caster=original
assert(cast(a.touchSpellId,shared)=='APPLIED')
assert(sole(shared,a.touchSpellId).remaining==1200)
assert(sole(shared,a.touchSpellId).respiteEnabled==false)
assert(cast(b.touchSpellId,shared)=='APPLIED')
assert(sole(shared,b.touchSpellId).remaining==1200)
-- Self and Touch spell IDs share one target-owned strength/source scan.
local cross=target('npc','living',100)
cross.active:add({id=a.spellId,ignoreSpellAbsorption=true,ignoreReflect=true,ignoreResistances=true})
cross:sendEvent('RequiemHealingAuraApplied',{spellId=a.spellId})
assert(cast(b.touchSpellId,cross)=='APPLIED' and #cross.active==1)
assert(sole(cross,b.touchSpellId).strength==2)
local cross2=target('npc','living',100)
cross2.active:add({id=b.spellId,ignoreSpellAbsorption=true,ignoreReflect=true,ignoreResistances=true})
cross2:sendEvent('RequiemHealingAuraApplied',{spellId=b.spellId})
assert(cast(a.touchSpellId,cross2)=='STRONGER_ACTIVE')
assert(sole(cross2,b.spellId).strength==2)
print('PASS Touch Auras: profiles, content, target-owned family matrix, categories, FPS, save/load and multi-caster')
