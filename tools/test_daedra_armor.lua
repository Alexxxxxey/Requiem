-- Real identity/armor readers and the production common Armor/AP calculation.
-- Native Object APIs are mocked; this is not an OpenMW damage/contact test.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.creatures.daedraBalance
local sections={}
package.loaded['openmw.storage']={globalSection=function(name)
    sections[name]=sections[name] or {}
    return {get=function(_,key)return sections[name][key]end,
        set=function(_,key,value)sections[name][key]=value end,
        getCopy=function()error('armor must not copy a registry on each read')end}
end}
local Actor={EQUIPMENT_SLOT={CarriedLeft='left'},
    getEquipment=function(a)return a.equipment end,activeEffects=function()return nil end}
local Armor={TYPE={Shield=4},objectIsInstance=function(item)return item.armor==true end,
    record=function(item)return {type=item.shield and 4 or 1}end}
package.loaded['openmw.types']={Actor=Actor,Armor=Armor}
local rules=require('scripts.Requiem.creature_balance_rules')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/combat.lua')
local functions=assert(source:match('(local function getArmorRating.-)\nlocal function getAttackTypeName'))
local adjust=assert(source:match('(local function adjustDamageForArmor.-)\nlocal function applyArmor'))
local currentPen=0
local self={recordId='scamp',creature=true,equipment={}}
local nativeReads=0
local env=setmetatable({self=self,Actor=Actor,Armor=Armor,
    Creature={objectIsInstance=function(a)return a.creature==true end},
    NPC={objectIsInstance=function(a)return a.npc==true end},
    baseCombat={getArmorRating=function(a)nativeReads=nativeReads+1;return a.nativeArmor or 0 end},
    core={magic={EFFECT_TYPE={Shield='Shield'}}},I={Combat={}},
    DAMAGE_REDUCTION_PER_AR=balance.combat.armorRating.damageReductionPerAR,
    MAX_DAMAGE_REDUCTION=balance.characterSheet.caps.physicalDamageReductionPercent/100,
    MAX_ARMOR_PENETRATION=balance.characterSheet.caps.armorPenetrationPercent/100,
    DEBUG_LOGGING=false,currentAttack={},
    buildPenetrationInfo=function()return {finalPen=currentPen}end,
    mageArmorRuntime={specialPhysicalReduction=function()return 0,0,0 end},
    logArmorHit=function()end,clamp=function(v,a,b)return math.max(a,math.min(b,v))end,
},{__index=_G})
local f=assert(loadstring(functions..'\n'..adjust..'\nreturn getArmorRating,getRequiemDefenseDisplayStats,adjustDamageForArmor'))
setfenv(f,env)
local armor,display,damage=f();env.I.Combat.getArmorRating=armor
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function actor(id,native)return {recordId=id,creature=true,equipment={},nativeArmor=native or 0}end
local expected={scamp=20,hunger=30,['winged twilight']=40,clannfear=50,daedroth=80,ogrim=100,
    atronach_flame=96,atronach_frost=120,atronach_storm=144,dremora=60,['golden saint']=80,ab_dae_darkseducer=80}
for id,value in pairs(expected)do
    local a=actor(id,10)
    local before=nativeReads
    near(armor(a),value+10);assert(nativeReads==before+1,'native Shield counted twice')
    near(display(a).armorRating,value+10)
    currentPen=0;near(damage(100,a),100*(1-math.min(.8,(value+10)*.005)))
    currentPen=.5;near(damage(100,a),100*(1-math.min(.8,(value+10)*.005)*.5))
end
local generated={}
for family,definition in pairs(cfg.families)do
    for _,tier in ipairs({'base','potent','superior'})do
        if definition[tier]then
            local id='generated:'..family:lower()..':'..tier
            generated[id]={family=family,tier=tier}
        end
    end
end
rules.publishGenerated(generated)
for id,profile in pairs(generated)do
    local family=cfg.families[profile.family]
    near(armor(actor(id)),family[profile.tier].naturalArmor or family.naturalArmor)
end
local function shield(id)return {recordId=id,armor=true,shield=true}end
for _,id in ipairs({'golden saint','ab_dae_darkseducer'})do
    local a=actor(id)
    a.equipment.left=shield('rq_cursed_daedric_shield');near(armor(a),100)
    a.equipment.left=nil;near(armor(a),80)
    a.equipment.left=shield('daedric_shield');near(armor(a),100)
    a.equipment.left={recordId='daedric_shield',armor=true,shield=false};near(armor(a),80)
    a.equipment.left=shield('unreviewed shield');near(armor(a),80)
end
local superior=actor('Generated:goldensaint:superior')
superior.equipment.left=shield('rq_cursed_daedric_towershield');near(armor(superior),130)
superior.equipment.left=nil;near(armor(superior),100)
superior.nativeArmor=100;near(armor(superior),200)
currentPen=0;near(damage(100,superior),20)
currentPen=.5;near(damage(100,superior),60)
near(display(superior).damageReductionPercent,80)
near(display(superior).damageReductionOvercapPercent,20)
for _,id in ipairs({'unreviewed animal','iron atronach','dremora_special_fyr','Generated:foreign'})do
    near(armor(actor(id,17)),17)
end
near(armor({recordId='human',nativeArmor=18}),18)
near(armor({recordId='npc',npc=true,nativeArmor=19}),19)
near(armor(),20)
local before=rules.naturalArmor('Generated:goldensaint:superior')
rules.publishGenerated({});near(rules.naturalArmor('Generated:goldensaint:superior'),0)
rules.publishGenerated(generated);near(rules.naturalArmor('Generated:goldensaint:superior'),before)
cfg.enabled=false;near(armor(actor('scamp',12)),12);cfg.enabled=true
report('PASS: all12 natural-armor families/34 tiers, actual shield20/30 with removal, native Shield once, common Armor/AP/cap/display and unknown actors; immutable registry reset/restore')
