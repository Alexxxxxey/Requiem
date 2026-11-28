---@omw-context global
-- Helper of the existing cumulative starter, not another automatic bootstrap.
local world = require('openmw.world')
local core = require('openmw.core')
local types = require('openmw.types')
local util = require('openmw.util')
local I = require('openmw.interfaces')
local cfg = require('scripts.Requiem.balance_config').alchemyPoison.testFixture
local catalog = require('scripts.Requiem.potion_catalog')
local L = core.l10n('Requiem')
local state = {provisioned=false, entries={}}
local hooks = {}
local function valid(o) return o and o:isValid() end
local function scenario(id)
    for _, def in ipairs(cfg.scenarios) do if def.id == id then return def end end
end
local function message(player, key)
    if valid(player) then player:sendEvent('RequiemWeaponPoisonTestMessage', {key=key}) end
end
local function coat(entry, def)
    if not def.weaponId then return true end
    if not I.RequiemWeaponPoison then return false end
    entry.weapon=types.Actor.getEquipment(entry.actor)[types.Actor.EQUIPMENT_SLOT.CarriedRight]
    return I.RequiemWeaponPoison.coatExistingWeapon(entry.weapon,
        catalog.recordId(def.poisonKey, def.poisonTier))
end
local function installHook(entry)
    if not valid(entry.actor) or hooks[entry.actor.id] then return end
    I.Activation.addHandlerForObject(entry.actor, function(_, player)
        if cfg.enabled ~= true or not types.Player.objectIsInstance(player) then return end
        if cfg.autoSpawn ~= true or entry.retiring then return false end
        if not entry.ready then message(player, 'WeaponPoisonTestNotReady'); return false end
        if types.Actor.isDead(entry.actor) then message(player, 'WeaponPoisonTestDead'); return false end
        local def = scenario(entry.scenario)
        if def.weaponId then
            entry.fighting = not entry.fighting
            if entry.fighting then coat(entry, def) end -- explicit new trial; never automatic NPC AI
            entry.actor:sendEvent('RequiemWeaponPoisonTestCombat', {target=player, start=entry.fighting})
            message(player, entry.fighting and 'WeaponPoisonTestFightStarted' or 'WeaponPoisonTestFightStopped')
        else
            entry.actor:sendEvent('RequiemWeaponPoisonTestReset', {})
            message(player, 'WeaponPoisonTestReset')
        end
        return false
    end)
    hooks[entry.actor.id] = true
end
local function grant(player)
    if state.provisioned then return end
    local inv = types.Actor.inventory(player)
    local function ensure(id, count)
        local missing = count - inv:countOf(id)
        if missing <= 0 then return end
        world.createObject(id, missing):moveInto(inv)
    end
    for _, item in ipairs(cfg.items) do ensure(item.id, item.count) end
    for _, key in ipairs({'damageHealth','lingeringDamageHealth','paralysis'}) do
        for _, tier in ipairs(catalog.tierOrder) do ensure(catalog.recordId(key,tier), cfg.poisonBottleCount) end
    end
    state.provisioned = true -- no replenishment of spent bottles/ammo on reload
end
local function spawn(player, def)
    local record = world.createRecord(types.NPC.createRecordDraft({
        template=types.NPC.record(cfg.templateNpcId), name=L(def.nameKey),
        mwscript='', baseGold=0, servicesOffered={}, travelDestinations={},
        isEssential=false, isRespawning=false,
    }))
    local actor = world.createObject(record.id, 1)
    local ok, err = pcall(function()
        for _, item in ipairs(types.Actor.inventory(actor):getAll()) do
            if types.Weapon.objectIsInstance(item) or types.Armor.objectIsInstance(item)
                or types.Potion.objectIsInstance(item) then item:remove() end
        end
        types.Actor.spells(actor):clear()
        actor:teleport(player.cell, player.position + player.rotation
            * util.vector3(def.side, def.forward, 0),
            {onGround=true, rotation=util.transform.rotateZ(player.rotation:getYaw() + math.pi)})
        actor:addScript('scripts/Requiem/weapon_poison_test_actor.lua')
        local entry = {actor=actor,scenario=def.id,elapsed=0,ready=false,fighting=false}
        local inv = types.Actor.inventory(actor)
        if def.weaponId then
            world.createObject(def.weaponId, 1):moveInto(inv)
        end
        if def.ammoId then world.createObject(def.ammoId,def.ammoCount):moveInto(inv) end
        state.entries[#state.entries+1] = entry
        installHook(entry)
    end)
    if not ok then actor:remove(); error(err) end
end
local M = {}
function M.enabled() return cfg.enabled == true end
local function retireActors()
    local remaining = {}
    for _, entry in ipairs(state.entries) do
        if valid(entry.actor) then
            -- These exact saved handles are our arena. A shared Arrille
            -- template ID never authorizes removing another NPC in the world.
            entry.retiring=true;entry.ready=false;entry.fighting=false
            pcall(entry.actor.sendEvent,entry.actor,'RequiemWeaponPoisonTestCombat',{start=false})
            local ok,err=pcall(entry.actor.remove,entry.actor)
            if not ok then
                remaining[#remaining+1]=entry
                if not entry.cleanupReported then
                    entry.cleanupReported=true
                    print('[Requiem:WeaponPoisonTest] RETIRE_FAILED | actor='..tostring(entry.actor.id)
                        ..' | retry=true | '..tostring(err))
                end
            else
                hooks[entry.actor.id]=nil
                print('[Requiem:WeaponPoisonTest] RETIRED | actor='..tostring(entry.actor.id))
            end
        end
    end
    state.entries=remaining -- Failed removals remain saveable and retryable.
end
function M.setup(player)
    if not M.enabled() then retireActors();return end
    local ok, err = pcall(function()
        grant(player)
        if cfg.autoSpawn ~= true then retireActors();return end
        for _, def in ipairs(cfg.scenarios) do
            local found = false
            for _, entry in ipairs(state.entries) do
                if entry.scenario == def.id and valid(entry.actor) then found = true; installHook(entry) end
            end
            if not found then spawn(player, def) end
        end
        message(player,'WeaponPoisonTestReady')
    end)
    if not ok then
        print('[Requiem:WeaponPoisonTest] SETUP_FAILED | '..tostring(err))
        message(player,'WeaponPoisonTestSetupFailed')
    end
end
local function coatingReady(entry)
    local weapon=types.Actor.getEquipment(entry.actor)[types.Actor.EQUIPMENT_SLOT.CarriedRight]
    if not valid(weapon) or not I.RequiemWeaponPoison.isCoatedWeapon(weapon) then return false end
    entry.weapon=weapon
    return true
end
local function markReady(entry,resistance)
    entry.ready=true;entry.failed=nil;entry.coating=nil;entry.resistance=nil
    print('[Requiem:WeaponPoisonTest] READY | '..entry.scenario..' | resistance='..resistance)
end
function M.update(dt)
    if not M.enabled() or cfg.autoSpawn ~= true then retireActors();return end
    for _, entry in ipairs(state.entries) do
        if valid(entry.actor) and not entry.ready and not entry.failed then
            entry.elapsed = entry.elapsed + math.max(0,tonumber(dt) or 0)
            if entry.coating and coatingReady(entry) then markReady(entry,entry.resistance) end
            if not entry.ready and not entry.coating and entry.elapsed >= cfg.configureDelaySeconds and not entry.sent then
                entry.actor:sendEvent('RequiemWeaponPoisonTestConfigure',{scenario=entry.scenario})
                entry.sent = true
            end
            if not entry.ready and entry.elapsed >= cfg.readinessTimeoutSeconds then
                entry.failed = true
                print('[Requiem:WeaponPoisonTest] READY_TIMEOUT | '..entry.scenario)
            end
        end
    end
end
function M.ready(data)
    if not M.enabled() or cfg.autoSpawn ~= true or not data then return end
    for _, entry in ipairs(state.entries) do
        if entry.actor == data.actor and not entry.ready then
            local def = scenario(entry.scenario)
            if def.weaponId then
                entry.weapon = types.Actor.getEquipment(entry.actor)[types.Actor.EQUIPMENT_SLOT.CarriedRight]
                if not valid(entry.weapon) or entry.weapon.recordId ~= def.weaponId or not coat(entry,def) then
                    print('[Requiem:WeaponPoisonTest] COAT_FAILED | '..entry.scenario)
                    return
                end
                entry.coating=true;entry.resistance=data.resistance
                if not coatingReady(entry) then return end
            end
            markReady(entry,data.resistance)
        end
    end
end
function M.save() return state end
function M.load(data)
    state = data or {provisioned=false,entries={}}
    hooks = {}
    for _, entry in ipairs(state.entries) do
        if not entry.ready then
            if not entry.coating then entry.sent=nil end
            entry.failed=nil;entry.elapsed=0
        end
    end
end
function M.newGame() state={provisioned=false,entries={}}; hooks={} end
return M
