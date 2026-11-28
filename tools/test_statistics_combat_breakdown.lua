-- Execute the actual read-only Combat display APIs, not copied UI formulas.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=read('scripts/Requiem/combat.lua')
local function between(first,last)
    local i=assert(source:find(first,1,true));local j=assert(source:find(last,i+#first,true))
    return source:sub(i,j-1)
end
local function compile(text,env)local f=assert(loadstring(text));setfenv(f,setmetatable(env,{__index=_G}));return f()end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local actor={equipment={[1]={ar=40},[2]={ar=10}}}
local worn=actor.equipment
local shield,unarmored=5,4
local types={MarksmanBow=10,MarksmanCrossbow=11,MarksmanThrown=12}
local env={self=actor,Creature={objectIsInstance=function()return false end},
    NPC={objectIsInstance=function()return true end},Armor={objectIsInstance=function(item)return item.ar~=nil end},
    Actor={getEquipment=function(a)return a.equipment end,activeEffects=function()
        return{getEffect=function()return{magnitude=shield}end}end,EQUIPMENT_SLOT={CarriedRight=1}},
    core={magic={EFFECT_TYPE={Shield='shield'}}},I={Combat={getEffectiveArmorRating=function(item)return item.ar end}},
    baseCombat={getArmorRating=function()error('Unexpected native armor fallback')end},
    ARMOR_RATING_SLOTS={{slot=1,weight=.5},{slot=2,weight=.5}},
    pure={effectMagnitude=function(_,key)return ({lightArmorPerPiece=3,unarmoredArmor=unarmored})[key]or 0 end},
    equipmentRuntime={getArmorSkill=function()return'lightarmor'end},
    mageArmorRuntime={getRating=function()return 30,20,1.5,50,60 end},
    DAMAGE_REDUCTION_PER_AR=.005,MAX_DAMAGE_REDUCTION=.8,MAX_ARMOR_PENETRATION=.8,DEBUG_LOGGING=false,
    require=function(name)assert(name=='scripts.Requiem.mage_armor_state');return{armored=function(_,equipment)return next(equipment)~=nil end}end,
}
local armor,display=compile(between('local function getArmorRating(', 'local function getAttackTypeName')
    ..'\nreturn getArmorRating,getRequiemDefenseDisplayStats',env)
near(armor(actor),66)
assert(select('#',armor(actor))==1,'Gameplay/default armor getters must retain one numeric return')
local d=display(actor)
near(d.armorRating,66);near(d.rawDamageReductionPercent,33);near(d.damageReductionPercent,33)
near(d.reductionPercentPerArmorRating,.5)
local a=d.armorContributions
near(a.physical,25);near(a.shield,5);near(a.perPiece,6);near(a.unarmored,0)
near(a.mageArmorRaw,20);near(a.mageArmorMultiplier,1.5);near(a.mageArmor,30)
near(a.physical+a.shield+a.perPiece+a.unarmored+a.mageArmor,a.total)
assert(actor.equipment==worn and worn[1].ar==40 and worn[2].ar==10,'Reading armor sources is nonmutating')
actor.equipment={};d=display(actor)
near(d.armorRating,39);near(d.armorContributions.unarmored,4);near(d.armorContributions.perPiece,0)
actor.equipment={[1]={ar=1000},[2]={ar=1000}};d=display(actor)
near(d.armorRating,1041);near(d.rawDamageReductionPercent,520.5)
near(d.damageReductionPercent,80);near(d.damageReductionOvercapPercent,440.5)

local ammo,thrown={},nil
local magic=.1
env.ARMOR_PENETRATION_ENABLED=true
env.NORMAL_MELEE_AP_MULTIPLIER=.5;env.POWER_MELEE_AP_MULTIPLIER=1.5
env.clamp=function(v,a,b)return math.max(a,math.min(b,v))end
env.WEAPON_PROFILES={
    [1]={subtype='sword_1h',skill='onehanded'},[2]={subtype='mace_1h',skill='onehanded'},
    [3]={subtype='greatsword_2h',skill='twohanded'},
}
env.Weapon={TYPE=types,record=function(item)return item end}
env.getExpertise=function()return nil,42 end
env.getGenericMeleeArmorPenetrationPercent=function(_,skill)return skill=='onehanded'and 5 or 10 end
env.getMeleeExplicitArmorPenetrationPercent=function(_,profile)
    if profile.subtype=='sword_1h'then return 20,15,5 end
    if profile.subtype=='mace_1h'then return 30,25,5 end
    return 30,20,10
end
env.getRangedExpertise=function()return .5,42 end
env.pure.rangedArmorPenetration=function()return magic end
env.ammoBalance={default={penetration=.4,boltPenetration=.5},crossbowPenetration={Neutral=.6,Silver=.9}}
env.equipmentRuntime.detectAmmoMaterial=function(record)return record.material or'Iron',0,record.penetration end
env.getEquippedAmmoRecordForTooltip=function(kind)return ammo[kind]end
env.Actor.getEquipment=function()return nil end
env.I.RequiemOffhandThrowTest={getSelected=function()return thrown end}
env.interface={}
compile(between('interface.getRequiemArmorPenetrationSummary = function(actor)',
    'interface.getRequiemDefenseDisplayStats')..'\nreturn true',env)
local summary=env.interface.getRequiemArmorPenetrationSummary
local s=summary(actor)
near(s.melee.onehanded.min,.1);near(s.melee.onehanded.max,.45)
assert(#s.melee.onehanded.profiles==2 and s.melee.onehanded.profiles[1].subtype=='mace_1h','Family order is stable')
for _,profile in ipairs(s.melee.onehanded.profiles)do
    near(profile.perkPercent+profile.magicPercent,profile.totalPercent)
    near(profile.normalPercent,profile.totalPercent*.5);near(profile.powerPercent,profile.totalPercent*1.5)
end
near(s.ranged.bow.max,.3);near(s.ranged.bow.min,.15)
near(s.ranged.crossbow.max,.4);near(s.ranged.thrown.max,.3)
near(s.ranged.bow.basePercent,40);near(s.ranged.bow.expertiseMultiplier,.5);near(s.ranged.bow.magicPercent,10)
near(s.ranged.bow.rawMaxPercent,30);near(s.ranged.bow.capPercent,80)
ammo[types.MarksmanBow]={penetration=.8}
ammo[types.MarksmanCrossbow]={material='Silver'}
thrown={type=types.MarksmanThrown,penetration=.3}
s=summary(actor)
near(s.ranged.bow.max,.5);near(s.ranged.bow.min,.25);near(s.ranged.bow.basePercent,80)
near(s.ranged.crossbow.max,.55);near(s.ranged.crossbow.basePercent,90)
near(s.ranged.thrown.max,.25);near(s.ranged.thrown.basePercent,30)
assert(s.ranged.thrown.reference=='equipped'and s.ranged.bow.reference=='equipped')
magic=1;s=summary(actor)
near(s.ranged.bow.max,.8);near(s.ranged.bow.min,.4);near(s.ranged.bow.rawMaxPercent,140)
env.ARMOR_PENETRATION_ENABLED=false
assert(summary(actor).enabled==false,'Disabled AP preserves its existing no-sources contract')
print('PASS Statistics Combat breakdown: actual armor components/default single return/read-only/cap, stable melee family sources, ranged material/perk/effect arithmetic, neutral/equipped/virtual ammo and separate per-attack cap')
