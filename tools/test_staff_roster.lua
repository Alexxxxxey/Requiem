-- Actual roster, LOAD records and targeted release dispatch. No grant tests.
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.staff_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local seen,count={},0
local templates={}
for _,p in ipairs(profiles.all()) do
    assert(not seen[p.key]);seen[p.key]=true
    if p.recordId then count=count+1;assert(profiles.byRecord(p.recordId)==p) end
    assert(p.maxCharge>=p.chargeCost and p.chargeCost>0)
    if p.kind=='channel' then assert(math.abs(p.chargeCost-p.chargePerSecond*p.tickSeconds)<1e-8) end
    assert(p.spellId=='requiem_staff_soultrap' or p==balance.staffTest.hasedoki
        or p==balance.staffTest.magnus or p==balance.staffTest.chrysamere or p==balance.staffTest.bitterMercy
        or p.maintainedBuff or catalog.get(p.spellId),p.spellId)
    local template=p.markerTemplate or 'firedamage'
    templates[template]={id=template}
end
assert(count==56 and #profiles.all()==59 and #balance.staffTest.roster==32)
assert(profiles.all()[56]==balance.staffTest.waterSpear,
    'held Water Spear must append after the existing bound family')
assert(profiles.all()[57]==balance.staffTest.bitterMercy,
    'hybrid Mercy must append without shifting previous source indices')
assert(profiles.all()[58]==balance.staffTest.fleshChannel and profiles.all()[59]==balance.staffTest.luckyBreak,
    'final casting staves must append without shifting previous source indices')
local binding=balance.staffTest.demonLongbow
local boundMeta=catalog.get(binding.spellId)
for _,p in ipairs(profiles.all())do if p.boundMarkerSpellId then
    local meta=assert(catalog.get(p.spellId))
    templates[meta.markerEffectId]={id=meta.markerEffectId}
end end
-- Seed the native source payloads before LOAD: each reviewed bow must replace
-- its own ENCH with one inert selector, leaving an unreviewed ENCH untouched.
local nativeEnchants={
    ['bound longbow_en']={type=1,cost=6,charge=30,isAutocalc=true,effects={
        {id='boundlongbow',range=0,duration=60,magnitudeMin=1,magnitudeMax=1}}},
    ['devil longbow_en']={type=1,cost=14,charge=70,isAutocalc=true,effects={
        {id='lightningshield',range=0,duration=10,magnitudeMin=1,magnitudeMax=10},
        {id='boundlongbow',range=0,duration=60,magnitudeMin=1,magnitudeMax=1}}},
    fiend_longbow_en={type=1,cost=11,charge=55,isAutocalc=true,effects={
        {id='boundlongbow',range=0,duration=60,magnitudeMin=1,magnitudeMax=1},
        {id='lightningshield',range=0,duration=10,magnitudeMin=3,magnitudeMax=3}}},
    unreviewed_telvanni_self={type=1,cost=17,charge=85,isAutocalc=true,effects={
        {id='lightningshield',range=0,duration=10,magnitudeMin=3,magnitudeMax=3},
        {id='boundlongbow',range=0,duration=60,magnitudeMin=1,magnitudeMax=1}}},
}
local nativeBefore={}
local function graph(value)
    if type(value)~='table' then return tostring(value) end
    local keys={};for key in pairs(value)do keys[#keys+1]=key end
    table.sort(keys,function(a,b)return tostring(a)<tostring(b)end)
    local out={};for _,key in ipairs(keys)do out[#out+1]=tostring(key)..'='..graph(value[key])end
    return '{'..table.concat(out,',')..'}'
end
for id,ench in pairs(nativeEnchants)do nativeBefore[id]={value=ench,graph=graph(ench)}end
local content={magicEffects={records=templates},enchantments={records=nativeEnchants,TYPE={CastOnUse=1}},
    spells={records={},TYPE={Spell=0}},RANGE={Self=0,Target=2}}
package.loaded['openmw.core']={l10n=function()return function(key)return key end end}
package.loaded['openmw.content']=content
package.preload['openmw.types']=function()error('LOAD cannot require types')end
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
package.preload['openmw.types']=nil
for _,p in ipairs(profiles.all()) do
    local ench=assert(content.enchantments.records[p.enchantmentId])
    assert(#ench.effects==1 and ench.effects[1].id==p.markerEffectId)
    local effect=content.magicEffects.records[p.markerEffectId]
    assert(not effect.harmful and not effect.hasMagnitude and not effect.hasDuration)
    assert(effect.onSelf==(p.kind=='self' or p.targetSelf==true))
end
assert(content.spells.records[balance.staffTest.soultrap.payloadId].effects[1].id=='soultrap')
local ownedEnchants,ownedMarkers={},{}
for _,case in ipairs({
    {'demonLongbow','demon longbow',300,20,'requiem_demon_longbow_binding','bound longbow_en'},
    {'devilLongbow','devil longbow',300,20,'requiem_devil_longbow_binding','devil longbow_en'},
    {'fiendLongbow','fiend longbow',300,20,'requiem_fiend_longbow_binding','fiend_longbow_en'},
})do
    local p=assert(balance.staffTest[case[1]])
    assert(p.recordId==case[2] and p.maxCharge==case[3] and p.chargeCost==case[4])
    assert(p.boundMarkerSpellId==case[5] and p.durationSeconds==60)
    assert(p.enchantmentId==case[6])
    assert(not ownedEnchants[p.enchantmentId] and not ownedMarkers[p.boundMarkerSpellId])
    ownedEnchants[p.enchantmentId]=true;ownedMarkers[p.boundMarkerSpellId]=true
    assert(profiles.byRecord(case[2])==p and profiles.byEnchantment(p.enchantmentId)==p)
    assert(profiles.byBoundMarker(p.boundMarkerSpellId)==p)
    assert(p.spellId==binding.spellId and p.animation==balance.staffTest.healing.animation)
    assert(p.kind=='spell' and p.targetSelf and p.weaponAnimationGroup=='bowandarrow')
    assert(profiles.descriptionParams(p).duration==60)
    local ench=assert(content.enchantments.records[p.enchantmentId])
    assert(ench.type==content.enchantments.TYPE.CastOnUse and not ench.isAutocalc)
    assert(ench.charge==case[3] and ench.cost==case[4] and #ench.effects==1)
    assert(ench.effects[1].id==p.markerEffectId and ench.effects[1].range==content.RANGE.Self)
    assert(ench.effects[1].id~='lightningshield' and ench.effects[1].id~='boundlongbow')
    local marker=assert(content.spells.records[p.boundMarkerSpellId])
    assert(#marker.effects==1 and marker.effects[1].id==boundMeta.markerEffectId)
    assert(marker.effects[1].duration==60 and marker.effects[1].range==content.RANGE.Self)
    assert(marker.effects[1].id~='lightningshield' and marker.effects[1].id~='boundlongbow')
    assert(marker.cost==0 and not marker.starterSpellFlag and not marker.isAutocalc)
end
local expectedBoundSources={
    ['demon tanto']='tanto',['devil tanto']='tanto',['devil_tanto_tgamg']='tanto',['fiend tanto']='tanto',
    ['demon katana']='katana',['devil katana']='katana',['fiend katana']='katana',
    ['demon mace']='mace',['devil spear']='spear',['fiend spear']='spear',
    ['fiend spear_dae_cursed']='spear',['fiend battle axe']='battleaxe',
}
local expectedBoundVariants={
    tanto={spellType='dagger',itemId='requiem_bound_tanto',nameKey='BoundTantoName'},
    katana={spellType='longsword',itemId='requiem_bound_katana',nameKey='BoundKatanaName'},
}
assert(#balance.staffTest.boundWeaponItems==12)
for index,p in ipairs(balance.staffTest.boundWeaponItems)do
    local weaponType=assert(expectedBoundSources[p.recordId],p.recordId)
    local variant=expectedBoundVariants[weaponType]
    local maximum,cost=weaponType=='tanto' and 150 or 300,weaponType=='tanto' and 10 or 20
    expectedBoundSources[p.recordId]=nil
    assert(profiles.all()[43+index]==p,'bound family must append without moving existing indices')
    assert(p.spellId=='requiem_conj_bound_'..(variant and variant.spellType or weaponType)
        and p.kind=='spell' and p.targetSelf)
    assert(p.boundItemId==(variant and variant.itemId or nil),'wrong item-only bound archetype')
    if variant then assert(p.effectNameKey==variant.nameKey,'item-only bound archetype has generic spell name') end
    assert(p.allowRegisteredTransforms and p.durationSeconds==60 and p.maxCharge==maximum and p.chargeCost==cost)
    assert(p.maxCharge/p.chargeCost==15,'binding source must provide fifteen fixed-duration activations')
    assert(p.animation==binding.animation and p.descriptionKey=='BoundWeaponEnchantDescription')
    assert(p.enchantmentId=='requiem_'..p.key..'_en','new source must use a private ENCH')
    assert(not ownedEnchants[p.enchantmentId] and not ownedMarkers[p.boundMarkerSpellId])
    ownedEnchants[p.enchantmentId]=true;ownedMarkers[p.boundMarkerSpellId]=true
    assert(profiles.byRecord(p.recordId)==p and profiles.byKey(p.key)==p)
    assert(profiles.byEnchantment(p.enchantmentId)==p and profiles.byBoundMarker(p.boundMarkerSpellId)==p)
    local params=profiles.descriptionParams(p)
    assert(params.effect==p.effectNameKey and params.duration==60)
    local ench=assert(content.enchantments.records[p.enchantmentId])
    assert(ench.type==content.enchantments.TYPE.CastOnUse and not ench.isAutocalc)
    assert(ench.charge==maximum and ench.cost==cost and #ench.effects==1)
    local effect=ench.effects[1]
    assert(effect.id==p.markerEffectId and effect.range==content.RANGE.Self and effect.duration==0 and effect.area==0)
    assert(effect.id~=p.markerTemplate,'native Bound/secondary payload must not accompany the owned selector')
    local marker=assert(content.spells.records[p.boundMarkerSpellId])
    local meta=assert(catalog.get(p.spellId))
    assert(marker.cost==0 and not marker.isAutocalc and not marker.starterSpellFlag and marker.alwaysSucceedFlag)
    assert(marker.name==p.effectNameKey,'private marker name lost item-only bound archetype')
    assert(#marker.effects==1 and marker.effects[1].id==meta.markerEffectId)
    assert(marker.effects[1].duration==60 and marker.effects[1].range==content.RANGE.Self
        and marker.effects[1].area==0 and marker.effects[1].magnitudeMin==1 and marker.effects[1].magnitudeMax==1)
    assert(marker.effects[1].id~=p.markerTemplate,'lifetime marker must not apply native Bound equipment')
end
assert(next(expectedBoundSources)==nil,'missing original Morrowind bound source')
for _,weaponType in ipairs({'tanto','katana'})do
    assert(not catalog.get('requiem_conj_bound_'..weaponType),'item-only variant became a learned spell')
    assert(not balance.magicCasting.spells['requiem_conj_bound_'..weaponType],
        'item-only variant gained independent spell casting configuration')
end
for id,before in pairs(nativeBefore)do
    local after=content.enchantments.records[id]
    if ownedEnchants[id]then
        assert(after~=before.value and graph(after)~=before.graph,'native payload was not replaced: '..id)
    else
        assert(after==before.value and graph(after)==before.graph,'unreviewed ENCH changed: '..id)
    end
end
assert(not content.magicEffects.records.requiem_icewind_selector,'do not overwrite an ordinary selector')
for _,lang in ipairs({'ru','en'}) do
    local f=assert(io.open('l10n/Requiem/'..lang..'.yaml'));local text=f:read('*a');f:close()
    for _,p in ipairs(profiles.all()) do
        assert(text:find('\n'..p.effectNameKey..':',1,true),lang..' effect '..p.effectNameKey)
        assert(text:find('\n'..p.descriptionKey..':',1,true),lang..' description '..p.descriptionKey)
    end
end
local shadow=balance.staffTest.shadowBow
assert(shadow.maxCharge==600 and shadow.chargePerSecond==2 and shadow.tickSeconds==.5 and shadow.chargeCost==1)
local hidden=assert(content.spells.records[shadow.spellId])
assert(hidden.effects[1].id==shadow.spellId..'_active' and hidden.cost==0 and not hidden.starterSpellFlag)
assert(hidden.effects[1].duration==balance.illusion.markerDurationSeconds)
assert(not catalog.get(shadow.spellId),'private bow channel must not become a learnable spell')
print('PASS: all34 original staffs plus reviewed artifacts/bows and all12 remaining original bound weapons, private inert ENCH and fixed60s markers, unreviewed ENCH preserved, no LOAD types, RU/EN')

-- Reuse engine fixtures, but execute the actual staff -> shared targeted client/global route.
local f=assert(io.open('tools/test_illusion_calm_projectile_delivery.lua'));local source=f:read('*a');f:close()
source=assert(source:match('^(.-)\n%-%- Prepared uses'))
local run=assert(loadstring(source..[[
local staffProfiles=require('scripts.Requiem.staff_profiles')
local equipped
self.cell=cell
self.isValid=function()return true end
local selectedSpell
-- Staff physical stance, actor identity and enchant lookup are engine services.
types.Actor.EQUIPMENT_SLOT={CarriedRight=1};types.Actor.STANCE={Weapon=1}
types.Actor.getEquipment=function()return equipped end
types.Actor.getStance=function()return 1 end
types.Creature.TYPE={Creatures=0,Humanoid=3,Undead=2,Daedra=1}
types.Creature.record=function(a)return {type=a.creatureType or 0}end
types.Weapon={objectIsInstance=function()return true end,record=function(item)return {enchant=item.enchant}end}
package.loaded['openmw.nearby'].actors={}
package.loaded['openmw.nearby'].COLLISION_TYPE={World=1,Door=2,HeightMap=4}
local bolts={}
package.loaded['scripts.Requiem.elemental_stream_player'].emitBolt=function(spell,origin,direction,token,emp,src,multiplier)
    assert(origin and direction and not emp and src==nil)
    bolts[#bolts+1]={spell=spell,multiplier=multiplier}
    client.eventHandlers.RequiemTargetedSpellResult({token=token,result='APPLIED'})
    return true
end
for _,staff in ipairs(staffProfiles.all()) do if staff.kind=='release' then
    equipped={recordId=staff.recordId or 'generated-fireball',enchant=staff.enchantmentId,isValid=function()return true end}
    local beforeBolt,beforeEvents,beforeRays=#bolts,#globalEvents,#rays
    assert(client.interface.releaseStaffTest(equipped,equipped.recordId),staff.key)
    local cast=profiles.get(staff.spellId)
    if cast.ownedProjectile then
        assert(#bolts-beforeBolt==1+#(staff.extraSpellIds or {}),staff.key)
        assert(bolts[beforeBolt+1].spell==staff.spellId)
        assert(bolts[beforeBolt+1].multiplier==staff.damageMultiplier)
    else
        local victim=actor('victim','npc','living',100)
        if #rays>beforeRays then rays[#rays].callback({hitObject=victim,hitPos=victim.position}) end
        assert(#globalEvents==beforeEvents+1)
        local data=dispatchLast()
        assert(data.staffKey==staff.key and not data.empowered)
        if cast.targetEffect=='mental-control' then
            assert(data.illusionControlPower.power==balance.illusion.controls[staff.spellId].basePower*(staff.powerMultiplier or 1))
        end
        if cast.delivery=='projectile' and not cast.impactArea then collision('projectile:'..#launches,victim) end
        if #victim.events>0 and victim.events[#victim.events].name=='RequiemIllusionControlHit' then
            assert(victim.events[#victim.events].data.fromStaff)
        end
        answer(data,'APPLIED')
    end
end end
assert(magicka==10000 and xp==0 and reserveCalls==0 and directPayments==0)
return true
]]))
assert(run())
print('PASS: all release staff assignments, Trebonius double payload, Sun multipliers, mental power, no Magicka/school XP')
