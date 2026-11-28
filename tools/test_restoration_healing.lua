-- Focused model for canonical actor eligibility, healing and Aura lifecycle.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local healId=balance.restorationHealing.healSelf1.spellId
local auraId=balance.restorationHealing.healingAura1.spellId
local heal2Id=balance.restorationHealing.healSelf2.spellId
local aura2Id=balance.restorationHealing.healingAura2.spellId
local auraTouch1Id=balance.restorationHealing.healingAura1.touchSpellId
local auraTouch2Id=balance.restorationHealing.healingAura2.touchSpellId
local poisonId=balance.restorationPoisonProtection.protection1.spellId
local poisonCureId=balance.restorationPoisonCure.selfId
local heal=assert(profiles.get(healId))
local aura=assert(profiles.get(auraId))
assert(catalog.get(healId).rank=='novice' and catalog.get(auraId).school=='restoration')
assert(heal.type=='channel' and heal.channelInterface=='RequiemDetectChannel'
    and heal.channel.healingPerSecond==10 and heal.channel.upkeepPerSecond==5
    and heal.waitForPreparedAnimation and heal.prepareTime==.30
    and heal.channelEmpowered and profiles.empoweredDefinition(heal))
assert(aura.type=='release' and aura.releaseExecutor=='self-buff-direct'
    and aura.releaseInterface=='RequiemRestorationHealing'
    and aura.exclusiveGroup==balance.restorationHealing.healingAura1.family
    and aura.exclusiveFamilyStrength==1 and profiles.empoweredDefinition(aura))

local player={kind='player',recordId='player',health={current=40,base=100,modifier=0},active={}}
local types={}
types.Player={objectIsInstance=function(a)return a.kind=='player'end}
types.NPC={objectIsInstance=function(a)return a.kind=='npc'end,
    record=function(a)return {class=a.class or 'commoner'}end}
types.Creature={TYPE={Undead=1,Daedra=2,Humanoid=3},
    objectIsInstance=function(a)return a.kind=='creature'end,
    record=function(a)return {type=a.creatureType,model=a.model or ''}end}
types.Actor={isDead=function(a)return a.dead==true end,
    activeEffects=function(a)return {getEffect=function(_,id)
        return id=='vampirism' and {magnitude=a.vampire and 1 or 0} or nil end}end,
    spells=function(a)return a.abilities or {} end,
    stats={dynamic={health=function(a)return a.health end}},
    activeSpells=function(a)return a.active end}
types.Static={record=function(id)
    assert(id=='VFX_RestoreHealthHit' or id=='VFX_CureCommonHit'
        or id=='VFX_CureBlightHit' or id=='VFX_CurePoisonHit')
    return {model=id=='VFX_RestoreHealthHit' and 'restore_health_hit.nif' or 'cure_hit.nif'}
end}
package.loaded['openmw.types']=types
package.loaded['scripts.Requiem.detection_actor']=nil
package.loaded['scripts.Requiem.restoration_healing']=nil
local healing=require('scripts.Requiem.restoration_healing')
local function creature(id,t,model,summoned)
    return {kind='creature',recordId=id,creatureType=t,model=model or '',summoned=summoned,
        health={current=40,base=100,modifier=0}}
end
assert(healing.canReceiveHealing(player))
assert(healing.canReceiveHealing({kind='npc',recordId='test_npc',health={current=40,base=100,modifier=0}}))
assert(healing.canReceiveHealing(creature('rat',0)))
assert(not healing.canReceiveHealing({kind='npc',recordId='test_vampire',vampire=true}))
assert(not healing.canReceiveHealing(creature('skeleton',1,'',true)))
assert(not healing.canReceiveHealing(creature('scamp',2,'',true)))
assert(not healing.canReceiveHealing(creature('dwemer_clone',0,'r/g_centurionspider.nif')))
assert(healing.canReceiveHealing(creature('living_summon',0,'',true)))
assert(healing.restore(player,10)==10 and player.health.current==50)
assert(healing.restore(player,10*.25)==2.5 and player.health.current==52.5)
assert(healing.restore(player,100)==47.5 and player.health.current==100)
assert(healing.restore(player,10)==0)
player.vampire=true
assert(not healing.canReceiveHealing(player) and healing.restore(player,10)==0)
player.vampire=false

package.loaded['openmw.self']=player
local paused=false
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    magic={effects={records={restorehealth={
        hitStatic='VFX_RestoreHealthHit',particle='heal_particle.dds',
    },curecommondisease={hitStatic='VFX_CureCommonHit',particle='cure.dds'},
    cureblightdisease={hitStatic='VFX_CureBlightHit',particle='cure.dds'},
    curepoison={hitStatic='VFX_CurePoisonHit',particle='cure.dds'}}}}}
local channelProvider
package.loaded['openmw.interfaces']={RequiemDetectChannel={
    getProvider=function()return channelProvider end,
}}
local visualPresent=false
local cureImpacts=0
local heal2Impacts=0
package.loaded['openmw.animation']={
    addVfx=function(_,model,options)
        if model=='restore_health_hit.nif' and not options.loop then
            assert(options.vfxId=='requiem_restoration_heal_self_2_impact')
            heal2Impacts=heal2Impacts+1
            return
        end
        if model=='cure_hit.nif' then
            assert(not options.loop and options.vfxId=='requiem_restoration_cure_impact')
            cureImpacts=cureImpacts+1
            return
        end
        assert(model=='restore_health_hit.nif' and options.loop and
            options.vfxId=='requiem_restoration_healing_actor_particles')
        visualPresent=true
    end,
    removeVfx=function(_,id)
        assert(id=='requiem_restoration_healing_actor_particles')
        visualPresent=false
    end,
}
package.loaded['scripts.Requiem.debug_log']={print=function()end}
package.loaded['scripts.Requiem.restoration_healing_player']=nil
local script=require('scripts.Requiem.restoration_healing_player')
local api=script.interface
local update=script.engineHandlers.onUpdate
assert(api.canRelease(auraId)==true)
assert(api.canRelease(aura2Id)==true and api.canRelease(heal2Id)==true)
assert(api.canRelease(poisonId)==true)
for _,def in ipairs({balance.restorationDiseaseCure.common,balance.restorationDiseaseCure.blight}) do
    assert(api.canRelease(def.selfId)==true)
    assert(api.applied(def.selfId)==true)
end
player.health.current=70
player.active={{id=poisonId,activeSpellId=99}}
assert(api.canRelease(poisonCureId)==true and api.applied(poisonCureId)==true)
assert(player.health.current==70 and player.active[1].id==poisonId)
assert(cureImpacts==3)
player.vampire=true
local allowed,message=api.canRelease(auraId)
assert(not allowed and message=='RestorationHealingLivingOnly')
for _,id in ipairs({heal2Id,aura2Id}) do
    local eligible,rejection=api.canRelease(id)
    assert(not eligible and rejection=='RestorationHealingLivingOnly')
    assert(api.applied(id)==false)
end
local poisonAllowed,poisonMessage=api.canRelease(poisonId)
assert(not poisonAllowed and poisonMessage=='RestorationProtectionLivingOnly')
for _,def in ipairs({balance.restorationDiseaseCure.common,balance.restorationDiseaseCure.blight}) do
    local eligible,rejection=api.canRelease(def.selfId)
    assert(not eligible and rejection=='RestorationCureLivingOnly')
    assert(api.applied(def.selfId)==false)
end
assert(api.canRelease(poisonCureId)==false and api.applied(poisonCureId)==false)
assert(cureImpacts==3)
player.vampire=false
for _,startHealth in ipairs({1,80,100}) do
    player.health.current=startHealth
    assert(api.applied(heal2Id))
    assert(player.health.current==math.min(100,startHealth+40))
end
assert(heal2Impacts==3)
player.health.current=.01
player.active={{id=auraId,activeSpellId=1}}
function player.active:remove(id)
    for index,entry in ipairs(self) do if entry.activeSpellId==id then table.remove(self,index);return end end
end
assert(api.applied(auraId))
assert(visualPresent)
for _=1,600 do update(.1) end
assert(math.abs(player.health.current-12.01)<.001)
local saved=script.engineHandlers.onSave()
assert(math.abs(saved.state.remaining-1140)<.001)
assert(api.applied(auraId)) -- refresh, not stack
update(1)
assert(math.abs(player.health.current-12.21)<.001)
assert(math.abs(script.engineHandlers.onSave().state.remaining-1199)<.001)
script.engineHandlers.onLoad(script.engineHandlers.onSave())
assert(not visualPresent)
paused=true
local pausedHealth=player.health.current
local pausedRemaining=script.engineHandlers.onSave().state.remaining
update(10)
assert(player.health.current==pausedHealth and script.engineHandlers.onSave().state.remaining==pausedRemaining)
assert(visualPresent) -- current-version load restores presentation without advancing time
paused=false
update(1)
assert(math.abs(player.health.current-12.41)<.001)
player.vampire=true
update(1)
assert(#player.active==0 and script.engineHandlers.onSave().state==nil)
assert(math.abs(player.health.current-12.41)<.001 and not visualPresent)
player.vampire=false
player.active={{id=auraId,activeSpellId=2}}
function player.active:remove(id)
    for index,entry in ipairs(self) do if entry.activeSpellId==id then table.remove(self,index);return end end
end
assert(api.applied(auraId))
update(1200)
assert(script.engineHandlers.onSave().state==nil and #player.active==0 and not visualPresent)
player.active={{id=auraId,activeSpellId=4}}
assert(api.applied(auraId) and visualPresent)
player.active={}
update(.6)
assert(script.engineHandlers.onSave().state==nil and not visualPresent)
for _,fps in ipairs({30,60,144}) do
    player.health.current=40
    for _=1,fps do healing.restore(player,10/fps) end
    assert(math.abs(player.health.current-50)<.0001)
    player.health.current=40
    player.active={{id=auraId,activeSpellId=3}}
    assert(api.applied(auraId))
    for _=1,fps do update(1/fps) end
    assert(math.abs(player.health.current-40.2)<.0001 and visualPresent)
    script.engineHandlers.onInit()
    assert(not visualPresent)
end
channelProvider=healId
update(.1)
assert(visualPresent)
channelProvider=nil
update(.1)
assert(not visualPresent)
player.active={{id=auraId,activeSpellId=8},{id=poisonId,activeSpellId=9}}
function player.active:remove(id)
    for index,entry in ipairs(self) do if entry.activeSpellId==id then table.remove(self,index);return end end
end
assert(api.applied(auraId) and api.applied(poisonId))
update(1)
assert(#player.active==2 and player.active[1].id==auraId and player.active[2].id==poisonId)
local bothSaved=script.engineHandlers.onSave()
script.engineHandlers.onLoad(bothSaved)
assert(#player.active==2 and player.active[2].id==poisonId)
player.vampire=true
update(.1)
assert(#player.active==0 and script.engineHandlers.onSave().state==nil)
print('PASS Restoration living-only categories, summons, Health cap, Aura refresh, save/load and vampire cleanup')

player.vampire=false
local function setActiveSources(entries)
    player.active=entries
    function entries:remove(id)
        for index,entry in ipairs(self) do
            if entry.activeSpellId==id then table.remove(self,index);return end
        end
    end
end
player.health.current=40
setActiveSources({{id=auraId,activeSpellId=19}})
assert(api.applied(auraId))
update(1)
assert(math.abs(player.health.current-40.2)<.00001)
setActiveSources({{id=aura2Id,activeSpellId=20}})
assert(api.applied(aura2Id))
update(1)
assert(math.abs(player.health.current-42.2)<.00001)
assert(script.engineHandlers.onSave().state.strength==2)
paused=true
local pauseState=script.engineHandlers.onSave().state.remaining
update(10)
assert(script.engineHandlers.onSave().state.remaining==pauseState)
assert(math.abs(player.health.current-42.2)<.00001)
paused=false
for _,fps in ipairs({30,60,144}) do
    script.engineHandlers.onInit()
    player.health.current=40
    setActiveSources({{id=aura2Id,activeSpellId=20}})
    assert(api.applied(aura2Id))
    for _=1,fps do update(1/fps) end
    assert(math.abs(player.health.current-42)<.00001)
    local current=script.engineHandlers.onSave().state
    assert(current.spellId==aura2Id and current.strength==2)
    assert(math.abs(current.remaining-1199)<.00001)
end
player.health.current=99.9
update(1)
assert(player.health.current==100 and script.engineHandlers.onSave().state)
player.health.current=80
update(1)
assert(math.abs(player.health.current-82)<.00001)
local half=script.engineHandlers.onSave()
script.engineHandlers.onLoad(half)
assert(script.engineHandlers.onSave().state.strength==2)
assert(math.abs(script.engineHandlers.onSave().state.remaining-half.state.remaining)<.00001)
update(1)
assert(math.abs(player.health.current-84)<.00001) -- no doubled source after load
assert(api.applied(aura2Id))
assert(script.engineHandlers.onSave().state.remaining==1200)
update(1)
assert(math.abs(player.health.current-86)<.00001) -- recast is still 2 Health/s
setActiveSources({{id=aura2Id,activeSpellId=21},{id=poisonId,activeSpellId=22}})
assert(api.applied(aura2Id) and api.applied(poisonId))
update(1)
assert(#player.active==2 and math.abs(player.health.current-88)<.00001)
player.vampire=true
update(1)
assert(#player.active==0 and script.engineHandlers.onSave().state==nil)
assert(math.abs(player.health.current-88)<.00001 and not visualPresent)
player.vampire=false
player.health.current=40
setActiveSources({{id=auraTouch1Id,activeSpellId=30}})
script.eventHandlers.RequiemHealingAuraApplied({spellId=auraTouch1Id})
update(1)
assert(math.abs(player.health.current-40.2)<.00001 and visualPresent)
setActiveSources({{id=auraTouch2Id,activeSpellId=31}})
script.eventHandlers.RequiemHealingAuraApplied({spellId=auraTouch2Id})
update(1)
assert(math.abs(player.health.current-42.2)<.00001)
assert(script.engineHandlers.onSave().state.strength==2)
assert(api.applied(auraId)==false) -- a weak Self Aura cannot downgrade Touch II
assert(script.engineHandlers.onSave().state.spellId==auraTouch2Id)
script.engineHandlers.onInit()
player.health.current=10
assert(api.applied(heal2Id,true))
assert(math.abs(player.health.current-90)<.00001) -- Empowered 40 × 2
player.health.current=10
setActiveSources({{id=aura2Id,activeSpellId=32}})
assert(api.applied(aura2Id,true))
update(1)
assert(math.abs(player.health.current-14)<.00001) -- Empowered Aura II 2 × 2 per second
types.NPC.stats={skills={restoration=function()return {base=100,modified=200}end}}
package.loaded['openmw.interfaces'].RequiemPerks={isActive=function(id)
    return id=='requiem.restoration.improved_healing'
end}
player.health.current=10
setActiveSources({{id=aura2Id,activeSpellId=33}})
assert(api.applied(aura2Id,true))
update(1)
assert(math.abs(player.health.current-15)<.00001) -- 2 × 1.25 Improved Healing × 2 Empowered
player.health.current=10
setActiveSources({{id=aura2Id,activeSpellId=34}})
assert(api.applied(aura2Id,false))
update(1)
assert(math.abs(player.health.current-12.5)<.00001) -- same character, normal cast is only 2.5/s
print('PASS Adept Restoration instant Heal II, Aura II 30/60/144 FPS, cap, refresh, load, Poison coexistence and category cleanup')

local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local src=read('scripts/Requiem/perk_framework_integration.lua')
local requirement=assert(src:match('(local function ownedPerkRequirement%b().-)\nlocal function minimumBaseSkillRequirement'))
local block=assert(src:match('    %-%- Restoration rank mastery;.-\n(    do.-)    %-%- End Restoration base tree%.'))
local registered,trees,owned={},{},{}
local env=setmetatable({balance=balance,cfg=balance.perks,skillsSection='Skills',
    treeName=function(key)return key end,
    framework={registerConstellation=function(value)trees[#trees+1]=value end},
    minimumBaseSkillRequirement=function(s,v)assert(s=='restoration');return {skill=v}end,
    pointRequirement=function(id)return {id=id}end,
    registerTreePerk=function(_,perk,tree)registered[perk.id]={perk=perk,tree=tree}end,
    setRestorationActive=function(key,value)owned[key]=value end,
    stateData={funding={}},normalizeState=function()end,smithingCommon={byPerkId={}},
    number=function(v,f)return tonumber(v)or f end,
    l10n=function(key)return key end,descriptionWithPoints=function(value)return value end,
},{__index=_G})
local chunk=assert(loadstring(requirement..'\n'..block));setfenv(chunk,env);chunk()
local keys={'novice','apprentice','adept','expert','master','empowered_casting'}
for index,key in ipairs(keys) do
    local id='requiem.restoration.'..key
    local item=assert(registered[id])
    assert(item.perk.requirements[1].skill==({0,25,50,75,100,25})[index])
    if index>1 then
        local parent='requiem.restoration.'..(index==6 and 'apprentice' or keys[index-1])
        assert(item.tree.parent==parent)
        assert(item.perk.requirements[2].graph.perkIds[1]==parent)
        env.stateData.funding={}
        assert(not item.perk.requirements[2].check())
        env.stateData.funding[parent]=true
        assert(item.perk.requirements[2].check())
    end
    local stateKey=index==6 and 'empoweredCasting' or key
    item.perk.onAdd();assert(owned[stateKey]);item.perk.onRemove();assert(not owned[stateKey])
    assert(trees[1].positions[id])
end
for _,row in ipairs({
    {'focused_mind','focusedMind',25,'apprentice','FocusedMind'},
    {'improved_healing','improvedHealing',25,'apprentice','ImprovedHealing'},
    {'respite','respite',nil,'improved_healing','Respite'},
    {'exorcism','exorcism',75,'apprentice','Exorcism'},
}) do
    local id='requiem.restoration.'..row[1]
    local item=assert(registered[id])
    local parentIndex=row[3] and 2 or 1
    if row[3] then assert(item.perk.requirements[1].skill==row[3]) end
    assert(#item.perk.requirements==parentIndex+1)
    assert(item.perk.localizedName()=='PerkRestoration'..row[5]..'Name')
    local primary='requiem.restoration.'..row[4]
    assert(item.tree.parent==primary)
    assert(item.perk.requirements[parentIndex].graph.perkIds[1]==primary)
    env.stateData.funding={}
    assert(not item.perk.requirements[parentIndex].check())
    env.stateData.funding[primary]=true
    assert(item.perk.requirements[parentIndex].check())
    item.perk.onAdd();assert(owned[row[2]])
    item.perk.onRemove();assert(not owned[row[2]])
    assert(trees[1].positions[id])
end
local costSource=read('scripts/Requiem/magic_cost_rules.lua')
local costChunk=assert(loadstring(assert(costSource:match('(local function masteryMultiplier%b().-)\nlocal function perkActive'))..'\nreturn masteryMultiplier'))
local masteryOwned=true
setfenv(costChunk,setmetatable({balance=balance,number=env.number,
    hasMastery=function()return masteryOwned end},{__index=_G}))
local multiplier=costChunk()
assert(multiplier({school='restoration',rank='novice'})==.45)
masteryOwned=false
assert(multiplier({school='restoration',rank='novice'})==1)
print('PASS Restoration mastery and four special perks, thresholds, visible dependency graph and matching-rank cost')
