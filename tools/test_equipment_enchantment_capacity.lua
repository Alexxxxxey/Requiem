-- Pure native-capacity assignments. No native runtime or external data writes.
local cfg=require('scripts.Requiem.balance_config').enchantingMvp
local capacity=require('scripts.Requiem.equipment_enchantment_capacity')
local count=0
local function expect(id,kind,subtype,value,material)
    local result,meta=capacity.resolve(id,kind,{type=subtype,enchantCapacity=-1})
    assert(result==value,id..': '..tostring(result)..' expected '..tostring(value))
    if material then assert(meta.material==material,id..': '..tostring(meta.material)) end
    count=count+1
end
expect('iron dagger','weapon',0,80,'iron')
expect('iron claymore','weapon',2,80,'iron')
expect('steel longsword','weapon',1,120,'steel')
expect('steel crossbow','weapon',10,120,'steel')
expect('silver shortsword','weapon',0,140,'silver')
expect('wooden staff','weapon',5,40,'wood')
expect('glass staff','staff',5,300,'glass')
expect('daedric staff','staff',5,600,'daedric')
expect('t_nor_stalhrimstaff_01','staff',5,800,'stalhrim')
expect('false_sunder','weapon',4,220,'dwemer')
expect('sunder_fake','weapon',4,220,'dwemer')
expect('steel_cuirass','armor',1,120,'steel')
expect('steel_pauldron_left','armor',2,120,'steel')
expect('steel_towershield','armor',8,120,'steel')
expect('glass_helm','armor',0,300,'glass')
expect('indoril shield','armor',8,340,'indoril')
expect('indoril cuirass','armor',1,340,'indoril')
expect('indoril_mh_guard_cuirass','armor',1,80,'chitin')
expect('helsethguard_cuirass','armor',1,340,'adamantium')
expect('darkbrotherhood cuirass','armor',1,60,'leather')
expect('nordic_iron_cuirass','armor',1,100,'nordicIron')
expect('nordic_ringmail_cuirass','armor',1,80,'iron')
expect('trollbone_cuirass','armor',1,160,'trollbone')
expect('bm_nordicmail_cuirass','armor',1,240,'nordicmail')
expect('bm_wolf_cuirass_snow','armor',1,140,'snowwolf')
expect('bm_bear_cuirass_snow','armor',1,160,'snowbear')
expect('ebony_shield','armor',8,380,'ebony')
expect('daedric_towershield','armor',8,600,'daedric')
expect('bm_ice_cuirass','armor',1,800,'stalhrim')
expect('blessed_shield','armor',8,120,'steel')
expect('boots of blinding speed_x','armor',5,60,'netch')
-- Comparable endgame Light/Medium/Heavy families retain their ordering;
-- Stalhrim remains the strongest capacity, regardless of physical armor class.
local materials=cfg.itemCapacity.materials
assert(materials.glass<materials.adamantium and materials.adamantium==materials.indoril
    and materials.indoril<materials.ebony and materials.ebony<materials.daedric
    and materials.daedric<materials.stalhrim,'approved endgame family order')
-- A winning record's supported subtype never introduces a slot multiplier.
-- These exact source identities also support replacers that change subtype.
for _,row in ipairs({
    {'glass_helm','armor',300,'glass'},
    {'helsethguard_cuirass','armor',340,'adamantium'},
    {'indoril cuirass','armor',340,'indoril'},
    {'ebony_shield','armor',380,'ebony'},
    {'daedric_cuirass','armor',600,'daedric'},
    {'bm_ice_cuirass','armor',800,'stalhrim'},
    {'glass dagger','weapon',300,'glass'},
    {'adamantium_shortsword','weapon',340,'adamantium'},
    {'ebony shortsword','weapon',380,'ebony'},
    {'daedric dagger','weapon',600,'daedric'},
    {'bm ice dagger','weapon',800,'stalhrim'},
})do
    for subtype=0,10 do expect(row[1],row[2],subtype,row[3],row[4])end
end
for _,row in ipairs({
    {'common_belt_01',3,60},{'expensive_shoes_01',1,120},
    {'extravagant_glove_left_01',6,180},{'exquisite_shoes_01',1,240},
    {'common_robe_01',4,100},{'expensive_robe_01',4,180},
    {'extravagant_robe_01',4,260},{'exquisite_robe_01',4,340},
    {'common_ring_01',8,80},{'expensive_amulet_01',9,140},
    {'extravagant_ring_01',8,220},{'exquisite_amulet_01',9,300},
    {'ring_vampiric_unique',8,300},{'ring_vampiric_unique_x',8,300},
    {'shoes of st. rilms',1,120},{'teeth',9,80},
    {'bm_nordic01_robe_whitewalk',4,100},
})do expect(row[1],'clothing',row[2],row[3])end
for _,row in ipairs({
    {'steel dart','weapon',11},{'iron arrow','weapon',12},{'iron bolt','weapon',13},
    {'bound_cuirass','armor',1},{'bound_longbow','weapon',9},
    {'werewolfrobe','clothing',4},{'bm nord leg','weapon',3},
    {'common_shirt_01','clothing',2},{'common_pants_01','clothing',0},
    {'common_skirt_01','clothing',7},{'ab_w_ashlglassdagger','weapon',0},
})do
    local value,meta=capacity.resolve(row[1],row[2],{type=row[3]})
    assert(value==nil and meta.excluded==true,row[1]..' must remain untouched')
    count=count+1
end
local value,meta=capacity.resolve('unreviewed-native-item','clothing',{type=8})
assert(value==nil and meta.excluded~=true and meta.reason=='unclassified-clothing')
local total,model,special=0,0,0
for id,row in pairs(capacity.clothing)do
    total=total+1
    if row.source=='native-model-base' then
        model=model+1
        assert(row.baseId~='' and capacity.clothing[row.baseId].quality==row.quality,id)
    else
        special=special+1
        assert(row.source=='reviewed-special-quality' and row.baseId=='',id)
    end
end
assert(total==477 and model==441 and special==36)
-- Values are read from the central table, never duplicated in ID metadata.
local saved=cfg.itemCapacity.materials.glass
cfg.itemCapacity.materials.glass=saved+1
expect('glass_helm','armor',0,saved+1,'glass')
cfg.itemCapacity.materials.glass=saved
local materialByStaff={['wooden staff']='wood',['steel staff']='steel',
    ['silver staff']='silver',['dreugh staff']='dreugh',['glass staff']='glass',
    ['ebony staff']='ebony',['t_nor_stalhrimstaff_01']='stalhrim',['daedric staff']='daedric'}
local staffs=0
for id,row in pairs(cfg.staffs.bases)do
    assert(row.capacity==cfg.itemCapacity.materials[assert(materialByStaff[id])],id)
    staffs=staffs+1
end
assert(staffs==8 and cfg.staffs.bases['wooden staff'].requiresSmithingRecipe==false)
assert(cfg.staffs.ranks.novice.minimumCapacity==20 and cfg.staffs.ranks.master.minimumCapacity==240)
assert(cfg.staffs.ranks.master.minimumSoulPower==300)
print('PASS: '..count..' exact material/quality/part/scope cases; 477 clothing assignments; 8 shared staff capacities; original staff gates')
