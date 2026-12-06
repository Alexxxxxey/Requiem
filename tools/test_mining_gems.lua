-- Deterministic gem selection and the real global mining transaction.
-- OpenMW services are mocked; this test does not establish native gameplay.
local cfg=require('scripts.Requiem.balance_config').mining
local rules=require('scripts.Requiem.mining_rules')
local powders=require('scripts.Requiem.gem_powder_catalog').powders
local materials=require('scripts.Requiem.crafting_records').materials
local bonuses=cfg.bonuses
assert(bonuses.enabled==true and cfg.hitsPerYield==2 and cfg.hitsToExhaust==12)

local expected={
    copperOre={chance=0.01,{'garnet',50},{'onyx',30},{'jade',20}},
    ironOre={chance=0.01,{'garnet',50},{'onyx',30},{'jade',20}},
    coal={chance=0.01,{'onyx',100}},
    silverOre={chance=0.02,{'amethyst',30},{'sapphire',30},{'topaz',25},{'emerald',15}},
    goldOre={chance=0.03,{'emerald',20},{'sapphire',25},{'topaz',25},{'ruby',20},{'diamond',10}},
    orichalcumOre={chance=0.03,{'jade',40},{'topaz',25},{'onyx',25},{'ruby',10}},
    rawGlass={chance=0.04,{'emerald',25},{'sapphire',25},{'jade',25},{'ruby',20},{'moonstone',5}},
    rawEbony={chance=0.05,{'amethyst',30},{'diamond',25},{'ruby',25},{'onyx',10},{'moonstone',10}},
    adamantiumOre={chance=0.05,{'diamond',35},{'ruby',25},{'moonstone',25},{'jade',15}},
}
local byKey,byId={},{}
for _,gem in ipairs(powders)do byKey[gem.key]=gem;byId[gem.inputId]=gem end
local forbidden={pearl=true,blackpearl=true,goldpearl=true}
local selectedKeys={}
local function roll(material,values)
    local calls=0
    local id,count=rules.bonus(material,cfg,function()
        calls=calls+1
        assert(values[calls]~=nil,'unexpected random roll for '..material)
        return values[calls]
    end)
    assert(calls==#values,'missing random roll for '..material)
    return id,count
end
for material,row in pairs(bonuses.byMaterial)do
    local specification=assert(expected[material],'unapproved mining material')
    assert(materials[material] and row.chance==specification.chance)
    assert(#row.items==#specification)
    local total=0
    for index,item in ipairs(row.items)do
        local key,weight=specification[index][1],specification[index][2]
        local source=assert(byId[item.id],'gem must already have a grinding recipe')
        assert(source.key==key and item.id==byKey[key].inputId)
        assert(not forbidden[key] and (source.source=='Morrowind' or source.source=='OAAB Data' or source.source=='Tamriel Data'))
        assert(not item.id:find('cursed') and item.weight==weight and item.count==1)
        selectedKeys[key]=true;total=total+weight
    end
    assert(total==100)
    -- Each interval's centre and its lower boundary select the intended stone.
    local cumulative=0
    for index,item in ipairs(row.items)do
        local id,count=roll(material,{0,(cumulative+item.weight/2)/total,0.1})
        assert(id==item.id and count==1)
        assert(roll(material,{0,(cumulative+item.weight/2)/total,0.0999})==byId[item.id].flawlessId)
        local boundaryId=roll(material,{0,cumulative/total,0.5})
        assert(boundaryId==item.id,'weighted boundary must select the next interval')
        cumulative=cumulative+item.weight
    end
    local lastId=roll(material,{row.chance-0.000000001,0.999999999,0.5})
    assert(lastId==row.items[#row.items].id)
    assert(roll(material,{row.chance})==nil,'chance boundary is exclusive')
    assert(roll(material,{0.999999999})==nil)
end
local materialCount,keyCount=0,0
for material in pairs(expected)do assert(bonuses.byMaterial[material]);materialCount=materialCount+1 end
for _ in pairs(selectedKeys)do keyCount=keyCount+1 end
assert(materialCount==9 and keyCount==10)
assert(roll('diamond',{})==nil and roll('unconfigured',{})==nil)
bonuses.enabled=false
assert(roll('rawEbony',{})==nil)
bonuses.enabled=true
local savedRow=bonuses.byMaterial.ironOre
bonuses.byMaterial.ironOre={chance=1,items={}}
assert(roll('ironOre',{})==nil)
bonuses.byMaterial.ironOre=savedRow

local originalRandom=math.random
local randomValues,randomIndex={},0
local function nextRolls(...)
    assert(randomIndex==#randomValues,'unused deterministic random value')
    randomValues={...};randomIndex=0
end
math.random=function()
    randomIndex=randomIndex+1
    return assert(randomValues[randomIndex],'unexpected global mining random roll')
end
local function vector(x)
    return setmetatable({x=x or 0,length=function(v)return math.abs(v.x)end},
        {__sub=function(a,b)return vector(a.x-b.x)end})
end
local function harness()
    local h={objects={},pickups={},handlers={},objectHandlers={},sequence=0}
    local cell={id='test_cell'}
    local nextId=0
    local function inventory()
        local inv={items={}}
        function inv:resolve()self.resolved=true end
        function inv:getAll()
            local all={}
            for _,o in ipairs(self.items)do if not o.removed then all[#all+1]=o end end
            return all
        end
        return inv
    end
    function h:object(id,count,kind)
        nextId=nextId+1
        local o={id='object_'..nextId,recordId=id,count=count or 1,kind=kind or 'ingredient',
            owner={},position=vector(10),cell=cell}
        function o:isValid()return not self.removed end
        function o:remove()self.removed=true end
        function o:moveInto(target)
            target.inv.items[#target.inv.items+1]=self;self.parentContainer=target
        end
        function o:teleport(c,pos)
            if self.recordId==h.failTeleportId then error('test teleport failure') end
            self.cell=c;self.position=pos
        end
        function o:activateBy(actor)
            h.pickups[#h.pickups+1]={item=self,actor=actor}
            if self.recordId~=h.rejectPickupId then self:moveInto(actor) end
        end
        function o:setScale(s)self.scale=s end
        if kind=='container' then o.inv=inventory() end
        h.objects[#h.objects+1]=o
        return o
    end
    h.actor={id='player',kind='player',position=vector(0),cell=cell,owner={},inv=inventory(),
        messages={},isValid=function()return true end,
        getBoundingBox=function()return {center=vector(0)}end,
        sendEvent=function(o,name,data)o.messages[#o.messages+1]={name=name,data=data}end}
    h.weapon={kind='weapon',recordId="miner's pick",isValid=function()return true end}
    h.actor.weapon=h.weapon
    local types={Ingredient={records={}}}
    for id,gem in pairs(byId)do
        types.Ingredient.records[id]={id=id,name=gem.key}
        types.Ingredient.records[gem.flawlessId]={id=gem.flawlessId,name='Flawless '..gem.key}
    end
    types.Ingredient.records[materials.rawEbony]={id=materials.rawEbony,name='Raw Ebony'}
    for key,kind in pairs({Container='container',Player='player',Weapon='weapon'})do
        types[key]={objectIsInstance=function(o)return o.kind==kind end}
    end
    types.Container.inventory=function(o)return o.inv end
    types.Actor={EQUIPMENT_SLOT={CarriedRight=1},STANCE={Weapon=1},
        getEquipment=function(o)return o.weapon end,getStance=function()return 1 end,
        isDead=function()return false end}
    h.types=types
    package.loaded['openmw.core']={contentFiles={list={'Tamriel_Data.esm','OAAB_Data.esm'}},
        isWorldPaused=function()return false end}
    package.loaded['openmw.types']=types
    package.loaded['openmw.interfaces']={Activation={
        addHandlerForObject=function(o,handler)h.objectHandlers[o.id]=handler end,
        addHandlerForType=function(_,handler)h.handlers[#h.handlers+1]=handler end}}
    package.loaded['openmw.world']={createObject=function(id,count)
        if id==h.failCreateId then error('test create failure') end
        return h:object(id,count,'ingredient')
    end}
    package.loaded['scripts.Requiem.mining_global']=nil
    h.runtime=require('scripts.Requiem.mining_global')
    function h:vein(recordId)
        local vein=self:object(recordId or 'rock_ebony_03',1,'container')
        vein.owner={recordId='mine_owner',factionId='hlaalu',factionRank=2}
        self.runtime.engineHandlers.onObjectActive(vein)
        return vein
    end
    function h:hit(vein,sequence)
        if not sequence then self.sequence=self.sequence+1;sequence=self.sequence end
        self.runtime.eventHandlers.RequiemMiningHit{actor=self.actor,target=vein,
            weapon=self.weapon,position=vector(10),sequence=sequence}
        for _,item in ipairs(self.objects)do
            local reward=self.runtime.engineHandlers.onSave().rewardNotices[item.id]
            if reward and reward.awaitingPickup then
                self.runtime.eventHandlers.RequiemMiningRewardReady{itemId=item.id}
            end
        end
    end
    function h:state(vein)return self.runtime.engineHandlers.onSave().states[vein.id] end
    function h:reload()
        local saved=self.runtime.engineHandlers.onSave()
        self.runtime.engineHandlers.onLoad(saved);self.runtime.engineHandlers.onUpdate()
        return saved
    end
    return h
end
local function ownedPickup(pickup,h,vein)
    local item=pickup.item
    assert(pickup.actor==h.actor and item.count==1 and item.cell==h.actor.cell)
    assert(item.position==h.actor.position)
    assert(item.owner.recordId==vein.owner.recordId and item.owner.factionId==vein.owner.factionId
        and item.owner.factionRank==vein.owner.factionRank)
end

local ok,err=pcall(function()
    local diamonds=harness()
    local deposit=diamonds:vein('rock_diamond_03')
    nextRolls();diamonds:hit(deposit)
    nextRolls(0);diamonds:hit(deposit)
    assert(#diamonds.pickups==1 and diamonds.pickups[1].item.recordId==byKey.diamond.flawlessId)
    ownedPickup(diamonds.pickups[1],diamonds,deposit)
    -- Rolls happen only on payouts. Every payout can find a stone; no hidden cap.
    local h=harness();local vein=h:vein()
    nextRolls();h:hit(vein)
    assert(#h.pickups==0 and randomIndex==0 and h:state(vein).hits==1)
    nextRolls(0,0,0.5);h:hit(vein)
    assert(#h.pickups==2 and h.pickups[1].item.recordId==materials.rawEbony
        and h.pickups[2].item.recordId==byKey.amethyst.inputId)
    ownedPickup(h.pickups[1],h,vein);ownedPickup(h.pickups[2],h,vein)
    h:hit(vein,h.sequence)
    assert(#h.pickups==2 and h:state(vein).hits==2 and randomIndex==3)
    h:reload()
    assert(#h.pickups==2 and randomIndex==3 and h:state(vein).hits==2)
    for n=3,12 do
        if n%2==0 then nextRolls(0,0,0.5)else nextRolls()end
        h:hit(vein)
    end
    assert(#h.pickups==12 and h:state(vein).exhausted and #vein.inv:getAll()==0)
    for index,pickup in ipairs(h.pickups)do
        assert(pickup.item.recordId==(index%2==1 and materials.rawEbony or byKey.amethyst.inputId))
        ownedPickup(pickup,h,vein)
    end
    local fields=0
    for key in pairs(h:state(vein))do
        assert(key=='object' or key=='hits' or key=='exhausted','no new saved gem state')
        fields=fields+1
    end
    assert(fields==3)
    nextRolls();h:hit(vein);h:hit(vein)
    assert(#h.pickups==12 and randomIndex==0)
    h:object(materials.rawEbony,20):moveInto(vein)
    h:reload();h:hit(vein)
    assert(#h.pickups==12 and #vein.inv:getAll()==0 and randomIndex==0)

    -- Missing optional OAAB stone skips only that stone, without a fallback roll.
    h=harness();vein=h:vein()
    h.types.Ingredient.records[byKey.amethyst.inputId]=nil
    nextRolls();h:hit(vein)
    nextRolls(0,0,0.5);h:hit(vein)
    assert(#h.pickups==1 and h.pickups[1].item.recordId==materials.rawEbony)
    assert(h:state(vein).hits==2 and randomIndex==3)
    nextRolls();h:hit(vein)
    nextRolls(0,0.4,0.5);h:hit(vein)
    assert(#h.pickups==3 and h.pickups[3].item.recordId==byKey.diamond.inputId)

    -- Rejected native pickup leaves the correctly owned gem at the player.
    h=harness();vein=h:vein();h.rejectPickupId=byKey.amethyst.inputId
    nextRolls();h:hit(vein)
    nextRolls(0,0,0.5);h:hit(vein)
    local rejected=h.pickups[2].item
    assert(rejected:isValid() and not rejected.parentContainer and #h.actor.inv:getAll()==1)
    ownedPickup(h.pickups[2],h,vein)
    h:reload();nextRolls();h:hit(vein)
    assert(#h.pickups==2 and h:state(vein).hits==3 and rejected:isValid())

    -- Gem creation failure rolls back staged raw ore and leaves progress intact.
    h=harness();vein=h:vein()
    nextRolls();h:hit(vein)
    h.failCreateId=byKey.amethyst.inputId
    nextRolls(0,0,0.5);h:hit(vein)
    assert(#h.pickups==0 and h:state(vein).hits==1 and not h:state(vein).exhausted)
    assert(#vein.inv:getAll()==1 and vein.inv:getAll()[1].recordId==materials.rawEbony)
    assert(h.objects[#h.objects].recordId==materials.rawEbony and h.objects[#h.objects].removed)
    h:hit(vein,h.sequence)
    assert(randomIndex==3 and #h.pickups==0)
    h.failCreateId=nil
    nextRolls(0,0,0.5);h:hit(vein)
    assert(#h.pickups==2 and h:state(vein).hits==2)

    -- Failure after constructing the gem must remove both staged rewards.
    h=harness();vein=h:vein()
    nextRolls();h:hit(vein)
    h.failTeleportId=byKey.amethyst.inputId
    nextRolls(0,0,0.5);h:hit(vein)
    assert(#h.pickups==0 and h:state(vein).hits==1)
    assert(h.objects[#h.objects].removed and h.objects[#h.objects-1].removed)
    assert(#vein.inv:getAll()==1)
end)
math.random=originalRandom
assert(ok,err)
assert(randomIndex==#randomValues)
print('mining gems: PASS (all pools/boundaries; real global transactions with mocked OpenMW)')
