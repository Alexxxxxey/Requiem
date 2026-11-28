---@omw-context player
local core=require('openmw.core')
local types=require('openmw.types')
local self=require('openmw.self')
local I=require('openmw.interfaces')
local icons=require('scripts.Requiem.magic_icons')
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local channelRules=require('scripts.Requiem.channel_rules')
local timedBuff=require('scripts.Requiem.timed_self_buff')
local effectPresentation=require('scripts.Requiem.magic_effect_presentation')

-- Resolve gameplay aliases once. Unrelated records can share the same glyph.
local pure=balance.pureBonuses.effects
local families={
    fortifymagicka=pure.maxMagicka.id, fortifymaximummagicka=pure.maxMagicka.id,
    fortifyfatigue=pure.maxFatigue.id, feather=pure.carryWeight.id,
    spellabsorption=pure.spellAbsorption.id,
    requiem_rest_heal_self_1_selector='restorehealth',
    requiem_scroll_illusion_invisibility_marker='requiem_illusion_invisibility_selector',
    requiem_mage_armor_1='mageArmor', requiem_mage_armor_2='mageArmor',
    requiem_mage_armor_3='mageArmor', [pure.mageArmorScroll.id]='mageArmor',
}
for key,def in pairs(pure) do
    for _,id in ipairs(timedBuff.effectAliases(key)) do families[id]=def.id end
end
for _,def in pairs(balance.detection.spells) do families[def.channelEffectId]=def.effectId end
for id,def in pairs(balance.illusion.spells) do
    if not def.concealment then families[id..'_selector']=def.effectId end
end
for _,aura in pairs(balance.restorationHealing) do
    if type(aura)=='table' and aura.family and aura.markerEffectId then
        families[aura.markerEffectId]=aura.family
        families[aura.markerEffectId..'_touch']=aura.family
    end
end
for _,meta in ipairs(catalog.implemented()) do
    if catalog.hasTag(meta,'summon') then families[meta.markerEffectId]='creatureSummons' end
end
for name,id in pairs(core.magic.EFFECT_TYPE) do
    if name:match('^Summon') then families[id]='creatureSummons' end
end

local function collect()
    local rows,byType={},{}
    local function add(id,target,key,icon,fraction,harmful,remaining)
        if not icon or icon=='' then return end
        if harmful==nil then harmful=effectPresentation.isHarmful(id) end
        id=icons.activeEffectId(id)
        local kind=families[id] or id
        if target then kind=kind..':'..target end
        local untimed=remaining==nil
        local group=kind..(harmful and ':harmful' or ':beneficial')..(untimed and ':held' or ':timed')
        local row=byType[group]
        if not row then
            row={kind=kind,harmful=harmful,untimed=untimed,remaining=math.huge}
            byType[group]=row
            rows[#rows+1]=row
        end
        -- Timed rows follow their next source expiry. Held sources occupy
        -- separate rows at the end of the beneficial portion, without a bar.
        remaining=remaining or math.huge
        row.remaining=math.min(row.remaining,remaining)
        row[#row+1]={key=key,icon=icon,fraction=fraction,harmful=harmful,remaining=remaining}
    end
    local scripted,replaced=require('scripts.Requiem.scripted_magic_effects').collect()
    for _,spell in pairs(types.Actor.activeSpells(self)) do
        if spell.temporary and not replaced[spell.activeSpellId] then
            for _,effect in ipairs(spell.effects) do
                if not replaced['effect:'..effect.id] and effect.duration and effect.duration>0 and effect.durationLeft and effect.durationLeft>0 then
                    add(effect.id,effect.affectedAttribute or effect.affectedSkill,
                        spell.activeSpellId..':'..effect.index,icons.activeEffect(core.magic.effects.records[effect.id]),
                        math.min(1,effect.durationLeft/effect.duration),nil,effect.durationLeft)
                end
            end
        end
    end
    for _,effect in ipairs(scripted) do
        add(effect.effectId or effect.kind,nil,'scripted:'..effect.key,effect.icon,math.min(1,effect.remaining/effect.duration),
            effectPresentation.isHarmfulStatus(effect.kind),effect.remaining)
    end
    local function held(owner)
        local id=owner and owner.getActiveSelfSpell and owner.getActiveSelfSpell()
        local spell=id and core.magic.spells.records[id]
        if spell then
            local channel=channelRules.definition(id)
            local first=spell.effects[1]
            local effectId=channel and channel.effectId or first and first.id or id
            add(effectId,first and (first.affectedAttribute or first.affectedSkill),'held:'..id,icons.activeChannel(spell),nil,false)
        end
    end
    held(I.RequiemDetectChannel)
    held(I.RequiemReflectChannel)
    table.sort(rows,function(a,b)
        if a.harmful~=b.harmful then return not a.harmful end
        if a.untimed~=b.untimed then return not a.untimed end
        if a.remaining~=b.remaining then return a.remaining>b.remaining end
        return a.kind<b.kind
    end)
    for _,row in ipairs(rows) do table.sort(row,function(a,b)
        if a.remaining~=b.remaining then return a.remaining>b.remaining end
        return a.key<b.key
    end) end
    return rows
end

return collect
