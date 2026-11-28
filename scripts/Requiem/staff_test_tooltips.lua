-- Read-only presentation for the prototype's real ENCH/ItemData charge pool.
-- Register through public UI APIs; no dependency records or layouts are patched globally.
local magicIcons=require('scripts.Requiem.magic_icons')
local core=require('openmw.core')
local ui=require('openmw.ui')
local util=require('openmw.util')
local I=require('openmw.interfaces')
local profiles=require('scripts.Requiem.staff_profiles')
local rules=require('scripts.Requiem.enchanting_rules')
local bows=require('scripts.Requiem.bow_enchantments')
local chargeCosts=require('scripts.Requiem.weapon_charge_cost')
local L=core.l10n('Requiem')
local M={}
local installedInventory,installedMagic,installedMagicLine=false,false,false
local nativeCastTypes=setmetatable({},{__mode='k'})
local nativeEffectRows=setmetatable({},{__mode='k'})

local function format(value)
    value=tonumber(value) or 0
    if math.abs(value-math.floor(value+0.5))<0.001 then return tostring(math.floor(value+0.5)) end
    return string.format('%.1f',value)
end

local function findTooltip(layout)
    local padding=layout and layout.content and layout.content.padding
    return padding and padding.content and padding.content.tooltip
end

local function clearArtifactDescription(tooltip)
    if not tooltip or not tooltip.content then return end
    local rows,changed={},false
    for _,row in ipairs(tooltip.content) do
        if row.name=='requiemArtifactImpactDescription' or row.name=='requiemMeleePassive' then changed=true
        else rows[#rows+1]=row end
    end
    if changed then tooltip.content=ui.content(rows) end
end

local function strikeEnchantment(item)
    local _,enchantment,melee=bows.meleeProfile(item)
    if enchantment then return enchantment,melee end
    local _,enchantment=bows.source(item)
    return enchantment
end

local function strikeCost(enchantment,profile)
    if profile and profile.free then return 0 end
    local reduction=0
    local perks=I.RequiemPerks
    if perks and type(perks.getEnchantingStatus)=='function' then
        local ok,status=pcall(perks.getEnchantingStatus)
        if ok and type(status)=='table' and status.fundamentals==true then
            reduction=status.weaponChargeCostReduction
        end
    end
    return bows.shotCost(enchantment,reduction,profile,chargeCosts.localActor())
end

local function activationCost(profile,perSecond)
    return chargeCosts.cost(perSecond and profile.chargePerSecond or profile.chargeCost,
        chargeCosts.localActor(),nil,0)
end

local function nativeWeaponInfo(item)
    local Weapon=require('openmw.types').Weapon
    if not item or not Weapon.objectIsInstance(item) then return end
    local record=Weapon.record(item)
    if not record or record.type==Weapon.TYPE.MarksmanThrown or record.type==Weapon.TYPE.Arrow
        or record.type==Weapon.TYPE.Bolt or bows.isOwnedMeleeSelector(item) then return end
    if profiles.byEnchantment(record.enchant) then return end
    local enchant=record and record.enchant and core.magic.enchantments.records[record.enchant]
    if not enchant or (tonumber(enchant.charge) or 0)<=0
        or enchant.type==core.magic.ENCHANTMENT_TYPE.ConstantEffect then return end
    local info=rules.rechargeInfo(item)
    if info then info.enchantment=info.enchantment or enchant;return info end
end

local function hybridCost(profile,strike,melee,short)
    if profile.kind=='channel' then
        return L(short and 'WeaponChannelHitChargeCostShort' or 'WeaponChannelHitChargeCost',{
            channelCost=format(activationCost(profile,true)),hitCost=format(strikeCost(strike,melee))})
    end
    return L(short and 'ScourgeChargeCostShort' or 'ScourgeChargeCost',{
        useCost=format(activationCost(profile,false)),hitCost=format(strikeCost(strike,melee))})
end

local function castTypeRow(row,melee)
    local original=nativeCastTypes[row] or row
    if not melee then return original end
    -- Keep the dependency's row/props immutable and restore it if the layout
    -- is reused for a bow/staff after this owned CastOnUse selector.
    local out,props={},{}
    for key,value in pairs(original) do out[key]=value end
    for key,value in pairs(original.props or {}) do props[key]=value end
    props.text=L('WeaponStrikeTrigger')
    out.props=props
    nativeCastTypes[out]=original
    return out
end

local function payloadEffectText(effect,constant)
    local inventory=I.InventoryExtender
    local formatter=inventory and inventory.Helpers and inventory.Helpers.createSpellEffectString
    if formatter then
        local ok,text=pcall(formatter,effect,constant==true)
        if ok and type(text)=='string' and text~='' then return text end
    end
    -- Optional IE can be absent when only MWE supplies the tooltip. Reuse the
    -- existing localized generic effect labels rather than dependency internals.
    local record=core.magic.effects.records[effect.id]
    local parts={record and record.name or tostring(effect.id)}
    local field=effect.affectedAttribute and 'Attribute' or effect.affectedSkill and 'Skill'
    local target=effect.affectedAttribute or effect.affectedSkill
    if field and core.stats and core.stats[field] then
        local stat=core.stats[field].records[target]
        parts[#parts+1]=stat and stat.name or target
    end
    if effect.magnitudeMin~=nil and (not record or record.hasMagnitude~=false) then
        local amount=format(effect.magnitudeMin)
        if effect.magnitudeMax~=effect.magnitudeMin then amount=amount..'–'..format(effect.magnitudeMax)end
        parts[#parts+1]=L('ChargenEffectMagnitude')..': '..amount
    end
    if (tonumber(effect.duration) or 0)>0 and (not record or record.hasDuration~=false) then
        parts[#parts+1]=L('ChargenEffectDuration')..': '..format(effect.duration)..' '..L('ChargenEffectSeconds')
    end
    if (tonumber(effect.area) or 0)>0 then
        parts[#parts+1]=L('ChargenEffectArea')..': '..format(effect.area)
    end
    local range=effect.range==core.magic.RANGE.Self and 'Self'
        or effect.range==core.magic.RANGE.Touch and 'Touch' or 'Target'
    parts[#parts+1]=L('ChargenEffectRange'..range)
    return table.concat(parts,'; ')
end

local function payloadEffectRows(enchant,base,original,activation)
    local rows={}
    if activation then
        rows[#rows+1]={name='requiemHybridActivationEffect',template=base.textNormal,
            props={text=payloadEffectText({id=activation.markerEffectId,
                range=core.magic.RANGE.Self,area=0,duration=0})}}
    end
    for index,effect in ipairs(enchant.effects or {})do
        rows[#rows+1]={name='requiemMeleeEffect'..index,template=base.textNormal,
            props={text=payloadEffectText(effect)}}
    end
    local row={name='effects',type=ui.TYPE.Flex,props={arrange=ui.ALIGNMENT.Start},content=ui.content(rows)}
    nativeEffectRows[row]=original or false
    return row
end

local function artifactDescription(artifact)
    local impact=require('scripts.Requiem.balance_config').combat.impact
    return L(artifact.descriptionKey,{
            staggerBonus=format((artifact.staggerForceMultiplier-1)*100),
            knockdownBonus=format(((artifact.knockdownForceMultiplier or 1)-1)*100),
            duration=format(impact.knockdownDurationSeconds)})
end

local function meleeDescription(melee)
    return L(melee.descriptionKey,{damage=format(melee.damage),chance=format(melee.procChancePercent),
                    duration=format(melee.soulTrapDurationSeconds),magicka=format(melee.absorbMagicka),
                    fatigue=format(melee.absorbFatigue),absorbDuration=format(melee.absorbDurationSeconds),
                    power=melee.mentalSequence and format(melee.mentalSequence.power)
                        or melee.mentalControl and format(melee.mentalControl.power),
                    fearDuration=melee.mentalSequence and format(melee.mentalSequence.fearDurationSeconds),
                    courageDuration=melee.mentalSequence and format(melee.mentalSequence.courageDurationSeconds),
                    frenzyDuration=melee.mentalControl and format(melee.mentalControl.durationSeconds)})
end

local function artifactImpactRow(artifact,base)
    return {name='requiemArtifactImpactDescription',template=base.textParagraph,
        props={text=artifactDescription(artifact),size=util.vector2(320,0),autoSize=true}}
end

-- Text for the personal inventory. Costs and artifact parameters use the
-- same functions as the existing optional adapters.
function M.inventoryWeaponLines(item,profile,strike,melee)
    local lines = {}
    if profile and profile.hybridActivation and strike and melee then
        lines[#lines+1] = hybridCost(profile,strike,melee,false)
    elseif strike then
        lines[#lines+1] = L(melee and 'WeaponHitChargeCost' or 'BowChargeCost',
            {cost=format(strikeCost(strike,melee))})
    elseif profile then
        lines[#lines+1] = L(profile.kind=='channel' and 'StaffChannelChargePerSecond' or 'StaffFireballBaseChargeCost',
            {cost=format(activationCost(profile,profile.kind=='channel'))})
    end
    local artifact = require('scripts.Requiem.impact_model').artifactItemProfile(item)
    if melee and melee.descriptionKey and (not artifact or artifact.descriptionKey~=melee.descriptionKey) then
        lines[#lines+1] = meleeDescription(melee)
    elseif not profile and not melee and strike then
        local sun = bows.sunProfile(item,require('openmw.types').Weapon.record(item))
        if sun then lines[#lines+1] = L('AurielBowEffectDescription',{damage=sun.damage,radius=sun.radiusFeet}) end
    end
    if artifact then lines[#lines+1] = artifactDescription(artifact) end
    return lines
end

function M.modify(item,layout)
    local profile=profiles.forItem(item)
    local strike,melee
    if not profile or profile.hybridActivation then strike,melee=strikeEnchantment(item) end
    local hybrid=profile and profile.hybridActivation and melee and melee.hybridActivation
    local blank,capacity=false,nil
    if not profile and not strike and rules.canEnchantItem then
        local ok,_,rec,kind=rules.canEnchantItem(item)
        blank=ok and kind=='staff'
        if blank then capacity=rules.capacity(item,rec,kind) end
    end
    local artifact
    if not profile and not blank and (not strike or melee) then
        artifact=require('scripts.Requiem.impact_model').artifactItemProfile(item)
    end
    local tooltip=findTooltip(layout)
    clearArtifactDescription(tooltip)
    local native=not profile and not strike and nativeWeaponInfo(item)
    if not profile and not strike and not blank and not artifact and not native then return layout end
    local info=native or (profile or strike) and rules.rechargeInfo(item)
    if not tooltip or not tooltip.content or ((profile or strike or native) and not info) then return layout end
    local descriptive=false
    local record=require('openmw.types').Weapon.record(item)
    local held=record and record.enchant and core.magic.enchantments.records[record.enchant]
    for _,effect in ipairs(held and held.effects or{})do
        if require('scripts.Requiem.equipment_display_effects').isDisplayEffect(effect)then descriptive=true;break end
    end
    local sun=descriptive and not melee and strike and bows.sunProfile(item,record)
    local templates=I.InventoryExtender and I.InventoryExtender.Templates
        or I.MagicWindow and I.MagicWindow.Templates
    if not templates or not templates.BASE then return layout end
    local base=templates.BASE
    if artifact and not strike and not native then
        local content={}
        for _,row in ipairs(tooltip.content)do
            if not (descriptive and row.name=='effects')then content[#content+1]=row end
        end
        content[#content+1]=artifactImpactRow(artifact,base)
        tooltip.content=ui.content(content)
        return layout
    end
    if blank then
        local rows={}
        for _,row in ipairs(tooltip.content) do
            if row.name~='enchantCapacity' and row.name~='requiemStaffCapacity' then rows[#rows+1]=row end
        end
        rows[#rows+1]={name='requiemStaffCapacity',template=base.textNormal,
            props={text=L('EnchantingItemCapacity',{value=format(capacity)})}}
        tooltip.content=ui.content(rows)
        return layout
    end
    local content,hasCastType={},false
    local restorePayload=melee and melee.generic and melee.payloadEnchantmentId
    local originalEffects
    -- MWE can add another vanilla Enchant-skill cost after IE built its layout.
    -- Re-applying our modifier replaces both costs and refreshes reused layouts.
    for _,row in ipairs(tooltip.content) do
        local name=row.name
        if name=='effects' then
            local native=nativeEffectRows[row]
            if native==nil then native=row end
            if restorePayload then originalEffects=native
            elseif native and not (descriptive and (profile or melee and melee.descriptionKey or sun))then
                content[#content+1]=native
            end
        elseif name~='castCost' and name~='cost'
            and name~='requiemBowChargeCost' and name~='requiemStaffBaseCharge'
            and name~='requiemStaffCharge' and name~='requiemStaffDescription'
            and name~='requiemStaffSummonDuration'
            and name~='requiemBowDescription'
            and name~='requiemHybridChargeCost'
            and name~='requiemMeleePassive'
            and name~='requiemMeleeChargeCost' and name~='requiemMeleeDescription' and name~='requiemMeleeCastType' then
            if name=='castType' then hasCastType=true;row=castTypeRow(row,not hybrid and melee or nil) end
            content[#content+1]=row
        end
    end
    local function line(name,key,params)
        content[#content+1]={name=name,template=base.textNormal,props={text=L(key,params)}}
    end
    if restorePayload then content[#content+1]=payloadEffectRows(strike,base,originalEffects,hybrid and profile)end
    if hybrid then
        content[#content+1]={name='requiemHybridChargeCost',template=base.textNormal,
            props={text=hybridCost(profile,strike,melee,false)}}
    elseif strike then
        line(melee and 'requiemMeleeChargeCost' or 'requiemBowChargeCost',
            melee and 'WeaponHitChargeCost' or 'BowChargeCost',{cost=format(strikeCost(strike,melee))})
    elseif profile then
        line('requiemStaffBaseCharge',profile.kind=='channel' and 'StaffChannelChargePerSecond'
            or 'StaffFireballBaseChargeCost',{
            cost=format(activationCost(profile,profile.kind=='channel'))})
    else
        line('requiemStaffBaseCharge','StaffFireballBaseChargeCost',{
            cost=format(chargeCosts.cost(bows.values(info.enchantment),chargeCosts.localActor(),nil,0))})
    end
    line('requiemStaffCharge','StaffFireballCharge',{
        current=require('scripts.Requiem.inventory_charge_preview').formatCharge(info.currentCharge),
        maximum=require('scripts.Requiem.inventory_charge_preview').formatCharge(info.maxCharge)})
    if profile then
        content[#content+1]={name='requiemStaffDescription',template=base.textParagraph,
            props={text=L(profile.descriptionKey,profiles.descriptionParams(profile)),size=util.vector2(320,0),autoSize=true}}
        local conj=I.RequiemConjuration
        if conj and type(conj.getDurationPreview)=='function' then
            local ok,preview=pcall(conj.getDurationPreview,profile.spellId)
            if ok and preview then
                local seconds=preview.normalDuration*(tonumber(profile.durationMultiplier) or 1)
                content[#content+1]={name='requiemStaffSummonDuration',template=base.textNormal,
                    props={text=L('MagicWindowSummonDurationLabel')..': '
                        ..L('MagicWindowSecondsShort',{seconds=math.floor(seconds+.5)})}}
            end
        end
    elseif melee then
        if not hasCastType then line('requiemMeleeCastType','WeaponStrikeTrigger') end
        if melee.passive then
            local passive=melee.passive
            content[#content+1]={name='requiemMeleePassive',template=base.textNormal,
                props={text=L('EnchantingTriggerConstant')..': '..payloadEffectText({
                    id=passive.effectId,range=core.magic.RANGE.Self,area=0,duration=0,
                    magnitudeMin=passive.magnitude,magnitudeMax=passive.magnitude},true)}}
        end
        -- Generic sources restore their logical payload above. Only artifacts
        -- with an authored explanation add another paragraph.
        if melee.descriptionKey and (not artifact or melee.descriptionKey~=artifact.descriptionKey) then
            content[#content+1]={name='requiemMeleeDescription',template=base.textParagraph,
                props={text=meleeDescription(melee),
                    size=util.vector2(320,0),autoSize=true}}
        end
    elseif sun then
        content[#content+1]={name='requiemBowDescription',template=base.textParagraph,
            props={text=L('AurielBowEffectDescription',{damage=sun.damage,radius=sun.radiusFeet}),
                size=util.vector2(320,0),autoSize=true}}
    end
    if artifact then content[#content+1]=artifactImpactRow(artifact,base) end
    tooltip.content=ui.content(content)
    return layout
end

-- Keep inventory presentation separate from the shared magic-menu adapter.
-- The logical payload belongs to the existing weapon owner; the held selector
-- can deliberately contain no native effects.
local function inventoryChargeQuote(item,profile,strike,melee)
    local native=not profile and not strike and nativeWeaponInfo(item)
    local info=native or (profile or strike) and rules.rechargeInfo(item)
    -- Nonweapon active apparel is quoted by its own equipment owner. A later
    -- staff callback must preserve that quote rather than explicitly clear it.
    if not info then return nil end
    if not tonumber(info.maxCharge) or info.maxCharge<=0 then return false end
    local cost
    if strike then cost=strikeCost(strike,melee)
    elseif profile then cost=activationCost(profile,profile.kind=='channel')
    else
        -- Unowned native items pay the engine's skill-adjusted debit first;
        -- the existing Requiem owner refunds its reduction from that amount.
        local helpers=I.InventoryExtender and I.InventoryExtender.Helpers
        if not helpers or type(helpers.getModifiedSpellCost)~='function' then return false end
        local enchantId=info.enchantment.id or require('openmw.types').Weapon.record(item).enchant
        local ok,base=pcall(helpers.getModifiedSpellCost,enchantId,true)
        base=ok and tonumber(base) or nil
        if not base or base<0 or base~=base or base==math.huge then return false end
        cost=chargeCosts.cost(base,chargeCosts.localActor(),nil,0)
    end
    local quote={current=info.currentCharge,maximum=info.maxCharge,cost=cost}
    if profile and profile.kind=='channel' and not strike then
        local display=require('scripts.Requiem.inventory_charge_preview').formatCharge
        quote.text=display(info.currentCharge)..' / '..display(info.maxCharge)..' · '
            ..L('StaffChannelChargeShort',{cost=display(cost)})
    end
    return quote
end

function M.modifyInventory(item,layout)
    local result=M.modify(item,layout)
    local presentation=require('scripts.Requiem.inventory_enchantment_presentation')
    local profile=profiles.forItem(item)
    local strike,melee
    if not profile or profile.hybridActivation then strike,melee=strikeEnchantment(item) end
    local options={chargeQuote=inventoryChargeQuote(item,profile,strike,melee)}
    if strike then options.onHit=true end
    local tooltip=findTooltip(result)
    if profile and tooltip and tooltip.content then
        local text,metadata=require('scripts.Requiem.staff_inventory_description').description(profile,L)
        if text then
            local rows={}
            for _,row in ipairs(tooltip.content)do
                if row.name=='requiemStaffDescription'then row.props.text=text end
                if row.name~='requiemStaffSummonDuration'or not (metadata and metadata.summonDuration)then
                    rows[#rows+1]=row
                end
            end
            tooltip.content=ui.content(rows)
        end
    end
    local authoredMelee=false
    for _,row in ipairs(tooltip and tooltip.content or {}) do
        if row.name=='requiemMeleeDescription' or row.name=='requiemBowDescription'then authoredMelee=true end
    end
    if profile or authoredMelee then
        options.skipEffects=true
    elseif melee and melee.generic and melee.payloadEnchantmentId and strike then
        options.effects=strike.effects
        options.onHit=true
    end
    if melee and melee.passive then
        local passive=melee.passive
        if tooltip and tooltip.content then
            local replacement=presentation.effectRow('requiemMeleePassive',{
                id=passive.effectId,range=core.magic.RANGE.Self,area=0,duration=0,
                magnitudeMin=passive.magnitude,magnitudeMax=passive.magnitude},true)
            if replacement then
                replacement.props.text=L('EnchantingTriggerConstant')..': '..replacement.props.text
                for index,row in ipairs(tooltip.content) do
                    if row.name=='requiemMeleePassive' then tooltip.content[index]=replacement end
                end
            end
        end
    end
    return presentation.modify(item,result,options)
end

function M.install()
    local inventory=I.InventoryExtender
    if not installedInventory and inventory and inventory.registerTooltipModifier then
        inventory.registerTooltipModifier('Requiem.StaffCharge',M.modifyInventory)
        installedInventory=true
    end
    local magic=I.MagicWindow
    local kind=magic and magic.Constants and magic.Constants.TooltipType
        and magic.Constants.TooltipType.MAGIC_ITEM
    if not installedMagic and kind and magic.Tooltips and magic.Tooltips.registerModifier then
        magic.Tooltips.registerModifier(kind,'Requiem.StaffCharge',M.modify)
        installedMagic=true
    end
    if not installedMagicLine and magic and magic.overrideLineBuilder and magic.LineBuilders
        and type(magic.LineBuilders.MAGIC_ITEM)=='function' then
        local original=magic.LineBuilders.MAGIC_ITEM
        magic.overrideLineBuilder('MAGIC_ITEM',function(item,editMode)
            local line=original(item,editMode)
            if type(line)~='table' or not (profiles.forItem(item) or strikeEnchantment(item) or nativeWeaponInfo(item)) then return line end
            local originalIcon=line.icon
            if type(originalIcon)=='function' then
                line.icon=function(...)
                    local ok,icon=pcall(originalIcon,...)
                    if ok then return icon end
                    local enchant,melee=strikeEnchantment(item)
                    if not (melee and melee.generic and melee.payloadEnchantmentId) then error(icon)end
                    -- MWE's enabled effect-icon setting indexes the empty held
                    -- ENCH. Its successful hidden/pinned branches stay intact.
                    local effect=enchant.effects and enchant.effects[1]
                    local record=effect and core.magic.effects.records[effect.id]
                    return magicIcons.effect(record)
                end
            end
            local originalValue=line.value
            line.value=function()
                local profile=profiles.forItem(item)
                local strike,melee
                if not profile or profile.hybridActivation then strike,melee=strikeEnchantment(item) end
                local native=not profile and not strike and nativeWeaponInfo(item)
                if not profile and not strike and not native then return {string=''} end
                -- Respect MWE's hidden-cost/charge setting and preserve all
                -- other line behavior (selection, disabled, icon and tooltip).
                local ok,previous=pcall(originalValue)
                if ok and previous and previous.string=='' then return previous end
                local info=rules.rechargeInfo(item)
                local hybrid=profile and profile.hybridActivation and melee and melee.hybridActivation
                local cost=hybrid and hybridCost(profile,strike,melee,true)
                    or strike and format(strikeCost(strike,melee))
                    or (profile and (profile.kind=='channel'
                        and L('StaffChannelChargeShort',{cost=format(activationCost(profile,true))})
                        or format(activationCost(profile,false))))
                    or format(chargeCosts.cost(bows.values(native.enchantment),chargeCosts.localActor(),nil,0))
                return {string=info and ' '..cost..'/'
                    ..require('scripts.Requiem.inventory_charge_preview').formatCharge(info.currentCharge) or ''}
            end
            return line
        end)
        installedMagicLine=true
        if magic.setDirty then magic.setDirty() end
    end
end

return {
    interfaceName='RequiemWeaponDetails',
    interface={inventoryWeaponLines=M.inventoryWeaponLines},
    engineHandlers={onUpdate=M.install},
}
