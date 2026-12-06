-- Two occupied slots, camera switches, a single covered hand and load cleanup.
local equipment, effects = {}, {}
local cell = {cell='exterior'}
local mode, isPlayer = 1, true
local calls = 0
package.loaded['openmw.self'] = cell
package.loaded['openmw.types'] = {
    Player={objectIsInstance=function() return isPlayer end},
    Actor={EQUIPMENT_SLOT={LeftRing=1, RightRing=2, LeftGauntlet=3, RightGauntlet=4},
        getEquipment=function(_,s) return equipment[s] end},
}
package.loaded['openmw.camera'] = {MODE={FirstPerson=1}, getMode=function() return mode end}
package.loaded['openmw.animation'] = {
    hasBone=function() return true end,
    addVfx=function(_,path,opts)
        assert(not effects[opts.vfxId] and opts.loop and not opts.useAmbientLight)
        effects[opts.vfxId]={path,opts.boneName}
        calls=calls+1
    end,
    removeVfx=function(_,id) effects[id]=nil end,
}
local handlers = dofile('scripts/Requiem/smith_rings_actor.lua').engineHandlers
local l,r = 'RqSmithRingLeft','RqSmithRingRight'
handlers.onInit()
equipment[1],equipment[2] = {recordId='rq_ring_plain_gold'}, {recordId='rq_ring_plain_ebony'}
handlers.onUpdate(1)
assert(effects[l][1]:match('gold_fp_l%.nif$') and effects[l][2]=='Bip01 L Finger1')
assert(effects[r][1]:match('ebony_fp_r%.nif$') and effects[r][2]=='Bip01 R Finger1')
handlers.onUpdate(1); assert(calls==2)
mode=2;equipment[3]={};handlers.onUpdate(1)
assert(not effects[l] and effects[r][1]:match('ebony_tp_r%.nif$'))
equipment[3]=nil;equipment[2]={recordId='common_ring_01'};handlers.onUpdate(1)
assert(effects[l][1]:match('gold_tp_l%.nif$') and not effects[r])
handlers.onLoad();assert(not next(effects));handlers.onUpdate(1);assert(effects[l])
handlers.onInactive();assert(not next(effects))
mode=1;isPlayer=false
handlers=dofile('scripts/Requiem/smith_rings_actor.lua').engineHandlers
handlers.onUpdate(1);assert(effects[l][1]:match('gold_tp_l%.nif$'))
print('PASS: player/NPC ring meshes, two slots, camera, gloves, stable display and cleanup')
