-- Sound reuses shared mental projectile content and an inert lifetime marker.
-- Mocked records do not establish native audio audibility or cast timing.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local cfg=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local presentation=require('scripts.Requiem.spell_presentation')
local id='requiem_illusion_sound_target'
local def=assert(cfg.illusion.controls[id])
local meta=assert(catalog.get(id))
assert(def.kind=='sound' and def.slot=='sound' and not def.durationScaling)
assert(def.delivery=='projectile' and def.projectileSpeedMultiplier==1.5 and def.projectileAim=='reticle')
assert(def.projectileCommitOnLaunch and def.deferTargetCost and not def.impactArea)
assert(def.family=='hearing' and def.familyPerkKey=='acoustic_manipulation')
assert(def.requiredEmpowerPerk=='requiem.illusion.acoustic_manipulation')
assert(def.basePower==50 and def.durationSeconds==20 and not def.maxDurationSeconds)
assert(def.empoweredPowerMultiplier==2 and not def.empoweredDurationMultiplier)
assert(def.baseCost==35 and def.wardPower==35 and def.preparationSeconds==.5)
assert(def.empoweredCostMultiplier==1.5 and def.xpPerSecond==.1 and not def.breakOnDamage)
assert(not def.onlyOutOfCombat and not def.npcOnly and not def.nativeKnockout and def.inertPayload)
assert(def.markerEffectId=='requiem_illusion_sound_lifetime' and def.humanoidEffectId==def.markerEffectId
    and def.creatureEffectId==def.markerEffectId)
assert(def.nativeMagnitude==1 and def.markerHasMagnitude==false)
assert(def.templateEffectId=='sound' and def.vfxEffectId=='sound')
assert(def.humanoidPayloadId==id..'_humanoid' and def.creaturePayloadId==id..'_creature')
assert(meta.school=='illusion' and meta.rank=='apprentice' and meta.lifetime=='timed')
assert(meta.tags.illusionControl and meta.tags.illusionFamily=='hearing' and meta.tags.target=='target')
assert(presentation.get(id)==meta and not catalog.get(def.markerEffectId))
local profile=assert(profiles.get(id))
assert(profile.type=='release' and profile.delivery=='projectile' and profile.targetEffect=='mental-control')
assert(profile.releaseExecutor=='targeted-direct' and profile.animationProfile=='boundWeapon')
assert(profile.prepareTime==.5 and profile.effectTimeXp and profile.quickCast.enabled)
assert(profile.projectileCommitOnLaunch and profile.deferTargetCost and profile.projectileAim=='reticle')
assert(profile.empowered.requiredPerk==def.requiredEmpowerPerk and profile.empowered.magickaMultiplier==1.5)
assert(profile.invalidCategoryMessage=='IllusionControlLivingOnly')
assert(profile.resultReasonMessages.resisted==def.resistedMessage)
assert(profile.resultReasonMessages['stronger-active']==def.strongerMessage)
local acoustic=cfg.perks.illusion.acoustic_manipulation
assert(acoustic.minimumBaseSkill==25 and acoustic.powerBonusAtSkill100==1 and acoustic.durationBonusAtSkill100==1)
assert(acoustic.upkeepReductionAtSkill100==.25 and acoustic.scalingSkillCap==100)
local muffle=cfg.illusion.spells.requiem_illusion_muffle
assert(muffle.normalMagnitude==50 and muffle.empoweredMagnitude==100 and muffle.baseUpkeepPerSecond==1)
assert(cfg.illusion.soundLoop.soundId=='requiem_illusion_sound_loop')
assert(cfg.illusion.soundLoop.volume==.6 and cfg.illusion.soundLoop.pitch==1)
local learned,illusion=0,0
for _,entry in ipairs(catalog.implemented())do
    if entry.id==id then learned=learned+1 end
    if entry.school=='illusion' then illusion=illusion+1 end
end
assert(learned==1 and illusion==21)
assert(#catalog.implemented()+#cfg.magic.alteration.testBootstrap.additionalSpellIds==131)
assert(cfg.magic.alteration.testBootstrap.enabled and cfg.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
assert(cfg.illusion.controls.requiem_illusion_blind_target)
for _,scroll in pairs(cfg.channelScrolls.catalog)do
    assert(scroll.spellId~=id,'Sound scroll was not part of this slice')
end

local source=read('scripts/Requiem/content.lua')
local body=assert(source:match('(local function registerCuratedIllusionSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local carrier=assert(source:match('(local function registerProjectileCarrier%b().-)\nlocal function registerCuratedRestorationSpell'))
local nativeSound={id='sound',school='illusion',harmful=true,hasMagnitude=true,hasDuration=true,baseCost=5,speed=1.3}
local nativeReflect={id='reflect',school='mysticism',harmful=false,baseCost=10}
local content={magicEffects={records={sound=nativeSound,reflect=nativeReflect}},
    spells={records={},TYPE={Spell='spell'}},RANGE={Self=0,Touch=1,Target=2}}
-- Execute the actual LOAD alias declaration. Template copying is native;
-- this fixture verifies exact source identity and absence of asset overrides.
local nativeLoop={id='magic sound',fileName='sound/fx/original_fixture.wav',volume=.42,minRange=8,maxRange=81}
content.sounds={records={['magic sound']=nativeLoop}}
local aliasBody=assert(source:match('(content%.sounds%.records%[balance%.illusion%.soundLoop%.soundId%]%s*=%b{})'))
local aliasLoader=assert(loadstring(aliasBody));setfenv(aliasLoader,{balance=cfg,content=content});aliasLoader()
local alias=assert(content.sounds.records[cfg.illusion.soundLoop.soundId])
assert(alias.template==nativeLoop and not alias.fileName and not alias.volume and not alias.minRange and not alias.maxRange)
local fields=0;for _ in pairs(alias)do fields=fields+1 end;assert(fields==1)
assert(content.sounds.records['magic sound']==nativeLoop and nativeLoop.fileName=='sound/fx/original_fixture.wav'
    and nativeLoop.volume==.42 and nativeLoop.minRange==8 and nativeLoop.maxRange==81 and not nativeLoop.template)
local locale
local env=setmetatable({balance=cfg,content=content,LPreferred=function(key)return assert(locale[key],key)end},
    {__index=_G})
local loader=assert(loadstring(carrier..'\n'..body..'\nreturn registerCuratedIllusionSpell'));setfenv(loader,env)
local register=loader()
local localeKeys={def.nameKey,def.descriptionKey,def.normalMechanicsKey,def.empoweredMechanicsKey,
    def.scalingMechanicsKey,def.resistanceMechanicsKey,def.scopeMechanicsKey,def.experienceMechanicsKey,
    def.resistedMessage,def.strongerMessage,'PerkIllusionAcousticManipulationDescription'}
local placeholders={}
for _,lang in ipairs({'ru','en'})do
    locale={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not locale[key],'duplicate locale '..key)
        locale[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    for _,key in ipairs(localeKeys)do
        local text=assert(locale[key],lang..' missing '..key)
        local parameters={}
        for parameter in text:gmatch('{([%w_]+)}')do parameters[parameter]=true end
        if placeholders[key] then
            for parameter in pairs(parameters)do assert(placeholders[key][parameter],key..' EN-only placeholder')end
            for parameter in pairs(placeholders[key])do assert(parameters[parameter],key..' RU-only placeholder')end
        else placeholders[key]=parameters end
        text=text:gsub('{([%w_]+)}',function(parameter)
            return assert(({power='200',duration='20',percent='100',skill='100'})[parameter],key..' unexpected parameter')
        end)
        for line in text:gmatch('[^\n]+')do
            local _,length=line:gsub('[^\128-\191]','');assert(length<=58,key..' overflow '..line)
        end
    end
    assert(register(meta))
    local selector=assert(content.spells.records[id])
    assert(selector.name==(lang=='ru' and 'Шум' or 'Sound') and selector.cost==35)
    assert(selector.alwaysSucceedFlag and not selector.isAutocalc and not selector.starterSpellFlag)
    assert(#selector.effects==1 and selector.effects[1].id==def.markerEffectId)
    assert(selector.effects[1].range==content.RANGE.Target and selector.effects[1].area==0)
    assert(selector.effects[1].duration==20 and selector.effects[1].magnitudeMin==1 and selector.effects[1].magnitudeMax==1)
    local marker=assert(content.magicEffects.records[def.markerEffectId])
    assert(marker.template==nativeSound and marker.school=='illusion' and marker.baseCost==0)
    assert(marker.name==selector.name and marker.description==locale[def.descriptionKey])
    assert(marker.hasDuration and not marker.hasMagnitude and not marker.harmful)
    assert(not marker.onSelf and not marker.onTouch and marker.onTarget and marker.unreflectable)
    assert(not marker.hasAttribute and not marker.hasSkill and not marker.isAppliedOnce and not marker.casterLinked)
    assert(not marker.nonRecastable and not marker.allowsSpellmaking and not marker.allowsEnchanting)
    for _,payload in ipairs({def.humanoidPayloadId,def.creaturePayloadId})do
        local private=assert(content.spells.records[payload])
        assert(private.cost==0 and private.alwaysSucceedFlag and not private.isAutocalc and not private.starterSpellFlag)
        assert(#private.effects==1 and private.effects[1].id==def.markerEffectId)
        assert(private.effects[1].range==content.RANGE.Self and private.effects[1].area==0 and private.effects[1].duration==20)
        assert(private.effects[1].magnitudeMin==1 and private.effects[1].magnitudeMax==1)
        assert(not catalog.get(payload))
    end
    local projectile=assert(content.spells.records[id..'_projectile'])
    local visual=assert(content.magicEffects.records[id..'_projectile_visual'])
    assert(visual.template==nativeSound and visual.speed==1.3*1.5 and visual.unreflectable)
    assert(not visual.harmful and not visual.hasDuration and not visual.hasMagnitude)
    assert(visual.onTarget and not visual.onTouch and not visual.onSelf)
    assert(not visual.allowsSpellmaking and not visual.allowsEnchanting and visual.baseCost==0)
    assert(projectile.cost==0 and projectile.alwaysSucceedFlag and not projectile.starterSpellFlag)
    assert(#projectile.effects==1 and projectile.effects[1].id==id..'_projectile_visual')
    assert(projectile.effects[1].range==content.RANGE.Target and projectile.effects[1].duration==0)
    assert(projectile.effects[1].magnitudeMin==0 and projectile.effects[1].magnitudeMax==0)
    assert(not catalog.get(id..'_projectile') and not catalog.get(id..'_projectile_visual'))
end
assert(content.magicEffects.records.sound==nativeSound and nativeSound.harmful
    and nativeSound.baseCost==5 and nativeSound.speed==1.3 and not nativeSound.template)
assert(content.magicEffects.records.reflect==nativeReflect and not nativeReflect.template and nativeReflect.baseCost==10)
content.magicEffects.records={reflect=nativeReflect};content.spells.records={}
local registered,reason=register(meta)
assert(not registered and reason=='native-control-template-missing')
assert(next(content.spells.records)==nil and not content.magicEffects.records[def.markerEffectId])
assert(not content.magicEffects.records[id..'_projectile_visual'])
print('PASS: Apprentice projectile Sound, inert public selector/carrier and separate NPC/Creature lifetime sources without native Sound mechanics; native Sound/Reflect untouched')
print('PASS: original magic sound record is the exact alias template without sample/volume/range overrides; shared profiles/catalog/starter131 and carry retained')
print('PASS: RU/EN cast slowing/Acoustic/fixed lifetime/items/audio/XP/crime text fits58 with matching parameters; missing template fails before mutation')
