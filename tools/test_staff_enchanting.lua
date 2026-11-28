-- Real enchanting rules/transactions, generated staff routing and save state.
-- Engine objects/record APIs are mocked; no fixture grants or native playtest.
local printResult=print
local function copy(t)
    if type(t)~='table' then return t end
    local out={};for k,v in pairs(t) do out[k]=copy(v) end;return out
end
local records,enchants,effects,objects={},{},{},{}
local serial=0
local actor={id='player',events={},cell={}}
local inv={getAll=function() local out={};for _,o in ipairs(objects) do if o.count>0 and o.parentContainer==actor then out[#out+1]=o end end;return out end}
function actor:sendEvent(name,data) self.events[#self.events+1]={name=name,data=data} end
local function last(name)
    for n=#actor.events,1,-1 do local e=actor.events[n];if e.name==name then return e.data end end
end
local function object(id,count)
    serial=serial+1
    local obj={recordId=id,id='object'..serial,count=count or 1,data={},parentContainer=actor}
    function obj:isValid() return self.count>0 end
    function obj:remove(n) assert(not self.failRemove,'remove failure');assert(self.count>=n);self.count=self.count-n end
    function obj:moveInto(target) assert(target==inv);self.parentContainer=actor end
    objects[#objects+1]=obj;return obj
end
local function typeApi(kind)
    return {objectIsInstance=function(o) return o and records[o.recordId] and records[o.recordId].kind==kind end,
        record=function(o)
            local rec=records[type(o)=='string' and o or o and(o.recordId or o.id)]
            return rec and rec.kind==kind and rec or nil
        end,
        createRecordDraft=function(data) local out=copy(data.template or {});for k,v in pairs(data) do if k~='template' then out[k]=v end end;out.kind=kind;return out end}
end
local types={Weapon=typeApi('weapon'),Armor=typeApi('armor'),Clothing=typeApi('clothing'),Book=typeApi('book'),
    Miscellaneous=typeApi('misc'),Creature={record=function(id)return {name=id,soulValue=tonumber(id:match('%d+'))}end},
    Item={itemData=function(o)return o.data end},Player={objectIsInstance=function(a)return a==actor end},
    Actor={objectIsInstance=function(a)return a==actor end,
        activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects and a.effects[id] or 0}end}end,
        inventory=function(a) assert(a==actor);return inv end,
        EQUIPMENT_SLOT={CarriedRight=1,Helmet=2,Cuirass=3,Greaves=4,Boots=5,LeftPauldron=6,
            RightPauldron=7,LeftGauntlet=8,RightGauntlet=9},getEquipment=function()end}}
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
-- Deliberately different clothing values verify classification uses the public
-- API's named enum members, not hardcoded native numbers or Armor.TYPE.
types.Clothing.TYPE={Ring=0,Amulet=1,Robe=2,LGlove=3,RGlove=4,
    Shoes=20,Shirt=21,Pants=22,Skirt=23,Belt=24}
local I={}
local core={magic={effects={records=effects},enchantments={records=enchants,createRecordDraft=function(d)d.kind='enchant';return d end},
    RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}},
    l10n=function()return function(key,p) if not p then return key end;local s=key;for k,v in pairs(p)do s=s..' '..k..'='..v end;return s end end,
    getRealTime=function()return 0 end,getSimulationTime=function()return 0 end}
local world={createObject=object,createRecord=function(d)
    serial=serial+1;local r=copy(d);r.id='Generated:fixture'..serial
    if r.kind=='enchant' then enchants[r.id]=r else records[r.id]=r end
    return r
end}
package.loaded['openmw.core']=core;package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.world']=world
local storageSections={}
package.loaded['openmw.storage']={globalSection=function(name)
    storageSections[name]=storageSections[name] or {}
    local data=storageSections[name]
    return {get=function(_,key)return data[key]end,
        getCopy=function(_,key)return copy(data[key])end,
        set=function(_,key,value)data[key]=copy(value)end}
end}
package.loaded['scripts.Requiem.debug_log']={print=printResult,enabled=function()return false end}
package.loaded['scripts.Requiem.equipment_stats']={getRequiemValue=function()return nil end}
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.staff_profiles')
local staffs=require('scripts.Requiem.staff_enchanting')
local rules=require('scripts.Requiem.enchanting_rules')
for _,p in ipairs(profiles.all())do
    effects[p.markerEffectId]={id=p.markerEffectId,hasMagnitude=false,hasDuration=false}
    enchants[p.enchantmentId]={charge=p.maxCharge,cost=p.chargeCost,effects={{id=p.markerEffectId}}}
    local id=p.recordId or p.key..'_prototype'
    records[id]={id=id,name=id,kind='weapon',type=5,enchant=p.enchantmentId}
end
local count=0
for id,b in pairs(staffs.bases) do count=count+1;records[id]={id=id,kind='weapon',type=5,enchantCapacity=1,value=10,name=id} end
assert(count==8 and staffs.bases['wooden staff'].capacity==40
    and staffs.bases['steel staff'].capacity==120 and staffs.bases['silver staff'].capacity==140)
assert(require('scripts.Requiem.equipment_set_manifest').items['wooden staff'].craftable==false)
for _,recipe in ipairs(require('scripts.Requiem.crafting_recipe_catalog').smithing)do
    assert(recipe.resultId~='wooden staff','enchanting exception must not add a smithing recipe')
end
records.gem={id='gem',kind='misc',name='Gem'}
local function gem(power) local o=object('gem');o.data.soul='soul'..power;return o end
local maxOptions={maxSoulPower=600,allowDual=true}
local function plan(id,power,key) return rules.creationPlan(object(id),gem(power),{key},maxOptions) end
local fire='staff_requiem_fireball'
local effectCount,learnableCount,blockedCount=0,0,0
for key,def in pairs(staffs.entries) do
    effectCount=effectCount+1
    if def.policy=='learnable' then learnableCount=learnableCount+1 else blockedCount=blockedCount+1 end
    for id,base in pairs(staffs.bases) do
        local result,reason=plan(id,def.minimumSoulPower,key)
        if def.policy=='nontransferable' then
            assert(not result and reason=='incompatible-effect')
        else
            assert((result~=nil)==(base.capacity>=def.minimumCapacity),key..' / '..id)
            if result then
                assert(result.trigger=='use' and #result.effects==1 and result.effects[1].magnitude==0)
                assert(result.charge==def.minimumSoulPower*balance.enchantingMvp.staffs.chargeFromSoulMultiplier)
                local low,why=plan(id,def.minimumSoulPower-1,key);assert(not low and why=='staff-soul-too-weak')
            else assert(reason=='staff-capacity-too-low') end
        end
    end
end
assert(effectCount==28 and learnableCount==17 and blockedCount==11)
local _,reason=plan('wooden staff',600,fire);assert(reason=='staff-capacity-too-low','strong soul never compensates for weak base')
assert(plan('steel staff',90,fire),'approved Steel120 now reaches the unchanged Adept80 gate')
_,reason=plan('daedric staff',89,fire);assert(reason=='staff-soul-too-weak')
_,reason=rules.creationPlan(object('silver staff'),gem(90),{fire},{maxSoulPower=60});assert(reason=='soul-too-strong')
_,reason=rules.creationPlan(object('silver staff'),gem(120),{fire,'staff_requiem_icewind'},maxOptions);assert(reason=='staff-single-effect')
_,reason=plan('silver staff',120,'fire_damage');assert(reason=='incompatible-effect')
-- The exact capacity boundary is exercised independently of preset materials.
local savedCap=staffs.bases['silver staff'].capacity
staffs.bases['silver staff'].capacity=79;assert(not plan('silver staff',600,fire))
staffs.bases['silver staff'].capacity=savedCap;assert(plan('silver staff',90,fire))

local global=dofile('scripts/Requiem/enchanting_global.lua');I.RequiemEnchanting=global.interface
local function craft(id,power,key,options)
    local base,soul=object(id),gem(power);base.data.condition=33
    local data={actor=actor,item=base,soulGem=soul,effectKeys={key},hasFundamentals=true,maxSoulPower=600,token=1}
    for k,v in pairs(options or {})do data[k]=v end
    global.eventHandlers.RequiemEnchantingCreate(data)
    return last('RequiemEnchantingCreateResult'),base,soul
end
local result,base,soul=craft('silver staff',90,fire)
assert(not result.ok and result.reason=='effect-not-known' and base.count==1 and soul.count==1)
local function disenchant(id,opts)
    local o=object(id);for k,v in pairs(opts or {})do o[k]=v end
    global.eventHandlers.RequiemEnchantingDisenchant({actor=actor,item=o,token=2,hasFundamentals=true,
        recordId=id,enchantId=records[id].enchant,teaches={'staff_requiem_lightning_ray'}})
    return last('RequiemEnchantingDisenchantResult'),o
end
for _,key in ipairs({'magnus','hasedoki','boethiah','llotis','felen','wizard','marion','trebonius','herder','peacemaker','dawn','forefathers','llevule','wisdom','hellfire'}) do
    local p=profiles.byKey(key);local r,o=disenchant(p.recordId)
    assert(not r.ok and o.count==1,key..' protected')
end
records['unreviewed']={id='unreviewed',name='A staff',kind='weapon',type=5,enchant=profiles.byKey('steel_war').enchantmentId}
assert(not disenchant('unreviewed').ok)
records['steel staff of war'].mwscript='quest';assert(not disenchant('steel staff of war').ok);records['steel staff of war'].mwscript=''
assert(not disenchant('steel staff of war',{parentContainer={}}).ok)
assert(not disenchant('steel staff of war',{failRemove=true}).ok)
result=disenchant('steel staff of war');assert(result.ok and result.teaches[1]==fire,'GLOBAL derives knowledge instead of trusting supplied key')
assert(not disenchant('steel staff of war').ok,'known effects do not destroy another source')
local sun=disenchant('wooden staff of divine');assert(sun.ok and sun.teaches[1]=='staff_requiem_rest_sunfire')
local sunDef=staffs.get(sun.teaches[1]);assert(profiles.byKey(sunDef.templateKey).damageMultiplier==nil,'learn form, not found magnitude')
result,base,soul=craft('silver staff',90,fire);assert(result.ok and base.count==0 and soul.count==0)
local craftedId=result.resultRecordId
local craftedObj
for _,o in ipairs(objects)do if o.recordId==craftedId then craftedObj=o end end
local profile=assert(profiles.forItem(craftedObj))
assert(profile==profiles.byKey(profile.key) and profile==profiles.byRecord(craftedId))
assert(profile.spellId=='requiem_fireball' and profile.recordId==craftedId and profile.craftedEffectKey==fire)
assert(craftedObj.data.condition==33 and records[craftedId].enchantCapacity==140)
local ench=enchants[records[craftedId].enchant]
assert(ench.type==1 and ench.charge==900 and ench.cost==60 and ench.effects[1].range==2)
assert(#ench.effects==1 and ench.effects[1].id==balance.staffTest.markerEffectId and ench.effects[1].magnitudeMin==0)
local charge=require('scripts.Requiem.staff_charge')
assert(charge.reserve(craftedObj));assert(craftedObj.data.enchantmentCharge==840,'same GLOBAL charge path as authored staffs')
local recharge=assert(rules.rechargePlan(craftedObj,gem(1)));assert(recharge.rechargeAmount==10)
global.eventHandlers.RequiemEnchantingRecharge({actor=actor,item=craftedObj,soulGem=gem(1),token=3,hasFundamentals=true})
assert(last('RequiemEnchantingRechargeResult').ok and craftedObj.data.enchantmentCharge==850)
local state=copy(global.engineHandlers.onSave())
global.engineHandlers.onNewGame();assert(not profiles.byRecord(craftedId))
global.engineHandlers.onLoad(state)
assert(profiles.byRecord(craftedId) and charge.reserve(craftedObj) and craftedObj.data.enchantmentCharge==790)
assert(craft('silver staff',90,fire).ok,'current-save knowledge remains available')

-- Failed consumption produces neither a usable result nor knowledge loss.
local b,g=object('silver staff'),gem(90);g.failRemove=true
local before=#objects
global.eventHandlers.RequiemEnchantingCreate({actor=actor,item=b,soulGem=g,effectKeys={fire},hasFundamentals=true,maxSoulPower=600})
assert(not last('RequiemEnchantingCreateResult').ok and b.count==1 and g.count==1)
for n=before+1,#objects do assert(objects[n].count==0)end
b.failRemove=true;g.failRemove=false
before=#objects
global.eventHandlers.RequiemEnchantingCreate({actor=actor,item=b,soulGem=g,effectKeys={fire},hasFundamentals=true,maxSoulPower=600})
assert(not last('RequiemEnchantingCreateResult').ok and b.count==1 and g.count==0)
assert(objects[#objects].recordId=='gem' and objects[#objects].data.soul=='soul90' and objects[#objects].count==1)

-- Existing strike / dual / constant enchanting retains its old budgets.
records.sword={id='sword',kind='weapon',type=1,enchantCapacity=100,name='Sword'}
records.ring={id='ring',kind='clothing',type=0,enchantCapacity=100,name='Ring'}
effects.firedamage={id='firedamage',hasMagnitude=true,hasDuration=true}
effects.frostdamage={id='frostdamage',hasMagnitude=true,hasDuration=true}
effects.shield={id='shield',hasMagnitude=true,hasDuration=true}
local ordinary=assert(plan('sword',100,'fire_damage'));assert(ordinary.trigger=='strike' and ordinary.magnitude==9 and ordinary.charge==100 and ordinary.cost==10)
local dual=assert(rules.creationPlan(object('sword'),gem(100),{'fire_damage','frost_damage'},maxOptions));assert(dual.effects[1].magnitude==5 and dual.effects[2].magnitude==5 and dual.cost==12)
assert(plan('ring',100,'shield').trigger=='constant')
assert(not plan('sword',100,fire))
-- Weapon and armor TYPE values overlap; an armor slot must not become a staff.
records.bracer={id='bracer',kind='armor',type=types.Armor.TYPE.LBracer,enchantCapacity=100,name='Bracer'}
assert(plan('bracer',100,'shield').trigger=='constant')
records.enchanted_bracer={id='enchanted_bracer',kind='armor',type=types.Armor.TYPE.LBracer,enchant='bracer_enchantment'}
enchants.bracer_enchantment={charge=0,effects={{id='shield'}}}
local bracer=object('enchanted_bracer')
global.eventHandlers.RequiemEnchantingDisenchant({actor=actor,item=bracer,hasFundamentals=true,
    recordId=bracer.recordId,enchantId='bracer_enchantment',teaches={'shield'}})
assert(last('RequiemEnchantingDisenchantResult').ok and bracer.count==0)
-- Recreate PLAYER's profile view from a real GLOBAL message, not a shared module cache.
local stateAfter=copy(global.engineHandlers.onSave())
I.RequiemEnchanting=nil
assert(not profiles.forItem(craftedObj))
global.eventHandlers.RequiemEnchantingStaffRequest({actor=actor})
local sync=last('RequiemEnchantingStaffProfiles')
local clientProfiles={};for id,entry in pairs(sync.entries)do clientProfiles[id]=staffs.profile(entry)end
I.RequiemEnchanting={getCraftedStaffProfile=function(id)return clientProfiles[id]end}
assert(profiles.forItem(craftedObj).spellId=='requiem_fireball')
records[craftedId].enchant='foreign';assert(not profiles.forItem(craftedObj));records[craftedId].enchant=profile.enchantmentId
printResult('PASS: 7 recipe bases plus found wooden staff, 28 casting forms/17 transferable, two independent threshold boundaries, perk cap, source protections, full learn/create/native charge/recharge, current-save registry, rollback, ordinary enchanting')
-- A real service request identifies the NPC in the customer's cell.
types.NPC = {objectIsInstance=function(o) return o.type == types.NPC end,
    getFactionRank=function(customer,id) return customer.factions[id] or 0 end,
    isExpelled=function(customer,id) return customer.expelled[id] == true end,
    record=function(o) return {servicesOffered={Enchanting=o.offersEnchanting}} end}
actor.factions,actor.expelled = {},{}
types.Actor.isDead = function(o) return o.dead == true end
local function artisan(id)
    return {recordId=id, type=types.NPC, enabled=true, cell=actor.cell, offersEnchanting=true,
        isValid=function() return true end}
end
return {core=core,types=types,I=I,actor=actor,artisan=artisan,inv=inv,records=records,objects=objects,
    object=object,gem=gem,global=global,globalState=stateAfter,copy=copy,profiles=profiles,staffs=staffs,
    storageSections=storageSections,enchants=enchants,effects=effects,rules=rules,last=last}
