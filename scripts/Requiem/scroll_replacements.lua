-- Exact approved official BOOK aliases. Preserve each original item ID.
-- This table selects a complete existing scroll profile, not native ENCH effects.
local M = {}

-- Preserve the incoming localized BOOK name unless it promises an effect
-- that its replacement no longer provides. Keep the original author/imagery.
M.nameOverrides = {
    sc_galmsesseal = 'OriginalScrollGalmesUnsealingName',
    sc_radrenesspellbreaker = 'OriginalScrollRadrenePurificationName',
    sc_fphyggisgemfeeder = 'OriginalScrollFphyggiSpiritSightName',
    sc_manarape = 'OriginalScrollMagickaWitheringName',
    sc_mindfeeder = 'OriginalScrollShackledMindName',
    sc_bloodthief = 'OriginalScrollShackledFleshName',
    sc_princeovsbrightball = 'OriginalScrollPrinceOvKeenEyeName',
    sc_tranasasspellmire = 'OriginalScrollTranasaFifthBarrierName',
    sc_tranasasspelltwist = 'OriginalScrollTranasaSixthBarrierName',
    sc_tranasasspelltrap = 'OriginalScrollTranasaSeventhBarrierName',
}

M.entries = {
    {recordId='sc_bodily_restoration',targetKey='healSelf2'},
    {recordId='sc_hiddenkiller',targetKey='illusionInvisibility'},
    {recordId='sc_chappy_sniper_test',targetKey='illusionInvisibility'},
    {recordId='sc_alvusiaswarping',targetKey='illusionSilence'},
    {recordId='sc_argentglow',targetKey='healingAura1'},
    {recordId='sc_balefulsuffering',targetKey='illusionFear'},
    {recordId='sc_blackdeath',targetKey='lightningJolt'},
    {recordId='sc_blackdespair',targetKey='illusionFear'},
    {recordId='sc_blackfate',targetKey='illusionBlind'},
    {recordId='sc_blackmind',targetKey='illusionSilence'},
    {recordId='sc_blackscorn',targetKey='illusionFrenzy'},
    {recordId='sc_blacksloth',targetKey='illusionBlind'},
    {recordId='sc_blackstorm',targetKey='chainLightning'},
    {recordId='sc_blackweakness',targetKey='burden'},
    {recordId='sc_bloodfire',targetKey='healingAura1'},
    {recordId='sc_bloodthief',targetKey='burden'},
    {recordId='sc_brevasavertedeyes',targetKey='illusionInvisibility'},
    {recordId='sc_celerity',targetKey='jump'},
    {recordId='sc_corruptarcanix',targetKey='illusionSilence'},
    {recordId='sc_cureblight_ranged',targetKey='cureBlightTouch'},
    {recordId='sc_daerirsmiracle',targetKey='cureBlight'},
    {recordId='sc_dawnsprite',targetKey='jump'},
    {recordId='sc_daydenespanacea',targetKey='cureCommon'},
    {recordId='sc_daynarsairybubble',targetKey='waterBreathing'},
    {recordId='sc_dedresmasterfuleye',targetKey='illusionCalm'},
    {recordId='sc_didalasknack',targetKey='illusionCharm'},
    {recordId='sc_drathissoulrot',targetKey='lightningJolt'},
    {recordId='sc_drathiswinterguest',targetKey='icyShard'},
    {recordId='sc_ekashslocksplitter',targetKey='knockMaster'},
    {recordId='sc_elementalburstfire',targetKey='fireball'},
    {recordId='sc_elementalburstfrost',targetKey='icesphere'},
    {recordId='sc_elementalburstshock',targetKey='chainLightning'},
    {recordId='sc_elevramssty',targetKey='illusionBlind'},
    {recordId='sc_fadersleadenflesh',targetKey='burden'},
    {recordId='sc_feldramstrepidation',targetKey='illusionFear'},
    {recordId='sc_fiercelyroastthyenemy_unique',targetKey='fireball'},
    {recordId='sc_fifthbarrier',targetKey='mageArmor5'},
    {recordId='sc_firstbarrier',targetKey='mageArmor1'},
    {recordId='sc_flamebane',targetKey='firebolt'},
    {recordId='sc_flameguard',targetKey='frostCloak'},
    {recordId='sc_fourthbarrier',targetKey='mageArmor4'},
    {recordId='sc_fphyggisgemfeeder',targetKey='detectPresence'},
    {recordId='sc_frostbane',targetKey='icyShard'},
    {recordId='sc_frostguard',targetKey='fireCloak'},
    {recordId='sc_galmsesseal',targetKey='knockExpert'},
    {recordId='sc_gamblersprayer',targetKey='detectContainer'},
    {recordId='sc_golnaraseyemaze',targetKey='illusionInvisibility'},
    {recordId='sc_gonarsgoad',targetKey='illusionFrenzy'},
    {recordId='sc_greaterdomination',targetKey='illusionCalm'},
    {recordId='sc_greydeath',targetKey='lightningJolt'},
    {recordId='sc_greydespair',targetKey='illusionFear'},
    {recordId='sc_greyfate',targetKey='illusionBlind'},
    {recordId='sc_greymind',targetKey='illusionSound'},
    {recordId='sc_greyscorn',targetKey='illusionFrenzy'},
    {recordId='sc_greysloth',targetKey='illusionBlind'},
    {recordId='sc_greyweakness',targetKey='burden'},
    {recordId='sc_healing',targetKey='healSelf2'},
    {recordId='sc_heartwise',targetKey='illusionCharm'},
    {recordId='sc_hellfire',targetKey='fireball'},
    {recordId='sc_illneasbreath',targetKey='icesphere'},
    {recordId='sc_inaschastening',targetKey='lightningBolt'},
    {recordId='sc_inasismysticfinger',targetKey='detectObjects'},
    {recordId='sc_insight',targetKey='detectEnchantment'},
    {recordId='sc_invisibility',targetKey='illusionInvisibility'},
    {recordId='sc_lesserdomination',targetKey='illusionCalm'},
    {recordId='sc_llirosglowingeye',targetKey='detectPresence'},
    {recordId='sc_lordmhasvengeance',targetKey='boundArmor'},
    {recordId='sc_mageseye',targetKey='detectEnchantment'},
    {recordId='sc_mageweal',targetKey='mageArmor5'},
    {recordId='sc_manarape',targetKey='lightningJolt'},
    {recordId='sc_messengerscroll',targetKey='summonScamp'},
    {recordId='sc_mindfeeder',targetKey='illusionSilence'},
    {recordId='sc_mondensinstigator',targetKey='illusionFrenzy'},
    {recordId='sc_nerusislockjaw',targetKey='illusionSilence'},
    {recordId='sc_ninthbarrier',targetKey='mageArmor7'},
    {recordId='sc_oathfast',targetKey='mageArmor3'},
    {recordId='sc_ondusisunhinging',targetKey='knockApprentice'},
    {recordId='sc_princeovsbrightball',targetKey='detectObjects'},
    {recordId='sc_psychicprison',targetKey='illusionSleep'},
    {recordId='sc_purityofbody',targetKey='cureBlight'},
    {recordId='sc_radiyasicymask',targetKey='frostCloak'},
    {recordId='sc_radrenesspellbreaker',targetKey='curePoison'},
    {recordId='sc_reddeath',targetKey='lightningJolt'},
    {recordId='sc_reddespair',targetKey='illusionFear'},
    {recordId='sc_redfate',targetKey='illusionBlind'},
    {recordId='sc_redmind',targetKey='illusionSound'},
    {recordId='sc_redscorn',targetKey='illusionFrenzy'},
    {recordId='sc_redsloth',targetKey='illusionBlind'},
    {recordId='sc_redweakness',targetKey='burden'},
    {recordId='sc_restoration',targetKey='healingAura1'},
    {recordId='sc_reynosbeastfinder',targetKey='detectLife'},
    {recordId='sc_reynosfins',targetKey='waterBreathing'},
    {recordId='sc_salensvivication',targetKey='curePoison'},
    {recordId='sc_savagemight',targetKey='boundBattleaxe'},
    {recordId='sc_secondbarrier',targetKey='mageArmor2'},
    {recordId='sc_selisfieryward',targetKey='fireCloak'},
    {recordId='sc_selynsmistslippers',targetKey='waterWalking'},
    {recordId='sc_sertisesporphyry',targetKey='illusionSleep'},
    {recordId='sc_shockbane',targetKey='lightningBolt'},
    {recordId='sc_shockguard',targetKey='lightningCloak'},
    {recordId='sc_sixthbarrier',targetKey='mageArmor6'},
    {recordId='sc_stormward',targetKey='lightningCloak'},
    {recordId='sc_summondaedroth_hto',targetKey='summonDaedroth'},
    {recordId='sc_summonflameatronach',targetKey='summonFlameAtronach'},
    {recordId='sc_summonfrostatronach',targetKey='summonFrostAtronach'},
    {recordId='sc_summongoldensaint',targetKey='summonGoldenSaint'},
    {recordId='sc_summonskeletalservant',targetKey='summonSkeletalMinion'},
    {recordId='sc_supremedomination',targetKey='illusionCalm'},
    {recordId='sc_taldamsscorcher',targetKey='firebolt'},
    {recordId='sc_telvinscourage',targetKey='illusionCourage'},
    {recordId='sc_tendilstrembling',targetKey='illusionFear'},
    {recordId='sc_tevilspeace',targetKey='illusionCalm'},
    {recordId='sc_tevralshawkshaw',targetKey='detectKey'},
    {recordId='sc_thirdbarrier',targetKey='mageArmor3'},
    {recordId='sc_tinurshoptoad',targetKey='jump'},
    {recordId='sc_toususabidingbeast',targetKey='illusionCourage'},
    {recordId='sc_tranasasspellmire',targetKey='mageArmor5'},
    {recordId='sc_tranasasspelltrap',targetKey='mageArmor7'},
    {recordId='sc_tranasasspelltwist',targetKey='mageArmor6'},
    {recordId='sc_ulmjuicedasfeather',targetKey='levitation'},
    {recordId='sc_uthshandofheaven',targetKey='levitation'},
    {recordId='sc_vaerminaspromise',targetKey='illusionCharm'},
    {recordId='sc_vigor',targetKey='healingAura1'},
    {recordId='sc_vitality',targetKey='healingAura1'},
    {recordId='sc_warriorsblessing',targetKey='healSelf2'},
    {recordId='sc_windform',targetKey='illusionInvisibility'},
    {recordId='sc_windwalker',targetKey='levitation'},
}

local entriesById = {}
for _, entry in ipairs(M.entries) do
    assert(not entriesById[entry.recordId], '[Requiem:ScrollReplacement] duplicate BOOK ID')
    entriesById[entry.recordId] = entry
end

local caches = setmetatable({}, {__mode='k'})
local function state(cfg)
    local keys, signature = {}, {}
    for _, key in ipairs(cfg.catalog or {}) do
        keys[key] = true
        signature[#signature + 1] = tostring(key)
    end
    signature = table.concat(signature, '\0')
    local cache = caches[cfg]
    if not cache or cache.signature ~= signature then
        cache = {signature=signature, declared=keys, aliases={}}
        caches[cfg] = cache
    end
    return cache
end

local function unchanged(cached, target)
    if not cached or cached.target ~= target then return false end
    for key, value in pairs(target) do
        if cached.snapshot[key] ~= value then return false end
    end
    for key, value in pairs(cached.snapshot) do
        if target[key] ~= value then return false end
    end
    return true
end

local function alias(cfg, entry, cache)
    -- Exact catalog membership is part of authority. A scoped catalog must not
    -- accidentally expose an original whose target school/profile is excluded.
    if not cache.declared[entry.targetKey] then return end
    local target = cfg[entry.targetKey]
    assert(type(target) == 'table' and target.recordId and target.spellId,
        '[Requiem:ScrollReplacement] invalid target '..entry.targetKey)
    local cached = cache.aliases[entry.recordId]
    if unchanged(cached, target) then return cached.definition end
    local def, snapshot = {}, {}
    for key, value in pairs(target) do def[key], snapshot[key] = value, value end
    def.originalRecordId = entry.recordId
    def.originalNameKey = M.nameOverrides[entry.recordId]
    def.replacementKey = entry.targetKey
    def.replacementRecordId = target.recordId
    def.recordId = entry.recordId
    def.templateBookId = entry.recordId
    -- Private identities prevent different original BOOKs from sharing a
    -- native selector, armor payload or saved lifetime.
    def.enchantmentId = 'requiem_'..entry.recordId..'_channel'
    def.markerEffectId = 'requiem_'..entry.recordId..'_marker'
    if target.armorSpellId then
        def.armorSpellId = 'requiem_'..entry.recordId..'_armor_payload'
    end
    if target.lifetimeSpellId then
        def.lifetimeSpellId = entry.recordId..'_lifetime'
    end
    cache.aliases[entry.recordId] = {target=target,snapshot=snapshot,definition=def}
    return def
end

function M.aliasDefinitions(cfg)
    local definitions, cache = {}, state(cfg)
    for _, entry in ipairs(M.entries) do
        local def = alias(cfg, entry, cache)
        if def then definitions[#definitions + 1] = def end
    end
    return definitions
end

-- Runtime lookup copies one profile, rather than all aliases every frame.
function M.aliasByRecord(cfg, recordId)
    local entry = entriesById[recordId]
    if entry then return alias(cfg, entry, state(cfg)) end
end

return M
