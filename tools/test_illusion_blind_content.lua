-- Execute the real shared LOAD registrar and supported MWE metadata API.
-- This model does not establish native gameplay or actual menu fit.
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local cfg=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local presentation=require('scripts.Requiem.spell_presentation')
local id='requiem_illusion_blind_target'
local def=assert(cfg.illusion.controls[id]);local meta=assert(catalog.get(id))
local penalty=assert(cfg.illusion.blindPenalty)
assert(def.kind=='blind' and def.slot=='blind' and def.fixedPower and not def.durationScaling)
assert(def.delivery=='projectile' and def.projectileSpeedMultiplier==1.5 and def.projectileAim=='reticle')
assert(def.projectileCommitOnLaunch and def.deferTargetCost and not def.impactArea)
assert(def.family=='vision' and def.familyPerkKey=='visual_manipulation')
assert(def.requiredEmpowerPerk=='requiem.illusion.visual_manipulation')
assert(def.basePower==20 and def.empoweredPowerMultiplier==2 and def.durationSeconds==20)
assert(not def.maxDurationSeconds and not def.empoweredDurationMultiplier)
assert(def.baseCost==35 and def.wardPower==35 and def.preparationSeconds==.5)
assert(def.empoweredCostMultiplier==1.5 and def.xpPerSecond==.1 and not def.breakOnDamage)
assert(not def.onlyOutOfCombat and not def.npcOnly and not def.nativeKnockout and def.inertPayload)
assert(def.markerEffectId=='requiem_illusion_blind_lifetime' and def.humanoidEffectId==def.markerEffectId
    and def.creatureEffectId==def.markerEffectId and def.markerHasMagnitude==false and def.nativeMagnitude==1)
assert(def.templateEffectId=='blind' and def.vfxEffectId=='blind')
assert(penalty.effectId=='requiem_illusion_blind_penalty' and penalty.maxPower==100
    and penalty.visualDistanceReductionPerPower==.01 and penalty.descriptionKey=='IllusionBlindPenaltyDescription')
assert(meta.school=='illusion' and meta.rank=='apprentice' and meta.lifetime=='timed')
assert(meta.tags.illusionControl and meta.tags.illusionFamily=='vision' and meta.tags.target=='target')
assert(presentation.get(id)==meta and not catalog.get(penalty.effectId))
local profile=assert(profiles.get(id))
assert(profile.type=='release' and profile.delivery=='projectile' and profile.targetEffect=='mental-control')
assert(profile.releaseExecutor=='targeted-direct' and profile.animationProfile=='boundWeapon')
assert(profile.prepareTime==.5 and profile.effectTimeXp and profile.quickCast.enabled)
assert(profile.empowered.requiredPerk==def.requiredEmpowerPerk and profile.empowered.magickaMultiplier==1.5)
assert(profile.invalidCategoryMessage=='IllusionControlLivingOnly')
assert(profile.resultReasonMessages.resisted==def.resistedMessage
    and profile.resultReasonMessages['stronger-active']==def.strongerMessage)
local learned,illusion=0,0
for _,entry in ipairs(catalog.implemented())do
    if entry.id==id then learned=learned+1 end
    if entry.school=='illusion' then illusion=illusion+1 end
end
assert(learned==1 and illusion==21)
-- Expert Absorb Magicka raised the public library to132 on2026-10-13;
-- this LOAD fixture must retain that existing spell while testing Blindness.
assert(#catalog.implemented()+#cfg.magic.alteration.testBootstrap.additionalSpellIds==133)
assert(cfg.magic.alteration.testBootstrap.enabled and cfg.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
for _,scroll in pairs(cfg.channelScrolls.catalog)do assert(scroll.spellId~=id)end
local visual=cfg.perks.illusion.visual_manipulation
assert(visual.minimumBaseSkill==25 and visual.upkeepReductionAtSkill100==.25
    and not visual.powerBonusAtSkill100 and not visual.durationBonusAtSkill100)
local blur=cfg.illusion.spells.requiem_illusion_blur
assert(blur.normalMagnitude==20 and blur.empoweredMagnitude==40 and blur.baseUpkeepPerSecond==2)

local source=read('scripts/Requiem/content.lua')
local aggregateBody=assert(source:match('(local function registerBlindPenaltyEffect%b().-)\nlocal function registerWornItemPassives'))
local body=assert(source:match('(local function registerCuratedIllusionSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local carrier=assert(source:match('(local function registerProjectileCarrier%b().-)\nlocal function registerCuratedRestorationSpell'))
local nativeBlind={id='blind',school='illusion',harmful=true,hasMagnitude=true,hasDuration=true,baseCost=3,speed=1.3}
local nativeReflect={id='reflect',school='mysticism',harmful=false,baseCost=10}
local content={magicEffects={records={blind=nativeBlind,reflect=nativeReflect}},
    spells={records={},TYPE={Spell='spell'}},RANGE={Self=0,Touch=1,Target=2}}
local locale
local loader=assert(loadstring(aggregateBody..'\n'..carrier..'\n'..body..'\nreturn registerCuratedIllusionSpell'))
setfenv(loader,setmetatable({balance=cfg,content=content,LPreferred=function(key)return assert(locale[key],key)end},{__index=_G}))
local register=loader()
local keys={def.nameKey,def.descriptionKey,def.normalMechanicsKey,def.empoweredMechanicsKey,
    def.scalingMechanicsKey,def.resistanceMechanicsKey,def.scopeMechanicsKey,def.experienceMechanicsKey,
    def.resistedMessage,def.strongerMessage,penalty.descriptionKey,'PerkIllusionVisualManipulationDescription'}
local placeholders={}
for _,language in ipairs({'ru','en'})do
    locale={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not locale[key],'duplicate locale '..key)
        locale[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    for _,key in ipairs(keys)do
        local text=assert(locale[key],language..' missing '..key);local parameters={}
        for parameter in text:gmatch('{([%w_]+)}')do parameters[parameter]=true end
        if placeholders[key] then
            for parameter in pairs(parameters)do assert(placeholders[key][parameter],key..' EN-only parameter')end
            for parameter in pairs(placeholders[key])do assert(parameters[parameter],key..' RU-only parameter')end
        else placeholders[key]=parameters end
        text=text:gsub('{([%w_]+)}',function(parameter)
            return assert(({power='40',duration='20',percent='25',skill='100'})[parameter],key..' unexpected parameter')
        end)
        for line in text:gmatch('[^\n]+')do
            local _,length=line:gsub('[^\128-\191]','');assert(length<=58,key..' overflow '..line)
        end
    end
    assert(locale[def.scalingMechanicsKey]:find(language=='ru' and 'не усиливает' or 'does not strengthen',1,true))
    assert(locale[def.scopeMechanicsKey]:find(language=='ru' and 'урон не снижается' or 'damage stays unchanged',1,true))
    assert(locale[def.scopeMechanicsKey]:find(language=='ru' and 'слух сохраняется' or 'hearing still works',1,true))
    assert(locale['PerkIllusionVisualManipulationDescription']:find(locale[def.nameKey]:gsub('а$','у'),1,true))
    -- Each preferred locale represents a fresh LOAD. The shared aggregate is
    -- intentionally idempotent within one content load, including boots first.
    content.magicEffects.records[penalty.effectId]=nil
    assert(register(meta))
    local selector=assert(content.spells.records[id]);local marker=assert(content.magicEffects.records[def.markerEffectId])
    assert(selector.name==(language=='ru' and 'Слепота' or 'Blindness') and selector.cost==35)
    assert(selector.alwaysSucceedFlag and not selector.isAutocalc and not selector.starterSpellFlag)
    assert(#selector.effects==1 and selector.effects[1].id==def.markerEffectId)
    assert(selector.effects[1].range==content.RANGE.Target and selector.effects[1].area==0)
    assert(selector.effects[1].duration==20 and selector.effects[1].magnitudeMin==1 and selector.effects[1].magnitudeMax==1)
    assert(marker.template==nativeBlind and marker.school=='illusion' and marker.baseCost==0)
    assert(marker.name==selector.name and marker.description==locale[def.descriptionKey])
    assert(marker.hasDuration and not marker.hasMagnitude and not marker.harmful)
    assert(not marker.onSelf and not marker.onTouch and marker.onTarget and marker.unreflectable)
    assert(not marker.hasAttribute and not marker.hasSkill and not marker.isAppliedOnce and not marker.casterLinked)
    assert(not marker.nonRecastable and not marker.allowsSpellmaking and not marker.allowsEnchanting)
    local aggregate=assert(content.magicEffects.records[penalty.effectId])
    assert(aggregate~=nativeBlind and aggregate.template==nativeBlind and aggregate.school=='illusion')
    assert(aggregate.name==selector.name and aggregate.description==locale[penalty.descriptionKey])
    assert(aggregate.baseCost==0 and aggregate.hasMagnitude and aggregate.hasDuration and not aggregate.harmful)
    assert(aggregate.onSelf and aggregate.onTouch and aggregate.onTarget and aggregate.unreflectable)
    assert(not aggregate.hasAttribute and not aggregate.hasSkill and not aggregate.isAppliedOnce
        and not aggregate.nonRecastable and not aggregate.casterLinked)
    assert(not aggregate.allowsSpellmaking and not aggregate.allowsEnchanting)
    for _,payload in ipairs({def.humanoidPayloadId,def.creaturePayloadId})do
        local private=assert(content.spells.records[payload])
        assert(private.cost==0 and private.alwaysSucceedFlag and not private.isAutocalc and not private.starterSpellFlag)
        assert(#private.effects==1 and private.effects[1].id==def.markerEffectId)
        assert(private.effects[1].range==content.RANGE.Self and private.effects[1].area==0 and private.effects[1].duration==20)
        assert(private.effects[1].magnitudeMin==1 and private.effects[1].magnitudeMax==1 and not catalog.get(payload))
    end
    local projectile=assert(content.spells.records[id..'_projectile'])
    local effect=assert(content.magicEffects.records[id..'_projectile_visual'])
    assert(effect.template==nativeBlind and effect.speed==1.3*1.5 and effect.unreflectable)
    assert(not effect.harmful and not effect.hasDuration and not effect.hasMagnitude)
    assert(effect.onTarget and not effect.onTouch and not effect.onSelf)
    assert(not effect.allowsSpellmaking and not effect.allowsEnchanting and effect.baseCost==0)
    assert(projectile.cost==0 and projectile.alwaysSucceedFlag and not projectile.starterSpellFlag)
    assert(#projectile.effects==1 and projectile.effects[1].id==id..'_projectile_visual')
    assert(projectile.effects[1].range==content.RANGE.Target and projectile.effects[1].duration==0)
    assert(projectile.effects[1].magnitudeMin==0 and projectile.effects[1].magnitudeMax==0)
    for _,record in pairs(content.spells.records)do
        for _,effect in ipairs(record.effects)do
            assert(effect.id~='blind' and effect.id~=penalty.effectId,'native or aggregate gameplay payload leaked into SPELL')
        end
    end
end
assert(content.magicEffects.records.blind==nativeBlind and nativeBlind.harmful
    and nativeBlind.baseCost==3 and nativeBlind.speed==1.3 and not nativeBlind.template)
assert(content.magicEffects.records.reflect==nativeReflect and not nativeReflect.template and nativeReflect.baseCost==10)

-- Exercise MWE's public effect registration instead of patching its data.
local mwe=read('scripts/Requiem/magic_window_extender_integration.lua')
local idBody=assert(mwe:match('(local function customPercentEffectIds%b().-)\nlocal function findPercentMagnitudeType'))
local typeBody=assert(mwe:match('(local function findPercentMagnitudeType%b().-)\n%-%- Keep percentage'))
local registerBody=assert(mwe:match('(local function registerPercentEffectsForMweList%b().-)\n%-%- MWE'))
local registrations={}
local chunk=assert(loadstring(idBody..'\n'..typeBody..'\n'..registerBody..'\nreturn registerPercentEffectsForMweList'))
setfenv(chunk,setmetatable({magicIcons=require('scripts.Requiem.magic_icons'),balance=cfg,core={magic={effects={records=content.magicEffects.records}}},
    requiemDebugEnabled=function()return false end},{__index=_G}))
local registerMetadata=chunk()
local window={Constants={Magic={MagnitudeDisplayType={PERCENTAGE='percent'}}},
    Spells={registerEffect=function(record)assert(not registrations[record.id]);registrations[record.id]=record end}}
local count,reason=registerMetadata(window)
assert(count==1 and reason=='PERCENTAGE')
local metadata=assert(registrations[penalty.effectId])
assert(metadata.name==content.magicEffects.records[penalty.effectId].name and metadata.school=='illusion'
    and metadata.hasDuration and metadata.hasMagnitude and metadata.magnitudeType=='percent' and not metadata.isAppliedOnce)
local absent=registerMetadata({Constants=window.Constants});assert(absent==0)
local missingType=registerMetadata({Constants={Magic={MagnitudeDisplayType={}}},Spells=window.Spells});assert(missingType==0)

-- Preflight failures must leave selector, private payloads, visual and custom
-- aggregate absent. Native template preservation is checked above.
content.magicEffects.records={reflect=nativeReflect};content.spells.records={}
local ok,reason=register(meta);assert(not ok and reason=='native-control-template-missing')
assert(next(content.spells.records)==nil and not content.magicEffects.records[penalty.effectId])
content.magicEffects.records={blind=nativeBlind,reflect=nativeReflect}
cfg.illusion.blindPenalty=nil
ok,reason=register(meta);assert(not ok and reason=='blind-penalty-definition-missing')
assert(next(content.spells.records)==nil and not content.magicEffects.records[def.markerEffectId])
cfg.illusion.blindPenalty=penalty
print('PASS: Apprentice Blindness uses the common aimed release and inert lifetime; owned percentage is custom metadata only, no native Blind/Reflect or aggregate SPELL payload')
print('PASS: RU/EN weapon miss chance, vision range, fixed strength, resistance, hearing and XP text fits58; Visual perk names Blindness; supported MWE percentage API is guarded')
print('PASS: one public catalog entry, no scroll, starter133/Illusion21 and +50000 carry preserved; template/config preflight fails before records mutate')
