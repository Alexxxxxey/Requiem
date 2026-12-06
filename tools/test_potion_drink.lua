-- Simulate native consumption, animation clocks and current-version save/load.
local function stub(name,value) package.loaded[name]=value end
local now,sent=0,{}
local self={object={},controls={use=0}, ATTACK_TYPE={NoAttack=0}, cell='room'}
local weapon={isValid=function() return true end}
local mode,stance,right,left,external,stowing=1,0,nil,nil,false,false
local group,clock,visible,model,starts=nil,0,nil,nil,0
local denied={}
local ended
local drinkSoundsStopped=0
-- Retail ALCH paths, including shared bottles and the Bloodmoon stein.
local beverageRecords={
    potion_comberry_wine_01='comberry_wine', potion_local_brew_01='local_brew',
    potion_comberry_brandy_01='comberry_brandy', potion_cyro_whiskey_01='cyro_whiskey',
    potion_cyro_brandy_01='cyro_brandy', potion_local_liquor_01='local_liquor',
    p_vintagecomberrybrandy1='comberry_brandy', potion_ancient_brandy='cyro_whiskey',
}
local records=setmetatable({},{__index=function(_,id)
    if beverageRecords[id] then return {model='Meshes\\N\\Potion_'..beverageRecords[id]..'_01.NIF'} end
    if id=='potion_nord_mead' then return {model='m/BeerBarrel.NIF'} end
    if id=='potion_t_bug_musk_01' then return {model='n/potion_t_bug_musk_01.nif'} end
    return {model=id=='ordinary' and 'M\\misc_potion_quality_01.nif' or 'custom.nif',
        poison=id=='poison'}
end})
local foodRecords={
    ingred_bread_01_uni3={model='Meshes\\N\\Ingred_Bread_01.NIF'},
    rq_food_rat_meat_cooked={model='n/ingred_rat_meat_01.nif'},
    ab_ingfood_saltriceporridge={model='ab/test_porridge.nif'},
    ingred_scrib_jelly_01={model='n/ingred_scrib_jelly_01.nif'},
    food_kwama_egg_02={model='f/food_kwama_egg_02.nif'},
    ingred_ash_yam_01={model='n/ingred_ash_yam_01.nif'},
}
-- Use a tiny known source to exercise the exact-match and replacer paths.
local grips=require('scripts.Requiem.consumable_grips')
local quality=grips['m/misc_potion_quality_01.nif']
quality.size,quality.checksum=3,38600999 -- Adler-32 of "abc"
local reads=0
stub('openmw.vfs',{open=function(path)
    reads=reads+1
    return {seek=function()return 3 end,close=function()end,
        read=function()return path=='meshes/m/misc_potion_quality_01.nif' and 'abc' or 'xyz' end}
end})
local actor={STANCE={Nothing=0,Weapon=1},EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2},
    getStance=function()return stance end,setStance=function(_,s)stance=s end,
    getEquipment=function(_,s)if s==1 then return right else return left end end,
    isDead=function()return false end,canMove=function()return true end}
stub('openmw.self',self)
stub('openmw.core',{getSimulationTime=function()return now end,
    sendGlobalEvent=function(name,data)
        assert(name=='UseItem' and data.actor==self.object)
        sent[#sent+1]=data.object
    end,sound={stopSound3d=function(id,target)
    assert(id=='drink' and target==self);drinkSoundsStopped=drinkSoundsStopped+1
end}})
stub('openmw.types',{Actor=actor,Weapon={objectIsInstance=function(i)return i==weapon end},
    Ingredient={records=foodRecords,objectIsInstance=function(i)return i.ingredient end},
    Potion={objectIsInstance=function(i)return i.potion end, records=records}})
stub('openmw.camera',{MODE={FirstPerson=1},getMode=function()return mode end})
stub('openmw.animation',{BONE_GROUP={RightArm=3,LeftArm=2},BLEND_MASK={RightArm=8,LeftArm=4},PRIORITY={Block=8},
    hasAnimation=function()return true end,hasGroup=function()return true end,hasBone=function()return true end,
    getTextKeyTime=function(_,key)
        local values={start=0,stop=2.2,bottle=.16,show=.16,stow=2.04,taste=.98}
        return assert(values[key:match(': (.+)$')])+(key:find('left') and 3 or 0)
    end,
    isPlaying=function(_,g)return g==group end,getActiveGroup=function()return group end,
    cancel=function()group=nil end,getCurrentTime=function()return clock end,
    addVfx=function(_,m,opts)assert(not visible);visible=opts.boneName;model=m end,
    removeVfx=function()visible=nil end})
local interfaces={RequiemPotionNormalization={isPendingItem=function(i)return i.pending end},
    AnimationController={addAnimationEndedHandler=function(handler)ended=handler end,
        playBlendedAnimation=function(g)group=g;starts=starts+1 end},
    RequiemBoundWeapons={isBoundWeapon=function()return denied.bound end}}
stub('openmw.interfaces',interfaces)
stub('scripts.Requiem.weapon_poison_rules',{bottle=function(r)return r.poison end})
stub('scripts.Requiem.security_tool_holster',{begin=function()stance=0;stowing=true;return {group='weapononehand'} end,
    beginToolStow=function()stance=0;return {group='pickprobe',tool=true,owned=true} end,
    release=function(state)assert(state.group=='pickprobe');denied.toolReleased=true end,
    waiting=function()return stowing end})
local owner=dofile('scripts/Requiem/potion_drink_player.lua')
local h=owner.engineHandlers
local request=owner.interface.requestUse
local function use(id,extra)
    local item=extra or {};item.potion=true;item.recordId=id;h.onConsume(item)
end
for _,id in ipairs({'potion_skooma_01','poison'}) do use(id);h.onUpdate() end
use('ordinary',{pending=true});h.onUpdate();h.onConsume({potion=false});h.onUpdate()
assert(starts==0)
use('ordinary'); assert(not group); h.onUpdate();assert(group=='rqdrinkright')
clock=.05;h.onUpdate();assert(not visible)
clock=1.2;h.onUpdate();assert(visible==quality.bone..'R' and model==quality.open and reads==1)
clock=2.06;h.onUpdate();assert(not visible)
group=nil;h.onUpdate();assert(starts==1)
interfaces.PotionAnim={isAnimating=function()return external end};external=true
use('ordinary');h.onUpdate();assert(starts==1);external=false
-- With a sword in the right hand, use the left hand and preserve the stance.
package.loaded['openmw.types'].Weapon.TYPE={};package.loaded['openmw.types'].Weapon.record=function()return {type=1} end
right=weapon;stance=1
use('unique');h.onUpdate();assert(group=='rqdrinkleft' and stance==1)
clock=4;h.onUpdate();assert(visible=='RqDrinkL' and model=='meshes/custom.nif')
mode=2;h.onUpdate();assert(not visible and not group)
-- Stow only when both hands are occupied. Remember the exact weapon across load.
left={};use('ordinary');h.onUpdate();assert(stowing and not group and stance==0)
h.onUpdate();assert(not group);ended('weapononehand',{stopKey='unequip stop',completion=1});h.onUpdate();assert(group=='rqdrinkright')
local saved=h.onSave();assert(saved.weapon==weapon)
h.onLoad(saved);h.onUpdate();assert(not group and not visible and stance==1)
denied.bound=true;use('ordinary');h.onUpdate();assert(not group and stance==1)
denied.bound=false;use('ordinary');h.onUpdate();stowing=false;h.onUpdate();right=nil;h.onUpdate()
assert(not group and stance==0) -- do not draw a new weapon after a slot change
-- A readied pick and torch relinquish only the temporary inspection clip on load.
local pick={isValid=weapon.isValid}
right=pick;stance=1;use('ordinary');h.onUpdate();saved=h.onSave()
assert(saved.toolStow and saved.weapon==pick);h.onLoad(saved);h.onUpdate()
assert(denied.toolReleased and stance==1);right=nil;stance=0
-- Inventory and Favorites share this synchronous entry point. Before a receipt,
-- at the lip, after the prop disappears and across pause no second use dispatches.
local potion={recordId='ordinary',potion=true}
local bread={recordId='ingred_bread_01_uni3',ingredient=true}
local salt={recordId='ingred_ash_salts_01',ingredient=true}
foodRecords[salt.recordId]={model='n/ingred_ash_salts_01.nif'}
now=10;left=nil
assert(request(potion) and #sent==1 and not request(bread) and not request(potion))
for _=1,10 do h.onUpdate(0) end
assert(not request(salt) and #sent==1)
h.onConsume(potion);assert(not request(bread))
h.onUpdate(.02);clock=2.06;h.onUpdate(.02)
assert(not visible and not request(bread) and not request({recordId='potion_skooma_01',potion=true}))
assert(request({recordId='poison',potion=true})==nil)
now=12.2;ended(group,{stopKey='stop',completion=1});group=nil;h.onUpdate(.02)
assert(request(salt) and #sent==2)
owner.eventHandlers.RequiemAlchemyIngredientTasted({recordId=salt.recordId,slot=1})
h.onUpdate(.02);clock=1;h.onUpdate(.02)
assert(group=='rqtasteright' and model=='meshes/n/ingred_ash_salts_01.nif' and not request(bread))
-- Canceling by attacking or reloading cannot bypass the rest of the gesture.
now=12.7;self.controls.use=1;h.onUpdate(.02);self.controls.use=0
assert(not group and not request(bread))
local recovery=h.onSave();now=100;h.onLoad(recovery);h.onUpdate(.02)
assert(not request(potion));now=102
assert(request(bread) and #sent==3)
-- A downstream veto leaves no receipt, and the next fresh input can retry.
for _=1,5 do h.onUpdate(.01) end
assert(request(bread) and #sent==4)
h.onConsume(bread);h.onUpdate(.01);assert(group=='rqeatright')
now=105;group=nil;h.onUpdate(.01)
local function portion(id,kind,family,key)
    h.onConsume({recordId=id,[kind]=true})
    h.onUpdate()
    assert(group==family..'right',id..' started '..tostring(group))
    clock=1;h.onUpdate()
    local grip=grips[key]
    assert(visible==(grip and grip.bone or 'RqDrink')..'R' and model=='meshes/'..key,id)
    group=nil;h.onUpdate();assert(not visible)
end
portion('ingred_bread_01_uni3','ingredient','rqeat','n/ingred_bread_01.nif')
portion('rq_food_rat_meat_cooked','ingredient','rqeat','n/ingred_rat_meat_01.nif')
portion('ab_ingfood_saltriceporridge','ingredient','rqeat','ab/test_porridge.nif')
portion('ingred_scrib_jelly_01','ingredient','rqeat','n/ingred_scrib_jelly_01.nif')
portion('food_kwama_egg_02','ingredient','rqeat','f/food_kwama_egg_02.nif')
portion('ingred_ash_yam_01','ingredient','rqeat','n/ingred_ash_yam_01.nif')
foodRecords.ingred_bread_01_uni3.model='custom/loaf.nif'
portion('ingred_bread_01_uni3','ingredient','rqeat','custom/loaf.nif')
for id in pairs(require('scripts.Requiem.balance_config').alcohol.drinks) do
    local bottle=beverageRecords[id]
    portion(id,'potion',bottle and 'rqbeverage' or 'rqtankard',bottle and 'n/potion_'..bottle..'_01.nif' or 'm/beerbarrel.nif')
end
local perfume=grips['n/potion_t_bug_musk_01.nif']
perfume.size,perfume.checksum=quality.size,quality.checksum
portion('potion_t_bug_musk_01','potion','rqperfume','n/potion_t_bug_musk_01.nif')
assert(drinkSoundsStopped==1)
local previous=starts
h.onConsume({recordId='ingred_diamond_01',ingredient=true});h.onUpdate()
assert(starts==previous)
print('PASS potion, food, drink and fragrance presentation, interruption, save/load and compatibility')
