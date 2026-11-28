-- Real exact-source resolver and the full actor-local accuracy script. Native
-- API calls are modeled at their public boundary; this does not execute Bullet,
-- the engine hit roll or native disease delivery.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.creature_attack_profiles')
local function clone(value)
    if type(value)~='table' then return value end
    local result={};for key,item in pairs(value) do result[key]=clone(item) end
    return result
end
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local cases={
    {'rat',32,10,false},{'rat_cave_fgrh',32,10,false},
    {'rat_cave_fgt',32,10,false},{'rat_cave_hhte1',32,10,false},
    {'rat_diseased',32,10,true},{'rat_plague',32,10,true},
    {'rat_plague_hall1',32,10,true},{'rat_plague_hall1a',32,10,true},
    {'rat_blighted',32,15,true},{'rat_cave_hhte2',32,15,true},
    {'kwama forager',48,15,true},{'kwama forager_tb',48,15,true},
    {'kwama forager blighted',48,22,true},
    {'mudcrab',16,30,true},{'mudcrab-diseased',16,30,true},{'mudcrab_hrmudcrabnest',16,30,true},
    {'scrib',32,10,true},{'scrib diseased',32,10,true},{'scrib blighted',32,15,true},
    {'alit',48,65,true},{'alit_diseased',48,65,true},{'alit_blighted',48,94,true},
    {'kagouti',64,90,true},{'kagouti_diseased',64,90,true},{'kagouti_blighted',64,131,true},
    {'kagouti_mating',64,90,true},{'kagouti_hrk',64,105,true},
    {'shalk',32,25,true},{'shalk_diseased',32,25,true},
    {'shalk_blighted',32,36,true},{'shalk_diseased_hram',32,15,true},
}
local expected={}
for _,id in ipairs({'kwama worker','kwama worker entrance','kwama worker diseased'})do
    cases[#cases+1]={id,40,30,true}
end
cases[#cases+1]={'kwama worker blighted',40,44,true}
cases[#cases+1]={'kwama warrior',80,65,true}
cases[#cases+1]={'kwama warrior blighted',80,94,true}
cases[#cases+1]={'kwama warrior shurdan',80,94,true}
for _,id in ipairs({'netch_bull','netch_bull_ranched','netch_bull_ilgn'})do
    cases[#cases+1]={id,130,90,true,'flightRay'}
end
for _,id in ipairs({'netch_betty','netch_betty_ranched','netch_betty_ilgn'})do
    cases[#cases+1]={id,110,110,true,'flightRay'}
end
for id,source in pairs(balance.creatures.animalBalance.sourceProfiles)do
    if source.family=='kwamaQueen' then
        cases[#cases+1]={id,0,0,false}
        assert(profiles.resolve(id).stationary,id..': missing unconditional contact veto')
    end
end
for _,case in ipairs(cases) do
    local id,reach,damage,attacks=unpack(case)
    expected[id]=true
    local result=assert(profiles.resolve(id),id)
    assert(result.recordId==id and result.contactGeometry==(case[5] or 'surfaceGap') and result.reach==reach)
    assert(result.attacksEnabled==attacks,id..' changed healthy/aggressive attack policy')
    if not result.nativeAI then near(result.startGap,reach*balance.creatures.smallAnimals.bites.startGapMultiplier) end
    assert(profiles.resolve(id:upper())==result,'exact identity normalization lost '..id)
    for _,key in ipairs({'normal1','normal2','normal3'}) do
        assert(result[key].damage==damage,id..' '..key..' lost family damage')
        assert(result[key]~=balance.creatures.smallAnimals.bites[key],'resolved damage mutated shared animation config')
    end
end
local count=0
for id,name in pairs(balance.creatures.smallAnimals.profilesByRecordId) do
    if balance.creatures.smallAnimals.profiles[name].biteReach then
        count=count+1;assert(expected[id],'unreviewed exact source added to bite policy: '..id)
    else assert(profiles.resolve(id)==nil and not balance.creatures.smallAnimals.profiles[name].attacksEnabled) end
end
assert(count==#cases)
for _,id in ipairs({'rat_pack_rerlas','rat_rerlas','rat_telvanni_unique','rat_telvanni_unique_2',
    'rat_dead','rat_blighted_dead','tr_rat','td_rat','oaab_rat','rat_modded','@rat','kwama forager_modded',
    'oaab_kwama_forager','mudcrab_unique','dead_mudcrab','oaab_mudcrab','tr_mudcrab',
    'scrib_rerlas','scrib_vaba-amus','dead_scrib','scrib _0hp','scrib _dead','td_scrib',
    'generated:scrib','nix-hound blighted','netch_giant_unique','netch_bull_dead','netch_bull_dead_2',
    'oaab_netch_bull','netch_bull_custom','unknown'}) do
    assert(profiles.resolve(id)==nil,'inferred/admitted excluded creature '..id)
end
assert(profiles.resolve(nil)==nil)
local hound=balance.creatures.predatorTactics.attacks
assert(profiles.resolve('nix-hound')==hound and hound.reach==200 and hound.contactGeometry==nil)
assert(hound.normal.damage==55 and hound.power.damage==85 and hound.running.damage==75)
print('PASS: exact rats, foragers, wild mudcrabs and scribs resolve authored reach and damage; special actors and other sources excluded')

local changed=clone(balance)
changed.creatures.animalBalance.families.rat.damage=23
changed.creatures.animalBalance.families.kwamaForager.damage=41
changed.creatures.animalBalance.families.mudcrab.damage=37
changed.creatures.animalBalance.families.scrib.damage=12
changed.creatures.animalBalance.blighted.damageMultiplier=1.6
for _,case in ipairs({{'rat_diseased',23},{'rat_blighted',37},
    {'kwama forager',41},{'kwama forager blighted',66},{'mudcrab-diseased',37},
    {'scrib diseased',12},{'scrib blighted',19}}) do
    local result=assert(profiles.resolve(case[1],changed))
    for _,key in ipairs(result.normalVariants) do assert(result[key].damage==case[2]) end
end
assert(profiles.resolve('rat_diseased').normal1.damage==10,'override cache contaminated default balance')
assert(changed.creatures.smallAnimals.bites.normal1.damage==nil,'resolver copied damage into central animation source')
for _,path in ipairs({'enabled','bites'}) do
    local disabled=clone(balance)
    if path=='enabled' then disabled.creatures.smallAnimals.enabled=false
    else disabled.creatures.smallAnimals.bites.enabled=false end
    assert(profiles.resolve('rat_diseased',disabled)==nil)
    assert(profiles.resolve('nix-hound',disabled)==disabled.creatures.predatorTactics.attacks)
end
local missing=clone(balance);missing.creatures.animalBalance.sourceProfiles.rat_diseased=nil
assert(profiles.resolve('rat_diseased',missing)==nil,'missing animal stats gained an independent damage fallback')
print('PASS: bite damage follows changed family/blight config without duplicated constants/cache leakage; disabled or missing source stays unsupported')

local types={Player={},NPC={},Creature={},Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1,Spell=2}}}
types.Creature.objectIsInstance=function(actor) return actor.type==types.Creature end
types.Actor.getEquipment=function(actor,slot)
    assert(slot==types.Actor.EQUIPMENT_SLOT.CarriedRight)
    return actor.equipped
end
types.Actor.isInActorsProcessingRange=function(actor) return actor.processing~=false end
types.Actor.getStance=function() return types.Actor.STANCE.Weapon end
types.Actor.getSelectedSpell=function() return nil end
types.Actor.getSelectedEnchantedItem=function() return nil end
types.Actor.activeEffects=function(actor)
    return {modify=function(_,delta,id)
        actor.writes[#actor.writes+1]={delta=delta,id=id}
        actor.effects[id]=(actor.effects[id] or 0)+delta
    end}
end
local function creature(id) return {recordId=id,type=types.Creature} end
for _,case in ipairs(cases) do
    assert(profiles.ownsNativeContact(creature(case[1]),types),'owned bite could produce pre-Lua native effects: '..case[1])
end
for _,actor in ipairs({{type=types.Player,recordId='rat'}, {type=types.NPC,recordId='rat'},
    creature('scrib_rerlas'),creature('mudcrab_unique'),creature('nix-hound'),creature('rat_rerlas'),creature('td_rat'),
    {type=types.Creature,recordId='rat_diseased',equipped={recordId='steel dagger'}}}) do
    assert(not profiles.ownsNativeContact(actor,types),'native contact authority expanded to another actor/weapon')
end
assert(not profiles.ownsNativeContact(nil,types))

local function accuracy(actor)
    actor.effects=actor.effects or {fortifyattack=7,sanctuary=3,foreign=99}
    actor.writes=actor.writes or {}
    actor.controls=actor.controls or {}
    actor.ATTACK_TYPE={NoAttack=0}
    local modules={
        ['openmw.core']={magic={EFFECT_TYPE={FortifyAttack='fortifyattack',Sanctuary='sanctuary'}}},
        ['openmw.self']=actor,['openmw.types']=types,['openmw.interfaces']={},
        ['scripts.Requiem.balance_config']=balance,
        ['scripts.Requiem.creature_attack_profiles']=profiles,
        ['scripts.Requiem.bow_enchantments']={
            ownsPhysicalContact=function(item) return item and item.ownedPhysical==true end,
            ownsNpcContact=function(actor,item) return actor.type==types.NPC and item and item.ownedPhysical==true end,
            isOwnedMeleeSelector=function() return false end},
        ['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end},
    }
    local chunk=assert(loadfile('scripts/Requiem/combat_accuracy.lua'))
    setfenv(chunk,setmetatable({require=function(name) return assert(modules[name],name) end},{__index=_G}))
    return chunk()
end
local penalty=balance.combat.meleeContact.nativeMissPenalty
local bonus=balance.combat.accuracy.physicalContactFortifyAttack
assert(penalty>0 and bonus>0)
for _,case in ipairs(cases) do
    local actor=creature(case[1]);local api=accuracy(actor)
    api.engineHandlers.onUpdate(.016)
    near(actor.effects.fortifyattack,7-penalty)
    near(api.interface.getBreakdown().appliedFortifyAttack,-penalty)
    near(actor.effects.sanctuary,3);near(actor.effects.foreign,99)
    assert(#actor.writes==1 and actor.writes[1].id=='fortifyattack' and actor.writes[1].delta<0)
    api.engineHandlers.onUpdate(.016);assert(#actor.writes==1,'negative authority stacked per frame')
end
print('PASS: each owned bite source suppresses native success before disease, shield and block side effects')

for _,actor in ipairs({{type=types.Player,recordId='player'},{type=types.NPC,recordId='npc'},
    creature('scrib_rerlas'),creature('mudcrab_unique'),creature('nix-hound'),creature('rat_rerlas'),creature('oaab_rat'),
    {type=types.Creature,recordId='rat_diseased',equipped={recordId='steel dagger'}},
    {type=types.Creature,recordId='kwama forager',equipped={recordId='short bow',ranged=true}}}) do
    local api=accuracy(actor);api.engineHandlers.onUpdate(.016)
    near(actor.effects.fortifyattack,7+bonus)
    near(actor.effects.sanctuary,3);near(actor.effects.foreign,99)
end
local player={type=types.Player,recordId='player',equipped={ownedPhysical=true}}
accuracy(player).engineHandlers.onUpdate(.016)
near(player.effects.fortifyattack,7-penalty)
local inactive=creature('rat_diseased');inactive.processing=false
accuracy(inactive).engineHandlers.onUpdate(.016);assert(#inactive.writes==0)
print('PASS: ordinary Player/NPC/other Creature/quest/hound and equipped melee/ranged weapons keep native success; existing owned Player weapon suppression and processing guard preserved')

local actor=creature('rat_diseased');local first=accuracy(actor)
first.engineHandlers.onUpdate(.016)
local saved=clone(first.engineHandlers.onSave())
local writes=#actor.writes
local loaded=accuracy(actor)
loaded.engineHandlers.onLoad(saved);loaded.engineHandlers.onUpdate(.016)
assert(#actor.writes==writes,'current-save restore doubled the existing negative correction')
near(actor.effects.fortifyattack,7-penalty)
actor.equipped={recordId='steel dagger'}
loaded.engineHandlers.onUpdate(.016)
near(actor.effects.fortifyattack,7+bonus)
assert(#actor.writes==writes+1 and actor.writes[#actor.writes].delta==penalty+bonus)
loaded.engineHandlers.onUpdate(.016);assert(#actor.writes==writes+1)
actor.equipped=nil;loaded.engineHandlers.onUpdate(.016)
near(actor.effects.fortifyattack,7-penalty)
assert(actor.writes[#actor.writes].delta==-penalty-bonus)
saved=clone(loaded.engineHandlers.onSave());writes=#actor.writes
loaded.engineHandlers.onLoad(saved);loaded.engineHandlers.onUpdate(.016)
assert(#actor.writes==writes)
print('PASS: current-save negative offset survives fresh local-script load once; equipping/unequipping restores exact native/owned deltas without touching foreign effects')
