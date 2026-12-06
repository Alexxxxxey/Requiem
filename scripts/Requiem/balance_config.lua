-- GLOBAL and actor consumers use their container's static data owner.
-- LOAD, MENU and item contexts construct the canonical data below.
do
    local ok, interfaces = pcall(require, 'openmw.interfaces')
    local owner = ok and interfaces.RequiemStaticData
    if owner then return owner.getBalance() end
end

-- Requiem internal balance configuration.
--
-- This is intentionally NOT a user-facing settings file. Values that we may
-- want to rebalance during development should live here instead of being
-- scattered through gameplay/UI scripts.

local standingFloorOffset = 1 -- OpenMW rests the actor's feet one unit above supporting collision.

-- Display-only equipment properties. These keys never grant a gameplay effect
-- or a learnable enchantment; their values are localized short world captions.
local itemWorldSummary = {descriptionRecipients={
    fearThenCourage='victim',frenzy='victim',razorExecution='victim',
    scourgeBanish='victim',aurielSunburst='victim',staggerForce='victim',
    powerKnockdown='victim',slashingPenetration='victim',
},intrinsicItems={
    -- This hammer has an intrinsic physical property and no magical payload.
    -- The generated ENAM is presentation only; Impact remains its sole owner.
    {recordId='dwarven_hammer_volendrung',kind='weapon',nativeType=4,
        enchantmentId='requiem_volendrung_summary_en'},
},descriptionKeys={
    blockMirror='ItemSummaryBlockingReflection',
    equippedMagicResistance='ItemSummaryEquippedMagicResistance',
    equippedFireResistance='ItemSummaryEquippedFireResistance',
    staggerForce='ItemSummaryStaggerForce',
    powerKnockdown='ItemSummaryPowerKnockdown',
    fearThenCourage='ItemSummaryFearThenCourage',
    frenzy='ItemSummaryFrenzy',
    slashingPenetration='ItemSummarySlashingPenetration',
    razorExecution='ItemSummaryRazorExecution',
    scourgeBanish='ItemSummaryScourgeBanish',
    aurielSunburst='ItemSummaryAurielSunburst',
    ItemSummaryActiveChrysamereHealing='ItemSummaryActiveChrysamereHealing',
    ItemSummaryActiveChrysamereFireResistance='ItemSummaryActiveChrysamereFireResistance',
    ItemSummaryActiveShadowSpeed='ItemSummaryActiveShadowSpeed',
    ItemSummaryActiveHasedokiPhysicalProtection='ItemSummaryActiveHasedokiPhysicalProtection',
    ItemSummaryActiveBoundArmorMagicResistance='ItemSummaryActiveBoundArmorMagicResistance',
    ItemSummaryActiveBoundArmorAbsorption='ItemSummaryActiveBoundArmorAbsorption',
    ItemSummaryActiveBoundArmorShockResistance='ItemSummaryActiveBoundArmorShockResistance',
    ItemSummaryActiveAshamanuCommonCure='ItemSummaryActiveAshamanuCommonCure',
    ItemSummaryActiveAshamanuBlightCure='ItemSummaryActiveAshamanuBlightCure',
}}

-- Mining finds use the same input identities as forge grinding; no duplicate
-- gemstone registry or extra content records. Numeric weights/counts live here.
local gemstoneQuality = { flawlessPercent = 10, flawlessValueMultiplier = 2 }
local miningGemInputs = {}
for _,gem in ipairs(require('scripts.Requiem.gem_powder_catalog').powders) do
    miningGemInputs[gem.key] = gem
end
local function miningGem(key,weight)
    local gem = assert(miningGemInputs[key], 'Unknown mining gemstone: '..key)
    return {id=gem.inputId, flawlessId=gem.flawlessId,
        weight=weight,count=1}
end

local commonMetalGemFinds = {chance=0.01,items={miningGem('garnet',50),
    miningGem('onyx',30),miningGem('jade',20)}}

local EMPOWERED_MAGICKA_MULTIPLIER = 1.5 -- shared normal/empowered casting cost
local restorationHealing = { -- TEST / NOT FINAL; ordinary healing is living-only.
    livingOnly=true,
    apprenticeReleasePreparationSeconds=0.30,
    adeptReleasePreparationSeconds=0.45,
    expertReleasePreparationSeconds=0.60,
    healSelf1={spellId='requiem_rest_heal_self_1',healthPerSecond=10,
        baseUpkeepPerSecond=5,preparationSeconds=0.30},
    healSelf2={spellId='requiem_rest_heal_self_2',restoreHealth=40,baseCost=40,
        mechanicsKey='RestorationHealSelfIIMechanics'},
    healingTouch1={spellId='requiem_rest_healing_touch_1',healthPerSecond=5,
        baseUpkeepPerSecond=2,preparationSeconds=0.30},
    healingAura1={spellId='requiem_rest_healing_aura_1',healthPerSecond=0.2,
        touchSpellId='requiem_rest_healing_aura_1_touch',touchBaseCost=50,
        durationSeconds=1200,baseCost=40,preparationSeconds=0.30,
        markerEffectId='requiem_rest_healing_aura_marker',
        family='restorationHealingAura',familyStrength=1,
        mechanicsKey='RestorationHealingAuraMechanics',
        touchMechanicsKey='RestorationHealingAuraTouchIMechanics'},
    healingAura2={spellId='requiem_rest_healing_aura_2',healthPerSecond=2.0,
        touchSpellId='requiem_rest_healing_aura_2_touch',touchBaseCost=125,
        durationSeconds=1200,baseCost=100,
        markerEffectId='requiem_rest_healing_aura_2_marker',
        family='restorationHealingAura',familyStrength=2,
        mechanicsKey='RestorationHealingAuraIIMechanics',
        touchMechanicsKey='RestorationHealingAuraTouchIIMechanics'},
}
local restorationPanacea = { -- Scroll-only combination of the existing Touch cures.
    spellId='requiem_rest_panacea_touch',preparationSeconds=0.30,
    cureSpellIds={'requiem_rest_cure_common_touch','requiem_rest_cure_blight_touch','requiem_rest_cure_poison_touch'},
}
local restorationDiseaseCure = { -- TEST / NOT FINAL; native disease categories remain authoritative.
    common={rank='apprentice',effectId='curecommondisease',
        selfId='requiem_rest_cure_common',touchId='requiem_rest_cure_common_touch',
        selfCost=15,touchCost=15},
    blight={rank='adept',effectId='cureblightdisease',
        selfId='requiem_rest_cure_blight',touchId='requiem_rest_cure_blight_touch',
        selfCost=100,touchCost=100},
    preparationSeconds=0.30,
}
local restorationPoisonCure = { -- TEST / NOT FINAL; native Cure Poison, no protection or healing.
    effectId='curepoison',selfId='requiem_rest_cure_poison',touchId='requiem_rest_cure_poison_touch',
    selfRank='apprentice',touchRank='adept',selfCost=25,touchCost=75,
    selfPreparationSeconds=restorationHealing.apprenticeReleasePreparationSeconds,
    touchPreparationSeconds=restorationHealing.adeptReleasePreparationSeconds,
    testFixture={ -- Temporary test spell; actor auto-spawn is explicitly opt-in.
        enabled=true,autoSpawn=false,spellId='requiem_test_poison_self',targetRecordId='arrille',
        spawnForward=100,targetHealth=300,poisonMagnitude=1,poisonDurationSeconds=120,
    },
}
local restorationPoisonProtection = { -- TEST / NOT FINAL; native Resist Poison source.
    protection1={spellId='requiem_rest_protection_poison_1',rank='apprentice',
        empoweredRecordId='requiem_rest_protection_poison_1_empowered',
        bonusPercent=15,durationSeconds=3600,baseCost=200,preparationSeconds=0.30,
        family='restorationPoisonProtection',familyStrength=1},
}
local restorationEmpowerment = { -- TEST / NOT FINAL; shared Restoration empowered cast.
    magnitudeMultiplier=2.0,magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER,
}
local function restorationEmpoweredProfile()
    return {enabled=true,requiredPerk='requiem.restoration.empowered_casting',
        magnitudeMultiplier=restorationEmpowerment.magnitudeMultiplier,
        magickaMultiplier=restorationEmpowerment.magickaMultiplier,
        upkeepMultiplier=restorationEmpowerment.magickaMultiplier}
end
local restorationPerks = { -- TEST / NOT FINAL; all special-perk magnitudes.
    focusedMind={minimumBaseSkill=25,percentMagickaRegenMultiplier=1.50},
    improvedHealing={minimumBaseSkill=25,healingPowerPerSkillPercent=0.25},
    respite={staminaToHealingRatio=1.0},
    exorcism={minimumBaseSkill=75,sunPowerPerSkillPercent=0.25},
}

-- TEST / NOT FINAL: one non-elemental resource-transfer stream, two power profiles.
local mysticismAbsorbMagicka = {
    spellId='requiem_absorb_magicka',staffSpellId='requiem_magnus_absorb_magicka',
    magickaPerSecond=40,staffMagickaPerSecond=150,upkeepPerSecond=10,
    rangeFeet=100,tickInterval=0.10,prepareTime=0.60,
    beamScale=0.45,beamPoints=12,beamVisualInterval=0.05,
}

-- TEST / NOT FINAL: equipped Vampiric Ring feeds the common Cloak owner.
local vampiricAura = {
    recordId='ring_vampiric_unique',enchantmentId='requiem_ring_vampiric_en',
    recordIds={'ring_vampiric_unique'},sourceKind='clothing',sourceType=8,
    slots={'LeftRing','RightRing'},
    markerEffectId='requiem_vampiric_aura',hitSpellId='requiem_vampiric_aura_tick',
    healthDps=5,effect='absorbhealth',damageType='magic',wearerVisual=false,
    resistance='resistmagicka',weakness='weaknesstomagicka',transferResource='health',wardBypass=true,
}

-- TEST / NOT FINAL: a second equipped provider in the common Cloak owner.
-- Poison damages hostile targets only; it never transfers Health to the wearer.
local ebonyMailAura = {
    recordId='ebon_plate_cuirass_unique',recordIds={'ebon_plate_cuirass_unique','ebon_plate_cuirass_unique_x'},
    sourceKind='armor',sourceType=1,slots={'Cuirass'},
    enchantmentId='requiem_cuirass_ebony_en',markerEffectId='requiem_ebony_mail_aura',
    hitSpellId='requiem_ebony_mail_aura_tick',healthDps=5,effect='poison',damageType='poison',
    resistance='resistpoison',weakness='weaknesstopoison',wardBypass=true,wearerVisual=false,
}

-- TEST / NOT FINAL: held-shield powers reuse Guard and owned health transfer.
local blockingItems = {receiptTtl=2,recentReceiptLimit=256,profiles={
    eleidon={recordId='towershield_eleidon_unique',
        recordIds={'towershield_eleidon_unique','towershield_eleidon_unique_x'},enchantmentId='requiem_shield_eleidon_en',
        markerEffectId='requiem_guard_healing',healingPerSecond=5},
    goblin={recordId='goblin_shield_durgok_uni',enchantmentId='requiem_shield_goblin_en',
        healingPerSecond=1},
    darksun={recordId='darksun_shield_unique',enchantmentId='requiem_shield_darksun_en',
        markerEffectId='requiem_guard_fatigue_restore',fatiguePerSecond=5},
    bloodFeast={recordId='blood_feast_shield',enchantmentId='requiem_shield_bloodfeast_en',
        markerEffectId='requiem_guard_health_absorb',lifeSteal=5,
        hitSpellId='requiem_shield_bloodfeast_hit',damageType='magic',
        transferResource='health',wardBypass=true,effect='absorbhealth'},
}}

-- Equipped sources reuse the common equipment-aware casting gesture.
local staffSelfAnimation={profile='boundWeapon',mode='staffPrepared'}

-- TEST / NOT FINAL: original Demon/Devil/Fiend weapon imitations share15 uses.
-- Tanto has a smaller reserve/expense; other forms retain the reviewed bow
-- reserve. Price-only rows feed the existing equipment economy below.
local boundWeaponItemBalance={maxCharge=300,chargeCost=20,durationSeconds=60}
local boundWeaponItemTypes={
    tanto={spellType='dagger',boundItemId='requiem_bound_tanto',
        nameKey='BoundTantoName',marker='bounddagger',group='weapononehand',
        value=1000,maxCharge=150,chargeCost=10},
    katana={spellType='longsword',boundItemId='requiem_bound_katana',
        nameKey='BoundKatanaName',marker='boundlongsword',group='weapononehand',value=1500},
    -- Demon Mace is physically Ebony; its price must exceed the ordinary base.
    mace={nameKey='SpellBoundMaceName',marker='boundmace',group='weapononehand',value=3500},
    spear={nameKey='SpellBoundSpearName',marker='boundspear',group='weapontwowide',value=1500},
    battleaxe={nameKey='SpellBoundBattleaxeName',marker='boundbattleaxe',group='weapontwohand',value=1750},
}
local function boundWeaponItem(key,recordId,weaponType)
    local meta=assert(boundWeaponItemTypes[weaponType],weaponType)
    return {key=key,kind='spell',recordId=recordId,
        spellId='requiem_conj_bound_'..(meta.spellType or weaponType),targetSelf=true,
        boundItemId=meta.boundItemId,value=meta.value,
        enchantmentId='requiem_'..key..'_en',maxCharge=meta.maxCharge or boundWeaponItemBalance.maxCharge,
        chargeCost=meta.chargeCost or boundWeaponItemBalance.chargeCost,durationSeconds=boundWeaponItemBalance.durationSeconds,
        markerEffectId='requiem_'..key..'_selector',markerTemplate=meta.marker,
        boundMarkerSpellId='requiem_'..key..'_binding',
        school='conjuration',effectNameKey=meta.nameKey,descriptionKey='BoundWeaponEnchantDescription',
        releaseSound='conjuration hit',animation=staffSelfAnimation,animationHand='right',weaponAnimationGroup=meta.group,
        allowRegisteredTransforms=true,testGrantCount=1}
end

-- TEST / NOT FINAL: fixed contact damage, native charge/cost before the
-- engine's Enchant skill modifier. These are the same native elemental
-- archetypes used by player-created weapons; no second contact owner.
local elementalMeleeTiers={
    weak={damage=5,charge=200,cost=2},
    cruel={damage=10,charge=400,cost=4},
    dire={damage=15,charge=600,cost=6},
    wild={damage=20,charge=800,cost=8},
    strong={damage=25,charge=1000,cost=10},
    banhammer={damage=20,charge=600,cost=6},
    cloudcleaver={damage=25,charge=1000,cost=10},
    redas={damage=25,charge=1000,cost=10},
    stormkiss={damage=30,charge=1000,cost=10},
    fang={damage=35,charge=1000,cost=10},
    iceblade={damage=40,charge=1000,cost=10},
}
local elementalMeleeArchetypes={firedamage='fire_damage',frostdamage='frost_damage',shockdamage='shock_damage'}
local function elementalMeleeProfile(recordId,sourceEnchantmentId,element,tier,protectedReason)
    local power=assert(elementalMeleeTiers[tier],tier)
    return {recordId=recordId,sourceEnchantmentId=sourceEnchantmentId,
        enchantmentId='requiem_elem_'..recordId:gsub('[^%w_]','_')..'_en',
        element=element,tier=tier,damage=power.damage,charge=power.charge,cost=power.cost,
        teaches=assert(elementalMeleeArchetypes[element],element),
        disenchantable=protectedReason==nil,reason=protectedReason or 'reviewed-elemental-weapon'}
end

local function standardStrikeProfile(recordId,sourceEnchantmentId,sourceEffectId,effectId,archetype,tier,sourceCastType)
    local power=assert(elementalMeleeTiers[tier],tier)
    return {recordId=recordId,sourceEnchantmentId=sourceEnchantmentId,
        sourceEffectIds={sourceEffectId},sourceCastType=sourceCastType or 'on_strike',
        enchantmentId='requiem_std_'..recordId:gsub('[^%w_]','_')..'_en',
        tier=tier,charge=power.charge,cost=power.cost,teaches=archetype,
        disenchantable=true,reason='reviewed-standard-weapon',
        effects={{id=effectId,duration=1,magnitude=power.damage}}}
end

local reviewedUniqueMelee=require("scripts.Requiem.unique_melee_enchantments")
local meleeAttackSpeedPercent=10 -- TEST: ordinary weapon haste while equipped.
local function standardSpeedProfile(recordId,sourceEnchantmentId,sourceSkillId)
    return {recordId=recordId,sourceEnchantmentId=sourceEnchantmentId,
        sourceEffectIds={83},sourceEffectRanges={0},sourceSkillIds={sourceSkillId},sourceCastType='on_use',
        enchantmentId='requiem_std_'..recordId:gsub('[^%w_]','_')..'_en',
        trigger='constant',charge=0,cost=0,teaches='attack_speed',
        disenchantable=true,reason='reviewed-standard-weapon',
        effects={{id='requiem_fortify_attack_speed',duration=0,magnitude=meleeAttackSpeedPercent}}}
end

-- Developer-facing logical Requiem enchantment capacity. This is independent of
-- ENCH charge pools, effect strength, soul/perk gates and recipient permission.
-- Every armor part and every weapon subtype of a material shares one value.
local equipmentEnchantmentCapacity = {
    materials = {
        wood=40, bone=60, netch=60, leather=60, nordicfur=60,
        chitin=80, wolf=100, snowwolf=140, dreugh=180, glass=300,
        bonemold=100, bear=120, snowbear=160, orcish=200,
        adamantium=340, indoril=340, stalhrim=800,
        iron=80, nordicIron=100, steel=120, trollbone=160,
        dwemer=220, nordicmail=240, ebony=380, daedric=600,
        silver=140, nordic=240,
    },
    clothing = {
        small={common=60, expensive=120, extravagant=180, exquisite=240},
        robe={common=100, expensive=180, extravagant=260, exquisite=340},
        jewelry={common=80, expensive=140, extravagant=220, exquisite=300},
    },
}

local config = {
    packGuar = {
        price = 300, updateSeconds = 0.5, followDistance = 245, stopDistance = 175,
        repathDistance = 125, runDistance = 550, whistleCooldown = 1.1,
        recallDistance = 3000, arrivalDistance = 760, navSearch = 160,
        retreatDistance = 840, retreatMargin = 160, hitMemorySeconds = 8,
    },
    gameTimeScale = 10, -- Game-world seconds per simulation second.
    -- Offline Reqtificator policy. Generic construction follows the existing
    -- Basic combat tier; this never guesses an unclassified physical material.
    -- Numbers continue to belong to their existing handling/damage owners.
    reqtificator = {
        schemaVersion=1,
        unknownMaterial='basic',
        unknownMaterialState='unknown',
        unknownWeaponHandlingByNativeType={
            [0]='dagger1H', [1]='straightSword1H', [2]='claymore2H',
            [3]='mace1H', [4]='warhammer2H', [5]='staff2H',
            [6]='spear2H', [7]='axe1H', [8]='axe2H',
        },
        unknownWeaponCombatByNativeType={
            [0]='shortBlade1H', [1]='longBlade1H', [2]='longBlade2H',
            [3]='blunt1H', [4]='warhammer2H', [5]='staff2H',
            [6]='spear2H', [7]='axe1H', [8]='axe2H',
        },
        -- Unknown armor/economy/capacity and external enchantments retain their
        -- winning native data until an exact reviewed compatibility rule exists.
        preserveUnknownNativeEnchantment=true,
        preserveUnknownNativeCapacity=true,
        -- Exact authored exceptions to native mass transport. Their gameplay
        -- logical masses retain the existing equipment-economy owner.
        nativeWeightOverrides={tenpaceboots=10,tenpaceboots_x=10},
        -- LOAD rewrites these existing ENCH identities to Requiem effects.
        -- This is ownership metadata, never a second effect/balance definition.
        ownedNativeEnchantments={
            tenpaceboots={kind='armor',nativeType=5,enchantmentId='tenpaceboots_en'},
            tenpaceboots_x={kind='armor',nativeType=5,enchantmentId='tenpaceboots_en'},
            moon_and_star={kind='clothing',nativeType=8,enchantmentId='moon_and_star_en'},
        },
        -- Optional exact-ID mod compatibility rules, additionally scoped to the
        -- first-defining plugin through sourcePlugin. Never localized-name or
        -- record-ID substring inference. Values reference existing owners.
        itemOverrides={},
    },
    -- Inventory-backed left-hand throwing; G or its remappable binding.
    offhandThrowTest = {
        enabled=true,
        testGrantCount=100,
        group='requiemoffhandthrow',
        socketBone='Bip01 L Requiem Throw', -- Own skeleton extension, same KF clock as the arm.
        selectionPollSeconds=0.1,
        -- Mirrors the engine Game setting (default true); no public Lua setting reader.
        enchantedWeaponsAreMagical=true,
        -- Preserve the mirrored native grip. The previous extra 88-degree
        -- turn put the handle along the fingers instead of across their row.
        -- Optional developer calibration remains about the handle centre.
        holdGrip={angleDegrees=0,axis={x=0.05245,y=0.00103,z=-0.99862},
            pivot={x=0,y=-3,z=0}},
        spellId='requiem_offhand_throw_preview',
        effectId='requiem_offhand_throw_preview_visual',
        vfxId='RequiemOffhandThrowPreviewKnife',
        animationSpeed=1.0,
        windupSeconds=0.35,
        timeoutSeconds=3.0,
        cooldownSeconds=0.35,
        aimFeet=200,
        maxOriginDistance=256,
        projectileSpeed=900,
        projectileLifetime=3,
        -- Visual local yaw only: these vanilla meshes point along -Y.
        -- Keep +Y steel knives, sphere darts and radial stars at SFP's default.
        flightModelYawDegrees={
            ['w/w_knife_iron.nif']=180,
            ['w/w_knife_glass.nif']=180,
            ['w/w_dart_steel.nif']=180,
            ['w/w_dart_daedric.nif']=180,
            ['w/w_dart_ebony.nif']=180,
            ['w/w_dart_silver.nif']=180,
        },
        emissionOrigin={
            firstPerson={forward=20,right=-12,down=12},
            thirdPerson={forward=20,right=-16,down=6},
        },
    },
    -- Approved animal baseline; Skyrim Requiem wolf reference, TEST / NOT FINAL.
    -- Native CREA bases are built by tools/build_creature_balance.py. Hound
    -- behavior/animation adapters retain their existing byRecordId settings.
    actorTraits = {
        enabled = true,
        -- Declarative additive tag facts remain in actor_tags. Packages here are
        -- resolved by specificity; no unreviewed undead/Daedra package is granted.
        categoryPackages = {},
        passiveEffects = {
            resistFire={effectId='resistfire',nameKey='ActorTraitResistFireName'},
            resistFrost={effectId='resistfrost',nameKey='ActorTraitResistFrostName'},
            resistShock={effectId='resistshock',nameKey='ActorTraitResistShockName'},
            resistPoison={effectId='resistpoison',nameKey='ActorTraitResistPoisonName'},
            resistMagicka={effectId='resistmagicka',nameKey='ActorTraitResistMagickaName'},
            weaknessFrost={nativeSpellId='weakness frost_60',effectTypeKey='WeaknessToFrost',nameKey='ActorTraitWeaknessFrostName'},
        },
        onHitProcs = {
            alitVenom={spellId='req_animal_poison_alit',effectId='poison',magnitude=3,durationSeconds=5,nameKey='AnimalAlitVenomName'},
            kwamaVenom={spellId='req_animal_poison_kwama',effectId='poison',magnitude=5,durationSeconds=5,nameKey='AnimalKwamaVenomName'},
            netchVenom={spellId='req_animal_poison_netch',effectId='poison',magnitude=10,durationSeconds=5,nameKey='AnimalNetchVenomName'},
            scribParalysis={spellId='req_animal_poison_scrib',effectId='requiem_poison_paralysis',magnitude=1,durationSeconds=4,poisonWitness=true,nameKey='AnimalScribParalysisName'},
            shalkFire={spellId='req_animal_fire_shalk',effectId='firedamage',magnitude=10,durationSeconds=1,nameKey='AnimalShalkFireName'},
        },
        combat={
            heavyPowerGroups={attack3=true,swimattack3=true},
            headStrikeGroups={attack3=true,swimattack3=true},
            runningGroups={attack3=true},
            running={minimumSpeed=120,minimumSeconds=0.30,witnessTtl=0.8,maxSampleGap=0.2,forwardCos=0.7},
            naturalPower={powerPlaybackSpeed=0.40,normalIntervalSeconds=2.4,powerIntervalSeconds=3.2,runupGraceSeconds=0.4,witnessSeconds=5,maximumRunSpeed=1600},
            recentContactLimit=128,
        },
        speciesPackages = {
            rat={},guar={},slaughterfishSmall={},slaughterfish={},cliffRacer={},nixHound={},wolfYoung={},wolf={},mudcrab={},
            wolfSnow={inherits='wolf',passives={resistFrost=50},nativeSpellRemovals={'frostbite','snowshield','weakness fire_50'}},
            wolfRed={inherits='wolf',passives={resistPoison=50},nativeSpellRemovals={'resist magicka_50','resist paralysis'}},
            bear={attack={armorPenetrationPercent=25,knockdownAttackKinds={heavyPower=true}},nativeSpellRemovals={'regenerate [ability]'}},
            bearSnow={inherits='bear',passives={resistFrost=50},nativeSpellRemovals={'frostbite','snowshield','weakness fire_50'}},
            bearBrown={inherits='bear',passives={resistPoison=50},nativeSpellRemovals={'resist magicka_50','resist paralysis'}},
            horker={passives={resistFrost=50},attack={powerStaggerMultiplier=1.5},nativeSpellRemovals={'immune to frost'}},
            bristleback={passives={resistFrost=50,resistPoison=50},attack={knockdownAttackKinds={running=true}},nativeSpellRemovals={'immune to frost','immune to poison','immune to paralysis'}},
            scrib={passives={resistPoison=50},attack={onHit={procId='scribParalysis'}},nativeSpellRemovals={'scrib_paralysis'}},
            kwamaForager={passives={resistPoison=50}},
            -- Native clips have START/Hit/STOP only. Split START→Hit at this
            -- normalized clip position; phase seconds are independent of the
            -- minimum START interval. Total pre-contact time stays0.45/0.6s.
            kwamaWorker={passives={resistPoison=50},attack={nativeCadence={intervalSeconds=1.6,
                windupSeconds=0.30,strikeSeconds=0.15,recoverySeconds=0.35,strikeStartFraction=0.6}}},
            kwamaWarrior={passives={resistPoison=75},attack={nativeCadence={intervalSeconds=1.3,
                windupSeconds=0.42,strikeSeconds=0.18,recoverySeconds=0.50,strikeStartFraction=0.6},
                onHit={procId='kwamaVenom'}},nativeSpellRemovals={'kwama_poison','spark'}},
            kwamaQueen={passives={resistPoison=75}},
            alit={passives={resistPoison=25},attack={naturalPower=true},nativeSpellRemovals={'alit bite'}},
            kagouti={attack={naturalPower=true,powerArmorPenetrationPercent=15,knockdownAttackKinds={headStrike=true}}},
            shalk={passives={resistFire=75,resistPoison=50,weaknessFrost=25},
                attack={nativeCadence={intervalSeconds=2,windupSeconds=0.45},
                    elementalDamage={fire=10,spellId='req_animal_fire_shalk'}},
                nativeSpellRemovals={'immune to fire','weakness frost_60','shalk_firebite'}},
            dreugh={passives={resistPoison=50},attack={armorPenetrationPercent=15}},
            durzogWild={attack={armorPenetrationPercent=10,powerStaggerMultiplier=1.5}},
            durzogTrained={attack={armorPenetrationPercent=15,powerStaggerMultiplier=1.5}},
            durzogWar={attack={armorPenetrationPercent=20,powerStaggerMultiplier=1.5}},
            netchBull={passives={resistPoison=80,resistShock=85},attack={onHit={procId='netchVenom'}},nativeSpellRemovals={'poisonbloom'}},
            netchBetty={inherits='netchBull'},
        },
        -- Ordinary families use the same-named species package. Every reviewed
        -- special family inherits its biological species unless overridden below.
        familySpecies = {
            goodBeast='bear',spiritBear='bear',caenlornWolf='wolf',hroldarWolf='wolf',
            swimmer='horker',corkyGuar='guar',traderGuar='guar',whiteGuar='guar',
            giantNetch='netchBull',rerlasRat='rat',rerlasScrib='scrib',telvanniRat='rat',
            chiefDreugh='dreugh',oldBluefin='slaughterfish',kagoutiLeader='kagouti',
            weakShalk='shalk',weakDurzog='durzogWild',
        },
        variantPackages = { blighted={} },
        individualPackages = {
            ['alit_diseased']={attack={onHit={procId='alitVenom'}}},
            ['alit_blighted']={attack={onHit={procId='alitVenom'}}},
            ['bm_bear_spr_unique']={passives={resistMagicka=25}},
            ['dreugh_koal']={attack={armorPenetrationPercent=25}},
        },
    },
    creatures = {
        animalBalance = { -- Approved exact official animal profiles; TEST / NOT FINAL.
            enabled=true,
            blighted={levelBonus=4,healthMultiplier=1.4,damageMultiplier=1.45},
            families={
                rat={level=1,health=25,fatigue=50,naturalArmor=0,damage=10},
                scrib={level=1,health=30,fatigue=75,naturalArmor=10,damage=10},
                kwamaForager={level=1,health=40,fatigue=80,naturalArmor=10,damage=15},
                kwamaWorker={level=3,health=120,fatigue=150,naturalArmor=40,damage=30},
                kwamaWarrior={level=10,health=300,fatigue=250,naturalArmor=80,damage=65},
                kwamaQueen={level=12,health=600,fatigue=400,naturalArmor=80,damage=0},
                mudcrab={level=2,health=100,fatigue=100,naturalArmor=80,damage=30},
                slaughterfishSmall={level=1,health=40,fatigue=30,naturalArmor=0,damage=15},
                slaughterfish={level=2,health=80,fatigue=50,naturalArmor=0,damage=25},
                cliffRacer={level=4,health=100,fatigue=150,naturalArmor=0,damage=40},
                nixHound={level=2,health=125,fatigue=200,naturalArmor=0,damage=55},
                alit={level=6,health=200,fatigue=250,naturalArmor=0,damage=65},
                guar={level=6,health=250,fatigue=300,naturalArmor=10,damage=0},
                kagouti={level=12,health=450,fatigue=350,naturalArmor=20,damage=90},
                shalk={level=10,health=120,fatigue=250,naturalArmor=30,damage=25},
                dreugh={level=15,health=400,fatigue=350,naturalArmor=100,damage=80},
                durzogWild={level=10,health=350,fatigue=300,naturalArmor=10,damage=80},
                durzogTrained={level=15,health=500,fatigue=350,naturalArmor=10,damage=95},
                durzogWar={level=20,health=650,fatigue=400,naturalArmor=20,damage=110},
                wolfYoung={level=1,health=80,fatigue=150,naturalArmor=0,damage=35},
                wolf={level=2,health=125,fatigue=200,naturalArmor=0,damage=55},
                wolfSnow={level=6,health=150,fatigue=230,naturalArmor=0,damage=65},
                wolfRed={level=6,health=175,fatigue=200,naturalArmor=0,damage=80},
                bear={level=12,health=650,fatigue=400,naturalArmor=20,damage=110},
                bearBrown={level=15,health=700,fatigue=400,naturalArmor=20,damage=120},
                bearSnow={level=20,health=800,fatigue=500,naturalArmor=20,damage=130},
                horker={level=6,health=700,fatigue=250,naturalArmor=0,damage=65},
                bristleback={level=10,health=300,fatigue=250,naturalArmor=20,damage=75},
                netchBull={level=25,health=1500,fatigue=800,naturalArmor=40,damage=90},
                netchBetty={level=30,health=2000,fatigue=1000,naturalArmor=40,damage=110},
                goodBeast={level=15,health=900,fatigue=450,naturalArmor=20,damage=120},
                spiritBear={level=25,health=1200,fatigue=600,naturalArmor=40,damage=150},
                caenlornWolf={level=20,health=800,fatigue=500,naturalArmor=0,damage=95},
                hroldarWolf={level=5,health=175,fatigue=250,naturalArmor=0,damage=65},
                swimmer={level=10,health=900,fatigue=350,naturalArmor=0,damage=75},
                corkyGuar={level=4,health=200,fatigue=250,naturalArmor=10,damage=40},
                traderGuar={level=6,health=300,fatigue=350,naturalArmor=10,damage=50},
                whiteGuar={level=10,health=400,fatigue=400,naturalArmor=10,damage=60},
                giantNetch={level=35,health=2500,fatigue=1200,naturalArmor=60,damage=140},
                rerlasRat={level=3,health=75,fatigue=150,naturalArmor=0,damage=15},
                rerlasScrib={level=3,health=80,fatigue=150,naturalArmor=10,damage=15},
                telvanniRat={level=2,health=35,fatigue=75,naturalArmor=0,damage=10},
                chiefDreugh={level=25,health=1000,fatigue=600,naturalArmor=120,damage=120},
                oldBluefin={level=8,health=250,fatigue=200,naturalArmor=0,damage=45},
                kagoutiLeader={level=16,health=600,fatigue=450,naturalArmor=20,damage=105},
                weakShalk={level=5,health=48,fatigue=150,naturalArmor=30,damage=15},
                weakDurzog={level=5,health=180,fatigue=200,naturalArmor=10,damage=50},
            },
            -- Exact Morrowind/Tribunal/Bloodmoon sources only. Common diseases do not
            -- add a second profile; NPCS/scripts remain owned by their native records.
            sourceProfiles={
                ['alit']={family='alit',englishName='Alit'},
                ['alit_blighted']={family='alit',variant='blighted',englishName='Blighted Alit'},
                ['alit_diseased']={family='alit',englishName='Diseased Alit'},
                ['bm_bear_black']={family='bear',englishName='Grizzly Bear'},
                ['bm_bear_black_fat']={family='bear',englishName='Grizzly Bear'},
                ['bm_bear_black_summon']={family='bear',englishName='Grizzly Bear'},
                ['bm_bear_brown']={family='bearBrown',englishName='Plague Bear'},
                ['bm_bear_snow_unique']={family='bearSnow',englishName='Snow Bear'},
                ['bm_frost_boar']={family='bristleback',englishName='Tusked Bristleback'},
                ['bm_horker']={family='horker',englishName='Horker'},
                ['bm_horker_large']={family='horker',englishName='Horker'},
                ['bm_wolf_grey']={family='wolf',englishName='Wolf'},
                ['bm_wolf_grey_lvl_1']={family='wolfYoung',englishName='Wolf'},
                ['bm_wolf_grey_summon']={family='wolf',englishName='Wolf'},
                ['bm_wolf_red']={family='wolfRed',englishName='Plague Wolf'},
                ['bm_wolf_snow_unique']={family='wolfSnow',englishName='Snow Wolf'},
                ['cliff racer']={family='cliffRacer',englishName='Cliff Racer'},
                ['cliff racer_blighted']={family='cliffRacer',variant='blighted',englishName='Blighted Cliff Racer'},
                ['cliff racer_diseased']={family='cliffRacer',englishName='Diseased Cliff Racer'},
                ['dreugh']={family='dreugh',englishName='Dreugh'},
                ['durzog_diseased']={family='durzogWild',englishName='Diseased Durzog'},
                ['durzog_war']={family='durzogWar',englishName='War Durzog'},
                ['durzog_war_trained']={family='durzogTrained',englishName='War Durzog'},
                ['durzog_wild']={family='durzogWild',englishName='Wild Durzog'},
                ['guar']={family='guar',englishName='Guar'},
                ['guar_feral']={family='guar',englishName='Feral Guar'},
                ['guar_pack']={family='guar',englishName='Pack Guar'},
                ['kagouti']={family='kagouti',englishName='Kagouti'},
                ['kagouti_blighted']={family='kagouti',variant='blighted',englishName='Blighted Kagouti'},
                ['kagouti_diseased']={family='kagouti',englishName='Diseased Kagouti'},
                ['kwama forager']={family='kwamaForager',englishName='Kwama Forager'},
                ['kwama forager blighted']={family='kwamaForager',variant='blighted',englishName='Kwama Forager'},
                ['kwama forager_tb']={family='kwamaForager',englishName='Kwama Forager'},
                ['kwama queen']={family='kwamaQueen',englishName='Kwama Queen'},
                ['kwama queen_abaesen']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_ahanibi']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_akimaes']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_eluba']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_eretammus']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_gnisis']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_hairat']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_hhem']={family='kwamaQueen',englishName='Kwama Queen'},
                ['kwama queen_madas']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_maesa']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_matus']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_mudan']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_mudan_c']={family='kwamaQueen',englishName='Kwama Queen'},
                ['kwama queen_panabanit']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_sarimisun']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_shurdan']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_shurdan_c']={family='kwamaQueen',englishName='Kwama Queen'},
                ['kwama queen_sinamusa']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama queen_zalkin']={family='kwamaQueen',variant='blighted',englishName='Kwama Queen'},
                ['kwama warrior']={family='kwamaWarrior',englishName='Kwama Warrior'},
                ['kwama warrior blighted']={family='kwamaWarrior',variant='blighted',englishName='Kwama Warrior'},
                ['kwama warrior shurdan']={family='kwamaWarrior',variant='blighted',englishName='Blighted Kwama Warrior'},
                ['kwama worker']={family='kwamaWorker',englishName='Kwama Worker'},
                ['kwama worker blighted']={family='kwamaWorker',variant='blighted',englishName='Kwama Worker'},
                ['kwama worker diseased']={family='kwamaWorker',englishName='Diseased Kwama Worker'},
                ['kwama worker entrance']={family='kwamaWorker',englishName='Kwama Worker'},
                ['mudcrab']={family='mudcrab',englishName='Mudcrab'},
                ['mudcrab-diseased']={family='mudcrab',englishName='Diseased Mudcrab'},
                ['mudcrab_hrmudcrabnest']={family='mudcrab',englishName='Mudcrab'},
                ['netch_betty']={family='netchBetty',englishName='Betty Netch'},
                ['netch_betty_ranched']={family='netchBetty',englishName='Betty Netch'},
                ['netch_bull']={family='netchBull',englishName='Bull Netch'},
                ['netch_bull_ranched']={family='netchBull',englishName='Bull Netch'},
                ['nix-hound']={family='nixHound',englishName='Nix-Hound'},
                ['nix-hound blighted']={family='nixHound',variant='blighted',englishName='Blighted Nix-Hound'},
                ['rat']={family='rat',englishName='Rat'},
                -- Black-Heart self Drain Strength reaches40; retain at least1
                -- Strength/carry capacity so native corpse loot cannot immobilize.
                ['rat_blighted']={family='rat',variant='blighted',englishName='Blighted Rat',nativeStrengthMinimum=41},
                ['rat_cave_fgrh']={family='rat',englishName='Cave Rat'},
                ['rat_cave_fgt']={family='rat',englishName='Cave Rat'},
                ['rat_cave_hhte1']={family='rat',englishName='Wild Rat'},
                ['rat_cave_hhte2']={family='rat',variant='blighted',englishName='Blighted Wild Rat',nativeStrengthMinimum=41},
                ['rat_diseased']={family='rat',englishName='Diseased Rat'},
                ['rat_plague']={family='rat',englishName='Plague Rat'},
                ['rat_plague_hall1']={family='rat',englishName='Plague Rat'},
                ['rat_plague_hall1a']={family='rat',englishName='Plague Rat'},
                ['scrib']={family='scrib',englishName='Scrib'},
                ['scrib blighted']={family='scrib',variant='blighted',englishName='Blighted Scrib'},
                ['scrib diseased']={family='scrib',englishName='Diseased Scrib'},
                ['shalk']={family='shalk',englishName='Shalk'},
                ['shalk_blighted']={family='shalk',variant='blighted',englishName='Blighted Shalk'},
                ['shalk_diseased']={family='shalk',englishName='Diseased Shalk'},
                ['slaughterfish']={family='slaughterfish',englishName='Slaughterfish'},
                ['slaughterfish_small']={family='slaughterfishSmall',englishName='Small Slaughterfish'},
                ['bm_bear_be_unique']={family='goodBeast',englishName="The Good Beast"},
                ['bm_bear_black_claw_uniq']={family='bear',englishName="Grizzly Bear"},
                ['bm_bear_spr_unique']={family='spiritBear',englishName="Spirit Bear"},
                ['bm_horker_swim_unique']={family='swimmer',englishName="The Swimmer"},
                ['bm_wolf_caenlorn1']={family='caenlornWolf',englishName="Caenlorn Wolf"},
                ['bm_wolf_caenlorn2']={family='caenlornWolf',englishName="Caenlorn Wolf"},
                ['bm_wolf_caenlorn3']={family='caenlornWolf',englishName="Caenlorn Wolf"},
                ['bm_wolf_hroldar']={family='hroldarWolf',englishName="Wolf"},
                ['dreugh_koal']={family='chiefDreugh',englishName="Dreugh Warlord"},
                ['durzog_wild_weaker']={family='weakDurzog',englishName="Wild Durzog"},
                ['guar_llovyn_unique']={family='corkyGuar',englishName="Corky"},
                ['guar_pack_tarvyn_unique']={family='traderGuar',englishName="Tarvyn's Guar"},
                ['guar_rollie_unique']={family='traderGuar',englishName="Rollie the Guar"},
                ['guar_white_unique']={family='whiteGuar',englishName="The White Guar"},
                ['kagouti_hrk']={family='kagoutiLeader',englishName="Kagouti"},
                ['kagouti_mating']={family='kagouti',englishName="Mating Kagouti"},
                ['mudcrab_unique']={family='mudcrab',englishName="Mudcrab"},
                ['netch_betty_ilgn']={family='netchBetty',englishName="Betty Netch"},
                ['netch_bull_ilgn']={family='netchBull',englishName="Bull Netch"},
                ['netch_giant_unique']={family='giantNetch',englishName="Giant Bull Netch"},
                ['rat_pack_rerlas']={family='rerlasRat',englishName="Pack Rat"},
                ['rat_rerlas']={family='rerlasRat',englishName="Rat"},
                ['rat_telvanni_unique']={family='telvanniRat',englishName="Telvanni Sewer Rat"},
                ['rat_telvanni_unique_2']={family='telvanniRat',englishName="Telvanni Sewer Rat"},
                ['scrib_rerlas']={family='rerlasScrib',englishName="Scrib"},
                ['scrib_vaba-amus']={family='scrib',englishName="Vaba-Amus"},
                ['shalk_diseased_hram']={family='weakShalk',englishName="Diseased Shalk"},
                ['slaughterfish_hr_sfavd']={family='oldBluefin',englishName="Old Blue Fin"},
            },
            -- Authored corpse templates retain their native zero-Health state.
            excludedRecords={
                ['bm_horker_dead']='corpse-record',
                ['dead rat']='corpse-record',
                ['dead_mudcrab']='corpse-record',
                ['dead_scrib']='corpse-record',
                ['guar_hrmudcrabnest']='corpse-record',
                ['netch_bull_dead']='corpse-record',
                ['netch_bull_dead_2']='corpse-record',
                ['rat_plague_hall2']='corpse-record',
                ['scrib _0hp']='corpse-record',
                ['scrib _dead']='corpse-record',
            },
        },
        daedraBalance = { -- Approved starting profiles; TEST / NOT FINAL.
            enabled=true,
            removeNormalWeaponImmunity=true,
            shieldArmor={['daedric_shield']=20,['daedric_towershield']=30},
            families={
                scamp={naturalArmor=20,base={level=10,health=200},potent={level=15,health=270},superior={level=20,health=320}},
                flameAtronach={naturalArmor=96,base={level=15,health=300},potent={level=20,health=405},superior={level=25,health=480}},
                clannfear={naturalArmor=50,base={level=15,health=350},potent={level=20,health=472.5},superior={level=25,health=560}},
                dremora={base={level=30,health=750,naturalArmor=60},potent={level=40,health=1012.5,naturalArmor=80},superior={level=50,health=1200,naturalArmor=100}},
                frostAtronach={naturalArmor=120,base={level=30,health=1000},potent={level=35,health=1350},superior={level=40,health=1600}},
                hunger={naturalArmor=30,base={level=20,health=450},potent={level=25,health=607.5},superior={level=30,health=720}},
                wingedTwilight={naturalArmor=40,base={level=25,health=650},potent={level=30,health=877.5},superior={level=35,health=1040}},
                daedroth={naturalArmor=80,base={level=25,health=700},potent={level=30,health=945},superior={level=35,health=1120}},
                ogrim={naturalArmor=100,base={level=25,health=1200},potent={level=30,health=1620},superior={level=35,health=1920}},
                stormAtronach={naturalArmor=144,base={level=35,health=800},potent={level=40,health=1080},superior={level=45,health=1280}},
                goldenSaint={base={level=40,health=1000,naturalArmor=80},superior={level=50,health=1600,naturalArmor=100}},
                darkSeducer={base={level=40,health=1000,naturalArmor=80},superior={level=50,health=1600,naturalArmor=100}},
            },
            summonProfiles={
                requiem_conj_summon_scamp='scamp',
                requiem_conj_summon_flame_atronach='flameAtronach',
                requiem_conj_summon_clannfear='clannfear',
                requiem_conj_summon_dremora='dremora',
                requiem_conj_summon_frost_atronach='frostAtronach',
                requiem_conj_summon_hunger='hunger',
                requiem_conj_summon_winged_twilight='wingedTwilight',
                requiem_conj_summon_daedroth='daedroth',
                requiem_conj_summon_ogrim='ogrim',
                requiem_conj_summon_storm_atronach='stormAtronach',
                requiem_conj_summon_golden_saint='goldenSaint',
                requiem_conj_summon_dark_seducer='darkSeducer',
            },
            sourceProfiles={ -- Exact ordinary identities; named/quest/boss records excluded.
                ['scamp']={family='scamp',tier='base'},
                ['scamp_summon']={family='scamp',tier='base'},
                ['t_dae_cre_scamcyr_01']={family='scamp',tier='base'},
                ['atronach_flame']={family='flameAtronach',tier='base'},
                ['atronach_flame_summon']={family='flameAtronach',tier='base'},
                ['t_dae_cre_atroflcyr_01']={family='flameAtronach',tier='base'},
                ['t_dae_cre_atroflmw_01']={family='flameAtronach',tier='base'},
                ['atronach_frost']={family='frostAtronach',tier='base'},
                ['atronach_frost_summon']={family='frostAtronach',tier='base'},
                ['t_dae_cre_atrofrcyr_01']={family='frostAtronach',tier='base'},
                ['t_dae_cre_atrofrmw_01']={family='frostAtronach',tier='base'},
                ['atronach_storm']={family='stormAtronach',tier='base'},
                ['atronach_storm_summon']={family='stormAtronach',tier='base'},
                ['t_dae_cre_atrostcyr_01']={family='stormAtronach',tier='base'},
                ['t_dae_cre_atrostmw_01']={family='stormAtronach',tier='base'},
                ['clannfear']={family='clannfear',tier='base'},
                ['clannfear_summon']={family='clannfear',tier='base'},
                ['t_dae_cre_clfearcyr_01']={family='clannfear',tier='base'},
                ['hunger']={family='hunger',tier='base'},
                ['hunger_summon']={family='hunger',tier='base'},
                ['t_dae_cre_hungcyr_01']={family='hunger',tier='base'},
                ['daedroth']={family='daedroth',tier='base'},
                ['daedroth_summon']={family='daedroth',tier='base'},
                ['t_dae_cre_daedrcyr_01']={family='daedroth',tier='base'},
                ['dremora']={family='dremora',tier='base'},
                ['dremora_lord']={family='dremora',tier='base'},
                ['dremora_summon']={family='dremora',tier='base'},
                ['t_dae_cre_drem_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremcait_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremcyr_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremkynr_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremkynv_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremlorcyr_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_arch_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_arc_01_s']={family='dremora',tier='base'},
                ['t_dae_cre_drem_cast_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_cas_01_s']={family='dremora',tier='base'},
                ['ogrim']={family='ogrim',tier='base'},
                ['t_dae_cre_ogrcyr_01']={family='ogrim',tier='base'},
                ['t_dae_cre_ogrim_s']={family='ogrim',tier='base'},
                ['ab_dae_darkseducer']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdark_01']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdark_02']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdark_t2']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdar_02_s']={family='darkSeducer',tier='base'},
                ['winged twilight']={family='wingedTwilight',tier='base'},
                ['winged twilight_summon']={family='wingedTwilight',tier='base'},
                ['golden saint']={family='goldenSaint',tier='base'},
                ['golden saint_summon']={family='goldenSaint',tier='base'},
                ['t_dae_cre_gsaintcyr_01']={family='goldenSaint',tier='base'},
                ['ogrim titan']={family='ogrim',tier='potent'},
            },
        },
        humanoidEquipment = { -- Daedra warrior loadouts and equipped-player curse. TEST / NOT FINAL.
            enabled=true,
            equipRetrySeconds=0.1,equipTimeoutSeconds=2,
            curse={healthPerSecond=50,intervalSeconds=0.1},
            loadouts={
                dremora={
                    base={weapons={'daedric claymore'}},
                    potent={weapons={'daedric battle axe'}},
                    superior={weapons={'daedric spear','daedric warhammer'}},
                },
                goldenSaint={
                    base={weapons={'daedric longsword','daedric shortsword'},shield='daedric_shield'},
                    superior={weapons={'daedric mace','daedric war axe'},shield='daedric_towershield'},
                },
                darkSeducer={
                    base={weapons={'daedric longsword','daedric shortsword'},shield='daedric_shield'},
                    superior={weapons={'daedric mace','daedric war axe'},shield='daedric_towershield'},
                },
            },
            -- Exact ordinary templates only; no name-based rank inference or encounter changes.
            -- TD's non-weapon SeducDark_01 form is outside this warrior pass.
            sourceProfiles={
                ['t_dae_cre_drem_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremcait_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremcyr_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremkynr_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremkynv_01']={family='dremora',tier='base'},
                ['t_dae_cre_dremlorcyr_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_arch_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_arc_01_s']={family='dremora',tier='base'},
                ['t_dae_cre_drem_cast_01']={family='dremora',tier='base'},
                ['t_dae_cre_drem_cas_01_s']={family='dremora',tier='base'},
                ['t_dae_cre_seducdark_01']={family='darkSeducer',tier='base'},
                ['t_dae_cre_gsaintcyr_01']={family='goldenSaint',tier='base'},
                ['dremora']={family='dremora',tier='base'},
                ['dremora_summon']={family='dremora',tier='base'},
                ['dremora_lord']={family='dremora',tier='base'},
                ['golden saint']={family='goldenSaint',tier='base'},
                ['golden saint_summon']={family='goldenSaint',tier='base'},
                ['ab_dae_darkseducer']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdark_02']={family='darkSeducer',tier='base',removeSpellIds={'bound longsword'}},
                ['t_dae_cre_seducdark_t2']={family='darkSeducer',tier='base'},
                ['t_dae_cre_seducdar_02_s']={family='darkSeducer',tier='base',removeSpellIds={'bound longsword'}},
            },
        },
        testBootstrap = { -- Beyond exposed confirmation2600/attack1200; first exterior after chargen.
            enabled=false, recordId='nix-hound', spawnForward=3000, facePlayer=true,
        },
        predatorTactics = { -- Nix-Hound trial: observation, short flanks, native bites. TEST / NOT FINAL.
            enabled=true, debugLogging=true, warningAttackDistance=1200,
            exposedAutoConfirmDistance=2600, warningRearmDistance=2600,
            packRadius=1400, intentInterval=0.5, intentTtl=1.5,
            minFlankDistance=150, maxFlankDistance=2400, circleRadius=300,
            approachClosingDistance=300, predictionLeadSeconds=0.75,
            predictionMaxLeadDistance=240, predictionMaxSpeed=700,
            circleStepDegrees=40, soloFlankDegrees=120, flankSeconds=5,
            attackApproachDistance=600, attackApproachArcDegrees=45,
            initialAttackSeconds=0.20, nativeAttackSeconds=1.25, arrivalDistance=85,
            flankCooldownSeconds=2, -- After a finished/aborted flank, pressure before another attempt.
            turnMemorySeconds=2, -- Finish the frozen leg, then face last sight; never refresh hidden tracking.
            evasion = { -- Reactive side arc from a seen melee windup, using the existing grounded navigator.
                enabled=true, chance=0.55, reactionSeconds=0.12, cooldownSeconds=3,
                fatigueCost=12, maxDistance=320, reachMargin=80, maxVerticalDistance=120,
                threatFacingDegrees=70, maxSightAge=0.30,
                arcDegrees=50, minRadius=150, outwardDistance=25, moveSeconds=0.90,
                recoverySeconds=0.12, faceTimeoutSeconds=0.55,
                turnDegreesPerSecond=600, finishFacingDegrees=20,
            },
            attacks = { -- Ordinary Nix-Hound prototype; blighted contact disease stays native.
                enabled=true, recordId='nix-hound',
                startDistance=190, runningStartDistance=260, runningMinStartDistance=120,
                runningStopDistance=140, reach=200,
                contactHeight=40, maxVerticalDistance=120, startArcDegrees=12,
                rayAnglesDegrees={0,-8,8,-16,16},
                acquireSettleSeconds=0.10, acquireTimeoutSeconds=1.5, runningAcquireTimeoutSeconds=0.35,
                animationTimeoutSeconds=5, playbackStartGraceSeconds=0.15,
                contactTtl=0.5, receiverRangeTolerance=100,
                normalsBeforePower=2, powerCooldownSeconds=4, runningCooldownSeconds=2.5,
                runningMinSeconds=0.20, runningMinDistance=45, runningMinSpeed=140,
                runningApproachDegrees=30, runningContactLeadSeconds=0.45, runningMaxLeadDistance=100,
                normal={group='attack1',attackType=0,damage=55,speed=1,
                    recoverySeconds=0.20,fatigueCost=5},
                power={group='attack2',attackType=1,damage=85,speed=0.65,
                    recoverySeconds=0.55,fatigueCost=20,power=true},
                running={group='attack3',attackType=2,damage=75,speed=1,
                    recoverySeconds=0.35,fatigueCost=15},
            },
            runGroundPointArrival=true, runHoldOnArrival=true,
            runEnabled=true, openDoors=false, travelRetargetDistance=80,
            runPathRefreshSeconds=0.6, runPathPointDistance=45,
            runPathDestinationTolerance=80, runProgressDistance=10, runStuckSeconds=0.65,
            runRetrySeconds=2, runTurnDegreesPerSecond=300, runMoveAngleDegrees=20,
        },
        -- Exact reviewed sources only. Rat disease is independent of the
        -- physical-stat variant (rat_diseased deliberately has ordinary HP).
        -- Speeds use a fixed unarmored neutral Player run benchmark, never a
        -- live opponent's speed. Native contact/disease delivery stays intact.
        cliffRacers = { -- Close attacks with broad moving combat arcs. TEST / NOT FINAL.
            enabled=true,debugLogging=true,maxEvidenceAge=0.6,pursuitStopDistance=300,flightSpeedMultiplier=1.50,
            combatPollSeconds=0.10,
            vision={maxVisualDistance=4200,visualArcDegrees=240,visualGainMultiplier=1.6,
                exposedAutoConfirmDistance=3000,exposedMinimumVisibility=0.35},
            profilesByRecordId={['cliff racer']='normal',['cliff racer_diseased']='normal',
                ['cliff racer_blighted']='blighted'},
            profiles={
                normal={behavior='territorial',tacticsProfile='flying_predator',attacksEnabled=true,
                    nativeFight=0,nativeFlee=0,noticeDistance=4200,attackDistance=1100,
                    disengageDistance=5000,lostSightSeconds=8,watchSeconds=2.5},
                blighted={behavior='aggressive',tacticsProfile='flying_predator',attacksEnabled=true,
                    nativeFight=0,nativeFlee=0,noticeDistance=4200,attackDistance=1800,
                    disengageDistance=5500,lostSightSeconds=8,watchSeconds=0.75},
            },
            flightTactics={
                cruiseHeight=400,watchRadius=1400,circleStepDegrees=45,legTimeoutSeconds=5,watchSpeed=0.8,
                targetAimHeight=65,telegraphSeconds=0.20,strikeStartDistance=135,physicalStartProbeDistance=256,attackAimDegrees=25,
                approachSpeed=1,approachTurnDegreesPerSecond=180,
                -- Advancing goal radius; 30-degree lookahead tends toward radius 650.
                -- One total post-Hit arc budget, never an arrival/hover timer.
                clearanceRadius=750,clearanceHeight=400,clearanceStepDegrees=30,clearanceSeconds=2.30,
                clearanceSpeed=1,clearanceTurnDegreesPerSecond=360,
                reacquireTravelDistance=160,reacquireTravelSeconds=0.25,reacquireTurnDegreesPerSecond=360,
                recoverSeconds=0.25,blockedRetrySeconds=0.5,
                tracking={minMovingSpeed=90,minSampleSeconds=0.04,maxSampleSeconds=0.35,
                    maxObservedSpeed=1600,maxSampleDistance=600,extraLeadSeconds=0.25,
                    maxLeadSeconds=1.2,maxLeadDistance=600},
                closeArc={startDistance=190,radius=120,stepDegrees=35,forwardFraction=0.65,
                    minForwardDistance=250,maxSeconds=2.5,retrySeconds=0.25,probeSeconds=0.25,
                    minClosingSpeed=90,directionEpsilon=0.001},
                evasion={enabled=true,flight=true,chance=1,reactionSeconds=0.10,cooldownSeconds=3,
                    fatigueCost=12,maxDistance=320,reachMargin=200,maxVerticalDistance=200,
                    threatFacingDegrees=70,maxSightAge=0.30,arcDegrees=55,minRadius=160,
                    outwardDistance=140,upwardDistance=100,moveSeconds=0.65,movementSpeed=1,
                    recoverySeconds=0.10,faceTimeoutSeconds=0.55,turnDegreesPerSecond=420,
                    finishFacingDegrees=20},
            },
            attacks={enabled=true,contactGeometry='flightRay',nativeDiseaseContact=true,nativeFatigue=true,
                normalVariants={'swoop'},swoop={group='attack2',attackType=0,speed=2.2,movingWindupSeconds=0.20,
                    recoverySeconds=0.2,fatigueCost=0},
                reach=120,contactHeight=0,rayAnglesDegrees={0,-12,12,-25,25},
                maxVerticalDistance=200,contactTtl=0.5,receiverRangeTolerance=50,
                animationTimeoutSeconds=5,playbackStartGraceSeconds=0.15},
            navigation={runEnabled=true,flightEnabled=true,travelRetargetDistance=100,
                runPathDestinationTolerance=60,runProgressDistance=5,runStuckSeconds=1,
                runRetrySeconds=1,flight={turnDegreesPerSecond=100,pitchDegreesPerSecond=90,
                    moveAngleDegrees=60,arrivalDistance=70,clearanceRadius=25,
                    lookAheadDistance=180,lookAheadSeconds=0.35,maxPitchDegrees=65}},
            testBootstrap={enabled=false,recordId='cliff racer',spawnForward=1800,spawnHeight=300,facePlayer=true},
        },
        smallAnimals = { -- Approved 2026-10-27; TEST / NOT FINAL.
            enabled=true, debugLogging=true,
            maxEvidenceAge=0.6,pursuitStopDistance=120,infectionCheckSeconds=0.5,
            minimumPartialEscapeGain=80,escapeRetrySeconds=2,
            bites={ -- Shared creature executor/contact owner; world-space surface gaps.
                enabled=true,contactGeometry='surfaceGap',nativeDiseaseContact=true,nativeFatigue=true,
                startGapMultiplier=0.75,contactHeightFractions={0.35,0.65},
                startArcDegrees=12,contactArcDegrees=30,maxVerticalDistance=128,
                acquireSettleSeconds=0.10,acquireTimeoutSeconds=1.5,
                animationTimeoutSeconds=5,playbackStartGraceSeconds=0.15,
                contactTtl=0.5,receiverRangeTolerance=100,
                navigation={runPathPointDistance=4,runPathDestinationTolerance=4,runGroundPointVerticalTolerance=30},
                normalVariants={'normal1','normal2','normal3'},
                normal1={group='attack1',attackType=0,speed=1,recoverySeconds=0.20,fatigueCost=0},
                normal2={group='attack2',attackType=1,speed=1,recoverySeconds=0.20,fatigueCost=0},
                normal3={group='attack3',attackType=2,speed=1,recoverySeconds=0.20,fatigueCost=0},
            },
            testBootstrap={enabled=true,spawnForward=1800,facePlayer=true,entries={
                {recordId='kwama worker',side=-1100},
                {recordId='kwama warrior',side=1100},
            }},
            profiles={
                -- Native dispositions/quests and attack selection remain. Only
                -- rejected high/distant swings borrow the shared flight runner.
                netchBull={nativeAI=true,attacksEnabled=true,nativeScale=0.65,biteReach=130,
                    contactGeometry='flightRay',contactHeight=70,contactForward=100,
                    scaleContactHeight=true,horizontalContact=true,rayAnglesDegrees={0,-12,12},
                    nativeFlightApproach={startDistance=110,stopDistance=90,rootHeight=16,
                        targetHeight=65,maxRootHeight=96,seconds=1.2},
                    navigation={flightEnabled=true,runPathDestinationTolerance=8,
                        flight={turnDegreesPerSecond=110,pitchDegreesPerSecond=90,moveAngleDegrees=60,
                            arrivalDistance=8,clearanceRadius=20,lookAheadDistance=120,
                            lookAheadSeconds=0.35,maxPitchDegrees=65}}},
                netchBetty={nativeAI=true,attacksEnabled=true,nativeScale=0.85,biteReach=110,
                    contactGeometry='flightRay',contactHeight=70,contactForward=0,
                    scaleContactHeight=true,horizontalContact=true,rayAnglesDegrees={0,-12,12},
                    nativeFlightApproach={startDistance=90,stopDistance=75,rootHeight=16,
                        targetHeight=65,maxRootHeight=64,seconds=1.2},
                    navigation={flightEnabled=true,runPathDestinationTolerance=8,
                        flight={turnDegreesPerSecond=110,pitchDegreesPerSecond=90,moveAngleDegrees=60,
                            arrivalDistance=8,clearanceRadius=20,lookAheadDistance=120,
                            lookAheadSeconds=0.35,maxPitchDegrees=65}}},
                kwamaWorker={nativeAI=true,behavior='defensive',attacksEnabled=true,nativeFight=0,nativeFlee=0,
                    biteReach=40,nativeStartGap=32,nativeApproachGap=24,closeStepSeconds=0.75,
                    noticeDistance=650,attackDistance=650,disengageDistance=1800,lostSightSeconds=6,watchSeconds=2},
                infectedKwamaWorker={nativeAI=true,behavior='aggressive',healthyProfile='kwamaWorker',
                    attacksEnabled=true,nativeFight=0,nativeFlee=0,
                    biteReach=40,nativeStartGap=32,nativeApproachGap=24,closeStepSeconds=0.75,
                    noticeDistance=1000,attackDistance=1000,disengageDistance=2400,lostSightSeconds=8},
                kwamaWarrior={nativeAI=true,behavior='territorial',persistentPursuit=true,
                    attacksEnabled=true,nativeFight=0,nativeFlee=0,
                    biteReach=80,nativeStartGap=64,nativeApproachGap=56,nativeStandOff=true,closeStepSeconds=0.75,
                    noticeDistance=900,attackDistance=450,disengageDistance=1800,lostSightSeconds=12},
                kwamaQueen={nativeAI=true,behavior='stationary',attacksEnabled=false,biteReach=0,
                    nativeFight=0,nativeFlee=0},
                timidGuar={nativeScale=0.85,behavior='timid',attacksEnabled=false,nativeFight=0,nativeFlee=100,
                    landSpeedMultiplier=0.82,noticeDistance=650,yieldDistance=190,yieldStopDistance=340,
                    yieldStepDistance=240,panicDistance=350,panicClosingSpeed=180,
                    escapeDistance=1000,safeDistance=900,disengageDistance=2400,lostSightSeconds=8,
                    watchSeconds=2,settleSeconds=3,alertDistance=450},
                peacefulGuar={nativeScale=0.85,behavior='timid',approachEscape=false,
                    attacksEnabled=false,nativeFight=0,nativeFlee=100,
                    landSpeedMultiplier=0.82,noticeDistance=650,
                    escapeDistance=1000,safeDistance=900,disengageDistance=2400,lostSightSeconds=8,
                    watchSeconds=2,settleSeconds=3},
                domesticGuar={nativeScale=0.85,behavior='timid',approachEscape=false,attacksEnabled=false,nativeFight=0,nativeFlee=100,
                    landSpeedMultiplier=0.90,noticeDistance=450,
                    escapeDistance=1000,safeDistance=900,disengageDistance=2400,lostSightSeconds=8,
                    watchSeconds=2,settleSeconds=3},
                healthyRat={behavior='flee',runSpeedRatio=0.95,referenceSpeedAttribute=8,nativeRunVelocityRatio=7.600448285574515,
                    attacksEnabled=false,biteReach=32,nativeFight=0,nativeFlee=100,
                    noticeDistance=1000,escapeDistance=700,disengageDistance=1000,
                    lostSightSeconds=3},
                diseasedRat={behavior='aggressive',runSpeedRatio=1.00,referenceSpeedAttribute=8,nativeRunVelocityRatio=7.600448285574515,
                    attacksEnabled=true,biteReach=32,attackIntervalSeconds=1.1,nativeFight=0,nativeFlee=0,
                    noticeDistance=1000,attackDistance=700,disengageDistance=1800,
                    lostSightSeconds=4},
                blightedRat={behavior='aggressive',runSpeedRatio=1.10,referenceSpeedAttribute=8,nativeRunVelocityRatio=7.600448285574515,
                    attacksEnabled=true,biteReach=32,attackIntervalSeconds=1.0,nativeFight=0,nativeFlee=0,
                    noticeDistance=1000,attackDistance=1000,disengageDistance=2400,
                    lostSightSeconds=6},
                forager={behavior='territorial',runSpeedRatio=0.90,referenceSpeedAttribute=5,nativeRunVelocityRatio=9.720845724283908,
                    attacksEnabled=true,biteReach=48,attackIntervalSeconds=1.3,nativeFight=0,nativeFlee=0,
                    noticeDistance=800,attackDistance=350,disengageDistance=1000,
                    lostSightSeconds=2},
                blightedForager={behavior='territorial',runSpeedRatio=1.00,referenceSpeedAttribute=5,nativeRunVelocityRatio=9.720845724283908,
                    attacksEnabled=true,biteReach=48,attackIntervalSeconds=1.1,nativeFight=0,nativeFlee=0,
                    noticeDistance=1000,attackDistance=500,disengageDistance=1400,
                    lostSightSeconds=3},
                -- Land speed and attack clip tempo are configured independently.
                -- biteReach is the maximum physical surface gap at the Hit key.
                mudcrab={nativeAI=true,landSpeedMultiplier=1.25,attacksEnabled=true,biteReach=16},
                scrib={nativeAI=true,landSpeedMultiplier=1.25,attacksEnabled=true,biteReach=32,
                    nativeApproachGap=16,closeStepSeconds=0.75},
                alit={nativeAI=true,nativeScale=0.85,attacksEnabled=true,biteReach=48,nativeStartGap=40,
                    nativeApproachGap=32,closeStepSeconds=0.75,
                    recoveryTactic={mode='circle',settleSeconds=0.18,durationSeconds=1.0,
                        angleDegrees=30,maxDistance=240,maxTargetTravel=80,
                        evidenceSeconds=0.5,turnDegreesPerSecond=360}},
                kagouti={nativeAI=true,nativeScale=0.75,attacksEnabled=true,biteReach=64,nativeStartGap=56,
                    nativeApproachGap=48,closeStepSeconds=0.75,
                    recoveryTactic={mode='brace',powerOnly=true,durationSeconds=0.65,
                        evidenceSeconds=0.5,turnDegreesPerSecond=90}},
                shalk={nativeAI=true,attacksEnabled=true,biteReach=32,nativeStartGap=24,
                    nativeApproachGap=16,closeStepSeconds=0.75},
                shalkTerritorial={nativeAI=true,behavior='territorial',nativeFight=0,nativeFlee=0,
                    noticeDistance=800,attackDistance=350,disengageDistance=1000,lostSightSeconds=2,
                    attacksEnabled=true,biteReach=32,nativeStartGap=24,
                    nativeApproachGap=16,closeStepSeconds=0.75},
            },
            profilesByRecordId={
                netch_bull='netchBull',netch_bull_ranched='netchBull',netch_bull_ilgn='netchBull',
                netch_betty='netchBetty',netch_betty_ranched='netchBetty',netch_betty_ilgn='netchBetty',
                ['kwama worker']='kwamaWorker',['kwama worker entrance']='kwamaWorker',
                ['kwama worker diseased']='infectedKwamaWorker',['kwama worker blighted']='infectedKwamaWorker',
                ['kwama warrior']='kwamaWarrior',['kwama warrior blighted']='kwamaWarrior',
                ['kwama warrior shurdan']='kwamaWarrior',
                ['kwama queen']='kwamaQueen',['kwama queen_abaesen']='kwamaQueen',
                ['kwama queen_ahanibi']='kwamaQueen',['kwama queen_akimaes']='kwamaQueen',
                ['kwama queen_eluba']='kwamaQueen',['kwama queen_eretammus']='kwamaQueen',
                ['kwama queen_gnisis']='kwamaQueen',['kwama queen_hairat']='kwamaQueen',
                ['kwama queen_hhem']='kwamaQueen',['kwama queen_madas']='kwamaQueen',
                ['kwama queen_maesa']='kwamaQueen',['kwama queen_matus']='kwamaQueen',
                ['kwama queen_mudan']='kwamaQueen',['kwama queen_mudan_c']='kwamaQueen',
                ['kwama queen_panabanit']='kwamaQueen',['kwama queen_sarimisun']='kwamaQueen',
                ['kwama queen_shurdan']='kwamaQueen',['kwama queen_shurdan_c']='kwamaQueen',
                ['kwama queen_sinamusa']='kwamaQueen',['kwama queen_zalkin']='kwamaQueen',
                guar='peacefulGuar',guar_feral='timidGuar',guar_pack='domesticGuar',
                rat='healthyRat',rat_cave_fgrh='healthyRat',rat_cave_fgt='healthyRat',
                rat_cave_hhte1='healthyRat',rat_diseased='diseasedRat',
                rat_plague='diseasedRat',rat_plague_hall1='diseasedRat',rat_plague_hall1a='diseasedRat',
                rat_blighted='blightedRat',rat_cave_hhte2='blightedRat',
                ['kwama forager']='forager',['kwama forager_tb']='forager',
                ['kwama forager blighted']='blightedForager',
                mudcrab='mudcrab',['mudcrab-diseased']='mudcrab',mudcrab_hrmudcrabnest='mudcrab',
                scrib='scrib',['scrib diseased']='scrib',['scrib blighted']='scrib',
                alit='alit',alit_diseased='alit',alit_blighted='alit',
                kagouti='kagouti',kagouti_diseased='kagouti',kagouti_blighted='kagouti',
                kagouti_mating='kagouti',kagouti_hrk='kagouti',
                shalk='shalkTerritorial',shalk_diseased='shalk',shalk_blighted='shalk',shalk_diseased_hram='shalk',
            },
            escapeAnglesDegrees={0,-40,40,-75,75},
            navigation={
                runEnabled=true,openDoors=false,runGroundPointArrival=true,runHoldOnArrival=true,
                runAllowPartialPaths=true,
                travelRetargetDistance=100,runPathRefreshSeconds=0.8,runPathPointDistance=30,
                runPathDestinationTolerance=60,runProgressDistance=5,runStuckSeconds=0.7,
                runRetrySeconds=1,runTurnDegreesPerSecond=360,runMoveAngleDegrees=25,
            },
        },
        byRecordId = {
            ['nix-hound'] = {
                scale=0.80,
                speed=55, flee=0, fight=0,
                attackSpeedMultiplier=1.20, responseProfile='territorial',
                tacticsProfile='pack_predator', territorialHostile=true,
            },
            ['nix-hound blighted'] = {
                scale=0.80,
                speed=55, flee=0, fight=0,
                attackSpeedMultiplier=1.20, responseProfile='territorial',
                tacticsProfile='pack_predator', territorialHostile=true,
            },
        },
    },
    mysticismAbsorbMagicka=mysticismAbsorbMagicka,
    staffTest = { -- Prototype only; no final staff economy/scaling decisions.
        key='fireball',kind='release',nameKey='StaffFireballTestName',
        effectNameKey='FireballName',descriptionKey='StaffFireballEnchantDescription',
        enabled=true,templateId='silver staff',spellId='requiem_fireball',value=0,
        animationGroup='weapontwowide',animationSpeed=1,prepareSeconds=0.6,
        animationTimeoutSeconds=4,cooldownSeconds=0.8,recordRequestSeconds=2,
        -- Blank fixtures follow enchantingMvp.staffs bases, including found wood.
        blankStaffGrants={enabled=true,count=3},
        -- Actual creature souls, not synthetic power: 5/15/30/100/150/400 in
        -- the current content. Include a weak soul for rejected staff plans.
        filledSoulGemGrants={enabled=true,count=5,entries={
            {gemId='misc_soulgem_petty',soulId='mudcrab'},
            {gemId='misc_soulgem_petty',soulId='kwama forager'},
            {gemId='misc_soulgem_lesser',soulId='skeleton'},
            {gemId='misc_soulgem_common',soulId='scamp'},
            {gemId='misc_soulgem_greater',soulId='atronach_storm'},
            {gemId='misc_soulgem_grand',soulId='golden saint'},
        }},
        -- Developer inventory fixtures; all original enchanted staffs use the approved roster.
        originalStaffGrants={enabled=true,count=1,recordIds={
            "boethiah's walking stick",
            "crosierstllothis",
            "divine judgement silver staff",
            "ebony staff caper",
            "ebony wizard's staff",
            "ebony_staff_tges",
            "ebony_staff_trebonius",
            "herder_crook",
            "light staff",
            "peacemaker",
            "silver staff of chastening",
            "silver staff of hunger",
            "silver staff of peace",
            "silver staff of reckoning",
            "silver staff of shaming",
            "silver staff of war",
            "silver_staff_dawn_uniq",
            "staff of the forefathers",
            "staff_hasedoki_unique",
            "staff_magnus_unique",
            "staff_of_llevule",
            "steel staff of chastening",
            "steel staff of divine judgement",
            "steel staff of peace",
            "steel staff of shaming",
            "steel staff of the ancestors",
            "steel staff of war",
            "steelstaffancestors_ttsa",
            "we_hellfirestaff",
            "wooden staff of chastening",
            "wooden staff of divine",
            "wooden staff of peace",
            "wooden staff of shaming",
            "wooden staff of war",
        }},
        releaseSound='destruction hit',
        enchantmentId='requiem_staff_fireball_enchantment',
        markerEffectId='requiem_staff_fireball_marker',
        maxCharge=600,chargeCost=60, -- TEST base cost; existing Enchanting efficiency applies.
        -- Normal Fireball/current caster perks; no Magicka, school XP or empowerment.
        -- Native ENCH holds charge and an inert display marker, never a second payload.
        stream={
            key='firesparks',kind='channel',templateId='silver staff',spellId='requiem_firesparks',value=0,
            maxCharge=600,chargeCost=3,chargePerSecond=30,tickSeconds=0.10,
            enchantmentId='requiem_staff_firesparks_enchantment',
            markerEffectId='requiem_staff_firesparks_marker',
            nameKey='StaffFiresparksTestName',effectNameKey='FiresparksName',
            descriptionKey='StaffFiresparksEnchantDescription',
            -- TEST silver-staff MIN-hit pose; FP calibrated to screenshot050.
            -- Camera/actor offsets approximate the tip; no native bone-position API.
            emissionOrigin={
                firstPerson={forward=55,right=-7.5,down=-4},
                thirdPerson={forward=65,right=0,down=0},
            },
        },
        magnus={
            key='magnus',kind='channel',recordId='staff_magnus_unique',
            spellId=mysticismAbsorbMagicka.staffSpellId,
            -- Preserve the original artifact and its ENCH identity/distribution.
            enchantmentId='wrath of magnus',maxCharge=5700,
            chargeCost=6,chargePerSecond=60,tickSeconds=mysticismAbsorbMagicka.tickInterval,
            markerEffectId='requiem_staff_magnus_marker',markerTemplate='absorbmagicka',school='mysticism',
            effectNameKey='SpellAbsorbMagickaName',descriptionKey='StaffMagnusEnchantDescription',
            emissionOrigin={firstPerson={forward=55,right=-7.5,down=-4},
                thirdPerson={forward=65,right=0,down=0}}, -- TEST pose calibration.
        },
        hasedoki={
            key='hasedoki',kind='channel',recordId='staff_hasedoki_unique',
            spellId='requiem_staff_hasedoki_ward',enchantmentId="hasedoki's hand",
            channelInterface='RequiemReflectChannel',channelProvider='hasedoki',
            targetSelf=true,prefetchPayment=true,animation=staffSelfAnimation,
            maxCharge=525,chargeCost=3,chargePerSecond=30,tickSeconds=0.10, -- TEST / NOT FINAL
            markerEffectId='requiem_staff_hasedoki_marker',markerTemplate='shield',school='mysticism',
            effectNameKey='StaffHasedokiEffectName',descriptionKey='StaffHasedokiEnchantDescription',
            ward={selectorSpellId='requiem_staff_hasedoki_ward',wardEffectId='requiem_arcane_ward_power',
                maxPower=400,chargePerSecond=400,magickaPerSecond=0,
                physicalDamageReductionPercent=80,empoweredPhysicalDamageReductionPercent=80},
        },
        healing={
            key='healing',kind='self',templateId='silver staff',value=0,
            spellId=restorationHealing.healSelf2.spellId,
            maxCharge=600,chargeCost=40, -- TEST; reuse existing Heal Self II power/perks.
            enchantmentId='requiem_staff_healing_enchantment',
            markerEffectId='requiem_staff_healing_marker',markerTemplate='restorehealth',school='restoration',
            nameKey='StaffHealingTestName',effectNameKey='SpellHealSelfIIName',
            descriptionKey='StaffHealingEnchantDescription',releaseSound='restoration hit',
            releaseInterface='RequiemRestorationHealing',
            -- Share the own aimed gesture and equipment-aware casting hand.
            animation=staffSelfAnimation,
        },
        fleshChannel={ -- TEST item economy:30 base casts; ordinary summon perks.
            key='fleshChannel',kind='spell',recordId='bm_ebony_staff_necro',
            spellId='requiem_conj_summon_bonewalker',targetSelf=true,
            enchantmentId='requiem_staff_flesh_channel_en',maxCharge=1500,chargeCost=50,
            markerEffectId='requiem_staff_flesh_channel_marker',markerTemplate='summonbonewalker',
            durationSeconds=60,school='conjuration',effectNameKey='SpellSummonBonewalkerName',
            descriptionKey='StaffFleshChannelDescription',releaseSound='conjuration hit',
            animation=staffSelfAnimation,allowRegisteredTransforms=true,testGrantCount=1,
            sourceEnchantmentId='roguenecro_en',sourceFile='Bloodmoon.esm',
            sourceEnchantmentFile='Bloodmoon.esm',sourceWeaponType=5,
            sourceENDTHex='02000000380000001801000001000000',
            sourceEffectBytesHex={'6c00ffff00000000000000001e0000000100000001000000',
                '1700ffff00000000000000001e0000000100000005000000'},
        },
        luckyBreak={ -- TEST item economy:50 base casts; existing Heal Self II.
            key='luckyBreak',kind='self',recordId='lucky_break',
            spellId=restorationHealing.healSelf2.spellId,
            enchantmentId='requiem_staff_lucky_break_en',maxCharge=1000,chargeCost=20,
            markerEffectId='requiem_staff_lucky_break_marker',markerTemplate='restorehealth',
            school='restoration',effectNameKey='SpellHealSelfIIName',
            descriptionKey='StaffLuckyBreakDescription',releaseSound='restoration hit',
            restoreHealth=restorationHealing.healSelf2.restoreHealth,
            releaseInterface='RequiemRestorationHealing',animation=staffSelfAnimation,
            allowRegisteredTransforms=true,testGrantCount=1,
            sourceEnchantmentId='lucky_break_en',sourceFile='Bloodmoon.esm',
            sourceEnchantmentFile='Bloodmoon.esm',sourceWeaponType=5,
            sourceENDTHex='0200000026000000be00000000000000',
            sourceEffectBytesHex={'4f00ff0700000000000000001e0000000100000032000000'},
        },
        -- Two uses of one pool: contact is paid by the reviewed melee owner;
        -- activation follows the existing weapon-casting/summon authority.
        scourge={
            key='scourge',kind='spell',recordId='daedric_scourge_unique',
            spellId='requiem_conj_summon_dremora',targetSelf=true,
            enchantmentId='requiem_scourge_en',maxCharge=1500,chargeCost=100,
            markerEffectId='requiem_scourge_selector',markerTemplate='summondremora',
            durationSeconds=60,school='conjuration',effectNameKey='ScourgeEffectName',
            descriptionKey='ScourgeEnchantDescription',releaseSound='conjuration hit',
            animation=staffSelfAnimation,weaponAnimationGroup='weapononehand',
            hybridActivation=true,
        },
        chrysamere={ -- TEST artifact economy; both active powers use the paid held channel.
            key='chrysamere',kind='channel',recordId='claymore_chrysamere_unique',
            spellId='requiem_chrysamere_power',channelInterface='RequiemReflectChannel',channelProvider='chrysamere',
            targetSelf=true,prefetchPayment=true,
            enchantmentId='requiem_chrysamere_en',maxCharge=1500,
            chargeCost=3,chargePerSecond=30,tickSeconds=0.10,
            markerEffectId='requiem_chrysamere_selector',markerTemplate='restorehealth',
            healingPerSecond=5,passiveFireResistance=25,
            school='mysticism',effectNameKey='ChrysamereEffectName',
            descriptionKey='ChrysamereEnchantDescription',releaseSound='mysticism hit',
            animation=staffSelfAnimation,weaponAnimationGroup='weapontwohand',
            allowRegisteredTransforms=true,testGrantCount=1,
            ward={selectorSpellId='requiem_chrysamere_power',wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true},
        },
        -- Same paid held Mirror as Chrysamere, sharing its contact pool. The
        -- source has no heal/resistance/native Reflect or automatic summon.
        bitterMercy={
            key='bitterMercy',kind='channel',recordId=reviewedUniqueMelee.byKey.bitterMercy.recordId,
            spellId='requiem_bitter_mercy_power',channelInterface='RequiemReflectChannel',channelProvider='bitterMercy',
            targetSelf=true,prefetchPayment=true,
            enchantmentId=reviewedUniqueMelee.byKey.bitterMercy.enchantmentId,
            maxCharge=reviewedUniqueMelee.byKey.bitterMercy.charge,
            chargeCost=3,chargePerSecond=30,tickSeconds=0.10,
            markerEffectId='requiem_bitter_mercy_selector',markerTemplate='dispel',
            school='mysticism',effectNameKey='BitterMercyEffectName',
            descriptionKey='BitterMercyEnchantDescription',releaseSound='mysticism hit',
            animation=staffSelfAnimation,weaponAnimationGroup='weapontwowide',
            allowRegisteredTransforms=true,hybridActivation=true,
            ward={selectorSpellId='requiem_bitter_mercy_power',wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true},
        },
        -- Original Telvanni imitation: the staff input/timeline owns activation,
        -- while the existing Bound Weapons lifecycle owns temporary equipment.
        demonLongbow={
            key='demon_longbow',kind='spell',recordId='demon longbow',
            spellId='requiem_conj_bound_heavy_bow',targetSelf=true,
            enchantmentId='bound longbow_en',maxCharge=boundWeaponItemBalance.maxCharge,chargeCost=boundWeaponItemBalance.chargeCost,
            markerEffectId='requiem_demon_longbow_selector',markerTemplate='boundlongbow',
            animationHand='left',boundMarkerSpellId='requiem_demon_longbow_binding',durationSeconds=boundWeaponItemBalance.durationSeconds,
            school='conjuration',effectNameKey='SpellBoundHeavyBowName',
            descriptionKey='DemonLongbowEnchantDescription',releaseSound='conjuration hit',
            animation=staffSelfAnimation,weaponAnimationGroup='bowandarrow',
            allowRegisteredTransforms=true,testGrantCount=1,
        },
        -- Same binding and charge economy for all three imitations, TEST / NOT FINAL.
        devilLongbow={
            key='devil_longbow',kind='spell',recordId='devil longbow',
            spellId='requiem_conj_bound_heavy_bow',targetSelf=true,
            enchantmentId='devil longbow_en',maxCharge=boundWeaponItemBalance.maxCharge,chargeCost=boundWeaponItemBalance.chargeCost,
            markerEffectId='requiem_devil_longbow_selector',markerTemplate='boundlongbow',
            animationHand='left',boundMarkerSpellId='requiem_devil_longbow_binding',durationSeconds=boundWeaponItemBalance.durationSeconds,
            school='conjuration',effectNameKey='SpellBoundHeavyBowName',
            descriptionKey='DemonLongbowEnchantDescription',releaseSound='conjuration hit',
            animation=staffSelfAnimation,weaponAnimationGroup='bowandarrow',
            allowRegisteredTransforms=true,testGrantCount=1,
        },
        fiendLongbow={
            key='fiend_longbow',kind='spell',recordId='fiend longbow',
            spellId='requiem_conj_bound_heavy_bow',targetSelf=true,
            enchantmentId='fiend_longbow_en',maxCharge=boundWeaponItemBalance.maxCharge,chargeCost=boundWeaponItemBalance.chargeCost,
            markerEffectId='requiem_fiend_longbow_selector',markerTemplate='boundlongbow',
            animationHand='left',boundMarkerSpellId='requiem_fiend_longbow_binding',durationSeconds=boundWeaponItemBalance.durationSeconds,
            school='conjuration',effectNameKey='SpellBoundHeavyBowName',
            descriptionKey='DemonLongbowEnchantDescription',releaseSound='conjuration hit',
            animation=staffSelfAnimation,weaponAnimationGroup='bowandarrow',
            allowRegisteredTransforms=true,testGrantCount=1,
        },
        -- Original Morrowind sources only; TD/OAAB weapons are deliberately
        -- outside this pass. Private ENCH links leave shared amulet payloads
        -- and the named/trapped source records' other fields untouched.
        boundWeaponItems={
            boundWeaponItem('demon_tanto','demon tanto','tanto'),
            boundWeaponItem('devil_tanto','devil tanto','tanto'),
            boundWeaponItem('devil_tanto_anareren','devil_tanto_tgamg','tanto'),
            boundWeaponItem('fiend_tanto','fiend tanto','tanto'),
            boundWeaponItem('demon_katana','demon katana','katana'),
            boundWeaponItem('devil_katana','devil katana','katana'),
            boundWeaponItem('fiend_katana','fiend katana','katana'),
            boundWeaponItem('demon_mace','demon mace','mace'),
            boundWeaponItem('devil_spear','devil spear','spear'),
            boundWeaponItem('fiend_spear','fiend spear','spear'),
            boundWeaponItem('fiend_spear_cursed','fiend spear_dae_cursed','spear'),
            boundWeaponItem('fiend_battleaxe','fiend battle axe','battleaxe'),
        },
        shadowBow={
            key='shadow_bow',kind='channel',recordId='longbow_shadows_unique',
            spellId='requiem_shadow_bow_concealment',enchantmentId="dram's will",
            channelInterface='RequiemMaintainedSelfBuff',targetSelf=true,
            animation=staffSelfAnimation,weaponAnimationGroup='bowandarrow',
            prefetchPayment=true,tickSeconds=0.5,
            maxCharge=600,chargePerSecond=2,chargeCost=1, -- TEST: 300s, paid in 0.5s packets.
            markerEffectId='requiem_shadow_bow_selector',markerTemplate='chameleon',school='illusion',
            effectNameKey='ShadowBowEffectName',descriptionKey='ShadowBowEnchantDescription',
            releaseSound='illusion hit',testGrantCount=1,
            maintainedBuff={templateSpellId='requiem_illusion_invisibility',movementSpeedPercent=10},
        },
        waterSpear={ -- TEST:150s of charge, through the shared held-item provider.
            key='water_spear',kind='channel',recordId='water spear',
            spellId='requiem_alt_water_breathing',channelInterface='RequiemDetectChannel',
            channelProvider='requiem_alt_water_breathing',targetSelf=true,
            enchantmentId='requiem_water_spear_en',maxCharge=300,
            chargeCost=1,chargePerSecond=2,tickSeconds=0.5,prefetchPayment=true,
            markerEffectId='requiem_water_spear_selector',markerTemplate='waterbreathing',
            school='alteration',effectNameKey='SpellWaterBreathingName',
            descriptionKey='WaterSpearEnchantDescription',releaseSound='alteration hit',
            animation=staffSelfAnimation,weaponAnimationGroup='weapontwowide',
            allowRegisteredTransforms=true,
        },
    },
    chairs = {
        maxTiltDegrees = 15, -- reject overturned furniture; preserve slight placement slopes
        supportProbeRise = 64, -- taller tabletops can lift the standing capsule above the seat
        supportProbeOffsets = {{0,0},{1,0},{-1,0},{0,1},{0,-1},{.7,.7},{-.7,.7},{.7,-.7},{-.7,-.7}},
        cushions = {
            maxTiltDegrees = 1, -- level floor furniture, not propped/leaning cushions
            rootForward = 36, frontStand = 64, -- same28-unit neutral endpoint as chairfront
            probeSpacing = 8, topMargin = .5, clearHeight = 96,
            supportTolerance = 5, supportInset = .65,
            minHalfWidth = 35, minHalfDepth = 32, minRoundRadius = 39,
            maxHalfDepth = 50, maxSeatHeight = 40,
            sideProbeHeights = {6,40,80},
        },
        rootForward = 14, -- matches the authored pelvis offset from the collision root
        entryClearance = 6, cameraTargetHeight = 42,
        -- Actor-space torso and lap clearance above the seat.
        bodyBottom = 4, bodyColumns = {0,-9,9},
        clearanceSections = {{-4,59},{4,59},{17,16}}, -- forward offset / upper height: back, chest, lap
        -- Standing keys in seat coordinates, shared by entry and rise.
        frontStand = 42, sideStand = 52, sideBackset = -6,
        sweepSpacing = 7, sideTorsoRows = {-7,0,5}, transitionTop = 82,
        kneeForward = 23, kneeHeight = 17, dividerHeight = 38, floorMargin = 4,
        -- Dining benches: sample the tabletop within reach of the seated feet.
        tableReach = {16,30,43}, tableRise = {12,50},
        chairTableReach = {16,30,43,56}, -- fixed chairs also detect tops just beyond the frontal standing key
        shinColumns = {-9,9}, shinRows = {32,42}, benchSpacing = 9, benchPromptSeconds = .25,
        benchHipOffsets = {-.25,.25,-.5}, -- fractions of the measured plank half-depth
        -- Outward along the end, then across the plank towards the aisle.
        benchAisleOffsets = {{0,0},{12,-12},{18,-30},{0,-42},{30,-24},{40,0},{48,0},{48,-12}},
    },
    furnitureStep = {
        finalStepSpeed = 64, finalTurnTolerance = .5, -- deliberate final foot placement; degrees
        chairApproachStartSeconds = .14, chairApproachStopSeconds = .22,
        seatSplice = {
            front = {remainingDistance=3, entrySeconds=.09, riseSeconds=.09},
            cushion = {remainingDistance=3, entrySeconds=.12, riseSeconds=.10},
            side = {remainingDistance=1.5, entrySeconds=0, riseSeconds=0}, -- retain the foot's arc around the table leg
        },
        seatDeparture = {startSeconds=.13, stopSeconds=.20},
        finalTurnSpeed = 100, finalTurnResponse = 6, -- bounded ease into the final heading
        finalTurnTimeout = 4,
        settleFrames = 6,
    },
    settlementSchedule = {
        residentsPerFrame=16, publicOutingEveryDays=3,
        -- Additional overnight visitors, keyed by the original interior record.
        -- Regular occupants and personally or faction-assigned beds use no guest slot.
        nightGuestLimits={
            ["ald-ruhn, ald skar inn"]=8, ["ald-ruhn, council hostel"]=3,
            ["ald-ruhn, guild of fighters"]=4, ["ald-ruhn, guild of mages"]=4,
            ["ald-ruhn, temple"]=3, ["ald-ruhn, the rat in the pot"]=6,
            ["balmora, eight plates"]=8, ["balmora, guild of fighters"]=3,
            ["balmora, guild of mages"]=4, ["balmora, lucky lockup"]=4,
            ["balmora, south wall cornerclub"]=3, ["balmora, temple"]=2,
            ["buckmoth legion fort, interior"]=4,
            ["caldera, guild of mages"]=4, ["caldera, shenk's shovel"]=6,
            ["dagon fel, the end of the world"]=3,
            ["ebonheart, imperial chapels"]=6, ["ebonheart, six fishes"]=10,
            ["ghostgate, temple"]=4, ["gnaar mok, druegh-jigger's rest"]=2,
            ["gnisis, madach tradehouse"]=10, ["gnisis, temple"]=3,
            ["khuul, thongar's tradehouse"]=1,
            ["maar gan, andus tradehouse"]=8, ["maar gan, shrine"]=3,
            ["molag mar, st. veloth's hostel"]=5, ["molag mar, temple"]=3,
            ["molag mar, the pilgrim's rest"]=4, ["moonmoth legion fort, interior"]=3,
            ["pelagiad, halfway tavern"]=10,
            ["sadrith mora, dirty muriel's cornerclub"]=6,
            ["sadrith mora, fara's hole in the wall"]=5, ["sadrith mora, gateway inn"]=9,
            ["sadrith mora, wolverine hall: imperial shrine"]=4,
            ["seyda neen, arrille's tradehouse"]=3,
            ["suran, suran temple"]=2, ["suran, suran tradehouse"]=7,
            ["tel aruhn, plot and plaster"]=10, ["tel branora, sethan's tradehouse"]=12,
            ["tel mora, the covenant"]=11, ["tel vos, services tower"]=4,
            ["vivec, black shalk cornerclub"]=12, ["vivec, elven nations cornerclub"]=10,
            ["vivec, foreign quarter plaza"]=10, ["vivec, guild of fighters"]=4,
            ["vivec, guild of mages"]=4, ["vivec, hlaalu plaza"]=8,
            ["vivec, hlaalu temple"]=2, ["vivec, redoran plaza"]=8,
            ["vivec, redoran temple shrine"]=2, ["vivec, st. delyn plaza"]=8,
            ["vivec, st. olms plaza"]=8, ["vivec, st. olms temple"]=3,
            ["vivec, telvanni plaza"]=8, ["vivec, telvanni temple"]=2,
            ["vivec, the flowers of gold"]=9, ["vivec, the lizard's head"]=5,
            ["vos, varo tradehouse"]=4, ["vos, vos chapel"]=2,
        },
        afternoonHour=13, eveningHour=18, lookoutLeadHours=2,
        homeBreakStarts={9,11,13,15}, homeBreakHours=2,
        -- Each appointment draws a different resident from the day's rotation.
        visits={{hour=9,kind='shop'}, {hour=11,kind='tavern'}, {hour=13,kind='shop'},
            {hour=15,kind='tavern'}, {hour=16,kind='shop'}},
        visitHours=1.5, eveningInnEveryDays=3, counterDistance=34,
        pollSeconds=1, heartbeatSeconds=8, routeRetrySeconds=12, routeTimeoutSeconds=45,
        -- Prepare the room beyond a nearby doorway without waking the whole town.
        preloadDoorDistance=768,
        doorDistance=110, postDistance=78, dutyRadius=240, chairStandingDistance=86,
        unseenTravelHours=0.25, newLockLevel=20,
        shelterWeather={Rain=true,Thunderstorm=true,Ashstorm=true,Blight=true,Blizzard=true},
    },
    fargothLookout = {
        departureHour = 22, noticeHours = 1, nightHours = 8, offscreenHours = 0.5,
        nearbyRouteDistance = 8192,
        depositSeconds = 8, observationInterval = 0.15, depositDistance = 190,
    },
    nightRest = {
        pillowContactStepUnits = 1, -- measured canopy support; ordinary beds retain 5-unit tiers
        sleepVariants = {'', 'sleep2'}, -- stable clip IDs; suffix before support correction
        sleepVariantChoices = {2}, -- supine only; prone entry/roll retained for later refinement
        sleepVariantKinds = {bed=true,ground=true,highbed=true,climbbed=true},
        resident = 'teruise girvayne', residentIndex = 0x04ea86,
        cell = "seyda neen, terurise girvayne's house",
        exteriorGrid = {-2, -9}, -- Seyda Neen cell containing her front door.
        bed = 'active_com_bed_03', bedIndex = 0x04ea88,
        bedtimeHour = 22, wakeHour = 6, idlePollSeconds = 1,
        -- Teruise’s vanilla Knockout fallback when additional animation sources are disabled.
        entry = {-48, 31, 28}, yawDegrees = 143,
        arrivalDistance = 48, placementTolerance = 16, maxBedDisplacement = 84,
        restMenuTimeoutSeconds = 2,
        walkArrival = 12, walkStepHeight = 32, walkFloorSpacing = 24, walkEndpointTolerance = 42,
        walkAisleOffsets = {0, -24, 24}, -- along the bed edge, in world units
        walkMaxLength = 650, walkTurnSpeed = 180, walkSlowDistance = 48,
        walkFinalArrival = 3,
        bedsideLateralLead = 3, -- close the sideways error before the last straight footfall
        bedsideLaneTolerance = 1.5, -- world units from the final approach axis
        bedsideWalkExtension = 8, -- maximum extra floor travel inside the admitted aisle
        bedsideLeadAngle = 24, -- degrees from the fitted standing heading
        bedsideGaitHipDrop = 6, bedsideGaitSettle = 8, -- matches the authored floor-stride pelvis
        bedsideReverseDistance = 88, -- start the pivot before a short forward gait can begin
        bedsideReverseProjection = .25, -- destination behind the standing heading
        bedsideReverseStart = .05, bedsideReverseFull = .55,
        bedsideLegTurnRate = 220, bedsideLegTurnTolerance = 5, -- degrees/s and degrees
        bedsideWalk = {turnSpeed = 245, turnResponse = 7, finishTurnSpeed = 70,
            slowDistance = 27, acceleration = 3.8, leadStopSeconds = .075},
        bedsideEntry = {walkFraction = .5, minSpeed = 43, maxSpeed = 96,
            startSeconds = .10, stopSeconds = .22}, -- native walk speed, bounded in skeleton units/s
        bedsideSit = {remainingDistance = 5, entrySeconds = .32}, -- ordinary bed, skeleton units and KF seconds
        bedsideRise = {overlapSeconds = .26, takeoffSeconds = .12}, -- carry the last upright motion into departure
        bedsideTurnDistance = 64, -- begin facing the bed within this much remaining route
        bedsideFacingDistance = 38, -- straighten early enough to keep walking through the pivot
        bedsideStep = {startSeconds = .24, stopSeconds = .32}, -- floor departure
        walkProgress = 2, walkStallSeconds = 1.4, walkTimeoutSeconds = 12, walkClearanceFraction = .65,
        walkAcceleration = 2.5, walkTurnResponse = 5, -- control fraction/s and near-heading damping
        orbitMouseDegrees = .22, orbitStickDegrees = 100, orbitDeadZone = .15, orbitMinPitch = 5, orbitMaxPitch = 82,
        singleHalfWidth = 50, sharedHalfWidth = 35, bedAisle = 75, groundAisle = 54, aisleBodyClearance = 34,
        -- Exact placed beds and their two assigned occupants; never infer couples from a model or surname.
        sharedBeds = {
            [0x009167] = {cell='ald-ruhn, sarethi manor', occupants={'athyn sarethi','domesea sarethi'}},
            [0x03d0cc] = {cell='ald-ruhn, venim manor bedrooms', occupants={'bolvyn venim','dilvene venim'}},
            [0x0139cd] = {cell='ald-ruhn, llethri manor bedrooms', occupants={'garisa llethri','fathasa llethri'}},
            [0x02ddd0] = {cell='vivec, dralor manor', occupants={'beldrose dralor','favela dralor'},
                passages={'vivec, redoran treasury'}, exitDoor=0x02ddcf, exitAlong=-144},
        },
        -- An explicit choice among several beds already owned by this resident.
        preferredBeds = {
            [0x0204c8] = {cell='ald-ruhn, morvayn quarters', bed=0x0204d4},
        },
        -- Placed pillows may face the opposite end of a symmetric model.
        bedDirections = {
            [0x03f7a8] = {cell='ald-ruhn, temple', yaw=180},
            [0x020510] = {cell='ald-ruhn, tuveso beleth: smith', yaw=180},
            [0x02047a] = {cell="ald-ruhn, boldrisa andrano's house", yaw=180},
            [0x0204cd] = {cell='ald-ruhn, morvayn quarters', yaw=180},
            [0x0204ce] = {cell='ald-ruhn, morvayn quarters', yaw=180},
            -- Visual review: 159 confirmed placed reversals; four disputed/false positives stay unchanged.
            -- ald velothi, ienas arvel's shack
            [0x010b5b] = {cell="ald velothi, ienas arvel's shack", yaw=180},
            [0x010b5f] = {cell="ald velothi, ienas arvel's shack", yaw=180},
            -- ald velothi, outpost
            [0x067d17] = {cell="ald velothi, outpost", yaw=180},
            -- ald-ruhn, aryni orethi's house
            [0x004dca] = {cell="ald-ruhn, aryni orethi's house", yaw=180},
            -- ald-ruhn, drinar varyon's house
            [0x004d6e] = {cell="ald-ruhn, drinar varyon's house", yaw=180},
            -- ald-ruhn, galthragoth's house
            [0x004e88] = {cell="ald-ruhn, galthragoth's house", yaw=180},
            -- ald-ruhn, gildan's house
            [0x0061c3] = {cell="ald-ruhn, gildan's house", yaw=180},
            -- ald-ruhn, goras andrelo's house
            [0x020438] = {cell="ald-ruhn, goras andrelo's house", yaw=180},
            -- ald-ruhn, guild of fighters
            [0x0070ce] = {cell="ald-ruhn, guild of fighters", yaw=180},
            -- ald-ruhn, guild of mages
            [0x00716f] = {cell="ald-ruhn, guild of mages", yaw=180},
            [0x00717e] = {cell="ald-ruhn, guild of mages", yaw=180},
            -- ald-ruhn, ienas sarandas's house
            [0x04846c] = {cell="ald-ruhn, ienas sarandas's house", yaw=180},
            -- ald-ruhn, llethri guard quarters
            [0x013892] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x01389e] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x01389f] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x0138a0] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x0138a1] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x0138d3] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x0138da] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            [0x04b35d] = {cell="ald-ruhn, llethri guard quarters", yaw=180},
            -- ald-ruhn, ramoran manor
            [0x00757e] = {cell="ald-ruhn, ramoran manor", yaw=180},
            [0x007585] = {cell="ald-ruhn, ramoran manor", yaw=180},
            [0x00758c] = {cell="ald-ruhn, ramoran manor", yaw=180},
            [0x0075f4] = {cell="ald-ruhn, ramoran manor", yaw=180},
            -- ald-ruhn, ramoran private quarters
            [0x013a3b] = {cell="ald-ruhn, ramoran private quarters", yaw=180},
            [0x013a82] = {cell="ald-ruhn, ramoran private quarters", yaw=180},
            [0x013a8e] = {cell="ald-ruhn, ramoran private quarters", yaw=180},
            [0x013add] = {cell="ald-ruhn, ramoran private quarters", yaw=180},
            -- ald-ruhn, sarethi guard quarters
            [0x013b34] = {cell="ald-ruhn, sarethi guard quarters", yaw=180},
            [0x013b39] = {cell="ald-ruhn, sarethi guard quarters", yaw=180},
            [0x013b66] = {cell="ald-ruhn, sarethi guard quarters", yaw=180},
            -- ald-ruhn, temple
            [0x03f786] = {cell="ald-ruhn, temple", yaw=180},
            -- an abandoned shack
            [0x0389a3] = {cell="an abandoned shack", yaw=180},
            -- andasreth, upper level
            [0x068748] = {cell="andasreth, upper level", yaw=180},
            -- assernerairan, shrine
            [0x02153f] = {cell="assernerairan, shrine", yaw=180},
            -- balmora, balyn omarel's house
            [0x058a9a] = {cell="balmora, balyn omarel's house", yaw=180},
            -- balmora, dralcea arethi's house
            [0x00e210] = {cell="balmora, dralcea arethi's house", yaw=180},
            -- balmora, dralosa athren's house
            [0x04bf90] = {cell="balmora, dralosa athren's house", yaw=180},
            -- balmora, drarayne thelas' house
            [0x00e2ea] = {cell="balmora, drarayne thelas' house", yaw=180},
            -- balmora, itan's house
            [0x04bfb9] = {cell="balmora, itan's house", yaw=180},
            -- balmora, meldor: armorer
            [0x00a2be] = {cell="balmora, meldor: armorer", yaw=180},
            -- balmora, milie hastien: fine clothier
            [0x00fe78] = {cell="balmora, milie hastien: fine clothier", yaw=180},
            -- balmora, nine toes' house
            [0x00e1cd] = {cell="balmora, nine toes' house", yaw=180},
            -- balmora, rarayn radarys' house
            [0x00e1a7] = {cell="balmora, rarayn radarys' house", yaw=180},
            -- balmora, temple
            [0x03b6c4] = {cell="balmora, temple", yaw=180},
            -- balmora, tsiya's house
            [0x03fe6d] = {cell="balmora, tsiya's house", yaw=180},
            -- balmora, tyermaillin's house
            [0x00e087] = {cell="balmora, tyermaillin's house", yaw=180},
            -- balmora, vori's house
            [0x00ff38] = {cell="balmora, vori's house", yaw=180},
            -- dagon fel, fanar fork-beard's house
            [0x033fa7] = {cell="dagon fel, fanar fork-beard's house", yaw=180},
            -- dagon fel, fjorrod's house
            [0x033f1b] = {cell="dagon fel, fjorrod's house", yaw=180},
            -- dagon fel, itar the gentle's house
            [0x033ef2] = {cell="dagon fel, itar the gentle's house", yaw=180},
            -- dren plantation, dren's villa
            [0x02bd43] = {cell="dren plantation, dren's villa", yaw=180},
            -- dren plantation, verethi and dralor
            [0x02bc01] = {cell="dren plantation, verethi and dralor", yaw=180},
            -- ghostgate, tower of dawn lower level
            [0x042386] = {cell="ghostgate, tower of dawn lower level", yaw=180},
            [0x042387] = {cell="ghostgate, tower of dawn lower level", yaw=180},
            [0x042389] = {cell="ghostgate, tower of dawn lower level", yaw=180},
            [0x04238c] = {cell="ghostgate, tower of dawn lower level", yaw=180},
            -- ghostgate, tower of dusk
            [0x042287] = {cell="ghostgate, tower of dusk", yaw=180},
            -- ghostgate, tower of dusk lower level
            [0x04249d] = {cell="ghostgate, tower of dusk lower level", yaw=180},
            [0x04249e] = {cell="ghostgate, tower of dusk lower level", yaw=180},
            [0x04249f] = {cell="ghostgate, tower of dusk lower level", yaw=180},
            [0x0424dd] = {cell="ghostgate, tower of dusk lower level", yaw=180},
            [0x0424de] = {cell="ghostgate, tower of dusk lower level", yaw=180},
            -- gnaar mok, druegh-jigger's rest
            [0x01b9e6] = {cell="gnaar mok, druegh-jigger's rest", yaw=180},
            -- gnaar mok, nadene rotheran's shack
            [0x01baf9] = {cell="gnaar mok, nadene rotheran's shack", yaw=180},
            [0x01bafb] = {cell="gnaar mok, nadene rotheran's shack", yaw=180},
            -- gnisis, almu cave dwelling
            [0x006136] = {cell="gnisis, almu cave dwelling", yaw=180},
            -- gnisis, arvs-drelen
            [0x009480] = {cell="gnisis, arvs-drelen", yaw=180},
            -- gnisis, madach tradehouse
            [0x00823c] = {cell="gnisis, madach tradehouse", yaw=180},
            [0x008259] = {cell="gnisis, madach tradehouse", yaw=180},
            -- gnisis, mantiti cave dwelling
            [0x0081bb] = {cell="gnisis, mantiti cave dwelling", yaw=180},
            -- gnisis, tansumiran cave dwelling
            [0x0083dd] = {cell="gnisis, tansumiran cave dwelling", yaw=180},
            -- gnisis, temple
            [0x0083ef] = {cell="gnisis, temple", yaw=180},
            [0x00bbe2] = {cell="gnisis, temple", yaw=180},
            -- gnisis, vabdas hut
            [0x00818c] = {cell="gnisis, vabdas hut", yaw=180},
            [0x00bcad] = {cell="gnisis, vabdas hut", yaw=180},
            -- hanud, tower
            [0x01b7c7] = {cell="hanud, tower", yaw=180},
            [0x01b844] = {cell="hanud, tower", yaw=180},
            [0x01b845] = {cell="hanud, tower", yaw=180},
            -- imperial prison ship
            [0x066db7] = {cell="imperial prison ship", yaw=180},
            [0x066db8] = {cell="imperial prison ship", yaw=180},
            [0x066df2] = {cell="imperial prison ship", yaw=180},
            [0x066df6] = {cell="imperial prison ship", yaw=180},
            [0x066e21] = {cell="imperial prison ship", yaw=180},
            [0x066e25] = {cell="imperial prison ship", yaw=180},
            [0x066e27] = {cell="imperial prison ship", yaw=180},
            [0x066e28] = {cell="imperial prison ship", yaw=180},
            [0x066e61] = {cell="imperial prison ship", yaw=180},
            [0x066e66] = {cell="imperial prison ship", yaw=180},
            -- kaushtababi camp, adibael's yurt
            [0x043200] = {cell="kaushtababi camp, adibael's yurt", yaw=180},
            -- khuul, brurid's shack
            [0x018d8e] = {cell="khuul, brurid's shack", yaw=180},
            [0x018d8f] = {cell="khuul, brurid's shack", yaw=180},
            -- khuul, helga's shack
            [0x018d66] = {cell="khuul, helga's shack", yaw=180},
            -- maar gan, assirari zama-rasour's hut
            [0x034608] = {cell="maar gan, assirari zama-rasour's hut", yaw=180},
            -- maar gan, guard tower 3
            [0x03917a] = {cell="maar gan, guard tower 3", yaw=180},
            -- maar gan, huleen's hut
            [0x01a9ef] = {cell="maar gan, huleen's hut", yaw=180},
            -- maar gan, shrine
            [0x03909e] = {cell="maar gan, shrine", yaw=180},
            [0x03909f] = {cell="maar gan, shrine", yaw=180},
            -- maar gan, tashpi ashibael's hut
            [0x0345a0] = {cell="maar gan, tashpi ashibael's hut", yaw=180},
            -- mababi
            [0x011f79] = {cell="mababi", yaw=180},
            -- mawia
            [0x012e03] = {cell="mawia", yaw=180},
            -- molag mar, saetring the nord: smith
            [0x03bba6] = {cell="molag mar, saetring the nord: smith", yaw=180},
            -- molag mar, temple
            [0x03b9b7] = {cell="molag mar, temple", yaw=180},
            -- molag mar, vasesius viciulus: trader
            [0x03bc03] = {cell="molag mar, vasesius viciulus: trader", yaw=180},
            -- odirniran
            [0x013e57] = {cell="odirniran", yaw=180},
            -- odirniran, tower
            [0x01b8d2] = {cell="odirniran, tower", yaw=180},
            -- rayna drolan's shack
            [0x0468f3] = {cell="rayna drolan's shack", yaw=180},
            -- rethan manor, tures' house
            [0x04286d] = {cell="rethan manor, tures' house", yaw=180},
            -- sadrith mora, anis seloth: alchemist
            [0x012f5b] = {cell="sadrith mora, anis seloth: alchemist", yaw=180},
            -- sadrith mora, fara's hole in the wall
            [0x013082] = {cell="sadrith mora, fara's hole in the wall", yaw=180},
            -- sadrith mora, hleras gidren's house
            [0x012d98] = {cell="sadrith mora, hleras gidren's house", yaw=180},
            -- sadrith mora, llaalam madalas: mage
            [0x013247] = {cell="sadrith mora, llaalam madalas: mage", yaw=180},
            -- sadrith mora, madran ulvel's house
            [0x013201] = {cell="sadrith mora, madran ulvel's house", yaw=180},
            -- sadrith mora, pierlette rostorard: apothecary
            [0x04d06d] = {cell="sadrith mora, pierlette rostorard: apothecary", yaw=180},
            -- sadrith mora, thervul serethi: healer
            [0x012f27] = {cell="sadrith mora, thervul serethi: healer", yaw=180},
            -- sadrith mora, trendrus dral's house
            [0x05a06d] = {cell="sadrith mora, trendrus dral's house", yaw=180},
            -- sadrith mora, urtisa romayn's house
            [0x0131df] = {cell="sadrith mora, urtisa romayn's house", yaw=180},
            -- sadrith mora, urtiso faryon: sorcerer
            [0x012ee5] = {cell="sadrith mora, urtiso faryon: sorcerer", yaw=180},
            -- sadrith mora, volmyni dral's house
            [0x013187] = {cell="sadrith mora, volmyni dral's house", yaw=180},
            -- sanni
            [0x012783] = {cell="sanni", yaw=180},
            -- shara
            [0x013fb5] = {cell="shara", yaw=180},
            -- shishara
            [0x014a15] = {cell="shishara", yaw=180},
            -- shishi
            [0x0122eb] = {cell="shishi", yaw=180},
            -- sjorvar horse-mouth's house
            [0x048416] = {cell="sjorvar horse-mouth's house", yaw=180},
            -- sulipund
            [0x011e53] = {cell="sulipund", yaw=180},
            -- suran, verara rendo: clothier
            [0x040484] = {cell="suran, verara rendo: clothier", yaw=180},
            -- tel aruhn, ferele athram: trader
            [0x057139] = {cell="tel aruhn, ferele athram: trader", yaw=180},
            -- tel branora, fadase selvayn: trader
            [0x02e78c] = {cell="tel branora, fadase selvayn: trader", yaw=180},
            -- tel branora, fedar davus's house
            [0x02e89b] = {cell="tel branora, fedar davus's house", yaw=180},
            -- tel branora, giron manas's shack
            [0x02e90b] = {cell="tel branora, giron manas's shack", yaw=180},
            -- tel branora, manos vavyn's house
            [0x02e88b] = {cell="tel branora, manos vavyn's house", yaw=180},
            -- tel branora, sethan's tradehouse
            [0x02e6ab] = {cell="tel branora, sethan's tradehouse", yaw=180},
            -- tel mora, jolda: apothecary
            [0x058411] = {cell="tel mora, jolda: apothecary", yaw=180},
            -- tel mora, lower tower
            [0x05850e] = {cell="tel mora, lower tower", yaw=180},
            -- tel mora, nona's house
            [0x058591] = {cell="tel mora, nona's house", yaw=180},
            -- tel uvirith, menas' house
            [0x07618f] = {cell="tel uvirith, menas' house", yaw=180},
            -- ules manor, slavemaster's shack
            [0x0546f2] = {cell="ules manor, slavemaster's shack", yaw=180},
            -- vas, tower
            [0x03d24b] = {cell="vas, tower", yaw=180},
            -- vivec, andilu drothan: alchemist
            [0x03559f] = {cell="vivec, andilu drothan: alchemist", yaw=180},
            -- vivec, arena hidden area
            [0x03b320] = {cell="vivec, arena hidden area", yaw=180},
            -- vivec, canon quarters
            [0x03500b] = {cell="vivec, canon quarters", yaw=180},
            [0x03500c] = {cell="vivec, canon quarters", yaw=180},
            -- vivec, jobasha's rare books
            [0x03543f] = {cell="vivec, jobasha's rare books", yaw=180},
            -- vivec, lucretinaus olcinius: trader
            [0x03f89e] = {cell="vivec, lucretinaus olcinius: trader", yaw=180},
            -- vivec, milo's quarters
            [0x072f04] = {cell="vivec, milo's quarters", yaw=180},
            -- vivec, miun-gei: enchanter
            [0x035717] = {cell="vivec, miun-gei: enchanter", yaw=180},
            -- vivec, saren manor
            [0x02df48] = {cell="vivec, saren manor", yaw=180},
            [0x02dfa1] = {cell="vivec, saren manor", yaw=180},
            -- vivec, simine fralinie: bookseller
            [0x041980] = {cell="vivec, simine fralinie: bookseller", yaw=180},
            -- vivec, st. delyn glassworker's hall
            [0x02c1f3] = {cell="vivec, st. delyn glassworker's hall", yaw=180},
            [0x02c1f6] = {cell="vivec, st. delyn glassworker's hall", yaw=180},
            [0x02c1fd] = {cell="vivec, st. delyn glassworker's hall", yaw=180},
            [0x02c1fe] = {cell="vivec, st. delyn glassworker's hall", yaw=180},
            -- vivec, st. delyn waist south-two
            [0x026e14] = {cell="vivec, st. delyn waist south-two", yaw=180},
            -- vivec, st. olms waist south-one
            [0x0450ed] = {cell="vivec, st. olms waist south-one", yaw=180},
            -- vivec, the abbey of st. delyn the wise
            [0x02c338] = {cell="vivec, the abbey of st. delyn the wise", yaw=180},
            -- vivec, the lizard's head
            [0x03b160] = {cell="vivec, the lizard's head", yaw=180},
            -- vos, maela kaushad's farmhouse
            [0x030ad9] = {cell="vos, maela kaushad's farmhouse", yaw=180},
            -- vos, varo tradehouse entrance
            [0x0561dc] = {cell="vos, varo tradehouse entrance", yaw=180},
        },
        berthLongTolerance = 31, restingHalfWidth = 14, alternativePositions = {-18, 18},
        supportSettleSeconds = 0.12, supportEpsilon = 0.25, supportTimeoutSeconds = 4, floorProbeDepth = 280, floorProbeLift = 20, floorSupportGap = 30,
        floorBedHeight = 22, highBedHeight = 69, climbHeight = 112,
        wakeOnFootsteps = true, wakeNoiseRate = 8, wakeHearingDistance = 230,
        attackedRiseSpeed = 2.5,
        cameraTargetInset = 12, cameraTargetHeight = 25, cameraClearance = 5, cameraMinDistance = 170,
        -- Try the aisle, then either end, the opposite side and a high angle in tight rooms.
        cameraEyes = {{-165,223,86},{165,223,86},{0,223,86},{-225,55,105},{225,55,105},
            {-165,-223,86},{165,-223,86},{0,-70,165}},
        routeTimeoutSeconds = 20, placementTimeoutSeconds = 2,
        holdHours = 23, poseLoops = 65535, riseTimeoutSeconds = 8,
    },
    propertyRest = {
        enabled=true,
        housing={ -- Native quest stages, not ownership inferred from having a key/killing the owner.
            ["balmora, caius cosades' house"]={quest='a2_4_milocaiusgone',stage=5},
            ["pelagiad, ahnassi's house"]={quest='romance_ahnassi',stage=80},
            ['rethan manor']={quest='hh_stronghold',stage=100},
            ['indarys manor']={quest='hr_stronghold',stage=100},
            ['tel uvirith, tower lower']={quest='ht_stronghold',stage=100},
            ['tel uvirith, tower upper']={quest='ht_stronghold',stage=100},
            ['tel uvirith, tower dungeon']={quest='ht_stronghold',stage=100},
            ["raven rock, factor's estate"]={quest='co_estate',stage=50},
            ["skaal village, the blodskaal's house"]={quest='bm_skaalattack',stage=100,maxStage=105},
        },
    },
    propertyWatch = { -- TEST: reviewed PRIVATE residents / SHOP owners check lost visitors.
        enabled=true,debugLogging=true,
        watchMixedHomes=true, -- Reviewed MIXED homes/manors: watching residents only, no access restriction.
        watchShopOwners=true, -- Reviewed SHOP owners; does not restrict public/mixed shop access.
        sightLossDelaySeconds=0.75,visibleSettleSeconds=0.0, -- Continuous obstruction/invisibility; sight reacquisition ends checking immediately.
        pollSeconds=0.25,offerSeconds=0.75,leaseSeconds=1.5,
        pickRange=1600,innerDistance=140,desiredDistance=220,outerDistance=300,
        travelRefreshSeconds=0.75,travelRetargetDistance=64,lostSightSeconds=8.0,
        searchInspectSeconds=4.0,searchSweepDegrees=360, -- Separate bounded inspection after arrival.
        heardLookSeconds=2.0,doorAvoidTimeoutSeconds=6.0, -- PRIVATE resident cue turn / native door avoidance.
        heardInvestigationEnabled=true, -- One PRIVATE resident guard may inspect an audible point before vision.
        heardInvestigationClassIds={guard=true,['ordinator guard']=true}, -- Exact record class IDs, not localized names.
        heardInvestigationNpcIds={['bolyn elval']=true}, -- Authored guard-quarter resident with Archer class; false excludes.
        lostSightArrivalDistance=128, -- Frozen last-seen point; native Travel arrival tolerance.
        runEnabled=true,runStartDistance=450,runStopDistance=300, -- Separation gate + hysteresis; independent of player gait.
        runRetreatSampleSeconds=0.75,runRetreatMinSpeed=60, -- Both gap growth and actual outward motion (units/s).
        runOnLostSight=true, -- Established watch hurries to last evidence; initial approach stays walking.
        runPathRefreshSeconds=0.75,runPathPointDistance=40,runPathDestinationTolerance=128,
        runTurnDegreesPerSecond=240,runMoveAngleDegrees=60,
        runStuckSeconds=1.5,runProgressDistance=16,runRetrySeconds=2.0,
        openDoors=true,doorProbeSeconds=0.25,doorReachDistance=256,
        doorProbePastPointDistance=128,doorRetrySeconds=1.0,
        doorSightGraceSeconds=2.0, -- One bounded extra interval after opening during visual loss.
        holdDurationSeconds=86400, -- 24 game hours; distinct bounded native standing package.
        turnDegreesPerSecond=180,homeArrivalDistance=64,returnTimeoutSeconds=20,
        packagePositionTolerance=0.01,hostileFightThreshold=80,
        -- nil uses the existing stealthPrototype.warningThreshold (no new detection formula).
        confirmationThreshold=nil,
        permittedCells={}, -- Explicit whole-cell invitation/test exemptions by canonical cell ID.
        excludedNpcIds={}, -- Explicit actor exclusions; no auto-exemption for services or faction.
    },
    propertyDebug = { -- TEMPORARY diagnostic only; no gameplay/ownership changes.
        enabled = true,
        entryDelaySeconds = 0.35, -- let the entered interior finish activating
        minPartialNameTokenCharacters = 4,
        maxPartialNameSuffixCharacters = 2,
        maxExamplesPerOwner = 3,
        maxReadErrorExamples = 3,
        nameMatchIgnoredTokens = {'the','of','house','shop','store','guild','temple',
            'дом','лавка','магазин','гильдия','храм'},
        bedTokens = {'bed','bedroll','futon','кровать','постель','лежанка'},
        furnitureTokens = {'chair','bench','stool','table','shelf','cupboard',
            'couch','sofa','стул','скамья','табурет','стол','полка','шкаф','диван'},
        hospitalityCellTokens = {'tavern','inn','cornerclub','corner club',
            'таверна','трактир','гостиница','угловой клуб'},
        factionCellTokens = {'guild','temple','fort','гильдия','храм','форт'},
        innkeeperClassTokens = {'publican','innkeeper','трактирщик'},
    },
    spellBuying={
        -- Player-facing quote at neutral disposition without barter bonuses.
        neutralPriceByRank={novice=300,apprentice=1000,adept=2000,expert=5000,master=15000},
    },
    -- Selected clothing channels/releases share prepared casting; native charge
    -- replaces Magicka/scroll copies. TEST / NOT FINAL balance values.
    channelItems = {enabled=true,
        -- Selected bound-armor helmets reuse the ordinary eight-piece owner.
        -- These source traits exist on its cuirass, never on the replaced helm.
        -- TEST / NOT FINAL. No shield and no native Reflect/Spell Absorption.
        boundArmor={spellId='requiem_conj_bound_armor',baseDuration=120,bonuses={
            plain={markerSpellId='requiem_item_ba_plain'},
            magic={markerSpellId='requiem_item_ba_magic',magicResistance=15},
            absorption={markerSpellId='requiem_item_ba_absorb',spellAbsorption=15},
            shock={markerSpellId='requiem_item_ba_shock',shockResistance=25},
        }},ashamanu={spellId='requiem_item_ashamanu_heal',health=50,
        cureEffectIds={'curecommondisease','cureblightdisease'}},
        -- TEST / NOT FINAL. Crafted active apparel uses the same selected-item
        -- profiles, packet payment and spell executors as found apparel. A soul
        -- defines capacity; utility powers and release costs remain explicit.
        creation={chargeFromSoulMultiplier=1,effectiveSkill=25,forms={
            item_bound_armor={transferable=false,templateId='demon helm',minimumCapacity=80,minimumSoulPower=120},
            item_almsivi={transferable=false,templateId='amulet of almsivi intervention',minimumCapacity=20,minimumSoulPower=40},
            item_divine={transferable=false,templateId='amulet of divine intervention',minimumCapacity=20,minimumSoulPower=40},
            item_mark={transferable=false,templateId='amulet of mark',minimumCapacity=30,minimumSoulPower=90},
            item_recall={transferable=false,templateId='amulet of recall',minimumCapacity=30,minimumSoulPower=90},
            item_waterwalking={transferable=false,templateId='amulet of water walking',minimumCapacity=40,minimumSoulPower=60},
            item_levitation={templateId='amulet of levitating',minimumCapacity=80,minimumSoulPower=120},
            item_open_novice={transferable=false,templateId='hawkshaw ring',minimumCapacity=20,minimumSoulPower=40},
            item_open_apprentice={templateId="ondusi's key",minimumCapacity=40,minimumSoulPower=80},
            item_detect_enchantment={templateId='detect_enchantment_ring',minimumCapacity=40,minimumSoulPower=60},
            item_telekinesis={templateId='ring of telekinesis_unique',minimumCapacity=40,minimumSoulPower=60},
            item_restore_health={templateId='amulet of ashamanu (unique)',minimumCapacity=40,minimumSoulPower=120,
                chargeCost=106,health=50,cureEffectIds={},nameKey='EnchantingActiveRestoreHealth',
                descriptionKey='EnchantingActiveRestoreHealthDescription'},
            item_cure_common={templateId='amulet of ashamanu (unique)',minimumCapacity=20,minimumSoulPower=40,
                chargeCost=8,health=0,cureEffectIds={'curecommondisease'},nameKey='ScrollCureCommonEffectName',
                descriptionKey='EnchantingActiveCureCommonDescription',nativeEffectId='curecommondisease'},
            item_cure_blight={templateId='amulet of ashamanu (unique)',minimumCapacity=60,minimumSoulPower=120,
                chargeCost=40,health=0,cureEffectIds={'cureblightdisease'},nameKey='ScrollCureBlightEffectName',
                descriptionKey='EnchantingActiveCureBlightDescription',nativeEffectId='cureblightdisease'},
        }},profiles={
        {recordId='demon helm',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='bound gauntlets_en',enchantmentId='requiem_helm_demon_en',
            markerEffectId='requiem_item_ba_plain_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='plain',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='devil helm',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='devil helm_en',enchantmentId='requiem_helm_devil_en',
            markerEffectId='requiem_item_ba_magic_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='magic',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorMagicDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='fiend helm',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='fiend_helm_en',enchantmentId='requiem_helm_fiend_en',
            markerEffectId='requiem_item_ba_shock_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='shock',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorShockDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='demon cephalopod',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='bound cuirass_en',enchantmentId='requiem_helm_demon_ceph_en',
            markerEffectId='requiem_item_ba_plain_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='plain',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='devil cephalopod helm',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='devil cephalopod',enchantmentId='requiem_helm_devil_ceph_en',
            markerEffectId='requiem_item_ba_absorb_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='absorption',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorAbsorbDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='demon mole crab',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='bound boots_en',enchantmentId='requiem_helm_demon_crab_en',
            markerEffectId='requiem_item_ba_plain_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='plain',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='devil mole crab helm',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=0,sourceArmorType=0,
            sourceEnchantmentId='devil mole crab',enchantmentId='requiem_helm_devil_crab_en',
            markerEffectId='requiem_item_ba_absorb_fx',nativeEffectId='boundcuirass',
            spellId='requiem_conj_bound_armor',boundArmorBonus='absorption',castType='release',school='conjuration',
            descriptionKey='ChannelItemBoundArmorAbsorbDescription',effectNameKey='SpellBoundArmorName',
            maxCharge=600,chargeCost=120,effectiveSkill=25,
            disenchantable=true,teaches='item_bound_armor',reason='ok'},
        {recordId='amulet of levitating',sourceEnchantmentId='levitate_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_levitation_en',markerEffectId='requiem_item_levitation_marker',
            nativeEffectId='levitate',spellId='requiem_alt_levitation',castType='channel',
            descriptionKey='ChannelItemLevitationDescription',effectNameKey='SpellLevitationName',
            maxCharge=600,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='boots_apostle_unique',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=5,sourceArmorType=5,
            sourceEnchantmentId='weight of the apostle',enchantmentId='requiem_boots_apostle_en',
            markerEffectId='requiem_boots_apostle_marker',nativeEffectId='levitate',
            spellId='requiem_alt_levitation',castType='channel',
            descriptionKey='ChannelItemApostleBootsDescription',effectNameKey='SpellLevitationName',
            maxCharge=1200,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='boots_apostle_unique_x',sourceFile='Tribunal.esm',sourceKind='armor',sourceType=5,sourceArmorType=5,
            sourceEnchantmentId='weight of the apostle',enchantmentId='requiem_boots_apostle_en',
            markerEffectId='requiem_boots_apostle_marker',nativeEffectId='levitate',
            spellId='requiem_alt_levitation',castType='channel',
            descriptionKey='ChannelItemApostleBootsDescription',effectNameKey='SpellLevitationName',
            maxCharge=1200,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='dwemer_boots of flying',sourceFile='Morrowind.esm',sourceKind='armor',sourceType=5,sourceArmorType=5,
            sourceEnchantmentId='wild levitate_en',enchantmentId='requiem_boots_dwemer_en',
            markerEffectId='requiem_boots_dwemer_marker',nativeEffectId='levitate',
            spellId='requiem_alt_levitation',castType='channel',
            descriptionKey='ChannelItemDwemerBootsDescription',effectNameKey='SpellLevitationName',
            maxCharge=300,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='amulet of water walking',sourceEnchantmentId='water walking_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_waterwalk_en',markerEffectId='requiem_item_waterwalk_marker',
            nativeEffectId='waterwalking',spellId='requiem_alt_water_walking',castType='channel',
            descriptionKey='ChannelItemWaterWalkingDescription',effectNameKey='SpellWaterWalkingName',
            maxCharge=600,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=true,teaches='item_waterwalking',reason='ok'},
        {recordId='amulet of almsivi intervention',sourceEnchantmentId='almsivi intervention_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_almsivi_en',markerEffectId='requiem_item_almsivi_marker',
            nativeEffectId='almsiviintervention',spellId='almsivi intervention',castType='release',school='mysticism',
            descriptionKey='ChannelItemAlmsiviDescription',effectNameKey='ChannelItemAlmsiviName',
            maxCharge=40,chargeCost=8,effectiveSkill=25,
            disenchantable=true,teaches='item_almsivi',reason='ok'},
        {recordId='amulet of divine intervention',sourceEnchantmentId='divine intervention_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_divine_en',markerEffectId='requiem_item_divine_marker',
            nativeEffectId='divineintervention',spellId='divine intervention',castType='release',school='mysticism',
            descriptionKey='ChannelItemDivineDescription',effectNameKey='ChannelItemDivineName',
            maxCharge=40,chargeCost=8,effectiveSkill=25,
            disenchantable=true,teaches='item_divine',reason='ok'},
        {recordId='amulet of mark',sourceEnchantmentId='mark_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_mark_en',markerEffectId='requiem_item_mark_marker',
            nativeEffectId='mark',spellId='mark',castType='release',school='mysticism',
            descriptionKey='ChannelItemMarkDescription',effectNameKey='ChannelItemMarkName',
            maxCharge=90,chargeCost=18,effectiveSkill=25,
            disenchantable=true,teaches='item_mark',reason='ok'},
        {recordId='amulet of recall',sourceEnchantmentId='recall_en',sourceClothingType=9,
            enchantmentId='requiem_amulet_recall_en',markerEffectId='requiem_item_recall_marker',
            nativeEffectId='recall',spellId='recall',castType='release',school='mysticism',
            descriptionKey='ChannelItemRecallDescription',effectNameKey='ChannelItemRecallName',
            maxCharge=90,chargeCost=18,effectiveSkill=25,
            disenchantable=true,teaches='item_recall',reason='ok'},
        {recordId='amulet of ashamanu (unique)',sourceEnchantmentId='ashamanu\'s blessing',sourceClothingType=9,
            enchantmentId='requiem_amulet_ashamanu_en',markerEffectId='requiem_item_ashamanu_marker',
            nativeEffectId='restorehealth',spellId='requiem_item_ashamanu_heal',castType='release',school='restoration',
            descriptionKey='ChannelItemAshamanuDescription',effectNameKey='ChannelItemAshamanuName',
            maxCharge=530,chargeCost=106,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='hawkshaw ring',sourceEnchantmentId='tevral\'s hawkshaw_en',sourceClothingType=8,
            enchantmentId='requiem_ring_hawkshaw_en',markerEffectId='requiem_item_hawkshaw_marker',
            nativeEffectId='open',markerRange='target',spellId='requiem_alt_knock_1',castType='release',school='alteration',
            descriptionKey='ChannelItemHawkshawDescription',effectNameKey='ChannelItemHawkshawName',
            knockMaxTier=1,maxCharge=50,chargeCost=10,effectiveSkill=25,
            disenchantable=true,teaches='item_open_novice',reason='ok'},
        {recordId='ondusi\'s key',sourceEnchantmentId='ondusi\'s open door_en',sourceClothingType=8,
            enchantmentId='requiem_ring_ondusi_en',markerEffectId='requiem_item_ondusi_marker',
            nativeEffectId='open',markerRange='target',spellId='requiem_alt_knock_1',castType='release',school='alteration',
            descriptionKey='ChannelItemOndusiDescription',effectNameKey='ChannelItemOndusiName',
            knockMaxTier=2,maxCharge=100,chargeCost=20,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='adusamsi\'s_ring',sourceEnchantmentId='divine intervention_en',sourceClothingType=8,
            enchantmentId='requiem_ring_adusamsi_en',markerEffectId='requiem_item_adusamsi_marker',
            nativeEffectId='divineintervention',spellId='divine intervention',castType='release',school='mysticism',
            descriptionKey='ChannelItemDivineDescription',effectNameKey='ChannelItemDivineName',
            maxCharge=40,chargeCost=8,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='detect_enchantment_ring',sourceEnchantmentId='detect enchantment_en',sourceClothingType=8,
            enchantmentId='requiem_ring_detect_ench_en',markerEffectId='requiem_item_detect_ench_marker',
            nativeEffectId='detectenchantment',spellId='requiem_detect_enchantment_spell',castType='channel',school='mysticism',
            descriptionKey='ChannelItemDetectEnchantmentDescription',effectNameKey='DetectEnchantmentEffectName',
            maxCharge=250,chargePerSecond=4,chargeInterval=0.5,chargeCost=2,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='mark_ring',sourceEnchantmentId='markring_en',sourceClothingType=8,
            enchantmentId='requiem_ring_mark_en',markerEffectId='requiem_item_rmark_marker',
            nativeEffectId='mark',spellId='mark',castType='release',school='mysticism',
            descriptionKey='ChannelItemMarkDescription',effectNameKey='ChannelItemMarkName',
            maxCharge=90,chargeCost=18,effectiveSkill=25,
            disenchantable=true,teaches='item_mark',reason='ok'},
        {recordId='recall_ring',sourceEnchantmentId='recallring_en',sourceClothingType=8,
            enchantmentId='requiem_ring_recall_en',markerEffectId='requiem_item_rrecall_marker',
            nativeEffectId='recall',spellId='recall',castType='release',school='mysticism',
            descriptionKey='ChannelItemRecallDescription',effectNameKey='ChannelItemRecallName',
            maxCharge=90,chargeCost=18,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
        {recordId='ring of telekinesis_unique',sourceEnchantmentId='telekinesis_en',sourceClothingType=8,
            enchantmentId='requiem_ring_distant_hand_en',markerEffectId='requiem_item_telekinesis_marker',
            nativeEffectId='telekinesis',spellId='requiem_telekinesis',castType='channel',
            descriptionKey='ChannelItemTelekinesisDescription',effectNameKey='PhysicsTelekinesisSpellName',
            maxCharge=300,chargePerSecond=10,chargeInterval=0.5,chargeCost=5,effectiveSkill=25,
            disenchantable=false,reason='channel-item'},
    }},
    channelScrolls = {
        -- Authored base-game BOOK aliases. Original IDs retain their world and
        -- quest references; the shared scroll pipeline owns every new effect.
        originalReplacements = {
            enabled = true,
            testBootstrap = {
                enabled = true, count = 3,
                -- All mapped originals are granted from recordDefinitions.
                -- These four keep their native casting and have no alias.
                nativeRecordIds = {
                    'sc_divineintervention', 'sc_almsiviintervention',
                    'sc_mark', 'sc_leaguestep',
                },
            },
        },
        enabled = true,
        effectiveSkill = 25, -- All scroll effect scaling uses this school-skill value.
        -- Objective BOOK values; aliases use their full target profile price.
        -- Rank baseline: Novice50 / Apprentice100 / Adept150 / Expert250 / Master500.
        -- Knock uses its lock ceiling; fixed Armor scales across seven profiles.
        -- Icarian Flight has an explicit 200-gold price.
        -- Self/Touch variants use their own spell rank; exact target aliases agree.
        -- TEST / NOT FINAL: merchant quotes still use the existing barter rules.
        economy = {
            weight = 0.2,
            values = {
                levitation = 150,
                waterWalking = 100,
                waterBreathing = 100,
                burden = 100,
                jump = 100,
                icarianFlight = 200,
                knockApprentice = 100,
                knockExpert = 250,
                knockMaster = 500,
                mageArmor1 = 50,
                mageArmor2 = 100,
                mageArmor3 = 150,
                mageArmor4 = 200,
                mageArmor5 = 250,
                mageArmor6 = 350,
                mageArmor7 = 500,
                summonAncestralGhost = 50,
                summonSkeletalMinion = 50,
                summonScamp = 50,
                summonBonewalker = 100,
                summonClannfear = 100,
                summonFlameAtronach = 100,
                summonGreaterBonewalker = 150,
                summonDremora = 150,
                summonFrostAtronach = 150,
                summonHunger = 250,
                summonDaedroth = 250,
                summonWingedTwilight = 250,
                summonStormAtronach = 250,
                summonOgrim = 250,
                summonBonelord = 250,
                summonLich = 500,
                summonGoldenSaint = 500,
                summonDarkSeducer = 500,
                boundDagger = 50,
                boundShortsword = 100,
                boundLongsword = 100,
                boundGreatsword = 100,
                boundWaraxe = 100,
                boundBattleaxe = 100,
                boundMace = 100,
                boundWarhammer = 100,
                boundStaff = 100,
                boundSpear = 100,
                boundHeavyBow = 100,
                boundHeavyCrossbow = 100,
                boundArmor = 150,
                boundShield = 150,
                firebolt = 100,
                icyShard = 100,
                lightningBolt = 100,
                lightningJolt = 100,
                fireball = 150,
                icesphere = 150,
                chainLightning = 150,
                fireCloak = 150,
                frostCloak = 150,
                lightningCloak = 150,
                detectLife = 150,
                detectKey = 50,
                detectEnchantment = 100,
                detectContainer = 50,
                detectIngredient = 50,
                detectOre = 50,
                detectObjects = 150,
                detectUndead = 150,
                detectDaedra = 150,
                detectConstruct = 150,
                detectPresence = 250,
                cureCommon = 100,
                cureCommonTouch = 100,
                cureBlight = 150,
                cureBlightTouch = 150,
                curePoison = 100,
                curePoisonTouch = 150,
                panaceaTouch = 150,
                commandDaedra = 150,
                healSelf2 = 150,
                healingAura1 = 50,
                healingAura1Touch = 100,
                illusionCourage = 50,
                illusionCharm = 100,
                illusionCalm = 100,
                illusionFear = 100,
                illusionFrenzy = 100,
                illusionSound = 100,
                illusionBlind = 100,
                illusionInvisibility = 150,
                illusionSleep = 150,
                illusionSilence = 250,
            },
            nativeValues = {
                sc_divineintervention = 200, sc_almsiviintervention = 200,
                sc_mark = 200, sc_leaguestep = 200,
            },
        },
        catalog = {'levitation', 'waterWalking', 'waterBreathing', 'burden', 'jump', 'icarianFlight',
            'knockApprentice', 'knockExpert', 'knockMaster',
            'mageArmor1', 'mageArmor2', 'mageArmor3', 'mageArmor4', 'mageArmor5', 'mageArmor6', 'mageArmor7',
            'summonAncestralGhost', 'summonSkeletalMinion', 'summonScamp', 'summonBonewalker',
            'summonClannfear', 'summonFlameAtronach', 'summonGreaterBonewalker', 'summonDremora',
            'summonFrostAtronach', 'summonHunger', 'summonDaedroth', 'summonWingedTwilight',
            'summonStormAtronach', 'summonOgrim', 'summonBonelord', 'summonLich',
            'summonGoldenSaint', 'summonDarkSeducer', 'boundDagger', 'boundShortsword',
            'boundLongsword', 'boundGreatsword', 'boundWaraxe', 'boundBattleaxe',
            'boundMace', 'boundWarhammer', 'boundStaff', 'boundSpear',
            'boundHeavyBow', 'boundHeavyCrossbow', 'boundArmor', 'boundShield',
            'firebolt', 'icyShard', 'lightningBolt', 'lightningJolt',
            'fireball', 'icesphere', 'chainLightning', 'fireCloak', 'frostCloak', 'lightningCloak',
            'detectLife', 'detectKey', 'detectEnchantment', 'detectContainer', 'detectIngredient', 'detectOre',
            'detectObjects', 'detectUndead', 'detectDaedra', 'detectConstruct', 'detectPresence',
            'cureCommon', 'cureCommonTouch', 'cureBlight', 'cureBlightTouch',
            'curePoison', 'curePoisonTouch', 'panaceaTouch', 'commandDaedra', 'healSelf2', 'healingAura1', 'healingAura1Touch',
            'illusionCourage', 'illusionCharm', 'illusionCalm', 'illusionFear', 'illusionFrenzy',
            'illusionSound', 'illusionBlind', 'illusionInvisibility', 'illusionSleep', 'illusionSilence'},
        levitation = {
            castType = 'channel',
            recordId = 'requiem_scroll_levitation',
            enchantmentId = 'requiem_scroll_levitation_channel',
            markerEffectId = 'requiem_scroll_levitation_marker',
            spellId = 'requiem_alt_levitation',
            templateBookId = 'sc_uthshandofheaven',
            nameKey = 'ScrollLevitationName',
            descriptionKey = 'ScrollLevitationDescription',
            nativeEffectId = 'levitate',
            effectNameKey = 'ScrollLevitationEffectName',
            -- Preparation and movement inherit the ordinary Levitation profile.
            -- A scroll pays neither its preparation cost nor channel upkeep.
        },
        waterWalking = {
            castType = 'channel',
            recordId = 'requiem_scroll_water_walking',
            enchantmentId = 'requiem_scroll_water_walking_channel',
            markerEffectId = 'requiem_scroll_water_walking_marker',
            spellId = 'requiem_alt_water_walking',
            templateBookId = 'sc_selynsmistslippers',
            nameKey = 'ScrollWaterWalkingName',
            descriptionKey = 'ScrollWaterWalkingDescription',
            nativeEffectId = 'waterwalking',
            effectNameKey = 'ScrollWaterWalkingEffectName',
            -- Inherit preparation, Ready-only input and the shallow-water rule.
        },
        waterBreathing = {
            castType = 'channel',
            recordId = 'requiem_scroll_water_breathing',
            enchantmentId = 'requiem_scroll_water_breathing_channel',
            markerEffectId = 'requiem_scroll_water_breathing_marker',
            spellId = 'requiem_alt_water_breathing',
            templateBookId = 'sc_daynarsairybubble',
            nameKey = 'ScrollWaterBreathingName',
            descriptionKey = 'ScrollWaterBreathingDescription',
            nativeEffectId = 'waterbreathing',
            effectNameKey = 'ScrollWaterBreathingEffectName',
            -- Inherit the ordinary two-second preparation and Ready-only input.
        },
        burden = {
            castType = 'release',
            recordId = 'requiem_scroll_burden',
            enchantmentId = 'requiem_scroll_burden_channel',
            markerEffectId = 'requiem_scroll_burden_marker',
            spellId = 'requiem_alt_burden',
            templateBookId = 'sc_fadersleadenflesh',
            nameKey = 'ScrollBurdenName',
            descriptionKey = 'ScrollBurdenDescription',
            nativeEffectId = 'burden',
            effectNameKey = 'ScrollBurdenEffectName',
            -- Existing ordinary prepared projectile; a miss remains a paid cast.
        },
        jump = {
            castType = 'release',
            recordId = 'requiem_scroll_jump',
            enchantmentId = 'requiem_scroll_jump_channel',
            markerEffectId = 'requiem_scroll_jump_marker',
            spellId = 'requiem_alt_jump',
            templateBookId = 'sc_tinurshoptoad',
            nameKey = 'ScrollJumpName',
            descriptionKey = 'ScrollJumpDescription',
            nativeEffectId = 'jump',
            effectNameKey = 'ScrollJumpEffectName',
            -- Existing one-jump charge; no native Slowfall payload from template.
        },
        icarianFlight = {
            castType = 'release',
            recordId = 'sc_icarianflight',
            enchantmentId = 'requiem_scroll_icarian_flight_channel',
            markerEffectId = 'requiem_scroll_icarian_flight_marker',
            spellId = 'requiem_alt_jump',
            templateBookId = 'sc_icarianflight',
            nameKey = 'ScrollIcarianFlightName',
            descriptionKey = 'ScrollIcarianFlightDescription',
            nativeEffectId = 'jump',
            effectNameKey = 'ScrollIcarianFlightEffectName',
            -- TEST: about a third of the base map in an unobstructed moving
            -- jump. Fixed HEIGHT multiplier; native fatigue/load still apply.
            jumpHeightMultiplier = 1000,
        },
        knockApprentice = {
            castType = 'release',
            recordId = 'requiem_scroll_knock_apprentice',
            enchantmentId = 'requiem_scroll_knock_apprentice_channel',
            markerEffectId = 'requiem_scroll_knock_apprentice_marker',
            spellId = 'requiem_alt_knock_1',
            templateBookId = 'sc_ondusisunhinging',
            nameKey = 'ScrollKnockApprenticeName',
            descriptionKey = 'ScrollKnockApprenticeDescription',
            nativeEffectId = 'open',
            effectNameKey = 'ScrollKnockApprenticeEffectName',
            markerOnTarget = true,
            knockMaxTier = 2,
        },
        knockExpert = {
            castType = 'release',
            recordId = 'requiem_scroll_knock_expert',
            enchantmentId = 'requiem_scroll_knock_expert_channel',
            markerEffectId = 'requiem_scroll_knock_expert_marker',
            spellId = 'requiem_alt_knock_2',
            templateBookId = 'sc_ondusisunhinging',
            nameKey = 'ScrollKnockExpertName',
            descriptionKey = 'ScrollKnockExpertDescription',
            nativeEffectId = 'open',
            effectNameKey = 'ScrollKnockExpertEffectName',
            markerOnTarget = true,
            knockMaxTier = 4,
        },
        knockMaster = {
            castType = 'release',
            recordId = 'requiem_scroll_knock_master',
            enchantmentId = 'requiem_scroll_knock_master_channel',
            markerEffectId = 'requiem_scroll_knock_master_marker',
            spellId = 'requiem_alt_knock_3',
            templateBookId = 'sc_ondusisunhinging',
            nameKey = 'ScrollKnockMasterName',
            descriptionKey = 'ScrollKnockMasterDescription',
            nativeEffectId = 'open',
            effectNameKey = 'ScrollKnockMasterEffectName',
            markerOnTarget = true,
            knockMaxTier = 5,
        },
        -- TEST balance: seven fixed-armor scrolls, matching Morrowind.esm
        -- Barrier I-VI + IX. Inherit BOOK visuals; central economy overrides; no native ENCH
        -- effects. Shared Mage Armor I preparation, fixed AR and lifetime.
        mageArmor1 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_1',
            enchantmentId = 'requiem_scroll_mage_armor_1_channel',
            markerEffectId = 'requiem_scroll_mage_armor_1_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_1_payload',
            armorRating = 20,
            armorDuration = 300,
            templateBookId = 'sc_firstbarrier',
            nameKey = 'ScrollMageArmor1Name',
            descriptionKey = 'ScrollMageArmor1Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor1EffectName',
        },
        mageArmor2 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_2',
            enchantmentId = 'requiem_scroll_mage_armor_2_channel',
            markerEffectId = 'requiem_scroll_mage_armor_2_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_2_payload',
            armorRating = 40,
            armorDuration = 300,
            templateBookId = 'sc_secondbarrier',
            nameKey = 'ScrollMageArmor2Name',
            descriptionKey = 'ScrollMageArmor2Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor2EffectName',
        },
        mageArmor3 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_3',
            enchantmentId = 'requiem_scroll_mage_armor_3_channel',
            markerEffectId = 'requiem_scroll_mage_armor_3_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_3_payload',
            armorRating = 60,
            armorDuration = 300,
            templateBookId = 'sc_thirdbarrier',
            nameKey = 'ScrollMageArmor3Name',
            descriptionKey = 'ScrollMageArmor3Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor3EffectName',
        },
        mageArmor4 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_4',
            enchantmentId = 'requiem_scroll_mage_armor_4_channel',
            markerEffectId = 'requiem_scroll_mage_armor_4_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_4_payload',
            armorRating = 80,
            armorDuration = 300,
            templateBookId = 'sc_fourthbarrier',
            nameKey = 'ScrollMageArmor4Name',
            descriptionKey = 'ScrollMageArmor4Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor4EffectName',
        },
        mageArmor5 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_5',
            enchantmentId = 'requiem_scroll_mage_armor_5_channel',
            markerEffectId = 'requiem_scroll_mage_armor_5_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_5_payload',
            armorRating = 100,
            armorDuration = 300,
            templateBookId = 'sc_fifthbarrier',
            nameKey = 'ScrollMageArmor5Name',
            descriptionKey = 'ScrollMageArmor5Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor5EffectName',
        },
        mageArmor6 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_6',
            enchantmentId = 'requiem_scroll_mage_armor_6_channel',
            markerEffectId = 'requiem_scroll_mage_armor_6_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_6_payload',
            armorRating = 120,
            armorDuration = 300,
            templateBookId = 'sc_sixthbarrier',
            nameKey = 'ScrollMageArmor6Name',
            descriptionKey = 'ScrollMageArmor6Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor6EffectName',
        },
        mageArmor7 = {
            castType = 'release',
            recordId = 'requiem_scroll_mage_armor_7',
            enchantmentId = 'requiem_scroll_mage_armor_7_channel',
            markerEffectId = 'requiem_scroll_mage_armor_7_marker',
            spellId = 'requiem_alt_mage_armor_1',
            armorSpellId = 'requiem_scroll_mage_armor_7_payload',
            armorRating = 140,
            armorDuration = 300,
            templateBookId = 'sc_ninthbarrier',
            nameKey = 'ScrollMageArmor7Name',
            descriptionKey = 'ScrollMageArmor7Description',
            nativeEffectId = 'shield',
            effectNameKey = 'ScrollMageArmor7EffectName',
        },
        -- New Conjuration selectors reuse existing summon/bound release profiles.
        -- BOOK templates provide vanilla visuals; central economy and effects are owned.
        summonAncestralGhost = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_ancestral_ghost',
            enchantmentId = 'requiem_scroll_summon_ancestral_ghost_channel',
            markerEffectId = 'requiem_scroll_summon_ancestral_ghost_marker',
            spellId = 'requiem_conj_summon_ancestral_ghost',
            templateBookId = 'sc_summonskeletalservant',
            nameKey = 'ScrollSummonAncestralGhostName',
            descriptionKey = 'ScrollSummonAncestralGhostDescription',
            nativeEffectId = 'summonancestralghost',
            effectNameKey = 'ScrollSummonAncestralGhostEffectName',
        },
        summonSkeletalMinion = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_skeletal_minion',
            enchantmentId = 'requiem_scroll_summon_skeletal_minion_channel',
            markerEffectId = 'requiem_scroll_summon_skeletal_minion_marker',
            spellId = 'requiem_conj_summon_skeletal_minion',
            templateBookId = 'sc_summonskeletalservant',
            nameKey = 'ScrollSummonSkeletalMinionName',
            descriptionKey = 'ScrollSummonSkeletalMinionDescription',
            nativeEffectId = 'summonskeletalminion',
            effectNameKey = 'ScrollSummonSkeletalMinionEffectName',
        },
        summonScamp = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_scamp',
            enchantmentId = 'requiem_scroll_summon_scamp_channel',
            markerEffectId = 'requiem_scroll_summon_scamp_marker',
            spellId = 'requiem_conj_summon_scamp',
            templateBookId = 'sc_summonskeletalservant',
            nameKey = 'ScrollSummonScampName',
            descriptionKey = 'ScrollSummonScampDescription',
            nativeEffectId = 'summonscamp',
            effectNameKey = 'ScrollSummonScampEffectName',
        },
        summonBonewalker = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_bonewalker',
            enchantmentId = 'requiem_scroll_summon_bonewalker_channel',
            markerEffectId = 'requiem_scroll_summon_bonewalker_marker',
            spellId = 'requiem_conj_summon_bonewalker',
            templateBookId = 'sc_summonflameatronach',
            nameKey = 'ScrollSummonBonewalkerName',
            descriptionKey = 'ScrollSummonBonewalkerDescription',
            nativeEffectId = 'summonbonewalker',
            effectNameKey = 'ScrollSummonBonewalkerEffectName',
        },
        summonClannfear = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_clannfear',
            enchantmentId = 'requiem_scroll_summon_clannfear_channel',
            markerEffectId = 'requiem_scroll_summon_clannfear_marker',
            spellId = 'requiem_conj_summon_clannfear',
            templateBookId = 'sc_summonflameatronach',
            nameKey = 'ScrollSummonClannfearName',
            descriptionKey = 'ScrollSummonClannfearDescription',
            nativeEffectId = 'summonclannfear',
            effectNameKey = 'ScrollSummonClannfearEffectName',
        },
        summonFlameAtronach = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_flame_atronach',
            enchantmentId = 'requiem_scroll_summon_flame_atronach_channel',
            markerEffectId = 'requiem_scroll_summon_flame_atronach_marker',
            spellId = 'requiem_conj_summon_flame_atronach',
            templateBookId = 'sc_summonflameatronach',
            nameKey = 'ScrollSummonFlameAtronachName',
            descriptionKey = 'ScrollSummonFlameAtronachDescription',
            nativeEffectId = 'summonflameatronach',
            effectNameKey = 'ScrollSummonFlameAtronachEffectName',
        },
        summonGreaterBonewalker = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_greater_bonewalker',
            enchantmentId = 'requiem_scroll_summon_greater_bonewalker_channel',
            markerEffectId = 'requiem_scroll_summon_greater_bonewalker_marker',
            spellId = 'requiem_conj_summon_greater_bonewalker',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonGreaterBonewalkerName',
            descriptionKey = 'ScrollSummonGreaterBonewalkerDescription',
            nativeEffectId = 'summongreaterbonewalker',
            effectNameKey = 'ScrollSummonGreaterBonewalkerEffectName',
        },
        summonDremora = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_dremora',
            enchantmentId = 'requiem_scroll_summon_dremora_channel',
            markerEffectId = 'requiem_scroll_summon_dremora_marker',
            spellId = 'requiem_conj_summon_dremora',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonDremoraName',
            descriptionKey = 'ScrollSummonDremoraDescription',
            nativeEffectId = 'summondremora',
            effectNameKey = 'ScrollSummonDremoraEffectName',
        },
        summonFrostAtronach = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_frost_atronach',
            enchantmentId = 'requiem_scroll_summon_frost_atronach_channel',
            markerEffectId = 'requiem_scroll_summon_frost_atronach_marker',
            spellId = 'requiem_conj_summon_frost_atronach',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonFrostAtronachName',
            descriptionKey = 'ScrollSummonFrostAtronachDescription',
            nativeEffectId = 'summonfrostatronach',
            effectNameKey = 'ScrollSummonFrostAtronachEffectName',
        },
        summonHunger = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_hunger',
            enchantmentId = 'requiem_scroll_summon_hunger_channel',
            markerEffectId = 'requiem_scroll_summon_hunger_marker',
            spellId = 'requiem_conj_summon_hunger',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonHungerName',
            descriptionKey = 'ScrollSummonHungerDescription',
            nativeEffectId = 'summonhunger',
            effectNameKey = 'ScrollSummonHungerEffectName',
        },
        summonDaedroth = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_daedroth',
            enchantmentId = 'requiem_scroll_summon_daedroth_channel',
            markerEffectId = 'requiem_scroll_summon_daedroth_marker',
            spellId = 'requiem_conj_summon_daedroth',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonDaedrothName',
            descriptionKey = 'ScrollSummonDaedrothDescription',
            nativeEffectId = 'summondaedroth',
            effectNameKey = 'ScrollSummonDaedrothEffectName',
        },
        summonWingedTwilight = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_winged_twilight',
            enchantmentId = 'requiem_scroll_summon_winged_twilight_channel',
            markerEffectId = 'requiem_scroll_summon_winged_twilight_marker',
            spellId = 'requiem_conj_summon_winged_twilight',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonWingedTwilightName',
            descriptionKey = 'ScrollSummonWingedTwilightDescription',
            nativeEffectId = 'summonwingedtwilight',
            effectNameKey = 'ScrollSummonWingedTwilightEffectName',
        },
        summonStormAtronach = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_storm_atronach',
            enchantmentId = 'requiem_scroll_summon_storm_atronach_channel',
            markerEffectId = 'requiem_scroll_summon_storm_atronach_marker',
            spellId = 'requiem_conj_summon_storm_atronach',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonStormAtronachName',
            descriptionKey = 'ScrollSummonStormAtronachDescription',
            nativeEffectId = 'summonstormatronach',
            effectNameKey = 'ScrollSummonStormAtronachEffectName',
        },
        summonOgrim = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_ogrim',
            enchantmentId = 'requiem_scroll_summon_ogrim_channel',
            markerEffectId = 'requiem_scroll_summon_ogrim_marker',
            spellId = 'requiem_conj_summon_ogrim',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonOgrimName',
            descriptionKey = 'ScrollSummonOgrimDescription',
            nativeEffectId = 'summondaedroth',
            effectNameKey = 'ScrollSummonOgrimEffectName',
        },
        summonBonelord = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_bonelord',
            enchantmentId = 'requiem_scroll_summon_bonelord_channel',
            markerEffectId = 'requiem_scroll_summon_bonelord_marker',
            spellId = 'requiem_conj_summon_bonelord',
            templateBookId = 'sc_summonfrostatronach',
            nameKey = 'ScrollSummonBonelordName',
            descriptionKey = 'ScrollSummonBonelordDescription',
            nativeEffectId = 'summonbonelord',
            effectNameKey = 'ScrollSummonBonelordEffectName',
        },
        summonLich = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_lich',
            enchantmentId = 'requiem_scroll_summon_lich_channel',
            markerEffectId = 'requiem_scroll_summon_lich_marker',
            spellId = 'requiem_conj_summon_lich',
            templateBookId = 'sc_summongoldensaint',
            nameKey = 'ScrollSummonLichName',
            descriptionKey = 'ScrollSummonLichDescription',
            nativeEffectId = 'summonbonelord',
            effectNameKey = 'ScrollSummonLichEffectName',
        },
        summonGoldenSaint = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_golden_saint',
            enchantmentId = 'requiem_scroll_summon_golden_saint_channel',
            markerEffectId = 'requiem_scroll_summon_golden_saint_marker',
            spellId = 'requiem_conj_summon_golden_saint',
            templateBookId = 'sc_summongoldensaint',
            nameKey = 'ScrollSummonGoldenSaintName',
            descriptionKey = 'ScrollSummonGoldenSaintDescription',
            nativeEffectId = 'summongoldensaint',
            effectNameKey = 'ScrollSummonGoldenSaintEffectName',
        },
        summonDarkSeducer = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_summon_dark_seducer',
            enchantmentId = 'requiem_scroll_summon_dark_seducer_channel',
            markerEffectId = 'requiem_scroll_summon_dark_seducer_marker',
            spellId = 'requiem_conj_summon_dark_seducer',
            templateBookId = 'sc_summongoldensaint',
            nameKey = 'ScrollSummonDarkSeducerName',
            descriptionKey = 'ScrollSummonDarkSeducerDescription',
            nativeEffectId = 'summongoldensaint',
            effectNameKey = 'ScrollSummonDarkSeducerEffectName',
        },
        boundDagger = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_dagger',
            enchantmentId = 'requiem_scroll_bound_dagger_channel',
            markerEffectId = 'requiem_scroll_bound_dagger_marker',
            spellId = 'requiem_conj_bound_dagger',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundDaggerName',
            descriptionKey = 'ScrollBoundDaggerDescription',
            nativeEffectId = 'bounddagger',
            effectNameKey = 'ScrollBoundDaggerEffectName',
        },
        boundShortsword = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_shortsword',
            enchantmentId = 'requiem_scroll_bound_shortsword_channel',
            markerEffectId = 'requiem_scroll_bound_shortsword_marker',
            spellId = 'requiem_conj_bound_shortsword',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundShortswordName',
            descriptionKey = 'ScrollBoundShortswordDescription',
            nativeEffectId = 'bounddagger',
            effectNameKey = 'ScrollBoundShortswordEffectName',
        },
        boundLongsword = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_longsword',
            enchantmentId = 'requiem_scroll_bound_longsword_channel',
            markerEffectId = 'requiem_scroll_bound_longsword_marker',
            spellId = 'requiem_conj_bound_longsword',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundLongswordName',
            descriptionKey = 'ScrollBoundLongswordDescription',
            nativeEffectId = 'boundlongsword',
            effectNameKey = 'ScrollBoundLongswordEffectName',
        },
        boundGreatsword = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_greatsword',
            enchantmentId = 'requiem_scroll_bound_greatsword_channel',
            markerEffectId = 'requiem_scroll_bound_greatsword_marker',
            spellId = 'requiem_conj_bound_greatsword',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundGreatswordName',
            descriptionKey = 'ScrollBoundGreatswordDescription',
            nativeEffectId = 'boundlongsword',
            effectNameKey = 'ScrollBoundGreatswordEffectName',
        },
        boundWaraxe = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_waraxe',
            enchantmentId = 'requiem_scroll_bound_waraxe_channel',
            markerEffectId = 'requiem_scroll_bound_waraxe_marker',
            spellId = 'requiem_conj_bound_waraxe',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundWaraxeName',
            descriptionKey = 'ScrollBoundWaraxeDescription',
            nativeEffectId = 'boundbattleaxe',
            effectNameKey = 'ScrollBoundWaraxeEffectName',
        },
        boundBattleaxe = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_battleaxe',
            enchantmentId = 'requiem_scroll_bound_battleaxe_channel',
            markerEffectId = 'requiem_scroll_bound_battleaxe_marker',
            spellId = 'requiem_conj_bound_battleaxe',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundBattleaxeName',
            descriptionKey = 'ScrollBoundBattleaxeDescription',
            nativeEffectId = 'boundbattleaxe',
            effectNameKey = 'ScrollBoundBattleaxeEffectName',
        },
        boundMace = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_mace',
            enchantmentId = 'requiem_scroll_bound_mace_channel',
            markerEffectId = 'requiem_scroll_bound_mace_marker',
            spellId = 'requiem_conj_bound_mace',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundMaceName',
            descriptionKey = 'ScrollBoundMaceDescription',
            nativeEffectId = 'boundmace',
            effectNameKey = 'ScrollBoundMaceEffectName',
        },
        boundWarhammer = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_warhammer',
            enchantmentId = 'requiem_scroll_bound_warhammer_channel',
            markerEffectId = 'requiem_scroll_bound_warhammer_marker',
            spellId = 'requiem_conj_bound_warhammer',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundWarhammerName',
            descriptionKey = 'ScrollBoundWarhammerDescription',
            nativeEffectId = 'boundmace',
            effectNameKey = 'ScrollBoundWarhammerEffectName',
        },
        boundStaff = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_staff',
            enchantmentId = 'requiem_scroll_bound_staff_channel',
            markerEffectId = 'requiem_scroll_bound_staff_marker',
            spellId = 'requiem_conj_bound_staff',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundStaffName',
            descriptionKey = 'ScrollBoundStaffDescription',
            nativeEffectId = 'boundmace',
            effectNameKey = 'ScrollBoundStaffEffectName',
        },
        boundSpear = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_spear',
            enchantmentId = 'requiem_scroll_bound_spear_channel',
            markerEffectId = 'requiem_scroll_bound_spear_marker',
            spellId = 'requiem_conj_bound_spear',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundSpearName',
            descriptionKey = 'ScrollBoundSpearDescription',
            nativeEffectId = 'boundspear',
            effectNameKey = 'ScrollBoundSpearEffectName',
        },
        boundHeavyBow = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_heavy_bow',
            enchantmentId = 'requiem_scroll_bound_heavy_bow_channel',
            markerEffectId = 'requiem_scroll_bound_heavy_bow_marker',
            spellId = 'requiem_conj_bound_heavy_bow',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundHeavyBowName',
            descriptionKey = 'ScrollBoundHeavyBowDescription',
            nativeEffectId = 'boundlongbow',
            effectNameKey = 'ScrollBoundHeavyBowEffectName',
        },
        boundHeavyCrossbow = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_heavy_crossbow',
            enchantmentId = 'requiem_scroll_bound_heavy_crossbow_channel',
            markerEffectId = 'requiem_scroll_bound_heavy_crossbow_marker',
            spellId = 'requiem_conj_bound_heavy_crossbow',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundHeavyCrossbowName',
            descriptionKey = 'ScrollBoundHeavyCrossbowDescription',
            nativeEffectId = 'boundlongbow',
            effectNameKey = 'ScrollBoundHeavyCrossbowEffectName',
        },
        boundArmor = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_armor',
            enchantmentId = 'requiem_scroll_bound_armor_channel',
            markerEffectId = 'requiem_scroll_bound_armor_marker',
            spellId = 'requiem_conj_bound_armor',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundArmorName',
            descriptionKey = 'ScrollBoundArmorDescription',
            nativeEffectId = 'boundcuirass',
            effectNameKey = 'ScrollBoundArmorEffectName',
        },
        boundShield = {
            castType = 'release', school = 'conjuration',
            recordId = 'requiem_scroll_bound_shield',
            enchantmentId = 'requiem_scroll_bound_shield_channel',
            markerEffectId = 'requiem_scroll_bound_shield_marker',
            spellId = 'requiem_conj_bound_shield',
            templateBookId = 'sc_lordmhasvengeance',
            nameKey = 'ScrollBoundShieldName',
            descriptionKey = 'ScrollBoundShieldDescription',
            nativeEffectId = 'boundshield',
            effectNameKey = 'ScrollBoundShieldEffectName',
        },
        -- Apprentice/Adept Destruction scrolls inherit only BOOK appearance
        -- and economy; owned inert selectors dispatch the existing executors.
        firebolt = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_firebolt',
            enchantmentId = 'requiem_scroll_firebolt_channel',
            markerEffectId = 'requiem_scroll_firebolt_marker',
            spellId = 'requiem_firebolt',
            templateBookId = 'sc_taldamsscorcher',
            nameKey = 'ScrollFireboltName',
            descriptionKey = 'ScrollFireboltDescription',
            nativeEffectId = 'firedamage',
            effectNameKey = 'ScrollFireboltEffectName',
            markerOnTarget = true,
        },
        icyShard = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_icy_shard',
            enchantmentId = 'requiem_scroll_icy_shard_channel',
            markerEffectId = 'requiem_scroll_icy_shard_marker',
            spellId = 'requiem_icy_shard',
            templateBookId = 'sc_drathiswinterguest',
            nameKey = 'ScrollIcyShardName',
            descriptionKey = 'ScrollIcyShardDescription',
            nativeEffectId = 'frostdamage',
            effectNameKey = 'ScrollIcyShardEffectName',
            markerOnTarget = true,
        },
        lightningBolt = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_lightning_bolt',
            enchantmentId = 'requiem_scroll_lightning_bolt_channel',
            markerEffectId = 'requiem_scroll_lightning_bolt_marker',
            spellId = 'requiem_lightning_bolt',
            templateBookId = 'sc_inaschastening',
            nameKey = 'ScrollLightningBoltName',
            descriptionKey = 'ScrollLightningBoltDescription',
            nativeEffectId = 'shockdamage',
            effectNameKey = 'ScrollLightningBoltEffectName',
            markerOnTarget = true,
        },
        lightningJolt = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_lightning_jolt',
            enchantmentId = 'requiem_scroll_lightning_jolt_channel',
            markerEffectId = 'requiem_scroll_lightning_jolt_marker',
            spellId = 'requiem_lightning_jolt',
            templateBookId = 'sc_inaschastening',
            nameKey = 'ScrollLightningJoltName',
            descriptionKey = 'ScrollLightningJoltDescription',
            nativeEffectId = 'shockdamage',
            effectNameKey = 'ScrollLightningJoltEffectName',
            markerOnTarget = true,
        },
        fireball = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_fireball',
            enchantmentId = 'requiem_scroll_fireball_channel',
            markerEffectId = 'requiem_scroll_fireball_marker',
            spellId = 'requiem_fireball',
            templateBookId = 'sc_elementalburstfire',
            nameKey = 'ScrollFireballName',
            descriptionKey = 'ScrollFireballDescription',
            nativeEffectId = 'firedamage',
            effectNameKey = 'ScrollFireballEffectName',
            markerOnTarget = true,
        },
        icesphere = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_icesphere',
            enchantmentId = 'requiem_scroll_icesphere_channel',
            markerEffectId = 'requiem_scroll_icesphere_marker',
            spellId = 'requiem_icesphere',
            templateBookId = 'sc_elementalburstfrost',
            nameKey = 'ScrollIcesphereName',
            descriptionKey = 'ScrollIcesphereDescription',
            nativeEffectId = 'frostdamage',
            effectNameKey = 'ScrollIcesphereEffectName',
            markerOnTarget = true,
        },
        chainLightning = {
            castType = 'release', school = 'destruction',
            destructionKind = 'projectile',
            recordId = 'requiem_scroll_chain_lightning',
            enchantmentId = 'requiem_scroll_chain_lightning_channel',
            markerEffectId = 'requiem_scroll_chain_lightning_marker',
            spellId = 'requiem_chain_lightning',
            templateBookId = 'sc_elementalburstshock',
            nameKey = 'ScrollChainLightningName',
            descriptionKey = 'ScrollChainLightningDescription',
            nativeEffectId = 'shockdamage',
            effectNameKey = 'ScrollChainLightningEffectName',
            markerOnTarget = true,
        },
        fireCloak = {
            castType = 'release', school = 'destruction',
            destructionKind = 'cloak',
            recordId = 'requiem_scroll_fire_cloak',
            enchantmentId = 'requiem_scroll_fire_cloak_channel',
            markerEffectId = 'requiem_scroll_fire_cloak_marker',
            spellId = 'requiem_fire_cloak',
            templateBookId = 'sc_selisfieryward',
            nameKey = 'ScrollFireCloakName',
            descriptionKey = 'ScrollFireCloakDescription',
            nativeEffectId = 'fireshield',
            effectNameKey = 'ScrollFireCloakEffectName',
        },
        frostCloak = {
            castType = 'release', school = 'destruction',
            destructionKind = 'cloak',
            recordId = 'requiem_scroll_frost_cloak',
            enchantmentId = 'requiem_scroll_frost_cloak_channel',
            markerEffectId = 'requiem_scroll_frost_cloak_marker',
            spellId = 'requiem_frost_cloak',
            templateBookId = 'sc_radiyasicymask',
            nameKey = 'ScrollFrostCloakName',
            descriptionKey = 'ScrollFrostCloakDescription',
            nativeEffectId = 'frostshield',
            effectNameKey = 'ScrollFrostCloakEffectName',
        },
        lightningCloak = {
            castType = 'release', school = 'destruction',
            destructionKind = 'cloak',
            recordId = 'requiem_scroll_lightning_cloak',
            enchantmentId = 'requiem_scroll_lightning_cloak_channel',
            markerEffectId = 'requiem_scroll_lightning_cloak_marker',
            spellId = 'requiem_lightning_cloak',
            templateBookId = 'sc_stormward',
            nameKey = 'ScrollLightningCloakName',
            descriptionKey = 'ScrollLightningCloakDescription',
            nativeEffectId = 'lightningshield',
            effectNameKey = 'ScrollLightningCloakEffectName',
        },
        -- Detection BOOK templates supply appearance only; no original record is replaced.
        detectLife = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'life',
            recordId = 'requiem_scroll_detect_life',
            enchantmentId = 'requiem_scroll_detect_life_channel',
            markerEffectId = 'requiem_scroll_detect_life_marker',
            spellId = 'requiem_detect_life_spell',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollDetectLifeName',
            descriptionKey = 'ScrollDetectLifeDescription',
            nativeEffectId = 'detectanimal',
            effectNameKey = 'ScrollDetectLifeEffectName',
        },
        detectKey = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'key',
            recordId = 'requiem_scroll_detect_key',
            enchantmentId = 'requiem_scroll_detect_key_channel',
            markerEffectId = 'requiem_scroll_detect_key_marker',
            spellId = 'requiem_detect_key_spell',
            templateBookId = 'sc_tevralshawkshaw',
            nameKey = 'ScrollDetectKeyName',
            descriptionKey = 'ScrollDetectKeyDescription',
            nativeEffectId = 'detectkey',
            effectNameKey = 'ScrollDetectKeyEffectName',
        },
        detectEnchantment = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'enchantment',
            recordId = 'requiem_scroll_detect_enchantment',
            enchantmentId = 'requiem_scroll_detect_enchantment_channel',
            markerEffectId = 'requiem_scroll_detect_enchantment_marker',
            spellId = 'requiem_detect_enchantment_spell',
            templateBookId = 'sc_mageseye',
            nameKey = 'ScrollDetectEnchantmentName',
            descriptionKey = 'ScrollDetectEnchantmentDescription',
            nativeEffectId = 'detectenchantment',
            effectNameKey = 'ScrollDetectEnchantmentEffectName',
        },
        detectContainer = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'container',
            recordId = 'requiem_scroll_detect_container',
            enchantmentId = 'requiem_scroll_detect_container_channel',
            markerEffectId = 'requiem_scroll_detect_container_marker',
            spellId = 'requiem_detect_container_spell',
            templateBookId = 'sc_tevralshawkshaw',
            nameKey = 'ScrollDetectContainerName',
            descriptionKey = 'ScrollDetectContainerDescription',
            nativeEffectId = 'detectkey',
            effectNameKey = 'ScrollDetectContainerEffectName',
        },
        detectIngredient = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'ingredient',
            recordId = 'requiem_scroll_detect_ingredient',
            enchantmentId = 'requiem_scroll_detect_ingredient_channel',
            markerEffectId = 'requiem_scroll_detect_ingredient_marker',
            spellId = 'requiem_detect_ingredient_spell',
            templateBookId = 'sc_tevralshawkshaw',
            nameKey = 'ScrollDetectIngredientName',
            descriptionKey = 'ScrollDetectIngredientDescription',
            nativeEffectId = 'detectkey',
            effectNameKey = 'ScrollDetectIngredientEffectName',
        },
        detectOre = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'ore',
            recordId = 'requiem_scroll_detect_ore',
            enchantmentId = 'requiem_scroll_detect_ore_channel',
            markerEffectId = 'requiem_scroll_detect_ore_marker',
            spellId = 'requiem_detect_ore_spell',
            templateBookId = 'sc_tevralshawkshaw',
            nameKey = 'ScrollDetectOreName',
            descriptionKey = 'ScrollDetectOreDescription',
            nativeEffectId = 'detectkey',
            effectNameKey = 'ScrollDetectOreEffectName',
        },
        detectObjects = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'objects',
            recordId = 'requiem_scroll_detect_objects',
            enchantmentId = 'requiem_scroll_detect_objects_channel',
            markerEffectId = 'requiem_scroll_detect_objects_marker',
            spellId = 'requiem_detect_objects_spell',
            templateBookId = 'sc_tevralshawkshaw',
            nameKey = 'ScrollDetectObjectsName',
            descriptionKey = 'ScrollDetectObjectsDescription',
            nativeEffectId = 'detectkey',
            effectNameKey = 'ScrollDetectObjectsEffectName',
        },
        detectUndead = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'undead',
            recordId = 'requiem_scroll_detect_undead',
            enchantmentId = 'requiem_scroll_detect_undead_channel',
            markerEffectId = 'requiem_scroll_detect_undead_marker',
            spellId = 'requiem_detect_undead_spell',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollDetectUndeadName',
            descriptionKey = 'ScrollDetectUndeadDescription',
            nativeEffectId = 'detectanimal',
            effectNameKey = 'ScrollDetectUndeadEffectName',
        },
        detectDaedra = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'daedra',
            recordId = 'requiem_scroll_detect_daedra',
            enchantmentId = 'requiem_scroll_detect_daedra_channel',
            markerEffectId = 'requiem_scroll_detect_daedra_marker',
            spellId = 'requiem_detect_daedra_spell',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollDetectDaedraName',
            descriptionKey = 'ScrollDetectDaedraDescription',
            nativeEffectId = 'detectanimal',
            effectNameKey = 'ScrollDetectDaedraEffectName',
        },
        detectConstruct = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'construct',
            recordId = 'requiem_scroll_detect_construct',
            enchantmentId = 'requiem_scroll_detect_construct_channel',
            markerEffectId = 'requiem_scroll_detect_construct_marker',
            spellId = 'requiem_detect_construct_spell',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollDetectConstructName',
            descriptionKey = 'ScrollDetectConstructDescription',
            nativeEffectId = 'detectanimal',
            effectNameKey = 'ScrollDetectConstructEffectName',
        },
        detectPresence = {
            castType = 'channel', school = 'mysticism',
            detectionKind = 'presence',
            recordId = 'requiem_scroll_detect_presence',
            enchantmentId = 'requiem_scroll_detect_presence_channel',
            markerEffectId = 'requiem_scroll_detect_presence_marker',
            spellId = 'requiem_detect_presence_spell',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollDetectPresenceName',
            descriptionKey = 'ScrollDetectPresenceDescription',
            nativeEffectId = 'detectanimal',
            effectNameKey = 'ScrollDetectPresenceEffectName',
        },
        -- Restoration counterparts retain the existing Self/Touch executors.
        cureCommon = {
            castType = 'release', school = 'restoration',
            restorationKind = 'cureCommon', restorationTarget = 'self',
            recordId = 'requiem_scroll_cure_common',
            enchantmentId = 'requiem_scroll_cure_common_channel',
            markerEffectId = 'requiem_scroll_cure_common_marker',
            spellId = 'requiem_rest_cure_common',
            templateBookId = 'sc_daydenespanacea',
            nameKey = 'ScrollCureCommonName',
            descriptionKey = 'ScrollCureCommonDescription',
            nativeEffectId = 'curecommondisease',
            effectNameKey = 'ScrollCureCommonEffectName',
        },
        cureCommonTouch = {
            castType = 'release', school = 'restoration',
            restorationKind = 'cureCommon', restorationTarget = 'touch',
            recordId = 'requiem_scroll_cure_common_touch',
            enchantmentId = 'requiem_scroll_cure_common_touch_channel',
            markerEffectId = 'requiem_scroll_cure_common_touch_marker',
            spellId = 'requiem_rest_cure_common_touch',
            templateBookId = 'sc_daydenespanacea',
            nameKey = 'ScrollCureCommonTouchName',
            descriptionKey = 'ScrollCureCommonTouchDescription',
            nativeEffectId = 'curecommondisease',
            effectNameKey = 'ScrollCureCommonTouchEffectName',
            markerOnTarget = true,
        },
        cureBlight = {
            castType = 'release', school = 'restoration',
            restorationKind = 'cureBlight', restorationTarget = 'self',
            recordId = 'requiem_scroll_cure_blight',
            enchantmentId = 'requiem_scroll_cure_blight_channel',
            markerEffectId = 'requiem_scroll_cure_blight_marker',
            spellId = 'requiem_rest_cure_blight',
            templateBookId = 'sc_daerirsmiracle',
            nameKey = 'ScrollCureBlightName',
            descriptionKey = 'ScrollCureBlightDescription',
            nativeEffectId = 'cureblightdisease',
            effectNameKey = 'ScrollCureBlightEffectName',
        },
        cureBlightTouch = {
            castType = 'release', school = 'restoration',
            restorationKind = 'cureBlight', restorationTarget = 'touch',
            recordId = 'requiem_scroll_cure_blight_touch',
            enchantmentId = 'requiem_scroll_cure_blight_touch_channel',
            markerEffectId = 'requiem_scroll_cure_blight_touch_marker',
            spellId = 'requiem_rest_cure_blight_touch',
            templateBookId = 'sc_daerirsmiracle',
            nameKey = 'ScrollCureBlightTouchName',
            descriptionKey = 'ScrollCureBlightTouchDescription',
            nativeEffectId = 'cureblightdisease',
            effectNameKey = 'ScrollCureBlightTouchEffectName',
            markerOnTarget = true,
        },
        curePoison = {
            castType = 'release', school = 'restoration',
            restorationKind = 'curePoison', restorationTarget = 'self',
            recordId = 'requiem_scroll_cure_poison',
            enchantmentId = 'requiem_scroll_cure_poison_channel',
            markerEffectId = 'requiem_scroll_cure_poison_marker',
            spellId = 'requiem_rest_cure_poison',
            templateBookId = 'sc_salensvivication',
            nameKey = 'ScrollCurePoisonName',
            descriptionKey = 'ScrollCurePoisonDescription',
            nativeEffectId = 'curepoison',
            effectNameKey = 'ScrollCurePoisonEffectName',
        },
        curePoisonTouch = {
            castType = 'release', school = 'restoration',
            restorationKind = 'curePoison', restorationTarget = 'touch',
            recordId = 'requiem_scroll_cure_poison_touch',
            enchantmentId = 'requiem_scroll_cure_poison_touch_channel',
            markerEffectId = 'requiem_scroll_cure_poison_touch_marker',
            spellId = 'requiem_rest_cure_poison_touch',
            templateBookId = 'sc_salensvivication',
            nameKey = 'ScrollCurePoisonTouchName',
            descriptionKey = 'ScrollCurePoisonTouchDescription',
            nativeEffectId = 'curepoison',
            effectNameKey = 'ScrollCurePoisonTouchEffectName',
            markerOnTarget = true,
        },
        panaceaTouch = {
            castType='release',school='restoration',restorationKind='panacea',restorationTarget='touch',
            recordId='sc_chridittepanacea',templateBookId='sc_chridittepanacea',
            enchantmentId='requiem_scroll_panacea_en',markerEffectId='requiem_scroll_panacea_marker',
            spellId=restorationPanacea.spellId,
            nameKey='ScrollChridittePanaceaName',descriptionKey='ScrollPanaceaTouchDescription',
            nativeEffectId='curecommondisease',effectNameKey='ScrollPanaceaEffectName',markerOnTarget=true,
        },
        commandDaedra = {
            castType='release',school='conjuration',conjurationKind='commandDaedra',
            recordId='sc_savagetyranny',templateBookId='sc_savagetyranny',
            enchantmentId='requiem_scroll_tyranny_en',markerEffectId='requiem_scroll_tyranny_marker',
            spellId='requiem_conj_command_daedra',
            nameKey='ScrollSavageTyrannyName',descriptionKey='ScrollCommandDaedraDescription',
            nativeEffectId='commandcreature',effectNameKey='ScrollCommandDaedraEffectName',markerOnTarget=true,
        },
        healSelf2 = {
            castType = 'release', school = 'restoration',
            restorationKind = 'healSelf2', restorationTarget = 'self',
            recordId = 'requiem_scroll_heal_self_2',
            enchantmentId = 'requiem_scroll_heal_self_2_channel',
            markerEffectId = 'requiem_scroll_heal_self_2_marker',
            spellId = 'requiem_rest_heal_self_2',
            templateBookId = 'sc_healing',
            nameKey = 'ScrollHealSelfIIName',
            descriptionKey = 'ScrollHealSelfIIDescription',
            nativeEffectId = 'restorehealth',
            effectNameKey = 'ScrollHealSelfIIEffectName',
        },
        healingAura1 = {
            castType = 'release', school = 'restoration',
            restorationKind = 'healingAura1', restorationTarget = 'self',
            recordId = 'requiem_scroll_healing_aura_1',
            enchantmentId = 'requiem_scroll_healing_aura_1_channel',
            markerEffectId = 'requiem_scroll_healing_aura_1_marker',
            spellId = 'requiem_rest_healing_aura_1',
            templateBookId = 'sc_vitality',
            nameKey = 'ScrollHealingAuraIName',
            descriptionKey = 'ScrollHealingAuraIDescription',
            nativeEffectId = 'restorehealth',
            effectNameKey = 'ScrollHealingAuraIEffectName',
        },
        healingAura1Touch = {
            castType = 'release', school = 'restoration',
            restorationKind = 'healingAura1', restorationTarget = 'touch',
            recordId = 'requiem_scroll_healing_aura_1_touch',
            enchantmentId = 'requiem_scroll_healing_aura_1_touch_channel',
            markerEffectId = 'requiem_scroll_healing_aura_1_touch_marker',
            spellId = 'requiem_rest_healing_aura_1_touch',
            templateBookId = 'sc_vitality',
            nameKey = 'ScrollHealingAuraITouchName',
            descriptionKey = 'ScrollHealingAuraITouchDescription',
            nativeEffectId = 'restorehealth',
            effectNameKey = 'ScrollHealingAuraITouchEffectName',
            markerOnTarget = true,
        },
        -- Approved single-target Illusion counterparts; no original BOOK replacement.
        illusionCourage = {
            castType = 'release', school = 'illusion',
            illusionKind = 'courage', illusionTarget = 'touch',
            recordId = 'requiem_scroll_illusion_courage',
            enchantmentId = 'requiem_scroll_illusion_courage_channel',
            markerEffectId = 'requiem_scroll_illusion_courage_marker',
            spellId = 'requiem_illusion_courage_touch',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionCourageName',
            descriptionKey = 'ScrollIllusionCourageDescription',
            nativeEffectId = 'rallyhumanoid',
            effectNameKey = 'ScrollIllusionCourageEffectName',
            markerOnTarget = true,
        },
        illusionCharm = {
            castType = 'release', school = 'illusion',
            illusionKind = 'charm', illusionTarget = 'touch',
            recordId = 'requiem_scroll_illusion_charm',
            enchantmentId = 'requiem_scroll_illusion_charm_channel',
            markerEffectId = 'requiem_scroll_illusion_charm_marker',
            spellId = 'requiem_illusion_charm_touch',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionCharmName',
            descriptionKey = 'ScrollIllusionCharmDescription',
            nativeEffectId = 'charm',
            effectNameKey = 'ScrollIllusionCharmEffectName',
            markerOnTarget = true,
        },
        illusionCalm = {
            castType = 'release', school = 'illusion',
            illusionKind = 'calm', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_calm',
            enchantmentId = 'requiem_scroll_illusion_calm_channel',
            markerEffectId = 'requiem_scroll_illusion_calm_marker',
            spellId = 'requiem_illusion_calm_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionCalmName',
            descriptionKey = 'ScrollIllusionCalmDescription',
            nativeEffectId = 'calmhumanoid',
            effectNameKey = 'ScrollIllusionCalmEffectName',
            markerOnTarget = true,
        },
        illusionFear = {
            castType = 'release', school = 'illusion',
            illusionKind = 'fear', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_fear',
            enchantmentId = 'requiem_scroll_illusion_fear_channel',
            markerEffectId = 'requiem_scroll_illusion_fear_marker',
            spellId = 'requiem_illusion_fear_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionFearName',
            descriptionKey = 'ScrollIllusionFearDescription',
            nativeEffectId = 'demoralizehumanoid',
            effectNameKey = 'ScrollIllusionFearEffectName',
            markerOnTarget = true,
        },
        illusionFrenzy = {
            castType = 'release', school = 'illusion',
            illusionKind = 'frenzy', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_frenzy',
            enchantmentId = 'requiem_scroll_illusion_frenzy_channel',
            markerEffectId = 'requiem_scroll_illusion_frenzy_marker',
            spellId = 'requiem_illusion_frenzy_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionFrenzyName',
            descriptionKey = 'ScrollIllusionFrenzyDescription',
            nativeEffectId = 'frenzyhumanoid',
            effectNameKey = 'ScrollIllusionFrenzyEffectName',
            markerOnTarget = true,
        },
        illusionSound = {
            castType = 'release', school = 'illusion',
            illusionKind = 'sound', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_sound',
            enchantmentId = 'requiem_scroll_illusion_sound_channel',
            markerEffectId = 'requiem_scroll_illusion_sound_marker',
            spellId = 'requiem_illusion_sound_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionSoundName',
            descriptionKey = 'ScrollIllusionSoundDescription',
            nativeEffectId = 'sound',
            effectNameKey = 'ScrollIllusionSoundEffectName',
            markerOnTarget = true,
        },
        illusionBlind = {
            castType = 'release', school = 'illusion',
            illusionKind = 'blind', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_blind',
            enchantmentId = 'requiem_scroll_illusion_blind_channel',
            markerEffectId = 'requiem_scroll_illusion_blind_marker',
            spellId = 'requiem_illusion_blind_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionBlindName',
            descriptionKey = 'ScrollIllusionBlindDescription',
            nativeEffectId = 'blind',
            effectNameKey = 'ScrollIllusionBlindEffectName',
            markerOnTarget = true,
        },
        illusionInvisibility = {
            castType = 'release', school = 'illusion',
            illusionKind = 'invisibility', illusionTarget = 'self',
            recordId = 'requiem_scroll_illusion_invisibility',
            enchantmentId = 'requiem_scroll_illusion_invisibility_channel',
            markerEffectId = 'requiem_scroll_illusion_invisibility_marker',
            spellId = 'requiem_illusion_invisibility',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionInvisibilityName',
            descriptionKey = 'ScrollIllusionInvisibilityDescription',
            nativeEffectId = 'chameleon',
            effectNameKey = 'ScrollIllusionInvisibilityEffectName',
            durationSeconds = 60, -- TEST / NOT FINAL; one paid release, no upkeep.
            lifetimeSpellId = 'requiem_scroll_illusion_invisibility_lifetime',
            lifetimeEffectId = 'requiem_illusion_invisibility_selector',
        },
        illusionSleep = {
            castType = 'release', school = 'illusion',
            illusionKind = 'sleep', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_sleep',
            enchantmentId = 'requiem_scroll_illusion_sleep_channel',
            markerEffectId = 'requiem_scroll_illusion_sleep_marker',
            spellId = 'requiem_illusion_sleep_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionSleepName',
            descriptionKey = 'ScrollIllusionSleepDescription',
            nativeEffectId = 'paralyze',
            effectNameKey = 'ScrollIllusionSleepEffectName',
            markerOnTarget = true,
        },
        illusionSilence = {
            castType = 'release', school = 'illusion',
            illusionKind = 'silence', illusionTarget = 'target',
            recordId = 'requiem_scroll_illusion_silence',
            enchantmentId = 'requiem_scroll_illusion_silence_channel',
            markerEffectId = 'requiem_scroll_illusion_silence_marker',
            spellId = 'requiem_illusion_silence_target',
            templateBookId = 'sc_reynosbeastfinder',
            nameKey = 'ScrollIllusionSilenceName',
            descriptionKey = 'ScrollIllusionSilenceDescription',
            nativeEffectId = 'silence',
            effectNameKey = 'ScrollIllusionSilenceEffectName',
            markerOnTarget = true,
        },
        testBootstrap = { enabled = true, count = 3 },
    },
    restorationHealing=restorationHealing,
    restorationDiseaseCure=restorationDiseaseCure,
    restorationPanacea=restorationPanacea,
    restorationPoisonCure=restorationPoisonCure,
    restorationPoisonProtection=restorationPoisonProtection,
    restorationEmpowerment=restorationEmpowerment,
    restorationPerks=restorationPerks,

    -- TEST / NOT FINAL. Shared elemental perk balance; no raw-skill bonus
    -- exists without its matching specialization perk.
    destructionPerks = {
        elementalPowerPerBaseSkillPercent = 0.25,
        mastery = { extraPowerPercent = 5, costReductionPercent = 10,
            resistanceBonusPercent = 25 },
        freeze = { durationSeconds = 2, cooldownSeconds = 5,
            resistanceThreshold = { novice=25, apprentice=25, adept=50, expert=75, master=100 } },
        -- Shock cooldown is the protection AFTER its short reaction.
        shock = { cooldownSeconds = 5, reactionSeconds = 0.45,
            resistanceThreshold = { novice=25, apprentice=25, adept=50, expert=75, master=100 } },
    },

    detection = {
        -- TEST / NOT FINAL: existing range/cadence retained.
        rangeFeet=150, prepareTime=0.35,
        objectColors={container={1,.78,.18},ingredient={.30,1,.42},enchantment={.72,.32,1},key={.20,.82,1},ore={1,.48,.12}},
        actorColors={living={.55,1,.45},undead={.30,.55,1},daedra={1,.22,.12},construct={1,.68,.20}},
        objectOffsets={container=0,ingredient=-.010,ore=.010,key=-.020,enchantment=.020},
        spells={
            ingredient={family='object',rank='novice',upkeep=3,key='Ingredients'},
            ore={family='object',rank='novice',upkeep=3,key='Ore'},
            objects={family='object',rank='adept',upkeep=8,key='Objects',rare=true},
            undead={family='actor',rank='adept',upkeep=4,key='Undead'},
            daedra={family='actor',rank='adept',upkeep=4,key='Daedra'},
            construct={family='actor',rank='adept',upkeep=4,key='Constructs'},
            presence={family='actor',rank='expert',upkeep=10,key='Presence',rare=true},
        },
    },

    mysticismTeleport = {
        debugLogging = true,
        spells = {
            mark={action='mark',descriptionKey='SpellMarkDescription',mechanicsKey='MarkMechanics'},
            recall={action='recall',descriptionKey='SpellRecallDescription',mechanicsKey='RecallMechanics'},
            ['almsivi intervention']={action='almsivi',descriptionKey='SpellAlmsiviDescription',mechanicsKey='InterventionMechanics'},
            ['divine intervention']={action='divine',descriptionKey='SpellDivineDescription',mechanicsKey='InterventionMechanics'},
        },
        markers={almsivi='templemarker',divine='divinemarker'},
    },
    -- v0.96z80zw: generic Requiem active-ability framework. Ability timing is
    -- developer-facing balance data; player settings expose only the activation key.
    abilities = {
        enabled = true,
        debugLogging = true,
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            grantSelectorsOnStart = true,
            cooldownTestSeconds = 5.0,
            cooldownTestFatigueRestore = 25.0,
            nightEyeMagnitude = 50.0,
        },
    },

    -- v0.96z81e: Detect Life prototype. Fixed-size point above the target's head.
    -- Effect magnitude is measured in Morrowind feet; 1 foot ~= 22.1 world units.
    detectLife = {
        enabled = true,
        debugLogging = true,
        effectId = 'requiem_detect_life',             -- passive/ability/artifact source
        channelEffectId = 'requiem_detect_life_channel',
        spellId = 'requiem_detect_life_spell',
        abilityId = 'detect_life',
        abilitySpellId = 'requiem_ability_detect_life',
        rangeFeet = 150.0,
        magickaPerSecond = 4.0,
        unitsPerFoot = 22.1,
        scanIntervalSeconds = 0.12,
        maxMarkers = 32,
        -- Fixed screen-space point. No actor-size scaling and no smoothing: the
        -- marker follows camera rotation immediately.
        markerDiameterRel = 0.017,
        headClearanceWorld = 10.0,
        offscreenMarginRel = 0.015,
        nearAlpha = 0.95,
        farAlpha = 0.55,
        -- Test source only. Future unique enchantments can apply requiem_detect_life directly.
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            magnitudeFeet = 150.0,
            autoGrantSelector = true,
            autoSelectSelector = true,
            autoActivate = true,
        },
    },


    -- v0.96z81f: Detect Key / Detect Enchantment use the same fixed-size HUD
    -- point language as Detect Life. The native Morrowind behavior of detecting
    -- qualifying items inside nearby containers and actor inventories is kept:
    -- the point is anchored to the containing chest/NPC rather than to hidden contents.
    detectObjects = {
        enabled = true,
        debugLogging = true,
        unitsPerFoot = 22.1,
        scanIntervalSeconds = 0.18,
        maxMarkersPerEffect = 48,
        markerDiameterRel = 0.015,
        objectClearanceWorld = 10.0,
        actorHeadClearanceWorld = 10.0,
        offscreenMarginRel = 0.015,
        nearAlpha = 0.95,
        farAlpha = 0.58,
        key = {
            effectId = 'requiem_detect_key',
            channelEffectId = 'requiem_detect_key_channel',
            spellId = 'requiem_detect_key_spell',
            abilityId = 'detect_key',
            abilitySpellId = 'requiem_ability_detect_key',
            rangeFeet = 150.0,
            magickaPerSecond = 3.0,
        },
        enchantment = {
            effectId = 'requiem_detect_enchantment',
            channelEffectId = 'requiem_detect_enchantment_channel',
            spellId = 'requiem_detect_enchantment_spell',
            abilityId = 'detect_enchantment',
            abilitySpellId = 'requiem_ability_detect_enchantment',
            rangeFeet = 150.0,
            magickaPerSecond = 4.0,
        },
        container = {
            effectId = 'requiem_detect_container',
            channelEffectId = 'requiem_detect_container_channel',
            spellId = 'requiem_detect_container_spell',
            abilityId = 'detect_container',
            abilitySpellId = 'requiem_ability_detect_container',
            rangeFeet = 150.0,
            magickaPerSecond = 3.0,
        },
        channelTestBootstrap = {
            enabled = true,
            grantSpells = true,
            grantAbilities = true,
            autoSelectSpellId = 'requiem_detect_life_spell',
            restoreMagicka = true,
        },
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            magnitudeFeet = 150.0,
            autoActivateKey = true,
            autoActivateEnchantment = true,
        },
    },

    -- v0.96z81h: Enchantment Knowledge / Disenchanting MVP + keybind/UI/catalogue fixes.
    -- The first pass teaches archetype identity only; source magnitude is never learned.
    -- NPC commissions use player-supplied materials and soul gems.
    npcCraftServices = {
        smithing = {
            enabled = true,
            priceFractionOfResultValue = 0.50,
            requireNpcPerks = false, -- TODO: enable after NPC craft-capability profiles are implemented
            requireNpcTools = false, -- TODO: inspect smith inventory/workshop equipment
        },
        enchanting = {
            enabled = true,
            priceFractionOfResultValue = 0.50,
            rechargePriceFractionOfItemValue = 0.05, -- TEST: full recharge fee; partial fee uses actual restored fraction.
            artisans = require('scripts.Requiem.balance_config_enchanters'),
            requireNpcTools = false, -- TODO: inspect enchanter inventory/workshop equipment

            valueFormula = {
                powerPointValue = 20,
                useMultiplier = 1.00,
                strikeMultiplier = 1.25,
                constantMultiplier = 4.00,
                chargeSqrtFactor = 0.25,
                maxChargeMultiplier = 2.00,
            },
        },
    },

    enchantingMvp = {
        itemCapacity = equipmentEnchantmentCapacity,
        -- All27 original Threads of the Webspinner. Exact original ENCHs are
        -- exclusive to these CLOT records in the audited load order; retain IDs,
        -- quest scripts, models and placements. Worn passives, never learnable.
        sanguineArtifacts = { sourceMagnitude=5, testGrantCount=1, profiles={
            {recordId='sanguineamuletenterprise',enchantmentId='sanguine enterprise_en',sourceSkill='mercantile',
                disenchantable=false,reason='sanguine-artifact',effects={{key='barter',magnitude=20}}},
            {recordId='sanguineamuletglibspeech',enchantmentId='sanguine glib speech_en',sourceSkill='speechcraft',
                disenchantable=false,reason='sanguine-artifact',effects={{key='speechChecks',magnitude=20}}},
            {recordId='sanguineamuletnimblearmor',enchantmentId='sanguine nimble armor_en',sourceSkill='lightarmor',
                disenchantable=false,reason='sanguine-artifact',effects={{key='lightArmorPerPiece',magnitude=2}}},
            {recordId='sanguinebeltbalancedarmor',enchantmentId='sanguine balanced armor_en',sourceSkill='mediumarmor',
                disenchantable=false,reason='sanguine-artifact',effects={{key='mediumArmorPerPiece',magnitude=2},{key='impactResistance',magnitude=10}}},
            {recordId='sanguinebeltdeepbiting',enchantmentId='sanguine deep biting_en',sourceSkill='axe',
                disenchantable=false,reason='sanguine-artifact',effects={{key='axeDamage',magnitude=15}}},
            {recordId='sanguinebeltdenial',enchantmentId='sanguine denial_en',sourceSkill='block',
                disenchantable=false,reason='sanguine-artifact',effects={{key='block',magnitude=10}}},
            {recordId='sanguinebeltfleetness',enchantmentId='sanguine fleetness_en',sourceSkill='athletics',
                disenchantable=false,reason='sanguine-artifact',effects={{key='movementSpeed',magnitude=10}}},
            {recordId='sanguinebelthewing',enchantmentId='sanguine hewing_en',sourceSkill='longblade',
                disenchantable=false,reason='sanguine-artifact',effects={{key='longBladeDamage',magnitude=15}}},
            {recordId='sanguinebeltimpaling',enchantmentId='sanguine impaling thrust_en',sourceSkill='spear',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spearDamage',magnitude=15}}},
            {recordId='sanguinebeltmartialcraft',enchantmentId='sanguine martial craft_en',sourceSkill='armorer',
                disenchantable=false,reason='sanguine-artifact',effects={{key='smithingImprovement',magnitude=5}}},
            {recordId='sanguinebeltsmiting',enchantmentId='sanguine smiting_en',sourceSkill='bluntweapon',
                disenchantable=false,reason='sanguine-artifact',effects={{key='bluntDamage',magnitude=15}}},
            {recordId='sanguinebeltstolidarmor',enchantmentId='sanguine stolid armor_en',sourceSkill='heavyarmor',
                disenchantable=false,reason='sanguine-artifact',effects={{key='heavyArmorPerPiece',magnitude=2},{key='impactResistance',magnitude=10}}},
            {recordId='sanguinebeltsureflight',enchantmentId='sanguine sureflight_en',sourceSkill='marksman',
                disenchantable=false,reason='sanguine-artifact',effects={{key='rangedDamage',magnitude=15}}},
            {recordId='sanguinelglovesafekeeping',enchantmentId='sanguine safekeeping_en',sourceSkill='security',
                disenchantable=false,reason='sanguine-artifact',effects={{key='lockpickingPrecision',magnitude=30}}},
            {recordId='sanguinerglovehornyfist',enchantmentId='sanguine horny fist_en',sourceSkill='handtohand',
                disenchantable=false,reason='sanguine-artifact',effects={{key='handToHandDamage',magnitude=8}}},
            {recordId='sanguinergloveswiftblade',enchantmentId='sanguine swiftblade_en',sourceSkill='shortblade',
                disenchantable=false,reason='sanguine-artifact',effects={{key='shortBladeAttackSpeed',magnitude=10}}},
            {recordId='sanguineringfluidevasion',enchantmentId='sanguine fluid evasion_en',sourceSkill='unarmored',
                disenchantable=false,reason='sanguine-artifact',effects={{key='unarmoredArmor',magnitude=15}}},
            {recordId='sanguineringgoldenw',enchantmentId='sanguine golden wisdom_en',sourceSkill='alteration',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionAlteration',magnitude=20}}},
            {recordId='sanguineringgreenw',enchantmentId='sanguine green wisdom_en',sourceSkill='restoration',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionRestoration',magnitude=20}}},
            {recordId='sanguineringredw',enchantmentId='sanguine red wisdom_en',sourceSkill='destruction',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionDestruction',magnitude=20}}},
            {recordId='sanguineringsilverw',enchantmentId='sanguine silver wisdom_en',sourceSkill='illusion',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionIllusion',magnitude=20}}},
            {recordId='sanguineringsublimew',enchantmentId='sanguine sublime wisdom_en',sourceSkill='alchemy',
                disenchantable=false,reason='sanguine-artifact',effects={{id='resistpoison',magnitude=50}}},
            {recordId='sanguineringtranscendw',enchantmentId='sanguine transcendant wisdom_en',sourceSkill='conjuration',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionConjuration',magnitude=20}}},
            {recordId='sanguineringtransfigurw',enchantmentId='sanguine transfiguring wisdom_e',sourceSkill='enchant',
                disenchantable=false,reason='sanguine-artifact',effects={{key='weaponChargeCostReduction',magnitude=20}}},
            {recordId='sanguineringunseenw',enchantmentId='sanguine unseen wisdom_en',sourceSkill='mysticism',
                disenchantable=false,reason='sanguine-artifact',effects={{key='spellCostReductionMysticism',magnitude=20}}},
            {recordId='sanguineshoesleaping',enchantmentId='sanguine leaping_en',sourceSkill='acrobatics',
                disenchantable=false,reason='sanguine-artifact',effects={{key='jumpHeight',magnitude=50},{key='fallDamageReduction',magnitude=25}}},
            {recordId='sanguineshoesstalking',enchantmentId='sanguine stalking_en',sourceSkill='sneak',
                disenchantable=false,reason='sanguine-artifact',effects={{key='muffle',magnitude=50}}},
        }},
        -- Authored worn boots. Blinding Speed changes movement, not the Speed
        -- attribute; museum forms use the same reviewed enchantment.
        bootPassives = { profiles={
            {recordId='boots of blinding speed[unique]',sourceFile='Morrowind.esm',sourceArmorType=5,
                sourceEnchantmentId='blinding speed',enchantmentId='requiem_boots_blinding_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{id='requiem_illusion_blind_penalty',magnitude=100},
                    {key='movementSpeed',magnitude=100}}},
            {recordId='boots of blinding speed_x',sourceFile='Tribunal.esm',sourceArmorType=5,
                sourceEnchantmentId='blinding speed',enchantmentId='requiem_boots_blinding_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{id='requiem_illusion_blind_penalty',magnitude=100},
                    {key='movementSpeed',magnitude=100}}},
            {recordId='conoon_chodala_boots_unique',sourceFile='Morrowind.esm',sourceArmorType=5,
                sourceEnchantmentId='wideranging_en',enchantmentId='requiem_boots_conoon_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='movementSpeed',magnitude=10},{key='maxFatigue',magnitude=50}}},
            {recordId='indoril_almalexia_boots',sourceFile='Tribunal.esm',sourceArmorType=5,
                sourceEnchantmentId='her boot_en',enchantmentId='requiem_boots_hand_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='impact_resistance',
                effects={{key='impactResistance',magnitude=20}}},
            {recordId='wolfwalkers',sourceFile='Bloodmoon.esm',sourceArmorType=5,
                sourceEnchantmentId='wolfwalking_en',enchantmentId='requiem_boots_wolfwalkers_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='movementSpeed',magnitude=10},{key='fatigueRegeneration',magnitude=50}}},
        }},
        -- Reviewed greaves: isolate Therana's shared reward enchantment from
        -- its cuirass and keep ordinary Hand armor a transferable source.
        greavesPassives = { profiles={
            {recordId='daedric_greaves_htab',sourceFile='Morrowind.esm',sourceArmorType=4,
                sourceEnchantmentId='theranafeather_en_uniq',enchantmentId='requiem_greaves_therana_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='carryWeight',magnitude=50}}},
            {recordId='indoril_almalexia_greaves',sourceFile='Tribunal.esm',sourceArmorType=4,
                sourceEnchantmentId='her greaves_en',enchantmentId='requiem_greaves_hand_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='shield',
                effects={{id='shield',magnitude=10}}},
        }},
        -- Reviewed cuirasses and four exact artifact/museum alias pairs.
        -- All values TEST / NOT FINAL.
        cuirassPassives = { profiles={
            {recordId='merisan_cuirass',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='rest of st. merris_en',enchantmentId='requiem_cuirass_merisan_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fatigue_regeneration',
                effects={{key='fatigueRegeneration',magnitude=25}}},
            {recordId='the_chiding_cuirass',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='weariness_en',enchantmentId='requiem_cuirass_chiding_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_stamina',
                effects={{key='maxFatigue',magnitude=25}}},
            {recordId='heart wall',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='great resist magicka_en',enchantmentId='requiem_cuirass_heartwall_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistmagicka',
                effects={{id='resistmagicka',magnitude=10}}},
            {recordId='chest of fire',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='fire shield_en',enchantmentId='requiem_cuirass_fire_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfire',
                effects={{id='resistfire',magnitude=15}}},
            {recordId='daedric_cuirass_htab',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='theranafeather_en_uniq',enchantmentId='requiem_cuirass_therana_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='carryWeight',magnitude=50}}},
            {recordId='dreugh_cuirass_ttrm',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='daedric endurance_en',enchantmentId='requiem_cuirass_dreugh_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='maxFatigue',magnitude=50}}},
            {recordId='erur_dan_cuirass_unique',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='renewal_en',enchantmentId='requiem_cuirass_erur_dan_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                -- Existing Health regen base0.20% *50% =0.10% maximum HP/s.
                effects={{key='healthRegeneration',magnitude=50},{key='fatigueRegeneration',magnitude=25}}},
            {recordId='mountain spirit',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='protector_en',enchantmentId='requiem_cuirass_mountain_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{id='shield',magnitude=10}}},
            {recordId='ebony_cuirass_soscean',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId='cuirass_soscean_en',enchantmentId='requiem_cuirass_soscean_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{key='maxHealth',magnitude=50}}},
            {recordId='indoril_almalexia_cuirass',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId='her curiass_EN',enchantmentId='requiem_cuirass_hand_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='shield',magnitude=10}}},
            -- Four artifacts plus exact Tribunal museum aliases. All worn;
            -- preserve LegionUniform/museum scripts and source identities.
            {recordId='lords_cuirass_unique',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId="lord's praise",enchantmentId='requiem_cuirass_lords_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='resistmagicka',magnitude=25},{id='resistpoison',magnitude=75},
                    {key='healthRegeneration',magnitude=100}}},
            {recordId='lords_cuirass_unique_x',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId="lord's praise",enchantmentId='requiem_cuirass_lords_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='resistmagicka',magnitude=25},{id='resistpoison',magnitude=75},
                    {key='healthRegeneration',magnitude=100}}},
            {recordId='ebon_plate_cuirass_unique',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='watchful spirit',enchantmentId='requiem_cuirass_ebony_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{id='resistfire',magnitude=50},{id='resistmagicka',magnitude=20},
                    {key='poisonAura',magnitude=ebonyMailAura.healthDps}}},
            {recordId='ebon_plate_cuirass_unique_x',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId='watchful spirit',enchantmentId='requiem_cuirass_ebony_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='resistfire',magnitude=50},{id='resistmagicka',magnitude=20},
                    {key='poisonAura',magnitude=ebonyMailAura.healthDps}}},
            {recordId='cuirass_savior_unique',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId="hircine's blessing",enchantmentId='requiem_cuirass_savior_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{id='resistmagicka',magnitude=40},{id='resistpoison',magnitude=75}}},
            {recordId='cuirass_savior_unique_x',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId="hircine's blessing",enchantmentId='requiem_cuirass_savior_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='resistmagicka',magnitude=40},{id='resistpoison',magnitude=75}}},
            {recordId='dragonbone_cuirass_unique',sourceFile='Morrowind.esm',sourceArmorType=1,
                sourceEnchantmentId='dragon aura',enchantmentId='requiem_cuirass_dragon_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{id='resistfire',magnitude=75},{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
            {recordId='dragonbone_cuirass_unique_x',sourceFile='Tribunal.esm',sourceArmorType=1,
                sourceEnchantmentId='dragon aura',enchantmentId='requiem_cuirass_dragon_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{id='resistfire',magnitude=75},{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
        }},
        -- Reviewed worn helmets, including the Bloodworm and Oreyn museum aliases.
        -- Existing worn owners apply every bonus; no helmet-specific controller.
        helmetPassives = { profiles={
            {recordId='helm of holy fire',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='fire shield_en',enchantmentId='requiem_helm_holy_fire_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fire_spell_damage',
                effects={{key='fireSpellDamage',magnitude=10}}},
            {recordId='helm of wounding',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='wound_enu',enchantmentId='requiem_helm_marksman_en',
                nativeDisplayNames={ru='Шлем стрелка',en="Marksman's Helm"},
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='ranged_damage',
                effects={{key='rangedDamage',magnitude=5}}},
            {recordId='storm helm',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='lightning shield_en',enchantmentId='requiem_helm_storm_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_destruction',
                effects={{key='spellCostReductionDestruction',magnitude=5}}},
            {recordId='merisan helm',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='rest of st. merris_en',enchantmentId='requiem_helm_merisan_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_restoration',
                effects={{key='spellCostReductionRestoration',magnitude=5}}},
            {recordId='velothian_helm',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='veloth\'s benison_en',enchantmentId='requiem_helm_velothian_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='magicka_regeneration',
                effects={{key='magickaRegeneration',magnitude=25}}},
            {recordId='icecap_unique',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='icecap_en',enchantmentId='requiem_helm_icecap_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{id='resistfrost',magnitude=30}}},
            {recordId='imperial_helm_frald_uniq',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='fralds_helm_uniq',enchantmentId='requiem_helm_frald_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{id='resistmagicka',magnitude=15}}},
            {recordId='cephalopod_helm_htnk',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='cephalopod_htnk_en',enchantmentId='requiem_helm_gotren_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{key='spellCostReductionConjuration',magnitude=10},{key='daedraSummonDuration',magnitude=25}}},
            {recordId='daedric_helm_clavicusvile',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='masque of clavicus',enchantmentId='requiem_helm_clavicus_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{key='speechChecks',magnitude=30},{key='barter',magnitude=20}}},
            {recordId='bloodworm_helm_unique',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId='grip of death',enchantmentId='requiem_helm_bloodworm_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{key='spellCostReductionConjuration',magnitude=15},{key='undeadSummonDuration',magnitude=50}}},
            {recordId='bloodworm_helm_unique_x',sourceFile='Tribunal.esm',sourceArmorType=0,
                sourceEnchantmentId='grip of death',enchantmentId='requiem_helm_bloodworm_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{key='spellCostReductionConjuration',magnitude=15},{key='undeadSummonDuration',magnitude=50}}},
            -- Final six main helmets. TEST / NOT FINAL; all effects are worn.
            {recordId='helm_bearclaw_unique',sourceFile='Morrowind.esm',sourceArmorType=0,
                sourceEnchantmentId="oreyn's courage",enchantmentId='requiem_helm_bearclaw_en',
                disenchantable=false,reason='unique-or-quest-id',trigger='constant',
                effects={{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
            {recordId='helm_bearclaw_unique_x',sourceFile='Tribunal.esm',sourceArmorType=0,
                sourceEnchantmentId="oreyn's courage",enchantmentId='requiem_helm_bearclaw_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{key='maxHealth',magnitude=75},{key='maxFatigue',magnitude=75}}},
            {recordId='silver_helm_uvenim',sourceFile='Tribunal.esm',sourceArmorType=0,
                sourceEnchantmentId='helm_uvenim_en',enchantmentId='requiem_helm_uvenim_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{key='maxHealth',magnitude=25}}},
            {recordId='indoril_almalexia_helmet',sourceFile='Tribunal.esm',sourceArmorType=0,
                sourceEnchantmentId='her helm_EN',enchantmentId='requiem_helm_hand_en',
                disenchantable=false,reason='script-sensitive',trigger='constant',
                effects={{key='spellCostReductionRestoration',magnitude=10}}},
            {recordId='bm bear helmet eddard',sourceFile='Bloodmoon.esm',sourceArmorType=0,
                sourceEnchantmentId='detect animal eddard',enchantmentId='requiem_helm_eddard_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{id='requiem_detect_life',magnitude=50}}},
            {recordId='bm bear helmet_ber',sourceFile='Bloodmoon.esm',sourceArmorType=0,
                sourceEnchantmentId='bearkind',enchantmentId='requiem_helm_bearkind_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='handToHandDamage',magnitude=5},{key='allMeleeDamage',magnitude=10}}},
            {recordId='bm wolf helmet_heartfang',sourceFile='Bloodmoon.esm',sourceArmorType=0,
                sourceEnchantmentId='bm_wolfspirit',enchantmentId='requiem_helm_heartfang_en',
                disenchantable=false,reason='quest-item',trigger='constant',
                effects={{key='rangedDamage',magnitude=10},{key='visualDetectionReduction',magnitude=15}}},
        }},
        -- Reviewed armored gauntlets/bracers share existing worn bonus owners.
        -- Wraithguard's quest variants share one passive ENCH; blocking Mirror
        -- is supplied by blockingWards through the same actor-owned Ward pool.
        gauntletPassives = { profiles={
            {recordId='left cloth horny fist bracer',sourceFile='Morrowind.esm',sourceArmorType=9,
                sourceEnchantmentId='dynamic horny fist_en',enchantmentId='requiem_horn_cloth_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='right cloth horny fist bracer',sourceFile='Morrowind.esm',sourceArmorType=10,
                sourceEnchantmentId='dynamic horny fist_en',enchantmentId='requiem_horn_cloth_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='left_horny_fist_gauntlet',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='dynamic horny fist_en',enchantmentId='requiem_horn_netch_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='right horny fist gauntlet',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='dynamic horny fist_enu',enchantmentId='requiem_horn_netch_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='lbonemold brace of horny fist',sourceFile='Morrowind.esm',sourceArmorType=9,
                sourceEnchantmentId='dynamic horny fist_en',enchantmentId='requiem_horn_bone_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='rbonemold bracer of horny fist',sourceFile='Morrowind.esm',sourceArmorType=10,
                sourceEnchantmentId='dynamic horny fist_en',enchantmentId='requiem_horn_bone_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='gauntlet _horny_fist_l',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='masterful horny fist_en',enchantmentId='requiem_horn_netch_hi_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=3}}},
            {recordId='gauntlet_horny_fist_r',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='masterful horny fist_en',enchantmentId='requiem_horn_netch_hi_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=3}}},
            {recordId='left gauntlet of the horny fist',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='masterful horny fist_en',enchantmentId='requiem_horn_chitin_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=3}}},
            {recordId='right gauntlet of horny fist',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='masterful horny fist_en',enchantmentId='requiem_horn_chitin_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',
                effects={{key='handToHandDamage',magnitude=3}}},
            {recordId='boneweave gauntlet',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='boneweave_en',enchantmentId='requiem_gauntlet_boneweave_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='shield',
                effects={{id='shield',magnitude=10}}},
            {recordId='bonedancer gauntlet',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='bonedancer_en',enchantmentId='requiem_gauntlet_bonedancer_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='attack_speed',
                effects={{key='attackSpeed',magnitude=5}}},
            {recordId='gauntlet_of_glory_left',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='glory_left_en',enchantmentId='requiem_gauntlet_glory_l_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{id='shield',magnitude=15}}},
            {recordId='gauntlet_of_glory_right',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='glory_right_en',enchantmentId='requiem_gauntlet_glory_r_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='handToHandDamage',magnitude=5}}},
            {recordId='indoril_almalexia_gauntlet_l',sourceFile='Tribunal.esm',sourceArmorType=6,
                sourceEnchantmentId='her left gauntlet_en',enchantmentId='requiem_gauntlet_hand_l_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='all_melee_damage',
                effects={{key='allMeleeDamage',magnitude=5}}},
            {recordId='indoril_almalexia_gauntlet_r',sourceFile='Tribunal.esm',sourceArmorType=7,
                sourceEnchantmentId='her right gauntlet_en',enchantmentId='requiem_gauntlet_hand_r_en',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='attack_speed',
                effects={{key='attackSpeed',magnitude=5}}},
            {recordId='gauntlet_fists_l_unique',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='randagulf\'s agility',enchantmentId='requiem_gauntlet_randagulf_l_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='attackSpeed',magnitude=10}}},
            {recordId='gauntlet_fists_r_unique',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='randagulf\'s strength',enchantmentId='requiem_gauntlet_randagulf_r_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{key='allMeleeDamage',magnitude=15}}},
            {recordId='wraithguard',sourceFile='Morrowind.esm',sourceArmorType=7,
                sourceEnchantmentId='wraithguard_en',enchantmentId='requiem_gauntlet_wraithguard_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{id='shield',magnitude=10},{id='resistmagicka',magnitude=20},
                    {id='resistblightdisease',magnitude=50},{id='resistfire',magnitude=10},
                    {id='resistfrost',magnitude=10},{id='resistshock',magnitude=10},{id='resistpoison',magnitude=10}}},
            {recordId='wraithguard_jury_rig',sourceFile='Morrowind.esm',sourceArmorType=6,
                sourceEnchantmentId='wraithguard_en',enchantmentId='requiem_gauntlet_wraithguard_en',
                disenchantable=false,reason='special-unique',trigger='constant',
                effects={{id='shield',magnitude=10},{id='resistmagicka',magnitude=20},
                    {id='resistblightdisease',magnitude=50},{id='resistfire',magnitude=10},
                    {id='resistfrost',magnitude=10},{id='resistshock',magnitude=10},{id='resistpoison',magnitude=10}}},
            -- Prison shackles: either equipped bracer prevents ordinary spells.
            -- The shared equipped-effect ledger also owns unresistable Silence.
            {recordId='slave_bracer_left',sourceFile='Morrowind.esm',sourceArmorType=9,
                sourceEnchantmentId='slave_bracer_en',enchantmentId='requiem_gauntlet_slave_l_en',
                disenchantable=false,reason='item-blocked',trigger='constant',
                effects={{id='silence',magnitude=1}}},
            {recordId='slave_bracer_right',sourceFile='Morrowind.esm',sourceArmorType=10,
                sourceEnchantmentId='slave_bracer_en',enchantmentId='requiem_gauntlet_slave_r_en',
                disenchantable=false,reason='item-blocked',trigger='constant',
                effects={{id='silence',magnitude=1}}},
        }},
        -- First ordinary shields: constant Guard absorption, additive percentage
        -- points within the existing cap. Private links preserve shared sources.
        shieldPassives = { profiles={
            {recordId='blessed_shield',enchantmentId='requiem_shield_blessed_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_health','block'},effects={{key='maxHealth',magnitude=25},{key='block',magnitude=5}}},
            {recordId='blessed_tower_shield',enchantmentId='requiem_shield_blessed_tower_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_health','block'},effects={{key='maxHealth',magnitude=25},{key='block',magnitude=5}}},
            {recordId='feather_shield',enchantmentId='requiem_shield_feather_en',sourceEnchantmentId='feather_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='holy_shield',enchantmentId='requiem_shield_holy_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='holy_tower_shield',enchantmentId='requiem_shield_holy_tower_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='velothis_shield',enchantmentId='requiem_shield_velothi_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='veloths_tower_shield',enchantmentId='requiem_shield_veloth_tower_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='velothian shield',enchantmentId='requiem_shield_velothian_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='veloths_shield',enchantmentId='requiem_shield_veloth_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='succour of indoril',enchantmentId='requiem_shield_indoril_en',sourceEnchantmentId='veloth\'s benison_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_health','block'},effects={{key='maxHealth',magnitude=25},{key='block',magnitude=5}}},
            -- Second batch: approved replacements, preserving original source identities.
            {recordId='shield_of_light',enchantmentId='requiem_shield_light_en',sourceEnchantmentId='light_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5},{id='light',magnitude=20}}},
            {recordId='shield of wounds',enchantmentId='requiem_shield_wounds_en',sourceEnchantmentId='wound_enu',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='spirit of indoril',enchantmentId='requiem_shield_spirit_en',sourceEnchantmentId='summon ancestral ghost_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='block',effects={{key='block',magnitude=5}}},
            {recordId='saint\'s shield',enchantmentId='requiem_shield_saint_en',sourceEnchantmentId='saint\'s shield_en',sourceArmorType=8,sourceFile='Bloodmoon.esm',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'block','fortify_health'},effects={{key='block',magnitude=10},{key='maxHealth',magnitude=50}}},
            {recordId='azura\'s servant',enchantmentId='requiem_shield_azura_en',sourceEnchantmentId='azura\'s servant_en',sourceArmorType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'block','resistmagicka','resistfrost'},effects={{key='block',magnitude=10},{id='resistmagicka',magnitude=15},{id='resistfrost',magnitude=25}}},
            {recordId='shadow_shield',enchantmentId='requiem_shield_shadow_en',sourceEnchantmentId='shadow_shield_en',sourceArmorType=8,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='block',magnitude=5},{id='resistmagicka',magnitude=15}}},
            {recordId='shield of the undaunted',enchantmentId='requiem_shield_undaunted_en',sourceEnchantmentId='stamina_en',sourceArmorType=8,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='block',magnitude=5},{key='maxFatigue',magnitude=25},{key='impactResistance',magnitude=15}}},
            {recordId='blood_feast_shield',enchantmentId=blockingItems.profiles.bloodFeast.enchantmentId,sourceEnchantmentId='blood feast_en',sourceArmorType=8,
                disenchantable=false,reason='special-shield-power',trigger='constant',effects={{key='block',magnitude=5},{key='guardHealthAbsorb',magnitude=blockingItems.profiles.bloodFeast.lifeSteal}}},
            {recordId='spell_breaker_unique',enchantmentId='requiem_shield_spellbreaker_en',sourceEnchantmentId='spell breaker',sourceArmorType=8,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='block',magnitude=10},{id='resistmagicka',magnitude=20}}},
            {recordId='towershield_eleidon_unique',enchantmentId=blockingItems.profiles.eleidon.enchantmentId,sourceEnchantmentId='eleidon\'s grace',sourceArmorType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='block',magnitude=10},{key='maxHealth',magnitude=100},{key='guardHealing',magnitude=blockingItems.profiles.eleidon.healingPerSecond}}},
            -- Museum aliases retain their scripts and share the exact original powers.
            {recordId='spell_breaker_unique_x',enchantmentId='requiem_shield_spellbreaker_en',sourceEnchantmentId='spell breaker',sourceArmorType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='script-sensitive',trigger='constant',effects={{key='block',magnitude=10},{id='resistmagicka',magnitude=20}}},
            {recordId='towershield_eleidon_unique_x',enchantmentId=blockingItems.profiles.eleidon.enchantmentId,sourceEnchantmentId='eleidon\'s grace',sourceArmorType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='script-sensitive',trigger='constant',effects={{key='block',magnitude=10},{key='maxHealth',magnitude=100},{key='guardHealing',magnitude=blockingItems.profiles.eleidon.healingPerSecond}}},
            -- Final three official enchanted shields; DarkSun keeps its native curse script.
            {recordId='darksun_shield_unique',enchantmentId=blockingItems.profiles.darksun.enchantmentId,sourceEnchantmentId='darksun_en',sourceArmorType=8,
                disenchantable=false,reason='script-sensitive',trigger='constant',effects={{key='block',magnitude=10},{key='guardFatigueRestore',magnitude=blockingItems.profiles.darksun.fatiguePerSecond},{key='maxMagickaPenalty',magnitude=100}}},
            {recordId='indoril_almalexia_shield',enchantmentId='requiem_shield_hand_en',sourceEnchantmentId='her shield_en',sourceArmorType=8,sourceFile='Tribunal.esm',
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'block','impact_resistance'},effects={{key='block',magnitude=10},{key='impactResistance',magnitude=20}}},
            {recordId='goblin_shield_durgok_uni',enchantmentId=blockingItems.profiles.goblin.enchantmentId,sourceEnchantmentId='durgok\'s shield',sourceArmorType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='block',magnitude=5},{key='guardHealing',magnitude=blockingItems.profiles.goblin.healingPerSecond},{key='movementSpeedPenalty',magnitude=10}}},
        }},
        -- Approved worn gloves. Shared source ENCHs are reused only inside this group;
        -- Zenithar's Wiles uses a private ENCH to preserve Variner's Ring (love_en).
        glovePassives = { testGrantCount=1, profiles={
            {recordId='aryongloveleft',enchantmentId='aryongloveleft_en_unique',sourceEnchantmentId='aryongloveleft_en_unique',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='spellCostReductionConjuration',magnitude=10}}},
            {recordId='aryongloveright',enchantmentId='aryongloveright_en_unique',sourceEnchantmentId='aryongloveright_en_unique',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='summonDuration',magnitude=15}}},
            {recordId='bitter_hand',enchantmentId='dire weakness to poison_en',sourceEnchantmentId='dire weakness to poison_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{id='resistmagicka',magnitude=10}}},
            {recordId='black_blindfold_glove',enchantmentId='black blindfold_en',sourceEnchantmentId='black blindfold_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='spellCostReductionIllusion',magnitude=10}}},
            {recordId='bm_black_glove_l_s',enchantmentId='deceit_en',sourceEnchantmentId='deceit_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='pickpocketExpertise',magnitude=10}}},
            {recordId='bm_black_glove_r_s',enchantmentId='treachery_en',sourceEnchantmentId='treachery_en',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='lockpickingPrecision',magnitude=25}}},
            {recordId='ember hand',enchantmentId='dire weakness to fire_en',sourceEnchantmentId='dire weakness to fire_en',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='fireSpellDamage',magnitude=10}}},
            {recordId='ember_hand',enchantmentId='dire weakness to fire_en',sourceEnchantmentId='dire weakness to fire_en',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='fireSpellDamage',magnitude=10}}},
            {recordId='extravagant_rt_art_wild',enchantmentId='wildjack',sourceEnchantmentId='wildjack',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='maxMagicka',magnitude=50},{key='handToHandDamage',magnitude=5},{key='movementSpeedPenalty',magnitude=10},{id='weaknesstofire',magnitude=15}}},
            {recordId='left_hand_of_zenithar',enchantmentId='left hand of zenithar_en',sourceEnchantmentId='left hand of zenithar_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='barter',magnitude=10}}},
            {recordId='left_hand_of_zenithar_en',enchantmentId='left hand of zenithar_en',sourceEnchantmentId='left hand of zenithar_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='barter',magnitude=10}}},
            {recordId='right_hand_of_zenithar',enchantmentId='right hand of zenithar_en',sourceEnchantmentId='right hand of zenithar_en',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='speechChecks',magnitude=5}}},
            {recordId='zenithar\'s_warning',enchantmentId='fear_en',sourceEnchantmentId='fear_en',sourceClothingType=6,
                disenchantable=false,reason='glove-passive',effects={{key='barter',magnitude=15}}},
            {recordId='zenithar\'s_wiles',enchantmentId='requiem_glove_zenithars_wiles_en',sourceEnchantmentId='love_en',sourceClothingType=5,
                disenchantable=false,reason='glove-passive',effects={{key='speechChecks',magnitude=10}}},
        }},
        -- Reviewed footwear uses private ENCHs; original shared sources stay intact.
        shoePassives = { profiles={
            {recordId='shoes of st. rilms',enchantmentId='requiem_shoes_st_rilms_en',sourceEnchantmentId='shoesstrilms_en',sourceClothingType=1,
                disenchantable=false,reason='shoe-passive',effects={{key='speechChecks',magnitude=15}}},
            {recordId='shoes_of_conviction',enchantmentId='requiem_shoes_conviction_en',sourceEnchantmentId='zenithar_gospel_en',sourceClothingType=1,
                disenchantable=false,reason='shoe-passive',effects={{key='speechChecks',magnitude=10}}},
            {recordId='common_shoes_02_surefeet',enchantmentId='requiem_shoes_surefeet_en',sourceEnchantmentId='surefeet_en_unique',sourceClothingType=1,
                disenchantable=false,reason='shoe-passive',effects={{key='impactResistance',magnitude=15}}},
        }},
        -- Reviewed robes; private native links preserve original shared ENCH users.
        robePassives = { profiles={
            {recordId='flameguard robe',enchantmentId='requiem_robe_flameguard_en',sourceEnchantmentId='flameguard_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfire',effects={{id='resistfire',magnitude=30}}},
            {recordId='frostguard robe',enchantmentId='requiem_robe_frostguard_en',sourceEnchantmentId='frostguard_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfrost',effects={{id='resistfrost',magnitude=30}}},
            {recordId='shockguard robe',enchantmentId='requiem_robe_shockguard_en',sourceEnchantmentId='shockguard_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistshock',effects={{id='resistshock',magnitude=30}}},
            {recordId='poisonguard robe',enchantmentId='requiem_robe_poisonguard_en',sourceEnchantmentId='poisonguard_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistpoison',effects={{id='resistpoison',magnitude=30}}},
            {recordId='magickguard robe',enchantmentId='requiem_robe_magickguard_en',sourceEnchantmentId='magickguard_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistmagicka',effects={{id='resistmagicka',magnitude=15}}},
            {recordId='flameeater robe',enchantmentId='requiem_robe_flameeater_en',sourceEnchantmentId='flameeater robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistfire','spell_absorption'},effects={{id='resistfire',magnitude=20},{key='spellAbsorption',magnitude=10}}},
            {recordId='frosteater robe',enchantmentId='requiem_robe_frosteater_en',sourceEnchantmentId='frosteater robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistfrost','spell_absorption'},effects={{id='resistfrost',magnitude=20},{key='spellAbsorption',magnitude=10}}},
            {recordId='shockeater robe',enchantmentId='requiem_robe_shockeater_en',sourceEnchantmentId='shockeater robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistshock','spell_absorption'},effects={{id='resistshock',magnitude=20},{key='spellAbsorption',magnitude=10}}},
            {recordId='poisoneater robe',enchantmentId='requiem_robe_poisoneater_en',sourceEnchantmentId='poisoneater robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistpoison','spell_absorption'},effects={{id='resistpoison',magnitude=20},{key='spellAbsorption',magnitude=10}}},
            {recordId='hortatorrobe',enchantmentId='requiem_robe_hortator_en',sourceEnchantmentId='hortatorrobe_uniq',sourceClothingType=4,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='maxMagicka',magnitude=50},{key='magickaRegeneration',magnitude=25}}},
            {recordId='veloth\'s robe',enchantmentId='requiem_robe_veloth_en',sourceEnchantmentId='veloth\'s benison_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_restoration','magicka_regeneration'},effects={{key='spellCostReductionRestoration',magnitude=10},{key='magickaRegeneration',magnitude=25}}},
            {recordId='robe of st roris',enchantmentId='requiem_robe_st_roris_en',sourceEnchantmentId='stroris_en',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionRestoration',magnitude=20},{key='magickaRegeneration',magnitude=50}}},
            {recordId='extravagant_robe_01_red',enchantmentId='requiem_robe_redas_en',sourceEnchantmentId='redasrobe_en',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionAlteration',magnitude=10},{key='spellCostReductionMysticism',magnitude=10}}},
            {recordId='robe of burdens',enchantmentId='requiem_robe_burdens_en',sourceEnchantmentId='burden_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_alteration',effects={{key='spellCostReductionAlteration',magnitude=15}}},
            {recordId='robe of trials',enchantmentId='requiem_robe_trials_en',sourceEnchantmentId='helljoint_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_magicka','magicka_regeneration'},effects={{key='maxMagicka',magnitude=25},{key='magickaRegeneration',magnitude=25}}},
            {recordId='weeping robe',enchantmentId='requiem_robe_weeping_en',sourceEnchantmentId='weeping wound_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','magicka_regeneration'},effects={{key='spellCostReductionDestruction',magnitude=15},{key='magickaRegeneration',magnitude=25}}},
            {recordId='adusamsi\'s_robe',enchantmentId='requiem_robe_adusamsi_en',sourceEnchantmentId='medusa\'s gaze_en',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionIllusion',magnitude=20},{key='maxMagicka',magnitude=25}}},
            {recordId='robe_of_erur_dan',enchantmentId='requiem_robe_erur_dan_en',sourceEnchantmentId='wit-weaver_en',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='maxMagicka',magnitude=50},{key='spellCostReduction',magnitude=5}}},
            {recordId='extravagant_robe_02_elanande',enchantmentId='requiem_robe_elanande_en',sourceEnchantmentId='robe_elanande_en',sourceClothingType=4,sourceFile='Tribunal.esm',
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionIllusion',magnitude=15},{key='magickaRegeneration',magnitude=25}}},
            {recordId='hort_ledd_robe_unique',enchantmentId='requiem_robe_hort_ledd_en',sourceEnchantmentId='hort_ledd_shield',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionConjuration',magnitude=15},{id='resistmagicka',magnitude=10}}},
            {recordId='flamemirror robe',enchantmentId='requiem_robe_flamemirror_en',sourceEnchantmentId='flamemirror robe_en',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{id='resistfire',magnitude=20},{key='maxMagicka',magnitude=25}}},
            {recordId='frostmirror robe',enchantmentId='requiem_robe_frostmirror_en',sourceEnchantmentId='frostmirror robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistfrost','fortify_magicka'},effects={{id='resistfrost',magnitude=20},{key='maxMagicka',magnitude=25}}},
            {recordId='shockmirror robe',enchantmentId='requiem_robe_shockmirror_en',sourceEnchantmentId='shockmirror robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistshock','fortify_magicka'},effects={{id='resistshock',magnitude=20},{key='maxMagicka',magnitude=25}}},
            {recordId='poisonmirror robe',enchantmentId='requiem_robe_poisonmirror_en',sourceEnchantmentId='poisonmirror robe_en',sourceClothingType=4,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistpoison','fortify_magicka'},effects={{id='resistpoison',magnitude=20},{key='maxMagicka',magnitude=25}}},
            {recordId='exquisite_robe_drake\'s pride',enchantmentId='requiem_robe_drake_en',sourceEnchantmentId='drakespride_en_uniq',sourceClothingType=4,
                disenchantable=false,reason='robe-passive',effects={{key='maxMagicka',magnitude=50},{id='resistfire',magnitude=25},{key='spellCostReductionMysticism',magnitude=15}}},
            {recordId='mantle of woe',enchantmentId='requiem_robe_woe_en',sourceEnchantmentId='mantle_woe_en',sourceClothingType=4,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='robe-passive',effects={{key='maxMagicka',magnitude=150},{key='spellCostReductionConjuration',magnitude=20},{key='summonDuration',magnitude=25},{id='sundamage',magnitude=1}}},
            {recordId='bm_nordic01_robe_whitewalk',enchantmentId='requiem_robe_whitewalker_en',sourceEnchantmentId='whitewalker_en',sourceClothingType=4,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='robe-passive',effects={{key='spellCostReductionIllusion',magnitude=20},{id='resistfrost',magnitude=40},{id='weaknesstofire',magnitude=25}}},
            {recordId='robe_lich_unique',enchantmentId='requiem_robe_lich_en',sourceEnchantmentId='robe_lich_en',sourceClothingType=4,sourceFile='Tribunal.esm',
                disenchantable=false,reason='robe-passive',effects={{key='maxMagicka',magnitude=200},{key='magickaRegeneration',magnitude=50},{id='weaknesstomagicka',magnitude=25}}},
            {recordId='robe_lich_unique_x',enchantmentId='requiem_robe_lich_en',sourceEnchantmentId='robe_lich_en',sourceClothingType=4,sourceFile='Tribunal.esm',
                disenchantable=false,reason='robe-passive',effects={{key='maxMagicka',magnitude=200},{key='magickaRegeneration',magnitude=50},{id='weaknesstomagicka',magnitude=25}}},
        }},
        -- Reviewed amulets; private links preserve shared sources and quest IDs.
        amuletPassives = { profiles={
            {recordId='amulet of health',enchantmentId='requiem_amulet_health_en',sourceEnchantmentId='veloth\'s benison_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=25}}},
            {recordId='amulet of stamina',enchantmentId='requiem_amulet_stamina_en',sourceEnchantmentId='stamina_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_stamina',effects={{key='maxFatigue',magnitude=25}}},
            {recordId='amulet of rest',enchantmentId='requiem_amulet_rest_en',sourceEnchantmentId='rest of st. merris_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fatigue_regeneration',effects={{key='fatigueRegeneration',magnitude=25}}},
            {recordId='amulet of shield',enchantmentId='requiem_amulet_shield_en',sourceEnchantmentId='shield_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-amulet-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=10}}},
            {recordId='amulet of spell absorption',enchantmentId='requiem_amulet_absorption_en',sourceEnchantmentId='spell absorption_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_absorption',effects={{key='spellAbsorption',magnitude=10}}},
            {recordId='amulet of mighty blows',enchantmentId='requiem_amulet_mighty_en',sourceEnchantmentId='orc\'s strength_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='all_melee_damage',effects={{key='allMeleeDamage',magnitude=10}}},
            {recordId='amulet of balyna\'s antidote',enchantmentId='requiem_amulet_antidote_en',sourceEnchantmentId='balyna\'s antidote_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistpoison',effects={{id='resistpoison',magnitude=25}}},
            {recordId='amulet of balyna\'s soothing bal',enchantmentId='requiem_amulet_balyna_en',sourceEnchantmentId='balyna\'s soothing balm_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=25}}},
            {recordId='balm amulet',enchantmentId='requiem_amulet_balm_en',sourceEnchantmentId='balyna\'s soothing balm_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=25}}},
            {recordId='amulet of slowfalling',enchantmentId='requiem_amulet_slowfall_en',sourceEnchantmentId='slowfall_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fall_damage_reduction',effects={{key='fallDamageReduction',magnitude=50}}},
            {recordId='zenithar_whispers',enchantmentId='requiem_amulet_zenithar_en',sourceEnchantmentId='zenithar_whispers_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=10}}},
            {recordId='amulet of verbosity',enchantmentId='requiem_amulet_verbosity_en',sourceEnchantmentId='am_verbosity_en',sourceClothingType=9,sourceFile='Tribunal.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=10}}},
            {recordId='maran amulet',enchantmentId='requiem_amulet_maran_en',sourceEnchantmentId='maran blessing_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=5},{key='spellCostReductionRestoration',magnitude=5},{key='spellCostReductionMysticism',magnitude=5},{key='spellCostReductionConjuration',magnitude=5}}},
            {recordId='linus_iulus_maran amulet',enchantmentId='requiem_amulet_linus_maran_en',sourceEnchantmentId='maran blessing_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=5},{key='spellCostReductionRestoration',magnitude=5},{key='spellCostReductionMysticism',magnitude=5},{key='spellCostReductionConjuration',magnitude=5}}},
            {recordId='amulet_unity_uniq',enchantmentId='requiem_amulet_unity_en',sourceEnchantmentId='unity_amulet_en_unique',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='maxMagicka',magnitude=50},{key='spellCostReduction',magnitude=5}}},
            {recordId='heart_of_fire',enchantmentId='requiem_amulet_fireheart_en',sourceEnchantmentId='fireheart_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='resistmagicka',magnitude=10},{id='resistfire',magnitude=20}}},
            {recordId='teeth',enchantmentId='requiem_amulet_teeth_en',sourceEnchantmentId='teeth_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='impactResistance',magnitude=25}}},
            {recordId='bm_amulspd1',enchantmentId='requiem_amulet_hunter_spd_en',sourceEnchantmentId='bm_amulspd',sourceClothingType=9,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='movementSpeed',magnitude=10},{key='jumpHeight',magnitude=25},{key='fatigueRegeneration',magnitude=25}}},
            {recordId='bm_amulstr1',enchantmentId='requiem_amulet_hunter_str_en',sourceEnchantmentId='bm_amulstr',sourceClothingType=9,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='allMeleeDamage',magnitude=15},{key='impactResistance',magnitude=20}}},
            {recordId='helseth\'s collar',enchantmentId='requiem_amulet_helseth_en',sourceEnchantmentId='helseth\'s collar_en',sourceClothingType=9,sourceFile='Tribunal.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='pickpocketExpertise',magnitude=5},{key='lockpickingPrecision',magnitude=10},{key='movementSpeed',magnitude=5}}},
            {recordId='necromancers_amulet_uniq',enchantmentId='requiem_amulet_necromancer_en',sourceEnchantmentId='necromancers_amulet_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='spellCostReductionConjuration',magnitude=25},{key='magickaRegeneration',magnitude=50},{key='healthRegenerationPenalty',magnitude=50},{key='fatigueRegenerationPenalty',magnitude=50}}},
            {recordId='artifact_amulet of heartfire',enchantmentId='requiem_amulet_heartfire_en',sourceEnchantmentId='ward of odros',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='maxFatigue',magnitude=50},{key='movementSpeed',magnitude=10},{key='unarmoredArmor',magnitude=15}}},
            {recordId='artifact_amulet of heartheal',enchantmentId='requiem_amulet_heartheal_en',sourceEnchantmentId='ward of vemyn',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='handToHandDamage',magnitude=5},{key='allMeleeDamage',magnitude=10},{id='shield',magnitude=15}}},
            {recordId='artifact_amulet of heartrime',enchantmentId='requiem_amulet_heartrime_en',sourceEnchantmentId='ward of endus',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='maxMagicka',magnitude=75},{key='spellCostReductionConjuration',magnitude=15},{key='summonDuration',magnitude=25}}},
            {recordId='artifact_amulet of heartthrum',enchantmentId='requiem_amulet_heartthrum_en',sourceEnchantmentId='ward of tureynul',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='maxMagicka',magnitude=50},{key='spellAbsorption',magnitude=15},{id='resistshock',magnitude=25}}},
            {recordId='amulet_gaenor',enchantmentId='requiem_amulet_gaenor_en',sourceEnchantmentId='amulet_gaenor_en',sourceClothingType=9,sourceFile='Tribunal.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='barter',magnitude=15},{key='pickpocketExpertise',magnitude=5},{key='lockpickingPrecision',magnitude=15}}},
            {recordId='amulet_salandas',enchantmentId='requiem_amulet_salandas_en',sourceEnchantmentId='amulet_salandas_en',sourceClothingType=9,sourceFile='Tribunal.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='bluntDamage',magnitude=15},{key='staminaCostReduction',magnitude=10}}},
            {recordId='exquisite_amulet_arobar1',enchantmentId='requiem_amulet_arobar_en',sourceEnchantmentId='arobar_amulet_en_uniq',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='fireSpellDamage',magnitude=15},{id='resistfire',magnitude=25}}},
            {recordId='amulet of frost',enchantmentId='requiem_amulet_frost_en',sourceEnchantmentId='freezing touch_enu',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfrost',effects={{id='resistfrost',magnitude=25}}},
            {recordId='amulet_usheeja',enchantmentId='requiem_amulet_usheeja_en',sourceEnchantmentId='freezing touch_enu',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='resistfrost',magnitude=25}}},
            {recordId='amulet of admonition',enchantmentId='requiem_amulet_admonition_en',sourceEnchantmentId='admonition_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='resistfrost',magnitude=25},{key='impactResistance',magnitude=15}}},
            {recordId='amulet of far silence',enchantmentId='requiem_amulet_far_silence_en',sourceEnchantmentId='far silence_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=15}}},
            {recordId='amulet of silence',enchantmentId='requiem_amulet_silence_en',sourceEnchantmentId='silence_enu',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=10}}},
            {recordId='silence charm',enchantmentId='requiem_amulet_silence_charm_en',sourceEnchantmentId='silence_enu',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=10}}},
            {recordId='st. sotha\'s judgement',enchantmentId='requiem_amulet_sotha_en',sourceEnchantmentId='lightning bolt_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistshock','spell_cost_reduction_destruction'},effects={{id='resistshock',magnitude=25},{key='spellCostReductionDestruction',magnitude=10}}},
            {recordId='thunderfall',enchantmentId='requiem_amulet_thunderfall_en',sourceEnchantmentId='shocking touch_enu',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistshock','fortify_magicka'},effects={{id='resistshock',magnitude=25},{key='maxMagicka',magnitude=25}}},
            {recordId='amulet of infectious charm',enchantmentId='requiem_amulet_infectious_en',sourceEnchantmentId='infectious charm_en',sourceClothingType=9,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=15},{key='fatigueRegenerationPenalty',magnitude=25}}},
            {recordId='doze charm',enchantmentId='requiem_amulet_doze_en',sourceEnchantmentId='doze_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fatigue_regeneration',effects={{key='fatigueRegeneration',magnitude=25}}},
            {recordId='sleep amulet',enchantmentId='requiem_amulet_sleep_en',sourceEnchantmentId='sleep_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fatigue_regeneration',effects={{key='fatigueRegeneration',magnitude=50}}},
            {recordId='soulpinch charm',enchantmentId='requiem_amulet_soulpinch_en',sourceEnchantmentId='soulpinch_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_magicka','magicka_regeneration'},effects={{key='maxMagicka',magnitude=25},{key='magickaRegeneration',magnitude=25}}},
            {recordId='bonebiter charm',enchantmentId='requiem_amulet_bonebiter_en',sourceEnchantmentId='bonebiter_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'one_handed_armor_penetration','two_handed_armor_penetration'},effects={{key='oneHandedArmorPenetration',magnitude=5},{key='twoHandedArmorPenetration',magnitude=5}}},
            {recordId='clench charm',enchantmentId='requiem_amulet_clench_en',sourceEnchantmentId='clench_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',effects={{key='handToHandDamage',magnitude=3}}},
            {recordId='evil eye charm',enchantmentId='requiem_amulet_evil_eye_en',sourceEnchantmentId='evil eye_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=5}}},
            {recordId='fuddle charm',enchantmentId='requiem_amulet_fuddle_en',sourceEnchantmentId='fuddle_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_magicka',effects={{key='maxMagicka',magnitude=25}}},
            {recordId='gripes charm',enchantmentId='requiem_amulet_gripes_en',sourceEnchantmentId='gripes_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_stamina',effects={{key='maxFatigue',magnitude=25}}},
            {recordId='hex charm',enchantmentId='requiem_amulet_hex_en',sourceEnchantmentId='hex_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistmagicka',effects={{id='resistmagicka',magnitude=10}}},
            {recordId='spirit charm',enchantmentId='requiem_amulet_spirit_en',sourceEnchantmentId='spirit knife_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=25}}},
            {recordId='stumble charm',enchantmentId='requiem_amulet_stumble_en',sourceEnchantmentId='stumble_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='impact_resistance',effects={{key='impactResistance',magnitude=15}}},
            {recordId='woe charm',enchantmentId='requiem_amulet_woe_en',sourceEnchantmentId='woe_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='magicka_regeneration',effects={{key='magickaRegeneration',magnitude=25}}},
            {recordId='red despair amulet',enchantmentId='requiem_amulet_red_despair_en',sourceEnchantmentId='red despair_enu',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistmagicka','magicka_regeneration'},effects={{id='resistmagicka',magnitude=10},{key='magickaRegeneration',magnitude=25}}},
            {recordId='amulet of igniis',enchantmentId='requiem_amulet_igniis_en',sourceEnchantmentId='am_amuletofigniis_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='daedraSummonDuration',magnitude=25},{id='resistfire',magnitude=25}}},
            {recordId='bone charm',enchantmentId='requiem_amulet_bone_en',sourceEnchantmentId='summon skeletal minion_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='undead_summon_duration',effects={{key='undeadSummonDuration',magnitude=25}}},
            {recordId='graveward amulet',enchantmentId='requiem_amulet_graveward_en',sourceEnchantmentId='summon skeletal minion_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='undead_summon_duration',effects={{key='undeadSummonDuration',magnitude=25}}},
            {recordId='ghost charm',enchantmentId='requiem_amulet_ghost_en',sourceEnchantmentId='summon ancestral ghost_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_conjuration',effects={{key='spellCostReductionConjuration',magnitude=10}}},
            {recordId='summon ancestor amulet',enchantmentId='requiem_amulet_ancestor_en',sourceEnchantmentId='summon ancestral ghost_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_conjuration',effects={{key='spellCostReductionConjuration',magnitude=10}}},
            {recordId='amulet of shades',enchantmentId='requiem_amulet_shades_en',sourceEnchantmentId='summon least bonewalker_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'undead_summon_duration','fortify_magicka'},effects={{key='undeadSummonDuration',magnitude=25},{key='maxMagicka',magnitude=25}}},
            {recordId='blood despair amulet',enchantmentId='requiem_amulet_blood_despair_en',sourceEnchantmentId='crimson despair_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistmagicka','magicka_regeneration'},effects={{id='resistmagicka',magnitude=15},{key='magickaRegeneration',magnitude=25}}},
            {recordId='crimson despair amulet',enchantmentId='requiem_amulet_crimson_en',sourceEnchantmentId='crimson despair_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistmagicka','magicka_regeneration'},effects={{id='resistmagicka',magnitude=15},{key='magickaRegeneration',magnitude=25}}},
            {recordId='amulet of locking',enchantmentId='requiem_amulet_locking_en',sourceEnchantmentId='lock_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='lockpicking_precision',effects={{key='lockpickingPrecision',magnitude=10}}},
            {recordId='amulet of opening',enchantmentId='requiem_amulet_opening_en',sourceEnchantmentId='open_en',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='lockpicking_precision',effects={{key='lockpickingPrecision',magnitude=15}}},
            -- Remaining reviewed seventh batch; TEST / NOT FINAL worn values.
            {recordId='amulet of 6th house',enchantmentId='requiem_amulet_sixth_house_en',sourceEnchantmentId='corprus_amulet',sourceClothingType=9,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=50},{key='fatigueRegenerationPenalty',magnitude=25}}},
            {recordId='amulet of domination',enchantmentId='requiem_amulet_domination_en',sourceEnchantmentId='greaterdomination_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='speechChecks',magnitude=10},{key='spellCostReductionConjuration',magnitude=15}}},
            {recordId='amulet of light',enchantmentId='requiem_amulet_light_en',sourceEnchantmentId='light_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='light',magnitude=20}}},
            {recordId='light amulet',enchantmentId='requiem_amulet_light_plain_en',sourceEnchantmentId='light_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='light',magnitude=20}}},
            {recordId='amulet_agustas_unique',enchantmentId='requiem_amulet_agustus_en',sourceEnchantmentId='augustusamulet_en_unique',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='oneHandedArmorPenetration',magnitude=10},{key='twoHandedArmorPenetration',magnitude=10},{id='resistmagicka',magnitude=15}}},
            {recordId='amulet_gem_feeding',enchantmentId='requiem_amulet_gem_feeding_en',sourceEnchantmentId='gem_feeding_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='weaponChargeCostReduction',magnitude=15}}},
            {recordId='hlervu_locket_unique',enchantmentId='requiem_amulet_hlervu_en',sourceEnchantmentId='lock_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='lockpickingPrecision',magnitude=10}}},
            {recordId='thong',enchantmentId='requiem_amulet_thong_en',sourceEnchantmentId='thong_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='rangedDamage',magnitude=10},{key='maxFatigue',magnitude=25}}},
            -- Final worn trio; dedicated pure modifiers reuse stealth/cast-time owners.
            {recordId='amulet of shadows',enchantmentId='requiem_amulet_shadows_en',sourceEnchantmentId='am_amuletofshadows_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='visualDetectionReduction',magnitude=25},{key='spellCostReductionIllusion',magnitude=15}}},
            {recordId='amuletfleshmadewhole_uniq',enchantmentId='requiem_amulet_flesh_en',sourceEnchantmentId='fleshmadewhole_uniq',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{key='healthRegeneration',magnitude=100},{id='resistpoison',magnitude=50},{id='resistcommondisease',magnitude=50},{id='resistblightdisease',magnitude=50}}},
            {recordId='madstone',enchantmentId='requiem_amulet_madstone_en',sourceEnchantmentId='madstone_en',sourceClothingType=9,
                disenchantable=false,reason='amulet-passive',effects={{id='resistmagicka',magnitude=25},{key='spellPreparationPenalty',magnitude=25}}},
        }},
        -- Reviewed rings; private links preserve original shared ENCHs and quest IDs.
        -- Numeric balance is TEST / NOT FINAL. Ring8 has two native equipment slots.
        ringPassives = { profiles={
            {recordId='life ring',enchantmentId='requiem_ring_life_en',sourceEnchantmentId='veloth\'s benison_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=25}}},
            {recordId='cl_ringofregeneration',enchantmentId='requiem_ring_regeneration_en',sourceEnchantmentId='cl_ringofregeneration_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='healthRegeneration',magnitude=50}}},
            {recordId='feather ring',enchantmentId='requiem_ring_feather_en',sourceEnchantmentId='feather_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='carry_weight',effects={{key='carryWeight',magnitude=25}}},
            {recordId='first barrier ring',enchantmentId='requiem_ring_barrier_1_en',sourceEnchantmentId='first barrier_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ring-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=3}}},
            {recordId='second barrier ring',enchantmentId='requiem_ring_barrier_2_en',sourceEnchantmentId='second barrier_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ring-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=6}}},
            {recordId='third barrier ring',enchantmentId='requiem_ring_barrier_3_en',sourceEnchantmentId='third barrier_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ring-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=9}}},
            {recordId='mage_ring',enchantmentId='requiem_ring_mage_en',sourceEnchantmentId='mage_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_magicka','magicka_regeneration'},effects={{key='maxMagicka',magnitude=25},{key='magickaRegeneration',magnitude=25}}},
            {recordId='fighter_ring',enchantmentId='requiem_ring_fighter_en',sourceEnchantmentId='fighter_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'all_melee_damage','fortify_stamina'},effects={{key='allMeleeDamage',magnitude=5},{key='maxFatigue',magnitude=25}}},
            {recordId='thief_ring',enchantmentId='requiem_ring_thief_en',sourceEnchantmentId='thief_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'pickpocket_expertise','lockpicking_precision'},effects={{key='pickpocketExpertise',magnitude=10},{key='lockpickingPrecision',magnitude=10}}},
            {recordId='ancestor\'s ring',enchantmentId='requiem_ring_ancestor_en',sourceEnchantmentId='summon ancestral ghost_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='undead_summon_duration',effects={{key='undeadSummonDuration',magnitude=25}}},
            {recordId='ring of shadow form',enchantmentId='requiem_ring_shadow_form_en',sourceEnchantmentId='shadow form_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=5}}},
            {recordId='chameleon ring',enchantmentId='requiem_ring_chameleon_en',sourceEnchantmentId='chameleon_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=10}}},
            {recordId='eye-maze ring',enchantmentId='requiem_ring_eye_maze_en',sourceEnchantmentId='golanar\'s eye-maze_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=15}}},
            {recordId='shadowweave ring',enchantmentId='requiem_ring_shadowweave_en',sourceEnchantmentId='shadowweave_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'visual_detection_reduction','impact_resistance'},effects={{key='visualDetectionReduction',magnitude=15},{key='impactResistance',magnitude=10}}},
            {recordId='shadowmask ring',enchantmentId='requiem_ring_shadowmask_en',sourceEnchantmentId='shadowmask_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=25}}},
            {recordId='ring of transcendent wisdom',enchantmentId='requiem_ring_transcendent_en',sourceEnchantmentId='dynamic transcendant wisdom_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_conjuration',effects={{key='spellCostReductionConjuration',magnitude=10}}},
            {recordId='ring of transfiguring wisdom',enchantmentId='requiem_ring_transfiguring_en',sourceEnchantmentId='dynamic transfiguring wisdom_e',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='weapon_charge_cost_reduction',effects={{key='weaponChargeCostReduction',magnitude=10}}},
            {recordId='juicedaw ring',enchantmentId='requiem_ring_juicedaw_en',sourceEnchantmentId='ulms juicedaw\'s feather_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='carry_weight',effects={{key='carryWeight',magnitude=50}}},
            {recordId='lifestone',enchantmentId='requiem_ring_lifestone_en',sourceEnchantmentId='vitality_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ring-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=25}}},
            {recordId='heartstone',enchantmentId='requiem_ring_heartstone_en',sourceEnchantmentId='fortitude_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_stamina',effects={{key='maxFatigue',magnitude=25}}},
            {recordId='ring of night-eye',enchantmentId='requiem_ring_night_eye_en',sourceEnchantmentId='night-eye_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=10}}},
            {recordId='light ring',enchantmentId='requiem_ring_light_en',sourceEnchantmentId='light_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='light',magnitude=20}}},
            {recordId='hoptoad ring',enchantmentId='requiem_ring_hoptoad_en',sourceEnchantmentId='tinur\'s hoptoad_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='jump_height',effects={{key='jumpHeight',magnitude=25}}},
            {recordId='caius_ring',enchantmentId='requiem_ring_caius_en',sourceEnchantmentId='caius\' sloppy luck',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='lockpickingPrecision',magnitude=20},{key='pickpocketExpertise',magnitude=10}}},
            {recordId='akatosh ring',enchantmentId='requiem_ring_akatosh_en',sourceEnchantmentId='akatosh\'s blessing_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='spellCostReductionConjuration',magnitude=10},{key='spellCostReductionMysticism',magnitude=10},{key='spellCostReductionRestoration',magnitude=10},{key='weaponChargeCostReduction',magnitude=10}}},
            {recordId='septim ring',enchantmentId='requiem_ring_septim_en',sourceEnchantmentId='septim\'s blessing_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='allMeleeDamage',magnitude=10},{key='unarmoredArmor',magnitude=10},{key='speechChecks',magnitude=10}}},
            {recordId='ring_denstagmer_unique',enchantmentId='requiem_ring_denstagmer_en',sourceEnchantmentId='denstagmer\'s ward',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='resistfire',magnitude=30},{id='resistfrost',magnitude=30},{id='resistshock',magnitude=30}}},
            {recordId='ring_phynaster_unique',enchantmentId='requiem_ring_phynaster_en',sourceEnchantmentId='phynaster\'s barrier',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='resistpoison',magnitude=20},{id='resistmagicka',magnitude=20},{id='resistshock',magnitude=20}}},
            {recordId='ring_mentor_unique',enchantmentId='requiem_ring_mentor_en',sourceEnchantmentId='the master\'s circle',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='maxMagicka',magnitude=50},{key='magickaRegeneration',magnitude=50}}},
            {recordId='ring_wind_unique',enchantmentId='requiem_ring_wind_en',sourceEnchantmentId='wind whisper',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='movementSpeed',magnitude=10},{key='impactResistance',magnitude=15}}},
            {recordId='ring_warlock_unique',enchantmentId='requiem_ring_warlock_en',sourceEnchantmentId='warlock\'s sphere',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='resistmagicka',magnitude=20},{key='movementSpeed',magnitude=5}}},
            {recordId='ring_keley',enchantmentId='requiem_ring_keley_en',sourceEnchantmentId='heal_minor',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='maxHealth',magnitude=10}}},
            {recordId='mother\'s ring',enchantmentId='requiem_ring_mother_en',sourceEnchantmentId='mother\'s kiss_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=25}}},
            {recordId='hortatorring',enchantmentId='requiem_ring_hortator_en',sourceEnchantmentId='hortatorring_uniq',sourceClothingType=8,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='maxHealth',magnitude=50},{key='impactResistance',magnitude=10}}},
            {recordId='expensive_ring_01_hrdt',enchantmentId='requiem_ring_nervion_en',sourceEnchantmentId='summon ancestral ghost_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='undeadSummonDuration',magnitude=25}}},
            {recordId='witch charm',enchantmentId='requiem_ring_witch_en',sourceEnchantmentId='far silence_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=10}}},
            {recordId='ring of azura',enchantmentId='requiem_ring_azura_en',sourceEnchantmentId='azura\'s ring',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='fatigueRegeneration',magnitude=50},{key='magickaRegeneration',magnitude=25}}},
            {recordId='ring_khajiit_unique',enchantmentId='requiem_ring_khajiit_en',sourceEnchantmentId='aura of khajiit',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='visualDetectionReduction',magnitude=25},{key='movementSpeed',magnitude=5}}},
            {recordId='ring_marara_unique',enchantmentId='requiem_ring_marara_en',sourceEnchantmentId='marara\'s boon',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='jumpHeight',magnitude=25},{id='shield',magnitude=15},{id='resistmagicka',magnitude=15}}},
            {recordId='ring_fathasa_unique',enchantmentId='requiem_ring_fathasa_en',sourceEnchantmentId='fire_fathasa_unique_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='resistfire',magnitude=30},{id='shield',magnitude=5}}},
            {recordId='blood ring',enchantmentId='requiem_ring_blood_en',sourceEnchantmentId='ward of gilvoth',sourceClothingType=8,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='maxHealth',magnitude=50},{id='resistfire',magnitude=20},{id='resistmagicka',magnitude=10}}},
            {recordId='heart ring',enchantmentId='requiem_ring_heart_en',sourceEnchantmentId='ward of dagoth',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{id='shield',magnitude=20},{id='resistfire',magnitude=20},{id='resistfrost',magnitude=20},{id='resistshock',magnitude=20}}},
            {recordId='soul ring',enchantmentId='requiem_ring_soul_en',sourceEnchantmentId='ward of araynys',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='maxMagicka',magnitude=50},{id='resistshock',magnitude=20}}},
            {recordId='sheogorath\'s signet ring',enchantmentId='requiem_ring_sheogorath_en',sourceEnchantmentId='sheogorath\'s seal',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='speechChecks',magnitude=25},{key='spellCostReductionIllusion',magnitude=20},{id='weaknesstomagicka',magnitude=10}}},
            {recordId='nuccius_ring',enchantmentId='requiem_ring_nuccius_en',sourceEnchantmentId='nuccius_curse_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='movementSpeed',magnitude=5},{key='fatigueRegenerationPenalty',magnitude=25}}},
            {recordId='murdrum ring',enchantmentId='requiem_ring_murdrum_en',sourceEnchantmentId='sanil\'s murdrum_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'visual_detection_reduction','pickpocket_expertise'},effects={{key='visualDetectionReduction',magnitude=20},{key='pickpocketExpertise',magnitude=10}}},
            {recordId='foe-grinder',enchantmentId='requiem_ring_foe_grinder_en',sourceEnchantmentId='foe-grinder_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='bluntDamage',magnitude=15}}},
            {recordId='foe-quern',enchantmentId='requiem_ring_foe_quern_en',sourceEnchantmentId='foe-quern_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='bluntDamage',magnitude=5}}},
            {recordId='ring_surrounding_unique',enchantmentId='requiem_ring_surrounding_en',sourceEnchantmentId='chameleon dance',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='visualDetectionReduction',magnitude=30}}},
            {recordId='ring_equity_uniq',enchantmentId='requiem_ring_equity_en',sourceEnchantmentId='equity_ring_en_unique',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='spellAbsorption',magnitude=15},{id='resistmagicka',magnitude=15}}},
            {recordId=vampiricAura.recordId,enchantmentId=vampiricAura.enchantmentId,sourceEnchantmentId='vampire\'s touch',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='vampiricAura',magnitude=vampiricAura.healthDps}}},
            {recordId='ring_blackjinx_uniq',enchantmentId='requiem_ring_blackjinx_en',sourceEnchantmentId='black_jinx_en_unique',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='spellCostReductionIllusion',magnitude=15},{key='spellCostReductionMysticism',magnitude=10}}},
            {recordId='ring_dahrkmezalf_uniq',enchantmentId='requiem_ring_dahrk_mezalf_en',sourceEnchantmentId='dahrk_mezalf_en_unique',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='oneHandedArmorPenetration',magnitude=10},{key='twoHandedArmorPenetration',magnitude=10}}},
            {recordId='ring_shashev_unique',enchantmentId='requiem_ring_shashev_en',sourceEnchantmentId='devil\'s bite_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='spellCostReductionIllusion',magnitude=20},{id='resistpoison',magnitude=50}}},
            {recordId='warden\'s ring',enchantmentId='requiem_ring_warden_en',sourceEnchantmentId='almalexia\'s grace_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistmagicka','impact_resistance'},effects={{id='resistmagicka',magnitude=15},{key='impactResistance',magnitude=15}}},
            {recordId='ring of medusa\'s gaze',enchantmentId='requiem_ring_medusa_en',sourceEnchantmentId='medusa\'s gaze_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'shield','impact_resistance'},effects={{id='shield',magnitude=10},{key='impactResistance',magnitude=25}}},
            {recordId='ring of aversion',enchantmentId='requiem_ring_aversion_en',sourceEnchantmentId='brevusa\'s averted eyes_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=20}}},
            -- The two damage branches cover armed melee only; allMeleeDamage
            -- would also increase Hand-to-Hand damage.
            {recordId='heartbite ring',enchantmentId='requiem_ring_heartbite_en',sourceEnchantmentId='heartbite_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_health','melee_damage','short_blade_damage'},effects={{key='maxHealth',magnitude=25},{key='meleeDamage',magnitude=5},{key='shortBladeDamage',magnitude=5}}},
            {recordId='sacrifice ring',enchantmentId='requiem_ring_sacrifice_en',sourceEnchantmentId='blood sacrifice_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'melee_damage','short_blade_damage'},effects={{key='meleeDamage',magnitude=10},{key='shortBladeDamage',magnitude=10}}},
            {recordId='st. felm\'s fire',enchantmentId='requiem_ring_felm_en',sourceEnchantmentId='god\'s fire_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fire_spell_damage','resistfire'},effects={{key='fireSpellDamage',magnitude=15},{id='resistfire',magnitude=15}}},
            -- Seventh ten: worn bonuses replace the old active powers.
            -- The first four deliberately cease teaching Damage Stamina.
            {recordId='ring of fleabite',enchantmentId='requiem_ring_fleabite_en',sourceEnchantmentId='fleabite_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',effects={{key='handToHandDamage',magnitude=2}}},
            {recordId='ring of hornhand',enchantmentId='requiem_ring_hornhand_en',sourceEnchantmentId='hornhand_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',effects={{key='handToHandDamage',magnitude=4}}},
            {recordId='ring of ironhand',enchantmentId='requiem_ring_ironhand_en',sourceEnchantmentId='ironhand_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='hand_to_hand_damage',effects={{key='handToHandDamage',magnitude=6}}},
            {recordId='ring of knuckle luck',enchantmentId='requiem_ring_knuckle_luck_en',sourceEnchantmentId='knuckle luck_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'hand_to_hand_damage','fatigue_regeneration'},effects={{key='handToHandDamage',magnitude=5},{key='fatigueRegeneration',magnitude=25}}},
            {recordId='ring of exhaustion',enchantmentId='requiem_ring_exhaustion_en',sourceEnchantmentId='exhaustion_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_stamina','fatigue_regeneration'},effects={{key='maxFatigue',magnitude=25},{key='fatigueRegeneration',magnitude=25}}},
            {recordId='ring of nullification',enchantmentId='requiem_ring_nullification_en',sourceEnchantmentId='ri_drainmagicka_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_magicka',effects={{key='maxMagicka',magnitude=25}}},
            {recordId='spiritstrike ring',enchantmentId='requiem_ring_spiritstrike_en',sourceEnchantmentId='flay spirit [ranged]_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_magicka','magicka_regeneration'},effects={{key='maxMagicka',magnitude=25},{key='magickaRegeneration',magnitude=25}}},
            {recordId='ring of vampire\'s kiss',enchantmentId='requiem_ring_vampire_kiss_en',sourceEnchantmentId='vampire\'s kiss_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=25}}},
            {recordId='ring of the black hand',enchantmentId='requiem_ring_black_hand_en',sourceEnchantmentId='black hand_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'short_blade_damage','resistpoison'},effects={{key='shortBladeDamage',magnitude=10},{id='resistpoison',magnitude=20}}},
            {recordId='ring of the five fingers of pai',enchantmentId='requiem_ring_five_fingers_en',sourceEnchantmentId='five fingers of pain_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'hand_to_hand_damage','resistfire','resistfrost','resistshock'},effects={{key='handToHandDamage',magnitude=3},{id='resistfire',magnitude=10},{id='resistfrost',magnitude=10},{id='resistshock',magnitude=10}}},
            -- Eighth ten: passive elemental gear; former damage teaching ends.
            -- Both original Fireball item IDs retain their own private links.
            {recordId='firestone',enchantmentId='requiem_ring_firestone_en',sourceEnchantmentId='burning touch_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fire_spell_damage',effects={{key='fireSpellDamage',magnitude=5}}},
            {recordId='ring of fireball',enchantmentId='requiem_ring_fireball_en',sourceEnchantmentId='fireball_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fire_spell_damage',effects={{key='fireSpellDamage',magnitude=10}}},
            {recordId='ring of fireballs',enchantmentId='requiem_ring_fireballs_en',sourceEnchantmentId='fireball_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fire_spell_damage',effects={{key='fireSpellDamage',magnitude=10}}},
            {recordId='ring of fire storm',enchantmentId='requiem_ring_fire_storm_en',sourceEnchantmentId='fire storm_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fire_spell_damage','resistfire'},effects={{key='fireSpellDamage',magnitude=10},{id='resistfire',magnitude=20}}},
            {recordId='ring of ice bolts',enchantmentId='requiem_ring_ice_bolts_en',sourceEnchantmentId='ice bolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','resistfrost'},effects={{key='spellCostReductionDestruction',magnitude=5},{id='resistfrost',magnitude=15}}},
            {recordId='ring of ice storm',enchantmentId='requiem_ring_ice_storm_en',sourceEnchantmentId='ice storm_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','resistfrost'},effects={{key='spellCostReductionDestruction',magnitude=10},{id='resistfrost',magnitude=20}}},
            {recordId='ring of lightning bolt',enchantmentId='requiem_ring_lightning_bolt_en',sourceEnchantmentId='lightning bolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','resistshock'},effects={{key='spellCostReductionDestruction',magnitude=5},{id='resistshock',magnitude=15}}},
            {recordId='ring of lightning storm',enchantmentId='requiem_ring_lightning_storm_en',sourceEnchantmentId='lightning storm_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','resistshock'},effects={{key='spellCostReductionDestruction',magnitude=10},{id='resistshock',magnitude=20}}},
            {recordId='ring of shockballs',enchantmentId='requiem_ring_shockballs_en',sourceEnchantmentId='shockball_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'spell_cost_reduction_destruction','fortify_magicka'},effects={{key='spellCostReductionDestruction',magnitude=5},{key='maxMagicka',magnitude=25}}},
            {recordId='ring of wildfire',enchantmentId='requiem_ring_wildfire_en',sourceEnchantmentId='wild fire_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fire_spell_damage',effects={{key='fireSpellDamage',magnitude=15},{id='weaknesstofire',magnitude=10}}},
            -- Ninth ten: consistent normal/Dire/Cruel resistance tiers.
            -- These passive replacements deliberately stop damage teaching.
            {recordId='flamebolt ring',enchantmentId='requiem_ring_flamebolt_en',sourceEnchantmentId='flamebolt_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfire',effects={{id='resistfire',magnitude=5}}},
            {recordId='dire flamebolt ring',enchantmentId='requiem_ring_dire_flamebolt_en',sourceEnchantmentId='dire flamebolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfire',effects={{id='resistfire',magnitude=10}}},
            {recordId='cruel flamebolt ring',enchantmentId='requiem_ring_cruel_flamebolt_en',sourceEnchantmentId='cruel flamebolt_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfire',effects={{id='resistfire',magnitude=15}}},
            {recordId='shardbolt ring',enchantmentId='requiem_ring_shardbolt_en',sourceEnchantmentId='shardbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfrost',effects={{id='resistfrost',magnitude=5}}},
            {recordId='dire shardbolt ring',enchantmentId='requiem_ring_dire_shardbolt_en',sourceEnchantmentId='dire shardbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfrost',effects={{id='resistfrost',magnitude=10}}},
            {recordId='cruel shardbolt ring',enchantmentId='requiem_ring_cruel_shardbolt_en',sourceEnchantmentId='cruel shardbolt_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistfrost',effects={{id='resistfrost',magnitude=15}}},
            {recordId='sparkbolt ring',enchantmentId='requiem_ring_sparkbolt_en',sourceEnchantmentId='sparkbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistshock',effects={{id='resistshock',magnitude=5}}},
            {recordId='dire sparkbolt ring',enchantmentId='requiem_ring_dire_sparkbolt_en',sourceEnchantmentId='dire sparkbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistshock',effects={{id='resistshock',magnitude=10}}},
            {recordId='cruel sparkbolt ring',enchantmentId='requiem_ring_cruel_sparkbolt_en',sourceEnchantmentId='cruel sparkbolt_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistshock',effects={{id='resistshock',magnitude=15}}},
            {recordId='ring of shocking touch',enchantmentId='requiem_ring_shocking_touch_en',sourceEnchantmentId='shocking touch_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistshock','fortify_magicka'},effects={{id='resistshock',magnitude=15},{key='maxMagicka',magnitude=25}}},
            -- Tenth ten: permanent bonuses replace the old Blind/Drain powers.
            -- Distinct Crying/Tears items retain their shared historical source.
            {recordId='blind ring',enchantmentId='requiem_ring_blind_en',sourceEnchantmentId='blind_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=5}}},
            {recordId='caliginy ring',enchantmentId='requiem_ring_caliginy_en',sourceEnchantmentId='alad\'s caliginy_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=10}}},
            {recordId='crying ring',enchantmentId='requiem_ring_crying_en',sourceEnchantmentId='crying eye_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=5}}},
            {recordId='ring of tears',enchantmentId='requiem_ring_tears_en',sourceEnchantmentId='crying eye_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_illusion',effects={{key='spellCostReductionIllusion',magnitude=5}}},
            {recordId='wild sty ring',enchantmentId='requiem_ring_wild_sty_en',sourceEnchantmentId='erelvam\'s wild sty_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='visual_detection_reduction',effects={{key='visualDetectionReduction',magnitude=15}}},
            {recordId='distraction ring',enchantmentId='requiem_ring_distraction_en',sourceEnchantmentId='distraction_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='pickpocket_expertise',effects={{key='pickpocketExpertise',magnitude=5}}},
            {recordId='shame ring',enchantmentId='requiem_ring_shame_en',sourceEnchantmentId='weariness_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fatigue_regeneration',effects={{key='fatigueRegeneration',magnitude=25}}},
            {recordId='ring of wounds',enchantmentId='requiem_ring_wounds_en',sourceEnchantmentId='weeping wound_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=15}}},
            {recordId='ring of sphere of negation',enchantmentId='requiem_ring_sphere_negation_en',sourceEnchantmentId='sphere of negation_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistmagicka',effects={{id='resistmagicka',magnitude=10}}},
            {recordId='ring of wizard\'s fire',enchantmentId='requiem_ring_wizards_fire_en',sourceEnchantmentId='wizard\'s fire_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='spell_cost_reduction_destruction',effects={{key='spellCostReductionDestruction',magnitude=10}}},
            -- Remaining eleventh-batch passives; Knock rings stay in channelItems.
            -- The three fist sources deliberately cease teaching elemental damage.
            {recordId='viperbolt ring',enchantmentId='requiem_ring_viperbolt_en',sourceEnchantmentId='viperbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistpoison',effects={{id='resistpoison',magnitude=5}}},
            {recordId='dire viperbolt ring',enchantmentId='requiem_ring_dire_viperbolt_en',sourceEnchantmentId='dire viperbolt_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistpoison',effects={{id='resistpoison',magnitude=10}}},
            {recordId='cruel viperbolt ring',enchantmentId='requiem_ring_cruel_viperbolt_en',sourceEnchantmentId='cruel viperbolt_enu',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistpoison',effects={{id='resistpoison',magnitude=15}}},
            {recordId='ring of poisonblooms',enchantmentId='requiem_ring_poisonblooms_en',sourceEnchantmentId='poisonbloom_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistpoison','resistcommondisease'},effects={{id='resistpoison',magnitude=20},{id='resistcommondisease',magnitude=25}}},
            {recordId='ring of toxic cloud',enchantmentId='requiem_ring_toxic_cloud_en',sourceEnchantmentId='toxic cloud_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'resistpoison','resistblightdisease'},effects={{id='resistpoison',magnitude=25},{id='resistblightdisease',magnitude=25}}},
            {recordId='ring of firefist',enchantmentId='requiem_ring_firefist_en',sourceEnchantmentId='firefist_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'hand_to_hand_damage','resistfire'},effects={{key='handToHandDamage',magnitude=3},{id='resistfire',magnitude=15}}},
            {recordId='ring of icegrip',enchantmentId='requiem_ring_icegrip_en',sourceEnchantmentId='icegrip_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'hand_to_hand_damage','resistfrost'},effects={{key='handToHandDamage',magnitude=3},{id='resistfrost',magnitude=15}}},
            {recordId='ring of stormhand',enchantmentId='requiem_ring_stormhand_en',sourceEnchantmentId='stormhand_en',sourceClothingType=8,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'hand_to_hand_damage','resistshock'},effects={{key='handToHandDamage',magnitude=3},{id='resistshock',magnitude=15}}},
            {recordId='fenrick\'s doorjam ring',enchantmentId='requiem_ring_fenrick_en',sourceEnchantmentId='fenrick\'s doorjam_en',sourceClothingType=8,
                disenchantable=false,reason='ring-passive',effects={{key='lockpickingPrecision',magnitude=15}}},
            {recordId='helseth\'s ring',enchantmentId='requiem_ring_helseth_en',sourceEnchantmentId='helseth_ring_en',sourceClothingType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='ring-passive',effects={{id='resistmagicka',magnitude=25},{id='resistpoison',magnitude=75},{key='healthRegeneration',magnitude=100}}},
            {recordId='variner\'s ring',enchantmentId='requiem_ring_variner_en',sourceEnchantmentId='love_en',sourceClothingType=8,sourceFile='Tribunal.esm',
                disenchantable=false,reason='ring-passive',effects={{key='speechChecks',magnitude=15},{key='barter',magnitude=10}}},
            {recordId='bm_ring_aesliip',enchantmentId='requiem_ring_aesliip_en',sourceEnchantmentId='bm_aesliip',sourceClothingType=8,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='maxMagicka',magnitude=75},{key='magickaRegeneration',magnitude=25}}},
            {recordId='bm_ring_marksman',enchantmentId='requiem_ring_raven_eye_en',sourceEnchantmentId='deadlyslay_en',sourceClothingType=8,sourceFile='Bloodmoon.esm',
                disenchantable=false,reason='ring-passive',effects={{key='rangedDamage',magnitude=15},{key='bowDrawSpeed',magnitude=10}}},
        }},
        -- Reviewed belts; private native links preserve all original shared ENCH users.
        beltPassives = { profiles={
            {recordId='first barrier belt',enchantmentId='requiem_belt_first_barrier_en',sourceEnchantmentId='first barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=5}}},
            {recordId='second barrier belt',enchantmentId='requiem_belt_second_barrier_en',sourceEnchantmentId='second barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=10}}},
            {recordId='third barrier belt',enchantmentId='requiem_belt_third_barrier_en',sourceEnchantmentId='third barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=15}}},
            {recordId='brawlers_belt',enchantmentId='requiem_belt_brawlers_en',sourceEnchantmentId='shield_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=5}}},
            {recordId='hunter\'s belt',enchantmentId='requiem_belt_hunters_en',sourceEnchantmentId='second barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=10}}},
            {recordId='champion belt',enchantmentId='requiem_belt_champion_en',sourceEnchantmentId='third barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=15}}},
            {recordId='feather belt',enchantmentId='requiem_belt_feather_en',sourceEnchantmentId='feather_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='carry_weight',effects={{key='carryWeight',magnitude=20}}},
            {recordId='blood belt',enchantmentId='requiem_belt_blood_en',sourceEnchantmentId='blood gift_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='fortify_health',effects={{key='maxHealth',magnitude=25}}},
            {recordId='belt of vigor',enchantmentId='requiem_belt_vigor_en',sourceEnchantmentId='vigor_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='fortify_stamina',effects={{key='maxFatigue',magnitude=25}}},
            {recordId='belt of orc\'s strength',enchantmentId='requiem_belt_orc_strength_en',sourceEnchantmentId='orc\'s strength_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='all_melee_damage',effects={{key='allMeleeDamage',magnitude=10}}},
            {recordId='belt of charisma',enchantmentId='requiem_belt_charisma_en',sourceEnchantmentId='charisma_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='speechChecks',magnitude=5}}},
            {recordId='belt of feet of notorgo',enchantmentId='requiem_belt_notorgo_en',sourceEnchantmentId='feet of notorgo_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='movement_speed',effects={{key='movementSpeed',magnitude=5}}},
            {recordId='belt of fortitude',enchantmentId='requiem_belt_fortitude_en',sourceEnchantmentId='fortitude_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='impact_resistance',effects={{key='impactResistance',magnitude=20}}},
            {recordId='belt of iron will',enchantmentId='requiem_belt_iron_will_en',sourceEnchantmentId='iron will_peakstar_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='resistmagicka',effects={{id='resistmagicka',magnitude=10}}},
            {recordId='belt of nimbleness',enchantmentId='requiem_belt_nimbleness_en',sourceEnchantmentId='nimbleness_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='stamina_cost_reduction',effects={{key='staminaCostReduction',magnitude=10}}},
            {recordId='belt of wisdom',enchantmentId='requiem_belt_wisdom_en',sourceEnchantmentId='wisdom_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='fortify_magicka',effects={{key='maxMagicka',magnitude=25}}},
            {recordId='bugharz\'s belt',enchantmentId='requiem_belt_bugharz_en',sourceEnchantmentId='orc\'s strength_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='all_melee_damage',effects={{key='allMeleeDamage',magnitude=10}}},
            {recordId='herder\'s belt',enchantmentId='requiem_belt_herders_en',sourceEnchantmentId='first barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=5}}},
            {recordId='khan belt',enchantmentId='requiem_belt_khan_en',sourceEnchantmentId='fourth barrier_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-belt-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=20}}},
            {recordId='hortatorbelt',enchantmentId='requiem_belt_hortator_en',sourceEnchantmentId='hortatorbelt_uniq',sourceClothingType=3,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{key='maxMagicka',magnitude=50}}},
            {recordId='artifact_belt_of_heartfire',enchantmentId='requiem_belt_heartfire_art_en',sourceEnchantmentId='ward of uthol',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='maxHealth',magnitude=25},{key='maxFatigue',magnitude=25},{id='resistfire',magnitude=20},{id='resistpoison',magnitude=20}}},
            {recordId='belt of heartfire',enchantmentId='requiem_belt_heartfire_en',sourceEnchantmentId='ward of uthol',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='maxHealth',magnitude=25},{key='maxFatigue',magnitude=25},{id='resistfire',magnitude=20},{id='resistpoison',magnitude=20}}},
            {recordId='extravagant_belt_hf',enchantmentId='requiem_belt_heartfire_ext_en',sourceEnchantmentId='ward of uthol',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='maxHealth',magnitude=25},{key='maxFatigue',magnitude=25},{id='resistfire',magnitude=20},{id='resistpoison',magnitude=20}}},
            {recordId='belt of balyna\'s soothing balm',enchantmentId='requiem_belt_balyna_en',sourceEnchantmentId='balyna\'s soothing balm_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=25}}},
            {recordId='life belt',enchantmentId='requiem_belt_life_en',sourceEnchantmentId='veloth\'s benison_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=50}}},
            {recordId='hearth belt',enchantmentId='requiem_belt_hearth_en',sourceEnchantmentId='hearth heal_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='health_regeneration',effects={{key='healthRegeneration',magnitude=75}}},
            {recordId='belt_goval',enchantmentId='requiem_belt_ralen_en',sourceEnchantmentId='belt_goval_en',sourceClothingType=3,sourceFile='Tribunal.esm',
                disenchantable=false,reason='belt-passive',effects={{key='speechChecks',magnitude=10}}},
            {recordId='peakstar_belt_unique',enchantmentId='requiem_belt_peakstar_en',sourceEnchantmentId='iron will_peakstar_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{id='resistmagicka',magnitude=15},{key='impactResistance',magnitude=10}}},
            {recordId='watcher\'s belt',enchantmentId='requiem_belt_watchers_en',sourceEnchantmentId='sanctuary_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=5}}},
            {recordId='father\'s belt',enchantmentId='requiem_belt_fathers_en',sourceEnchantmentId='father\'s hand_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='shield',effects={{id='shield',magnitude=10}}},
            {recordId='belt of the armor of god',enchantmentId='requiem_belt_armor_god_en',sourceEnchantmentId='armor of god_en',sourceClothingType=3,
                disenchantable=false,reason='special-unique',trigger='constant',effects={{id='shield',magnitude=20},{id='resistmagicka',magnitude=10}}},
            {recordId='malipu_ataman\'s_belt',enchantmentId='requiem_belt_malipu_en',sourceEnchantmentId='malipu-ataman_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='healthRegeneration',magnitude=50},{key='staminaCostReduction',magnitude=10}}},
            {recordId='belt of free action',enchantmentId='requiem_belt_free_action_en',sourceEnchantmentId='free action_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='impact_resistance',effects={{key='impactResistance',magnitude=30}}},
            {recordId='belt of jack of trades',enchantmentId='requiem_belt_jack_trades_en',sourceEnchantmentId='jack of trades_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='lockpicking_precision',effects={{key='lockpickingPrecision',magnitude=10},{key='speechChecks',magnitude=5},{key='barter',magnitude=5}}},
            {recordId='belt of northern knuck knuck',enchantmentId='requiem_belt_knuck_knuck_en',sourceEnchantmentId='knuckle luck_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='handToHandDamage',magnitude=5}}},
            {recordId='bone guard belt',enchantmentId='requiem_belt_bone_guard_en',sourceEnchantmentId='bone guard_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='undead_summon_duration',effects={{key='undeadSummonDuration',magnitude=25}}},
            {recordId='founder\'s belt',enchantmentId='requiem_belt_founders_en',sourceEnchantmentId='founder\'s belt_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches={'fortify_health','fortify_stamina','resistpoison'},effects={{key='maxHealth',magnitude=25},{key='maxFatigue',magnitude=25},{id='resistpoison',magnitude=20}}},
            {recordId='linus_iulus_stendarran_belt',enchantmentId='requiem_belt_linus_en',sourceEnchantmentId='stendarran blessing_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='bluntDamage',magnitude=10},{key='unarmoredArmor',magnitude=10}}},
            {recordId='scamp slinker belt',enchantmentId='requiem_belt_scamp_slinker_en',sourceEnchantmentId='summon scamp_en',sourceClothingType=3,
                disenchantable=true,reason='reviewed-ordinary-passive',trigger='constant',teaches='daedra_summon_duration',effects={{key='daedraSummonDuration',magnitude=25}}},
            {recordId='seizing',enchantmentId='requiem_belt_seizing_en',sourceEnchantmentId='seizing_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='carryWeight',magnitude=50}}},
            {recordId='stendarran belt',enchantmentId='requiem_belt_stendarran_en',sourceEnchantmentId='stendarran blessing_en',sourceClothingType=3,
                disenchantable=false,reason='belt-passive',effects={{key='bluntDamage',magnitude=10},{key='unarmoredArmor',magnitude=10}}},
        }},
        -- Exact native armor removals. Retain capacity and all physical fields;
        -- recipient policy separately forbids enchanting every pauldron subtype.
        unenchantedArmor = { profiles = {
            {recordId='bm_bear_boots_snow',sourceArmorType=5,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_cuirass_snow',sourceArmorType=1,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_greaves_snow',sourceArmorType=4,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_helmet_snow',sourceArmorType=0,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_left_gauntlet_snow',sourceArmorType=6,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_right_gauntlet_snow',sourceArmorType=7,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_left_pauldron_snow',sourceArmorType=2,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_bear_right_pauldron_snow',sourceArmorType=3,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_boots_snow',sourceArmorType=5,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_cuirass_snow',sourceArmorType=1,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_greaves_snow',sourceArmorType=4,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_helmet_snow',sourceArmorType=0,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_left_gauntlet_snow',sourceArmorType=6,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_right_gauntlet_snow',sourceArmorType=7,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_left_pauldron_snow',sourceArmorType=2,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='bm_wolf_right_pauldron_snow',sourceArmorType=3,sourceEnchantmentId='snow shield',sourceFile='Bloodmoon.esm'},
            {recordId='indoril_almalexia_pauldron_l',sourceArmorType=2,sourceEnchantmentId='her left pauldron_en',sourceFile='Tribunal.esm'},
            {recordId='indoril_almalexia_pauldron_r',sourceArmorType=3,sourceEnchantmentId='her right pauldron_en',sourceFile='Tribunal.esm'},
        }},
        -- Approved native enchantment removals; scripted item functions remain.
        -- Immutable native source facts; this is not a new enchanting recipe.
        unenchantedApparel = { profiles = {
            {recordId='caius_shirt',sourceClothingType=2,sourceEnchantmentId="caius' subtlety"},
            {recordId='expensive_shirt_hair',sourceClothingType=2,sourceEnchantmentId='hair shirt '},
            {recordId='maras_blouse',sourceClothingType=2,sourceEnchantmentId='will_en'},
            {recordId='restoration_shirt',sourceClothingType=2,sourceEnchantmentId='vigor_en'},
            {recordId='zenithar_frock',sourceClothingType=2,sourceEnchantmentId='zenithar_blessing_en'},
            {recordId='caius_pants',sourceClothingType=0,sourceEnchantmentId="caius' chameleon"},
            {recordId='peakstar_pants_unique',sourceClothingType=0,sourceEnchantmentId='levitate_peakstar_en'},
            {recordId='tailored_trousers',sourceClothingType=0,sourceEnchantmentId='tailored_trousers_en'},
            {recordId='maras_skirt',sourceClothingType=7,sourceEnchantmentId='health_en'},
            {recordId='sarandas_shoes_2',sourceClothingType=1,sourceEnchantmentId='light_en'},
            {recordId='mazed_band_end',sourceClothingType=8,sourceEnchantmentId='mazedband',sourceFile='Tribunal.esm'},
        }},
        -- Explicit ordinary Morrowind sources; TEST / NOT FINAL. Native Drain
        -- is replaced in these records, never aliased to Damage globally.
        standardMelee={durationSeconds=1,profiles={
            {recordId='daunting mace',enchantmentId='requiem_std_daunting_mace_en',
                sourceEnchantmentId='weariness_en',sourceEffectIds={20},
                charge=400,cost=4,teaches='damage_stamina',disenchantable=true,
                reason='reviewed-standard-weapon',
                effects={{id='damagefatigue',duration=1,magnitude=10}}},
            {recordId='spirit-eater',enchantmentId='requiem_std_spirit_eater_en',
                sourceEnchantmentId='gash spirit [ranged]_en',sourceEffectIds={19},
                charge=400,cost=4,teaches='damage_magicka',disenchantable=true,
                reason='reviewed-standard-weapon',
                effects={{id='damagemagicka',duration=1,magnitude=10}}},
            {recordId="mephala's teacher",enchantmentId='requiem_std_mephala_s_teacher_en',
                sourceEnchantmentId="mephala's teacher_en",sourceEffectIds={16,20},
                charge=800,cost=8,teaches={'frost_damage','damage_stamina'},disenchantable=true,
                reason='reviewed-standard-weapon',
                effects={{id='frostdamage',duration=1,magnitude=10},
                    {id='damagefatigue',duration=1,magnitude=10}}},
            standardStrikeProfile("battle axe of wounds","wound_en",18,"firedamage","fire_damage","dire"),
            standardStrikeProfile("cruel viperblade","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("cruel vipersword","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("dire viperblade","dire viper_en",27,"damagefatigue","damage_stamina","dire"),
            standardStrikeProfile("dire vipersword","dire viper_en",27,"damagefatigue","damage_stamina","dire"),
            standardStrikeProfile("dwemer jinksword","paralysis_en",45,"damagefatigue","damage_stamina","wild"),
            standardStrikeProfile("gavel of the ordinator","wound_en",18,"firedamage","fire_damage","dire"),
            standardStrikeProfile("glass jinkblade","paralysis_en",45,"damagefatigue","damage_stamina","wild"),
            standardStrikeProfile("glass poisonsword","dire viper_en",27,"damagefatigue","damage_stamina","dire"),
            standardStrikeProfile("iron viperskewer","viper_en",27,"damagefatigue","damage_stamina","weak"),
            standardStrikeProfile("iron viperslayer","viper_en",27,"damagefatigue","damage_stamina","weak"),
            standardStrikeProfile("iron vipersword","viper_en",27,"damagefatigue","damage_stamina","weak"),
            standardStrikeProfile("last wish","sting_en",27,"damagefatigue","damage_stamina","strong"),
            standardStrikeProfile("silver viperaxe","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("silver viperblade","dire viper_en",27,"damagefatigue","damage_stamina","dire"),
            standardStrikeProfile("silver viperskewer","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("silver viperslayer","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("silver vipersword","dire viper_en",27,"damagefatigue","damage_stamina","dire"),
            standardStrikeProfile("spear_of_light","light_ens",41,"requiem_turn_undead_weapon","turn_undead","wild"),
            standardStrikeProfile("spiderbite","sting_en",27,"damagefatigue","damage_stamina","strong"),
            standardStrikeProfile("steel jinkblade","paralysis_en",45,"damagefatigue","damage_stamina","wild"),
            standardStrikeProfile("steel jinksword","paralysis_en",45,"damagefatigue","damage_stamina","wild"),
            standardStrikeProfile("steel viperaxe","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel viperblade","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel vipercleaver","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel vipermace","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel vipermauler","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel viperscythe","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel viperskewer","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel viperslayer","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("steel vipersword","cruel viper_en",27,"damagefatigue","damage_stamina","cruel"),
            standardStrikeProfile("sword of white woe","wound_en",18,"firedamage","fire_damage","dire"),
            standardStrikeProfile("warhammer of wounds","wound_en",18,"firedamage","fire_damage","dire"),
            standardStrikeProfile("wild viperblade","wild viper_en",27,"damagefatigue","damage_stamina","wild"),
            standardStrikeProfile("wild vipersword","wild viper_en",27,"damagefatigue","damage_stamina","wild"),
            {recordId='steel blade of heaven',enchantmentId='requiem_std_steel_blade_of_heaven_en',
                sourceEnchantmentId='blade of heaven',sourceEffectIds={10},sourceEffectRanges={0},
                sourceCastType='on_use',tier='wild',charge=800,cost=8,teaches='turn_undead',
                disenchantable=true,reason='reviewed-standard-weapon',
                effects={{id='requiem_turn_undead_weapon',duration=1,magnitude=20}}},
            {recordId="saint's black sword",enchantmentId='requiem_std_saint_s_black_sword_en',
                sourceEnchantmentId="saint's black sword_en",sourceEffectIds={77,75},sourceEffectRanges={0,0},
                sourceCastType='on_use',tier='wild',charge=800,cost=8,teaches='turn_undead',
                disenchantable=true,reason='reviewed-standard-weapon',
                effects={{id='requiem_turn_undead_weapon',duration=1,magnitude=20}}},
            standardStrikeProfile('iron viperaxe','viper_enu',27,'damagefatigue','damage_stamina','weak','on_use'),
            standardStrikeProfile('iron viperblade','viper_enu',27,'damagefatigue','damage_stamina','weak','on_use'),
            standardStrikeProfile('iron vipercleaver','viper_enu',27,'damagefatigue','damage_stamina','weak','on_use'),
            standardStrikeProfile('iron vipermauler','viper_enu',27,'damagefatigue','damage_stamina','weak','on_use'),
            standardStrikeProfile('steel poisonsword','poisonbloom_en',27,'damagefatigue','damage_stamina','cruel','on_use'),
            standardStrikeProfile('war axe of wounds','wound_enu',18,'firedamage','fire_damage','dire','on_use'),
            standardStrikeProfile('glass netch dagger','netch Venom_en',23,'firedamage','fire_damage','dire'),
            standardStrikeProfile('imperial netch blade','netch Venom_en',23,'firedamage','fire_damage','dire'),
            standardStrikeProfile('iron spider dagger','spider venom_en',23,'firedamage','fire_damage','cruel'),
            standardStrikeProfile('steel spider blade','spider venom_en',23,'firedamage','fire_damage','cruel'),
            {recordId='steel jinkblade of the aegis',enchantmentId='requiem_std_steel_jinkblade_of_the_aegis_en',
                sourceEnchantmentId='steel jinkblade of the aegis_en',sourceEffectIds={45,117},sourceEffectRanges={1,0},
                sourceCastType='on_strike',tier='wild',charge=800,cost=8,teaches='damage_stamina',
                disenchantable=true,reason='reviewed-standard-weapon',
                effects={{id='damagefatigue',duration=1,magnitude=20}}},
            {recordId='merisan club',enchantmentId='requiem_std_merisan_club_en',
                sourceEnchantmentId='rest of st. merris_en',sourceEffectIds={77},sourceEffectRanges={0},
                sourceCastType='on_use',tier='cruel',charge=400,cost=4,teaches='damage_stamina',
                disenchantable=true,reason='reviewed-standard-weapon',
                effects={{id='damagefatigue',duration=1,magnitude=10}}},
        }},
        -- Native equipped lifetime; the common pure Attack Speed reader owns
        -- the percentage. Learning uses the ordinary creation budget, not10.
        constantMelee={attackSpeedPercent=meleeAttackSpeedPercent,profiles={
            standardSpeedProfile('steel broadsword of hewing','dynamic hewing_en',5),
            standardSpeedProfile('steel claymore of hewing','dynamic hewing_en',5),
            standardSpeedProfile('steel dagger of swiftblade','dynamic swiftblade_en',22),
            standardSpeedProfile('steel spear of impaling thrust','dynamic impaling thrust_en',7),
            standardSpeedProfile('steel war axe of deep biting','dynamic deep biting_en',6),
            standardSpeedProfile('steel warhammer of smiting','dynamic smiting_en',4),
        }},
        -- Exact Morrowind.esm source review only:105 ordinary +6 protected.
        -- Never enroll ranged/ammunition, mixed effects or foreign records by
        -- a runtime name/effect guess. Private ENCH links isolate shared rings.
        elementalMelee={durationSeconds=1,testGrantCount=1,tiers=elementalMeleeTiers,profiles={
            elementalMeleeProfile("banhammer_unique","flame_en","firedamage","banhammer","special-unique"),
            elementalMeleeProfile("claymore_iceblade_unique","monarch's dirge","frostdamage","iceblade","artifact"),
            elementalMeleeProfile("cloudcleaver_unique","shocking touch_en","shockdamage","cloudcleaver","quest-item"),
            elementalMeleeProfile("cruel flameblade","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("cruel flamesword","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("cruel shardblade","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("cruel shardsword","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("cruel sparkblade","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("cruel sparksword","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("dagger_fang_unique","haynekhtnamet's wrath","shockdamage","fang","artifact"),
            elementalMeleeProfile("dire flameblade","dire flame_en","firedamage","dire"),
            elementalMeleeProfile("dire flamesword","dire flame_en","firedamage","dire"),
            elementalMeleeProfile("dire shardblade","dire shard_en","frostdamage","dire"),
            elementalMeleeProfile("dire shardsword","dire shard_en","frostdamage","dire"),
            elementalMeleeProfile("dire sparkblade","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("dire sparksword","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("dwarven war axe_redas","redasaxe_en","shockdamage","redas","quest-item"),
            elementalMeleeProfile("firebite club","fire bite_en","firedamage","weak"),
            elementalMeleeProfile("firebite dagger","fire bite_en","firedamage","weak"),
            elementalMeleeProfile("firebite sword","fire bite_en","firedamage","weak"),
            elementalMeleeProfile("firebite war axe","fire bite_en","firedamage","weak"),
            elementalMeleeProfile("fireblade","burning touch_en","firedamage","strong"),
            elementalMeleeProfile("glass firesword","dire flame_en","firedamage","dire"),
            elementalMeleeProfile("glass frostsword","dire shard_en","frostdamage","dire"),
            elementalMeleeProfile("glass stormblade","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("glass stormsword","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("icebreaker","freezing touch_en","frostdamage","strong"),
            elementalMeleeProfile("icicle","freezing touch_en","frostdamage","strong"),
            elementalMeleeProfile("iron flameblade","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flamecleaver","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flamemace","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flamemauler","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flameskewer","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flameslayer","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron flamesword","flame_enu","firedamage","weak"),
            elementalMeleeProfile("iron shardaxe","shard_en","frostdamage","weak"),
            elementalMeleeProfile("iron shardblade","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron shardcleaver","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron shardmace","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron shardmauler","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron shardskewer","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron shardslayer","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron shardsword","shard_enu","frostdamage","weak"),
            elementalMeleeProfile("iron sparkaxe","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkblade","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkcleaver","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkmace","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkmauler","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkskewer","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparkslayer","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("iron sparksword","spark_enu","shockdamage","weak"),
            elementalMeleeProfile("last rites","burning touch_en","firedamage","strong"),
            elementalMeleeProfile("shockbite battle axe","sparkbolt_en","shockdamage","weak"),
            elementalMeleeProfile("shockbite halberd","sparkbolt_en","shockdamage","weak"),
            elementalMeleeProfile("shockbite mace","sparkbolt_en","shockdamage","weak"),
            elementalMeleeProfile("shockbite war axe","sparkbolt_en","shockdamage","weak"),
            elementalMeleeProfile("shockbite warhammer","sparkbolt_en","shockdamage","weak"),
            elementalMeleeProfile("silver flameaxe","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("silver flameblade","dire flame_en","firedamage","dire"),
            elementalMeleeProfile("silver flameskewer","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("silver flameslayer","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("silver flamesword","dire flame_en","firedamage","dire"),
            elementalMeleeProfile("silver shardaxe","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("silver shardblade","dire shard_en","frostdamage","dire"),
            elementalMeleeProfile("silver shardskewer","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("silver shardslayer","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("silver shardsword","dire shard_en","frostdamage","dire"),
            elementalMeleeProfile("silver sparkaxe","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("silver sparkblade","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("silver sparkskewer","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("silver sparkslayer","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("silver sparksword","dire spark_en","shockdamage","dire"),
            elementalMeleeProfile("snowy crown","freezing touch_en","frostdamage","strong"),
            elementalMeleeProfile("steel firesword","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flameaxe","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flameblade","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flamecleaver","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flamemace","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flamemauler","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flamescythe","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flameskewer","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flameslayer","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel flamesword","cruel flame_en","firedamage","cruel"),
            elementalMeleeProfile("steel frostsword","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardaxe","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardblade","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardcleaver","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardmace","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardmauler","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardscythe","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardskewer","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardslayer","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel shardsword","cruel shard_en","frostdamage","cruel"),
            elementalMeleeProfile("steel sparkaxe","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkblade","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkcleaver","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkmace","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkmauler","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkscythe","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkskewer","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparkslayer","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel sparksword","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("steel stormsword","cruel spark_en","shockdamage","cruel"),
            elementalMeleeProfile("stormblade","shocking touch_en","shockdamage","strong"),
            elementalMeleeProfile("stormkiss","lightning bolt_en","shockdamage","stormkiss","special-unique"),
            elementalMeleeProfile("wild flameblade","wild flame_en","firedamage","wild"),
            elementalMeleeProfile("wild flamesword","wild flame_en","firedamage","wild"),
            elementalMeleeProfile("wild shardblade","wild shard_en","frostdamage","wild"),
            elementalMeleeProfile("wild shardsword","wild shard_en","frostdamage","wild"),
            elementalMeleeProfile("wild sparkblade","wild spark_en","shockdamage","wild"),
            elementalMeleeProfile("wild sparksword","wild spark_en","shockdamage","wild"),
        }},
        -- Explicitly reviewed contact powers; item damage does not scale with
        -- the wielder's Destruction skill, spell perks or casting modes.
        remainingMeleeOnStrike = require('scripts.Requiem.melee_on_strike_sources'),
        reviewedUniqueMelee = reviewedUniqueMelee,
        projectileEnchantments = require('scripts.Requiem.projectile_enchantments'),
        weaponOnStrike = {
            scourge={recordId='daedric_scourge_unique',enchantmentId='requiem_scourge_en',
                effectId='requiem_scourge_selector',hitSpellId='requiem_scourge_hit',
                nameKey='ScourgeEffectName',descriptionKey='ScourgeEnchantDescription',
                damage=100,charge=1500,cost=10,activationCost=100,hybridActivation=true,
                daedraOnly=true,damageType='magic',effect='damagehealth',markerTemplate='dispel',
                resistance='resistmagicka',weakness='weaknesstomagicka',
                ignoreMagicResistance=true,ignoreSpellAbsorption=true,hitscan=true,impactScale=1,
                testGrantCount=1},
            goldbrand={recordId='katana_goldbrand_unique',enchantmentId='requiem_goldbrand_en',
                effectId='requiem_goldbrand_fire',hitSpellId='requiem_goldbrand_hit',
                nameKey='GoldbrandEffectName',descriptionKey='GoldbrandEnchantDescription',
                damage=30,charge=1000,cost=10,testGrantCount=1,
                element='fire',damageType='fire',effect='firedamage',
                resistance='resistfire',weakness='weaknesstofire',impactScale=1},
            eltonbrand={recordId='katana_bluebrand_unique',enchantmentId='requiem_eltonbrand_en',
                effectId='requiem_eltonbrand_fire',hitSpellId='requiem_eltonbrand_hit',
                nameKey='EltonbrandEffectName',descriptionKey='GoldbrandEnchantDescription',
                damage=45,charge=1000,cost=10,testGrantCount=1,
                element='fire',damageType='fire',effect='firedamage',
                resistance='resistfire',weakness='weaknesstofire',impactScale=1},
            razor={recordId="mehrunes'_razor_unique",enchantmentId='requiem_mehrunes_razor_en',
                effectId='requiem_mehrunes_razor_selector',hitSpellId='requiem_mehrunes_razor_hit',
                nameKey='MehrunesRazorEffectName',descriptionKey='MehrunesRazorEnchantDescription',
                damage=500,procChancePercent=10,charge=1000,cost=10,testGrantCount=1,
                damageType='magic',effect='damagehealth',markerTemplate='dispel',
                resistance='resistmagicka',weakness='weaknesstomagicka',
                ignoreMagicResistance=true,ignoreSpellAbsorption=true,hitscan=true,impactScale=1},
            -- Native on-strike delivery preserves Soultrap before a lethal
            -- physical hit. Charge/absorb behavior follows the engine route.
            molagBal={recordId='mace of molag bal_unique',enchantmentId='requiem_molag_bal_en',
                nativeStrike=true,nameKey='MolagBalEffectName',descriptionKey='MolagBalEnchantDescription',
                soulTrapDurationSeconds=3,absorbMagicka=25,absorbFatigue=25,absorbDurationSeconds=1,
                charge=1500,cost=15,testGrantCount=1},
        },
        bowOnStrike = {
            enabled=true,
            minimumCost=1,
            maximumCostReduction=0.95, -- Existing Enchanting perk clamp.
            -- TEST: paid Sunburst on an eligible arrow impact, anywhere/any time.
            auriel={recordId='ebony_bow_auriel',enchantmentId='requiem_auriel_sun_en',
                effectId='requiem_auriel_sun_selector',spellId='requiem_rest_sunburst',
                damage=50,radiusFeet=10,charge=1500,cost=25,testGrantCount=1},
            -- TEST: refreshing, non-stacking physical slow; no added damage.
            bonebiter={recordId='bonebiter_bow_unique',enchantmentId='requiem_bonebiter_en',
                movementSlowPercent=20,attackSlowPercent=15,duration=5,
                charge=300,cost=6,testGrantCount=1},
            -- Provisional developer fixture; ordinary bows use their own ENCH.
            test={enabled=true,templateId='steel longbow',count=1,
                ammoId='iron arrow',ammoCount=100,
                damage=15,duration=1,charge=300,cost=10},
        },
        -- Staff creation gates are independent. Numbers are provisional balance.
        staffs = {
            ranks = {
                novice={minimumCapacity=20,minimumSoulPower=15},
                apprentice={minimumCapacity=40,minimumSoulPower=30},
                adept={minimumCapacity=80,minimumSoulPower=90},
                expert={minimumCapacity=160,minimumSoulPower=150},
                master={minimumCapacity=240,minimumSoulPower=300},
            },
            -- Smithing bases plus explicitly approved found-only exceptions.
            bases = {
                ['wooden staff']={material='basic',capacity=equipmentEnchantmentCapacity.materials.wood,requiresSmithingRecipe=false},
                ['steel staff']={material='steel',capacity=equipmentEnchantmentCapacity.materials.steel},
                ['silver staff']={material='silver',capacity=equipmentEnchantmentCapacity.materials.silver},
                ['dreugh staff']={material='dreugh',capacity=equipmentEnchantmentCapacity.materials.dreugh},
                ['glass staff']={material='glass',capacity=equipmentEnchantmentCapacity.materials.glass},
                ['ebony staff']={material='ebony',capacity=equipmentEnchantmentCapacity.materials.ebony},
                ['t_nor_stalhrimstaff_01']={material='stalhrim',capacity=equipmentEnchantmentCapacity.materials.stalhrim},
                ['daedric staff']={material='daedric',capacity=equipmentEnchantmentCapacity.materials.daedric},
            },
            -- Optional per-form overrides, keyed by spellId. Each entry may
            -- set minimumCapacity and/or minimumSoulPower independently of rank.
            effectRequirements={},
            chargeFromSoulMultiplier=10,
            rechargeSoulPowerMultiplier=10,
        },
        enabled = true,
        debugLogging = true,
        -- v0.96z81j: temporary first-pass power conversion. UI/transactions are
        -- final enough to test; these values are deliberately centralized so the
        -- enchantment balance can be replaced later without touching interface code.
        -- Approved recipient matrix. Found-source exceptions below never widen
        -- player/NPC commissioning: generic creation checks only byEffect.
        -- A robe covers body+legs; clothingOnly excludes every actual ARMO.
        apparelSlots = {
            slots = {
                {key='head',nameKey='EnchantingCompatHead'},
                {key='body',nameKey='EnchantingCompatBody',clothingNameKey='EnchantingCompatRobes'},
                {key='hands',nameKey='EnchantingCompatHands',clothingNameKey='EnchantingCompatClothGloves'},
                {key='legs',nameKey='EnchantingCompatLegs'},
                {key='feet',nameKey='EnchantingCompatFootwear',clothingNameKey='EnchantingCompatShoes'},
                {key='belt',nameKey='EnchantingCompatBelt'},
                {key='shield',nameKey='EnchantingCompatShield'},
                {key='ring',nameKey='EnchantingCompatRings'},
                {key='amulet',nameKey='EnchantingCompatAmulets'},
            },
            clothingOnly = {unarmored_armor=true},
            byEffect = {
                fortify_health={'body','legs','belt','shield','ring','amulet'},
                fortify_magicka={'head','body','hands','ring','amulet'},
                fortify_stamina={'body','legs','feet','belt','shield','ring','amulet'},
                health_regeneration={'body','belt','ring','amulet'},
                magicka_regeneration={'head','body','ring','amulet'},
                fatigue_regeneration={'body','legs','feet','belt','ring','amulet'},
                carry_weight={'hands','legs','feet','belt','ring','amulet'},
                all_melee_damage={'hands','belt','ring','amulet'},
                melee_damage={'hands','belt','ring','amulet'},
                axe_damage={'hands','belt','ring','amulet'},
                blunt_damage={'hands','belt','ring','amulet'},
                long_blade_damage={'hands','belt','ring','amulet'},
                short_blade_damage={'hands','belt','ring','amulet'},
                spear_damage={'hands','belt','ring','amulet'},
                ranged_damage={'head','hands','ring','amulet'},
                hand_to_hand_damage={'hands','belt','ring','amulet'},
                bow_draw_speed={'hands','ring','amulet'},
                short_blade_attack_speed={'hands','ring','amulet'},
                attack_speed={'hands','ring','amulet'},
                one_handed_armor_penetration={'hands','belt','ring','amulet'},
                two_handed_armor_penetration={'hands','belt','ring','amulet'},
                stamina_cost_reduction={'hands','legs','belt','ring','amulet'},
                shield={'body','hands','legs','belt','shield','ring','amulet'},
                block={'hands','belt','shield','ring','amulet'},
                impact_resistance={'body','legs','feet','belt','shield','ring','amulet'},
                light_armor_per_piece={'body','hands','belt','ring','amulet'},
                medium_armor_per_piece={'body','hands','belt','ring','amulet'},
                heavy_armor_per_piece={'body','hands','belt','ring','amulet'},
                unarmored_armor={'body','hands','feet','belt','ring','amulet'},
                resistfire={'body','feet','shield','ring','amulet'},
                resistfrost={'body','feet','shield','ring','amulet'},
                resistshock={'body','feet','shield','ring','amulet'},
                resistmagicka={'body','shield','ring','amulet'},
                resistpoison={'body','legs','belt','shield','ring','amulet'},
                resistcommondisease={'body','legs','belt','shield','ring','amulet'},
                resistblightdisease={'body','legs','belt','shield','ring','amulet'},
                movement_speed={'feet','belt','ring','amulet'},
                jump_height={'feet','ring','amulet'},
                fall_damage_reduction={'feet','ring','amulet'},
                muffle={'feet'},
                visual_detection_reduction={'hands','feet','ring','amulet'},
                pickpocket_expertise={'hands','ring','amulet'},
                lockpicking_precision={'head','hands','belt','ring','amulet'},
                spell_absorption={'body','shield','ring','amulet'},
                fire_spell_damage={'head','body','hands','ring','amulet'},
                spell_cost_reduction={'head','body','ring','amulet'},
                spell_cost_reduction_alteration={'head','body','ring','amulet'},
                spell_cost_reduction_conjuration={'head','body','ring','amulet'},
                spell_cost_reduction_destruction={'head','body','ring','amulet'},
                spell_cost_reduction_illusion={'head','body','ring','amulet'},
                spell_cost_reduction_mysticism={'head','body','ring','amulet'},
                spell_cost_reduction_restoration={'head','body','ring','amulet'},
                summon_duration={'head','body','belt','ring','amulet'},
                undead_summon_duration={'head','body','belt','ring','amulet'},
                daedra_summon_duration={'head','body','belt','ring','amulet'},
                weapon_charge_cost_reduction={'head','hands','ring','amulet'},
                item_bound_armor={'head'},
                item_almsivi={'ring','amulet'},
                item_divine={'ring','amulet'},
                item_mark={'ring','amulet'},
                item_recall={'ring','amulet'},
                item_waterwalking={'feet','ring','amulet'},
                item_levitation={'feet','ring','amulet'},
                item_open_novice={'ring','amulet'},
                item_open_apprentice={'ring','amulet'},
                item_detect_enchantment={'ring','amulet'},
                item_telekinesis={'ring','amulet'},
                item_restore_health={'ring','amulet'},
                item_cure_common={'ring','amulet'},
                item_cure_blight={'ring','amulet'},
            },
            -- Audited reviewed designs retain their existing source/learning
            -- classifications. Protected does not automatically mean unique.
            authoredExceptions = {
                ['belt of iron will']={resistmagicka=true},
                ['belt of wisdom']={fortify_magicka=true},
                ['sanguinebeltsureflight']={ranged_damage=true},
                ['aryongloveleft']={spell_cost_reduction_conjuration=true},
                ['aryongloveright']={summon_duration=true},
                ['bitter_hand']={resistmagicka=true},
                ['black_blindfold_glove']={spell_cost_reduction_illusion=true},
                ['hortatorbelt']={fortify_magicka=true},
                ['artifact_belt_of_heartfire']={resistfire=true},
                ['belt of heartfire']={resistfire=true},
                ['extravagant_belt_hf']={resistfire=true},
                ['peakstar_belt_unique']={resistmagicka=true},
                ['belt of the armor of god']={resistmagicka=true},
                ['wraithguard']={resistmagicka=true,resistblightdisease=true,
                    resistfire=true,resistfrost=true,resistshock=true,resistpoison=true},
                ['wraithguard_jury_rig']={resistmagicka=true,resistblightdisease=true,
                    resistfire=true,resistfrost=true,resistshock=true,resistpoison=true},
                ['icecap_unique']={resistfrost=true},
                ['imperial_helm_frald_uniq']={resistmagicka=true},
                ['helm_bearclaw_unique']={fortify_health=true,fortify_stamina=true},
                ['helm_bearclaw_unique_x']={fortify_health=true,fortify_stamina=true},
                ['silver_helm_uvenim']={fortify_health=true},
                ['bm bear helmet_ber']={hand_to_hand_damage=true,all_melee_damage=true},
                ['bm wolf helmet_heartfang']={visual_detection_reduction=true},
                ['daedric_cuirass_htab']={carry_weight=true},
            },
        },
        creation = {
            budgetPerPowerPoint = 10.0,
            ordinarySoulReference = {id='golden saint',power=400}, -- balance reference, never a gameplay clamp
            weaponDurationSeconds = 1,
            weaponChargeFromSoulMultiplier = 1.0,
            weaponChargeCostPerPowerPoint = 1.0,
            rechargeSoulPowerMultiplier = 1.0,
            -- v0.96z81m: Master Enchanter may place two effects. Each effect
            -- uses this fraction of its normal single-effect magnitude/duration.
            dualEffectPowerMultiplier = 0.60,
            -- 2026-10-26 TEST / NOT FINAL: linear effect units, without an
            -- effect ceiling. Ratios reproduce the ordinary reference strength
            -- on the best eligible base with Golden Saint400. Special stronger
            -- souls/bases retain the same formula, pending separate balancing.
            -- Master dual scaling follows the rounded single effect. Charge
            -- and service prices still use the existing raw power budget.
            weaponMagnitudeScales = {
                fire_damage={perPower=35/40,minimum=1},
                frost_damage={perPower=35/40,minimum=1},
                shock_damage={perPower=35/40,minimum=1},
                damage_magicka={perPower=40/40,minimum=1},
                damage_stamina={perPower=40/40,minimum=1},
                absorb_magicka={perPower=20/40,minimum=1},
                absorb_stamina={perPower=25/40,minimum=1},
                attack_speed={perPower=15/40,minimum=1},
                soul_trap={perPower=30/40,minimum=1},
                turn_undead={perPower=25/40,minimum=1},
                banish_daedra={perPower=20/40,minimum=1},
            },
            passiveMagnitudeScales = {
                attack_speed={perPower=8/40,minimum=1},
                all_melee_damage={perPower=12/40,minimum=1},
                axe_damage={perPower=20/40,minimum=1},
                block={perPower=10/40,minimum=1},
                blunt_damage={perPower=20/40,minimum=1},
                bow_draw_speed={perPower=15/40,minimum=1},
                carry_weight={perPower=50/40,minimum=1},
                daedra_summon_duration={perPower=40/40,minimum=1},
                fall_damage_reduction={perPower=50/40,minimum=1},
                fatigue_regeneration={perPower=50/40,minimum=1},
                fire_spell_damage={perPower=15/40,minimum=1},
                fortify_health={perPower=60/40,minimum=1},
                fortify_magicka={perPower=80/40,minimum=1},
                fortify_stamina={perPower=60/40,minimum=1},
                hand_to_hand_damage={perPower=6/40,minimum=1},
                health_regeneration={perPower=75/40,minimum=1},
                heavy_armor_per_piece={perPower=2/40,minimum=1},
                impact_resistance={perPower=30/40,minimum=1},
                jump_height={perPower=35/40,minimum=1},
                light_armor_per_piece={perPower=2/40,minimum=1},
                lockpicking_precision={perPower=15/40,minimum=1},
                long_blade_damage={perPower=20/40,minimum=1},
                magicka_regeneration={perPower=50/40,minimum=1},
                medium_armor_per_piece={perPower=2/40,minimum=1},
                melee_damage={perPower=15/40,minimum=1},
                movement_speed={perPower=10/40,minimum=1},
                muffle={perPower=75/40,minimum=1},
                one_handed_armor_penetration={perPower=10/40,minimum=1},
                pickpocket_expertise={perPower=10/40,minimum=1},
                ranged_damage={perPower=12/40,minimum=1},
                resistblightdisease={perPower=50/40,minimum=1},
                resistcommondisease={perPower=50/40,minimum=1},
                resistfire={perPower=30/40,minimum=1},
                resistfrost={perPower=30/40,minimum=1},
                resistmagicka={perPower=20/40,minimum=1},
                resistpoison={perPower=30/40,minimum=1},
                resistshock={perPower=30/40,minimum=1},
                shield={perPower=20/40,minimum=1},
                short_blade_attack_speed={perPower=12/40,minimum=1},
                short_blade_damage={perPower=20/40,minimum=1},
                spear_damage={perPower=20/40,minimum=1},
                spell_absorption={perPower=10/40,minimum=1},
                spell_cost_reduction={perPower=5/40,minimum=1},
                spell_cost_reduction_alteration={perPower=15/40,minimum=1},
                spell_cost_reduction_conjuration={perPower=15/40,minimum=1},
                spell_cost_reduction_destruction={perPower=15/40,minimum=1},
                spell_cost_reduction_illusion={perPower=15/40,minimum=1},
                spell_cost_reduction_mysticism={perPower=15/40,minimum=1},
                spell_cost_reduction_restoration={perPower=15/40,minimum=1},
                stamina_cost_reduction={perPower=15/40,minimum=1},
                summon_duration={perPower=25/40,minimum=1},
                two_handed_armor_penetration={perPower=10/40,minimum=1},
                unarmored_armor={perPower=15/34,minimum=1},
                undead_summon_duration={perPower=40/40,minimum=1},
                -- Calibrated at the ordinary reference; this is not a cap.
                -- Lesser-capacity jewelry remains proportionally weaker.
                visual_detection_reduction={perPower=15/40,minimum=1},
                weapon_charge_cost_reduction={perPower=15/40,minimum=1},
            },
        },
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            grantItems = true,
            grantBlankItems = true,
            grantFilledSoulGems = true,
            grantKnowledge = true,
            setEnchantSkill = 100,
            ensurePerkPoints = 4,
            openUi = false,
            openDelaySeconds = 1.8,
        },
    },

    -- Requiem owns the registry, learned perks, currency, transactions and UI.
    -- These are developer-facing values, independent of external perk mods.
    -- v0.85 completes the One-Handed and Two-Handed weapon-combat trees.
    perks = {
        enabled = true,
        debugLogging = true,
        freeTestPerks = false,
        startingPerkPoints = 5,
        -- Dedicated configurable action remains available alongside the optional
        -- navigation menu's explicit Up/Perks choice. No Inventory/Stats auto-open.
        perkMenuHotkey = {
            enabled = true,
            debugLogging = true,
        },

        -- Owned constellation window: same dedicated perk action; all trees,
        -- permanent checked purchases use RequiemPerks.
        constellationPreview = { enabled = true },

        -- v0.68 first real One-Handed / Two-Handed perk roots.
        -- The historical config names above were temporary vertical-slice
        -- placeholders; keep their perk record IDs for save compatibility, but
        -- balance/effects now live under semantic names.
        oneHandedMastery = {
            minimumBaseSkill = 5,
            damageMultiplier = 1.20,
            weaponWeightFatigueMultiplier = 0.50,
            -- Requiem-style weapon training: the mastery perk unlocks a
            -- skill-scaled reduction for NORMAL attack Fatigue only.
            -- Skill 100 => 75% less normal-attack Fatigue (x0.25).
            normalAttackFatigueReductionPerSkillPoint = 0.0075,
            maximumNormalAttackFatigueReduction = 0.75,
        },
        -- Requiem's second mastery rank is another early investment rather than
        -- a later skill gate. It replaces Rank I's damage value instead of stacking.
        oneHandedMastery2 = {
            minimumBaseSkill = 5,
            damageMultiplier = 1.40,
            weaponWeightFatigueMultiplier = 0.50,
        },
        oneHandedPenetratingStrikes = {
            minimumBaseSkill = 20,
            powerAttackFatigueMultiplier = 0.50,
            armorPenetration = 5.0,
        },
        twoHandedMastery = {
            minimumBaseSkill = 5,
            damageMultiplier = 1.20,
            weaponWeightFatigueMultiplier = 0.50,
            -- Same skill-scaling rule as One-Handed Mastery.
            normalAttackFatigueReductionPerSkillPoint = 0.0075,
            maximumNormalAttackFatigueReduction = 0.75,
        },
        twoHandedMastery2 = {
            minimumBaseSkill = 5,
            damageMultiplier = 1.40,
            weaponWeightFatigueMultiplier = 0.50,
        },
        twoHandedBarbaricMight = {
            minimumBaseSkill = 20,
            powerAttackFatigueMultiplier = 0.50,
            armorPenetration = 5.0,
        },
        oneHandedPowerfulStrike = { minimumBaseSkill = 50, powerAttackDamageMultiplier = 1.20 },
        twoHandedDevastatingStrike = { minimumBaseSkill = 50, powerAttackDamageMultiplier = 1.20 },

        -- v0.85 complete melee-tree branches.
        oneHandedFlurry1 = { minimumBaseSkill = 25, attackSpeedBonus = 0.10 },
        oneHandedFlurry2 = { minimumBaseSkill = 50, attackSpeedBonus = 0.25 },
        -- Skyrim's Storm of Steel is dual-wield only. Morrowind has no dual
        -- wielding, so the offensive analogue is fighting with the off-hand free.
        oneHandedStormOfSteel = { minimumBaseSkill = 75, freeOffhandPowerAttackDamageMultiplier = 1.25 },
        oneHandedStunningCharge = { minimumBaseSkill = 100 },

        -- Charge is a sprint-Power permission and also reduces the remaining
        -- weapon-weight contribution by another 25%, matching Requiem's perk.
        oneHandedPowerfulCharge = { minimumBaseSkill = 50, weaponWeightPenaltyMultiplier = 0.75 },
        twoHandedDevastatingCharge = { minimumBaseSkill = 50, weaponWeightPenaltyMultiplier = 0.75 },

        twoHandedCleave = {
            minimumBaseSkill = 75,
            radius = 170.0,
            arcDegrees = 150.0,
            maximumSecondaryTargets = 3,
            eyeHeight = 45.0,
            debugLogging = true,
        },
        twoHandedDevastatingCleave = { minimumBaseSkill = 100 },
        twoHandedMightyStrike = { minimumBaseSkill = 100, damageMultiplier = 1.25, armorPenetration = 20.0 },

        -- v0.79: weapon specialization ranks I-III. Higher ranks are cumulative
        -- replacements for lower ranks, matching Requiem's rank progression. Staff has
        -- no dedicated focus. Spear remains Morrowind's pure armor-penetration branch.
        -- Dagger sneak amplification stays deferred until the Sneak overhaul.
        weaponFocusTier1 = {
            onehanded = {
                dagger = { minimumBaseSkill = 25, armorPenetration = 10.0 },
                sword = { minimumBaseSkill = 25, armorPenetration = 7.0, attackSpeedBonus = 0.08 },
                warAxe = { minimumBaseSkill = 25, armorPenetration = 10.0, damageMultiplier = 1.10 },
                mace = { minimumBaseSkill = 25, armorPenetration = 15.0, powerAttackDamageMultiplier = 1.05 },
            },
            twohanded = {
                greatsword = { minimumBaseSkill = 25, armorPenetration = 7.0, attackSpeedBonus = 0.08 },
                battleaxe = { minimumBaseSkill = 25, armorPenetration = 10.0, damageMultiplier = 1.10 },
                warhammer = { minimumBaseSkill = 25, armorPenetration = 15.0, powerAttackDamageMultiplier = 1.05 },
                spear = { minimumBaseSkill = 25, armorPenetration = 20.0 },
            },
        },
        weaponFocusTier2 = {
            onehanded = {
                dagger = { minimumBaseSkill = 50, armorPenetration = 20.0 },
                sword = { minimumBaseSkill = 50, armorPenetration = 14.0, attackSpeedBonus = 0.16 },
                warAxe = { minimumBaseSkill = 50, armorPenetration = 20.0, damageMultiplier = 1.20 },
                mace = { minimumBaseSkill = 50, armorPenetration = 30.0, powerAttackDamageMultiplier = 1.10 },
            },
            twohanded = {
                greatsword = { minimumBaseSkill = 50, armorPenetration = 14.0, attackSpeedBonus = 0.16 },
                battleaxe = { minimumBaseSkill = 50, armorPenetration = 20.0, damageMultiplier = 1.20 },
                warhammer = { minimumBaseSkill = 50, armorPenetration = 30.0, powerAttackDamageMultiplier = 1.10 },
                spear = { minimumBaseSkill = 50, armorPenetration = 40.0 },
            },
        },
        weaponFocusTier3 = {
            onehanded = {
                dagger = { minimumBaseSkill = 75, armorPenetration = 30.0 },
                sword = { minimumBaseSkill = 75, armorPenetration = 21.0, attackSpeedBonus = 0.24 },
                warAxe = { minimumBaseSkill = 75, armorPenetration = 30.0, damageMultiplier = 1.30 },
                mace = { minimumBaseSkill = 75, armorPenetration = 45.0, powerAttackDamageMultiplier = 1.15 },
            },
            twohanded = {
                greatsword = { minimumBaseSkill = 75, armorPenetration = 21.0, attackSpeedBonus = 0.24 },
                battleaxe = { minimumBaseSkill = 75, armorPenetration = 30.0, damageMultiplier = 1.30 },
                warhammer = { minimumBaseSkill = 75, armorPenetration = 45.0, powerAttackDamageMultiplier = 1.15 },
                spear = { minimumBaseSkill = 75, armorPenetration = 60.0 },
            },
        },
        -- v0.96z27: Marksmanship damage is perk-driven, not skill-scaled.
        -- Ranged Combat Training and Precise Aim each provide a fixed x1.20
        -- damage multiplier (x1.44 together). Marksman skill instead improves
        -- ranged Fatigue efficiency after the root perk: -0.4% per skill point,
        -- capped at -40% at skill 100. Arrow/bolt AP remains perk-gated for the
        -- player; NPC ranged balance is unchanged.
        marksman = {
            enabled = true,
            rangedCombatTraining = {
                minimumBaseSkill = 5,
                damageMultiplier = 1.20,
                fatigueReductionPerSkillPoint = 0.0040,
                maximumFatigueReduction = 0.40,
                ammoArmorPenetrationMultiplier = 1.00,
            },
            ranger = {
                minimumBaseSkill = 15,
            },
            eagleEye = {
                minimumBaseSkill = 25,
                zoomFovMultiplier = 0.50,
                -- Separate cost for maintaining Eagle Eye itself. This stacks
                -- with bow draw/hold Fatigue costs and is intentionally not
                -- reduced by Marksman skill or Light/Heavy construction.
                fatiguePerSecond = 2.0,
            },
            marksmanFocus = {
                minimumBaseSkill = 50,
                simulationTimeScaleMultiplier = 0.50,
            },
            preciseAim = {
                minimumBaseSkill = 20,
                damageMultiplier = 1.20,
            },
            staggeringThrow = {
                minimumBaseSkill = 20,
                -- TEST / NOT FINAL: ordinary thrown stagger only; existing
                -- resistance, threshold and shared control immunity still apply.
                staggerForceMultiplier = 3.0,
            },
            piercingShot = {
                minimumBaseSkill = 45,
                ammoArmorPenetrationMultiplier = 1.50,
            },
            penetratingShot = {
                minimumBaseSkill = 80,
                -- Requiem progression: +50% then another +50% of base ammo AP
                -- => x2 total, not x2.5.
                ammoArmorPenetrationMultiplier = 2.00,
            },
            quickShot = {
                minimumBaseSkill = 60,
                bowDrawSpeedMultiplier = 1.50,
            },
            rapidReload = {
                minimumBaseSkill = 60,
                crossbowReloadSpeedMultiplier = 1.50,
            },
            powerShot = {
                minimumBaseSkill = 75,
                -- Deterministic ranged impact boost; oversized targets use ordinary force.
                impactForceMultiplier = 2.0,
                maximumTargetBodySizeFactor = 2.0,
            },
            stunningPrecision = {
                minimumBaseSkill = 100,
                -- Requiem applies a short paralysis after a successful stagger.
                -- OpenMW has no exposed paralysis setter, so the victim enters the
                -- engine-owned knockout state for this duration and then receives
                -- back exactly the Fatigue injected by Requiem.
                stunDurationSeconds = 1.0,
            },

            -- Light/Heavy is a gameplay construction class, not Shortbow/Longbow.
            -- Canonical supported bows/crossbows carry explicit rangedClass metadata
            -- in equipment_set_manifest.lua (artifacts in equipment_database.lua).
            -- The material tables below are compatibility fallbacks only for unlisted
            -- vanilla/third-party records.
            rangedClass = {
                bowByMaterial = {
                    basic='light', wood='light', iron='heavy', steel='heavy', silver='light',
                    chitin='light', bonemold='light', dwemer='heavy', orcish='heavy',
                    adamantium='heavy', glass='light', ebony='heavy', daedric='heavy',
                    nordic='heavy', stalhrim='heavy', netch='light',
                },
                crossbowByMaterial = {
                    basic='light', wood='light', iron='heavy', steel='light', silver='light',
                    chitin='light', bonemold='heavy', dwemer='heavy', orcish='heavy',
                    adamantium='heavy', glass='light', ebony='heavy', daedric='heavy',
                    nordic='heavy', stalhrim='heavy', netch='light',
                },
                overrides = {},
                defaultBow = 'heavy',
                defaultCrossbow = 'heavy',
            },

            movement = {
                -- While actively drawing/firing, ranged weapons force walking.
                -- Ranger removes this restriction only for Light bows/crossbows.
                restrictWhileAttacking = true,
            },

            testBootstrap = {
                enabled = false, -- v0.96z49: ranged test harness retired for Security hidden-trap pass
                setMarksmanSkill = 100,
                grantPerkPoints = 16,
                -- v0.96z28: weapon list is derived from the canonical equipment
                -- manifest + explicit ranged artifacts. Keep only test ammo here.
                arrowId = 'steel arrow',
                boltId = 'steel bolt',
                ammoCount = 40,
                -- v0.96z41: grant every canonical supported arrow/bolt so the
                -- complete material ladder can be compared in one test session.
                grantAllCanonicalAmmo = true,
                -- Developer-only carry capacity headroom for the Marksman test arsenal.
                -- Applied directly by attribute_effects while this bootstrap is enabled;
                -- does not alter Strength or release balance.
                debugCarryWeightBonus = 5000.0,
            },
        },

        weaponFocusTestBootstrap = {
            enabled = false,
            setOneHandedSkill = 100,
            setTwoHandedSkill = 100,
            grantPerkPoints = 64,
            setArmorSkill = 100,
            setEvasionSkill = 100,
            setBlockSkill = 100,
            setMarksmanSkill = 100,
            setSmithingSkill = 100,
            grantMaxHealthTestSpell = true,
            maxHealthTestSpellId = 'requiem_test_max_health',
            -- v0.90b: direct developer-only carry bonus. The equipment/crafting
            -- audit bootstraps intentionally grant thousands of material units, so
            -- normal encumbrance must not disable movement/Guard during testing.
            -- Applied directly by attribute_effects while this bootstrap is enabled;
            -- this is NOT part of release balance.
            debugCarryWeightBonus = 50000.0,
            grantCarryWeightTestSpell = false,
            carryWeightTestSpellId = 'requiem_test_carry_weight',
            grantMaxFatigueTestSpell = true,
            maxFatigueTestSpellId = 'requiem_test_max_fatigue',
            autoEquipTestWeaponId = 'steel longsword',
            autoEquipTestShieldId = 'iron_shield',
            testItems = {
                'steel dagger',
                'steel longsword',
                'steel war axe',
                'steel mace',
                'steel claymore',
                'steel battle axe',
                'steel warhammer',
                'steel spear',
                -- v0.87 Impact Resistance comparison set. Not auto-equipped.
                'iron_cuirass',
                'iron boots',
                'iron_greaves',
                'iron_helmet',
                'iron_gauntlet_left',
                'iron_gauntlet_right',
                'iron_pauldron_left',
                'iron_pauldron_right',
                'iron_shield',
            },
        },
        -- v0.96z75a: focused bootstrap for perk-gated skill-scaling audit.
        -- Disable after the user confirms the pass.
        skillScalingTestBootstrap = {
            enabled = false,
            setOneHandedSkill = 100,
            setTwoHandedSkill = 100,
            setBlockSkill = 100,
            setArmorSkill = 100,
            setEvasionSkill = 100,
            setSpeechcraftSkill = 100,
            grantPerkPoints = 12,
            gold = 2000,
            testItems = {
                'steel longsword',
                'steel claymore',
                'iron_shield',
                -- Light set for Agility/Evasion Impact Resistance.
                'netch_leather_cuirass', 'netch_leather_boots', 'netch_leather_greaves', 'netch_leather_helm',
                'netch_leather_gauntlet_left', 'netch_leather_gauntlet_right', 'netch_leather_pauldron_left', 'netch_leather_pauldron_right',
                -- Medium set for Conditioning/Armor Impact Resistance.
                'bonemold_cuirass', 'bonemold_boots', 'bonemold_greaves', 'bonemold_helm',
                'bonemold_gauntlet_left', 'bonemold_gauntlet_right', 'bonemold_pauldron_left', 'bonemold_pauldron_right',
                -- Heavy set.
                'iron_cuirass', 'iron boots', 'iron_greaves', 'iron_helmet',
                'iron_gauntlet_left', 'iron_gauntlet_right', 'iron_pauldron_left', 'iron_pauldron_right',
            },
        },

        block = {
            enabled = true,
            improvedBlocking = {
                minimumBaseSkill = 5,
                absorptionMultiplier = 1.25,
                -- Once Improved Blocking is learned, Block skill itself starts
                -- improving Guard absorption: +0.3% per skill point, max +30%.
                skillAbsorptionBonusPerPoint = 0.003,
                maximumSkillAbsorptionBonus = 0.30,
            },
            strongGrip = { minimumBaseSkill = 20, shieldAbsorptionMultiplier = 1.40, shieldEffectiveWeightMultiplier = 0.25 },
            masterfulParry = { minimumBaseSkill = 25, absorption = 1.00, fatigueCostMultiplier = 0.55, attackerFatiguePerIncomingRaw = 0.25 },
            experiencedBlocking = { minimumBaseSkill = 40, absorptionMultiplier = 1.50, guardFatigueMultiplier = 0.75, fatigueRefundFraction = 0.25 },
            elementalProtection = { minimumBaseSkill = 50, lessElementalDamage = 0.50, whileShieldGuarded = true },
            defensiveStance = { minimumBaseSkill = 75 },
            unstoppableCharge = {
                shieldChargeMassMultiplier = 1.25, -- TEST / NOT FINAL; (body + raw armor + shield)
                minimumBaseSkill = 100,
                enabled = true,
                minimumMomentumSeconds = 0.35,
                minimumForwardInput = 0.60,
                maximumSideInput = 0.85,
                contactDistance = 96.0,
                frontArcDegrees = 70.0,
                impactFatigueCost = 15.0,
                targetFatigueDamage = 12.0,
                targetCooldownSeconds = 1.0,
                postImpactLockoutSeconds = 0.30,
                debugLogging = true,
            },
        },

        -- v0.96z81hp5: first Alteration slice. Mastery perks follow the same
        -- rank-cost philosophy as Conjuration. Improved Mage Armor is the
        -- deliberate exception to the v0.63e "raw skill does nothing" rule:
        -- the perk explicitly turns Alteration skill into Mage Armor AR.
        destruction = {
            enabled=true,masteryCostMultiplier=.45,
            novice={minimumBaseSkill=0},apprentice={minimumBaseSkill=25},
            adept={minimumBaseSkill=50},expert={minimumBaseSkill=75},master={minimumBaseSkill=100},
            empoweredCasting={minimumBaseSkill=25},
            pyromancy={minimumBaseSkill=25},cremation={minimumBaseSkill=50},fire_mastery={minimumBaseSkill=100},
            cryomancy={minimumBaseSkill=25},deep_freeze={minimumBaseSkill=50},frost_mastery={minimumBaseSkill=100},
            electromancy={minimumBaseSkill=25},electrostatic_discharge={minimumBaseSkill=50},lightning_mastery={minimumBaseSkill=100},
        },
        mysticism = {
            enabled = true,
            mystic_dodge = { minimumBaseSkill = 50 },
            empowered_teleportation = { minimumBaseSkill = 75 },
            improved_wards={minimumBaseSkill=50},
            magic_resistance_1={minimumBaseSkill=25,bonusPercent=10},
            magic_resistance_2={minimumBaseSkill=50,bonusPercent=10},
            magic_resistance_3={minimumBaseSkill=75,bonusPercent=10},
            metamagical_thesis={minimumBaseSkill=75,bonusPercent=10},
            magical_absorption={minimumBaseSkill=100,bonusPercent=30},
            spatial_mastery = { minimumBaseSkill = 90 },
            masteryCostMultiplier = 0.45,
            novice = { minimumBaseSkill = 0 },
            apprentice = { minimumBaseSkill = 25 },
            adept = { minimumBaseSkill = 50 },
            expert = { minimumBaseSkill = 75 },
            master = { minimumBaseSkill = 100 },
            empoweredCasting = { minimumBaseSkill = 25 },
        },
        restoration = {
            enabled=true,masteryCostMultiplier=0.45,
            novice={minimumBaseSkill=0},apprentice={minimumBaseSkill=25},
            adept={minimumBaseSkill=50},expert={minimumBaseSkill=75},master={minimumBaseSkill=100},
            empoweredCasting={minimumBaseSkill=25},
            focusedMind=restorationPerks.focusedMind,
            improvedHealing=restorationPerks.improvedHealing,
            respite=restorationPerks.respite,
            exorcism=restorationPerks.exorcism,
        },
        alteration = {
            enabled = true,
            masteryCostMultiplier = 0.45,
            empoweredCasting = { minimumBaseSkill = 25 },
            -- Mage Armor duration: matching mastery only; ranks do not stack.
            durationPercentPerSkillByRank = { novice=1, apprentice=2, adept=3, expert=4, master=5 },
            novice = { minimumBaseSkill = 0 },
            apprentice = { minimumBaseSkill = 25 },
            adept = { minimumBaseSkill = 50 },
            expert = { minimumBaseSkill = 75 },
            master = { minimumBaseSkill = 100 },
            stability = { minimumBaseSkill=50, durationMultiplier=1.50, channelUpkeepMultiplier=0.75 },
            spellArmor = { minimumBaseSkill=75, armoredElementalSpecialProtection=0.05, unarmoredElementalSpecialProtection=0.15 },
            improvedMageArmor = {
                minimumBaseSkill = 25,
                skillMinimum = 25,
                skillMaximum = 100,
                armoredBonusAtMinimum = 0.10,
                armoredBonusAtMaximum = 0.30,
                unarmoredBonusAtMinimum = 0.25,
                unarmoredBonusAtMaximum = 0.75,
            },
        },

        -- v0.69: first full magic-school perk spine. Mastery perks do not hard
        -- gate spells; each perk makes its own rank 55% cheaper, mirroring the
        -- Requiem philosophy. Armor casting relief belongs to Evasion/Armor,
        -- never to magic-school perks.
        conjuration = {
            enabled = true,
            masteryCostMultiplier = 0.45,
            novice = { minimumBaseSkill = 0 },
            apprentice = { minimumBaseSkill = 25 },
            adept = { minimumBaseSkill = 50 },
            expert = { minimumBaseSkill = 75 },
            master = { minimumBaseSkill = 100 },
            -- Ready Magic can empower opted-in Conjuration spells.
            empoweredCasting = { minimumBaseSkill = 25 },
            cognitiveFlexibility1 = { minimumBaseSkill = 50, summonLimit = 2 },
            cognitiveFlexibility2 = { minimumBaseSkill = 100, summonLimit = 3 },

            -- v0.96z81gl: Daedric progression uses QUALITATIVE summon variants.
            -- The perk no longer paints a percentage bonus onto an ordinary
            -- creature: the summon resolver selects/creates a separate stronger
            -- creature record and then applies that variant's authored profile.
            stabilizedBinding = {
                minimumBaseSkill = 25,
                -- Skill-scaled Daedra duration. The spell's own rank selects
                -- the coefficient, and that rank's mastery perk must be owned.
                -- Novice/Apprentice/Adept/Expert/Master: +1/+2/+3/+4/+5%
                -- duration per point of Conjuration.
                durationPercentPerSkillByRank = {
                    novice = 1.0, apprentice = 2.0, adept = 3.0,
                    expert = 4.0, master = 5.0,
                },
            },
            extendedBinding = {
                minimumBaseSkill = 50,
                summonRangeMultiplier = 5.0,
                summonCostMultiplier = 0.75,
            },
            elementalBinding = {
                minimumBaseSkill = 50,
                variantTier = 'potent',
            },
            oblivionKnowledge = {
                minimumBaseSkill = 75,
                variantTier = 'potent',
            },
            oblivionDominion = {
                minimumBaseSkill = 100,
                variantTier = 'superior',
            },
            summonVariants = {
                potent = {
                    healthMultiplier = 1.35,
                    magickaMultiplier = 1.25,
                    fatigueMultiplier = 1.20,
                    damageMultiplier = 1.25,
                    combatSkillBonus = 15,
                    magicSkillBonus = 15,
                    markerEffectId = 'requiem_summon_variant_potent',
                    markerAbilityId = 'requiem_summon_variant_potent_ability',
                },
                superior = {
                    healthMultiplier = 1.60,
                    magickaMultiplier = 1.40,
                    fatigueMultiplier = 1.30,
                    damageMultiplier = 1.40,
                    combatSkillBonus = 25,
                    magicSkillBonus = 25,
                    markerEffectId = 'requiem_summon_variant_superior',
                    markerAbilityId = 'requiem_summon_variant_superior_ability',
                },
            },
            -- Legacy marker definitions are retained only so a creature already
            -- present in an old debug save does not lose its old bonus mid-save.
            legacyElementalBinding = {
                damageMultiplier = 1.25,
                markerEffectId = 'requiem_summon_elemental_binding',
                markerAbilityId = 'requiem_summon_elemental_binding_ability',
            },
            necromancy = {
                minimumBaseSkill = 25,
                undeadDurationMultiplier = 1.25,
            },
            ritualism = {
                minimumBaseSkill = 50,
                undeadDurationMultiplier = 1.50,
            },
            -- Bound equipment progression. Damage tier is intentionally
            -- independent from the physical template used to supply the model.
            -- Base Bound Weapon damage matches Orcish; Mystic Maelstrom (50)
            -- upgrades it to Ebony. Duration rework is handled separately.
            boundWeapon = {
                baseDamageMaterial = 'orcish',
                maelstromDamageMaterial = 'ebony',
            },
            -- v0.96z81hp3: full Bound Armor set (no shield). The spell itself is
            -- Adept. Mystic Maelstrom is the first Bound-tree perk that affects
            -- armor: it upgrades protection and enables the same +2%/skill
            -- duration curve used by Mystic Binding for weapons.
            boundArmor = {
                baseArmorRatingTarget = 105.0,
                maelstromArmorRatingTarget = 150.0,
                baseArmorPerPiece = 59.0,
                maelstromArmorPerPiece = 132.0,
                totalWeight = 8.0,
                pieceWeights = {
                    cuirass = 2.6, helm = 0.8, greaves = 1.0, boots = 1.0,
                    leftPauldron = 0.8, rightPauldron = 0.8,
                    leftGauntlet = 0.5, rightGauntlet = 0.5,
                    -- Separate Bound Shield is not part of totalWeight above.
                    shield = 1.0,
                },
                durationPercentPerSkill = 2.0,
                -- Perk enchantments live only on the cuirass. Removing any Bound
                -- Armor piece ends the set, so these remain true full-set bonuses.
                banishmentElementalResistancePercent = 15.0,
                disruptionMagicResistancePercent = 10.0,
            },
            -- Separate defensive summon. It uses the same Medium Armor quality
            -- tiers as Bound Armor, but has its own smaller enchantment bonuses.
            boundShield = {
                baseArmorPerPiece = 59.0,
                maelstromArmorPerPiece = 132.0,
                weight = 1.0,
                durationPercentPerSkill = 2.0,
                banishmentElementalResistancePercent = 10.0,
                disruptionMagicResistancePercent = 5.0,
            },
            mysticBinding = {
                minimumBaseSkill = 25,
                -- Bound equipment ignores spell-rank mastery for duration.
                -- One universal curve: +2% duration per Conjuration point.
                durationPercentPerSkill = 2.0,
            },
            mysticMaelstrom = {
                minimumBaseSkill = 50,
                soulTrapDurationSeconds = 3.0,
            },
            -- v0.96z81ha: Skyrim Requiem-style bound-weapon banishment.
            -- All numbers remain developer-facing balance knobs.
            mysticBanishment = {
                minimumBaseSkill = 75,
                turnUndeadPower = 30,
                banishDaedraPower = 30,
                turnUndeadDurationSeconds = 6.0,
                bonusMagicDamagePerPower = 1.0,
                markerEffectId = 'requiem_mystic_banishment_marker',
                markerAbilityId = 'requiem_mystic_banishment_marker_ability',
            },
            mysticDisruption = {
                minimumBaseSkill = 100,
                armorPenetrationPercent = 20.0,
            },
            -- v0.96z81ho: Daedra control spell line.
            daedraControl = {
                banishPower = 20,
                banishFallbackMagicDamage = 200,
                commandPower = 30,
                commandDurationSeconds = 60.0,
                banishCost = 80,
                commandCost = 120,
            },
            darkInfusion = {
                minimumBaseSkill = 75,
                damageMultiplier = 1.20,
                healthMultiplier = 1.30,
                markerEffectId = 'requiem_summon_dark_infusion',
                markerAbilityId = 'requiem_summon_dark_infusion_ability',
            },
        },

        -- v0.96z81m: compact four-node Enchanting progression.
        -- Soul gates use the actual captured soul value, never the gem record.
        -- Recharge ignores the soul-value gates, but still requires Fundamentals.
        enchanting = {
            enabled = true,
            fundamentals = {
                minimumBaseSkill = 5,
                maxSoulPower = 60, -- Petty + Lesser soul range.
                maximumWeaponChargeCostReduction = 0.40,
            },
            experienced = { minimumBaseSkill = 40, maxSoulPower = 120 },
            expert = { minimumBaseSkill = 70, maxSoulPower = 180 },
            master = { minimumBaseSkill = 100, maxSoulPower = 600, maxEffects = 2 },
        },

        -- v0.76 modern Requiem Evasion progression through an adapted Meteoric Reflexes capstone. Evasion is the merged
        -- Morrowind discipline for Light Armor + Unarmored. Medium/Heavy BODY
        -- armor disables the mobility/combat effects below; shields are excluded.
        evasion = {
            enabled = true,
            agility = {
                minimumBaseSkill = 5,
                armorWeightReduction = 0.50,
                fallDamageMultiplier = 0.75,
            },
            dodge = {
                minimumBaseSkill = 20,
                passiveAvoidanceChance = 0.10,
                avoidanceStackGroup = 'evasion',
            },
            finesse = {
                minimumBaseSkill = 25,
                powerAttackDamageMultiplier = 1.12,
            },
            agileSpellcasting = {
                minimumBaseSkill = 30,
                lightPenaltyMultiplier = 0.0,
            },
            dexterity = {
                minimumBaseSkill = 50,
                powerAttackFatigueMultiplier = 0.76,
            },
            vexingFlanker = {
                minimumBaseSkill = 50,
                runningMeleeDamageMultiplier = 1.16,
            },
            windWalker = {
                minimumBaseSkill = 75,
                movementSpeedBonusPercent = 10.0,
                armorWeightReduction = 0.25,
            },
            meteoricReflexes = {
                minimumBaseSkill = 100,
                -- Morrowind adaptation: upgrade the Evasion-family passive physical
                -- Avoidance from Dodge's 10% to a total 50%. This replaces the
                -- original Requiem 50% proc that mitigates 95% of physical damage.
                passiveAvoidanceChance = 0.50,
                avoidanceStackGroup = 'evasion',
            },
            testBootstrap = {
                enabled = false,
                setEvasionSkill = 100,
                grantPerkPoints = 12,
                grantMaxHealthTestSpell = true,
                maxHealthTestSpellId = 'requiem_test_max_health',
                testItems = {
                    'netch_leather_cuirass',
                    'netch_leather_boots',
                    'netch_leather_greaves',
                    'netch_leather_helm',
                    'netch_leather_gauntlet_left',
                    'netch_leather_gauntlet_right',
                    'netch_leather_pauldron_left',
                    'netch_leather_pauldron_right',
                    'bonemold_cuirass',
                    'iron_cuirass',
                    'steel longsword',
                },
            },
        },
        armor = {
            enabled = true,

            -- v0.70c physical Armor spine begins here. These percentages reduce
            -- penalty/effective weight only; Bull Rush uses RAW physical armor
            -- mass so learning to carry armor never makes the collision weaker.
            -- v0.71 classic Requiem Heavy Armor progression adapted to the
            -- merged Morrowind Armor discipline (Medium + Heavy). Values below
            -- intentionally mirror the classic Requiem penalty-mass reductions.
            conditioning = {
                minimumBaseSkill = 5,
                armorWeightReduction = 0.05,

                -- Classic Requiem: without basic Heavy Armor training, every
                -- equipped heavy piece drains 1 Stamina/sec, capped at 5/sec.
                -- Morrowind has more armor slots, so Medium/Heavy pieces use the
                -- same per-piece rule and the same absolute cap.
                untrainedFatigueDrainPerPiecePerSecond = 1.0,
                untrainedFatigueDrainMaxPerSecond = 5.0,
            },
            relentlessOnslaught = {
                minimumBaseSkill = 20,
                armorWeightReduction = 0.15,

                -- Classic Requiem sprint-training penalty: +5 Stamina/sec per
                -- Heavy Armor piece while sprinting, capped at 20/sec.
                -- Relentless Onslaught removes this extra Armor sprint penalty.
                untrainedSprintFatigueDrainPerPiecePerSecond = 5.0,
                untrainedSprintFatigueDrainMaxPerSecond = 20.0,
                bullRush = {
                    enabled = true,
                    minimumMomentumSeconds = 0.35,
                    contactDistance = 96.0,
                    frontArcDegrees = 70.0,
                    minimumForwardInput = 0.60,
                    maximumSideInput = 0.85,
                    targetCooldownSeconds = 1.00,
                    postImpactLockoutSeconds = 0.30,

                    -- Morrowind has no public actor mass stat. Approximate body
                    -- mass from pathfinding bounds, then add RAW equipped armor.
                    baseHumanoidMass = 75.0,
                    referenceBodyBoundsVolume = 55454.0,
                    minimumBodySizeFactor = 0.45,
                    maximumBodySizeFactor = 6.00,

                    -- Shared deterministic charge force: body + RAW worn armor mass.
                    impactForce = 1.50,
                    knockdownMassExponent = 1.50,

                    -- Fatigue damage remains separate from the control thresholds.
                    fatigueDamageBase = 8.0,
                    fatigueDamagePerAttackerMass = 0.10,
                    fatigueDamageMax = 40.0,
                    debugLogging = true,

                    -- Retired v0.70c Bull Rush-only bootstrap. v0.71 uses the
                    -- single Armor testBootstrap below for the whole branch.
                    testBootstrap = {
                        enabled = false,
                        setArmorSkill = 100,
                        grantPerkPoints = 10,
                        armorTestItems = {
                            'bonemold_cuirass',
                            'bonemold_boots',
                            'bonemold_greaves',
                            'bonemold_helm',
                            'bonemold_bracer_left',
                            'bonemold_bracer_right',
                            'bonemold_pauldron_l',
                            'bonemold_pauldron_r',
                            'iron_cuirass',
                            'iron boots',
                            'iron_greaves',
                            'iron_helmet',
                            'iron_gauntlet_left',
                            'iron_gauntlet_right',
                            'iron_pauldron_left',
                            'iron_pauldron_right',
                            'iron_shield',
                        },
                    },
                },
            },
            combatTraining = {
                minimumBaseSkill = 25,
                armorWeightReduction = 0.15,

                -- Without Combat Training, power attacks are inflated by the
                -- Medium/Heavy Effective Armor Weight mass factor:
                --   cost x (1 + effectiveArmorWeight / referenceMass).
                powerAttackPenaltyReferenceMass = 100.0,
            },
            fortitude = {
                minimumBaseSkill = 50,
                armorWeightReduction = 0.20,
                maxFatigueBonus = 40.0,
                carryWeightBonus = 20.0,
            },
            powerOfTheCombatant = {
                minimumBaseSkill = 75,
                armorWeightReduction = 0.10,
                spellId = 'requiem_power_of_the_combatant',
                markerEffectId = 'requiem_power_of_the_combatant_effect',
                instantFatigueRestore = 100.0,
                fatigueRestorePerSecond = 25.0,
                durationSeconds = 30.0,
            },
            juggernaut = {
                minimumBaseSkill = 100,

                -- Classic Requiem capstone: one final penalty-mass reduction.
                -- This remains unconditional once the perk is learned, matching
                -- the rest of the physical Armor spine.
                armorWeightReduction = 0.10,

                -- The defensive capstone requires a near-complete Morrowind
                -- Medium/Heavy body set. Morrowind has eight main body slots;
                -- using 7/8 mirrors the already accepted Battle Mage set rule
                -- and deliberately excludes shields.
                requiredArmoredBodyPieces = 7,
                totalArmoredBodySlots = 8,
                armorRatingMultiplier = 1.10,

                -- Reduce ordinary stagger force; special knockdown uses its own resistance.
                incomingStaggerForceMultiplier = 0.10,
            },

            -- Dedicated startup test for the complete physical Armor slice.
            testBootstrap = {
                enabled = false, -- superseded by v0.73 modern armor-casting test
                setArmorSkill = 100,
                grantPerkPoints = 14,
                armorTestItems = {
                    'bonemold_cuirass',
                    'bonemold_boots',
                    'bonemold_greaves',
                    'bonemold_helm',
                    'bonemold_bracer_left',
                    'bonemold_bracer_right',
                    'bonemold_pauldron_l',
                    'bonemold_pauldron_r',
                    'iron_shield',
                    'steel longsword',
                },
            },
            -- Modern Requiem (5.2+ through current 6.0.x): the matching
            -- Heavy Armor casting perk REMOVES the tier-based untrained spell
            -- cost penalty instead of merely reducing a mass-based surcharge.
            combatCasting = {
                minimumBaseSkill = 25,
                ranks = { novice = true, apprentice = true },
                armoredPenaltyMultiplier = 0.00,
            },
            combatTrance = {
                minimumBaseSkill = 50,
                ranks = { adept = true },
                armoredPenaltyMultiplier = 0.00,
            },
            combatMeditation = {
                minimumBaseSkill = 75,
                ranks = { expert = true },
                armoredPenaltyMultiplier = 0.00,
            },
            battleMage = {
                minimumBaseSkill = 100,
                ranks = { master = true },
                armoredPenaltyMultiplier = 0.00,
                -- Requiem-inspired capstone: while at least seven of the eight
                -- main body armor slots are Medium/Heavy, all curated Requiem
                -- spells receive a further 15% multiplicative cost discount.
                -- Shield is intentionally excluded from set completion.
                globalSpellCostMultiplier = 0.85,
                requiredArmoredBodyPieces = 7,
                totalArmoredBodySlots = 8,
            },
        },

        -- Smithing perk tree v2. Books are permanently decoupled from perk
        -- acquisition: perks are technical capability, books teach recipes.
        -- A recipe requires both its capability perk and its learned book key.
        smithing = {
            enabled = true,
            gateRecipes = true,
            requireKnowledgeBooks = false, -- canonical: never gate perk purchase by books

            -- v0.64: Smithing is a production skill. Crafting and tempering are
            -- its only Requiem-owned progression sources; vanilla repair is disabled.
            xp = {
                base = 1.50,
                -- v0.65b: early Smithing pacing doubled after in-game test.
                -- Crafting uses the same formula:
                --   base × complexityFactor × materialMultiplier
                complexity = { simple = 1.0, ordinary = 2.0, complex = 4.0 },
                -- Tempering is intentionally worth half of crafting the same
                -- complexity/material piece. Kept here for rapid balance tuning.
                temperingMultiplier = 0.50,
                materialMultiplier = {
                    basic = 1.0, iron = 1.0, netch = 1.0, leather = 1.0,
                    silver = 1.1, steel = 1.2, chitin = 1.3, bonemold = 1.4, dreugh = 1.5,
                    dwemer = 1.5, orcish = 1.6, adamantium = 1.7, glass = 1.8,
                    ebony = 2.0, daedric = 2.2,
                    -- Non-core/future catalog materials use conservative values.
                    bone = 1.1, bear = 1.0, wolf = 1.0, snowbear = 1.0, snowwolf = 1.0, nordic = 1.5, stalhrim = 1.9,
                },
            },

            -- First-pass progression thresholds. Kept here deliberately so
            -- smithing pacing can be rebalanced without touching perk logic.
            -- v0.96z81cq canonical tree:
            -- Fundamentals 5 -> two independent armor branches.
            -- Light: insect shells 25 -> complex shells 50 -> glass 75.
            -- Medium/Heavy: bone 25 -> complex metals 50 -> ebony 75 -> daedric 100.
            basic =         { minimumBaseSkill = 5 },
            chitin =        { minimumBaseSkill = 25 },
            dreugh =        { minimumBaseSkill = 50 },
            glass =         { minimumBaseSkill = 75 },
            bonemold =      { minimumBaseSkill = 25 },
            complexMetals = { minimumBaseSkill = 50 },
            ebony =         { minimumBaseSkill = 75 },
            daedric =       { minimumBaseSkill = 100 },
            legendary =     { minimumBaseSkill = 100 },

            -- v0.96z80zm: smithing hammers are technical capability gates.
            -- Better hammers always satisfy lower requirements. The Secret Master
            -- hammer is supported as a top-grade substitute but is never mandatory.
            -- Numeric thresholds stay here for fast balancing.
            tools = {
                enabled = true,
                hammers = {
                    { recordId = 'hammer_repair',          quality = 0.80 },
                    { recordId = 'repair_journeyman_01',   quality = 1.00 },
                    { recordId = 'repair_master_01',       quality = 1.30 },
                    { recordId = 'repair_grandmaster_01',  quality = 1.70 },
                    { recordId = 'repair_secretmaster_01', quality = 2.00 },
                },
                minimumQualityBySkill = {
                    { skill = 0,  quality = 0.80, recordId = 'hammer_repair' },
                    { skill = 25, quality = 1.00, recordId = 'repair_journeyman_01' },
                    { skill = 50, quality = 1.30, recordId = 'repair_master_01' },
                    { skill = 75, quality = 1.70, recordId = 'repair_grandmaster_01' },
                },
                -- One native repair-tool use per successful player action,
                -- including a recipe's whole projectile output batch.
                consumeUseOnCraft = true,
                consumeUseOnTemper = true,
                useCost = 1,
            },

            -- v0.85a durability hotfix retains the v0.52 tempering foundation. Values are deliberately developer-facing.
            tempering = {
                enabled = true,
                disableDurability = true,
                requireForge = true,
                -- Record-id fragments accepted as smithing/tempering stations.
                -- Keep this developer-facing so mod-added anvils/forges can be added without touching runtime code.
                stationRecordIdPatterns = { 'forge', 'anvil' },
                anvilRecordIdPatterns = { 'anvil' },
                forgeRecordIdPatterns = { 'forge' },
                stationScanInterval = 0.05,
                stationGraceTime = 0.35,
                durabilityRefreshSeconds = 0.10,

                -- Skyrim-style tempering material cost: one main material per
                -- actual improvement action. If the player later reaches a
                -- higher quality tier, improving again consumes the material again.
                -- Bonemold is the only current two-component exception because
                -- Requiem Crafting has no single finished Bonemold ingot/material.
                materialCosts = {
                    -- Unknown DB records use the Basic tier. It deliberately
                    -- consumes the same cheap resource as Iron until classified.
                    basic = {
                        { recordId = 'rq_ingot_iron_01', count = 1, nameKey = 'SmithingMaterialIronIngot' },
                    },
                    iron = {
                        { recordId = 'rq_ingot_iron_01', count = 1, nameKey = 'SmithingMaterialIronIngot' },
                    },
                    steel = {
                        { recordId = 'rq_ingot_steel_01', count = 1, nameKey = 'SmithingMaterialSteelIngot' },
                    },
                    -- Bloodmoon Nordic metalwork uses the Basic Smithing branch
                    -- for now, but has its own equipment material identity.
                    nordic = {
                        { recordId = 'rq_ingot_steel_01', count = 1, nameKey = 'SmithingMaterialSteelIngot' },
                    },
                    silver = {
                        { recordId = 'rq_ingot_silver_01', count = 1, nameKey = 'SmithingMaterialSilverIngot' },
                    },
                    netch = {
                        { recordId = 'ingred_netch_leather_01', count = 1, nameKey = 'SmithingMaterialNetchLeather' },
                    },
                    -- Nordic Fur uses the existing Bloodmoon leather resource as
                    -- the current generic leather stand-in. This is isolated here
                    -- so a dedicated Requiem leather record can replace it later.
                    leather = {
                        { recordId = 'ingred_boar_leather', count = 1, nameKey = 'SmithingMaterialLeather' },
                    },
                    bone = {
                        { recordId = 'ingred_bonemeal_01', count = 1, nameKey = 'SmithingMaterialBoneMeal' },
                    },
                    bear = {
                        { recordId = 'ingred_bear_pelt', count = 1, nameKey = 'SmithingMaterialBearPelt' },
                    },
                    wolf = {
                        { recordId = 'ingred_wolf_pelt', count = 1, nameKey = 'SmithingMaterialWolfPelt' },
                    },
                    snowbear = {
                        { recordId = 'ingred_snowbear_pelt_unique', count = 1, nameKey = 'SmithingMaterialSnowBearPelt' },
                    },
                    snowwolf = {
                        { recordId = 'ingred_snowwolf_pelt_unique', count = 1, nameKey = 'SmithingMaterialSnowWolfPelt' },
                    },
                    chitin = {
                        { recordId = 'ab_misc_kwamachitin', count = 1, nameKey = 'SmithingMaterialChitin' },
                    },
                    dreugh = {
                        { recordId = 'ab_ingcrea_dreughshell_01', count = 1, nameKey = 'SmithingMaterialDreughShell' },
                    },
                    bonemold = {
                        { recordId = 'ingred_bonemeal_01', count = 1, nameKey = 'SmithingMaterialBoneMeal' },
                        { recordId = 'ingred_shalk_resin_01', count = 1, nameKey = 'SmithingMaterialShalkResin' },
                    },
                    dwemer = {
                        { recordId = 'rq_ingot_dwarven_01', count = 1, nameKey = 'SmithingMaterialDwarvenIngot' },
                    },
                    orcish = {
                        { recordId = 'rq_ingot_orichalcum_01', count = 1, nameKey = 'SmithingMaterialOrichalcumIngot' },
                    },
                    adamantium = {
                        { recordId = 'rq_ingot_adamantium_01', count = 1, nameKey = 'SmithingMaterialAdamantiumIngot' },
                    },
                    glass = {
                        { recordId = 'ingred_raw_glass_01', count = 1, nameKey = 'SmithingMaterialRawGlass' },
                    },
                    ebony = {
                        { recordId = 'rq_ingot_ebony_01', count = 1, nameKey = 'SmithingMaterialEbonyIngot' },
                    },
                    stalhrim = {
                        { recordId = 'ingred_raw_stalhrim_01', count = 1, nameKey = 'SmithingMaterialRawStalhrim' },
                    },
                    -- Skyrim behaviour: Daedric gear is tempered with Ebony,
                    -- not an additional Daedra Heart.
                    daedric = {
                        { recordId = 'rq_ingot_ebony_01', count = 1, nameKey = 'SmithingMaterialEbonyIngot' },
                    },
                },

                -- First-pass quality curve; balance will be tuned after the runtime loop is proven.
                tiers = {
                    { skill = 5,   multiplier = 1.03, nameKey = 'SmithingTemperFine',      shortNameKey = 'SmithingTemperShortFine' },
                    { skill = 25,  multiplier = 1.07, nameKey = 'SmithingTemperSuperior',  shortNameKey = 'SmithingTemperShortSuperior' },
                    { skill = 50,  multiplier = 1.12, nameKey = 'SmithingTemperExquisite', shortNameKey = 'SmithingTemperShortExquisite' },
                    { skill = 75,  multiplier = 1.17, nameKey = 'SmithingTemperFlawless',  shortNameKey = 'SmithingTemperShortFlawless' },
                    { skill = 100, multiplier = 1.22, nameKey = 'SmithingTemperLegendary', shortNameKey = 'SmithingTemperShortLegendary' },
                },
            },
        },

        -- v0.92m: Mercantile is retired as a gameplay discipline. Trade is a
        -- Speechcraft branch. Personality stays outside pricing and is used by
        -- the social system only for initial disposition; Luck never modifies trade.
        -- v0.96y complete Sneak constellation scaffold based on Requiem's
        -- stealth + assassination branches. Detection-side passives are active
        -- now; trap/sneak-attack authority hooks are exposed for later passes.
        sneak = {
            enabled = true,
            -- Root-mastery policy: the raw skill has no passive gameplay scaling
            -- until the first perk is purchased. Other Requiem skill trees should
            -- follow the same rule when their skill-derived bonuses are implemented.
            stealth1 = { minimumBaseSkill = 5, detectionReductionPerSkillPoint = 0.0036 },
            stealth2 = { minimumBaseSkill = 20, detectionReductionPerSkillPoint = 0.0045 },
            muffledMovement = { minimumBaseSkill = 25, movementNoiseMultiplier = 0.85 },
            acrobatics = {
                minimumBaseSkill = 75,
                effectiveSkillBonus = 10.0,
                -- Physical footing reduces special knockdown force without Heavy Armor.
                -- Ordinary stagger is unaffected.
                specialKnockdownForceMultiplier = 0.50,
            },
            shadowrunner = {
                minimumBaseSkill = 100,
                effectiveSkillBonus = 10.0,
                visualDetectionMultiplier = 0.90,
                movementNoiseMultiplier = 0.90,
                fallDamageMultiplier = 0.75,
            },
            deftStrike = { minimumBaseSkill = 25, armorPenetrationPercent = 50.0 },
            anatomicalLore = { minimumBaseSkill = 50, meleeMultiplier = 5.0, rangedMultiplier = 2.0 },
            advancedAnatomicalLore = { minimumBaseSkill = 75, meleeMultiplier = 5.0, rangedMultiplier = 2.0 },
        },

        -- v0.96z50 Security: three classic Requiem-style training milestones.
        -- Perks are knowledge gates; tool quality selects the actual lock/trap
        -- tier; raw Security controls only deterministic tool wear.
        security = {
            enabled = true,
            cheapTricks = { minimumBaseSkill = 5 },
            locksmithingLore = { minimumBaseSkill = 45 },
            masterlyLockpicking = { minimumBaseSkill = 90 },
        },

        -- v0.96z77a deterministic Pickpocket: perks unlock item classes;
        -- target level raises a hard skill requirement. Item success has no RNG.
        -- Context action from behind; orientation/reach close the window quietly.
        -- No awareness/witness roll. Successful XP scales by item tier + target.
        pickpocket = {
            enabled = true,
            access = { rearHalfAngleDegrees = 60 }, -- TEST: rear 120-degree sector.
            nimbleFingers = { minimumBaseSkill = 5 },
            skilledPickpocket = { minimumBaseSkill = 45 },
            masterPickpocket = { minimumBaseSkill = 90 },
            targetLevelsPerSkillPenalty = 3,
            maximumTargetSkillPenalty = 10,
            tier1MiscMaxWeight = 0.50,
            tier2MiscMaxWeight = 2.00,
            successXpByTier = { 1.0, 3.5, 8.0 },
            successXpTargetPenaltyMultiplierPerPoint = 0.05, -- max +50% XP at +10 target penalty
            debugLogging = true,
        },

        -- v0.96z80d Alchemy quality mastery. These ranks do not change
        -- ingredient knowledge directly; they only raise the PerkCap used by
        -- FinalTier also includes every apparatus cap; see alchemyMvp below.
        alchemy = {
            enabled = true,
            -- v0.96z80zu: a shared brewing prerequisite followed by separate
            -- potion / poison quality branches. Without Fundamentals brewing is
            -- forbidden completely; the root then caps both branches at Cheap.
            fundamentals = { minimumBaseSkill = 5, tierCap = 'cheap' },
            potions = {
                practical = { minimumBaseSkill = 25, tierCap = 'standard' },
                advanced = { minimumBaseSkill = 50, tierCap = 'quality' },
                master = { minimumBaseSkill = 75, tierCap = 'exclusive' },
            },
            poisons = {
                practical = { minimumBaseSkill = 25, tierCap = 'standard' },
                advanced = { minimumBaseSkill = 50, tierCap = 'quality' },
                master = { minimumBaseSkill = 75, tierCap = 'exclusive' },
            },

            -- v0.96z81ca: permanent self-mutations. These are deliberately a
            -- third branch of Alchemy rather than another quality cap: brewing
            -- mastery and mutation mastery can be developed independently after
            -- Alchemy Fundamentals. Passive mutation bonuses are hidden gameplay
            -- modifiers, not temporary magic buffs.
            mutations = {
                enabled = true,
                nightVision = {
                    minimumBaseSkill = 25,
                    magnitude = 50.0,
                },
                regeneration = {
                    minimumBaseSkill = 50,
                    healthPercentMaxPerSecond = 0.10,
                    fatigueRegenerationPercent = 10.0,
                },
                immunization = {
                    minimumBaseSkill = 75,
                    commonDiseaseResistancePercent = 25.0,
                    blightDiseaseResistancePercent = 25.0,
                    poisonResistancePercent = 25.0,
                },
                fortifiedMuscles = {
                    minimumBaseSkill = 75,
                    -- Permanent mutation bonus to the actual Strength
                    -- characteristic. Keep this tunable here rather than in
                    -- runtime code. +10 is close to the former +50-resource
                    -- power budget on Requiem's 6:1 attribute equivalence.
                    strengthBonus = 10.0,
                },
                alchemicalIntellect = {
                    minimumBaseSkill = 100,
                    -- Permanent mutation bonus to the actual Intelligence
                    -- characteristic. Its spell-cost benefit therefore comes
                    -- only from the normal Intelligence derived-attribute rule.
                    intelligenceBonus = 10.0,
                },
                updateIntervalSeconds = 0.25,
                debugLogging = true,

                -- Focused development fixture: it only prepares Alchemy skill
                -- and perk currency. Perks are still purchased manually in the
                -- constellation so every requirement/edge can be verified.
                testBootstrap = {
                    enabled = false, -- v0.96z81dt: unrelated startup mutation fixture disabled
                    setAlchemySkill = 100,
                    ensurePerkPoints = 12,
                    dispatchDelaySeconds = 0.55,
                },
            },
        },

        speechcraft = {
            enabled = true,
            haggling = {
                minimumBaseSkill = 5,
            },
            silverTongue = {
                minimumBaseSkill = 25,
                -- Silver Tongue unlocks the base Speechcraft skill for Requiem
                -- dialogue checks (Persuade / Intimidate / Bribe). Without the
                -- perk, raw Speechcraft is only progression/requirement data.
                -- Flat bonuses improve Persuade/Intimidate only; the Bribe
                -- discount uses the unlocked raw skill contribution.
                unlockDialogueSkillScaling = true,
                dialogueCheckBonus = 15.0,
                oppositeSexDialogueExtraBonus = 15.0, -- Total +30 vs +15; TEST / NOT FINAL.
                oppositeSexBuyMultiplier = 0.90,
                oppositeSexSellMultiplier = 1.10,
            },
            merchant = {
                minimumBaseSkill = 50,
                sellMultiplier = 1.15,
                -- v0.94a: Skyrim/Requiem-style one-time merchant investment.
                -- The gold bonus is permanent for this merchant and is included
                -- in Requiem's own barter-gold reset target.
                investment = {
                    enabled = true,
                    cost = 500,
                    goldBonus = 500,
                    testBootstrap = false, -- v0.95a: investment itself is confirmed; use Speechcraft overhaul harness

                    -- v0.94d: investment is a native dialogue topic rather than
                    -- a custom Lua widget. The global is switched before the
                    -- Dialogue window opens and native INFO conditions decide
                    -- whether the topic is visible for the current NPC.
                    topic = {
                        availabilityGlobal = 'req_invest_available',
                        ru = 'Инвестиция',
                        en = 'Investment',
                        confirmInfoId = 'rq94cinvok',
                    },

                    -- Investment is intentionally narrower than generic Barter.
                    -- Publicans and pure service NPCs do not receive the topic.
                    eligibility = {
                        eligibleClassTokens = {
                            'smith', 'trader', 'pawnbroker', 'bookseller',
                            'book seller', 'clothier', 'alchemist', 'apothecary',
                            'enchanter', 'merchant',
                        },
                        excludedClassTokens = {
                            'publican', 'healer', 'priest', 'savant', 'wise woman',
                            'assassin', 'thief', 'guild guide', 'shipmaster',
                            'caravaner', 'gondolier',
                        },
                        -- Unknown/custom vendor classes may still qualify if they
                        -- run a real goods shop rather than only food/potions or
                        -- a service. Alchemists/apothecaries are covered above.
                        strongGoodsServices = {
                            'Weapon', 'Armor', 'Clothing', 'Books', 'Picks', 'Probes',
                            'Lights', 'Apparatus', 'RepairItems', 'Misc', 'MagicItems',
                        },
                        -- Enchanters qualify only when they actually trade goods.
                        requireStrongGoodsForClassTokens = { 'enchanter' },
                        forcedEligible = {
                            -- ['record id'] = true,
                        },
                        forcedExcluded = {
                            -- ['record id'] = true,
                        },
                    },
                },
            },
            fencing = {
                minimumBaseSkill = 100,
            },
        },
    },

    -- v0.65: integrated Requiem Crafting configuration. The standalone
    -- RequiemCrafting package is retired; all recipe/station/cost tuning lives
    -- in this same developer-facing balance file.
    mining = {
        flawlessDiamondId = miningGemInputs.diamond.flawlessId,
        enabled = true,
        hitsPerYield = 2, orePerYield = 1, hitsToExhaust = 12,
        -- Exhaustion is permanent; no timer or native refill resets our state.
        hitReach = 150, -- World units, player to contact; never Telekinesis range.
        duplicateHitSeconds = 0.10,
        impactContactWindowSeconds = 0.5, -- Reject delayed optional Impact Effects callbacks.
        testVein = {enabled = false, recordId = 'rock_ebony_03',
            pickaxeId = "miner's pick", pickaxeCount = 1,
            forwardDistance = 110, scale = 0.5, groundProbeHeight = 256,
            groundProbeDepth = 512, groundOffset = 1},
        -- TEST / NOT FINAL. Roll once per successful ore payout, not each swing.
        -- Six payouts per vein give ~5.9/11.4/16.7/21.7/26.5% chance of a find.
        -- One find is one stone; six independent rolls, no refill or bonus reroll on load.
        bonuses = {enabled = true, flawlessPercent = gemstoneQuality.flawlessPercent, byMaterial = {
            ironOre = commonMetalGemFinds,
            copperOre = commonMetalGemFinds,
            coal = {chance=0.01,items={miningGem('onyx',100)}},
            silverOre = {chance=0.02,items={miningGem('amethyst',30),
                miningGem('sapphire',30),miningGem('topaz',25),miningGem('emerald',15)}},
            goldOre = {chance=0.03,items={miningGem('emerald',20),
                miningGem('sapphire',25),miningGem('topaz',25),miningGem('ruby',20),miningGem('diamond',10)}},
            orichalcumOre = {chance=0.03,items={miningGem('jade',40),
                miningGem('topaz',25),miningGem('onyx',25),miningGem('ruby',10)}},
            rawGlass = {chance=0.04,items={miningGem('emerald',25),
                miningGem('sapphire',25),miningGem('jade',25),miningGem('ruby',20),miningGem('moonstone',5)}},
            rawEbony = {chance=0.05,items={miningGem('amethyst',30),
                miningGem('diamond',25),miningGem('ruby',25),miningGem('onyx',10),miningGem('moonstone',10)}},
            adamantiumOre = {chance=0.05,items={miningGem('diamond',35),
                miningGem('ruby',25),miningGem('moonstone',25),miningGem('jade',15)}},
            -- Diamond veins already pay diamonds; pearls remain shell finds.
        }},
    },
    crafting = {
        gemstoneQuality = gemstoneQuality,
        -- Approved base gold values; tools/build_resource_prices.py writes the
        -- narrow native main-addon overrides. Registry variants share a value.
        resourceValues = {
            ironOre = 2, copperOre = 5, coal = 5, silverOre = 25, goldOre = 100,
            orichalcumOre = 20, adamantiumOre = 50, rawEbony = 60,
            rawGlass = 100, rawStalhrim = 200,
            ironIngot = 7, copperIngot = 10, steelIngot = 20, silverIngot = 50, goldIngot = 200,
            orichalcumIngot = 45, adamantiumIngot = 125, ebonyIngot = 150,
            dwarvenIngot = 30,
        },
        -- Gem grinding shares the forge resource-processing route.
        -- No skill/perk/hammer requirement and no Smithing XP.
        gemPowders = {
            enabled = true,
            yield = 4,
            portionWeight = 0.05,
            craftingTime = 4, -- CF adapter only; native processing is immediate.
        },
    interaction = {
            maxDistance = 300,
            scanInterval = 0.05,
            stationGraceTime = 0.40,
        },

        stations = {
            anvilRecordId = "furn_anvil00",
            forgeRecordId = "furn_de_forge_01",
        },

        debug = {
            -- TESTING ONLY: provide physical recipe books through the existing
            -- book-use owner. Reading still unlocks recipes, never perk purchases.
            grantAllSmithingBooksOnStart = true,
            -- Give enough skill/points to inspect the whole new tree manually.
            -- Release startingPerkPoints remains unchanged elsewhere.
            smithingTestBootstrap = {
                enabled = false, -- v0.96z81dt: clean Reflect test startup
                armorer = 100,
                perkPoints = 20,
                firstDispatchDelay = 0.50,
                retryDelay = 1.25,
            },
            logStationTargets = true,
            logKnowledge = true,
        },

        ammunition = {
            -- Temporary baseline while Requiem does not own a wood resource.
            -- Projectiles are crafted from their tier material only.
            batchSize = 20,
            craftingTime = 5,
        },

        armorer = {
            materialBase = {
                iron = 5,
                netch = 5,
                silver = 10,
                steel = 15,
                chitin = 20,
                bonemold = 25,
                dreugh = 50,
                dwemer = 40,
                orcish = 50,
                adamantium = 75, -- v0.95h: Fundamentals only, but high Armorer gate (75/80/85 by complexity)
                glass = 70,
                ebony = 80,
                daedric = 90,
                nordic = 40,
                leather = 5,
                bone = 25,
                bear = 5,
                wolf = 5,
                snowbear = 5,
                snowwolf = 5,
                stalhrim = 80,
            },
            difficulty = {
                simple = 0,
                normal = 5,
                complex = 10,
            },
            overrides = {
                netchBoiledHelm = 15,
                netchBoiledCuirass = 20,
            },
        },


        -- All smithing material costs live here. recipe_data.lua contains only the
        -- catalogue of records and refers to these developer-facing balance tables.
        costs = {
            genericArmor = {
                hand =       { units = 1, netch = 0, complexity = 'simple' },
                pauldron =   { units = 1, netch = 0, complexity = 'simple' },
                helmet =     { units = 2, netch = 0, complexity = 'normal' },
                boots =      { units = 2, netch = 1, complexity = 'normal' },
                greaves =    { units = 3, netch = 1, complexity = 'normal' },
                cuirass =    { units = 4, netch = 2, complexity = 'complex' },
                shield =     { units = 3, netch = 1, complexity = 'complex' },
                towerShield ={ units = 4, netch = 1, complexity = 'complex' },
            },
            genericWeapon = {
                small =      { units = 1, netch = 0, complexity = 'simple' },
                normal =     { units = 2, netch = 1, complexity = 'normal' },
                spear =      { units = 2, netch = 1, complexity = 'normal' },
                halberd =    { units = 3, netch = 1, complexity = 'complex' },
                heavy =      { units = 4, netch = 1, complexity = 'complex' },
            },
            -- Temporary woodless bow/crossbow costs. Keep these isolated so a
            -- future optional wood provider can replace the material model cleanly.
            rangedWeapon = {
                chitinShortBow = { chitin = 2, complexity = 'normal' },
                chitinLongBow = { chitin = 3, complexity = 'normal' },
                steelLongbow = { steelIngot = 3, complexity = 'complex' },
                steelCrossbow = { steelIngot = 4, complexity = 'complex' },
                bonemoldLongBow = { boneMeal = 8, shalkResin = 2, complexity = 'complex' },
                dwarvenCrossbow = { dwarvenIngot = 4, complexity = 'complex' },
                daedricLongBow = { ebonyIngot = 4, daedraHeart = 2, complexity = 'complex' },
                daedricCrossbow = { ebonyIngot = 5, daedraHeart = 2, complexity = 'complex' },
            },
            -- Generic full-size bow/crossbow chassis used by v0.89 equipment
            -- completion recipes. Material choice remains explicit in recipe_data.
            genericRanged = {
                bow =      { units = 3, complexity = 'complex' },
                crossbow = { units = 4, complexity = 'complex' },
            },
            netchArmor = {
                hand =        { leather = 1, complexity = 'simple' },
                pauldron =    { leather = 1, complexity = 'simple' },
                helmet =      { leather = 2, complexity = 'normal' },
                boots =       { leather = 2, complexity = 'normal' },
                greaves =     { leather = 3, complexity = 'normal' },
                cuirass =     { leather = 5, complexity = 'complex' },
                shield =      { leather = 3, complexity = 'complex' },
                towerShield = { leather = 5, complexity = 'complex' },
            },
            hideArmor = {
                hand =        { pelts = 1, complexity = 'simple' },
                pauldron =    { pelts = 1, complexity = 'simple' },
                helmet =      { pelts = 2, complexity = 'normal' },
                boots =       { pelts = 2, complexity = 'normal' },
                greaves =     { pelts = 3, complexity = 'normal' },
                cuirass =     { pelts = 5, complexity = 'complex' },
                shield =      { pelts = 3, complexity = 'complex' },
            },
            chitinArmor = {
                hand =        { chitin = 1, netch = 0, complexity = 'simple' },
                pauldron =    { chitin = 2, netch = 0, complexity = 'simple' },
                helmet =      { chitin = 3, netch = 1, complexity = 'normal' },
                boots =       { chitin = 3, netch = 1, complexity = 'normal' },
                greaves =     { chitin = 4, netch = 1, complexity = 'normal' },
                cuirass =     { chitin = 5, netch = 2, complexity = 'complex' },
                shield =      { chitin = 4, netch = 1, complexity = 'complex' },
                towerShield = { chitin = 6, netch = 1, complexity = 'complex' },
            },
            chitinWeapon = {
                dagger =      { chitin = 1, netch = 0, complexity = 'simple' },
                shortsword =  { chitin = 2, netch = 0, complexity = 'simple' },
                normal =      { chitin = 3, netch = 1, complexity = 'normal' },
                spear =       { chitin = 3, netch = 1, complexity = 'normal' },
                halberd =     { chitin = 4, netch = 1, complexity = 'complex' },
                heavy =       { chitin = 5, netch = 1, complexity = 'complex' },
            },
            -- Dreugh armor is a separate "complex carapace" technology.
            -- Vanilla provides cuirass/helm/shield; OAAB Data supplies the
            -- missing body pieces plus a closed-helm alternative.
            dreughArmor = {
                hand =        { shell = 1, netch = 0, complexity = 'simple' },
                pauldron =    { shell = 2, netch = 0, complexity = 'simple' },
                helmet =      { shell = 3, netch = 1, complexity = 'normal' },
                boots =       { shell = 3, netch = 1, complexity = 'normal' },
                greaves =     { shell = 4, netch = 1, complexity = 'normal' },
                cuirass =     { shell = 5, netch = 2, complexity = 'complex' },
                shield =      { shell = 4, netch = 1, complexity = 'complex' },
            },
            bonemoldArmor = {
                hand =        { boneMeal = 2, resin = 1, netch = 0, complexity = 'simple' },
                pauldron =    { boneMeal = 3, resin = 1, netch = 0, complexity = 'simple' },
                helmet =      { boneMeal = 5, resin = 1, netch = 1, complexity = 'normal' },
                boots =       { boneMeal = 5, resin = 1, netch = 1, complexity = 'normal' },
                greaves =     { boneMeal = 7, resin = 2, netch = 1, complexity = 'normal' },
                cuirass =     { boneMeal = 10, resin = 2, netch = 2, complexity = 'complex' },
                shield =      { boneMeal = 7, resin = 2, netch = 1, complexity = 'complex' },
                towerShield = { boneMeal = 10, resin = 3, netch = 1, complexity = 'complex' },
            },
            -- v0.96z81cw: Indoril is temporarily treated as a bone/resin
            -- construction. Keep its costs independent so the material recipe
            -- can be changed later without touching ordinary Bonemold.
            indorilArmor = {
                hand =        { boneMeal = 2, resin = 1, netch = 0, complexity = 'simple' },
                pauldron =    { boneMeal = 3, resin = 1, netch = 0, complexity = 'simple' },
                helmet =      { boneMeal = 5, resin = 1, netch = 1, complexity = 'normal' },
                boots =       { boneMeal = 5, resin = 1, netch = 1, complexity = 'normal' },
                greaves =     { boneMeal = 7, resin = 2, netch = 1, complexity = 'normal' },
                cuirass =     { boneMeal = 10, resin = 2, netch = 2, complexity = 'complex' },
                shield =      { boneMeal = 7, resin = 2, netch = 1, complexity = 'complex' },
            },
            glassRawPerMetalUnit = 2,
            daedricHearts = {
                simple = 1,
                normal = 1,
                complex = 2,
            },
            ammo = {
                ironIngot = 1,
                steelIngot = 1,
                silverIngot = 1,
                chitin = 1,
                bonemoldBoneMeal = 2,
                bonemoldResin = 1,
                orichalcumIngot = 1,
                rawGlass = 2,
                ebonyIngot = 1,
                daedricEbonyIngot = 1,
                daedricHeart = 1,
                dwarvenIngot = 1,
                adamantiumIngot = 1,
                rawStalhrim = 1,
            },
        },
    },

    debug = {
        -- Development convenience only. Disable for a normal release once
        -- Arcane Flow gets a real acquisition path in the game world.
        grantArcaneFlow = false,

        -- v0.60b temporary ALCH audit.  TD's documented T_*_Drink_* IDs and
        -- conservative OAAB beverage candidates are routed to Food only while
        -- this flag is enabled.  Exact discovered IDs are logged and will be
        -- frozen into the explicit catalog after the audit.
        enableTemporaryAlchAuditRouting = true,
        enableConsumableAlchAudit = true,

        -- v0.90e developer-only canonical ACTOR database dump (NPCs + creatures).
        -- Exact official-only filtering is built from NPC_/CREA record IDs read
        -- directly from Morrowind.esm + Tribunal.esm + Bloodmoon.esm via VFS.
        enableActorDatabaseDump = false,
        actorDatabaseDumpOfficialOnly = true,
        actorDatabaseDumpOfficialMasters = {
            'Morrowind.esm',
            'Tribunal.esm',
            'Bloodmoon.esm',
        },
        actorDatabaseDumpIncludePlayerRecord = false,
        actorDatabaseDumpMasterScanRecordsPerFrame = 1500,
        actorDatabaseDumpBatchSize = 4,
        actorDatabaseDumpChunkSize = 6000,
        actorDatabaseDumpProgressEvery = 250,

        -- v0.90f developer-only audit of official dialogue INFO records that
        -- use a positive Disposition filter. No dialogue is modified.
        enableDialogueDispositionAudit = false,
        dialogueDispositionAuditOfficialMasters = {
            'Morrowind.esm',
            'Tribunal.esm',
            'Bloodmoon.esm',
        },
        dialogueDispositionAuditMasterScanRecordsPerFrame = 2500,
        dialogueDispositionAuditBatchSize = 20,
        dialogueDispositionAuditChunkSize = 2500,
        dialogueDispositionAuditProgressEvery = 100,
        dialogueDispositionAuditNeighbourRadius = 2,

        -- v0.92a one-run raw WEAP/ARMO source dump for safe economy overrides.
        enableEquipmentEconomySourceDump = false,
        equipmentEconomySourceDumpRecordsPerFrame = 2500,
        equipmentEconomySourceDumpChunksPerFrame = 40,
        equipmentEconomySourceDumpChunkSize = 2200,
        equipmentEconomySourceDumpProgressEvery = 250,
    },

    economy = {
        -- Guild referrals are separate from the Speechcraft Fencing perk.
        -- Public Lua faction ranks are one-based. Gold uses the existing
        -- merchant wallet/reset owner; these first values are TEST / NOT FINAL.
        guildFences = {
            enabled=true, factionId='thieves guild', discoveryStage=10,
            topic={ru='Скупщики краденого',en='Fences'},
            guildTopic={ru='Гильдия Воров',en='Thieves Guild'},
            profiles={
                {key='pelagiad',recordId='ladia flarugrius',leaderId='habasi',
                    informantId='drelasa ramothran',minimumRank=2,gold=1000,
                    questId='req_fence_pelagiad'},
                {key='caldera',recordId='elmussa damori',leaderId='aengoth',
                    informantId='shenk',minimumRank=4,gold=2000,
                    questId='req_fence_caldera'},
                {key='telmora',recordId='natesse',leaderId='big helende',
                    informantId='thaeril',minimumRank=6,gold=3000,
                    questId='req_fence_telmora'},
            },
        },
        -- 2026-10-25: reviewed official clothing/jewelry base gold values.
        -- TEST / NOT FINAL. Baked into CLOT by the existing native builder;
        -- inventory, trade and recharge share record.value. No runtime score.
        -- Explicitly includes ten plain garments and Barilzar scripted teleport.
        apparelValues = {
            -- amulet.
            ['amulet of 6th house'] = 1800,
            ['amulet of admonition'] = 2200,
            ['amulet of almsivi intervention'] = 500,
            ['amulet of ashamanu (unique)'] = 1500,
            ['amulet of balyna\'s antidote'] = 1000,
            ['amulet of balyna\'s soothing bal'] = 800,
            ['amulet of divine intervention'] = 500,
            ['amulet of domination'] = 2200,
            ['amulet of far silence'] = 1100,
            ['amulet of frost'] = 1000,
            ['amulet of health'] = 600,
            ['amulet of igniis'] = 1800,
            ['amulet of infectious charm'] = 800,
            ['amulet of levitating'] = 1500,
            ['amulet of light'] = 200,
            ['amulet of locking'] = 400,
            ['amulet of mark'] = 1000,
            ['amulet of mighty blows'] = 1000,
            ['amulet of opening'] = 600,
            ['amulet of recall'] = 1200,
            ['amulet of rest'] = 400,
            ['amulet of shades'] = 1500,
            ['amulet of shadows'] = 3000,
            ['amulet of shield'] = 700,
            ['amulet of silence'] = 700,
            ['amulet of slowfalling'] = 1200,
            ['amulet of spell absorption'] = 1800,
            ['amulet of stamina'] = 300,
            ['amulet of verbosity'] = 600,
            ['amulet of water walking'] = 600,
            ['amulet_agustas_unique'] = 3500,
            ['amulet_gaenor'] = 2500,
            ['amulet_gem_feeding'] = 1800,
            ['amulet_salandas'] = 2200,
            ['amulet_unity_uniq'] = 3000,
            ['amulet_usheeja'] = 1000,
            ['amuletfleshmadewhole_uniq'] = 8000,
            ['artifact_amulet of heartfire'] = 7000,
            ['artifact_amulet of heartheal'] = 7000,
            ['artifact_amulet of heartrime'] = 8500,
            ['artifact_amulet of heartthrum'] = 8500,
            ['balm amulet'] = 800,
            ['blood despair amulet'] = 2000,
            ['bm_amulspd1'] = 6000,
            ['bm_amulstr1'] = 6000,
            ['bone charm'] = 800,
            ['bonebiter charm'] = 700,
            ['clench charm'] = 450,
            ['crimson despair amulet'] = 2000,
            ['doze charm'] = 400,
            ['evil eye charm'] = 300,
            ['exquisite_amulet_arobar1'] = 2500,
            ['fuddle charm'] = 600,
            ['ghost charm'] = 700,
            ['graveward amulet'] = 800,
            ['gripes charm'] = 300,
            ['heart_of_fire'] = 1800,
            ['helseth\'s collar'] = 1800,
            ['hex charm'] = 800,
            ['hlervu_locket_unique'] = 400,
            ['light amulet'] = 200,
            ['linus_iulus_maran amulet'] = 1800,
            ['madstone'] = 2000,
            ['maran amulet'] = 1800,
            ['necromancers_amulet_uniq'] = 10000,
            ['red despair amulet'] = 1600,
            ['sanguineamuletenterprise'] = 4500,
            ['sanguineamuletglibspeech'] = 4000,
            ['sanguineamuletnimblearmor'] = 3500,
            ['silence charm'] = 700,
            ['sleep amulet'] = 800,
            ['soulpinch charm'] = 1400,
            ['spirit charm'] = 600,
            ['st. sotha\'s judgement'] = 1800,
            ['stumble charm'] = 700,
            ['summon ancestor amulet'] = 700,
            ['teeth'] = 1600,
            ['thong'] = 1800,
            ['thunderfall'] = 1800,
            ['woe charm'] = 800,
            ['zenithar_whispers'] = 600,
            -- belt.
            ['artifact_belt_of_heartfire'] = 4500,
            ['belt of balyna\'s soothing balm'] = 800,
            ['belt of charisma'] = 300,
            ['belt of feet of notorgo'] = 1000,
            ['belt of fortitude'] = 1000,
            ['belt of free action'] = 1600,
            ['belt of heartfire'] = 4500,
            ['belt of iron will'] = 800,
            ['belt of jack of trades'] = 1200,
            ['belt of nimbleness'] = 900,
            ['belt of northern knuck knuck'] = 800,
            ['belt of orc\'s strength'] = 1000,
            ['belt of the armor of god'] = 2500,
            ['belt of vigor'] = 300,
            ['belt of wisdom'] = 600,
            ['belt_goval'] = 800,
            ['blood belt'] = 600,
            ['bone guard belt'] = 800,
            ['brawlers_belt'] = 300,
            ['bugharz\'s belt'] = 1000,
            ['champion belt'] = 1000,
            ['extravagant_belt_hf'] = 4500,
            ['father\'s belt'] = 700,
            ['feather belt'] = 500,
            ['first barrier belt'] = 300,
            ['founder\'s belt'] = 2000,
            ['hearth belt'] = 2400,
            ['herder\'s belt'] = 300,
            ['hortatorbelt'] = 1500,
            ['hunter\'s belt'] = 700,
            ['khan belt'] = 1500,
            ['life belt'] = 1600,
            ['linus_iulus_stendarran_belt'] = 2000,
            ['malipu_ataman\'s_belt'] = 2500,
            ['peakstar_belt_unique'] = 2500,
            ['sanguinebeltbalancedarmor'] = 4500,
            ['sanguinebeltdeepbiting'] = 3500,
            ['sanguinebeltdenial'] = 3000,
            ['sanguinebeltfleetness'] = 4000,
            ['sanguinebelthewing'] = 3500,
            ['sanguinebeltimpaling'] = 3500,
            ['sanguinebeltmartialcraft'] = 3000,
            ['sanguinebeltsmiting'] = 3500,
            ['sanguinebeltstolidarmor'] = 4500,
            ['sanguinebeltsureflight'] = 4000,
            ['scamp slinker belt'] = 800,
            ['second barrier belt'] = 700,
            ['seizing'] = 1500,
            ['stendarran belt'] = 2000,
            ['third barrier belt'] = 1000,
            ['watcher\'s belt'] = 300,
            -- left glove.
            ['aryongloveleft'] = 1000,
            ['bitter_hand'] = 800,
            ['black_blindfold_glove'] = 1000,
            ['bm_black_glove_l_s'] = 700,
            ['left_hand_of_zenithar'] = 1000,
            ['left_hand_of_zenithar_en'] = 1000,
            ['sanguinelglovesafekeeping'] = 3500,
            ['zenithar\'s_warning'] = 1800,
            -- pants.
            ['caius_pants'] = 4,
            ['peakstar_pants_unique'] = 40,
            ['tailored_trousers'] = 40,
            -- right glove.
            ['aryongloveright'] = 1200,
            ['bm_black_glove_r_s'] = 1200,
            ['ember hand'] = 800,
            ['ember_hand'] = 800,
            ['extravagant_rt_art_wild'] = 3500,
            ['right_hand_of_zenithar'] = 400,
            ['sanguinerglovehornyfist'] = 3500,
            ['sanguinergloveswiftblade'] = 4000,
            ['zenithar\'s_wiles'] = 1000,
            -- ring.
            ['adusamsi\'s_ring'] = 500,
            ['akatosh ring'] = 4000,
            ['ancestor\'s ring'] = 800,
            ['blind ring'] = 300,
            ['blood ring'] = 8000,
            ['bm_ring_aesliip'] = 4500,
            ['bm_ring_marksman'] = 6500,
            ['caius_ring'] = 1800,
            ['caliginy ring'] = 600,
            ['chameleon ring'] = 600,
            ['cl_ringofregeneration'] = 2500,
            ['cruel flamebolt ring'] = 600,
            ['cruel shardbolt ring'] = 600,
            ['cruel sparkbolt ring'] = 600,
            ['cruel viperbolt ring'] = 600,
            ['crying ring'] = 400,
            ['detect_enchantment_ring'] = 800,
            ['dire flamebolt ring'] = 400,
            ['dire shardbolt ring'] = 400,
            ['dire sparkbolt ring'] = 400,
            ['dire viperbolt ring'] = 400,
            ['distraction ring'] = 350,
            ['expensive_ring_01_hrdt'] = 800,
            ['eye-maze ring'] = 900,
            ['feather ring'] = 650,
            ['fenrick\'s doorjam ring'] = 600,
            ['fighter_ring'] = 900,
            ['firestone'] = 400,
            ['first barrier ring'] = 200,
            ['flamebolt ring'] = 250,
            ['foe-grinder'] = 1500,
            ['foe-quern'] = 500,
            ['hawkshaw ring'] = 300,
            ['heart ring'] = 10000,
            ['heartbite ring'] = 1200,
            ['heartstone'] = 300,
            ['helseth\'s ring'] = 15000,
            ['hoptoad ring'] = 700,
            ['hortatorring'] = 2500,
            ['juicedaw ring'] = 1300,
            ['life ring'] = 600,
            ['lifestone'] = 600,
            ['light ring'] = 200,
            ['mage_ring'] = 1400,
            ['mark_ring'] = 1000,
            ['mazed_band_end'] = 5000,
            ['moon_and_star'] = 12000,
            ['mother\'s ring'] = 800,
            ['murdrum ring'] = 2200,
            ['nuccius_ring'] = 700,
            ['ondusi\'s key'] = 600,
            ['recall_ring'] = 1200,
            ['ring of aversion'] = 1300,
            ['ring of azura'] = 6000,
            ['ring of exhaustion'] = 700,
            ['ring of fire storm'] = 1800,
            ['ring of fireball'] = 800,
            ['ring of fireballs'] = 800,
            ['ring of firefist'] = 1100,
            ['ring of fleabite'] = 300,
            ['ring of hornhand'] = 600,
            ['ring of ice bolts'] = 1100,
            ['ring of ice storm'] = 1800,
            ['ring of icegrip'] = 1100,
            ['ring of ironhand'] = 1000,
            ['ring of knuckle luck'] = 1300,
            ['ring of lightning bolt'] = 1100,
            ['ring of lightning storm'] = 1800,
            ['ring of medusa\'s gaze'] = 2200,
            ['ring of night-eye'] = 700,
            ['ring of nullification'] = 600,
            ['ring of poisonblooms'] = 1000,
            ['ring of shadow form'] = 300,
            ['ring of shockballs'] = 1100,
            ['ring of shocking touch'] = 1200,
            ['ring of sphere of negation'] = 800,
            ['ring of stormhand'] = 1100,
            ['ring of tears'] = 400,
            ['ring of telekinesis_unique'] = 1200,
            ['ring of the black hand'] = 1700,
            ['ring of the five fingers of pai'] = 1800,
            ['ring of toxic cloud'] = 1200,
            ['ring of transcendent wisdom'] = 700,
            ['ring of transfiguring wisdom'] = 1000,
            ['ring of vampire\'s kiss'] = 800,
            ['ring of wildfire'] = 1000,
            ['ring of wizard\'s fire'] = 700,
            ['ring of wounds'] = 300,
            ['ring_blackjinx_uniq'] = 3500,
            ['ring_dahrkmezalf_uniq'] = 2500,
            ['ring_denstagmer_unique'] = 8000,
            ['ring_equity_uniq'] = 7000,
            ['ring_fathasa_unique'] = 3000,
            ['ring_keley'] = 200,
            ['ring_khajiit_unique'] = 8000,
            ['ring_marara_unique'] = 7000,
            ['ring_mentor_unique'] = 8000,
            ['ring_phynaster_unique'] = 10000,
            ['ring_shashev_unique'] = 6500,
            ['ring_surrounding_unique'] = 6000,
            ['ring_vampiric_unique'] = 18000,
            ['ring_warlock_unique'] = 15000,
            ['ring_wind_unique'] = 6500,
            ['sacrifice ring'] = 1200,
            ['sanguineringfluidevasion'] = 3000,
            ['sanguineringgoldenw'] = 4000,
            ['sanguineringgreenw'] = 4000,
            ['sanguineringredw'] = 4000,
            ['sanguineringsilverw'] = 4000,
            ['sanguineringsublimew'] = 3500,
            ['sanguineringtranscendw'] = 4000,
            ['sanguineringtransfigurw'] = 3500,
            ['sanguineringunseenw'] = 4000,
            ['second barrier ring'] = 400,
            ['septim ring'] = 3500,
            ['shadowmask ring'] = 1800,
            ['shadowweave ring'] = 1400,
            ['shame ring'] = 400,
            ['shardbolt ring'] = 250,
            ['sheogorath\'s signet ring'] = 6500,
            ['soul ring'] = 6000,
            ['sparkbolt ring'] = 250,
            ['spiritstrike ring'] = 1400,
            ['st. felm\'s fire'] = 2200,
            ['thief_ring'] = 1000,
            ['third barrier ring'] = 600,
            ['variner\'s ring'] = 2500,
            ['viperbolt ring'] = 250,
            ['warden\'s ring'] = 2200,
            ['wild sty ring'] = 900,
            ['witch charm'] = 700,
            -- robe.
            ['adusamsi\'s_robe'] = 2400,
            ['bm_nordic01_robe_whitewalk'] = 3000,
            ['exquisite_robe_drake\'s pride'] = 4000,
            ['extravagant_robe_01_red'] = 1800,
            ['extravagant_robe_02_elanande'] = 2200,
            ['flameeater robe'] = 2000,
            ['flameguard robe'] = 1200,
            ['flamemirror robe'] = 1800,
            ['frosteater robe'] = 2000,
            ['frostguard robe'] = 1200,
            ['frostmirror robe'] = 1800,
            ['hort_ledd_robe_unique'] = 5000,
            ['hortatorrobe'] = 2500,
            ['magickguard robe'] = 1500,
            ['mantle of woe'] = 12000,
            ['poisoneater robe'] = 2000,
            ['poisonguard robe'] = 1200,
            ['poisonmirror robe'] = 1800,
            ['robe of burdens'] = 1500,
            ['robe of st roris'] = 5000,
            ['robe of trials'] = 1400,
            ['robe_lich_unique'] = 16000,
            ['robe_lich_unique_x'] = 16000,
            ['robe_of_erur_dan'] = 3500,
            ['shockeater robe'] = 2000,
            ['shockguard robe'] = 1200,
            ['shockmirror robe'] = 1800,
            ['veloth\'s robe'] = 1700,
            ['weeping robe'] = 2200,
            -- shirt.
            ['caius_shirt'] = 4,
            ['expensive_shirt_hair'] = 100,
            ['maras_blouse'] = 400,
            ['restoration_shirt'] = 4,
            ['zenithar_frock'] = 150,
            -- shoes.
            ['common_shoes_02_surefeet'] = 700,
            ['sanguineshoesleaping'] = 4000,
            ['sanguineshoesstalking'] = 5000,
            ['sarandas_shoes_2'] = 240,
            ['shoes of st. rilms'] = 2000,
            ['shoes_of_conviction'] = 1000,
            -- skirt.
            ['maras_skirt'] = 400,
        },

        -- v0.94a+: Requiem merchant stock + barter-gold authority + Merchant investment.
        -- v0.96z81dl begins the objective equipment RequiemValue migration with
        -- standard armor families; unsupported/non-set equipment still falls back
        -- to its native record value until its dedicated balance pass.
        enabled = true,
        debugLogging = true,
        testBootstrap = {
            enabled = false, -- v0.95a: superseded by focused Speechcraft overhaul harness
            speechcraft = 100,
            perkPoints = 4,
            gold = 10000,
            items = {
                { recordId = 'steel longsword', count = 1 },
                { recordId = 'iron_cuirass', count = 1 },
                { recordId = 'ingred_bread_01', count = 2 },
            },
            -- Marks the granted Steel Longsword as stolen in Inventory Extender's
            -- own stolen-item ledger without committing an actual crime. Fargoth is
            -- deliberately not the barter test merchant, so Fencing can be tested
            -- without triggering the original-owner confiscation rule.
            stolenTest = {
                enabled = false, -- v0.96z81az: retired Speechcraft inventory fixture
                recordId = 'steel longsword',
                count = 1,
                victimRecordId = 'fargoth',
            },
        },
        -- v0.96z75c focused merchant-ownership harness. The granted item is
        -- intentionally a normal barterable object: sell it to any NPC merchant,
        -- then verify OWNERSHIP_ASSIGNED in the log (or steal it back later).
        ownershipTestBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            delaySeconds = 3.5,
            recordId = 'common_ring_01',
            count = 1,
        },

        -- 2026-10-26 TEST / NOT FINAL: reviewed magical armor and Auriel values.
        -- These override ordinary physical bases after family/model inheritance.
        -- Native AODT prices are baked from this same owner; no live effect scoring.
        armorValues = {
            ["ebony_shield_auriel"] = 4500, -- Rare plain shield, no magical payload.
            ["ebony_shield_auriel_x"] = 4500,
            ["azura's servant"] = 7500,
            ["blessed_shield"] = 1400,
            ["blessed_tower_shield"] = 1450,
            ["blood_feast_shield"] = 3000,
            ["bloodworm_helm_unique"] = 6000,
            ["bloodworm_helm_unique_x"] = 6000,
            ["bm bear helmet eddard"] = 3000,
            ["bm bear helmet_ber"] = 3500,
            ["bm wolf helmet_heartfang"] = 3000,
            ["bonedancer gauntlet"] = 1400,
            ["boneweave gauntlet"] = 1100,
            ["boots of blinding speed[unique]"] = 3000,
            ["boots of blinding speed_x"] = 3000,
            ["boots_apostle_unique"] = 5000,
            ["boots_apostle_unique_x"] = 5000,
            ["cephalopod_helm_htnk"] = 2500,
            ["chest of fire"] = 800,
            ["conoon_chodala_boots_unique"] = 2500,
            ["cuirass_savior_unique"] = 10000,
            ["cuirass_savior_unique_x"] = 10000,
            ["daedric_cuirass_htab"] = 7000,
            ["daedric_greaves_htab"] = 4750,
            ["daedric_helm_clavicusvile"] = 9000,
            ["darksun_shield_unique"] = 5000,
            ["demon cephalopod"] = 2000,
            ["demon helm"] = 2000,
            ["demon mole crab"] = 2000,
            ["devil cephalopod helm"] = 3000,
            ["devil helm"] = 3000,
            ["devil mole crab helm"] = 3000,
            ["dragonbone_cuirass_unique"] = 12000,
            ["dragonbone_cuirass_unique_x"] = 12000,
            ["dreugh_cuirass_ttrm"] = 1500,
            ["dwemer_boots of flying"] = 1200,
            ["ebon_plate_cuirass_unique"] = 15000,
            ["ebon_plate_cuirass_unique_x"] = 15000,
            ["ebony_cuirass_soscean"] = 5000,
            ["erur_dan_cuirass_unique"] = 3000,
            ["feather_shield"] = 700,
            ["fiend helm"] = 2500,
            ["gauntlet _horny_fist_l"] = 500,
            ["gauntlet_fists_l_unique"] = 4500,
            ["gauntlet_fists_r_unique"] = 4500,
            ["gauntlet_horny_fist_r"] = 500,
            ["gauntlet_of_glory_left"] = 1500,
            ["gauntlet_of_glory_right"] = 1500,
            ["goblin_shield_durgok_uni"] = 1000,
            ["heart wall"] = 1500,
            ["helm of holy fire"] = 2000,
            ["helm of wounding"] = 1000,
            ["helm_bearclaw_unique"] = 8000,
            ["helm_bearclaw_unique_x"] = 8000,
            ["holy_shield"] = 750,
            ["holy_tower_shield"] = 800,
            ["icecap_unique"] = 2000,
            ["imperial_helm_frald_uniq"] = 2000,
            ["indoril_almalexia_boots"] = 2200,
            ["indoril_almalexia_cuirass"] = 4200,
            ["indoril_almalexia_gauntlet_l"] = 1500,
            ["indoril_almalexia_gauntlet_r"] = 1750,
            ["indoril_almalexia_greaves"] = 2700,
            ["indoril_almalexia_helmet"] = 2000,
            ["indoril_almalexia_shield"] = 4500,
            ["lbonemold brace of horny fist"] = 450,
            ["left cloth horny fist bracer"] = 350,
            ["left gauntlet of the horny fist"] = 650,
            ["left_horny_fist_gauntlet"] = 350,
            ["lords_cuirass_unique"] = 12000,
            ["lords_cuirass_unique_x"] = 12000,
            ["merisan helm"] = 600,
            ["merisan_cuirass"] = 700,
            ["mountain spirit"] = 1500,
            ["rbonemold bracer of horny fist"] = 450,
            ["right cloth horny fist bracer"] = 350,
            ["right gauntlet of horny fist"] = 650,
            ["right horny fist gauntlet"] = 350,
            ["saint's shield"] = 4500,
            ["shadow_shield"] = 2000,
            ["shield of the undaunted"] = 2500,
            ["shield of wounds"] = 900,
            ["shield_of_light"] = 900,
            ["silver_helm_uvenim"] = 1000,
            ["slave_bracer_left"] = 5,
            ["slave_bracer_right"] = 5,
            ["spell_breaker_unique"] = 12000,
            ["spell_breaker_unique_x"] = 12000,
            ["spirit of indoril"] = 1300,
            ["storm helm"] = 700,
            ["succour of indoril"] = 2000,
            ["tenpaceboots"] = 7000,
            ["tenpaceboots_x"] = 7000,
            ["the_chiding_cuirass"] = 700,
            ["towershield_eleidon_unique"] = 15000,
            ["towershield_eleidon_unique_x"] = 15000,
            ["velothian shield"] = 600,
            ["velothian_helm"] = 800,
            ["velothis_shield"] = 700,
            ["veloths_shield"] = 600,
            ["veloths_tower_shield"] = 600,
            ["wolfwalkers"] = 3000,
            ["wraithguard"] = 15000,
            ["wraithguard_jury_rig"] = 15000,
        },

        -- v0.96z81dl: standard armor economy / mass targets. `armorSetValue`
        -- is the objective RequiemValue of a complete ordinary set WITHOUT a
        -- shield. It is deliberately independent from merchant Speechcraft price
        -- multipliers and item condition. Values explicitly agreed earlier are
        -- retained; newly-added families fill the same ladder.
        armorSetValue = {
            netch = 180,
            nordic_fur = 180,
            chitin = 250,
            morag_tong = 400,
            wolf_armor = 500,
            dark_brotherhood = 750,
            snow_wolf_armor = 900,
            dreugh = 1200,
            glass = 6000,

            bear_armor = 500,
            bonemold = 900,
            orcish = 2400,
            snow_bear_armor = 1800,
            adamantium = 4000,
            indoril = 3000,
            stalhrim = 7000,
            royal_guard = 6000,

            iron = 700,
            steel = 1000,
            dwemer = 1500,
            nordic = 1500,
            ebony = 8000,
            her_hand = 10000,
            daedric = 15000,
        },

        -- Desired raw/logical weight of a complete standard set WITHOUT a
        -- shield. Requiem's armor-weight model already makes this value feed
        -- movement, swimming, fatigue, spell mass penalties and IE display.
        armorSetWeight = {
            netch = 12,
            nordic_fur = 12,
            chitin = 15,
            morag_tong = 16,
            wolf_armor = 18,
            dark_brotherhood = 14,
            snow_wolf_armor = 20,
            dreugh = 22,
            glass = 24,

            bear_armor = 30,
            bonemold = 35,
            orcish = 40,
            snow_bear_armor = 38,
            adamantium = 45,
            indoril = 42,
            stalhrim = 50,
            royal_guard = 48,

            iron = 50,
            steel = 55,
            dwemer = 70,
            nordic = 55,
            ebony = 75,
            her_hand = 80,
            daedric = 90,
        },

        -- Objective value allocation inside one complete set. Hands may be
        -- represented by gauntlets OR bracers; both alternatives use the same
        -- 7.5% share. Shields are additional to the 100% no-shield set value.
        armorSlotShare = {
            cuirass = 0.35, greaves = 0.20, helmet = 0.10, boots = 0.10,
            leftPauldron = 0.05, rightPauldron = 0.05,
            leftGauntlet = 0.075, rightGauntlet = 0.075,
            leftBracer = 0.075, rightBracer = 0.075,
        },
        armorShieldValueShare = {
            buckler = 0.15,
            shield = 0.25,
            tower = 0.30,
        },

        -- v0.96z81dm: shield mass is additional to the no-shield set mass.
        -- Bucklers stay compact, ordinary shields are substantial, and tower
        -- shields are deliberately costly for movement/swimming/fatigue.
        armorShieldWeightShare = {
            buckler = 0.12,
            shield = 0.20,
            tower = 0.28,
        },

        -- v0.96z81dm: weight/value for armor that is not represented by one of
        -- the complete ordinary families above. `setValue` / `setWeight` mean
        -- "equivalent complete no-shield set" and are allocated by the same
        -- slot rules. `value` / `weight` are direct per-record overrides for
        -- artifacts and intentionally unusual single items.
        armorSpecialEconomy = {
            -- Ordinary incomplete / faction / regional families.
            imperialSteel       = { setValue = 1000,  setWeight = 55 },
            imperialChain       = { setValue = 550,  setWeight = 32 },
            imperialStudded     = { setValue = 220,  setWeight = 13 },
            imperialNewtscale   = { setValue = 300,  setWeight = 15 },
            imperialSilver      = { setValue = 1800, setWeight = 60 },
            imperialDragonscale = { setValue = 1800, setWeight = 38 },
            imperialTemplar     = { setValue = 1200, setWeight = 60 },
            trollbone           = { setValue = 1200, setWeight = 50 },
            nordicIron          = { setValue = 800,  setWeight = 52 },
            nordicRingmail      = { setValue = 550,  setWeight = 30 },
            basicLeather        = { setValue = 180,  setWeight = 12 },
            colovianFur         = { setValue = 180,  setWeight = 12 },
            telvanniCephalopod  = { setValue = 300,  setWeight = 15 },
            telvanniMoleCrab    = { setValue = 220,  setWeight = 14 },
            velothianChitin     = { setValue = 250,  setWeight = 15 },
            velothianSteel      = { setValue = 650,  setWeight = 55 },
            velothianNetch      = { setValue = 180,  setWeight = 12 },
            goblinShield        = { value = 50,   weight = 8.0 },
            slaveBracer         = { value = 5,    weight = 3.0 },
            dukesGuard          = { setValue = 1200, setWeight = 60 },
            redoranMaster       = { value = 500,  weight = 5.0 },
            dustAdept           = { value = 100,  weight = 1.5 },
            gondolier           = { value = 10,   weight = 0.5 },
            imperialSilverHelm  = { setValue = 1800, setWeight = 60 },
            rieklingShield      = { value = 40,   weight = 5.0 },

            -- Named artifacts / major uniques. Direct values intentionally
            -- include rarity/enchantment value instead of pricing only raw AR.
            artifactApostleBoots  = { value = 2500,  weight = 2.0 },
            artifactTenPaceBoots  = { value = 3500,  weight = 2.0 },
            artifactSaviorsHide   = { value = 6000,  weight = 7.0 },
            artifactBlindingSpeed = { value = 3000,  weight = 1.0 },
            uniqueConoonBoots     = { value = 750,   weight = 1.5 },
            artifactEbonyMail     = { value = 12000, weight = 20.0 },
            artifactDragonbone    = { value = 10000, weight = 20.0 },
            artifactLordsMail     = { value = 12000, weight = 19.0 },
            artifactRandagulf     = { value = 4500,  weight = 3.0 },
            artifactWraithguard   = { value = 15000, weight = 4.0 },
            artifactBearclaw      = { value = 6000,  weight = 6.0 },
            artifactClavicus      = { value = 8000,  weight = 9.0 },
            artifactAurielShield  = { value = 8000,  weight = 18.0 },
            artifactEleidonWard   = { value = 10000, weight = 16.5 },
            artifactSpellBreaker  = { value = 7500,  weight = 17.5 },
            artifactBloodworm     = { value = 2500,  weight = 5.0 },
            uniqueAzurasServant   = { value = 10000, weight = 18.0 },
            uniqueSaintShield     = { value = 5000,  weight = 15.0 },
            uniqueDwemerBattleShield = { value = 1000, weight = 14.0 },

            -- Lesser named/enchanted items keep the material family's mass but
            -- receive a modest objective-value premium.
            chitinUniqueGauntlet = { value = 400, weight = 0.75 },
            bonemoldUnique       = { setValue = 1500,  setWeight = 35 },
            ebonyUnique          = { setValue = 10000, setWeight = 75 },
            daedricUnique        = { setValue = 18000, setWeight = 90 },
            dwemerUnique         = { setValue = 2500,  setWeight = 70 },
        },

        -- Weight uses a more physical distribution than value: pauldrons are
        -- heavier than hand pieces. This sums to 100% without a shield.
        armorWeightSlotShare = {
            cuirass = 0.35, greaves = 0.20, helmet = 0.10, boots = 0.10,
            leftPauldron = 0.075, rightPauldron = 0.075,
            leftGauntlet = 0.05, rightGauntlet = 0.05,
            leftBracer = 0.05, rightBracer = 0.05,
        },
        -- v0.96z81dq: ordinary weapon logical mass + objective RequiemValue.
        -- Steel is the reference material. Construction determines most of the
        -- mass; material determines a secondary density multiplier. Objective
        -- value is intentionally much more material-sensitive and is independent
        -- from item condition/durability and merchant Speechcraft multipliers.
        weaponEconomy = {
            enabled = true,

            -- Steel-reference mass by construction/profile. Launchers use their
            -- explicit Light/Heavy class; ammunition/thrown weapons are separate.
            baseWeight = {
                dagger1H = 1.5, tanto1H = 2.0, shortsword1H = 3.5, wakizashi1H = 4.0, shortBlade1H = 3.5,
                straightSword1H = 7.5, broadsword1H = 8.5, sabre1H = 6.5, katana1H = 7.0, longBlade1H = 7.5,
                axe1H = 9.0, club1H = 6.0, mace1H = 10.0, blunt1H = 10.0,
                claymore2H = 15.0, daiKatana2H = 14.0, longBlade2H = 15.0,
                axe2H = 18.0, warhammer2H = 22.0, staff2H = 8.0, spear2H = 7.0, halberd2H = 12.0,
                thrown = 0.35, arrow = 0.10, bolt = 0.15,
                bowLight = 5.0, bowHeavy = 8.0, crossbowLight = 10.0, crossbowHeavy = 14.0,
            },

            -- Steel-reference objective value by construction. This is not a
            -- merchant price; barter applies its own Speechcraft multipliers.
            baseValue = {
                dagger1H = 45, tanto1H = 55, shortsword1H = 70, wakizashi1H = 80, shortBlade1H = 70,
                straightSword1H = 120, broadsword1H = 130, sabre1H = 125, katana1H = 150, longBlade1H = 120,
                axe1H = 140, club1H = 60, mace1H = 160, blunt1H = 160,
                claymore2H = 240, daiKatana2H = 280, longBlade2H = 240,
                axe2H = 260, warhammer2H = 300, staff2H = 180, spear2H = 160, halberd2H = 220,
                thrown = 20, arrow = 2, bolt = 3,
                bowLight = 140, bowHeavy = 200, crossbowLight = 220, crossbowHeavy = 300,
            },

            -- Relative physical density / construction burden. Glass and organic
            -- materials are light; Dwemer/Daedric remain deliberately cumbersome.
            materialWeightMultiplier = {
                flesh = 0.70, corkbulb = 0.35, wood = 0.55, netch = 0.50, chitin = 0.55, bone = 0.70,
                bonemold = 0.75, iron = 1.10, dreugh = 0.80, silver = 1.15, steel = 1.00, nordic = 0.95,
                dwemer = 1.25, orcish = 1.15, glass = 0.65, adamantium = 0.85, ebony = 1.15,
                stalhrim = 0.90, daedric = 1.25, basic = 1.00,
            },

            -- Material rarity/value follows the already-approved armor economy
            -- ladder rather than raw damage alone. Silver carries a premium for
            -- its special-purpose utility even though its raw damage tier is low.
            materialValueMultiplier = {
                flesh = 0.08, corkbulb = 0.10, wood = 0.20, netch = 0.25, chitin = 0.35, bone = 0.35,
                bonemold = 0.50, iron = 0.85, dreugh = 1.20, silver = 1.40, steel = 1.00, nordic = 2.00,
                dwemer = 2.30, orcish = 3.50, glass = 9.00, adamantium = 6.00, ebony = 12.00,
                stalhrim = 11.00, daedric = 22.00, basic = 0.65,
            },

            -- Presentation rounding only. Weight remains precise enough for
            -- fatigue/movement calculations; value is kept readable in 5-gold steps.
            weightStep = 0.05,
            valueStep = 5,
        },

        -- v0.96z81dr: named unique + artifact weapon physical/economy layer.
        -- Values are relative to the ordinary construction/material ladder above.
        -- Enchantment magnitude is NOT included in physical damage; objective
        -- RequiemValue does include a rarity/uniqueness premium.
        weaponUniqueBalance = {
            enabled = true,
            namedUniqueDamageMultiplier = 1.05,
            artifactDamageMultiplier = 1.15,
            namedUniqueValueMultiplier = 2.00,
            artifactValueMultiplier = 4.00,
            namedUniqueMinimumValue = 150,
            artifactMinimumValue = 1000,
            weightMultiplier = 1.00,
            weightStep = 0.05,
            valueStep = 5,
            damageStep = 0.5,

            -- Only genuinely exceptional physical designs need explicit tuning.
            -- Everything else inherits its construction + material baseline and
            -- the default named/artifact premium above.
            overrides = {
                ['cleaverstfelms'] = { damageMultiplier = 1.10, value = 3000 },
                ['axe_queen_of_bats_unique'] = { damageMultiplier = 1.10, value = 3500 },
                ['mace of molag bal_unique'] = { damageMultiplier = 1.15, value = 12000 },
                ['daedric_scourge_unique'] = { damageMultiplier = 1.15, value = 10000 },
                ['warhammer_crusher_unique'] = { damageMultiplier = 1.15, weight = reviewedUniqueMelee.byKey.skullcrusher.weight, value = 12000 },
                ['sunder'] = { damageMultiplier = 1.25, value = 15000 },
                ['crosierstllothis'] = { damageMultiplier = 1.10, value = 4000 },
                ['staff_hasedoki_unique'] = { damageMultiplier = 1.05, value = 9000 },
                ['staff_magnus_unique'] = { damageMultiplier = 1.05, value = 10000 },
                ['dwarven_hammer_volendrung'] = { damageMultiplier = 1.20, value = 14000 },
                ['ebony_bow_auriel'] = { damageMultiplier = 1.15, value = 12000 },
                ['longbow_shadows_unique'] = { damageMultiplier = 1.10, value = 10000 },
                -- Reviewed bow economy: price-only for these non-artifact records.
                ['demon longbow'] = { value = 1500 },
                ['devil longbow'] = { value = 1500 },
                ['fiend longbow'] = { value = 1500 },
                ['shortbow of sanguine sureflight'] = { value = 2500 },
                ['katana_goldbrand_unique'] = { damageMultiplier = 1.20, value = 12000 },
                ['katana_bluebrand_unique'] = { damageMultiplier = 1.30, value = 15000 },
                ['claymore_chrysamere_unique'] = { damageMultiplier = 1.20, value = 15000 },
                ['daedric_crescent_unique'] = { damageMultiplier = 1.15, value = 14000 },
                ['claymore_iceblade_unique'] = { damageMultiplier = 1.15, value = 10000 },
                ['longsword_umbra_unique'] = { damageMultiplier = 1.20, value = 12000 },
                ['dagger_fang_unique'] = { damageMultiplier = 1.15, value = 6000 },
                ['fork_horripilation_unique'] = { damageMultiplier = 0.25, weight = 0.5, value = 1000 },
                ['keening'] = { damageMultiplier = 1.25, weight = 2.0, value = 15000 },
                ["mehrunes'_razor_unique"] = { damageMultiplier = 1.10, value = 12000 },
                ['spear_mercy_unique'] = { damageMultiplier = 1.15, value = 14000 },
                ['daedric warhammer_ttgd'] = { damageMultiplier = 1.10, value = 10000 },
                ['mace of slurring'] = { damageMultiplier = 1.05, value = 4000 },
                ['stendar_hammer_unique'] = { damageMultiplier = 1.25, weight = 100.0, value = 12000 },
                ['sword of almalexia'] = { damageMultiplier = 1.25, value = 15000 },
                ['bladepiece_01'] = { damageMultiplier = 0.70, value = 1000 },
                ['nerevarblade_01'] = { damageMultiplier = 1.30, value = 16000 },
                ['nerevarblade_01_flame'] = { damageMultiplier = 1.30, value = 16000 },
                ['bipolar blade'] = { damageMultiplier = 1.15, value = 6000 },
                ['glass dagger_symmachus_unique'] = { damageMultiplier = 1.10, value = 5000 },
                ['bm_mace_aevar_uni'] = { damageMultiplier = 1.20, value = 10000 },
                ['bm_hunterspear_unique'] = { damageMultiplier = 1.15, value = 12000 },

                -- Strong named uniques that are not formal museum artifacts.
                ['bonebiter_bow_unique'] = { damageMultiplier = 1.10, value = 1500 },
                ['cloudcleaver_unique'] = { damageMultiplier = 1.10 },
                ['conoon_chodala_axe_unique'] = { damageMultiplier = 1.10 },
                ['lightofday_unique'] = { damageMultiplier = 1.10 },
                ['bm ice longsword_fg_unique'] = { damageMultiplier = 1.10 },
                ['bm_axe_heartfang_unique'] = { damageMultiplier = 1.10 },
                ['bm_hunter_battleaxe_unique'] = { damageMultiplier = 1.10 },
                ['widowmaker_unique'] = { damageMultiplier = 1.10 },
                ['rusty_dagger_unique'] = { damageMultiplier = 0.70 },
            },
        },

        -- v0.93c Requiem merchant stock authority. Only records that were
        -- originally native restocking stacks can enter Base Stock. Ordinary
        -- positive stock stays finite. Player-sold goods are separate Buyback.
        restock = {
            enabled = true,
            debugLogging = true,

            -- Base-stock refill delays, in in-game days.
            massGoodsDays = 3.0,
            equipmentDays = 7.0,
            rareGoodsDays = 14.0,
            defaultDays = 7.0,

            -- v0.93c TYPE-FIRST classifier. Value is only a secondary signal
            -- *inside* a type; there is deliberately no global `value >= X => rare`.
            potionEquipmentValueThreshold = 100,
            potionRareValueThreshold = 500,
            scrollEquipmentValueThreshold = 100,
            scrollRareValueThreshold = 500,
            ingredientRareValueThreshold = 250,
            valuableResourceRareValueThreshold = 200,
            equipmentRareValueThreshold = 2000,
            apparatusRareValueThreshold = 500,
            miscRareValueThreshold = 500,

            -- Enchanted ordinary equipment is scarce, but it still restocks in
            -- 14 days when the source record was genuinely a native restock stack.
            enchantedEquipmentIsRare = true,

            -- Safety net for quest/special records whose record IDs explicitly
            -- identify them as unique. This is not used for material/class logic.
            uniqueIdSafetyNet = true,

            -- Human-curated overrides are authoritative and intentionally live in
            -- balance_config. Values: 'mass', 'equipment', 'rare', or 'finite'.
            tierOverrides = {
                ['ingred_raw_ebony_01'] = 'rare',
                ['ingred_raw_glass_01'] = 'rare',
                ['ingred_diamond_01'] = 'rare',
                ['ingred_vampire_dust_01'] = 'rare',
                ['ingred_daedra_skin_01'] = 'rare',
                ['ingred_daedras_heart_01'] = 'rare',
            },

            -- Explicit hard deny-list for any future record that must never
            -- cyclically restock even if another plugin makes it a restock stack.
            neverRestockRecordIds = {
                -- ['some_quest_record'] = true,
            },

            -- Goods sold by the player remain in merchant inventory as a distinct
            -- buyback pool, then leave circulation. This never grows base restock.
            buybackDays = 3.0,

            -- v0.94a: Requiem owns ordinary NPC merchant barter gold as well.
            -- Creature merchants remain native/unmanaged. A transaction schedules
            -- a reset to baseGold + permanent investment after this many game hours.
            manageMerchantGold = true,
            goldResetHours = 24.0,

            -- Developer diagnostics / startup harness.
            testBootstrap = false, -- v0.95a: restock is confirmed; avoid polluting Speechcraft test setup
        },

        trade = {
            -- Haggling is the gate for Speechcraft-based price scaling. Without
            -- it, Speechcraft gives no barter-price benefit and maxFactor is used.
            minFactor = 1.50,
            maxFactor = 2.50,
            speechcraftMin = 0.0,
            speechcraftMax = 100.0,

            -- Current disposition may modify the deal, but Personality is never
            -- read here. Personality affects trade only indirectly insofar as it
            -- established the NPC's initial disposition elsewhere.
            dispositionNeutral = 50.0,
            dispositionMaxAdjustment = 0.10,

            -- Price direction is reciprocal before magical barter bonuses:
            -- buy = Value * factor; sell = Value / factor.
            minimumTransactionPrice = 1,
            deterministicHaggle = true,

            -- v0.95a: Skyrim/Requiem-style Fortify Barter is a direct percentage
            -- improvement layered after the normal Speechcraft/disposition deal.
            -- Keep the familiar Skyrim hard floors so stacked magic can never
            -- create buy-low/sell-high arbitrage: buy >= 105% of base value and
            -- sell <= 100% of base value.
            fortifyBarterMaxPercent = 50.0,
            fortifyBarterBuyFloorMultiplier = 1.05,
            fortifyBarterSellCeilingMultiplier = 1.00,

            -- v0.92n manual +/- haggling. These are EXTRA concessions on top of
            -- the already-improved v0.92m merchant offer, so the range stays small.
            manualMaxConcession = 0.10,            -- Speechcraft 100 => +10% room
            manualDispositionConcession = 0.025,  -- Disposition 0..100 => about -2.5..+2.5%
            manualAbsoluteMaxConcession = 0.125,  -- hard cap after all bonuses

            -- If a mixed barter deal nets close to zero, use at least 25% of
            -- gross buy+sell value as the denominator for overreach.
            mixedDealScaleFloor = 0.25,

            -- Outcome bands are measured beyond the merchant's current allowed
            -- concession. Example: if limit=6%, <=8 counter, <=12 reject,
            -- <=18 rude, >18 insult.
            counterMargin = 0.02,
            rejectMargin = 0.06,
            rudeMargin = 0.12,

            -- Persistent consequences for pushing too far.
            rudeDispositionPenalty = 5,
            insultDispositionPenalty = 12,
            rudeIrritationAdd = 1,
            insultIrritationAdd = 3,
            maxIrritation = 5,
            irritationConcessionPenalty = 0.01,
            irritationDurationHours = 24.0,
            insultLockHours = 24.0,

            -- v0.92r Speechcraft progression from completed commerce.
            -- No per-merchant/day cap: the buy/sell spread is the economic cost
            -- of repeatedly trading for progression.
            xp = {
                valuePerXp = 500.0,       -- gross base basket value per 1 raw use XP
                maxBaseXp = 1.00,         -- per completed transaction
                manualBonusMin = 0.25,    -- any accepted player-favorable haggle
                manualBonusMax = 0.50,    -- offer at the merchant's concession edge
                counterAcceptedBonus = 0.50,
            },
        },
    },

    speechcraft = {
        enabled = true,
        debugLogging = true,

        -- v0.95a: native Admire/Intimidate/Taunt/Bribe is retired as gameplay.
        -- OpenMW 0.51 hardcodes the persuasion modal inside DialogueWindow and
        -- exposes no hook to hide it safely, so the row can remain visible; any
        -- native persuasion result is rolled back and grants no Requiem XP.
        -- Social gameplay is resolved only through authored/generated dialogue checks.
        disableVanillaPersuasionMenu = true,

        -- Effective check Speech = base Requiem Speechcraft + Silver Tongue bonus
        -- + Fortify Speech magic. The underlying skill remains untouched.
        socialCheckMaxEffectiveSpeech = 150.0,

        moonAndStar = {
            enchantmentId = 'moon_and_star_en',
            dialogueCheckBonus = 30.0,
            dispositionBonus = 30.0,
        },

        overhaulTest = {
            enabled = false, -- v0.96b: old Speechcraft inventory test harness retired
            speechcraft = 25,
            perkPoints = 2,
            gold = 5000,
            grantMoonAndStar = true,
        },

        persuade = {
            baseRequired = 15.0,
            dispositionGapMultiplier = 1.25,
            npcSpeechcraftMultiplier = 0.15,
            npcSpeechcraftNeutral = 40.0,
            minRequired = 15.0,
            maxRequired = 100.0,
        },

        intimidate = {
            playerSpeechcraftWeight = 0.65,
            playerStrengthWeight = 0.20,
            playerCombatThreatWeight = 0.15,
            baseRequired = 10.0,
            dispositionGapMultiplier = 0.75,
            npcCombatThreatMultiplier = 0.20,
            npcSpeechcraftMultiplier = 0.10,
            npcFightMultiplier = 0.10,
            npcFleeMultiplier = -0.10,
        },

        bribe = {
            baseGold = 50.0,
            dispositionGapGold = 5.0,
            npcLevelGold = 2.0,
            playerSpeechcraftDiscount = 1.0,
            minimumGold = 10,
            roundTo = 10,
        },

        xp = {
            persuade = 1.00,
            intimidate = 0.85,
            bribe = 0.50,
        },

        mass = {
            enabled = true,
            startupTest = false,
            languageAddon = 'Requiem_RU.omwaddon',
            generatedBarriers = 4821,
            excludedRelationshipTierInfos = 88,
            disabledByKnownOverrides = 56,
            excludedRelationshipTopics = 35,
        },

        pilot = {
            enabled = false,
            startupTest = false,
            testSpeechcraft = 60,
            testGold = 1000,
            testBaseDisposition = 20,
        },
    },

    leveling = {
        skillCap = 100,
        bookSkillXp = 20.0,
        -- One shared paid-training allowance per actual character level.
        maxTrainingLessonsPerLevel = 5,

        learning = {
            other = 1.00,
            minor = 1.20,
            major = 1.40,
            specializationBonus = 0.15,
        },

        -- Each Character Level grants two Attribute points, but a single
        -- Attribute may receive at most +1 from each level.
        attributePointsPerLevel = 2,
        maxAttributeIncreasePerLevel = 1,
        perkPointsPerLevel = 1,

        -- Offline NPC sheets share the point budgets and starting resource formulas.
        -- Their class weights live in balance_config_npc_progression.lua.
        resourceChoicesPerLevel = 1,
        resourcePointsPerInvestment = 5.0,

        levelXp = {
            curveMultiplier = 1.5,
            base = 75.0,
            perLevel = 25.0,
        },
    },

    chargen = {
        startingSpells = { choicesPerSchool = 1, rank = 'novice' },
        -- Bypass profile: continuous gameplay time before silent confirmation.
        -- The idle state poll can add up to one polling interval (~0.5 s).
        profileOpenDelaySeconds = 1.0,
        -- Native ClassRecord remains vanilla 5+5 for engine/dialogue compatibility.
        -- The actual Requiem class is configurable and is applied after chargen.
        class = {
            majorSkillCount = 3,
            minorSkillCount = 1,
            favoredAttributeCount = 2,
        },

        skills = {
            base = 5,
            majorBonus = 20,
            minorBonus = 10,
            specializationBonus = 5,
        },

        -- Favored Attributes are a meaningful but compact chargen bonus.
        favoredAttributeBonus = 5,

        -- Developer-facing mirror of the actual RACE/RADT records stored in
        -- Requiem_RU.omwaddon and Requiem_EN.omwaddon. The addon records are
        -- authoritative at runtime; keep this table in sync when rebuilding
        -- the localized addons.
        racialStartingAttributes = {
            ['redguard'] = { strength = 35, endurance = 35, agility = 30, speed = 30, intelligence = 25, willpower = 25, luck = 30, personality = 30 },
            ['dark elf'] = { strength = 30, endurance = 25, agility = 30, speed = 35, intelligence = 30, willpower = 25, luck = 30, personality = 30 },
            ['imperial'] = { strength = 30, endurance = 30, agility = 30, speed = 30, intelligence = 30, willpower = 30, luck = 30, personality = 35 },
            ['breton'] = { strength = 25, endurance = 25, agility = 30, speed = 30, intelligence = 35, willpower = 35, luck = 30, personality = 30 },
            ['nord'] = { strength = 35, endurance = 35, agility = 25, speed = 30, intelligence = 25, willpower = 35, luck = 30, personality = 25 },
            ['wood elf'] = { strength = 25, endurance = 25, agility = 35, speed = 35, intelligence = 30, willpower = 25, luck = 30, personality = 30 },
            ['high elf'] = { strength = 25, endurance = 25, agility = 30, speed = 30, intelligence = 35, willpower = 30, luck = 30, personality = 30 },
            ['khajiit'] = { strength = 30, endurance = 25, agility = 35, speed = 35, intelligence = 30, willpower = 25, luck = 30, personality = 30 },
            ['argonian'] = { strength = 30, endurance = 30, agility = 35, speed = 35, intelligence = 30, willpower = 30, luck = 30, personality = 25 },
            ['orc'] = { strength = 35, endurance = 35, agility = 25, speed = 25, intelligence = 25, willpower = 35, luck = 30, personality = 25 },
        },
    },


    -- These Attribute multipliers are CHARGEN-ONLY. v0.61c freezes the resulting
    -- starting H/M/F bases; later Attribute changes never increase resource pools.
    resources = {
        health = {
            base = 70.0,
            enduranceMultiplier = 0.50,
            minimum = 1.0,
        },
        magicka = {
            base = 50.0,
            intelligenceMultiplier = 1.00,
            minimum = 0.0,
        },
        fatigue = {
            base = 50.0,
            attributeSumMultiplier = 0.25,
            minimum = 1.0,
        },

        racialModifiers = {
            ['high elf'] = { health = -10.0, magicka =  40.0, fatigue = -5.0 },
            ['breton']   = { health =  -5.0, magicka =  30.0, fatigue =  0.0 },
            ['argonian'] = { health =   0.0, magicka =   5.0, fatigue = 15.0 },
            ['wood elf'] = { health =   0.0, magicka =   0.0, fatigue = 20.0 },
            ['dark elf'] = { health =  10.0, magicka =  10.0, fatigue = 10.0 },
            ['imperial'] = { health =   5.0, magicka =   0.0, fatigue = 10.0 },
            ['khajiit']  = { health =   0.0, magicka =  -5.0, fatigue = 20.0 },
            ['nord']     = { health =  15.0, magicka = -10.0, fatigue = 10.0 },
            ['redguard'] = { health =  20.0, magicka = -20.0, fatigue = 20.0 },
            ['orc']      = { health =  25.0, magicka = -15.0, fatigue = 15.0 },

            -- Friendly aliases for modded records/names.
            ['altmer'] = { health = -10.0, magicka =  40.0, fatigue = -5.0 },
            ['bosmer'] = { health =   0.0, magicka =   0.0, fatigue = 20.0 },
            ['dunmer'] = { health =  10.0, magicka =  10.0, fatigue = 10.0 },
            ['orcish'] = { health =  25.0, magicka = -15.0, fatigue = 15.0 },
        },
    },

    -- v0.63 Character Sheet / authoritative gameplay caps.
    -- Raw values are never discarded: cap ownership is tracked separately so
    -- overcap remains useful against later Weakness/debuff effects.
    characterSheet = {
        caps = {
            physicalDamageReductionPercent = 80.0,
            armorPenetrationPercent = 80.0,
            magicResistancePercent = 90.0,
            elementalResistancePercent = 90.0,
            poisonResistancePercent = 100.0,
            diseaseResistancePercent = 100.0,
            -- Requiem-owned Spell Absorption is pooled additively into one
            -- actual engine check. Reflection deliberately remains vanilla.
            spellAbsorptionPercent = 80.0,
            spellCostReductionPercent = 80.0,
        },
    },

    -- v0.96z78 developer-only Alchemy Magic Effect foundation test.
    -- The starter grants data-only test spells so names/icons/records can be
    -- verified before their gameplay consumers and potion records are wired.
    alchemyEffectFoundationTest = {
        enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
        grantTestSpells = true,
    },

    -- v0.96z81al: racial traits. Keep every tunable number here so race
    -- balance can be changed without touching runtime scripts. Native-looking
    -- resistances are represented as Ability spells; mechanics that Morrowind
    -- does not have natively are fed through Requiem's pure-bonus systems.
    -- Birthsign redesign: implemented starting values, TEST / NOT FINAL.
    birthsigns = {
        warrior = { damage=10, armorPenetration=10 },
        lady = { fatigueRegeneration=50, ordinaryMovementCostReduction=100 },
        lord = { armor=25, magicResistance=15 },
        steed = { maxFatigue=100 },
        mage = { maxMagicka=100 },
        apprentice = { magickaRegeneration=200, weakness=25 },
        atronach = { maxMagicka=350, spellAbsorption=25, stuntedMagicka=1 },
        thief = { pickpocketPerkBonus=1, pickpocketExpertise=10, lockpickingSweetSpot=100,
            lockpickingPrecision=50, armorPenetration=5 },
        lover = { dialogueSkillUnlock=1, speechChecks=25, oppositeSexSpeech=15, barter=10 },
        tower = { carryWeight=50, lockpickingPerkBonus=1 },
        shadow = { visualDetectionReduction=25, muffle=50 },
        ritual = { undeadSummonSlots=1, summonDuration=25 },
        serpent = { poisonStrength=25, poisonCharges=1 },
    },

    racialTraits = {
        enabled = true,
        debugLogging = true,
        reconcileIntervalSeconds = 0.50,

        highElf = {
            spellCostReductionPercent = 15,
            weaknessToMagickaPercent = 15,
        },
        breton = {
            magicResistancePercent = 15,
            spellAbsorptionPercent = 15,
            armorSpellPenaltyReductionPercent = 50,
        },
        darkElf = {
            fireResistancePercent = 25,
            movementSpeedPercent = 5,
        },
        imperial = {
            fatigueRegenerationPercent = 10,
            barterPercent = 10,
        },
        nord = {
            frostResistancePercent = 25,
        },
        orc = {
            magicResistancePercent = 10,
            impactResistancePercent = 50,
        },
        redguard = {
            poisonResistancePercent = 25,
            weaponAndBlockStaminaCostReductionPercent = 20,
        },
        woodElf = {
            movementSpeedPercent = 10,
            weaponAttackSpeedPercent = 5,
        },
        argonian = {
            poisonResistancePercent = 25,
            diseaseResistancePercent = 50,
            waterBreathing = true,
            swimSpeedPercent = 25,
            swimStaminaCostReductionPercent = 75,
        },
        khajiit = {
            fallDamageReductionPercent = 65,
            mufflePercent = 50,
            handToHandDamageFlat = 10,
            nightEyeMagnitude = 50,
        },

        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            showReadyMessage = true,
            selectKhajiitNightEye = true,
        },
    },

    -- v0.62: direct/pure magic bonuses. These effects do NOT fortify an
    -- Attribute; their magnitudes feed the same Requiem systems that Attribute
    -- derived bonuses use. This lets food/alchemy/enchantments/artifacts grant
    -- a focused bonus without changing every benefit of an Attribute.
    pureBonuses = {
        updateIntervalSeconds = 0.10,
        -- Mage Armor only: vanilla Shield particles without the oval shell.
        mageArmorVisual = { model = 'meshes/requiem/mage_armor_particles.nif' },

        effects = {
            guardHealing = {id=blockingItems.profiles.eleidon.markerEffectId,unit='flat',template='restorehealth',school='restoration',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            guardFatigueRestore = {id=blockingItems.profiles.darksun.markerEffectId,unit='flat',template='restorefatigue',school='restoration',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            maxMagickaPenalty = {id='requiem_reduce_max_magicka',unit='flat',template='drainmagicka',school='mysticism',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            guardHealthAbsorb = {id=blockingItems.profiles.bloodFeast.markerEffectId,unit='flat',template='absorbhealth',school='mysticism',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            vampiricAura = {id=vampiricAura.markerEffectId,unit='flat',template='absorbhealth',school='mysticism',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            poisonAura = {id=ebonyMailAura.markerEffectId,unit='flat',template='poison',school='destruction',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            -- Explicit typed/passive item bonuses; consumers stay in existing owners.
            undeadSummonDuration = {id='requiem_undead_summon_duration',unit='percent',template='fortifyskill',school='conjuration',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            daedraSummonDuration = {id='requiem_daedra_summon_duration',unit='percent',template='fortifyskill',school='conjuration',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            allMeleeDamage = {id='requiem_fortify_all_melee_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            fireSpellDamage = {id='requiem_fortify_fire_spell_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            summonDuration = {id='requiem_fortify_summon_duration',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            movementSpeedPenalty = {id='requiem_movement_speed_penalty',unit='percent',template='drainattribute',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            axeDamage = {id='requiem_fortify_axe_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            longBladeDamage = {id='requiem_fortify_long_blade_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spearDamage = {id='requiem_fortify_spear_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            bluntDamage = {id='requiem_fortify_blunt_damage',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            shortBladeAttackSpeed = {id='requiem_short_blade_attack_speed',unit='percent',template='fortifyattack',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            lightArmorPerPiece = {id='requiem_light_armor_per_piece',unit='flat',template='shield',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            mediumArmorPerPiece = {id='requiem_medium_armor_per_piece',unit='flat',template='shield',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            heavyArmorPerPiece = {id='requiem_heavy_armor_per_piece',unit='flat',template='shield',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            unarmoredArmor = {id='requiem_unarmored_armor',unit='flat',template='shield',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            smithingImprovement = {id='requiem_smithing_improvement',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            weaponChargeCostReduction = {id='requiem_weapon_charge_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            jumpHeight = {id='requiem_fortify_jump_height',unit='percent',template='jump',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionAlteration = {id='requiem_alteration_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionRestoration = {id='requiem_restoration_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionDestruction = {id='requiem_destruction_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionIllusion = {id='requiem_illusion_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionConjuration = {id='requiem_conjuration_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellCostReductionMysticism = {id='requiem_mysticism_cost_reduction',unit='percent',template='fortifyskill',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            meleeDamage = { id = 'requiem_fortify_melee_damage', unit = 'percent', template = 'fortifyattack' },
            -- Strongest active source wins; these never drain an attribute.
            movementSlow = { id='requiem_slow_movement', unit='percent', template='drainattribute', harmful=true, allowsSpellmaking=false, allowsEnchanting=false },
            attackSlow = { id='requiem_slow_attacks', unit='percent', template='drainattribute', harmful=true, allowsSpellmaking=false, allowsEnchanting=false },
            carryWeight = { id = 'requiem_fortify_carry_weight', unit = 'flat', template = 'feather' },
            handToHandDamage = { id = 'requiem_fortify_hand_to_hand_damage', unit = 'flat', template = 'fortifyattack' },
            fatigueRegeneration = { id = 'requiem_fortify_fatigue_regeneration', unit = 'percent', template = 'restorefatigue' },
            -- Worn drawbacks use positive data magnitudes and the existing
            -- regeneration owners; they never deal native attribute damage.
            visualDetectionReduction = {id='requiem_visual_detection_reduction',unit='percent',template='chameleon',school='illusion',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            spellPreparationPenalty = {id='requiem_spell_prepare_penalty',unit='percent',template='fortifyskill',school='mysticism',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            healthRegenerationPenalty = {id='requiem_health_regen_penalty',unit='percent',template='drainattribute',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            fatigueRegenerationPenalty = {id='requiem_fatigue_regen_penalty',unit='percent',template='drainattribute',preferredLocale=true,allowsSpellmaking=false,allowsEnchanting=false},
            rangedDamage = { id = 'requiem_fortify_ranged_damage', unit = 'percent', template = 'fortifyattack' },
            bowDrawSpeed = { id='requiem_fortify_bow_draw_speed', unit='percent', template='fortifyattack', allowsSpellmaking=false, allowsEnchanting=false },
            shortBladeDamage = { id = 'requiem_fortify_short_blade_damage', unit = 'percent', template = 'fortifyattack' },

            -- Data carriers hidden from native Spellmaking/Enchanting. The
            -- Requiem catalogue explicitly permits authored Attack Speed
            -- weapon learning/creation through the existing pure stat.
            attackSpeed = { id = 'requiem_fortify_attack_speed', unit = 'percent', template = 'fortifyattack', allowsSpellmaking = false, allowsEnchanting = false },
            staminaCostReduction = { id = 'requiem_stamina_cost_reduction', unit = 'percent', template = 'restorefatigue', allowsSpellmaking = false, allowsEnchanting = false },
            armorSpellPenaltyReduction = { id = 'requiem_armor_spell_penalty_reduction', unit = 'percent', template = 'resistmagicka', allowsSpellmaking = false, allowsEnchanting = false },
            swimSpeed = { id = 'requiem_fortify_swim_speed', unit = 'percent', template = 'fortifyattribute', allowsSpellmaking = false, allowsEnchanting = false },
            swimStaminaCostReduction = { id = 'requiem_swim_stamina_cost_reduction', unit = 'percent', template = 'restorefatigue', allowsSpellmaking = false, allowsEnchanting = false },
            fallDamageReduction = { id = 'requiem_fall_damage_reduction', unit = 'percent', template = 'resistnormalweapons', allowsSpellmaking = false, allowsEnchanting = false },


            -- v0.96z78 Alchemy effect foundation. These records are created now
            -- so the upcoming discrete-potion system can depend on stable IDs.
            -- Runtime consumers are intentionally added in later focused passes.
            healthRegeneration = { id = 'requiem_fortify_health_regeneration', unit = 'percent', template = 'restorehealth', school = 'restoration', allowsSpellmaking = false, allowsEnchanting = false },
            block = { id = 'requiem_fortify_block', unit = 'percent', template = 'fortifyskill', school = 'restoration', allowsSpellmaking = false, allowsEnchanting = false },
            lockpickingPrecision = { id = 'requiem_lockpicking_precision', unit = 'percent', template = 'fortifyskill', school = 'alteration', allowsSpellmaking = false, allowsEnchanting = false },
            -- Passive carriers: no skill/attribute mutation or learnable enchantment.
            ordinaryMovementCostReduction = {id='requiem_ordinary_movement_saving', unit='percent', template='restorefatigue', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            rangedArmorPenetration = {id='requiem_ranged_armor_penetration', unit='percent', template='fortifyattack', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            lockpickingPerkBonus = {id='requiem_lockpicking_perk_bonus', unit='flat', template='open', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            pickpocketPerkBonus = {id='requiem_pickpocket_perk_bonus', unit='flat', template='fortifyskill', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            lockpickingSweetSpot = {id='requiem_lockpicking_sweet_spot', unit='percent', template='open', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            dialogueSkillUnlock = {id='requiem_dialogue_skill_unlock', unit='flat', template='charm', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            oppositeSexSpeech = {id='requiem_opposite_sex_speech', unit='flat', template='charm', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            undeadSummonSlots = {id='requiem_undead_summon_slots', unit='flat', template='summonskeleton', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            poisonStrength = {id='requiem_poison_strength', unit='percent', template='poison', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            poisonCharges = {id='requiem_poison_charges', unit='flat', template='poison', preferredLocale=true, allowsSpellmaking=false, allowsEnchanting=false},
            pickpocketExpertise = { id = 'requiem_pickpocket_expertise', unit = 'flat', template = 'fortifyskill', school = 'illusion', allowsSpellmaking = false, allowsEnchanting = false },

            -- v0.96z79b: one universal alchemical spell-cost effect replaces
            -- separate school-specific fortification. Runtime consumption is
            -- intentionally added in a later focused pass.
            spellCostReduction = { id = 'requiem_spell_cost_reduction', unit = 'percent', template = 'fortifyskill', school = 'mysticism', allowsSpellmaking = false, allowsEnchanting = false },

            -- Alchemical Stability plugs into the existing Impact Resistance
            -- model rather than creating a second stagger/knockdown mechanic.
            impactResistance = { id = 'requiem_fortify_impact_resistance', unit = 'percent', template = 'fortifyskill', school = 'alteration', allowsSpellmaking = false, allowsEnchanting = false },

            -- v0.67 generic melee Armor Penetration effects. These intentionally
            -- target handedness, not individual weapon families. Weapon-focus
            -- perks remain the family-specific AP source. Magnitude is direct AP
            -- percentage points before the Normal/Power attack multiplier.
            oneHandedArmorPenetration = { id = 'requiem_fortify_one_handed_armor_penetration', unit = 'percent', template = 'fortifyattack' },
            twoHandedArmorPenetration = { id = 'requiem_fortify_two_handed_armor_penetration', unit = 'percent', template = 'fortifyattack' },

            movementSpeed = { id = 'requiem_fortify_movement_speed', unit = 'percent', template = 'fortifyattribute' },
            magickaRegeneration = { id = 'requiem_fortify_magicka_regeneration', unit = 'percent', template = 'fortifymagicka' },

            -- Skyrim-like resource fortification: magnitude is a flat increase to both
            -- maximum and current H/M/F. Removing the effect removes the same
            -- current amount again (Health has a safety floor of 1 on expiry).
            maxHealth = { id = 'requiem_fortify_max_health', unit = 'flat', template = 'fortifyhealth' },
            maxMagicka = { id = 'requiem_fortify_max_magicka', unit = 'flat', template = 'fortifymagicka' },
            maxFatigue = { id = 'requiem_fortify_max_fatigue', unit = 'flat', template = 'fortifyfatigue' },

            -- v0.95a Speechcraft overhaul. These are intentionally separate:
            -- Fortify Barter changes only buy/sell prices, while Fortify Speech
            -- changes only Requiem dialogue checks. Neither modifies base Speechcraft.
            barter = { id = 'requiem_fortify_barter', unit = 'percent', template = 'fortifyskill', school = 'restoration' },
            speechChecks = { id = 'requiem_fortify_speech', unit = 'flat', template = 'fortifyskill', school = 'illusion' },
            disposition = { id = 'requiem_fortify_disposition', unit = 'flat', template = 'charm', school = 'illusion',
                allowsSpellmaking = false, allowsEnchanting = false, unreflectable = true, preferredLocale = true },

            -- v0.96z12 Illusion Muffle. Magnitude is the percentage of emitted
            -- movement noise removed before hearing/occlusion are evaluated.
            muffle = { id = 'requiem_muffle', unit = 'percent', template = 'chameleon', school = 'illusion' },

            -- Data-only weapon avoidance; never a second native Sanctuary roll.
            blur = { id = 'requiem_blur', unit = 'percent', template = 'sanctuary', school = 'illusion',
                allowsSpellmaking = false, allowsEnchanting = false, unreflectable = true },

            -- v0.63 pooled absorption. Native Spell Absorption records are
            -- migrated to this neutral custom effect, then runtime applies one
            -- authoritative native Spell Absorption chance after the 80% cap.
            spellAbsorption = { id = 'requiem_spell_absorption', unit = 'percent', template = 'spellabsorption', school = 'mysticism' },

            -- v0.96z81hp5 Alteration Mage Armor markers. Their magnitude is
            -- raw Requiem Armor Rating; combat.lua selects only the strongest
            -- active rank before applying Improved Mage Armor.
            mageArmor1 = { school = 'alteration', id = 'requiem_mage_armor_1', unit = 'flat', template = 'shield', allowsSpellmaking = false, allowsEnchanting = false },
            mageArmor2 = { school = 'alteration', id = 'requiem_mage_armor_2', unit = 'flat', template = 'shield', allowsSpellmaking = false, allowsEnchanting = false },
            mageArmor3 = { school = 'alteration', id = 'requiem_mage_armor_3', unit = 'flat', template = 'shield', allowsSpellmaking = false, allowsEnchanting = false },
            -- Separate data-only marker: fixed scroll armor bypasses all ordinary
            -- Mage Armor/Spell Armor perk bonuses and adds no native Shield AR.
            mageArmorScroll = { school = 'alteration', id = 'requiem_scroll_mage_armor_fixed', unit = 'flat', template = 'shield', allowsSpellmaking = false, allowsEnchanting = false },

            -- v0.63 Requiem-like multiplicative "less damage taken" layers.
            -- Multiple sources of the same/category-compatible effect multiply
            -- their remaining-damage factors rather than adding percentages.
            -- These are deliberately special/perk/artifact effects, not normal
            -- spellmaking/enchanting menu effects.
            lessMagicDamage = { school = 'alteration', id = 'requiem_less_magic_damage', unit = 'percent', template = 'resistmagicka', allowsSpellmaking = false, allowsEnchanting = false },
            lessPhysicalDamage = { school = 'alteration', id = 'requiem_less_physical_damage', unit = 'percent', template = 'shield', allowsSpellmaking = false, allowsEnchanting = false },
            lessElementalDamage = { school = 'alteration', id = 'requiem_less_elemental_damage', unit = 'percent', template = 'resistfire', allowsSpellmaking = false, allowsEnchanting = false },
            lessFireDamage = { school = 'alteration', id = 'requiem_less_fire_damage', unit = 'percent', template = 'resistfire', allowsSpellmaking = false, allowsEnchanting = false },
            lessFrostDamage = { school = 'alteration', id = 'requiem_less_frost_damage', unit = 'percent', template = 'resistfrost', allowsSpellmaking = false, allowsEnchanting = false },
            lessShockDamage = { school = 'alteration', id = 'requiem_less_shock_damage', unit = 'percent', template = 'resistshock', allowsSpellmaking = false, allowsEnchanting = false },
            lessPoisonDamage = { school = 'alteration', id = 'requiem_less_poison_damage', unit = 'percent', template = 'resistpoison', allowsSpellmaking = false, allowsEnchanting = false },
        },

        -- Convert normal Morrowind Fortify Health/Magicka/Fatigue and Feather
        -- records to Requiem pure effects on LOAD. Fortify Maximum Magicka
        -- (racial/birthsign multiplier) is intentionally not replaced.
        migrateNativePureBonuses = true,

        -- Test spell records remain available for targeted manual debugging,
        -- but no startup bootstrap grants them in the current build.
        testDurationSeconds = 60,
        testSpells = {
            meleeDamage = { id = 'requiem_test_melee_damage', magnitude = 25 },
            carryWeight = { id = 'requiem_test_carry_weight', magnitude = 1000, durationSeconds = 3600 },
            handToHandDamage = { id = 'requiem_test_hand_to_hand_damage', magnitude = 25 },
            fatigueRegeneration = { id = 'requiem_test_fatigue_regeneration', magnitude = 50 },
            rangedDamage = { id = 'requiem_test_ranged_damage', magnitude = 25 },
            shortBladeDamage = { id = 'requiem_test_short_blade_damage', magnitude = 25 },

            healthRegeneration = { id = 'requiem_test_health_regeneration', magnitude = 50, alchemyFoundation = true },
            block = { id = 'requiem_test_fortify_block', magnitude = 25, alchemyFoundation = true },
            lockpickingPrecision = { id = 'requiem_test_lockpicking_precision', magnitude = 50, alchemyFoundation = true },
            pickpocketExpertise = { id = 'requiem_test_pickpocket_expertise', magnitude = 5, alchemyFoundation = true },
            spellCostReduction = { id = 'requiem_test_spell_cost_reduction', magnitude = 25, alchemyFoundation = true },
            impactResistance = { id = 'requiem_test_impact_resistance', magnitude = 25, alchemyFoundation = true },
            oneHandedArmorPenetration = { id = 'requiem_test_one_handed_armor_penetration', magnitude = 20 },
            twoHandedArmorPenetration = { id = 'requiem_test_two_handed_armor_penetration', magnitude = 20 },
            movementSpeed = { id = 'requiem_test_movement_speed', magnitude = 25, alchemyFoundation = true },
            maxHealth = { id = 'requiem_test_max_health', magnitude = 10000, durationSeconds = 3600 },
            maxMagicka = { id = 'requiem_test_max_magicka', magnitude = 1000, durationSeconds = 3600 },
            maxFatigue = { id = 'requiem_test_max_fatigue', magnitude = 500, durationSeconds = 3600 },
            magicResistance = { id = 'requiem_test_magic_resistance', magnitude = 25 },
            barter = { id = 'requiem_test_fortify_barter', magnitude = 20, durationSeconds = 300 },
            speechChecks = { id = 'requiem_test_fortify_speech', magnitude = 20, durationSeconds = 300 },

            -- v0.63 focused tests for pooled absorption and multiplicative
            -- post-cap protection. Two equal elemental sources should combine
            -- to 27.75% less elemental damage, not 30%.
            spellAbsorption20 = { id = 'requiem_test_spell_absorption_20', effectKey = 'spellAbsorption', magnitude = 20, alchemyFoundation = true },
            spellAbsorption30 = { id = 'requiem_test_spell_absorption_30', effectKey = 'spellAbsorption', magnitude = 30 },
            spellAbsorption60 = { id = 'requiem_test_spell_absorption_60', effectKey = 'spellAbsorption', magnitude = 60 },
            lessElementalDamageA = { id = 'requiem_test_less_elemental_damage_a', effectKey = 'lessElementalDamage', magnitude = 15, labelSuffix = 'A' },
            lessElementalDamageB = { id = 'requiem_test_less_elemental_damage_b', effectKey = 'lessElementalDamage', magnitude = 15, labelSuffix = 'B' },
        },
    },

    derivedAttributes = {
        -- Shared Requiem-resource mapping retained for diagnostics/UI:
        --   equivalent = attribute * 6 - 80
        equivalentPerAttribute = 6.0,
        equivalentOffset = -80.0,
        updateIntervalSeconds = 0.10,

        -- v0.61a derived-attribute progression.
        -- Every derived bonus owns an explicit round-number threshold.
        -- At/below its threshold the bonus is exactly zero; above it the bonus
        -- follows a square-root curve and is anchored to the accepted v0.60b
        -- value at Attribute 80.  Each Attribute has at least one threshold-30
        -- bonus, while later secondary bonuses unlock at 35/40/45.
        sharedRootAnchorAttribute = 80.0,

        strength = {
            carryBonusThresholdAttribute = 30.0,
            meleeDamageThresholdAttribute = 40.0,
            handToHandThresholdAttribute = 40.0,

            -- At STR 80 these exactly preserve the accepted v0.38+ targets.
            meleeDamagePercentAtAnchor = 48.0,

            -- Replaces vanilla STR*encumbrance scaling for the player.
            -- Requiem carry capacity is an explicit fixed baseline plus the
            -- Strength-derived root bonus.
            carryBaseCapacity = 150.0,
            carryBonusAtAnchor = 60.0,

            -- Flat Strength bonus added after the human fist Health base scale.
            -- At STR80: +10; STR100: about +12.25. Explicit item bonuses are separate.
            handToHandFlatBonusAtAnchor = 10.0,
        },

        endurance = {
            fatigueRegenThresholdAttribute = 30.0,
            diseaseResistanceThresholdAttribute = 35.0,
            poisonResistanceThresholdAttribute = 45.0,

            diseaseResistancePercentAtAnchor = 53.0,
            poisonResistancePercentAtAnchor = 35.0,
            fatigueRegenPercentAtAnchor = 138.0,
            -- Common + Blight disease use the same derived resistance.
            -- Corprus is deliberately excluded because it is story-special.
            affectBlightDisease = true,
        },

        agility = {
            rangedDamageThresholdAttribute = 30.0,
            shortBladeDamageThresholdAttribute = 45.0,

            shortBladeDamagePercentAtAnchor = 40.0,
            rangedDamagePercentAtAnchor = 55.0,
        },

        speed = {
            movementThresholdAttribute = 30.0,
            movementPercentAtAnchor = 10.0,
            -- 30 Speed remains the neutral movement baseline.
            neutralSpeed = 30.0,
        },

        willpower = {
            magickaRegenThresholdAttribute = 30.0,
            magicResistanceThresholdAttribute = 40.0,

            -- Existing v0.60b root formula at WIL 80: 8 * sqrt(400 - 100).
            magickaRegenPercentAtAnchor = 138.5640646055102,
            -- Existing v0.60b MR formula at WIL 80: 1 * sqrt(400 - 150).
            magicResistancePercentAtAnchor = 15.8113883008419,
        },

        intelligence = {
            spellCostReductionThresholdAttribute = 30.0,

            -- Existing v0.60b root formula at INT 80: 1.5 * sqrt(400 - 100).
            spellCostReductionPercentAtAnchor = 25.9807621135332,
            -- v0.69b: consumed by the shared Requiem spell-cost rules and the
            -- MBSP-style precast Magicka transaction. Raw Intelligence never
            -- changes spell rank; it only changes final cost.
            requireNativeSpellCostHook = false,
        },

        personality = {
            dispositionThresholdAttribute = 30.0,
            dispositionPointsAtAnchor = 50.0,
            -- Compiled into our GMST override. The actor owner supplies the
            -- root contribution; retaining the native linear term would double it.
            nativeDispositionMultiplier = 0.0,
        },
    },

    -- v0.69 curated magic-system data. Spell identity/rank/tags live in
    -- spell_catalog.lua; all numbers that may be rebalanced live here.
    magic = {
        -- v0.69b MBSP-style precast Magicka transaction. Curated spells keep
        -- one SpellRecord; Requiem prerefunds/precharges on Use, then commits
        -- only when the successful cast produces a new activeSpellId marker.
        enabled = true,
        minimumFinalCost = 1,
        roundFinalCostUp = true,

        -- v0.73a modern Requiem 5.2+/6.0.x armored spellcasting.
        -- Two independent components are retained, matching modern Requiem:
        --   (1) the universal Mass Effect: +1% spell cost per Effective Armor
        --       Weight (physical weight-reduction perks mitigate this); and
        --   (2) an UNTRAINED surcharge fixed by spell tier. Casting perks remove
        --       only component (2), never the Mass Effect itself.
        -- Morrowind Requiem maps Medium+Heavy to Requiem's Heavy Armor tier rule.
        -- Any Medium/Heavy piece dominates a mixed set for the untrained tier.
        armorCasting = {
            enabled = true,
            massPenaltyPercentPerEffectiveWeight = 1.0,
            lightUntrainedPenaltyPercentByRank = {
                novice = 10.0,
                apprentice = 20.0,
                adept = 30.0,
                expert = 40.0,
                master = 50.0,
            },
            armoredUntrainedPenaltyPercentByRank = {
                novice = 20.0,
                apprentice = 40.0,
                adept = 60.0,
                expert = 80.0,
                master = 100.0,
            },
            untrainedPenaltyMaxPercent = 100.0,
            debugLogging = true,
        },

        debugLogging = true,
        summonLimitCheckIntervalSeconds = 0.05,
        alteration = {
            -- First-pass values accepted for the Mage Armor vertical slice.
            -- Cost is intentionally still provisional and centralized here.
            spells = {
                requiem_alt_transmute_muscles = { -- TEST / NOT FINAL
                    cost=40, duration=60, effectKeys={'maxHealth','carryWeight','handToHandDamage'},
                    normal={maxHealth=25,carryWeight=30,handToHandDamage=10},
                    empowered={maxHealth=40,carryWeight=50,handToHandDamage=15},
                },
                requiem_alt_light = { cost=25, duration=240, magnitude=30,
                    empoweredDurationMultiplier=2.0,
                    orb={recordId='requiem_alt_light_wisp',effectId='requiem_alt_light_glow',
                        radiusPerPoint=22, color=0x00FFFAF8, -- pearl white RGB (248,250,255), packed BGR
                        aboveHead=20, orbitRadius=12, orbitPeriod=6, bobHeight=1.8, bobPeriod=2.8, surfaceGap=4,
                        followSeconds=0.22, maxTrail=52, maxVerticalTrail=8, teleportDistance=256},
                }, -- TEST / NOT FINAL
                requiem_alt_light_target = {cost=25, duration=60, empoweredDurationMultiplier=2,
                    speed=900}, -- same lamp as Self Light; world units per second
                requiem_alt_slowfall = { cost = 0 }, -- upkeep only
                requiem_alt_feather = { cost = 25 }, -- TEST / NOT FINAL
                requiem_alt_burden = { cost = 30 }, -- TEST / NOT FINAL
                requiem_alt_feather = {
                type='release', animationProfile='default', vfxEffectId='feather',
                releaseExecutor='targeted-direct', targetEffect='mobility', targetSelf=true,
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_burden = {
                type='release', animationProfile='boundWeapon', vfxEffectId='burden',
                releaseExecutor='targeted-direct', targetEffect='mobility', targetSelf=false,
                delivery='projectile', projectileSpeedMultiplier=1.5, -- TEST / NOT FINAL; relative to native effect speed
                invalidTargetMessage='TargetedSpellActorRequired',
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_jump = { cost = 30 }, -- TEST / NOT FINAL
                requiem_alt_water_walking = { cost = 0 }, -- upkeep only
                requiem_alt_water_breathing = { cost = 0 }, -- upkeep only
                requiem_alt_levitation = { cost = 0 }, -- upkeep only; no upfront charge
                -- Knock base costs are TEST / NOT FINAL. Tier ceilings are DECIDED.
                requiem_alt_knock_1 = { cost = 40, maxTier = 1 },
                requiem_alt_knock_2 = { cost = 120, maxTier = 3 },
                requiem_alt_knock_3 = { cost = 300, maxTier = 5 },
                requiem_alt_mage_armor_1 = { cost = 40, duration = 60, armorRating = 40 },
                requiem_alt_mage_armor_2 = { cost = 100, duration = 60, armorRating = 80 },
                requiem_alt_mage_armor_3 = { cost = 300, duration = 10, armorRating = 120, lessPhysicalDamagePercent = 50 },
            },
            testBootstrap = {
                enabled = true,
                setAllSkills = 100, -- all active native and virtual Requiem skills
                setAlterationSkill = 100,
                setMysticismSkill = 100,
                -- One of each original Morrowind lockpick/probe and supported hammer.
                toolTestGrantCount = 1,
                -- Verified LOCK/PROB records from Morrowind.esm; Tribunal/Bloodmoon
                -- add none. Keep original IDs even when their records are replaced.
                originalSecurityToolIds = {
                    'pick_apprentice_01', 'pick_journeyman_01', 'pick_master',
                    'pick_grandmaster', 'pick_secretmaster', 'skeleton_key',
                    'probe_apprentice_01', 'probe_journeyman_01', 'probe_bent',
                    'probe_master', 'probe_grandmaster', 'probe_secretmaster',
                },
                -- Cumulative developer carry headroom, applied by attribute_effects.
                -- No expiry or Strength change. Keep enabled across test-focus
                -- changes until the user explicitly ends mod testing.
                debugCarryWeightBonus = 50000.0,
                additionalTestItems = {
                    {id='dwarven_hammer_volendrung',count=1},
                    -- First reviewed shield batch; the old smithing kit is disabled.
                    {id='blessed_shield',count=1},
                    {id='blessed_tower_shield',count=1},
                    {id='feather_shield',count=1},
                    {id='holy_shield',count=1},
                    {id='holy_tower_shield',count=1},
                    {id='succour of indoril',count=1},
                    {id='velothis_shield',count=1},
                    {id='veloths_tower_shield',count=1},
                    {id='velothian shield',count=1},
                    {id='veloths_shield',count=1},
                    -- Second approved shield batch, including conditional Guard powers.
                    {id='shield_of_light',count=1},
                    {id='shield of wounds',count=1},
                    {id='spirit of indoril',count=1},
                    {id='saint\'s shield',count=1},
                    {id='azura\'s servant',count=1},
                    {id='shadow_shield',count=1},
                    {id='shield of the undaunted',count=1},
                    {id='blood_feast_shield',count=1},
                    {id='spell_breaker_unique',count=1},
                    {id='towershield_eleidon_unique',count=1},
                    {id='spell_breaker_unique_x',count=1},
                    {id='towershield_eleidon_unique_x',count=1},
                    {id='darksun_shield_unique',count=1},
                    {id='indoril_almalexia_shield',count=1},
                    {id='goblin_shield_durgok_uni',count=1},
                    -- First ten ordinary armored gauntlets/bracers of Horny Fist.
                    {id='left cloth horny fist bracer',count=1},
                    {id='right cloth horny fist bracer',count=1},
                    {id='left_horny_fist_gauntlet',count=1},
                    {id='right horny fist gauntlet',count=1},
                    {id='lbonemold brace of horny fist',count=1},
                    {id='rbonemold bracer of horny fist',count=1},
                    {id='gauntlet _horny_fist_l',count=1},
                    {id='gauntlet_horny_fist_r',count=1},
                    {id='left gauntlet of the horny fist',count=1},
                    {id='right gauntlet of horny fist',count=1},
                    -- Second reviewed armored-hand batch; preserve quest scripts, never auto-equip.
                    {id='boneweave gauntlet',count=1},
                    {id='bonedancer gauntlet',count=1},
                    {id='gauntlet_of_glory_left',count=1},
                    {id='gauntlet_of_glory_right',count=1},
                    {id='indoril_almalexia_gauntlet_l',count=1},
                    {id='indoril_almalexia_gauntlet_r',count=1},
                    {id='gauntlet_fists_l_unique',count=1},
                    {id='gauntlet_fists_r_unique',count=1},
                    {id='wraithguard',count=1},
                    {id='wraithguard_jury_rig',count=1},
                    -- Final ordinary prison bracers; never auto-equip.
                    {id='slave_bracer_left',count=1},
                    {id='slave_bracer_right',count=1},
                    -- First ten reviewed helmets; museum aliases are not test grants.
                    {id='helm of holy fire',count=1},
                    {id='helm of wounding',count=1},
                    {id='storm helm',count=1},
                    {id='merisan helm',count=1},
                    {id='velothian_helm',count=1},
                    {id='icecap_unique',count=1},
                    {id='imperial_helm_frald_uniq',count=1},
                    {id='cephalopod_helm_htnk',count=1},
                    {id='daedric_helm_clavicusvile',count=1},
                    {id='bloodworm_helm_unique',count=1},
                    -- Seven ordinary selected-item full Bound Armor sources.
                    {id='demon helm',count=1},
                    {id='devil helm',count=1},
                    {id='fiend helm',count=1},
                    {id='demon cephalopod',count=1},
                    {id='devil cephalopod helm',count=1},
                    {id='demon mole crab',count=1},
                    {id='devil mole crab helm',count=1},
                    -- Final six main helmets; no duplicate museum copies.
                    {id='helm_bearclaw_unique',count=1},
                    {id='silver_helm_uvenim',count=1},
                    {id='indoril_almalexia_helmet',count=1},
                    {id='bm bear helmet eddard',count=1},
                    {id='bm bear helmet_ber',count=1},
                    {id='bm wolf helmet_heartfang',count=1},
                    -- First ten reviewed cuirasses; artifact pass is separate.
                    {id='merisan_cuirass',count=1},
                    {id='the_chiding_cuirass',count=1},
                    {id='heart wall',count=1},
                    {id='chest of fire',count=1},
                    {id='daedric_cuirass_htab',count=1},
                    {id='dreugh_cuirass_ttrm',count=1},
                    {id='erur_dan_cuirass_unique',count=1},
                    {id='mountain spirit',count=1},
                    {id='ebony_cuirass_soscean',count=1},
                    {id='indoril_almalexia_cuirass',count=1},
                    -- Final artifact cuirasses; museum aliases are not grants.
                    {id='lords_cuirass_unique',count=1},
                    {id='ebon_plate_cuirass_unique',count=1},
                    {id='cuirass_savior_unique',count=1},
                    {id='dragonbone_cuirass_unique',count=1},
                    -- Reviewed greaves: Therana reward and ordinary Hand armor.
                    {id='daedric_greaves_htab',count=1},
                    {id='indoril_almalexia_greaves',count=1},
                    -- Remaining original enchanted boots; no museum proxies.
                    {id='boots_apostle_unique',count=1},
                    {id='dwemer_boots of flying',count=1},
                    {id='conoon_chodala_boots_unique',count=1},
                    {id='indoril_almalexia_boots',count=1},
                    {id='wolfwalkers',count=1},
                    {id='tenpaceboots',count=1},
                    -- Shared Blind visual/weapon penalty fixture.
                    {id='boots of blinding speed[unique]',count=1},
                    -- Blank snow sets and Hand pauldrons for the global slot-policy check.
                    {id='bm_bear_boots_snow',count=1},
                    {id='bm_bear_cuirass_snow',count=1},
                    {id='bm_bear_greaves_snow',count=1},
                    {id='bm_bear_helmet_snow',count=1},
                    {id='bm_bear_left_gauntlet_snow',count=1},
                    {id='bm_bear_right_gauntlet_snow',count=1},
                    {id='bm_bear_left_pauldron_snow',count=1},
                    {id='bm_bear_right_pauldron_snow',count=1},
                    {id='bm_wolf_boots_snow',count=1},
                    {id='bm_wolf_cuirass_snow',count=1},
                    {id='bm_wolf_greaves_snow',count=1},
                    {id='bm_wolf_helmet_snow',count=1},
                    {id='bm_wolf_left_gauntlet_snow',count=1},
                    {id='bm_wolf_right_gauntlet_snow',count=1},
                    {id='bm_wolf_left_pauldron_snow',count=1},
                    {id='bm_wolf_right_pauldron_snow',count=1},
                    {id='indoril_almalexia_pauldron_l',count=1},
                    {id='indoril_almalexia_pauldron_r',count=1},
                    -- All official enchanted amulets for testing; never auto-equip.
                    {id='amulet of levitating',count=1},
                    {id='amulet of water walking',count=1},
                    -- Other official enchanted amulets; Sanguine3 use their existing grant.
                    {id='amulet of 6th house',count=1},
                    {id='amulet of admonition',count=1},
                    {id='amulet of almsivi intervention',count=1},
                    {id='amulet of ashamanu (unique)',count=1},
                    {id='amulet of balyna\'s antidote',count=1},
                    {id='amulet of balyna\'s soothing bal',count=1},
                    {id='amulet of divine intervention',count=1},
                    {id='amulet of domination',count=1},
                    {id='amulet of far silence',count=1},
                    {id='amulet of frost',count=1},
                    {id='amulet of health',count=1},
                    {id='amulet of igniis',count=1},
                    {id='amulet of infectious charm',count=1},
                    {id='amulet of light',count=1},
                    {id='amulet of locking',count=1},
                    {id='amulet of mark',count=1},
                    {id='amulet of mighty blows',count=1},
                    {id='amulet of opening',count=1},
                    {id='amulet of recall',count=1},
                    {id='amulet of rest',count=1},
                    {id='amulet of shades',count=1},
                    {id='amulet of shadows',count=1},
                    {id='amulet of shield',count=1},
                    {id='amulet of silence',count=1},
                    {id='amulet of slowfalling',count=1},
                    {id='amulet of spell absorption',count=1},
                    {id='amulet of stamina',count=1},
                    {id='amulet of verbosity',count=1},
                    {id='amulet_agustas_unique',count=1},
                    {id='amulet_gaenor',count=1},
                    {id='amulet_gem_feeding',count=1},
                    {id='amulet_salandas',count=1},
                    {id='amulet_unity_uniq',count=1},
                    {id='amulet_usheeja',count=1},
                    {id='amuletfleshmadewhole_uniq',count=1},
                    {id='artifact_amulet of heartfire',count=1},
                    {id='artifact_amulet of heartheal',count=1},
                    {id='artifact_amulet of heartrime',count=1},
                    {id='artifact_amulet of heartthrum',count=1},
                    {id='balm amulet',count=1},
                    {id='blood despair amulet',count=1},
                    {id='bm_amulspd1',count=1},
                    {id='bm_amulstr1',count=1},
                    {id='bone charm',count=1},
                    {id='bonebiter charm',count=1},
                    {id='clench charm',count=1},
                    {id='crimson despair amulet',count=1},
                    {id='doze charm',count=1},
                    {id='evil eye charm',count=1},
                    {id='exquisite_amulet_arobar1',count=1},
                    {id='fuddle charm',count=1},
                    {id='ghost charm',count=1},
                    {id='graveward amulet',count=1},
                    {id='gripes charm',count=1},
                    {id='heart_of_fire',count=1},
                    {id='helseth\'s collar',count=1},
                    {id='hex charm',count=1},
                    {id='hlervu_locket_unique',count=1},
                    {id='light amulet',count=1},
                    {id='linus_iulus_maran amulet',count=1},
                    {id='madstone',count=1},
                    {id='maran amulet',count=1},
                    {id='necromancers_amulet_uniq',count=1},
                    {id='red despair amulet',count=1},
                    {id='silence charm',count=1},
                    {id='sleep amulet',count=1},
                    {id='soulpinch charm',count=1},
                    {id='spirit charm',count=1},
                    {id='st. sotha\'s judgement',count=1},
                    {id='stumble charm',count=1},
                    {id='summon ancestor amulet',count=1},
                    {id='teeth',count=1},
                    {id='thong',count=1},
                    {id='thunderfall',count=1},
                    {id='woe charm',count=1},
                    {id='zenithar_whispers',count=1},
                    -- First ten reviewed rings for testing; never auto-equip.
                    {id='life ring',count=1},
                    {id='cl_ringofregeneration',count=1},
                    {id='feather ring',count=1},
                    {id='first barrier ring',count=1},
                    {id='second barrier ring',count=1},
                    {id='third barrier ring',count=1},
                    {id='mage_ring',count=1},
                    {id='fighter_ring',count=1},
                    {id='thief_ring',count=1},
                    {id='ancestor\'s ring',count=1},
                    -- Second ten reviewed rings for testing; never auto-equip.
                    {id='ring of shadow form',count=1},
                    {id='chameleon ring',count=1},
                    {id='eye-maze ring',count=1},
                    {id='shadowweave ring',count=1},
                    {id='shadowmask ring',count=1},
                    {id='ring of transcendent wisdom',count=1},
                    {id='ring of transfiguring wisdom',count=1},
                    {id='juicedaw ring',count=1},
                    {id='lifestone',count=1},
                    {id='heartstone',count=1},
                    -- Third ten reviewed rings for testing; never auto-equip.
                    {id='ring of night-eye',count=1},
                    {id='light ring',count=1},
                    {id='hoptoad ring',count=1},
                    {id='caius_ring',count=1},
                    {id='akatosh ring',count=1},
                    {id='septim ring',count=1},
                    {id='ring_denstagmer_unique',count=1},
                    {id='ring_phynaster_unique',count=1},
                    {id='ring_mentor_unique',count=1},
                    {id='ring_wind_unique',count=1},
                    {id='ring_warlock_unique',count=1}, -- Temporary blocking-reflection test.
                    -- Fourth ring batch: keep cumulative testing without auto-equip.
                    {id='ring_keley',count=1},
                    {id='mother\'s ring',count=1},
                    {id='hortatorring',count=1},
                    {id='expensive_ring_01_hrdt',count=1},
                    {id='witch charm',count=1},
                    {id='ring of azura',count=1},
                    {id='ring_khajiit_unique',count=1},
                    {id='ring_marara_unique',count=1},
                    {id='ring_fathasa_unique',count=1},
                    -- Fifth ten reviewed rings for testing; never auto-equip.
                    {id='blood ring',count=1},
                    {id='heart ring',count=1},
                    {id='soul ring',count=1},
                    {id='sheogorath\'s signet ring',count=1},
                    {id='nuccius_ring',count=1},
                    {id='murdrum ring',count=1},
                    {id='foe-grinder',count=1},
                    {id='foe-quern',count=1},
                    {id='ring_surrounding_unique',count=1},
                    {id='ring_equity_uniq',count=1},
                    {id='ring_vampiric_unique',count=1}, -- Temporary equipped-aura test.
                    -- Remaining sixth-batch rings; keep the cumulative test kit.
                    {id='ring_blackjinx_uniq',count=1},
                    {id='ring_dahrkmezalf_uniq',count=1},
                    {id='ring_shashev_unique',count=1},
                    {id='warden\'s ring',count=1},
                    {id='ring of medusa\'s gaze',count=1},
                    {id='ring of aversion',count=1},
                    {id='heartbite ring',count=1},
                    {id='sacrifice ring',count=1},
                    {id='st. felm\'s fire',count=1},
                    -- Seventh ten reviewed rings for testing; never auto-equip.
                    {id='ring of fleabite',count=1},
                    {id='ring of hornhand',count=1},
                    {id='ring of ironhand',count=1},
                    {id='ring of knuckle luck',count=1},
                    {id='ring of exhaustion',count=1},
                    {id='ring of nullification',count=1},
                    {id='spiritstrike ring',count=1},
                    {id='ring of vampire\'s kiss',count=1},
                    {id='ring of the black hand',count=1},
                    {id='ring of the five fingers of pai',count=1},
                    -- Eighth ten reviewed rings for testing; never auto-equip.
                    {id='firestone',count=1},
                    {id='ring of fireball',count=1},
                    {id='ring of fireballs',count=1},
                    {id='ring of fire storm',count=1},
                    {id='ring of ice bolts',count=1},
                    {id='ring of ice storm',count=1},
                    {id='ring of lightning bolt',count=1},
                    {id='ring of lightning storm',count=1},
                    {id='ring of shockballs',count=1},
                    {id='ring of wildfire',count=1},
                    -- Ninth ten reviewed rings for testing; never auto-equip.
                    {id='flamebolt ring',count=1},
                    {id='dire flamebolt ring',count=1},
                    {id='cruel flamebolt ring',count=1},
                    {id='shardbolt ring',count=1},
                    {id='dire shardbolt ring',count=1},
                    {id='cruel shardbolt ring',count=1},
                    {id='sparkbolt ring',count=1},
                    {id='dire sparkbolt ring',count=1},
                    {id='cruel sparkbolt ring',count=1},
                    {id='ring of shocking touch',count=1},
                    -- Tenth ten reviewed rings for testing; never auto-equip.
                    {id='blind ring',count=1},
                    {id='caliginy ring',count=1},
                    {id='crying ring',count=1},
                    {id='ring of tears',count=1},
                    {id='wild sty ring',count=1},
                    {id='distraction ring',count=1},
                    {id='shame ring',count=1},
                    {id='ring of wounds',count=1},
                    {id='ring of sphere of negation',count=1},
                    {id='ring of wizard\'s fire',count=1},
                    -- Charged Knock rings; select in the magic list, never auto-equip.
                    {id='hawkshaw ring',count=1},
                    {id='ondusi\'s key',count=1},
                    -- Remaining eight eleventh-batch rings for testing.
                    {id='viperbolt ring',count=1},
                    {id='dire viperbolt ring',count=1},
                    {id='cruel viperbolt ring',count=1},
                    {id='ring of poisonblooms',count=1},
                    {id='ring of toxic cloud',count=1},
                    {id='ring of firefist',count=1},
                    {id='ring of icegrip',count=1},
                    {id='ring of stormhand',count=1},
                    -- Final six reviewed utility rings for testing; never auto-equip.
                    {id='adusamsi\'s_ring',count=1},
                    {id='detect_enchantment_ring',count=1},
                    {id='fenrick\'s doorjam ring',count=1},
                    {id='mark_ring',count=1},
                    {id='recall_ring',count=1},
                    {id='ring of telekinesis_unique',count=1},
                    -- Remaining official footwear/DLC rings; never auto-equip.
                    {id='common_shoes_02_surefeet',count=1},
                    {id='helseth\'s ring',count=1},
                    {id='variner\'s ring',count=1},
                    {id='mazed_band_end',count=1},
                    {id='bm_ring_aesliip',count=1},
                    {id='bm_ring_marksman',count=1},
                    -- Remaining reviewed belts for the complete apparel test collection.
                    {id='artifact_belt_of_heartfire',count=1},
                    {id='belt of balyna\'s soothing balm',count=1},
                    {id='belt of charisma',count=1},
                    {id='belt of feet of notorgo',count=1},
                    {id='belt of fortitude',count=1},
                    {id='belt of free action',count=1},
                    {id='belt of heartfire',count=1},
                    {id='belt of iron will',count=1},
                    {id='belt of jack of trades',count=1},
                    {id='belt of nimbleness',count=1},
                    {id='belt of northern knuck knuck',count=1},
                    {id='belt of orc\'s strength',count=1},
                    {id='belt of the armor of god',count=1},
                    {id='belt of vigor',count=1},
                    {id='belt of wisdom',count=1},
                    {id='belt_goval',count=1},
                    {id='blood belt',count=1},
                    {id='bone guard belt',count=1},
                    {id='brawlers_belt',count=1},
                    {id='bugharz\'s belt',count=1},
                    {id='champion belt',count=1},
                    {id='extravagant_belt_hf',count=1},
                    {id='father\'s belt',count=1},
                    {id='feather belt',count=1},
                    {id='first barrier belt',count=1},
                    {id='founder\'s belt',count=1},
                    {id='hearth belt',count=1},
                    {id='herder\'s belt',count=1},
                    {id='hortatorbelt',count=1},
                    {id='hunter\'s belt',count=1},
                    {id='khan belt',count=1},
                    {id='life belt',count=1},
                    {id='linus_iulus_stendarran_belt',count=1},
                    {id='malipu_ataman\'s_belt',count=1},
                    {id='peakstar_belt_unique',count=1},
                    {id='scamp slinker belt',count=1},
                    {id='second barrier belt',count=1},
                    {id='seizing',count=1},
                    {id='stendarran belt',count=1},
                    {id='third barrier belt',count=1},
                    {id='watcher\'s belt',count=1},
                    -- All reviewed robes for testing.
                    {id='adusamsi\'s_robe',count=1},
                    {id='bm_nordic01_robe_whitewalk',count=1},
                    {id='exquisite_robe_drake\'s pride',count=1},
                    {id='extravagant_robe_01_red',count=1},
                    {id='extravagant_robe_02_elanande',count=1},
                    {id='flameeater robe',count=1},
                    {id='flameguard robe',count=1},
                    {id='flamemirror robe',count=1},
                    {id='frosteater robe',count=1},
                    {id='frostguard robe',count=1},
                    {id='frostmirror robe',count=1},
                    {id='hort_ledd_robe_unique',count=1},
                    {id='hortatorrobe',count=1},
                    {id='magickguard robe',count=1},
                    {id='mantle of woe',count=1},
                    {id='poisoneater robe',count=1},
                    {id='poisonguard robe',count=1},
                    {id='poisonmirror robe',count=1},
                    {id='robe of burdens',count=1},
                    {id='robe of st roris',count=1},
                    {id='robe of trials',count=1},
                    {id='robe_lich_unique',count=1},
                    {id='robe_lich_unique_x',count=1},
                    {id='robe_of_erur_dan',count=1},
                    {id='shockeater robe',count=1},
                    {id='shockguard robe',count=1},
                    {id='shockmirror robe',count=1},
                    {id='veloth\'s robe',count=1},
                    {id='weeping robe',count=1},
                    -- Reviewed clothing whose enchantments were removed.
                    {id='caius_pants',count=1},
                    {id='caius_shirt',count=1},
                    {id='expensive_shirt_hair',count=1},
                    {id='maras_blouse',count=1},
                    {id='maras_skirt',count=1},
                    {id='peakstar_pants_unique',count=1},
                    {id='restoration_shirt',count=1},
                    {id='tailored_trousers',count=1},
                    {id='zenithar_frock',count=1},
                    -- Earlier reviewed footwear and Moon-and-Star.
                    {id='sarandas_shoes_2',count=1},
                    {id='shoes of st. rilms',count=1},
                    {id='shoes_of_conviction',count=1},
                    {id='moon_and_star',count=1},
                    -- Temporary equipped-player curse test; never auto-equip.
                    {id='rq_cursed_daedric_longsword',count=1},
                },
                chargeTest = {
                    enabled = true,
                    skills = { armor = 100, block = 100 },
                    items = {}, -- Keep test skills without the heavy starter armor set.
                },
                grantPerkPoints = 100,
                -- Cumulative public spell library: retain across test-focus changes.
                grantAllImplementedSpells = true, -- all schools in spell_catalog
                additionalSpellIds = { -- Private developer spell outside the public catalog.
                    'requiem_test_invisibility',
                },
                grantMaxMagickaTestEffect = true,
                maxMagickaTestSpellId = 'requiem_test_max_magicka',
                grantMaxHealthTestEffect = true,
                maxHealthTestSpellId = 'requiem_test_max_health',
            },
        },
        conjuration = {
            boundWeaponEquip = { confirmationTimeoutSeconds=1.0, stanceGuardSeconds=0.35, retrySeconds=0.05, dismissTimeoutSeconds=1.5 },
            statusRecordRetrySeconds = 1.0, -- UI-only dynamic timer request timeout
            -- Explicit first-pass economy. Mastery applies the multiplier from
            -- perks.conjuration.masteryCostMultiplier to the matching rank.
            -- First-pass TEST values are per spell, not per rank. This is
            -- intentional: the final Requiem spell list is curated and every
            -- spell must remain independently balanceable. Rank determines
            -- mastery-perk interaction, never the spell's exact cost/duration.
            spells = {
                -- v0.96z81hb Bound Weapon spell economy. Rank placement is final;
                -- these numeric costs are deliberately centralized/provisional for balancing.
                requiem_conj_bound_dagger = { cost = 25, duration = 120 },
                requiem_conj_bound_shortsword = { cost = 50, duration = 120 },
                requiem_conj_bound_longsword = { cost = 50, duration = 120 },
                requiem_conj_bound_greatsword = { cost = 50, duration = 120 },
                requiem_conj_bound_waraxe = { cost = 50, duration = 120 },
                requiem_conj_bound_battleaxe = { cost = 50, duration = 120 },
                requiem_conj_bound_mace = { cost = 50, duration = 120 },
                requiem_conj_bound_warhammer = { cost = 50, duration = 120 },
                requiem_conj_bound_staff = { cost = 50, duration = 120 },
                requiem_conj_bound_spear = { cost = 50, duration = 120 },
                requiem_conj_bound_heavy_bow = { cost = 50, duration = 120 },
                requiem_conj_bound_heavy_crossbow = { cost = 50, duration = 120 },
                requiem_conj_bound_armor = { cost = 100, duration = 120 },
                requiem_conj_bound_shield = { cost = 50, duration = 120 },

                requiem_conj_summon_ancestral_ghost = { cost = 30, duration = 60 },
                requiem_conj_summon_skeletal_minion = { cost = 25, duration = 60 },
                requiem_conj_summon_scamp = { cost = 35, duration = 60 },

                requiem_conj_summon_bonewalker = { cost = 55, duration = 60 },
                requiem_conj_summon_clannfear = { cost = 65, duration = 60 },
                requiem_conj_summon_flame_atronach = { cost = 70, duration = 60 },

                requiem_conj_summon_greater_bonewalker = { cost = 100, duration = 60 },
                requiem_conj_summon_dremora = { cost = 110, duration = 60 },
                requiem_conj_summon_frost_atronach = { cost = 105, duration = 60 },

                requiem_conj_summon_hunger = { cost = 150, duration = 60 },
                requiem_conj_summon_daedroth = { cost = 180, duration = 60 },
                requiem_conj_summon_winged_twilight = { cost = 160, duration = 60 },
                requiem_conj_summon_storm_atronach = { cost = 190, duration = 60 },
                -- z81ft provisional only; creature/spell balance is deferred.
                requiem_conj_summon_ogrim = { cost = 170, duration = 60 },

                -- z81ft: rank moved to Expert; numeric balance intentionally unchanged.
                requiem_conj_summon_bonelord = { cost = 260, duration = 60 },
                -- z81ft provisional only; Lich uses the generic Tribunal creature.
                requiem_conj_summon_lich = { cost = 320, duration = 60 },
                requiem_conj_summon_golden_saint = { cost = 320, duration = 60 },
                -- z81ft provisional only; keep equal to Golden Saint until the
                -- creature/spell balance pass.
                requiem_conj_summon_dark_seducer = { cost = 320, duration = 60 },
                -- Reserved for the dedicated Requiem actor/effect.
                requiem_conj_summon_dremora_lord = { cost = 300, duration = 60 },
            },
            baseSummonLimit = 1,
            spawnRadius = 120.0,
            -- v0.96z81gg: Skyrim/Requiem-style aimed summon placement.
            -- Without Extended Binding the target is intentionally close; the
            -- perk multiplies this range instead of changing creature AI.
            placement = {
                enabled = true,
                baseRange = 450.0,
                surfaceBackoff = 55.0,
                navSearchHorizontal = 220.0,
                navSearchVertical = 280.0,
                maxNavSnapDistance = 260.0,
            },
            debugLogging = true,
            -- v0.73 canonical startup harness for modern Requiem
            -- tier-based armored spellcasting. The global bootstrap uses this
            -- same table to grant armor and Requiem perk points.
            testBootstrap = {
                -- v0.96z81hp6: old Conjuration startup fixture retired. Curated
                -- Conjuration spells are granted by the cumulative Alteration starter.
                enabled = false,
                setConjurationSkill = 100,
                setEvasionSkill = 100,
                setArmorSkill = 100,
                grantPerkPoints = 20,
                grantAllImplementedSpells = true,
                selectSpellId = 'requiem_conj_summon_golden_saint',
                grantMaxMagickaTestSpell = true, -- z81gh: record retained only for legacy-save cleanup; setup does NOT apply it
                maxMagickaTestSpellId = 'requiem_test_conjuration_magicka',
                maxMagickaMagnitude = 1000,
                maxMagickaDurationSeconds = 3600,
                -- Added to inventory by the single canonical GLOBAL bootstrap.
                -- They are intentionally not auto-equipped; the player can
                -- compare robe/no armor, Light, Medium, Heavy and shield states.
                armorTestItems = {
                    'netch_leather_cuirass',
                    'netch_leather_boots',
                    'netch_leather_greaves',
                    'netch_leather_helm',
                    'netch_leather_gauntlet_left',
                    'netch_leather_gauntlet_right',
                    'netch_leather_pauldron_left',
                    'netch_leather_pauldron_right',
                    'bonemold_cuirass',
                    'bonemold_boots',
                    'bonemold_greaves',
                    'bonemold_helm',
                    'bonemold_bracer_left',
                    'bonemold_bracer_right',
                    'bonemold_pauldron_l',
                    'bonemold_pauldron_r',
                    'iron_cuirass',
                    'iron boots',
                    'iron_greaves',
                    'iron_helmet',
                    'iron_gauntlet_left',
                    'iron_gauntlet_right',
                    'iron_pauldron_left',
                    'iron_pauldron_right',
                    'iron_shield',
                    -- Heavy-material contrast for the Mass Effect test.
                    'daedric_cuirass',
                    'daedric_boots',
                    'daedric_greaves',
                    'daedric_god_helm',
                    'daedric_gauntlet_left',
                    'daedric_gauntlet_right',
                    'daedric_pauldron_left',
                    'daedric_pauldron_right',
                    'daedric_shield',
                },
            },
        },
    },

    movement = {
        -- Movement, Sprint & effective armor weight developer-facing balance values.
        -- Player-facing Sprint/Guard keybinds live in the settings UI; numerical
        -- movement tuning remains here.
        -- v0.47j movement adapter safety. PLAYER raw controls may be scaled,
        -- but NPC movement/sideMovement/run are never rewritten. NPC speed is
        -- represented by an owned non-negative Speed stat adapter that is
        -- applied once on activation and refreshed only when source inputs
        -- actually change.
        resourceGestures = { healthFraction = 0.10, magickaFraction = 0.10, fatigueFraction = 0.10, pollSeconds = 0.25 },
        movementControlScaleMin = 0.05,
        movementControlScaleMax = 3.00,
        -- Small epsilon used only for PLAYER raw-control ownership recovery. NPC
        -- movement axes are read-only in v0.47j.
        movementControlOwnershipEpsilon = 0.0005,

        -- One-time migration safety for saves touched by v0.44-v0.47, whose
        -- negative Speed modifiers could be converted by OpenMW into `damage`
        -- and then recursively misread as external positive modifiers.
        legacyNpcRunawayModifierThreshold = 300.0,
        legacyNpcRunawayBaseMax = 200.0,
        legacyMovementDamageMatchEpsilon = 0.25,
        npcMovementDebugInterval = 1.0,


        -- Only EQUIPPED armor slows movement. Inventory/backpack weight does
        -- not produce a gradual speed penalty; over-encumbrance still blocks
        -- movement through the engine's normal capacity check.
        -- v0.47l: Requiem-like land armor mobility tuning.
        -- Equipped armor can cost up to 20% ground speed. Any future reduction
        -- of effective armor weight must come from explicit Requiem effects/perks.
        armorSpeedPenaltyPercentPerWeight = 0.30,
        armorSpeedPenaltyMaxPercent = 20.0,

        -- Swimming is deliberately much more sensitive to worn armor than land
        -- movement. This makes removing heavy armor before a long swim a real
        -- tactical choice. Any mitigation comes only from explicit Requiem effects/perks.
        -- v0.47l changes LAND tuning only; the deliberately harsh v0.47k
        -- swimming coefficient remains unchanged for now.
        swimArmorSpeedPenaltyPercentPerWeight = 0.875,
        swimArmorSpeedPenaltyMaxPercent = 70.0,

        -- v0.63e: raw armor skill no longer reduces equipped armor weight.
        -- These historical curves are retained neutral for migration/reference;
        -- future reductions must come from explicit Requiem perk/effect hooks.
        armorSkillWeightMultiplierBySkill = {
            lightarmor = { { 0, 1.00 }, { 100, 1.00 } },
            mediumarmor = { { 0, 1.00 }, { 100, 1.00 } },
            heavyarmor = { { 0, 1.00 }, { 100, 1.00 } },
        },
        armorSkillWeightMultiplierMinBySkill = {
            lightarmor = 1.00, mediumarmor = 1.00, heavyarmor = 1.00,
        },

        -- Engine Run is kept at the NPC-safe ratio below. The actual GMST
        -- override lives in Requiem.omwaddon and must match this value. Player
        -- Sprint/Dodge/flight/burst and species benchmarks use the x2.40
        -- reference ratio. Ordinary PLAYER land Run has its own reviewed
        -- multiplier below, through the same Speed adapter.
        engineBaseRunMultiplier = 1.60,
        playerRunSpeedMultiplier = 2.40,
        -- Grounded PLAYER Sneak + Run. The neutral trial travels at 204.75 units/s.
        sneakRunSpeedScale = 1.40,
        -- TEST: ordinary PLAYER Run follows the reviewed Mixamo Slow Run:
        -- native stride180.035226 / source cycle(22/30)s =245.502581 units/s.
        -- Neutral Walk130 *1.888481390891914 matches its original cadence.
        -- Existing Sprint/Dodge/flight/burst and creature reference stays above.
        ordinaryRun = {
            playerSpeedMultiplier = 1.888481390891914,
            fatiguePerSecond = 0.25,
            fatigueRegenPenaltyPercent = 100.0,
        },
        -- TEST / NOT FINAL: PLAYER land locomotion. Immediate walking target
        -- (subject to the retained native Run minimum-speed floor),
        -- then ordinary Run in .30s; another .60s from Run to full Sprint.
        -- Voluntary Sprint release returns to Run in .12s. Releasing movement
        -- never writes stale axes or adds sliding; native stopping stays owned
        -- by the engine. No armor scaling or change to existing top speeds/costs.
        motionRamp = {
            enabled = true,
            runSeconds = 0.30,
            sprintSeconds = 0.60,
            sprintBrakeSeconds = 0.12,
        },
        -- Compiled into our native GMSTs. OpenMW keeps the world-space launch
        -- inertia; these remove only additional steering while airborne.
        nativeAirControl = {
            base = 0.0,
            acrobaticsMultiplier = 0.0,
        },
        -- Ordinary land Run and grounded PLAYER Sneak + Run retain 70% speed
        -- straight backward. Diagonals blend by the backward share of input.
        backwardRunSpeedMultiplier = 0.70,

        -- NPC Run is now 100% owned by vanilla AI. Requiem never writes the
        -- controls.run flag; the engine-wide x1.60 baseline above is therefore
        -- the NPC run multiplier as well.

        -- NPC stat adapter bounds. Requiem never writes a negative modifier;
        -- slowdown uses positive Speed.damage, acceleration a positive modifier.
        npcSpeedAdapterMinModified = 0.0,
        npcSpeedAdapterMaxModified = 500.0,

        -- NPC adapter refresh is intentionally slow and change-driven. The
        -- adapter is applied once when the actor becomes active, then these
        -- values are only polled to detect genuine external changes. No stat
        -- write occurs when the fingerprint is unchanged.
        npcSpeedRefreshIntervalSeconds = 0.75,
        npcSpeedSourceChangeEpsilon = 0.05,
        npcArmorWeightChangeEpsilon = 0.05,

        -- Compatibility-only legacy hook. Raw Athletics is retired from Requiem
        -- progression and never changes movement Fatigue. Explicit Requiem
        -- effects/perks may still reuse this multiplier API until the magic pass.
        athleticsFatigueMultiplier = { { 0, 1.00 }, { 100, 1.00 } },
        athleticsFatigueMultiplierMin = 1.00,

        -- Established NPC/other-mode base drain; PLAYER ordinary land Run
        -- instead uses ordinaryRun's conditional exhaustion above.
        runFatiguePerSecond = 5.0,
        swimFatiguePerSecond = 5.0,
        swimRunFatiguePerSecond = 7.0,

        -- Wearing armor also makes sustained movement more tiring. This uses
        -- EFFECTIVE equipped armor weight. Raw armor skill does not reduce it; only
        -- explicit Requiem effects/perks may do so. 100 effective weight => x2.00
        -- movement Fatigue cost.
        armorFatigueCostPercentPerEffectiveWeight = 1.00,
        armorFatigueCostMaxPercent = 250.0,

        -- Swimming in armor is substantially more exhausting than moving on
        -- land. This still uses EFFECTIVE armor weight; raw armor skill does not mitigate it.
        swimArmorFatigueCostPercentPerEffectiveWeight = 1.50,
        swimArmorFatigueCostMaxPercent = 350.0,

        -- Sprint: player-facing key binding is registered in settings_menu.lua.
        -- The multiplier remains developer-facing balance data here.
        -- Fast Run.fbx:236.715495 units / (16/30)s =443.841554 units/s.
        -- Neutral reference Walk130 *2.40 *this multiplier keeps source cadence.
        sprintSpeedMultiplier = 1.4225690827822743,
        sprintJump = {
            enabled = true,
            -- Fraction of approach speed above the ordinary moving jump's horizontal speed.
            extraSpeedShare = 0.20,
            maxHeightMultiplier = 1.65,
        },
        sprintAnimation = {
            enabled = true,
            group = 'requiemsprintforward',
            stop = {group='requiemsprintstop', minimumSpeed=90, speedWindowSeconds=.12, releaseWindow=.28},
            pivot = {
                -- Broad source plant is Sprint-only; ordinary Run uses sourceTurn.running.
                left = 'requiemrunpivotleft', right = 'requiemrunpivotright',
                angleDegrees = 150, windowSeconds = 0.24, minimumSpeed = 100,
                plantScale=.30, plantSeconds=.12, recoverSeconds=.30,
                followThroughDegrees=65, rearmSeconds=.22, steadyDegreesPerSecond=100,
            },
            nativeVelocity = 443.8415538280696,
            -- Align the left footfall: Slow31/48 -> Fast19/32 of a cycle.
            phaseOffset = -0.05208333333333333,
        },
        -- Lateral ground travel per one-handed animation cycle, in world units.
        crossoverRunLeftDistance = 182,
        crossoverRunRightDistance = 152,
        -- Playback rate of the fitted third-person draw and return to the sheath.
        oneHandedDrawSpeed = .315,
        shieldDrawSpeed = .18,
        -- World units per lateral shield stride.
        shieldStrafeDistance = {walkleft=111, walkright=109, runleft=182, runright=187},
        -- TEST: supplied Jog backward and settled +/-45 degree diagonal cycles.
        -- Presentation only; speed/backward penalty, controls and payment unchanged.
        -- Dedicated diagonal clips require native turn-to-movement and empty-hand stance.
        directionalRunAnimation = {
            enabled = true,
            -- Sheathed rear diagonals share Jog Backward while the four
            -- dedicated diagonal clips are disabled.
            diagonalsEnabled = false,
            nativeTurnToMovement = true,
            inputThreshold = 0.05,
            straightMaxSideRatio = 0.15,
            diagonalMinSideRatio = 0.85,
            diagonalMaxSideRatio = 1.18,
            settleSeconds = 0.16,
            minimumObservedSpeed = 1.0,
            profiles = {
                back = {group='requiemjogback',nativePrefix='runback',nativeVelocity=186.72589977494,phaseOffset=-0.187499990122337},
                forwardLeft = {group='requiemjogforwardleft',nativePrefix='runforward',nativeVelocity=214.00737185685,phaseOffset=-0.585833324235497},
                forwardRight = {group='requiemjogforwardright',nativePrefix='runforward',nativeVelocity=214.012991210503,phaseOffset=-0.10583332799059},
                backRight = {group='requiemjogbackright',nativePrefix='runback',nativeVelocity=179.95828618763,phaseOffset=-0.441287868320121},
                backLeft = {group='requiemjogbackleft',nativePrefix='runback',nativeVelocity=179.962979867196,phaseOffset=0.0359848404800927},
            },
        },
        crouchWalkAnimation = {
            playStarts = false,
            -- Source turn footwork keeps a separate visual heading while the
            -- camera/native input turns freely. Partial fast arcs finish at
            -- the matching source phase; full half-turns retain source timing.
            sourceTurn = {
                enabled=true, intentAngleDegrees=20, minimumRateDegrees=400,
                headingStepDegrees=5, maximumCompensationDegrees=240,
                finishAngleToleranceDegrees=3,
                finishSteadySeconds=.05,
                travelSupport={minimumPlayback=.10,maximumPlayback=4,reversalDegrees=10},
                walking={plantScale=.40, plantSeconds=.30, recoverSeconds=.80},
                running={intentAngleDegrees=150,plantScale=.65, plantSeconds=.18, recoverSeconds=.65},
                sneakWalking={enabled=false,sourceMode='sneakWalkingBent',entrySeconds=.12, plantScale=.50, plantSeconds=.22, recoverSeconds=.90},
                sneakRunning={sourceMode='running',intentAngleDegrees=150,entrySeconds=.08, plantScale=.65, plantSeconds=.14, recoverSeconds=.62},
            },
            fastTurn = {
                enabled=true, angleDegrees=145, windowSeconds=.30,
                rearmSeconds=.20, steadyRateDegrees=90, followThroughDegrees=70,
                standingLeft='requiemstandingreversalleft', standingRight='requiemstandingreversalright',
                crouchLeft='requiemcrouchreversalleft', crouchRight='requiemcrouchreversalright',
            },
            turn = {enabled=true, left='requiemcrouchturnleft', right='requiemcrouchturnright',
                startAngleDegrees=10, stepDegrees=45, minimumRateDegrees=8,
                minimumPlayback=.8, maximumPlayback=2.8, maximumSampleSeconds=.25},
            -- Authored stride in game units per second at source playback speed.
            nativeVelocity = {forward=111.740979, back=94.167634, right=118.938062, left=118.941188},
            runVelocity = {forward=242.244699, back=227.331585, right=254.530650, left=254.537282},
            -- Left-foot contact in Standing Run relative to the matching slow cycle (fraction of a stride).
            runPhaseOffset = {forward=0.028423, back=0.032927, right=0.044262, left=0.060248},
        },
        swimRigHeight = 133, -- full height of the stock NPC skeleton bounds before race scaling
        surfaceSwimAnimation = {
            enterPitchDegrees=8, divePitchDegrees=14,
            maxUpwardPitchDegrees=0.25, -- forward travel at the waterline; camera retains the full look angle
            enterDepthMargin=2, exitDepthMargin=5, -- world units below the native swim cap
        },
        -- Mixamo running jump: visual-only, native flight and jump costs.
        runningJumpAnimation = {
            enabled = true,
            group = 'requiemjumpforward',
            backwardGroup = 'requiemjumpback',
            standingGroup = 'requiemjumpstanding',
            walkingGroup = 'requiemjumpwalk',
            witnessWindowSeconds = 0.25,
            verticalEpsilon = 0.001,
            riseSampleSeconds = 0.06,
            descentProbeUnits = 4096,
            motionSample = {minimumSeconds=.02, maximumSeconds=.25, maximumSpeed=10000},
            impact = {light='rqlandlight', soft='rqlandsoft', hard='rqlandhard', minimumDrop=66,
                hardDrop=170, minimumAirSeconds=.15, maxContactGap=18, standingFloorOffset=standingFloorOffset,
                floorTolerance=2, contactSettleSeconds=1/30,
                lightSeconds=.24, softSeconds=24/30, hardSeconds=58/30},
            -- Visual-only entry after a confirmed forward jump into swimmable water.
            dive = {
                enabled = true,
                group = 'requiemdive',
                standingFloorOffset = standingFloorOffset,
                minimumPlaybackSeconds = 0.60, -- shorten the wind-up on a short flight
                swimTransitionSeconds = 0.45,
                swimTransitionPrefix = 'requiemdive_',
                maximumPredictionSeconds = 4.0,
                maximumActivationSeconds = 30.0,
                minimumHorizontalSpeed = 30,
                probeIntervalSeconds = 0.05,
                footprintRadius = 20,
                surfaceProbeHeight = 32,
                surfaceEpsilon = 2,
                pathHeightOffset = 32,
                pathSegments = 8,
            },
        },
        sprintFatigueMultiplier = 2.00,
        sprintMinimumFatigue = 0.10,
        -- A held Sprint may resume after exhaustion once small regeneration
        -- pulses have accumulated. A fresh press uses the ordinary minimum.
        sprintResumeFatigue = 2.0,

        -- v0.63g: active Dodge is an explicit ability, never a raw Athletics bonus.
        -- It is temporarily developer-unlocked until the Evasion/Light Armor perk
        -- that grants it is finalized. Sprint/Run + back/strafe mirrors classic
        -- Requiem input; a dedicated Dodge action may also dodge forward.
        dodge = {
            enabled = true,
            mysticDodgeMagickaCost = 25, -- TEST / NOT FINAL: fixed perk ability cost
            mysticDodgeDistanceMultiplier = 1.30, -- Relative to the unarmored 0.18 s reference burst.
            mysticDodgeMinDistance = 40, -- TEST: reject negligible movement
            developerUnlocked = false,
            fatigueCost = 15.0,
            -- Native units at actor scale 1, from the four 30 Hz FBX hip tracks.
            distance = { forward = 169.30, backward = 171.86, left = 146.54, right = 150.60 },
            -- First planted foot after flight, in frames of the original 30 Hz clips.
            runResumeFrame = { forward = 22, backward = 23, left = 21, right = 19 },
            mysticReferenceSeconds = 0.18,
            invulnerabilitySeconds = 0.16,
            cooldownSeconds = 0.35,
            speedMultiplier = 1.85,
            requireCombatStance = true,
            forbidMediumHeavyBodyArmor = true,
            forbidHeavyArmor = true, -- compatibility alias; v0.74 uses the body-slot rule above
            allowDedicatedForward = true,
            allowSprintFallbackForward = false,
        },

        movementInputThreshold = 0.05,

        -- v0.68f: Athletics/Acrobatics are retired from Requiem progression.
        -- Real distance travelled now trains the appropriate merged physical
        -- discipline. Vertical land movement is ignored, so bunny hopping does
        -- not create extra XP; swimming uses full 3D distance.
        training = {
            enabled = true,
            xpPerWorldUnit = 0.00004,
            walkMultiplier = 0.25,
            runMultiplier = 1.00,
            sprintMultiplier = 1.50,
            swimMultiplier = 2.00,

            -- Medium/heavy BODY armor chooses Armor; otherwise movement trains
            -- Evasion. Shields do not switch the movement discipline. Heavier
            -- medium/heavy body armor provides a modest extra training load.
            armorXpBonusPercentPerEffectiveWeight = 0.50,
            armorXpBonusMaxPercent = 50.0,

            -- Batch direct XP awards to avoid per-frame interface/log churn.
            grantBatchXp = 0.05,
            maxCreditedDistancePerUpdate = 256.0,
            debug = true,

        },

        -- Runtime update granularity. Movement control scaling is refreshed
        -- every frame; Fatigue drain uses dt directly and this value only gates
        -- debug/cache refreshes where applicable.
        debugLogIntervalSeconds = 1.0,
    },

    mobilityMagic = { -- TEST / NOT FINAL; jump multipliers are HEIGHT, matching Jump.
        feather = { duration=60, normal=40, empowered=60,
            jumpNormal=1.20, jumpEmpowered=1.35, fallNormal=0.70, fallEmpowered=0.50 },
        burden = { duration=20, normal=40, empowered=60,
            jumpNormal=0.75, jumpEmpowered=0.55 },
        applicationTimeout=1.0, -- seconds to confirm asynchronous native application
    },
    jumpCharge = { -- TEST / NOT FINAL: multiplier means ballistic jump HEIGHT.
        lifetime = 15, minSkill = 25, maxSkill = 100,
        minMultiplier = 1.5, maxMultiplier = 2.5,
        empoweredBonusMultiplier = 1.5,
    },

    fallDamage = {
        -- v0.68e: vanilla Acrobatics no longer participates in falling.
        -- Native OpenMW fall damage is disabled by GMST overrides in
        -- Requiem.omwaddon; this local-script calculation is authoritative.
        enabled = true,

        -- Keep the familiar Morrowind scale while removing skill dependence.
        safeDistance = 400.0,
        -- Native gravity in world units/s^2; speed -> equivalent fall distance.
        gravityUnits = 8.96 * 69.99125109,
        slowfallSampleSeconds = 0.10, -- TEST: observed airborne descent window

        damagePerUnit = 0.07,

        -- Preserve the native idea that Jump magic softens a landing, but the
        -- reduction is explicit and does not involve Acrobatics.
        jumpEffectSafeDistancePerMagnitude = 1.0,

        -- Large one-frame Z changes are treated as teleports/cell placement,
        -- never as physical falls.
        teleportZGuardDistance = 2048.0,

        debug = true,
    },

    combat = {
        -- Re-arm only a peaceful victim after a break in attacks. Fines and
        -- the two spatial checks use native crime GMSTs.
        rangedCrime = { witnessReplySeconds = 1.0, encounterQuietSeconds = 10.0 },
        -- OpenMW 0.51 assigns base + random[0,.9], then waits on positive
        -- cooldowns only, after the native attack becomes ready again.
        -- A negative base removes most of that extra wait without skipping
        -- attack recovery. Both native actor families share this first test.
        nativeAttackDelay = { npcBase=-0.65, creatureBase=-0.65 }, -- TEST / NOT FINAL
        -- Native Player/NPC fists: fCombatDistance * fHandToHandReach.
        -- CREA physical reaches stay separate; native empty-weapon AI also
        -- reads this GMST for its approach/start distance.
        handToHand = { -- TEST / NOT FINAL; successful human fists damage Health only.
            reach=0.40, -- 51.2 at the current native base128.
            referenceSkillEquivalent=100.0,
            healthDamageScale=0.25,
        },
        -- v0.95h: current armor-rating normalization moved into the central
        -- developer balance config without changing any numbers. Per-item
        -- Requiem baseArmor overrides will be the next armor-balance layer.
        armorRating = {
            curveScale = 17.4,
            curveExponent = 0.441,
            baseMultiplier = 1.0,
            classMultiplier = { light = 0.75, medium = 1.00, heavy = 1.20 },
            damageReductionPerAR = 0.005,

            -- v0.96z81dj ARMOR BALANCE TARGETS
            -- These values are the desired physical Armor Rating of a complete
            -- standard set WITHOUT a shield and with no perks, tempering or other
            -- bonuses. The armor-balance resolver derives each family's Requiem
            -- baseArmor from this table. Existing Morrowind slot weights total 0.90
            -- without a shield, so every piece in a family shares one quality
            -- rating while coverage is still handled by the slot weights in combat.lua.
            familyTargetsNoShield = {
                netch             = { class = 'light',  armorRating = 60  },
                nordic_fur        = { class = 'light',  armorRating = 60  },
                chitin            = { class = 'light',  armorRating = 70  },
                morag_tong        = { class = 'light',  armorRating = 75  },
                wolf_armor        = { class = 'light',  armorRating = 80  },
                dark_brotherhood  = { class = 'light',  armorRating = 85  },
                snow_wolf_armor   = { class = 'light',  armorRating = 90  },
                dreugh            = { class = 'light',  armorRating = 100 },
                glass             = { class = 'light',  armorRating = 110 },

                bear_armor        = { class = 'medium', armorRating = 80  },
                bonemold          = { class = 'medium', armorRating = 90  },
                orcish            = { class = 'medium', armorRating = 105 },
                snow_bear_armor   = { class = 'medium', armorRating = 115 },
                adamantium        = { class = 'medium', armorRating = 125 },
                indoril           = { class = 'medium', armorRating = 135 },
                stalhrim          = { class = 'medium', armorRating = 145 },
                royal_guard       = { class = 'medium', armorRating = 160 },

                iron              = { class = 'heavy',  armorRating = 100 },
                steel             = { class = 'heavy',  armorRating = 110 },
                dwemer            = { class = 'heavy',  armorRating = 125 },
                nordic            = { class = 'heavy',  armorRating = 125 },
                ebony             = { class = 'heavy',  armorRating = 150 },
                her_hand          = { class = 'heavy',  armorRating = 180 },
                daedric           = { class = 'heavy',  armorRating = 240 },
            },

            -- v0.96z81dk: equivalent no-shield quality targets for armor that is
            -- not a complete standard family: faction sub-sets, lone pieces,
            -- artifacts and unique equipment. The number is intentionally on the
            -- same scale as familyTargetsNoShield so every armor record can be
            -- compared against the ordinary-set ladder even when it occupies only
            -- one slot (for example a helm, cuirass or shield).
            specialEquivalentTargets = {
                -- Imperial Legion construction groups.
                imperialSteel       = { class = 'heavy',  armorRating = 110 },
                imperialChain       = { class = 'medium', armorRating = 85  },
                imperialStudded     = { class = 'light',  armorRating = 65  },
                imperialNewtscale   = { class = 'light',  armorRating = 70  },
                imperialSilver      = { class = 'heavy',  armorRating = 120 },
                imperialDragonscale = { class = 'medium', armorRating = 100 },
                imperialTemplar     = { class = 'heavy',  armorRating = 120 },

                -- Incomplete / found-only ordinary families.
                trollbone           = { class = 'heavy',  armorRating = 115 },
                nordicIron          = { class = 'heavy',  armorRating = 105 },
                nordicRingmail      = { class = 'medium', armorRating = 85  },
                basicLeather        = { class = 'light',  armorRating = 60  },
                colovianFur         = { class = 'light',  armorRating = 60  },
                telvanniCephalopod  = { class = 'light',  armorRating = 70  },
                telvanniMoleCrab    = { class = 'light',  armorRating = 65  },
                velothianChitin     = { class = 'light',  armorRating = 70  },
                velothianSteel      = { class = 'light',  armorRating = 75  },
                velothianNetch      = { class = 'light',  armorRating = 60  },
                goblinShield        = { class = 'light',  armorRating = 75  },
                slaveBracer         = { class = 'heavy',  armorRating = 50  },
                dukesGuard          = { class = 'heavy',  armorRating = 120 },
                redoranMaster       = { class = 'medium', armorRating = 120 },
                dustAdept           = { class = 'light',  armorRating = 70  },
                gondolier           = { class = 'medium', armorRating = 20  },
                imperialSilverHelm  = { class = 'heavy',  armorRating = 120 },
                rieklingShield      = { class = 'light',  armorRating = 60  },

                -- Formal artifacts / exceptional uniques. Strong enchantment does
                -- not automatically imply strong physical armor (Blinding Speed,
                -- Bloodworm), while the famous best-in-slot armor pieces preserve
                -- their vanilla role above ordinary material tiers.
                artifactApostleBoots    = { class = 'light',  armorRating = 130 },
                artifactTenPaceBoots    = { class = 'light',  armorRating = 130 },
                artifactSaviorsHide     = { class = 'light',  armorRating = 150 },
                artifactBlindingSpeed   = { class = 'light',  armorRating = 60  },
                uniqueConoonBoots       = { class = 'light',  armorRating = 100 },

                artifactEbonyMail      = { class = 'medium', armorRating = 200 },

                artifactDragonbone     = { class = 'heavy',  armorRating = 300 },
                artifactLordsMail      = { class = 'heavy',  armorRating = 300 },
                artifactRandagulf      = { class = 'heavy',  armorRating = 270 },
                artifactWraithguard    = { class = 'heavy',  armorRating = 240 },
                artifactBearclaw       = { class = 'heavy',  armorRating = 270 },
                artifactClavicus       = { class = 'heavy',  armorRating = 240 },
                artifactAurielShield   = { class = 'heavy',  armorRating = 150 },
                artifactEleidonWard    = { class = 'heavy',  armorRating = 300 },
                artifactSpellBreaker   = { class = 'heavy',  armorRating = 210 },
                artifactBloodworm      = { class = 'heavy',  armorRating = 115 },
                uniqueAzurasServant    = { class = 'heavy',  armorRating = 240 },
                uniqueSaintShield      = { class = 'heavy',  armorRating = 150 },
                uniqueDwemerBattleShield = { class = 'heavy', armorRating = 125 },

                -- Named enchanted pieces that are material variants rather than
                -- formal artifacts.
                chitinUniqueGauntlet   = { class = 'light',  armorRating = 70  },
                bonemoldUnique         = { class = 'medium', armorRating = 90  },
                ebonyUnique            = { class = 'heavy',  armorRating = 150 },
                daedricUnique          = { class = 'heavy',  armorRating = 240 },
                dwemerUnique           = { class = 'heavy',  armorRating = 125 },
            },
        },
        -- PLAYER/NPC: the newly equipped shield/two-handed weapon replaces
        -- the other side; a shield can also be worn with an empty right hand.
        equipmentCompatibility = {
            shieldReplacesTwoHandedWeapon = true,
            robeReplacesArmor = true,
            robeArmorSlots = {'Cuirass', 'LeftPauldron', 'RightPauldron', 'Greaves'},
            reconcileRetrySeconds = 0.10,
        },
        -- z80zg: native-state-driven two-stage weapon switching. When one drawn
        -- weapon is replaced by another, sheath the old weapon before drawing
        -- the new one instead of teleporting models in the hand.
        weaponSwapPresentation = {
            enabled = true,
            -- Extra delay after the real holster and native replacement.
            transitionDelay = 0.00,
            animationSpeed = 1.00,
            drawRetryInterval = 0.15,
            maxPhaseSeconds = 4.00,
            debug = true,
        },
        -- v0.68f: one authoritative physical-hit training path for the merged
        -- Evasion/Armor skills. Native Light/Medium/Heavy/Unarmored hit XP is
        -- suppressed to prevent double progression. XP follows predicted final
        -- Health damage after Guard + Armor/AP and is capped per contact.
        defenseSkillTraining = {
            enabled = true,
            xpPerHealthDamage = 0.010,
            healthDamageCap = 50.0,
            minimumHealthDamage = 1.0,
            debug = true,
        },

        -- v0.67 explicit-source Armor Penetration.
        -- Raw One-Handed/Two-Handed skill never grants AP. Melee AP comes only
        -- from explicit weapon-focus perks plus general One-/Two-Handed AP
        -- magic effects. The weapon specialization decides the single attack
        -- direction (Chop/Slash/Thrust) on which those sources can penetrate.
        -- Requiem rule: Power Attack uses 100% AP; Normal Attack uses 50%.
        armorPenetration = {
            enabled = true,
            normalMeleeMultiplier = 0.50,
            powerMeleeMultiplier = 1.00,
        },

        accuracy = {
            -- v0.63f CONTACT AUTHORITY.
            -- OpenMW still performs its collision/reach test, but its secondary
            -- RPG hit roll is forced to succeed with a hidden Fortify Attack
            -- adapter. Weapon Skill / AGI / Luck / Fatigue / Sanctuary therefore
            -- do not decide whether a physical contact is a hit.
            physicalContactFortifyAttack = 10000.0,
            -- Dodge i-frames temporarily exceed contact authority through an
            -- owned Sanctuary adapter so native on-strike effects are skipped.
            dodgeNativeSanctuary = 20000.0,
            updateIntervalSeconds = 0.05,
        },

        avoidance = {
            -- Explicit Requiem avoidance is a separate post-contact layer.
            -- v0.76: Dodge contributes 10% Evasion-family Avoidance; Meteoric
            -- Reflexes upgrades that same family to 50%. Independent future
            -- sources (for example Sanctuary/Светоч) compose multiplicatively.
            enabled = true,
            maxChance = 0.75,
            blur = {
                enabled = true, effectId = 'requiem_blur', chancePerMagnitude = 0.01,
                stackGroup = 'illusion-blur', stackMode = 'max',
            },

            -- Future Sanctuary/"Светоч" bridge. When enabled, one point of
            -- Sanctuary magnitude can represent one percentage point of
            -- physical Avoidance without re-entering OpenMW's native hit roll.
            sanctuary = {
                enabled = false,
                chancePerMagnitude = 0.01,
                stackGroup = 'sanctuary',
            },
        },

        -- v0.56 melee damage rebalance. Steel is the reference material.
        -- Skyrim/Requiem-style anchors: Steel Dagger 30, Sword 48, War Axe 54,
        -- Mace 60, Greatsword 102, Battleaxe 108, Warhammer 120.
        -- Power Attack remains a separate multiplier in attackModes for now.
        meleeDamage = {
            profiles = {
                -- v0.96z81dn: 1H blade construction now matters. Generic
                -- shortBlade1H/longBlade1H remain fallback profiles only.
                dagger1H        = { maxBase = 30.0, minRatio = 0.35 },
                tanto1H         = { maxBase = 28.0, minRatio = 0.35 },
                shortsword1H    = { maxBase = 48.0, minRatio = 0.35 },
                wakizashi1H     = { maxBase = 48.0, minRatio = 0.35 },
                shortBlade1H    = { maxBase = 48.0, minRatio = 0.35 },

                straightSword1H = { maxBase = 48.0, minRatio = 0.25 },
                broadsword1H    = { maxBase = 48.0, minRatio = 0.25 },
                sabre1H         = { maxBase = 48.0, minRatio = 0.25 },
                katana1H        = { maxBase = 48.0, minRatio = 0.25 },
                longBlade1H     = { maxBase = 48.0, minRatio = 0.25 },
                axe1H        = { maxBase = 54.0,  minRatio = 0.25 },
                club1H       = { maxBase = 48.0,  minRatio = 0.25 },
                mace1H       = { maxBase = 60.0,  minRatio = 0.25 },
                blunt1H      = { maxBase = 60.0,  minRatio = 0.25 },
                claymore2H    = { maxBase = 102.0, minRatio = 0.20 },
                daiKatana2H   = { maxBase = 102.0, minRatio = 0.20 },
                longBlade2H   = { maxBase = 102.0, minRatio = 0.20 },
                axe2H        = { maxBase = 108.0, minRatio = 0.20 },
                warhammer2H  = { maxBase = 120.0, minRatio = 0.20 },

                -- Morrowind-only archetypes have no direct Skyrim steel anchor.
                -- First-pass values keep them below the dedicated heavy 2H trio:
                -- staff trades raw damage for speed; spear trades raw damage for reach.
                staff2H      = { maxBase = 84.0,  minRatio = 0.20 },
                spear2H      = { maxBase = 78.0,  minRatio = 0.20 },
            },

            -- Keep the existing mild material curve except for Steel, which is
            -- now exactly 1.00 so the profile values above are literal Steel damage.
            -- v0.90 directional melee damage. Values multiply the normalized
            -- Requiem weapon base AFTER material resolution but BEFORE actor
            -- attributes/perks/tempering. 1.00 is the weapon's optimal use.
            -- UI always presents Normal / Power for each direction.
            directional = {
                enabled = true,
                profiles = {
                    -- Short Blade subtypes: dagger is the weakest raw-damage
                    -- option; tanto is strongly thrust-biased; wakizashi is the
                    -- cutting member of the family. AP direction remains Thrust
                    -- for the entire Short Blade weapon specialization.
                    dagger1H     = { chop = 0.65, slash = 0.80, thrust = 1.00 },
                    tanto1H      = { chop = 0.60, slash = 0.75, thrust = 1.00 },
                    shortsword1H = { chop = 0.75, slash = 0.90, thrust = 1.00 },
                    wakizashi1H  = { chop = 0.75, slash = 1.00, thrust = 0.90 },
                    shortBlade1H = { chop = 0.75, slash = 0.90, thrust = 1.00 },

                    -- One-handed Long Blade subtypes. Raw maximum stays at the
                    -- Steel Sword anchor (48); construction only redistributes
                    -- efficiency by attack direction. Sword AP is still Thrust-only.
                    straightSword1H = { chop = 0.90, slash = 0.95, thrust = 1.00 },
                    broadsword1H    = { chop = 1.00, slash = 0.95, thrust = 0.80 },
                    sabre1H         = { chop = 0.90, slash = 1.00, thrust = 0.70 },
                    katana1H        = { chop = 0.90, slash = 1.00, thrust = 0.85 },
                    longBlade1H     = { chop = 0.90, slash = 0.95, thrust = 1.00 },
                    claymore2H   = { chop = 0.95, slash = 1.00, thrust = 0.90 },
                    daiKatana2H  = { chop = 0.95, slash = 1.00, thrust = 0.75 },
                    longBlade2H  = { chop = 0.95, slash = 1.00, thrust = 0.90 },
                    axe1H        = { chop = 1.00, slash = 0.90, thrust = 0.55 },
                    axe2H        = { chop = 1.00, slash = 0.90, thrust = 0.50 },
                    club1H       = { chop = 1.00, slash = 0.85, thrust = 0.45 },
                    mace1H       = { chop = 1.00, slash = 0.95, thrust = 0.65 },
                    blunt1H      = { chop = 1.00, slash = 0.95, thrust = 0.65 },
                    warhammer2H  = { chop = 1.00, slash = 0.95, thrust = 0.60 },
                    staff2H      = { chop = 1.00, slash = 0.95, thrust = 0.75 },
                    spear2H      = { chop = 0.40, slash = 0.40, thrust = 1.00 },
                    -- Halberds remain in the Two-Handed/Spear perk family, but
                    -- their blade gives them a real cutting role. Thrust keeps
                    -- the canonical AP direction; Chop is the raw-damage mode.
                    halberd2H    = { chop = 1.00, slash = 0.90, thrust = 0.80 },
                },
            },

            -- v0.96z29: wider Requiem-style material progression. Steel remains
            -- the literal reference tier; late materials now produce a meaningful
            -- damage upgrade instead of the old ~4-12% endgame spread.
            -- v0.96z81dp: canonical physical-material damage ladder.
            -- Construction/profile remains the dominant damage axis; material is
            -- the quality/tier axis. Primitive organic materials are explicitly
            -- below Iron instead of falling through to the old Basic fallback.
            -- Requiem 6.0.3 physical bases, after Reqtificator x6.
            -- Literal per-profile tiers supersede the generic material curve.
            -- Short swords/wakizashi deliberately use the full 1H sword damage.
            maxByProfileMaterial = {
                dagger1H = { iron = 24.0, steel = 30.0, dwemer = 42.0, orcish = 48.0, glass = 54.0, ebony = 60.0, daedric = 72.0, silver = 30.0, stalhrim = 60.0 },
                shortsword1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                wakizashi1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                shortBlade1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                straightSword1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                broadsword1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                sabre1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                katana1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                longBlade1H = { iron = 42.0, steel = 48.0, dwemer = 60.0, orcish = 66.0, glass = 72.0, ebony = 78.0, daedric = 90.0, silver = 48.0, stalhrim = 78.0 },
                axe1H = { iron = 48.0, steel = 54.0, dwemer = 66.0, orcish = 72.0, glass = 78.0, ebony = 84.0, daedric = 96.0, silver = 54.0, stalhrim = 84.0 },
                mace1H = { iron = 54.0, steel = 60.0, dwemer = 72.0, orcish = 78.0, glass = 84.0, ebony = 90.0, daedric = 102.0, silver = 60.0, stalhrim = 90.0 },
                blunt1H = { iron = 54.0, steel = 60.0, dwemer = 72.0, orcish = 78.0, glass = 84.0, ebony = 90.0, daedric = 102.0, silver = 60.0, stalhrim = 90.0 },
                claymore2H = { iron = 96.0, steel = 102.0, dwemer = 114.0, orcish = 120.0, glass = 126.0, ebony = 132.0, daedric = 144.0, silver = 102.0, stalhrim = 132.0 },
                daiKatana2H = { iron = 96.0, steel = 102.0, dwemer = 114.0, orcish = 120.0, glass = 126.0, ebony = 132.0, daedric = 144.0, silver = 102.0, stalhrim = 132.0 },
                longBlade2H = { iron = 96.0, steel = 102.0, dwemer = 114.0, orcish = 120.0, glass = 126.0, ebony = 132.0, daedric = 144.0, silver = 102.0, stalhrim = 132.0 },
                axe2H = { iron = 102.0, steel = 108.0, dwemer = 120.0, orcish = 126.0, glass = 132.0, ebony = 138.0, daedric = 150.0, silver = 108.0, stalhrim = 138.0 },
                warhammer2H = { iron = 114.0, steel = 120.0, dwemer = 132.0, orcish = 138.0, glass = 144.0, ebony = 150.0, daedric = 162.0, silver = 120.0, stalhrim = 150.0 },
            },
            materialMultipliers = {
                flesh = 0.50,
                corkbulb = 0.55,
                wood = 0.65,
                netch = 0.75,
                chitin = 0.80,
                bone = 0.80,
                bonemold = 0.85,
                iron = 0.90,
                dreugh = 0.95,
                silver = 0.95,
                steel = 1.00,
                nordic = 1.05,
                dwemer = 1.10,
                orcish = 1.15,
                glass = 1.25,
                adamantium = 1.30,
                ebony = 1.40,
                stalhrim = 1.50,
                daedric = 1.60,
                -- Final fallback for truly unknown records after DB migration.
                basic = 0.90,
                neutral = 1.00,
            },
        },

        -- Thrown physical damage is unchanged; keep developer tuning here.
        thrownDamage = {
            maxBase = 24.0,
            minRatio = 0.35,
        },

        -- Nominal material AP for these Tribunal darts. The ordinary Marksman
        -- perk multiplier, contact quality and penetration cap still apply.
        thrownArmorPenetrationOverrides = {
            ['spring dart'] = 100.0,
            ['fine spring dart'] = 100.0,
            ['black dart'] = 100.0,
            ['fine black dart'] = 100.0,
        },

        -- v0.96z41 canonical ammunition balance. Raw damage rises moderately by
        -- material, while Armor Penetration remains the main reason to invest in
        -- better ammunition. Bolts keep a small AP advantage over arrows, but the
        -- old very large gap is intentionally reduced to follow modern Requiem.
        -- All tunable ammo combat numbers live here; combat.lua only consumes them.
        rangedAmmo = {
            fallbackMaterial = 'basic',
            -- Reference/fallback values also drive partial-draw interpolation and
            -- debug raw-multiplier reporting; keep them centralized here.
            referenceMaxDamage = { arrow = 12.0, bolt = 14.0 },
            minDamageRatio = { arrow = 0.30, bolt = 0.60 },
            materials = {
                basic      = { display = 'Basic',      arrowMaxDamage = 10.5, boltMaxDamage = 12.5, arrowArmorPenetration = 0.10, boltArmorPenetration = 0.16 },
                -- Primitive corkbulb ammunition: intentionally low raw damage and
                -- almost no armor penetration. It is real ammo, not a Basic fallback.
                corkbulb   = { display = 'Corkbulb',   arrowMaxDamage = 7.0,  boltMaxDamage = 8.5,  arrowArmorPenetration = 0.02, boltArmorPenetration = 0.03 },
                chitin     = { display = 'Chitin',     arrowMaxDamage = 10.0, boltMaxDamage = 12.0, arrowArmorPenetration = 0.08, boltArmorPenetration = 0.14 },
                bonemold   = { display = 'Bonemold',   arrowMaxDamage = 10.5, boltMaxDamage = 12.5, arrowArmorPenetration = 0.10, boltArmorPenetration = 0.14 },
                iron       = { display = 'Iron',       arrowMaxDamage = 11.0, boltMaxDamage = 13.0, arrowArmorPenetration = 0.12, boltArmorPenetration = 0.18 },
                silver     = { display = 'Silver',     arrowMaxDamage = 11.5, boltMaxDamage = 13.5, arrowArmorPenetration = 0.18, boltArmorPenetration = 0.24 },
                steel      = { display = 'Steel',      arrowMaxDamage = 12.0, boltMaxDamage = 14.0, arrowArmorPenetration = 0.16, boltArmorPenetration = 0.22 },
                nordic     = { display = 'Nordic',     arrowMaxDamage = 12.5, boltMaxDamage = 14.5, arrowArmorPenetration = 0.18, boltArmorPenetration = 0.24 },
                dwemer     = { display = 'Dwemer',     arrowMaxDamage = 12.5, boltMaxDamage = 15.0, arrowArmorPenetration = 0.22, boltArmorPenetration = 0.28 },
                orcish     = { display = 'Orcish',     arrowMaxDamage = 13.0, boltMaxDamage = 16.0, arrowArmorPenetration = 0.24, boltArmorPenetration = 0.30 },
                glass      = { display = 'Glass',      arrowMaxDamage = 13.5, boltMaxDamage = 17.0, arrowArmorPenetration = 0.28, boltArmorPenetration = 0.34 },
                adamantium = { display = 'Adamantium', arrowMaxDamage = 14.0, boltMaxDamage = 18.0, arrowArmorPenetration = 0.30, boltArmorPenetration = 0.36 },
                ebony      = { display = 'Ebony',      arrowMaxDamage = 15.0, boltMaxDamage = 19.0, arrowArmorPenetration = 0.34, boltArmorPenetration = 0.40 },
                stalhrim   = { display = 'Stalhrim',   arrowMaxDamage = 16.0, boltMaxDamage = 20.0, arrowArmorPenetration = 0.36, boltArmorPenetration = 0.42 },
                daedric    = { display = 'Daedric',    arrowMaxDamage = 17.0, boltMaxDamage = 21.0, arrowArmorPenetration = 0.40, boltArmorPenetration = 0.46 },
                netch      = { display = 'Netch',      arrowMaxDamage = 10.0, boltMaxDamage = 12.0, arrowArmorPenetration = 0.08, boltArmorPenetration = 0.14 },
            },
        },

        -- v0.96z40 ballistic balance pass. OpenMW 0.51 exposes the global
        -- marksman projectile speed GMSTs but not per-projectile physical velocity
        -- or gravity to Lua. Raising speed therefore gives arrows/bolts a flatter,
        -- more Requiem-like trajectory without replacing native collision.
        rangedBallistics = {
            enabled = true,
            -- Vanilla Morrowind: 400 / 3000. v0.96z40 deliberately keeps only a
            -- moderate 1.5x top-speed increase so long-range shots still show
            -- visible drop. Thrown weapons are untouched.
            projectileMinSpeed = 600.0,
            projectileMaxSpeed = 4500.0,
        },

        -- v0.96z29 Requiem-style ranged calibration.
        -- Launcher damage is intentionally independent from the melee material
        -- multiplier: Light/Heavy construction is a first-class damage axis.
        -- Ammo remains a separate contribution in combat.lua and retains its
        -- strong Armor Penetration identity.
        rangedDamage = {
            launcherMaxByClass = {
                bow = {
                    light = {
                        basic = 20.0, wood = 20.0, netch = 20.0, chitin = 20.0,
                        iron = 23.0, bonemold = 24.0, silver = 25.0,
                        steel = 25.0, nordic = 28.0, dwemer = 30.0,
                        orcish = 31.0, glass = 33.0, adamantium = 35.0,
                        ebony = 37.0, stalhrim = 40.0, daedric = 43.0,
                    },
                    heavy = {
                        basic = 38.0, wood = 38.0, netch = 38.0, chitin = 38.0,
                        iron = 40.0, bonemold = 45.0, silver = 46.0,
                        steel = 48.0, nordic = 50.0, dwemer = 60.0,
                        orcish = 65.0, glass = 66.0, adamantium = 70.0,
                        ebony = 75.0, stalhrim = 85.0, daedric = 100.0,
                    },
                },
                crossbow = {
                    light = {
                        basic = 25.0, wood = 25.0, netch = 25.0, chitin = 26.0,
                        iron = 29.0, bonemold = 30.0, silver = 31.0,
                        steel = 31.0, nordic = 35.0, dwemer = 38.0,
                        orcish = 39.0, glass = 41.0, adamantium = 44.0,
                        ebony = 46.0, stalhrim = 50.0, daedric = 54.0,
                    },
                    heavy = {
                        basic = 48.0, wood = 48.0, netch = 48.0, chitin = 50.0,
                        iron = 52.0, bonemold = 56.0, silver = 58.0,
                        steel = 60.0, nordic = 63.0, dwemer = 72.0,
                        orcish = 78.0, glass = 82.0, adamantium = 84.0,
                        ebony = 90.0, stalhrim = 102.0, daedric = 120.0,
                    },
                },
            },
            fallbackLauncherMax = {
                bow = { light = 25.0, heavy = 48.0 },
                crossbow = { light = 31.0, heavy = 60.0 },
            },
        },

        rangedHandling = {
            enabled = true,
            debugLogging = true,
            -- Standing Equip Bow: play the 14-frame native equip window over 27/30 s.
            bowEquipSpeedMultiplier = 14 / 27,
            -- Sanguine: passive draw-only bonus, TEST / NOT FINAL.
            sanguineBow = {recordId='shortbow of sanguine sureflight',templateId='steel longbow',
                enchantmentId='requiem_sanguine_sureflight_en',drawSpeedPercent=25,testGrantCount=1},
            -- Playback modifiers affect bow draw/release and crossbow firing/reload
            -- animation sections. Native type differences remain underneath.
            animationSpeedMultiplier = {
                bow = { light = 1.10, heavy = 0.80 },
                crossbow = { light = 1.00, heavy = 0.75 },
            },

            -- Applied before the Ranged Combat Training Marksman efficiency
            -- multiplier. Heavy construction therefore remains more exhausting
            -- even for a trained master, while mastery still matters strongly.
            fatigueMultiplier = {
                bow = { light = 0.80, heavy = 1.25 },
                crossbow = { light = 0.90, heavy = 1.35 },
                thrown = { default = 1.00 },
            },
        },

        -- Requiem owns player weapon contact at the actual animation Hit key.
        -- Native melee accuracy is suppressed only for this contact-owned route.
        meleeContact = {
            enabled = true,
            npc = { enabled=true, contactGeometry='surfaceGap', contactHeightFractions={0.2,0.5,0.8} },
            reachSafetyMultiplier = 1.0,
            frontArcDegrees = 80.0,
            recentHitLimit = 256,
            nativeMissPenalty = 100000.0,
            preparationTimeoutSeconds = 2.0, -- Retry the SAME payment receipt; never commit before acknowledgement.
            effectUpdateFrames = 2,
            debugLogging = true,
            diagnostics = {
                enabled = true,
                historySeconds = 8.0,
                historyLimit = 8,
                candidateLimit = 4,
                probeDistance = 1024.0,
                probeRejectedSurfaces = true,
                markCooldownSeconds = 0.35,
                followupSeconds = 1.0,
            },
        },

        -- Approved 2026-10-18 subtype handling. Ratings use straight sword=1;
        -- native NPC Speed and player phase durations are calibrated from the
        -- existing coarse animation-family anchors, not copied from ratings.
        -- 2026-10-18 experiment: Reach started at half the approved baseline;
        -- all 11 one-handed profiles subsequently gain +0.10 Reach.
        -- Speed ratings and family timing remain unchanged.
        meleeHandling = {
            enabled = true,
            nativeBaseSpeedByTempo = {
                shortBlade1H=2.50, longBlade1H=1.35, blunt1H=1.30,
                longBlade2H=1.25, axe1H=1.25, axe2H=1.00,
                warhammer2H=1.00, staff2H=1.75, spear2H=1.00,
            },
            profiles = {
                dagger1H        = {speedRating=1.30, reach=0.50, tempoProfile='shortBlade1H'},
                tanto1H         = {speedRating=1.25, reach=0.50, tempoProfile='shortBlade1H'},
                shortsword1H    = {speedRating=1.15, reach=0.55, tempoProfile='shortBlade1H'},
                wakizashi1H     = {speedRating=1.20, reach=0.55, tempoProfile='shortBlade1H'},
                straightSword1H = {speedRating=1.00, reach=0.60, tempoProfile='longBlade1H'},
                broadsword1H    = {speedRating=0.95, reach=0.60, tempoProfile='longBlade1H'},
                sabre1H         = {speedRating=1.05, reach=0.60, tempoProfile='longBlade1H'},
                katana1H        = {speedRating=1.10, reach=0.60, tempoProfile='longBlade1H'},
                club1H          = {speedRating=0.90, reach=0.60, tempoProfile='blunt1H'},
                mace1H          = {speedRating=0.80, reach=0.60, tempoProfile='blunt1H'},
                axe1H           = {speedRating=0.90, reach=0.60, tempoProfile='axe1H'},
                claymore2H      = {speedRating=0.75, reach=0.75, tempoProfile='longBlade2H'},
                daiKatana2H     = {speedRating=0.80, reach=0.75, tempoProfile='longBlade2H'},
                axe2H           = {speedRating=0.70, reach=0.75, tempoProfile='axe2H'},
                warhammer2H     = {speedRating=0.60, reach=0.75, tempoProfile='warhammer2H'},
                staff2H         = {speedRating=0.85, reach=0.90, tempoProfile='staff2H'},
                spear2H         = {speedRating=0.85, reach=0.90, tempoProfile='spear2H'},
                halberd2H       = {speedRating=0.80, reach=0.90, tempoProfile='spear2H'},
                longSpear2H     = {speedRating=0.80, reach=1.00, tempoProfile='spear2H'},
            },
        },

        -- v0.55c calibrated Skyrim-like attack timing.
        --
        -- v0.55d PHASED ATTACK TIMING
        --
        -- speedRating supplies the family calibration for meleeHandling's
        -- Skyrim-style subtype ratings. Real timing remains explicit seconds;
        -- managed subtypes scale all phases from these unchanged family bases.
        --
        -- v0.82 gives each melee profile its own BASE Power wind-up.
        -- v0.83 adds a minimum NORMAL wind-up per melee profile. A quick click
        -- cannot release before this minimum; the animation keeps charging until
        -- the minimum is reached, then releases as a NORMAL attack.
        -- v0.82a's short decisive STRIKE and existing recovery values are retained.
        -- v0.81a's unified Attack Speed rule remains: both Normal/Power WINDUP,
        -- STRIKE and RECOVERY
        -- are divided by the same explicit weapon Attack Speed multiplier, so the
        -- full "max attack" pose, gameplay Power threshold and automatic release
        -- can never drift apart.
        --
        -- Strike = release (max attack -> hit).
        -- Recovery = follow animation after the hit.
        -- The sums preserve the v0.55c post-release totals, but redistribute time
        -- toward a fast decisive strike and a slower/heavier recovery.
        -- Forward travel of an upright one-handed opening cut (world units).
        -- Rebuild the ground cut KFs after changing the distance.
        forwardPowerLungeDistance = 28.0, -- world units over the one-handed strike
        standingAttackStepDistance = 16.0,
        standingAttackStepSettleSeconds = 0.10, -- limit correction after the foot plants
        attackTempo = {
            enabled = true,
            debugLogging = true,
            -- Player input remains in AttackTempo; native NPC phases are
            -- normalized by the existing actor animation adapter.
            npc = {
                enabled = true,
                -- Native AI chooses the windup fraction; one affordable mode
                -- then owns Strike, Follow, physical damage and Fatigue.
                phaseFields = { windup='powerWindupSeconds', strike='normalStrikeSeconds', recovery='normalRecoverySeconds' },
                powerPhaseFields = { strike='powerStrikeSeconds', recovery='powerRecoverySeconds' },
                -- Advance past max-attack's exact boundary while awaiting the
                -- queued Windup-ended event; otherwise C++ requests release again.
                releaseStartFraction = 0.001,
                phaseMultipliers = { windup=1.0, strike=1.0, recovery=1.0 },
            },

            -- v0.84k: POWER follow/recovery animation is allowed to finish at
            -- native playback speed. The profile recoverySeconds values below
            -- remain the mechanical cooldown / vulnerability window.
            powerRecoveryUsesNativeVisualPlayback = true,
            powerRecoveryNativeVisualPlaybackSpeed = 1.00,

            profiles = {
                -- powerWindupSeconds is the BASE time required to reach the full
                -- Power pose before explicit Attack Speed. Keep this subtype/profile
                -- driven rather than deriving it from individual item weight.
                -- v0.82a: STRIKE is deliberately short and decisive. The risk of
                -- a heavy Power Attack lives in WINDUP + RECOVERY, not in a slow
                -- weapon path through the target. Recovery values are unchanged.
                handToHand   = { speedRating = 1.15, normalWindupSeconds = 0.10, powerWindupSeconds = 0.30, normalStrikeSeconds = 0.12, normalRecoverySeconds = 0.42, powerStrikeSeconds = 0.15, powerRecoverySeconds = 0.67 },
                shortBlade1H = { speedRating = 1.30, normalWindupSeconds = 0.08, powerWindupSeconds = 0.25, normalStrikeSeconds = 0.12, normalRecoverySeconds = 0.47, powerStrikeSeconds = 0.14, powerRecoverySeconds = 0.75 },
                longBlade1H  = { speedRating = 1.00, normalWindupSeconds = 0.12, powerWindupSeconds = 0.30, normalStrikeSeconds = 0.15, normalRecoverySeconds = 0.55, powerStrikeSeconds = 0.18, powerRecoverySeconds = 0.90 },
                axe1H        = { speedRating = 0.90, normalWindupSeconds = 0.15, powerWindupSeconds = 0.35, normalStrikeSeconds = 0.17, normalRecoverySeconds = 0.63, powerStrikeSeconds = 0.20, powerRecoverySeconds = 0.97 },
                blunt1H      = { speedRating = 0.80, normalWindupSeconds = 0.17, powerWindupSeconds = 0.40, normalStrikeSeconds = 0.19, normalRecoverySeconds = 0.70, powerStrikeSeconds = 0.22, powerRecoverySeconds = 1.05 },
                longBlade2H  = { speedRating = 0.75, normalWindupSeconds = 0.20, powerWindupSeconds = 0.45, normalStrikeSeconds = 0.20, normalRecoverySeconds = 0.70, powerStrikeSeconds = 0.23, powerRecoverySeconds = 0.95 },
                axe2H        = { speedRating = 0.70, normalWindupSeconds = 0.23, powerWindupSeconds = 0.50, normalStrikeSeconds = 0.22, normalRecoverySeconds = 0.78, powerStrikeSeconds = 0.25, powerRecoverySeconds = 1.03 },
                warhammer2H  = { speedRating = 0.60, normalWindupSeconds = 0.26, powerWindupSeconds = 0.55, normalStrikeSeconds = 0.24, normalRecoverySeconds = 0.85, powerStrikeSeconds = 0.28, powerRecoverySeconds = 1.10 },
                staff2H      = { speedRating = 0.85, normalWindupSeconds = 0.18, powerWindupSeconds = 0.45, normalStrikeSeconds = 0.18, normalRecoverySeconds = 0.62, powerStrikeSeconds = 0.21, powerRecoverySeconds = 0.97 },
                spear2H      = { speedRating = 0.85, normalWindupSeconds = 0.18, powerWindupSeconds = 0.45, normalStrikeSeconds = 0.18, normalRecoverySeconds = 0.62, powerStrikeSeconds = 0.21, powerRecoverySeconds = 0.97 },
            },
        },

        -- v0.84m Power Attack commitment + sprint-eligibility Charge gate + independent movement/attack Recovery.
        -- Standing POWER: position locked through Strike + Recovery.
        -- Moving POWER: initial direction is committed and WALK locomotion stays
        -- active through Strike. At the exact start of Recovery, movement becomes
        -- zero. There is no delayed timer inside Recovery and no Run-step.
        -- Sprint + Charge perk: forward sprint direction is committed through
        -- Strike + Recovery, but sprint speed is preserved and there is no final stop.
        -- Sprint without Charge cannot become POWER; it resolves as NORMAL at
        -- the profile's minimum Normal wind-up.
        powerAttackMovement = {
            enabled = true,
            playerOnly = true,
            forceWalkDuringChargedHold = true,
            forceWalkThroughRecovery = true,
            movementInputThreshold = 0.05,
            -- TEST: ground burst on ordinary-run Power release only. Existing
            -- Recovery boundary stop and visual/mechanical recovery stay intact.
            runningPowerBurst = {
                enabled = true,
                durationSeconds = 0.18,
                speedMultiplier = 1.85, -- relative to ordinary run
            },
            -- v0.84j: stop ordinary moving Power attacks exactly when OpenMW
            -- enters the Recovery animation section. This avoids a second, delayed
            -- locomotion blend inside Recovery.
            stopMovingPowerAtRecoveryStart = true,
            -- Moving Power stops through the native visual follow only. Once that
            -- animation finishes, locomotion/yaw are free even though the longer
            -- mechanical recovery still blocks a new attack.
            releaseMovingPowerAfterVisualRecovery = true,
            movingPowerFallbackVisualRecoverySeconds = 0.40,
            -- Keep Power attack rate tied to the original Requiem recovery.
            lockPowerInputThroughMechanicalRecovery = true,
            -- Legacy/fallback only if visual recovery duration cannot be resolved.
            finalStopSeconds = 0.08,
            lockYawDuringMovingCommitment = true,
            sprintPowerRequiresCharge = true,
            chargeKeepsSprint = true,
            chargeForcesForward = true,

            -- v0.87b: Charge never brakes. During STRIKE, remember one actor that
            -- genuinely enters a conservative native-reach/front-arc envelope.
            -- Give OpenMW a short grace window to produce its native Hit; only if
            -- it does not, replay exactly one synthetic contact through the normal
            -- Requiem Combat.onHit pipeline. This fixes sprint tunnelling without
            -- changing locomotion or extending weapon reach.
            chargeContactAssist = {
                enabled = true,
                reachSafetyMultiplier = 0.95,
                frontArcDegrees = 80.0,
                eyeHeight = 45.0,
                nativeHitGraceSeconds = 0.08,
                debugLogging = true,
            },

            debugLogging = true,
        },

        attackModes = {
            -- v0.49 Skyrim-style melee input semantics. Morrowind's continuous
            -- charge remains only an internal engine timing signal; gameplay
            -- resolves it into exactly two states: NORMAL or POWER.
            enabled = true,

            -- Fallback BASE full-windup/Power time for any future profile that
            -- does not define attackTempo.profiles.*.powerWindupSeconds.
            -- v0.82 supported melee profiles all define their own base wind-up.
            powerHoldSeconds = 0.35,

            -- v0.81: the Power threshold is also the maximum melee hold time.
            -- Reaching it automatically releases the attack; holding the bound
            -- Use action after that is latched out until the player releases it.
            autoReleaseAtPowerThreshold = true,
            nativeFullChargeSeconds = 0.80,

            -- Damage no longer interpolates with charge.
            normalDamageMultiplier = 1.00,
            powerDamageMultiplier = 1.50,

            -- After damage is reconstructed, attack.strength is snapped to one
            -- of these values so Armor Penetration/Impact see only two discrete
            -- attack states rather than a continuum.
            normalSyntheticStrength = 0.50,
            powerSyntheticStrength = 1.00,
        },

        attackStamina = {
            -- v0.49 fully owns MELEE attack Fatigue. OpenMW's native continuous
            -- attack cost is refunded at release, then one discrete Requiem
            -- Normal/Power cost is paid. Ranged draw behavior stays on the v0.48
            -- additive path because bows are not Skyrim power attacks.
            enabled = true,
            debugLogging = true,
            refundNativeMeleeCost = true,

            -- v0.96z75a: raw weapon skill does not change attack Fatigue by itself.
            -- One-/Two-Handed Mastery explicitly unlock skill-scaled NORMAL-attack
            -- efficiency; Power Attacks remain on their own perk/effect path.
            normalBaseCost = 3.50,
            normalWeaponWeightCost = 0.02,
            normalSkillCostMultiplier = { { 0, 1.00 }, { 100, 1.00 } },
            normalSkillCostMultiplierMin = 1.00,

            -- Power Attack: expensive with heavy weapons. Raw weapon skill no longer
            -- changes this cost; any mastery/efficiency bonus is an explicit
            -- Requiem perk/effect layered over the base + weight cost.
            powerBaseCost = 7.00,
            powerWeaponWeightCost = 0.35,
            powerSkillCostMultiplier = { { 0, 1.00 }, { 100, 1.00 } },
            powerSkillCostMultiplierMin = 1.00,

            -- Ranged attacks keep the previous v0.48a additive draw-cost model.
            rangedExtraBaseCost = 2.0,
            rangedWeaponWeightCostAtFullDraw = 0.35,
            rangedFullDrawSeconds = 0.80,
            -- Continuous cost while a bow is held at full draw. Crossbows do
            -- not use this because their mechanism holds the loaded string.
            -- Light/Heavy handling and Ranged Combat Training multiply this.
            rangedBowHoldFatiguePerSecond = 4.0,
            rangedSkillCostMultiplier = { { 0, 1.00 }, { 100, 1.00 } },
            rangedSkillCostMultiplierMin = 1.00,
            fixedDrawWeaponTypes = {
                crossbow = true,
                thrown = true,
            },

            -- Skyrim Requiem exhaustion: severely exhausted physical attackers
            -- lose their ability to stagger/knock down opponents.
            impactMinimumFatigueRatio = 0.10,
        },

        guard = {
            -- Requiem owns Guard mechanics, animation clips and presentation.
            debugLogging = true,

            -- Baked clip timings; rebuild tools/build_guard_animation.py after
            -- editing these. Raise times preserve the existing READY/Perfect gate.
            animation = {
                shieldRaiseSeconds = 0.20,
                oneHandRaiseSeconds = 0.18,
                unarmedRaiseSeconds = 0.18,
                twoHandRaiseSeconds = 0.20,
                lowerSeconds = 0.24,
                blendSeconds = 0.08,
                shieldHitSeconds = 0.20,
                shieldBashSeconds = 0.68,
                shieldBashWindupSeconds = 0.12,
                shieldBashHitSeconds = 0.28,
                shieldBashRecoverySeconds = 0.37,
                motionGraceSeconds = 0.25,
            },

            -- v0.47 NPC Guard AI. This is only the decision layer: NPCs use
            -- exactly the same Guard state machine, absorption, Fatigue,
            -- Perfect, Guard Break, durability and ranged rules as the player.
            -- There is deliberately no random block/parry roll here.
            npcAi = {
                enabled = true,

                -- Threat senders refresh melee wind-up information at this
                -- cadence. Ranged draw/aim refreshes shield threats; projectile
                -- release is the timing cue for weapon Perfect attempts.
                threatRefreshSeconds = 0.15,
                threatMemorySeconds = 0.70,
                meleeThreatReachMultiplier = 1.35,

                -- Deterministic reaction delay. Raw Block skill no longer interpolates
                -- between these endpoints; v0.63e uses the Block-0 baseline
                -- unless an explicit Requiem effect changes Guard behavior.
                reactionSecondsAtBlock0 = 0.42,
                reactionSecondsAtBlock100 = 0.04,
                reactionFatiguePenaltyAtZero = 0.10,

                -- NPCs still use the same RAISING -> READY text-key state machine as the
                -- player. Raw Block skill no longer accelerates the physical
                -- raise animation; explicit Requiem effects may do so later.
                raiseAnimationSpeedMultiplierAtBlock0 = 1.00,
                raiseAnimationSpeedMultiplierAtBlock100 = 1.60,

                -- Once raised, melee/shield Guard stays up briefly after the
                -- last threat so an attack release can still land on Guard.
                holdAfterThreatSeconds = 0.75,

                -- Weapon Guard is useless against projectiles outside Perfect,
                -- so after READY it remains raised only through its Perfect
                -- window plus this small grace period.
                rangedWeaponPerfectGraceSeconds = 0.05,

                -- Avoid pointless raise/break loops when nearly exhausted.
                minimumFatigueRatioToRaise = 0.08,
                voluntaryLowerCooldownSeconds = 0.15,

                -- Threat senders broadcast only to nearby NPCs in this broad
                -- facing gate. Each receiver then verifies that it currently
                -- has a Combat target matching the attacker, so unrelated NPCs
                -- ignore the event even in heavily modded AI setups.
                outgoingThreatArcDegrees = 120.0,

                -- Diagnostics are intentionally state/event based rather than
                -- printed every frame.
                debugLogging = true,
            },

            -- Attack direction required for Guard eligibility.
            frontArcDegrees = {
                shield = 160.0,
                weapon = 140.0,
                handtohand = 120.0,
            },

            -- v0.63e: raw Block skill no longer changes Guard absorption. Future
            -- improvements come from explicit Requiem Guard perk/effect hooks.
            absorption = {
                shield = { base = 0.35, fromBlockSkill = 0.00, cap = 0.90 },
                weapon = { base = 0.15, fromBlockSkill = 0.00, cap = 0.80 },
                -- Hands fully stop eligible humanoid unarmed hits while the
                -- contact cost is payable; weapons/projectiles never qualify.
                handtohand = { base = 1.00, fromBlockSkill = 0.00, cap = 1.00 },
            },

            -- Weapon/shield Fatigue scaling; payable hand-to-hand Guard keeps
            -- full absorption. Insufficient contact Fatigue still breaks Guard.
            fatigueAbsorptionFloor = 0.60,
            conditionAbsorptionFloor = 0.70,

            -- Tool weight has a deliberately mild effect on stability.
            referenceWeight = { shield = 10.0, weapon = 12.0, handtohand = 1.0 },
            absorptionWeightExponent = 0.15,
            absorptionWeightFactorMin = 0.85,
            absorptionWeightFactorMax = 1.15,

            -- Guard stance drain. Raw Block skill gives no reduction since v0.63e.
            holdFatiguePerSecond = { shield = 4.0, weapon = 3.0, handtohand = 2.0 },
            holdFatigueSkillReductionAt100 = 0.00,
            -- Make the values above a NET Guard cost: while natural Fatigue
            -- restoration is active, Guard also removes the amount that would
            -- otherwise regenerate during the same frame.
            holdFatigueNetOfNaturalRegen = true,
            holdDebugIntervalSeconds = 1.0,

            -- Contact cost = base + absorbed RAW * coefficient. Raw Block skill gives
            -- no reduction; explicit effects may modify the total cost.
            baseContactFatigueCost = { shield = 4.0, weapon = 4.0, handtohand = 4.0 },
            contactFatiguePerAbsorbedRaw = 0.30,
            contactFatigueSkillReductionAt100 = 0.00,

            -- If the defender cannot pay the intended contact cost, absorption
            -- collapses continuously toward this fraction and Guard breaks.
            overloadAbsorptionFloor = 0.35,
            guardBreakRecoverySeconds = 0.75,

            -- Perfect Parry is timing-only (no RNG), opened when the raise
            -- animation reaches READY. Empty Fatigue shortens the window.
            perfectWindowBaseSeconds = 0.10,
            perfectWindowFromBlockSeconds = 0.00,
            perfectWindowFatigueFloor = 0.65,
            perfectWindowToolFactor = { shield = 1.10, weapon = 1.00, handtohand = 1.00 },
            perfectWindowCapSeconds = 0.25,
            -- Base timed Guard before Masterful Parry. The perk upgrades these
            -- values to the stronger masterful values in perks.block.masterfulParry.
            perfectBaseAbsorption = 0.75,
            perfectBaseFatigueCostMultiplier = 0.75,
            perfectBaseAttackerFatiguePerIncomingRaw = 0.15,

            -- Melee recoil to the attacker. Ranged has no attacker recoil.
            normalAttackerFatiguePerAbsorbedRaw = 0.10,
            perfectAttackerFatiguePerIncomingRaw = 0.25, -- legacy fallback; masterful value lives in perks.block

            -- Durability is based on the physical load caught by the Guard
            -- tool, before Armor/AP. Perfect technique halves item wear.
            baseConditionLoss = 1.0,
            conditionLossPerAbsorbedRaw = 0.08,
            perfectConditionLossMultiplier = 0.50,

            -- Player Block XP scales with the share of actual threat absorbed.
            blockXpBaseScale = 0.25,
            blockXpFatigueThreatWeight = 0.50,
            blockXpThreatMultiplier = 4.0,
            blockXpScaleMin = 0.25,
            blockXpScaleMax = 2.0,
            perfectBlockXpMultiplier = 1.25,

            -- Own defensive shield recoil. Contact sparks are deferred.
            visualFeedback = {
                enabled = true,
                shieldHitAnimation = 'requiemguardshieldhit',
                shieldHitAnimationSpeed = {
                    block = 1.0,
                    perfect = 1.2,
                    guardBreak = 0.85,
                },
            },

            -- Kenney Impact Sounds (CC0), shipped under our own sound path.
            -- Source/license: THIRD_PARTY_LICENSES/KenneyImpactSounds*.
            audioFeedback = {
                enabled = true,
                heavyToolWeight = 15.0,
                block = {
                    light = { file = 'Sound/Requiem/Guard/impactMetal_light_000.ogg', volume = 0.8, pitch = 1.0 },
                    heavy = { file = 'Sound/Requiem/Guard/impactMetal_heavy_000.ogg', volume = 0.8, pitch = 1.0 },
                    handtohand = { file = 'Sound/Requiem/Guard/impactPunch_medium_000.ogg', volume = 0.9, pitch = 1.0 },
                },
                perfect = {
                    light = { file = 'Sound/Requiem/Guard/impactPlate_light_002.ogg', volume = 0.85, pitch = 1.0 },
                    heavy = { file = 'Sound/Requiem/Guard/impactPlate_light_002.ogg', volume = 0.85, pitch = 0.85 },
                    handtohand = { file = 'Sound/Requiem/Guard/impactPunch_heavy_000.ogg', volume = 0.9, pitch = 1.0 },
                },
                -- Guard Break is intentionally silent. The exhausted Guard lowering,
                -- zero Fatigue and recovery state already provide the failure feedback;
                -- a separate heavy-metal cue sounded artificial in playtesting.
                guardBreak = false,
            },
        },

        impact = {
            -- Deterministic physical control: compare effective force with a threshold.
            -- Ordinary weapon hits can stagger; knockdown requires an explicit source.
            staggerThreshold = 1.0,
            knockdownThreshold = 2.0,
            specialKnockdownForceMultiplier = 2.0,
            -- Block repeat physical control only during the native reaction.
            -- Shock retains its separate destructionPerks.shock cooldown.
            controlImmunitySeconds = 0.0,
            nativeReactionStartGraceSeconds = 0.75,
            artifactWeapons = {
                volendrung={recordId='dwarven_hammer_volendrung',descriptionKey='VolendrungImpactDescription',
                    staggerForceMultiplier=1.5,knockdownForceMultiplier=1.5},
            },

            -- Weapon family is the primary stagger identity. Values are relative
            -- ratings rather than hidden damage multipliers, so a dagger can hit
            -- hard without behaving like a warhammer. Unknown/modded melee uses
            -- the neutral 1.00 fallback; profiles are keyed by Requiem subtype.
            staggerWeaponRatings = {
                shortblade_1h = 0.55,
                sword_1h = 0.80,
                waraxe_1h = 0.95,
                mace_1h = 1.05,
                greatsword_2h = 1.10,
                battleaxe_2h = 1.25,
                warhammer_2h = 1.40,
                spear_2h = 1.00,
                staff_2h = 0.95,
                unarmed = 0.50,
                creature = 1.00,
                bow = 0.45,
                crossbow = 0.85,
                thrown = 0.75,
                unknown = 1.00,
            },

            -- Requiem attack-data analogue: Power Attacks carry substantially
            -- more stagger than Normal Attacks. Ranged attacks use x1.00 and get
            -- their identity from the launcher rating above.
            staggerNormalAttackMultiplier = 0.65,
            staggerPowerAttackMultiplier = 1.35,

            -- Actual post-armor health impact still matters, but only as a bounded
            -- modifier. 10% max-health damage = x1.00; <=5% = x0.50; >=15% = x1.50.
            -- This prevents huge damage alone from redefining weapon identity.
            staggerReferenceImpactPercent = 10.0,
            staggerImpactMultiplierMin = 0.50,
            staggerImpactMultiplierMax = 1.50,
            -- Thrown control scales with absolute post-armor physical damage,
            -- independently of the target's maximum Health. Chip hits gain no floor.
            thrownReferenceImpactDamage = 40.0,
            thrownImpactMultiplierMin = 0.0,
            thrownImpactMultiplierMax = 1.50,

            -- Low victim Fatigue makes physical disruption easier.
            -- Full Fatigue = x1.00 vulnerability, empty Fatigue = x1.50.
            fatigueVulnerabilityAtZero = 1.50,

            -- Body size is a Morrowind/OpenMW substitute for Requiem's race/
            -- creature-specific stagger resistances. Normal humanoid = x1.00;
            -- large creatures progressively resist ordinary stagger.
            referenceBodyBoundsVolume = 55454.0,
            minimumBodySizeFactor = 0.45,
            maximumBodySizeFactor = 6.00,
            staggerTargetSizeExponent = 0.30,
            staggerTargetSizeMultiplierMin = 0.55,
            staggerTargetSizeMultiplierMax = 1.25,

            -- v0.87 Impact Resistance. This is deliberately NOT Armor Rating: it
            -- represents physical stability/poise from body coverage, RAW armor
            -- mass, armor training and special perks. Armor Rating still reduces
            -- health damage separately, which also indirectly lowers stagger.
            impactResistance = {
                maximum = 0.75,
                armoredBodySlots = 8,

                -- Full-body class contribution before mass/training. A full heavy
                -- set starts much steadier than light armor even at equal AR.
                fullSetCoverageResistance = {
                    lightarmor = 0.10,
                    mediumarmor = 0.20,
                    heavyarmor = 0.30,
                },

                -- RAW armor mass contribution. Heavy pieces count fully, medium
                -- partly and light only slightly. Skill/perk weight reductions do
                -- not reduce this physical stability benefit.
                classMassWeights = {
                    lightarmor = 0.25,
                    mediumarmor = 0.65,
                    heavyarmor = 1.00,
                },
                referenceWeightedArmorMass = 100.0,
                maximumMassResistance = 0.20,

                -- Training contribution scales with both equipped coverage and
                -- the appropriate skill. Player uses Requiem Evasion for Light
                -- and Requiem Armor for Medium/Heavy; NPCs use native skills.
                maximumTrainingResistance = 0.20,
                classTrainingWeights = {
                    lightarmor = 0.33,
                    mediumarmor = 0.67,
                    heavyarmor = 1.00,
                },

                -- Juggernaut already grants classic 90% ordinary-stagger
                -- resistance. For special knockdown it adds a separate 20
                -- percentage points instead of complete immunity.
                juggernautSpecialKnockdownResistanceBonus = 0.20,

                -- Explicit knockdown force is reduced by stability and relative size.
                -- Failure falls through to the ordinary stagger threshold.
                specialKnockdownResistanceScale = 1.00,
                specialKnockdownResistanceCap = 0.90,
                specialKnockdownSizeExponent = 0.50,
                specialKnockdownSizeMultiplierMin = 0.55,
                specialKnockdownSizeMultiplierMax = 1.10,
            },

            -- Explicit melee knockdowns cannot topple a target whose BODY volume
            -- exceeds this attacker-relative limit. Ordinary stagger still needs force.
            specialKnockdownMaxTargetBodySizeRatio = 2.50,

            -- OpenMW 0.51 does not expose CreatureStats hit-recovery/knockdown
            -- setters to Lua. Requiem therefore disables ONLY the stock AGI
            -- knockdown roll through iKnockDownOddsBase=100 in Requiem.omwaddon,
            -- skips unwanted stock hit-recovery animations before root motion,
            -- and uses a temporary reversible Fatigue-underflow for real custom
            -- knockdowns. This keeps damage/death/AI handling in Actor._onHit.
            replaceNativePhysicalHitResponse = true,
            customStaggerAnimationSpeed = 1.0,
            pendingAnimationWindowSeconds = 0.75,
            knockdownDurationSeconds = 1.50,

            -- Temporary Fatigue underflow reserve used only because OpenMW 0.51
            -- exposes no direct knockdown setter. The floor is placed at least
            -- one maximum-Fatigue pool below zero (and never shallower than
            -- 25 points), so normal regeneration cannot cancel a 1.5 s knockdown.
            -- The exact injected amount is restored afterward; real Fatigue
            -- damage/regeneration that happens while down is therefore preserved.
            knockdownFatigueReserveMaxMultiplier = 1.00,
            knockdownFatigueReserveMinimum = 25.0,

            nativeKnockdownOddsBaseOverride = 100,
        },
    },

    -- v0.96z50 Security overhaul vertical slice.
    -- Numeric lock levels stay in world records for compatibility, but gameplay
    -- classifies them into five named tiers. Lockpicking is deterministic:
    -- perk = knowledge gate, tool quality = equipment gate, Security = wear.
    security = {
        overhaul = {
            enabled = true,
            debugLogging = true,

            -- Legacy deterministic wear is retained for probe inspection and other
            -- non-minigame Security interactions. Lockpick minigame durability is
            -- now physical pressure damage and is NOT reduced by Security skill.
            wearReductionPerSkillPoint = 0.005,
            minimumWearMultiplier = 0.50,

            -- lockLevel intervals are intentionally contiguous and preserve ordinary
            -- Morrowind/Tamriel content records without editing them. Values above
            -- 100 saturate at Master; numeric Lock Level never means "key only".
            lockTiers = {
                { tier = 1, minLevel = 1,  maxLevel = 20,  baseWear = 2.0,  requiredPerkTier = 1, nameKey = 'SecurityTierNovice' },
                { tier = 2, minLevel = 21, maxLevel = 40,  baseWear = 3.0,  requiredPerkTier = 1, nameKey = 'SecurityTierApprentice' },
                { tier = 3, minLevel = 41, maxLevel = 60,  baseWear = 5.0,  requiredPerkTier = 2, nameKey = 'SecurityTierAdept' },
                { tier = 4, minLevel = 61, maxLevel = 80,  baseWear = 7.0,  requiredPerkTier = 2, nameKey = 'SecurityTierExpert' },
                { tier = 5, minLevel = 81, maxLevel = 100, baseWear = 10.0, requiredPerkTier = 3, nameKey = 'SecurityTierMaster' },
            },

            -- Native Morrowind qualities are the canonical access thresholds.
            -- A better tool can work on an easier tier, never the reverse.
            lockpickQualityThresholds = { 1.00, 1.10, 1.30, 1.40, 1.50 },
            probeQualityThresholds = { 0.50, 0.75, 1.00, 1.25, 1.50 },

            -- Explicit key-only locks. Never infer this from Lock Level: unusual
            -- numeric values used by Morrowind or other mods remain pickable and
            -- simply saturate at Master tier. Content can opt into Key Only either
            -- by lockable record id or by its assigned key record id.
            --
            -- Bloodmoon: Antonius Nuncius' liquor closet is intentionally impossible
            -- to pick; its unique key is key_nuncius. key_nuncius2 belongs to his
            -- ordinary level-50 desk and is deliberately NOT listed.
            specialLocks = {
                keyOnlyRecordIds = {},
                keyOnlyKeyRecordIds = {
                    'key_nuncius',
                },
            },

            -- Trap complexity is derived deterministically from native trap spell cost.
            -- Trap detection mirrors lock access: the trap tier selects both the
            -- required Security perk tier from lockTiers and the minimum probe
            -- quality tier below. Security skill gates those perks (5/45/90)
            -- and still reduces inspection wear.
            trapSpellCostTierMax = { 5.0, 15.0, 30.0, 60.0 },
            -- Explicit developer-facing corrections for trap spells whose native
            -- spell cost does not reflect practical danger. Keys are lowercase spell
            -- record IDs; values are Requiem tiers 1..5.
            trapTierOverrides = {},

            -- Probe inspection belongs to Requiem. Inspection wear obeys the
            -- Security wear rule; successful detection delegates disarming to
            -- the ordinary 3D lockpick minigame. No separate probe minigame exists.
            probeInspectionBaseWear = 1.0,

            -- Skeleton Key is a unique high-quality bypass tool. Its native
            -- quality=5.0 greatly reduces pressure damage because minigame strain
            -- is divided by tool quality. Success itself causes no fixed wear.
            -- It still bypasses perk/tool gates like an artifact lockpick.
            skeletonKey = {
                recordIds = { 'skeleton_key' },
                wearPerLock = 1.0,
                bypassPerks = true,
                bypassToolTier = true,
                -- Quest/key-only locks are intentionally never bypassed.
            },

            -- OpenMW 0.51 hardcodes "sLockLevel: <number>" inside the native
            -- moving world tooltip and does not expose that widget to Lua. Requiem
            -- hides only the numeric row and reports the named tier through the
            -- engine-native bottom-screen message box when focus settles on a lock.
            -- Native OpenMW appends ': <numeric level>' after sLockLevel.
            -- z64 leaves only the static localized first word visible (Lock / Замок)
            -- and camouflages the engine-appended numeric suffix. No floating HUD
            -- or bottom-screen hover message is used.
            nativeLockTooltip = {
                enabled = true,
                hideNumericSuffix = true,
                hiddenNativeColorName = 'journal_topic',
                debugLogging = false,
            },

            -- v0.96z71i lock-minigame player-safe remote-collision visual pass. All values here are
            -- developer-facing balancing constants; player settings stay separate.
            minigame = {
                enabled = true,

                -- z74k: final knife/tension-wrench transform is frozen below.
                -- Live position tuner is disabled for normal testing.
                wrenchLiveTuning = false,
                -- No vanilla/Dwemer fallback: a missing custom visual must fail visibly
                -- in the log rather than spawning unrelated world art.
                visuals = {
                    plateModel = 'meshes/Requiem/security/lock_plate.osgb',
                    cylinderModel = 'meshes/Requiem/security/lock_cylinder_safe.osgb',
                    -- Match the target's actual model. Ruin or loot names also occur on plain wooden chests.
                    styles = {
                        dwemer = {
                            plateModel = 'meshes/Requiem/security/dwemer_plate.osgb',
                            cylinderModel = 'meshes/Requiem/security/dwemer_cylinder.osgb',
                            targetModels = {
                                'd/door_dwrv_double00.nif', 'd/door_dwrv_double01.nif',
                                'd/door_dwrv_inner00.nif', 'd/door_dwrv_main00.nif',
                                'd/door_dwrv_load00.nif', 'd/door_dwrv_loaddown00.nif',
                                'd/door_dwrv_loadup00.nif', 'd/door_dwe_00_exp.nif',
                                'o/contain_dwrv_chest00.nif', 'o/contain_dwrv_chest10.nif',
                                'o/contain_dwrv_closet00.nif', 'o/contain_dwrv_desk00.nif',
                                'o/contain_dwrv_drawers00.nif', 'o/contain_dwrv_table00.nif',
                                'o/contain_dwrv_barrel00.nif', 'o/contain_dwrv_barrel10.nif',
                                'f/furn_dwrv_cabinet00.nif', 'hf/d/hf_ex_rourken_door_01.nif',
                                'tr/d/tr_act_dwe_fuse_door.nif', 'tr/d/tr_in_dwrv_stove_door2.nif',
                                'oaab/o/dwrvcabinetstand.nif', 'oaab/o/dwrvcabinetstandthin.nif',
                                'oaab/o/dwrvcabinetstandwide.nif', 'oaab/o/dwrvcabinetwall.nif',
                                'oaab/o/dwrvcabinetwallwide.nif', 'oaab/o/dwrvdesk01.nif',
                                'oaab/d/dwrv_door_cell.nif', 'oaab/d/dwrvactfuseboxdoor.nif',
                                'oaab/d/dwrvstovedoor.nif',
                            },
                        },
                        daedric = {
                            plateModel = 'meshes/Requiem/security/daedric_plate.osgb',
                            cylinderModel = 'meshes/Requiem/security/daedric_cylinder.osgb',
                            targetModels = {
                                'd/in_dae_door_01.nif', 'd/ex_dae_door_load_oval.nif',
                                'oaab/d/dae_door_round.nif', 'oaab/o/mv_chest_01.nif',
                                'oaab/o/mv_urn_01.nif', 'oaab/o/rem_dae_coffer_01.nif',
                            },
                        },
                    },
                    -- z71l: selected picks are real Lockpick items, never Activator wrappers.
                    -- z71q: the separate wrench resolves the vanilla Wooden Knife record at
                    -- runtime. This is the same vanilla geometry used by reference mod 58747,
                    -- while allowing any installed mesh/texture replacer to remain authoritative.
                    -- z74e: retry the vanilla Morrowind Wooden Knife as the
                    -- tension-wrench visual. The global script resolves the model
                    -- from this record at runtime, so installed mesh/texture
                    -- replacers remain authoritative. It is hosted in a generated
                    -- Probe record, NOT an Activator, to avoid the old collision/
                    -- player-push regression.
                    wrenchRecordId = 'misc_com_wood_knife',

                    -- Safe custom DAE remains only as a fallback if the vanilla
                    -- record/model cannot be resolved.
                    wrenchFallbackModel = 'meshes/Requiem/security/tension_wrench.dae',
                },
                sceneDistance = 20.0,
                -- Third-person cameras sit far behind the actor.  Keep the camera mode
                -- unchanged, but place the minigame farther down the same view ray and
                -- scale every visual/offset proportionally so it remains the same size.
                thirdPersonSceneDistance = 45.0,
                pickPlaneDistance = 16.0,
                -- z73s: tighter visual orbit for a smaller keyhole/chamber model.
                -- This is presentation geometry only; it does not widen the gameplay
                -- sweet spot or otherwise change lock difficulty.
                pickRadius = 2.65,
                -- z71x: place the native pick in lock-local coordinates around the
                -- actual centre of the circular chamber. Skeleton Key has a much
                -- larger native mesh, so it gets its own plane distance/scale.
                pickOrbitLocalOffsetX = 0.0,
                pickOrbitLocalOffsetY = 0.0,
                pickOrbitLocalOffsetZ = 0.34,
                skeletonPickPlaneDistance = 16.0,
                sceneCaseDepthOffset = 0.70,
                sceneCaseScale = 1.0,
                sceneCylinderScale = 1.0,
                -- Vanilla Wooden Knife spans ~20.6 native model units along X. z71q's 0.19
                -- was too small; 0.34 gives a readable ~7-unit tool at the default camera.
                -- z74e native Wooden Knife test. Start from the last usable
                -- knife calibration from the old z71 branch, adapted to the current
                -- smaller keyway. The model spans ~20.6 native units along X.
                sceneWrenchScale = 0.72,
                wrenchLocalOffsetX = 1.60,
                -- z74f: the native knife root must sit in FRONT of the plate.
                -- Its working axis is then tilted inward through the keyway,
                -- instead of starting behind the face and lying flat on it.
                wrenchLocalOffsetY = 2.15,
                wrenchLocalOffsetZ = -0.82,
                wrenchVisualAngleOffsetDegrees = -22.0,
                wrenchVisualFaceDegrees = -105.0,
                wrenchInsertSeatDepth = -0.05,
                wrenchFaceInsertionDepth = 0.00,
                scenePickScale = 0.60,
                sceneSkeletonPickScale = 0.62,
                sceneSecretMasterPickScale = 0.74,
                -- z72c: hybrid seating keeps ordinary picks, Skeleton Key, and Secret
                -- Master's Lockpick closer to the chamber while still letting the face
                -- geometry occlude them.
                pickFaceInsertionDepth = 1.10,
                skeletonPickFaceInsertionDepth = 1.00,
                secretMasterPickFaceInsertionDepth = 0.70,
                -- Distances along each tool's own working axis after local orientation.
                pickSeatDepth = 0.24,
                skeletonPickSeatDepth = 0.22,
                secretMasterPickSeatDepth = 0.10,
                sceneOverlayAlpha = 0.0,

                -- z74l presentation: both tools are inserted tip-first along their
                -- own working axes, so the shaft/blade does not sweep sideways through
                -- the cylinder boundary. Distances are retraction distances from the
                -- already-approved final z74k poses.
                pickInsertSeconds = 0.34,
                pickInsertDistance = 2.60,
                wrenchInsertSeconds = 0.32,
                wrenchInsertDistance = 2.70,
                breakDropSeconds = 0.30,
                breakDropDistance = 3.25,
                breakDropSideDistance = 0.45,
                breakDropSpinDegrees = 75.0,
                replacementGapSeconds = 0.08,
                -- Allow Interface to settle before spawning visuals on the captured opening ray.
                sceneSettleSeconds = 0.08,

                -- Upper-body tool use in third person and standing preview only.
                playerLockpickAnimationEnabled = true,
                playerLockpickAnimationSpeed = 0.32,
                playerLockpickAnimationLoops = 100000,
                -- Compatibility verification window after equipping/switching a
                -- minigame lockpick. Covers delayed weapon-sheathing callbacks.
                playerPickEquipGuardSeconds = 0.55,
                -- Stance-based swap timing. First-person arm clips follow their own animation keys.
                playerLockpickSwapSheathSeconds = 0.30,
                playerLockpickSwapDrawSeconds = 0.22,
                -- z80zg: restore the pre-minigame hand through actual native stance
                -- transitions. First wait until the lockpick is fully sheathed, then
                -- restore the previous item, then (only if it was originally drawn)
                -- request its original stance until OpenMW confirms it.
                playerLockpickRestoreEquipSettleSeconds = 0.05,
                playerLockpickRestoreRetryIntervalSeconds = 0.15,
                playerLockpickRestoreTimeoutSeconds = 3.00,

                -- Hold the fully turned lock before the final presentation exit.
                successHoldSeconds = 0.45,
                -- z74ac exit polish: on success the cylinder stays at 90 degrees
                -- while both tools withdraw; on cancel the cylinder returns to 0
                -- first and only then do the tools withdraw. These are visual-only
                -- timings and do not alter lock/trap resolution or durability.
                successWithdrawSeconds = 0.24,
                cancelReturnSeconds = 0.18,
                cancelWithdrawSeconds = 0.24,
                turnSpeedDegreesPerSecond = 135.0,
                returnSpeedMultiplier = 1.25,
                -- Full-open sweet spot stays deliberately narrow. Security widens only
                -- that success band. z74x expands the OUTER partial-turn feedback band
                -- so near-misses more often produce a readable partial cylinder turn
                -- instead of feeling binary (no movement vs fully open). Values in
                -- partialSpotDegreesByTier are the extra range on EACH side of the
                -- full-open band.
                sweetSpotDegreesByTier = { 30.0, 22.0, 15.0, 9.0, 5.0 },
                partialSpotDegreesByTier = { 36.0, 30.0, 24.0, 18.0, 14.0 },
                securitySweetSpotBonusAt100 = 0.25,

                -- Successful lockpicking progression. Awarded only after the object is
                -- actually unlocked, then passed through Requiem's normal Major/Minor/
                -- specialization learning multiplier. No XP for failed/cancelled attempts.
                successXpByTier = { 1.0, 2.0, 3.5, 5.5, 8.0 },

                -- Lockpick pressure model: give the player a clear reaction window when the
                -- cylinder first blocks, then punish stubborn continued pressure hard.
                -- No durability is lost during the grace window. After it expires, damage is
                -- continuous. Values are raw condition/sec at quality 1.0; actual damage is
                -- divided by native tool quality. Security affects sweet-spot width only.
                --
                -- z74z: tighter reaction window after playtesting. Brief taps are still
                -- completely free, but holding a wrong end-stop starts costing durability
                -- sooner.
                strainGraceSeconds = 0.35,

                -- Trap-disarm can be offered from the same Probe input transition that just
                -- closed/changed Interface state. Ignore only that very early stale UI-exit;
                -- ordinary Esc/UI exit remains authoritative immediately afterwards.
                trapUiExitArmDelaySeconds = 0.20,
                strainDamagePerSecondByTier = { 9.0, 12.5, 16.0, 21.0, 28.0 },

                -- A failed tension test now causes a small discrete stress chip when
                -- the player releases after hitting the wrong end-stop. This is
                -- separate from continuous post-grace pressure damage, so the configured
                -- reaction window is preserved while repeated trial-and-error still
                -- consumes lockpicks. Raw damage is divided by native pick quality.
                -- Base failed-test chip. Actual chip is multiplied by how hard the
                -- cylinder stopped: a position that cannot turn at all costs more than
                -- one that almost reaches the sweet spot. Then native pick quality
                -- divides the result. This makes blind angle sweeping expensive while
                -- still rewarding feedback-driven refinement near the correct angle.
                failedAttemptDamageByTier = { 0.80, 1.20, 2.00, 3.20, 5.00 },
                failedAttemptSeverityMin = 0.75,
                failedAttemptSeverityMax = 1.50,

                minimumDurabilityQuality = 0.10,
                strainFlushIntervalSeconds = 0.10,
                maximumStrainPacketSeconds = 0.50,
                strainShakeDegrees = 1.8,
                strainShakeDistance = 0.22,
                strainShakeHz = 18.0,
                -- The wrench chatters too, but less than the pick so both tools remain readable.
                wrenchStrainShakeDegrees = 1.15,
                wrenchStrainShakeDistance = 0.075,
                -- Kept for compatibility with older code/configs; z71l uses the
                -- explicit drop + replacement-gap + insertion timings above.
                breakReplacementDelaySeconds = 0.45,

            },

        },

        toolPresentation = {
            toolStowFallbackSeconds = 0.30,
            holsterFallbackSeconds = 0.40,
            holsterEndGraceSeconds = 0.03,
            holsterTimeoutSeconds = 3.0,
        },
        -- Stable v0.96z49 hidden-trap virtualization is deliberately retained.
        hiddenTraps = {
            enabled = true,
            hideNativeTooltip = false,
            virtualizeNativeTrap = true,
            consumeProbeUseOnInspection = true,
            inspectionView = {
                settleTimeoutSeconds = 1.0,
                durationFallbackSeconds = 0.72,
                endGraceSeconds = 0.20,
            },
            debugLogging = false,

            -- Final trap interaction policy: probes only DETECT; lockpicks DISARM
            -- through the normal 3D lockpicking minigame. The old standalone probe
            -- minigame has been removed rather than kept as dormant rollback code.

        },
    },

    -- v0.96z75b: player resource regeneration uses RequiemThreat instead of
    -- OpenMW engine combat state. SEARCHING/COMBAT are combat; WARNING and
    -- lower states are out of combat. A short exit hold prevents transient
    -- SEARCHING <-> WARNING observer updates from flickering the multiplier.
    -- The multiplier is applied AFTER the complete percentage-based regen
    -- pipeline. Flat Restore Magicka/Fatigue point effects remain separate.
    resourceRegeneration = {
        outOfCombatMultiplier = 2.0,
        combatExitDelaySeconds = 1.50,
        debugLogging = true,
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            delaySeconds = 3.0,
            initialResourceFraction = 0.30,
        },
    },

    -- v0.96z79: Skyrim Requiem-style hidden natural Health regeneration.
    -- The native idea is HealRate=0.2% with HealRateMult=0% by default.
    -- Our custom Fortify Health Regeneration magnitude acts as that multiplier:
    --   +50%  => 0.10% Max Health/s
    --   +100% => 0.20% Max Health/s
    -- Modern Requiem uses the same Health regeneration rate in and out of combat,
    -- so this pipeline intentionally does NOT use resourceRegeneration x2.
    healthRegen = {
        basePercentMaxHealthPerSecond = 0.20,
        updateIntervalSeconds = 0.25,
        externalEffectId = 'requiem_fortify_health_regeneration',
        debugLogging = true,
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            delaySeconds = 3.0,
            initialHealthFraction = 0.50,
        },
    },

    fatigueRegen = {
        -- Skyrim/Requiem-style resource regeneration: percentage of CURRENT
        -- maximum Fatigue restored each second, not flat points.
        -- Modern Requiem derives StaminaRate from starting Stamina:
        --   80 -> 0.78, 100 -> 0.80, 120 -> 0.82, 140 -> 0.84 %/s
        -- i.e. 0.70 + startingStamina / 1000. We mirror that relationship
        -- using Requiem's frozen chargen Fatigue base for the player.
        basePercentConstant = 0.70,
        percentPerStartingFatigue = 0.001,
        npcFallbackPercentMaxFatiguePerSecond = 0.80,
    },


    -- v0.96h: Threat State + territorial/aggressive WARNING profiles + local facing control.
    -- Detection no longer necessarily means immediate Combat: a detected actor
    -- can warn first, then attack on close approach / ignored warning / provocation.
    stealthPrototype = {
        enabled = true,
        debugLogging = true,
        debugHud = false,
        debugHudRefreshSeconds = 0.10,

        -- New native greetings require the player in front. Rear approaches
        -- keep normal AI/hearing; only nearby Hello (and native idle voice) is gated.
        nativeGreeting = {
            enabled = true,
            frontHalfAngleDegrees = 90, -- Front hemisphere; TEST / NOT FINAL.
            -- Explicit conversation is separate from incidental rear Hello.
            dialogue = {
                enabled = true,
                turnDegreesPerSecond = 180,
                finishAngleDegrees = 3,
                refreshSeconds = 0.25,
                leaseSeconds = 0.75,
            },
        },

        -- v0.96v Skyrim-style Sneak Eye HUD.  The three textures are native
        -- Requiem assets; the half-open texture is vertically compressed as
        -- SEARCHING confidence fades so the eye gradually closes.
        sneakEyeEnabled = true,
        sneakEyeWidth = 78.0,
        sneakEyeHeight = 39.0,
        sneakEyeMinSearchingHeight = 17.0,
        sneakEyeAlpha = 0.95,
        sneakEyeClosedThreshold = 0.10,
        sneakEyeOpenThreshold = 0.90,
        sneakEyeAttentionOpenness = 0.50, -- HUD only: audible cues / PRIVATE resident search; never confirmed vision.
        -- Keep the OpenMW owned-object cue after replacing the native crosshair.
        -- The base brass texture is modulated by this muted crime red.
        sneakEyeOwnedTintEnabled = true,
        sneakEyeOwnedColor = 'd34a3a',
        sneakEyeOwnedRayExtraDistance = 0.0,

        -- v0.96z17 Sneak skill -> VISUAL detection bridge. Raw Sneak skill
        -- contributes NOTHING until Stealth I is owned. Stealth I then unlocks
        -- a transparent per-skill-point reduction; Stealth II improves that
        -- coefficient. This root-mastery gate is the model for future skill trees.
        -- The stance itself is still inherently quieter/harder to see. Without
        -- Stealth I the x3 unperked penalty almost cancels that stance benefit.
        sneakStanceDetectionMultiplier = 0.35,
        -- v0.96z15: Sneak is also intrinsically quieter. Movement mode is still
        -- resolved separately: walk x0.50, run x1.00, sprint x1.35.
        sneakMovementNoiseMultiplier = 0.50,
        sneakUnperkedDetectionPenaltyMultiplier = 3.0,
        -- Legacy curve retained only as reference; z16 uses the perk-owned
        -- linear per-point coefficients above instead.
        sneakSkillDetectionCurve = {
            { 0,   1.00 },
            { 25,  0.92 },
            { 50,  0.84 },
            { 75,  0.74 },
            { 100, 0.64 },
            { 150, 0.50 },
        },
        sneakHeavyArmorIncludesShield = false,
        stealthProfileRefreshSeconds = 0.10,

        -- v0.96y scene-aware lighting. OpenMW 0.51 does not expose the final
        -- rendered illumination on an actor, so the player publishes one
        -- shared approximation built from real weather/sun data + nearby Light
        -- records + occlusion + an equipped carried light. Observers consume
        -- this shared factor instead of recomputing their own night/interior
        -- heuristics.
        lightingEnabled = true,
        lightingRefreshSeconds = 0.25,
        lightingMinimumVisibility = 0.18,
        lightingMaximumVisibility = 1.10,
        lightingDawnStartHour = 5.0,
        lightingDayStartHour = 7.0,
        lightingDuskStartHour = 19.0,
        lightingNightStartHour = 21.0,
        lightingExteriorNightAmbient = 0.30,
        lightingExteriorDayAmbient = 0.78,
        lightingDirectSunContribution = 0.22,
        lightingWeatherDarkeningStrength = 0.35,
        lightingInteriorAmbient = 0.30,
        lightingLocalLightsEnabled = true,
        lightingRequireDynamicLocalLight = true,
        lightingLocalLightScanRadius = 1800.0,
        lightingLocalLightRadiusMultiplier = 1.00,
        lightingLocalLightStrength = 0.65,
        lightingLocalLightFalloffPower = 1.35,
        lightingLocalLightMaxContribution = 0.80,
        lightingLocalLightOcclusionEnabled = true,
        lightingRayStartOffset = 12.0,
        lightingMinimumColorLuminance = 0.30,
        lightingCountOffByDefaultLights = false,
        lightingCarriedLightReferenceRadius = 256.0,
        lightingCarriedLightVisibilityFloor = 0.92,

        stealthSkillTestBootstrap = {
            enabled = false,
            sneak = 100,
            perkPoints = 12,
            firstDispatchDelay = 0.60,
            -- v0.96z9: dedicated Requiem invisibility test spell. It uses
            -- Chameleon below OpenMW's magical-hidden threshold so native
            -- Combat AI remains functional; Requiem supplies absolute visual
            -- concealment through the stealth profile.
            grantInvisibilityTestSpell = true,
            invisibilityTestSpellId = 'requiem_test_invisibility',
            invisibilityTestSpellDurationSeconds = 120,
            invisibilityVisualChameleonMagnitude = 74.0,
            selectInvisibilityTestSpell = false,
            testSpellsAlwaysSucceed = true,

            -- v0.96z12 Muffle / Ten Pace Boots test helpers. The playable
            -- Illusion spell is a normal spell; the boots use the same effect
            -- as a 100% Constant Effect. Boots are granted but not equipped.
            grantMuffleSpell = true,
            selectMuffleSpell = true,
            grantTenPaceBoots = true,

            -- v0.96z23 final movement-branch runtime validation. After the five
            -- movement/mastery Sneak perks are owned, the player test script
            -- automatically compares light vs Heavy Armor, including real fall
            -- damage and the shared special-knockdown calculation.
            movementBranchAutoTest = false,
            movementBranchHeavyArmorId = 'iron_cuirass',
            movementBranchDropHeight = 600.0,
            movementBranchSettleSeconds = 0.75,
        },

        -- v0.96z12 ordinary Sneak can no longer become point-blank invisibility
        -- simply by standing still. This floor ignores Sneak skill but still
        -- respects facing, line of sight and scene visibility. Requiem
        -- Invisibility bypasses it completely.
        proximityVisualFloorEnabled = true,
        proximityVisualFloorDistance = 300.0,
        proximityVisualFloorRatePointBlank = 140.0,
        proximityVisualFloorExponent = 1.50,
        proximityVisualFloorVisibilityMinimum = 0.35,
        -- v0.96z13: clean LoS + front-facing visible target this close is
        -- immediately confirmed regardless of Sneak skill or movement.
        proximityAutoConfirmDistance = 160.0,
        -- User-requested immediate recognition of an openly standing/walking
        -- player. Existing forward vision, LoS and invisibility gates remain.
        nativeSneakPerkGateEnabled = true, -- Suppress native Sneak when mastery/armor rules prohibit skill benefit.
        untrainedVisualAutoConfirmEnabled = true, -- Use exposed range also for Sneak without Stealth I/II.
        theftDebugLogging = true,
        theftDebugPendingSeconds = 2.0, -- Short loose-item activation -> onActivated diagnostic correlation.
        exposedAutoConfirmDistance = 1600.0, -- TEST / NOT FINAL; shared neutral/hostile perception.

        -- v0.96z12 Illusion Muffle. All numbers remain developer-facing here.
        muffle = {
            effectId = 'requiem_muffle',
            spellId = 'requiem_illusion_muffle',
            tenPaceBootsMagnitude = 100.0,
            tenPaceBootsWeight = 10.0,
        },

        -- v0.96z17 spell pronunciation is an independent hearing cue. Muffle
        -- affects footsteps only and does not suppress casting noise. The future
        -- Illusion perk is already named here so the implementation can become
        -- silent without changing the hearing protocol later.
        spellCastingNoise = {
            enabled = true,
            pulseSeconds = 0.80,
            loudnessMultiplier = 1.50, -- relative to ordinary running footsteps
            quietIllusionPerkId = 'requiem.illusion.quiet_casting',
            quietIllusionOnly = true,
        },


        -- v0.96z17 weapon action noise. This is NOT movement noise: weapon mass
        -- never changes footsteps. The action itself emits a short sound pulse
        -- based on weapon class, matching the Requiem-style reason to prefer a
        -- dagger for silent kills. Movement Muffle does not suppress this pulse.
        weaponAttackNoise = {
            enabled = true,
            pulseSeconds = 0.90,
            unarmed = 0.20,
            dagger = 0.12,
            oneHandBlade = 0.90,
            oneHandAxe = 1.00,
            oneHandBlunt = 1.05,
            twoHandBlade = 1.30,
            twoHandAxe = 1.35,
            twoHandBlunt = 1.40,
            staff = 0.80,
            spear = 1.10,
            bow = 0.45,
            crossbow = 1.20,
            thrown = 0.65,
            unknown = 0.90,
        },

        -- Per-observer polling and player aggregate pulse lifetime.
        pollSeconds = 0.20,
        pulseRefreshSeconds = 0.35,
        pulseTtlSeconds = 0.90,
        -- Maximum movement while an owned theft waits for action-time evidence.
        theftActionDriftDistance = 64,

        -- Only genuinely hostile actors participate before actual engine Combat.
        -- A Combat package targeting the player always overrides this gate.
        minimumHostileFight = 80.0,

        -- v0.96z5 response policy is separate from perception confidence.
        -- Ordinary hostile humanoids attack once vision confirms the player.
        -- Hostile creatures preserve the existing territorial warning behavior
        -- until creature families receive their own explicit profiles.
        defaultHostileNpcResponseProfile = 'attack_on_confirm',
        defaultHostileCreatureResponseProfile = 'territorial',

        -- Detection confidence 0..100 thresholds. v0.96j no longer maps the
        -- middle score band directly to SEARCHING: with continuous visual
        -- confirmation, score progresses SUSPICIOUS -> WARNING. The searching
        -- threshold is used only when meaningful confidence remains without a
        -- current visual confirmation (lost sight / hearing-only evidence).
        suspiciousThreshold = 15.0,
        searchingThreshold = 40.0,
        warningThreshold = 75.0,
        detectedThreshold = 75.0, -- compatibility fallback
        decayPerSecond = 10.0,

        -- v0.96z9 Invisibility: Requiem's own invisibility spell is identified
        -- by active-spell id and blocks the custom visual channel absolutely.
        -- It deliberately uses Chameleon 74% for rendering so OpenMW does not
        -- classify the player as magically hidden (threshold is 75%). Native
        -- Invisibility / >=75% Chameleon are still recognized diagnostically,
        -- but hearing-started Combat is only considered engine-safe for the
        -- Requiem spell while no native magical-hidden effect is also active.
        invisibilityBlocksVisualDetection = true,
        engineMagicalHiddenChameleonThreshold = 75.0,
        invisibilityHearingCombatEnabled = true,
        invisibilityHearingCombatThreshold = 40.0,
        -- A Combat package started/continued against an invisible target is only
        -- allowed to track the target briefly after the latest audible cue. v0.96z8
        -- raises this grace window to bridge normal movement/profile polling gaps. If
        -- the player becomes silent, Combat is dropped and confidence falls back
        -- to SEARCHING around the last known (heard / disappearance) position.
        invisibilityHearingCombatTargetLockSeconds = 2.00,
        invisibilityHearingSearchScoreMargin = 2.0,

        -- v0.96z1 Sneak Attack Authority. Awareness eligibility is resolved by
        -- the victim's own Requiem observer; combat then owns damage/AP exactly
        -- once. Sneak itself never grants hearing concealment here.
        sneakAttackAuthority = {
            enabled = true,
            showMessage = true,
            allowSoundOnlySuspicious = true,
            visualBlockScore = 15.0,
            baseMeleeMultiplier = 1.50,
            baseRangedMultiplier = 1.25,
            deftStrikeMaxDistance = 512.0,
            nativeCriticalRatioTolerance = 0.18,
            nativeCriticalBaselineFloor = 0.50,
            preferRequiemNormalizedBaseline = true,
            tracePlayerHits = true,
            -- Advanced Anatomical Lore intentionally still cannot create vital
            -- organs in undead, automatons, atronachs and similar targets.
            immuneRecordTokens = {
                'skeleton', 'ghost', 'wraith', 'bonewalker', 'bonelord',
                'ancestor ghost', 'atronach', 'centurion', 'sphere',
                'dwemer spider', 'dwarven spider', 'fabricant', 'spriggan',
                'ash guardian', 'ash spawn',
            },
        },

        -- v0.96z24 one-hop group awareness. Nearby NPC allies receive the
        -- source NPC's last-known clue, never the player's live coordinates and
        -- never Combat authority. Each recipient must confirm the player itself.
        groupAlertEnabled = true,
        groupAlertRadius = 900.0,
        groupAlertCooldownSeconds = 1.25,
        groupAlertTtlSeconds = 2.50,
        groupAlertConfidenceMultiplier = 0.85,
        groupAlertSuspiciousMargin = 1.0,
        groupAlertSearchingMargin = 2.0,
        groupAlertFactionlessOnlySameRecord = false,

        -- v0.96z24 ordinary hostile NPCs now perform real SEARCHING. Requiem
        -- temporarily owns local controls, walks to the last-known point, looks
        -- around, then restores the previous vanilla AI package stack.
        searchDecayPerSecond = 2.5,
        searchLatchScoreMargin = 2.0,
        searchReacquireScoreMargin = 1.0,
        searchArrivalDistance = 140.0,
        searchTravelTurnDegreesPerSecond = 240.0,
        searchTravelTimeoutSeconds = 8.0,
        searchInspectSeconds = 4.5,
        searchGiveUpSeconds = 14.0,
        searchLookSweepDegrees = 70.0,
        searchLookSweepPeriodSeconds = 4.0,
        searchLookTurnDegreesPerSecond = 240.0,

        -- v0.96z4 heard-sound reaction. Crossing SUSPICIOUS from hearing first
        -- makes the observer turn toward the last heard position. Once aligned
        -- (or after the short timeout), no visual contact commits to SEARCHING;
        -- visual confirmation reaches confirmed detection; responseProfile then
        -- decides WARNING/TERRITORIAL stand-off versus immediate Combat.
        suspiciousTurnDegreesPerSecond = 240.0,
        suspiciousTurnMinSeconds = 0.35,
        suspiciousTurnMaxSeconds = 1.20,
        suspiciousTurnAlignmentDegrees = 8.0,

        -- Warning-response behavior. WARNING is no longer universal: only actors
        -- whose response profile is `warning` or `territorial` use this block.
        -- `attack_on_confirm` bypasses it and starts Combat immediately.
        warningEnabled = true,
        warningAttackDistance = 450.0,
        warningGraceSeconds = 6.0,
        warningMinimumGraceSeconds = 2.5,
        warningGraceFightSlope = 0.05,
        warningRetreatMinUnitsPerSecond = 60.0,
        warningRetreatTimerRecoveryMultiplier = 2.0,
        warningRetreatReleaseDistance = 350.0,
        warningRetreatDeescalationPerSecond = 12.0, -- territorial compatibility
        warningPostRetreatSheatheSeconds = 0.90,
        -- v0.96q: aggressive NPCs re-arm when the player visibly turns back
        -- toward them; fixed warningRearmDistance is retained for territorial
        -- creatures only.
        warningAggressiveReapproachMinUnitsPerSecond = 20.0,
        warningRearmDistance = 1250.0,
        warningTurnDegreesPerSecond = 240.0,
        warningFinalLineFraction = 0.55,
        warningAggressiveFirstLine = 'Я тебя предупреждаю. Уходи.',
        warningAggressiveFinalLine = 'Последнее предупреждение!',

        -- Basic v0.96a detector inputs: distance, LoS/FOV, darkness heuristic,
        -- and current player movement as a simple noise proxy.
        maxVisualDistance = 3000.0,
        -- v0.96s hearing range. This is the outer acoustic horizon; actual
        -- effective range is much shorter for walking because sound
        -- gain is multiplied by movement mode, armor and obstruction.
        maxNoiseDistance = 1800.0,
        visualArcDegrees = 150.0,

        -- v0.96i visual pass. Humanoid rays now originate near the head instead
        -- of the torso; creatures keep a lower fallback. A second player target
        -- point gives clean open-ground LoS a second chance on uneven terrain.
        npcObserverEyeHeight = 120.0,
        creatureObserverEyeHeight = 70.0,
        observerEyeHeight = 70.0, -- compatibility / fallback
        playerAimHeight = 105.0,
        playerAimSecondaryHeight = 75.0,

        -- Clean central vision should notice an exposed player quickly. FOV
        -- weighting is continuous: center gets a strong multiplier, the edge of
        -- the 150 degree cone remains useful but much weaker.
        visualGainPerSecond = 42.0,
        visualCenterMultiplier = 1.70,
        visualEdgeMultiplier = 0.60,
        -- v0.96z6 hearing/noise authority. Sound does not use FOV. Normally it
        -- builds SUSPICIOUS/SEARCHING until vision confirms the target; while the
        -- player is Invisible, sufficiently strong hearing confidence can instead
        -- start Combat for attack-on-confirm hostiles. Player-local controls
        -- publish the resolved movement MODE: walk/run/sprint. Numeric movement
        -- speed NEVER changes hearing loudness by itself.
        hearingGainPerSecond = 24.0,
        movementNoiseGainPerSecond = 24.0, -- compatibility alias
        noiseMinimumEffectiveRate = 0.75,
        -- v0.96x: auditory memory is deliberately independent of Sneak skill.
        -- Once sound has actually made an observer suspicious, stopping does
        -- not immediately erase the cue. Close clearly audible footsteps may
        -- raise SEARCHING-level confidence, but v0.96z4 forces the dedicated
        -- debug observer through the short turn-to-sound phase before Travel.
        noiseSuspicionMemoryMinSeconds = 1.5,
        noiseSuspicionMemoryMaxSeconds = 5.0,
        noiseSuspicionMemoryDecayPerSecond = 1.5,
        noiseSuspicionMemoryFloorMargin = 1.0,
        noiseCloseSearchDistance = 300.0,
        noiseCloseSearchMinRate = 4.0,
        noiseCloseSearchScoreMargin = 2.0,
        -- Mode-only noise multipliers. Speed thresholds/ratios from older builds
        -- are intentionally retired: Speed/fortify movement cannot increase noise.
        noiseWalkMultiplier = 0.50,
        noiseRunMultiplier = 1.00,
        noiseSprintMultiplier = 1.35,
        noiseSwimmingMultiplier = 0.55,
        -- Walls/terrain damp footsteps instead of making them mathematically
        -- silent. This is intentionally simple until material-aware acoustics.
        noiseBlockedMultiplier = 0.55,
        noisePlayerSourceHeight = 55.0,
        -- Raw equipped armor mass raises footstep noise. Skill/perk stealth
        -- mitigation is deliberately deferred to the Sneak/perk pass.
        noiseArmorWeightReference = 60.0,
        noiseArmorMaxMultiplier = 1.75,
        -- While SEARCHING, continuing loud movement can update the heard
        -- position, but Travel is not restarted every poll.
        noiseSearchCueRefreshDistance = 180.0,
        noiseSearchCueRefreshSeconds = 0.60,
        stationaryVisualMultiplier = 0.78,
        nightVisibilityMultiplier = 0.45,
        interiorVisibilityMultiplier = 0.70,
        fallbackRunSpeed = 300.0,

        -- Dedicated automatic test setup required for development builds.
        -- The spawned actor is instance-marked debug-hostile while its native
        -- Fight is forced to zero, so intermediate awareness states are visible.
        testBootstrap = {
            enabled = false,
            actorId = 'kunthar',
            spawnDelaySeconds = 1.25,
            configureDelaySeconds = 0.05,
            spawnDistance = 1500.0,
            spawnSideOffset = 0.0,
            facePlayer = false, -- v0.96s hearing test: test actors start with their backs to player
            testFight = 0.0,
            responseProfile = 'attack_on_confirm',
            freezeUntilReaction = true, -- debug fixture: no wandering/turning before SEARCHING/WARNING/COMBAT
            groupAlertTestEnabled = false,
            groupAlertTestSideOffsets = { -700.0, 0.0, 700.0 },

            -- v0.96z22 deterministic assassination-perk test arena. The test
            -- harness overrides ONLY the assassination perk snapshot for these
            -- fixtures, so all six stages remain testable even if the player has
            -- already bought the whole Sneak tree. Normal gameplay is untouched.
            sneakAttackArenaEnabled = false,
            sneakAttackArenaStageOverrides = true,
            sneakAttackArenaForwardDistance = 1800.0,
            sneakAttackArenaTargetHealth = 12.0,
            sneakAttackArenaTargets = {
                { actorIds = { 'kunthar' }, sideOffset = -1200.0, stage = 'base', label = '01 BASE MELEE x1.50' },
                { actorIds = { 'dralas gilu', 'junal_lei' }, sideOffset = -720.0, stage = 'base', label = '02 BASE RANGED x1.25' },
                -- Keep Deft/Anatomical fixtures within Requiem's 512-unit AP range.
                { actorIds = { 'imperial guard' }, sideOffset = -180.0, forwardDistance = 380.0, stage = 'deft', label = '03 DEFT STRIKE +50% AP' },
                { actorIds = { 'imperial archer' }, sideOffset = 180.0, forwardDistance = 380.0, stage = 'anatomical', label = '04 ANATOMICAL LORE RANGED x2 + AP' },
                { actorIds = { 'scrib', 'rat', 'mudcrab' }, sideOffset = 720.0, stage = 'advanced', label = '05 ADVANCED LORE LIVING CREATURE' },
                { actorIds = { 'skeleton' }, sideOffset = 1200.0, stage = 'advanced', label = '06 IMMUNE UNDEAD' },
            },
        },
    },

    magickaRegen = {
        -- All rates here are COMBAT regeneration rates unless explicitly
        -- stated otherwise.
        basePercentMaxMagickaPerSecond = 0.3,

        -- Mapping used by the Requiem-like derived regeneration bonus:
        --   30 Willpower = 100 equivalent Requiem Magicka
        --   +1 Willpower = +6 equivalent Requiem Magicka
        thresholdWillpower = 30.0,
        requiemMagickaPerWillpower = 6.0,
        derivedBonusCoefficient = 8.0,

        -- Local actor scripts accumulate dt and apply regeneration at this
        -- interval. The actual amount still uses the full accumulated dt, so
        -- changing this only changes update granularity/performance.
        updateIntervalSeconds = 0.25,

        -- Custom OpenMW 0.51 magic effect. Its active magnitude is interpreted
        -- directly as an additive percentage bonus to Magicka regeneration.
        externalEffectId = 'requiem_fortify_magicka_regeneration',

        -- v0.25 DEBUG prototype spell. Kept here so duration, magnitude and cost
        -- are easy to rebalance without touching the content registration code.
        debugSpell = {
            id = 'requiem_arcane_flow',
            bonusPercent = 100.0,
            durationSeconds = 30,
            magickaCost = 10,
            alwaysSucceed = true,
        },
    },


    -- Shared presentation tuning for custom Requiem windows.
    -- Keep quick visual balancing here rather than scattering alpha constants.
    uiPresentation = {
        contextPrompt = { keySize=24, keyTextSize=16, textSize=18, keyGap=8, rowHeight=28 },
        worldSelection = {
            enabled=true, scanSeconds=.08, screenRadius=.18, distanceWeight=.15,
            stickyBonus=.025, candidatePadding=160, rayMargin=8, sampleHeight=.35,
            maxCandidates=24,
        },
        worldCard = {
            width=560, relativeY=.56, titleHeight=52, titleSize=20,
            textSize=16, actionSize=15, lineHeight=24, gap=4, statGap=18,
            separatorWidth=280, separatorAlpha=.35, refreshSeconds=.10, hideDelaySeconds=.20, actorStateSeconds=.35,
            compactWidth=400, statColumnWidth=120,
        },
        locationDiscovery = {
            enabled=true, width=760, padding=20, relativeY=.14,
            titleSize=32, compactTitleSize=24, compactWidth=480, titleHeight=96, gap=6,
            durationSeconds=4.5, fadeInSeconds=.25, fadeOutSeconds=.65,
            separatorWidth=360, separatorAlpha=.4,
        },
        -- Moderate contrast: the 0.50 list overlay over the 0.60 shell gives 0.80.
        flatPanelAlpha = 0.60,
        itemPickerAreaAlpha = 0.50,
        -- Noninteractive skill-increase toast; geometry uses logical UI pixels.
        skillProgressHud = {
            -- Preferred title width; the XP meter shares the resource-meter width rule.
            width = 520,
            padding = 16,
            gap = 4,
            relativeY = 0.16,
            skillTextSize = 22,
            barHeight = 18,
        },
        -- Build-time presentation tokens for optional/requiem_ui native skins.
        -- Regenerate with tools/build_requiem_native_theme.py after editing.
        nativeTheme = {
            textColor = { 0.79, 0.75, 0.65 },
            accentColor = { 0.72, 0.62, 0.40 },
            selectedTextColor = { 0.93, 0.89, 0.79 },
            disabledTextColor = { 0.58, 0.58, 0.58 },
            hoverAlpha = 0.08,
            selectedAlpha = 0.15,
            scrollbarTrackAlpha = 0.16,
            scrollbarThumbAlpha = 0.72,
            -- Separate native dialogue panels; geometry uses logical UI pixels.
            dialogue = {
                topicsWidth = 224,
                panelGap = 24,
                historyHeight = 220,
                padding = 12,
                actionHeight = 28,
                actionWidth = 230,
                actionTextSize = 16,
                minimumWidth = 560,
                minimumHeight = 330,
            },
        },
        -- Centered page title and smaller gray neighbors; closed brewing modes.
        sectionTabs = {
            activeTextSize = 17,
            neighborTextSize = 14,
            -- Closed mode-switch presentation (Alchemy); page navigation is text-only.
            activeAlpha = 0.18,
            inactiveAlpha = 0.08,
            borderAlpha = 0.45,
            activeBorderAlpha = 0.95,
        },
        -- Availability is independent of selection in all production menus.
        itemAvailability = {
            disabledIconAlpha = 0.38,
            markerSize = 18,
            markerGap = 6,
        },
        -- Number of list rows moved by one ordinary mouse-wheel notch in custom Requiem menus.
        mouseWheelRows = 3,
        -- Post-chargen class/starting-characteristics and Birthsign screens.
        -- Keep their presentation tuning here with the rest of Requiem UI balance.
        chargen = {
            selectedAlpha = 0.15,
            classWidth = 1120,
            classHeight = 820,
            classPageHeight = 350,
            classNavigationHeight = 40,
            classSectionGap = 16,
            descriptionTooltipWidth = 500,
            descriptionTooltipHeight = 280,
            descriptionTooltipTitleSize = 18,
            descriptionTooltipTextSize = 16,
            birthsignWidth = 920,
            birthsignHeight = 566,
            birthsignArtworkSize = 208,
            racePreview = {
                eyeHeightFraction = .72,
                cameraSmoothingSeconds = .18,
                orbitDegreesPerPixel = .35,
                orbitButtonDegrees = 20,
                zoomMaxCropFraction = .75,
                zoomWheelStep = .08,
                obstructionRadius = 5,
                searchAngles = {30,-30,60,-60,90,-90,120,-120,150,-150,180},
                width = 620,
                footerHeight = 112,
                compactFooterHeight = 148,
                framingMargin = 1.12,
                frontYawDegrees = 0,
                fallbackHeight = 180,
                sceneWidth = 1040,
                sceneHeight = 900,
                detailsWidth = 480,
                detailsHeight = 620,
                columnGap = 24,
                skillValueInset = 12,
            },
            effectIconSize = 38,
            effectTooltipIconSize = 64,
        },
    },

    -- Shared contextual world interactions (Ready Weapon / default F).
    -- Developer-facing only: gameplay users switch styles elsewhere, while
    -- scan geometry/timing stays centralized here for balancing/debugging.
    contextActions = {
        activationDistanceFallback = 192, -- Native iMaxActivateDist owns normal world reach.
        presentationLeaseSeconds = .20,
        enabled = true,
        debugLogging = true,
        scanInterval = 0.05,
        graceTime = 0.20,
        probeAvailabilityCacheSeconds = 0.20,
        -- Suppress unknown-trap prompts on doors in named exterior cells.
        -- In Morrowind those cells are overwhelmingly towns/cities; wilderness
        -- exteriors normally have an empty name. Already detected traps remain actionable.
        suppressNamedExteriorDoorTrapChecks = true,

        -- Contextual world activators for the Enchanting/Cooking interfaces.
        -- Deliberately empty in v0.96z81ba: the hotkeys are usable immediately,
        -- while world objects will be curated explicitly instead of guessed from names.
        enchantingTargetRecordIds = {},
        enchantingTargetRecordIdPatterns = {},
        cookingTargetRecordIds = {},
        cookingTargetRecordIdPatterns = {},

        -- Development fixture for the contextual container action.  It only
        -- ensures the player has probes; world anvils/containers/apparatus are
        -- intentionally tested in their real cells so ownership and pickup
        -- coexistence are exercised rather than mocked.
        testBootstrap = {
            enabled = false, -- v0.96z81az: retired startup fixture; alcohol-only test start
            probes = {
                'probe_apprentice_01',
                'probe_journeyman_01',
            },
            lockpicks = {
                'pick_apprentice_01',
                'pick_grandmaster',
            },
        },
    },

    -- v0.96z80p+ Requiem Alchemy workbench + persistent ingredient knowledge.
    -- All numeric tuning for the prototype lives here; gameplay scripts only consume these values.
    alchemyPoison = {
        chargesPerApplication = 1,
        -- Total charges with Poisoncraft: one per complete base-Alchemy step,
        -- never below the unperked baseline (25/50/75/100 => 1/2/3/4).
        poisonPractical = { skillStep = 25, chargesPerStep = 1 },
        projectileLifetimeSeconds = 120.0,
        releaseConfirmationSeconds = 1.0,
        ammoArmTimeoutSeconds = 2.0,
        -- TEST tiers; durations are seconds and damage magnitudes are Poison DPS.
        profiles = {
            damageHealth = { magnitudes = { 5, 10, 15, 20, 30 }, durations = { 1, 1, 1, 1, 1 } },
            lingeringDamageHealth = { magnitudes = { 1, 2, 3, 4, 6 }, durations = { 5, 5, 5, 5, 5 } },
            paralysis = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 1, 2, 3, 4, 5 } },
        },
        paralysisResistanceThresholdPercent = 50.0,
        paralysisRepeatProtectionSeconds = 10.0,
        -- Temporary automatic kit/arena, run by the canonical cumulative starter.
        testFixture = {
            enabled = true,
            autoSpawn = false, -- Keep the poison kit; retire its five actors for the single caster test.
            templateNpcId = 'arrille',
            configureDelaySeconds = 0.5,
            readinessTimeoutSeconds = 5.0,
            health = 2000, fatigue = 1000, magicka = 0,
            combatSkill = 100, fight = 0, flee = 0, alarm = 0,
            poisonBottleCount = 5, -- each of the three effects at all five tiers
            items = {
                {id='iron shortsword', count=1}, {id='chitin short bow', count=1},
                {id='steel crossbow', count=1},
                {id='iron arrow', count=10}, {id='iron bolt', count=100},
                -- Laboratory tools/ingredients now come from craftingTestBootstrap.
                {id='p_cure_poison_s', count=5}, {id='p_poison_resistance_e', count=5},
            },
            -- Player-relative offsets; NPC trials start only on activation.
            scenarios = {
                {id='resist0', nameKey='WeaponPoisonTestTarget0', resistance=0, side=-220, forward=240},
                {id='resist50', nameKey='WeaponPoisonTestTarget50', resistance=50, side=0, forward=240},
                {id='resist100', nameKey='WeaponPoisonTestTarget100', resistance=100, side=220, forward=240},
                {id='melee', nameKey='WeaponPoisonTestMeleeNpc', resistance=0, side=-440, forward=480,
                    weaponId='iron shortsword', poisonKey='paralysis', poisonTier='exclusive'},
                {id='crossbow', nameKey='WeaponPoisonTestCrossbowNpc', resistance=0, side=440, forward=480,
                    weaponId='steel crossbow', ammoId='iron bolt', ammoCount=100,
                    poisonKey='lingeringDamageHealth', poisonTier='exclusive'},
            },
        },
    },

    alchemyMvp = {
        ingredientTasteMultiplier = 0.5,
        maxPotionEffects = 3,
        -- Native base values; common plants, costly hearts/salts and potion prices stay unchanged.
        ingredientValueOverrides = {
            ingred_black_lichen_01 = 30,
            ingred_bloat_01 = 60,
            ingred_scamp_skin_01 = 25,
        },
        -- Native CONT/LEVI records are generated from these percentages.
        -- Rebuild the owned addons after changing this table.
        harvesting = {
            maxCount = 1,
            plantChances = {
                wickwheat = 30,
                marshmerrow = 40,
                kresh = 25,
                trama = 50,
                coprinus = 50,
                scathecraw = 35,
                russula = 60,
                chokeweed = 50,
                saltrice = 50,
                stoneflower = 40,
                heather = 60,
                roobrush = 70,
            },
            pearls = { ordinaryChance = 30, blackChance = 5 },
        },
        enabled = true,
        debugLogging = true,
        replaceNativeAlchemyUse = true,
        -- Approved world aliases and player inventory canonicalization.
        normalization = {
            enabled = true,
            scanIntervalSeconds = 0.25,
            maxTransactionsPerScan = 16,
            arrivalTimeoutSeconds = 5,
        },

        -- v0.96z80zv: ordinary potion effects are exclusive by logical effect.
        -- Stronger tier replaces weaker; weaker is consumed but cannot replace
        -- stronger; equal tier refreshes duration. Food/alcohol/spells are not
        -- handled here and will receive their own rules later.
        potionEffectPriority = {
            enabled = true,
            debugLogging = true,
            -- 0 = inspect every player update so quickslot/scripted potion use
            -- is normalized immediately after OpenMW creates the active spell.
            scanIntervalSeconds = 0.0,
        },
        -- Special native perfume, not an ingredient/craftable potion effect.
        -- The existing potion-priority owner refreshes its single active slot.
        telvanniBugMusk = {
            recordId = 'potion_t_bug_musk_01',
            effectId = 'requiem_bug_musk_disposition',
            dispositionBonus = 30,
            durationSeconds = 600, -- Same duration as cooked food/bread.
        },
        skooma = {
            recordId='potion_skooma_01',effectId='requiem_skooma_euphoria',
            euphoriaSeconds=300,lethargySeconds=1800,
            lethargyPenaltyPercent=100,khajiitPenaltyPercent=50,
            bonuses={movementSpeed=25,attackSpeed=25,handToHandDamage=50,maxHealth=50,maxFatigue=500},
        },
        -- Exact quest bottles retain their IDs/art/scripts/economy and native
        -- consumption. These are not ordinary recipes or tier replacements.
        -- Both Tribunal Fabricant elixirs are intentionally deferred.
        uniquePotionOverrides = {
            -- Match quality damage potion20%/240s and exclusive lifetime300s.
            p_sinyaramen_unique = {effectKey='allMeleeDamage',magnitude=20,durationSeconds=240},
            p_quarrablood_unique = {effectKey='allMeleeDamage',magnitude=50,durationSeconds=300},
        },
        -- Legal world apparatus within this radius can join the laboratory
        -- without being picked up. The weakest selected apparatus still caps quality.
        worldLaboratoryRadius = 240.0,

        -- Effect extraction by ingredient slot/order.
        slotSkillRequirements = { 0, 25, 50, 75 },

        -- v0.96z80p: knowledge is save-local and separate from extraction skill.
        -- Tasting a supported ingredient reveals only slot 1. Unknown slots stay
        -- hidden even when Alchemy is high; later recipe/experiment systems can
        -- reveal slots 2-4 without changing the extraction thresholds above.
        allEffectsKnownForMvp = false,

        -- v0.96z80n: every apparatus is an independent quality gate.
        -- FinalTier = min(IngredientCap, PerkCap, MortarCap, RetortCap,
        --                 AlembicCap, CalcinatorCap).
        -- Missing apparatus = Bargain.  A mortar is still required to open/use
        -- the laboratory; the other three simply limit the attainable tier.
        defaultPerkCap = 'bargain',
        defaultApparatusCap = 'bargain',
        apparatusTierCaps = {
            apparatus_a_mortar_01 = 'cheap',
            apparatus_j_mortar_01 = 'standard',
            apparatus_m_mortar_01 = 'quality',
            apparatus_g_mortar_01 = 'exclusive',
            apparatus_sm_mortar_01 = 'exclusive',
        },
        -- Shared fallback for every apparatus type (including modded apparatus)
        -- that follows native apparatus quality values.
        apparatusQualityCaps = {
            { maxQuality = 0.50, tier = 'cheap' },
            { maxQuality = 1.00, tier = 'standard' },
            { maxQuality = 1.20, tier = 'quality' },
            { maxQuality = 999.0, tier = 'exclusive' },
        },

        potionTemplateId = 'p_restore_health_s',
        -- Ordinary potions, poisons and crafted mixtures have uniform weight.
        -- Legacy tier values remain for poisons; positive prices are per effect.
        tierWeights = {
            bargain = 0.50,
            cheap = 0.50,
            standard = 0.50,
            quality = 0.50,
            exclusive = 0.50,
        },
        tierValues = {
            bargain = 5,
            cheap = 15,
            standard = 35,
            quality = 80,
            exclusive = 175,
        },

        -- Approved ordinary-potion base values. Poison bottles retain tierValues.
        potionValues = {
            restoreHealth = { 20, 40, 60, 80, 100 },
            restoreMagicka = { 15, 30, 50, 70, 85 },
            restoreStamina = { 20, 30, 50, 75, 85 },
            fortifyHealth = { 20, 40, 70, 110, 150 },
            fortifyMagicka = { 15, 35, 60, 90, 130 },
            fortifyStamina = { 15, 30, 50, 80, 110 },
            healthRegeneration = { 20, 40, 70, 110, 150 },
            magickaRegeneration = { 30, 60, 90, 130, 180 },
            staminaRegeneration = { 20, 40, 60, 90, 130 },
            resistFire = { 20, 40, 70, 110, 160 },
            resistFrost = { 20, 40, 70, 110, 160 },
            resistShock = { 20, 40, 70, 110, 160 },
            resistMagic = { 30, 60, 100, 150, 220 },
            resistPoison = { 20, 40, 70, 110, 180 },
            meleeDamage = { 15, 35, 60, 100, 150 },
            shortBladeDamage = { 15, 35, 60, 100, 150 },
            marksmanDamage = { 15, 35, 60, 100, 150 },
            block = { 10, 25, 45, 75, 110 },
            impactResistance = { 15, 35, 60, 100, 150 },
            spellCostReduction = { 25, 60, 110, 175, 250 },
            spellAbsorption = { 30, 70, 125, 200, 300 },
            movementSpeed = { 20, 45, 80, 130, 200 },
            lockpickingPrecision = { 10, 20, 35, 50, 70 },
            pickpocketExpertise = { 20, 40, 60, 90, 130 },
            invisibility = { 40, 70, 110, 170, 250 },
            waterBreathing = { 10, 20, 35, 50, 70 },
            carryWeight = { 20, 40, 70, 120, 200 },
            cureCommonDisease = 50,
            cureBlightDisease = 150,
            curePoison = 150,
        },
        mixturePricing = { additionalEffectValueMultiplier = 0.5, roundingIncrement = 5 },

        -- Effect-specific potency/lifetime overrides of the shared profiles.
        effectProfiles = {
            healthRegeneration = { magnitudes = { 50, 80, 100, 150, 200 }, durations = { 300, 300, 300, 300, 300 } },
            resistMagic = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
        },

        -- Tier indexes are Bargain, Cheap, Standard, Quality, Exclusive.
        profiles = {
            restore = { magnitudes = { 3, 5, 8, 10, 12 }, durations = { 20, 20, 20, 20, 20 } },
            fortifyResource = { magnitudes = { 10, 20, 30, 40, 50 }, durations = { 300, 300, 300, 300, 300 } },
            regeneration = { magnitudes = { 50, 60, 70, 80, 100 }, durations = { 300, 300, 300, 300, 300 } },
            cure = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 0, 0, 0, 0, 0 } },
            resistance = { magnitudes = { 10, 20, 30, 40, 50 }, durations = { 60, 120, 180, 240, 300 } },
            damageBuff = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            movement = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            carry = { magnitudes = { 25, 50, 75, 100, 150 }, durations = { 300, 300, 300, 300, 300 } },
            impactResistance = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            block = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            spellCost = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            lockpickingPrecision = { magnitudes = { 10, 20, 30, 40, 50 }, durations = { 60, 60, 60, 60, 60 } },
            pickpocketExpertise = { magnitudes = { 1, 2, 3, 4, 5 }, durations = { 60, 60, 60, 60, 60 } },
            spellAbsorption = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 120, 180, 240, 300 } },
            invisibility = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 10, 15, 20, 30, 45 } },
            waterBreathing = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 30, 45, 60, 90, 120 } },
        },

        -- Positive canonical bottles are granted by the cumulative starter once.
        catalogTestBootstrap = { enabled = true, count = 2 },

        -- Original Morrowind/Tribunal/Bloodmoon alcohol + special bottles only.
        -- OAAB and Tamriel Data are explicitly excluded from this test kit.
        consumableTestBootstrap = {
            enabled = true, count = 3,
            itemIds = {
                'hulking_fabricant_elixir', 'p_cure_common_unique',
                'p_dwemer_lubricant00', 'p_heroism_s', 'p_imperfect_elixir',
                'p_lovepotion_unique', 'p_quarrablood_unique', 'p_sinyaramen_unique',
                'potion_skooma_01', 'potion_t_bug_musk_01', 'pyroil_tar_unique',
                'verminous_fabricant_elixir',
            },
        },

        -- All grindable gems and their powder outputs; shared craft receipts
        -- prevent overlap with the four ordinary gems in the base-game kit.
        gemPowderTestBootstrap = { enabled = true, gemCount = 10, powderCount = 10, flawlessCount = 1 },

        -- Craft-test stock: all usable laboratory APPA and every INGR in Morrowind.esm.
        -- Skooma pipes are APPA but are not usable Requiem laboratory tools.
        craftingTestBootstrap = {
            enabled = true,
            apparatusCount = 2,
            ingredientCount = 10,
            apparatusIds = {
                "apparatus_a_alembic_01",
                "apparatus_a_calcinator_01",
                "apparatus_a_mortar_01",
                "apparatus_a_retort_01",
                "apparatus_g_alembic_01",
                "apparatus_g_calcinator_01",
                "apparatus_g_mortar_01",
                "apparatus_g_retort_01",
                "apparatus_j_alembic_01",
                "apparatus_j_calcinator_01",
                "apparatus_j_mortar_01",
                "apparatus_j_retort_01",
                "apparatus_m_alembic_01",
                "apparatus_m_calcinator_01",
                "apparatus_m_mortar_01",
                "apparatus_m_retort_01",
                "apparatus_sm_alembic_01",
                "apparatus_sm_calcinator_01",
                "apparatus_sm_mortar_01",
                "apparatus_sm_retort_01",
            },
            ingredientIds = {
                "food_kwama_egg_01",
                "food_kwama_egg_02",
                "ingred_6th_corprusmeat_01",
                "ingred_6th_corprusmeat_02",
                "ingred_6th_corprusmeat_03",
                "ingred_6th_corprusmeat_04",
                "ingred_6th_corprusmeat_05",
                "ingred_6th_corprusmeat_06",
                "ingred_6th_corprusmeat_07",
                "ingred_alit_hide_01",
                "ingred_ash_salts_01",
                "ingred_ash_yam_01",
                "ingred_bc_ampoule_pod",
                "ingred_bc_bungler's_bane",
                "ingred_bc_coda_flower",
                "ingred_bc_hypha_facia",
                "ingred_bc_spore_pod",
                "ingred_bittergreen_petals_01",
                "ingred_black_anther_01",
                "ingred_black_lichen_01",
                "ingred_bloat_01",
                "ingred_bonemeal_01",
                "ingred_bread_01",
                "ingred_bread_01_uni2",
                "ingred_bread_01_uni3",
                "ingred_chokeweed_01",
                "ingred_comberry_01",
                "ingred_coprinus_01",
                "ingred_corkbulb_root_01",
                "ingred_corprus_weepings_01",
                "ingred_crab_meat_01",
                "ingred_cursed_daedras_heart_01",
                "ingred_dae_cursed_diamond_01",
                "ingred_dae_cursed_emerald_01",
                "ingred_dae_cursed_pearl_01",
                "ingred_dae_cursed_raw_ebony_01",
                "ingred_dae_cursed_ruby_01",
                "ingred_daedra_skin_01",
                "ingred_daedras_heart_01",
                "ingred_diamond_01",
                "ingred_dreugh_wax_01",
                "ingred_ectoplasm_01",
                "ingred_emerald_01",
                "ingred_fire_petal_01",
                "ingred_fire_salts_01",
                "ingred_frost_salts_01",
                "ingred_ghoul_heart_01",
                "ingred_gold_kanet_01",
                "ingred_gold_kanet_unique",
                "ingred_gravedust_01",
                "ingred_green_lichen_01",
                "ingred_guar_hide_01",
                "ingred_guar_hide_girith",
                "ingred_guar_hide_marsus",
                "ingred_hackle-lo_leaf_01",
                "ingred_heather_01",
                "ingred_hound_meat_01",
                "ingred_human_meat_01",
                "ingred_kagouti_hide_01",
                "ingred_kresh_fiber_01",
                "ingred_kwama_cuttle_01",
                "ingred_marshmerrow_01",
                "ingred_moon_sugar_01",
                "ingred_muck_01",
                "ingred_netch_leather_01",
                "ingred_pearl_01",
                "ingred_racer_plumes_01",
                "ingred_rat_meat_01",
                "ingred_raw_ebony_01",
                "ingred_raw_glass_01",
                "ingred_raw_glass_tinos",
                "ingred_red_lichen_01",
                "ingred_resin_01",
                "ingred_roobrush_01",
                "ingred_ruby_01",
                "ingred_russula_01",
                "ingred_saltrice_01",
                "ingred_scales_01",
                "ingred_scamp_skin_01",
                "ingred_scathecraw_01",
                "ingred_scrap_metal_01",
                "ingred_scrib_jelly_01",
                "ingred_scrib_jelly_02",
                "ingred_scrib_jerky_01",
                "ingred_scuttle_01",
                "ingred_shalk_resin_01",
                "ingred_sload_soap_01",
                "ingred_stoneflower_petals_01",
                "ingred_trama_root_01",
                "ingred_treated_bittergreen_uniq",
                "ingred_vampire_dust_01",
                "ingred_void_salts_01",
                "ingred_wickwheat_01",
                "ingred_willow_anther_01",
                "poison_goop00",
            },
        },

        -- Dedicated automatic setup for this development build.
        testBootstrap = {
            enabled = false, -- v0.96z80zq broad multi-select + every apparatus rank test fixture -- v0.96z81az: retired startup fixture; alcohol-only test start
            setAlchemySkill = 100,
            mortarId = 'apparatus_a_mortar_01',
            mortars = {
                'apparatus_a_mortar_01',
                'apparatus_j_mortar_01',
                'apparatus_m_mortar_01',
                'apparatus_g_mortar_01',
                'apparatus_sm_mortar_01',
            },
            -- v0.96z80zq: give every vanilla rank of every apparatus so the
            -- selector, active accent and weak-link quality cap can all be tested
            -- without console setup. Secret Master records are attempted safely
            -- by the bootstrap and skipped if a particular setup lacks one.
            laboratoryApparatus = {
                'apparatus_a_retort_01', 'apparatus_j_retort_01', 'apparatus_m_retort_01', 'apparatus_g_retort_01', 'apparatus_sm_retort_01',
                'apparatus_a_alembic_01', 'apparatus_j_alembic_01', 'apparatus_m_alembic_01', 'apparatus_g_alembic_01', 'apparatus_sm_alembic_01',
                'apparatus_a_calcinator_01', 'apparatus_j_calcinator_01', 'apparatus_m_calcinator_01', 'apparatus_g_calcinator_01', 'apparatus_sm_calcinator_01',
            },
            ensurePerkPoints = 7,
            -- v0.96z80zp: broad automatic laboratory fixture for the new
            -- multi-select UI. Give enough stock to test many two/three/four-
            -- ingredient combinations without console setup.
            ingredientCount = 10,
            ingredients = {
                'ingred_marshmerrow_01',
                'ingred_resin_01',
                'ingred_wickwheat_01',
                'ingred_corkbulb_root_01',
                'ingred_saltrice_01',
                'ingred_comberry_01',
                'ingred_bloat_01',
                'ingred_chokeweed_01',
                'ingred_scrib_jelly_02',
                'ingred_shalk_resin_01',
                'ingred_scales_01',
                'ingred_stoneflower_petals_01',
                'ingred_trama_root_01',
                'ingred_vampire_dust_01',
                'ingred_void_salts_01',
                'ingred_black_lichen_01',
                'ingred_roobrush_01',
                'ingred_russula_01',
                'ingred_bonemeal_01',
                'ingred_sload_soap_01',
                'ingred_racer_plumes_01',
                'ingred_red_lichen_01',
                'ingred_bittergreen_petals_01',
                'ingred_black_anther_01',
                'ingred_scathecraw_01',
                'ingred_willow_anther_01',
                'ingred_scamp_skin_01',
                'ingred_coprinus_01',
                'ingred_daedra_skin_01',
                'ingred_ash_salts_01',
                'ingred_belladonna_01',
                'ingred_holly_01',
                'ingred_wolfsbane_01',
                'ingred_sweetpulp_01',
                'ingred_timsa-come-by_01',
            },
            -- Representative canonical records for UI + potion-priority tests.
            -- Keep two copies so both drinking orders and equal-tier refresh can
            -- be checked without console setup.
            catalogPotionCount = 2,
            catalogPotions = {
                'p_restore_health_b',
                'p_restore_health_c',
                'p_restore_health_s',
                'p_restore_health_q',
                'p_restore_health_e',
                'p_fire_resistance_s',   -- 60s priority test: Standard
                'p_fire_resistance_e',   -- 60s priority test: Exclusive
                'p_fire_shield_s',       -- Fortify Block
                'p_detect_key_s',         -- Lockpicking Precision
                'p_chameleon_s',          -- Pickpocket Expertise
                'p_fortify_intelligence_s', -- Spell Cost Reduction
            },
        },
    },


    -- Optional Sun's Dusk world presentation; gameplay tuning belongs to
    -- optional/requiem_suns_dusk/scripts/RequiemSunsDusk/balance_config.lua.
    compatibility = {
        sunsDusk = {
            enabled = true,
            worldPrompts = {
                enabled = true,
                presentationLeaseSeconds = 0.20,
                hiddenRelativeX = -1000, -- Runtime offscreen position; restore on release.
            },
        },
    },

    -- v0.96z81bc: cooking + food nutrient effects. Numeric food tuning stays here
    -- so later balancing does not require editing UI/content scripts.
    cooking = {
        enabled = true,
        debugLogging = true,
        rawDurationSeconds = 300,
        cookedDurationSeconds = 600,
        complexDishDurationSeconds = 1200,
        meatCarryWeightBonus = 15,
        insectMagickaRegenPerSecond = 1.0,
        flourStaminaRegenPerSecond = 1.0,
        veganDiseaseResistancePercent = 40,
        sweetsMagickaRestore = 50,
        sweetsStaminaRestore = 50,
        -- Requiem-style Atronach rule: Stunted Magicka blocks only Magicka
        -- restoration supplied by food. Other nutrient effects remain active.
        stuntedMagickaBlocksFoodMagicka = true,

        -- v0.96z81bq: use OpenMW's native INGR tooltip for Food
        -- by replacing the technical effect with one inert localized display
        -- MagicEffect. OpenMW has no Lua hook for native ToolTipInfo, so the
        -- only way to guarantee that the INGR effect is never shown as '?' is
        -- lowering the global fWortChanceValue. Requiem-owned alchemy records
        -- are neutralized to a marker to avoid leaking their old native effects.
        nativeWorldTooltip = {
            enabled = true,
            wortChanceValue = 0.0,
            neutralizeRequiemAlchemy = true,
            -- Because fWortChanceValue=0 is global, every loaded INGR must be
            -- under Requiem tooltip authority. Unknown effect-bearing INGRs
            -- are replaced by an inert explicit unsupported marker instead of
            -- leaking their native effect list. External alchemy ingredient
            -- mods therefore require a Requiem compatibility classification.
            strictIngredientAuthority = true,
            testBootstrap = {
                enabled = false,
                countEach = 1,
            },
        },

        foodPoisoning = {
            -- Only ordinary raw Meat can cause Food Poisoning. Insect products
            -- (kwama eggs, scrib jelly, scuttle) are a separate nutrient type
            -- and are intentionally excluded.
            rawMeatEnabled = true,
            cookedFoodEnabled = false,
            baseChancePercent = 25.0,
            diseaseResistanceReducesChance = true,
            drainMagicka = 50.0,
            drainStamina = 50.0,
            showMessage = true,

            -- Direct physiological/cultural tolerance. Keep this list here so
            -- race balance can be changed without touching runtime scripts.
            immuneRaces = {
                argonian = true,
                khajiit = true,
                ['wood elf'] = true,
            },
        },
        testBootstrap = {
            enabled = false, -- v0.96z81ca: cooking fixture retired while mutation test harness is active
            countPerIngredient = 3,
        },
    },

    -- v0.96z81ay: alcohol + intoxication. All balance-facing numeric values live
    -- here; runtime scripts only consume these settings.
    alcohol = {
        enabled = true,
        debugLogging = true,
        severeThresholdBase = 45,
        maxLevelToSevereRatio = 4 / 3,
        decayPerSecond = 0.10,
        -- Active-effect countdown is quantized only when a timer spell is
        -- (re)created; once applied OpenMW counts it down continuously.
        activeEffectTimerStepSeconds = 5.0,
        -- Reserve native countdown records for the full TES3 NPC attribute byte.
        -- This sizes the presentation records only.
        timerRecordMaxBaseEndurance = 255,
        fallCheckIntervalSeconds = 0.25,
        -- Only the final intoxication stage can cause drunken knockdowns.
        fallStageKey = 'severe',
        animation = {
            enabled = true,
            fallGroup = 'requiemfallrecovery',
            idleIntervalSeconds = 15,
            inputThreshold = 0.05,
            turnIntentDegrees = 18,
            minimumTurnRateDegrees = 35,
            turnWindowSeconds = 0.35,
            turnReversalDegrees = 12,
            minimumPlayback = 0.65,
            maximumPlayback = 2.2,
        },
        -- Fallback full-group duration for the stock humanoid knockdown animation
        -- when OpenMW cannot resolve KnockDown text-key timings from an animation replacer.
        fallAnimationNominalDurationSeconds = 2.67,

        stages = {
            sober = {
                minLevel = 0.0,
                spellCostIncreasePercent = 0.0,
                attackBlockStaminaCostIncreasePercent = 0.0,
                noiseIncreasePercent = 0.0,
                movementPenaltyPercent = 0.0,
                sprintSpeedPenaltyPercent = 0.0,
                aimSwayDegrees = 0.0,
            },
            light = {
                minLevel = 1.0,
                spellCostIncreasePercent = 0.0,
                attackBlockStaminaCostIncreasePercent = 0.0,
                noiseIncreasePercent = 0.0,
                movementPenaltyPercent = 0.0,
                sprintSpeedPenaltyPercent = 0.0,
                aimSwayDegrees = 0.0,
            },
            drunk = {
                severeThresholdFraction = 1 / 3,
                spellCostIncreasePercent = 3.0,
                attackBlockStaminaCostIncreasePercent = 0.0,
                noiseIncreasePercent = 5.0,
                movementPenaltyPercent = 0.0,
                sprintSpeedPenaltyPercent = 0.0,
                aimSwayDegrees = 0.15,
            },
            strong = {
                severeThresholdFraction = 2 / 3,
                -- One Sujamma starts here at 30 base Endurance.
                spellCostIncreasePercent = 7.0,
                attackBlockStaminaCostIncreasePercent = 5.0,
                noiseIncreasePercent = 15.0,
                movementPenaltyPercent = 2.0,
                sprintSpeedPenaltyPercent = 3.0,
                aimSwayDegrees = 0.30,
                fallKnockdownDurationSeconds = 0.0,
            },
            severe = {
                spellCostIncreasePercent = 30.0,
                attackBlockStaminaCostIncreasePercent = 25.0,
                noiseIncreasePercent = 50.0,
                movementPenaltyPercent = 10.0,
                sprintSpeedPenaltyPercent = 15.0,
                aimSwayDegrees = 1.20,
                -- Any grounded moving Sprint check, or any confirmed jump
                -- landing, causes a fall. Ordinary running remains safe.
                fallKnockdownDurationSeconds = 3.50,
            },
        },

        drinks = {
            ['potion_comberry_wine_01'] = {
                key = 'shein', alcoholLevel = 15.0, durationSeconds = 60,
                effects = { { key = 'staminaCostReduction', magnitude = 8.0 } },
            },
            ['potion_local_brew_01'] = {
                key = 'mazte', alcoholLevel = 20.0, durationSeconds = 60,
                effects = { { key = 'meleeDamage', magnitude = 8.0 } },
            },
            ['potion_comberry_brandy_01'] = {
                key = 'greef', alcoholLevel = 30.0, durationSeconds = 60,
                effects = { { key = 'meleeDamage', magnitude = 12.0 } },
            },
            ['potion_cyro_whiskey_01'] = {
                key = 'flin', alcoholLevel = 30.0, durationSeconds = 60,
                effects = {
                    { key = 'meleeDamage', magnitude = 8.0 },
                    { key = 'magickaRegeneration', magnitude = 10.0 },
                },
            },
            ['potion_cyro_brandy_01'] = {
                key = 'cyrodiilicBrandy', alcoholLevel = 35.0, durationSeconds = 60,
                effects = {
                    { key = 'staminaCostReduction', magnitude = 10.0 },
                    { key = 'magickaRegeneration', magnitude = 15.0 },
                },
            },
            ['potion_local_liquor_01'] = {
                key = 'sujamma', alcoholLevel = 60.0, durationSeconds = 60,
                effects = { { key = 'meleeDamage', magnitude = 25.0 } },
            },
            ['potion_nord_mead'] = {
                key = 'nordMead', alcoholLevel = 30.0, durationSeconds = 60,
                effects = {
                    { key = 'meleeDamage', magnitude = 15.0 },
                    { key = 'impactResistance', magnitude = 10.0 },
                },
            },
            ['p_vintagecomberrybrandy1'] = {
                key = 'vintageBrandy', alcoholLevel = 40.0, durationSeconds = 360,
                effects = {
                    { key = 'meleeDamage', magnitude = 15.0 },
                    { key = 'impactResistance', magnitude = 10.0 },
                },
            },
            ['potion_ancient_brandy'] = {
                key = 'ancientDagothBrandy', forceMaxIntoxication = true,
                durationSeconds = 0,
                effects = {},
            },
        },

        testBootstrap = {
            enabled = false, -- v0.96z81bb: current startup fixture is cooking-only
            countPerDrink = 3,
        },
    },


    -- Requiem owns Quick input and gestures. Profiled spells keep their
    -- direct executors; unprofiled Quick uses the public SFP cost/launch API.
    -- OSSC is optional interoperability, not a required input/asset owner.
    magicCasting = {
        projectiles = { -- TEST / NOT FINAL; SFP uses native spell speed when not overridden.
            maxLifetime=8, spawnOffset=0,
            originHeightRatio=0.75, originFallbackHeight=96, completionGrace=1, -- OpenMW TorsoHeight; Lua bounds approximate native extents
            muzzle={palmForward=4,palmNormal=0,aimDistance=72000,
                firstPersonPitchFactor=.75, -- OpenMW's ordinary first-person neck controller.
                firstPersonCorrection={right=0,forward=0,up=0},
                thirdPersonCorrection={right=0,forward=0,up=0}}, -- TEST: own KF palm frame; no projectile travel cap.
        },
        targeted = { range = 1000, nativeApplicationTimeout = 0.5, resultTimeout=2 }, -- TEST / NOT FINAL: aimed direct spells, world units
        touchRange = 320, -- TEST: shared spell Touch reach; increased from256 by one quarter.
        -- Bound weapons materialize while the prepared hand pose is still held.
        boundWeaponMaterializeHoldSeconds = 0.12,
        enabled = true,
        debugLogging = true,
        osscNativeQuickCastActionKey = 'OSSC_QuickCast', -- diagnostics only; never intercepted
        powerHoldSeconds = 0.45, -- legacy fallback for spells without a cast profile
        showPowerReadyMessage = false,
        showSpellReadyMessage = false,
        handParticles = { -- Presentation only; owned palm/center assets and no gameplay payload.
            handModel='meshes/requiem/casting_palm_glow.nif',
            centerModel='meshes/requiem/casting_center_glow.nif',
            palmForward=8,palmNormal=8,
            centerBone='Bip01 L Requiem Cast',
            gatherFraction=.5,
            readiedEnabled=true,
            foreground={ -- FP core: native particles stay continuous; black texels must not hide fingers.
                enabled=true,handModel='meshes/requiem/casting_palm_core.nif',
                centerModel='meshes/requiem/casting_center_core.nif',
                depth=3,radius=2.5,alphaCutoff=8,period=1.6,breathScale=.04,
            },
        },
        castModeSafetySeconds = 3.0,
        castContextTimeoutSeconds = 4.0,

        -- v0.96z81gq: NPCs use the same declarative cast profiles and spell-cost
        -- rules as the player.  The NPC controller is only the decision/input
        -- layer; gameplay execution remains actor-symmetric.
        npc = {
            enabled = true,
            debugLogging = true,
            -- Requiem's future Combat Brain can explicitly request any mode.
            -- The autonomous fallback below chooses Empowered only when the NPC
            -- actually owns its perk and has enough remaining Magicka.
            empoweredMagickaFraction = 0.60,
            naturalWindupSeconds = 0.34,
            releaseAnimationSeconds = 0.20,
            summonSpawnDistance = 260.0,
            minimumRecastDelaySeconds = 0.25,
            -- Native Morrowind AI spell-selection interception is intentionally
            -- not guessed here. Requiem Combat Brain calls the public NPC cast
            -- controller directly; all gameplay timing/cost/execution is ours.
            combatBrainOwnsProfiledCasts = true,

            -- One generated hostile NPC; only its decision loop is a fixture.
            -- Preparation, cost and Summon Scamp use the ordinary NPC controller.
            testBootstrap = {
                enabled = false, -- Retire the owned hostile test mage; no new spawn.
                -- Morrowind.esm: positive Health, non-autocalc, no learned native spells.
                -- Clearing Arrille's instance book cannot erase an external caster's cache.
                templateNpcId = 'falanaamo',
                nameKey = 'TestNpcMagicCasterName',
                spellId = 'requiem_conj_summon_scamp',
                castMode = 'quick', -- Normal power; timer authority survives native melee animations.
                castSource = 'debug-hostile-caster',
                spawnDelaySeconds = 0.75,
                configureDelaySeconds = 0.2,
                spawnForward = 350,
                spawnSide = 0,
                health = 1000,
                fatigue = 1000,
                magicka = 1500,
                setConjurationSkill = 100,
                setWillpower = 0,
                fight = 100,
                flee = 0,
                alarm = 0,
                hello = 0,
                initialAttackDelaySeconds = 2,
                recastDelaySeconds = 2,
                retryDelaySeconds = 0.25,
                normalizeMagicResistance = true, -- Altmer racial weakness must not distort Sound.
                perks = {
                    'requiem.conjuration.novice',
                    'requiem.conjuration.apprentice',
                },
            },
        },

        -- v0.96z81gf: the ordinary school cast cue is used only while the spell is
        -- forming. It stops at READY; prepared spells remain silent until release.
        -- Release uses a deliberately different school hit cue.
        preparedWindupAudio = {
            enabled = true,
            volume = 0.55,
            pitch = 1.0,
            fallbackSoundId = '',
            -- Fire Storm uses Fireball's cast cue once across the longer ritual.
            loopBySpell = { requiem_fire_storm = false },
            soundBySpell = {
                requiem_icy_shard = 'frost_cast',
                requiem_icesphere = 'frost_cast',
                requiem_lightning_bolt = 'shock cast',
                requiem_lightning_jolt = 'shock cast',
                requiem_chain_lightning = 'shock cast',
                requiem_incinerate = 'destruction cast',
                requiem_icy_lance = 'frost_cast',
                requiem_lightning_strike = 'shock cast',
                requiem_firenova = 'destruction cast',
                requiem_fireshock = 'requiem_fire_cast',
                requiem_iceshock = 'frost_cast',
                requiem_lightning_ray = 'shock cast',
                requiem_fire_storm = 'destruction cast',
                requiem_frost_storm = 'frost_cast',
                requiem_lightning_storm = 'shock cast',
                requiem_fire_cloak = 'requiem_fire_cast',
                requiem_frost_cloak = 'frost_cast',
                requiem_lightning_cloak = 'shock cast',
            },
            soundBySchool = {
                alteration = 'alteration cast',
                conjuration = 'conjuration cast',
                destruction = 'destruction cast',
                illusion = 'illusion cast',
                mysticism = 'mysticism cast',
                restoration = 'restoration cast',
            },
        },

        -- Direct prepared release bypasses OSSC/SFP's ordinary launch path.
        -- READY is silent. Elemental bolt overrides use native BOLT cues;
        -- other spells retain their school HIT one-shot. No second cast.

        preparedReleaseAudio = {
            enabled = true,
            volume = 1.0,
            pitch = 1.0,
            fallbackSoundId = '',
            soundBySpell = {
                requiem_icy_shard = 'frost_bolt',
                requiem_icesphere = 'frost_bolt',
                requiem_lightning_bolt = 'shock bolt',
                requiem_lightning_jolt = 'shock bolt',
                requiem_chain_lightning = 'shock bolt',
                requiem_incinerate = 'destruction hit',
                requiem_icy_lance = 'frost_bolt',
                requiem_lightning_strike = 'shock bolt',
                requiem_firenova = 'destruction hit',
                requiem_fire_storm = 'destruction hit',
                requiem_fire_cloak = 'requiem_fire_hit',
                requiem_frost_cloak = 'frost_hit',
                requiem_lightning_cloak = 'shock hit',
            },
            soundBySchool = {
                alteration = 'alteration hit',
                conjuration = 'conjuration hit',
                destruction = 'destruction hit',
                illusion = 'illusion hit',
                mysticism = 'mysticism hit',
                restoration = 'restoration hit',
            },
        },

        -- v0.96z81fz: profiled release spells share one preparation pipeline across
        -- Quick Cast and Ready casting. Explicit own profiles select the gesture,
        -- equipment selects the arm; empowerment uses both. Prepared casts resume
        -- their held timeline to the release key before one direct gameplay effect.
        -- Each empowered block remains per-spell and independently balanceable.
        -- Previously: concrete spells may opt into their own Quick Cast
        -- preparation semantics.  Unknown spells keep the old controller path.
        -- There are deliberately no rank-wide rules hidden in the controller.
        spells = {
            requiem_item_ashamanu_heal={type='release',animationProfile='default',vfxEffectId='restorehealth',
                prepareTime=.35,releaseExecutor='item-restoration',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',quickCast={enabled=false},empowered={enabled=false}},
            ['mark']={type='release',animationProfile='default',vfxEffectId='mark',prepareTime=0.35, releaseExecutor='ability-direct',releaseInterface='RequiemMysticismTeleport',releaseOwnsNoise=true,directBaseCost=true,quickCast={enabled=true},empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}, -- TEST preparation
            ['recall']={type='release',animationProfile='default',vfxEffectId='recall',prepareTime=0.35, releaseExecutor='ability-direct',releaseInterface='RequiemMysticismTeleport',releaseOwnsNoise=true,directBaseCost=true,quickCast={enabled=true},empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}, -- TEST preparation
            ['almsivi intervention']={type='release',animationProfile='default',vfxEffectId='almsiviintervention',prepareTime=0.35, releaseExecutor='ability-direct',releaseInterface='RequiemMysticismTeleport',releaseOwnsNoise=true,directBaseCost=true,quickCast={enabled=true},empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}, -- TEST preparation
            ['divine intervention']={type='release',animationProfile='default',vfxEffectId='divineintervention',prepareTime=0.35, releaseExecutor='ability-direct',releaseInterface='RequiemMysticismTeleport',releaseOwnsNoise=true,directBaseCost=true,quickCast={enabled=true},empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}, -- TEST preparation

            -- Utility preparation timings: TEST / NOT FINAL; shared release/channel owner.
            requiem_conj_banish_daedra = {type='release', animationProfile='boundWeapon', vfxEffectId='commandcreature', prepareTime=0.35, releaseExecutor='targeted-direct', targetEffect='native', delivery='projectile', releaseOwnsNoise=true, invalidTargetMessage='TargetedSpellActorRequired', quickCast={enabled=true}, empowered={enabled=false}},
            requiem_conj_command_daedra = {type='release', animationProfile='boundWeapon', vfxEffectId='commandcreature', prepareTime=0.35, releaseExecutor='targeted-direct', targetEffect='native', delivery='projectile', releaseOwnsNoise=true, invalidTargetMessage='TargetedSpellActorRequired', quickCast={enabled=true}, empowered={enabled=false}},
            requiem_random_teleport = {type='release', animationProfile='default', vfxEffectId='recall', prepareTime=0.35, releaseExecutor='ability-direct', releaseInterface='RequiemRandomTeleport', releaseOwnsNoise=true, directBaseCost=true, quickCast={enabled=true}, empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}},
            requiem_aimed_teleport = {type='release', animationProfile='default', vfxEffectId='recall', prepareTime=0.35, releaseExecutor='ability-direct', releaseInterface='RequiemAimedTeleport', releaseOwnsNoise=true, directBaseCost=true, quickCast={enabled=true}, empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_teleportation',magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}},
            requiem_test_invisibility = {type='release', animationProfile='default', vfxEffectId='chameleon', prepareTime=0.35, releaseExecutor='self-buff-direct', directEffects={0}, directBaseCost=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_telekinesis = {type='channel', channelProvider='telekinesis', preparationAnimationProfile='telekinesis', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_shalidors_mirror = {type='channel', channelProvider='reflect', preparationAnimationProfile='reflect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_arcane_ward_1 = {type='channel', channelProvider='ward', preparationAnimationProfile='reflect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_detect_life_spell = {type='channel', channelProvider='detect-life', preparationAnimationProfile='detect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_detect_key_spell = {type='channel', channelProvider='detect-key', preparationAnimationProfile='detect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_detect_enchantment_spell = {type='channel', channelProvider='detect-enchantment', preparationAnimationProfile='detect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            requiem_detect_container_spell = {type='channel', channelProvider='detect-container', preparationAnimationProfile='detect', prepareTime=0.35, waitForPreparedAnimation=true, quickCast={enabled=true}, empowered={enabled=false}},
            -- v0.96z81hp6: self-buff spells use the same prepared upper-body
            -- animation authority as Conjuration. Direct release prevents OSSC
            -- from starting a second/native cast animation after READY.
            -- Alteration movement spells: TEST / NOT FINAL costs and spell-specific scaling.
            requiem_alt_slowfall = {
                prepareTime=0.30, waitForPreparedAnimation=true, -- TEST / NOT FINAL
                type='channel', animationProfile='default', vfxEffectId='slowfall',
                quickCast={enabled=true}, empowered={enabled=false},
                channelInterface='RequiemDetectChannel',
                channel={effectId='slowfall', magnitude=10, nativeEffect=true,
                    upkeepPerSecond=2, logTag='Slowfall', mechanicsKey='SlowfallMechanics'}, -- TEST / NOT FINAL
            },
            requiem_alt_transmute_muscles = {
                type='release', animationProfile='default', vfxEffectId='fortifyhealth',
                releaseExecutor='self-buff-direct', releaseOwnsNoise=true, prepareTime=0.30, -- TEST / NOT FINAL
                quickCast={enabled=true},
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_light = {
                type='release', animationProfile='default', vfxEffectId='restorehealth',
                releaseExecutor='self-buff-direct', releaseOwnsNoise=true, castSchool='alteration',
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
                directSpellStabilityPerk='requiem.alteration.stability',
                exclusiveRecast='toggle',
                directSpellVariants={
                    normal='requiem_alt_light_active',
                    empowered='requiem_alt_light_active_empowered',
                    normalStability='requiem_alt_light_active_stability',
                    empoweredStability='requiem_alt_light_active_empowered_stability',
                },
                exclusiveSpellIds={
                    'requiem_alt_light_active','requiem_alt_light_active_empowered',
                    'requiem_alt_light_active_stability','requiem_alt_light_active_empowered_stability',
                },
            },
            requiem_alt_light_target = {
                type='release', animationProfile='boundWeapon', vfxEffectId='restorehealth',
                castSchool='alteration', releaseExecutor='targeted-direct', targetEffect='surface-light',
                delivery='projectile', deferTargetCost=true, releaseOwnsNoise=true,
                prepareTime=0.30, quickCast={enabled=true},
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_feather = {
                type='release', animationProfile='default', vfxEffectId='feather',
                releaseExecutor='targeted-direct', targetEffect='mobility', targetSelf=true,
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_burden = {
                type='release', animationProfile='boundWeapon', vfxEffectId='burden',
                releaseExecutor='targeted-direct', targetEffect='mobility', targetSelf=false,
                delivery='projectile', projectileSpeedMultiplier=1.5, -- TEST / NOT FINAL; relative to native effect speed
                invalidTargetMessage='TargetedSpellActorRequired',
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_jump = {
                type='release', animationProfile='default', vfxEffectId='jump',
                releaseExecutor='ability-direct', releaseInterface='RequiemJumpCharge',
                prepareTime=0.30, quickCast={enabled=true}, -- TEST / NOT FINAL
                empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting',
                    magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER},
            },
            requiem_alt_water_walking = {
                type='channel', animationProfile='default',
                prepareWithChannelWindup=true, waitForPreparedAnimation=true,
                vfxEffectId='waterwalking', requireSpellStance=true,
                quickCast={enabled=false}, empowered={enabled=false},
                channelInterface='RequiemDetectChannel',
                channel={effectId='waterwalking', magnitude=1, nativeEffect=true,
                    maxWaterDepth=256, -- TEST / NOT FINAL; water level minus actor feet, world units
                    outOfCombatDrainPerSecond=1, combatDrainPerSecond=5, -- TEST / NOT FINAL
                    combatGraceSeconds=0, logTag='WaterWalking',
                    mechanicsKey='WaterWalkingMechanics'},
            },
            requiem_alt_water_breathing = {
                type='channel', animationProfile='default', preparationAnimationProfile='default',
                prepareTime=2.0, waitForPreparedAnimation=true, -- TEST / NOT FINAL; free preparation
                vfxEffectId='waterbreathing', requireSpellStance=true,
                quickCast={enabled=false}, empowered={enabled=false},
                channelInterface='RequiemDetectChannel',
                channel={effectId='waterbreathing', magnitude=1, nativeEffect=true,
                    upkeepPerSecond=3, logTag='WaterBreathing'}, -- TEST / NOT FINAL
            },
            requiem_alt_levitation = {
                type = 'channel', animationProfile = 'levitation', vfxEffectId = 'levitate',
                prepareTime = 0.5, waitForPreparedAnimation=true, preparationAnimationProfile = 'default', -- TEST / NOT FINAL
                channelInterface = 'RequiemDetectChannel', empowered = { enabled = false },
                channel = {
                    effectId = 'levitate', magnitude = 1, nativeEffect = true,
                    outOfCombatDrainPerSecond = 2, combatDrainPerSecond = 10,
                    combatGraceSeconds = 3, logTag = 'Levitation',
                    movement = { mode = 'levitation', skill = 'alteration',
                        minSkill = 25, maxSkill = 100, minMultiplier = 0.60, maxMultiplier = 1.00 },
                },
            },
            requiem_rest_heal_self_1 = {
                type='channel',animationProfile='default',vfxEffectId='restorehealth',
                preparationAnimationProfile='default',prepareTime=restorationHealing.healSelf1.preparationSeconds,
                waitForPreparedAnimation=true,quickCast={enabled=true},channelEmpowered=true,
                empowered=restorationEmpoweredProfile(),
                channelInterface='RequiemDetectChannel',
                channel={effectId='requiem_rest_heal_self_1_selector',magnitude=1,
                    upkeepPerSecond=restorationHealing.healSelf1.baseUpkeepPerSecond,
                    healingPerSecond=restorationHealing.healSelf1.healthPerSecond,
                    mechanicsKey='RestorationHealSelfMechanics',logTag='HealSelf'},
            },
            requiem_rest_heal_self_2 = {
                type='release',animationProfile='default',vfxEffectId='restorehealth',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',directEffects={0},directBaseCost=true,
                prepareTime=restorationHealing.adeptReleasePreparationSeconds,
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
            },
            requiem_rest_healing_touch_1 = {
                type='channel',animationProfile='boundWeapon',vfxEffectId='restorehealth',
                preparationAnimationProfile='boundWeapon',prepareTime=restorationHealing.healingTouch1.preparationSeconds,
                waitForPreparedAnimation=true,quickCast={enabled=true},channelEmpowered=true,
                empowered=restorationEmpoweredProfile(),
                channelInterface='RequiemDetectChannel',
                channel={effectId='requiem_rest_healing_touch_1_selector',magnitude=1,
                    upkeepPerSecond=restorationHealing.healingTouch1.baseUpkeepPerSecond,
                    healingPerSecond=restorationHealing.healingTouch1.healthPerSecond,
                    touchTarget=true,mechanicsKey='RestorationHealingTouchMechanics',logTag='HealingTouch'},
            },
            requiem_rest_healing_aura_1 = {
                type='release',animationProfile='default',vfxEffectId='restorehealth',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',
                prepareTime=restorationHealing.healingAura1.preparationSeconds,
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
                exclusiveGroup=restorationHealing.healingAura1.family,
                exclusiveFamilyStrength=restorationHealing.healingAura1.familyStrength,
                exclusiveStrongerMessage='RestorationHealingAuraStrongerActive',
            },
            requiem_rest_healing_aura_2 = {
                type='release',animationProfile='default',vfxEffectId='restorehealth',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',
                prepareTime=restorationHealing.adeptReleasePreparationSeconds,
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
                exclusiveGroup=restorationHealing.healingAura2.family,
                exclusiveFamilyStrength=restorationHealing.healingAura2.familyStrength,
                exclusiveStrongerMessage='RestorationHealingAuraStrongerActive',
            },
            requiem_rest_healing_aura_1_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='restorehealth',
                releaseExecutor='targeted-direct',targetEffect='healing-aura',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationHealing.apprenticeReleasePreparationSeconds,
                invalidTargetMessage='RestorationHealingAuraTargetRequired',
                invalidCategoryMessage='RestorationHealingLivingOnly',
                outOfRangeMessage='RestorationHealingAuraOutOfRange',
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
                exclusiveGroup=restorationHealing.healingAura1.family,
                exclusiveFamilyStrength=restorationHealing.healingAura1.familyStrength,
            },
            requiem_rest_healing_aura_2_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='restorehealth',
                releaseExecutor='targeted-direct',targetEffect='healing-aura',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationHealing.expertReleasePreparationSeconds,
                invalidTargetMessage='RestorationHealingAuraTargetRequired',
                invalidCategoryMessage='RestorationHealingLivingOnly',
                outOfRangeMessage='RestorationHealingAuraOutOfRange',
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
                exclusiveGroup=restorationHealing.healingAura2.family,
                exclusiveFamilyStrength=restorationHealing.healingAura2.familyStrength,
            },
            requiem_rest_protection_poison_1 = {
                type='release',animationProfile='default',vfxEffectId='resistpoison',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',directEffects={0},directBaseCost=true,
                prepareTime=restorationPoisonProtection.protection1.preparationSeconds,
                quickCast={enabled=true},empowered=restorationEmpoweredProfile(),
                exclusiveGroup=restorationPoisonProtection.protection1.family,
                exclusiveFamilyStrength=restorationPoisonProtection.protection1.familyStrength,
                directSpellVariants={normal=restorationPoisonProtection.protection1.spellId,
                    empowered=restorationPoisonProtection.protection1.empoweredRecordId},
                exclusiveSpellIds={restorationPoisonProtection.protection1.spellId,
                    restorationPoisonProtection.protection1.empoweredRecordId},
            },
            requiem_rest_cure_common = {
                type='release',animationProfile='default',vfxEffectId='curecommondisease',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',directEffects={0},directBaseCost=true,
                prepareTime=restorationDiseaseCure.preparationSeconds,
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_panacea_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='curecommondisease',
                releaseExecutor='targeted-direct',targetEffect='native-cure',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationPanacea.preparationSeconds,
                invalidTargetMessage='TargetedSpellActorRequired',
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_cure_common_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='curecommondisease',
                releaseExecutor='targeted-direct',targetEffect='native-cure',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationDiseaseCure.preparationSeconds,
                invalidTargetMessage='TargetedSpellActorRequired',
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_cure_blight = {
                type='release',animationProfile='default',vfxEffectId='cureblightdisease',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',directEffects={0},directBaseCost=true,
                prepareTime=restorationDiseaseCure.preparationSeconds,
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_cure_blight_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='cureblightdisease',
                releaseExecutor='targeted-direct',targetEffect='native-cure',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationDiseaseCure.preparationSeconds,
                invalidTargetMessage='TargetedSpellActorRequired',
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_cure_poison = {
                type='release',animationProfile='default',vfxEffectId='curepoison',
                releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
                releaseOwnsNoise=true,castSchool='restoration',directEffects={0},directBaseCost=true,
                prepareTime=restorationPoisonCure.selfPreparationSeconds,
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_rest_cure_poison_touch = {
                type='release',animationProfile='boundWeapon',vfxEffectId='curepoison',
                releaseExecutor='targeted-direct',targetEffect='native-cure',delivery='touch',
                deferTargetCost=true,releaseOwnsNoise=true,directBaseCost=true,
                prepareTime=restorationPoisonCure.touchPreparationSeconds,
                invalidTargetMessage='TargetedSpellActorRequired',
                quickCast={enabled=true},empowered={enabled=false},
            },
            requiem_alt_knock_1 = { type='release', animationProfile='boundWeapon', vfxEffectId='open', releaseExecutor='targeted-direct', targetEffect='knock', prepareTime=0.3, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting', maxTier=2, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_alt_knock_2 = { type='release', animationProfile='boundWeapon', vfxEffectId='open', releaseExecutor='targeted-direct', targetEffect='knock', prepareTime=0.35, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting', maxTier=4, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_alt_knock_3 = { type='release', animationProfile='boundWeapon', vfxEffectId='open', releaseExecutor='targeted-direct', targetEffect='knock', prepareTime=0.45, quickCast={enabled=true}, empowered={enabled=false} },

            requiem_alt_mage_armor_1 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0}, exclusiveGroup='mageArmor', prepareTime=0.30, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting', effect='mage-armor-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_alt_mage_armor_2 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0}, exclusiveGroup='mageArmor', prepareTime=0.35, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting', effect='mage-armor-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_alt_mage_armor_3 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0,1}, exclusiveGroup='mageArmor', prepareTime=0.45, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.alteration.empowered_casting', effect='mage-armor-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },

            requiem_conj_summon_ancestral_ghost = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.40, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_skeletal_minion = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.50, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_scamp = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.45, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },

            -- v0.96z81hd: Bound Weapon spells use the same prepared-release controller
            -- as the rest of Requiem magic. The direct executor commits once at
            -- the owned release marker; bound_weapons.lua materializes the item.
            -- Releasing early cancels the spell before any weapon is created.
            requiem_conj_bound_dagger         = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.35, quickCast={enabled=false} },
            requiem_conj_bound_shortsword     = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_longsword      = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_greatsword     = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_waraxe         = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_battleaxe      = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_mace           = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_warhammer      = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_staff          = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_spear          = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_heavy_bow      = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='left', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.60, quickCast={enabled=false} },
            requiem_conj_bound_heavy_crossbow = { type='release', animationProfile='boundWeapon', preparedOnlyAnimationProfile='bound', animationHand='right', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.65, quickCast={enabled=false} },
            -- Defensive Bound equipment is intentionally Quick-Cast compatible.
            -- The own Self arm gesture does not force the current
            -- weapon into the sheath.
            requiem_conj_bound_armor = { type='release', animationProfile='default', releaseExecutor='bound-armor-direct', requireSpellStance=false, prepareTime=0.30, quickCast={enabled=true} },
            requiem_conj_bound_shield = { type='release', animationProfile='default', releaseExecutor='bound-shield-direct', requireSpellStance=false, prepareTime=0.25, quickCast={enabled=true} },

            requiem_conj_summon_bonewalker = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.65, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_clannfear = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.60, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_flame_atronach = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.70, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },

            requiem_conj_summon_greater_bonewalker = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.90, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_dremora = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.85, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_frost_atronach = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=0.95, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },

            requiem_conj_summon_hunger = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.05, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_daedroth = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.15, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_winged_twilight = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.00, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_storm_atronach = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.20, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_ogrim = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.35, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_bonelord = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.45, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },

            requiem_conj_summon_lich = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.80, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_golden_saint = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.60, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_dark_seducer = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.60, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
            requiem_conj_summon_dremora_lord = { type='release', animationProfile='summon', releaseExecutor='conjuration-direct', prepareTime=1.75, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER} },
        },

        -- Own release timelines hold a compact READY, then resume a stroke.
        -- Channels use separate extended working poses and the maintained
        -- presentation owner; supporting hands share the frozen-pose leases.
        channelAnimation = {
            flightAnimatedRefreshSeconds = 0.15, -- compatibility: after Flight 0.71's 0.1 s poll
            enabled = true,
            debugLogging = true,
            defaultGroup = 'requiemcastselfleft',
            weaponAsideGroup = 'requiemcastweaponaside', -- Shared Quick-left / offhand-throw supporting arm.
            freeRightAsideGroup = 'requiemcastfreerightaside',
            freeLeftAsideGroup = 'requiemcastfreeleftaside',
            windupSeconds = 0.34,
            preparedReadyLeadSeconds = 0.02, -- used only by a route without an explicit ready key

            watchdogSeconds = 0.12,
            fingerIdle = {enabled=true,loopCount=2147483647}, -- Cosmetic; the gameplay cast clock stays frozen.
            windupSpeed = 1.0,
            releaseSpeed = 1.0,
            fallbackToSpellcast = true,

            -- Maintained presentation timing. Own channels fit their entire
            -- windup uniformly so READY reaches the full working pose. The
            -- split fields remain available to non-channel presentation routes.
            preparationTiming = {
                enabled = true,
                fistClosedCompletion = 0.55, -- visual split; tune after in-game review
                finalPhaseSpeed = 1.0,       -- never slow the final hand raise
                naturalWindupSeconds = 0.34, -- fallback if KF text-key timing cannot be queried
                minInitialSpeed = 0.04,
                maxInitialSpeed = 3.0,
            },

            profiles = {
                empoweredNative = {group='requiemcastaimed'},
                masterRitual = {group='requiemcastritual'},
                levitation = {group='requiemcastself',flightAnimatedCompatibility=true},
                default = {group='requiemcastself'},
                reflect = {group='requiemcastward'},
                telekinesis = {group='requiemcastaimed'},
                detect = {group='requiemcastself'},
                boundWeapon = {group='requiemcastaimed'},
                summon = {group='requiemcastaimed'},
                bound = {group='requiemcastbound'},
            },
        },
    },

    -- v0.96z81ef: maintained Reflect prototype with swapped sustain/hit VFX. The selector is a channel spell
    -- routed by Requiem Casting Controller from its own Quick Cast binding.
    -- SFP impacts are vetoed before
    -- effect application through MagExp.addTargetFilter while Reflect is active;
    -- Equipped blocking powers reuse the one Ward/Mirror pool. TEST / NOT FINAL.
    -- Ring/gauntlet sources work with any valid Guard tool; shield sources
    -- require that same equipped shield. No selector, charge or Magicka payment.
    blockingWards = { enabled=true, profiles={
        warlockBlock={recordId='ring_warlock_unique',enchantmentId='requiem_ring_warlock_en',
            sourceType='ring',descriptionKey='BlockingReflectionDescription',ward={
                wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true,
            }},
        spellbreakerBlock={recordId='spell_breaker_unique',
            recordIds={'spell_breaker_unique','spell_breaker_unique_x'},enchantmentId='requiem_shield_spellbreaker_en',
            sourceType='shield',descriptionKey='BlockingReflectionDescription',ward={
                wardEffectId='requiem_reflect_ward_power',
                maxPower=200,chargePerSecond=200,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true,
            }},
        darksunBlock={recordId='darksun_shield_unique',enchantmentId=blockingItems.profiles.darksun.enchantmentId,
            sourceType='shield',descriptionKey='BlockingReflectionDescription',ward={
                wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true,
            }},
        wraithguardBlock={recordId='wraithguard',enchantmentId='requiem_gauntlet_wraithguard_en',
            sourceType='gauntlet',sourceArmorType=7,descriptionKey='BlockingReflectionDescription',ward={
                wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true,
            }},
        wraithguardJuryBlock={recordId='wraithguard_jury_rig',enchantmentId='requiem_gauntlet_wraithguard_en',
            sourceType='gauntlet',sourceArmorType=6,descriptionKey='BlockingReflectionDescription',ward={
                wardEffectId='requiem_reflect_ward_power',
                maxPower=100,chargePerSecond=100,magickaPerSecond=0,
                physicalDamageReductionPercent=0,empoweredPhysicalDamageReductionPercent=0,
                reflectsProjectiles=true,
            }},
    }},
    blockingItems=blockingItems,

    -- No native Reflect Ability is granted; Mirror owns reflection through the Requiem Ward pipeline.
    -- Reflected projectiles are emitted through SFP in the camera direction.
    reflectChannel = {
        actorOriginHeight = 105, -- Non-player reflection origin; TEST / NOT FINAL.
        reflectedProjectileHistoryLimit = 256, -- Shared returned-SFP loop guard across defenders.
        incomingProjectileHistoryLimit = 256, -- Shared victim/projectile dedup survives owner retirement.
        enabled = true,
        debugLogging = true,
        showLifecycleMessages = false,
        selectorSpellId = 'requiem_shalidors_mirror',
        reflectEffectId = 'requiem_reflect_ward_power',
        guardSpellId = 'requiem_reflect_channel_guard', -- cleanup-only ID; never register/grant native Reflect
        testBoltSpellId = 'requiem_reflect_channel_test_bolt',
        magickaPerSecond = 8.0,
        physicalDamageReductionPercent=75,
        empoweredPhysicalDamageReductionPercent=80,
        improvedWards={minSkill=50,maxSkill=100,powerMin=.15,powerMax=.35,
            refundMin=.10,refundMax=.25,upkeepMin=.05,upkeepMax=.15},
        empoweredPowerMultiplier=1.5, empoweredUpkeepMultiplier=1.5, physicalDRCap=80,
        wardSpell2={enabled=true,selectorSpellId='requiem_arcane_ward_2',wardEffectId='requiem_arcane_ward_power',
            maxPower=60,chargePerSecond=60,magickaPerSecond=20,physicalDamageReductionPercent=65,empoweredPhysicalDamageReductionPercent=80}, -- TEST / NOT FINAL


        -- v0.96z81fi: first normal Ward.  The gameplay values deliberately
        -- mirror classic Skyrim Requiem Arcane Ward I where practical:
        -- 20 WardPower + 50% multiplicative physical damage reduction.
        -- Raw Skyrim upkeep is not copied because Requiem MW uses a different
        -- magicka economy; all balancing numbers remain centralized here.
        wardSpell = {
            enabled = true,
            selectorSpellId = 'requiem_arcane_ward_1',
            wardEffectId = 'requiem_arcane_ward_power',
            maxPower = 20.0,
            chargePerSecond = 20.0,
            magickaPerSecond = 12.0,
            physicalDamageReductionPercent = 50.0,
            empoweredPhysicalDamageReductionPercent=65,
        },

        blockWeaponAttacksWhileChanneling = true,
        reflectedProjectileSpeed = 2200.0,
        reflectedSpawnOffset = 70.0,
        allowAoE = true, -- reflected projectile keeps the source spell's original area
        useSfpTargetFilter = true, -- SFP applies effects directly, so veto only impacts accepted by WardPower

        -- Shared WardPower pool: starts empty, charges and recovers after hits.
        -- Mirror base power and common break/reflection settings.
        wardPower = {
            initialPower = 0,
            chargePerSecond = 200,
            rechargeDelaySeconds = 0.75,
            maxPower = 200.0,              -- Mirror base; start snapshot is the runtime authority
            breakLockoutSeconds = 1.25,    -- cannot restart Reflect immediately after a ward break
            breakStaggerGroup = 'hit1',
            breakStaggerSpeed = 1.0,
            breakStaggerDurationSeconds = 0.55, -- visual hit reaction; movement must always recover
            breakSoundFile = 'Sound/Fx/envrn/crystal1.wav', -- vanilla Morrowind crystalline break/chime
            breakSoundFallbackId = 'Heavy Armor Hit',
            breakSoundVolume = 1.0,
            breakSoundPitch = 1.08,
            incomingPowerScale = 1.0,
            effectBaseCostGate = 0.0,      -- only MagicEffects with baseCost > this count
            sfpVetoTokenSeconds = 0.20,
        },

        -- v0.96z81et visual roles:
        --   sustain -> the large purple Reflect/Mysticism hit mesh, looped around
        --              the upper body in third person;
        --   impacts do not touch/restart the maintained aura or hand VFX.
        visuals = {
            enabled = true,
            effectId = 'reflect',
            fallbackEffectIds = { 'spellabsorption', 'mark' },
            handStaticId = 'VFX_Hands',

            -- v0.96z81es / OpenMW 0.51 compatibility. animation.addVfx
            -- cannot apply a local transform on 0.51, so the large sustain aura
            -- is a looped world VFX shared by both first and third person.
            sustainAura = true,
            sustainAuraWorldOffsetX = 0.0,
            sustainAuraWorldOffsetY = 0.0,
            sustainAuraWorldOffsetZ = 35.0,
            sustainAuraScale = 0.85,
            -- Re-spawn/re-anchor only after meaningful movement; avoids
            -- restarting the loop every frame while still following travel.
            sustainAuraReanchorDistance = 32.0,

            -- First-person uses the same overhead world aura as third person.
            -- Hand particles remain enabled so Reflect still has a local cue
            -- even when the overhead effect is near the top of the frame.
            firstPersonAura = true,
            firstPersonAuraForward = 70.0,
            firstPersonAuraWorldOffsetX = 0.0,
            firstPersonAuraWorldOffsetZ = -80.0,
            firstPersonAuraScale = 0.34,
            firstPersonAuraReanchorDistance = 10.0,

            firstPersonHandSustain = true,
            thirdPersonHandSustain = true,

            -- z81ej's post-hit anonymous-VFX cleanup could delete unrelated
            -- engine VFX and destabilize the sustain. It is intentionally off.
            suppressIncomingHitVfx = false,
            hitPulse = false,
            hitSecondaryMysticParticles = false,
        },

        wardMeterHud = {
            enabled = true,
            relativeX = 0.50,
            relativeY = 0.50,
            width = 124.0,
            height = 72.0,
            radius = 34.0,
            centerX = 36.0,
            centerY = 63.0,
            segmentCount = 17,
            segmentSize = 6.0,
            startAngleDegrees = 180.0,
            endAngleDegrees = 0.0,
            activeColor = '886828',
            inactiveColor = '886828',
            activeAlpha = 0.95,
            inactiveAlpha = 0.22,
        },

        enemyTest = { -- Temporary hostile caster for the current ward test; independent of old fixtures.
            enabled = false, recordId = 'dremora', distance = 850, activationDelay = 1,
            magicka = 1000, health = 500, fight = 100, flee = 0,
        },
        testBootstrap = {
            enabled = false, -- v0.96z81fj: Reflect/Ward startup fixture retired after successful tests
            grantAndSelectSpell = false,
            selectWardForTest = false,
            autoIncomingProjectile = false,
            incomingDelaySeconds = 1.0,
            incomingBurstCount = 3,
            incomingBurstIntervalSeconds = 0.30,
            testBoltHealthDamage = 5.0,
            testBoltSecondaryPower = 10.0, -- current enemy test: total incoming power15
            incomingDistance = 650.0,
            incomingSpeed = 1200.0,
            -- Early SFP gate for this automated debug projectile. SFP skips its
            -- unconditional direct-hit hitStatic when muteAudio=true. This is
            -- deliberately scoped to the test bolt; no actor VFX is removed.
            muteIncomingImpact = true,
            -- Secondary area-VFX fallback kept tiny for the same debug bolt.
            incomingImpactVfxRecId = 'VFX_Hands',
            incomingImpactVfxScale = 0.01,
            testCasterActorIds = { 'mudcrab', 'rat', 'scrib' },
            testEmitterObjectIds = { 'misc_com_bottle_01', 'misc_com_bottle_02', 'misc_de_bowl_01' },
            testCasterDistance = 850.0,
            testCasterHeightOffset = 65.0,
            testCasterLifetimeSeconds = 10.0,
            casterActivationDelaySeconds = 0.40,
            launchRetryDelaySeconds = 0.30,
            launchRetryCount = 6,
            reflectedTestAreaFeet = 8.0,
            damageCheckDelaySeconds = 1.25,
            playerProtectionCheckDelaySeconds = 0.35,
            restoreMagickaOnSetup = true,
            restoreMagickaOnChannelStart = false,
            oncePerSession = false,
        },
    },

    -- v0.96z81fj: Mysticism utility spell prototype.
    -- Teleports the player to a random reachable WALK navmesh point nearby.
    -- All distance/cost knobs are centralized here for later balance passes.
    -- TEST / NOT FINAL: shared placement tolerances in OpenMW units.
    spatialTeleport = {
        cooldownSeconds = 3.0, -- TEST / NOT FINAL; shared Aimed/Random/Mystic Dodge
        masteryCooldownSeconds = 0.6,
        masteryDodgeDistanceMultiplier = 2.0,
        masteryPerkId = 'requiem.mysticism.spatial_mastery',

        arrivalVfx = { effectId='recall', timeoutSeconds=2, positionTolerance=16 },
        unitsPerMeter = 69.99125109,
        clearanceMargin = 2, landingLift = 3, floorSearchUp = 80, floorSearchDown = 240,
        minFloorNormalZ = 0.65, supportStep = 18, localFitTolerance = 12,
        localFitVerticalTolerance = 96, -- navmesh height approximation; actual floor remains ray-tested
        probeEpsilon = 1, pathEndTolerance = 24, originTolerance = 8,
        randomSearchHorizontal = 100, randomSearchVertical = 240,
        exteriorSkyProbeHeight = 8192, -- TEST: roof + surrounding walls, not open-sky requirement
        exteriorEnclosureRadius = 1200,
        exteriorEnclosureBlockedDirections = 7, -- out of eight horizontal probes
    },

    randomTeleport = {
        enabled = true,
        debugLogging = true,
        spellId = 'requiem_random_teleport',
        effectId = 'requiem_random_teleport_effect',

        spellCost = 45,
        triggerDurationSeconds = 1,

        -- OpenMW world units. 22.1 units ~= 1 foot.
        -- 1200..2600 units ~= 16.5..35.9 metres.
        minDistance = 1500.0,
        maxDistance = 3200.0,
        fallbackMinDistance = 300.0,
        radiusToleranceMultiplier = 1.30, -- existing navmesh overshoot tolerance
        attempts = 14,
        interiorMinDistance = 0, -- no minimum distance in interiors; exterior limits unchanged
        interiorNearSearchPasses = 5, -- bounded shrinking disks, not a minimum distance
        empoweredFallbackRadiusScale = 0.5, -- bounded near-band search for cramped interiors

        -- Walk-only deliberately avoids water and door traversal. This makes
        -- the spell an escape/reposition tool without becoming a key/lock bypass.
        walkOnly = true,

        testBootstrap = {
            enabled = false, -- v0.96z81fl: Random Teleport startup fixture retired after successful test
            grantAndSelectSpell = false,
            restoreMagickaOnSetup = false,
        },
    },

    -- v0.96z81fl: Skyrim-like physics Telekinesis prototype.
    -- Uses MaxYari's Lua Physics Engine to pull a portable world item toward
    -- a point in front of the camera while Requiem's cast input is held.
    telekinesis = {
        enabled = true,
        debugLogging = true,

        spellId = 'requiem_telekinesis',
        effectId = 'requiem_telekinesis_pull',
        fallbackPlacement = { distance=100, height=60, wallClearance=20, minimumDistance=35 }, -- TEST / NOT FINAL


        -- Base channel rate before Apprentice Mysticism and ordinary casting modifiers.
        magickaPerSecond = 10.0,

        -- Targeting / hold geometry (OpenMW world units).
        maxGrabDistance = 1800.0,       -- ~24.9 m
        breakDistance = 3000.0,         -- release if the item somehow gets too far away
        holdDistance = 190.0,           -- ~2.6 m in front of the camera
        holdVerticalOffset = -18.0,

        -- v0.96z81fn: acquire/lock the target on press, but do not move it
        -- until the maintained animation reaches its sustained HOLD pose.
        engageOnChannelHold = true,
        fallbackEngageDelaySeconds = 0.34,

        -- Spring controller sent to the item's LOCAL script.
        -- The local script can read LuaPhysics.velocity, allowing damping
        -- instead of blindly applying attraction impulses.
        followGain = 5.0,               -- desired velocity = error * gain
        damping = 0.90,                 -- how aggressively current velocity is cancelled
        response = 0.42,                -- fraction of delta-v corrected per update
        maxPullSpeed = 1500.0,
        maxImpulse = 1600.0,

        -- A small mass compensation is used, but deliberately not full
        -- compensation: heavier items should feel slower to pull.
        massCompensationExponent = 0.35,
        minMassCompensation = 0.65,
        maxMassCompensation = 3.0,

        testBootstrap = {
            enabled = false, -- v0.96z81fo: Telekinesis startup fixture retired after successful test
            grantAndSelectSpell = false,
            restoreMagickaOnSetup = false,
        },
    },

    -- v0.96z81fo: aimed / visible-point teleport prototype.
    -- Cast at a visible surface under the crosshair. The visual hit point is
    -- snapped to nearby WALK navmesh so the player's capsule lands safely.
    aimedTeleport = {
        phase = { -- TEST / NOT FINAL; ~1m approach, ~3.5m single obstacle
            maxWallApproachDistance = 69.99125109,
            maxPhaseThickness = 244.969378815,
            landingOffset = 8, maxVerticalAim = 0.35, maxWallNormalZ = 0.35,
            rayHeightRatio = 0.65,
        },
        enabled = true,
        debugLogging = true,

        spellId = 'requiem_aimed_teleport',
        effectId = 'requiem_aimed_teleport_effect',

        spellCost = 55,
        triggerDurationSeconds = 1,

        maxDistance = 5600.0,          -- screenshot010: nearest casts at 5587.6 units
        masteryMaxDistance = 40000.0, -- previous limit, unlocked by Spatial Mastery
        minDistance = 140.0,           -- avoid tiny/no-op teleports

        -- Pull the desired point slightly back toward the caster before navmesh
        -- snapping. This strongly reduces the chance of selecting the far side
        -- of a wall that was hit by the aiming ray.
        surfaceBackoff = 70.0,

        -- Nearest-WALK-navmesh search around the looked-at point.
        navSearchHorizontal = 180.0,
        navSearchVertical = 240.0,
        maxNavSnapDistance = 240.0,

        walkOnly = true,

        testBootstrap = {
            enabled = true,
            grantAndSelectSpell = true,
            restoreMagickaOnSetup = true,
        },
    },

    -- Explicit opt-in diagnostics; ordinary item tooltips contain gameplay only.
    developerEquipmentTooltip = {
        enabled = false,
        showPerkIds = false,
    },

    -- v0.96z81df developer-only consolidated item test chest.
    -- It is spawned/refilled only inside Character Stuff Wonderland.
    developerTestChest = {
        enabled = true,
        cellName = 'Character Stuff Wonderland',
        chestName = 'Requiem Test Chest',
        templateId = 'chest_small_01',
        capacity = 1000000.0,
        equipmentCount = 1,
        consumableCount = 5,
        spawnForward = 150.0,
        spawnSide = 95.0,
        spawnHeight = 0.0,
        refillBatchSize = 40,
        progressLogEvery = 200,
    },

}

-- TEST / NOT FINAL: symmetric novice elemental streams.
-- One-shot native-style feedback for Requiem-owned absorption outcomes.
-- OpenMW already plays VFX_Absorb for spells absorbed by its own pipeline.
config.spellAbsorptionReturn = {magickaPerCost=1.0}
config.ownedSpellAbsorptionVfx = {
    enabled = true,
    staticId = 'VFX_Absorb',
    minIntervalSeconds = 0.30, -- Presentation throttle for 10 Hz streams.
}

config.destructionStreams={experimentalFireVfx=false,fireBoltModel='meshes/requiem/fire_stream.nif',empoweredDamageMultiplier=2,empoweredUpkeepMultiplier=2,dps=20,upkeep=10,rangeFeet=25,tickInterval=.10,
    speed=1600,projectileScale=.25,prepareTime=.35,spawnOffset=0,
    sustainVolume=.2,
    burningEnabled=true, -- One Requiem-owned Burning state after a successful Fire hit.
    ownedDelivery={enabled=true,maxHitsPerStep=16,rayAdvance=0.01,recentHitLimit=256,
        collisionRadius=12,diagnosticSamplesPerTarget=4,diagnosticTolerance=.25,
        visualUpdateInterval=.05,visualScale=.25,minimumBoltVisibilitySeconds=.06, -- TEST / NOT FINAL
        impactVfxInterval=.35, -- TEST / NOT FINAL: limit repeated impact visuals; no custom hit sound
        testHarness={enabled=true,autoSpawn=false,recordId='dremora',spawnForward=350,spawnSideSpacing=120,
            scenarios={'normal','resist50','resist90','weak50','absorb80','fragile'},
            health=200,killHealth=8,fatigue=200,magicka=200,fight=0,flee=0,
            configureDelay=.25,readinessLogDelay=.1,readinessTimeout=2,
            defenses={resist50=50,resist90=90,weak50=50,absorb80=80}}}, -- Temporary defense-test records; automatic starter lineup disabled.
    burnDps=5,burnDuration=3,burnTickInterval=.25,resourceDps=20,
    originHeightRatio=.85,lifetimeGrace=.05,completionGrace=1,debugHits=false,
    spells={
        requiem_firesparks={element='fire',speed=1600,effect='firedamage',resistance='resistfire',weakness='weaknesstofire',name='Firesparks',sound='Sound/Fx/envrn/fire.wav'},
        requiem_icewind={element='frost',speed=1600,resourceEffect='damagefatigue',resistance='resistfrost',weakness='weaknesstofrost',effect='frostdamage',name='Icewind',sound='Sound/Fx/envrn/wind_lt.wav'},
        requiem_lightning_sparks={element='shock',speed=16000,resourceEffect='damagemagicka',resistance='resistshock',weakness='weaknesstoshock',effect='shockdamage',name='LightningSparks',sound='Sound/Fx/magic/mystT.wav',
            boltStaticId='VFX_DestructBolt',preserveHitTextures=true,visualFlightSeconds=.12}, -- TEST: vanilla Shock has no bolt static; share Fire's projectile mesh with Shock particles.
    }}

-- Shared stream delivery also carries non-elemental Mysticism. Staff-only
-- identity is deliberately absent from the learnable spell catalog.
for _,id in ipairs({mysticismAbsorbMagicka.spellId,mysticismAbsorbMagicka.staffSpellId}) do
    config.destructionStreams.spells[id]={school='mysticism',damageType='magicka',
        noiseSpellId=mysticismAbsorbMagicka.spellId,
        effect='absorbmagicka',resistance='resistmagicka',weakness='weaknesstomagicka',
        transferResource='magicka',resourceEffect='damagemagicka',dps=0,
        resourceDps=id==mysticismAbsorbMagicka.spellId and mysticismAbsorbMagicka.magickaPerSecond
            or mysticismAbsorbMagicka.staffMagickaPerSecond,
        rangeFeet=mysticismAbsorbMagicka.rangeFeet,tickInterval=mysticismAbsorbMagicka.tickInterval,
        upkeep=mysticismAbsorbMagicka.upkeepPerSecond,prepareTime=mysticismAbsorbMagicka.prepareTime,
        hitscan=true,piercing=false,beam=true,beamStopsAtTarget=true,
        empowerable=id==mysticismAbsorbMagicka.spellId,
        empoweredRequiredPerk='requiem.mysticism.empowered_casting',
        empoweredMechanicsKey='AbsorbMagickaEmpoweredMechanics',
        beamModel='meshes/requiem/elemental_bolt_straight.nif',
        beamScale=mysticismAbsorbMagicka.beamScale,beamPoints=mysticismAbsorbMagicka.beamPoints,
        beamVisualInterval=mysticismAbsorbMagicka.beamVisualInterval,
        sound='Sound/Fx/magic/mystT.wav',mechanicsKey='AbsorbMagickaMechanics',
    }
end

-- TEST / NOT FINAL: the remaining Expert Destruction archetypes. The channel
-- entries below extend the existing concentration owner and owned hit path.
config.destructionExpert={
    prepareTime=.60,
    firenova={effect='firedamage',element='fire',resistance='resistfire',
        weakness='weaknesstofire',cost=100,radiusFeet=28,healthElemental=40,
        burnDps=config.destructionStreams.burnDps,
        burnDuration=config.destructionStreams.burnDuration,
        visualScale=9.0}, -- TEST: 1.5x the previous 6.0; presentation only.
    channels={rangeFeet=100,tickInterval=.10,upkeep=20,
        beamVisualInterval=.05,beamPoints=12,beamScale=.45,
        spells={
            requiem_fireshock={element='fire',effect='firedamage',
                resistance='resistfire',weakness='weaknesstofire',
                dps=40,piercing=false,mechanicsKey='FireshockMechanics',
                secondaryKey='FireshockBurnMechanics',
                burnDps=config.destructionStreams.burnDps,
                burnDuration=config.destructionStreams.burnDuration,
                sound='Sound/Fx/envrn/fire.wav'},
            requiem_iceshock={element='frost',effect='frostdamage',
                resistance='resistfrost',weakness='weaknesstofrost',
                dps=40,resourceDps=40,resourceEffect='damagefatigue',
                piercing=false,mechanicsKey='IceshockMechanics',
                sound='Sound/Fx/envrn/wind_lt.wav'},
            requiem_lightning_ray={element='shock',effect='shockdamage',
                resistance='resistshock',weakness='weaknesstoshock',
                dps=40,resourceDps=20,resourceEffect='damagemagicka',
                piercing=true,beam=true,mechanicsKey='LightningRayMechanics',
                beamModel='meshes/requiem/elemental_bolt_straight.nif',
                preserveHitTextures=true,
                sound='Sound/Fx/magic/mystT.wav'},
        }},
}
for id,def in pairs(config.destructionExpert.channels.spells) do
    def.hitscan=true
    def.rangeFeet=config.destructionExpert.channels.rangeFeet
    def.tickInterval=config.destructionExpert.channels.tickInterval
    def.upkeep=config.destructionExpert.channels.upkeep
    def.prepareTime=config.destructionExpert.prepareTime
    config.destructionStreams.spells[id]=def
end

-- TEST / NOT FINAL. The native spellcast Self segment supplies a distinct
-- two-hand ritual; its queried release key, not the timer alone, activates it.
config.masterDestruction={
    ritual={preparationSeconds=2.0},
    fireStorm={effect='firedamage',element='fire',resistance='resistfire',
        weakness='weaknesstofire',cost=200,radiusFeet=30,healthElemental=150,
        burnDps=config.destructionStreams.burnDps,
        burnDuration=config.destructionStreams.burnDuration,visualScale=12.0},
    frostStorm={element='frost',effect='frostdamage',resistance='resistfrost',
        weakness='weaknesstofrost',resourceEffect='damagefatigue',
        dps=100,resourceDps=100,rangeFeet=14,tickInterval=.10,upkeep=50,
        speed=1600,piercing=true,visualScale=config.destructionStreams.ownedDelivery.visualScale*1.5,
        sound='Sound/Fx/envrn/wind_lt.wav',mechanicsKey='FrostStormMechanics'},
    lightningStorm={element='shock',effect='shockdamage',resistance='resistshock',
        prepareTime=2.4, -- TEST / NOT FINAL: gather, small backswing, held channel pose.
        weakness='weaknesstoshock',resourceEffect='damagemagicka',
        dps=100,resourceDps=50,rangeFeet=120,tickInterval=.10,upkeep=50,
        hitscan=true,piercing=false,beam=true,beamModel='meshes/requiem/elemental_bolt_straight.nif',
        beamScale=config.destructionExpert.channels.beamScale*1.5,
        preserveHitTextures=true,sound='Sound/Fx/magic/mystT.wav',mechanicsKey='LightningStormMechanics'},
}
config.destructionStreams.spells.requiem_frost_storm=config.masterDestruction.frostStorm
config.destructionStreams.spells.requiem_lightning_storm=config.masterDestruction.lightningStorm

-- Shared Apprentice/Expert elemental bolts. All values are TEST / NOT FINAL. The projectile
-- transports an owned hit; its marker spell never applies native damage.
config.destructionProjectiles = {
    prepareTime=.45, empoweredMagnitudeMultiplier=config.destructionStreams.empoweredDamageMultiplier,
    areaCollisionVisualScaleMultiplier=3.0, -- TEST: vanilla area/collision VFX only; actor hit VFX unchanged.
    debugFlight=true, flightDiagnosticSamples=3, -- TEST: bounded viewport trace until in-game aim is resolved
    cleanupDistanceFromPlayer=72000, -- OpenMW native magic-bolt offscreen cleanup, not a combat range cap
    visualScale=1.0, visualUpdateInterval=0, joltTickInterval=.25, -- TEST: native scale; follow every frame
    spells={
        requiem_firebolt={element='fire',effect='firedamage',resistance='resistfire',weakness='weaknesstofire',
            boltModel='meshes/requiem/elemental_bolt_straight.nif',speed=3200,cost=22,healthElemental=25,
            burnDps=config.destructionStreams.burnDps,burnDuration=config.destructionStreams.burnDuration},
        requiem_icy_shard={element='frost',effect='frostdamage',resistance='resistfrost',weakness='weaknesstofrost',
            boltModel='meshes/requiem/elemental_bolt_frost_centered.nif',
            speed=3200,cost=28,healthElemental=15,healthPhysical=15,fatigueDamage=15},
        requiem_lightning_bolt={element='shock',effect='shockdamage',resistance='resistshock',weakness='weaknesstoshock',
            boltStaticId='VFX_DestructBolt',preserveHitTextures=true,
            boltModel='meshes/requiem/elemental_bolt_straight.nif',speed=6400,cost=22,healthElemental=25,magickaDamage=12.5},
        requiem_lightning_jolt={element='shock',effect='shockdamage',resistance='resistshock',weakness='weaknesstoshock',
            boltStaticId='VFX_DestructBolt',preserveHitTextures=true,
            boltModel='meshes/requiem/elemental_bolt_straight.nif',speed=6400,cost=24,dotDuration=30,dotHealthDps=1,dotMagickaDps=2},
    },
}

-- TEST / NOT FINAL: direct Expert upgrades of the three Apprentice bolts.
-- Only the explicit overrides differ; transport, defenses and collision stay
-- on the shared destructionProjectiles path. Larger VFX do not enlarge hits.
config.destructionExpertBolts = {
    prepareTime=.90, projectileVisualScaleMultiplier=1.5,
    spells={
        requiem_incinerate={baseSpellId='requiem_firebolt',healthElemental=65,cost=90,
            collisionVisual='area'},
        requiem_icy_lance={baseSpellId='requiem_icy_shard',healthElemental=35,
            healthPhysical=35,fatigueDamage=35,cost=100,collisionVisual='area'},
        requiem_lightning_strike={baseSpellId='requiem_lightning_bolt',
            healthElemental=65,magickaDamage=32.5,cost=90,collisionVisual='area'},
    },
}
for id,overrides in pairs(config.destructionExpertBolts.spells) do
    local base=assert(config.destructionProjectiles.spells[overrides.baseSpellId])
    local def={}
    for key,value in pairs(base) do def[key]=value end
    for key,value in pairs(overrides) do
        if key~='baseSpellId' then def[key]=value end
    end
    def.prepareTime=config.destructionExpertBolts.prepareTime
    def.visualScale=(base.visualScale or config.destructionProjectiles.visualScale)
        *config.destructionExpertBolts.projectileVisualScaleMultiplier
    def.impactScale=(base.impactScale or 1)
        *config.destructionExpertBolts.projectileVisualScaleMultiplier
    config.destructionProjectiles.spells[id]=def
end

-- Adept Destruction group archetypes. All numbers are TEST / NOT FINAL.
-- Damage is resolved by the existing Requiem-owned elemental hit receiver.
config.destructionAdept = {
    prepareTime=config.destructionProjectiles.prepareTime,
    empoweredMagnitudeMultiplier=config.destructionProjectiles.empoweredMagnitudeMultiplier,
    surfaceOffset=2,occlusionEndTolerance=4,
    spells={
        requiem_fireball={delivery='explosion',element='fire',effect='firedamage',
            resistance='resistfire',weakness='weaknesstofire',cost=60,
            speed=4000,radiusFeet=15,healthElemental=40,
            burnDps=config.destructionStreams.burnDps,burnDuration=config.destructionStreams.burnDuration,
            boltModel='meshes/requiem/elemental_bolt_straight.nif',visualScale=3.0,
            impactScale=2.5,collisionVisual='area'},
        requiem_icesphere={delivery='moving-zone',element='frost',effect='frostdamage',
            resistance='resistfrost',weakness='weaknesstofrost',cost=70,
            speed=600,rangeFeet=50,radiusFeet=8,tickInterval=.10,
            healthDps=40,fatigueDps=40,
            boltModel='meshes/requiem/elemental_bolt_frost_centered.nif',visualScale=3,
            collisionVisual='area'},
        requiem_chain_lightning={delivery='chain',element='shock',effect='shockdamage',
            resistance='resistshock',weakness='weaknesstoshock',cost=75,
            speed=9600,jumpRadiusFeet=18,maxTargets=4,jumpDelay=.07,
            healthElemental=40,magickaDamage=20,
            boltStaticId='VFX_DestructBolt',preserveHitTextures=true,
            boltModel='meshes/requiem/elemental_bolt_straight.nif',visualScale=1.0,
            collisionVisual='area'},
    },
}

-- TEST / NOT FINAL: non-elemental Restoration Sun magic. It reuses the owned
-- bolt/AoE transport and one-hit magic defenses; native records are inert.
config.restorationSun = {
    prepareTime=config.destructionProjectiles.prepareTime,
    spells={
        requiem_rest_sunfire={damageType='sun',delivery='single',effect='restorehealth',
            cost=30,healthSun=50,speed=3200,
            boltStaticId='VFX_RestoreBolt',hitStaticId='VFX_RestorationHit',
            preserveVfxTextures=true,preserveHitTextures=true,visualScale=1.0},
        requiem_rest_sunburst={damageType='sun',delivery='explosion',effect='restorehealth',
            cost=70,healthSun=100,speed=4000,radiusFeet=15,
            boltStaticId='VFX_RestoreBolt',hitStaticId='VFX_RestorationHit',
            areaStaticId='VFX_RestorationArea',collisionVisual='area',
            impactScale=config.destructionAdept.spells.requiem_fireball.impactScale,
            collisionVisualScaleMultiplier=config.destructionProjectiles.areaCollisionVisualScaleMultiplier,
            preserveVfxTextures=true,preserveHitTextures=true,visualScale=1.0},
    },
}

-- TEST / NOT FINAL: timed Adept elemental Cloaks. Native Resist effects are
-- defensive sources only; offensive ticks use the owned elemental resolver.
config.destructionCloaks = {
    duration=60,radiusFeet=12,tickInterval=.25,baseCost=60,
    prepareTime=config.destructionAdept.prepareTime,
    empoweredMagnitudeMultiplier=config.destructionAdept.empoweredMagnitudeMultiplier,
    spells={
        requiem_fire_cloak={element='fire',effect='fireshield',resistance='resistfire',
            weakness='weaknesstofire',defensiveEffect='resistfrost',
            healthDps=8,defensiveBonus=10,
            burnDps=config.destructionStreams.burnDps,burnDuration=config.destructionStreams.burnDuration},
        requiem_frost_cloak={element='frost',effect='frostshield',resistance='resistfrost',
            weakness='weaknesstofrost',defensiveEffect='resistfire',
            healthDps=8,fatigueDps=8,defensiveBonus=10},
        requiem_lightning_cloak={element='shock',effect='lightningshield',resistance='resistshock',
            weakness='weaknesstoshock',defensiveEffect='resistshock',
            healthDps=8,magickaDps=4,defensiveBonus=10},
    },
}

-- Equipped sources share Cloak range/cadence, target selection and delivery.
config.equipmentAuras = {profiles={vampiric=vampiricAura,ebonyMail=ebonyMailAura},
    receiptTtl=2,recentReceiptLimit=256,nativeMinimumDamage=0.001,maxCatchupTicks=4}

-- TEST / NOT FINAL: actual Health loss/gain over actors, including the player.
-- This diagnostic HUD does not own damage or healing calculations.
config.damageNumbers = require('scripts.Requiem.balance_config_damage_numbers')
-- All Frost casting palettes share Frost Cloak; delivery still uses def.effect.
local frostCastingEffect = config.destructionCloaks.spells.requiem_frost_cloak.effect
for id,def in pairs(config.destructionStreams.spells)do
    config.magicCasting.spells[id]={type='channel',animationProfile='boundWeapon',preparationAnimationProfile='boundWeapon',
        channelEmpowered=def.empowerable~=false,prepareTime=def.prepareTime or config.destructionStreams.prepareTime,waitForPreparedAnimation=true,
        vfxEffectId=def.element=='frost' and frostCastingEffect or def.effect,channelInterface='RequiemDetectChannel',
        castBurst=(def.school or 'destruction')~='destruction',
        quickCast={enabled=true},empowered={enabled=def.empowerable~=false,
            requiredPerk=def.empoweredRequiredPerk or 'requiem.destruction.empowered_casting'},
        channel={effectId=id..'_selector',magnitude=1,upkeepPerSecond=def.upkeep or config.destructionStreams.upkeep,
            stream=true,noiseSpellId=def.noiseSpellId,logTag='DestructionStream',mechanicsKey=def.mechanicsKey or 'DestructionStreamMechanics',
            range=def.rangeFeet or config.destructionStreams.rangeFeet,dps=def.dps or config.destructionStreams.dps}}
end
for _,id in ipairs({'requiem_frost_storm','requiem_lightning_storm'}) do
    local profile=config.magicCasting.spells[id]
    profile.animationProfile='masterRitual'
    profile.preparationAnimationProfile='masterRitual'
    profile.masterRitual=true
    profile.requireSpellStance=true
    profile.ritualLockMovementDuringPreparation=id=='requiem_lightning_storm'
    profile.prepareTime=config.destructionStreams.spells[id].prepareTime or config.masterDestruction.ritual.preparationSeconds
    profile.quickCast={enabled=false}
    profile.empowered={enabled=false}
    profile.channelEmpowered=false
    profile.channel.lockMovement=id=='requiem_lightning_storm'
    if id=='requiem_lightning_storm' then
        profile.animationHand='both'
        profile.requireFreeHands=true
    end
end
config.magicCasting.spells.requiem_fire_storm={type='release',animationProfile='masterRitual',
    animationHand='both',requireFreeHands=true,
    masterRitual=true,requireSpellStance=true,ritualLockMovementDuringPreparation=true,
    vfxEffectId='firedamage',prepareTime=config.masterDestruction.ritual.preparationSeconds,
    releaseExecutor='targeted-direct',targetEffect='owned-elemental',ownedNova=true,
    releaseOwnsNoise=true,quickCast={enabled=false},empowered={enabled=false}}
config.magicCasting.spells.requiem_firenova={type='release',animationProfile='default',
    vfxEffectId='firedamage',prepareTime=config.destructionExpert.prepareTime,
    releaseExecutor='targeted-direct',targetEffect='owned-elemental',ownedNova=true,
    releaseOwnsNoise=true,quickCast={enabled=true},
    empowered={enabled=true,requiredPerk='requiem.destruction.empowered_casting',
        magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}
for id,def in pairs(config.destructionProjectiles.spells) do
    config.magicCasting.spells[id]={type='release',animationProfile='boundWeapon',
        vfxEffectId=def.element=='frost' and frostCastingEffect or def.effect,prepareTime=def.prepareTime or config.destructionProjectiles.prepareTime,
        releaseExecutor='targeted-direct',targetEffect='owned-elemental',ownedProjectile=true,
        releaseOwnsNoise=true,quickCast={enabled=true},
        empowered={enabled=true,requiredPerk='requiem.destruction.empowered_casting',
            magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}
end
for id,def in pairs(config.destructionAdept.spells) do
    config.magicCasting.spells[id]={type='release',animationProfile='boundWeapon',
        vfxEffectId=def.element=='frost' and frostCastingEffect or def.effect,prepareTime=config.destructionAdept.prepareTime,
        releaseExecutor='targeted-direct',targetEffect='owned-elemental',ownedProjectile=true,
        releaseOwnsNoise=true,quickCast={enabled=true},
        empowered={enabled=true,requiredPerk='requiem.destruction.empowered_casting',
            magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}
end
for id,def in pairs(config.restorationSun.spells) do
    config.magicCasting.spells[id]={type='release',animationProfile='boundWeapon',
        vfxEffectId=def.effect,prepareTime=config.restorationSun.prepareTime,
        releaseExecutor='targeted-direct',targetEffect='owned-magic',ownedProjectile=true,
        releaseOwnsNoise=true,quickCast={enabled=true},empowered=restorationEmpoweredProfile()}
end
for id,def in pairs(config.destructionCloaks.spells) do
    local exclusiveIds={}
    for otherId in pairs(config.destructionCloaks.spells) do exclusiveIds[#exclusiveIds+1]=otherId end
    config.magicCasting.spells[id]={type='release',animationProfile='default',
        vfxEffectId=def.effect,prepareTime=config.destructionCloaks.prepareTime,
        releaseExecutor='self-buff-direct',releaseInterface='RequiemElementalCloak',
        releaseOwnsNoise=true,castSchool='destruction',exclusiveSpellIds=exclusiveIds,
        directEffects={0,1},
        quickCast={enabled=true},
        empowered={enabled=true,requiredPerk='requiem.destruction.empowered_casting',
            magickaMultiplier=EMPOWERED_MAGICKA_MULTIPLIER}}
end

for category,def in pairs(config.detection.spells) do
    def.spellId='requiem_detect_'..category..'_spell'
    def.effectId='requiem_detect_'..category
    def.channelEffectId=def.effectId..'_channel'
    def.rangeFeet=config.detection.rangeFeet
    def.magickaPerSecond=def.upkeep
    config.magicCasting.spells[def.spellId]={
        type='channel', animationProfile='detect', preparationAnimationProfile='detect',
        prepareTime=config.detection.prepareTime, waitForPreparedAnimation=true,
        vfxEffectId='detectanimal', channelInterface='RequiemDetectChannel',
        quickCast={enabled=true}, empowered={enabled=false},
        channel={effectId=def.channelEffectId,magnitude=def.rangeFeet,upkeepPerSecond=def.upkeep,
            logTag='Detect'..def.key,mechanicsKey='SpellDetectionRange',range=def.rangeFeet},
    }
end
for provider,spellId in pairs({ward='requiem_arcane_ward_1',ward2='requiem_arcane_ward_2',reflect='requiem_shalidors_mirror'})do
    config.magicCasting.spells[spellId]={type='channel',channelProvider=provider,channelEmpowered=true,preparationAnimationProfile='reflect',
        prepareTime=.35,waitForPreparedAnimation=true,quickCast={enabled=true},
        empowered={enabled=true,requiredPerk='requiem.mysticism.empowered_casting'}} -- TEST preparation
end
-- First maintained Illusion slice. All numbers are TEST / NOT FINAL.
config.illusion = {
    enabled=true, sourceGraceSeconds=.5,
    controlCrimeWitnessTimeoutSeconds=1, -- captured actors observe one cast; no later bystanders
    markerDurationSeconds=86400, markerRenewalSeconds=3600,
    damageBreakThreshold=.001,controlRecentSourceLimit=128,
    sleepKnockout={enabled=true}, -- stock engine KO; shared combat reserve defines temporary underflow
    nightmareTickIntervalSeconds=.25, -- TEST accepted sleeping-target damage cadence
    frenzyBehavior={targetRadius=1000,npcEyeHeight=120,creatureEyeHeight=70,targetAimHeight=75}, -- TEST visible-target seed, not effect range
    soundLoop={soundId='requiem_illusion_sound_loop',volume=.6,pitch=1}, -- TEST original Sound sample, victim-local 3D loop
    -- One confirmed owned additive penalty, read by physical contacts and shared vision.
    blindPenalty={effectId='requiem_illusion_blind_penalty',maxPower=100,
        visualDistanceReductionPerPower=.01,nameKey='SpellBlindTargetName',descriptionKey='IllusionBlindPenaltyDescription',
        -- TEST / NOT FINAL: keep the world visible even at full mechanical Blind.
        playerVisual={enabled=true,maxOpacity=.60,powerExponent=.5,fadeInSeconds=.2,fadeOutSeconds=.2}},
    controls={requiem_illusion_calm_touch={
        kind='calm',family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=10,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=20,wardPower=20,preparationSeconds=.35,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=100,breakOnDamage=true,
        humanoidEffectId='calmhumanoid',creatureEffectId='calmcreature',
        vfxEffectId='calmhumanoid',normalMechanicsKey='IllusionCalmNormalMechanics',
        empoweredMechanicsKey='IllusionCalmEmpoweredMechanics',
        resistanceMechanicsKey='IllusionCalmResistanceMechanics',
        experienceMechanicsKey='IllusionControlExperience',tooltipPrefix='requiemCalm',
        resistedMessage='IllusionControlResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_calm_touch_selector',
        humanoidPayloadId='requiem_illusion_calm_touch_humanoid',
        creaturePayloadId='requiem_illusion_calm_touch_creature',
        nameKey='SpellCalmTouchName',descriptionKey='SpellCalmTouchDescription',
    },requiem_illusion_charm_touch={
        kind='charm',slot='charm',npcOnly=true,onlyOutOfCombat=true,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=60,
        baseCost=30,wardPower=30,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,inertPayload=true,
        humanoidEffectId='requiem_illusion_charm_lifetime',templateEffectId='charm',
        vfxEffectId='charm',normalMechanicsKey='IllusionCharmNormalMechanics',
        empoweredMechanicsKey='IllusionCharmEmpoweredMechanics',
        scalingMechanicsKey='IllusionCharmScalingMechanics',
        resistanceMechanicsKey='IllusionCharmResistanceMechanics',
        experienceMechanicsKey='IllusionCharmExperience',tooltipPrefix='requiemCharm',
        scopeMechanicsKey='IllusionCharmScopeMechanics',
        resistedMessage='IllusionCharmResisted',strongerMessage='IllusionCharmStrongerActive',
        invalidCategoryMessage='IllusionCharmNpcOnly',outOfCombatMessage='IllusionCharmInCombat',
        markerEffectId='requiem_illusion_charm_lifetime',markerHasMagnitude=false,
        humanoidPayloadId='requiem_illusion_charm_touch_humanoid',
        nameKey='SpellCharmTouchName',descriptionKey='SpellCharmTouchDescription',
    },requiem_illusion_blind_target={
        kind='blind',slot='blind',fixedPower=true,
        delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='vision',familyPerkKey='visual_manipulation',
        requiredEmpowerPerk='requiem.illusion.visual_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=20,
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,inertPayload=true,
        humanoidEffectId='requiem_illusion_blind_lifetime',creatureEffectId='requiem_illusion_blind_lifetime',
        templateEffectId='blind',vfxEffectId='blind',normalMechanicsKey='IllusionBlindNormalMechanics',
        empoweredMechanicsKey='IllusionBlindEmpoweredMechanics',
        scalingMechanicsKey='IllusionBlindScalingMechanics',
        resistanceMechanicsKey='IllusionBlindResistanceMechanics',
        experienceMechanicsKey='IllusionBlindExperience',tooltipPrefix='requiemBlind',
        scopeMechanicsKey='IllusionBlindScopeMechanics',
        resistedMessage='IllusionBlindResisted',strongerMessage='IllusionBlindStrongerActive',
        markerEffectId='requiem_illusion_blind_lifetime',markerHasMagnitude=false,
        humanoidPayloadId='requiem_illusion_blind_target_humanoid',
        creaturePayloadId='requiem_illusion_blind_target_creature',
        nameKey='SpellBlindTargetName',descriptionKey='SpellBlindTargetDescription',
    },requiem_illusion_sound_target={
        kind='sound',slot='sound',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='hearing',familyPerkKey='acoustic_manipulation',
        requiredEmpowerPerk='requiem.illusion.acoustic_manipulation',
        basePower=50,empoweredPowerMultiplier=2,durationSeconds=20, -- additional preparation time percent; no target level ceiling
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,inertPayload=true,
        humanoidEffectId='requiem_illusion_sound_lifetime',creatureEffectId='requiem_illusion_sound_lifetime',
        templateEffectId='sound',vfxEffectId='sound',normalMechanicsKey='IllusionSoundNormalMechanics',
        empoweredMechanicsKey='IllusionSoundEmpoweredMechanics',
        scalingMechanicsKey='IllusionSoundScalingMechanics',
        resistanceMechanicsKey='IllusionSoundResistanceMechanics',
        experienceMechanicsKey='IllusionSoundExperience',tooltipPrefix='requiemSound',
        scopeMechanicsKey='IllusionSoundScopeMechanics',
        resistedMessage='IllusionSoundResisted',strongerMessage='IllusionSoundStrongerActive',
        markerEffectId='requiem_illusion_sound_lifetime',markerHasMagnitude=false,
        humanoidPayloadId='requiem_illusion_sound_target_humanoid',
        creaturePayloadId='requiem_illusion_sound_target_creature',
        nameKey='SpellSoundTargetName',descriptionKey='SpellSoundTargetDescription',
    },requiem_illusion_silence_target={
        kind='silence',slot='silence',durationScaling=true,
        delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='hearing',familyPerkKey='acoustic_manipulation',
        requiredEmpowerPerk='requiem.illusion.acoustic_manipulation',
        basePower=1, -- technical transport value; no target level ceiling
        durationSeconds=5,maxDurationSeconds=20,empoweredDurationMultiplier=2,
        baseCost=75,wardPower=75,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,
        humanoidEffectId='silence',creatureEffectId='silence',
        vfxEffectId='silence',normalMechanicsKey='IllusionSilenceNormalMechanics',
        empoweredMechanicsKey='IllusionSilenceEmpoweredMechanics',
        scalingMechanicsKey='IllusionSilenceScalingMechanics',
        resistanceMechanicsKey='IllusionSilenceResistanceMechanics',
        experienceMechanicsKey='IllusionSilenceExperience',tooltipPrefix='requiemSilence',
        scopeMechanicsKey='IllusionSilenceScopeMechanics',
        resistedMessage='IllusionSilenceResisted',strongerMessage='IllusionSilenceStrongerActive',
        markerEffectId='requiem_illusion_silence_target_selector',markerHasMagnitude=false,
        humanoidPayloadId='requiem_illusion_silence_target_humanoid',
        creaturePayloadId='requiem_illusion_silence_target_creature',
        nameKey='SpellSilenceTargetName',descriptionKey='SpellSilenceTargetDescription',
    },requiem_illusion_calm_target={
        kind='calm',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=100,breakOnDamage=true,
        humanoidEffectId='calmhumanoid',creatureEffectId='calmcreature',
        vfxEffectId='calmhumanoid',normalMechanicsKey='IllusionCalmNormalMechanics',
        empoweredMechanicsKey='IllusionCalmEmpoweredMechanics',
        resistanceMechanicsKey='IllusionCalmResistanceMechanics',
        experienceMechanicsKey='IllusionControlExperience',tooltipPrefix='requiemCalmTarget',
        resistedMessage='IllusionControlResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_calm_target_selector',
        humanoidPayloadId='requiem_illusion_calm_target_humanoid',
        creaturePayloadId='requiem_illusion_calm_target_creature',
        nameKey='SpellCalmTargetName',descriptionKey='SpellCalmTargetDescription',
    },requiem_illusion_calm_mass={
        kind='calm',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        impactArea=true,radiusFeet=20,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=30,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=75,wardPower=75,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=100,breakOnDamage=true,
        humanoidEffectId='calmhumanoid',creatureEffectId='calmcreature',
        vfxEffectId='calmhumanoid',normalMechanicsKey='IllusionCalmNormalMechanics',
        empoweredMechanicsKey='IllusionCalmEmpoweredMechanics',
        resistanceMechanicsKey='IllusionCalmResistanceMechanics',
        experienceMechanicsKey='IllusionCalmMassExperience',tooltipPrefix='requiemCalmMass',
        scopeMechanicsKey='IllusionControlAreaScopeMechanics',
        resistedMessage='IllusionControlResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_calm_mass_selector',
        humanoidPayloadId='requiem_illusion_calm_mass_humanoid',
        creaturePayloadId='requiem_illusion_calm_mass_creature',
        nameKey='SpellCalmMassName',descriptionKey='SpellCalmMassDescription',
    },requiem_illusion_fear_touch={
        kind='fear',family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=10,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=20,wardPower=20,preparationSeconds=.35,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1000,breakOnDamage=false, -- TEST engine flee rating; separate from level ceiling
        humanoidEffectId='demoralizehumanoid',creatureEffectId='demoralizecreature',
        vfxEffectId='demoralizehumanoid',normalMechanicsKey='IllusionFearNormalMechanics',
        empoweredMechanicsKey='IllusionFearEmpoweredMechanics',
        resistanceMechanicsKey='IllusionFearResistanceMechanics',
        experienceMechanicsKey='IllusionFearExperience',tooltipPrefix='requiemFear',
        resistedMessage='IllusionFearResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_fear_touch_selector',
        humanoidPayloadId='requiem_illusion_fear_touch_humanoid',
        creaturePayloadId='requiem_illusion_fear_touch_creature',
        nameKey='SpellFearTouchName',descriptionKey='SpellFearTouchDescription',
    },requiem_illusion_fear_target={
        kind='fear',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1000,breakOnDamage=false, -- TEST engine flee rating; separate from level ceiling
        humanoidEffectId='demoralizehumanoid',creatureEffectId='demoralizecreature',
        vfxEffectId='demoralizehumanoid',normalMechanicsKey='IllusionFearNormalMechanics',
        empoweredMechanicsKey='IllusionFearEmpoweredMechanics',
        resistanceMechanicsKey='IllusionFearResistanceMechanics',
        experienceMechanicsKey='IllusionFearExperience',tooltipPrefix='requiemFearTarget',
        resistedMessage='IllusionFearResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_fear_target_selector',
        humanoidPayloadId='requiem_illusion_fear_target_humanoid',
        creaturePayloadId='requiem_illusion_fear_target_creature',
        nameKey='SpellFearTargetName',descriptionKey='SpellFearTargetDescription',
    },requiem_illusion_fear_mass={
        kind='fear',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        impactArea=true,radiusFeet=20,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=30,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=75,wardPower=75,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1000,breakOnDamage=false, -- TEST engine flee rating; separate from level ceiling
        humanoidEffectId='demoralizehumanoid',creatureEffectId='demoralizecreature',
        vfxEffectId='demoralizehumanoid',normalMechanicsKey='IllusionFearNormalMechanics',
        empoweredMechanicsKey='IllusionFearEmpoweredMechanics',
        resistanceMechanicsKey='IllusionFearResistanceMechanics',
        experienceMechanicsKey='IllusionFearMassExperience',tooltipPrefix='requiemFearMass',
        scopeMechanicsKey='IllusionControlAreaScopeMechanics',
        resistedMessage='IllusionFearResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_fear_mass_selector',
        humanoidPayloadId='requiem_illusion_fear_mass_humanoid',
        creaturePayloadId='requiem_illusion_fear_mass_creature',
        nameKey='SpellFearMassName',descriptionKey='SpellFearMassDescription',
    },requiem_illusion_frenzy_target={
        kind='frenzy',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='mind',familyPerkKey='mind_manipulation',
        requiredEmpowerPerk='requiem.illusion.mind_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1000,breakOnDamage=false, -- TEST engine Fight modifier; separate from level ceiling
        humanoidEffectId='frenzyhumanoid',creatureEffectId='frenzycreature',
        vfxEffectId='frenzyhumanoid',normalMechanicsKey='IllusionFrenzyNormalMechanics',
        empoweredMechanicsKey='IllusionFrenzyEmpoweredMechanics',
        resistanceMechanicsKey='IllusionFrenzyResistanceMechanics',
        experienceMechanicsKey='IllusionFrenzyExperience',tooltipPrefix='requiemFrenzyTarget',
        resistedMessage='IllusionFrenzyResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_frenzy_target_selector',
        humanoidPayloadId='requiem_illusion_frenzy_target_humanoid',
        creaturePayloadId='requiem_illusion_frenzy_target_creature',
        nameKey='SpellFrenzyTargetName',descriptionKey='SpellFrenzyTargetDescription',
    },requiem_illusion_frenzy_mass={
        kind='frenzy',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        impactArea=true,radiusFeet=20,
        family='mind',familyPerkKey='mind_manipulation',
        requiredEmpowerPerk='requiem.illusion.mind_manipulation',
        basePower=30,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=75,wardPower=75,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1000,breakOnDamage=false, -- TEST engine Fight modifier; separate from level ceiling
        humanoidEffectId='frenzyhumanoid',creatureEffectId='frenzycreature',
        vfxEffectId='frenzyhumanoid',normalMechanicsKey='IllusionFrenzyNormalMechanics',
        empoweredMechanicsKey='IllusionFrenzyEmpoweredMechanics',
        resistanceMechanicsKey='IllusionFrenzyResistanceMechanics',
        experienceMechanicsKey='IllusionFrenzyMassExperience',tooltipPrefix='requiemFrenzyMass',
        scopeMechanicsKey='IllusionControlAreaScopeMechanics',
        resistedMessage='IllusionFrenzyResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_frenzy_mass_selector',
        humanoidPayloadId='requiem_illusion_frenzy_mass_humanoid',
        creaturePayloadId='requiem_illusion_frenzy_mass_creature',
        nameKey='SpellFrenzyMassName',descriptionKey='SpellFrenzyMassDescription',
    },requiem_illusion_sleep_touch={
        kind='sleep',onlyOutOfCombat=true,
        family='mind',familyPerkKey='mind_manipulation',
        requiredEmpowerPerk='requiem.illusion.mind_manipulation',
        basePower=20,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=35,wardPower=35,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,nativeKnockout=true,
        humanoidEffectId='paralyze',creatureEffectId='paralyze',
        vfxEffectId='paralyze',normalMechanicsKey='IllusionSleepNormalMechanics',
        empoweredMechanicsKey='IllusionSleepEmpoweredMechanics',
        resistanceMechanicsKey='IllusionSleepResistanceMechanics',
        experienceMechanicsKey='IllusionSleepExperience',tooltipPrefix='requiemSleepTouch',
        resistedMessage='IllusionSleepResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_sleep_touch_selector',
        humanoidPayloadId='requiem_illusion_sleep_touch_humanoid',
        creaturePayloadId='requiem_illusion_sleep_touch_creature',
        nameKey='SpellSleepTouchName',descriptionKey='SpellSleepTouchDescription',
    },requiem_illusion_sleep_target={
        kind='sleep',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        onlyOutOfCombat=true,family='mind',familyPerkKey='mind_manipulation',
        requiredEmpowerPerk='requiem.illusion.mind_manipulation',
        basePower=30,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=50,wardPower=50,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,nativeKnockout=true,
        humanoidEffectId='paralyze',creatureEffectId='paralyze',
        vfxEffectId='paralyze',normalMechanicsKey='IllusionSleepNormalMechanics',
        empoweredMechanicsKey='IllusionSleepEmpoweredMechanics',
        resistanceMechanicsKey='IllusionSleepResistanceMechanics',
        experienceMechanicsKey='IllusionSleepExperience',tooltipPrefix='requiemSleepTarget',
        resistedMessage='IllusionSleepTargetResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_sleep_target_selector',
        humanoidPayloadId='requiem_illusion_sleep_target_humanoid',
        creaturePayloadId='requiem_illusion_sleep_target_creature',
        nameKey='SpellSleepTargetName',descriptionKey='SpellSleepTargetDescription',
    },requiem_illusion_sleep_mass={
        kind='sleep',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        impactArea=true,radiusFeet=20,onlyOutOfCombat=true,
        family='mind',familyPerkKey='mind_manipulation',
        requiredEmpowerPerk='requiem.illusion.mind_manipulation',
        basePower=30,empoweredPowerMultiplier=2,durationSeconds=30,
        baseCost=100,wardPower=100,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,nativeKnockout=true,
        humanoidEffectId='paralyze',creatureEffectId='paralyze',
        vfxEffectId='paralyze',normalMechanicsKey='IllusionSleepNormalMechanics',
        empoweredMechanicsKey='IllusionSleepEmpoweredMechanics',
        resistanceMechanicsKey='IllusionSleepResistanceMechanics',
        experienceMechanicsKey='IllusionSleepMassExperience',tooltipPrefix='requiemSleepMass',
        scopeMechanicsKey='IllusionControlAreaScopeMechanics',
        resistedMessage='IllusionSleepTargetResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_sleep_mass_selector',
        humanoidPayloadId='requiem_illusion_sleep_mass_humanoid',
        creaturePayloadId='requiem_illusion_sleep_mass_creature',
        nameKey='SpellSleepMassName',descriptionKey='SpellSleepMassDescription',
    },requiem_illusion_nightmare={
        kind='nightmare',slot='nightmare',delivery='projectile',projectileSpeedMultiplier=1.5,
        projectileAim='reticle',projectileCommitOnLaunch=true,deferTargetCost=true,
        family='pain',familyPerkKey='pain_and_suffering',
        requiredEmpowerPerk='requiem.illusion.pain_and_suffering',
        basePower=5,empoweredPowerMultiplier=2,durationSeconds=15, -- TEST real Health damage/s; no level ceiling
        baseCost=75,wardPower=75,preparationSeconds=.5,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=1,breakOnDamage=false,inertPayload=true,
        humanoidEffectId='damagehealth',creatureEffectId='damagehealth',
        vfxEffectId='damagehealth',normalMechanicsKey='IllusionNightmareNormalMechanics',
        empoweredMechanicsKey='IllusionNightmareEmpoweredMechanics',
        scalingMechanicsKey='IllusionPainScalingMechanics',
        resistanceMechanicsKey='IllusionNightmareResistanceMechanics',
        experienceMechanicsKey='IllusionNightmareExperience',tooltipPrefix='requiemNightmare',
        scopeMechanicsKey='IllusionNightmareScopeMechanics',
        resistedMessage='IllusionNightmareResisted',strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_nightmare_selector',
        humanoidPayloadId='requiem_illusion_nightmare_humanoid',
        creaturePayloadId='requiem_illusion_nightmare_creature',
        nameKey='SpellNightmareName',descriptionKey='SpellNightmareDescription',
    },requiem_illusion_courage_touch={
        kind='courage',slot='courage',durationScaling=true,
        family='emotions',familyPerkKey='emotional_manipulation',
        requiredEmpowerPerk='requiem.illusion.emotional_manipulation',
        basePower=1, -- technical transport value; no level ceiling or scalable immunity
        durationSeconds=30,maxDurationSeconds=120,empoweredDurationMultiplier=2,
        baseCost=20,wardPower=0,preparationSeconds=.35,empoweredCostMultiplier=1.5,
        xpPerSecond=.1,nativeMagnitude=2000,breakOnDamage=false, -- TEST native Rally, not a power comparison
        humanoidEffectId='rallyhumanoid',creatureEffectId='rallycreature',
        vfxEffectId='rallyhumanoid',normalMechanicsKey='IllusionCourageNormalMechanics',
        empoweredMechanicsKey='IllusionCourageEmpoweredMechanics',
        resistanceMechanicsKey='IllusionCourageResistanceMechanics',
        experienceMechanicsKey='IllusionCourageExperience',tooltipPrefix='requiemCourage',
        strongerMessage='IllusionControlStrongerActive',
        markerEffectId='requiem_illusion_courage_touch_selector',
        humanoidPayloadId='requiem_illusion_courage_touch_humanoid',
        creaturePayloadId='requiem_illusion_courage_touch_creature',
        nameKey='SpellCourageTouchName',descriptionKey='SpellCourageTouchDescription',
    }},
    spells={requiem_illusion_night_eye={
        effectId='nighteye', normalMagnitude=50, empoweredMagnitude=100,
        activationCost=0, preparationSeconds=.35,
        baseUpkeepPerSecond=1, empoweredUpkeepMultiplier=1.5,
        xpPerSecond=.1, requiredEmpowerPerk='requiem.illusion.visual_manipulation',
        family='vision', familyPerkKey='visual_manipulation', nameKey='SpellNightEyeName',
        normalMechanicsKey='IllusionNightEyeNormalMechanics',
        empoweredMechanicsKey='IllusionNightEyeEmpoweredMechanics',
        scalingMechanicsKey='IllusionVisionScalingMechanics',
        tooltipPrefix='requiemNightEye',
    },requiem_illusion_muffle={
        effectId='requiem_muffle',vfxEffectId='chameleon',
        normalMagnitude=50,empoweredMagnitude=100,
        activationCost=0,preparationSeconds=.35,
        baseUpkeepPerSecond=1,empoweredUpkeepMultiplier=1.5,xpPerSecond=.1,
        requiredEmpowerPerk='requiem.illusion.acoustic_manipulation',
        family='hearing',familyPerkKey='acoustic_manipulation',nameKey='MuffleSpellName',
        normalMechanicsKey='IllusionMuffleNormalMechanics',
        empoweredMechanicsKey='IllusionMuffleEmpoweredMechanics',
        scalingMechanicsKey='IllusionHearingScalingMechanics',
        tooltipPrefix='requiemMuffle',scopeMechanicsKey='IllusionMuffleScopeMechanics',
    },requiem_illusion_blur={
        effectId='requiem_blur',vfxEffectId='sanctuary',
        normalMagnitude=20,empoweredMagnitude=40,
        activationCost=0,preparationSeconds=.35,
        baseUpkeepPerSecond=2,empoweredUpkeepMultiplier=1.5,xpPerSecond=.1,
        requiredEmpowerPerk='requiem.illusion.visual_manipulation',
        family='vision',familyPerkKey='visual_manipulation',nameKey='SpellBlurName',
        normalMechanicsKey='IllusionBlurNormalMechanics',
        empoweredMechanicsKey='IllusionBlurEmpoweredMechanics',
        scalingMechanicsKey='IllusionVisionScalingMechanics',
        tooltipPrefix='requiemBlur',scopeMechanicsKey='IllusionBlurScopeMechanics',
    },requiem_illusion_invisibility={
        effectId='chameleon',normalMagnitude=74,canEmpower=false,capNativeMagnitude=true,
        concealment=true,breakOnAttack=true,breakOnInteraction=true,
        activationCost=0,preparationSeconds=.35,
        baseUpkeepPerSecond=3,xpPerSecond=.1,
        family='vision',familyPerkKey='visual_manipulation',
        nameKey='SpellIllusionInvisibilityName',
        normalMechanicsKey='IllusionInvisibilityNormalMechanics',
        scalingMechanicsKey='IllusionVisionScalingMechanics',
        tooltipPrefix='requiemInvisibility',scopeMechanicsKey='IllusionInvisibilityScopeMechanics',
    }},
}
-- Blindness affects the attacker, but contributes to the defender's existing
-- single physical Avoidance roll. It never enters native Blind accuracy.
config.combat.avoidance.blind={enabled=true,effectId=config.illusion.blindPenalty.effectId,
    chancePerMagnitude=.01,stackGroup='illusion-blind',stackMode='max'}
config.perks.illusion = {
    enabled=true, masteryCostMultiplier=.45,
    novice={minimumBaseSkill=0}, apprentice={minimumBaseSkill=25},adept={minimumBaseSkill=50},
    expert={minimumBaseSkill=75},
    visual_manipulation={minimumBaseSkill=25,upkeepReductionAtSkill100=.25,scalingSkillCap=100},
    acoustic_manipulation={minimumBaseSkill=25,upkeepReductionAtSkill100=.25,durationBonusAtSkill100=1,powerBonusAtSkill100=1,scalingSkillCap=100},
    emotional_manipulation={minimumBaseSkill=25,powerBonusAtSkill100=1,scalingSkillCap=100},
    mind_manipulation={minimumBaseSkill=50,powerBonusAtSkill100=1,scalingSkillCap=100},
    pain_and_suffering={minimumBaseSkill=50,powerBonusAtSkill100=1,scalingSkillCap=100},
}
for id,def in pairs(config.illusion.spells) do
    config.magicCasting.spells[id]={
        type='release',animationProfile='default',vfxEffectId=def.vfxEffectId or def.effectId,
        prepareTime=def.preparationSeconds,releaseExecutor='self-buff-direct',
        releaseInterface='RequiemMaintainedSelfBuff',managedSelfBuff=true,
        releaseOwnsNoise=true,castSchool='illusion',directBaseCost=true,
        quickCast={enabled=true},
        empowered={enabled=def.canEmpower~=false,requiredPerk=def.requiredEmpowerPerk,
            magickaMultiplier=def.empoweredUpkeepMultiplier},
    }
end
for id,def in pairs(config.illusion.controls) do
    def.excludesPlayer=def.kind=='calm' or def.kind=='fear' or def.kind=='frenzy'
    if def.kind=='courage' then
        def.playerPayloadId=id..'_player'
    end
    config.magicCasting.spells[id]={
        type='release',animationProfile='boundWeapon',vfxEffectId=def.vfxEffectId,
        prepareTime=def.preparationSeconds,releaseExecutor='targeted-direct',
        targetEffect='mental-control',delivery=def.delivery or 'touch',releaseOwnsNoise=true,
        projectileSpeedMultiplier=def.projectileSpeedMultiplier,projectileAim=def.projectileAim,
        projectileCommitOnLaunch=def.projectileCommitOnLaunch==true,deferTargetCost=def.deferTargetCost==true,
        impactArea=def.impactArea==true,radiusFeet=def.radiusFeet,
        invalidTargetMessage='TargetedSpellActorRequired',
        invalidCategoryMessage=def.invalidCategoryMessage or 'IllusionControlLivingOnly',outOfRangeMessage='IllusionControlOutOfRange',
        resultReasonMessages={resisted=def.resistedMessage,absorbed='IllusionControlAbsorbed',
            ['stronger-active']=def.strongerMessage,['ward-blocked']='IllusionControlWardBlocked',
            ['courage-protected']='IllusionFearCourageProtected',
            ['target-in-combat']=def.outOfCombatMessage or 'IllusionSleepInCombat',
            ['not-sleeping']='IllusionNightmareSleepingRequired'},
        castSchool='illusion',effectTimeXp=true,quickCast={enabled=true},
        empowered={enabled=true,requiredPerk=def.requiredEmpowerPerk,
            magickaMultiplier=def.empoweredCostMultiplier},
    }
end
-- Approved original Morrowind staff roster. Charges and multipliers are TEST / NOT FINAL.
-- Spell executors and native weapon identities remain shared with ordinary gameplay.
config.staffTest.rosterDefaults={maxCharge=2400,chargeCost=60,chargePerSecond=30,tickSeconds=0.10,
    emissionOrigin={firstPerson={forward=55,right=-7.5,down=-4},thirdPerson={forward=65,right=0,down=0}}}
config.staffTest.roster={
    {key='wooden_war',recordId='wooden staff of war',spellId='requiem_icewind',maxCharge=600,kind='channel'},
    {key='wooden_chastening',recordId='wooden staff of chastening',spellId='requiem_alt_burden',maxCharge=600},
    {key='wooden_peace',recordId='wooden staff of peace',spellId='requiem_illusion_calm_touch',maxCharge=600},
    {key='wooden_shaming',recordId='wooden staff of shaming',spellId='requiem_illusion_fear_touch',maxCharge=600},
    {key='wooden_divine',recordId='wooden staff of divine',spellId='requiem_rest_sunfire',maxCharge=600,damageMultiplier=0.5,descriptionKey='StaffWeakerSunDescription'},
    {key='steel_war',recordId='steel staff of war',spellId='requiem_fireball',maxCharge=1200},
    {key='steel_chastening',recordId='steel staff of chastening',spellId='requiem_illusion_sleep_target',maxCharge=1200},
    {key='steel_peace',recordId='steel staff of peace',spellId='requiem_illusion_calm_target',maxCharge=1200},
    {key='steel_shaming',recordId='steel staff of shaming',spellId='requiem_illusion_fear_target',maxCharge=1200},
    {key='steel_divine',recordId='steel staff of divine judgement',spellId='requiem_rest_sunfire',maxCharge=1200},
    {key='silver_war',recordId='silver staff of war',spellId='requiem_chain_lightning',maxCharge=1800},
    {key='silver_chastening',recordId='silver staff of chastening',spellId='requiem_illusion_sleep_mass',maxCharge=1800},
    {key='silver_peace',recordId='silver staff of peace',spellId='requiem_illusion_calm_mass',maxCharge=1800},
    {key='silver_shaming',recordId='silver staff of shaming',spellId='requiem_illusion_fear_mass',maxCharge=1800},
    {key='silver_divine',recordId='divine judgement silver staff',spellId='requiem_rest_sunburst',maxCharge=1800},
    {key='boethiah',recordId='boethiah\'s walking stick',spellId='requiem_conj_summon_dremora',kind='spell',targetSelf=true},
    {key='llotis',recordId='crosierstllothis',spellId='requiem_rest_healing_aura_2',kind='spell',targetSelf=true},
    {key='felen',recordId='ebony staff caper',spellId='requiem_iceshock',kind='channel',chargePerSecond=60},
    -- Sustained flight needs enough prepaid time for the GLOBAL round trip and
    -- uneven frames. Keep the same charge/second; each receipt pays for 0.5s.
    {key='wizard',recordId='ebony wizard\'s staff',spellId='requiem_alt_levitation',kind='channel',targetSelf=true,prefetchPayment=true,tickSeconds=0.5},
    {key='marion',recordId='ebony_staff_tges',spellId='requiem_lightning_ray',kind='channel',chargePerSecond=60},
    {key='trebonius',recordId='ebony_staff_trebonius',spellId='requiem_fireball',extraSpellIds={'requiem_chain_lightning'},chargeCost=120,effectNameKey='StaffTreboniusEffectName',descriptionKey='StaffTreboniusDescription'},
    {key='herder',recordId='herder_crook',spellId='requiem_illusion_calm_mass',animalsOnly=true,descriptionKey='StaffHerderDescription'},
    {key='light',recordId='light staff',spellId='requiem_alt_light',kind='spell',targetSelf=true},
    {key='peacemaker',recordId='peacemaker',spellId='requiem_illusion_sleep_mass',powerMultiplier=2,chargeCost=120,descriptionKey='StaffPeacemakerDescription'},
    {key='hunger',recordId='silver staff of hunger',spellId='requiem_staff_soultrap',school='mysticism',markerTemplate='soultrap',effectNameKey='StaffSoultrapEffectName',descriptionKey='StaffSoultrapDescription'},
    {key='reckoning',recordId='silver staff of reckoning',spellId='requiem_lightning_strike'},
    {key='dawn',recordId='silver_staff_dawn_uniq',spellId='requiem_rest_sunburst',damageMultiplier=2,chargeCost=120,descriptionKey='StaffDawnDescription'},
    {key='forefathers',recordId='staff of the forefathers',spellId='requiem_conj_summon_ancestral_ghost',kind='spell',targetSelf=true,durationMultiplier=2,descriptionKey='StaffForefathersDescription'},
    {key='llevule',recordId='staff_of_llevule',spellId='requiem_lightning_jolt'},
    {key='ancestors',recordId='steel staff of the ancestors',spellId='requiem_conj_summon_ancestral_ghost',kind='spell',targetSelf=true},
    {key='wisdom',recordId='steelstaffancestors_ttsa',spellId='requiem_conj_summon_bonelord',kind='spell',targetSelf=true},
    {key='hellfire',recordId='we_hellfirestaff',spellId='requiem_fireshock',kind='channel',chargePerSecond=60},
}
for _,profile in ipairs(config.staffTest.roster) do
    local defaults=config.staffTest.rosterDefaults
    profile.kind=profile.kind or 'release'
    profile.maxCharge=profile.maxCharge or defaults.maxCharge
    if profile.kind=='channel' then
        profile.tickSeconds=profile.tickSeconds or defaults.tickSeconds
        profile.chargePerSecond=profile.chargePerSecond or defaults.chargePerSecond
        profile.chargeCost=profile.chargePerSecond*profile.tickSeconds
        profile.emissionOrigin=defaults.emissionOrigin
    else profile.chargeCost=profile.chargeCost or defaults.chargeCost end
    profile.enchantmentId='requiem_staff_'..profile.key..'_enchantment'
    profile.markerEffectId='requiem_staff_'..profile.key..'_marker'
    if profile.targetSelf then profile.animation=staffSelfAnimation end
    profile.descriptionKey=profile.descriptionKey or
        (profile.kind=='channel' and 'StaffRosterChannelDescription' or 'StaffRosterReleaseDescription')
end
-- Soultrap keeps the engine's soul/gem capture. Only delivery and magic defenses
-- use the existing owned bolt/Ward resolver; this private spell is not learnable.
config.staffTest.soultrap={spellId='requiem_staff_soultrap',payloadId='requiem_staff_soultrap_payload',
    durationSeconds=60,wardPower=20,speed=3200}
config.magicCasting.spells.requiem_staff_soultrap={type='release',releaseExecutor='targeted-direct',
    ownedProjectile=true,vfxEffectId='soultrap',quickCast={enabled=false},empowered={enabled=false}}
config.destructionAdept.spells.requiem_staff_soultrap={delivery='single',damageType='utility',
    effect='soultrap',nativePayload=config.staffTest.soultrap.payloadId,
    resistance='resistmagicka',weakness='weaknesstomagicka',
    healthElemental=config.staffTest.soultrap.wardPower,speed=config.staffTest.soultrap.speed,
    visualScale=1,preserveVfxTextures=true,preserveHitTextures=true}

-- Price-only enrollment reuses the existing canonical equipment value layer;
-- it does not grant unique/artifact damage or weight to these ordinary sources.
for _,profile in ipairs(config.staffTest.boundWeaponItems) do
    config.economy.weaponUniqueBalance.overrides[profile.recordId]={value=profile.value}
end

-- Hunter's Spear and Sunder reuse Volendrung's intrinsic physical Impact
-- exception, independently from any paid magic. Ordinary Impact/Power/perk/
-- immunity rules stay in the same owner; link reviewed identities/shared values.
do
    local artifacts=config.combat.impact.artifactWeapons
    local force=assert(artifacts.volendrung)
    local hunter=reviewedUniqueMelee.byKey.hunterspear
    artifacts.hunterspear={recordId=hunter.recordId,descriptionKey=hunter.descriptionKey,
        staggerForceMultiplier=force.staggerForceMultiplier,
        knockdownForceMultiplier=force.knockdownForceMultiplier}
    local sunder=reviewedUniqueMelee.byKey.sunder
    artifacts.sunder={recordId=sunder.recordId,descriptionKey=sunder.descriptionKey,
        staggerForceMultiplier=force.staggerForceMultiplier,
        knockdownForceMultiplier=force.knockdownForceMultiplier}
end

-- Reusable, opt-in quest fist duels. No scan or combat rule outside a session.
config.questDuels = {
    enabled=true, checkIntervalSeconds=0.10, handshakeTimeoutSeconds=5.0,
    damageLedgerFrames=2,
    endingTimeoutSeconds=5.0, outcomeTimeoutSeconds=2.0,
    postDuelGraceSeconds=2.0,
    outcomeHealthToleranceRatio=0.01, minimumHealth=1.0, surrenderHealthRatio=0.20,
    allowedTemporaryPrefixes={'requiem_food_', 'rq_food_', 'rq_intox_'},
    profiles={garding={questId='hh_berosupport',questStage=50,winStage=70,
        opponentRecordId='garding',cellName='Vivec, St. Olms Haunted Manor',
        requestGlobal='req_garding_duel_request',resultGlobal='req_garding_duel_result',
        surrenderHealthRatio=0.20,minimumHealth=1.0}},
}

-- Victim-local, weapon-only quest kills. No actor stats or damage are changed.
config.questWeaponChallenges = {
    enabled=true, hitCommitUpdates=3, reportRetrySeconds=0.5,
    journalConfirmationSeconds=2.0, healthTolerance=0.001,
    nativeDamageEffects={damagehealth=true,drainhealth=true,absorbhealth=true,
        damagefatigue=true,drainfatigue=true,absorbfatigue=true,
        damagemagicka=true,drainmagicka=true,absorbmagicka=true,
        firedamage=true,frostdamage=true,shockdamage=true,poison=true,sundamage=true},
    profiles={forkNetch={questId='da_sheogorath',minimumStage=10,resultStage=55,
        successStage=60,failureStage=55,targetRecordId='netch_giant_unique',
        weaponRecordId='fork_horripilation_unique'}},
}

config.itemWorldSummary=itemWorldSummary
return config
