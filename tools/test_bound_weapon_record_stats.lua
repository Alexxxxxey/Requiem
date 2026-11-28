-- Native record userdata is not a GameObject accepted by Weapon.record.
-- Exercise the shared resolver and actual launcher math for the tooltip's
-- record-only input, alongside the hit pipeline's item input.
local file=assert(io.open('tools/test_weapon_poison_identity.lua'))
local fixture=file:read('*a');file:close()
fixture=assert(fixture:match('^(.-)\nlocal upgrade ='))
assert(loadstring(fixture..'\n'..[=[
local function nativeRecord(id, kind, fields)
    local data=record(id,kind,fields)
    local proxy=newproxy(true)
    getmetatable(proxy).__index=data
    getmetatable(proxy).__newindex=function() error('read-only record') end
    if id:match('^Generated:') then records[id:lower()]=nil end
    records[id]=proxy
    return proxy
end
local function lookup(id)
    -- OpenMW's generated RefIds are case-sensitive; normal ESM string IDs are
    -- case-insensitive. Lowercasing Generated:0x1b returns nil in the real game.
    if id:lower():match('^generated:') then return records[id] end
    return records[id:lower()]
end
Weapon.record=function(value)
    if type(value)=='string' then return lookup(value) end
    if type(value)=='table' and value.type==Weapon and value.recordId then
        return lookup(value.recordId)
    end
    error('expected record ID or Weapon GameObject, not a WeaponRecord')
end
local source=nativeRecord('demon longbow',W.MarksmanBow,{enchant='bound longbow_en'})
local steel=nativeRecord('steel longbow',W.MarksmanBow,{enchant=''})
local devil=nativeRecord('devil longbow',W.MarksmanBow)
local fiend=nativeRecord('fiend longbow',W.MarksmanBow)
local carnius=nativeRecord('steel longbow_carnius',W.MarksmanBow)
local steelCrossbow=nativeRecord('steel crossbow',W.MarksmanCrossbow,{enchant=''})
local base=nativeRecord('Generated:base-bow',W.MarksmanBow,{name='SpellBoundHeavyBowName',enchant=''})
local improved=nativeRecord('Generated:improved-bow',W.MarksmanBow,{name='SpellBoundHeavyBowName'})
local crossbow=nativeRecord('Generated:base-crossbow',W.MarksmanCrossbow,{name='SpellBoundHeavyCrossbowName',enchant=''})
local unknown=nativeRecord('Generated:unrelated-bow',W.MarksmanBow,{enchant=''})
local blade=nativeRecord('Generated:base-blade',W.LongBladeOneHand,{name=boundName,enchant=''})
assert(Weapon.record(base.id:lower())==nil, 'fixture must reject a lowercased generated ID')
local stats=require('scripts.Requiem.equipment_stats')
local balance=require('scripts.Requiem.balance_config')
local runtime={}
local combatFile=assert(io.open('scripts/Requiem/combat.lua'))
local combat=combatFile:read('*a');combatFile:close()
local mathSource=assert(combat:match('(equipmentRuntime.getRangedClass = function.-)\nequipmentRuntime.getTargetWeaponMinRatio'))
local chunk=assert(loadstring(mathSource))
setfenv(chunk,setmetatable({equipmentRuntime=runtime,equipmentStats=stats,Weapon=Weapon,balance=balance},{__index=_G}))
chunk()
local function damage(rec,input) return runtime.getTargetWeaponMax(rec,{key='bow'},input) end
local classes=require('scripts.Requiem.marksman_weapon_class')
for _,rec in ipairs({steel,source,devil,fiend,carnius}) do
    for _,input in ipairs({rec,item('instance:'..rec.id,rec.id),rec.id}) do
        assert(damage(rec,input)==48,'steel bow must use Heavy/Steel damage: '..rec.id)
        assert(runtime.getRangedClass(rec,input)=='heavy','combat/tooltip class mismatch: '..rec.id)
        assert(classes.classify(input)=='heavy','handling/stamina class mismatch: '..rec.id)
    end
end
assert(damage(steelCrossbow,steelCrossbow)==31 and classes.classify(steelCrossbow)=='light',
    'steel crossbow must remain Light/Steel')
assert(damage(unknown,unknown)==20,'unknown-item fallback changed')
for _,entry in ipairs({{base,65,'orcish'}, {improved,75,'ebony'}, {crossbow,78,'orcish'}}) do
    local rec,expected,material=unpack(entry)
    for _,input in ipairs({rec,item('instance:'..rec.id,rec.id),rec.id}) do
        local actual=damage(rec,input)
        assert(actual==expected, 'bound record/item/ID damage mismatch: '..tostring(actual)..' expected '..expected)
        local meta=assert(stats.getWeaponStats(input))
        assert(meta.boundWeapon and meta.material=='bound' and meta.damageMaterial==material)
        assert(meta.rangedClass=='heavy')
    end
end
local meta=assert(stats.getWeaponStats(blade))
assert(meta.boundWeapon and meta.damageMaterial=='orcish' and meta.rangedClass==nil,
    'bound melee record classification must remain consistent')
report('PASS native record stats: steel/Demon/Devil/Fiend/Carnius bows Heavy48, steel crossbow Light31, bound bow65/Maelstrom75, crossbow78, item/record/ID parity, ordinary fallback20 and bound melee identity')
]=]))()
