-- Execute actual LOAD policy and Mage Armor presenter. Records are immutable
-- snapshots, as in content templates; no installed master or renderer is used.
local report=print
local balance=require('scripts.Requiem.balance_config')
local f=assert(io.open('scripts/Requiem/content.lua'));local source=f:read('*a');f:close()
local snapshots={}
local function copy(value)
    if type(value)~='table'then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local function records()
    local store={}
    return setmetatable({},{__index=store,__newindex=function(_,id,definition)
        local fields=copy(definition.template and assert(snapshots[definition.template])or{})
        for k,v in pairs(definition)do if k~='template'then fields[k]=copy(v)end end
        fields.id=id
        local record=newproxy(true);local mt=getmetatable(record)
        mt.__index=fields;mt.__newindex=function()error('native record mutated in place')end
        snapshots[record]=fields;store[id]=record
    end}),store
end
local effects,effectStore=records()
local statics=records()
local original={name='Shield',description='Armor bonus',school='alteration',baseCost=2,
    hasMagnitude=true,hasDuration=true,isAppliedOnce=false,harmful=false,
    allowsEnchanting=true,allowsSpellmaking=true,onSelf=true,onTouch=true,onTarget=true,
    continuousVfx=true,particle='shield-white.dds',castStatic='shield_cast',hitStatic='shield_hit',
    areaStatic='shield_area',bolt='shield_bolt',castSound='cast',hitSound='hit',areaSound='area',boltSound='bolt',
    color={r=1,g=1,b=1},nonRecastable=false,unreflectable=false}
effects.shield=original
local originalRecord=effects.shield
for _,id in ipairs({'shield_cast','shield_hit','shield_area'})do statics[id]={model='original_'..id..'.nif'}end
local content={magicEffects={records=effects},statics={records=statics}}
local env=setmetatable({content=content,balance=balance,effectLocalization={},
    L=function(k)return k end,LPreferred=function(k)return k end,
    requiemDebugEnabled=function()return false end},{__index=_G})
local function closure(first,last,name)
    local a=assert(source:find(first,1,true));local b=assert(source:find(last,a+#first,true))
    local fn=assert(loadstring(source:sub(a,b-1)..'\nreturn '..name));setfenv(fn,env);return fn()
end
local register=closure('local function registerPureEffect(', 'local function registerBlindPenaltyEffect(', 'registerPureEffect')
for _,key in ipairs({'mageArmor1','mageArmor2','mageArmor3','mageArmorScroll'})do
    env.effectLocalization[key]={name=key,description=key}
    assert(register(key,balance.pureBonuses.effects[key]))
end
local disable=closure('local function disableNativeShieldVisuals(', 'local function onContentFilesLoaded(', 'disableNativeShieldVisuals')
assert(disable())
local shield=effects.shield
assert(shield~=originalRecord and shield.id=='shield' and not shield.continuousVfx and shield.particle=='')
for _,field in ipairs({'castStatic','hitStatic','areaStatic'})do
    local id=shield[field]
    assert(id~='' and statics[id] and statics[id].model=='','empty ref would enable native default VFX')
end
local changed={continuousVfx=true,particle=true,castStatic=true,hitStatic=true,areaStatic=true}
for key,value in pairs(original)do
    if not changed[key]then
        local actual=shield[key]
        if type(value)=='table'then for k,v in pairs(value)do assert(actual[k]==v,key)end
        else assert(actual==value,'non-visual native property changed: '..key)end
    end
end
assert(originalRecord.hitStatic=='shield_hit' and originalRecord.continuousVfx)
for _,key in ipairs({'mageArmor1','mageArmor2','mageArmor3','mageArmorScroll'})do
    local record=effects[balance.pureBonuses.effects[key].id]
    assert(record.particle==original.particle and record.hitStatic==original.hitStatic and record.continuousVfx)
end
assert(statics.shield_hit.model=='original_shield_hit.nif','shared native asset was changed')
local ownerAt=assert(source:find('local function onContentFilesLoaded()',1,true))
local owner=source:sub(ownerAt)
assert(assert(owner:find('\n    disableNativeShieldVisuals()\n',1,true))
    >assert(owner:find('for key, def in pairs(pureEffects)',1,true)), 'native policy ran before Mage Armor copied its template')

-- Native Shield alone never activates our Mage Armor particles. Ordinary armor
-- and fixed scrolls retain their original model, texture and one-emitter life.
local values,live,created={shield=75},{},0
package.loaded['openmw.self']={}
package.loaded['openmw.types']={Static={record=function(id)return statics[id]end}}
package.loaded['openmw.core']={magic={effects={records=effects}}}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(_,key)return values[key]or 0 end}
package.loaded['openmw.animation']={addVfx=function(_,model,opts)
    assert(model==balance.pureBonuses.mageArmorVisual.model and opts.loop)
    assert(opts.particleTextureOverride==original.particle)
    if not live[opts.vfxId]then live[opts.vfxId]=true;created=created+1 end
end,removeVfx=function(_,id)live[id]=nil end}
local vfx=dofile('scripts/Requiem/casting_vfx.lua')
vfx.updateMageArmor();assert(not next(live)and created==0)
values.mageArmor1=20;vfx.updateMageArmor();assert(next(live)and created==1)
for _=1,10 do vfx.updateMageArmor()end;assert(created==1)
values.shield=0;vfx.updateMageArmor();assert(created==1)
values.mageArmor1=0;values.shield=75;vfx.updateMageArmor();assert(not next(live))
values.mageArmorScroll=40;vfx.updateMageArmor();assert(next(live))
live={};vfx.updateMageArmor();assert(next(live),'restored model lost scroll particles')
values.mageArmorScroll=0;vfx.updateMageArmor();assert(not next(live))
effectStore.shield=nil
assert(not disable(),'missing native record should not create another effect')
report('PASS: actual native Shield visual-only LOAD override, model-less STATIC without default-hit fallback, unchanged mechanics/sounds/shared assets and retained ordinary/fixed Mage Armor particles/lifecycle')
