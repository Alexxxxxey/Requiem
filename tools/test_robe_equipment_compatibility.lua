-- Exercise the real shared equipment owner against deferred setEquipment.
-- Native engine application is asynchronous: issuing a request must not make
-- the controller assume a stale equipment snapshot already contains its result.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = assert(balance.combat.equipmentCompatibility)
assert(cfg.robeReplacesArmor == true, 'robe replacement must be enabled centrally')
assert(cfg.shieldReplacesTwoHandedWeapon == true, 'shield/weapon replacement must be enabled centrally')
local expectedArmorSlots = {Cuirass=true, LeftPauldron=true, RightPauldron=true, Greaves=true}
local configuredArmorSlots = {}
for _, name in ipairs(assert(cfg.robeArmorSlots)) do
    assert(expectedArmorSlots[name] and not configuredArmorSlots[name], 'unexpected/duplicate replaced slot: '..tostring(name))
    configuredArmorSlots[name] = true
end
for name in pairs(expectedArmorSlots) do assert(configuredArmorSlots[name], 'missing replaced slot: '..name) end
do
    local f=assert(io.open('Requiem.omwscripts','r'))
    local registrations=0
    for line in f:lines() do
        local flags=line:match('^([^:]+):%s*scripts/Requiem/equipment_compatibility%.lua%s*$')
        if flags then
            registrations=registrations+1
            assert(flags:match('%f[%a]PLAYER%f[%A]') and flags:match('%f[%a]NPC%f[%A]'),
                'shared robe owner must be registered for both player and NPC')
            assert(not flags:match('CREATURE'), 'robe compatibility needlessly enrolled creatures')
        end
    end
    f:close()
    assert(registrations==1, 'equipment reconciliation must have one shared registration')
end

local SLOT = {}
for _, name in ipairs({'CarriedRight','CarriedLeft','Ammunition','Helmet','Cuirass','Greaves','Boots',
    'LeftPauldron','RightPauldron','LeftGauntlet','RightGauntlet','Shirt','Pants','Robe','Skirt',
    'Amulet','Belt','LeftRing','RightRing'}) do SLOT[name] = name end
local function copy(value)
    local result = {}
    for key, item in pairs(value or {}) do result[key] = item end
    return result
end
local function same(a, b)
    for slot, item in pairs(a) do if b[slot] ~= item then return false end end
    for slot, item in pairs(b) do if a[slot] ~= item then return false end end
    return true
end
local function item(id, kind, recordId)
    return {id=id, kind=kind or 'armor', recordId=recordId or id,
        isValid=function()return true end}
end
local function robe(id, recordId) return item(id or 'robe', 'clothing', recordId) end
local function fullArmor()
    local result = {}
    for name in pairs(expectedArmorSlots) do result[name] = item(name) end
    return result
end
local function accessories()
    local result = {}
    for _, name in ipairs({'Ammunition','Helmet','Boots','LeftGauntlet','RightGauntlet',
        'Shirt','Pants','Amulet','Belt','LeftRing','RightRing'}) do
        result[name] = item(name, 'clothing')
    end
    result.CarriedRight = item('sword','weapon')
    result.CarriedLeft = item('shield','armor')
    return result
end
local function merge(a, b)
    local result = copy(a)
    for slot, value in pairs(b) do result[slot] = value end
    return result
end
local expectedRobeSlots = merge(expectedArmorSlots, {Shirt=true, Pants=true, Skirt=true})
local function harness(player)
    local h = {equipment={}, queued={}, requests={}, uses={}, messages={}, curseReads=0, hits=0, healthReads=0,
        failSet=false, failGet=false, paused=false, health={current=1000}}
    h.actor = {id=player == false and 'npc' or 'player', kind=player == false and 'npc' or 'player'}
    h.actor.object = h.actor
    local weapon = {TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,AxeOneHand=2,BluntOneHand=3,
        LongBladeTwoHand=4,BluntTwoClose=5,BluntTwoWide=6,SpearTwoWide=7,AxeTwoHand=8,
        MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11}}
    weapon.objectIsInstance=function(value)return value and value.kind=='weapon' end
    weapon.record=function(value)return {type=value.weaponType or 1}end
    local armor = {TYPE={Shield=0},objectIsInstance=function(value)return value and value.kind=='armor'end,
        record=function(value)return {type=value.armorType or 0}end}
    local clothing = {TYPE={Robe=4},objectIsInstance=function(value)return value and value.kind=='clothing'end,
        record=function(value)return {type=value.clothingType or 4}end}
    local actor = {EQUIPMENT_SLOT=SLOT,
        getEquipment=function()
            if h.failGet then error('simulated unavailable equipment') end
            return copy(h.equipment)
        end,
        setEquipment=function(_, equipment)
            assert(type(equipment)=='table', 'controller attempted an invalid equipment write')
            h.requests[#h.requests+1]=copy(equipment)
            if h.failSet then h.failSet=false;error('simulated deferred equipment request failure') end
            h.queued[#h.queued+1]=copy(equipment)
        end,
        stats={dynamic={health=function()
            h.healthReads=h.healthReads+1
            return h.health
        end}}}
    package.loaded['openmw.types']={Actor=actor,Armor=armor,Weapon=weapon,Clothing=clothing,
        Player={objectIsInstance=function(value)return value and value.kind=='player'end},
        NPC={objectIsInstance=function(value)return value and value.kind=='npc'end}}
    package.loaded['openmw.self']=h.actor
    -- NPC scripts cannot load the UI package.
    package.loaded['openmw.ui']=player~=false and {showMessage=function(message)h.messages[#h.messages+1]=message end} or nil
    package.loaded['openmw.core']={isWorldPaused=function()return h.paused end,
        sendGlobalEvent=function(name,data)
            assert(name=='UseItem' and data.actor==h.actor and data.force==nil)
            h.uses[#h.uses+1]=data.object
        end,
        l10n=function()return function(key)return key end end}
    package.loaded['openmw.interfaces']={Combat={onHit=function()error('unexpected direct Combat hit')end}}
    package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
    package.loaded['scripts.Requiem.daedra_equipment_rules']={isCursed=function(value)
        h.curseReads=h.curseReads+1
        return value.recordId=='cursed'
    end}
    package.loaded['scripts.Requiem.elemental_hit_delivery']={apply=function(_,_,damage)
        h.hits=h.hits+1
        h.health.current=h.health.current-damage
    end}
    h.owner=dofile('scripts/Requiem/equipment_compatibility.lua')
    h.update=function(dt)h.owner.engineHandlers.onUpdate(dt or 0.01)end
    h.flush=function()
        for _, equipment in ipairs(h.queued) do
            if equipment.nativeUse then
                local value=equipment.nativeUse
                h.equipment[value.equipmentSlot]=value
            else h.equipment=copy(equipment) end
        end
        h.queued={}
    end
    h.dispatchUses=function(handled)
        -- Public ItemUsage can accept a native equip or handle/reject it.
        for _,value in ipairs(h.uses) do
            if not handled then h.queued[#h.queued+1]={nativeUse=value} end
        end
        h.uses={}
    end
    h.settle=function()
        for _=1,8 do h.flush();h.update(0.02) end
        h.flush()
        assert(#h.queued==0)
    end
    return h
end
local function assertUnchanged(before, after, exceptions)
    for slot, value in pairs(before) do
        if not (exceptions or {})[slot] then
            assert(after[slot]==value, 'unrelated equipment changed: '..slot)
        end
    end
end
local function assertNoBodyArmor(equipment)
    for slot in pairs(expectedArmorSlots) do assert(equipment[slot]==nil, 'robe retained '..slot) end
end

-- A new item registered as Dress must gain the whole-outfit rule immediately.
local clothingCategories = require('scripts.Requiem.clothing_categories')
clothingCategories.test_future_dress = 'Dress'
for _,player in ipairs({true,false}) do
    local h = harness(player)
    h.equipment = accessories()
    local pants, shirt = h.equipment.Pants, h.equipment.Shirt
    local skirt = item('common_skirt_01', 'clothing')
    h.update()
    h.equipment.Skirt = skirt
    h.update(); h.settle()
    assert(h.equipment.Skirt == skirt and not h.equipment.Pants and h.equipment.Shirt == shirt)
    h.equipment.Pants = pants
    h.update()
    local saved = h.owner.engineHandlers.onSave()
    h.owner.engineHandlers.onLoad(saved)
    h.queued = {}; h.update(); h.settle()
    assert(h.equipment.Pants == pants and not h.equipment.Skirt and h.equipment.Shirt == shirt)
    for _,id in ipairs({'req_ahem_robert_wrap','req_ahem_robert_linen','test_future_dress'}) do
        for _,slot in ipairs({'Shirt','Pants','Robe'}) do
            local h=harness(player)
            h.equipment=merge(fullArmor(),accessories())
            h.update()
            local before=copy(h.equipment)
            local dress=item('fitting','clothing',id)
            h.equipment.Skirt=dress
            h.update();h.settle()
            assert(h.equipment.Skirt==dress and not h.equipment.Pants and not h.equipment.Shirt)
            assertUnchanged(before,h.equipment,{Pants=true,Shirt=true,Skirt=true})
            local chosen=item('new '..slot,'clothing')
            h.equipment[slot]=chosen
            h.update()
            -- The engine can save before a queued equip correction becomes visible.
            local saved=h.owner.engineHandlers.onSave()
            h.owner.engineHandlers.onLoad(saved)
            h.queued={};h.update();h.settle()
            assert(h.equipment[slot]==chosen and not h.equipment.Skirt, 'dress conflict lost on load')
            assert(h.equipment.Belt==before.Belt and h.equipment.LeftRing==before.LeftRing)
        end
    end
end

clothingCategories.test_future_dress = nil

-- Equip a robe over each valid outfit, then pick each conflicting garment
-- while wearing it. A native save can fall between the choice and application.
for _, player in ipairs({true, false}) do
    for _, bottom in ipairs({'Pants', 'Skirt'}) do
        local h = harness(player)
        h.equipment = merge(fullArmor(), accessories())
        h.equipment.Pants = nil
        h.equipment[bottom] = item('bottom', 'clothing')
        local before = copy(h.equipment)
        h.update()
        local wearing = robe('ritual robe', 'req_ash_wise_robe')
        h.equipment.Robe = wearing
        h.update()
        assert(#h.requests == 1)
        h.settle()
        assert(h.equipment.Robe == wearing)
        assert(#h.messages == 0, 'equipping a robe displayed a slot message')
        for slot in pairs(expectedRobeSlots) do assert(h.equipment[slot] == nil, slot) end
        assertUnchanged(before, h.equipment, expectedRobeSlots)
        h.equipment.Robe = nil
        h.update(); h.settle()
        assert(h.equipment.Shirt == nil and h.equipment[bottom] == nil)
    end
    for _, slot in ipairs({'Shirt', 'Pants', 'Skirt', 'Dress'}) do
        local h = harness(player)
        h.equipment.Robe = robe('seer', 'req_mab_seer_robe')
        h.update()
        local chosen = item('new garment', 'clothing', slot == 'Dress' and 'req_ahem_robert_wrap' or slot)
        local nativeSlot = slot == 'Dress' and 'Skirt' or slot
        h.equipment[nativeSlot] = chosen
        h.update()
        local saved = h.owner.engineHandlers.onSave()
        h.queued = {}; h.owner.engineHandlers.onLoad(saved)
        h.update(); h.settle()
        assert(h.equipment[nativeSlot] == chosen and h.equipment.Robe == nil, slot)
        assert(#h.messages == 0, 'replacing a robe displayed a slot message')
    end
end

-- Pants selected while the robe's removal of a skirt is still queued win
-- against both. A compatible shirt from the earlier outfit survives.
do
    local h = harness()
    local shirt = item('camp shirt', 'clothing')
    h.equipment = {Shirt=shirt, Skirt=item('camp skirt', 'clothing')}
    h.update()
    h.equipment.Robe = robe()
    h.update()
    local pants = item('work pants', 'clothing')
    h.equipment.Pants = pants
    h.update(); h.settle()
    assert(same(h.equipment, {Pants=pants, Shirt=shirt}))
end

-- The existing paused-update path used by chargen removes the exact footwear
-- instance while composing ordinary robe compatibility in the same native map.
do
    local h=harness();h.paused=true
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe('preview robe')
    local boots,weapon,helmet=h.equipment.Boots,h.equipment.CarriedRight,h.equipment.Helmet
    assert(h.owner.interface.requestUnequip(boots))
    h.update(0);assert(h.equipment.Boots==boots and #h.queued==1,'native boot removal must remain deferred')
    assert(h.requests[1].Boots==nil and h.requests[1].Cuirass==nil,'paused removal did not compose with robe rules')
    h.flush();h.update(0)
    assert(h.equipment.Boots==nil and h.equipment.CarriedRight==weapon and h.equipment.Helmet==helmet)
    assert(boots:isValid(),'removing footwear destroyed its inventory instance')
end

-- Every source CLOT robe, including a plain or future generated enchanted
-- instance, uses the same slot rule; equipment outside the conflicting slots survives.
for _, recordId in ipairs({'common_robe_01','flameguard robe','generated:player-enchanted-robe'}) do
    local h=harness()
    h.equipment=merge(fullArmor(), accessories())
    local preserved=copy(h.equipment)
    local wearing=robe('wearing:'..recordId,recordId)
    h.equipment.Robe=wearing
    h.update()
    assert(#h.requests==1 and #h.queued==1, 'initial conflict did not issue one request')
    assert(h.equipment.Cuirass~=nil, 'mock must remain deferred until flush')
    h.update();h.update()
    assert(#h.requests==1, 'unchanged pending equipment repeated the deferred request')
    h.settle()
    assert(h.equipment.Robe==wearing)
    assertNoBodyArmor(h.equipment)
    assertUnchanged(preserved,h.equipment,expectedRobeSlots)
    local count=#h.requests
    for _=1,10 do h.update() end
    assert(#h.requests==count, 'compatible equipment caused a no-op write')
end

-- After a robe is established, choosing any one of the four armor slots wins.
-- The requested armor and all unrelated slots survive; the robe alone is removed.
for slot in pairs(expectedArmorSlots) do
    local h=harness()
    h.equipment=accessories();h.equipment.Robe=robe()
    h.update()
    local newArmor=item('new '..slot)
    h.equipment[slot]=newArmor
    local before=copy(h.equipment)
    h.update();h.settle()
    assert(h.equipment.Robe==nil and h.equipment[slot]==newArmor, 'new armor did not replace the robe: '..slot)
    assertUnchanged(before,h.equipment,{Robe=true})
end

-- Conversely equipping a robe after armor removes all four armor slots and conflicting clothes.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.update()
    h.equipment.Robe=robe('new robe')
    local before=copy(h.equipment)
    h.update();h.settle()
    assertNoBodyArmor(h.equipment)
    assert(h.equipment.Robe==before.Robe)
    assertUnchanged(before,h.equipment,expectedRobeSlots)
end

-- Item-instance identity matters: two copies sharing one record are distinct
-- manual selections. A simultaneous unknown tie consistently prefers the robe.
do
    local h=harness()
    h.equipment=accessories();h.equipment.Robe=robe('first robe','shared robe');h.update()
    h.equipment.Robe=robe('second robe','shared robe')
    h.equipment.Cuirass=item('new cuirass','armor','shared cuirass')
    h.update();h.settle()
    assert(h.equipment.Robe.id=='second robe' and h.equipment.Cuirass==nil, 'simultaneous new equipment must prefer robe')
    h.equipment.Cuirass=item('cuirass instance two','armor','shared cuirass')
    h.update();h.settle()
    assert(h.equipment.Robe==nil and h.equipment.Cuirass.id=='cuirass instance two', 'new instance of same record did not win')
end

-- A manual choice observed before an earlier deferred result is applied must
-- supersede that earlier request, and eventual reconciliation must converge.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.update()
    h.equipment.Robe=robe('pending robe');h.update()
    local newer=item('newer cuirass')
    h.equipment.Cuirass=newer
    h.update()
    h.settle()
    assert(h.equipment.Robe==nil and h.equipment.Cuirass==newer, 'new armor choice was lost behind a pending robe request')
    assert(h.equipment.CarriedRight and h.equipment.CarriedLeft and h.equipment.Pants and h.equipment.Shirt,
        'pending reconciliation wiped unrelated equipment')
    local count=#h.requests
    h.update();h.flush();h.update()
    assert(#h.requests==count, 'pending manual change failed to reach a stable state')
end

-- Removing the triggering item while its request is still queued is also a
-- newer choice. It must not be silently undone by the old full-map request.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.update()
    h.equipment.Robe=robe('cancelled pending robe');h.update()
    h.equipment.Robe=nil
    local before=copy(h.equipment)
    h.update();h.settle()
    assert(same(before,h.equipment), 'queued request restored a manually removed robe')
end

-- A current save load resets observation/pending state: initial conflicts use
-- the documented robe preference and never reapply a stale pre-load snapshot.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.update()
    h.equipment.Robe=robe('old pending');h.update()
    h.queued={}
    local saved=h.owner.engineHandlers.onSave()
    h.owner.engineHandlers.onLoad(saved)
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe('loaded robe')
    h.update();h.settle()
    assert(h.equipment.Robe.id=='loaded robe')
    assertNoBodyArmor(h.equipment)
    assert(h.equipment.CarriedRight.id=='sword', 'load applied stale equipment')
end

-- If a save is taken before a last-selected armor item is applied, preserve
-- that current-format intent while deriving fresh object instances on load.
do
    local h=harness()
    h.equipment=accessories();h.equipment.Robe=robe('saved robe');h.update()
    h.equipment.Greaves=item('chosen greaves');h.update()
    local saved=h.owner.engineHandlers.onSave()
    assert(saved.robeWinner=='layers', 'current save lost pending armor preference')
    h.queued={}
    h.owner.engineHandlers.onLoad(saved)
    h.equipment=accessories();h.equipment.Robe=robe('loaded robe')
    local chosen=item('loaded chosen greaves')
    h.equipment.Greaves=chosen
    h.update();h.settle()
    assert(h.equipment.Robe==nil and h.equipment.Greaves==chosen, 'load replaced the saved last-selected armor preference')
end

-- Failed reads must not turn into an empty equipment write. Failed writes stay
-- retryable, and a later successful reconciliation removes only the conflict.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe()
    h.failGet=true;h.update()
    assert(#h.requests==0, 'failed equipment read wiped the equipment')
    h.failGet=false;h.failSet=true;h.update()
    assert(#h.requests==1 and #h.queued==0)
    for _=1,10 do h.update(0.1) end
    assert(#h.queued>=1, 'setEquipment failure permanently suppressed retry')
    h.settle();assertNoBodyArmor(h.equipment)
    assert(h.equipment.Robe and h.equipment.CarriedRight and h.equipment.Belt)
end

-- Missing native application is retried after the centralized timeout, while
-- the normal pending interval does not issue one write on every frame.
do
    local h=harness()
    h.equipment=fullArmor();h.equipment.Robe=robe();h.update()
    h.queued={}
    local before=#h.requests
    h.update(0.01)
    assert(#h.requests==before, 'pending request was repeated immediately')
    for _=1,60 do h.update(0.1) end
    assert(#h.requests>before, 'unapplied deferred request never became retryable')
    h.settle();assertNoBodyArmor(h.equipment)
end

-- OpenMW 0.51 calls local onUpdate with dt=0 in a paused inventory and still
-- applies queued actions. Equipment reconciliation must not wait for game time.
do
    local h=harness()
    h.paused=true
    h.equipment=merge(fullArmor(),accessories())
    h.equipment.CarriedRight.recordId='cursed'
    h.update(0)
    h.equipment.Robe=robe('paused inventory robe')
    h.update(0);h.flush();h.update(0)
    assertNoBodyArmor(h.equipment)
    assert(h.equipment.Robe~=nil and h.hits==0 and h.health.current==1000)
    h.equipment.Cuirass=item('paused inventory cuirass')
    h.update(0);h.flush();h.update(0)
    assert(h.equipment.Robe==nil and h.equipment.Cuirass~=nil and #h.queued==0)
end

-- Both equipment policies run for NPCs, without player-only UI or Daedric curse.
do
    local h=harness(false)
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe('npc robe')
    h.equipment.CarriedRight.weaponType=4
    h.equipment.CarriedRight.recordId='cursed'
    h.equipment.CarriedLeft.recordId='cursed'
    local before=copy(h.equipment)
    h.update(1);h.settle()
    assertNoBodyArmor(h.equipment)
    local removed=copy(expectedRobeSlots);removed.CarriedRight=true
    assertUnchanged(before,h.equipment,removed)
    assert(h.equipment.CarriedRight==nil and h.equipment.CarriedLeft==before.CarriedLeft)
    assert(h.curseReads==0 and h.healthReads==0 and h.hits==0, 'NPC entered the player-only curse owner')
    assert(#h.messages==0, 'NPC generated player UI feedback')
end

-- Shield and robe conflicts compose into one silent deferred equipment write.
do
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.equipment.CarriedLeft=nil
    h.equipment.CarriedRight.weaponType=4;h.update()
    h.equipment.CarriedLeft=item('attempted shield','armor')
    h.equipment.Robe=robe('player robe');h.update();h.update();h.update()
    assert(#h.requests==1, 'shield and robe conflict emitted separate/repeated writes')
    h.settle();assertNoBodyArmor(h.equipment)
    assert(h.equipment.CarriedLeft and h.equipment.CarriedRight==nil and h.equipment.Robe~=nil)
    assert(#h.messages==0)
end

-- Disabling only the robe rule leaves its conflicts untouched and does not
-- disable the independent shield policy. Restore shared config after testing.
do
    local prior=cfg.robeReplacesArmor
    cfg.robeReplacesArmor=false
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe()
    local before=copy(h.equipment)
    h.update();h.settle()
    assert(same(before,h.equipment), 'disabled robe policy changed equipment')
    local chosen=item('chosen two-handed','weapon');chosen.weaponType=4
    h.equipment.CarriedRight=chosen;h.update();h.settle()
    assert(h.equipment.CarriedLeft==nil and h.equipment.Robe~=nil and h.equipment.Cuirass~=nil)
    cfg.robeReplacesArmor=prior
end

-- A shield may be used alone, with any one-handed melee/thrown weapon or with
-- a nonweapon tool. This is the same silent rule for player and NPC.
for _,player in ipairs({true,false}) do
    for _,rightType in ipairs({false,0,1,2,3,11,'tool'}) do
        local h=harness(player)
        h.equipment=accessories()
        if rightType==false then h.equipment.CarriedRight=nil
        elseif rightType=='tool' then h.equipment.CarriedRight=item('lockpick','tool')
        else h.equipment.CarriedRight.weaponType=rightType end
        local before=copy(h.equipment)
        h.update();h.settle()
        assert(same(before,h.equipment) and #h.requests==0, 'compatible shield equipment was removed')
        assert(#h.messages==0, 'compatible shield equipment produced a prohibition')
    end
end

-- Every native two-hand family, including ranged weapons, replaces a shield
-- in either direction. Item identities and unrelated equipment must survive.
for _,player in ipairs({true,false}) do
    for _,rightType in ipairs({4,5,6,7,8,9,10}) do
        local h=harness(player)
        h.equipment=accessories();h.equipment.CarriedRight=nil
        local shield=h.equipment.CarriedLeft
        h.update()
        local chosen=item('chosen two-handed '..rightType,'weapon','shared weapon')
        chosen.weaponType=rightType
        h.equipment.CarriedRight=chosen
        local before=copy(h.equipment)
        h.update();h.update()
        assert(#h.requests==1, 'two-handed replacement repeated a pending write')
        h.settle()
        assert(h.equipment.CarriedLeft==nil and h.equipment.CarriedRight==chosen,
            'new two-handed weapon did not replace shield: '..rightType)
        assertUnchanged(before,h.equipment,{CarriedLeft=true})
        -- Replacing a shield uses the same record-independent instance rule.
        local replacement=item('new shield','armor',shield.recordId)
        h.equipment.CarriedLeft=replacement
        before=copy(h.equipment)
        h.update();h.settle()
        assert(h.equipment.CarriedRight==nil and h.equipment.CarriedLeft==replacement,
            'new shield did not replace two-handed weapon: '..rightType)
        assertUnchanged(before,h.equipment,{CarriedRight=true})
        assert(chosen:isValid() and shield:isValid() and replacement:isValid(), 'displaced item was destroyed')
        assert(#h.messages==0, 'shield replacement produced a prohibition')
        h.equipment.CarriedLeft=nil;h.update();h.settle()
        assert(h.equipment.CarriedRight==nil, 'removing shield restored displaced weapon')
        h.equipment.CarriedRight=chosen;h.update();h.equipment.CarriedRight=nil;h.update();h.settle()
        assert(h.equipment.CarriedLeft==nil, 'removing weapon restored displaced shield')
    end
end

-- Initial/simultaneous ambiguity prefers shield. A new same-record instance
-- still counts as a new choice, including while a previous map is queued.
for _,player in ipairs({true,false}) do
    local h=harness(player)
    h.equipment=accessories();h.equipment.CarriedRight.weaponType=4
    h.update();h.settle()
    assert(h.equipment.CarriedRight==nil and h.equipment.CarriedLeft, 'initial conflict did not prefer shield')
    h.equipment.CarriedRight=item('first weapon','weapon','same weapon');h.equipment.CarriedRight.weaponType=4
    h.equipment.CarriedLeft=item('second shield','armor','same shield')
    h.update();h.settle()
    assert(h.equipment.CarriedRight==nil, 'simultaneous conflict did not prefer shield')
    local first=item('pending weapon','weapon','same weapon');first.weaponType=4
    h.equipment.CarriedRight=first;h.update()
    local newest=item('newest shield','armor','same shield')
    h.equipment.CarriedLeft=newest;h.update();h.settle()
    assert(h.equipment.CarriedLeft==newest and h.equipment.CarriedRight==nil,
        'new same-record shield was lost behind pending weapon replacement')
    local second=item('newest weapon','weapon','same weapon');second.weaponType=4
    h.equipment.CarriedRight=second;h.update();h.settle()
    assert(h.equipment.CarriedRight==second and h.equipment.CarriedLeft==nil,
        'new same-record weapon failed to replace shield')
    assert(#h.messages==0)
end

-- Cancellation must supersede a queued shield replacement, keeping the exact
-- current weapon rather than restoring the abandoned shield from a stale map.
for _,player in ipairs({true,false}) do
    local h=harness(player)
    h.equipment=accessories();h.equipment.CarriedLeft=nil;h.equipment.CarriedRight.weaponType=4
    h.update()
    h.equipment.CarriedLeft=item('cancelled shield','armor');h.update()
    h.equipment.CarriedLeft=nil
    local before=copy(h.equipment)
    h.update();h.settle()
    assert(same(before,h.equipment), 'pending replacement undid a manual shield cancellation')
end

-- Save pending side preference, then load fresh objects; neither stale object
-- maps nor deterministic initial preference may override the current choice.
for _,player in ipairs({true,false}) do
    for _,winner in ipairs({'shield','weapon'}) do
        local h=harness(player)
        h.equipment=accessories()
        if winner=='shield' then h.equipment.CarriedLeft=nil;h.equipment.CarriedRight.weaponType=4
        else h.equipment.CarriedRight=nil end
        h.update()
        if winner=='shield' then h.equipment.CarriedLeft=item('saved shield','armor')
        else h.equipment.CarriedRight=item('saved weapon','weapon');h.equipment.CarriedRight.weaponType=4 end
        h.update()
        local saved=h.owner.engineHandlers.onSave()
        assert(saved.shieldWeaponWinner==winner, 'current save lost pending '..winner..' preference')
        h.queued={};h.owner.engineHandlers.onLoad(saved)
        h.equipment=accessories();h.equipment.CarriedRight.weaponType=4
        local loaded=copy(h.equipment)
        h.update();h.settle()
        assert(h.equipment[winner=='shield' and 'CarriedLeft' or 'CarriedRight']==
            loaded[winner=='shield' and 'CarriedLeft' or 'CarriedRight'], 'load lost current '..winner..' choice')
        assert(h.equipment[winner=='shield' and 'CarriedRight' or 'CarriedLeft']==nil)
        assert(#h.messages==0)
    end
end

-- Unavailable/failed/deferred native writes are retryable without empty-map
-- writes or repeated per-frame requests. Paused inventories still reconcile.
do
    local h=harness()
    h.equipment=accessories();h.equipment.CarriedRight.weaponType=4
    local shield=h.equipment.CarriedLeft
    h.failGet=true;h.update();assert(#h.requests==0)
    h.failGet=false;h.failSet=true;h.update();assert(#h.requests==1 and #h.queued==0)
    h.update();assert(#h.queued==1)
    h.queued={}
    local count=#h.requests
    h.update(0.01);assert(#h.requests==count, 'unapplied shield write repeated before retry timeout')
    h.update(cfg.reconcileRetrySeconds);assert(#h.requests>count, 'unapplied shield write was never retried')
    h.settle();assert(h.equipment.CarriedLeft==shield and h.equipment.CarriedRight==nil)
    local chosen=item('paused two-handed','weapon');chosen.weaponType=4
    h.paused=true;h.equipment.CarriedRight=chosen;h.update(0);h.flush();h.update(0)
    assert(h.equipment.CarriedRight==chosen and h.equipment.CarriedLeft==nil and #h.queued==0)
    assert(#h.messages==0)
end

-- Switching off the new rule does not affect robe replacement, just as
-- switching off the robe rule above does not affect shield replacement.
do
    local prior=cfg.shieldReplacesTwoHandedWeapon;cfg.shieldReplacesTwoHandedWeapon=false
    local h=harness()
    h.equipment=merge(fullArmor(),accessories());h.equipment.Robe=robe()
    h.equipment.CarriedRight.weaponType=4
    local right,left=h.equipment.CarriedRight,h.equipment.CarriedLeft
    h.update();h.settle()
    assertNoBodyArmor(h.equipment)
    assert(h.equipment.CarriedRight==right and h.equipment.CarriedLeft==left)
    cfg.shieldReplacesTwoHandedWeapon=prior
end

-- One existing owner accepts all same-frame UI removals before one onUpdate.
-- Native actions apply in the synchronized phase before the next onUpdate;
-- no independent Favorites full-map writer or persistent removal lease exists.
do
    local h=harness()
    h.equipment=accessories()
    local before=copy(h.equipment)
    local shirt, ring=h.equipment.Shirt,h.equipment.LeftRing
    local otherRing=h.equipment.RightRing
    otherRing.recordId=ring.recordId -- another copy must remain equipped
    assert(h.owner.interfaceName=='RequiemEquipmentCompatibility')
    local remove=h.owner.interface.requestUnequip
    local observed = 0
    assert(remove(shirt, function()
        assert(h.equipment.Shirt == shirt and #h.queued == 1, 'observer must run between native submission and application')
        observed = observed + 1
    end) and remove(ring) and remove(shirt))
    assert(observed == 0, 'unsubmitted removal triggered a restack observer')
    assert(#h.requests==0 and h.equipment.Shirt==shirt,'request performed an immediate full-map write')
    h.update()
    assert(observed==1 and #h.requests==1 and h.equipment.Shirt==shirt and h.equipment.LeftRing==ring,
        'same-frame removals must compose while native equipment remains deferred')
    assert(h.queued[1].Shirt==nil and h.queued[1].LeftRing==nil and h.queued[1].RightRing==otherRing)
    h.flush();h.update()
    assertUnchanged(before,h.equipment,{Shirt=true,LeftRing=true})
    assert(h.equipment.Shirt==nil and h.equipment.LeftRing==nil)
    -- A later gameplay owner/explicit choice can re-equip the same instance.
    h.equipment.Shirt=shirt;h.update();h.flush()
    assert(h.equipment.Shirt==shirt and #h.requests==1,'submitted removal kept fighting a later re-equip')
    assert(not remove(item('missing','clothing')) and not remove(nil))
    local invalid=item('invalid','clothing');invalid.isValid=function()return false end
    assert(not remove(invalid),'invalid source entered the queue')
    assert(remove(shirt));h.owner.engineHandlers.onInactive();h.update();h.flush()
    assert(h.equipment.Shirt==shirt,'inactivity retained an unsubmitted removal')
    assert(remove(shirt));h.owner.engineHandlers.onLoad(h.owner.engineHandlers.onSave());h.update();h.flush()
    assert(h.equipment.Shirt==shirt,'load retained an unsubmitted removal')
    assert(remove(shirt));h.equipment.Shirt=nil;h.update();h.flush()
    h.equipment.Shirt=shirt;h.update();h.flush()
    assert(h.equipment.Shirt==shirt,'an absent source removal survived until later re-equip')
    assert(remove(shirt));shirt.isValid=function()return false end
    h.update();h.flush()
    assert(h.equipment.Shirt==shirt,'invalidated queued object was acted on')
    shirt.isValid=function()return true end
end
-- A public UseItem is asynchronous: global event handling precedes local
-- onUpdate, with native application in the next synchronized phase. New equip
-- must be visible before composing an explicit full-map removal.
for _,equipFirst in ipairs({true,false}) do
    local h=harness();h.equipment=accessories()
    h.equipment.CarriedRight.recordId='cursed'
    local shirt=h.equipment.Shirt
    local boots=item('new boots','clothing');boots.parentContainer=h.actor;boots.equipmentSlot='Boots'
    local owner=h.owner.interface
    if equipFirst then assert(owner.requestEquip(boots)) end
    assert(owner.requestUnequip(shirt))
    if not equipFirst then assert(owner.requestEquip(boots)) end
    h.update();h.flush() -- UI callback missed the current finalized event batch
    assert(h.healthReads>0,'waiting for native equip skipped the existing equipped-curse owner')
    h.dispatchUses();h.update()
    assert(#h.requests==0 and h.equipment.Shirt==shirt,'removal used pre-equip snapshot')
    h.flush();assert(h.equipment.Boots==boots)
    h.update();h.flush()
    assert(#h.requests==1 and h.equipment.Boots==boots and h.equipment.Shirt==nil,
        'mixed equip/unequip restored stale equipment')
end
do
    local h=harness();h.equipment=accessories()
    local shirt=h.equipment.Shirt
    local boots=item('renew boots','clothing');boots.parentContainer=h.actor;boots.equipmentSlot='Boots'
    local helm=item('renew helm','armor');helm.parentContainer=h.actor;helm.equipmentSlot='Helmet'
    local owner=h.owner.interface
    assert(owner.requestEquip(boots) and owner.requestUnequip(shirt))
    h.update();h.dispatchUses();h.update();h.flush()
    assert(owner.requestEquip(helm));h.update()
    assert(#h.requests==0,'new equip request did not renew native-use barrier')
    h.dispatchUses();h.update();h.flush();h.update();h.flush()
    assert(h.equipment.Boots==boots and h.equipment.Helmet==helm and h.equipment.Shirt==nil,
        'a newer native use was lost behind an older explicit removal')
end
do
    local h=harness();h.equipment=accessories()
    local shirt=h.equipment.Shirt
    local blocked=item('blocked equip','armor');blocked.parentContainer=h.actor;blocked.equipmentSlot='Helmet'
    local before=h.equipment.Helmet
    assert(h.owner.interface.requestEquip(blocked) and h.owner.interface.requestUnequip(shirt))
    h.update();h.dispatchUses(true);h.update();h.flush();h.update();h.flush()
    assert(h.equipment.Shirt==nil and h.equipment.Helmet==before,
        'handled/rejected ItemUsage kept the removal barrier active or forced equip')
    blocked.parentContainer={id='foreign'}
    assert(not h.owner.interface.requestEquip(blocked),'foreign inventory equip accepted')
    blocked.parentContainer=h.actor
    for _,reset in ipairs({'onLoad','onInactive'}) do
        h.equipment.Shirt=shirt
        assert(h.owner.interface.requestEquip(blocked) and h.owner.interface.requestUnequip(shirt))
        h.uses={};h.owner.engineHandlers[reset]();h.update();h.flush()
        assert(h.equipment.Shirt==shirt,'reset retained a pending explicit removal')
    end
end

-- A Favorites/public ItemUsage equip and an explicit removal share the same
-- two-phase barrier and final map with the shield/weapon conflict.
for _,player in ipairs({true,false}) do
    local h=harness(player);h.equipment=accessories()
    h.equipment.CarriedLeft=nil;h.equipment.CarriedRight.weaponType=4;h.update()
    local before=copy(h.equipment)
    local shield=item('public-use shield','armor')
    shield.parentContainer=h.actor;shield.equipmentSlot='CarriedLeft'
    assert(h.owner.interface.requestEquip(shield) and h.owner.interface.requestUnequip(h.equipment.Shirt))
    h.update();h.dispatchUses();h.update()
    assert(#h.requests==0 and h.equipment.CarriedRight==before.CarriedRight,
        'public shield use reconciled an obsolete map before native application')
    h.flush();h.update();h.flush();h.update()
    assert(#h.requests==1 and h.equipment.Shirt==nil and h.equipment.CarriedRight==nil and
        h.equipment.CarriedLeft==shield, 'public shield use lost its replacement or explicit removal')
    assertUnchanged(before,h.equipment,{CarriedRight=true,Shirt=true})
    assert(#h.messages==0)
end

-- Manual requests and the established robe/shield rules share the same map.
do
    local h=harness();h.equipment=merge(fullArmor(),accessories())
    local wearing=robe('manual robe');h.equipment.Robe=wearing
    local before=copy(h.equipment)
    assert(h.owner.interface.requestUnequip(wearing));h.update();h.flush()
    assert(h.equipment.Robe==nil,'explicit robe removal failed')
    assertUnchanged(before,h.equipment,{Robe=true})
    local weapon,shield=h.equipment.CarriedRight,h.equipment.CarriedLeft
    assert(h.owner.interface.requestUnequip(weapon));h.update();h.flush()
    assert(h.equipment.CarriedRight==nil and h.equipment.CarriedLeft==shield,
        'manual right-hand removal also removed a permitted standalone shield')
end

-- Run the actual new tooltip branch with native plain/generated robe records,
-- rather than duplicating its predicate in a presentation-only fixture.
do
    local f=assert(io.open('scripts/Requiem/inventory_extender_integration.lua','r'))
    local source=f:read('*a');f:close()
    local body=assert(source:match('(local function patchEquipmentTooltipMetadata%b().-)\nlocal function makeTooltipIconLine'))
    local added={}
    local env=setmetatable({
        -- This fixture isolates the robe slot note; clean/reused equipment
        -- layouts are exercised by test_inventory_equipment_metadata.lua.
        equipmentDebugCfg={enabled=true},
        equipmentCompatibility=require('scripts.Requiem.equipment_compatibility_rules'),
        types=package.loaded['openmw.types'],
        tooltipInner=function(layout)return layout and layout.inner end,
        findNamed=function(inner,name)return inner.named and inner.named[name]end,
        appendTooltipTextLine=function(inner,name,text,reference)
            added[#added+1]={inner=inner,name=name,text=text,reference=reference}
        end,
        l10n=function(key)return key end,
    },{__index=_G})
    local chunk=assert(loadstring(body..'\nreturn patchEquipmentTooltipMetadata'))
    setfenv(chunk,env)
    local patch=chunk()
    local weight={props={text='Weight 1'}}
    local layout={inner={named={weight=weight}}}
    assert(patch(robe('plain','common_robe_01'),layout)==layout)
    assert(#added==1 and added[1].name=='requiemRobeArmorSlots')
    assert(added[1].text=='RobeReplacesBodyArmor' and added[1].reference==weight)
    local fallbackWeight={props={text='Weight 2'}}
    local fallbackLayout={inner={named={weightValue=fallbackWeight}}}
    assert(patch(robe('generated','generated:player-enchanted-robe'),fallbackLayout)==fallbackLayout)
    assert(#added==2 and added[2].reference==fallbackWeight)
    local shirt=item('shirt','clothing');shirt.clothingType=2
    assert(patch(shirt,layout)==layout and #added==2, 'ordinary clothing acquired a robe hint')
    assert(patch(robe('no layout'),nil)==nil and #added==2, 'missing native tooltip layout caused a failure')
    local nativeLayout={name='native outer tooltip'}
    assert(patch(robe('no inner'),nativeLayout)==nativeLayout and #added==2)
    local prior=cfg.robeReplacesArmor;cfg.robeReplacesArmor=false
    assert(patch(robe('disabled'),layout)==layout and #added==2, 'disabled rule retained its hint')
    cfg.robeReplacesArmor=prior
    for _,locale in ipairs({'ru','en'}) do
        f=assert(io.open('l10n/Requiem/'..locale..'.yaml','r'))
        local text=f:read('*a');f:close()
        assert(text:match('\nRobeReplacesBodyArmor:%s*"[^"]+"'), 'missing localized robe hint: '..locale)
    end
end

report('PASS: shared player/NPC equipment owner reconciles robe/body slots and silent shield/two-hand replacement, all weapon families, both directions, item instances, deferred requests/manual changes/retries/current load, public use and player-only curse isolation without losing unrelated gear')
