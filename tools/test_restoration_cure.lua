-- Focused Cure Disease records, target delivery and reserved-cost behavior.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local cfg=balance.restorationDiseaseCure
local poison=balance.restorationPoisonCure
local cases={
    {cfg.common.selfId,cfg.common,'self',15,'apprentice'},
    {cfg.common.touchId,cfg.common,'touch',15,'apprentice'},
    {cfg.blight.selfId,cfg.blight,'self',100,'adept'},
    {cfg.blight.touchId,cfg.blight,'touch',100,'adept'},
    {poison.selfId,poison,'self',25,'apprentice'},
    {poison.touchId,poison,'touch',75,'adept'},
}
local file=assert(io.open('scripts/Requiem/content.lua'))
local source=file:read('*a');file:close()
local definition=assert(source:match(
    '(local function registerCuratedRestorationSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local content={magicEffects={records={}},spells={records={},TYPE={Spell=1}},
    RANGE={Self=0,Touch=1}}
local chunk=assert(loadstring(definition..'\nreturn registerCuratedRestorationSpell'))
setfenv(chunk,setmetatable({content=content,balance=balance,
    LPreferred=function(key)return key end},{__index=_G}))
local register=chunk()
for _,row in ipairs(cases) do
    local id,def,mode,cost,rank=unpack(row)
    local meta=assert(catalog.get(id))
    local profile=assert(profiles.get(id))
    assert(meta.school=='restoration' and meta.rank==rank)
    local preparation=def==poison and (mode=='self' and poison.selfPreparationSeconds
        or poison.touchPreparationSeconds) or cfg.preparationSeconds
    assert(profile.type=='release' and profile.prepareTime==preparation)
    assert(profile.quickCast.enabled and not profiles.empoweredDefinition(profile))
    assert(register(meta))
    local record=assert(content.spells.records[id])
    assert(record.cost==cost and #record.effects==1)
    assert(record.effects[1].id==def.effectId and record.effects[1].duration==0)
    assert(record.effects[1].range==content.RANGE[mode=='self' and 'Self' or 'Touch'])
    assert(profile.releaseExecutor==(mode=='self' and 'self-buff-direct' or 'targeted-direct'))
    if mode=='touch' then
        assert(profile.delivery=='touch' and profile.deferTargetCost==true)
        assert(profile.animationProfile=='boundWeapon')
        local aimed=balance.magicCasting.channelAnimation.profiles[profile.animationProfile]
        assert(aimed.group=='requiemcastaimed') -- same existing on-target pose as Knock
    else
        assert(profile.animationProfile=='default')
    end
end
assert(balance.magicCasting.touchRange==320)
assert(poison.effectId=='curepoison')
print('PASS six native Cure records, ranks, costs, release profiles and shared Touch range')

local vec={}
vec.__index={length=function(v)return math.abs(v.x)end,
    normalize=function(v)return v end}
vec.__sub=function(a,b)return setmetatable({x=a.x-b.x},vec)end
vec.__add=function(a,b)return setmetatable({x=a.x+b.x},vec)end
vec.__mul=function(a,n)return setmetatable({x=a.x*n},vec)end
local function point(x)return setmetatable({x=x},vec)end
local caster={kind='player',position=point(0),valid=true,events={}}
caster.cell={isInSameSpace=function()return true end}
function caster:isValid()return self.valid end
function caster:sendEvent(name,data)self.events[#self.events+1]={name=name,data=data}end
local function target(category,x,diseases,kind)
    local obj={kind=kind or 'actor',category=category,position=point(x),valid=true,
        diseases=diseases or {},added={}}
    function obj:isValid()return self.valid end
    obj.activeSpells={add=function(_,payload)
        obj.added[#obj.added+1]=payload
        local effect=content.spells.records[payload.id].effects[1].id
        if effect=='curecommondisease' then obj.diseases.common=nil end
        if effect=='cureblightdisease' then obj.diseases.blight=nil end
        if effect=='curepoison' then obj.diseases.poison=nil end
    end}
    return obj
end
package.loaded['openmw.types']={
    Player={objectIsInstance=function(a)return a.kind=='player'end},
    Actor={objectIsInstance=function(a)return a.kind=='player' or a.kind=='actor' or a.kind=='creature' end,
        isDead=function(a)return a.dead==true end,
        activeSpells=function(a)return a.activeSpells end},
    Static={record=function()return {model='cure.nif'}end},
}
local vfx={}
local core={isWorldPaused=function()return false end,
    magic={effects={records={
        curecommondisease={hitStatic='VFX_Cure',particle='cure.dds'},
        cureblightdisease={hitStatic='VFX_Cure',particle='cure.dds'},
        curepoison={hitStatic='VFX_Cure',particle='cure.dds'},
    }}},
    l10n=function()return function(key)return key end end,
}
package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']={}
package.loaded['openmw.world']={vfx={spawn=function(...)vfx[#vfx+1]={...}end}}
package.loaded['scripts.Requiem.restoration_healing']={
    canReceiveHealing=function(a)return a.category=='living'end}
package.loaded['scripts.Requiem.mobility_spells']={update=function()end,reset=function()end}
package.loaded['scripts.Requiem.surface_light_global']={} -- separate projectile family
package.loaded['scripts.Requiem.projectile_delivery']={
    launch=function()end,collision=function()end,expired=function()end,
    update=function()end,reset=function()end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local global=dofile('scripts/Requiem/targeted_spells_global.lua')
local function cure(id,obj)
    local before=#caster.events
    global.eventHandlers.RequiemTargetedSpellCast({
        actor=caster,target=obj,hitPosition=obj.position,spellId=id,token=before+1,
    })
    assert(#caster.events==before+1)
    return caster.events[#caster.events].data.result
end
local mixed=target('living',100,{common=true,blight=true,corprus=true})
assert(cure(cfg.common.touchId,mixed)=='APPLIED')
assert(not mixed.diseases.common and mixed.diseases.blight and mixed.diseases.corprus)
assert(cure(cfg.blight.touchId,mixed)=='APPLIED')
assert(not mixed.diseases.blight and mixed.diseases.corprus)
assert(#mixed.added==2)
for _,payload in ipairs(mixed.added) do
    assert(payload.ignoreResistances and payload.ignoreSpellAbsorption
        and payload.ignoreReflect and payload.caster==caster)
end
for _,mode in ipairs({'self','touch'}) do
    for _,def in ipairs({cfg.common,cfg.blight}) do
        local diseased=target('living',100,{corprus=true})
        local id=def[mode=='self' and 'selfId' or 'touchId']
        if mode=='touch' then assert(cure(id,diseased)=='APPLIED')
        else diseased.activeSpells:add({id=id,effects={0}}) end
        assert(diseased.diseases.corprus)
    end
end
assert(cure(cfg.common.touchId,target('living',100,{}))=='APPLIED') -- no disease preflight
local poisoned=target('living',100,{poison=true,common=true,blight=true,corprus=true,
    damagehealth=true,weakness=true,elemental=true,attribute=true,protection=true})
poisoned.health=70
assert(cure(poison.touchId,poisoned)=='APPLIED')
assert(poisoned.diseases.poison==nil and poisoned.health==70)
for _,effect in ipairs({'common','blight','corprus','damagehealth','weakness',
    'elemental','attribute','protection'}) do assert(poisoned.diseases[effect]) end
assert(cure(poison.touchId,poisoned)=='APPLIED') -- no-poison cast still succeeds
assert(poisoned.health==70 and poisoned.diseases.protection)
local livingCreature=target('living',100,{poison=true},'creature')
livingCreature.health=52
assert(cure(poison.touchId,livingCreature)=='APPLIED')
assert(livingCreature.diseases.poison==nil and livingCreature.health==52)
for _,category in ipairs({'undead','vampire','daedra','construct'}) do
    local invalid=target(category,100,{common=true})
    assert(cure(cfg.common.touchId,invalid)=='INVALID_CATEGORY')
    assert(cure(poison.touchId,invalid)=='INVALID_CATEGORY')
    assert(#invalid.added==0 and invalid.diseases.common)
end
local distant=target('living',balance.magicCasting.touchRange+1,{common=true})
assert(cure(cfg.common.touchId,distant)=='OUT_OF_RANGE')
assert(#distant.added==0)
local edge=target('living',balance.magicCasting.touchRange,{common=true})
assert(cure(cfg.common.touchId,edge)=='APPLIED')
assert(#vfx==9) -- only successful Touch cures create impact VFX
print('PASS Touch Cure Poison removes only poison, preserves Health/protection/debuffs, rejects nonliving and never hits')

package.loaded['openmw.self']=caster
package.loaded['openmw.camera']={
    getPosition=function()return point(0)end,
    viewportToWorldVector=function()return point(1)end,
}
local sent
core.sendGlobalEvent=function(_,data)sent=data end
package.loaded['openmw.nearby']={asyncCastRenderingRay=function(callback)
    callback({hitObject=edge,hitPos=edge.position})
end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['openmw.util']={vector2=function()return {}end}
local messages={}
package.loaded['openmw.ui']={showMessage=function(message)messages[#messages+1]=message end}
local commits,refunds,xp,noise={},{},0,0
package.loaded['openmw.interfaces']={
    RequiemMagicCostTransaction={
        commitDirectReservation=function(token)commits[#commits+1]=token;return true end,
        refundDirectReservation=function(token)refunds[#refunds+1]=token;return true end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
        skillUsed=function(school)assert(school=='restoration');xp=xp+1 end},
}
package.loaded['openmw.animation']={}
local animationRoute=require('scripts.Requiem.cast_animation')
for _,def in ipairs({cfg.common,cfg.blight,poison}) do
    local profile=profiles.get(def.touchId)
    for _,mode in ipairs({'quick','preparedNormal'}) do
        local route=animationRoute.resolve(profile,mode)
        assert(route.group=='requiemcastaimedleft' and route.backend=='Requiem')
    end
end
package.loaded['scripts.Requiem.elemental_stream_player']={reset=function()end,update=function()end}
package.loaded['scripts.Requiem.elemental_projectile_aim']={}
local player=dofile('scripts/Requiem/targeted_spells_player.lua')
player.interface.release(cfg.common.touchId,false,'reserved-invalid')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='INVALID_CATEGORY'})
assert(refunds[1]=='reserved-invalid' and #commits==0 and xp==0)
player.interface.release(cfg.common.touchId,false,'reserved-success')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
assert(commits[1]=='reserved-success' and #commits==1 and xp==1 and noise==1)
player.interface.release(cfg.blight.touchId,false,'reserved-load')
player.engineHandlers.onLoad()
assert(refunds[2]=='reserved-load')
local auraTouch=balance.restorationHealing.healingAura1.touchSpellId
player.interface.release(auraTouch,false,'aura-weaker')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='STRONGER_ACTIVE'})
assert(refunds[3]=='aura-weaker' and messages[#messages]=='RestorationHealingAuraStrongerActive')
local priorXp=xp
player.interface.release(auraTouch,false,'aura-accepted')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
assert(commits[2]=='aura-accepted' and xp==priorXp+1)
player.interface.release(poison.touchId,false,'poison-rejected')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='INVALID_CATEGORY'})
assert(refunds[#refunds]=='poison-rejected')
priorXp=xp
player.interface.release(poison.touchId,false,'poison-accepted')
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
player.eventHandlers.RequiemTargetedSpellResult({token=sent.token,result='APPLIED'})
assert(commits[#commits]=='poison-accepted' and xp==priorXp+1)
print('PASS Touch reservation refund/commit, one XP per applied cast, noise and load cleanup')
