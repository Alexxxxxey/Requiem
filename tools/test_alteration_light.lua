-- Run from the repository root with LuaJIT. Model check; not an OpenMW gameplay test.
local function source(path)
    local file=assert(io.open(path)); local value=file:read('*a'); file:close(); return value
end
package.loaded['scripts.Requiem.casting_status_rules']={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end}
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local perks=require('scripts.Requiem.alteration_perks')
local id='requiem_alt_light'
local spell=assert(catalog.get(id))
local profile=assert(balance.magicCasting.spells[id])
local cfg=assert(balance.magic.alteration.spells[id])
assert(spell.school=='alteration' and spell.rank=='apprentice' and spell.lifetime=='timed')
assert(profile.type=='release' and profile.releaseExecutor=='self-buff-direct')
assert(profile.prepareTime>0 and profile.quickCast.enabled and profile.empowered.enabled)
assert(profile.empowered.requiredPerk=='requiem.alteration.empowered_casting')
assert(profile.exclusiveSpellIds and #profile.exclusiveSpellIds==4)
assert(profile.exclusiveRecast=='toggle')

local content={RANGE={Self=0},magicEffects={records={light={school='illusion'}}},lights={records={}},
    spells={TYPE={Spell=0},records={}}}
local chunk=assert(source('scripts/Requiem/content.lua'):match(
    '(local function alterationSpellBalance.-)\nlocal function registerConjurationStatusSpells'))
local env=setmetatable({balance=balance,content=content,
    LPreferred=function(key)return key end,registerProjectileCarrier=function()end},
    {__index=_G})
local loader=assert(loadstring(chunk..'\nreturn registerCuratedAlterationSpell'))
setfenv(loader,env)
assert(loader()(spell))
assert(content.magicEffects.records.light.school=='illusion')
assert(content.magicEffects.records[id..'_selector'].school=='alteration')
assert(content.spells.records[id].cost==cfg.cost)
assert(content.spells.records[id].effects[1].id==id..'_selector')
local orb=cfg.orb
local marker=assert(content.magicEffects.records[orb.effectId])
local lamp=assert(content.lights.records[orb.recordId])
assert(marker.school=='alteration' and marker.hasDuration and marker.hasMagnitude and not marker.isAppliedOnce)
assert(not marker.continuousVfx and marker.template==content.magicEffects.records.light)
assert(lamp.isDynamic and not lamp.isCarriable and lamp.radius==cfg.magnitude*orb.radiusPerPoint)
assert(lamp.color==orb.color and not lamp.isOffByDefault and lamp.duration==-1)
local expected={normal=240,empowered=480,normalStability=360,empoweredStability=720}
for key,variantId in pairs(profile.directSpellVariants) do
    local record=assert(content.spells.records[variantId],key)
    assert(record.starterSpellFlag==false and record.cost==0)
    assert(#record.effects==1 and record.effects[1].id==orb.effectId)
    assert(record.effects[1].duration==expected[key])
    assert(record.effects[1].magnitudeMin==cfg.magnitude and record.effects[1].magnitudeMax==cfg.magnitude)
end
assert(perks.duration(id,cfg.duration,function()return true end)==360)

local controller=source('scripts/Requiem/casting_controller_player.lua')
local releaseSource=assert(controller:match(
    "(local function executeProfiledRelease.-)\n    if executor == 'bound%-weapon%-direct' then"))
local activeEntries={}
local removed,added,charged,commits,noise,xp,releaseSounds
local active=setmetatable(activeEntries,{__index={
    remove=function(_,activeId)
        removed[#removed+1]=activeId
        for key,entry in pairs(activeEntries) do
            if entry.activeSpellId==activeId then activeEntries[key]=nil end
        end
    end,
    add=function(_,options)
        added=options
        activeEntries[1]={id=options.id,activeSpellId='active-light'}
    end,
}})
local stable=false
local interfaces={RequiemSpellNoise={emitCast=function(spellId,empowered)
    noise[#noise+1]={spellId,empowered}
end},SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function(school)
    xp[#xp+1]=school
end}}
local releaseEnv=setmetatable({profiles={releaseExecutor=function()return 'self-buff-direct'end},
    number=function(x,default)return tonumber(x) or default end,
    Actor={activeSpells=function()return active end},self={},I=interfaces,
    mageArmorDurationPreview=function()return nil end,
    hasPerk=function(perkId)return stable and perkId=='requiem.alteration.stability' end,
    commitDirectMagicCost=function(spellId,multiplier)charged={spellId,multiplier};return true end,
    commitReservedMagicCost=function()commits=commits+1;return true end,
    playPreparedReleaseSound=function()releaseSounds=releaseSounds+1 end,
    setCastMode=function()end,cfg={},requiemDebugEnabled=function()return false end,
},{__index=_G})
local releaseChunk=assert(loadstring(releaseSource..'\nreturn false\nend\nreturn executeProfiledRelease'))
setfenv(releaseChunk,releaseEnv)
local release=releaseChunk()
for _,isStable in ipairs({false,true}) do
    stable=isStable
    for _,empowered in ipairs({false,true}) do
        removed={};added=nil;charged=nil;commits=0;noise={};xp={};releaseSounds=0
        activeEntries[1]=nil
        activeEntries[2]={id='vanilla_light',activeSpellId='vanilla'}
        assert(release(id,profile,'test',empowered,profile.empowered))
        local variant=(empowered and 'empowered' or 'normal')..(stable and 'Stability' or '')
        assert(added.id==profile.directSpellVariants[variant] and added.stackable==false)
        assert(added.effects[1]==0 and added.caster==releaseEnv.self)
        assert(#removed==0)
        assert(charged[1]==id and charged[2]==(empowered and 1.5 or 1))
        assert(#noise==1 and noise[1][1]==id and noise[1][2]==empowered)
        assert(#xp==1 and xp[1]=='alteration' and releaseSounds==1)

        -- A second paid cast dispels only this spell's active Light, without
        -- applying another payload or awarding XP for a removed effect.
        added=nil;charged=nil;removed={};noise={};xp={};releaseSounds=0;commits=0
        assert(release(id,profile,'test',empowered,profile.empowered,'reserved'))
        assert(charged==nil and commits==1)
        assert(added==nil and #removed==1 and removed[1]=='active-light' and activeEntries[1]==nil)
        assert(#noise==1 and noise[1][1]==id and noise[1][2]==empowered)
        assert(#xp==0 and releaseSounds==1)

        -- After the Light disappears, the next prepared cast activates it again.
        added=nil;charged=nil;removed={};noise={};xp={};releaseSounds=0;commits=0
        assert(release(id,profile,'test',empowered,profile.empowered,'reserved'))
        assert(added.id==profile.directSpellVariants[variant] and commits==1)
        assert(charged==nil and #removed==0 and #xp==1)

        -- The direct-cost fallback follows the same toggle rule.
        added=nil;charged=nil;removed={};noise={};xp={};releaseSounds=0;commits=0
        assert(release(id,profile,'test',empowered,profile.empowered))
        assert(added==nil and #removed==1 and removed[1]=='active-light' and activeEntries[1]==nil)
        assert(charged[1]==id and charged[2]==(empowered and 1.5 or 1))
        assert(commits==0 and #noise==1 and #xp==0 and releaseSounds==1)
    end
end
-- The visible model and the real light are one reference even after a cell
-- transition or a reload. An unrelated Light spell cannot keep it alive.
local Point={}
Point.__index=Point
local function point(x) return setmetatable({x=x},Point) end
function Point.__sub(a,b) return point(a.x-b.x) end
function Point:length() return math.abs(self.x) end
local player={position=point(100),cell={id='cave'}}
local function sample(position) return {position=point(position),origin=player.position,cellId=player.cell.id} end
local strength,created,deleted=30,0,0
package.loaded['openmw.types']={Actor={
    activeEffects=function() return {getEffect=function(_,effect)
        return {magnitude=effect==orb.effectId and strength or 20}
    end} end,
    isDead=function() return player.dead end,
}}
package.loaded['openmw.world']={players={player},createObject=function(record)
    assert(record==orb.recordId)
    created=created+1
    return {isValid=function(o)return not o.removed end,
        remove=function(o)assert(not o.removed);o.removed=true;deleted=deleted+1 end,
        teleport=function(o,cell,pos)o.cell=cell;o.position=pos end}
end}
local function owner() return dofile('scripts/Requiem/light_wisp_global.lua') end
local runtime=owner()
local first=sample(115)
player.position=point(105) -- the global handler runs a frame later
runtime.eventHandlers.RequiemLightWisp(first)
local existing=assert(runtime.engineHandlers.onSave())
assert(existing.position.x==115 and existing.cell.id=='cave')
runtime=owner()
runtime.engineHandlers.onLoad(existing)
player.position=point(500)
runtime.eventHandlers.RequiemLightWisp(first)
assert(existing.position.x==115)
local staleCell=sample(490)
player.cell={id='town'}
runtime.eventHandlers.RequiemLightWisp(staleCell)
assert(existing.cell.id=='cave')
runtime.eventHandlers.RequiemLightWisp(sample(512))
assert(created==1 and existing.position.x==512 and existing.cell.id=='town')
strength=0
runtime.eventHandlers.RequiemLightWisp(sample(512))
runtime.eventHandlers.RequiemLightWisp({})
assert(deleted==1 and not runtime.engineHandlers.onSave())
strength=30
runtime.eventHandlers.RequiemLightWisp(sample(512))
player.dead=true
runtime.eventHandlers.RequiemLightWisp(sample(512))
assert(created==2 and deleted==2)
print('PASS: Alteration Light variants, paid toggle, cost/noise/XP, isolated hovering light, transfer, save/load and removal')
