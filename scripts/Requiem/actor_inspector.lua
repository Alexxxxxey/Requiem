---@omw-context player npc creature
-- Morrowind Requiem v0.96z81gy ACTOR INSPECTOR
-- Collects a developer snapshot or lightweight interaction state on request.

local self = require('openmw.self')
local core = require('openmw.core')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local Actor, NPC, Creature, Player = types.Actor, types.NPC, types.Creature, types.Player

local ATTRIBUTE_IDS = {
    'strength','intelligence','willpower','agility','speed','endurance','personality',
}
local SKILL_IDS = {
    'block','armorer','mediumarmor','heavyarmor','bluntweapon','longblade','axe','spear','athletics',
    'enchant','destruction','alteration','illusion','conjuration','mysticism','restoration','alchemy',
    'unarmored','security','sneak','acrobatics','lightarmor','shortblade','marksman','mercantile',
    'speechcraft','handtohand',
}
local EQUIPMENT_SLOTS = {
    {'Right hand', Actor.EQUIPMENT_SLOT.CarriedRight}, {'Left hand', Actor.EQUIPMENT_SLOT.CarriedLeft},
    {'Ammo', Actor.EQUIPMENT_SLOT.Ammunition}, {'Helmet', Actor.EQUIPMENT_SLOT.Helmet},
    {'Cuirass', Actor.EQUIPMENT_SLOT.Cuirass}, {'Greaves', Actor.EQUIPMENT_SLOT.Greaves},
    {'Boots', Actor.EQUIPMENT_SLOT.Boots}, {'L pauldron', Actor.EQUIPMENT_SLOT.LeftPauldron},
    {'R pauldron', Actor.EQUIPMENT_SLOT.RightPauldron}, {'L gauntlet', Actor.EQUIPMENT_SLOT.LeftGauntlet},
    {'R gauntlet', Actor.EQUIPMENT_SLOT.RightGauntlet}, {'Shirt', Actor.EQUIPMENT_SLOT.Shirt},
    {'Pants', Actor.EQUIPMENT_SLOT.Pants}, {'Robe', Actor.EQUIPMENT_SLOT.Robe}, {'Skirt', Actor.EQUIPMENT_SLOT.Skirt},
    {'Amulet', Actor.EQUIPMENT_SLOT.Amulet}, {'Belt', Actor.EQUIPMENT_SLOT.Belt},
    {'L ring', Actor.EQUIPMENT_SLOT.LeftRing}, {'R ring', Actor.EQUIPMENT_SLOT.RightRing},
}

local function safe(fn, fallback)
    local ok, value = pcall(fn)
    if not ok or value == nil then return fallback end
    return value
end
local function field(obj, key, fallback)
    return safe(function() return obj[key] end, fallback)
end
local function num(v, fallback) v=tonumber(v); if v==nil then return fallback or 0 end; return v end
local function lower(v) return string.lower(tostring(v or '')) end
local function round(v) return math.floor(num(v,0)*100+0.5)/100 end

local function statSnapshot(getter)
    if type(getter) ~= 'function' then return nil end
    return safe(function()
        local s = getter(self)
        if not s then return nil end
        return {base=round(field(s,'base',0)), modified=round(field(s,'modified',field(s,'current',0))), current=round(field(s,'current',field(s,'modified',0)))}
    end, nil)
end

local function recordInfo()
    if self.type == Player or NPC.objectIsInstance(self) then
        local rec = safe(function() return NPC.record(self) end, nil)
        return {
            kind=self.type==Player and 'player' or 'npc', id=tostring(self.recordId or ''),
            name=tostring(field(rec,'name','')), race=tostring(field(rec,'race','')), class=tostring(field(rec,'class','')),
            script=tostring(field(rec,'mwscript','')), essential=field(rec,'isEssential',false)==true,
            persistent=field(rec,'isPersistent',false)==true, respawning=field(rec,'isRespawning',false)==true,
            autocalc=field(rec,'isAutocalc',false)==true, baseGold=num(field(rec,'baseGold',0),0),
        }
    end
    local rec = safe(function() return Creature.record(self) end, nil)
    local t, ct = Creature.TYPE or {}, ''
    local rt = field(rec,'type',nil)
    if rt == t.Creatures then ct='creature' elseif rt==t.Daedra then ct='daedra' elseif rt==t.Humanoid then ct='humanoid' elseif rt==t.Undead then ct='undead' else ct=tostring(rt or '') end
    return {
        kind='creature', id=tostring(self.recordId or ''), name=tostring(field(rec,'name','')), creatureType=ct,
        model=tostring(field(rec,'model','')), script=tostring(field(rec,'mwscript','')),
        essential=field(rec,'isEssential',false)==true, persistent=field(rec,'isPersistent',false)==true,
        respawning=field(rec,'isRespawning',false)==true, autocalc=field(rec,'isAutocalc',false)==true,
        soulValue=num(field(rec,'soulValue',0),0), canUseWeapons=field(rec,'canUseWeapons',false)==true,
        canFly=field(rec,'canFly',false)==true, canSwim=field(rec,'canSwim',false)==true,
    }
end

local function itemInfo(item)
    if not item then return nil end
    local rec = safe(function()
        if item.type and type(item.type.record)=='function' then return item.type.record(item) end
    end, nil)
    return {id=tostring(item.recordId or ''), name=tostring(field(rec,'name','')), count=math.max(1,math.floor(num(field(item,'count',1),1)))}
end

local function equipment()
    local out={}
    for _,slot in ipairs(EQUIPMENT_SLOTS) do
        local item=safe(function() return Actor.getEquipment(self,slot[2]) end,nil)
        if item then out[#out+1]={slot=slot[1], item=itemInfo(item)} end
    end
    return out
end

local function inventory()
    local out, total={},0
    local inv=safe(function() return Actor.inventory(self) end,nil)
    if not inv then return out,total,'unavailable' end
    local objects=safe(function() return inv:getAll() end,{}) or {}
    local counts={}
    for _,item in pairs(objects) do
        local info=itemInfo(item)
        if info and info.id~='' then
            local e=counts[info.id]
            if not e then e={id=info.id,name=info.name,count=0}; counts[info.id]=e end
            e.count=e.count+info.count; total=total+info.count
        end
    end
    for _,e in pairs(counts) do out[#out+1]=e end
    table.sort(out,function(a,b) return lower(a.name~='' and a.name or a.id)<lower(b.name~='' and b.name or b.id) end)
    return out,total,safe(function() return inv:isResolved() end,nil)
end

local function attributes()
    local out={}; local stats=Actor.stats and Actor.stats.attributes
    for _,id in ipairs(ATTRIBUTE_IDS) do local s=statSnapshot(stats and stats[id]); if s then out[id]=s end end
    return out
end
local function skills()
    local out={}
    if NPC.objectIsInstance(self) or self.type==Player then
        local stats=NPC.stats and NPC.stats.skills
        for _,id in ipairs(SKILL_IDS) do local s=statSnapshot(stats and stats[id]); if s then out[id]=s end end
    else
        local rec=safe(function() return Creature.record(self) end,nil)
        out.combat={base=num(field(rec,'combatSkill',0),0),modified=num(field(rec,'combatSkill',0),0),current=num(field(rec,'combatSkill',0),0)}
        out.magic={base=num(field(rec,'magicSkill',0),0),modified=num(field(rec,'magicSkill',0),0),current=num(field(rec,'magicSkill',0),0)}
        out.stealth={base=num(field(rec,'stealthSkill',0),0),modified=num(field(rec,'stealthSkill',0),0),current=num(field(rec,'stealthSkill',0),0)}
    end
    return out
end
local function resources()
    local d=Actor.stats and Actor.stats.dynamic
    return {health=statSnapshot(d and d.health),magicka=statSnapshot(d and d.magicka),fatigue=statSnapshot(d and d.fatigue)}
end
local function aiStats()
    local out={}; local a=Actor.stats and Actor.stats.ai
    for _,id in ipairs({'hello','fight','flee','alarm'}) do local s=statSnapshot(a and a[id]); if s then out[id]=s end end
    return out
end

local function magicKnown()
    local out={spells={},powers={},abilities={},diseases={},blights={},curses={}}
    local spellTypes=core.magic and core.magic.SPELL_TYPE or {}
    local list=safe(function() return Actor.spells(self) end,nil)
    if not list then return out end
    for _,sp in pairs(list) do
        local bucket='spells'; local t=field(sp,'type',nil)
        if t==spellTypes.Ability then bucket='abilities' elseif t==spellTypes.Power then bucket='powers' elseif t==spellTypes.Disease then bucket='diseases' elseif t==spellTypes.Blight then bucket='blights' elseif t==spellTypes.Curse then bucket='curses' end
        out[bucket][#out[bucket]+1]={id=tostring(field(sp,'id','')),name=tostring(field(sp,'name','')),cost=round(field(sp,'cost',0))}
    end
    for _,bucket in pairs(out) do table.sort(bucket,function(a,b) return lower(a.name~='' and a.name or a.id)<lower(b.name~='' and b.name or b.id) end) end
    return out
end

local function activeSpells()
    local out={}; local list=safe(function() return Actor.activeSpells(self) end,nil)
    if not list then return out end
    for _,sp in pairs(list) do
        local e={id=tostring(field(sp,'id','')),activeSpellId=tostring(field(sp,'activeSpellId','')),fromEquipment=field(sp,'fromEquipment',false)==true,effects={}}
        for _,fx in pairs(field(sp,'effects',{}) or {}) do
            e.effects[#e.effects+1]={id=tostring(field(fx,'id','')),name=tostring(field(fx,'name','')),magnitude=round(field(fx,'magnitudeThisFrame',field(fx,'magnitude',0))),duration=round(field(fx,'duration',0)),left=round(field(fx,'durationLeft',0)),attribute=tostring(field(fx,'affectedAttribute','') or ''),skill=tostring(field(fx,'affectedSkill','') or '')}
        end
        out[#out+1]=e
    end
    table.sort(out,function(a,b) return a.id<b.id end); return out
end

local function activeEffects()
    local out={}; local list=safe(function() return Actor.activeEffects(self) end,nil)
    if not list then return out end
    for _,fx in pairs(list) do
        local mag=num(field(fx,'magnitude',0),0)
        if math.abs(mag)>0.00001 then out[#out+1]={id=tostring(field(fx,'id','')),name=tostring(field(fx,'name','')),magnitude=round(mag),base=round(field(fx,'magnitudeBase',mag)),modifier=round(field(fx,'magnitudeModifier',0)),attribute=tostring(field(fx,'affectedAttribute','') or ''),skill=tostring(field(fx,'affectedSkill','') or '')} end
    end
    table.sort(out,function(a,b) return a.id<b.id end); return out
end

local function perks()
    local p=I.RequiemActorPerks
    if p and type(p.getActivePerks)=='function' then return safe(function() return p.getActivePerks() end,{}) or {} end
    return {}
end
local function tags()
    local t=I.RequiemActorTags
    if t and type(t.getTags)=='function' then return safe(function() return t.getTags() end,{}) or {} end
    return {}
end

local function factions()
    local out={}
    if not (NPC.objectIsInstance(self) or self.type==Player) then return out end
    local ids=safe(function() return NPC.getFactions(self) end,{}) or {}
    for _,id in pairs(ids) do out[#out+1]={id=tostring(id),rank=safe(function() return NPC.getFactionRank(self,id) end,0),reputation=safe(function() return NPC.getFactionReputation(self,id) end,0),expelled=safe(function() return NPC.isExpelled(self,id) end,false)==true} end
    table.sort(out,function(a,b) return a.id<b.id end); return out
end

local function combatState()
    local level=safe(function() local s=Actor.stats.level(self); return round(field(s,'current',field(s,'base',0))) end,0)
    return {
        level=level, dead=safe(function() return Actor.isDead(self) end,false)==true,
        knockedDown=safe(function() return Actor.getKnockedDown(self) end,false)==true,
        hitRecovery=safe(function() return Actor.getHitRecovery(self) end,false)==true,
        swimming=safe(function() return Actor.isSwimming(self) end,false)==true,
        onGround=safe(function() return Actor.isOnGround(self) end,false)==true,
        stance=tostring(safe(function() return Actor.getStance(self) end,'')),
        currentSpeed=round(safe(function() return Actor.getCurrentSpeed(self) end,0)),
        walkSpeed=round(safe(function() return Actor.getWalkSpeed(self) end,0)),
        runSpeed=round(safe(function() return Actor.getRunSpeed(self) end,0)),
        encumbrance=round(safe(function() return Actor.getEncumbrance(self) end,0)),
        capacity=round(safe(function() return Actor.getCapacity(self) end,0)),
        barterGold=round(safe(function() return Actor.getBarterGold(self) end,0)),
    }
end

local function inspectRequest(data)
    if type(data)~='table' or data.requester==nil then return end
    if data.interactionOnly or data.combatTargetOnly then
        if not Player.objectIsInstance(data.requester) then return end
        if data.combatTargetOnly then
            local target=safe(function()return I.AI.getActiveTarget('Combat')end,nil)
            data.requester:sendEvent('RequiemActorCombatTargetState',{
                actor=self.object,requestId=data.requestId,attacking=target==data.requester})
            return
        end
        -- Hover interactions also hide while this actor fights someone else.
        local targets=safe(function()return I.AI.getTargets('Combat')end,nil)
        data.requester:sendEvent('RequiemActorInteractionState',{
            actor=self.object,requestId=data.requestId,
            inCombat=targets and next(targets)~=nil,
        })
        return
    end
    local inv,total,resolved=inventory()
    data.requester:sendEvent('RequiemActorInspectResponse', {
        tagsOnly=data.tagsOnly==true, record=recordInfo(), tags=tags(), perks=perks(), combat=combatState(), resources=resources(),
        attributes=attributes(), skills=skills(), ai=aiStats(), factions=factions(), equipment=equipment(),
        inventory=inv, inventoryTotal=total, inventoryResolved=resolved, magic=magicKnown(),
        activeSpells=activeSpells(), activeEffects=activeEffects(),
    })
end

return { eventHandlers={ RequiemActorInspectRequest=inspectRequest } }
