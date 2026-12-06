-- Actual potion content/priority, shared maintained owner and stealth profile.
-- Native active-spell queues, durations and aggregate effects are modeled.
-- This test does not establish rendered/gameplay OpenMW behavior.
local report, builtinPairs = print, pairs
pairs = function(value)
    local mt = getmetatable(value)
    if type(mt) == 'table' and mt.__pairs then return mt.__pairs(value) end
    return builtinPairs(value)
end
local function near(a,b,why)
    assert(type(a)=='number' and math.abs(a-b)<1e-7,
        (why or '')..' '..tostring(a)..' ~= '..tostring(b))
end
local function copy(value)
    if type(value) ~= 'table' then return value end
    local result = {}; for k,v in pairs(value) do result[k]=copy(v) end; return result
end
local balance = require('scripts.Requiem.balance_config')
local catalog = require('scripts.Requiem.potion_catalog')
local effectCatalog = require('scripts.Requiem.alchemy_mvp_effects')
local replacements = require('scripts.Requiem.potion_replacements')
local quality = require('scripts.Requiem.alchemy_quality')
local potionRules = require('scripts.Requiem.potion_balance_rules')
local spellId = 'requiem_illusion_invisibility'
local eyeId,muffleId,blurId = 'requiem_illusion_night_eye','requiem_illusion_muffle','requiem_illusion_blur'
local markerId = assert(effectCatalog.get('invisibility')).magicEffectId
assert(markerId=='requiem_potion_invisibility')
local actor={id='player',recordId='test',controls={sneak=true,movement=0,sideMovement=0},
    cell={isExterior=false},isValid=function()return true end}
actor.object=actor
local F, I = nil, {}
local recordsStorage={}
local records=setmetatable({}, {__index=recordsStorage,__newindex=function(_,id,value)
    local record=copy(value.template or value); record.id=id;recordsStorage[id]=record
end})
-- These optional authored aliases exist; absent aliases must not be invented.
for _,id in ipairs({'t_nor_potion_invisibility_c','t_nor_potion_invisibility_q'})do
    records[id]={name='optional original',effects={{id='invisibility',duration=99}}}
end
local core={magic={spells={records={}},effects={records={}},
    EFFECT_TYPE={Invisibility='invisibility',Chameleon='chameleon'}},
    l10n=function()return function(key)return key end end,
    getGameTime=function()return 43200 end,
    isWorldPaused=function()return F and F.paused or false end,
    sendGlobalEvent=function(name,data)
        assert(name=='RequiemPlayerStealthProfileUpdate');F.snapshots[#F.snapshots+1]=data
    end}
local content={RANGE={Self=0},potions={records=records},magicEffects={records={}}}
package.loaded['openmw.core']=core;package.loaded['openmw.content']=content
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
local function canonical(key,tier)return assert(catalog.recordId(key,tier))end
local durations={10,15,20,30,45}
for i,tier in ipairs(catalog.tierOrder)do
    local record=assert(records[canonical('invisibility',tier)])
    assert(#record.effects==1 and record.effects[1].id==markerId)
    near(record.effects[1].duration,durations[i])
end
assert(records.t_nor_potion_invisibility_c.effects[1].id==markerId)
assert(records.t_nor_potion_invisibility_q.effects[1].id==markerId)
assert(records.t_nor_potion_invisibility_b==nil,'optional absence created a potion')

local effects={getEffect=function(_,id)
    local magnitude=F.deltas[id]or 0
    for _,source in pairs(F.rows)do
        for _,effect in ipairs(source.effects or {})do
            if effect.id==id and effect.durationLeft>0 then magnitude=magnitude+(effect.magnitude or 0)end
        end
    end
    return {magnitude=magnitude}
end,modify=function(_,delta,id)
    assert(delta==math.floor(delta),'public modify requires an integer')
    if F.failModify or (F.failCleanup and delta<0)then error('modeled native modifier failure')end
    F.modifies=F.modifies+1;F.deltas[id]=(F.deltas[id]or 0)+delta
end}
local Actor={STANCE={Nothing=0,Weapon=1,Spell=2},
    getStance=function()return actor.stance or 0 end,
    getSelectedSpell=function()return actor.selectedSpell end,
    activeEffects=function()return effects end,activeSpells=function()return F.active end,
    isDead=function()return F.dead end,getEquipment=function()return {}end,
    getCurrentSpeed=function()return 0 end,spells=function()return {}end,
    EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},
    stats={attributes={intelligence=function()return {base=30,modified=30}end},
        dynamic={magicka=function()return F.magicka end}}}
local types={Actor=Actor,Potion={records=records},
    NPC={stats={skills={illusion=function()F.skillReads=F.skillReads+1;return {base=F.skill,modified=F.skill}end,
        sneak=function()return {base=100,damage=0,modifier=0,progress=0}end,
        restoration=function()return {base=0}end}}},
    Armor={TYPE={Shield='shield'},objectIsInstance=function()return false end},
    Light={objectIsInstance=function()return false end},
    Player={objectIsInstance=function(o)return o==actor end,
        CONTROL_SWITCH={Controls='controls',Fighting='fighting',Magic='magic'},
        getControlSwitch=function(_,key)return F.switches[key]~=false end}}
I.RequiemActorPerks={isActive=function(id)F.perkReads=F.perkReads+1;return F.flags[id]==true end,
    hasMagicMastery=function()return false end,getArmorCastingPenaltyMultipliers=function()return 0,1 end}
I.RequiemPerks=I.RequiemActorPerks
I.RequiemAlcohol={getState=function()return {spellCostMultiplier=1}end}
I.RequiemLeveling={addSkillUseXp=function(school,amount,source)
    assert(school=='illusion' and source=='maintained-illusion');F.xp=F.xp+amount;F.xpCalls=F.xpCalls+1
end}
I.SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()F.skillUses=F.skillUses+1 end}
I.RequiemSpellNoise={getState=function()return {multiplier=1.5,spellId='fireball',school='destruction'}end,
    emitCast=function()end}
I.RequiemWeaponNoise={getState=function()return {multiplier=2.25,weaponClass='twoHanded',recordId='test'}end}
I.UI={getMode=function()return F.uiMode end}
package.loaded['openmw.types']=types;package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']=actor;package.loaded['openmw.nearby']={items={}}
package.loaded['openmw.util']={};package.loaded['openmw.animation']={}
package.loaded['openmw.input']={ACTION={Use='use',Activate='activate'},
    getBooleanActionValue=function(key)return F.input[key:lower()]==true end,
    registerTriggerHandler=function(key,fn)F.triggers[key]=fn end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
package.loaded['scripts.Requiem.armor_class']={getSkillId=function()return 'lightarmor'end}
package.loaded['scripts.Requiem.armor_weight']={getItemBreakdown=function()return {effectiveWeight=0,skillId='lightarmor'}end,
    getArmorSkillId=function()return 'lightarmor'end}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end,effectMagnitude=function()return 0 end}
for _,id in ipairs({spellId,eyeId,muffleId,blurId})do
    core.magic.spells.records[id]={id=id,cost=0,effects={{id=id..'_selector',duration=balance.illusion.markerDurationSeconds}}}
end

local function source(recordId,activeId,caster)
    local record=assert(records[recordId]or core.magic.spells.records[recordId],recordId)
    local result={id=recordId,activeSpellId=activeId,name=record.name or recordId,
        temporary=records[recordId]~=nil,caster=caster,effects={}}
    for _,effect in ipairs(record.effects)do
        result.effects[#result.effects+1]={id=effect.id,durationLeft=effect.duration>0 and effect.duration or 1,
            magnitude=effect.magnitudeMin or 0}
        if effect.id=='curepoison'then F.cures=F.cures+1 end
    end
    return result
end
local function createScripts(saved)
    I.RequiemStealth=nil
    F.priority=dofile('scripts/Requiem/potion_effect_priority_player.lua')
    assert(F.priority.interfaceName=='RequiemPotionPriority')
    I.RequiemPotionPriority=F.priority.interface
    F.provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
    I.RequiemMaintainedSelfBuff=F.provider.interface
    F.stealth=dofile('scripts/Requiem/stealth_player.lua');I.RequiemStealth=F.stealth.interface
    if saved then
        F.priority.engineHandlers.onLoad(saved.priority);F.provider.engineHandlers.onLoad(saved.provider)
    end
    F.stealth.engineHandlers.onInit()
end
local function fresh(returnId)
    F={rows={},queue={},deltas={},serial=0,magicka={current=0},flags={},skill=0,
        paused=false,dead=false,switches={},input={},triggers={},snapshots={},activeScans=0,
        adds=0,removes=0,modifies=0,xp=0,xpCalls=0,skillUses=0,skillReads=0,perkReads=0,cures=0,
        -- Installed OpenMW0.51 add() is void. Returned-ID support is exercised
        -- only by the explicit supplemental scenarios below.
        returnId=returnId==true}
    actor.controls={sneak=true,movement=0,sideMovement=0};actor.stance=0;actor.selectedSpell=nil
    F.active=setmetatable({}, {__pairs=function()
        F.activeScans=F.activeScans+1
        if not F.iterationOrder then return next,F.rows,nil end
        local ids={};for id in builtinPairs(F.rows)do ids[#ids+1]=id end
        table.sort(ids,function(a,b)
            local ac,bc=a:match('^consumed:')~=nil,b:match('^consumed:')~=nil
            if ac~=bc then return F.iterationOrder=='consumed-first' and ac or F.iterationOrder=='generated-first' and not ac end
            return a<b
        end)
        local index=0
        return function()
            index=index+1;local id=ids[index];if id then return id,F.rows[id]end
        end,F.rows,nil
    end,__index={
        add=function(_,options)
            F.adds=F.adds+1;F.serial=F.serial+1;local id='added:'..F.serial
            if records[options.id]then
                assert(options.stackable==true and options.effects[1]==0 and #options.effects==1)
            else
                assert(options.caster==actor and options.stackable==false)
            end
            assert(options.ignoreReflect and options.ignoreResistances and options.ignoreSpellAbsorption)
            F.queue[#F.queue+1]={kind='add',row=source(options.id,id,options.caster)}
            if F.failAdd then error('modeled add failed after enqueue')end
            if F.returnId then return id end
        end,
        remove=function(_,id)
            if F.failRemove then error('modeled removal failure')end
            F.removes=F.removes+1;F.queue[#F.queue+1]={kind='remove',id=id}
        end,
        isSpellActive=function(_,id)
            for _,row in pairs(F.rows)do if row.id==id then return true end end;return false
        end}})
    assert(F.active.getByActiveSpellId==nil,'unsupported convenience lookup exposed')
    createScripts()
    return F
end
local function flush()
    for _,op in ipairs(F.queue)do
        if op.kind=='add'then F.rows[op.row.activeSpellId]=op.row else F.rows[op.id]=nil end
    end
    F.queue={}
end
local function update(dt)
    F.priority.engineHandlers.onUpdate(dt or 0);F.provider.engineHandlers.onUpdate(dt or 0)
end
local function settle()
    for _=1,4 do update(0);flush()end
end
local function advance(dt)
    if not F.paused then
        for id,row in pairs(F.rows)do
            local alive=false
            for _,effect in ipairs(row.effects)do
                effect.durationLeft=math.max(0,effect.durationLeft-dt)
                alive=alive or effect.durationLeft>0
            end
            if not alive then F.rows[id]=nil end
        end
    end
    update(dt);flush();settle()
end
local function consume(recordId)
    -- Native drinking attributes the raw source to the player. Managed
    -- canonical add() deliberately has neither caster nor item.
    F.serial=F.serial+1;local id='consumed:'..F.serial;F.rows[id]=source(recordId,id,actor);return id
end
local function saved()return {priority=copy(F.priority.engineHandlers.onSave()),provider=copy(F.provider.engineHandlers.onSave())}end
local function reload(data)
    local adds,modifies,xp=F.adds,F.modifies,F.xp
    createScripts(data or saved())
    assert(F.adds==adds and F.modifies==modifies and F.xp==xp,'load replayed native add/delta/XP')
end
local function magnitude(id)return effects:getEffect(id).magnitude end
local function managed(key)return F.priority.engineHandlers.onSave().managed[key]end
local function managedSource(key)local row=managed(key);return row and F.rows[row.activeSpellId]end
local function remaining(key)local row=assert(managedSource(key),key);return row.effects[1].durationLeft end
local function activeCount(recordId)
    local count=0;for _,row in pairs(F.rows)do if row.id==recordId then count=count+1 end end;return count
end
local function potion(tier)
    consume(canonical('invisibility',tier or 'standard'));settle()
    assert(I.RequiemPotionPriority.isEffectActive('invisibility'))
    assert(I.RequiemMaintainedSelfBuff.isConcealed());near(magnitude('chameleon'),74)
end
local function hidden(expected)
    assert(I.RequiemMaintainedSelfBuff.isConcealed()==expected,'managed concealment mismatch')
    local p=F.stealth.interface.getProfile()
    assert(p.invisibilityActive==expected,'shared stealth profile mismatch')
    if expected then
        assert(p.invisibilityCombatCompatible and p.invisibilitySource=='requiem')
        near(p.spellNoiseMultiplier,1.5);near(p.weaponNoiseMultiplier,2.25)
    end
end
local function noPotionCost()
    near(F.magicka.current,0);near(F.xp,0)
    assert(F.xpCalls==0 and F.skillUses==0 and F.skillReads==0,'potion consulted/awarded magic skill')
end
local function foreign(effectId,magnitudeValue)
    F.serial=F.serial+1;local id='foreign:'..F.serial
    F.rows[id]={id='external_'..effectId,activeSpellId=id,caster={},temporary=false,
        effects={{id=effectId,magnitude=magnitudeValue,durationLeft=10000}}}
    return id
end
local function mixed(tier,name)
    local id=name or 'test_crafted_mixture'
    local invis=assert(records[canonical('invisibility',tier)])
    records[id]={id=id,name='actual mixture',weight=invis.weight,model=invis.model,icon=invis.icon,
        isAutocalc=false,value=potionRules.mixtureValue({'invisibility','resistFire','curePoison'},tier),
        effects={copy(invis.effects[1]),copy(records[canonical('resistFire',tier)].effects[1]),
            copy(records[canonical('curePoison','standard')].effects[1])}}
    return id
end

for i,tier in ipairs(catalog.tierOrder)do
    fresh();local p=F.stealth.interface.getProfile();assert(not p.invisibilityActive)
    potion(tier);hidden(true);near(remaining('invisibility'),durations[i]);noPotionCost()
    advance(durations[i]-.25);hidden(true);near(remaining('invisibility'),.25);noPotionCost()
    advance(.25);hidden(false);near(magnitude('chameleon'),0);noPotionCost()
    assert(F.adds==1,'native lifetime/expiry recreated the potion')
end
report('PASS: five actual potion tiers/10,15,20,30,45s; zero Magicka/perks/Illusion XP; shared concealment and unchanged hearing; native expiry')

fresh();potion('standard');advance(2)
local original=managed('invisibility').activeSpellId;local adds=F.adds
consume(canonical('invisibility','cheap'));settle()
assert(managed('invisibility').activeSpellId==original and F.adds==adds);near(remaining('invisibility'),18)
consume(canonical('invisibility','exclusive'));settle()
assert(F.rows[original]==nil and managed('invisibility').tierKey=='exclusive');near(remaining('invisibility'),45)
advance(4);original=managed('invisibility').activeSpellId
consume(canonical('invisibility','exclusive'));settle()
assert(F.rows[original]==nil and managed('invisibility').activeSpellId~=original);near(remaining('invisibility'),45)
assert(activeCount(canonical('invisibility','exclusive'))==1);noPotionCost()
fresh();for _,tier in ipairs({'standard','exclusive','bargain'})do consume(canonical('invisibility',tier))end
settle();assert(managed('invisibility').tierKey=='exclusive' and F.adds==1)
report('PASS: actual weaker consumed/ignored, stronger replacement, equal duration refresh and simultaneous strongest batch')

for _,alias in ipairs({'t_nor_potion_invisibility_c','t_nor_potion_invisibility_q'})do
    fresh();consume(alias);settle()
    local row=assert(replacements.aliases[alias]);assert(managed('invisibility').tierKey==row.tierKey)
    assert(managedSource('invisibility').id==canonical('invisibility',row.tierKey));hidden(true);noPotionCost()
end
fresh();local mix=mixed('standard');local consumed=consume(mix);settle()
assert(F.rows[consumed]==nil and F.cures==1 and F.adds==2)
local resist=managed('resistFire').activeSpellId
assert(not I.RequiemPotionPriority.removeEffect('resistFire'),'bridge removed an unrelated potion')
assert(I.RequiemPotionPriority.removeEffect('invisibility'));settle()
hidden(false);near(magnitude('chameleon'),0)
assert(managed('resistFire').activeSpellId==resist and F.rows[resist] and F.cures==1)
-- An interaction before the ordinary scanner must split the mixture first.
fresh();consume(mix);assert(F.provider.interface.interrupt('interaction'));settle()
assert(not managed('invisibility') and managedSource('resistFire') and F.cures==1)
hidden(false);noPotionCost()
-- Unapproved native/quest/scripted mixtures stay outside managed ownership.
records.native_invis={weight=.777,value=923,mwscript='quest',effects={{id='invisibility',duration=30}}}
records.unowned_mix={weight=records[mix].weight,value=records[mix].value,
    effects={copy(records[mix].effects[1]),{id='quest_custom_effect',duration=30}}}
fresh();local external=consume('native_invis');local unowned=consume('unowned_mix');settle()
assert(F.rows[external] and F.rows[unowned] and F.adds==0 and not I.RequiemPotionPriority.isEffectActive('invisibility'))
assert(not I.RequiemPotionPriority.isEffectActive('not-an-effect'))
report('PASS: actual optional authored aliases; crafted mixture retains independent resistance/instant cure; immediate interrupt splits safely; native/quest effects excluded')

for _,nilReturn in ipairs({false,true})do
    fresh(not nilReturn);potion('quality');advance(3)
    local id=managed('invisibility').activeSpellId;local duration=remaining('invisibility');local writes,adds=F.modifies,F.adds
    reload();settle();assert(managed('invisibility').activeSpellId==id)
    near(remaining('invisibility'),duration);assert(F.modifies==writes and F.adds==adds);hidden(true);noPotionCost()
    -- Native ID rebinding must not refresh duration or insert another source.
    local save=saved();local row=assert(F.rows[id]);F.rows[id]=nil;row.activeSpellId='rebound:current';F.rows[row.activeSpellId]=row
    reload(save);settle();assert(managed('invisibility').activeSpellId==row.activeSpellId)
    near(remaining('invisibility'),duration);assert(F.adds==adds and F.modifies==writes)
    F.paused=true;advance(100);near(remaining('invisibility'),duration);hidden(true);noPotionCost()
    F.paused=false;F.rows[row.activeSpellId]=nil;settle();hidden(false);near(magnitude('chameleon'),0)
end
fresh();potion();local row=assert(managedSource('invisibility'));row.effects[1].durationLeft=0
assert(not I.RequiemPotionPriority.isEffectActive('invisibility'));update(0);near(magnitude('chameleon'),0)
fresh();potion();row=assert(managedSource('invisibility'));row.id='foreign-spoof-record'
assert(not I.RequiemPotionPriority.isEffectActive('invisibility'),'record mismatch accepted')
update(0);assert(not F.provider.interface.isConcealed());near(magnitude('chameleon'),0)
report('PASS: current context reload and returned/nil-ID rebind preserve native lifetime/delta; pause, Dispel, zero remaining and exact record identity gates')

for _,cham in ipairs({0,20,74,75,100})do
    fresh();local external=foreign('chameleon',cham);consume(canonical('invisibility','standard'));settle()
    assert(F.provider.interface.isConcealed());near(magnitude('chameleon'),math.max(cham,74))
    local actual=74-math.min(cham,74);near(F.provider.engineHandlers.onSave().potionMagnitude,actual)
    local modifies,adds=F.modifies,F.adds;reload();settle();assert(F.modifies==modifies and F.adds==adds)
    local p=F.stealth.interface.getProfile();assert(p.invisibilityActive)
    assert(p.invisibilityCombatCompatible==(cham<75),'foreign native hidden diagnosis changed')
    assert(F.provider.interface.interrupt('attack'));settle()
    near(magnitude('chameleon'),cham);assert(F.rows[external]);assert(not F.provider.interface.isConcealed())
end
fresh();local external=foreign('invisibility',1);potion();local modifies=F.modifies
assert(not F.stealth.interface.getProfile().invisibilityCombatCompatible)
assert(F.provider.interface.interrupt('interaction'));settle()
assert(F.rows[external] and magnitude('invisibility')==1);near(magnitude('chameleon'),0)
-- Foreign contributions arrive/expire during the potion; only its own share moves.
fresh();potion();external=foreign('chameleon',30);settle()
near(magnitude('chameleon'),74);near(F.provider.engineHandlers.onSave().potionMagnitude,44)
F.rows[external]=nil;settle();near(magnitude('chameleon'),74);near(F.provider.engineHandlers.onSave().potionMagnitude,74)
report('PASS: shared actual cap74, dynamic foreign gains/expiry, zero own delta, foreign Chameleon/native Invisibility untouched and native-hidden limitation preserved')

for _,order in ipairs({'potion-first','spell-first'})do
    fresh();F.magicka.current=100
    if order=='potion-first'then potion()end
    assert(F.provider.interface.applied(spellId,false));settle()
    if order=='spell-first'then potion()end
    near(magnitude('chameleon'),74)
    local save=saved();near(save.provider.potionMagnitude,0);near(save.provider.states[spellId].magnitude,74)
    local writes=F.modifies;reload(save);settle();assert(F.modifies==writes);hidden(true)
    advance(1);near(F.magicka.current,97);near(F.xp,.1)
    -- Toggle only the maintained spell; potion owns the same74 without a write.
    writes=F.modifies;assert(F.provider.interface.applied(spellId,false));settle()
    assert(F.modifies==writes and not F.provider.interface.isActive(spellId));hidden(true)
    near(F.provider.engineHandlers.onSave().potionMagnitude,74)
    advance(1);near(F.magicka.current,97);near(F.xp,.1)
    assert(F.provider.interface.interrupt('attack'));settle();hidden(false);near(magnitude('chameleon'),0)
end
fresh();F.magicka.current=100;potion('bargain');assert(F.provider.interface.applied(spellId,false));settle()
local writes=F.modifies;advance(10)
assert(not I.RequiemPotionPriority.isEffectActive('invisibility') and F.provider.interface.isActive(spellId))
assert(F.modifies==writes);near(magnitude('chameleon'),74);near(F.magicka.current,70);near(F.xp,1)
fresh();F.magicka.current=100;potion();assert(F.provider.interface.applied(spellId,false));settle()
F.magicka.current=0;update(0);flush();settle()
assert(not F.provider.interface.isActive(spellId));hidden(true);near(magnitude('chameleon'),74);near(F.xp,0)
report('PASS: potion/spell both orders, saved ownership allocation, no double74, spell-only upkeep/XP, toggle and zero-Magicka source transfer without native modifier write')

for _,attempt in ipairs({'use','frame','activate','trigger','hostile-cast'})do
    fresh();F.magicka.current=100;potion();assert(F.provider.interface.applied(spellId,false));settle()
    if attempt=='use'then actor.stance=Actor.STANCE.Weapon;F.provider.engineHandlers.onInputAction('use')
    elseif attempt=='frame'then actor.stance=Actor.STANCE.Weapon;F.input.use=true;F.provider.engineHandlers.onFrame()
    elseif attempt=='activate'then F.provider.engineHandlers.onInputAction('activate')
    elseif attempt=='trigger'then assert(F.triggers.Activate)()
    else assert(F.provider.interface.onCast('requiem_firebolt'))end
    assert(not F.provider.interface.isConcealed() and not F.provider.interface.isActive(spellId))
    settle();assert(not managed('invisibility'));near(magnitude('chameleon'),0)
end
for _,gate in ipairs({'pause','ui','controls','fighting','spell-stance'})do
    fresh();potion();actor.stance=Actor.STANCE.Weapon
    if gate=='pause'then F.paused=true elseif gate=='ui'then F.uiMode='Inventory'
    elseif gate=='controls'then F.switches.controls=false elseif gate=='fighting'then F.switches.fighting=false
    else actor.stance=Actor.STANCE.Spell end
    F.provider.engineHandlers.onInputAction('use');F.input.use=true;F.provider.engineHandlers.onFrame()
    hidden(true);noPotionCost()
end
fresh();potion();assert(not F.provider.interface.onCast(spellId))
assert(F.provider.interface.onCast(eyeId));settle();hidden(false);noPotionCost()
-- Other potion/masking state must survive a shared reveal.
fresh();F.magicka.current=100;consume(mix);settle();local resist=managed('resistFire').activeSpellId
for _,id in ipairs({eyeId,muffleId,blurId})do assert(F.provider.interface.applied(id,false))end;settle()
local before={magnitude('nighteye'),magnitude('requiem_muffle'),magnitude('requiem_blur')}
assert(F.provider.interface.interrupt('interaction'));settle()
assert(F.rows[resist] and managed('resistFire').activeSpellId==resist)
for i,id in ipairs({eyeId,muffleId,blurId})do assert(F.provider.interface.isActive(id));near(magnitude(balance.illusion.spells[id].effectId),before[i])end
near(magnitude('chameleon'),0)
report('PASS: real Use/frame/Activate trigger/hostile-cast interrupts both sources including misses, friendly successful casts reveal, own casts and input gates retain concealment, unrelated potions/masks preserved')

-- A single press can reach both input handlers. The render loop must not
-- renormalize native sources or broadcast unchanged stealth on a held swing.
fresh()
actor.stance=Actor.STANCE.Weapon
F.input.use=true
local publications=#F.snapshots
F.provider.engineHandlers.onInputAction('use')
local scansAfterPress=F.activeScans
for _=1,120 do F.provider.engineHandlers.onFrame() end
assert(F.activeScans==scansAfterPress and #F.snapshots==publications)
-- A newly acquired source still reveals while the same input is down.
potion()
F.provider.engineHandlers.onFrame()
assert(not F.provider.interface.isConcealed())
assert(not F.snapshots[#F.snapshots].invisibilityActive)
-- Release and press again via gamepad with a raw, unnormalized mixture.
F.input.use=false
F.provider.engineHandlers.onFrame()
consume(mix)
F.input.use=true
F.provider.engineHandlers.onFrame()
settle()
assert(not managed('invisibility') and managedSource('resistFire'))
report('PASS: 120 held Use frames with zero repeat active-spell scans or stealth publications; a new source during hold and the next gamepad press both reveal')

-- Interrupt before queued managed add can be iterated, in both native ID modes.
for _,returnsId in ipairs({true,false})do
    fresh(returnsId);consume(mix);F.priority.engineHandlers.onUpdate(0)
    assert(#F.queue>0 and not I.RequiemPotionPriority.isEffectActive('invisibility'))
    assert(F.provider.interface.interrupt('attack'));local save=saved();reload(save)
    flush();settle();assert(not managed('invisibility') and managedSource('resistFire'))
    hidden(false);near(magnitude('chameleon'),0);noPotionCost()
    local adds=F.adds;settle();assert(F.adds==adds,'retired queued potion revived')
end
-- A new consumption while nil-return cancellation is awaiting its native ID
-- may replace it once, but the canceled old source must never be rebound as new.
fresh(false);consume(canonical('invisibility','standard'));F.priority.engineHandlers.onUpdate(0)
assert(F.provider.interface.interrupt('attack'));consume(canonical('invisibility','exclusive'))
F.priority.engineHandlers.onUpdate(0);local save=saved();reload(save);flush();settle()
assert(managed('invisibility').tierKey=='exclusive' and F.adds==2)
assert(activeCount(canonical('invisibility','standard'))==0 and activeCount(canonical('invisibility','exclusive'))==1)
hidden(true);near(magnitude('chameleon'),74)
report('PASS: returned/nil pending managed add is tombstoned across interrupt/load, mixtures retain other effects, canceled source cannot overwrite a later stronger consumption')

-- Both active-list permutations after the native queue commits a canceled
-- generated marker beside a later raw consumption of the same canonical tier.
-- Native IDs are distinct even when records/effects are identical.
for _,order in ipairs({'consumed-first','generated-first'})do
    for _,interruptAgain in ipairs({false,true})do
        fresh();F.iterationOrder=order
        consume(canonical('invisibility','standard'));F.priority.engineHandlers.onUpdate(0)
        assert(F.provider.interface.interrupt('attack'))
        F.serial=F.serial+1
        local incoming=source(canonical('invisibility','standard'),'consumed:'..F.serial,actor)
        F.queue[#F.queue+1]={kind='add',row=incoming}
        reload();flush();F.priority.engineHandlers.onUpdate(0)
        if interruptAgain then assert(F.provider.interface.interrupt('interaction'))end
        settle()
        if interruptAgain then
            assert(not managed('invisibility'));hidden(false);near(magnitude('chameleon'),0)
        else
            assert(managedSource('invisibility'));hidden(true);near(magnitude('chameleon'),74)
            assert(activeCount(canonical('invisibility','standard'))==1)
        end
        assert(F.rows[incoming.activeSpellId]==nil,'raw canonical consumption escaped priority')
        noPotionCost()
    end
end
report('PASS: installed nil-add default and both same-canonical active-list permutations; repeated interrupt cancels all prior accepted consumption without queued revival')

-- Raw drinking is distinguishable from our nil-caster/item generated marker
-- even if a new raw bottle becomes iterable before the old queued add.
for _,order in ipairs({'consumed-first','generated-first'})do
    for _,interruptAgain in ipairs({false,true})do
        fresh();F.iterationOrder=order
        consume(canonical('invisibility','standard'));F.priority.engineHandlers.onUpdate(0)
        assert(F.provider.interface.interrupt('attack'))
        local raw=consume(canonical('invisibility','standard'))
        assert(F.rows[raw].caster==actor)
        F.priority.engineHandlers.onUpdate(0)
        if interruptAgain then assert(F.provider.interface.interrupt('interaction'))end
        reload();flush();settle()
        if interruptAgain then
            assert(not managed('invisibility'));hidden(false);near(magnitude('chameleon'),0)
        else
            local owned=assert(managedSource('invisibility'))
            assert(owned.caster==nil and owned.item==nil and owned.activeSpellId~=raw)
            hidden(true);near(magnitude('chameleon'),74)
        end
        assert(F.rows[raw]==nil);noPotionCost()
    end
end
-- Repeated input in the same native queue window must not forget the mixture's
-- pending resistance ownership and recreate/refresh that unrelated effect.
fresh();consume(mix);F.priority.engineHandlers.onUpdate(0)
local resistanceId
for _,op in ipairs(F.queue)do
    if op.kind=='add' and op.row.id==canonical('resistFire','standard')then resistanceId=op.row.activeSpellId end
end
assert(resistanceId and F.adds==2)
for i=1,5 do assert(F.provider.interface.interrupt(i%2==0 and 'attack' or 'interaction'))end
local save=saved();assert(save.priority.managed.resistFire and save.priority.managed.resistFire.beforeIds)
reload(save);flush();advance(.1)
assert(managed('resistFire').activeSpellId==resistanceId and F.rows[resistanceId])
near(remaining('resistFire'),records[canonical('resistFire','standard')].effects[1].duration-.1)
assert(F.adds==2 and F.cures==1 and not managed('invisibility'))
hidden(false);noPotionCost()
fresh();potion();local proof=assert(managedSource('invisibility'))
proof.caster=actor;assert(not I.RequiemPotionPriority.isEffectActive('invisibility'),'raw-caster marker accepted')
proof.caster=nil;proof.item={};assert(not I.RequiemPotionPriority.isEffectActive('invisibility'),'item marker accepted')
report('PASS: native raw caster versus managed nil-caster/item ownership, early raw arrival/permutations, and repeated pending mixed interrupts preserve exact unrelated identity/lifetime')

for _,failure in ipairs({'native-remove','delta-remove','recap'})do
    fresh();potion();local external
    if failure=='native-remove'then F.failRemove=true
    elseif failure=='delta-remove'then F.failCleanup=true
    else external=foreign('chameleon',30);F.failModify=true end
    if failure=='recap'then update(1)else assert(not F.provider.interface.interrupt('attack'))end
    assert(not F.provider.interface.isConcealed(),'failed cleanup continued concealment')
    local save=saved();assert(save.provider.potionStopping,'failed potion cleanup lost stop ownership')
    local writes,xp=F.modifies,F.xp;reload(save);update(1)
    assert(not F.provider.interface.isConcealed() and F.modifies==writes and F.xp==xp)
    F.failRemove,F.failCleanup,F.failModify=false,false,false;settle()
    assert(not managed('invisibility'));near(magnitude('chameleon'),external and 30 or 0)
    if external then assert(F.rows[external])end
    hidden(false);noPotionCost()
    local adds=F.adds;reload();settle();assert(F.adds==adds,'cleanup retry replayed potion')
end
report('PASS: remove/modifier/recap failures fail closed, preserve exact delta/tombstone ownership through current-load and retry once without revival/XP/resource debit')

for _,reason in ipairs({'death','inactive','disabled'})do
    fresh();potion()
    if reason=='death'then F.dead=true;update(1)
    elseif reason=='inactive'then F.provider.engineHandlers.onInactive()
    else balance.illusion.enabled=false;update(1);balance.illusion.enabled=true end
    flush();settle();assert(not managed('invisibility'));near(magnitude('chameleon'),0);noPotionCost()
end
pairs=builtinPairs;print=report
report('PASS potion invisibility: actual canonical content/priority/maintained/stealth/input, native queued lifetime and current-save ownership; native gameplay remains UNTESTED')
