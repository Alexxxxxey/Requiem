---@omw-context global
-- Morrowind Requiem v0.96z81hp6
-- Canonical cumulative starter with the current gated weapon poison test slice.

local world = require('openmw.world')
local core = require('openmw.core')
local util = require('openmw.util')
local types = require('openmw.types')
local balance = require('scripts.Requiem.balance_config')

local Player = types.Player
local cfg = (((balance.magic or {}).alteration or {}).testBootstrap or {})
-- Exact reviewed thrown collection:37 official +14 curated crafting gap fillers.
-- Excludes the technical/cut weapon-form azura_star_unique.
local THROWN_TEST_ITEMS = {
    'ab_w_chitindart',
    'ab_w_daedricknife',
    'ab_w_daedricstar',
    'ab_w_dwrvknife',
    'ab_w_dwrvstar',
    'ab_w_ebonyknife',
    'ab_w_glassdart',
    'black dart',
    'bleeder dart',
    'carmine dart',
    'centurion_projectile_dart',
    'centurion_projectile_dart_shock',
    'chitin throwing star',
    'cruel flamestar',
    'cruel shardstar',
    'cruel sparkstar',
    'cruel viperstar',
    'daedric dart',
    'dart_uniq_judgement',
    'ebony dart',
    'ebony dart_db_unique',
    'ebony throwing star',
    'fine black dart',
    'fine bleeder dart',
    'fine carmine dart',
    'fine spring dart',
    'firebite star',
    'flamestar',
    'flying viper',
    'glass throwing knife',
    'glass throwing star',
    'her dart',
    'iron throwing knife',
    'shardstar',
    'silver dart',
    'silver throwing star',
    'sparkstar',
    'spite_dart',
    'spring dart',
    'steel dart',
    'steel throwing knife',
    'steel throwing star',
    't_com_adamant_dart',
    't_com_adamant_knife',
    't_com_adamant_star',
    't_de_bonemold_dart_01',
    't_de_bonemold_throwstar_01',
    't_orc_regular_throwingknife_01',
    't_orc_regular_throwingstar_01',
    'throwing knife of sureflight',
    'viperstar',
}
local pending = nil
local enemyActor
local enemyPending
local enemyCfg = balance.reflectChannel.enemyTest
local wardCleanupActors = {}
local icewindActors = {}
local icewindPending = {}
local icewindCfg = balance.destructionStreams.ownedDelivery
local icewindTest = icewindCfg.testHarness or {}
local poisonTest = (balance.restorationPoisonCure or {}).testFixture or {}
local poisonTarget
local weaponPoisonTest = require('scripts.Requiem.weapon_poison_test_setup')
local channelScrollTest = require('scripts.Requiem.channel_scroll_test_setup')
local potionCatalogTest = require('scripts.Requiem.potion_catalog_test_setup')
local npcMagicTest = require('scripts.Requiem.npc_magic_test_starter_global')
local nixHoundCfg = (balance.creatures or {}).testBootstrap or {}
local nixHoundTest = {done=false}
local smallAnimalCfg = (((balance.creatures or {}).smallAnimals or {}).testBootstrap or {})
local smallAnimalTest = {done=false}
local cliffRacerCfg = (((balance.creatures or {}).cliffRacers or {}).testBootstrap or {})
local cliffRacerTest = {done=false}
local cleanupFailures = {}
local function spawnWardEnemy(player)
    if not enemyCfg.enabled then return end
    if enemyActor then
        local ok, exists=pcall(enemyActor.isValid, enemyActor)
        if ok and exists then return end
    end
    local actor
    local ok, err = pcall(function()
        actor = world.createObject(enemyCfg.recordId, 1)
        actor:teleport(player.cell, player.position + player.rotation * util.vector3(0, enemyCfg.distance, 0), {onGround=true})
        local spells = types.Actor.spells(actor)
        -- Keep the actor's native combat/casting AI, but remove melee alternatives.
        for _, item in ipairs(types.Actor.inventory(actor):getAll()) do
            if types.Weapon.objectIsInstance(item) then item:remove() end
        end
        spells:clear()
        spells:add(balance.reflectChannel.testBoltSpellId)
        actor:addScript('scripts/Requiem/ward_test_actor.lua')
        enemyActor=actor
        enemyPending={actor=actor, player=player, elapsed=0}
        print('[Requiem:WardTest] SPAWN | actor='..tostring(actor.id)..' | distance='..tostring(enemyCfg.distance)..' | position='..tostring(actor.position))
    end)
    if not ok then
        if actor then pcall(actor.remove, actor) end
        print('[Requiem:WardTest] SPAWN FAILED | '..tostring(err))
    end
end
local DELAY = 0.75

local function valid(player)
    if not player then return false end
    local ok, result = pcall(player.isValid, player)
    return ok and result == true
end

local function removeFixture(actor, kind)
    if not valid(actor) then return true end
    local id = tostring(actor.id)
    local ok, err = pcall(actor.remove, actor)
    if ok then
        cleanupFailures[id] = nil
        print('[Requiem:TestStarter] FIXTURE_REMOVED | kind='..kind..' | actor='..id)
        return true
    end
    if not cleanupFailures[id] then
        cleanupFailures[id] = true
        print('[Requiem:TestStarter] FIXTURE_REMOVE_FAILED | kind='..kind..' | actor='..id
            ..' | retry=true | '..tostring(err))
    end
    return false
end

local function retireDisabledFixtures()
    if nixHoundCfg.enabled ~= true then
        nixHoundTest.player = nil
        nixHoundTest.pendingLifts = nil
        if removeFixture(nixHoundTest.actor, 'NixHound') then nixHoundTest.actor = nil end
    end
    if smallAnimalCfg.enabled ~= true then
        smallAnimalTest.player = nil
        smallAnimalTest.pendingLifts = nil
        local remaining={}
        for _,actor in ipairs(smallAnimalTest.actors or {}) do
            if not removeFixture(actor,'SmallAnimal') then remaining[#remaining+1]=actor end
        end
        smallAnimalTest.actors=remaining
    end
    if cliffRacerCfg.enabled ~= true then
        cliffRacerTest.player = nil
        cliffRacerTest.pendingLifts = nil
        if removeFixture(cliffRacerTest.actor, 'CliffRacer') then cliffRacerTest.actor = nil end
    end
    if enemyCfg.enabled ~= true then
        local remaining, seen = {}, {}
        local function retire(actor)
            if not valid(actor) then return end
            local id = tostring(actor.id)
            if seen[id] then return end
            seen[id] = true
            if not removeFixture(actor, 'Ward') then remaining[#remaining + 1] = actor end
        end
        for _, actor in ipairs(wardCleanupActors) do retire(actor) end
        retire(enemyActor)
        retire(enemyPending and enemyPending.actor)
        wardCleanupActors = remaining
        enemyActor = nil
        enemyPending = nil -- Never activate a retired saved caster while cleanup retries.
    end
    if icewindCfg.enabled ~= true or icewindTest.enabled ~= true or icewindTest.autoSpawn ~= true then
        -- Only handles saved by this starter are ours. Never find actors by recordId.
        local remaining, seen = {}, {}
        local function retire(actor)
            if not valid(actor) then return end
            local id = tostring(actor.id)
            if seen[id] then return end
            seen[id] = true
            if not removeFixture(actor, 'Icewind') then remaining[#remaining + 1] = actor end
        end
        for _, actor in ipairs(icewindActors) do retire(actor) end
        for _, entry in ipairs(icewindPending) do retire(entry.actor) end
        icewindActors = remaining -- Failed removals remain saveable and retry next update.
        icewindPending = {} -- A retired fixture must never receive delayed configuration.
    end
    if poisonTest.enabled ~= true or poisonTest.autoSpawn ~= true then
        if removeFixture(poisonTarget, 'Poison') then poisonTarget = nil end
    end
end

local function spawnCreatureTestSet(settings,state,label)
    if settings.enabled == true and state.pendingLifts then
        local lifts=state.pendingLifts
        state.pendingLifts=nil
        for _,entry in ipairs(lifts) do
            if valid(entry.actor) then
                local ok,err=pcall(function()
                    -- Teleport resolves on the next engine frame. Read the grounded
                    -- result here instead of issuing two conflicting moves at creation.
                    entry.actor:teleport(entry.actor.cell,entry.actor.position+util.vector3(0,0,entry.height),
                        {onGround=false,rotation=util.transform.rotateZ(entry.yaw)})
                    print('[Requiem:'..label..'] AIRBORNE_READY | actor='..tostring(entry.actor.id)
                        ..' | height='..tostring(entry.height))
                end)
                if not ok then
                    removeFixture(entry.actor,label)
                    print('[Requiem:'..label..'] SPAWN_FAILED | '..tostring(err))
                end
            end
        end
    end
    local player = state.player
    if settings.enabled ~= true or state.done or not valid(player)
        or not player.cell or not player.cell.isExterior then return end
    -- Only yaw contributes: looking down must not shorten the safe separation.
    -- Queue indoors until the first exterior rather than placing behind a wall.
    local yaw = player.rotation:getYaw()
    state.done = true
    state.player = nil
    state.actors = state.actors or {}
    for _,entry in ipairs(settings.entries or {settings}) do
        local position=player.position+util.transform.rotateZ(yaw)
            * util.vector3(entry.side or 0,entry.spawnForward or settings.spawnForward,0)
        local actor
        local ok,err=pcall(function()
            actor=world.createObject(entry.recordId,1)
            actor:teleport(player.cell,position,{onGround=true,
                rotation=util.transform.rotateZ(yaw+(settings.facePlayer==true and math.pi or 0))})
            local height=entry.spawnHeight or settings.spawnHeight or 0
            if height~=0 then
                -- Resolve native ground first, then place this airborne fixture once.
                -- Runtime flight always uses ordinary actor controls.
                state.pendingLifts=state.pendingLifts or {}
                state.pendingLifts[#state.pendingLifts+1]={actor=actor,height=height,
                    yaw=yaw+(settings.facePlayer==true and math.pi or 0)}
            end
            if settings.entries then state.actors[#state.actors+1]=actor else state.actor=actor end
            print('[Requiem:'..label..'] SPAWN | record='..entry.recordId..' | actor='..tostring(actor.id)
                ..' | forward='..tostring(entry.spawnForward or settings.spawnForward)..' | side='..tostring(entry.side or 0))
        end)
        if not ok then
            if valid(actor) then removeFixture(actor,label) end
            print('[Requiem:'..label..'] SPAWN_FAILED | '..tostring(err))
        end
    end
end

local function spawnPoisonTarget(player)
    if poisonTest.enabled ~= true or poisonTest.autoSpawn ~= true or valid(poisonTarget) then return end
    local actor
    local ok, err = pcall(function()
        actor = world.createObject(poisonTest.targetRecordId, 1)
        actor:teleport(player.cell, player.position + player.rotation
            * util.vector3(0, poisonTest.spawnForward, 0), {onGround=true})
        actor:addScript('scripts/Requiem/restoration_poison_test_actor.lua')
        poisonTarget = actor
        print('[Requiem:PoisonTest] SPAWN | target='..tostring(actor.id)
            ..' | distance='..tostring(poisonTest.spawnForward))
    end)
    if not ok then
        if valid(actor) then pcall(actor.remove, actor) end
        print('[Requiem:PoisonTest] SPAWN_FAILED | '..tostring(err))
    end
end

local function spawnIcewindTargets(player)
    if icewindCfg.enabled ~= true or icewindTest.enabled ~= true
        or icewindTest.autoSpawn ~= true then return end
    local scenarios = icewindTest.scenarios or {}
    local complete = #icewindActors == #scenarios
    for _, actor in ipairs(icewindActors) do
        if not valid(actor) then complete = false end
    end
    if complete then return end
    for _, actor in ipairs(icewindActors) do
        if valid(actor) then pcall(actor.remove, actor) end
    end
    icewindActors = {}
    icewindPending = {}
    for index, scenario in ipairs(scenarios) do
        local actor
        local stage = 'create'
        local ok, err = pcall(function()
            actor = world.createObject(icewindTest.recordId, 1)
            local side = (index - (#scenarios + 1) / 2) * icewindTest.spawnSideSpacing
            stage = 'teleport'
            actor:teleport(player.cell, player.position + player.rotation
                * util.vector3(side, icewindTest.spawnForward, 0), {onGround=true})
            stage = 'clear-spells'
            types.Actor.spells(actor):clear()
            stage = 'attach-script'
            actor:addScript('scripts/Requiem/icewind_test_actor.lua')
            icewindPending[#icewindPending + 1] = {actor=actor,scenario=scenario,elapsed=0}
            print(string.format('[Requiem:IcewindTest] SPAWN | slot=%d/%d | scenario=%s | actor=%s | side=%.1f | forward=%.1f',
                index, #scenarios, scenario, tostring(actor.id), side, icewindTest.spawnForward))
        end)
        if not ok then
            if valid(actor) then pcall(actor.remove, actor) end
            for _, previous in ipairs(icewindActors) do
                if valid(previous) then pcall(previous.remove, previous) end
            end
            icewindActors = {}
            icewindPending = {}
            print('[Requiem:IcewindTest] SPAWN_FAILED | slot='..index..' | stage='..stage..' | '..tostring(err))
            return
        end
        icewindActors[#icewindActors + 1] = actor
    end
    print('[Requiem:IcewindTest] LINEUP_READY | left-to-right='..table.concat(scenarios,','))
end

local function onPlayerAdded(player)
    if cfg.enabled ~= true then return end
    pending = { player = player, elapsed = 0.0 }
end

local function onUpdate(dt)
    if core.isWorldPaused() then return end
    retireDisabledFixtures()
    spawnCreatureTestSet(nixHoundCfg,nixHoundTest,'NixHoundTest')
    spawnCreatureTestSet(smallAnimalCfg,smallAnimalTest,'SmallAnimalTest')
    spawnCreatureTestSet(cliffRacerCfg,cliffRacerTest,'CliffRacerTest')
    weaponPoisonTest.update(dt)
    npcMagicTest.update(dt)
    for index=#icewindPending,1,-1 do
        local entry=icewindPending[index]
        if not valid(entry.actor) then
            table.remove(icewindPending,index)
        else
            entry.elapsed=entry.elapsed+math.max(0,tonumber(dt) or 0)
            if entry.elapsed >= icewindTest.configureDelay then
                entry.actor:sendEvent('RequiemIcewindTestConfigure',{scenario=entry.scenario})
                entry.actor:sendEvent('RequiemElementalStreamDiagnosticReset',{})
                print('[Requiem:IcewindTest] CONFIG_SENT | scenario='..entry.scenario..' | actor='..tostring(entry.actor.id))
                table.remove(icewindPending,index)
            end
        end
    end
    if enemyPending then
        enemyPending.elapsed=enemyPending.elapsed+math.max(0,tonumber(dt) or 0)
        if enemyPending.elapsed >= enemyCfg.activationDelay then
            local e=enemyPending;enemyPending=nil
            if valid(e.actor) and valid(e.player) then
                e.actor:sendEvent('RequiemWardTestStart', {target=e.player})
                print('[Requiem:WardTest] READY | hostile='..enemyCfg.recordId..' | spell='..balance.reflectChannel.testBoltSpellId)
            end
        end
    end
    if not pending then return end
    if not valid(pending.player) then pending = nil return end
    pending.elapsed = pending.elapsed + math.max(0.0, tonumber(dt) or 0.0)
    if pending.elapsed < DELAY then return end

    local ready = true
    if Player and type(Player.isCharGenFinished) == 'function' then
        local ok, value = pcall(Player.isCharGenFinished, pending.player)
        ready = ok and value == true
    end
    if not ready then pending.elapsed = DELAY - 0.20 return end

    local player = pending.player
    pending = nil
    -- Creature placement must not depend on unrelated cumulative item grants.
    if nixHoundCfg.enabled == true and not nixHoundTest.done then
        nixHoundTest.player = player
        spawnCreatureTestSet(nixHoundCfg,nixHoundTest,'NixHoundTest')
    end
    if smallAnimalCfg.enabled == true and not smallAnimalTest.done then
        smallAnimalTest.player=player
        spawnCreatureTestSet(smallAnimalCfg,smallAnimalTest,'SmallAnimalTest')
    end
    if cliffRacerCfg.enabled == true and not cliffRacerTest.done then
        cliffRacerTest.player=player
        spawnCreatureTestSet(cliffRacerCfg,cliffRacerTest,'CliffRacerTest')
    end
    local toolCount = math.max(0, math.floor(tonumber(cfg.toolTestGrantCount) or 0))
    if toolCount > 0 then
        local inventory = types.Actor.inventory(player)
        for _, recordId in ipairs(cfg.originalSecurityToolIds) do
            world.createObject(recordId, toolCount):moveInto(inventory)
        end
        for _, hammer in ipairs(balance.perks.smithing.tools.hammers) do
            world.createObject(hammer.recordId, toolCount):moveInto(inventory)
        end
    end
    for _, entry in ipairs(cfg.additionalTestItems or {}) do
        world.createObject(entry.id, entry.count):moveInto(types.Actor.inventory(player))
    end
    local sanguine = balance.enchantingMvp.sanguineArtifacts
    local sanguineCount = math.max(0, math.floor(tonumber(sanguine.testGrantCount) or 0))
    if sanguineCount > 0 then
        local inventory = types.Actor.inventory(player)
        for _, profile in ipairs(sanguine.profiles) do
            world.createObject(profile.recordId, sanguineCount):moveInto(inventory)
        end
    end
    local gloves = balance.enchantingMvp.glovePassives
    local gloveCount = math.max(0, math.floor(tonumber(gloves.testGrantCount) or 0))
    if gloveCount > 0 then
        local inventory = types.Actor.inventory(player)
        for _, profile in ipairs(gloves.profiles) do
            world.createObject(profile.recordId, gloveCount):moveInto(inventory)
        end
    end
    local thrownCount = math.max(0, math.floor(tonumber((balance.offhandThrowTest or {}).testGrantCount) or 0))
    if thrownCount > 0 then
        local inventory = types.Actor.inventory(player)
        for _, id in ipairs(THROWN_TEST_ITEMS) do
            world.createObject(id, thrownCount):moveInto(inventory)
        end
    end
    local charge = cfg.chargeTest or {}
    if charge.enabled then
        local inventory = types.Actor.inventory(player)
        for _, id in ipairs(charge.items or {}) do
            if inventory:countOf(id) < 1 then
                local object = world.createObject(id, 1)
                object:moveInto(inventory)
            end
        end
    end
    weaponPoisonTest.setup(player)
    npcMagicTest.setup(player)
    channelScrollTest.setup(player)
    potionCatalogTest.setup(player)
    spawnWardEnemy(player)
    spawnIcewindTargets(player)
    spawnPoisonTarget(player)
    player:sendEvent('RequiemAlterationMageArmorTestSetup', {})
    local points = math.max(0, math.floor(tonumber(cfg.grantPerkPoints) or 0))
    if points > 0 then
        player:sendEvent('RequiemEnsurePerkPoints', { target = points, source = 'Requiem cumulative test starter' })
    end
end

local fittingClothes = {
    'req_hlaalu_town_skirt', 'req_hlaalu_work_shoes', 'req_hlaalu_dress_shoes',
    'req_tel_t1_shoes', 'req_tel_t2_work_shoes', 'req_tel_t3_dress_shoes',
    'req_tel_n1_daily_shoes', 'req_tel_n2_reception', 'req_tel_n3_ceremony',
    'req_tel_n3_gown', 'req_tel_court_slippers',
    'req_redoran_everyday_boots', 'req_redoran_artisan_boots', 'req_redoran_dress_shoes',
    'req_redoran_n1_noble_shoes', 'req_redoran_n2_reception', 'req_redoran_n3_ceremony',
    'req_redoran_n3_gown',
    'req_hlaalu_gala_shoes', 'req_redoran_gala_shoes', 'req_tel_gala_shoes',
    'req_hlaalu_sandals', 'req_hlaalu_daily_shoes', 'req_hlaalu_reception_shoes', 'req_hlaalu_ceremony_shoes',
    'req_ahem_robert_wrap', 'req_ahem_robert_linen',
    'req_erab_work_shirt', 'req_erab_work_pants',
    'req_zainab_camp_skirt', 'req_zainab_linen_shirt', 'req_zainab_wrap_tunic',
    'req_ursh_wrap_tunic', 'req_ursh_wrap_skirt',
    'req_mab_wrap_tunic',
    'req_ash_wise_robe', 'req_mab_seer_robe',
    'req_graz_road_trousers', 'req_graz_road_tunic', 'req_graz_road_shoes',
    'req_ash_road_coat', 'req_ash_road_trousers', 'req_ash_road_boots', 'req_ash_road_headwrap',
    'req_coast_road_tunic', 'req_coast_road_trousers', 'req_coast_road_boots',
}

local function grantFittingClothes(data)
    local actor = type(data) == 'table' and data.actor
    if actor ~= world.players[1] or not valid(actor) or not Player.isCharGenFinished(actor) then return end
    for _, id in ipairs(fittingClothes) do
        if not (types.Clothing.records[id] or types.Armor.records[id]) then
            actor:sendEvent('RequiemClothingTestResult', {missing=id})
            return
        end
    end
    local inventory = types.Actor.inventory(actor)
    for _, id in ipairs(fittingClothes) do
        world.createObject(id, 1):moveInto(inventory)
    end
    local count = #fittingClothes
    -- Authored jewelry has its own record IDs. Replacers keep their original IDs.
    for _, record in pairs(types.Clothing.records) do
        if (record.type == types.Clothing.TYPE.Ring and record.id:match('^rq_ring_'))
            or (record.type == types.Clothing.TYPE.Amulet and record.id:match('^rq_amulet_')) then
            world.createObject(record.id, 1):moveInto(inventory)
            count = count + 1
        end
    end
    actor:sendEvent('RequiemClothingTestResult', {count=count})
end

return {
    engineHandlers = {
        onSave = function()return {enemyActor=enemyActor,enemyPending=enemyPending,
            wardCleanupActors=wardCleanupActors,
            icewindActors=icewindActors,icewindPending=icewindPending,
            poisonTarget=poisonTarget,weaponPoisonTest=weaponPoisonTest.save(),
            channelScrollTest=channelScrollTest.save(),potionCatalogTest=potionCatalogTest.save(),
            npcMagicTest=npcMagicTest.save(),nixHoundTest=nixHoundTest,smallAnimalTest=smallAnimalTest,
            cliffRacerTest=cliffRacerTest}end,
        onLoad = function(data)
            pending = nil
            cleanupFailures = {}
            enemyActor=data and data.enemyActor
            enemyPending=data and data.enemyPending
            wardCleanupActors=data and data.wardCleanupActors or {}
            icewindActors=data and data.icewindActors or {}
            icewindPending=data and data.icewindPending or {}
            poisonTarget=data and data.poisonTarget
            nixHoundTest=data and data.nixHoundTest or {done=false}
            smallAnimalTest=data and data.smallAnimalTest or {done=false}
            cliffRacerTest=data and data.cliffRacerTest or {done=false}
            weaponPoisonTest.load(data and data.weaponPoisonTest)
            channelScrollTest.load(data and data.channelScrollTest)
            potionCatalogTest.load(data and data.potionCatalogTest)
            npcMagicTest.load(data and data.npcMagicTest)
        end,
        onNewGame = function()
            pending = nil
            nixHoundTest = {done=false}
            smallAnimalTest = {done=false}
            cliffRacerTest = {done=false}
            weaponPoisonTest.newGame()
            channelScrollTest.newGame()
            potionCatalogTest.newGame()
            npcMagicTest.newGame()
        end,
        onUpdate = onUpdate,
    },
    eventHandlers={RequiemClothingTestGrant=grantFittingClothes,
        RequiemDeveloperTestGrant=function(data)
        local actor=type(data)=='table' and data.actor
        if actor and actor==world.players[1] and valid(actor) then onPlayerAdded(actor)end
    end,
        RequiemWeaponPoisonTestActorReady=weaponPoisonTest.ready,
        RequiemNpcMagicTestActorReady=npcMagicTest.ready},
}
