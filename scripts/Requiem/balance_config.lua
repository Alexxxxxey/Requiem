-- Requiem internal balance configuration.
--
-- This is intentionally NOT a user-facing settings file. Values that we may
-- want to rebalance during development should live here instead of being
-- scattered through gameplay/UI scripts.

return {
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
        colorR = 0.82,
        colorG = 0.28,
        colorB = 1.00,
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
            -- Gold point. Shift left if the same host also contains another detected type.
            colorR = 1.00,
            colorG = 0.78,
            colorB = 0.18,
            screenOffsetXRel = -0.010,
        },
        enchantment = {
            effectId = 'requiem_detect_enchantment',
            channelEffectId = 'requiem_detect_enchantment_channel',
            spellId = 'requiem_detect_enchantment_spell',
            abilityId = 'detect_enchantment',
            abilitySpellId = 'requiem_ability_detect_enchantment',
            rangeFeet = 150.0,
            magickaPerSecond = 4.0,
            -- Cyan point. Shift right if the same host also contains another detected type.
            colorR = 0.20,
            colorG = 0.82,
            colorB = 1.00,
            screenOffsetXRel = 0.010,
        },
        container = {
            effectId = 'requiem_detect_container',
            channelEffectId = 'requiem_detect_container_channel',
            spellId = 'requiem_detect_container_spell',
            abilityId = 'detect_container',
            abilitySpellId = 'requiem_ability_detect_container',
            rangeFeet = 150.0,
            magickaPerSecond = 3.0,
            -- Green point. Marks actual Container objects regardless of contents.
            colorR = 0.30,
            colorG = 1.00,
            colorB = 0.42,
            screenOffsetXRel = 0.000,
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
    -- NPC crafting/enchanting services. The current MVP intentionally uses
    -- player-supplied materials/soul gems but does not yet require NPC perks or
    -- tools. Those capability checks can be added later without changing prices.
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
            requireNpcPerks = false, -- TODO: enable after NPC enchanting-capability profiles are implemented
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
        enabled = true,
        debugLogging = true,
        -- v0.96z81j: temporary first-pass power conversion. UI/transactions are
        -- final enough to test; these values are deliberately centralized so the
        -- enchantment balance can be replaced later without touching interface code.
        creation = {
            budgetPerPowerPoint = 10.0,
            maximumPowerValue = 50,
            weaponDurationSeconds = 1,
            weaponChargeFromSoulMultiplier = 1.0,
            weaponChargeCostPerPowerPoint = 1.0,
            rechargeSoulPowerMultiplier = 1.0,
            -- v0.96z81m: Master Enchanter may place two effects. Each effect
            -- uses this fraction of its normal single-effect magnitude/duration.
            dualEffectPowerMultiplier = 0.60,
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

    -- v0.50b: Perk Framework integration. These are developer-facing values.
    -- Requiem owns the perk-point currency for Requiem perks; Ern Perk Framework
    -- owns perk UI/ownership/respec only. This avoids coupling our custom leveling
    -- to the Framework's internal level-based point counter.
    -- v0.85 completes the One-Handed and Two-Handed weapon-combat trees.
    perks = {
        enabled = true,
        debugLogging = true,
        freeTestPerks = false,
        startingPerkPoints = 5,
        -- Development migration: an existing v0.50/v0.50a test character that
        -- never received the starter pool gets it once on load. Disable after
        -- the perk system leaves the development/migration phase.
        grantStartingPerkPointsToExistingSave = true,

        -- v0.96z81gt: the perk menu is opened only by Requiem's dedicated
        -- configurable input action. Opening Inventory/Stats no longer triggers it.
        perkMenuHotkey = {
            enabled = true,
            debugLogging = true,
        },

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
                -- Requiem-style control perk. Community/reference data around
                -- Requiem consistently places the perk at 75; the exact vanilla
                -- chance is poorly documented, so keep this as a developer knob.
                staggerChancePercent = 70.0,
                -- Very large creatures do not receive the bonus Power Shot roll.
                -- Their ordinary Requiem Impact chance remains unchanged.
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
                    basic='light', wood='light', iron='heavy', steel='light', silver='light',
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
        alteration = {
            enabled = true,
            masteryCostMultiplier = 0.45,
            novice = { minimumBaseSkill = 0 },
            apprentice = { minimumBaseSkill = 25 },
            adept = { minimumBaseSkill = 50 },
            expert = { minimumBaseSkill = 75 },
            master = { minimumBaseSkill = 100 },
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
                banishPower = 30,
                banishFallbackMagicDamage = 30,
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
                    minimumMomentumSeconds = 2.00,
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
                    armorMassMultiplier = 1.00,
                    minimumBodySizeFactor = 0.45,
                    maximumBodySizeFactor = 6.00,

                    -- Equal-mass charge starts at 45% knockdown chance. Relative
                    -- mass has a strong 1.5 exponent, close to the Requiem idea.
                    knockdownChanceEqualMassPercent = 45.0,
                    knockdownMassExponent = 1.50,
                    knockdownChanceMaxPercent = 95.0,
                    backfireChanceEqualMassPercent = 25.0,
                    backfireChanceMaxPercent = 80.0,

                    -- First OpenMW implementation uses Fatigue impact rather
                    -- than health damage. The important gameplay result is
                    -- guaranteed stagger + mass-based knockdown without fake
                    -- coordinate teleporting/impulses.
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

                -- OpenMW/Requiem uses a discrete custom Impact roll. Adapt the
                -- classic 90% incoming stagger resistance as a 90% reduction
                -- to ordinary stagger chance. Knockdown and Bull Rush remain
                -- separate mass/impact mechanics and are not modified here.
                incomingStaggerChanceMultiplier = 0.10,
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

            -- v0.96z81cu: in-window crafting confirmation. Repeated crafts of
            -- the same recipe accumulate while the notice is still visible.
            craftNotifications = {
                successSeconds = 3.0,
                failureSeconds = 4.0,
            },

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
                -- First pass: the hammer is a capability requirement, not a
                -- consumable cost. Vanilla repair-item uses remain untouched.
                consumeUseOnCraft = false,
                consumeUseOnTemper = false,
            },

            -- v0.85a durability hotfix retains the v0.52 tempering foundation. Values are deliberately developer-facing.
            tempering = {
                enabled = true,
                disableDurability = true,
                requireForge = true,
                forgeDistance = 320.0,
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
                -- Requiem-style physical footing: Acrobatics does not prevent
                -- ordinary stagger, but makes explicit physical knockdowns less
                -- likely while no Heavy Armor is worn.
                specialKnockdownChanceMultiplier = 0.50,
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
        -- At the instant of the attempt, the victim's own Requiem stealth observer
        -- decides whether the player is detected; detected attempts fail and are
        -- committed as witnessed theft. Successful XP scales by item tier + target.
        pickpocket = {
            enabled = true,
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
                -- The +15 remains an additional effective-Speech bonus.
                unlockDialogueSkillScaling = true,
                dialogueCheckBonus = 15.0,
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
    crafting = {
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
            -- v0.96z81cq TESTING ONLY: recipe books are never required to BUY perks.
            -- The dedicated starter below gives physical book copies but does not
            -- mark them read; this switch remains false to preserve that test.
            grantAllSmithingBooksOnStart = false,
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

            iron = 400,
            steel = 650,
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
            imperialSteel       = { setValue = 650,  setWeight = 55 },
            imperialChain       = { setValue = 550,  setWeight = 32 },
            imperialStudded     = { setValue = 220,  setWeight = 13 },
            imperialNewtscale   = { setValue = 300,  setWeight = 15 },
            imperialSilver      = { setValue = 1800, setWeight = 60 },
            imperialDragonscale = { setValue = 1800, setWeight = 38 },
            imperialTemplar     = { setValue = 1200, setWeight = 60 },
            trollbone           = { setValue = 1000, setWeight = 50 },
            nordicIron          = { setValue = 500,  setWeight = 52 },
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
                bonemold = 0.50, iron = 0.65, dreugh = 1.20, silver = 1.40, steel = 1.00, nordic = 2.00,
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
                ['warhammer_crusher_unique'] = { damageMultiplier = 1.15, weight = 16.0, value = 12000 },
                ['sunder'] = { damageMultiplier = 1.25, value = 15000 },
                ['crosierstllothis'] = { damageMultiplier = 1.10, value = 4000 },
                ['staff_hasedoki_unique'] = { damageMultiplier = 1.05, value = 9000 },
                ['staff_magnus_unique'] = { damageMultiplier = 1.05, value = 10000 },
                ['dwarven_hammer_volendrung'] = { damageMultiplier = 1.20, value = 14000 },
                ['ebony_bow_auriel'] = { damageMultiplier = 1.15, value = 12000 },
                ['longbow_shadows_unique'] = { damageMultiplier = 1.10, value = 10000 },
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
                ['bonebiter_bow_unique'] = { damageMultiplier = 1.10 },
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
            generatedBarriers = 4822,
            excludedRelationshipTierInfos = 88,
            disabledByKnownOverrides = 55,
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

        resourceChoicesPerLevel = 1,
        resourcePointsPerInvestment = 5.0,

        levelXp = {
            curveMultiplier = 1.5,
            base = 75.0,
            perLevel = 25.0,
        },
    },

    chargen = {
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

        effects = {
            meleeDamage = { id = 'requiem_fortify_melee_damage', unit = 'percent', template = 'fortifyattack' },
            carryWeight = { id = 'requiem_fortify_carry_weight', unit = 'flat', template = 'feather' },
            handToHandDamage = { id = 'requiem_fortify_hand_to_hand_damage', unit = 'flat', template = 'fortifyattack' },
            fatigueRegeneration = { id = 'requiem_fortify_fatigue_regeneration', unit = 'percent', template = 'restorefatigue' },
            rangedDamage = { id = 'requiem_fortify_ranged_damage', unit = 'percent', template = 'fortifyattack' },
            shortBladeDamage = { id = 'requiem_fortify_short_blade_damage', unit = 'percent', template = 'fortifyattack' },

            -- v0.96z81al racial-trait effect channels. These effects are
            -- intentionally unavailable to Spellmaking/Enchanting; they are
            -- data carriers for race abilities and future authored content.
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

            -- v0.96z12 Illusion Muffle. Magnitude is the percentage of emitted
            -- movement noise removed before hearing/occlusion are evaluated.
            muffle = { id = 'requiem_muffle', unit = 'percent', template = 'chameleon', school = 'illusion' },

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

            -- Flat Hand-to-Hand bonus before the existing Requiem H2H scale.
            handToHandFlatBonusAtAnchor = 50.0,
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
                requiem_alt_mage_armor_1 = { cost = 40, duration = 120, armorRating = 40 },
                requiem_alt_mage_armor_2 = { cost = 100, duration = 120, armorRating = 80 },
                requiem_alt_mage_armor_3 = { cost = 300, duration = 20, armorRating = 120, lessPhysicalDamagePercent = 50 },
            },
            testBootstrap = {
                enabled = true,
                setAlterationSkill = 100,
                grantPerkPoints = 8,
                grantAllImplementedSpells = true,
                grantMaxMagickaTestEffect = true,
                maxMagickaTestSpellId = 'requiem_test_max_magicka',
            },
        },
        conjuration = {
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
                -- Conjuration spells are no longer injected on every new game.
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
        -- movement preserves the approved x2.40 effective run ratio with its
        -- positive bridge, so changing the engine baseline does not nerf the
        -- player or Sprint.
        engineBaseRunMultiplier = 1.60,
        playerRunSpeedMultiplier = 2.40,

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

        -- Base Fatigue drain per real-time second before explicit effects / armor.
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
        sprintSpeedMultiplier = 1.35,
        sprintFatigueMultiplier = 2.00,
        sprintMinimumFatigue = 0.10,

        -- v0.63g: active Dodge is an explicit ability, never a raw Athletics bonus.
        -- It is temporarily developer-unlocked until the Evasion/Light Armor perk
        -- that grants it is finalized. Sprint/Run + back/strafe mirrors classic
        -- Requiem input; a dedicated Dodge action may also dodge forward.
        dodge = {
            enabled = true,
            developerUnlocked = false,
            fatigueCost = 15.0,
            durationSeconds = 0.18,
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

    fallDamage = {
        -- v0.68e: vanilla Acrobatics no longer participates in falling.
        -- Native OpenMW fall damage is disabled by GMST overrides in
        -- Requiem.omwaddon; this local-script calculation is authoritative.
        enabled = true,

        -- Keep the familiar Morrowind scale while removing skill dependence.
        safeDistance = 400.0,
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
        -- v0.90c: shields occupy the off-hand and are valid only with a one-handed melee weapon.
        equipmentCompatibility = {
            shieldRequiresOneHandedWeapon = true,
            showRejectedEquipMessage = true,
        },
        -- z80zg: native-state-driven two-stage weapon switching. When one drawn
        -- weapon is replaced by another, sheath the old weapon before drawing
        -- the new one instead of teleporting models in the hand.
        weaponSwapPresentation = {
            enabled = true,
            -- z80zg: native-state-driven swap, matching the working reference mod.
            -- Once the old weapon is fully sheathed, begin drawing the new one
            -- immediately; retries continue until OpenMW confirms Weapon stance.
            transitionDelay = 0.00,
            animationSpeed = 1.00,
            drawRetryInterval = 0.15,
            equipFallbackSeconds = 0.50,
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
                dagger1H        = { maxBase = 24.0, minRatio = 0.35 },
                tanto1H         = { maxBase = 28.0, minRatio = 0.35 },
                shortsword1H    = { maxBase = 30.0, minRatio = 0.35 },
                wakizashi1H     = { maxBase = 30.0, minRatio = 0.35 },
                shortBlade1H    = { maxBase = 30.0, minRatio = 0.35 },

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

        -- v0.55c calibrated Skyrim-like attack timing.
        --
        -- v0.55d PHASED ATTACK TIMING
        --
        -- speedRating remains the eventual gameplay/UI-facing Skyrim-style
        -- comparison value. Real animation timing is controlled in seconds.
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
        attackTempo = {
            enabled = true,
            debugLogging = true,
            playerOnly = true,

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
            -- v0.47 active Guard. N'Garde supplies animation/sound assets only; all
            -- mechanics below are Requiem-owned developer-facing balance.
            debugLogging = true,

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
                handtohand = { base = 0.10, fromBlockSkill = 0.00, cap = 0.60 },
            },

            -- Full Fatigue / full condition = x1.00. Empty/broken values soften
            -- Guard instead of turning it into another random chance roll.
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

            -- Visual contact feedback. These assets stay in the external
            -- N'Garde Data Directory; Requiem only references their paths.
            visualFeedback = {
                enabled = true,
                sparkModel = 'meshes/e/spark.nif',
                shieldHitAnimation = 'shield',
                shieldHitAnimationSpeed = {
                    block = 2.0,
                    perfect = 2.4,
                    guardBreak = 1.25,
                },
            },

            -- Contact audio is also referenced from the external N'Garde Data
            -- Directory. No N'Garde audio is redistributed with Requiem.
            audioFeedback = {
                enabled = true,
                heavyToolWeight = 15.0,
                block = {
                    light = { file = 'sounds/parry/parry_metal_light.wav', volume = 1.0, pitch = 1.0 },
                    heavy = { file = 'sounds/parry/parry_metal_heavy.wav', volume = 1.0, pitch = 1.0 },
                    handtohand = { file = 'sounds/parry/hand-to-hand-whack.wav', volume = 1.0, pitch = 1.0 },
                },
                perfect = {
                    light = { file = 'sounds/parry/perfect_parry_metal.wav', volume = 1.0, pitch = 1.0 },
                    heavy = { file = 'sounds/parry/perfect_parry_metal.wav', volume = 1.0, pitch = 0.85 },
                    handtohand = { file = 'sounds/parry/hand-to-hand-perfect-whack.wav', volume = 0.9, pitch = 0.9 },
                },
                -- Guard Break is intentionally silent. The exhausted Guard lowering,
                -- zero Fatigue and recovery state already provide the failure feedback;
                -- a separate heavy-metal cue sounded artificial in playtesting.
                guardBreak = false,
            },
        },

        impact = {
            -- v0.87 Requiem-style physical disruption model with Impact Resistance.
            -- Ordinary physical hits can STAGGER but can never randomly knock a
            -- target to the ground. Knockdown is reserved for explicit sources
            -- (Stunning Charge, Devastating Cleave, Bull Rush, future spells/
            -- creatures). This mirrors Requiem's separation between weapon /
            -- attack-data stagger and special knockdown effects.

            -- Base ordinary stagger chance before weapon, attack-mode, actual
            -- health-impact, victim Fatigue, body-size and explicit resistance.
            staggerBaseChancePercent = 30.0,
            staggerChanceMaxPercent = 90.0,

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
                thrown = 0.35,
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

            -- Brief immunity after a successful ordinary stagger prevents fast
            -- weapons/Flurry from permanently restarting HitRecovery.
            ordinaryStaggerLockoutSeconds = 0.35,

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

                -- Special melee knockdown starts at 100% against an unarmored
                -- normal humanoid, then Impact Resistance and target size reduce
                -- it. A resisted special knockdown still produces guaranteed
                -- stagger. Keep a small floor so even elite armored humanoids can
                -- occasionally be toppled by a capstone attack.
                specialKnockdownBaseChancePercent = 100.0,
                specialKnockdownResistanceScale = 1.00,
                specialKnockdownResistanceCap = 0.90,
                specialKnockdownChanceMinimumPercent = 10.0,
                specialKnockdownSizeExponent = 0.50,
                specialKnockdownSizeMultiplierMin = 0.55,
                specialKnockdownSizeMultiplierMax = 1.10,
            },

            -- Explicit melee knockdowns are SPECIAL rather than ordinary Impact.
            -- Their actual chance is now resisted by Impact Resistance above. A
            -- target whose BODY volume is >2.5x the attacker's
            -- is treated as too massive: the effect degrades to guaranteed
            -- STAGGER instead of producing a ridiculous giant-creature fall.
            specialKnockdownMaxTargetBodySizeRatio = 2.50,

            -- OpenMW 0.51 does not expose CreatureStats hit-recovery/knockdown
            -- setters to Lua. Requiem therefore disables ONLY the stock AGI
            -- knockdown roll through iKnockDownOddsBase=100 in Requiem.omwaddon,
            -- makes unwanted stock hit-recovery animations effectively instant,
            -- and uses a temporary reversible Fatigue-underflow for real custom
            -- knockdowns. This keeps damage/death/AI handling in Actor._onHit.
            replaceNativePhysicalHitResponse = true,
            nativeHitRecoverySuppressionSpeed = 20.0,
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
                    plateModel = 'meshes/Requiem/security/lock_plate.dae',
                    cylinderModel = 'meshes/Requiem/security/lock_cylinder_safe.dae',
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
                -- Delay anchor capture briefly after Interface mode so camera/UI helpers settle.
                sceneSettleSeconds = 0.08,

                -- Player-body lockpicking presentation. PickProbe remains strictly
                -- third-person; first-person uses normal equipped-item draw/sheath only.
                playerLockpickAnimationEnabled = true,
                playerLockpickAnimationInFirstPerson = false,
                playerLockpickAnimationFirstPersonArmsOnly = true,
                playerLockpickAnimationSpeed = 0.32,
                playerLockpickAnimationLoops = 100000,
                -- Compatibility verification window after equipping/switching a
                -- minigame lockpick. Covers delayed weapon-sheathing callbacks.
                playerPickEquipGuardSeconds = 0.55,
                -- Every selector change lets the hand put the old physical pick away
                -- before the replacement is equipped/drawn. This works in both views
                -- without running PickProbe in first person.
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

                -- Keep a broken visual item barely above zero until its drop animation
                -- finishes. OpenMW may turn a true zero-condition Lockpick into a
                -- zero-count ghost that can no longer be remove()d.
                brokenVisualCondition = 0.01,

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

        -- Stable v0.96z49 hidden-trap virtualization is deliberately retained.
        hiddenTraps = {
            enabled = true,
            hideNativeTooltip = false,
            virtualizeNativeTrap = true,
            consumeProbeUseOnInspection = true,
            contextProbeRestoreDelaySeconds = 0.72,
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

        -- v0.96z12 Illusion Muffle. All numbers remain developer-facing here.
        muffle = {
            effectId = 'requiem_muffle',
            spellId = 'requiem_illusion_muffle',
            spellMagnitude = 50.0,
            spellDurationSeconds = 60,
            spellCost = 30,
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
        flatPanelAlpha = 0.68,
        -- Subtle inner surface shared by item-picking areas (alchemy, tempering, enchanting, etc.).
        itemPickerAreaAlpha = 0.18,
        -- Number of list rows moved by one ordinary mouse-wheel notch in custom Requiem menus.
        mouseWheelRows = 3,
        -- Post-chargen class/starting-characteristics and Birthsign screens.
        -- Keep their presentation tuning here with the rest of Requiem UI balance.
        chargen = {
            sectionAlpha = 0.18,
            selectedAlpha = 0.15,
            classWidth = 1120,
            classHeight = 820,
            birthsignWidth = 1040,
            birthsignHeight = 760,
            effectIconSize = 38,
            effectTooltipIconSize = 64,
        },
    },

    -- Shared contextual world interactions (Ready Weapon / default F).
    -- Developer-facing only: gameplay users switch styles elsewhere, while
    -- scan geometry/timing stays centralized here for balancing/debugging.
    contextActions = {
        enabled = true,
        debugLogging = true,
        scanInterval = 0.05,
        graceTime = 0.20,
        probeAvailabilityCacheSeconds = 0.20,
        probeEquipSettleSeconds = 0.14,
        -- OpenMW 0.51 may keep the right-hand equipment latched for a frame while
        -- PickProbe is ending. Restore after cancellation, then verify once more.
        probeRestoreSettleSeconds = 0.06,
        probeRestoreRetrySeconds = 0.18,
        probeRestoreFinalRetrySeconds = 0.36,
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
    alchemyMvp = {
        enabled = true,
        debugLogging = true,
        replaceNativeAlchemyUse = true,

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
        -- Canonical tier economics/weight match the base generic potion
        -- hierarchy so reused world records keep their expected inventory feel.
        tierWeights = {
            bargain = 1.50,
            cheap = 1.00,
            standard = 0.75,
            quality = 0.50,
            exclusive = 0.25,
        },
        tierValues = {
            bargain = 5,
            cheap = 15,
            standard = 35,
            quality = 80,
            exclusive = 175,
        },

        -- Tier indexes are Bargain, Cheap, Standard, Quality, Exclusive.
        profiles = {
            restore = { magnitudes = { 10, 20, 35, 50, 75 }, durations = { 1, 1, 1, 1, 1 } },
            fortifyResource = { magnitudes = { 10, 20, 30, 40, 50 }, durations = { 60, 60, 60, 60, 60 } },
            regeneration = { magnitudes = { 25, 50, 75, 100, 150 }, durations = { 60, 60, 60, 60, 60 } },
            cure = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 0, 0, 0, 0, 0 } },
            resistance = { magnitudes = { 10, 15, 20, 25, 30 }, durations = { 60, 60, 60, 60, 60 } },
            damageBuff = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            movement = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            carry = { magnitudes = { 25, 50, 75, 100, 150 }, durations = { 60, 60, 60, 60, 60 } },
            impactResistance = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            block = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            spellCost = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            lockpickingPrecision = { magnitudes = { 10, 20, 30, 40, 50 }, durations = { 60, 60, 60, 60, 60 } },
            pickpocketExpertise = { magnitudes = { 1, 2, 3, 4, 5 }, durations = { 60, 60, 60, 60, 60 } },
            spellAbsorption = { magnitudes = { 5, 10, 15, 20, 25 }, durations = { 60, 60, 60, 60, 60 } },
            invisibility = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 10, 15, 20, 30, 45 } },
            waterBreathing = { magnitudes = { 0, 0, 0, 0, 0 }, durations = { 30, 45, 60, 90, 120 } },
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


    -- v0.96z81bk: optional Sun's Dusk compatibility. The adapter script is
    -- always safe to load, but every override below is applied only after the
    -- player-side I.SunsDusk interface is actually present and API-compatible.
    compatibility = {
        sunsDusk = {
            enabled = true,
            minApiVersion = 6,
            forceNeedsDebuffsOnly = true,
            disableSunDuskCooking = true,
            redirectInnkeeperCookingToRequiem = true,
            useSunDuskCookingStations = true,
            -- Fallback mirror of Sun's Dusk 1.9.8 cooking-station classifier.
            -- Used only while the optional Sun's Dusk adapter is ACTIVE.
            cookingStationFallbackPatterns = {
                'fire', 'stove', 'cook', 'cauldron', 'ember', 'burn',
                'oven', 'light_logpile', 'furn_redoran_hearth_02', 'grill',
            },
            cookingStationFallbackBlacklist = { 'firewat', 'grille' },
            registerRequiemCookedFoods = true,
            disableSunDuskRawMeatDisease = true,
            disableSunDuskToxicity = true,
            disableSunDuskFoodRaceModifiers = true,
            disableSunDuskNourishment = true,
            disableSunDuskFoodHealing = true,
            tooltipHungerOnly = true,
            debugLogging = true,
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
        maxLevel = 100.0,
        decayPerSecond = 0.10,
        -- Active-effect countdown is quantized only when a timer spell is
        -- (re)created; once applied OpenMW counts it down continuously.
        activeEffectTimerStepSeconds = 5.0,
        fallCheckIntervalSeconds = 0.25,
        -- Only the final intoxication stage can cause drunken knockdowns.
        fallStageKey = 'severe',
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
                minLevel = 25.0,
                spellCostIncreasePercent = 3.0,
                attackBlockStaminaCostIncreasePercent = 0.0,
                noiseIncreasePercent = 5.0,
                movementPenaltyPercent = 0.0,
                sprintSpeedPenaltyPercent = 0.0,
                aimSwayDegrees = 0.15,
            },
            strong = {
                minLevel = 50.0,
                -- One Sujamma starts here (60 Alcohol Level): noticeable but still
                -- fully combat-capable. Knockdowns are reserved for severe only.
                spellCostIncreasePercent = 7.0,
                attackBlockStaminaCostIncreasePercent = 5.0,
                noiseIncreasePercent = 15.0,
                movementPenaltyPercent = 2.0,
                sprintSpeedPenaltyPercent = 3.0,
                aimSwayDegrees = 0.30,
                fallRunChancePerSecond = 0.0,
                fallSprintChancePerSecond = 0.0,
                fallKnockdownDurationSeconds = 0.0,
                fallCooldownSeconds = 0.0,
            },
            severe = {
                minLevel = 75.0,
                spellCostIncreasePercent = 30.0,
                attackBlockStaminaCostIncreasePercent = 25.0,
                noiseIncreasePercent = 50.0,
                movementPenaltyPercent = 10.0,
                sprintSpeedPenaltyPercent = 15.0,
                aimSwayDegrees = 1.20,
                -- At severe intoxication sprinting is almost guaranteed to
                -- trigger a scripted vanilla knockdown quickly; the full animation is
                -- speed-scaled to the configured recovery duration; ordinary running
                -- is also risky.
                fallRunChancePerSecond = 0.50,
                fallSprintChancePerSecond = 2.00,
                fallKnockdownDurationSeconds = 3.50,
                -- Cooldown includes the time spent on the ground; with a 3.5 s
                -- fall this leaves ~1.5 s before another fall check can succeed.
                fallCooldownSeconds = 5.00,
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


    -- v0.96z81gc: Requiem owns a dedicated Quick Cast input action. The native
    -- OSSC Quick Cast binding must be left unbound. Profiled Requiem release
    -- spells use Requiem's own preparation/direct-release path; legacy spells
    -- may still invoke OSSC.triggerQuickCast after Requiem authorizes release.
    magicCasting = {
        -- Bound weapons materialize while the prepared hand pose is still held.
        boundWeaponMaterializeHoldSeconds = 0.12,
        enabled = true,
        debugLogging = true,
        osscNativeQuickCastActionKey = 'OSSC_QuickCast', -- diagnostics only; never intercepted
        powerHoldSeconds = 0.45, -- legacy fallback for spells without a cast profile
        showPowerReadyMessage = true,
        showSpellReadyMessage = true,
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
            animationGroup = 'quickbuff',
            fallbackAnimationGroup = 'spellcast',
            -- Native Morrowind AI spell-selection interception is intentionally
            -- not guessed here. Requiem Combat Brain calls the public NPC cast
            -- controller directly; all gameplay timing/cost/execution is ours.
            combatBrainOwnsProfiledCasts = true,

            -- Debug fixture.  One generated test NPC is spawned near the player,
            -- receives an intentionally flat/unchecked perk list, then performs
            -- one normal quick cast and one empowered cast through the same NPC
            -- controller that future combat AI will call.
            testBootstrap = {
                -- v0.96z81hp6: retired debug fixture; never spawn/teleport Fargoth.
                enabled = false,
                npcRecordId = 'fargoth',
                spellId = 'requiem_conj_summon_scamp',
                spawnOffsetX = 300.0,
                spawnOffsetY = 120.0,
                setConjurationSkill = 100,
                setMagicka = 1500.0,
                firstCastDelaySeconds = 1.25,
                secondCastDelaySeconds = 3.25,
                perks = {
                    'requiem.conjuration.novice',
                    'requiem.conjuration.apprentice',
                    'requiem.conjuration.adept',
                    'requiem.conjuration.expert',
                    'requiem.conjuration.master',
                    'requiem.conjuration.empowered_casting',
                    'requiem.conjuration.stabilized_binding',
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
        -- READY itself is intentionally silent; release plays one distinct
        -- school HIT one-shot. This is audio only: no second native cast.

        preparedReleaseAudio = {
            enabled = true,
            volume = 1.0,
            pitch = 1.0,
            fallbackSoundId = '',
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
        -- Quick Cast and Ready/Empowered casting. Current Conjuration profiles use
        -- a direct release executor, so READY release applies immediately without
        -- launching a second native/OSSC casting animation. Quick Cast stays normal.
        -- Each empowered block remains per-spell and independently balanceable.
        -- Previously: concrete spells may opt into their own Quick Cast
        -- preparation semantics.  Unknown spells keep the old controller path.
        -- There are deliberately no rank-wide rules hidden in the controller.
        spells = {
            -- v0.96z81hp6: self-buff spells use the same prepared upper-body
            -- animation authority as Conjuration. Direct release prevents OSSC
            -- from starting a second/native cast animation after READY.
            requiem_alt_mage_armor_1 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0}, exclusiveGroup='mageArmor', prepareTime=0.30, quickCast={enabled=true} },
            requiem_alt_mage_armor_2 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0}, exclusiveGroup='mageArmor', prepareTime=0.35, quickCast={enabled=true} },
            requiem_alt_mage_armor_3 = { type='release', animationProfile='default', releaseExecutor='self-buff-direct', directEffects={0,1}, exclusiveGroup='mageArmor', prepareTime=0.45, quickCast={enabled=true} },

            requiem_conj_summon_ancestral_ghost = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.40, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_skeletal_minion = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.50, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_scamp = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.45, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },

            -- v0.96z81hd: Bound Weapon spells use the same prepared-release controller
            -- as the rest of Requiem magic. They intentionally stay on the native/OSSC
            -- release path (no direct executor): after the wind-up completes the actual
            -- spell applies its marker effect, and bound_weapons.lua materializes the item.
            -- Releasing early cancels the spell before any weapon is created.
            requiem_conj_bound_dagger         = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.35, quickCast={enabled=false} },
            requiem_conj_bound_shortsword     = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_longsword      = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_greatsword     = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_waraxe         = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_battleaxe      = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_mace           = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.50, quickCast={enabled=false} },
            requiem_conj_bound_warhammer      = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_staff          = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_spear          = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.55, quickCast={enabled=false} },
            requiem_conj_bound_heavy_bow      = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.60, quickCast={enabled=false} },
            requiem_conj_bound_heavy_crossbow = { type='release', animationProfile='boundWeapon', releaseExecutor='bound-weapon-direct', requireSpellStance=true, materializeInHeldPose=true, prepareTime=0.65, quickCast={enabled=false} },
            -- Defensive Bound equipment is intentionally Quick-Cast compatible.
            -- quickbuff is an OSSC upper-body cast and does not force the current
            -- weapon into the sheath.
            requiem_conj_bound_armor = { type='release', animationProfile='default', releaseExecutor='bound-armor-direct', requireSpellStance=false, prepareTime=0.30, quickCast={enabled=true} },
            requiem_conj_bound_shield = { type='release', animationProfile='default', releaseExecutor='bound-shield-direct', requireSpellStance=false, prepareTime=0.25, quickCast={enabled=true} },

            requiem_conj_summon_bonewalker = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.65, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_clannfear = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.60, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_flame_atronach = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.70, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },

            requiem_conj_summon_greater_bonewalker = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.90, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_dremora = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.85, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_frost_atronach = { type='release', releaseExecutor='conjuration-direct', prepareTime=0.95, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },

            requiem_conj_summon_hunger = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.05, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_daedroth = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.15, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_winged_twilight = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.00, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_storm_atronach = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.20, quickCast={enabled=true}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_ogrim = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.35, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_bonelord = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.45, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },

            requiem_conj_summon_lich = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.80, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_golden_saint = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.60, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_dark_seducer = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.60, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
            requiem_conj_summon_dremora_lord = { type='release', releaseExecutor='conjuration-direct', prepareTime=1.75, quickCast={enabled=false}, empowered={enabled=true, requiredPerk='requiem.conjuration.empowered_casting', effect='summon-duration', durationMultiplier=2.0, magickaMultiplier=1.5} },
        },

        -- v0.96z81dy: maintained/channel spells use OSSC animation groups,
        -- but hold them using the proven JCM technique: wind-up toward release,
        -- freeze close to the release pose, reassert if the character controller
        -- replaces it, then play release -> stop when the button is released.
        channelAnimation = {
            enabled = true,
            debugLogging = true,
            defaultGroup = 'quickbuff',
            windupSeconds = 0.34,
            holdStartPoint = 0.92,
            watchdogSeconds = 0.12,
            windupSpeed = 1.0,
            releaseSpeed = 1.0,
            fallbackToSpellcast = true,

            -- v0.96z81fz: ALL profiled long RELEASE casts (Quick + Ready/Empowered)
            -- share this animation timing. The fist-closing phase absorbs the
            -- extra preparation time; once the fist is visually closed, the hand
            -- raises at normal x1 speed. The final pose coincides with READY.
            preparationTiming = {
                enabled = true,
                fistClosedCompletion = 0.55, -- visual split; tune after in-game review
                finalPhaseSpeed = 1.0,       -- never slow the final hand raise
                naturalWindupSeconds = 0.34, -- fallback if KF text-key timing cannot be queried
                readyHoldPoint = 0.995,      -- emergency fallback only; normal path freezes the actual reached pose
                minInitialSpeed = 0.04,
                maxInitialSpeed = 3.0,
            },

            profiles = {
                default = { group = 'quickbuff', startKey = 'start', releaseKey = 'release', stopKey = 'stop' },
                reflect = { group = 'quickbuff', startKey = 'start', releaseKey = 'release', stopKey = 'stop' },
                telekinesis = { group = 'quickbuff', startKey = 'start', releaseKey = 'release', stopKey = 'stop' },
                detect = { group = 'quickbuff', startKey = 'start', releaseKey = 'release', stopKey = 'stop' },
                boundWeapon = { group = 'eqcastr', startKey = 'start', releaseKey = 'release', stopKey = 'stop' },
            },
        },
    },

    -- v0.96z81ef: maintained Reflect prototype with swapped sustain/hit VFX. The selector is a channel spell
    -- routed by Requiem Casting Controller from the OSSC Quick Cast binding.
    -- SFP impacts are vetoed before
    -- effect application through MagExp.addTargetFilter while Reflect is active;
    -- the native 100% Reflect Ability is used as the OpenMW 0.51 interception fallback for native/engine projectiles.
    -- Reflected projectiles are emitted through SFP in the camera direction.
    reflectChannel = {
        enabled = true,
        debugLogging = true,
        showLifecycleMessages = false,
        selectorSpellId = 'requiem_shalidors_mirror',
        reflectEffectId = 'requiem_reflect_ward_power',
        guardSpellId = 'requiem_reflect_channel_guard',
        testBoltSpellId = 'requiem_reflect_channel_test_bolt',
        magickaPerSecond = 8.0,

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
            chargePerSecond = 20.0, -- 0 -> full in ~1 second, same buildup time as Mirror
            magickaPerSecond = 12.0,
            physicalDamageReductionPercent = 50.0,
        },

        blockWeaponAttacksWhileChanneling = true,
        guardDurationSeconds = 0.35,
        reflectedProjectileSpeed = 2200.0,
        reflectedSpawnOffset = 70.0,
        allowAoE = true, -- reflected projectile keeps the source spell's original area
        useSfpTargetFilter = true, -- SFP applies effects directly, so veto only impacts accepted by WardPower

        -- Shared WardPower prototype. These values are intentionally centralized
        -- because normal Wards will reuse the same mechanic later.
        wardPower = {
            maxPower = 200.0,              -- fallback only; selector spell magnitude is the runtime authority
            initialPower = 0.0,            -- wards charge up after channel starts
            chargePerSecond = 200.0,       -- 0 -> 200 in ~1 second
            rechargeDelaySeconds = 0.75,   -- brief pause after a successful block
            breakRechargeDelaySeconds = 1.00,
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

        testBootstrap = {
            enabled = false, -- v0.96z81fj: Reflect/Ward startup fixture retired after successful tests
            grantAndSelectSpell = false,
            selectWardForTest = false,
            autoIncomingProjectile = false,
            incomingDelaySeconds = 1.0,
            incomingBurstCount = 3,
            incomingBurstIntervalSeconds = 0.30,
            testBoltHealthDamage = 5.0,
            testBoltSecondaryPower = 75.0,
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
        attempts = 14,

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
    -- a point in front of the camera while OSSC Quick Cast is held.
    telekinesis = {
        enabled = true,
        debugLogging = true,

        spellId = 'requiem_telekinesis',
        effectId = 'requiem_telekinesis_pull',

        -- Manual maintained-spell economy. The spell record shows this value,
        -- but the actual cost is drained continuously by the PLAYER script.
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
        enabled = true,
        debugLogging = true,

        spellId = 'requiem_aimed_teleport',
        effectId = 'requiem_aimed_teleport_effect',

        spellCost = 55,
        triggerDurationSeconds = 1,

        maxDistance = 20000.0,         -- ~276.2 m; intentionally very long-range test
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

    -- v0.96z81dg developer-only smithing policy rows in Inventory Extender.
    -- Disable for release once equipment-policy auditing is complete.
    developerEquipmentTooltip = {
        enabled = true,
        showPerkIds = true,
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
