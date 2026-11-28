-- Actual GLOBAL-created native-shaped records through the shared metadata,
-- direction, damage and supernatural-contact consumers. Generated IDs are
-- case-sensitive, and native WeaponRecord userdata is not a GameObject.
local file=assert(io.open('tools/test_weapon_poison_identity.lua'))
local fixture=file:read('*a');file:close()
fixture=assert(fixture:match('^(.-)\nlocal upgrade ='))
assert(loadstring(fixture..'\n'..[=[
local core=package.loaded['openmw.core']
local names={BoundTantoName='Bound Tanto',BoundKatanaName='Bound Katana',
    SpellBoundDaggerName='Bound Dagger',SpellBoundLongswordName=boundName}
core.l10n=function()return function(key)return names[key] or key end end
core.magic.RANGE={Touch=1}
core.magic.ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2}
core.magic.enchantments.createRecordDraft=function(data)return {kind='enchantment',data=data}end
local nativeData={}
local function nativeRecord(id,kind,fields)
    local data=record(id,kind,fields)
    data.id=id
    local proxy=newproxy(true)
    getmetatable(proxy).__index=data
    getmetatable(proxy).__newindex=function()error('read-only WeaponRecord')end
    records[id:lower()]=nil
    records[id]=proxy;nativeData[proxy]=data
    return proxy
end
local function lookup(id)
    return records[id:lower():match('^generated:') and id or id:lower()]
end
Weapon.record=function(value)
    if type(value)=='string' then return lookup(value) end
    if type(value)=='table' and value.type==Weapon then return lookup(value.recordId) end
    error('Weapon.record accepts IDs/GameObjects, not WeaponRecord userdata')
end
Weapon.createRecordDraft=function(data)
    local result=copy(assert(nativeData[data.template],'native template required'))
    for key,value in pairs(data)do if key~='template' then result[key]=value end end
    return {kind='weapon',data=result}
end
-- Morrowind.esm WPDT/MODL/ITEX snapshots, read from the current installed source.
-- Distinct real meshes and attack fields prevent a dagger/longsword substitute
-- from passing merely because its display name says Tanto/Katana.
local templates={
    nativeRecord('daedric tanto',W.ShortBladeOneHand,{name='Daedric Tanto',
        model='w\\W_tanto_daedric.nif',icon='w\\Tx_tanto_daedric.tga',
        weight=12,value=14000,health=1100,speed=2.25,reach=1,enchant='',enchantCapacity=66,
        chopMinDamage=9,chopMaxDamage=20,slashMinDamage=9,slashMaxDamage=20,
        thrustMinDamage=9,thrustMaxDamage=20}),
    nativeRecord('daedric katana',W.LongBladeOneHand,{name='Daedric Katana',
        model='w\\W_katana_daedric.nif',icon='w\\Tx_katana_daedric.tga',
        weight=54,value=50000,health=4800,speed=1.5,reach=1,enchant='',enchantCapacity=180,
        chopMinDamage=3,chopMaxDamage=44,slashMinDamage=1,slashMaxDamage=40,
        thrustMinDamage=1,thrustMaxDamage=14}),
}
local counter,createdItems,reply=0,{},nil
local function createRecord(draft)
    counter=counter+1
    local id='Generated:0xMetadata'..counter
    if draft.kind=='enchantment' then
        local data=copy(draft.data);data.id=id;core.magic.enchantments.records[id]=data;return data
    end
    assert(draft.kind=='weapon')
    return nativeRecord(id,draft.data.type,draft.data)
end
local function createObject(id,count)
    local result=item('instance:'..id,id)
    result.count=count;result.itemData={}
    result.isValid=function()return not result.removed end
    result.remove=function()result.removed=true end
    result.moveInto=function(_,inventory)inventory[#inventory+1]=result end
    createdItems[#createdItems+1]=result
    return result
end
local Player,NPC,Creature={},{},{}
NPC.objectIsInstance=function(object)return object and object.type==NPC end
Creature.objectIsInstance=function(object)return object and object.type==Creature end
Creature.record=function()return {level=50}end
local health={current=100}
local inventory={}
local actor={id='player',type=Player,isValid=function()return true end,
    sendEvent=function(_,name,data)
        assert(name=='RequiemBoundWeaponCreated',name);reply=data
    end}
local Actor={inventory=function()return inventory end,
    spells=function()return {contains=function()return false end}end,
    activeSpells=function(target)return target.nativeSpells or {} end,
    stats={dynamic={health=function()return health end}}}
local Item={itemData=function(object)return object.itemData end}
local types=package.loaded['openmw.types']
types.Actor,types.Item,types.Player,types.NPC,types.Creature=Actor,Item,Player,NPC,Creature
package.loaded['openmw.world']={createRecord=createRecord,createObject=createObject}
local victimTag='daedra'
local events={}
core.sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end
package.loaded['openmw.interfaces']={RequiemActorTags={has=function(tag)return tag==victimTag end}}
local owner=dofile('scripts/Requiem/bound_weapons_global.lua')
-- This fixture intentionally has no Armor records. Do not initialize the
-- unrelated exact armor-price catalogue against that empty native database.
package.loaded['scripts.Requiem.equipment_armor_economy_balance']={items={}}
local stats=require('scripts.Requiem.equipment_stats')
local classifier=require('scripts.Requiem.bound_equipment')
local directional=require('scripts.Requiem.directional_melee')
local supernatural=dofile('scripts/Requiem/weapon_supernatural_effects.lua')
local balance=require('scripts.Requiem.balance_config')
local function read(path)local f=assert(io.open(path));local text=f:read('*a');f:close();return text end
local combat=read('scripts/Requiem/combat.lua')
local profileSource=assert(combat:match('(local MELEE_DAMAGE_PROFILES = %b{})'))
local materialSource=assert(combat:match('(equipmentRuntime.detectWeaponMaterial = function.-)\nequipmentRuntime.detectAmmoMaterial'))
local damageSource=assert(combat:match('(equipmentRuntime.getRangedClass = function.-)\nequipmentRuntime.getTargetAmmoMax'))
local runtime={}
local chunk=assert(loadstring(profileSource..'\n'..materialSource..'\n'..damageSource..'\nreturn MELEE_DAMAGE_PROFILES'))
setfenv(chunk,setmetatable({Weapon=Weapon,balance=balance,equipmentRuntime=runtime,equipmentStats=stats},{__index=_G}))
local profiles=chunk()
local victim={id='ordinary-daedra',type=Creature,isValid=function()return true end}
local variants={
    {logical='requiem_bound_tanto',template=templates[1],name='Bound Tanto',profile='tanto1H',
        base=32.2,maelstrom=39.2,minRatio=.35,directions={.60,.75,1.00}},
    {logical='requiem_bound_katana',template=templates[2],name='Bound Katana',profile='katana1H',
        base=66,maelstrom=78,minRatio=.25,directions={.90,1.00,.85}},
}
local function close(actual,expected,message)
    assert(math.abs(actual-expected)<1e-6,(message or '')..': '..tostring(actual)..' expected '..expected)
end
for _,variant in ipairs(variants)do
    for _,maelstrom in ipairs({false,true})do for _,banishment in ipairs({false,true})do
        reply=nil
        owner.eventHandlers.RequiemBoundWeaponCreate({actor=actor,itemId=variant.logical,
            mysticMaelstrom=maelstrom,mysticBanishment=banishment})
        assert(reply and reply.ok,reply and reply.reason or 'no create reply')
        local object=reply.item
        local record=assert(Weapon.record(object))
        assert(record.name==variant.name and record.type==variant.template.type,
            'generated shape mismatch: '..tostring(record.name)..'/'..tostring(record.type))
        for _,key in ipairs({'model','icon','weight','health','enchantCapacity',
            'chopMinDamage','chopMaxDamage','slashMinDamage','slashMaxDamage','thrustMinDamage','thrustMaxDamage'})do
            assert(record[key]==variant.template[key],'template field drift: '..key)
        end
        local handling=assert(require('scripts.Requiem.melee_handling_rules').get(variant.profile))
        close(record.speed,handling.nativeSpeed,'bound native Speed')
        close(record.reach,handling.reach,'bound native Reach')
        assert(Weapon.record(record.id:lower())==nil,'generated RefId must be case-sensitive')
        for _,input in ipairs({object,record,record.id})do
            local meta=assert(stats.getWeaponStats(input))
            assert(meta.known and meta.boundWeapon and meta.material=='bound')
            assert(meta.damageMaterial==(maelstrom and 'ebony' or 'orcish'))
            assert(meta.mysticMaelstrom==maelstrom and meta.bladeProfile==variant.profile,
                variant.name..': generated blade profile lost')
            assert(meta.handlingProfile==variant.profile and meta.handlingSpeedRating==handling.speedRating)
            close(meta.handlingNativeSpeed,record.speed,'bound metadata/native speed parity')
            assert(classifier.weaponState(input).bladeProfile==variant.profile)
            close(runtime.getTargetWeaponMax(record,profiles[record.type],input),
                maelstrom and variant.maelstrom or variant.base,'base damage')
            close(runtime.getTargetWeaponMinRatio(record,profiles[record.type],input),variant.minRatio,'minimum ratio')
        end
        assert(directional.profileKey(record)==variant.profile)
        local multipliers=directional.multipliers(record)
        close(multipliers.chop,variant.directions[1],'chop')
        close(multipliers.slash,variant.directions[2],'slash')
        close(multipliers.thrust,variant.directions[3],'thrust')
        -- Generated IDs are absent from legacy BOUND's static ID set. The
        -- logical trait payload supplies the native marker before Combat.onHit;
        -- the held selector contains only zero-cost descriptive effects.
        health.current=100;events={}
        victim.nativeSpells={}
        if banishment then
            local source=assert(require('scripts.Requiem.bound_weapon_records').get(record.id))
            local payload=assert(core.magic.enchantments.records[source.payloadEnchantmentId])
            assert(require('scripts.Requiem.equipment_display_effects').matchesContact(
                core.magic.enchantments.records[record.enchant].effects,payload.effects))
            local effects={}
            for _,effect in ipairs(payload.effects)do
                effects[#effects+1]={id=effect.id,magnitudeThisFrame=effect.magnitudeMax}
            end
            victim.nativeSpells[1]={id=object.recordId,item=object,caster=actor,
                activeSpellId='bound-contact:'..object.id,effects=effects,fromEquipment=false}
        end
        supernatural.apply(victim,{attacker=actor,weapon=object,successful=true})
        close(health.current,banishment and 70 or 100,'generated Banishment contact')
        assert(#events==0,'ordinary Daedra contact must not remove the world actor')
        victimTag='humanoid';health.current=100
        supernatural.apply(victim,{attacker=actor,weapon=object,successful=true})
        close(health.current,100,'unrelated target');victimTag='daedra'
    end end
end
-- Preserve the existing generic Bound Dagger/Longsword behavior: this change
-- only assigns profiles to the two new item forms, without rebalancing spells.
for _,entry in ipairs({{W.ShortBladeOneHand,'Bound Dagger','shortsword1H'},
    {W.LongBladeOneHand,boundName,'straightSword1H'}})do
    local old=nativeRecord('Generated:old-'..entry[2],entry[1],{name=entry[2],enchant=''})
    assert(stats.getWeaponStats(old).bladeProfile==nil,'existing spell profile changed')
    assert(directional.profileKey(old)==entry[3],'existing directional fallback changed')
end
-- An ordinary Daedric mesh/name continues to use its static Daedric metadata;
-- no runtime model or substring inference may turn it into Bound equipment.
for _,template in ipairs(templates)do
    local meta=assert(stats.getWeaponStats(template))
    assert(not meta.boundWeapon and meta.damageMaterial=='daedric')
end
report('PASS bound item metadata: actual GLOBAL Tanto/Katana templates; 8 generated trait variants; native item/record/ID parity; authored blade/directions; Orcish/Ebony combat damage; Banishment contact and unchanged existing spell fallback')
]=]))()
