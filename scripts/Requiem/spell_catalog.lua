-- Morrowind Requiem v0.96z81go
-- Curated spell catalog.
--
-- Requiem does not infer spell rank from magnitude/cost and does not support
-- player-made spell compositions. Every supported spell is explicitly tagged
-- here so perk systems can safely modify cost, duration, magnitude, projectile
-- behaviour and summon rules later without guessing intent from ESM data.

local M = {}

M.rankOrder = {
    novice = 0,
    apprentice = 25,
    adept = 50,
    expert = 75,
    master = 100,
}

M.rankSequence = { 'novice', 'apprentice', 'adept', 'expert', 'master' }

M.rankNameKeys = {
    novice = 'MagicRankNovice',
    apprentice = 'MagicRankApprentice',
    adept = 'MagicRankAdept',
    expert = 'MagicRankExpert',
    master = 'MagicRankMaster',
}

-- First Alteration vertical slice + existing Conjuration catalog.
-- Mage Armor ranks deliberately do not stack their AR: combat.lua reads the
-- strongest active rank. Rank III additionally carries the independent
-- Less Physical Damage layer through its spell record.
M.spells = {
    {id='requiem_absorb_magicka',school='mysticism',rank='expert',
        nameKey='SpellAbsorbMagickaName',descriptionKey='SpellAbsorbMagickaDescription',
        lifetime='channelled',tags={concentration=true,resourceTransfer=true,target='target'}},
    {id='requiem_illusion_calm_touch',school='illusion',rank='novice',
        nameKey='SpellCalmTouchName',descriptionKey='SpellCalmTouchDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='touch'}},
    {id='requiem_illusion_fear_touch',school='illusion',rank='novice',
        nameKey='SpellFearTouchName',descriptionKey='SpellFearTouchDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='touch'}},
    {id='requiem_illusion_courage_touch',school='illusion',rank='novice',
        nameKey='SpellCourageTouchName',descriptionKey='SpellCourageTouchDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='touch'}},
    {id='requiem_illusion_muffle',school='illusion',rank='novice',
        nameKey='MuffleSpellName',descriptionKey='SpellMuffleDescription',
        lifetime='maintained',tags={maintainedSelfBuff=true,illusionFamily='hearing'}},
    {id='requiem_illusion_night_eye',school='illusion',rank='novice',
        nameKey='SpellNightEyeName',descriptionKey='SpellNightEyeDescription',
        lifetime='maintained',tags={maintainedSelfBuff=true,illusionFamily='vision'}},
    {id='requiem_illusion_sound_target',school='illusion',rank='apprentice',
        nameKey='SpellSoundTargetName',descriptionKey='SpellSoundTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='hearing',target='target'}},
    {id='requiem_illusion_blind_target',school='illusion',rank='apprentice',
        nameKey='SpellBlindTargetName',descriptionKey='SpellBlindTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='vision',target='target'}},
    {id='requiem_illusion_charm_touch',school='illusion',rank='apprentice',
        nameKey='SpellCharmTouchName',descriptionKey='SpellCharmTouchDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='touch'}},
    {id='requiem_illusion_calm_target',school='illusion',rank='apprentice',
        nameKey='SpellCalmTargetName',descriptionKey='SpellCalmTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='target'}},
    {id='requiem_illusion_fear_target',school='illusion',rank='apprentice',
        nameKey='SpellFearTargetName',descriptionKey='SpellFearTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='target'}},
    {id='requiem_illusion_frenzy_target',school='illusion',rank='apprentice',
        nameKey='SpellFrenzyTargetName',descriptionKey='SpellFrenzyTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='mind',target='target'}},
    {id='requiem_illusion_sleep_touch',school='illusion',rank='apprentice',
        nameKey='SpellSleepTouchName',descriptionKey='SpellSleepTouchDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='mind',target='touch'}},
    {id='requiem_illusion_blur',school='illusion',rank='apprentice',
        nameKey='SpellBlurName',descriptionKey='SpellBlurDescription',
        lifetime='maintained',tags={maintainedSelfBuff=true,illusionFamily='vision'}},
    {id='requiem_illusion_invisibility',school='illusion',rank='adept',
        nameKey='SpellIllusionInvisibilityName',descriptionKey='SpellIllusionInvisibilityDescription',
        lifetime='maintained',tags={maintainedSelfBuff=true,illusionFamily='vision'}},
    {id='requiem_illusion_sleep_target',school='illusion',rank='adept',
        nameKey='SpellSleepTargetName',descriptionKey='SpellSleepTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='mind',target='target'}},
    {id='requiem_illusion_calm_mass',school='illusion',rank='adept',
        nameKey='SpellCalmMassName',descriptionKey='SpellCalmMassDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='area'}},
    {id='requiem_illusion_fear_mass',school='illusion',rank='adept',
        nameKey='SpellFearMassName',descriptionKey='SpellFearMassDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='emotions',target='area'}},
    {id='requiem_illusion_frenzy_mass',school='illusion',rank='adept',
        nameKey='SpellFrenzyMassName',descriptionKey='SpellFrenzyMassDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='mind',target='area'}},
    {id='requiem_illusion_sleep_mass',school='illusion',rank='expert',
        nameKey='SpellSleepMassName',descriptionKey='SpellSleepMassDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='mind',target='area'}},
    {id='requiem_illusion_silence_target',school='illusion',rank='expert',
        nameKey='SpellSilenceTargetName',descriptionKey='SpellSilenceTargetDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='hearing',target='target'}},
    {id='requiem_illusion_nightmare',school='illusion',rank='expert',
        nameKey='SpellNightmareName',descriptionKey='SpellNightmareDescription',
        lifetime='timed',tags={illusionControl=true,illusionFamily='pain',target='target'}},
    {id='requiem_rest_heal_self_1',school='restoration',rank='novice',
        nameKey='SpellHealSelfIName',descriptionKey='SpellHealSelfIDescription',
        lifetime='channelled',tags={concentration=true,restorationHealing=true}},
    {id='requiem_rest_heal_self_2',school='restoration',rank='adept',
        nameKey='SpellHealSelfIIName',descriptionKey='SpellHealSelfIIDescription',
        lifetime='instant',tags={restorationHealing=true,restorationHealingInstant=true,target='self'}},
    {id='requiem_rest_healing_touch_1',school='restoration',rank='apprentice',
        nameKey='SpellHealingTouchIName',descriptionKey='SpellHealingTouchIDescription',
        lifetime='channelled',tags={concentration=true,restorationHealing=true,restorationHealingTouch=true,target='touch'}},
    {id='requiem_rest_healing_aura_1',school='restoration',rank='novice',
        nameKey='SpellHealingAuraIName',descriptionKey='SpellHealingAuraIDescription',
        lifetime='timed',tags={restorationHealingAura=true,restorationHealing=true}},
    {id='requiem_rest_healing_aura_1_touch',school='restoration',rank='apprentice',
        nameKey='SpellHealingAuraITouchName',descriptionKey='SpellHealingAuraITouchDescription',
        lifetime='timed',tags={restorationHealingAura=true,restorationHealing=true,target='touch'}},
    {id='requiem_rest_healing_aura_2',school='restoration',rank='adept',
        nameKey='SpellHealingAuraIIName',descriptionKey='SpellHealingAuraIIDescription',
        lifetime='timed',tags={restorationHealingAura=true,restorationHealing=true}},
    {id='requiem_rest_healing_aura_2_touch',school='restoration',rank='expert',
        nameKey='SpellHealingAuraIITouchName',descriptionKey='SpellHealingAuraIITouchDescription',
        lifetime='timed',tags={restorationHealingAura=true,restorationHealing=true,target='touch'}},
    {id='requiem_rest_protection_poison_1',school='restoration',rank='apprentice',
        nameKey='SpellProtectionPoisonIName',descriptionKey='SpellProtectionPoisonIDescription',
        lifetime='timed',tags={restorationPoisonProtection=true,target='self'}},
    {id='requiem_rest_cure_common',school='restoration',rank='apprentice',
        nameKey='SpellCureCommonName',descriptionKey='SpellCureCommonDescription',
        lifetime='instant',tags={restorationDiseaseCure='common',target='self'}},
    {id='requiem_rest_cure_common_touch',school='restoration',rank='apprentice',
        nameKey='SpellCureCommonTouchName',descriptionKey='SpellCureCommonTouchDescription',
        lifetime='instant',tags={restorationDiseaseCure='common',target='touch'}},
    {id='requiem_rest_cure_blight',school='restoration',rank='adept',
        nameKey='SpellCureBlightName',descriptionKey='SpellCureBlightDescription',
        lifetime='instant',tags={restorationDiseaseCure='blight',target='self'}},
    {id='requiem_rest_cure_blight_touch',school='restoration',rank='adept',
        nameKey='SpellCureBlightTouchName',descriptionKey='SpellCureBlightTouchDescription',
        lifetime='instant',tags={restorationDiseaseCure='blight',target='touch'}},
    {id='requiem_rest_cure_poison',school='restoration',rank='apprentice',
        nameKey='SpellCurePoisonName',descriptionKey='SpellCurePoisonDescription',
        lifetime='instant',tags={restorationPoisonCure=true,target='self'}},
    {id='requiem_rest_cure_poison_touch',school='restoration',rank='adept',
        nameKey='SpellCurePoisonTouchName',descriptionKey='SpellCurePoisonTouchDescription',
        lifetime='instant',tags={restorationPoisonCure=true,target='touch'}},
    {id='requiem_rest_sunfire',school='restoration',rank='apprentice',
        nameKey='SpellSunfireName',descriptionKey='SpellSunfireDescription',
        lifetime='instant',tags={restorationSun='sunfire',restorationSunDamage=true,target='projectile'}},
    {id='requiem_rest_sunburst',school='restoration',rank='adept',
        nameKey='SpellSunburstName',descriptionKey='SpellSunburstDescription',
        lifetime='instant',tags={restorationSun='sunburst',restorationSunDamage=true,target='explosion'}},
    {id='requiem_firesparks',school='destruction',rank='novice',nameKey='FiresparksName',descriptionKey='FiresparksDescription',lifetime='channelled',tags={concentration=true,element='fire'}},
    {id='requiem_icewind',school='destruction',rank='novice',nameKey='IcewindName',descriptionKey='IcewindDescription',lifetime='channelled',tags={concentration=true,element='frost'}},
    {id='requiem_lightning_sparks',school='destruction',rank='novice',nameKey='LightningSparksName',descriptionKey='LightningSparksDescription',lifetime='channelled',tags={concentration=true,element='shock'}},
    {id='requiem_firebolt',school='destruction',rank='apprentice',nameKey='FireboltName',descriptionKey='FireboltDescription',lifetime='instant',tags={elementalProjectile=true,element='fire'}},
    {id='requiem_icy_shard',school='destruction',rank='apprentice',nameKey='IcyShardName',descriptionKey='IcyShardDescription',lifetime='instant',tags={elementalProjectile=true,element='frost'}},
    {id='requiem_lightning_bolt',school='destruction',rank='apprentice',nameKey='LightningBoltName',descriptionKey='LightningBoltDescription',lifetime='instant',tags={elementalProjectile=true,element='shock'}},
    {id='requiem_lightning_jolt',school='destruction',rank='apprentice',nameKey='LightningJoltName',descriptionKey='LightningJoltDescription',lifetime='instant',tags={elementalProjectile=true,element='shock'}},
    {id='requiem_fireball',school='destruction',rank='adept',nameKey='FireballName',descriptionKey='FireballDescription',lifetime='instant',tags={elementalProjectile=true,element='fire'}},
    {id='requiem_icesphere',school='destruction',rank='adept',nameKey='IcesphereName',descriptionKey='IcesphereDescription',lifetime='instant',tags={elementalProjectile=true,element='frost'}},
    {id='requiem_chain_lightning',school='destruction',rank='adept',nameKey='ChainLightningName',descriptionKey='ChainLightningDescription',lifetime='instant',tags={elementalProjectile=true,element='shock'}},
    {id='requiem_fire_cloak',school='destruction',rank='adept',nameKey='FireCloakName',descriptionKey='FireCloakDescription',lifetime='timed',tags={elementalCloak=true,element='fire'}},
    {id='requiem_frost_cloak',school='destruction',rank='adept',nameKey='FrostCloakName',descriptionKey='FrostCloakDescription',lifetime='timed',tags={elementalCloak=true,element='frost'}},
    {id='requiem_lightning_cloak',school='destruction',rank='adept',nameKey='LightningCloakName',descriptionKey='LightningCloakDescription',lifetime='timed',tags={elementalCloak=true,element='shock'}},
    {id='requiem_incinerate',school='destruction',rank='expert',nameKey='IncinerateName',descriptionKey='IncinerateDescription',lifetime='instant',tags={elementalProjectile=true,element='fire'}},
    {id='requiem_icy_lance',school='destruction',rank='expert',nameKey='IcyLanceName',descriptionKey='IcyLanceDescription',lifetime='instant',tags={elementalProjectile=true,element='frost'}},
    {id='requiem_lightning_strike',school='destruction',rank='expert',nameKey='LightningStrikeName',descriptionKey='LightningStrikeDescription',lifetime='instant',tags={elementalProjectile=true,element='shock'}},
    {id='requiem_firenova',school='destruction',rank='expert',nameKey='FirenovaName',descriptionKey='FirenovaDescription',lifetime='instant',tags={elementalNova=true,element='fire'}},
    {id='requiem_fireshock',school='destruction',rank='expert',nameKey='FireshockName',descriptionKey='FireshockDescription',lifetime='channelled',tags={concentration=true,element='fire'}},
    {id='requiem_iceshock',school='destruction',rank='expert',nameKey='IceshockName',descriptionKey='IceshockDescription',lifetime='channelled',tags={concentration=true,element='frost'}},
    {id='requiem_lightning_ray',school='destruction',rank='expert',nameKey='LightningRayName',descriptionKey='LightningRayDescription',lifetime='channelled',tags={concentration=true,element='shock'}},
    {id='requiem_fire_storm',school='destruction',rank='master',nameKey='FireStormName',descriptionKey='FireStormDescription',lifetime='instant',tags={elementalNova=true,masterRitual=true,element='fire'}},
    {id='requiem_frost_storm',school='destruction',rank='master',nameKey='FrostStormName',descriptionKey='FrostStormDescription',lifetime='channelled',tags={concentration=true,masterRitual=true,element='frost'}},
    {id='requiem_lightning_storm',school='destruction',rank='master',nameKey='LightningStormName',descriptionKey='LightningStormDescription',lifetime='channelled',tags={concentration=true,masterRitual=true,element='shock'}},
    {id='requiem_arcane_ward_1',school='mysticism',rank='novice',descriptionKey='SpellWardDescription',tags={ward=true}},
    {id='requiem_arcane_ward_2',school='mysticism',rank='adept',descriptionKey='SpellWardIIDescription',tags={ward=true}},
    {id='requiem_shalidors_mirror',school='mysticism',rank='master',descriptionKey='SpellMirrorDescription',tags={ward=true}},
    -- Existing Mysticism records retain their current content/channel providers.
    {id='requiem_telekinesis',school='mysticism',rank='apprentice',lifetime='channelled',
        nameKey='PhysicsTelekinesisSpellName',descriptionKey='SpellTelekinesisDescription',tags={concentration=true}},
    {id='requiem_random_teleport', school='mysticism', rank='novice', descriptionKey='SpellRandomTeleportDescription', tags={}},
    {id='requiem_aimed_teleport', school='mysticism', rank='apprentice', descriptionKey='SpellAimedTeleportDescription', tags={}},
    {id='almsivi intervention', school='mysticism', rank='adept', descriptionKey='SpellAlmsiviDescription', tags={}},
    {id='divine intervention', school='mysticism', rank='adept', descriptionKey='SpellDivineDescription', tags={}},
    {id='mark', school='mysticism', rank='expert', descriptionKey='SpellMarkDescription', tags={}},
    {id='recall', school='mysticism', rank='expert', descriptionKey='SpellRecallDescription', tags={}},
    {id='requiem_detect_key_spell', school='mysticism', rank='novice', descriptionKey='SpellDetectKeyDescription', tags={}},
    {id='requiem_detect_container_spell', school='mysticism', rank='novice', descriptionKey='SpellDetectContainerDescription', tags={}},
    {id='requiem_detect_enchantment_spell', school='mysticism', rank='apprentice', descriptionKey='SpellDetectEnchantmentDescription', tags={}},
    {id='requiem_detect_life_spell', school='mysticism', rank='adept', descriptionKey='SpellDetectLifeDescription', tags={}},

    -- Records remain owned by content.registerDaedraControlSpells.
    {id='requiem_conj_banish_daedra', nameKey='SpellBanishDaedraName',
        school='conjuration', rank='adept', tags={daedraControl=true}},
    {id='requiem_conj_command_daedra', nameKey='SpellCommandDaedraName',
        school='conjuration', rank='adept', tags={daedraControl=true}},
    {id='requiem_alt_transmute_muscles', nameKey='SpellTransmuteMusclesName', descriptionKey='SpellTransmuteMusclesDescription',
        school='alteration', rank='apprentice', lifetime='timed', tags={pureBuff=true}, logTag='TransmuteMuscles'},
    {id='requiem_alt_light', nameKey='SpellLightName', descriptionKey='SpellLightDescription',
        school='alteration', rank='apprentice', lifetime='timed', tags={nativeLight=true}},
    {id='requiem_alt_light_target', nameKey='SpellLightTargetName', descriptionKey='SpellLightTargetDescription',
        school='alteration', rank='apprentice', lifetime='timed', tags={surfaceLight=true}},
    { id = 'requiem_alt_slowfall', nameKey = 'SpellSlowfallName', descriptionKey = 'SpellSlowfallDescription', school = 'alteration', rank = 'novice', lifetime = 'channelled', tags = { concentration = true } },
    { id = 'requiem_alt_feather', nameKey = 'SpellFeatherName', descriptionKey = 'SpellFeatherDescription', school = 'alteration', rank = 'apprentice', lifetime = 'timed', tags = { mobility = 'feather' } },
    { id = 'requiem_alt_burden', nameKey = 'SpellBurdenName', descriptionKey = 'SpellBurdenDescription', school = 'alteration', rank = 'apprentice', lifetime = 'timed', tags = { mobility = 'burden' } },
    { id = 'requiem_alt_jump', nameKey = 'SpellJumpName', descriptionKey = 'SpellJumpDescription', school = 'alteration', rank = 'apprentice', lifetime = 'special', tags = { jumpCharge = true } },
    { id = 'requiem_alt_water_walking', nameKey = 'SpellWaterWalkingName', descriptionKey = 'SpellWaterWalkingDescription', school = 'alteration', rank = 'apprentice', lifetime = 'channelled', tags = { concentration = true } },
    { id = 'requiem_alt_water_breathing', nameKey = 'SpellWaterBreathingName', descriptionKey = 'SpellWaterBreathingDescription', school = 'alteration', rank = 'apprentice', lifetime = 'channelled', tags = { concentration = true } },
    { id = 'requiem_alt_levitation', nameKey = 'SpellLevitationName', descriptionKey = 'SpellLevitationDescription', school = 'alteration', rank = 'adept', lifetime = 'channelled', tags = { concentration = true } },
    { id = 'requiem_alt_knock_1', nameKey = 'SpellKnockIName', descriptionKey = 'SpellKnockIDescription', school = 'alteration', rank = 'novice', lifetime = 'instant', tags = { knock = true } },
    { id = 'requiem_alt_knock_2', nameKey = 'SpellKnockIIName', descriptionKey = 'SpellKnockIIDescription', school = 'alteration', rank = 'adept', lifetime = 'instant', tags = { knock = true } },
    { id = 'requiem_alt_knock_3', nameKey = 'SpellKnockIIIName', descriptionKey = 'SpellKnockIIIDescription', school = 'alteration', rank = 'master', lifetime = 'instant', tags = { knock = true } },

    {
        id = 'requiem_alt_mage_armor_1',
        nameKey = 'SpellMageArmorIName',
        school = 'alteration', rank = 'novice',
        effectKey = 'mageArmor1',
        lifetime = 'timed', tags = { mageArmor = true, defensive = true },
    },
    {
        id = 'requiem_alt_mage_armor_2',
        nameKey = 'SpellMageArmorIIName',
        school = 'alteration', rank = 'adept',
        effectKey = 'mageArmor2',
        lifetime = 'timed', tags = { mageArmor = true, defensive = true },
    },
    {
        id = 'requiem_alt_mage_armor_3',
        nameKey = 'SpellMageArmorIIIName',
        school = 'alteration', rank = 'master',
        effectKey = 'mageArmor3',
        lifetime = 'timed', tags = { mageArmor = true, defensive = true, masterBarrier = true },
    },

    -- Conjuration vertical slice.
    {
        id = 'requiem_conj_summon_ancestral_ghost',
        nameKey = 'SpellSummonAncestralGhostName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonancestralghost',
        markerEffectId = 'requiem_fx_conj_ancestral_ghost',
        creatureGmst = 'sMagicAncestralGhostID',
        tags = { summon = true, undead = true, ghost = true },
    },
    {
        id = 'requiem_conj_summon_skeletal_minion',
        nameKey = 'SpellSummonSkeletalMinionName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonskeletalminion',
        markerEffectId = 'requiem_fx_conj_skeletal_minion',
        creatureGmst = 'sMagicSkeletalMinionID',
        tags = { summon = true, undead = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_scamp',
        nameKey = 'SpellSummonScampName',
        school = 'conjuration', rank = 'novice',
        effectId = 'summonscamp',
        markerEffectId = 'requiem_fx_conj_scamp',
        creatureGmst = 'sMagicScampID',
        tags = { summon = true, daedra = true },
    },

    {
        id = 'requiem_conj_summon_bonewalker',
        nameKey = 'SpellSummonBonewalkerName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonbonewalker',
        markerEffectId = 'requiem_fx_conj_bonewalker',
        creatureGmst = 'sMagicLeastBonewalkerID',
        tags = { summon = true, undead = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_clannfear',
        nameKey = 'SpellSummonClannfearName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonclannfear',
        markerEffectId = 'requiem_fx_conj_clannfear',
        creatureGmst = 'sMagicClannfearID',
        tags = { summon = true, daedra = true, melee = true, mobile = true },
    },
    {
        id = 'requiem_conj_summon_flame_atronach',
        nameKey = 'SpellSummonFlameAtronachName',
        school = 'conjuration', rank = 'apprentice',
        effectId = 'summonflameatronach',
        markerEffectId = 'requiem_fx_conj_flame_atronach',
        creatureGmst = 'sMagicFlameAtronachID',
        tags = { summon = true, daedra = true, atronach = true, fire = true, caster = true },
    },

    {
        id = 'requiem_conj_summon_greater_bonewalker',
        nameKey = 'SpellSummonGreaterBonewalkerName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summongreaterbonewalker',
        markerEffectId = 'requiem_fx_conj_greater_bonewalker',
        creatureGmst = 'sMagicGreaterBonewalkerID',
        tags = { summon = true, undead = true, melee = true, debuff = true, tank = true },
    },
    {
        id = 'requiem_conj_summon_dremora',
        nameKey = 'SpellSummonDremoraName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summondremora',
        markerEffectId = 'requiem_fx_conj_dremora',
        creatureGmst = 'sMagicDremoraID',
        -- Requiem uses a three-rank Dremora progression inspired by Oblivion:
        -- Kynval -> Markynaz -> Valkynaz. Installed matching records are only
        -- templates; the runtime still creates a dedicated Requiem summon record.
        variantSearch = {
            potent = {
                groups = { { 'dremora' }, { 'markynaz' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'markynaz' },
            },
            superior = {
                groups = { { 'dremora' }, { 'valkynaz' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'valkynaz' },
            },
        },
        tags = { summon = true, daedra = true, humanoid = true, melee = true },
    },
    {
        id = 'requiem_conj_summon_frost_atronach',
        nameKey = 'SpellSummonFrostAtronachName',
        school = 'conjuration', rank = 'adept',
        effectId = 'summonfrostatronach',
        markerEffectId = 'requiem_fx_conj_frost_atronach',
        creatureGmst = 'sMagicFrostAtronachID',
        tags = { summon = true, daedra = true, atronach = true, frost = true, tank = true },
    },

    {
        id = 'requiem_conj_summon_hunger',
        nameKey = 'SpellSummonHungerName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonhunger',
        markerEffectId = 'requiem_fx_conj_hunger',
        creatureGmst = 'sMagicHungerID',
        tags = { summon = true, daedra = true, caster = true, debuff = true },
    },
    {
        id = 'requiem_conj_summon_daedroth',
        nameKey = 'SpellSummonDaedrothName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summondaedroth',
        markerEffectId = 'requiem_fx_conj_daedroth',
        creatureGmst = 'sMagicDaedrothID',
        tags = { summon = true, daedra = true, melee = true, caster = true },
    },
    {
        id = 'requiem_conj_summon_winged_twilight',
        nameKey = 'SpellSummonWingedTwilightName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonwingedtwilight',
        markerEffectId = 'requiem_fx_conj_winged_twilight',
        creatureGmst = 'sMagicWingedTwilightID',
        tags = { summon = true, daedra = true, mobile = true },
    },
    {
        id = 'requiem_conj_summon_storm_atronach',
        nameKey = 'SpellSummonStormAtronachName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonstormatronach',
        markerEffectId = 'requiem_fx_conj_storm_atronach',
        creatureGmst = 'sMagicStormAtronachID',
        tags = { summon = true, daedra = true, atronach = true, shock = true, caster = true },
    },

    {
        id = 'requiem_conj_summon_ogrim',
        nameKey = 'SpellSummonOgrimName',
        school = 'conjuration', rank = 'expert',
        -- Morrowind has the creature but no native Summon Ogrim magic effect.
        -- Reuse Daedroth only as the harmless marker effect template; Lua owns
        -- the actual creature instance. Prefer a summon-specific Ogrim record
        -- when one exists, with the vanilla `ogrim` record as fallback.
        effectId = 'summondaedroth',
        markerEffectId = 'requiem_fx_conj_ogrim',
        creatureId = 'ogrim',
        creatureSearch = {
            groups = { { 'ogrim' } },
            exclude = { 'titan', '_az', 'unique', 'boss' },
            prefer = { 'summon' },
        },
        -- Knowledge of Oblivion should use a real Ogrim Titan from installed
        -- data when one is available. Otherwise a dedicated Requiem variant
        -- record is generated from the ordinary Ogrim.
        variantSearch = {
            potent = {
                groups = { { 'ogrim' }, { 'titan' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'titan' },
            },
            superior = {
                groups = { { 'ogrim' }, { 'titan' } },
                exclude = { 'unique', 'boss', 'quest' },
                prefer = { 'summon', 'titan' },
            },
        },
        tags = { summon = true, daedra = true, melee = true, tank = true },
    },

    {
        id = 'requiem_conj_summon_bonelord',
        nameKey = 'SpellSummonBonelordName',
        school = 'conjuration', rank = 'expert',
        effectId = 'summonbonelord',
        markerEffectId = 'requiem_fx_conj_bonelord',
        creatureGmst = 'sMagicBonelordID',
        tags = { summon = true, undead = true, caster = true, debuff = true, elite = true },
    },
    {
        id = 'requiem_conj_summon_lich',
        nameKey = 'SpellSummonLichName',
        school = 'conjuration', rank = 'master',
        -- Tribunal supplies a stable generic Lich creature but no native
        -- Summon Lich magic effect. Bonelord is used only as the marker
        -- effect template; Lua owns the spawned creature instance.
        effectId = 'summonbonelord',
        markerEffectId = 'requiem_fx_conj_lich',
        creatureId = 'lich',
        tags = { summon = true, undead = true, caster = true, elite = true },
    },
    {
        id = 'requiem_conj_summon_golden_saint',
        nameKey = 'SpellSummonGoldenSaintName',
        school = 'conjuration', rank = 'master',
        effectId = 'summongoldensaint',
        markerEffectId = 'requiem_fx_conj_golden_saint',
        creatureGmst = 'sMagicGoldenSaintID',
        tags = { summon = true, daedra = true, elite = true, humanoid = true, aureal = true, twoRankElite = true },
    },
    {
        id = 'requiem_conj_summon_dark_seducer',
        nameKey = 'SpellSummonDarkSeducerName',
        school = 'conjuration', rank = 'master',
        -- TD supplies the creature/spell family. The Golden Saint native effect
        -- is used only as the custom marker's visual/template source.
        effectId = 'summongoldensaint',
        markerEffectId = 'requiem_fx_conj_dark_seducer',
        creatureSearch = {
            sourcePrefixes = { 't_', 'ab_' },
            groups = { { 'seducer' }, { 'dark' } },
            exclude = { 'test', 'unique', 'boss' },
            prefer = { 'summon' },
        },
        tags = { summon = true, daedra = true, elite = true, humanoid = true, mazken = true, twoRankElite = true },
    },

    -- v0.96z81hb: agreed Bound Weapon spell lineup.
    -- Novice: dagger only. Apprentice: every other supported weapon archetype.
    -- These use Lua-owned temporary weapon instances; the marker effect only
    -- carries the spell duration/icon through the normal Requiem magic stack.
    {
        id = 'requiem_conj_bound_dagger', nameKey = 'SpellBoundDaggerName',
        school = 'conjuration', rank = 'novice', kind = 'boundWeapon',
        effectId = 'bounddagger', markerEffectId = 'requiem_fx_conj_bound_dagger',
        boundItemId = 'requiem_bound_dagger',
        tags = { boundWeapon = true, melee = true, shortBlade = true },
    },
    {
        id = 'requiem_conj_bound_shortsword', nameKey = 'SpellBoundShortswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'bounddagger', markerEffectId = 'requiem_fx_conj_bound_shortsword',
        boundItemId = 'requiem_bound_shortsword',
        tags = { boundWeapon = true, melee = true, shortBlade = true },
    },
    {
        id = 'requiem_conj_bound_longsword', nameKey = 'SpellBoundLongswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongsword', markerEffectId = 'requiem_fx_conj_bound_longsword',
        boundItemId = 'requiem_bound_longsword',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_greatsword', nameKey = 'SpellBoundGreatswordName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongsword', markerEffectId = 'requiem_fx_conj_bound_greatsword',
        boundItemId = 'requiem_bound_greatsword',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_waraxe', nameKey = 'SpellBoundWarAxeName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundbattleaxe', markerEffectId = 'requiem_fx_conj_bound_waraxe',
        boundItemId = 'requiem_bound_waraxe',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_battleaxe', nameKey = 'SpellBoundBattleaxeName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundbattleaxe', markerEffectId = 'requiem_fx_conj_bound_battleaxe',
        boundItemId = 'requiem_bound_battleaxe',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_mace', nameKey = 'SpellBoundMaceName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_mace',
        boundItemId = 'requiem_bound_mace',
        tags = { boundWeapon = true, melee = true, oneHanded = true },
    },
    {
        id = 'requiem_conj_bound_warhammer', nameKey = 'SpellBoundWarhammerName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_warhammer',
        boundItemId = 'requiem_bound_warhammer',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_staff', nameKey = 'SpellBoundStaffName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundmace', markerEffectId = 'requiem_fx_conj_bound_staff',
        boundItemId = 'requiem_bound_staff',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_spear', nameKey = 'SpellBoundSpearName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundspear', markerEffectId = 'requiem_fx_conj_bound_spear',
        boundItemId = 'requiem_bound_spear',
        tags = { boundWeapon = true, melee = true, twoHanded = true },
    },
    {
        id = 'requiem_conj_bound_heavy_bow', nameKey = 'SpellBoundHeavyBowName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongbow', markerEffectId = 'requiem_fx_conj_bound_heavy_bow',
        boundItemId = 'requiem_bound_heavy_bow', boundAmmoId = 'requiem_bound_arrow', boundAmmoCount = 50,
        tags = { boundWeapon = true, ranged = true, bow = true, heavy = true },
    },
    {
        id = 'requiem_conj_bound_heavy_crossbow', nameKey = 'SpellBoundHeavyCrossbowName',
        school = 'conjuration', rank = 'apprentice', kind = 'boundWeapon',
        effectId = 'boundlongbow', markerEffectId = 'requiem_fx_conj_bound_heavy_crossbow',
        boundItemId = 'requiem_bound_heavy_crossbow', boundAmmoId = 'requiem_bound_bolt', boundAmmoCount = 50,
        tags = { boundWeapon = true, ranged = true, crossbow = true, heavy = true },
    },
    {
        id = 'requiem_conj_bound_armor', nameKey = 'SpellBoundArmorName',
        school = 'conjuration', rank = 'adept', kind = 'boundArmor',
        effectId = 'boundcuirass', markerEffectId = 'requiem_fx_conj_bound_armor',
        tags = { boundArmor = true, defensive = true, mediumArmor = true },
    },
    {
        id = 'requiem_conj_bound_shield', nameKey = 'SpellBoundShieldName',
        school = 'conjuration', rank = 'adept', kind = 'boundShield',
        effectId = 'boundshield', markerEffectId = 'requiem_fx_conj_bound_shield',
        tags = { boundShield = true, defensive = true, mediumArmor = true, shield = true },
    },
    {
        id = 'requiem_conj_summon_dremora_lord',
        nameKey = 'SpellSummonDremoraLordName',
        school = 'conjuration', rank = 'master',
        effectId = nil,
        markerEffectId = nil,
        creatureGmst = nil,
        implemented = false,
        tags = { summon = true, daedra = true, elite = true, humanoid = true, melee = true },
    },
}

local byId = {}
for _,def in pairs(require('scripts.Requiem.balance_config').detection.spells) do
    M.spells[#M.spells+1]={id=def.spellId,school='mysticism',rank=def.rank,lifetime='channelled',
        nameKey='Detect'..def.key..'EffectName',descriptionKey='SpellDetect'..def.key..'Description',
        tags={concentration=true,detection=true},rare=def.rare}
end

for _, spell in ipairs(M.spells) do
    if spell.implemented == nil then spell.implemented = true end
    spell.descriptionKey = spell.descriptionKey or spell.nameKey:gsub('Name$', 'Description')
    if spell.school=='destruction' and spell.id=='requiem_firesparks'
        and require('scripts.Requiem.balance_config').destructionStreams.burningEnabled then
        spell.descriptionKey=spell.descriptionKey..'Elemental'
    end
    byId[string.lower(spell.id)] = spell
end

function M.get(id)
    if type(id) ~= 'string' then return nil end
    return byId[string.lower(id)]
end

function M.implemented()
    local out = {}
    for _, spell in ipairs(M.spells) do
        if spell.implemented ~= false then out[#out + 1] = spell end
    end
    return out
end

function M.forSchool(school, implementedOnly)
    school = string.lower(tostring(school or ''))
    local out = {}
    for _, spell in ipairs(M.spells) do
        if spell.school == school and (not implementedOnly or spell.implemented ~= false) then
            out[#out + 1] = spell
        end
    end
    return out
end

function M.hasTag(spellOrId, tag)
    local spell = type(spellOrId) == 'table' and spellOrId or M.get(spellOrId)
    return spell ~= nil and type(spell.tags) == 'table' and spell.tags[tag] == true
end

return M
