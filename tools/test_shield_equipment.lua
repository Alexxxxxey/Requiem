local p = {controls={},cell='room',object={}}
local pins, magicPins, eq, playing, effects, inventory = {}, {}, {}, {}, {}, {}
local third, stance = true, 1
local combinedBusy, torso, backStarts = false, nil, 0
local function kind(name)
    return {objectIsInstance=function(i) return i.type==name end, record=function(i) return i.record end}
end
local weapon, armor = kind('weapon'),kind('armor')
weapon.TYPE = {ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,BluntTwoClose=4,
    BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11}
armor.TYPE={Shield=8}
local actor={STANCE={Weapon=1,Nothing=0},EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2},
    inventory=function() return {getAll=function(_,t)return inventory[t] end} end,
    getEquipment=function(_,s)return eq[s]end,getStance=function()return stance end,
    canMove=function()return true end,isOnGround=function()return true end,
    isDead=function()return false end,isSwimming=function()return false end}
local function item(t,n,id,wt)
    local result={id=id,recordId=n,count=1,type=t==weapon and 'weapon' or 'armor',parentContainer=p.object,
        record={model='meshes/'..n..'.nif',type=wt},isValid=function()return true end}
    inventory[t]=inventory[t] or {};table.insert(inventory[t],result);return result
end
local sword=item(weapon,'sword','1',1)
local second=item(weapon,'other sword','2',1)
local mace=item(weapon,'mace','3',3)
local shield=item(armor,'shield','4',8)
local other=item(armor,'other shield','5',8)
local I={AnimationController={playBlendedAnimation=function(group,opts)
    if group=='rqshieldbackrest' then
        assert(opts.blendMask==2 and opts.autoDisable==false);backStarts=backStarts+1
    else assert(opts.blendMask==4 and not opts.forceLoop) end
    playing[group]=opts end},
    RequiemInventoryWindow={getPinned=function()return pins end},
    RequiemMagicWindow={getPinned=function()return {magicItems=magicPins} end},
    RequiemMovement={isWeaponTransferActive=function()return combinedBusy end,isDodging=function()return false end}}
package.loaded['openmw.animation']={BONE_GROUP={Torso=2},BLEND_MASK={LeftArm=4,Torso=2},PRIORITY={Block=8,Movement=1},
    getActiveGroup=function()return torso end,isPlaying=function(_,g)return playing[g]~=nil end,
    cancel=function(_,g)playing[g]=nil end,hasGroup=function()return true end,hasAnimation=function()return true end,
    hasBone=function()return true end,getCurrentTime=function()return .4 end,
    getTextKeyTime=function(_,key)return key:match('start$') and 0 or 1 end,
    addVfx=function(_,model,o) assert(not effects[o.vfxId],'duplicate '..o.vfxId);effects[o.vfxId]={model,o.boneName} end,
    removeVfx=function(_,id)effects[id]=nil end}
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function()return third and 2 or 1 end}
package.loaded['openmw.vfs']={fileExists=function(path)return path=='meshes/sword_sh.nif' end}
package.loaded['openmw.self']=p
package.loaded['openmw.types']={Actor=actor,Weapon=weapon,Armor=armor}
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.equipment_stats']={getWeaponStats=function()return {handlingProfile='mace1H'} end}
package.loaded['scripts.Requiem.weapon_specializations']={forWeaponType=function()return {skill='onehanded'} end}
local owner=require('scripts.Requiem.shield_equipment_player')
local function update()owner.engineHandlers.onUpdate(.5)end
local function favorite(f)return effects['RequiemFavorite_'..f]end
pins={['1']=true,['2']=true,['4']=true};magicPins={['3']=true}
update()
assert(favorite('sword')[1]=='meshes/sword_sh.nif' and favorite('mace')[2]=='RqFavoriteMace' and favorite('shield')[2]=='RqFavoriteShield')
update()
eq[1]=second;update();assert(not favorite('sword'))
playing.rqshieldmountrest={blendMask=6}
eq[2]=shield;update();assert(playing.rqshieldonlytake and not favorite('shield'))
assert(playing.rqshieldmountrest.blendMask==6,'shield take cancelled combined socket recovery')
eq[2]=nil;update()
assert(playing.rqshieldonlystow.startPoint==.6 and effects.RequiemRemovedShield[1]==shield.record.model)
playing.rqshieldonlystow=nil;update();assert(favorite('shield') and not effects.RequiemRemovedShield)
p.controls.sneak=true;eq[2]=shield;update();assert(playing.rqshieldonlytakekneel)
playing.rqshieldonlytakekneel=nil;update()
eq[2]=other;update();assert(playing.rqshieldonlyswapkneel and effects.RequiemRemovedShield[1]==shield.record.model)
playing.rqshieldonlyswapkneel=nil;update();assert(playing.rqshieldonlytakekneel and not effects.RequiemRemovedShield)
third=false;update();assert(not owner.interface.isTransferring() and next(effects)==nil)
third=true;update();assert(favorite('mace') and not favorite('shield'))
eq[2],eq[1],stance=nil,nil,0;update();assert(not owner.interface.isTransferring() and favorite('shield') and favorite('sword'))
pins['1']=nil;update();assert(favorite('sword')[1]==second.record.model)
second.count=0;update();assert(not favorite('sword'))
owner.engineHandlers.onLoad();update();assert(favorite('shield') and favorite('mace'))
pins={};magicPins={};update();assert(next(effects)==nil)
-- Leave combat with a live removed-shield effect. The real shield returns
-- while the combined transfer still owns the mount.
stance=1;eq[2]=shield;update()
eq[2]=nil;update();assert(effects.RequiemRemovedShield)
combinedBusy=true;stance=0;eq[2]=shield;update()
assert(not effects.RequiemRemovedShield and not owner.interface.isTransferring())
assert(backStarts==0 and playing.rqshieldmountrest.blendMask==6)
combinedBusy=false;torso='hit1';update();update()
assert(backStarts==1 and playing.rqshieldbackrest)
torso='rqshieldbackrest';update();update()
assert(backStarts==1 and not playing.rqshieldbackrest)
owner.engineHandlers.onLoad();update()
assert(backStarts==2 and playing.rqshieldbackrest,'loaded idle did not restore back mount')
third=false;update();assert(not playing.rqshieldbackrest)
third=true;update();assert(backStarts==3)
eq[2]=nil;update();assert(not playing.rqshieldbackrest)
print('PASS independent favorites, native equipped precedence, standalone shield take/stow/swap, reversal, reload and POV')
