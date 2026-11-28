-- Real Charm content registration and shared catalog/profile presentation.
-- Mocked record APIs do not establish native disposition or dialogue behavior.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local cfg=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local presentation=require('scripts.Requiem.spell_presentation')
local id='requiem_illusion_charm_touch'
local def=assert(cfg.illusion.controls[id])
local meta=assert(catalog.get(id))
assert(def.kind=='charm' and def.slot=='charm' and def.npcOnly and def.onlyOutOfCombat)
assert(def.family=='emotions' and def.familyPerkKey=='emotional_manipulation')
assert(def.requiredEmpowerPerk=='requiem.illusion.emotional_manipulation')
assert(def.basePower==20 and def.durationSeconds==60 and def.baseCost==30 and def.wardPower==30)
assert(def.preparationSeconds==.5 and def.xpPerSecond==.1 and not def.breakOnDamage)
assert(def.empoweredPowerMultiplier==2 and def.empoweredCostMultiplier==1.5)
assert(not def.durationScaling and not def.impactArea and not def.nativeKnockout)
assert(def.inertPayload and def.nativeMagnitude==1 and def.markerHasMagnitude==false)
assert(def.markerEffectId=='requiem_illusion_charm_lifetime' and def.humanoidEffectId==def.markerEffectId)
assert(def.templateEffectId=='charm' and def.vfxEffectId=='charm')
assert(def.humanoidPayloadId==id..'_humanoid' and not def.creaturePayloadId and not def.creatureEffectId)
assert(meta.school=='illusion' and meta.rank=='apprentice' and meta.lifetime=='timed')
assert(meta.tags.illusionControl and meta.tags.illusionFamily=='emotions' and meta.tags.target=='touch')
assert(presentation.get(id)==meta and not catalog.get(def.humanoidPayloadId))
local profile=assert(profiles.get(id))
assert(profile.type=='release' and profile.delivery=='touch' and profile.targetEffect=='mental-control')
assert(profile.releaseExecutor=='targeted-direct' and profile.animationProfile=='boundWeapon')
assert(profile.prepareTime==.5 and profile.effectTimeXp and profile.quickCast.enabled)
assert(profile.empowered.requiredPerk==def.requiredEmpowerPerk and profile.empowered.magickaMultiplier==1.5)
assert(profile.invalidCategoryMessage=='IllusionCharmNpcOnly')
assert(profile.resultReasonMessages['target-in-combat']=='IllusionCharmInCombat')
local learned=0
for _,entry in ipairs(catalog.implemented())do if entry.id==id then learned=learned+1 end end
assert(learned==1 and #catalog.implemented()+#cfg.magic.alteration.testBootstrap.additionalSpellIds==131)
assert(cfg.magic.alteration.testBootstrap.enabled and cfg.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)

local source=read('scripts/Requiem/content.lua')
local body=assert(source:match('(local function registerCuratedIllusionSpell%b().-)\nlocal function registerCuratedAlterationSpell'))
local nativeCharm={id='charm',school='illusion',harmful=false,hasMagnitude=true,hasDuration=true,baseCost=5}
local nativeReflect={id='reflect',school='mysticism',harmful=false,baseCost=10}
local content={magicEffects={records={charm=nativeCharm,reflect=nativeReflect}},
    spells={records={},TYPE={Spell='spell'}},RANGE={Self=0,Touch=1,Target=2}}
local locale
local env=setmetatable({balance=cfg,content=content,LPreferred=function(key)return assert(locale[key],key)end},
    {__index=_G})
local loader=assert(loadstring(body..'\nreturn registerCuratedIllusionSpell'));setfenv(loader,env)
local register=loader()
local localeKeys={def.nameKey,def.descriptionKey,def.normalMechanicsKey,def.empoweredMechanicsKey,
    def.scalingMechanicsKey,def.resistanceMechanicsKey,def.scopeMechanicsKey,def.experienceMechanicsKey,
    def.resistedMessage,def.strongerMessage,def.invalidCategoryMessage,def.outOfCombatMessage,
    'PerkIllusionEmotionalManipulationDescription'}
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
            return assert(({power='80',duration='60',percent='100',skill='100'})[parameter],key..' unexpected parameter')
        end)
        for line in text:gmatch('[^\n]+')do
            local _,length=line:gsub('[^\128-\191]','');assert(length<=58,key..' overflow '..line)
        end
    end
    assert(register(meta))
    local selector=assert(content.spells.records[id])
    assert(selector.name==(lang=='ru' and 'Очарование' or 'Charm') and selector.cost==30)
    assert(selector.alwaysSucceedFlag and not selector.isAutocalc and not selector.starterSpellFlag)
    assert(#selector.effects==1 and selector.effects[1].id==def.markerEffectId)
    assert(selector.effects[1].range==content.RANGE.Touch and selector.effects[1].area==0)
    assert(selector.effects[1].duration==60 and selector.effects[1].magnitudeMin==1 and selector.effects[1].magnitudeMax==1)
    local marker=assert(content.magicEffects.records[def.markerEffectId])
    assert(marker.template==nativeCharm and marker.school=='illusion' and marker.baseCost==0)
    assert(marker.name==selector.name and marker.description==locale[def.descriptionKey])
    assert(marker.hasDuration and not marker.hasMagnitude and not marker.harmful)
    assert(marker.onSelf and marker.onTouch and not marker.onTarget and marker.unreflectable)
    assert(not marker.hasAttribute and not marker.hasSkill and not marker.isAppliedOnce and not marker.casterLinked)
    assert(not marker.nonRecastable and not marker.allowsSpellmaking and not marker.allowsEnchanting)
    local private=assert(content.spells.records[def.humanoidPayloadId])
    assert(private.cost==0 and private.alwaysSucceedFlag and not private.isAutocalc and not private.starterSpellFlag)
    assert(#private.effects==1 and private.effects[1].id==def.markerEffectId)
    assert(private.effects[1].range==content.RANGE.Self and private.effects[1].area==0 and private.effects[1].duration==60)
    assert(private.effects[1].magnitudeMin==1 and private.effects[1].magnitudeMax==1)
    assert(not content.spells.records[id..'_creature'] and not content.spells.records[id..'_projectile'])
    assert(not content.magicEffects.records[id..'_projectile_visual'])
    assert(not catalog.get(def.markerEffectId) and not catalog.get(def.humanoidPayloadId))
end
assert(content.magicEffects.records.charm==nativeCharm and nativeCharm.hasMagnitude and nativeCharm.baseCost==5)
assert(content.magicEffects.records.reflect==nativeReflect and not nativeReflect.template and nativeReflect.baseCost==10)
content.magicEffects.records={reflect=nativeReflect};content.spells.records={}
local registered,reason=register(meta)
assert(not registered and reason=='native-control-template-missing')
assert(next(content.spells.records)==nil and not content.magicEffects.records[def.markerEffectId])
print('PASS: Apprentice NPC-only Touch Charm; inert60s source, no native Charm payload or creature/carrier; shared profiles/catalog/starter131 and carry retained')
print('PASS: RU/EN disposition bonus/Emotion/XP/eligibility text and placeholders fit58; missing native Charm template fails before registration; native Charm/Reflect untouched')
