-- Two occupied slots, camera switches, a single covered hand and load cleanup.
local equipment, effects = {}, {}
local cell = {cell='exterior'}
local mode, isPlayer, isMale = 1, true, false
local calls = 0
package.loaded['openmw.self'] = cell
package.loaded['openmw.types'] = {
    Player={objectIsInstance=function() return isPlayer end},
    NPC={record=function() return {isMale=isMale} end},
    Actor={EQUIPMENT_SLOT={LeftRing=1, RightRing=2, LeftGauntlet=3, RightGauntlet=4,
        Amulet=5, Cuirass=6, Robe=7, Skirt=8, Shirt=9},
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

-- Quest and museum copies use the same presentation while retaining separate item IDs.
for _,pair in ipairs({
    {'moon_and_star','c_ring_moonnstar'}, {'bm_ring_hircine','c_ring_hircine'},
    {'blood ring','artifact_bloodring_01'}, {'artifact_blood_ring','artifact_bloodring_01'},
    {'soul ring','artifact_ring_soul_01'}, {'artifact_soul_ring','artifact_ring_soul_01'},
    {'heart ring','artifact_amulet_hring_01'}, {'artifact_heart_ring','artifact_amulet_hring_01'},
    {'ring_phynaster_unique_x','c_art_ring_phynaster'}, {'ring_vampiric_unique_x','c_art_ring_vampiric'},
    {'ring_warlock_unique_x','c_art_ring_warlock'},
}) do
    equipment[1]={recordId=pair[1]}
    handlers.onUpdate(1)
    assert(effects[l][1]=='meshes/Requiem/smith_rings/artifacts/' .. pair[2] .. '_tp_l.nif')
end
equipment[1]={recordId='mazed_band'}
handlers.onUpdate(1)
assert(not effects[l])



-- Each craftsman's setting can replace a plain ring without clearing the other hand.
for _, design in ipairs({'copper_garnet','silver_moonstone','gold_onyx','copper_jade',
                         'silver_garnet','copper_onyx','gold_diamond','silver_sapphire','ebony_garnet'}) do
    equipment[1]={recordId='rq_ring_' .. design}
    equipment[2]={recordId='rq_ring_gold_diamond'}
    handlers.onUpdate(1)
    assert(effects[l][1]:match(design .. '_tp_l%.nif$'))
    assert(effects[r][1]:match('gold_diamond_tp_r%.nif$'))
end
handlers.onInactive()
isPlayer=true
handlers=dofile('scripts/Requiem/smith_rings_actor.lua').engineHandlers
handlers.onUpdate(1)
assert(effects[l][1]:match('ebony_garnet_fp_l%.nif$') and effects[r][1]:match('gold_diamond_fp_r%.nif$'))
equipment[4]={}
handlers.onUpdate(1)
assert(effects[l] and not effects[r])
equipment[4], equipment[1], equipment[2]=nil,nil,nil
handlers.onInactive()
isPlayer=false
handlers=dofile('scripts/Requiem/smith_rings_actor.lua').engineHandlers

local crescent = 'RqSmithAmulet'
equipment[5] = {recordId='rq_amulet_copper_crescent'}
local function expectFit(key, pendant)
    handlers.onUpdate(1)
    if not key then assert(not effects[crescent]) return end
    assert(effects[crescent][1] == 'meshes/Requiem/smith_amulets/' .. (pendant or 'crescent') .. '/' .. key .. '.nif')
    assert(effects[crescent][2] == 'Bip01 Spine2')
end
expectFit('bare_f')
equipment[9]={recordId='req_zainab_linen_shirt'}
expectFit('req_zainab_linen_shirt')
equipment[7]={recordId='req_ash_road_trousers'}
expectFit('req_zainab_linen_shirt')
equipment[8]={recordId='req_ahem_robert_linen'}
expectFit('req_ahem_robert_linen')
equipment[7]={recordId='req_ash_wise_robe'}
expectFit('req_ash_wise_robe')
for _, pendant in ipairs({'iron_link','silver_feather','copper_tube','steel_fork','ebony_drop'}) do
    equipment[5]={recordId='rq_amulet_' .. pendant}
    expectFit('req_ash_wise_robe', pendant)
    expectFit('req_ash_wise_robe', pendant)
end
equipment[5]={recordId='rq_amulet_copper_crescent'}
expectFit('req_ash_wise_robe')
local count=calls
expectFit('req_ash_wise_robe')
assert(calls==count)
cell.cell='interior'
expectFit('req_ash_wise_robe')
assert(calls>count)
equipment[6]={recordId='iron_cuirass'}
expectFit(nil)
equipment[6],equipment[7],equipment[8],equipment[9]=nil,nil,nil,nil
isMale=true
expectFit('bare_m')
handlers.onInactive()
assert(not next(effects))
isPlayer=true
handlers=dofile('scripts/Requiem/smith_rings_actor.lua').engineHandlers
expectFit(nil)
mode=2
expectFit('bare_m')
handlers.onLoad()
assert(not next(effects))
expectFit('bare_m')
equipment[5]=nil
expectFit(nil)
print('PASS: amulet slot, outfit changes, sex, camera, cuirass, cell and reload')
