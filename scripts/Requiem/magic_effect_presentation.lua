-- Shared outcome presentation for the Magic window and optional HUD.
-- Native hostility stays authoritative for gameplay; inert carriers need
-- presentation-only overrides to describe their actual effect on the wearer.
local core=require('openmw.core')
local icons=require('scripts.Requiem.magic_icons')
local balance=require('scripts.Requiem.balance_config')
local timedBuff=require('scripts.Requiem.timed_self_buff')
local alchemy=require('scripts.Requiem.alchemy_mvp_effects')
local M={adverseColor='bf5542'} -- Existing light Health red used by the HUD.
-- Short wearer-facing explanations, separate from spell preparation/cost text.
-- Match identities, never record names or visual templates: Frost Shield is
-- not necessarily our Frost Cloak, and a selector's magnitude is not its DPS.
local descriptions={
    silence='ActiveEffectSilence',sound='ActiveEffectSound',blind='ActiveEffectBlind',
    paralyze='ActiveEffectParalysis',requiem_poison_paralysis='ActiveEffectParalysis',
    poison='ActiveEffectPoison',firedamage='ActiveEffectFireDamage',
    frostdamage='ActiveEffectFrostDamage',shockdamage='ActiveEffectShockDamage',
    damagehealth='ActiveEffectDamageHealth',damagemagicka='ActiveEffectDamageMagicka',
    damagefatigue='ActiveEffectDamageFatigue',drainhealth='ActiveEffectDrainHealth',
    drainmagicka='ActiveEffectDrainMagicka',drainfatigue='ActiveEffectDrainFatigue',
    damageattribute='ActiveEffectDamageAttribute',drainattribute='ActiveEffectDrainAttribute',
    damageskill='ActiveEffectDamageSkill',drainskill='ActiveEffectDrainSkill',
    absorbhealth='ActiveEffectAbsorbHealth',absorbmagicka='ActiveEffectAbsorbMagicka',
    absorbfatigue='ActiveEffectAbsorbFatigue',burden='ActiveEffectBurden',
    weaknesstofire='ActiveEffectWeaknessFire',weaknesstofrost='ActiveEffectWeaknessFrost',
    weaknesstoshock='ActiveEffectWeaknessShock',weaknesstomagicka='ActiveEffectWeaknessMagic',
    weaknesstopoison='ActiveEffectWeaknessPoison',
    restorehealth='ActiveEffectRestoreHealth',restoremagicka='ActiveEffectRestoreMagicka',
    restorefatigue='ActiveEffectRestoreFatigue',
    fortifyattribute='ActiveEffectFortifyAttribute',fortifyskill='ActiveEffectFortifySkill',
    resistfire='ActiveEffectResistFire',resistfrost='ActiveEffectResistFrost',
    resistshock='ActiveEffectResistShock',resistmagicka='ActiveEffectResistMagic',
    resistpoison='ActiveEffectResistPoison',
    light='ActiveEffectLight',waterbreathing='ActiveEffectWaterBreathing',
    waterwalking='ActiveEffectWaterWalking',levitate='ActiveEffectLevitation',
    slowfall='ActiveEffectSlowFall',
    requiem_illusion_invisibility_selector='AlchemyPotionInvisibilityEffectDescription',
}
local statusDescriptions={
    skoomaLethargy='SkoomaLethargyDescription',
    burning='ActiveEffectBurning',jolt='ActiveEffectJolt',freeze='ActiveEffectFreeze',
    shock='ActiveEffectShock',light='ActiveEffectLight',silence='ActiveEffectSilence',
    sound='ActiveEffectSound',blind='ActiveEffectBlind',calm='ActiveEffectCalm',
    fear='ActiveEffectFear',frenzy='ActiveEffectFrenzy',sleep='ActiveEffectSleep',
    nightmare='ActiveEffectNightmare',charm='ActiveEffectCharm',courage='ActiveEffectCourage',
}
local pureDescriptions={
    disposition='FortifyDispositionEffectDescription',
    maxHealth='PureMaxHealthEffectDescription',maxMagicka='PureMaxMagickaEffectDescription',
    maxFatigue='PureMaxFatigueEffectDescription',maxMagickaPenalty='ItemMaxMagickaPenaltyEffectDescription',
    healthRegeneration='ActiveEffectHealthRegeneration',magickaRegeneration='ActiveEffectMagickaRegeneration',
    fatigueRegeneration='ActiveEffectFatigueRegeneration',
    healthRegenerationPenalty='HealthRegenPenaltyEffectDescription',
    fatigueRegenerationPenalty='FatigueRegenPenaltyEffectDescription',
    movementSlow='MovementSlowEffectDescription',attackSlow='AttackSlowEffectDescription',
    movementSpeedPenalty='ItemMovementSpeedPenaltyEffectDescription',
    movementSpeed='ActiveEffectMovementSpeed',carryWeight='ActiveEffectCarryWeight',
    meleeDamage='ActiveEffectMeleeDamage',shortBladeDamage='ActiveEffectShortBladeDamage',
    rangedDamage='ActiveEffectRangedDamage',handToHandDamage='ActiveEffectUnarmedDamage',
    attackSpeed='PureAttackSpeedEffectDescription',staminaCostReduction='StaminaCostReductionEffectDescription',
    spellPreparationPenalty='ActiveEffectSound',
    guardHealing='ItemGuardHealingEffectDescription',guardFatigueRestore='ItemGuardFatigueRestoreEffectDescription',
    guardHealthAbsorb='ItemGuardHealthAbsorbEffectDescription',vampiricAura='ItemVampiricAuraEffectDescription',
    poisonAura='ItemPoisonAuraEffectDescription',
    undeadSummonDuration='ItemUndeadSummonDurationEffectDescription',
    daedraSummonDuration='ItemDaedraSummonDurationEffectDescription',summonDuration='ItemSummonDurationEffectDescription',
    allMeleeDamage='ItemAllMeleeDamageEffectDescription',fireSpellDamage='ItemFireSpellDamageEffectDescription',
    axeDamage='ItemAxeDamageEffectDescription',longBladeDamage='ItemLongBladeDamageEffectDescription',
    spearDamage='ItemSpearDamageEffectDescription',bluntDamage='ItemBluntDamageEffectDescription',
    shortBladeAttackSpeed='ItemShortBladeAttackSpeedEffectDescription',bowDrawSpeed='BowDrawSpeedEffectDescription',
    lightArmorPerPiece='ItemLightArmorPerPieceEffectDescription',mediumArmorPerPiece='ItemMediumArmorPerPieceEffectDescription',
    heavyArmorPerPiece='ItemHeavyArmorPerPieceEffectDescription',unarmoredArmor='ItemUnarmoredArmorEffectDescription',
    smithingImprovement='ItemSmithingImprovementEffectDescription',
    weaponChargeCostReduction='ItemWeaponChargeCostReductionEffectDescription',jumpHeight='ItemJumpHeightEffectDescription',
    spellCostReductionAlteration='ItemSpellCostReductionAlterationEffectDescription',
    spellCostReductionRestoration='ItemSpellCostReductionRestorationEffectDescription',
    spellCostReductionDestruction='ItemSpellCostReductionDestructionEffectDescription',
    spellCostReductionIllusion='ItemSpellCostReductionIllusionEffectDescription',
    spellCostReductionConjuration='ItemSpellCostReductionConjurationEffectDescription',
    spellCostReductionMysticism='ItemSpellCostReductionMysticismEffectDescription',
    blur='BlurEffectDescription',muffle='ActiveEffectMuffle',
}
local markerDescriptions={}
local cloakDescriptions={fire='FireCloakDescription',frost='FrostCloakDescription',shock='LightningCloakDescription'}
local cloakDetailsKeys={
    fire={damage='ActiveCloakFireDamage',resistance='ActiveCloakFrostResistance'},
    frost={damage='ActiveCloakFrostDamage',resistance='ActiveCloakFireResistance'},
    shock={damage='ActiveCloakShockDamage',resistance='ActiveCloakShockResistance'},
}
local cloakElements={}
for id,def in pairs(balance.destructionCloaks.spells) do
    descriptions[id..'_selector']=cloakDescriptions[def.element]
    markerDescriptions[id..'_selector']=true
    cloakElements[id..'_selector']=def.element
end
local penalties={maxMagickaPenalty=true,movementSpeedPenalty=true,
    spellPreparationPenalty=true,healthRegenerationPenalty=true,fatigueRegenerationPenalty=true}
local harmfulEffects={}
local pureValues={}
for key,def in pairs(balance.pureBonuses.effects) do
    local harmful=def.harmful==true or penalties[key]==true
    harmfulEffects[def.id]=harmful
    descriptions[def.id]=pureDescriptions[key]
    pureValues[def.id]={key=key,unit=def.unit,penalty=harmful}
    for _,id in ipairs(timedBuff.effectAliases(key)) do
        harmfulEffects[id]=harmful
        descriptions[id]=pureDescriptions[key]
        pureValues[id]=pureValues[def.id]
    end
end
for key,def in pairs(alchemy.effects) do
    if alchemy.isPoison(key) then
        harmfulEffects[def.magicEffectId]=true
        if def.bottleEffectId then harmfulEffects[def.bottleEffectId]=true end
    end
end
local harmfulStatuses={burning=true,jolt=true,freeze=true,shock=true,
    skoomaLethargy=true,
    blind=true,sound=true,silence=true,sleep=true,nightmare=true,fear=true,frenzy=true}
for _,def in pairs(balance.illusion.controls) do
    for _,id in pairs({def.markerEffectId,def.humanoidEffectId,def.creatureEffectId}) do
        if id:match('^requiem_') then
            harmfulEffects[id]=harmfulStatuses[def.kind]==true
            descriptions[id]=statusDescriptions[def.kind]
            markerDescriptions[id]=true
        end
    end
end
local function amount(value)
    return (string.format('%.2f',value):gsub('0+$',''):gsub('%.$',''))
end
local function finite(value)
    return type(value)=='number' and value==value and value~=math.huge and value~=-math.huge
end
local function signed(value)
    return value<0 and '−'..amount(-value) or '+'..amount(value)
end
local function clamp(value,maximum)return math.max(0,math.min(value,maximum))end
local function blindNumbers(power,L)
    local cfg=balance.combat.avoidance
    local blind=cfg.blind
    local visual=balance.illusion.blindPenalty
    local chance=cfg.enabled~=false and blind.enabled==true
        and clamp(power*blind.chancePerMagnitude,math.min(1,cfg.maxChance))*100 or 0
    local lines={L('ActiveNumericBlindMiss',{value=amount(chance),cap=amount(cfg.maxChance*100)})}
    local veil=visual.playerVisual
    if veil.enabled then
        local dark=veil.maxOpacity*clamp(power/visual.maxPower,1)^veil.powerExponent*100
        lines[#lines+1]=L('ActiveNumericBlindDarkness',{value=amount(dark)})
    end
    return table.concat(lines,'\n')
end
local nativeRates={poison=true,firedamage=true,frostdamage=true,shockdamage=true,
    damagehealth=true,damagemagicka=true,damagefatigue=true,
    restorehealth=true,restoremagicka=true,restorefatigue=true,
    absorbhealth=true,absorbmagicka=true,absorbfatigue=true}
local nativePercent={resistfire=true,resistfrost=true,resistshock=true,resistmagicka=true,
    resistpoison=true,resistparalysis=true,resistnormalweapons=true,
    resistcommondisease=true,resistblightdisease=true,resistcorprusdisease=true,
    weaknesstofire=true,weaknesstofrost=true,weaknesstoshock=true,weaknesstomagicka=true,
    weaknesstopoison=true,weaknesstonormalweapons=true,weaknesstocommondisease=true,
    weaknesstoblightdisease=true,weaknesstocorprusdisease=true,chameleon=true,spellabsorption=true}
local nativeFlat={drainhealth=-1,drainmagicka=-1,drainfatigue=-1,
    damageattribute=-1,drainattribute=-1,damageskill=-1,drainskill=-1,
    fortifyattribute=1,fortifyskill=1,fortifyhealth=1,fortifymagicka=1,fortifyfatigue=1,
    burden=1,feather=1,shield=1}
local pureRates={guardHealing=true,guardFatigueRestore=true,vampiricAura=true,poisonAura=true}
local resistanceCaps={resistfire='elementalResistancePercent',resistfrost='elementalResistancePercent',
    resistshock='elementalResistancePercent',resistmagicka='magicResistancePercent',
    resistpoison='poisonResistancePercent',resistcommondisease='diseaseResistancePercent',
    resistblightdisease='diseaseResistancePercent'}
local function absorptionNumbers(value,L)
    local cap=clamp(balance.characterSheet.caps.spellAbsorptionPercent,100)
    return L('ActiveNumericAbsorption',{value=amount(clamp(value,cap)),cap=amount(cap)})
end
local function numericDescription(id,context,L)
    if not context or not finite(context.magnitude) then return nil end
    local value=context.magnitude
    local name=context.name
    if id==balance.illusion.blindPenalty.effectId then return blindNumbers(value,L)end
    if id=='sound' then return L('ActiveNumericPreparation',{value=amount(value)})end
    local pure=pureValues[id]
    if pure then
        if pure.key=='dialogueSkillUnlock' then
            local record=core.magic.effects.records[id]
            return record and record.description -- permission, not a numerical bonus
        end
        if pure.key=='healthRegeneration' then
            return L('ActiveNumericHealthRegeneration',{
                value=amount(balance.healthRegen.basePercentMaxHealthPerSecond*value/100)})
        end
        if pure.key=='spellPreparationPenalty' then return L('ActiveNumericPreparation',{value=amount(value)})end
        if pure.key=='spellAbsorption' then return absorptionNumbers(value,L)end
        if pure.key=='blur' then
            local cfg=balance.combat.avoidance
            local chance=cfg.enabled~=false and cfg.blur.enabled
                and clamp(value*cfg.blur.chancePerMagnitude,math.min(1,cfg.maxChance))*100 or 0
            return L('ActiveNumericAvoidance',{value=amount(chance),cap=amount(cfg.maxChance*100)})
        end
        if pureRates[pure.key] then return L('ActiveNumericRate',{name=name,value=amount(value)})end
        if pure.key=='guardHealthAbsorb' then return L('ActiveNumericBlockAbsorb',{value=amount(value)})end
        if pure.key=='lightArmorPerPiece' or pure.key=='mediumArmorPerPiece' or pure.key=='heavyArmorPerPiece' then
            return L('ActiveNumericArmorPerPiece',{value=amount(value)})
        end
        if pure.key=='movementSlow' or pure.key=='attackSlow' then
            return L('ActiveNumericStrongestPenalty',{name=name,value=amount(value)})
        end
        return L(pure.unit=='percent' and 'ActiveNumericPercent' or 'ActiveNumericFlat',
            {name=name,value=signed(pure.penalty and -value or value)})
    end
    if nativeRates[id] then return L('ActiveNumericRate',{name=name,value=amount(value)})end
    if id=='spellabsorption' then return absorptionNumbers(value,L)end
    if resistanceCaps[id] then
        return L('ActiveNumericResistance',{name=name,value=signed(value),
            cap=amount(balance.characterSheet.caps[resistanceCaps[id]])})
    end
    if nativePercent[id] then return L('ActiveNumericPercent',{name=name,value=signed(value)})end
    if nativeFlat[id] then
        return L('ActiveNumericFlat',{name=name,value=signed(value*nativeFlat[id])})
    end
end
local function cloakDescription(id,description,details,L)
    local keys=cloakDetailsKeys[cloakElements[id]]
    if not keys or not details then return description end
    local lines={description,L('ActiveCloakBeforeProtection'),
        L(keys.damage,{value=amount(details.healthDps)})}
    if details.fatigueDps then lines[#lines+1]=L('ActiveCloakFatigueDamage',{value=amount(details.fatigueDps)}) end
    if details.magickaDps then lines[#lines+1]=L('ActiveCloakMagickaDamage',{value=amount(details.magickaDps)}) end
    if details.burnDps and details.burnDps>0 then
        lines[#lines+1]=L('ActiveCloakBurning',{value=amount(details.burnDps),duration=amount(details.burnDuration)})
    end
    if details.resistance then lines[#lines+1]=L(keys.resistance,{value=amount(details.resistance)}) end
    return table.concat(lines,'\n')
end
function M.effectDetail(id,summary,L,details,context)
    if id==balance.alchemyMvp.skooma.effectId then
        return L('SkoomaEuphoriaDescription',require('scripts.Requiem.skooma_rules').descriptionParams())
    end
    local canonical=icons.activeEffectId(id)
    local key=descriptions[id] or descriptions[canonical]
    local numeric=numericDescription(id,context,L)
    local record=core.magic.effects.records[id]
    local description=key and L(key) or pureValues[id] and record and record.description
    if numeric then return description and description~='' and description..'\n'..numeric or numeric end
    if not key then return summary end
    description=cloakDescription(id,description,details,L)
    if markerDescriptions[id] then return description end
    -- A third-party formatter may already include this same explanation.
    if summary:find(description,1,true) then return summary end
    return summary..'\n'..description
end
function M.statusDescription(kind,L,details)
    if details and details.effectId then
        return M.effectDetail(details.effectId,'',L,nil,{magnitude=details.power,name=L(details.nameKey)})
    end
    local key=statusDescriptions[kind]
    if not key then return nil end
    local lines={L(key,kind=='skoomaLethargy' and {percent=details and details.power or 0,
        minutes=balance.alchemyMvp.skooma.lethargySeconds/60} or nil)}
    if details then
        if kind=='burning' and finite(details.healthDps) then
            lines[#lines+1]=L('ActiveNumericHealthLoss',{value=amount(details.healthDps)})
        elseif kind=='jolt' and finite(details.healthDps) and finite(details.magickaDps) then
            lines[#lines+1]=L('ActiveNumericHealthLoss',{value=amount(details.healthDps)})
            lines[#lines+1]=L('ActiveNumericMagickaLoss',{value=amount(details.magickaDps)})
        elseif finite(details.power) then
            if kind=='blind' then lines[#lines+1]=blindNumbers(details.power,L)
            elseif kind=='sound' then lines[#lines+1]=L('ActiveNumericPreparation',{value=amount(details.power)})
            elseif kind=='nightmare' then lines[#lines+1]=L('ActiveNumericHealthLoss',{value=amount(details.power)})
            elseif kind=='charm' then lines[#lines+1]=L('ActiveNumericCharm',{value=signed(details.power)})
            elseif kind=='calm' or kind=='fear' or kind=='frenzy' or kind=='sleep' then
                lines[#lines+1]=L('ActiveNumericControlLevel',{value=amount(details.power)})
            end
        end
    end
    return table.concat(lines,'\n')
end
function M.isHarmful(id)
    local canonical=icons.activeEffectId(id)
    local harmful=harmfulEffects[id]
    if harmful==nil then harmful=harmfulEffects[canonical] end
    if harmful~=nil then return harmful end
    local record=core.magic.effects.records[canonical] or core.magic.effects.records[id]
    return record~=nil and record.harmful==true
end
function M.isHarmfulStatus(kind)
    return harmfulStatuses[kind]==true
end
return M
