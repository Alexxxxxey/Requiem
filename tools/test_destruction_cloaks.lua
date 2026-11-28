local balance=require('scripts.Requiem.balance_config')
local cfg=balance.destructionCloaks
local catalog=require('scripts.Requiem.spell_catalog')
local ids={'requiem_fire_cloak','requiem_frost_cloak','requiem_lightning_cloak'}
for _,id in ipairs(ids) do
    local spell=assert(catalog.get(id))
    local profile=assert(balance.magicCasting.spells[id])
    assert(spell.school=='destruction' and spell.rank=='adept' and spell.lifetime=='timed')
    assert(profile.releaseExecutor=='self-buff-direct' and profile.releaseOwnsNoise)
    assert(profile.quickCast.enabled and profile.empowered.enabled)
    assert(profile.directEffects[1]==0 and profile.directEffects[2]==1)
    assert(#profile.exclusiveSpellIds==3 and cfg.spells[id].defensiveBonus==10)
end
assert(cfg.duration==60 and cfg.radiusFeet==12 and cfg.tickInterval==.25 and cfg.baseCost==60)

local vectorMeta
vectorMeta={__sub=function(a,b)
    return setmetatable({x=a.x-b.x},vectorMeta)
end,__index={length=function(a)return math.abs(a.x)end}}
local function actor(id,x)
    return {id=id,recordId=id,position=setmetatable({x=x},vectorMeta),valid=true,
        isValid=function(a)return a.valid end,
        sendEvent=function(a,name,data)
            a.events=a.events or {};a.events[#a.events+1]={name=name,data=data}
        end}
end
local owner=actor('owner',0)
owner.object=owner
local Player={objectIsInstance=function(value)return value==owner end}
owner.type=Player
owner.cell={isInSameSpace=function()return true end}
local hostile=actor('hostile',100)
local neutral=actor('neutral',100)
local outside=actor('outside',400)
local observed={hostile='COMBAT',neutral='WARNING',outside='COMBAT'}
local active=setmetatable({}, {__index={
add=function(self,entry) entry.activeSpellId=#self+1;self[#self+1]=entry end,
remove=function(self,activeId)
    for i=#self,1,-1 do if self[i].activeSpellId==activeId then table.remove(self,i) end end
end}})
local added,removed={},{}
package.loaded['openmw.self']=owner
package.loaded['openmw.core']={magic={effects={records={
    fireshield={hitStatic='VFX_FireShield',particle='fire'},
    frostshield={hitStatic='VFX_FrostShield',particle='frost'},
    lightningshield={hitStatic='VFX_LightningShield',particle='shock'},
}}}}
local paused=false
package.loaded['openmw.core'].isWorldPaused=function()return paused end
package.loaded['openmw.types']={Player=Player,Actor={activeSpells=function()return active end,
    activeEffects=function()return {getEffect=function()return {magnitude=0}end}end,
    objectIsInstance=function()return true end,isDead=function()return false end},
    Static={record=function(id)return {model=id..'.nif'}end}}
package.loaded['openmw.nearby']={actors={hostile,hostile,neutral,outside}}
package.loaded['openmw.animation']={addVfx=function(_,model,options)
    added[#added+1]={model=model,options=options}
end,removeVfx=function(_,id)removed[#removed+1]=id end}
package.loaded['openmw.interfaces']={RequiemThreat={getObserverState=function(a)
    return {state=observed[a.id]}
end}}
local script=dofile('scripts/Requiem/elemental_cloak_player.lua')
local function cast(id,empowered)
    for i=#active,1,-1 do if cfg.spells[active[i].id] then table.remove(active,i) end end
    active:add({id=id})
    assert(script.interface.applied(id,empowered))
end
local function update(dt) script.engineHandlers.onUpdate(dt) end
cast(ids[1],false)
paused=true;update(5)
assert(script.engineHandlers.onSave().state.remaining==cfg.duration)
paused=false
for _,fps in ipairs({30,60,144}) do
    if fps~=30 then cast(ids[1],false) end
    hostile.events={}
    for _=1,fps do update(1/fps) end
    assert(#hostile.events==4,'Cloak tick count depends on FPS: '..fps)
    local total=0
    for _,event in ipairs(hostile.events) do total=total+event.data.damage end
    assert(total==8,'Cloak one-second damage depends on FPS: '..fps)
end
assert(#(neutral.events or {})==0 and #(outside.events or {})==0)
local hit=hostile.events[1].data
assert(hit.damage==2 and hit.resourceDamage==0 and hit.spellId==ids[1]..'_cloak')
assert(added[1].model=='VFX_FireShield.nif')
local saved=script.engineHandlers.onSave()
assert(saved.state.remaining>58.9 and saved.state.remaining<59.1)
cast(ids[2],true)
update(.25)
hit=hostile.events[#hostile.events].data
assert(hit.damage==4 and hit.resourceDamage==4 and hit.spellId==ids[2]..'_empowered_cloak')
assert(#removed==3 and added[#added].model=='VFX_FrostShield.nif')
cast(ids[3],true)
assert(added[#added].model=='VFX_LightningShield.nif')
update(.25)
hit=hostile.events[#hostile.events].data
assert(hit.damage==4 and hit.resourceDamage==2 and hit.spellId==ids[3]..'_empowered_cloak')
cast(ids[1],true)
update(.25)
hit=hostile.events[#hostile.events].data
assert(hit.damage==4 and hit.spellId==ids[1]..'_empowered_cloak')
observed.hostile='WARNING'
update(.25)
assert(#hostile.events==7)
observed.hostile='SEARCHING'
update(.25)
assert(#hostile.events==8)
local current=script.engineHandlers.onSave()
script.engineHandlers.onLoad(current)
update(.25)
assert(#hostile.events==9 and script.engineHandlers.onSave().state.empowered)
active:remove(active[1].activeSpellId)
update(.25)
assert(script.engineHandlers.onSave().state==nil)
cast(ids[1],false)
for _=1,144*60 do update(1/144) end
update(.001)
assert(script.engineHandlers.onSave().state==nil and #active==0)
print('PASS three Cloak profiles, hostile/radius gating, 30/60/144 FPS ticks, replacement, visuals, save/load, source loss and expiry')
