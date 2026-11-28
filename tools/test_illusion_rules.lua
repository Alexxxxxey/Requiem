-- Actual Illusion/common cost rules and NPC cast controller; mocked engine APIs.
-- Does not establish rendered/native animation gameplay status.
local report = print
local balance = require('scripts.Requiem.balance_config')
local id = 'requiem_illusion_night_eye'
local muffleId = 'requiem_illusion_muffle'
local actor = {id='illusion-test-npc', recordId='test', controls={},
    ATTACK_TYPE={NoAttack=0}, position={x=0,y=0,z=0}, isValid=function()return true end}
actor.object = actor
local skill = {base=25, modified=250}
local intelligence = {base=30, modified=30}
local magicka = {base=100, modifier=0, current=100}
local health = {current=100}
local equipment, owned = {}, {}
local matchingMastery = false
local armorTrained, battleMage, reduction, racialReduction, alcohol = false, false, 0, 0, 1
local paused, dead, native, nativeMuffle, xp, nativeAdds = false, false, 37, 65, 0, 0
local activeSerial = 0
local active = setmetatable({[0]={id='external-night-eye',activeSpellId=0},
    [-1]={id='external-racial-muffle',activeSpellId=-1},
    [-2]={id='external-boots-muffle',activeSpellId=-2}}, {__index={
    add=function(t,data)
        assert((data.id == id or data.id == muffleId) and data.effects[1] == 0 and #data.effects == 1)
        nativeAdds = nativeAdds + 1
        activeSerial = activeSerial + 1
        t[activeSerial] = {id=data.id,activeSpellId=activeSerial}
    end,
    remove=function(t,key)t[key]=nil end,
}})
local I = {RequiemActorPerks={
    isActive=function(key)return owned[key] == true end,
    hasMagicMastery=function(school,rank)
        assert(school=='illusion' and rank=='novice', 'matching school/rank must be requested')
        return matchingMastery
    end,
    getArmorCastingPenaltyMultipliers=function()
        return armorTrained and 0 or 1, armorTrained and 0 or 1
    end,
    getBattleMageSpellCostMultiplier=function(bodyCount)
        local qualified=battleMage and bodyCount >= 7
        return qualified and .85 or 1, qualified, 7, battleMage, 8
    end,
}, RequiemAlcohol={getState=function()return {spellCostMultiplier=alcohol}end},
RequiemLeveling={addSkillUseXp=function(school,amount,source)
    assert(school=='illusion' and source=='maintained-illusion')
    xp = xp + amount
end}}
local Actor = {EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,
    LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},
    STANCE={Spell=2},
    stats={attributes={intelligence=function()return intelligence end},
        dynamic={magicka=function()return magicka end,health=function()return health end}},
    getEquipment=function()return equipment end,
    activeSpells=function()return active end,
    activeEffects=function()return {modify=function(_,delta,effect)
        assert(delta==math.floor(delta))
        if effect=='nighteye' then native=native+delta
        else assert(effect=='requiem_muffle');nativeMuffle=nativeMuffle+delta end
    end}end,
    isDead=function()return dead end,
    setStance=function()end}
local core = {magic={spells={records={[id]={id=id,name='Night Eye',cost=0},
    [muffleId]={id=muffleId,name='Muffle',cost=0}}}},
    isWorldPaused=function()return paused end}
package.loaded['openmw.core'] = core
package.loaded['openmw.types'] = {Actor=Actor, Armor={objectIsInstance=function(o)return o.armor==true end},
    NPC={stats={skills={illusion=function(target)assert(target==actor);return skill end}}}}
package.loaded['openmw.self'] = actor
package.loaded['openmw.interfaces'] = I
package.loaded['scripts.Requiem.armor_weight'] = {
    getItemBreakdown=function(_,item)return {effectiveWeight=item.weight,skillId=item.skill}end,
    getArmorSkillId=function(item)return item.skill end}
package.loaded['scripts.Requiem.pure_bonuses'] = {
    get=function()return {armorSpellPenaltyReductionPercent=racialReduction}end,
    effectMagnitude=function(_,key)
        assert(key=='spellCostReduction' or key=='spellCostReductionIllusion')
        return key=='spellCostReduction' and reduction or 0
    end}
package.loaded['scripts.Requiem.debug_log'] = {enabled=function()return false end,print=function()end}
local costs = require('scripts.Requiem.magic_cost_rules')
local derived = require('scripts.Requiem.derived_attributes')
local rules = require('scripts.Requiem.illusion_rules')
local function near(a,b)
    assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))
end
local vision = balance.illusion.spells[id].requiredEmpowerPerk
local function preview(empowered) return assert(rules.preview(actor,id,empowered==true)) end
for _,base in ipairs({0,25,50,100,200}) do
    skill.base=base
    owned[vision]=false
    local p=preview()
    near(p.familyMultiplier,1)
    near(p.upkeep,1)
    assert(p.magnitude==50 and not p.empoweredAvailable)
end
owned[vision]=true
for _,row in ipairs({{-5,1},{0,1},{25,.9375},{50,.875},{100,.75},{200,.75}}) do
    skill.base=row[1]
    local p=preview()
    near(p.familyMultiplier,row[2]);near(p.upkeep,row[2])
    assert(p.empoweredAvailable and p.magnitude==50)
    local empowered=preview(true)
    near(empowered.upkeep,row[2]*1.5)
    assert(empowered.magnitude==100)
end
skill.base=25
skill.modified=10000
near(preview().familyMultiplier,.9375)
skill.modified=0
near(preview().familyMultiplier,.9375)
assert(rules.baseSkill(actor)==25)
assert(rules.preview(actor,id,false,false).familyMultiplier==1)
assert(rules.preview(actor,id,false,true).familyMultiplier==.9375)
assert(rules.preview(actor,'unknown',false)==nil)
report('PASS: real base Illusion gates Vision upkeep reduction; no perk=no scaling;25=.9375;100=.75 cap; modified skill ignored; fixed50/100 power')

skill.base=100
matchingMastery=true
near(preview().upkeep,.45*.75)
owned['requiem.alteration.stability']=true
owned['requiem.destruction.fire_mastery']=true
owned['requiem.conjuration.extended_binding']=true
near(preview().upkeep,.45*.75)
matchingMastery=false
near(preview().upkeep,.75)
intelligence.modified=80
local intMultiplier=derived.intelligenceSpellCostMultiplier(80)
near(preview().upkeep,intMultiplier*.75)
matchingMastery=true
reduction=20
alcohol=1.3
equipment[4]={armor=true,weight=10,skill='lightarmor'}
-- The same equipped object in another slot is charged only once.
equipment[9]=equipment[4]
local b=costs.getCostBreakdown(id,1)
near(b.armorMassMultiplier,1.1)
near(b.armorTierMultiplier,1.1)
near(preview().upkeep,.45*intMultiplier*1.1*1.1*.8*1.3*.75)
equipment={}
for slot=1,7 do equipment[slot]={armor=true,weight=10,skill='heavyarmor'} end
armorTrained=true
battleMage=true
racialReduction=10
b=costs.getCostBreakdown(id,1)
near(b.armorMassMultiplier,1.63)
near(b.armorTierMultiplier,1)
near(b.battleMageMultiplier,.85)
near(b.otherMultiplier,.8*1.3)
local expected=.45*intMultiplier*1.63*.85*.8*1.3*.75
near(preview().upkeep,expected)
near(preview(true).upkeep,expected*1.5)
assert(preview().magnitude==50 and preview(true).magnitude==100)
assert(costs.getCostBreakdown(id).finalCost==0, 'no minimum one-shot activation charge')
assert(preview().upkeep<1, 'continuous upkeep must not receive one-shot minimum/rounding')
reduction=100
near(costs.getCostBreakdown(id,1).spellCostReductionEffectPercent,80)
near(preview().upkeep,expected*.2/.8)
report('PASS: actual common cost includes matching mastery, real Intelligence, deduplicated armor mass/tier, racial penalty reduction, Battle Mage, capped equipment reduction and intoxication exactly once; empoweredx1.5; no one-shot minimum')

local hearing=assert(balance.illusion.spells[muffleId]).requiredEmpowerPerk
assert(hearing=='requiem.illusion.acoustic_manipulation' and hearing~=vision)
local function mufflePreview(empowered)return assert(rules.preview(actor,muffleId,empowered==true))end
skill.base=25
owned[vision],owned[hearing]=true,false
near(preview().familyMultiplier,.9375)
near(mufflePreview().familyMultiplier,1)
assert(not mufflePreview().empoweredAvailable)
owned[vision],owned[hearing]=false,true
near(preview().familyMultiplier,1)
assert(not preview().empoweredAvailable)
near(mufflePreview().familyMultiplier,.9375)
assert(mufflePreview().empoweredAvailable)
owned[vision],owned[hearing]=true,true
for _,row in ipairs({{-5,1},{0,1},{25,.9375},{50,.875},{100,.75},{200,.75}})do
    skill.base=row[1]
    near(preview().familyMultiplier,row[2])
    near(mufflePreview().familyMultiplier,row[2])
    near(mufflePreview().upkeep,preview().upkeep)
    near(mufflePreview(true).upkeep,preview(true).upkeep)
    assert(mufflePreview().magnitude==50 and mufflePreview(true).magnitude==100)
end
owned[vision],owned[hearing]=false,false
near(preview().familyMultiplier,1);near(mufflePreview().familyMultiplier,1)
owned[hearing]=true
skill.base=25
skill.modified=10000
near(mufflePreview().familyMultiplier,.9375)
skill.modified=-100
near(mufflePreview().familyMultiplier,.9375)
assert(costs.getCostBreakdown(muffleId).finalCost==0)
report('PASS: real hearing/vision family perks independently gate scaling and empowerment; both owned never double scale; Muffle uses the same base skill caps/common cost and fixed50/100 strength')

-- Exercise actual NPC requestCast state → managed executeDirect → provider.
equipment, matchingMastery, armorTrained, battleMage, reduction, racialReduction, alcohol = {}, false, false, false, 0, 0, 1
intelligence.modified=30
skill.base=25
owned={ [vision]=true }
magicka.current=100
package.loaded['openmw.animation']={BONE_GROUP={RightArm=1,LeftArm=2,Torso=3},
    PRIORITY={Block=1},BLEND_MASK={UpperBody=1},hasGroup=function()return true end,cancel=function()end}
package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{}end,stop=function()end}
local timelinePhase='none'
package.loaded['scripts.Requiem.cast_animation']={
    resolve=function()return {}end,
    new=function()return {
        start=function()timelinePhase='hold';return true end,
        update=function()end, phase=function()return timelinePhase end,
        resume=function()timelinePhase='recovery' end,
        cancel=function()timelinePhase='none' end,
    }end,
}
local provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
I.RequiemMaintainedSelfBuff=provider.interface
local npc=dofile('scripts/Requiem/casting_controller_npc.lua')
npc.engineHandlers.onInit()
local started=npc.interface.requestCast(id,nil,{mode='quick'})
assert(started and npc.interface.isCasting())
local state=npc.interface.getState()
assert(state.mode=='quick' and not state.empowered and state.reservedCost==0)
assert(native==37 and xp==0 and magicka.current==100)
npc.engineHandlers.onUpdate(state.prepareTime)
assert(not npc.interface.isCasting() and provider.interface.isActive(id))
assert(native==87 and nativeAdds==1 and xp==0 and magicka.current==100)
provider.engineHandlers.onUpdate(1)
near(magicka.current,99.0625)
near(xp,.1)
npc.engineHandlers.onUpdate(.3)
magicka.current=0
assert(npc.interface.requestCast(id,nil,{mode='quick'}))
npc.engineHandlers.onUpdate(state.prepareTime)
assert(not npc.interface.isCasting() and not provider.interface.isActive(id))
near(native,37);near(xp,.1)
magicka.current=100
npc.engineHandlers.onUpdate(.3)
I.AnimationController={playBlendedAnimation=function()end}
assert(npc.interface.requestCast(id,nil,{mode='empowered'}))
state=npc.interface.getState()
assert(state.empowered and state.reservedCost==0)
npc.engineHandlers.onUpdate(state.prepareTime)
assert(npc.interface.isCasting()) -- prepared release marker boundary
npc.engineHandlers.onUpdate(0)
assert(not npc.interface.isCasting() and provider.interface.isActive(id))
near(native,137)
provider.engineHandlers.onUpdate(1)
near(magicka.current,100-.9375*1.5)
near(xp,.2)
provider.interface.stop(id,'test')
near(native,37)
assert(active[0].id=='external-night-eye')
report('PASS: actual NPC request state retains profile and dispatches managed Quick/Empowered release; zero activation/cast XP; free zero-Magicka toggle off; shared provider governs effect-time cost/XP')

local xpBefore=xp
npc.engineHandlers.onUpdate(.3)
I.RequiemMaintainedSelfBuff={canRelease=function()return true end,applied=function()return false end}
assert(npc.interface.requestCast(id,nil,{mode='quick'}))
npc.engineHandlers.onUpdate(state.prepareTime)
assert(not npc.interface.isCasting())
near(native,37);near(xp,xpBefore)
npc.engineHandlers.onUpdate(.3)
I.RequiemMaintainedSelfBuff=nil
assert(npc.interface.requestCast(id,nil,{mode='quick'}))
npc.engineHandlers.onUpdate(state.prepareTime)
assert(not npc.interface.isCasting())
near(native,37);near(xp,xpBefore)
report('PASS: NPC managed provider rejection/missing interface clears casting without native fallback or activation XP')

assert(provider.interface.applied(id,false))
provider.engineHandlers.onUpdate(.1)
local saved=provider.engineHandlers.onSave()
local beforeXp,beforeMagicka=xp,magicka.current
balance.illusion.enabled=false
provider.engineHandlers.onLoad(saved)
provider.engineHandlers.onUpdate(1)
near(native,37);near(xp,beforeXp);near(magicka.current,beforeMagicka)
assert(not provider.interface.isActive(id))
balance.illusion.enabled=true
report('PASS: disabling Illusion before current-load cleans saved owned native delta without cost/XP')

I.RequiemMaintainedSelfBuff=provider.interface
owned[vision],owned[hearing]=true,false
npc.engineHandlers.onUpdate(.3)
local allowed,reason=npc.interface.requestCast(muffleId,nil,{mode='empowered'})
assert(not allowed and reason=='missing-empowered-perk')
assert(not npc.interface.isCasting())
near(nativeMuffle,65)
owned[hearing]=true
magicka.current=100
beforeXp=xp
assert(npc.interface.requestCast(muffleId,nil,{mode='quick'}))
state=npc.interface.getState()
assert(not state.empowered and state.reservedCost==0)
near(xp,beforeXp);near(nativeMuffle,65)
npc.engineHandlers.onUpdate(state.prepareTime)
assert(provider.interface.isActive(muffleId) and not npc.interface.isCasting())
near(nativeMuffle,115);near(native,37);near(xp,beforeXp)
provider.engineHandlers.onUpdate(1)
near(magicka.current,99.0625);near(xp,beforeXp+.1)
npc.engineHandlers.onUpdate(.3)
magicka.current=0
assert(npc.interface.requestCast(muffleId,nil,{mode='quick'}))
npc.engineHandlers.onUpdate(state.prepareTime)
assert(not provider.interface.isActive(muffleId))
near(nativeMuffle,65);near(xp,beforeXp+.1)
npc.engineHandlers.onUpdate(.3)
magicka.current=100
assert(npc.interface.requestCast(muffleId,nil,{mode='empowered'}))
state=npc.interface.getState()
assert(state.empowered and state.reservedCost==0)
npc.engineHandlers.onUpdate(state.prepareTime)
npc.engineHandlers.onUpdate(0)
assert(provider.interface.isActive(muffleId) and not npc.interface.isCasting())
near(nativeMuffle,165);near(xp,beforeXp+.1)
provider.engineHandlers.onUpdate(1)
near(magicka.current,100-1.5*.9375);near(xp,beforeXp+.2)
provider.interface.stop(muffleId,'test')
near(nativeMuffle,65)
report('PASS: actual NPC Muffle Quick/Empowered release uses hearing perk, free activation/toggle, effect-time cost/XP and preserves foreign race/boots Muffle')

assert(provider.interface.applied(id,false))
assert(provider.interface.applied(muffleId,true))
near(native,87);near(nativeMuffle,165)
magicka.current=100
beforeXp=xp
provider.engineHandlers.onUpdate(1)
near(magicka.current,100-(1+1.5)*.9375);near(xp,beforeXp+.2)
saved=provider.engineHandlers.onSave()
local beforeAdds=nativeAdds
beforeXp,beforeMagicka=xp,magicka.current
provider.engineHandlers.onLoad(saved)
near(native,87);near(nativeMuffle,165)
near(xp,beforeXp);assert(nativeAdds==beforeAdds)
paused=true
provider.engineHandlers.onUpdate(20)
paused=false
near(xp,beforeXp);near(magicka.current,beforeMagicka)
for key,entry in pairs(active)do if entry.id==muffleId then active[key]=nil end end
provider.engineHandlers.onUpdate(1)
assert(not provider.interface.isActive(muffleId) and provider.interface.isActive(id))
near(nativeMuffle,65);near(native,87)
near(magicka.current,beforeMagicka-.9375);near(xp,beforeXp+.1)
assert(provider.interface.applied(id,false))
near(native,37)
assert(active[-1].id=='external-racial-muffle' and active[-2].id=='external-boots-muffle')
report('PASS: simultaneous real Night Eye/Muffle charges each source; current-load/pause do not replay cost/XP or native effects; Muffle Dispel leaves Night Eye and foreign racial/boots sources intact')

assert(provider.interface.applied(id,false))
assert(provider.interface.applied(muffleId,false))
magicka.current=.9375*1.25
beforeXp=xp
provider.engineHandlers.onUpdate(1)
near(magicka.current,0);near(xp,beforeXp+.125)
assert(not provider.interface.isActive(id) and not provider.interface.isActive(muffleId),
    'all buffs must stop in the update that spends the final shared Magicka')
near(native,37);near(nativeMuffle,65)
provider.engineHandlers.onUpdate(0)
near(xp,beforeXp+.125)
report('PASS: deterministic simultaneous depletion awards only each paid fraction and clears all owned effects immediately')

magicka.current=100
assert(provider.interface.applied(id,false))
assert(provider.interface.applied(muffleId,false))
provider.engineHandlers.onUpdate(.1)
saved=provider.engineHandlers.onSave()
beforeXp,beforeMagicka=xp,magicka.current
balance.illusion.enabled=false
provider.engineHandlers.onLoad(saved)
provider.engineHandlers.onUpdate(10)
balance.illusion.enabled=true
near(native,37);near(nativeMuffle,65)
near(xp,beforeXp);near(magicka.current,beforeMagicka)
assert(not provider.interface.isActive(id) and not provider.interface.isActive(muffleId))
assert(active[0] and active[-1] and active[-2])
report('PASS: disabling Illusion on current-load removes both saved owned effects without replay and preserves every foreign source')
