-- Plain-language, read-only explanations of authoritative Character values.
-- Source attribution is presentation only; unknown provenance stays explicitly
-- grouped instead of inventing an item, potion or perk.
local sourceIdentity=require('scripts.Requiem.magic_effect_source')
local M={}
M.apFamilies={
    {'shortblade_1h','onehanded'},{'sword_1h','onehanded'},{'waraxe_1h','onehanded'},{'mace_1h','onehanded'},
    {'greatsword_2h','twohanded'},{'battleaxe_2h','twohanded'},{'warhammer_2h','twohanded'},
    {'staff_2h','twohanded'},{'spear_2h','twohanded'},{'bow','ranged'},{'crossbow','ranged'},{'thrown','ranged'},
}
local function num(value)
    assert(type(value)=='number'and value==value and value>-math.huge and value<math.huge,'Unavailable statistic component')
    return value
end
local function text(value,signed)
    value=num(value);if math.abs(value)<.0005 then value=0 end
    return (string.format(signed and'%+.3f'or'%.3f',value):gsub('(%..-)0+$','%1'):gsub('%.$',''))
end
local function read(object,key)
    if object==nil then return nil end
    local ok,value=pcall(function()return object[key]end);if ok then return value end
end
function M.apProfile(data,family)
    if not data then return nil end
    for _,entry in ipairs(M.apFamilies)do
        if entry[1]==family then
            if entry[2]=='ranged'then return data.ranged and data.ranged[family]end
            for _,profile in ipairs(data.melee and data.melee[entry[2]]and data.melee[entry[2]].profiles or{})do
                if profile.subtype==family then return profile end
            end
        end
    end
end
local damage={
    StatsDamageMeleeLabel={'strength','attributeMeleeDamagePercent','pureMeleeDamagePercent','meleeDamage','AttributeStrength'},
    StatsDamageShortLabel={'agility','attributeShortBladeDamagePercent','pureShortBladeDamagePercent','shortBladeDamage','AttributeAgility'},
    StatsDamageRangedLabel={'agility','attributeRangedDamagePercent','pureRangedDamagePercent','rangedDamage','AttributeAgility'},
    StatsDamageUnarmedLabel={'strength','attributeHandToHandFlatBonus','pureHandToHandFlatBonus','handToHandDamage','AttributeStrength',true},
}
local defenses={
    StatsDefenseMagicLabel={'magic','resistmagicka','weaknesstomagicka'},
    StatsDefenseAbsorptionLabel={'spellAbsorption','spellabsorption'},
    StatsDefenseFireLabel={'fire','resistfire','weaknesstofire'},StatsDefenseFrostLabel={'frost','resistfrost','weaknesstofrost'},
    StatsDefenseShockLabel={'shock','resistshock','weaknesstoshock'},StatsDefensePoisonLabel={'poison','resistpoison','weaknesstopoison'},
    StatsDefenseCommonDiseaseLabel={'diseaseCommon','resistcommondisease','weaknesstocommondisease'},
    StatsDefenseBlightDiseaseLabel={'diseaseBlight','resistblightdisease','weaknesstoblightdisease'},
}
local special={
    StatsSpecialPhysicalReductionLabel={'physical','lessPhysicalDamage'},StatsSpecialMagicReductionLabel={'magic','lessMagicDamage'},
    StatsSpecialElementalReductionLabel={'elemental','lessElementalDamage'},StatsSpecialFireReductionLabel={'fire','lessFireDamage'},
    StatsSpecialFrostReductionLabel={'frost','lessFrostDamage'},StatsSpecialShockReductionLabel={'shock','lessShockDamage'},
    StatsSpecialPoisonReductionLabel={'poison','lessPoisonDamage'},
}
function M.describe(id,c)
    local L=c.L
    local lines,notes={},{}
    local function amount(value,unit,signed)
        local result=text(value,signed~=false)
        if unit=='rate'then return L('StatsPercentPerSecond',{value=result})end
        return result..(unit=='%'and'%'or'')
    end
    local function add(label,value,unit,always)
        value=num(value)
        if always or math.abs(value)>.0005 then lines[#lines+1]=label..': '..amount(value,unit)end
    end
    local function named(key,value,unit,always)return add(L(key),value,unit,always)end
    local function note(key,params)notes[#notes+1]=L(key,params)end
    local function finish(key,params)
        local body=L(key or('StatsExplain_'..id),params)
        if #notes>0 then body=body..'\n'..table.concat(notes,'\n')end
        return body..'\n\n'..L('StatsSourcesHeading')..'\n'..(#lines>0 and table.concat(lines,'\n')or L('StatsNoBonusSources'))
    end
    local function ids(keys)
        local result={}
        for _,key in ipairs(keys)do
            local definition=c.balance.pureBonuses and c.balance.pureBonuses.effects[key]
            result[definition and definition.id or key]=true
            for _,alias in ipairs(c.aliases and c.aliases(key)or{})do result[alias]=true end
        end
        return result
    end
    local sourceCache
    local function sources(keys)
        if not sourceCache then
            sourceCache={}
            local Actor=c.types.Actor or{}
            local Player=c.types.Player or{}
            local okSign,signId=pcall(function()return Player.getBirthSign and Player.getBirthSign(c.actor)end)
            if not okSign then signId=nil end
            local sign=read(read(Player.birthSigns,'records'),signId)
            local race
            if c.types.NPC and c.types.NPC.record then
                local okNative,native=pcall(c.types.NPC.record,c.actor)
                if not okNative then native=nil end
                race=read(read(c.types.NPC.races,'records'),read(native,'race'))
            end
            local ok,spells=pcall(function()return Actor.activeSpells and Actor.activeSpells(c.actor)end)
            if ok then
                for _,spell in pairs(spells or{})do
                    local kind,name=sourceIdentity.describe(spell,{types=c.types,core=c.core,interfaces=c.interfaces,sign=sign,race=race})
                    local label=L('StatsSource_'..kind)
                    if type(name)=='string'and name:find('%S')then label=label..' ('..name..')'end
                    for _,effect in pairs(spell.effects or{})do
                        local value=tonumber(effect.magnitudeThisFrame)
                        if value and value==value and value>-math.huge and value<math.huge
                            and (not effect.durationLeft or effect.durationLeft>0)then
                            sourceCache[#sourceCache+1]={id=effect.id,value=value,label=label,attribute=effect.affectedAttribute}
                        end
                    end
                end
                table.sort(sourceCache,function(a,b)
                    if a.label~=b.label then return a.label<b.label end
                    if a.id~=b.id then return tostring(a.id)<tostring(b.id)end
                    return a.value<b.value
                end)
            end
        end
        local wanted,matched=ids(keys),{}
        for _,source in ipairs(sourceCache)do if wanted[source.id]then matched[#matched+1]=source end end
        return matched
    end
    local function effects(total,keys,unit,scale,fallback)
        total=num(total);scale=scale or 1
        local matched=sources(keys);local sum=0
        for _,source in ipairs(matched)do sum=sum+source.value end
        -- A clamped/derived aggregate may not describe these native instances.
        -- In that case retain the authoritative total without false provenance.
        if math.abs(sum-total)<.001 or sum*total>=0 and math.abs(sum)<=math.abs(total)+.001 then
            for _,source in ipairs(matched)do add(source.label,source.value*scale,unit)end
            named(fallback or'StatsOtherEffectSources',(total-sum)*scale,unit)
        else named(fallback or'StatsOtherEffectSources',total*scale,unit)end
    end
    local b=c.derived or{}
    if damage[id]then
        local p=damage[id];local row=b[p[1]]or{};local unit=not p[6]and'%'
        named(p[5],num(row[p[2]]),unit)
        effects(num(row[p[3]]),{p[4]},unit)
        return finish()
    end
    local resource={StatsHealthFormula='health',StatsMagickaFormula='magicka',StatsFatigueFormula='fatigue'}
    if resource[id]then
        local kind=resource[id];local r=assert(c.resources and c.resources[kind]);local pool=assert(b.runtime.resourceMaximums[kind])
        local racial=type(r.racialModifier)=='number'and num(r.racialModifier)or 0
        named('StatsStartingValueSource',num(r.startingBase)-racial,nil,true)
        named('StatsStartingRaceSource',racial)
        named('StatsLevelInvestmentsSource',num(r.investmentContribution))
        local key=({health='maxHealth',magicka='maxMagicka',fatigue='maxFatigue'})[kind]
        effects(num(pool.fortify)+num(pool.other),{key,'fortify'..kind},nil)
        named('StatsResourcePenaltySource',-num(pool.penalty))
        return finish()
    end
    local family=id:match('^StatsAP_(.+)$')
    if family then
        local summary=c.read('ap');local data=summary.data
        if not data then
            if summary.signature and summary.signature:find('explicit-sources-zero',1,true)then
                return finish('StatsExplainAPMelee',{cap=text(summary.cap)})
            end
            return L('StatsUnavailable')
        end
        local p=assert(M.apProfile(data,family));local cap=num(summary.cap)
        if p.subtype then
            named('StatsPerksSource',num(p.perkPercent),'%')
            local kind=family:sub(-2)=='1h'and'oneHandedArmorPenetration'or'twoHandedArmorPenetration'
            effects(num(p.magicPercent),{kind},'%')
            note('StatsAPAttacks',{normal=amount(p.normalPercent,'%',false),power=amount(p.powerPercent,'%',false)})
        else
            named('StatsAmmoSource',num(p.basePercent),'%',true)
            named('StatsSkillAndPerksSource',num(p.rawMaxPercent)-num(p.magicPercent)-num(p.basePercent),'%')
            effects(num(p.magicPercent),{'rangedArmorPenetration'},'%')
            note(p.reference=='equipped'and'StatsArmorPenetrationAmmoEquipped'or'StatsArmorPenetrationAmmoNeutral')
        end
        return finish(p.subtype and'StatsExplainAPMelee'or'StatsExplainAPRanged',{cap=text(cap)})
    end
    if defenses[id]then
        local p=defenses[id];local d=assert(b.runtime.defenses[p[1]])
        for _,entry in ipairs(assert(d.sourceContributions))do
            if entry[1]=='StatsOtherResistanceSources'then effects(num(entry[2]),{p[2]},'%')
            else named(entry[1],num(entry[2]),'%')end
        end
        if p[3]then effects(num(d.weakness),{p[3]},'%',-1,'StatsWeaknessSource')end
        if num(d.overcap)>0 then named('StatsCapSource',-d.overcap,'%')end
        if d.nativeProtectionPercent and math.abs(d.nativeProtectionPercent-d.finalProtectionPercent)>.0005 then
            note('StatsNativeProtectionNote',{value=text(d.nativeProtectionPercent)})
        end
        return finish(nil,{cap=text(d.cap)})
    end
    if special[id]then
        local p=special[id];local d=c.read('special')
        local function group(key,effect)
            local s=assert(d.sources[key]);local candidates=sources({effect});local used={}
            for _,value in ipairs(assert(s.sources))do
                local label
                for index,source in ipairs(candidates)do
                    if not used[index]and math.abs(source.value-value)<.001 then label=source.label;used[index]=true;break end
                end
                add(label or L('StatsOtherEffectSources'),num(value),'%')
            end
        end
        group(p[1],p[2])
        if p[1]=='fire'or p[1]=='frost'or p[1]=='shock'then
            group('elemental','lessElementalDamage')
            named('StatsRaisedShieldSource',num(d.sources.guardElementalProtection.reductionPercent),'%')
        end
        return finish()
    end
    if id=='StatsArmorRatingLabel'or id=='StatsPhysicalReductionLabel'then
        local d=c.read('physical');local a=assert(d.armorContributions)
        local scale=id=='StatsPhysicalReductionLabel'and num(d.reductionPercentPerArmorRating)or 1
        local unit=id=='StatsPhysicalReductionLabel'and'%'
        for _,entry in ipairs({{'StatsArmorEquipmentSource','physical'},{'StatsShieldSource','shield'},
            {'StatsPerPieceSource','perPiece'},{'StatsUnarmoredSource','unarmored'},{'StatsMageArmorSource','mageArmor'}})do
            named(entry[1],num(a[entry[2]])*scale,unit)
        end
        if unit and d.damageReductionOvercapPercent>0 then named('StatsCapSource',-d.damageReductionOvercapPercent,unit)end
        return finish(nil,{cap=text(d.damageReductionCapPercent)})
    end
    if id=='StatsCurrentImpactResistance'then
        local d=c.read('impact')
        for _,entry in ipairs({{'StatsArmorCoverageSource','coverageResistance'},{'StatsArmorMassSource','massResistance'},
            {'StatsTrainingSource','trainingResistance'},{'StatsOtherEffectSources','externalResistance'}})do named(entry[1],num(d[entry[2]])*100,'%')end
        local cap=c.balance.combat.impact.impactResistance.maximum*100
        local raw=(d.coverageResistance+d.massResistance+d.trainingResistance+d.externalResistance)*100
        if raw>d.resistance*100 then named('StatsCapSource',d.resistance*100-raw,'%')end
        return finish(nil,{cap=text(cap)})
    end
    local regen={StatsHealthRegenerationLabel='health',StatsMagickaRegenerationLabel='magicka',StatsFatigueRegenerationLabel='fatigue'}
    if regen[id]then
        local kind=regen[id];local r=c.read(kind=='health'and'healthRegen'or kind=='magicka'and'magickaRegen'or'fatigueRegen')
        local base=num(kind=='fatigue'and r.fatigueBasePercentPerSecond or r.basePercentPerSecond)
        if kind~='health'then named('StatsBaseRegenerationSource',base,'rate',true)end
        local raw=kind=='health'and 0 or base
        if kind=='health'then
            local bonus=num(r.externalBonusPercent)
            effects(bonus,{'healthRegeneration'},'rate',base/100)
            named('StatsMutationSource',num(r.mutationPercentPerSecond),'rate')
            raw=raw+base*bonus/100+r.mutationPercentPerSecond
        else
            local row=kind=='magicka'and r or assert(b.endurance)
            local attribute=num(kind=='magicka'and row.willpowerBonusPercent or row.attributeFatigueRegenPercent)
            named(kind=='magicka'and'AttributeWillpower'or'AttributeEndurance',base*attribute/100,'rate')
            local external=num(kind=='magicka'and r.externalBonusPercent or row.pureFatigueRegenPercent-row.mutationFatigueRegenPercent)
            effects(external,{kind=='magicka'and'magickaRegeneration'or'fatigueRegeneration'},'rate',base/100)
            local mutation=kind=='fatigue'and num(row.mutationFatigueRegenPercent)or 0
            named('StatsMutationSource',base*mutation/100,'rate')
            raw=base*(1+(attribute+external+mutation)/100)
            if kind=='fatigue' then
                local reduced=math.max(0,raw-base*num(r.fatigueRunRegenPenaltyPercent or 0)/100)
                named('StatsRunningRegenerationSource',reduced-raw,'rate');raw=reduced
            end
            local focused=kind=='magicka'and num(r.focusedMindMultiplier)or 1
            named('StatsFocusedMindSource',raw*(focused-1),'rate');raw=raw*focused
            named('StatsPeacefulRegenerationSource',raw*(num(r.resourceMultiplier)-1),'rate');raw=raw*r.resourceMultiplier
        end
        local final=num(kind=='fatigue'and r.fatiguePercentPerSecond or r.finalPercentPerSecond)
        local drugPenalty=num(r.skoomaPenaltyPercent)
        if drugPenalty>0 then
            local reduced=raw*math.max(0,1-drugPenalty/100)
            named('SkoomaLethargyName',reduced-raw,'rate');raw=reduced
        end
        if kind=='magicka'and(r.castingSuppressed or r.stuntedMagicka)then
            if r.castingSuppressed then note('StatsCastingPausesRegeneration')end
            if r.stuntedMagicka then note('StatsStuntedPausesRegeneration')end
        else named('StatsRegenerationPenaltySource',final-raw,'rate')end
        return finish()
    end
    if id=='StatsCarryCapacityLabel'then
        local s=assert(b.strength)
        named('StatsStartingValueSource',num(s.carryBaseCapacity),nil,true)
        named('AttributeStrength',num(s.attributeCarryBonus))
        named('StatsPerksSource',num(s.perkCarryBonus))
        effects(num(s.pureCarryBonus),{'carryWeight'})
        return finish()
    end
    if id=='StatsMovementSpeedLabel'then
        local m=c.read('mobility');local s=assert(b.speed)
        named('AttributeSpeed',num(s.attributeMovementPercent),'%')
        effects(num(s.pureMovementPercent),{'movementSpeed'},'%')
        named('StatsOtherEffectSources',num(m.speedSources)-s.attributeMovementPercent-s.pureMovementPercent,'%')
        named('StatsArmorEquipmentSource',num(m.effective)-m.speedSources,'%')
        return finish()
    end
    if id=='StatsCurrentMovementNoise'then
        local n=c.read('noise')
        named('StatsBaseNoiseSource',100,'%',true)
        local armored=num(n.armorMultiplier)*100
        named('StatsArmorEquipmentSource',armored-100,'%')
        named('StatsMuffleSource',num(n.percent)-armored,'%')
        return finish()
    end
    error('Unknown Character indicator '..tostring(id))
end
return M
