---@omw-context global
-- Single saved authority for permanent, per-reference mining state.
local core=require('openmw.core')
local world=require('openmw.world')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').mining
local rules=require('scripts.Requiem.mining_rules')
local materials=require('scripts.Requiem.crafting_records').materials
local states,testVein={},nil
local rewardNotices={}
local readyRewards={}
local testEbonyVein,pickaxeGranted=nil,false
local registered,sequences={},{}
local restoring=false
local function enabled() return rules.available(core,cfg) end
local function valid(object) return object and object:isValid() end
local function player(actor) return valid(actor) and types.Player.objectIsInstance(actor) end
local function supported(object)
    return valid(object) and not object.parentContainer
        and types.Container.objectIsInstance(object) and rules.material(object.recordId)
end
local function notice(actor,key,values)
    if player(actor) then actor:sendEvent('RequiemMiningNotice',{key=key,values=values}) end
end
local function normalize(object,state)
    -- The inaccessible one-item marker keeps native HerbalismSwitch unharvested
    -- and Detect Ore visible until exhaustion. It is never the player's reward.
    local inventory=types.Container.inventory(object)
    inventory:resolve()
    local id=materials[rules.material(object.recordId)]
    local contents=inventory:getAll()
    if not state.exhausted and #contents==1 and contents[1].recordId==id and contents[1].count==1 then return end
    for _,item in ipairs(contents) do item:remove() end
    if not state.exhausted then world.createObject(id,1):moveInto(object) end
end
local claim
local function activate(object,actor)
    if not enabled() or not supported(object) then return end
    local state=claim(object)
    notice(actor,state.exhausted and 'MiningExhausted' or 'MiningUsePickaxe')
    return false -- Prevent container menu, native harvest and any type handlers.
end
claim=function(object)
    local state=states[object.id]
    if not state then state={object=object,hits=0,exhausted=false};states[object.id]=state end
    normalize(object,state)
    if not registered[object.id] then
        registered[object.id]=true
        I.Activation.addHandlerForObject(object,activate)
    end
    return state
end
-- The type handler also guards an activation before the first ObjectActive call.
I.Activation.addHandlerForType(types.Container,activate)
local function onObjectActive(object)
    if enabled() and supported(object) then claim(object) end
end
local function prepareReward(actor,target,id,count)
    local item=world.createObject(id,count)
    -- Native item pickup owns theft/permission checks. Never silently manufacture
    -- unowned ore into the player's inventory from an owned mine.
    local ok,err=pcall(function()
        item.owner.recordId=target.owner.recordId
        item.owner.factionId=target.owner.factionId
        item.owner.factionRank=target.owner.factionRank
        item:teleport(actor.cell,actor.position)
    end)
    if not ok then item:remove();error(err) end
    -- The native object snapshot may still show count0 until queued teleport
    -- finishes. Keep the transaction's intended count and record name here.
    return {item=item,count=count,recordId=id,name=types.Ingredient.records[id].name}
end
local function onHit(data)
    if not enabled() or core.isWorldPaused() or not player(data.actor)
        or not supported(data.target) or not valid(data.weapon)
        or not types.Weapon.objectIsInstance(data.weapon) or not rules.pickaxe(data.weapon.recordId)
        or types.Actor.getEquipment(data.actor,types.Actor.EQUIPMENT_SLOT.CarriedRight)~=data.weapon
        or types.Actor.getStance(data.actor)~=types.Actor.STANCE.Weapon or types.Actor.isDead(data.actor)
        or data.target.cell~=data.actor.cell or not data.position
        or (data.position-data.actor:getBoundingBox().center):length()>cfg.hitReach
        or type(data.sequence)~='number' or data.sequence<1
        or data.sequence<=(sequences[data.actor.id] or 0) then return end
    sequences[data.actor.id]=data.sequence
    local state=claim(data.target)
    if state.exhausted then notice(data.actor,'MiningExhausted');return end
    local hits,count,exhausted=rules.advance(state.hits,cfg)
    local rewards={}
    local material=rules.material(data.target.recordId)
    -- Create the complete transaction before committing progress. On failure,
    -- remove only this transaction's items; the vein state remains unchanged.
    local ok,err=pcall(function()
        if count>0 then
            local payoutId=materials[material]
            if material=='diamond' then
                payoutId=rules.gemQuality(payoutId,cfg.flawlessDiamondId,cfg,math.random)
            end
            rewards[#rewards+1]=prepareReward(data.actor,data.target,payoutId,count)
            local id,amount=rules.bonus(material,cfg,math.random)
            -- OAAB inputs are optional, just as in forge grinding. A missing
            -- selected stone means no bonus; do not reroll or block raw ore.
            if id and types.Ingredient.records[id] then
                rewards[#rewards+1]=prepareReward(data.actor,data.target,id,amount)
            end
        end
        normalize(data.target,{exhausted=exhausted})
    end)
    if not ok then
        for _,reward in ipairs(rewards) do if valid(reward.item) then reward.item:remove() end end
        print('[Requiem:Mining] reward preparation failed: '..tostring(err));return
    end
    state.hits,state.exhausted=hits,exhausted
    -- Once queued, native pickup is not replayed on load. If another mod rejects
    -- it, the correctly owned item remains at the player for ordinary pickup.
    for _,reward in ipairs(rewards) do
        reward.actor=data.actor
        reward.awaitingPickup=true
        rewardNotices[reward.item.id]=reward
        -- The item observer requests pickup once it has initialized. Immediate
        -- activation here could finish before that observer exists.
    end
    if exhausted then notice(data.actor,'MiningExhausted') end
end
local function onRewardReady(data)
    local reward=data and rewardNotices[data.itemId]
    if not reward or not reward.awaitingPickup or not valid(reward.item) or not player(reward.actor) then return end
    -- Native activation is ignored while paused. Keep the unrequested reward
    -- until play resumes instead of leaving it on the ground after a menu opens.
    if core.isWorldPaused() then readyRewards[data.itemId]=true;return end
    readyRewards[data.itemId]=nil
    reward.awaitingPickup=false -- persist before requesting native pickup; no retry on load
    reward.item:activateBy(reward.actor)
end
local function onPickup(data)
    local reward=data and rewardNotices[data.itemId]
    if not reward or data.actor~=reward.actor or not player(data.actor) then return end
    local item=reward.item
    if not valid(item) or (item.count>0 and item.parentContainer~=data.actor) then return end
    -- The item-local activation snapshot precedes native pickup; this global
    -- confirmation runs afterwards. A canceled pickup must not claim receipt.
    local amount=types.Actor.inventory(data.actor):countOf(reward.recordId)
    if type(data.beforeCount)~='number' or amount<data.beforeCount+reward.count then return end
    rewardNotices[data.itemId]=nil -- commit once before queuing the player message
    notice(data.actor,'MiningReceived',{name=reward.name,count=reward.count})
end
local function spawnTest(data)
    if not enabled() or core.isWorldPaused() or not player(data.actor) or not data.position then return end
    -- The requested ebony fixture is additional to an already saved coal test.
    -- Grant once; never replace the player's equipment or replenish consumed tools.
    if not pickaxeGranted then
        world.createObject(cfg.testVein.pickaxeId,cfg.testVein.pickaxeCount):moveInto(data.actor)
        pickaxeGranted=true
    end
    if testEbonyVein then
        if data.manual then notice(data.actor,'MiningTestExists') end
        return
    end
    if (data.position-data.actor.position):length()>cfg.testVein.groundProbeDepth then return end
    local object=world.createObject(cfg.testVein.recordId)
    object:setScale(cfg.testVein.scale)
    object:teleport(data.actor.cell,data.position)
    testEbonyVein=object
    claim(object)
    notice(data.actor,'MiningTestCreated')
end
return {
    engineHandlers={onObjectActive=onObjectActive,
        onSave=function() return {states=states,testVein=testVein,testEbonyVein=testEbonyVein,pickaxeGranted=pickaxeGranted,
            rewardNotices=rewardNotices} end,
        onLoad=function(data)
            states=data and data.states or {};testVein=data and data.testVein or nil
            testEbonyVein=data and data.testEbonyVein or nil
            pickaxeGranted=data and data.pickaxeGranted==true or false
            rewardNotices=data and data.rewardNotices or {}
            readyRewards={}
            registered={};sequences={}
            restoring=true
        end,
        onUpdate=function()
            if core.isWorldPaused() then return end
            for id in pairs(readyRewards) do
                readyRewards[id]=nil
                onRewardReady({itemId=id})
            end
            if not restoring or not enabled() or core.isWorldPaused() then return end
            restoring=false
            -- Reconcile saved references after loading, when mutations are safe.
            for _,state in pairs(states) do
                if supported(state.object) then claim(state.object) end
            end
        end},
    eventHandlers={RequiemMiningHit=onHit,RequiemMiningTestVein=spawnTest,
        RequiemMiningPickup=onPickup,RequiemMiningRewardReady=onRewardReady},
}
