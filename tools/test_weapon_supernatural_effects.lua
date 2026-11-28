-- Actual victim-local Combat hook and shared supernatural-weapon resolver.
-- Native payment/effect receipts are modeled separately from gameplay.
local report=print
local balance=require('scripts.Requiem.balance_config')
local records,enchantments,events={},{},{}
local actorKinds={player=true,npc=true,creature=true}
local currentVictim
local receiptSerial=0
local function actor(id,kind,level,tags)
    return {id=id,recordId=id,kind=kind,level=level or 1,tags=tags or {},
        health={current=1000},active={},fear={},known={},valid=true,
        isValid=function(self)return self.valid end}
end
local player=actor('player','player')
local npc=actor('attacker','npc')
local function activeSpells(target)
    assert(target==currentVictim,'victim-local spell access changed actor')
    return setmetatable(target.active,{__index={add=function(_,options)
        assert(target==currentVictim,'LOCAL attempted an off-actor spell write')
        target.fear[#target.fear+1]=options
    end}})
end
local types={
    Actor={objectIsInstance=function(o)return o and actorKinds[o.kind]end,
        stats={level=function(o)return {current=o.level}end,
            dynamic={health=function(o)
                assert(o==currentVictim,'LOCAL attempted an off-actor health write')
                return o.health
            end}},
        spells=function(o)return {contains=function(_,id)return o.known[id]==true end}end,
        activeSpells=activeSpells},
    Weapon={objectIsInstance=function(o)return o and o.kind=='weapon'end,
        record=function(o)return records[o.recordId]end},
    Item={itemData=function(o)return o.data end},
    Player={objectIsInstance=function(o)return o and o.kind=='player'end},
    NPC={objectIsInstance=function(o)return o and o.kind=='npc'end,
        record=function(o)return {level=o.level}end},
    Creature={objectIsInstance=function(o)return o and o.kind=='creature'end,
        record=function(o)return {level=o.level}end},
}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2},enchantments={records=enchantments}},
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
local handlers={}
local I={Combat={addOnHitHandler=function(callback)handlers[#handlers+1]=callback end},
    RequiemActorTags={has=function(tag)return currentVictim.tags[tag]==true end}}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.weapon_supernatural_effects']=nil
local supernatural=require('scripts.Requiem.weapon_supernatural_effects')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local hook=assert(read('scripts/Requiem/combat.lua'):match(
    "(I.Combat.addOnHitHandler%(function%(attack%)%s+require%('scripts.Requiem.weapon_supernatural_effects'%).-\nend%))"))
local function nativeReceipt(target,attacker,weapon,options)
    options=options or {}
    local ench=assert(enchantments[records[weapon.recordId].enchant])
    receiptSerial=receiptSerial+1
    local effects={}
    for _,effect in ipairs(ench.effects)do
        effects[#effects+1]={id=effect.id,magnitudeThisFrame=options.power or effect.magnitudeMax,
            index=#effects,duration=1,durationLeft=1}
    end
    local fields={id=weapon.recordId,item=options.item or weapon,caster=options.caster or attacker,
        activeSpellId='native:'..receiptSerial,effects=effects,fromEquipment=false}
    local receipt=newproxy(true)
    getmetatable(receipt).__index=fields
    getmetatable(receipt).__newindex=function()error('native receipt is read-only')end
    target.active[#target.active+1]=receipt
    return receipt
end
local function contact(target,attacker,weapon,successful,options)
    options=options or {}
    currentVictim=target
    if options.paid~=false and successful~=false and records[weapon.recordId].enchant~='' then
        nativeReceipt(target,attacker,weapon,options)
    end
    local env=setmetatable({I=I,self=target},{__index=_G})
    local register=assert(loadstring(hook));setfenv(register,env);register()
    local attack={attacker=attacker,weapon=weapon,successful=successful,sourceType='melee'}
    handlers[#handlers](attack)
    return attack
end
local function weapon(id,power,charge)
    local enchantmentId=id..'_en'
    records[id]={id=id,enchant=enchantmentId}
    enchantments[enchantmentId]={cost=8,effects={{id='requiem_turn_undead_weapon',
        magnitudeMin=power,magnitudeMax=power}}}
    return {id=id..':instance',recordId=id,kind='weapon',data={enchantmentCharge=charge},
        isValid=function()return true end}
end
local spear=weapon('test_spear_light',20,100)
for _,attacker in ipairs({player,npc})do
    for _,kind in ipairs({'npc','creature'})do
        for _,level in ipairs({1,19,20,21,50})do
            local target=actor(kind..':'..level,kind,level,{undead=true})
            contact(target,attacker,spear,true)
            assert(target.health.current==980,'undead must receive20 damage at every level')
            assert(#target.fear==(level<=20 and 1 or 0),'fear level threshold changed')
            if level<=20 then
                local proc=target.fear[1]
                assert(proc.id==(kind=='npc' and 'requiem_turn_undead_humanoid_proc'
                    or 'requiem_turn_undead_creature_proc'))
                assert(#proc.effects==1 and proc.effects[1]==0)
                assert(proc.ignoreResistances and proc.ignoreSpellAbsorption and proc.ignoreReflect,
                    'native-resolved marker repeated its defense roll for fear')
            end
        end
        for _,tags in ipairs({{},{daedra=true},{humanoid=true}})do
            local target=actor('living',kind,1,tags)
            contact(target,attacker,spear,true)
            assert(target.health.current==1000 and #target.fear==0,'non-undead changed')
        end
        local missed=actor('missed',kind,1,{undead=true})
        contact(missed,attacker,spear,false)
        assert(missed.health.current==1000 and #missed.fear==0,'miss delivered a power')
    end
end
-- Native payment precedes the callback. The resolver neither reads nor writes
-- item charge; these states distinguish accepted receipts from charge guesses.
local final=actor('final','creature',20,{undead=true})
spear.data.enchantmentCharge=0
local lastAttack=contact(final,player,spear,true)
assert(final.health.current==980 and #final.fear==1,'last paid zero-charge hit disappeared')
assert(spear.data.enchantmentCharge==0,'resolver charged a second time')
handlers[#handlers](lastAttack)
assert(final.health.current==980 and #final.fear==1,'duplicate callback repeated a receipt')
contact(final,player,spear,true,{paid=false})
assert(final.health.current==980,'empty source reused a previous paid marker')
spear.data.enchantmentCharge=3
contact(final,player,spear,true,{paid=false})
assert(final.health.current==980,'positive insufficient charge supplied a free power')
-- A native nonstackable refresh reuses the item/caster but has a new active ID.
contact(final,player,spear,true)
assert(final.health.current==960 and #final.fear==2,'fresh same-source receipt was suppressed')
local save=supernatural.save()
package.loaded['scripts.Requiem.weapon_supernatural_effects']=nil
supernatural=require('scripts.Requiem.weapon_supernatural_effects')
supernatural.load(save)
contact(final,player,spear,true,{paid=false})
assert(final.health.current==960,'current-save reload replayed a consumed native marker')
contact(final,player,spear,true)
assert(final.health.current==940,'current-save reload blocked a fresh paid receipt')
local combatSource=read('scripts/Requiem/combat.lua')
assert(combatSource:find("supernaturalWeaponContacts = require('scripts.Requiem.weapon_supernatural_effects').save()",1,true)
    and combatSource:find("require('scripts.Requiem.weapon_supernatural_effects').load(type(data)=='table' and data.supernaturalWeaponContacts)",1,true),
    'Combat current-save owner omitted receipt state')
-- Native strike precedes physical Avoidance; its orphan is retired on failure.
local avoided=actor('avoided','creature',20,{undead=true})
nativeReceipt(avoided,player,spear)
contact(avoided,player,spear,false,{paid=false})
contact(avoided,player,spear,true,{paid=false})
assert(avoided.health.current==1000 and #avoided.fear==0,'rejected contact leaked an orphan receipt')
-- Owned OnUse magic belongs to a previous pending paid contact. A later
-- avoided NPC/player contact cannot consume that contact's marker.
local owned=weapon('owned_spear',20,100)
enchantments.owned_spear_en.type=2
local pending=actor('owned-pending','creature',20,{undead=true})
nativeReceipt(pending,npc,owned)
contact(pending,npc,owned,false,{paid=false})
contact(pending,npc,owned,true,{paid=false})
assert(pending.health.current==980 and #pending.fear==1,'avoided owned contact stole pending paid marker')
-- Preserve source identity, native defenses, per-contact queueing and mixed
-- enchantments. No whole native spell is deleted to consume the custom power.
local otherSpear=weapon('other_spear',20,100)
local foreign=actor('foreign','creature',20,{undead=true})
nativeReceipt(foreign,player,spear,{item=otherSpear})
nativeReceipt(foreign,player,spear,{caster=npc})
contact(foreign,player,spear,true,{paid=false})
assert(foreign.health.current==1000,'another item or caster paid this contact')
local resisted=actor('resisted','creature',20,{undead=true})
contact(resisted,player,spear,true,{paid=false}) -- absorbed or completely resisted: no applied marker
assert(resisted.health.current==1000)
contact(resisted,player,spear,true,{power=10})
assert(resisted.health.current==990 and #resisted.fear==0,'post-resistance marker power was ignored')
local queued=actor('queued','creature',20,{undead=true})
nativeReceipt(queued,player,spear);nativeReceipt(queued,player,spear)
contact(queued,player,spear,true,{paid=false});contact(queued,player,spear,true,{paid=false})
assert(queued.health.current==960 and #queued.fear==2,'same-frame contacts did not consume one receipt each')
local mixed=weapon('mixed',20,100)
enchantments.mixed_en.effects[2]={id='firedamage',magnitudeMin=5,magnitudeMax=5}
local mixedTarget=actor('mixed','creature',20,{undead=true})
contact(mixedTarget,player,mixed,true)
assert(mixedTarget.health.current==980 and #mixedTarget.active==1
    and mixedTarget.active[1].effects[2].id=='firedamage','custom consumption removed another native effect')
local bane=weapon('native_banish',30,0)
enchantments.native_banish_en.effects[1].id='requiem_banish_daedra_weapon'
for _,summoned in ipairs({false,true})do
    for _,level in ipairs({30,31})do
        local daedra=actor('daedra:'..tostring(summoned)..':'..level,'creature',level,
            {daedra=true,summoned=summoned})
        local n=#events
        contact(daedra,npc,bane,true)
        if summoned and level==30 then
            assert(#events==n+1 and events[#events].name=='RequiemBanishSummonedActor'
                and events[#events].data.actor==daedra and events[#events].data.source==npc
                and events[#events].data.allowWorldDaedra==nil and daedra.health.current==1000,
                'native weapon Banish changed its existing summon-only removal permission')
        else
            assert(#events==n and daedra.health.current==970,'native Banish damage changed')
        end
    end
end
events={}
-- Existing static Bound marker behavior remains independent from item charge.
local bound={id='bound:instance',recordId='bound_spear',kind='weapon',data={},
    isValid=function()return true end}
records.bound_spear={id='bound_spear',enchant=''}
local cfg=balance.perks.conjuration.mysticBanishment
player.known[cfg.markerAbilityId]=true
local undead=actor('bound-undead','creature',cfg.turnUndeadPower,{undead=true})
contact(undead,player,bound,true)
assert(undead.health.current==1000-cfg.turnUndeadPower*cfg.bonusMagicDamagePerPower
    and #undead.fear==1,'Bound perk behavior changed')
-- An ENCH carrying the native marker cannot bypass a missing/resisted receipt
-- by falling back to the wielder's same Bound perk marker.
records.bound_spear.enchant='test_spear_light_en'
local nativeBound=actor('native-bound','creature',1,{undead=true})
contact(nativeBound,player,bound,true,{paid=false})
assert(nativeBound.health.current==1000 and #nativeBound.fear==0,'Bound fallback bypassed native marker defenses')
contact(nativeBound,player,bound,true,{power=10})
assert(nativeBound.health.current==990 and #nativeBound.fear==1,'native Bound marker was applied twice')
records.bound_spear.enchant=''
local living=actor('bound-living','creature',1)
contact(living,player,bound,true)
assert(living.health.current==1000 and #living.fear==0)
assert(#events==0,'Turn Undead emitted an unrelated global event')
report('PASS supernatural weapon victim-local Combat hook: player/NPC; undead20/21; category/fear/damage; actual paid marker identity, last-zero/insufficient/duplicate/repeated/queued/save/avoidance/native defenses/mixed; Bound fallback retained; gameplay UNTESTED')
