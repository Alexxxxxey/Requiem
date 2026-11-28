-- Pure contracts, LOAD records and the actual shared passive reconciler.
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.actor_trait_rules')
local cfg=balance.actorTraits
local animals=balance.creatures.animalBalance
local function has(list,id)
    for _,v in ipairs(list or {}) do if v==id then return true end end
    return false
end
local count,families=0,{}
for id,source in pairs(animals.sourceProfiles) do
    local p=rules.resolve(id)
    assert(p.managed and p.family==source.family,id)
    assert(cfg.speciesPackages[p.species],id..' missing species package')
    families[p.family]=true;count=count+1
    for _,spellId in ipairs(p.nativeSpellRemovals) do
        assert(spellId~='bm_bearregen_unique')
        assert(not has({'ataxia','ash woe blight','ash-chancre','black-heart blight','chanthrax blight',
            'collywobbles','crimson_plague','droops','helljoint','rotbone','swamp fever','witbane','yellow tick'},spellId))
    end
end
assert(count==115)
local familyCount=0;for _ in pairs(families) do familyCount=familyCount+1 end
assert(familyCount==47)
for id in pairs(animals.excludedRecords) do assert(not rules.resolve(id).managed,id) end
for _,id in ipairs({'oaab_rat','td_netch','rat_fake','bm_bear_fake'}) do
    local p=rules.resolve(id,{animal=true,undead=true})
    assert(not p.managed and next(p.passives)==nil and next(p.attack)==nil,id)
end
local p=rules.resolve('bm_bear_brown')
assert(p.passives.resistPoison==50 and p.passives.resistMagicka==nil)
assert(p.attack.armorPenetrationPercent==25 and p.attack.knockdownAttackKinds.heavyPower)
assert(has(p.nativeSpellRemovals,'regenerate [ability]') and has(p.nativeSpellRemovals,'resist magicka_50'))
p=rules.resolve('bm_bear_spr_unique')
assert(p.passives.resistMagicka==25 and p.attack.armorPenetrationPercent==25)
assert(not has(p.nativeSpellRemovals,'bm_bearregen_unique'))
p=rules.resolve('bm_bear_be_unique')
assert(p.passives.resistMagicka==nil and not has(p.nativeSpellRemovals,'bm_bearregen_unique'))
for _,id in ipairs({'bm_wolf_snow_unique','bm_bear_snow_unique'}) do
    p=rules.resolve(id);assert(p.passives.resistFrost==50 and p.passives.weaknessFire==nil)
    assert(has(p.nativeSpellRemovals,'frostbite') and has(p.nativeSpellRemovals,'weakness fire_50'))
end
assert(rules.resolve('alit').attack.onHit==nil)
for _,id in ipairs({'alit_diseased','alit_blighted'}) do
    assert(rules.resolve(id).attack.onHit.procId=='alitVenom')
end
for _,id in ipairs({'netch_betty','netch_betty_ilgn','netch_bull','netch_giant_unique'}) do
    p=rules.resolve(id)
    assert(p.passives.resistPoison==80 and p.passives.resistShock==85)
    assert(p.attack.onHit.procId=='netchVenom' and p.attack.onHit.spellId==cfg.onHitProcs.netchVenom.spellId)
end
assert(rules.resolve('dreugh').attack.armorPenetrationPercent==15)
assert(rules.resolve('dreugh_koal').attack.armorPenetrationPercent==25)
assert(rules.resolve('nix-hound').attack.armorPenetrationPercent==nil,'preserve existing unlisted AP fallback')
assert(rules.resolve('shalk').attack.elementalDamage.spellId==cfg.onHitProcs.shalkFire.spellId)
assert(cfg.onHitProcs.shalkFire.magnitude==10 and cfg.onHitProcs.shalkFire.durationSeconds==1)
for _,id in ipairs({'shalk','shalk_diseased','shalk_blighted','shalk_diseased_hram'}) do
    local attack=rules.resolve(id).attack
    assert(attack.elementalDamage.fire==10 and not attack.naturalPower)
    assert(attack.nativeCadence.intervalSeconds==2 and attack.nativeCadence.windupSeconds==.45)
end
assert(balance.alchemyPoison.paralysisRepeatProtectionSeconds==10)

-- Category rules work for any actor, with no production undead package. Each
-- more-specific layer overrides the same passive key rather than stacking it.
local synthetic={enabled=true,
    passiveEffects={resistPoison={effectId='resistpoison',nameKey='Poison'},resistMagicka={effectId='resistmagicka',nameKey='Magic'}},
    categoryPackages={{tag='undead',passives={resistPoison=70},attack={armorPenetrationPercent=1}}},
    speciesPackages={beast={passives={resistPoison=25},attack={armorPenetrationPercent=5}}},
    variantPackages={special={passives={resistPoison=50},attack={armorPenetrationPercent=10}}},
    individualPackages={['individual']={passives={resistPoison=75},attack={armorPenetrationPercent=15}}},
}
local syntheticAnimals={sourceProfiles={
    species={family='beast'},variant={family='beast',variant='special'},
    individual={family='beast',variant='special'},
}}
local sr=rules.newResolver(synthetic,syntheticAnimals)
for _,kind in ipairs({'player','npc','creature'}) do
    p=sr.resolve('unknown',{undead=true},{kind=kind})
    assert(p.managed and p.passives.resistPoison==70 and p.attack.armorPenetrationPercent==1)
    assert(#p.passiveAbilities==1)
end
assert(sr.resolve('unknown',nil,{kind='creature',creatureType='undead'}).passives.resistPoison==70)
for _,pair in ipairs({{'species',25,5},{'variant',50,10},{'individual',75,15}}) do
    p=sr.resolve(pair[1],{undead=true})
    assert(p.passives.resistPoison==pair[2] and p.attack.armorPenetrationPercent==pair[3])
    assert(#p.passiveAbilities==1)
end
synthetic.individualPackages.individual.passives.resistPoison=false
assert(next(sr.resolve('individual',{undead=true}).passives)==nil)
synthetic.individualPackages.individual.passives.resistPoison=75

-- Native Ability records and fixed poison DOT records. The marker is registered
-- later by alchemy_poison_content, so a second idempotent call supplies Scrib.
local content={spells={TYPE={Ability='ability',Spell='spell'},records={
    ['weakness frost_60']={effects={{id='native_weakness_frost'}}},
}},magicEffects={records={resistfire={},resistfrost={},resistshock={},resistmagicka={},resistpoison={},poison={},firedamage={}}},
    RANGE={Self='self',Touch='touch'}}
local contentRules=require('scripts.Requiem.actor_traits_content')
contentRules.register(content,function(key) return key end)
local defs=rules.passiveDefinitions()
for _,def in ipairs(defs) do
    local spell=assert(content.spells.records[def.id])
    assert(spell.type=='ability' and spell.cost==0 and spell.alwaysSucceedFlag)
    assert(#spell.effects==1 and spell.effects[1].range=='self' and spell.effects[1].duration==0)
    assert(spell.effects[1].magnitudeMin==def.magnitude and spell.effects[1].magnitudeMax==def.magnitude)
    assert(spell.effects[1].id~='reflect')
end
assert(content.spells.records.req_animal_poison_scrib==nil)
content.magicEffects.records.requiem_poison_paralysis={}
assert(contentRules.registerPoisonSpells(content,function(key) return key end)==1)
assert(contentRules.registerPoisonSpells(content)==0)
for _,id in ipairs({'alitVenom','kwamaVenom','netchVenom','scribParalysis','shalkFire'}) do
    local def=cfg.onHitProcs[id]
    local spell=assert(content.spells.records[def.spellId])
    local e=spell.effects[1]
    assert(e.id==def.effectId and e.magnitudeMin==def.magnitude and e.magnitudeMax==def.magnitude)
    assert(e.duration==def.durationSeconds and e.range=='touch')
end
local scrib=content.spells.records.req_animal_poison_scrib
assert(#scrib.effects==2 and scrib.effects[2].id=='poison')
assert(scrib.effects[2].magnitudeMin==0 and scrib.effects[2].magnitudeMax==0 and scrib.effects[2].duration==4)

local runtimeModule=require('scripts.Requiem.actor_traits')
local function fixture(id,module,records,kind)
    local actor={recordId=id};local tags={};local writes=0
    local book={}
    function book:add(record) book[record.id]=record;writes=writes+1 end
    function book:remove(spellId) book[spellId]=nil;writes=writes+1 end
    local function create(saved)
        local runtime=module.new({self=actor,Actor={spells=function() return book end},
            core={magic={spells={records=records}}},
            interfaces={RequiemActorTags={getTags=function() return tags end}},
            kind=function() return kind or 'creature' end})
        if saved then runtime.onLoad(saved) else runtime.onInit() end
        return runtime
    end
    return {actor=actor,book=book,create=create,setTags=function(v) tags=v end,writes=function() return writes end}
end
local records={}
for id,spell in pairs(content.spells.records) do spell.id=id;records[id]=spell end
for _,id in ipairs({'regenerate [ability]','resist magicka_50','resist paralysis','bm_bearregen_unique','ataxia','foreign_ability'}) do
    records[id]={id=id}
end
local f=fixture('bm_bear_brown',runtimeModule,records)
for _,id in ipairs({'regenerate [ability]','resist magicka_50','resist paralysis','ataxia','foreign_ability'}) do f.book[id]=records[id] end
local runtime=f.create();runtime.update()
assert(f.book['regenerate [ability]']==nil and f.book['resist magicka_50']==nil and f.book['resist paralysis']==nil)
assert(f.book.ataxia and f.book.foreign_ability)
assert(f.book[rules.resolve('bm_bear_brown').passiveAbilities[1]])
local revision=runtime.getRevision();local before=f.writes()
for _=1,2000 do runtime.update();runtime.getProfile();runtime.getRevision() end
assert(runtime.getRevision()==revision and f.writes()==before,'idle actor rebuilt or rewrote trait spells')
local saved=runtime.onSave();runtime=f.create(saved);runtime.update()
assert(f.writes()==before,'current load stacked or restored active native removals')
assert(#runtime.onSave().removedNative==3)
f.actor.recordId='bm_bear_be_unique';f.book.bm_bearregen_unique=records.bm_bearregen_unique
runtime.invalidate();runtime.update()
assert(f.book.bm_bearregen_unique,'quest regeneration was removed')
assert(f.book['resist magicka_50'] and f.book['resist paralysis'],'old native sources not restored on ownership change')
assert(f.book['regenerate [ability]']==nil,'base bear regeneration remains in replacement removal set')
assert(f.book.ataxia and f.book.foreign_ability)
f.actor.recordId='foreign_actor';runtime.invalidate();runtime.update()
assert(f.book['regenerate [ability]'],'removed native source was not restored after leaving managed species')
for _,def in ipairs(defs) do assert(f.book[def.id]==nil) end

-- Run the actual manager with synthetic general tag packages on all actor kinds.
local function syntheticRuntime(resolver)
    local chunk=assert(loadfile('scripts/Requiem/actor_traits.lua'))
    setfenv(chunk,setmetatable({require=function(name)
        if name=='scripts.Requiem.actor_trait_rules' then return resolver or sr end
        return require(name)
    end},{__index=_G}))
    return chunk()
end
local generic=syntheticRuntime()
local genericRecords={}
for _,def in ipairs(sr.passiveDefinitions()) do genericRecords[def.id]={id=def.id} end
for _,kind in ipairs({'player','npc','creature'}) do
    f=fixture('unknown',generic,genericRecords,kind)
    runtime=f.create();runtime.update();assert(not runtime.getProfile().managed)
    f.setTags({undead=true});runtime.invalidate();runtime.update()
    p=runtime.getProfile();assert(p.managed and #p.passiveAbilities==1 and f.book[p.passiveAbilities[1]])
    before=f.writes();saved=runtime.onSave();runtime=f.create(saved);runtime.update()
    assert(f.writes()==before,'tag package duplicate on '..kind..' load')
    f.setTags({});runtime.invalidate();runtime.update()
    assert(not runtime.getProfile().managed and f.book[p.passiveAbilities[1]]==nil)
end
-- The registered racial owner exports the trait API for all three actor kinds,
-- while its existing NPC racial package keeps its original scope and behavior.
for _,kind in ipairs({'player','npc','creature'}) do
    local Player,NPC,Creature={},{},{}
    local actor={recordId='unknown',type=kind=='player' and Player or (kind=='npc' and NPC or Creature)}
    local tags={};local book={};local writes=0
    local rr={test_race={id='test_race'},native_racial={id='native_racial'}}
    for id,record in pairs(genericRecords) do rr[id]=record end
    book.native_racial=rr.native_racial
    function book:add(record) self[record.id]=record;writes=writes+1 end
    function book:remove(id) self[id]=nil;writes=writes+1 end
    function NPC.objectIsInstance() return kind~='creature' end
    function NPC.record() return {race='breton'} end
    local types={Player=Player,NPC=NPC,Creature=Creature,Actor={spells=function() return book end}}
    local I={RequiemActorTags={getTags=function() return tags end}}
    local fakeRace={config=function() return {enabled=true,reconcileIntervalSeconds=0.5} end,
        normalizeRace=function(v) return v end,legacySpellIds=function() return {'native_racial'} end,
        profile=function() return {spells={{id='test_race'}}} end,
        allTraitSpellIds=function() return {'test_race'} end}
    local function install(savedData)
        local modules={['openmw.self']=actor,['openmw.types']=types,['openmw.interfaces']=I,
            ['openmw.core']={magic={spells={records=rr}}},
            ['scripts.Requiem.racial_traits']=fakeRace,['scripts.Requiem.actor_traits']=generic,
            ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
            ['scripts.Requiem.ability_catalog']={all=function() return {} end}}
        local chunk=assert(loadfile('scripts/Requiem/racial_effects.lua'))
        setfenv(chunk,setmetatable({require=function(name) return modules[name] or require(name) end},{__index=_G}))
        local mod=chunk()
        assert(mod.interfaceName=='RequiemActorTraits' and mod.interface.version==1)
        if savedData then mod.engineHandlers.onLoad(savedData) else mod.engineHandlers.onInit() end
        mod.engineHandlers.onUpdate(0.5)
        return mod
    end
    local mod=install()
    assert((book.test_race~=nil)==(kind~='creature'))
    assert((book.native_racial~=nil)==(kind=='creature'))
    tags={undead=true};mod.eventHandlers.RequiemActorTagsSet({add={'undead'}})
    mod.engineHandlers.onUpdate(0.5)
    p=mod.interface.getProfile()
    assert(p.managed and book[p.passiveAbilities[1]],kind..' actual registered owner missed category package')
    before=writes;mod=install(mod.engineHandlers.onSave())
    assert(writes==before,kind..' registered owner duplicated its saved spell sources')
    tags={};mod.eventHandlers.RequiemActorTagsSet({remove={'undead'}})
    mod.engineHandlers.onUpdate(0.5)
    assert(not mod.interface.getProfile().managed and book[p.passiveAbilities[1]]==nil)
end
-- A category's native-spell ownership must not restore a replaced vanilla
-- racial spell above the Requiem race package after that category is removed.
-- Use the real Nord/Breton catalog, and save/load while the removal is owned.
local actualRaces=require('scripts.Requiem.racial_traits')
for _,case in ipairs({{race='nord',legacy='immune to frost'},{race='breton',legacy='resist magicka_50'}}) do
    for _,kind in ipairs({'npc','player'}) do
        local categoryRules=rules.newResolver({enabled=true,
            categoryPackages={{tag='temporary_trait',nativeSpellRemovals={case.legacy}}}}, {})
        local component=syntheticRuntime(categoryRules)
        local Player,NPC,Creature={},{},{}
        local actor={recordId='test_'..case.race,type=kind=='player' and Player or NPC}
        local tags={temporary_trait=true};local book={};local writes,restores=0,0
        local rr={};rr[case.legacy]={id=case.legacy}
        for _,spellId in ipairs(actualRaces.allTraitSpellIds()) do rr[spellId]={id=spellId} end
        book[case.legacy]=rr[case.legacy]
        function book:add(record)
            self[record.id]=record;writes=writes+1
            if record.id==case.legacy then restores=restores+1 end
        end
        function book:remove(id) self[id]=nil;writes=writes+1 end
        function NPC.objectIsInstance() return true end
        function NPC.record() return {race=case.race} end
        local types={Player=Player,NPC=NPC,Creature=Creature,Actor={spells=function() return book end}}
        local I={RequiemActorTags={getTags=function() return tags end}}
        local function install(savedData)
            local modules={['openmw.self']=actor,['openmw.types']=types,['openmw.interfaces']=I,
                ['openmw.core']={magic={spells={records=rr}}},
                ['scripts.Requiem.racial_traits']=actualRaces,['scripts.Requiem.actor_traits']=component,
                ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
                ['scripts.Requiem.ability_catalog']={all=function() return {} end}}
            local chunk=assert(loadfile('scripts/Requiem/racial_effects.lua'))
            setfenv(chunk,setmetatable({require=function(name) return modules[name] or require(name) end},{__index=_G}))
            local mod=chunk()
            if savedData then mod.engineHandlers.onLoad(savedData) else mod.engineHandlers.onInit() end
            mod.engineHandlers.onUpdate(0.016)
            return mod
        end
        local mod=install()
        assert(book[case.legacy]==nil)
        for _,def in ipairs(actualRaces.profile(case.race).spells) do assert(book[def.id]) end
        local savedData=mod.engineHandlers.onSave()
        assert(has(savedData.actorTraits.removedNative,case.legacy),'test did not capture a real owned native racial source')
        before=writes;mod=install(savedData);assert(writes==before)
        tags={};mod.eventHandlers.RequiemActorTagsSet({remove={'temporary_trait'}})
        mod.engineHandlers.onUpdate(0.016)
        assert(restores==1,'test never exercised native source restoration')
        assert(book[case.legacy]==nil,kind..' '..case.race..' regained vanilla racial resistance after tag removal')
        for _,def in ipairs(actualRaces.profile(case.race).spells) do assert(book[def.id]) end
        before=writes;mod=install(mod.engineHandlers.onSave());assert(writes==before)
        assert(book[case.legacy]==nil and not mod.interface.getProfile().managed)
        for _=1,100 do mod.engineHandlers.onUpdate(0.016) end
        assert(writes==before,'steady race/trait revision caused repeated source writes')
    end
end
print('PASS: actor traits 115 sources/47 families, four-layer specificity, native Ability registration, fixed DOT/Cure witness, exact native removals, quest preservation, dynamic general tag packages, idle stability and current save/load')
