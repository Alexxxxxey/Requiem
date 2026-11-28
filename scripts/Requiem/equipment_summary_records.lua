-- Final LOAD decoration of owned equipment. Descriptive rows never replace
-- real permanent bonuses or the private contact payload/activation identity.
local M={}
local function rows(source)
    local out={}
    for _,effect in ipairs(source or{})do
        local copy={}
        for _,key in ipairs({'id','range','area','duration','magnitudeMin','magnitudeMax',
            'affectedAttribute','affectedSkill'})do copy[key]=effect[key]end
        out[#out+1]=copy
    end
    return out
end
function M.register(content,L)
    local balance=require('scripts.Requiem.balance_config')
    local display=require('scripts.Requiem.equipment_display_effects')
    local passive=require('scripts.Requiem.item_passive_summaries')
    local active=require('scripts.Requiem.item_activation_summaries')
    local enchanting=balance.enchantingMvp
    display.registerDescriptions(content,function(key,params)
        return active.description(key,L)or L(key,params)
    end)
    -- Dynamic melee creation needs the same descriptors already registered at
    -- LOAD; its generated record contains only canonical catalogue aliases.
    for _,entry in pairs(require('scripts.Requiem.enchantment_catalog').entries)do
        if entry.applyTo and entry.applyTo.weapon then
            for _,id in ipairs(entry.aliases or{})do
                display.register(content,L,{{id=id}})
            end
        end
    end
    for _,id in ipairs({'soultrap','requiem_turn_undead_weapon','requiem_banish_daedra_weapon'})do
        display.register(content,L,{{id=id}})
    end
    local plans={}
    local function plan(id)
        if plans[id]then return plans[id]end
        local source=assert(content.enchantments.records[id],'Missing equipment summary enchantment: '..id)
        plans[id]={source=source,effects=rows(display.strip(source.effects)),seen={}}
        for _,effect in ipairs(plans[id].effects)do plans[id].seen[effect.id]=true end
        return plans[id]
    end
    local function add(id,effects)
        local target=plan(id)
        for _,effect in ipairs(effects)do
            if not target.seen[effect.id]then
                target.effects[#target.effects+1]=effect;target.seen[effect.id]=true
            end
        end
    end
    local function extras(id,recordId)
        for _,extra in ipairs(passive.extras(recordId))do
            add(id,{display.descriptionEffect(extra.key)})
        end
    end
    local function contact(profile)
        local id=profile.enchantmentId
        local payload=assert(content.enchantments.records[id..'_payload'],
            'Missing equipment contact payload: '..id)
        display.register(content,L,payload.effects)
        add(id,display.contactEffects(payload.effects))
        extras(id,profile.recordId)
    end
    for _,group in ipairs({enchanting.elementalMelee,enchanting.standardMelee,
        enchanting.remainingMeleeOnStrike,enchanting.reviewedUniqueMelee})do
        for _,profile in ipairs(group.profiles)do
            if profile.trigger==nil or profile.trigger=='on_strike'then contact(profile)
            else extras(profile.enchantmentId,profile.recordId)end
        end
    end
    for _,profile in pairs(enchanting.weaponOnStrike)do
        if profile.nativeStrike then contact(profile)
        elseif profile.procChancePercent then
            add(profile.enchantmentId,{display.descriptionEffect('razorExecution')})
        elseif profile.daedraOnly then
            add(profile.enchantmentId,{display.descriptionEffect('scourgeBanish')})
        else
            local payload={{id=profile.effect}}
            display.register(content,L,payload)
            add(profile.enchantmentId,display.contactEffects(payload))
        end
    end
    add(enchanting.bowOnStrike.auriel.enchantmentId,{display.descriptionEffect('aurielSunburst')})
    -- Most worn properties already have their real native rows. Append only
    -- properties whose authoritative implementation lives in a Lua consumer.
    for _,family in ipairs({'sanguineArtifacts','glovePassives','shoePassives',
        'beltPassives','robePassives','amuletPassives','ringPassives','shieldPassives',
        'bootPassives','greavesPassives','gauntletPassives','helmetPassives','cuirassPassives'})do
        for _,profile in ipairs(enchanting[family].profiles)do extras(profile.enchantmentId,profile.recordId)end
    end
    local function activation(profile,markerId)
        markerId=markerId or profile.markerEffectId
        local marker=assert(content.magicEffects.records[markerId],
            'Missing active equipment summary marker: '..tostring(markerId))
        content.magicEffects.records[markerId]={template=marker,name=active.name(profile,L)}
        if profile.enchantmentId then
            for _,key in ipairs(active.keys(profile))do
                add(profile.enchantmentId,{display.descriptionEffect(key)})
            end
        end
    end
    if balance.staffTest.enabled then
        for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do activation(profile)end
    end
    for _,profile in ipairs(balance.channelItems.profiles)do activation(profile)end
    local activeItems=require('scripts.Requiem.active_item_enchanting')
    for key in pairs(activeItems.entries)do
        local definition=activeItems.markerDefinition(key)
        -- The crafted primary marker is shared across generated items; its
        -- caption describes the form, while each instance owns charge only.
        activation(definition,definition.id)
    end
    for _,profile in ipairs(balance.itemWorldSummary.intrinsicItems)do
        local effects={}
        for _,extra in ipairs(passive.extras(profile.recordId))do
            effects[#effects+1]=display.descriptionEffect(extra.key)
        end
        assert(#effects>0,'Missing intrinsic equipment properties: '..profile.recordId)
        content.enchantments.records[profile.enchantmentId]={
            type=content.enchantments.TYPE.ConstantEffect,isAutocalc=false,
            cost=0,charge=0,effects=effects,
        }
    end
    local count=0
    for id,value in pairs(plans)do
        local source=value.source
        content.enchantments.records[id]={template=source,type=source.type,
            isAutocalc=source.isAutocalc,cost=source.cost,charge=source.charge,effects=value.effects}
        count=count+1
    end
    return count
end
return M
