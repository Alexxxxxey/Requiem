-- Native-shaped API model: actual bow adapters, enchanting charge reader and
-- Ward/Mirror owner. No starter issuance, full-charge or duplicate-grant tests.
local f=dofile('tools/test_staff_enchanting.lua')
local core,types,I=f.core,f.types,f.I
core.isWorldPaused=function()return false end
local balance=require('scripts.Requiem.balance_config')
local world=package.loaded['openmw.world']
local enchantments=core.magic.enchantments.records
core.magic.spells={records={}}
local spells,queue,sounds,visuals={},{},{},{}
local function near(a,b) assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b)) end
local function vec(x)
    return setmetatable({x=x,length=function(v)return math.abs(v.x)end},
        {__sub=function(a,b)return vec(a.x-b.x)end})
end
local room={id='test',isExterior=false}
local function actor(id,x)
    local a={id=id,recordId=id,isActor=true,position=vec(x),cell=room,events={}}
    function a:isValid() return not self.invalid end
    function a:sendEvent(name,data) queue[#queue+1]={target=self,name=name,data=data} end
    return a
end
local shooter=f.actor
shooter.isActor=true;shooter.position=vec(0);shooter.cell=room
shooter.isValid=function()return true end
shooter.sendEvent=actor('prototype',0).sendEvent
local victim=actor('victim',100)
local nearby=actor('nearby',110)
local distant=actor('distant',1000)
local elsewhere=actor('elsewhere',105);elsewhere.cell={id='other',isExterior=false}
world.activeActors={shooter,victim,nearby,distant,elsewhere}
world.vfx={remove=function()end}
types.Actor.objectIsInstance=function(o)return o and o.isActor==true end
types.Actor.isDead=function(o)return o.dead==true end
types.Actor.activeEffects=function(o)
    return {getEffect=function(_,id)return {magnitude=o.effects and o.effects[id] or 0}end}
end
types.Actor.activeSpells=function(target)
    return {add=function(_,params)
        assert(f.records[params.id], 'activeSpells:add must receive ITEM record, not ENCH')
        assert(params.item and params.caster)
        assert(params.ignoreReflect==true and params.ignoreResistances==false
            and params.ignoreSpellAbsorption==false,'native defenses once, no native Reflect')
        spells[#spells+1]={target=target,params=params}
    end}
end
types.Weapon.TYPE.MarksmanBow=20;types.Weapon.TYPE.MarksmanCrossbow=21
types.Weapon.TYPE.ShortBladeOneHand=1
setmetatable(types.Weapon.TYPE,{__index=function(_,k)error('Unknown native weapon type: '..k)end})
types.Static={record=function(id)return {model=id..'.nif'}end}
core.sound={playSound3d=function(id,target)sounds[#sounds+1]={id,target}end}
core.sendGlobalEvent=function(name,data)queue[#queue+1]={name=name,data=data}end
package.loaded['openmw.animation']={addVfx=function(target,model)visuals[#visuals+1]={target,model}end}
package.loaded['openmw.util']={}
I.Combat={ATTACK_SOURCE_TYPES={Ranged='ranged',Melee='melee',Magic='magic'}}
local reduction=0
I.RequiemPerks={getEnchantingStatus=function()return {fundamentals=true,weaponChargeCostReduction=reduction}end}
local effects=core.magic.effects.records
effects.firedamage={id='firedamage',baseCost=5,hitStatic='firehit',hitSound='fire hit',harmful=true}
effects.frostdamage={id='frostdamage',baseCost=5,hitStatic='frosthit',harmful=true}
effects.restorehealth={id='restorehealth',baseCost=5}
effects.fortifyattribute={id='fortifyattribute',baseCost=5}
effects.requiem_turn_undead_weapon={baseCost=5}
effects.reflect={baseCost=5}
local function effect(id,range,magnitude,area)
    return {id=id,range=range or core.magic.RANGE.Touch,magnitudeMin=magnitude or 15,
        magnitudeMax=magnitude or 15,duration=1,area=area or 0}
end
enchantments.bow_fire={id='bow_fire',type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
    charge=100,cost=10,effects={effect('firedamage')}}
f.records.testbow={id='testbow',kind='weapon',type=20,enchant='bow_fire',name='bow'}
local bow=f.object('testbow');bow.data.enchantmentCharge=50
local ammo=f.object('arrow');ammo.data.enchantmentCharge=70
local global=require('scripts.Requiem.bow_enchantments_global')
local localBow=require('scripts.Requiem.bow_enchantments_actor')
local function drain()
    while #queue>0 do
        local e=table.remove(queue,1)
        if e.name=='TestPaidContact' then f.global.interface.hitBowShot(e.data,e.receipt)
        elseif e.name=='RequiemBowEnchantPayload' then localBow.payload(e.target,e.data)
        else e.target.events[#e.target.events+1]={name=e.name,data=e.data} end
    end
end
local function attack(opts)
    local a={successful=true,attacker=shooter,weapon=bow,ammo='enchanted_arrow',
        sourceType='ranged',hitPos=victim.position}
    for k,v in pairs(opts or {})do a[k]=v end
    local receipt=a.sourceType=='ranged' and f.global.interface.releaseBowShot(a.attacker,a.weapon,reduction) or nil
    if a.successful and a.sourceType=='ranged' then
        queue[#queue+1]={name='TestPaidContact',receipt=receipt,
            data={actor=a.attacker,target=victim,hitPos=a.hitPos}}
    end
    localBow.observeHit(victim,a);return a
end
local a=attack();localBow.observeHit(victim,a);drain()
assert(a.requiemBowEnchantment and #spells==1,'one payload per successful hit')
near(bow.data.enchantmentCharge,40);near(ammo.data.enchantmentCharge,70)
assert(spells[1].target==victim and spells[1].params.id=='testbow')
assert(spells[1].params.item==bow and spells[1].params.effects[1]==0)
assert(#sounds==1 and #visuals==1)
-- Miss/explicit Avoidance, non-ranged contact, other weapon and ENCH types.
attack({successful=false});attack({sourceType='melee'});attack({sourceType='magic'});drain()
assert(#spells==1);near(bow.data.enchantmentCharge,30)
for _,kind in ipairs({1,21,types.Weapon.TYPE.Arrow,types.Weapon.TYPE.MarksmanThrown}) do
    f.records.testbow.type=kind;attack();drain();assert(#spells==1)
end
f.records.testbow.type=20
for _,kind in ipairs({core.magic.ENCHANTMENT_TYPE.CastOnUse,core.magic.ENCHANTMENT_TYPE.ConstantEffect}) do
    enchantments.bow_fire.type=kind;attack();drain();assert(#spells==1)
end
enchantments.bow_fire.type=core.magic.ENCHANTMENT_TYPE.CastOnStrike
-- Empty/insufficient charge is a physical hit only. Exactly enough is spent.
bow.data.enchantmentCharge=9;attack();drain();assert(#spells==1);near(bow.data.enchantmentCharge,9)
bow.data.enchantmentCharge=10;attack();drain();assert(#spells==2);near(bow.data.enchantmentCharge,0)
attack();drain();assert(#spells==2)
-- Perk economy paid once in GLOBAL; two queued hits cannot overspend.
reduction=.4;bow.data.enchantmentCharge=10;attack();attack();drain()
assert(#spells==3);near(bow.data.enchantmentCharge,4)
reduction=0
-- A lethal physical hit still spends its enchantment, without adding effects
-- to the corpse. A Self component could still be delivered to the shooter.
victim.dead=true;bow.data.enchantmentCharge=20;attack();drain()
assert(#spells==3);near(bow.data.enchantmentCharge,10);victim.dead=false
-- Source remains the firing bow even after equipment swap/drop. Poison clones
-- and player-created bows are recognized by WEAP type + ENCH, never a whitelist.
local clone=f.copy(f.records.testbow);clone.id='poisoned_bow';f.records[clone.id]=clone
local coated=f.object(clone.id);coated.data.enchantmentCharge=20
attack({weapon=coated})
types.Actor.getEquipment=function()error('must not read currently equipped weapon')end
coated.parentContainer=nil;drain()
assert(spells[#spells].params.item==coated);near(coated.data.enchantmentCharge,10)
-- Mixed range, attribute/skill indices and area overlap keep one charge debit.
enchantments.bow_fire.effects={effect('firedamage',1,15,2),effect('frostdamage',2,7),
    effect('restorehealth',0,3),effect('fortifyattribute',0,2),effect('reflect',0,100)}
enchantments.bow_fire.effects[4].affectedAttribute='strength'
local first=#spells;bow.data.enchantmentCharge=30;attack();drain()
assert(#spells==first+3);near(bow.data.enchantmentCharge,20)
local rows={};for n=first+1,#spells do rows[spells[n].target.id]=spells[n].params.effects end
assert(#rows[victim.id]==2 and rows[victim.id][1]==0 and rows[victim.id][2]==1)
assert(#rows[nearby.id]==1 and rows[nearby.id][1]==0)
assert(#rows[shooter.id]==2 and rows[shooter.id][1]==2 and rows[shooter.id][2]==3)
assert(not rows[distant.id] and not rows[elsewhere.id])
-- Autocalc bows must not use stale raw ENCH cost/capacity (also in recharge UI).
enchantments.bow_fire.effects={effect('firedamage',2,15)}
enchantments.bow_fire.isAutocalc=true
effects.firedamage.hasMagnitude=true;effects.firedamage.hasDuration=true
core.getGMST=function(id)
    assert(id=='fEffectCostMult' or id=='iMagicItemChargeStrike')
    return id=='fEffectCostMult' and 1 or 5
end
local autoInfo=require('scripts.Requiem.enchanting_rules').rechargeInfo(bow);near(autoInfo.maxCharge,55)
bow.data.enchantmentCharge=30;attack();drain();near(bow.data.enchantmentCharge,18.75)
enchantments.bow_fire.isAutocalc=false;bow.data.enchantmentCharge=20
-- Reflect-only payloads never grant native Reflect or consume a charge.
enchantments.bow_fire.effects={effect('reflect')};first=#spells;attack();drain()
assert(#spells==first);near(bow.data.enchantmentCharge,20)
-- Only an authenticated owned artifact can supply an effect outside ENCH.
-- An ordinary empty carrier has no payload and must never spend its charge.
enchantments.bow_fire.effects={};attack();drain()
assert(#spells==first);near(bow.data.enchantmentCharge,20)
-- Actual Ward/Mirror owner passes weapon contacts; native payload defenses
-- remain enabled exactly once and payment is still owned by the released arrow.
balance.reflectChannel.visuals.firstPersonAura=false
balance.reflectChannel.testBootstrap.autoIncomingProjectile=false
-- This fixture's defended actor uses the Player route; NPC ward anatomy and
-- aiming are covered by the independent actor-owned ward models.
types.Player.objectIsInstance=function(a)return a==shooter or a==victim end
local ward=dofile('scripts/Requiem/reflect_channel_global.lua')
I.RequiemWard=ward.interface
local function startWard(provider,power)
    ward.eventHandlers.RequiemReflectChannelState({active=false,player=victim})
    ward.eventHandlers.RequiemReflectChannelState({active=true,player=victim,provider=provider,
        snapshot={maxPower=power,refundFraction=0}})
    ward.engineHandlers.onUpdate(10)
end
enchantments.bow_fire.effects={effect('firedamage')}
startWard('ward',20);bow.data.enchantmentCharge=50;attack();drain();assert(#spells==first+1)
assert(spells[#spells].target==victim);near(bow.data.enchantmentCharge,40)
attack();drain();assert(#spells==first+2 and spells[#spells].target==victim)
near(bow.data.enchantmentCharge,30)
startWard('reflect',200);attack();drain()
assert(#spells==first+3 and spells[#spells].target==victim and spells[#spells].params.caster==shooter)
near(bow.data.enchantmentCharge,20)
assert(ward.interface.resolveEnchantmentHit('bow_fire',shooter,victim,{0})=='pass')
-- Crafted native CastOnStrike records also bypass SFP's actual fallback handler.
-- A genuine CastOnUse magical projectile keeps the native collision gate.
enchantments.crafted_contact={id='crafted_contact',type=core.magic.ENCHANTMENT_TYPE.CastOnStrike,
 effects={effect('firedamage',1,15)}}
enchantments.cast_projectile={id='cast_projectile',type=core.magic.ENCHANTMENT_TYPE.CastOnUse,
 effects={effect('firedamage',2,15)}}
local reflected={}
types.Actor.stats={dynamic={health=function()return {current=1000}end}}
package.loaded['openmw.util'].vector3=function(x,y,z)return {x=x,y=y,z=z}end
I.MagExp={launchSpell=function(data)reflected[#reflected+1]=data;return {id='returned:'..#reflected}end}
local function wardCurrent()
 for n=#queue,1,-1 do local e=queue[n]
  if e.name=='RequiemWardPowerHudState' then return e.data.current end end
 error('missing actual Ward HUD state')
end
for _,provider in ipairs({'ward','reflect'})do
 queue={};startWard(provider,100);local power=wardCurrent();local oldReturns=#reflected
 ward.eventHandlers.MagExp_OnMagicHit({actor=victim,attacker=shooter,spellId='crafted_contact',hitPos=victim.position})
 near(wardCurrent(),power);assert(#reflected==oldReturns,'crafted contact entered Mirror')
 ward.eventHandlers.MagExp_OnMagicHit({actor=victim,attacker=shooter,spellId='cast_projectile',
  projectile={id='incoming:'..provider},hitPos=victim.position})
 near(wardCurrent(),power-15)
 assert(#reflected==oldReturns+(provider=='reflect' and 1 or 0),'CastOnUse projectile protection changed')
end
-- A corrupted source record at delivery is rejected; an already fired shot stays paid.
ward.eventHandlers.RequiemReflectChannelState({active=false})
first=#spells;attack();f.records.testbow.enchant='missing';drain()
assert(#spells==first);near(bow.data.enchantmentCharge,10)
f.records.testbow.enchant='bow_fire'
-- Existing special weapon behavior is deferred for bow ENCH and remains
-- separate from native active spells; the paid payload invokes it just once.
local specialCalls={}
package.loaded['scripts.Requiem.weapon_supernatural_effects']={applyEnchantmentPowers=function(...)
    specialCalls[#specialCalls+1]={...}
end}
enchantments.bow_fire.effects={effect('requiem_turn_undead_weapon',1,30)}
bow.data.enchantmentCharge=10;attack();drain();assert(#specialCalls==1)
assert(specialCalls[1][1]==victim and specialCalls[1][3]==30)
attack();drain();assert(#specialCalls==1)
-- Current charge is native ItemData; exact prepaid flights belong to the
-- shared ammunition owner. Enchanting also retains its impact serial/fixture ID. This does not exercise developer grant or reissuance.
global.load({testRecord='saved_test_bow'});assert(global.save().testRecord=='saved_test_bow')
global.load(nil);assert(global.save().testRecord==nil)
-- The old PLAYER refund observer must leave the already-discounted bow alone.
local file=assert(io.open('scripts/Requiem/enchanting_player.lua'));local source=file:read('*a');file:close()
local body=assert(source:match('(local function applyWeaponChargeEfficiency%(%)\n.-)\nend'))..'\nend'
local env=setmetatable({enchantingPerkStatus=function()return {fundamentals=true,weaponChargeCostReduction=.4}end,
    Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return bow end},Weapon=types.Weapon,
    observedWeaponKey='bow',observedWeaponCharge=50,
    rules={rechargeInfo=function()error('bow must bypass second discount')end}},{__index=_G})
local check=assert(loadstring(body..'\nreturn applyWeaponChargeEfficiency'));setfenv(check,env);check()()
assert(env.observedWeaponKey==nil and env.observedWeaponCharge==nil)
print('PASS bow hits: actual adapters/charge, miss/Avoidance, source identity, empty/rapid hits, perk cost, ranges/AoE, native defense flags, contact Ward/Mirror bypass, genuine CastOnUse projectile protection, custom powers; native gameplay UNTESTED')
