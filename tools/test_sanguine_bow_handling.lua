-- Real metadata/origin/pure-bonus consumers, animation hook and full stamina
-- callbacks. Native ConstantEffect aggregation is modeled from equipped ENCH;
-- actual engine animation/constant-effect application still needs gameplay.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local fixture=assert(read('tools/test_weapon_poison_identity.lua'):match('^(.-)\nlocal upgrade ='))
local run=assert(loadstring(fixture..'\n'..[=[
local function near(actual,expected,label)
    assert(type(actual)=='number' and math.abs(actual-expected)<1e-7,
        (label or 'value')..': '..tostring(actual)..' ~= '..tostring(expected))
end
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.combat.rangedHandling.sanguineBow)
local effect=assert(balance.pureBonuses.effects.bowDrawSpeed)
assert(cfg.recordId=='shortbow of sanguine sureflight' and cfg.templateId=='steel longbow')
assert(cfg.enchantmentId=='requiem_sanguine_sureflight_en' and cfg.drawSpeedPercent==25)
assert(effect.id=='requiem_fortify_bow_draw_speed' and effect.unit=='percent')
local source=record(cfg.recordId,W.MarksmanBow,{weight=4,value=80,
    model='meshes/w/w_longbow_steel.nif',enchant=cfg.enchantmentId})
local steel=record('steel longbow',W.MarksmanBow,{weight=8,enchant=''})
local wooden=record('short bow',W.MarksmanBow,{weight=4,enchant=''})
local crossbow=record('steel crossbow',W.MarksmanCrossbow,{enchant=''})
local sourceItem=item('original-sanguine',source.id)
local poisonItem,poisonRecord=isolated('Generated:sanguine-poison',source)
local temperRecord=copy(source);temperRecord.id='Generated:sanguine-temper'
records[temperRecord.id:lower()]=temperRecord
sections.RequiemSmithingUpgradeCache.variants[temperRecord.id:lower()]={
    originalRecordId=source.id,tier=3,multiplier=1.25,
}
local temperItem=item('tempered-sanguine',temperRecord.id)
local bothItem,bothRecord=isolated('Generated:sanguine-poison-temper',temperRecord)
local variants={{sourceItem,source},{poisonItem,poisonRecord},
    {temperItem,temperRecord},{bothItem,bothRecord}}

-- Only native facades are modeled. Keep the ordinary canonical classifiers,
-- pure reader, original-record ledgers and stamina/animation owners intact.
local types=require('openmw.types')
local Actor={EQUIPMENT_SLOT={CarriedRight=1,Ammunition=2},STANCE={Weapon=1,Nothing=0}}
local Player,NPC,Creature={},{},{}
local fatigue={base=1000,modifier=0,current=1000}
local self={actor=true,type=Player,controls={use=0},ATTACK_TYPE={NoAttack=0},effects={}}
local equipped,nativeBonusEnabled=sourceItem,true
Actor.objectIsInstance=function(a)return a==self end
Actor.getEquipment=function(_,slot)
    if slot then return slot==1 and equipped or nil end
    return {[1]=equipped}
end
Actor.isOnGround=function()return true end
Actor.getStance=function()return Actor.STANCE.Weapon end
Actor.stats={dynamic={fatigue=function()return fatigue end}}
NPC.objectIsInstance=function(a)return a.type==NPC or a.type==Player end
NPC.stats={skills={marksman=function()return {base=50,modified=50}end}}
types.Actor,types.Player,types.NPC,types.Creature=Actor,Player,NPC,Creature
local core=require('openmw.core')
core.isWorldPaused=function()return false end
core.magic.ENCHANTMENT_TYPE={ConstantEffect=3,CastOnUse=2,CastOnStrike=1}
local nativeEnchants=core.magic.enchantments.records
nativeEnchants[cfg.enchantmentId]={type=core.magic.ENCHANTMENT_TYPE.ConstantEffect,
    effects={{id=effect.id,magnitudeMin=25,magnitudeMax=25}}}
Actor.activeEffects=function(a)
    return {getEffect=function(_,id)
        local magnitude=a.effects[id] or 0
        local rec=equipped and Weapon.record(equipped)
        local enchant=rec and nativeEnchants[rec.enchant]
        if nativeBonusEnabled and enchant and enchant.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect then
            for _,e in ipairs(enchant.effects)do
                if e.id==id then magnitude=magnitude+(e.magnitudeMin+e.magnitudeMax)/2 end
            end
        end
        return {magnitude=magnitude}
    end}
end
Actor.activeSpells=function()return {}end
local quickShot=false
local handler
local I={AnimationController={addPlayBlendedAnimationHandler=function(fn)
    assert(not handler);handler=fn
end},RequiemMarksmanActor={getStatus=function()return {quickShot=quickShot}end},
    RequiemLeveling={getSkillBase=function()return 50 end}}
package.loaded['openmw.self']=self
package.loaded['openmw.interfaces']=I
local stats=require('scripts.Requiem.equipment_stats')
local classes=require('scripts.Requiem.marksman_weapon_class')
local pure=require('scripts.Requiem.pure_bonuses')
assert(package.loaded['scripts.Requiem.pure_bonuses']==pure)

-- Actual combat launcher math must agree with canonical metadata for all input
-- forms; Generated origins retain the authored identity and native economics.
local runtime={}
local mathSource=assert(read('scripts/Requiem/combat.lua'):match(
    '(equipmentRuntime.getRangedClass = function.-)\nequipmentRuntime.getTargetWeaponMinRatio'))
local chunk=assert(loadstring(mathSource))
setfenv(chunk,setmetatable({equipmentRuntime=runtime,equipmentStats=stats,Weapon=Weapon,balance=balance},{__index=_G}))
chunk()
for _,pair in ipairs(variants)do
    for _,input in ipairs({pair[1],pair[2],pair[2].id})do
        local meta=assert(stats.getWeaponStats(input))
        assert(meta.recordId==source.id and meta.material=='steel' and meta.rangedClass=='heavy')
        assert(classes.classify(input)=='heavy' and runtime.getRangedClass(pair[2],input)=='heavy')
        near(runtime.getTargetWeaponMax(pair[2],{key='bow'},input),48,'launcher damage')
        near(stats.getLogicalWeight(input),4,'preserved native weight')
    end
    assert(pair[2].enchant==cfg.enchantmentId)
    equipped=pair[1]
    near(pure.get(self,'bowDrawSpeedPercent').bowDrawSpeedPercent,25,'equipped constant effect')
end
assert(classes.classify(steel)=='heavy' and classes.classify(wooden)=='light')
assert(classes.classify(crossbow)=='light')

local defs=balance.pureBonuses.effects
local function bonuses(racial,slow)
    self.effects={}
    self.effects[defs.attackSpeed.id]=racial or 0
    self.effects[defs.attackSlow.id]=(1-(slow or 1))*100
end
dofile('scripts/Requiem/ranged_handling.lua')
assert(type(handler)=='function')
local function playback(first,last,extra)
    local options={speed=.7,startKey=first,stopKey=last}
    for k,v in pairs(extra or {})do options[k]=v end
    handler('weaponbow',options)
    return options.speed
end
local heavySpeed=balance.combat.rangedHandling.animationSpeedMultiplier.bow.heavy
local quickMultiplier=balance.perks.marksman.quickShot.bowDrawSpeedMultiplier
near(heavySpeed,.8);near(quickMultiplier,1.5)
for _,pair in ipairs(variants)do
    equipped=pair[1];nativeBonusEnabled=true;quickShot=false;bonuses()
    near(playback('shoot start','shoot max attack'),.7*1.0,'25 percent faster Heavy draw')
    near(playback('shoot max attack','shoot release'),.7*.8,'unchanged release')
    near(playback('shoot follow start','shoot follow stop'),.7*.8,'unchanged follow')
end
equipped=sourceItem;quickShot=true;bonuses(20,.85)
near(pure.get(self,'attackSlowMultiplier').attackSlowMultiplier,.85)
near(playback('shoot start','shoot max attack'),.7*.8*1.25*1.5*1.2*.85,'composed draw')
near(playback('shoot max attack','shoot release'),.7*.8*1.2*.85,'release excludes both draw bonuses')
near(playback('shoot follow start','shoot follow stop'),.7*.8*1.2*.85,'follow excludes both draw bonuses')
near(playback('start','stop'),.7,'non-SHOOT unchanged')
near(playback('shoot start','shoot max attack',{requiemStaffCast=true}),.7,'staff gesture unchanged')
near(playback(nil,nil,{startkey='SHOOT START',stopkey='SHOOT MAX ATTACK'}),
    .7*.8*1.25*1.5*1.2*.85,'native lower-case option aliases')
equipped=item('steel-control',steel.id);quickShot=false;bonuses()
near(pure.get(self,'bowDrawSpeedPercent').bowDrawSpeedPercent,0,'unequipped bonus removed')
near(playback('shoot start','shoot max attack'),.7*.8,'ordinary Heavy draw unchanged')
equipped=item('wood-control',wooden.id)
near(playback('shoot start','shoot max attack'),.7*1.1,'ordinary Light draw unchanged')
-- The pure effect is a bow-draw bonus even if another source grants it while
-- a crossbow is held: firing/reload must not inherit that multiplier.
equipped=item('crossbow-control',crossbow.id);self.effects[effect.id]=25;quickShot=true
near(playback('shoot start','shoot max attack'),.7*1.0,'crossbow excludes bow draw bonus')
near(playback('shoot follow start','shoot follow stop'),.7*1.0,'crossbow reload unchanged')

-- Execute the entire stamina module through its existing callbacks. Comparing
-- the SAME weight4 Sanguine item with its native effect on/off isolates speed
-- from class/weight costs; a weight8 Steel bow is not the cost baseline.
local staminaCfg=balance.combat.attackStamina
near(staminaCfg.rangedFullDrawSeconds,.8)
near(staminaCfg.rangedExtraBaseCost,2)
near(staminaCfg.rangedWeaponWeightCostAtFullDraw,.35)
near(balance.combat.rangedHandling.fatigueMultiplier.bow.heavy,1.25)
near(staminaCfg.rangedBowHoldFatiguePerSecond,4)
local baseCost,weightCost,fullCost,holdPerSecond=2.5,1.75,4.25,5
local function staminaScenario(pair,enabled,quick,racial,slow)
    equipped=pair[1];nativeBonusEnabled=enabled;quickShot=quick;bonuses(racial,slow)
    local speed=.8*(enabled and 1.25 or 1)*(quick and 1.5 or 1)*(1+(racial or 0)/100)*(slow or 1)
    local duration=.8/speed
    near(playback('shoot start','shoot max attack')/.7,speed,'draw/timing agreement')
    local stamina=dofile('scripts/Requiem/combat_stamina.lua').engineHandlers
    fatigue.current=1000;self.controls.use=1
    stamina.onUpdate(0);near(1000-fatigue.current,baseCost,'initial Heavy base cost')
    stamina.onUpdate(duration/2);near(1000-fatigue.current,baseCost+weightCost/2,'half draw')
    stamina.onUpdate(duration/2);near(1000-fatigue.current,fullCost,'full draw unchanged total')
    stamina.onUpdate(.2);near(1000-fatigue.current,fullCost+holdPerSecond*.2,'hold begins at visual full draw')
    self.controls.use=0;stamina.onUpdate(.3)
    near(1000-fatigue.current,fullCost+holdPerSecond*.2,'release does not pay again')
    -- One frame straddles the full-draw boundary: integrate only the hold tail.
    stamina.onLoad();fatigue.current=1000;self.controls.use=1
    stamina.onUpdate(duration+.2)
    near(1000-fatigue.current,fullCost+holdPerSecond*.2,'large dt draw/hold split')
    self.controls.use=0;stamina.onUpdate(.1)
    near(1000-fatigue.current,fullCost+holdPerSecond*.2,'large dt release')
    -- Releasing a partial draw must not pay the remaining weight or hold cost.
    stamina.onLoad();fatigue.current=1000;self.controls.use=1
    stamina.onUpdate(duration/2);self.controls.use=0;stamina.onUpdate(.1)
    near(1000-fatigue.current,baseCost+weightCost/2,'partial release')
    return duration
end
near(staminaScenario(variants[1],false,false,0,1),1,'Heavy baseline draw time')
for _,pair in ipairs(variants)do
    near(staminaScenario(pair,true,false,0,1),.8,'Sanguine draw time')
end
near(staminaScenario(variants[1],true,true,20,.85),.8/(.8*1.25*1.5*1.2*.85),'all speed modifiers')
near(staminaScenario(variants[1],false,true,20,.85),.8/(.8*1.5*1.2*.85),'ordinary modifier composition')

-- A running animation phase keeps its initial playback speed. Changing live
-- bonuses must therefore not resize a partially paid draw or start hold early.
local function changingDrawScenario(label,initial,changed,duration,nextDuration)
    local function apply(state)
        nativeBonusEnabled=state.effect==true;quickShot=state.quick==true
        bonuses(state.racial or 0,state.slow or 1)
    end
    equipped=sourceItem;apply(initial)
    near(playback('shoot start','shoot max attack')/.7,.8/duration,label..' initial phase')
    local stamina=dofile('scripts/Requiem/combat_stamina.lua').engineHandlers
    fatigue.current=1000;self.controls.use=1
    stamina.onUpdate(0)
    stamina.onUpdate(duration/4)
    near(1000-fatigue.current,baseCost+weightCost/4,label..' first quarter')
    apply(changed)
    stamina.onUpdate(0)
    near(1000-fatigue.current,baseCost+weightCost/4,label..' no cost jump')
    stamina.onUpdate(duration/4)
    near(1000-fatigue.current,baseCost+weightCost/2,label..' frozen half draw')
    stamina.onUpdate(duration/2)
    near(1000-fatigue.current,fullCost,label..' full draw unchanged total')
    stamina.onUpdate(.2)
    near(1000-fatigue.current,fullCost+holdPerSecond*.2,label..' frozen hold boundary')
    self.controls.use=0;stamina.onUpdate(.1)
    near(1000-fatigue.current,fullCost+holdPerSecond*.2,label..' no release payment')

    -- The next attack must use the new speed rather than a retained snapshot.
    near(playback('shoot start','shoot max attack')/.7,.8/nextDuration,label..' next phase')
    fatigue.current=1000;self.controls.use=1
    stamina.onUpdate(0)
    stamina.onUpdate(nextDuration/2)
    near(1000-fatigue.current,baseCost+weightCost/2,label..' next half draw')
    stamina.onUpdate(nextDuration/2)
    near(1000-fatigue.current,fullCost,label..' next full draw')
    self.controls.use=0;stamina.onUpdate(.1)
    near(1000-fatigue.current,fullCost,label..' next release')
end
changingDrawScenario('slow expires',{slow=.5},{slow=1},2,1)
changingDrawScenario('draw bonus gained',{effect=false},{effect=true},1,.8)
changingDrawScenario('draw bonus removed',{effect=true},{effect=false},.8,1)
changingDrawScenario('Quick Shot gained',{quick=false},{quick=true},1,2/3)
changingDrawScenario('general speed gained',{racial=0},{racial=20},1,5/6)

-- Disabling the animation adapter disables all its speed factors, while the
-- existing class Fatigue costs and the reference input timer remain in place.
local handling=balance.combat.rangedHandling
local wasEnabled=handling.enabled
handling.enabled=false
changingDrawScenario('handling disabled',
    {effect=true,quick=true,racial=20,slow=.5},{effect=false,slow=1},.8,.8)
handling.enabled=wasEnabled
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}))
assert(xpcall(run,debug.traceback))
report('PASS Sanguine: real canonical Heavy/Steel48 and poison/temper origins; native ENCH aggregation through actual pure reader; draw-only25%, QuickShot/racial/slow, unchanged release/follow/control weapons; full stamina callbacks, same-weight full cost, fixed per-attack draw window through effect changes, next-attack refresh, disabled handling, hold boundary, large dt and release')
