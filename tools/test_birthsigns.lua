-- Real catalog, LOAD effect definitions and gameplay consumers; engine APIs modeled.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function compile(source,env)
    local f=assert(loadstring(source));setfenv(f,setmetatable(env,{__index=_G}));return f()
end
local function extracted(path,name,nextName,env)
    return compile(assert(read(path):match('(local function '..name..'%b().-)\nlocal function '..nextName))..'\nreturn '..name,env)
end
local balance=require('scripts.Requiem.balance_config')
local signs=require('scripts.Requiem.birthsign_catalog')
local Player,Creature,NPC={},{},{}
local actor={type=Player,values={},controls={run=true},fatigue={current=100},health={current=100},magicka={base=100,modifier=0,current=10}}
local Actor={objectIsInstance=function(a)return a==actor end,canMove=function()return true end,
    isSwimming=function()return actor.swimming==true end,stats={dynamic={},attributes={}}}
Actor.activeEffects=function()return {getEffect=function(_,id)return {magnitude=actor.values[id] or 0}end}end
Actor.activeSpells=function()return {}end
Actor.stats.dynamic.fatigue=function()return actor.fatigue end
Actor.stats.dynamic.health=function()return actor.health end
Actor.stats.dynamic.magicka=function()return actor.magicka end
Actor.stats.attributes.willpower=function()return {modified=0}end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
package.loaded['openmw.self']=actor
local rest=1
package.loaded['openmw.interfaces']={RequiemResourceRegen={getMultiplier=function()return rest end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local pure=require('scripts.Requiem.pure_bonuses')
local native={Shield='shield',ResistMagicka='resistmagicka',WeaknessToMagicka='weaknesstomagicka',
    WeaknessToFire='weaknesstofire',WeaknessToFrost='weaknesstofrost',WeaknessToShock='weaknesstoshock',StuntedMagicka='stuntedmagicka'}
-- Match the actual LOAD context: core.magic is unavailable at registration.
local core={}
local content={spells={records={},TYPE={Ability=1}},magicEffects={records={}},RANGE={Self=0}}
for _,id in pairs(native)do content.magicEffects.records[id]={id=id}end
for _,def in pairs(balance.pureBonuses.effects)do
    content.magicEffects.records[def.template]={id=def.template}
end
local source=read('scripts/Requiem/content.lua')
local loc=compile('return '..assert(source:match('local effectLocalization = (%b{})')), {})
local register=extracted('scripts/Requiem/content.lua','registerPureEffect','registerBlindPenaltyEffect',{
    content=content,effectLocalization=loc,L=function(k)return k end,LPreferred=function(k)return k end,
    requiemDebugEnabled=function()return false end})
for key,def in pairs(balance.pureBonuses.effects)do assert(register(key,def),key)end
local expectedPayloads={}
for _,sign in ipairs(signs.all())do
    local payload={}
    for _,effect in ipairs(sign.effects)do
        payload[#payload+1]={id=effect.id or assert(native[effect.native]),
            magnitude=effect.magnitude}
    end
    expectedPayloads[sign.spellId]=payload
end
assert(signs.register(content,core,function(k)return k end)==13)
assert(core.magic==nil,'the LOAD fixture fabricated a runtime-only magic API')
local function wear(key)
    actor.values={}
    for _,sign in ipairs(signs.all())do if sign.key==key then
        for _,e in ipairs(content.spells.records[sign.spellId].effects)do
            actor.values[e.id]=(actor.values[e.id] or 0)+e.magnitudeMin
        end
        return sign
    end end
    assert(key==nil,'unknown sign')
end
for _,sign in ipairs(signs.all())do
    local spell=content.spells.records[sign.spellId]
    assert(spell.type==1 and #spell.effects>0 and #spell.effects<=8 and spell.cost==0)
    assert(#spell.effects==#expectedPayloads[sign.spellId])
    for index,e in ipairs(spell.effects)do
        local expected=expectedPayloads[sign.spellId][index]
        assert(e.id==expected.id and e.magnitudeMin==expected.magnitude
            and e.magnitudeMax==expected.magnitude,'LOAD changed intended birthsign payload: '..sign.key)
        assert(e.range==0 and e.duration==0 and e.id~='reflect' and e.id~='spellabsorption'
            and e.id~='fortifymaxmagicka' and e.id~='fortifyattribute')
    end
    for _,lang in ipairs({'ru','en'})do
        local text=read('l10n/Requiem/'..lang..'.yaml')
        local description=assert(text:match('\n'..sign.descriptionKey..': ([^\n]+)'))
        for key in description:gmatch('{(%w+)}')do assert(sign.params[key]~=nil,key)end
        assert(text:find('\n'..sign.nameKey..':',1,true))
    end
end
wear('warrior');near(pure.effectMagnitude(actor,'meleeDamage'),10);near(pure.effectMagnitude(actor,'shortBladeDamage'),10)
near(pure.effectMagnitude(actor,'rangedDamage'),10);near(pure.effectMagnitude(actor,'allMeleeDamage'),0)
near(pure.effectMagnitude(actor,'oneHandedArmorPenetration'),10);near(pure.effectMagnitude(actor,'twoHandedArmorPenetration'),10)
wear('lord');near(actor.values.shield,25);near(actor.values.resistmagicka,15)
wear('steed');near(pure.effectMagnitude(actor,'maxFatigue'),100)
wear('mage');near(pure.effectMagnitude(actor,'maxMagicka'),100)
wear('apprentice');near(pure.effectMagnitude(actor,'magickaRegeneration'),200)
for _,id in ipairs({'weaknesstomagicka','weaknesstofire','weaknesstofrost','weaknesstoshock'})do near(actor.values[id],25)end
assert(not actor.values.weaknesstopoison)
wear('atronach');near(pure.effectMagnitude(actor,'maxMagicka'),350);near(pure.effectMagnitude(actor,'spellAbsorption'),25)
wear('tower');near(pure.effectMagnitude(actor,'carryWeight'),50)
wear('shadow');near(pure.effectMagnitude(actor,'muffle'),50);near(pure.effectMagnitude(actor,'visualDetectionReduction'),25)
report('PASS: thirteen real LOAD abilities without core.magic, exact intended native/pure payload IDs/magnitudes, no vanilla powers/Reflect/attribute modifiers, RU/EN dynamic parameters')

-- Existing GLOBAL chargen bridge consumes the new BSGN spell lists. Native
-- sign identity and spellbook remain the only persistent state.
local birthRecords,known={},{}
for _,sign in ipairs(signs.all())do birthRecords[sign.id]={id=sign.id,name=sign.key,spells={sign.spellId}}end
local selected='';local added=0
local book=setmetatable(known,{__index={add=function(_,id)known[id]=true;added=added+1 end,
    remove=function(_,id)known[id]=nil end}})
local bridgePlayer={sendEvent=function(_,name,data)assert(name=='Requiem_BirthSignApplied' and data.ok)end}
package.loaded['openmw.core']={}
package.loaded['openmw.world']={players={bridgePlayer}}
package.loaded['openmw.types']={Player={birthSigns={records=birthRecords},getBirthSign=function()return selected end,
    setBirthSign=function(_,id)selected=id end},Actor={spells=function()return book end}}
local bridge=dofile('scripts/Requiem/chargen_bridge.lua')
for _,sign in ipairs(signs.all())do
    bridge.eventHandlers.Requiem_ApplyBirthSign({id=sign.id})
    assert(selected==sign.id and known[sign.spellId])
    local count=0;for _ in pairs(known)do count=count+1 end;assert(count==1)
    local prior=added;bridge.eventHandlers.Requiem_ApplyBirthSign({id=sign.id});assert(added==prior)
end
package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature}
report('PASS: actual chargen bridge assigns native sign and its one new ability, replaces only old current-sign ability, no duplicate grant')

local number=function(v,d)return tonumber(v) or d or 0 end
local clamp=function(v,lo,hi)return math.max(lo,math.min(hi,v))end
local movement=extracted('scripts/Requiem/movement.lua','drainMovementFatigue','logNpcState',{
    self=actor,Actor=Actor,types={Creature=Creature},cfg={runFatiguePerSecond=5,swimFatiguePerSecond=5,swimRunFatiguePerSecond=7,sprintFatigueMultiplier=2},
    pure=pure,isMoving=function()return true end,number=number,clamp=clamp,
    athleticsFatigueMultiplier=function()return 1 end,armorFatigueMultiplier=function()return 2 end,
    nativeKnockout={isActive=function()return false end}})
for _,swim in ipairs({false,true})do
    actor.swimming=swim;wear(nil);actor.fatigue.current=100
    local rate=movement(1,0,100,false,false);assert(rate>0)
    wear('lady');actor.fatigue.current=100
    near(movement(1,0,100,false,false),0);near(actor.fatigue.current,100)
    near(movement(1,0,100,true,false),rate*2);near(actor.fatigue.current,100-rate*2)
    near(movement(1,0,100,true,true),0)
end
local regen=dofile('scripts/Requiem/magicka_regen.lua')
for _,multiplier in ipairs({1,2})do
    rest=multiplier;wear('atronach');actor.magicka.current=10
    actor.values[balance.pureBonuses.effects.magickaRegeneration.id]=1000
    near(regen.interface.getBreakdown().finalPercentPerSecond,0)
    regen.engineHandlers.onUpdate(1);near(actor.magicka.current,10)
    actor.magicka.current=40 -- a direct potion/absorption restoration stays intact
    regen.engineHandlers.onUpdate(1);near(actor.magicka.current,40)
    wear('apprentice');regen.engineHandlers.onUpdate(1);assert(actor.magicka.current>40)
end
report('PASS: Lady free run/swim with full sprint costs; Atronach blocks rest/combat/gear regeneration without reversing direct restoration')

-- The same native effect must reach the existing food owner, including sweets
-- that restore resources directly instead of using the regeneration pipeline.
local foodPath='scripts/Requiem/food_effects_player.lua'
local foodEnv={Actor=Actor,self=actor,cfg=balance.cooking,EFFECT=native,
    requiemDebugEnabled=function()return false end}
foodEnv.activeEffectMagnitude=extracted(foodPath,'activeEffectMagnitude','foodMagickaBlocked',foodEnv)
foodEnv.foodMagickaBlocked=extracted(foodPath,'foodMagickaBlocked','commonDiseaseResistancePercent',foodEnv)
foodEnv.dynamicMaximum=extracted(foodPath,'dynamicMaximum','clamp',foodEnv)
local sweets=extracted(foodPath,'applySweets','categoryFromSpellId',foodEnv)
actor.fatigue.base=100;actor.fatigue.modifier=0
for _,key in ipairs({'atronach','mage'})do
    wear(key);actor.magicka.current=10;actor.fatigue.current=10
    assert(foodEnv.foodMagickaBlocked()==(key=='atronach'))
    sweets('model-sweets')
    near(actor.magicka.current,key=='atronach' and 10 or 10+balance.cooking.sweetsMagickaRestore)
    near(actor.fatigue.current,10+balance.cooking.sweetsStaminaRestore)
end
report('PASS: Atronach reaches the actual food gate and blocks direct food Magicka while preserving food Fatigue')

local rules=require('scripts.Requiem.security_rules')
local sec=balance.security.overhaul
local realPerks,toolTier,emitted={},5,nil
local object={recordId='birthsign-lock',isValid=function()return true end}
local env={cfg=sec,mini=sec.minigame,number=number,rules=rules,self=actor,
    chooseTool=function()return {recordId='pick',toolTier=toolTier},nil,nil,nil end,
    lockpickAutoMode=function()return 'test' end,securityPerkStatus=function()return realPerks end,
    securitySkill=function()return 5 end,requiemDebugEnabled=function()return false end,
    show=function()end,localized=function(k)return k end,PERK_NAME_KEYS={},TOOL_NAME_KEYS={},
    core={sendGlobalEvent=function(name,data)assert(name=='RequiemSecurityMinigameBegin');emitted=data end}}
local offer=extracted('scripts/Requiem/security_lockpicking_player.lua','offerMinigame','offerTrapDisarm',env)
for rank=0,2 do
    realPerks={cheapTricks=rank>=1,locksmithingLore=rank>=2}
    for tier=1,5 do
        wear('tower');toolTier=tier;emitted=nil
        offer({object=object,lockLevel=tier*20})
        local allowed=rules.requiredPerkTier(sec.lockTiers[tier])<=rank+1
        assert((emitted~=nil)==allowed,'Tower virtual rank differs from actual offer')
        if emitted then assert(emitted.expectedTier==tier and emitted.normalAllowed)end
        if allowed and tier>1 then
            toolTier=tier-1;emitted=nil;offer({object=object,lockLevel=tier*20})
            assert(not emitted,'Tower must retain actual tool quality')
        end
    end
end
realPerks={};wear(nil);emitted=nil;offer({object=object,lockLevel=10});assert(not emitted)
wear('tower');emitted=nil;offer({object=object,purpose='trap',tier=1,lockLevel=10});assert(not emitted)
local old=sec.specialLocks.keyOnlyRecordIds;sec.specialLocks.keyOnlyRecordIds={object.recordId}
emitted=nil;offer({object=object,lockLevel=10});assert(not emitted);sec.specialLocks.keyOnlyRecordIds=old
local session={tier=3,skill=50,purpose='lock'}
local width=extracted('scripts/Requiem/security_lockpicking_player.lua','sweetWidthRadians','partialWidthRadians',{
    session=session,mini=sec.minigame,self=actor,number=number,
    tierWidth=function(list,tier,fallback)return list[tier] or fallback end})
wear(nil);local normal=width();wear('thief');near(width(),normal*2)
session.purpose='trap';near(width(),normal)
report('PASS: actual Tower offer with0/1/2 real perks, unchanged lock/tool tiers, trap/key-only exclusion; Thief double lock sweet zone')

-- Actual ranged hit AP and tooltip functions: additive sign AP is independent
-- of ammo perk expertise; bow partial draws and the shared cap still apply.
local W={Arrow=1,Bolt=2,MarksmanBow=3,MarksmanCrossbow=4,MarksmanThrown=5}
local expertise=0
local combatEnv={self=actor,pure=pure,Weapon={TYPE=W},clamp=clamp,MAX_ARMOR_PENETRATION=.8,
    ARMOR_PENETRATION_ENABLED=true,ammoBalance={crossbowPenetration={Neutral=.2}},
    equipmentRuntime={detectAmmoMaterial=function()return 'Neutral',nil,.2 end},
    getRangedExpertise=function()return expertise,5,40,'test' end,getBoundDisruptionPercent=function()return 0 end,
    RANGED_LAUNCHER_PEN_FACTOR={[3]=1,[4]=1},rescuedAttacks={},glancingAttacks={},damageInfoByAttack={},
    I={Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'}}},
    getSourceTypeName=tostring,getAttackTypeName=tostring,
    resolveRangedWeaponRecord=function(a)return a.weapon end,
    getRangedPenetrationData=function()return {ammoPen=.2,launcherFactor=1}end,
    getChargeFactor=function(profile,charge)return profile.useCharge==false and 1 or .5+.5*charge end,
    WEAPON_PROFILES={[3]={ranged=true,skill='marksman'},[4]={ranged=true,skill='marksman',useCharge=false},[5]={ranged=true,skill='marksman',useCharge=false}}}
local hit=extracted('scripts/Requiem/combat.lua','buildPenetrationInfo','logFailedMeleeAttack_UNUSED',combatEnv)
local tooltip=extracted('scripts/Requiem/combat.lua','getRangedTooltipAP','getRequiemWeaponDisplayStats',combatEnv)
for _,sign in ipairs({'warrior','thief'})do
    wear(sign);local bonus=sign=='warrior' and .10 or .05
    for _,skill in ipairs({0,1,10})do
        expertise=skill
        for kind=3,5 do
            for _,charge in ipairs({0,1})do
                local r=hit({attacker=actor,sourceType='ranged',weapon={type=kind},strength=charge})
                near(r.finalPen,math.min(.8,(.2*skill+bonus)*(kind==3 and (.5+.5*charge) or 1)))
            end
            local value=tooltip({type=kind},{},nil);near(value.max,math.min(.8,.2*skill+bonus))
        end
    end
end
wear(nil);expertise=0;near(hit({attacker=actor,sourceType='ranged',weapon={type=3},strength=1}).finalPen,0)
report('PASS: actual ranged hit/tooltip sign AP, no-perk benefit, bow draw scaling, all ranged families and shared80% cap')
