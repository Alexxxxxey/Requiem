-- Execute the existing GLOBAL factory without the optional TD templates.
-- Native item creation and Bound metadata remain the ordinary owners.
local report=print
local f=dofile('tools/test_bound_weapon_item_records.lua')
local Weapon=f.Weapon
local probe=f.create('requiem_bound_dagger',false,false)
local actor=assert(probe.parentContainer)
local reply
function actor:sendEvent(name,data)
    assert(name=='RequiemBoundWeaponCreated');reply=data
end
local function template(id,kind,model)
    return f.record({id=id,name=id,type=kind,enchant='',speed=1,reach=1,
        model=model,icon=model..'.dds',weight=10,value=100})
end
local crossbowId,boltId='t_dae_regular_crossbow_01','t_dae_regular_bolt_01'
Weapon.records['steel crossbow']=template('steel crossbow',Weapon.TYPE.MarksmanCrossbow,'native/steel-crossbow.nif')
Weapon.records['steel bolt']=template('steel bolt',Weapon.TYPE.Bolt,'native/steel-bolt.nif')
local function create()
    reply=nil
    f.owner().eventHandlers.RequiemBoundWeaponCreate({actor=actor,token='ranged-fallback',
        itemId='requiem_bound_heavy_crossbow',ammoId='requiem_bound_bolt',ammoCount=1,
        spellId='requiem_conj_bound_crossbow',mysticMaelstrom=false})
    assert(reply and reply.ok,reply and reply.reason or 'missing creation reply')
    assert(reply.ammo,'fallback crossbow did not receive its bound bolt')
    return Weapon.record(reply.item),Weapon.record(reply.ammo)
end
Weapon.records[crossbowId],Weapon.records[boltId]=nil,nil
f.owner().engineHandlers.onNewGame()
local weapon,ammo=create()
assert(weapon.type==Weapon.TYPE.MarksmanCrossbow and ammo.type==Weapon.TYPE.Bolt)
assert(weapon.model=='native/steel-crossbow.nif' and ammo.model=='native/steel-bolt.nif')
assert(weapon.speed==1 and ammo.speed==1,'fallback changed native speed')
local state=require('scripts.Requiem.bound_equipment').weaponState(reply.item)
assert(state and state.rangedClass=='heavy','fallback inherited Light steel class instead of Bound Heavy')

-- When available, TD remains the existing preferred template.
Weapon.records[crossbowId]=template(crossbowId,Weapon.TYPE.MarksmanCrossbow,'native/td-crossbow.nif')
Weapon.records[boltId]=template(boltId,Weapon.TYPE.Bolt,'native/td-bolt.nif')
f.owner().engineHandlers.onNewGame()
weapon,ammo=create()
assert(weapon.model=='native/td-crossbow.nif' and ammo.model=='native/td-bolt.nif')

-- No template at all remains a reported failure, without inventing a weapon.
Weapon.records[crossbowId],Weapon.records['steel crossbow']=nil,nil
f.owner().engineHandlers.onNewGame();reply=nil
f.owner().eventHandlers.RequiemBoundWeaponCreate({actor=actor,token='missing-native-template',
    itemId='requiem_bound_heavy_crossbow'})
assert(reply and reply.ok==false and reply.reason:find('missing%-template:'))
report('PASS Bound crossbow/bolt: canonical native fallback without TD, preferred TD unchanged, Heavy identity/native speed and explicit missing-template failure')
