-- Run the real bound owner and weapon-swap presentation together. A bound-only
-- fixture cannot detect the second owner restoring/sheathing the source bow.
local report = print
local function scenario(swapFirst)
    local self = {id='player'}
    self.object = self
    local clock = 0
    local items = {}
    local function item(id, recordId)
        local obj = {id=id, recordId=recordId or id, parentContainer=self, count=1,
            isValid=function() return true end}
        items[#items+1] = obj
        return obj
    end
    local source = item('source', 'demon longbow')
    local bound, ammo, shield = item('bound'), item('bound-ammo'), item('shield')
    local other = item('other', 'iron longsword')
    local equipment = {[1]=source, [3]=shield}
    local stance, queue, events, stanceWrites = 1, {}, {}, {}
    local active = {{id='requiem_demon_longbow_binding', activeSpellId='marker'}}
    local Actor = {EQUIPMENT_SLOT={CarriedRight=1, Ammunition=2},
        STANCE={Nothing=0, Weapon=1}}
    function Actor.getEquipment(_, slot)
        if slot then return equipment[slot] end
        local copy={}; for k,v in pairs(equipment) do copy[k]=v end; return copy
    end
    function Actor.inventory() return {findAll=function(_, recordId)
        local found = {}
        for _, obj in ipairs(items) do if obj.recordId == recordId then found[#found+1] = obj end end
        return found
    end} end
    function Actor.setEquipment(_, value) queue[#queue+1]=value end
    function Actor.getStance() return stance end
    function Actor.setStance(_, value)
        stance=value; stanceWrites[#stanceWrites+1]=value
    end
    function Actor.activeSpells()
        return setmetatable(active, {__index={remove=function() active={} end}})
    end
    local Player={}; self.type=Player
    local I={AnimationController={addPlayBlendedAnimationHandler=function() end, addTextKeyHandler=function() end, addAnimationEndedHandler=function() end}}
    package.loaded['openmw.self']=self
    package.loaded['openmw.types']={Actor=Actor, Player=Player,
        Item={itemData=function() return {} end},
        Weapon={TYPE={},objectIsInstance=function(obj) return obj~=nil end,
            record=function(obj)return {enchant=obj.recordId=='demon longbow' and 'bound longbow_en' or ''}end}}
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.core']={getSimulationTime=function() return clock end,sendGlobalEvent=function(name, data)
        events[#events+1]={name=name, data=data}
    end}
    package.loaded['openmw.animation']={hasAnimation=function() return false end}
    package.loaded['scripts.Requiem.debug_log']={print=function() end, enabled=function() return false end}

    local owner=dofile('scripts/Requiem/bound_weapons.lua')
    I.RequiemBoundWeapons=owner.interface
    package.loaded['scripts.Requiem.security_tool_holster']=nil
    package.loaded['scripts.Requiem.equipment_stacks']=nil
    local swap=dofile('scripts/Requiem/weapon_swap_sheath.lua')
    I.RequiemWeaponSwap=swap.interface
    local function flush()
        for _,value in ipairs(queue) do equipment=value end
        queue={}
    end
    local function update(dt)
        clock=clock+dt
        if swapFirst then swap.engineHandlers.onUpdate(dt) end
        owner.engineHandlers.onUpdate(dt)
        if not swapFirst then swap.engineHandlers.onUpdate(dt) end
        flush()
    end
    swap.engineHandlers.onInit()
    owner.engineHandlers.onInit()
    owner.eventHandlers.RequiemBoundWeaponPurged()
    local request=events[#events].data
    owner.eventHandlers.RequiemBoundWeaponCreated({token=request.token, ok=true, item=bound, ammo=ammo})
    assert(equipment[1]==source, 'equipment change must remain deferred')
    swap.engineHandlers.onUpdate(.01)
    flush()
    for _=1,10 do
        update(.05)
        assert(equipment[1]==bound and stance==Actor.STANCE.Weapon,
            'binding must stay in hand, never restore/sheath the source bow')
        assert(equipment[2]==ammo and equipment[3]==shield)
    end
    for _,value in ipairs(stanceWrites) do
        assert(value~=Actor.STANCE.Nothing, 'binding triggered a sheath/redraw')
    end
    for _,event in ipairs(events) do
        assert(event.name~='UseItem', 'binding must not re-equip through ordinary swap')
    end

    -- A later manual choice must still use the ordinary sheathe/equip/draw flow.
    equipment[1]=other
    update(.01); update(.01)
    assert(equipment[1]==bound and stance==Actor.STANCE.Nothing,
        'accepted binding must become the previous weapon for subsequent swaps')
    update(.2)
    assert(equipment[1]==bound and stance==Actor.STANCE.Nothing, 'bound owner interrupted holster')
    update(.3) -- a rig without an unequip clip uses the shared timed holster
    local event=events[#events]
    assert(event.name=='UseItem' and event.data.object==other)
    equipment[1]=other -- native UseItem completion
    update(.01)
    assert(stance==Actor.STANCE.Weapon, 'ordinary replacement must still draw')
    swap.engineHandlers.onUpdate(.01)

    -- Merely having the same source record ID never authorizes a transformation.
    local lookalike=item('different-source-instance', 'demon longbow')
    equipment[1]=lookalike; stance=Actor.STANCE.Weapon
    swap.engineHandlers.onLoad()
    equipment[1]=bound
    swap.engineHandlers.onUpdate(.01); flush(); swap.engineHandlers.onUpdate(.01)
    assert(equipment[1]==lookalike and stance==Actor.STANCE.Nothing,
        'the exception must match the bound owner\'s exact source instance')

    -- Ordinary weapon swapping works even without a bound owner interface.
    I.RequiemBoundWeapons=nil
    equipment[1]=source; stance=Actor.STANCE.Weapon
    swap.engineHandlers.onLoad(); equipment[1]=other
    swap.engineHandlers.onUpdate(.01); flush(); swap.engineHandlers.onUpdate(.01)
    assert(equipment[1]==source and stance==Actor.STANCE.Nothing)
end
scenario(false)
scenario(true)
report('PASS Demon Longbow swap: real owners, deferred equip in both update orders, no sheath/redraw, ordinary swap and exact-source isolation')
