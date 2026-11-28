-- Execute both production percentage-regeneration owners and the real pure
-- reader. Native stat/effect services and unrelated perk/armor APIs are mocked;
-- this model does not establish OpenMW's live update ordering.
local report=print
local balance=require('scripts.Requiem.balance_config')
local derived=require('scripts.Requiem.derived_attributes')
local defs=balance.pureBonuses.effects
local Player,NPC,Creature={},{},{}
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,v in pairs(value)do out[key]=copy(v)end;return out
end
local Actor={stats={attributes={},dynamic={}},EQUIPMENT_SLOT={CarriedRight=1}}
for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance'})do
    local key=id;Actor.stats.attributes[key]=function(a)return a.attributes[key]end
end
for _,id in ipairs({'health','magicka','fatigue'})do
    local key=id;Actor.stats.dynamic[key]=function(a)return a.resources[key]end
end
Actor.objectIsInstance=function(a)return a.actor==true end
Actor.isInActorsProcessingRange=function(a)return a.processing~=false end
Actor.activeEffects=function(a)return a.effects end
Actor.activeSpells=function()return {}end
Actor.getEquipment=function(a,slot)return slot and a.equipment[slot] or a.equipment end
Actor.inventory=function()return {getAll=function()return {}end}end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.core']={magic={EFFECT_TYPE=setmetatable({},{__index=function(_,key)return key end})},
    getGMST=function(id)return ({fEncumbranceStrMult=5,fFatigueReturnBase=2.5,fFatigueReturnMult=.02,
        fEndFatigueMult=1,fRestMagicMult=.15})[id]end}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
package.loaded['scripts.Requiem.armor_weight']={getInventoryTotals=function()return {totalCorrection=0}end}
package.loaded['scripts.Requiem.timed_self_buff']={effectAliases=function()return {}end}
package.loaded['scripts.Requiem.mage_armor_state']={raw=function()return 0 end,armored=function()return false end}
package.loaded['scripts.Requiem.detection_actor']={classify=function()return 'living'end}
local knockoutActor
package.loaded['scripts.Requiem.native_knockout']={
    isActive=function()return knockoutActor and knockoutActor.borrowed==true end,
    snapshot=function()return {offset=knockoutActor.borrowed and 1000 or 0}end,
    virtualCurrent=function()return knockoutActor.resources.fatigue.current+(knockoutActor.borrowed and 1000 or 0)end,
    setVirtualCurrent=function(value)knockoutActor.resources.fatigue.current=value-(knockoutActor.borrowed and 1000 or 0)end,
}
local pure=require('scripts.Requiem.pure_bonuses')
local healing=require('scripts.Requiem.restoration_healing')
local function install(a,saved)
    knockoutActor=a
    package.loaded['openmw.self']=a
    package.loaded['openmw.interfaces']={
        RequiemResourceRegen={getMultiplier=function()return a.restMultiplier end},
        RequiemLeveling={getResourceBreakdown=function()return {fatigue={startingBase=100}}end},
        RequiemPerks={isActive=function()return false end,getAlchemyMutationBonuses=function()
            return {healthPercentMaxPerSecond=a.mutationHealth or 0,
                fatigueRegenerationPercent=a.mutationFatigue or 0}
        end},
    }
    a.healthOwner=dofile('scripts/Requiem/health_regen.lua')
    a.attributesOwner=dofile('scripts/Requiem/attribute_effects.lua')
    if saved then a.attributesOwner.engineHandlers.onLoad(saved)end
end
local function fixture(kind)
    local a={actor=true,type=kind,recordId='regen_penalty_fixture',processing=true,
        magnitudes={},attributes={},resources={},equipment={},restMultiplier=1}
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance'})do
        a.attributes[id]={base=50,modifier=0,modified=50}
    end
    for _,id in ipairs({'health','magicka','fatigue'})do
        a.resources[id]={base=200,modifier=0,current=50}
    end
    a.effects={getEffect=function(_,id)return {magnitude=a.magnitudes[id]or 0}end,
        modify=function(_,delta,id)a.magnitudes[id]=(a.magnitudes[id]or 0)+delta end}
    install(a);return a
end
local function effect(a,key,magnitude)a.magnitudes[assert(defs[key]).id]=magnitude end
local function penalties(a,magnitude)
    effect(a,'healthRegenerationPenalty',magnitude);effect(a,'fatigueRegenerationPenalty',magnitude)
end
local function fatigueDetail(a)return a.attributesOwner.interface.getBreakdown().runtime.regeneration end
local function nativeRate(a)return 2.5+.02*a.attributes.endurance.modified end
local function tickFatigue(a,seconds,flatRestore)
    -- Only the engine's natural baseline is corrected. A separate native flat
    -- Restore Fatigue source, when present, must survive unscaled.
    a.resources.fatigue.current=a.resources.fatigue.current+(nativeRate(a)+(flatRestore or 0))*seconds
    a.attributesOwner.engineHandlers.onUpdate(seconds)
end

-- No resource threshold or resistance participates in the positive carriers.
for _,kind in ipairs({Player,NPC})do
    for _,maximum in ipairs({40,130,400})do
        local a=fixture(kind)
        a.resources.health.base=maximum;a.resources.fatigue.base=maximum
        effect(a,'healthRegeneration',75);effect(a,'fatigueRegeneration',25)
        local baseHealth=a.healthOwner.interface.getBreakdown().finalPercentPerSecond
        local baseFatigue=fatigueDetail(a).fatiguePercentPerSecond
        for _,penalty in ipairs({0,50,100,150,-50})do
            penalties(a,penalty)
            a.magnitudes.ResistMagicka=100;a.magnitudes.SpellAbsorption=100
            local multiplier=math.max(0,1-math.max(0,penalty)/100)
            local health=a.healthOwner.interface.getBreakdown()
            local fatigue=fatigueDetail(a)
            near(health.penaltyPercent,math.max(0,penalty));near(health.penaltyMultiplier,multiplier)
            near(fatigue.fatiguePenaltyPercent,math.max(0,penalty));near(fatigue.fatiguePenaltyMultiplier,multiplier)
            near(health.finalPercentPerSecond,baseHealth*multiplier)
            near(fatigue.fatiguePercentPerSecond,baseFatigue*multiplier)
            near(pure.get(a).healthRegenerationPenaltyPercent,math.max(0,penalty))
            near(pure.get(a).fatigueRegenerationPenaltyPercent,math.max(0,penalty))
            a.resources.health.current=maximum/4;a.resources.fatigue.current=maximum/4
            a.healthOwner.engineHandlers.onUpdate(1)
            near(a.resources.health.current,maximum/4+maximum*baseHealth*multiplier/100)
            tickFatigue(a,1)
            near(a.resources.fatigue.current,maximum/4+maximum*baseFatigue*multiplier/100)
            near(a.resources.health.modifier,0);near(a.resources.fatigue.modifier,0)
        end
    end
end
report('PASS: real Health/Fatigue owners and pure reader, Player/NPC, no130 gates, 0/50/100/over100/negative penalties, positive sources, resistance-independent non-damaging final-rate multipliers')

-- The two penalties are independent, and getter/UI polling performs no writes.
for _,kind in ipairs({Player,NPC})do
    local a=fixture(kind);effect(a,'healthRegeneration',100)
    local healthBase=a.healthOwner.interface.getBreakdown().finalPercentPerSecond
    local fatigueBase=fatigueDetail(a).fatiguePercentPerSecond
    effect(a,'healthRegenerationPenalty',50)
    near(a.healthOwner.interface.getBreakdown().finalPercentPerSecond,healthBase*.5)
    near(fatigueDetail(a).fatiguePercentPerSecond,fatigueBase)
    effect(a,'healthRegenerationPenalty',0);effect(a,'fatigueRegenerationPenalty',50)
    near(a.healthOwner.interface.getBreakdown().finalPercentPerSecond,healthBase)
    near(fatigueDetail(a).fatiguePercentPerSecond,fatigueBase*.5)
    local healthCurrent,fatigueCurrent=a.resources.health.current,a.resources.fatigue.current
    for _=1,10 do a.healthOwner.interface.getBreakdown();fatigueDetail(a)end
    near(a.resources.health.current,healthCurrent);near(a.resources.fatigue.current,fatigueCurrent)
    penalties(a,100);tickFatigue(a,1,7);near(a.resources.fatigue.current,fatigueCurrent+7)
end
report('PASS: separate Health/Fatigue sources remain independent; sheet polling is read-only; 100% natural-regeneration penalty leaves native flat Fatigue restoration intact')

-- Apply after both independent regeneration sources and the rest multiplier.
for _,kind in ipairs({Player,NPC})do
    local a=fixture(kind);a.mutationHealth=.10;a.mutationFatigue=30
    effect(a,'healthRegeneration',50);effect(a,'fatigueRegeneration',25);penalties(a,50)
    local expectedHealth=(.10+(kind==Player and .10 or 0))*.5
    near(a.healthOwner.interface.getBreakdown().finalPercentPerSecond,expectedHealth)
    for _,rest in ipairs({1,2})do
        a.restMultiplier=rest
        local rate=kind==Player and (.70+100*.001)or balance.fatigueRegen.npcFallbackPercentMaxFatiguePerSecond
        rate=rate*(1+(derived.enduranceFatigueRegenBonusPercent(50)+25+(kind==Player and 30 or 0))/100)
        rate=rate*(kind==Player and rest or 1)*.5
        near(fatigueDetail(a).fatiguePercentPerSecond,rate)
        a.resources.fatigue.current=50;tickFatigue(a,1,7)
        near(a.resources.fatigue.current,50+2*rate+7)
        a.resources.health.current=50;a.healthOwner.engineHandlers.onUpdate(1)
        near(a.resources.health.current,50+2*expectedHealth)
    end
    effect(a,'healthRegeneration',0);a.mutationHealth=0
    near(a.healthOwner.interface.getBreakdown().finalPercentPerSecond,0)
    a.resources.health.current=50;a.healthOwner.engineHandlers.onUpdate(1);near(a.resources.health.current,50)
    -- Direct healing/Respite is not natural percentage regeneration.
    a.resources.health.current=50;a.resources.fatigue.current=50
    near(healing.restore(a,20),20);near(a.resources.health.current,70)
    near(healing.restoreStamina(a,20),20);near(a.resources.fatigue.current,70)
end
report('PASS: mutation plus external bonuses and rest are scaled together; zero Health regeneration stays zero; flat Restore Fatigue, direct Health/Stamina healing remain full')

for _,kind in ipairs({Player,NPC})do
    local a=fixture(kind);effect(a,'healthRegeneration',100);penalties(a,50)
    local fatigueRate=fatigueDetail(a).fatiguePointsPerSecond
    for _=1,8 do tickFatigue(a,.25)end
    near(a.resources.fatigue.current,50+2*fatigueRate)
    local saved=copy(a.attributesOwner.engineHandlers.onSave())
    local current=a.resources.fatigue.current
    install(a,saved);near(a.resources.fatigue.current,current)
    tickFatigue(a,.25);near(a.resources.fatigue.current,current+fatigueRate*.25)
    near(fatigueDetail(a).fatiguePenaltyMultiplier,.5)
    local health=a.resources.health.current
    a.healthOwner=dofile('scripts/Requiem/health_regen.lua');near(a.resources.health.current,health)
    a.healthOwner.engineHandlers.onUpdate(1);near(a.resources.health.current,health+.2)
    penalties(a,0);near(fatigueDetail(a).fatiguePointsPerSecond,fatigueRate*2)
    near(a.healthOwner.interface.getBreakdown().finalPointsPerSecond,.4)
    current=a.resources.fatigue.current;tickFatigue(a,1);near(a.resources.fatigue.current,current+fatigueRate*2)
    -- Live maximum modifiers affect points, never the percentage penalty.
    a.resources.health.modifier=50
    near(a.healthOwner.interface.getBreakdown().finalPointsPerSecond,.5)
    a.resources.health.current=249.99;a.healthOwner.engineHandlers.onUpdate(1);near(a.resources.health.current,250)
    a.resources.health.current=0;current=a.resources.fatigue.current
    a.healthOwner.engineHandlers.onUpdate(1);a.attributesOwner.engineHandlers.onUpdate(1)
    near(a.resources.health.current,0);near(a.resources.fatigue.current,current)
    a.resources.health.current=50;a.resources.fatigue.current=200
    a.attributesOwner.engineHandlers.onUpdate(1);near(a.resources.fatigue.current,200)
end
local a=fixture(NPC);effect(a,'healthRegeneration',100);penalties(a,50);a.processing=false
local beforeHealth,beforeFatigue=a.resources.health.current,a.resources.fatigue.current
a.healthOwner.engineHandlers.onUpdate(1);a.attributesOwner.engineHandlers.onUpdate(1)
near(a.resources.health.current,beforeHealth);near(a.resources.fatigue.current,beforeFatigue)
a.processing=true;a.healthOwner.engineHandlers.onUpdate(1);near(a.resources.health.current,beforeHealth+.2)
report('PASS: no rate drift, source removal, live maxima/full cap, death/range gates and stateless Health/current derived-save reload preserve ownership')

-- Retain the existing shared knockout virtual resource. The actor's raw debt
-- is not a clamp floor or a reason to bypass the percentage penalty.
a=fixture(Player);penalties(a,50);a.borrowed=true;a.resources.fatigue.current=-950
local expected=fatigueDetail(a).fatiguePointsPerSecond
tickFatigue(a,1);near(a.resources.fatigue.current,-950+expected)
local saved=copy(a.attributesOwner.engineHandlers.onSave());local raw=a.resources.fatigue.current
install(a,saved);near(a.resources.fatigue.current,raw);tickFatigue(a,1);near(a.resources.fatigue.current,raw+expected)
penalties(a,100);raw=a.resources.fatigue.current;tickFatigue(a,1);near(a.resources.fatigue.current,raw)
penalties(a,0);tickFatigue(a,1);near(a.resources.fatigue.current,raw+expected*2)
a.resources.fatigue.current=-800;tickFatigue(a,1);near(a.resources.fatigue.current,-800)
report('PASS: penalty-corrected native Fatigue baseline retains knockout virtual debt/cap and current-save ownership; removal restores full percentage rate')

-- Drive the player owner through the native menu events. Simulate what OpenMW
-- has already credited before Lua sees the calendar change, including capped
-- Fatigue, expiring spells and a flat restore applied after native sleep.
local function restFixture()
    local p=fixture(Player)
    local core=package.loaded['openmw.core']
    local I=package.loaded['openmw.interfaces']
    local game,sim,scale=0,0,120
    core.getGameTime=function()return game end
    core.getSimulationTime=function()return sim end
    core.getGameTimeScale=function()return scale end
    Actor.getEncumbrance=function()return 0 end
    Actor.getCapacity=function()return 100 end
    Actor.activeSpells=function()return p.spells end
    Actor.isDead=function()return p.resources.health.current<=0 end
    NPC.isWerewolf=function()return false end
    p.cell={hasTag=function(_,tag)assert(tag=='NoSleep');return true end}
    p.spells={}
    local mode
    I.UI={MODE={Rest='Rest'},getMode=function()return mode end}
    I.RequiemPropertyRest={check=function()return true end}
    local owner=dofile('scripts/Requiem/resource_regen_state.lua')
    I.RequiemResourceRegen=owner.interface
    I.RequiemHealthRegen=p.healthOwner.interface
    I.RequiemMagickaRegen=dofile('scripts/Requiem/magicka_regen.lua').interface
    I.RequiemDerivedAttributes=p.attributesOwner.interface
    package.loaded['scripts.Requiem.rest_regeneration']=nil
    local frame=owner.engineHandlers.onFrame
    local ui=owner.eventHandlers.UiModeChanged
    return p,I,{
        open=function(target,oldMode)mode='Rest';ui({newMode='Rest',oldMode=oldMode,arg=target})end,
        close=function()mode=nil;ui({oldMode='Rest'})end,
        lateOpen=function(target)ui({newMode='Rest',arg=target})end,
        skip=function(hours)game=game+hours*3600 end,
        play=function(dt)sim=sim+dt;game=game+dt*scale end,
        scale=function(value)scale=value end,
        update=owner.engineHandlers.onUpdate,
        reset=owner.engineHandlers.onLoad,frame=frame,
    }
end

do
    local p,I,rest=restFixture()
    local natural=I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond
    I.RequiemCastingController={blocksMagickaRegeneration=function()return true end}
    assert(I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond==0)
    -- UiModeChanged(Rest) may snapshot before the cast's next onFrame cancel.
    -- Waiting time must still use ordinary passive rates, not a frozen cast.
    rest.open();rest.skip(1);p.resources.fatigue.current=200;rest.close()
    near(p.resources.magicka.current,50+200*natural/100*30)
end

do
    local p,I,rest=restFixture()
    effect(p,'fatigueRegenerationPenalty',100)
    local mpRate=I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond*2
    rest.open();rest.play(.15);rest.close()
    rest.skip(4);rest.frame()
    near(p.resources.health.current,50);near(p.resources.magicka.current,50);near(p.resources.fatigue.current,50)
    rest.open();rest.skip(1)
    p.resources.fatigue.current=200
    rest.close();rest.frame()
    near(p.resources.health.current,50);near(p.resources.magicka.current,50+mpRate*30);near(p.resources.fatigue.current,50)
    rest.open({});rest.reset();rest.skip(2);rest.frame();rest.close()
    near(p.resources.magicka.current,50+mpRate*30)
end

do
    local p,I,rest=restFixture()
    p.magnitudes.stuntedmagicka=1
    effect(p,'healthRegeneration',100)
    effect(p,'fatigueRegenerationPenalty',100)
    p.spells={{effects={
        {id=defs.healthRegeneration.id,durationLeft=12,magnitudeThisFrame=100},
        {id='restorefatigue',durationLeft=6,magnitudeThisFrame=2},
        {id='stuntedmagicka'},
    }}}
    p.borrowed=true;p.resources.fatigue.current=-950
    rest.open({})
    p.resources.health.current=50+5*2-3 -- native sleep, plus independent damage
    p.resources.fatigue.current=200
    rest.skip(2);rest.frame();rest.close()
    near(p.resources.health.current,50+.4*12-3);near(p.resources.magicka.current,50)
    near(p.resources.fatigue.current,-950+12)
end

do
    local p,I,rest=restFixture()
    effect(p,'healthRegeneration',100);effect(p,'healthRegenerationPenalty',50)
    p.magnitudes.stuntedmagicka=1
    p.spells={{effects={{id='stuntedmagicka',durationLeft=10}}}}
    local mpRate=I.RequiemMagickaRegen.getBreakdown({stuntedmagicka=1}).finalPercentPerSecond*2
    local fpRate=I.RequiemDerivedAttributes.getFatigueRegeneration().pointsPerSecond
    rest.open({})
    p.resources.health.current=55
    p.resources.magicka.current=50+7.5*20/30
    p.resources.fatigue.current=200
    rest.skip(1);rest.frame()
    near(p.resources.health.current,56);near(p.resources.magicka.current,50+mpRate*20)
    near(p.resources.fatigue.current,math.min(200,50+fpRate*30))
    -- Interrupted here: no further skipped hour. Ordinary resumed play and
    -- a subsequent fast travel do not run this menu transaction.
    rest.play(.25);rest.close();rest.skip(3);rest.frame()
    near(p.resources.health.current,56)
end
do
    local p,I,rest=restFixture()
    local threatened=true
    I.RequiemThreat={isInCombat=function()return threatened end}
    rest.update(.1);threatened=false;rest.update(.1)
    local combat=I.RequiemResourceRegen.getBreakdown()
    assert(combat.inCombat and not combat.threatCombat)
    local mp=I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond*2
    local fp=I.RequiemDerivedAttributes.getFatigueRegeneration().pointsPerSecond
    local weighted=combat.combatHoldRemaining+(30-combat.combatHoldRemaining)*combat.outOfCombatMultiplier
    rest.open();p.resources.fatigue.current=200;rest.skip(1);rest.close()
    near(p.resources.magicka.current,50+mp*weighted)
    near(p.resources.fatigue.current,math.min(200,50+fp*weighted))
    assert(not I.RequiemResourceRegen.isInCombat())
end
do
    local p,I,rest=restFixture()
    effect(p,'healthRegeneration',50)
    rest.scale(balance.gameTimeScale);rest.open();rest.skip(1)
    p.resources.fatigue.current=200
    rest.close()
    near(p.resources.health.current,50+.2*360)
    rest.scale(0);rest.open();rest.skip(1);rest.close()
    near(p.resources.health.current,200);near(p.resources.magicka.current,200)
    p.resources.health.current=0
    p.resources.magicka.current=50
    rest.open();rest.skip(1);rest.close()
    near(p.resources.health.current,0);near(p.resources.magicka.current,50)
end
do
    local p,I,rest=restFixture()
    I.RequiemPropertyRest.check=function()return false end
    rest.open();rest.skip(1);rest.frame();rest.close()
    near(p.resources.health.current,50);near(p.resources.magicka.current,50);near(p.resources.fatigue.current,50)
end
do
    -- Closing/reopening native Rest for property admission can coalesce into
    -- Rest -> Rest. The unapproved pass must not consume the only snapshot.
    local p,I,rest=restFixture()
    I.RequiemPropertyRest.check=function()return false end
    rest.open({})
    I.RequiemPropertyRest.check=function()return true end
    rest.open({},'Rest')
    local mpRate=I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond*2
    local fpRate=I.RequiemDerivedAttributes.getFatigueRegeneration().pointsPerSecond
    p.resources.health.current=55 -- native Endurance50 sleep recovery
    p.resources.magicka.current=57.5
    p.resources.fatigue.current=200
    rest.skip(1);rest.frame();rest.close()
    near(p.resources.health.current,50)
    near(p.resources.magicka.current,50+mpRate*30)
    near(p.resources.fatigue.current,math.min(200,50+fpRate*30))
end
do
    local p,I,rest=restFixture()
    p.resources.health.current=198
    rest.open({})
    p.resources.health.current=200
    rest.open({},'Rest') -- do not replace the pre-hour snapshot at a native cap
    p.resources.magicka.current=57.5;p.resources.fatigue.current=200
    rest.skip(1);rest.frame();rest.close()
    near(p.resources.health.current,198)
    local checked=false
    I.RequiemPropertyRest.check=function()checked=true;return false end
    rest.lateOpen({});assert(not checked,'cancelled UI callback cannot issue another admission request')
end
report('PASS: actual Wait/Rest owner, coalesced/capped admitted sleep, admission denial, rates/timescale, cancellation/load/travel isolation, native substitution, timed Health regen, Stunted Magicka, penalties, flat restoration and knockout debt')

-- Forecast normal-effect-clock withdrawal across native skipped hours.
-- Resource providers must use the phase at that slice, not the post-skip state.
for _,sleeping in ipairs({false,true})do
 for _,penalty in ipairs({50,100})do
  for _,phase in ipairs({'euphoria','lethargy','ending'})do
   local p,I,rest=restFixture()
   local core=package.loaded['openmw.core']
   local drugRules=require('scripts.Requiem.skooma_rules')
   local state=phase=='euphoria' and drugRules.start(0,0,10) or drugRules.withdraw(0,0)
   if phase=='ending' then state.remaining=15 end
   I.RequiemPotionPriority={getSkoomaState=function()
    local snapshot=drugRules.project(state,core.getGameTime(),core.getSimulationTime(),core.getGameTimeScale())
    if not snapshot then return {phase='none',penaltyPercent=0} end
    snapshot.penaltyPercent=snapshot.phase=='lethargy' and penalty or 0
    snapshot.lethargyPenaltyPercent=penalty;return snapshot
   end}
   local mp=I.RequiemMagickaRegen.getBreakdown(nil,nil,{skoomaPenaltyPercent=0}).finalPercentPerSecond*2
   local fp=I.RequiemDerivedAttributes.getFatigueRegeneration(nil,nil,{skoomaPenaltyPercent=0}).pointsPerSecond
   -- Scale120: an hour is30effect seconds, insufficient to clear1800seconds.
   local equivalent=phase=='euphoria' and (10+20*(1-penalty/100)) or 30*(1-penalty/100)
   if phase=='ending' then equivalent=15*(1-penalty/100)+15 end
   rest.open(sleeping and {} or nil)
   if sleeping then p.resources.health.current=55;p.resources.magicka.current=57.5 end
   p.resources.fatigue.current=200 -- native capped recovery, before compensation
   rest.skip(1);rest.frame();rest.close()
   near(p.resources.health.current,50)
   near(p.resources.magicka.current,math.min(200,50+mp*equivalent))
   near(p.resources.fatigue.current,math.min(200,50+fp*equivalent))
   assert(I.RequiemPotionPriority.getSkoomaState().phase==(phase=='ending' and 'none' or 'lethargy'))
  end
 end
end
report('PASS Skooma natural regen and native Wait/Rest: Euphoria->Lethargy inside a skipped hour;30real-minute withdrawal persists; ordinary/Khajiit penalties50/100, no native sleep Health recovery, existing flat restoration separate')
do
    local p,I,rest=restFixture()
    I.RequiemPotionPriority={getSkoomaState=function()
        return {phase='lethargy',remaining=1800,penaltyPercent=100,lethargyPenaltyPercent=100}
    end}
    p.spells={{effects={{id='restoremagicka',magnitudeThisFrame=2,durationLeft=5}}}}
    local full=I.RequiemMagickaRegen.getBreakdown(nil,nil,{skoomaPenaltyPercent=0}).finalPercentPerSecond*2
    near(I.RequiemMagickaRegen.getBreakdown().finalPercentPerSecond,0)
    rest.open();p.resources.magicka.current=60;p.resources.fatigue.current=200
    rest.skip(1);rest.close()
    near(p.resources.magicka.current,60)
end
report('PASS Skooma flat restoration: zero natural Magicka regeneration still accepts the full independent10-point restore during withdrawal/Wait')
