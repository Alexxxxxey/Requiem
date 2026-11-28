-- Actual reader/source composer and Spell Armor; bounded native query work,
-- not native allocation/FPS or engine ActiveSpells persistence measurements.
local balance=require('scripts.Requiem.balance_config')
local defs=balance.pureBonuses.effects
local keys={physical='lessPhysicalDamage',magic='lessMagicDamage',elemental='lessElementalDamage',
    fire='lessFireDamage',frost='lessFrostDamage',shock='lessShockDamage',poison='lessPoisonDamage'}
local counts={}
local function reset() counts={spells=0,effects=0,rows=0,ids=0,aggregates=0,equipment=0} end
local function actor() return {actor=true,spells={},effects={},equipment={}} end
local self=actor()
local perk=false
local Actor={
    EQUIPMENT_SLOT={Cuirass=1,CarriedLeft=2,Helmet=3,Greaves=4,Boots=5,
        LeftPauldron=6,RightPauldron=7,LeftGauntlet=8,RightGauntlet=9},
    objectIsInstance=function(a) return a.actor==true end,
    activeSpells=function(a)
        counts.spells=counts.spells+1
        if a.failSpells then error('active spell API unavailable') end
        return a.spells
    end,
    activeEffects=function(a)
        counts.effects=counts.effects+1
        if a.failEffects then error('active effect handle unavailable') end
        if a.noEffects then return nil end
        return {getEffect=function(_,id)
            counts.aggregates=counts.aggregates+1
            if a.missing==id then error('magic effect record missing') end
            if a.absent==id then return nil end
            return {magnitude=a.effects[id] or 0}
        end}
    end,
    getEquipment=function(a)
        counts.equipment=counts.equipment+1
        if a.failEquipment then error('equipment API unavailable') end
        return a.equipment
    end,
}
package.loaded['openmw.types']={Actor=Actor,Armor={objectIsInstance=function(item) return item.armor==true end}}
package.loaded['openmw.self']=self
local I={RequiemActorPerks={isActive=function(id)
    assert(id=='requiem.alteration.spell_armor');return perk
end}}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end}
local pure=require('scripts.Requiem.pure_bonuses')
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local function list(a,b)
    assert(#a==#b,'source count changed: '..#a..' ~= '..#b)
    for i,value in ipairs(b) do near(a[i],value) end
end
local function effect(key,fields)
    local row={}
    for k,v in pairs(fields or {}) do row[k]=v end
    local id=defs[key] and defs[key].id or key
    return setmetatable(row,{__index=function(_,field)
        if field=='id' then counts.ids=counts.ids+1;return id end
    end})
end
local function spell(effects)
    return setmetatable({},{__index=function(_,field)
        if field=='effects' then counts.rows=counts.rows+1;return effects end
    end})
end
local function assertSame(a)
    local snapshot=pure.getDamageTakenReductions(a)
    for name,key in pairs(keys) do
        local single=pure.multiplicativeReduction(a,key)
        list(snapshot.sources[name].sources,single.sources)
        near(snapshot.sources[name].remainingMultiplier,single.remainingMultiplier)
        near(snapshot.sources[name].reductionPercent,single.reductionPercent)
    end
    for _,name in ipairs({'physical','magic','poison'}) do
        near(snapshot.effective[name],snapshot.sources[name].reductionPercent)
    end
    for _,name in ipairs({'fire','frost','shock'}) do
        near(snapshot.effective[name],pure.combineReductions(
            snapshot.sources.elemental.reductionPercent,snapshot.sources[name].reductionPercent))
    end
    return snapshot
end

local a=actor()
for _=1,20 do a.spells[#a.spells+1]=spell({effect('foreign',{magnitudeThisFrame=99})}) end
reset()
local result=pure.getDamageTakenReductions(a)
assert(counts.spells==1 and counts.effects==1 and counts.aggregates==7,
    'one reduction snapshot must obtain one current spell/effect handle')
assert(counts.rows==20 and counts.ids==20,'native spell/effect rows were revisited')
near(result.effective.physical,0);near(result.effective.fire,0)
local measured={spells=counts.spells,effects=counts.effects,rows=counts.rows,ids=counts.ids}

-- Source order, duplicate magnitudes, absent effects and native magnitude
-- fallback remain identical to the standalone per-effect reader.
a.spells={spell({effect('lessPhysicalDamage',{magnitudeThisFrame=15}),
    effect('lessFireDamage',{maxMagnitude=12}),effect('foreign',{magnitudeThisFrame=80})}),
    spell(nil),false,
    spell({effect('lessPhysicalDamage',{magnitudeThisFrame='15'}),
        effect('lessMagicDamage',{magnitudeThisFrame='bad',maxMagnitude='bad',minMagnitude=7}),
        effect('lessElementalDamage',{magnitudeThisFrame='bad',maxMagnitude=20}),
        effect('lessFrostDamage',{minMagnitude=11}),
        effect('lessShockDamage',{magnitudeThisFrame=0,maxMagnitude=99}),
        effect('lessPoisonDamage',{magnitudeThisFrame=-5,maxMagnitude=99})})}
a.effects[defs.lessPhysicalDamage.id]=37
a.effects[defs.lessMagicDamage.id]=10
a.effects[defs.lessElementalDamage.id]=20
a.effects[defs.lessFireDamage.id]=12
a.effects[defs.lessFrostDamage.id]=0 -- native sources still count at zero aggregate
a.effects[defs.lessShockDamage.id]=9 -- a modifier without an ActiveSpell source
reset();result=assertSame(a)
list(result.sources.physical.sources,{15,15,7})
list(result.sources.magic.sources,{7,3})
list(result.sources.frost.sources,{11})
list(result.sources.shock.sources,{9})
list(result.sources.poison.sources,{})
near(result.effective.physical,(1-.85*.85*.93)*100)
near(result.effective.fire,(1-.8*.88)*100)

-- Every call observes current sources/modifiers with independent mutable arrays.
result.sources.physical.sources[1]=99;result.effective.fire=99
a.effects[defs.lessPhysicalDamage.id]=30.0005
result=assertSame(a);list(result.sources.physical.sources,{15,15})
a.effects[defs.lessPhysicalDamage.id]=0
result=assertSame(a);list(result.sources.physical.sources,{15,15})
a.spells={}
result=assertSame(a);list(result.sources.physical.sources,{})
local other=actor()
other.effects[defs.lessPhysicalDamage.id]=40
near(assertSame(other).effective.physical,40)
near(assertSame(a).effective.physical,0)

-- Configured shared IDs still produce independent public source arrays.
local oldFireId=defs.lessFireDamage.id
defs.lessFireDamage.id=defs.lessPhysicalDamage.id
other.spells={spell({effect('lessPhysicalDamage',{magnitudeThisFrame=15})})}
result=assertSame(other)
list(result.sources.fire.sources,{15,25})
result.sources.fire.sources[1]=99
near(result.sources.physical.sources[1],15)
defs.lessFireDamage.id=oldFireId

-- Failed/unavailable enumeration falls back to current aggregate modifiers;
-- a missing aggregate record never erases a real scanned positive source.
other.failSpells=true
reset();result=pure.getDamageTakenReductions(other)
assert(counts.spells==1 and counts.effects==1);list(result.sources.physical.sources,{40})
assertSame(other)
other.failSpells=false;other.spells=nil
assertSame(other)
other.spells={spell({effect('lessFireDamage',{magnitudeThisFrame=12})})}
other.missing=defs.lessFireDamage.id
list(assertSame(other).sources.fire.sources,{12})
other.missing=nil;other.absent=defs.lessFireDamage.id
list(assertSame(other).sources.fire.sources,{12})
other.noEffects=true
list(assertSame(other).sources.fire.sources,{12})
other.noEffects=false;other.failEffects=true
assert(not pcall(pure.getDamageTakenReductions,other),'preserve native handle failure propagation')
assert(not pcall(pure.multiplicativeReduction,other,'lessPhysicalDamage'))
other.failEffects=false
for _,invalid in ipairs({{}, {actor=false,effects={[defs.lessPhysicalDamage.id]=100}}}) do
    reset();result=pure.getDamageTakenReductions(invalid)
    near(result.effective.physical,0)
    assert(counts.spells==0 and counts.effects==0)
end
reset();near(pure.getDamageTakenReductions(nil).effective.fire,0)
assert(counts.spells==0 and counts.effects==0)

-- Spell Armor remains one last live source, self-only, all ordinary armor ranks,
-- current equipment and perk choice; fixed scroll armor never qualifies.
self.spells={spell({effect('lessElementalDamage',{magnitudeThisFrame=20})})}
self.effects[defs.lessElementalDamage.id]=20
perk=true
for rank=1,3 do
    local id=defs['mageArmor'..rank].id
    self.effects[id]=100
    self.equipment={}
    reset();result=pure.getDamageTakenReductions(self)
    assert(counts.spells==1 and counts.effects==4 and counts.equipment==1)
    list(result.sources.elemental.sources,{20,15})
    near(result.effective.fire,32);assertSame(self)
    self.equipment={[Actor.EQUIPMENT_SLOT.CarriedLeft]={armor=true}}
    list(assertSame(self).sources.elemental.sources,{20,5})
    self.equipment={[Actor.EQUIPMENT_SLOT.Cuirass]={armor=false}}
    list(assertSame(self).sources.elemental.sources,{20,15})
    self.failEquipment=true
    list(assertSame(self).sources.elemental.sources,{20,5})
    self.failEquipment=false
    perk=false;list(assertSame(self).sources.elemental.sources,{20})
    perk=true;self.effects[id]=0
    list(assertSame(self).sources.elemental.sources,{20})
end
self.effects[defs.mageArmorScroll.id]=140
list(assertSame(self).sources.elemental.sources,{20})
other.effects[defs.mageArmor1.id]=100
list(assertSame(other).sources.elemental.sources,{})
I.RequiemPerks=I.RequiemActorPerks;I.RequiemActorPerks=nil
self.effects[defs.mageArmor1.id]=100
list(assertSame(self).sources.elemental.sources,{20,15})

io.write(string.format('PASS damage reduction batch: %d spell/%d aggregate handles, %d spell.effects/%d effect.id accesses for20 foreign sources; standalone/live/mutable/failure/unscanned/order/Spell Armor parity\n',
    measured.spells,measured.effects,measured.rows,measured.ids))
