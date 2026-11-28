---@omw-context global
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local rules = require('scripts.Requiem.trade_rules')
local policy = require('scripts.Requiem.chest_rules')
local theft = require('scripts.Requiem.theft_chest')
local boundWeapons = require('scripts.Requiem.bound_weapon_records')
local boundEquipment = require('scripts.Requiem.bound_equipment')
local Container, Actor = types.Container, types.Actor
local admitted, chest, reach, session, lastRequest, directHost
local eligible = {}
local directAllowed=false
local admittedMode, exchangeMode, profit
local released

local function reset()
    admitted, chest, reach, session, lastRequest, directHost = nil, nil, nil, nil, nil, nil
    released, admittedMode, exchangeMode, profit = nil, nil, nil, nil
end

local function available(player, target, mode)
    return rules.valid(target) and target ~= player
        and target.enabled and not target.parentContainer and player.cell and target.cell
        and player.cell:isInSameSpace(target) and not Actor.isDead(player)
        and policy.isAccessible(target, mode)
end

-- Object-specific handlers and higher-priority type handlers have already
-- run. A static container or a corpse with no activation gate can start
-- with hidden windows. Animated containers still reach their native loot key.
local function openHidden(target, player)
    if player ~= world.players[1] or not available(player,target) or types.NPC.isWerewolf(player) then return end
    if Container.objectIsInstance(target) then
        if not eligible[target.id] or not policy.simpleOpening(target) then return end
    elseif not directAllowed or not policy.simpleCorpse(target) then return end
    Actor.activeEffects(player):remove('invisibility')
    player:sendEvent('RequiemChestActivate', {chest=target, reach=policy.reach(player,target)})
    return false
end
I.Activation.addHandlerForType(Container,openHidden)
I.Activation.addHandlerForType(types.NPC,openHidden)
I.Activation.addHandlerForType(types.Creature,openHidden)

local function contract()
    local script=world.mwscript.getLocalScript(chest,world.players[1])
    if script and type(script.variables.minimumprofit)=='number' then return script.variables end
end

local function updatePermission()
    if exchangeMode=='Companion' then
        local player=world.players[1]
        if not player or not chest or not chest:isValid() then return end
        local vars=contract()
        local current=vars and vars.minimumprofit or false
        if profit~=current then
            profit=current
            player:sendEvent('RequiemCompanionAccount',{chest=chest,session=session,profit=current})
        end
        return
    end
    if not chest or not chest:isValid() or not policy.needsTheftPermission(chest) then return end
    local player = world.players[1]
    if not player then return end
    local allowed = theft.permissionReleased(player, chest)
    if allowed ~= released then
        released = allowed
        player:sendEvent('RequiemChestPermission', {chest=chest, session=session, released=released})
    end
end

local function begin(data)
    if data.player ~= world.players[1] then return end
    if data.chest == admitted and available(data.player, data.chest, admittedMode) then
        exchangeMode, admittedMode = admittedMode, nil
        admitted = nil
        chest, session, lastRequest, directHost = data.chest, data.session, 0, data.directHost
        reach = policy.reach(data.player, chest)
        updatePermission()
    end
end

-- OpenMW calculates weights as 32-bit floats and allows one float step above
-- capacity. Round the stack weight and the total the same way at the boundary.
local function floatStep(weight)
    local _, exponent = math.frexp(weight)
    return 2 ^ math.max(-149, exponent - 24)
end

local function floatWeight(weight)
    local step = floatStep(weight)
    local units = weight / step
    local lower = math.floor(units)
    if units - lower == 0.5 then return (lower + lower % 2) * step end
    return math.floor(units + 0.5) * step
end

local function checkItem(item, source, count, depositing)
    if not rules.valid(item) or item.parentContainer ~= source or not rules.quantity(count)
        or count > item.count or not types.Item.isCarriable(item) or item.recordId == 'werewolfrobe' then
        return 'Changed'
    end
    if rules.boundRecord(item.recordId)
        or types.Weapon.objectIsInstance(item) and boundWeapons.get(item.recordId)
        or types.Armor.objectIsInstance(item) and boundEquipment.armorState(item) then return 'Bound' end
    local norm = I.RequiemPotionNormalization
    if norm and norm.isPending(item) then return 'Changed' end
    if depositing and Container.objectIsInstance(chest) then
        if Container.record(chest).isOrganic then return 'Organic' end
        local capacity = Container.getCapacity(chest)
        if capacity <= 0 then return 'Full' end
        local stackWeight = floatWeight(item.type.record(item).weight * floatWeight(count))
        local total = floatWeight(Container.getEncumbrance(chest) + stackWeight)
        if total > capacity + floatStep(capacity) then return 'Full' end
    end
end

local function transfer(item, count, source, destination, crime)
    local withdrawing = source == chest
    local receipt = withdrawing and Container.objectIsInstance(chest)
        and I.RequiemTheft.prepareChestWithdrawal(destination, chest, item, count, crime)
    local account=exchangeMode=='Companion' and contract()
    local delta=account and theft.unitValue(item)*count*(withdrawing and -1 or 1)
    local equipped = (not withdrawing or exchangeMode=='Companion' or policy.isCorpse(source)) and Actor.hasEquipped(source, item)
    local portion = item
    if count ~= item.count then portion = item:split(count) end
    local variables, previousEquip
    local ok, err = pcall(function()
        if equipped then
            -- InventoryStore removes the slot and selected enchantment when
            -- the last copy leaves. Its zero-count cleanup skips OnPCEquip.
            -- Only the outgoing copies should have their equip flag cleared.
            local script = world.mwscript.getLocalScript(portion)
            if script and script.variables.onpcequip ~= nil then
                variables, previousEquip = script.variables, script.variables.onpcequip
                variables.onpcequip = 0
            end
        end
        portion:moveInto(destination)
    end)
    if not ok then
        if variables then variables.onpcequip = previousEquip end
        if portion ~= item and portion:isValid() then portion:moveInto(source) end
        error(err)
    end
    if account then account.minimumprofit=account.minimumprofit+delta end
    if receipt then I.RequiemTheft.trackChestWithdrawal(receipt) end
end

local function execute(data, player)
    if not available(player, chest, exchangeMode) or (player.position-chest.position):length() > reach then return 'Changed' end
    local depositing = data.action == 'put'
    if not depositing and data.action ~= 'take' and data.action ~= 'all' then return 'Changed' end
    if not depositing and exchangeMode~='Companion' and policy.takingIsTheft(player, chest, theft.permissionReleased(player, chest)) ~= data.theftRisk then
        updatePermission()
        return 'Changed'
    end
    local soundItem
    if data.action == 'all' then
        local items = {}
        -- Match the displayed contents, including every category when the
        -- table is filtered. Invisible lights can also live in a container.
        for _, item in ipairs(policy.inventory(chest):getAll()) do
            if item.count > 0 and types.Item.isCarriable(item) and item.recordId ~= 'werewolfrobe' then
                local reason = checkItem(item, chest, item.count, false)
                if reason then return reason end
                items[#items+1] = item
            end
        end
        soundItem = items[1] and items[1].recordId
        for _, item in ipairs(items) do transfer(item, item.count, chest, player, data.crime) end
    else
        local from, to = depositing and player or chest, depositing and chest or player
        if not rules.valid(data.item) or data.item.count ~= data.expected then return 'Changed' end
        local reason = checkItem(data.item, from, data.count, depositing)
        if reason then return reason end
        soundItem = data.item.recordId
        transfer(data.item, data.count, from, to, data.crime)
    end
    return 'Done', soundItem
end

local function request(data,authorization)
    local player = world.players[1]
    if not player or data.player ~= player then return end
    local reason, soundItem = 'Changed', nil
    if chest and data.chest == chest and data.session == session and rules.quantity(data.request)
        and (authorization and data.request==lastRequest or not authorization and data.request>lastRequest) then
        lastRequest = data.request
        local restricted=data.action~='put' and Container.objectIsInstance(chest)
            and policy.takingIsTheft(player,chest,theft.permissionReleased(player,chest))
        if restricted and not authorization then
            I.RequiemTheft.requestChestAction(data)
            return -- keep this request pending until its fresh witness replies
        end
        if authorization and not authorization.ready then reason='DetectionUnavailable'
        elseif not authorization or restricted and I.RequiemTheft.armChestAction(authorization.id,player,chest) then
            data.crime=authorization and authorization.id
            local ok, result, moved = pcall(execute, data, player)
            if ok then reason, soundItem = result, moved
            else print('[Requiem:Chest] '..tostring(result)) end
        end
    end
    if authorization and (reason~='Done' or not soundItem) then I.RequiemTheft.cancelAction(authorization.id) end
    if exchangeMode=='Companion' then updatePermission() end
    player:sendEvent('RequiemChestResult', {session=data.session, request=data.request,
        action=data.action, reason=reason, soundItem=soundItem})
end

return {
    engineHandlers={onInit=reset, onUpdate=updatePermission, onLoad=function() reset();eligible={};directAllowed=false end},
    eventHandlers={
        RequiemChestCandidates=function(data)
            if data.player ~= world.players[1] then return end
            directAllowed=data.directAllowed==true
            eligible = {}
            for _, object in ipairs(data.chests) do
                if rules.valid(object) and Container.objectIsInstance(object) then eligible[object.id] = true end
            end
        end,
        -- theft_player already forwards the actual UiModeChanged target,
        -- independently of requests made by the table.
        RequiemTheftContainerMode=function(data)
            if data.player ~= world.players[1] then return end
            if data.newMode == 'Container' or data.newMode == 'Companion' then
                -- Updating the panels on the current target, or uncovering it
                -- beneath a modal, doesn't start a new transfer session.
                local same=exchangeMode==data.newMode and (not data.target or data.target==chest)
                if same and (directHost or not data.target) then return end
                reset()
                if available(data.player, data.target, data.newMode) then admitted,admittedMode = data.target,data.newMode end
            elseif not data.newMode or not chest or exchangeMode=='Companion' and not data.companionStillOpen then reset() end
        end,
        RequiemChestOpened=begin,
        RequiemChestClosed=function(data)
            if data.player == world.players[1] and data.session == session then reset() end
        end,
        RequiemChestTransfer=request,
        RequiemTheftChestReady=function(data)request(data.context,data)end,
    },
}
