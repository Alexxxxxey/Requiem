-- Real classifier, actor-local tag lifetime and supernatural weapon consumer.
-- OpenMW objects/APIs are modeled; native combat and quests remain UNTESTED.
local report=print
local rules=require('scripts.Requiem.actor_tag_rules')
local bearId='bm_bear_spr_unique'
local model='r\\bear_blond_larger.NIF'
local names={'Спиритический медведь','Spirit Bear'}
local function descriptor(id,name,kind)
    return{kind='creature',id=id,name=name,model=model,creatureType=kind or 'creature'}
end
local function living(tags)
    assert(tags.actor and tags.creature and tags.animal,'Spirit Bear lost its animal identity')
    assert(not(tags.undead or tags.ghost or tags.spirit),'Living Spirit Bear acquired undead-family tags')
end
for _,name in ipairs(names)do
    for _,id in ipairs({bearId,bearId:upper()})do
        local d=descriptor(id,name)
        living(rules.classify(d))
        assert(rules.detectionCategory(d)=='living','Spirit Bear detection changed')
        local nativeUndead=descriptor(id,name,'undead')
        assert(rules.classify(nativeUndead).undead,'Exact-ID exception overrode native Undead')
        assert(rules.detectionCategory(nativeUndead)=='undead')
        d.tags={undead=true,ghost=true}
        assert(rules.classify(d).undead and rules.classify(d).ghost,'Explicit descriptor tags were suppressed')
        living(rules.classify(d,{undead=false,ghost=false}))
    end
end
-- The exception is exact, never a broad ban on "spirit" or all bear names.
for _,d in ipairs({
    {kind='creature',id='ancestor_ghost',name='Ancestor Ghost',creatureType='undead'},
    {kind='creature',id='wraith',name='Wraith',creatureType='undead'},
    {kind='creature',id='foreign_spirit_bear',name='Spirit Bear',creatureType='creature'},
    {kind='creature',id=bearId..'_clone',name='Spirit Bear',creatureType='creature'},
})do
    local tags=rules.classify(d)
    assert(tags.undead and tags.ghost and tags.spirit,d.id..' lost existing ghost-family inference')
end
local skeleton={kind='creature',id='skeleton',creatureType='undead'}
assert(rules.classify(skeleton).undead and rules.detectionCategory(skeleton)=='undead')
local scamp={kind='creature',id='scamp',creatureType='daedra'}
assert(rules.classify(scamp).daedra and not rules.classify(scamp).undead)
assert(rules.detectionCategory(scamp)=='daedra')
local construct={kind='creature',id='centurion_spider',model='r\\centurion spider.NIF'}
assert(rules.classify(construct).construct and rules.classify(construct).dwemerconstruct)
assert(rules.detectionCategory(construct)=='construct')
local ash=rules.classify({kind='npc',id='dagoth ur',name='Ash Vampire',class='Ash Vampire'})
assert(ash.ashcreature and ash.humanoid and not ash.undead and not ash.vampire,
    'Ash NPC classification changed')

local currentVictim
local Creature={TYPE={Creatures=0,Daedra=1,Undead=2,Humanoid=3},
    objectIsInstance=function(a)return a.kind=='creature'end,
    record=function(a)return a.record end}
local NPC={objectIsInstance=function(a)return a.kind=='npc'end,
    record=function(a)return a.record end}
local Player={objectIsInstance=function(a)return a.kind=='player'end}
local Actor={stats={dynamic={health=function(a)
    assert(a==currentVictim,'Turn Undead wrote another actor Health')
    return a.health
end}},activeSpells=function(a)
    assert(a==currentVictim,'Turn Undead accessed another actor spells')
    return{add=function(_,options)a.fear[#a.fear+1]=options end}
end}
package.loaded['openmw.types']={Player=Player,NPC=NPC,Creature=Creature,Actor=Actor,Weapon={}}
package.loaded['openmw.core']={sendGlobalEvent=function()error('Turn Undead emitted unrelated global event')end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local interfaces={}
package.loaded['openmw.interfaces']=interfaces
local function actor(id,name,nativeType)
    return{id=id,recordId=id,kind='creature',type=Creature,
        record={name=name,model=model,type=nativeType or Creature.TYPE.Creatures,level=25},
        health={current=1000},fear={},isValid=function()return true end}
end
local function owner(a,saved)
    currentVictim=a
    package.loaded['openmw.self']=a
    package.loaded['scripts.Requiem.actor_tags']=nil
    local module=require('scripts.Requiem.actor_tags')
    if saved then module.engineHandlers.onLoad(saved)else module.engineHandlers.onInit()end
    interfaces.RequiemActorTags=module.interface
    assert(module.interfaceName=='RequiemActorTags' and module.interface.version==2)
    return module
end
local function assertLivingApi(api)
    living(api.getTagSet())
    assert(api.has('ANIMAL') and api.hasAll({'actor','animal','creature'}))
    assert(not api.hasAny({'undead','ghost','spirit'}))
    assert(table.concat(api.getTags(),',')=='actor,animal,creature')
end
local supernatural=require('scripts.Requiem.weapon_supernatural_effects')
local attacker={isValid=function()return true end}
for _,name in ipairs(names)do
    local a=actor(bearId,name)
    local tags=owner(a)
    assertLivingApi(tags.interface)
    local canonical=tags.engineHandlers.onSave().requiemActorTags
    assert(#canonical.add==0 and #canonical.remove==0,'Derived tags leaked into runtime save state')
    supernatural.applyEnchantmentPowers(a,attacker,30,0,true)
    assert(a.health.current==1000 and #a.fear==0,'Living Spirit Bear received Turn Undead damage/fear')
    -- Current-version reload rebuilds canonical tags from the source, without
    -- encoding a language-specific base classification in saved runtime tags.
    tags=owner(a,{requiemActorTags=canonical})
    assertLivingApi(tags.interface)
    tags.eventHandlers.RequiemActorTagsSet({add={'undead','spirit'},remove={'animal'}})
    assert(tags.interface.hasAll({'undead','spirit'}) and not tags.interface.has('animal'))
    local saved=tags.engineHandlers.onSave()
    a.record.name=name==names[1] and names[2] or names[1]
    tags=owner(a,saved)
    assert(tags.interface.hasAll({'undead','spirit'}) and not tags.interface.has('animal'),
        'Explicit runtime additions/removals were not preserved on reload')
    supernatural.applyEnchantmentPowers(a,attacker,30,0,true)
    assert(a.health.current==970 and #a.fear==1,'Explicit runtime undead override stopped working')
    tags.eventHandlers.RequiemActorTagsSet({clearRuntime=true})
    assertLivingApi(tags.interface)
    supernatural.applyEnchantmentPowers(a,attacker,30,0,true)
    assert(a.health.current==970 and #a.fear==1,'Cleared runtime override left stale undead behavior')
    tags=owner(a,tags.engineHandlers.onSave())
    assertLivingApi(tags.interface)
end
-- A real native Undead remains a positive through the same actor-local public
-- interface and the unchanged damage/fear resolver, including paid defenses.
local ghost=actor('ancestor_ghost','Ancestor Ghost',Creature.TYPE.Undead)
local tags=owner(ghost)
assert(tags.interface.hasAll({'undead','ghost','spirit'}))
supernatural.applyEnchantmentPowers(ghost,attacker,30,0,true)
local multiplier=require('scripts.Requiem.balance_config').perks.conjuration.mysticBanishment.bonusMagicDamagePerPower
assert(ghost.health.current==1000-30*multiplier and #ghost.fear==1,'Real ghost lost Turn Undead damage/fear')
local fear=ghost.fear[1]
assert(fear.id=='requiem_turn_undead_creature_proc' and fear.ignoreResistances
    and fear.ignoreSpellAbsorption and fear.ignoreReflect,'Native-paid fear route changed')
local sameIdUndead=actor(bearId,'Spirit Bear',Creature.TYPE.Undead)
tags=owner(sameIdUndead)
assert(tags.interface.has('undead'),'Actor-local exception overrode actual native Undead')
report('PASS: exact living Spirit Bear RU/EN tags and detection; native/explicit undead precedence; real actor_tags init/runtime/save-load parity and actual Turn Undead rejection/ghost positive; ghost/skeleton/Daedra/construct/ash NPC scope preserved; native gameplay UNTESTED')
