-- Apprentice Restoration records and victim-local Healing Touch application.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local touch=balance.restorationHealing.healingTouch1
local poison=balance.restorationPoisonProtection.protection1
local t=assert(profiles.get(touch.spellId))
local p=assert(profiles.get(poison.spellId))
assert(catalog.get(touch.spellId).rank=='apprentice' and
    catalog.get(poison.spellId).rank=='apprentice')
assert(t.type=='channel' and t.channel.touchTarget and
    t.channel.healingPerSecond==5 and t.channel.upkeepPerSecond==2 and
    t.channelInterface=='RequiemDetectChannel' and t.prepareTime==.30 and
    t.quickCast.enabled and t.waitForPreparedAnimation and
    t.channelEmpowered and profiles.empoweredDefinition(t))
assert(p.type=='release' and p.releaseExecutor=='self-buff-direct' and
    p.releaseInterface=='RequiemRestorationHealing' and p.directBaseCost and
    p.exclusiveGroup==poison.family and p.exclusiveFamilyStrength==1 and
    p.quickCast.enabled and profiles.empoweredDefinition(p))
assert(balance.magicCasting.touchRange==320)

local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local definition=assert(source:match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local content={magicEffects={records={restorehealth={}}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1}}
local chunk=assert(loadstring(definition..'\nreturn registerCuratedRestorationSpell'))
setfenv(chunk,setmetatable({content=content,balance=balance,
    LPreferred=function(key)return key end},{__index=_G}))
local register=chunk()
assert(register(catalog.get(touch.spellId)))
assert(register(catalog.get(poison.spellId)))
local touchRecord=content.spells.records[touch.spellId]
local poisonRecord=content.spells.records[poison.spellId]
assert(touchRecord.cost==0 and touchRecord.effects[1].id==t.channel.effectId and
    touchRecord.effects[1].range==content.RANGE.Self) -- inert channel selector
assert(poisonRecord.cost==200 and #poisonRecord.effects==1 and
    poisonRecord.effects[1].id=='resistpoison' and
    poisonRecord.effects[1].range==content.RANGE.Self and
    poisonRecord.effects[1].duration==3600 and
    poisonRecord.effects[1].magnitudeMin==15 and
    poisonRecord.effects[1].magnitudeMax==15)
local empoweredPoison=assert(content.spells.records[poison.empoweredRecordId])
assert(empoweredPoison.effects[1].magnitudeMin==30 and
    empoweredPoison.effects[1].magnitudeMax==30 and
    empoweredPoison.effects[1].duration==poison.durationSeconds)

local actor={category='living',health=40,maxHealth=100}
actor.object=actor
local reports={}
local caster={sendEvent=function(_,name,data)
    assert(name=='RequiemRestorationTouchApplied')
    reports[#reports+1]=data
end}
package.loaded['openmw.self']=actor
package.loaded['openmw.core']={isWorldPaused=function()return false end,
    magic={effects={records={restorehealth={hitStatic='healing_hit',particle='heal.dds'}}}}}
package.loaded['openmw.types']={Static={record=function(id)
    assert(id=='healing_hit');return {model='healing.nif'}
end}}
local added,removed=0,0
package.loaded['openmw.animation']={addVfx=function(_,model,options)
    assert(model=='healing.nif' and options.loop and
        options.vfxId=='requiem_restoration_healing_touch_particles')
    added=added+1
end,removeVfx=function(_,id)
    assert(id=='requiem_restoration_healing_touch_particles')
    removed=removed+1
end}
package.loaded['scripts.Requiem.restoration_healing']={
    canReceiveHealing=function(target)return target.category=='living'end,
    restore=function(target,amount)
        if target.category~='living' then return 0 end
        local restored=math.min(math.max(0,amount),target.maxHealth-target.health)
        target.health=target.health+restored
        return restored
    end,
}
local healingStub=package.loaded['scripts.Requiem.restoration_healing']
healingStub.apply=function(target,amount,respite)
    return healingStub.restore(target,amount),0
end
local receiver=dofile('scripts/Requiem/restoration_healing_actor.lua')
local tick=receiver.eventHandlers.RequiemRestorationTouchTick
local stop=receiver.eventHandlers.RequiemRestorationTouchStop
for _,fps in ipairs({30,60,144}) do
    receiver.engineHandlers.onLoad()
    actor.health=40
    for _=1,fps do
        tick({caster=caster,token=fps,amount=touch.healthPerSecond/fps})
        receiver.engineHandlers.onUpdate(1/fps)
    end
    assert(math.abs(actor.health-45)<.00001)
    assert(reports[#reports].token==fps and reports[#reports].target==actor)
    stop({caster=caster,token=fps})
end
assert(added==3 and removed==3 and #reports==3) -- one XP signal per channel
actor.health=99
tick({caster=caster,token=200,amount=5})
assert(actor.health==100)
stop({caster=caster,token=200})
actor.category='undead';actor.health=40
tick({caster=caster,token=201,amount=5})
assert(actor.health==40)
actor.category='living'
tick({caster=caster,token=202,amount=5})
receiver.engineHandlers.onUpdate(.36) -- lost-caster safety net
assert(actor.health==45 and removed==5)
print('PASS Apprentice Restoration records, Touch actor-local healing at 30/60/144 FPS, cap, categories, VFX and one XP signal')
