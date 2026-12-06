-- Real bound actor lifecycle with separately delivered stance, native keys and
-- deferred global cleanup. Group timestamps are absolute within different KFs.
local report = print
local self = {id='actor'}
local weapon, replacement = {id='summon'}, {id='other'}
local held, stance, marker, cleanup, playing, options, swap, released
local controller, keys = {}, {}
function controller.addPlayBlendedAnimationHandler(callback) controller.native=callback end
function controller.addTextKeyHandler(_, callback) controller.key=callback end
function controller.playBlendedAnimation(group, value)
    playing, options = group, value
end
local actor = {EQUIPMENT_SLOT={CarriedRight=1,Ammunition=2}, STANCE={Weapon=1,Nothing=0}}
function actor.getEquipment(_,slot) if slot then return held end return {[1]=held} end
function actor.getStance() return stance end
function actor.activeSpells()
    local items = marker and {{activeSpellId='m',id=marker}} or {}
    return setmetatable(items,{__index={remove=function() marker=nil end}})
end
local interfaces = {AnimationController=controller, RequiemWeaponSwap={
    isSwitchingFrom=function(item) return swap and item == weapon end,
    boundWeaponReleased=function(item,group) released=item == weapon and group end,
}}
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.self']=self
package.loaded['openmw.types']={Actor=actor,Item={},Player=self.type}
package.loaded['openmw.core']={sendGlobalEvent=function(name,data)
    assert(name=='RequiemBoundWeaponCleanup' and data.item==weapon)
    cleanup=cleanup+1
end}
package.loaded['openmw.animation']={BLEND_MASK={RightArm=8,LeftArm=4}, PRIORITY={Block=8},
    getTextKeyTime=function(_,key) return keys[key] end, hasAnimation=function() return true end,
    isPlaying=function(_,g) return g==playing end, cancel=function() playing=nil end,
    hasGroup=function(_,g) return g:match('^rqbounddismiss') ~= nil end}
package.loaded['scripts.Requiem.debug_log']={print=function() end,enabled=function() return false end}
local function fixture(spell)
    local api=dofile('scripts/Requiem/bound_weapons.lua')
    held,stance,marker,cleanup,playing,swap,released=weapon,1,'requiem_conj_bound_'..spell,0,nil,false,false
    api.engineHandlers.onLoad({seen={m=true},initialized=true,
        current={item=weapon,token='test',activeSpellId='m',spellId=marker}})
    return api
end
local function start(group,suffix)
    local clip='rqbounddismiss'..suffix
    keys={[group..': unequip start']=7,[group..': unequip detach']=7.25,
        [clip..': start']=4,[clip..': release']=4.4}
    local native={startKey='unequip start',stopKey='unequip stop',speed=1.5}
    controller.native(group,native)
    return native,clip
end
for _,case in ipairs({{'dagger','weapononehand','one',8},{'waraxe','weapononehand1','one',8},
    {'greatsword','weapontwohand','two',12},{'spear','weapontwowide','wide',12},
    {'heavy_bow','bowandarrow','bow',12}}) do
    local api=fixture(case[1])
    stance=0
    api.engineHandlers.onUpdate(.1)
    assert(cleanup==0,'early stance must keep model')
    local native,clip=start(case[2],case[3])
    assert(playing==clip and options.blendMask==case[4] and native.blendMask==case[4])
    assert(math.abs(.25/native.speed-.4/options.speed)<1e-6,'detach must coincide with release')
    controller.key('unrelated','release')
    assert(cleanup==0)
    controller.key(clip,'release')
    controller.key(case[2],'unequip detach')
    assert(cleanup==1 and not marker and playing==clip)
end
local api=fixture('greatsword')
stance=0
start('weapontwohand','two')
local saved=api.engineHandlers.onSave()
api=dofile('scripts/Requiem/bound_weapons.lua'); api.engineHandlers.onLoad(saved)
controller.key('weapontwohand','unequip detach')
assert(cleanup==1,'restored native detach must release exactly once')
api=fixture('heavy_bow'); stance=0; start('bowandarrow','bow'); playing=nil
for i=1,20 do api.engineHandlers.onUpdate(.1) end
assert(cleanup==1 and not marker,'interrupted clip needs bounded cleanup')
api=fixture('heavy_bow'); stance=0; start('bowandarrow','bow'); swap=true
controller.key('bowandarrow','unequip detach')
assert(released=='bowandarrow' and cleanup==0)
swap=false; held=replacement; api.engineHandlers.onUpdate(.1)
assert(cleanup==1 and held==replacement)
api=fixture('spear'); start('weapontwowide','wide'); marker=nil; api.engineHandlers.onUpdate(.3)
assert(cleanup==1 and not playing,'dispel must cancel the gesture')
api=fixture('heavy_crossbow'); stance=0; start('crossbow','bow'); api.engineHandlers.onUpdate(.1)
assert(not playing and cleanup==1)
api=fixture('longsword'); held=replacement; start('weapononehand','one'); assert(not playing)
report('PASS bound dismissal hand masks, shared detach clock, exact ownership, swap handoff, interruption, expiry, current load and crossbow')
