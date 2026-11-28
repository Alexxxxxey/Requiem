-- Actual equipped-policy owner + identity caches + common resolved Magic hit.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.creatures.humanoidEquipment)
assert(cfg.enabled and cfg.curse.healthPerSecond==50 and cfg.curse.intervalSeconds==0.1)
local sections={
    RequiemWeaponPoisonCache={origins={['generated:poison']='generated:temper'}},
    RequiemSmithingUpgradeCache={variants={['generated:temper']={originalRecordId='generated:enchanted'}}},
    RequiemDaedraEquipmentOrigins={origins={['generated:enchanted']='rq_cursed_daedric_longsword'}},
}
package.loaded['openmw.storage']={globalSection=function(name)
    return {getCopy=function(_,key)return (sections[name] or {})[key] end,
        get=function(_,key)return (sections[name] or {})[key] end}
end}
local equipment,health,paused,hits,unequips={},{current=1000},false,{},0
local player={id='player',sendEvent=function()error('curse must not send actor events')end}
local weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,AxeOneHand=2,BluntOneHand=3,LongBladeTwoHand=4}}
weapon.objectIsInstance=function(item)return item.kind=='weapon'end
weapon.record=function(item)return {type=item.weaponType or 1}end
local armor={objectIsInstance=function(item)return item.kind=='armor'end}
local actor={EQUIPMENT_SLOT={CarriedRight='right',CarriedLeft='left',Robe='robe',
    Cuirass='cuirass',LeftPauldron='leftPauldron',RightPauldron='rightPauldron',Greaves='greaves'},
    getEquipment=function()return equipment end,
    setEquipment=function(_,value)equipment=value;unequips=unequips+1 end,
    stats={dynamic={health=function()return health end}},
    activeEffects=function()error('intrinsic curse must not read resistance/absorption')end}
local combat={ATTACK_SOURCE_TYPES={Magic='Magic'},onHit=function(attack)
    assert(attack.attacker==nil and attack.hitPos==nil,'curse acquired attribution/blood')
    assert(attack.sourceType=='Magic' and attack.requiemResolvedElemental and attack.successful)
    assert(attack.damage.fatigue==0 and attack.damage.magicka==0)
    hits[#hits+1]=attack
    health.current=math.max(0,health.current-attack.damage.health)
end}
package.loaded['openmw.types']={Actor=actor,Armor=armor,Weapon=weapon,
    Player={objectIsInstance=function(value)return value==player end},
    Clothing={TYPE={Robe=4},objectIsInstance=function(value)return value and value.kind=='clothing'end,
        record=function(value)return {type=value.clothingType}end}}
package.loaded['openmw.self']=player
package.loaded['openmw.interfaces']={Combat=combat}
package.loaded['openmw.ui']={showMessage=function()end}
package.loaded['openmw.core']={isWorldPaused=function()return paused end,
    l10n=function()return function(key)return key end end,
    sendGlobalEvent=function()error('curse must not request Ward/hostility/XP')end,
    sound={isSoundPlaying=function()return false end,stopSound3d=function()end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local rules=require('scripts.Requiem.daedra_equipment_rules')
local owner=dofile('scripts/Requiem/equipment_compatibility.lua')
local update=owner.engineHandlers.onUpdate
local function near(a,b)assert(math.abs(a-b)<0.000001,tostring(a)..' ~= '..tostring(b))end
local sword={id='sword',recordId='rq_cursed_daedric_longsword',kind='weapon'}
local shield={id='shield',recordId='rq_cursed_daedric_shield',kind='armor'}
local ordinary={id='ordinary',recordId='daedric longsword',kind='weapon'}
local twohand={id='twohand',recordId='daedric claymore',kind='weapon',weaponType=4}
equipment.right=ordinary;update(1);assert(#hits==0,'inventory presence caused curse')
equipment.right=sword;update(0.04);assert(#hits==0);update(0.06)
near(health.current,995);assert(#hits==1)
equipment.left=shield;update(0.1);near(health.current,990)
assert(#hits==2,'weapon+shield stacked the curse')
equipment.right=ordinary;update(0.1);near(health.current,985)
equipment={};update(0.1);near(health.current,985)

-- Unequipping discards the unfinished equipped exposure; no delayed payload.
equipment.right=sword;update(0.06);equipment={};update(1)
equipment.right=sword;update(0.04);near(health.current,985);update(0.06);near(health.current,980)
paused=true;update(20);near(health.current,980)
paused=false;update(0.1);near(health.current,975)

-- Only the fractional current-save timer is restored; there is no equip burst.
update(0.05)
local saved=owner.engineHandlers.onSave();near(saved.curseElapsed,0.05)
owner.engineHandlers.onLoad(saved);near(health.current,975)
update(0.05);near(health.current,970)
owner.engineHandlers.onLoad(saved);equipment={};update(1)
near(owner.engineHandlers.onSave().curseElapsed,0)

-- Compatibility reconciles first: an automatically removed cursed shield is
-- no longer equipped when the curse owner checks it. Observe the shield first,
-- then select the two-handed weapon so it wins the replacement.
equipment={left=shield};update(0)
equipment.right=twohand;update(0.1)
assert(equipment.left==nil and unequips==1);near(health.current,970)
local compat=balance.combat.equipmentCompatibility
local shieldPolicy=compat.shieldReplacesTwoHandedWeapon
compat.shieldReplacesTwoHandedWeapon=false
equipment={right=ordinary,left=shield};update(0.1);near(health.current,965)
compat.shieldReplacesTwoHandedWeapon=shieldPolicy

-- Poison -> temper -> enchant provenance cannot replace the intrinsic base.
local transformed={id='transformed',recordId='generated:poison',kind='weapon'}
assert(rules.isCursed(transformed) and rules.originalId(transformed)=='daedric longsword')
equipment={right=transformed};update(0.37);near(health.current,946.5)
near(hits[#hits].damage.health,18.5)
local before=#hits
cfg.enabled=false;update(1);assert(#hits==before);cfg.enabled=true
cfg.curse.healthPerSecond=0;update(1);assert(#hits==before);cfg.curse.healthPerSecond=50
health.current=2;update(0.1)
near(health.current,0);assert(#hits==before+1 and hits[#hits].attacker==nil)
update(1);assert(#hits==before+1,'dead player received further hits')

-- Negative generated results must not copy provenance tables every frame.
-- Only current per-slot record IDs are cached; replacements and load refresh.
local originalIsCursed,identityCalls=rules.isCursed,0
rules.isCursed=function(value)
    identityCalls=identityCalls+1
    return originalIsCursed(value)
end
health.current=1000
owner.engineHandlers.onLoad(nil)
local generatedOrdinary={id='generated-object',recordId='generated:ordinary',kind='weapon'}
equipment={right=generatedOrdinary};update(0.01)
for _=1,20 do update(0.01) end
assert(identityCalls==1,'same equipped generated ID repeated identity/cache reads')
near(health.current,1000)
equipment.right={id='different-object',recordId='generated:ordinary',kind='weapon'}
update(0.01);assert(identityCalls==1,'immutable record identity depended on object ID')
equipment.right.recordId='generated:poison';update(0.1)
assert(identityCalls==2,'changed record ID was not re-evaluated');near(health.current,995)
equipment.left=shield;update(0.1);assert(identityCalls==3)
update(0.1);assert(identityCalls==3,'left/right cache did not retain both current results')
saved=owner.engineHandlers.onSave();owner.engineHandlers.onLoad(saved)
update(0.01);assert(identityCalls==5,'current load did not clear both identity results')
equipment.right=ordinary;update(0)
equipment.right=transformed;update(0)
assert(identityCalls==7,'old IDs retained an unbounded cache instead of current slots')
equipment={};update(0)
equipment.right=generatedOrdinary;update(0)
assert(identityCalls==8,'unequip did not discard the current slot identity')
rules.isCursed=originalIsCursed
report('PASS: actual equipped curse 50HP/s, one weapon/shield effect, pause/unequip/death, current-save timer, transformation identity and bounded current-slot provenance reads use resolved unattributed Magic')
