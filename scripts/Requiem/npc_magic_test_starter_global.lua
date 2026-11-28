---@omw-context global
-- Cumulative starter helper: one saved hostile caster, not a second bootstrap.
local world=require('openmw.world')
local core=require('openmw.core')
local types=require('openmw.types')
local util=require('openmw.util')
local cfg=require('scripts.Requiem.balance_config').magicCasting.npc.testBootstrap
local L=core.l10n('Requiem')
local state={spawnElapsed=0,configureElapsed=0,ready=false,sent=false,hasSpawned=false,retiring={}}
local M={}
local function number(value)
    value=tonumber(value)
    return value and value==value and value>-math.huge and value<math.huge and value or 0
end
local function valid(actor)
    if not actor then return false end
    local ok,result=pcall(actor.isValid,actor)
    return ok and result==true
end
local function retire(actor)
    if not valid(actor) then return true end
    pcall(actor.sendEvent,actor,'RequiemNpcMagicTestStop',{})
    local ok,err=pcall(actor.remove,actor)
    if not ok then print('[Requiem:NpcMagicTest] RETIRE_FAILED | actor='..tostring(actor.id)..' | '..tostring(err)) end
    return ok
end
local function cleanup()
    local remaining={}
    for _,actor in ipairs(state.retiring) do if not retire(actor) then remaining[#remaining+1]=actor end end
    state.retiring=remaining
end
local function retireCurrent()
    if valid(state.actor) and not retire(state.actor) then state.retiring[#state.retiring+1]=state.actor end
    state.actor=nil;state.player=nil;state.sent=false;state.ready=false
end
local function spawn(player)
    local actor
    local ok,err=pcall(function()
        -- Generate a private record from a spell-less, non-autocalc template.
        -- It must start empty before any native/external spell selector can cache it.
        local record=world.createRecord(types.NPC.createRecordDraft({
            template=types.NPC.record(cfg.templateNpcId),name=L(cfg.nameKey),
            mwscript='',baseGold=0,servicesOffered={},travelDestinations={},
            isEssential=false,isRespawning=false,
        }))
        actor=world.createObject(record.id,1)
        for _,item in ipairs(types.Actor.inventory(actor):getAll()) do
            if types.Weapon.objectIsInstance(item) or types.Armor.objectIsInstance(item)
                or types.Potion.objectIsInstance(item) then item:remove() end
        end
        -- Keep the instance book empty too (including initial racial additions).
        -- Managed requests authenticate the catalog without a native selector.
        types.Actor.spells(actor):clear()
        actor:teleport(player.cell,player.position+player.rotation
            * util.vector3(cfg.spawnSide,cfg.spawnForward,0),
            {onGround=true,rotation=util.transform.rotateZ(player.rotation:getYaw()+math.pi)})
        actor:addScript('scripts/Requiem/npc_magic_test_actor.lua')
    end)
    if not ok then
        if valid(actor) and not retire(actor) then state.retiring[#state.retiring+1]=actor end
        print('[Requiem:NpcMagicTest] SPAWN_FAILED | '..tostring(err));return false
    end
    state.actor=actor;state.hasSpawned=true;state.configureElapsed=0;state.ready=false;state.sent=false
    print('[Requiem:NpcMagicTest] SPAWN | actor='..tostring(actor.id)..' | record='..tostring(actor.recordId))
    return true
end
function M.setup(player)
    cleanup()
    if cfg.enabled~=true then retireCurrent();return end
    if valid(player) and player.cell then state.player=player end
    -- A valid saved actor, including a dead one, is not replaced on reload.
end
function M.update(dt)
    if core.isWorldPaused() then return end
    cleanup()
    if cfg.enabled~=true then retireCurrent();return end
    if #state.retiring>0 or not valid(state.player) or not state.player.cell then return end
    dt=math.max(0,number(dt))
    if not valid(state.actor) then
        if state.hasSpawned then return end -- Death/corpse removal is not a new test trial.
        state.spawnElapsed=state.spawnElapsed+dt
        if state.spawnElapsed>=cfg.spawnDelaySeconds then
            if spawn(state.player) then state.spawnElapsed=0
            else state.spawnElapsed=cfg.spawnDelaySeconds-cfg.retryDelaySeconds end
        end
        return
    end
    if state.sent or state.ready or types.Actor.isDead(state.actor) then return end
    state.configureElapsed=state.configureElapsed+dt
    if state.configureElapsed<cfg.configureDelaySeconds then return end
    local ok,err=pcall(state.actor.sendEvent,state.actor,'RequiemNpcMagicTestConfigure',{target=state.player})
    if ok then state.sent=true
    else
        state.configureElapsed=cfg.configureDelaySeconds-cfg.retryDelaySeconds
        print('[Requiem:NpcMagicTest] CONFIGURE_FAILED | '..tostring(err))
    end
end
function M.ready(data)
    if cfg.enabled~=true or not state.sent or not valid(state.actor)
        or type(data)~='table' or data.actor~=state.actor then return end
    if not state.ready then
        state.ready=true
        print('[Requiem:NpcMagicTest] READY | actor='..tostring(state.actor.id)..' | spell='..cfg.spellId..' | hostile=true')
    end
end
function M.save() return state end
function M.load(data)
    state=type(data)=='table' and data or {spawnElapsed=0,configureElapsed=0,ready=false,sent=false,hasSpawned=false,retiring={}}
    state.retiring=state.retiring or {}
    state.spawnElapsed=number(state.spawnElapsed)
    state.configureElapsed=number(state.configureElapsed)
    -- A saved unconfirmed event is not a confirmed local setup. Repeating
    -- Configure only repeats the handshake for a pending/configured actor.
    if state.sent and not state.ready then state.sent=false end
    -- Confirmed setup remains adopted; never replay resources or Combat.
    if cfg.enabled~=true then retireCurrent() end
end
function M.newGame() state={spawnElapsed=0,configureElapsed=0,ready=false,sent=false,hasSpawned=false,retiring={}} end
return M
