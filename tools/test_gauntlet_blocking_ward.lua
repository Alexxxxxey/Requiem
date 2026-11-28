-- Actual shared source adapter and existing local/GLOBAL Ward owners.
-- Public engine services/Guard-ready witness are mocked; no second Ward model.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(v)if type(v)~='table'then return v end;local t={};for k,x in pairs(v)do t[k]=copy(x)end;return t end
local balance=copy(require('scripts.Requiem.balance_config'))
local expected={
    wraithguardBlock={recordId='wraithguard',armorType=7,slot='RightGauntlet'},
    wraithguardJuryBlock={recordId='wraithguard_jury_rig',armorType=6,slot='LeftGauntlet'},
}
local enchant='requiem_gauntlet_wraithguard_en'
for provider,row in pairs(expected)do
    local p=assert(balance.blockingWards.profiles[provider])
    assert(p.recordId==row.recordId and p.enchantmentId==enchant and p.sourceType=='gauntlet'and p.sourceArmorType==row.armorType)
    assert(p.descriptionKey=='BlockingReflectionDescription'and p.ward.maxPower==100 and p.ward.chargePerSecond==100
        and p.ward.magickaPerSecond==0 and p.ward.physicalDamageReductionPercent==0
        and p.ward.empoweredPhysicalDamageReductionPercent==0 and p.ward.reflectsProjectiles==true)
end
-- Names checked against installed OpenMW API: Armor.TYPE.LGauntlet/RGauntlet;
-- Actor.EQUIPMENT_SLOT.LeftGauntlet/RightGauntlet. Deliberately distinct enums.
local A={EQUIPMENT_SLOT={LeftRing=1,RightRing=2,CarriedLeft=3,CarriedRight=4,LeftGauntlet=21,RightGauntlet=22},
    STANCE={Weapon=1,Spell=2},objectIsInstance=function(a)return a.actor==true end,
    isDead=function(a)return a.dead==true end,getStance=function(a)return a.stance end,
    getEquipment=function(a)return a.equipment end}
local types={Actor=A,Armor={TYPE={LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10},
    objectIsInstance=function(o)return o.armor==true end,record=function(o)return o.record end},
    Clothing={TYPE={Ring=8},objectIsInstance=function(o)return o.clothing==true end,record=function(o)return o.record end},
    Player={objectIsInstance=function(a)return a.kind=='Player'end},NPC={objectIsInstance=function(a)return a.kind=='NPC'end},
    Creature={objectIsInstance=function(a)return a.kind=='Creature'end,record=function(a)return{isBiped=a.biped}end}}
local core={magic={ENCHANTMENT_TYPE={ConstantEffect=3},enchantments={records={[enchant]={type=3}}}}}
local sections={RequiemSmithingUpgradeCache={variants={}},RequiemWeaponPoisonCache={}}
local cacheReads=0
local modules={['scripts.Requiem.balance_config']=balance,['openmw.types']=types,['openmw.core']=core,
    ['openmw.storage']={globalSection=function(name)return{getCopy=function(_,key)
        cacheReads=cacheReads+1;return assert(sections[name],name)[key]end}end}}
local env=setmetatable({},{__index=_G})
env.require=function(name)
    if modules[name]~=nil then return modules[name]end
    local fn=assert(loadfile(name:gsub('%.','/')..'.lua'));setfenv(fn,env)
    local value=fn();modules[name]=value;return value
end
local sources=env.require('scripts.Requiem.blocking_ward_sources')
local function object(v)v.isValid=function(o)return o.valid~=false end;return v end
local actor=object({actor=true,kind='NPC',stance=1,equipment={}})
local function item(provider,id)
    local p=balance.blockingWards.profiles[provider]
    return object({id=id,recordId=p.recordId,count=1,parentContainer=actor,armor=true,
        record={type=p.sourceArmorType,enchant=p.enchantmentId}})
end
for provider,row in pairs(expected)do
    local p=balance.blockingWards.profiles[provider];local slot=A.EQUIPMENT_SLOT[row.slot]
    local first,second=item(provider,'first'),item(provider,'second')
    assert(sources.forItem(first)==provider and sources.find(actor)==nil)
    actor.equipment[slot]=first
    local token=assert(sources.find(actor));assert(token.provider==provider and token.object==first and token.slot==slot)
    assert(sources.validate(actor,token).object==first)
    actor.equipment[slot]=second;assert(sources.validate(actor,token)==nil,'same-record copy reused authority')
    actor.equipment[slot]=first
    for _,other in ipairs({A.EQUIPMENT_SLOT.CarriedLeft,A.EQUIPMENT_SLOT.CarriedRight,
        A.EQUIPMENT_SLOT.LeftRing,A.EQUIPMENT_SLOT.RightRing,
        row.slot=='LeftGauntlet'and A.EQUIPMENT_SLOT.RightGauntlet or A.EQUIPMENT_SLOT.LeftGauntlet})do
        actor.equipment[slot]=nil;actor.equipment[other]=first
        assert(sources.find(actor)==nil and sources.validate(actor,token)==nil,'wrong hand/slot authenticated')
        actor.equipment[other]=nil;actor.equipment[slot]=first
    end
    for _,bad in ipairs({{'count',0},{'valid',false},{'parentContainer',second},{'armor',false},{'recordId','foreign'}})do
        local key,value=bad[1],bad[2];local prior=first[key];first[key]=value
        assert(not sources.find(actor)and not sources.validate(actor,token),key);first[key]=prior
    end
    for _,kind in ipairs({6,7,8,9,10})do if kind~=row.armorType then
        first.record.type=kind;assert(not sources.find(actor)and not sources.forItem(first),'wrong native armor type')
    end end
    first.record.type=row.armorType
    first.record.enchant='original_wraithguard_en';assert(not sources.find(actor)and not sources.forItem(first))
    first.record.enchant=enchant
    core.magic.enchantments.records[enchant]=nil;assert(not sources.find(actor)and not sources.forItem(first))
    core.magic.enchantments.records[enchant]={type=2};assert(not sources.find(actor)and not sources.forItem(first))
    core.magic.enchantments.records[enchant]={type=3}
    for _,kind in ipairs({'Player','NPC','Creature'})do
        actor.kind=kind;actor.biped=true;assert(sources.validate(actor,token))
        if kind=='Creature'then actor.biped=false;assert(not sources.find(actor));actor.biped=true end
    end
    actor.kind='NPC';actor.dead=true;assert(not sources.find(actor));actor.dead=false
    actor.stance=2;assert(not sources.find(actor));actor.stance=1
    actor.valid=false;assert(not sources.find(actor));actor.valid=true
    for field,value in pairs({provider='ward',object=second,slot=A.EQUIPMENT_SLOT.CarriedLeft,
        recordId='foreign',enchantmentId='foreign'})do
        local forged={};for key,value in pairs(token)do forged[key]=value end;forged[field]=value
        assert(not sources.validate(actor,forged),field)
    end
    -- Only the genuine registered Smithing origin can preserve a generated
    -- item's Ward. A copied private ENCH or wrong registered origin is inert.
    local generated=item(provider,'tempered');generated.recordId='Generated:'..provider
    actor.equipment[slot]=generated
    assert(not sources.find(actor)and not sources.forItem(generated))
    local variants=sections.RequiemSmithingUpgradeCache.variants
    variants[generated.recordId:lower()]={originalRecordId='foreign',multiplier=1.1}
    assert(not sources.find(actor));variants[generated.recordId:lower()].originalRecordId=p.recordId
    local tempered=assert(sources.find(actor));assert(sources.forItem(generated)==provider and sources.validate(actor,tempered))
    generated.record.type=row.armorType==6 and 7 or 6;assert(not sources.find(actor));generated.record.type=row.armorType
    generated.record.enchant='foreign';assert(not sources.validate(actor,tempered));generated.record.enchant=enchant
    variants[generated.recordId:lower()]=nil;assert(not sources.find(actor),'removed origin kept authority')
    actor.equipment[slot]=first;assert(not sources.validate(actor,tempered))
    local reads=cacheReads;assert(sources.find(actor).object==first and cacheReads==reads,'direct source read origin ledger')
    for _,badType in ipairs({8,9,10,'7'})do
        p.sourceArmorType=badType;assert(not sources.profile(provider)and not sources.forItem(first))
    end
    p.sourceArmorType=nil;assert(not sources.profile(provider));p.sourceArmorType=row.armorType
    local realSlot=A.EQUIPMENT_SLOT[row.slot];A.EQUIPMENT_SLOT[row.slot]=nil
    assert(not sources.profile(provider));A.EQUIPMENT_SLOT[row.slot]=realSlot
    balance.blockingWards.enabled=false;assert(not sources.find(actor)and not sources.forItem(first))
    balance.blockingWards.enabled=true;actor.equipment[slot]=nil
end
print('PASS: both gauntlet sources exact type/private CE/hand/object/owner/cell-independent equipment identity, malformed records/profiles, Player/NPC/biped gating and real registered Smithing origin; copied ENCHs and bracers rejected')

-- The existing IE paragraph must recognize both real authenticated gauntlets,
-- update a reused layout once and disappear for unrelated armor.
local tooltipBody=assert(read('scripts/Requiem/inventory_extender_integration.lua')
    :match('local function patchBlockingReflectionTooltip(.-)\nlocal function ensureArmorTooltipIntegration'))
local tooltipEnv=setmetatable({require=function(name)
        assert(name=='scripts.Requiem.blocking_ward_sources');return sources end,
    tooltipInner=function(layout)return layout.content.padding.content.tooltip.content end,
    asLayout=function(child)return child.layout or child end,
    findNamed=function(rows,name)for _,row in ipairs(rows)do if row.name==name then return row end end end,
    l10n=function(key,params)
        assert(key=='BlockingReflectionDescription'and params.power==100 and params.recharge==100)
        return key..':'..params.power..'/'..params.recharge
    end,
    I={InventoryExtender={Templates={BASE={textParagraph='paragraph'}}}},
    ui={content=function(rows)return rows end},util={vector2=function(x,y)return{x=x,y=y}end},
},{__index=_G})
local tooltipFn=assert(loadstring('return function'..tooltipBody));setfenv(tooltipFn,tooltipEnv)
local patch=tooltipFn();local layout={content={padding={content={tooltip={content={{name='foreign'}}}}}}}
for provider in pairs(expected)do
    local o=item(provider,'tooltip');assert(patch(o,layout)==layout)
    local rows=layout.content.padding.content.tooltip.content
    assert(#rows==2 and rows[1].name=='foreign'and rows[2].name=='requiemBlockingReflection')
    patch(o,layout);assert(#rows==2)
    o.record.enchant='foreign';patch(o,layout)
    assert(#layout.content.padding.content.tooltip.content==1)
end
for _,lang in ipairs({'ru','en'})do assert(read('l10n/Requiem/'..lang..'.yaml')
    :find('\nBlockingReflectionDescription:',1,true))end
print('PASS: actual IE tooltip with both authenticated gauntlets, central100/100 values, reused-layout cleanup and RU/EN key')

-- Reuse the existing public-engine fixture with the full unchanged local Ward
-- owner. Types are extended at the API boundary, not inside the implementation.
local actorFixture=assert(read('tools/test_actor_ward_local.lua'):match('^(.-)\nfor _,kind in ipairs'))
assert(loadstring(actorFixture..'\n'..[=[
for _,kind in ipairs({'Player','NPC','Creature','Animal'})do
    local f=fixture(kind)
    f.types.Armor.TYPE.LGauntlet=6;f.types.Armor.TYPE.RGauntlet=7
    f.load('scripts.Requiem.armor_weight').getItemBreakdown=function()return{effectiveWeight=0,skillId='heavyarmor'}end
    local slot=f.types.Actor.EQUIPMENT_SLOT
    local function tick(dt)
        f.tick(dt or .1)
        if f.owner.engineHandlers.onFrame then f.owner.engineHandlers.onFrame()end
    end
    local function equip(provider)
        local p=f.balance.blockingWards.profiles[provider]
        local o={id=provider,recordId=p.recordId,count=1,armor=true,parentContainer=f.actor,
            record={type=p.sourceArmorType,enchant=p.enchantmentId},isValid=function(a)return a.valid~=false end}
        f.core.magic.enchantments.records[p.enchantmentId]={type=3}
        f.equipment[p.sourceArmorType==6 and slot.LeftGauntlet or slot.RightGauntlet]=o
        return o
    end
    f.mp.current=0;f.effects.silence=1
    for _,provider in ipairs({'wraithguardBlock','wraithguardJuryBlock'})do
        f.equipment={};equip(provider);f.ready=false;tick();assert(not f.api.isActive(),'equipment alone activated Ward')
        f.ready=true;tick()
        if kind=='Animal'then assert(not f.api.isActive())else
            assert(f.api.isActive()and f.api.getProvider()==provider)
            local state=f.states[#f.states]
            near(state.snapshot.maxPower,100);near(state.snapshot.upkeep,0);near(state.snapshot.physicalDR,0)
            near(state.snapshot.refundFraction,0);near(f.mp.current,0)
            assert(not state.snapshot.empowered and #f.poses==0 and not f.playerPose)
            f.ready=false;tick();assert(not f.api.isActive())
            f.ready=true;tick();assert(f.api.isActive());f.equipment={};tick();assert(not f.api.isActive())
            equip(provider);tick();assert(f.api.isActive())
            f.owner.engineHandlers.onLoad();f.ready=false;tick();assert(not f.api.isActive(),'current load resumed a Guard hold')
        end
        f.ready=false;f.equipment={};tick()
    end
    if kind~='Animal'then
        equip('wraithguardBlock');equip('wraithguardJuryBlock');f.ring();f.ready=true;tick()
        assert(f.api.getProvider()=='warlockBlock'and f.states[#f.states].snapshot.maxPower==100,'sources summed')
        f.equipment[slot.LeftRing]=nil;tick();assert(f.api.getProvider()=='wraithguardBlock')
        near(f.states[#f.states].snapshot.maxPower,100)
        f.effects.silence=nil;f.mp.current=1000
        assert(f.start('ward'),kind..' explicit spell start');tick()
        assert(f.api.getProvider()=='ward'and(kind=='Player'or not f.ready),kind..' explicit spell priority/Guard lowering')
        f.owner.engineHandlers.onInactive();assert(not f.api.isActive())
    end
end
print('PASS: actual shared local Ward owner Player/NPC/biped parity, animal exclusion, Guard READY/remove/load, fixed100/no MP/DR/perks/extra pose, ring/gauntlet one-source priority and explicit spell preemption')
]=]))()

-- Reuse public OpenMW/SFP mocks and the existing PLAYER/GLOBAL owner wiring.
-- This specifically sends new gauntlet source packets through actual GLOBAL
-- validation and projectile consumption; earlier ring/shield suites stay intact.
local engine=assert(read('tools/test_targeted_projectile_defenses.lua'):match('^(.-)\n%-%- Run the actual WardPower'))
local wiring=assert(read('tools/test_blocking_ward.lua'):match("(local profile=assert.-)\nassert%(not p%.interface%.setExternalActive"))
assert(loadstring(engine..'\n'..wiring..'\n'..[=[
Actor.EQUIPMENT_SLOT.LeftGauntlet=21;Actor.EQUIPMENT_SLOT.RightGauntlet=22
types.Armor.TYPE.LGauntlet=6;types.Armor.TYPE.RGauntlet=7
equipment[11]=nil
core.magic.spells.records.hostile10={effects={effect('fire-small',10)}}
local function equip(provider)
    local p=balance.blockingWards.profiles[provider]
    records[p.recordId]={id=p.recordId,type=p.sourceArmorType,enchant=p.enchantmentId}
    core.magic.enchantments.records[p.enchantmentId]={type=3,cost=0,charge=0}
    local o={id=provider,recordId=p.recordId,count=1,parentContainer=defender,armor=true,isValid=function(a)return a.valid~=false end}
    equipment[p.sourceArmorType==6 and Actor.EQUIPMENT_SLOT.LeftGauntlet or Actor.EQUIPMENT_SLOT.RightGauntlet]=o
    return o,p
end
for _,provider in ipairs({'wraithguardBlock','wraithguardJuryBlock'})do
    local o,p= equip(provider);ready=true;frame()
    assert(p~=nil and I.RequiemReflectChannel.getProvider()==provider);near(power(),0)
    advance(1);near(power(),100)
    local before=#launches
    g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',projectile={id=provider}})
    flush();near(power(),90);assert(#launches==before+1 and launches[#launches].unreflectable)
    local heldSlot=p.sourceArmorType==6 and Actor.EQUIPMENT_SLOT.LeftGauntlet or Actor.EQUIPMENT_SLOT.RightGauntlet
    equipment[heldSlot]=nil
    g.eventHandlers.MagExp_ProjectileCollision({actor=defender,attacker=npc,spellId='hostile10',projectile={id=provider..'-removed'}})
    flush();assert(#launches==before+1 and not select(2,power()),'GLOBAL used unequipped source before local frame')
    ready=false;frame()
end
local right= equip('wraithguardBlock');local left= equip('wraithguardJuryBlock')
equipment[11]=ring;ready=true;frame();assert(I.RequiemReflectChannel.getProvider()=='warlockBlock')
advance(1);near(power(),100)
equipment[11]=nil;frame();assert(I.RequiemReflectChannel.getProvider()=='wraithguardBlock');near(power(),0)
advance(1);near(power(),100)
equipment[Actor.EQUIPMENT_SLOT.RightGauntlet]=nil;frame()
assert(I.RequiemReflectChannel.getProvider()=='wraithguardJuryBlock');near(power(),0)
advance(1);near(power(),100)
p.engineHandlers.onLoad();g.engineHandlers.onLoad();flush();assert(not I.RequiemReflectChannel.isActive()and not select(2,power()))
assert(manaReads==0 and costCalls==0 and skillReads==0 and controlWrites==0 and channelAnimations==resetAnimations and hitAnimations==0)
report('PASS: actual PLAYER/GLOBAL100WP/100WP/s/no-cost Ward for both gauntlets, reflected projectile and immediate removal, exact one-pool ring/right/left switching resets power, current load and unchanged Guard input/pose')
]=]))()

-- The unchanged real Guard state machine accepts the gauntlet as an observed
-- power with any legal physical tool, while retaining its live safety gates.
local guardFixture=assert(read('tools/test_guard_ward_readiness.lua'):match('^(.-)\nlocal f=fixture'))
print=report -- the existing GLOBAL fixture installs the muted debug logger.
assert(loadstring(guardFixture..'\n'..[=[
for _,kind in ipairs({'player','npc','creature'})do
    local f=fixture(kind)
    local types=require('openmw.types')
    types.Armor.TYPE={LGauntlet=6,RGauntlet=7,Shield=8}
    f.Actor.EQUIPMENT_SLOT.LeftGauntlet=21;f.Actor.EQUIPMENT_SLOT.RightGauntlet=22
    package.loaded['scripts.Requiem.blocking_ward_sources']=nil
    f.self.equipment[1]=f.weapon('sword',f.W.LongBladeOneHand)
    for _,provider in ipairs({'wraithguardBlock','wraithguardJuryBlock'})do
        local p=balance.blockingWards.profiles[provider]
        local source={provider=provider,object={id=p.recordId}}
        assert(not f.api.isWardReady(source),'mere equipped source made idle Guard ready')
        f.ready();assert(f.api.isWardReady(source))
        for _,bad in ipairs({{'movable',false},{'dead',true},{'stance',2},{'paused',true},{'knockout',true}})do
            local key,value=bad[1],bad[2];local prior=f[key];f[key]=value
            assert(not f.api.isWardReady(source),key);f[key]=prior
        end
        if kind=='player'then
            f.menu='Inventory';assert(not f.api.isWardReady(source));f.menu=nil
            f.held=false;assert(not f.api.isWardReady(source));f.held=true
            f.chargen=false;assert(not f.api.isWardReady(source));f.chargen=true
        elseif kind=='npc'then
            f.fleeing=true;assert(not f.api.isWardReady(source));f.fleeing=false
        else f.biped=false;assert(not f.api.isWardReady(source));f.biped=true end
        f.fatigue.current=0;assert(not f.api.isWardReady(source));f.fatigue.current=100
        f.guard.engineHandlers.onLoad();assert(not f.api.isWardReady(source))
    end
end
report('PASS: actual Guard READY/text-key state for both gauntlets on Player/NPC/biped, unchanged physical tool, life/mobility/stance/KO/Fatigue/menu/input/chargen/fleeing/anatomy/current-load gates')
]=]))()
print=report
