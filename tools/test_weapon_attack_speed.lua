-- Real LOAD, source-learning policy, pure reader and animation consumers.
-- Native equipped ActiveEffects lifetime is represented by engine aggregates;
-- real equip/swap timing and visuals remain OpenMW gameplay checks.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.constantMelee)
local speedId=balance.pureBonuses.effects.attackSpeed.id
assert(speedId=='requiem_fortify_attack_speed' and cfg.attackSpeedPercent==10)
local expected={
    ['steel broadsword of hewing']={source='dynamic hewing_en',skill=5,weaponType=1},
    ['steel claymore of hewing']={source='dynamic hewing_en',skill=5,weaponType=2},
    ['steel dagger of swiftblade']={source='dynamic swiftblade_en',skill=22,weaponType=0},
    ['steel spear of impaling thrust']={source='dynamic impaling thrust_en',skill=7,weaponType=6},
    ['steel war axe of deep biting']={source='dynamic deep biting_en',skill=6,weaponType=7},
    ['steel warhammer of smiting']={source='dynamic smiting_en',skill=4,weaponType=4},
}
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for key,entry in pairs(value)do out[key]=copy(entry)end;return out
end
local function equal(a,b)
    if type(a)~=type(b)then return false end
    if type(a)~='table'then return a==b end
    for key,value in pairs(a)do if not equal(value,b[key])then return false end end
    for key in pairs(b)do if a[key]==nil then return false end end
    return true
end
local function count(map)local n=0;for _ in pairs(map)do n=n+1 end;return n end
local function read(path)local file=assert(io.open(path));local text=file:read('*a');file:close();return text end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local body=assert(read('scripts/Requiem/content.lua'):match(
    '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local function register(profiles,missingSpeed)
    local templates={}
    for _,id in ipairs({'firedamage','frostdamage','shockdamage','restorehealth','dispel',
        'demoralizecreature','demoralizehumanoid',speedId})do
        if not missingSpeed or id~=speedId then
            templates[id]={id=id,existing=true,hasMagnitude=true,hasDuration=id~=speedId}
        end
    end
    local content={magicEffects={records=templates},
        enchantments={TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3},records={}},
        spells={TYPE={Spell=1},records={}},RANGE={Self=0,Touch=1,Target=2}}
    for _,case in pairs(expected)do
        content.enchantments.records[case.source]={type=2,isAutocalc=true,charge=175,cost=35,
            effects={{id='fortifyskill',skill=case.skill,range=0,area=0,duration=30,
                magnitudeMin=7,magnitudeMax=7}}}
    end
    local enchanting=setmetatable({elementalMelee={profiles={}},standardMelee={profiles={}},remainingMeleeOnStrike={profiles={}},
        constantMelee={profiles=profiles}},{__index=balance.enchantingMvp})
    local testBalance=setmetatable({enchantingMvp=enchanting},{__index=balance})
    local load=assert(loadstring(body..'\nreturn registerSupernaturalWeaponEffects'))
    setfenv(load,setmetatable({balance=testBalance,content=content,
        LPreferred=function(key)return key end},{__index=_G}))
    return content,load()()
end
local baseline,baseEffects=register({})
local actual,allEffects=register(cfg.profiles)
assert(not pcall(register,cfg.profiles,true),'LOAD silently authored CE before its existing pure MagicEffect')
assert(#cfg.profiles==6 and count(expected)==6)
assert(baseEffects==allEffects and equal(baseline.magicEffects.records,actual.magicEffects.records),
    'constant weapons added or rewrote an existing MagicEffect owner')
assert(equal(baseline.spells.records,actual.spells.records),'passive weapon gained a timed spell/controller')
for id,enchant in pairs(baseline.enchantments.records)do
    assert(equal(actual.enchantments.records[id],enchant),'original shared ENCH changed: '..id)
end
local byRecord,private={},{ }
for _,profile in ipairs(cfg.profiles)do
    local case=assert(expected[profile.recordId])
    assert(not byRecord[profile.recordId] and not private[profile.enchantmentId])
    assert(profile.sourceEnchantmentId==case.source and profile.sourceCastType=='on_use')
    assert(equal(profile.sourceEffectIds,{83}) and equal(profile.sourceEffectRanges,{0})
        and equal(profile.sourceSkillIds,{case.skill}),'wrong original Fortify Skill evidence')
    assert(profile.trigger=='constant' and profile.teaches=='attack_speed' and profile.disenchantable)
    assert(profile.charge==0 and profile.cost==0)
    local enchant=assert(actual.enchantments.records[profile.enchantmentId])
    assert(enchant.type==3 and enchant.isAutocalc==false and enchant.charge==0 and enchant.cost==0)
    assert(#enchant.effects==1)
    local effect=enchant.effects[1]
    assert(effect.id==speedId and effect.range==0 and effect.area==0 and effect.duration==0)
    assert(effect.magnitudeMin==10 and effect.magnitudeMax==10 and not effect.skill and not effect.attribute)
    byRecord[profile.recordId]=profile;private[profile.enchantmentId]=true
end
assert(count(actual.enchantments.records)==count(baseline.enchantments.records)+6)
report('PASS: six private native ConstantEffect Self Attack Speed10 ENCH, zero charges, original shared Fortify Skill payloads preserved; no new MagicEffect/spell/controller')

-- Existing PLAYER/GLOBAL learning analysis remains the sole source authority.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local results={}
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)results[name]=data;nativeSend(self,name,data)end
local function source(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='weapon',type=expected[profile.recordId].weaponType,
        enchant=profile.enchantmentId}
    f.enchants[profile.enchantmentId]=copy(actual.enchantments.records[profile.enchantmentId])
    f.enchants[profile.enchantmentId].type=f.core.magic.ENCHANTMENT_TYPE.ConstantEffect
    f.effects[speedId]={id=speedId,hasMagnitude=true,hasDuration=false}
    return f.object(id)
end
local function origin(id,original,kind)
    if kind=='poison'then
        local section=f.storageSections.RequiemWeaponPoisonCache
        section.origins=section.origins or {};section.origins[string.lower(id)]=original
    else
        local section=f.storageSections.RequiemSmithingUpgradeCache
        section.variants=section.variants or {};section.variants[string.lower(id)]={originalRecordId=original}
    end
end
local function commit(item)
    f.global.eventHandlers.RequiemEnchantingDisenchant({actor=f.actor,item=item,token=975,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,teaches={'fire_damage','paralysis'}})
    ui.flush();return assert(results.RequiemEnchantingDisenchantResult)
end
for _,profile in ipairs(cfg.profiles)do
    local item=source(profile)
    local plan=assert(f.rules.disenchantPlan(item))
    assert(plan.allowed and equal(plan.teaches,{'attack_speed'}))
    assert(f.rules.disenchantPlan(item,{attack_speed=true}).reason=='already-known')
    local result=commit(item)
    assert(result.ok and item.count==0 and equal(result.teaches,{'attack_speed'}),
        'GLOBAL trusted a supplied key instead of actual passive source')
    for _,kind in ipairs({'poison','temper'})do
        local id='Generated:haste-'..kind..':'..profile.recordId
        origin(id,profile.recordId,kind)
        local derived=source(profile,id)
        assert(f.rules.disenchantPlan(derived).allowed)
        assert(commit(derived).ok and derived.count==0)
    end
    for _,mutation in ipairs({'foreign-copy','unregistered-copy','different-enchant','wrong-effect','extra-effect',
        'missing-effect','strike-trigger','use-trigger','wrong-range','wrong-duration','wrong-power','random-power'})do
        local id=mutation=='foreign-copy'and 'foreign-haste-weapon'
            or mutation=='unregistered-copy'and 'Generated:unregistered-haste' or profile.recordId
        local altered=source(profile,id)
        local enchant=f.enchants[profile.enchantmentId]
        if mutation=='different-enchant'then
            f.enchants.unrelated_haste={effects={{id=speedId}}};f.records[id].enchant='unrelated_haste'
        elseif mutation=='wrong-effect'then enchant.effects[1].id='fortifyskill'
        elseif mutation=='extra-effect'then enchant.effects[2]={id='firedamage'}
        elseif mutation=='missing-effect'then enchant.effects={}
        elseif mutation=='strike-trigger'then enchant.type=f.core.magic.ENCHANTMENT_TYPE.CastOnStrike
        elseif mutation=='use-trigger'then enchant.type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse
        elseif mutation=='wrong-range'then enchant.effects[1].range=f.core.magic.RANGE.Touch
        elseif mutation=='wrong-duration'then enchant.effects[1].duration=1
        elseif mutation=='wrong-power'then enchant.effects[1].magnitudeMin=11;enchant.effects[1].magnitudeMax=11
        elseif mutation=='random-power'then enchant.effects[1].magnitudeMax=11 end
        assert(not f.rules.disenchantPlan(altered).allowed,'passive source accepted '..mutation)
        assert(not commit(altered).ok and altered.count==1,'GLOBAL accepted passive '..mutation)
    end
    ui.clearInventory();ui.clearState();source(profile).count=0
    ui.learn(profile.recordId,'attack_speed')
    local saved=f.copy(ui.client().engineHandlers.onSave())
    assert(saved.known.attack_speed and not saved.known.paralysis)
    ui.client().engineHandlers.onLoad(saved)
    assert(ui.client().interface.isKnown('attack_speed'))
end
report('PASS: all six sources teach Attack Speed through actual PLAYER/GLOBAL; registered poison/temper identities, private ENCH/type/range/duration/fixed-power guards and current PLAYER save')

-- Represent the engine's aggregate CE contribution, then use the real shared
-- reader. Equip/swap neither installs a Lua modifier nor changes native Speed.
local Player,NPC,Creature={},{},{}
local actor={actor=true,type=Player,effects={},spells={}}
local equipped
local Actor={EQUIPMENT_SLOT={CarriedRight=1},objectIsInstance=function(a)return a and a.actor==true end,
    getEquipment=function(a)assert(a==actor);return equipped end,
    activeEffects=function(a)return {getEffect=function(_,id)
        local value=a.effects[id]or 0
        if equipped then
            local enchant=actual.enchantments.records[equipped.record.enchant]
            if enchant and enchant.type==3 then
                for _,effect in ipairs(enchant.effects)do if effect.id==id then value=value+effect.magnitudeMin end end
            end
        end
        return {magnitude=value}
    end}end,
    activeSpells=function(a)return a.spells end}
local Weapon={TYPE={MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11},
    objectIsInstance=function(item)return item and item.weapon==true end,
    record=function(item)return item.record end}
package.loaded['openmw.types']={Actor=Actor,Weapon=Weapon,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.self']=actor
package.loaded['scripts.Requiem.pure_bonuses']=nil
local pure=require('scripts.Requiem.pure_bonuses')
actor.effects[speedId]=20 -- native aggregate of unrelated racial/general sources
actor.effects[balance.pureBonuses.effects.attackSlow.id]=25
local function equip(profile)
    equipped=profile and {weapon=true,record={type=expected[profile.recordId].weaponType,
        enchant=profile.enchantmentId}}or nil
end
local hooks={}
local interfaces={AnimationController={addPlayBlendedAnimationHandler=function(handler)hooks[#hooks+1]=handler end},
    RequiemPerks={weaponAttackSpeedMultiplier=function(subtype)return subtype and 1.2 or 1 end}}
package.loaded['openmw.interfaces']=interfaces
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local tempoBlock=assert(read('scripts/Requiem/attack_tempo.lua'):match(
    '(local function getWeaponRecord.-)\nlocal function autoReleaseEnabled'))
local tempo=assert(loadstring(tempoBlock..
    '\nreturn {multiplier=weaponPerkSpeedMultiplier,threshold=thresholdSeconds,normal=normalWindupSeconds}'))
setfenv(tempo,setmetatable({self=actor,I=interfaces,pure=pure,Actor=Actor,Weapon=Weapon,
    cfg=balance.combat.attackTempo,modeCfg=balance.combat.attackModes,
    PROFILE_BY_TYPE={[0]='shortBlade1H',[1]='longBlade1H',[2]='longBlade2H',[4]='warhammer2H',[6]='spear2H',[7]='axe1H'},
    equipmentStats={getWeaponStats=function()end},number=function(v,d)return tonumber(v)or d or 0 end,
    weaponSpecializations={forWeaponType=function()return {id='sword'}end}},{__index=_G}))
tempo=tempo()
dofile('scripts/Requiem/ranged_handling.lua');local hook=assert(hooks[1]);assert(#hooks==1)
local function playback(group,first,last,extra)
    local options={speed=1.4,startKey=first or 'start',stopKey=last or 'stop'}
    for key,value in pairs(extra or {})do options[key]=value end
    hook(group,options);return options.speed
end
local profileNames={[0]='shortBlade1H',[1]='longBlade1H',[2]='longBlade2H',[4]='warhammer2H',[6]='spear2H',[7]='axe1H'}
for _,profile in ipairs(cfg.profiles)do
    equip(profile);actor.type=Player
    near(pure.get(actor,'attackSpeedPercent').attackSpeedPercent,30)
    near(pure.get(actor,'attackSlowMultiplier').attackSlowMultiplier,.75)
    near(tempo.multiplier('sword'),1.2*1.3*.75)
    local tuning=balance.combat.attackTempo.profiles[profileNames[equipped.record.type]]
    near(tempo.threshold(),tuning.powerWindupSeconds/(1.2*1.3*.75))
    near(tempo.normal(),tuning.normalWindupSeconds/(1.2*1.3*.75))
    near(playback('weapononehand','chop start','chop max attack'),1.4,
        'player melee must not be accelerated a second time by NPC handling')
    actor.type=NPC
    near(playback('weapononehand','chop start','chop max attack'),1.4*1.3*.75)
    near(playback('attack1'),1.4*1.3*.75)
    near(playback('swimattack3'),1.4*1.3*.75)
    near(playback('weapononehand','chop follow start','chop follow stop'),1.4*1.3*.75)
    near(playback('weapononehand','chop start','chop max attack',{requiemStaffCast=true}),1.4)
    for _,group in ipairs({'walkforward','runforward','swimforward','spellcast','eqcastr','hit1','death1','idle'})do
        near(playback(group),1.4)
    end
    local movement=pure.get(actor,'movementSpeedPercent','movementSlowMultiplier')
    near(movement.movementSpeedPercent,0);near(movement.movementSlowMultiplier,1)
end
-- Swapping two CE weapons preserves one native contribution; unequip leaves
-- only unrelated sources, and unarmed attacks never gain weapon haste.
equip(cfg.profiles[1]);equip(cfg.profiles[2]);near(pure.get(actor,'attackSpeedPercent').attackSpeedPercent,30)
equip(nil);near(pure.get(actor,'attackSpeedPercent').attackSpeedPercent,20)
actor.type=Player;near(tempo.multiplier(nil),.75)
actor.type=NPC;near(playback('handtohand','chop start','chop max attack'),1.4*.75)
for _,group in ipairs({'walkforward','spellcast','hit1','idle'})do near(playback(group),1.4)end
actor.effects[balance.pureBonuses.effects.attackSlow.id]=0
near(playback('handtohand','chop start','chop max attack'),1.4)
near(actor.effects[speedId],20)
report('PASS: actual pure reader and player tempo timings/NPC animation hook combine native haste, racial/general sources, perks and slow once; no extra controller, hand-to-hand haste, cast/movement changes or swap accumulation')
