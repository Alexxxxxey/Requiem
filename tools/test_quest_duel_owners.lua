-- Actual quest-duel actor/global owners under queued mocked OpenMW APIs.
-- This proves exact-session admission, bounded final damage and current-save
-- ownership, not native AI, dialogue ordering or collision presentation.
local report = print
local balance = require('scripts.Requiem.balance_config')
local cfg = assert(balance.questDuels, 'quest duel balance is registered')
local profile = assert(cfg.profiles.garding)
local function near(actual, expected)
    assert(type(actual) == 'number' and math.abs(actual - expected) < 1e-7,
        tostring(actual) .. ' ~= ' .. tostring(expected))
end
local function copy(value)
    if type(value) ~= 'table' or value.__object then return value end
    local result = {}; for key, entry in pairs(value) do result[key] = copy(entry) end
    return result
end
local function read(path)
    local f = assert(io.open(path)); local text = f:read('*a'); f:close(); return text
end
local Vector = {}
Vector.__index = Vector
function Vector:length() return math.sqrt(self.x*self.x + self.y*self.y + self.z*self.z) end
Vector.__sub = function(a,b) return setmetatable({x=a.x-b.x,y=a.y-b.y,z=a.z-b.z},Vector) end
local function vector(x,y,z) return setmetatable({x=x or 0,y=y or 0,z=z or 0},Vector) end

local function fixture()
    local state = {time=0, paused=false, mode=nil, active=nil, serial=0, events={}, native={}, actors={},
        globals={[profile.requestGlobal]=0,[profile.resultGlobal]=0}, localVariables={},
        messages={}, starts={}, stops={}, outcomes={}, storageWrites={}, journalWrites={},
        localResourceWrites=0,globalResourceWrites=0,context=nil,
        spellRecords={},spellAdds={},spellRemoves={},pendingSpellActions={},deferSpellChanges=false}
    state.pendingCombat={};state.deferCombat=false
    local Player, NPC, Creature, Armor, Weapon, Clothing = {}, {}, {}, {}, {}, {}
    local Actor = {EQUIPMENT_SLOT={CarriedRight=16,CarriedLeft=17,Helmet=0,Cuirass=1,
        Greaves=2,Boots=3,LeftPauldron=4,RightPauldron=5,LeftGauntlet=6,RightGauntlet=7,Ammunition=18},
        STANCE={Nothing=0,Weapon=1,Spell=2},stats={dynamic={}}}
    local cell = {id='manor-cell',name=profile.cellName}
    cell.isInSameSpace = function(_,other) return other == cell end
    local function actor(id,kind)
        local a={__object=true,id=id,recordId=kind==Player and 'player' or id,type=kind,
            ATTACK_TYPE={NoAttack=0},
            cell=cell,position=vector(),equipment={},effects={},spells={},book={},packages={},stance=Actor.STANCE.Nothing,
            health={base=100,modified=100,modifier=0,current=100},
            fatigue={base=100,modified=100,modifier=0,current=100},
            magicka={base=100,modified=100,modifier=0,current=100},variables={}}
        a.object=a; a.isValid=function(self) return not self.invalid end
        a.sendEvent=function(self,name,data) state.events[#state.events+1]={actor=self,name=name,data=data} end
        state.actors[#state.actors+1]=a
        return a
    end
    state.player=actor('player-instance',Player)
    state.garding=actor(profile.opponentRecordId,NPC)
    state.other=actor('other-npc',NPC)
    state.creature=actor('spectator-creature',Creature)
    Actor.objectIsInstance=function(a)return a and a.__object == true end
    Player.objectIsInstance=function(a)return a and a.type==Player end
    NPC.objectIsInstance=function(a)return a and (a.type==NPC or a.type==Player) end
    Creature.objectIsInstance=function(a)return a and a.type==Creature end
    Armor.objectIsInstance=function(a)return a and a.armor==true end
    Weapon.objectIsInstance=function(a)return a and a.weapon==true end
    Clothing.objectIsInstance=function(a)return a and a.clothing==true end
    Armor.record=function(a)return a.record or {} end
    Weapon.record=function(a)return a.record or {} end
    Clothing.record=function(a)return a.record or {} end
    NPC.record=function(a)return {id=a.recordId,name=a.recordId} end
    Actor.getEquipment=function(a,slot)if slot~=nil then return a.equipment[slot] end return a.equipment end
    Actor.setEquipment=function(a,equipment)a.equipment=equipment end
    Actor.getStance=function(a)return a.stance end
    Actor.setStance=function(a,stance)a.stance=stance end
    Actor.clearSelectedCastable=function(a)a.selected=nil end
    Player.CONTROL_SWITCH={Magic='magic'}
    Player.getControlSwitch=function(a,key)return a.controls[key] end
    Player.setControlSwitch=function(a,key,value)a.controls[key]=value end
    for _,a in ipairs(state.actors)do
        a.controlValues={magic=true,use=a.ATTACK_TYPE.NoAttack}
        a.controlWrites={}
        -- Native setters mark the whole ActorControls snapshot changed even
        -- when assigning its current value. A plain table hides that side effect.
        a.controls=setmetatable({}, {__index=a.controlValues,__newindex=function(_,key,value)
            a.controlWrites[key]=(a.controlWrites[key] or 0)+1
            a.controlValues[key]=value
        end})
    end
    state.quests={[profile.questId]={stage=profile.questStage}}
    Player.quests=function(a)assert(a==state.player);return state.quests end
    Actor.isDead=function(a)return a.health.current<1 or a.dead==true end
    Actor.isInActorsProcessingRange=function(a)return not a.inactive end
    Actor.isInCombat=function(a)return #a.packages>0 end
    Actor.activeEffects=function(a)return {getEffect=function(_,id)return {magnitude=a.effects[id] or 0} end} end
    Actor.activeSpells=function(a)return a.spells end
    Actor.spells=function(a)
        return setmetatable(a.book,{__index={
            add=function(_,record)
                assert(state.context==a,'spellbook changes must stay actor-local')
                local id=type(record)=='string' and record or record.id
                local resolved=assert(state.spellRecords[id],id)
                if state.deferSpellChanges then
                    state.pendingSpellActions[#state.pendingSpellActions+1]={actor=a,id=id,record=resolved}
                else a.book[id]=resolved end
                state.spellAdds[id]=(state.spellAdds[id]or 0)+1
            end,
            remove=function(_,id)
                assert(state.context==a,'spellbook changes must stay actor-local')
                if state.deferSpellChanges then
                    state.pendingSpellActions[#state.pendingSpellActions+1]={actor=a,id=id}
                else a.book[id]=nil end
                state.spellRemoves[id]=(state.spellRemoves[id]or 0)+1
            end}})
    end
    Actor.getAiSetting=function(a,setting)return a[setting] or 0 end
    Actor.setAiSetting=function(a,setting,value)a[setting]=value end
    for _,key in ipairs({'health','fatigue','magicka'}) do
        Actor.stats.dynamic[key]=function(a)
            -- GObject dynamic stats are readable GLOBAL. Only the matching
            -- actor's LocalScript can write its own current resource value.
            return setmetatable({}, {__index=a[key],__newindex=function(_,field,value)
                if state.context~=a then
                    state.globalResourceWrites=state.globalResourceWrites+1
                    error('GLOBAL/foreign dynamic stat writes are forbidden by OpenMW')
                end
                state.localResourceWrites=state.localResourceWrites+1
                a[key][field]=value
            end})
        end
    end
    local section={get=function(_,key)return state[key] end,getCopy=function(_,key)return copy(state[key]) end,
        set=function(_,key,value)state[key]=value;state.storageWrites[#state.storageWrites+1]={key=key,value=value} end,
        subscribe=function()end,asTable=function()return state end}
    local core={isWorldPaused=function()return state.paused end,
        getSimulationTime=function()return state.time end,getRealTime=function()return state.time end,
        sendGlobalEvent=function(name,data)
            state.events[#state.events+1]={name=name,data=data}
            if name=='RequiemQuestDuelOutcome' then state.outcomes[#state.outcomes+1]=data end
        end,
        i18n=function()return function(key)return key end end,l10n=function()return function(key)return key end end,
        magic={EFFECT_TYPE={},SPELL_TYPE={Spell=0,Ability=1,Blight=2,Disease=3,Curse=4,Power=5},
            spells={records=state.spellRecords}}}
    local storage={globalSection=function(name)assert(name=='RequiemQuestDuels');return section end}
    local types={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Armor=Armor,Weapon=Weapon,
        Clothing=Clothing,Potion={},Ingredient={},Book={}}
    local world={activeActors=state.actors,players={state.player},mwscript={
        getGlobalVariables=function(a)assert(a==state.player);return state.globals end}}
    local interfaces={}
    local function withContext(context,fn,...)
        local prior=state.context;state.context=context
        local result={pcall(fn,...)};state.context=prior
        if not result[1]then error(result[2],0)end
        return unpack(result,2,#result)
    end
    local function wrapOwner(owner,context)
        for _,key in ipairs({'interface','engineHandlers','eventHandlers'})do
            for name,fn in pairs(owner[key] or {})do
                if type(fn)=='function'then
                    owner[key][name]=function(...)return withContext(context,fn,...)end
                end
            end
        end
        return owner
    end
    local function loadOwner(path,selfObject)
        local cache={['openmw.core']=core,['openmw.types']=types,['openmw.self']=selfObject,
            ['openmw.storage']=storage,['openmw.interfaces']=interfaces,
            ['openmw.world']=world,
            ['scripts.Requiem.balance_config']=balance,
            ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
            ['openmw.ui']={showMessage=function(message)state.messages[#state.messages+1]=message end},
            ['openmw.util']={vector3=vector}}
        local function localRequire(name)
            if cache[name]~=nil then return cache[name] end
            if name:sub(1,16)=='scripts.Requiem.' then
                local fn=assert(loadfile(name:gsub('%.','/')..'.lua'))
                setfenv(fn,setmetatable({require=localRequire},{__index=_G}))
                cache[name]=fn();return cache[name]
            end
            return require(name)
        end
        local fn=assert(loadfile(path));setfenv(fn,setmetatable({require=localRequire},{__index=_G}))
        return wrapOwner(withContext(selfObject or 'global',fn),selfObject or 'global')
    end
    for _,a in ipairs(state.actors) do
        local I={Combat={ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged',Magic='magic'}},
            UI={getMode=function()return state.mode end}}
        I.AI={getActivePackage=function()
            for i=#a.packages,1,-1 do if a.packages[i].type=='Combat' then return a.packages[i]end end
            return a.packages[1]
        end,filterPackages=function(predicate)
            local kept={};for _,p in ipairs(a.packages)do if predicate(p)then kept[#kept+1]=p end end
            a.packages=kept
        end,startPackage=function(p)
            if state.deferCombat then state.pendingCombat[#state.pendingCombat+1]={actor=a,package=p}
            else a.packages[#a.packages+1]=p end
            state.starts[#state.starts+1]=p
        end}
        interfaces=I
        a.owner=loadOwner('scripts/Requiem/quest_duel_actor.lua',a)
        I[a.owner.interfaceName]=a.owner.interface
        a.I=I
    end
    state.useHandlers={}
    interfaces={ItemUsage={addHandlerForType=function(kind,handler)state.useHandlers[kind]=handler end}}
    state.global=loadOwner('scripts/Requiem/quest_duel_global.lua')
    state.types=types;state.loadOwner=loadOwner;state.withContext=withContext
    state.spellTypes=core.magic.SPELL_TYPE
    function state.addSpell(a,id,kind)
        local record={id=id,type=kind,effects={}}
        state.spellRecords[id]=record;a.book[id]=record
    end
    function state.flushSpellChanges()
        for _,action in ipairs(state.pendingSpellActions)do action.actor.book[action.id]=action.record end
        state.pendingSpellActions={}
    end
    function state.flush()
        local count=0
        while #state.events>0 do
            count=count+1;assert(count<1000,'duel event loop')
            local event=table.remove(state.events,1)
            local handlers=event.actor and event.actor.owner.eventHandlers or state.global.eventHandlers
            if handlers and handlers[event.name]then handlers[event.name](event.data)end
        end
    end
    function state.step(dt)
        state.time=state.time+(dt or cfg.checkIntervalSeconds)
        state.global.engineHandlers.onUpdate(dt or cfg.checkIntervalSeconds)
        for _,a in ipairs(state.actors)do
            if not a.inactive and a.owner.engineHandlers.onUpdate then a.owner.engineHandlers.onUpdate(dt or cfg.checkIntervalSeconds) end
        end
        state.flush()
    end
    function state.start()
        state.globals[profile.requestGlobal]=1
        state.step();state.step()
        assert(state.active and state.active.status=='active','native request must reach active after exact participants acknowledge')
        return state.active.token
    end
    function state.commitCombat()
        for _,pending in ipairs(state.pendingCombat)do
            pending.actor.packages[#pending.actor.packages+1]=pending.package
        end
        state.pendingCombat={}
    end
    function state.bridge()
        local result=state.globals[profile.resultGlobal]
        if result==1 and state.quests[profile.questId].stage==profile.questStage then
            state.quests[profile.questId].stage=profile.winStage
            state.journalWrites[#state.journalWrites+1]=profile.winStage
        end
        state.globals[profile.resultGlobal]=0
        state.step()
    end
    function state.contact(victim,attacker,health,source,weapon)
        return {attacker=attacker,sourceType=source or 'melee',weapon=weapon,
            successful=true,damage={health=health or 25,fatigue=0,magicka=0}}
    end
    function state.resolve(victim,hit)
        local allowed=victim.owner.interface.beforeHit(hit)
        if allowed~=false then
            victim.owner.interface.onResolvedDamage(hit)
            state.native[#state.native+1]={victim=victim,damage=copy(hit.damage),successful=hit.successful}
        end
        return allowed
    end
    function state.commit()
        for _,hit in ipairs(state.native) do
            if hit.successful then
                for key,value in pairs(hit.damage) do hit.victim[key].current=hit.victim[key].current-value end
            end
        end
        state.native={}
    end
    return state
end

-- Assertions below use the production session representation. Each new local
-- owner must read the same saved GLOBAL authority, not accept caller flags.
do
    local f=fixture()
    local hit=f.contact(f.garding,f.player,200)
    assert(f.resolve(f.garding,hit)~=false);near(hit.damage.health,200)
    assert(f.active==nil and #f.outcomes==0)
    assert(f.player.controls.magic and f.garding.controls.magic)
    local token=f.start()
    assert(type(token)=='string' and #token>0)
    assert(not f.player.controls.magic and f.garding.controls.magic)
    assert(#f.starts==1 and f.starts[1].target==f.player)
    assert(f.other.owner.interface.beforeHit(f.contact(f.other,{id='spectator'},20)))
    assert(f.other.owner.interface.checkEquipment({[1]={armor=true}}),
        'unrelated actors retain ordinary armor and attacks')
    f.player.owner.engineHandlers.onUpdate(.01);f.garding.owner.engineHandlers.onUpdate(.01);f.flush()
    assert(#f.starts==1,'polling cannot restart or stack Combat packages')
    f.global.eventHandlers.RequiemQuestDuelOutcome({actor=f.other,token=token,outcome='win',healthBefore=100,projectedHealth=1})
    f.global.eventHandlers.RequiemQuestDuelOutcome({actor=f.garding,token=token..'-stale',outcome='win',healthBefore=100,projectedHealth=1})
    f.global.eventHandlers.RequiemQuestDuelOutcome({actor=f.player,token=token,outcome='win',healthBefore=100,projectedHealth=1})
    assert(f.active.status=='active' and f.globals[profile.resultGlobal]==0,
        'wrong object, old token and reversed participant role must be rejected')
end

for _,victimKey in ipairs({'player','garding'}) do
    local f=fixture();local token=f.start()
    local victim=f[victimKey];local attacker=victim==f.player and f.garding or f.player
    local first=f.contact(victim,attacker,25)
    assert(f.resolve(victim,first));near(first.damage.health,25)
    -- _onHit queues the action. The next contact still observes 100 Health.
    near(victim.health.current,100)
    local second=f.contact(victim,attacker,10000)
    assert(f.resolve(victim,second));near(second.damage.health,74)
    near(second.damage.fatigue,0);near(second.damage.magicka,0)
    assert(#f.outcomes==1 and f.outcomes[1].token==token)
    assert(f.outcomes[1].outcome==(victimKey=='garding' and 'win' or 'loss'))
    local third=f.contact(victim,attacker,10000)
    assert(f.resolve(victim,third)==false,'local terminal prevents queued post-surrender hits')
    f.commit();near(victim.health.current,profile.minimumHealth)
    f.flush()
    f.step()
    assert(f.active.status=='ending')
    assert(#f.garding.packages==0,'ending only removes the exact opponent Combat package')
    f.global.eventHandlers.RequiemQuestDuelOutcome(f.outcomes[1])
    assert(#f.outcomes==1)
    f.bridge()
    assert(f.active==nil and f.player.controls.magic)
    if victimKey=='garding' then
        assert(#f.journalWrites==1 and f.quests[profile.questId].stage==profile.winStage)
        f.bridge();assert(#f.journalWrites==1)
    else
        assert(#f.journalWrites==0 and f.quests[profile.questId].stage==profile.questStage)
        f.player.health.current=100
        local retry=f.start();assert(retry~=token,'retry has a fresh authoritative identity')
    end
end

do
    local f=fixture();f.start()
    local below=f.contact(f.garding,f.player,79)
    assert(f.resolve(f.garding,below));assert(#f.outcomes==0)
    local exact=f.contact(f.garding,f.player,1)
    assert(f.resolve(f.garding,exact));assert(#f.outcomes==1,
        'surrender threshold includes the configured exact percentage')
    f.commit();near(f.garding.health.current,20)
end

do
    local savedFloor,savedRatio=profile.minimumHealth,profile.surrenderHealthRatio
    profile.minimumHealth=7
    local f=fixture();f.start()
    local hit=f.contact(f.garding,f.player,10000)
    assert(f.resolve(f.garding,hit));near(hit.damage.health,93)
    f.commit();near(f.garding.health.current,7)
    profile.minimumHealth=savedFloor;profile.surrenderHealthRatio=.35
    f=fixture();f.start()
    hit=f.contact(f.garding,f.player,65)
    assert(f.resolve(f.garding,hit) and #f.outcomes==1)
    f.commit();near(f.garding.health.current,35)
    profile.surrenderHealthRatio=savedRatio
end

do
    local f=fixture();f.start()
    local hit=f.contact(f.garding,f.player,10000)
    assert(f.resolve(f.garding,hit));f.flush()
    f.step()
    assert(f.globals[profile.resultGlobal]==0 and f.active.status=='active',
        'predicted LOCAL loss alone must not award victory before queued native Health settles')
    f.commit();f.step()
    assert(f.globals[profile.resultGlobal]==1 and f.active.status=='ending')
    f.bridge();assert(#f.journalWrites==1)
end

do
    local f=fixture();f.start()
    local hit=f.contact(f.garding,f.player,80)
    assert(f.resolve(f.garding,hit));f.flush();f.commit()
    f.garding.health.current=f.garding.health.current+100*cfg.outcomeHealthToleranceRatio*.5
    f.step()
    assert(f.globals[profile.resultGlobal]==1,
        'small allowed natural regeneration after an exact-boundary native hit must not strand the bout')
    f=fixture();f.start()
    hit=f.contact(f.garding,f.player,80)
    assert(f.resolve(f.garding,hit));f.flush()
    -- Simulate a later native veto: the forecast must not become a win and
    -- must not strand the locally terminal fighter in an endless active bout.
    f.native={};f.step(cfg.outcomeTimeoutSeconds+cfg.checkIntervalSeconds)
    assert(f.globals[profile.resultGlobal]==3 and #f.journalWrites==0,
        'unconfirmed native Health settlement must expire through the central timeout')
end

for _,case in ipairs({{kind='weapon',item={weapon=true},slot=16},
    {kind='armor',item={armor=true},slot=1},
    {kind='enchanted',item={clothing=true,record={enchant='magic-shirt'}},slot=8}})do
    local f=fixture();f.start()
    f.player.equipment[case.slot]=case.item
    assert(f.player.owner.interface.checkEquipment(f.player.equipment)==false,
        case.kind..' must be forbidden after admission')
    f.flush();assert(f.active.status=='ending' and f.globals[profile.resultGlobal]==3)
    f.bridge();assert(f.quests[profile.questId].stage==profile.questStage and #f.journalWrites==0)
end
for _,kind in ipairs({'melee-weapon','ammo','ranged','magic','foreign'})do
    local f=fixture();f.start()
    local hit=f.contact(f.garding,kind=='foreign' and f.other or f.player,1000,
        kind=='ranged' and 'ranged' or kind=='magic' and 'magic' or 'melee')
    if kind=='melee-weapon'then hit.weapon={weapon=true}end
    if kind=='ammo'then hit.ammo={weapon=true}end
    assert(f.resolve(f.garding,hit)==false,kind..' must not enter the normal damage/effect chain')
    assert(#f.native==0)
    f.flush();assert(f.globals[profile.resultGlobal]==3)
end

do
    local f=fixture()
    f.player.equipment[1]={armor=true}
    f.globals[profile.requestGlobal]=1;f.step();assert(f.active==nil)
    f.player.equipment={};f.player.spells={{id='some-precast-buff',temporary=true}}
    f.globals[profile.requestGlobal]=1;f.step();assert(f.active==nil)
    f.player.spells={};f.player.health.current=20
    f.globals[profile.requestGlobal]=1;f.step();assert(f.active==nil)
    f.player.health.current=100
    f.player.equipment[8]={clothing=true,record={enchant=''}}
    f.player.equipment[18]={weapon=true}
    f.start()
    assert(f.active.status=='active','plain clothing and unused ammunition may stay equipped')
    f.paused=true;f.player.equipment[1]={armor=true};f.step(5)
    assert(f.active.status=='active','paused updates do not mutate duel state')
    f.paused=false;f.step();assert(f.active.status=='ending')
end

for _,phase in ipairs({'preparing','active','ending'})do
    local f=fixture()
    if phase=='preparing'then
        f.globals[profile.requestGlobal]=1;f.step()
    else
        f.start()
        if phase=='ending'then
            local hit=f.contact(f.garding,f.player,10000);f.resolve(f.garding,hit);f.commit();f.flush()
            f.step()
        end
    end
    assert(f.active.status==phase)
    local globalSave=copy(f.global.engineHandlers.onSave())
    local actorSaves={}
    for _,a in ipairs(f.actors)do actorSaves[a.id]=copy(a.owner.engineHandlers.onSave())end
    f.global.engineHandlers.onLoad(globalSave)
    for _,a in ipairs(f.actors)do a.owner.engineHandlers.onLoad(actorSaves[a.id])end
    f.step();f.step()
    assert(f.active and f.active.token==globalSave.session.token)
    if phase=='preparing'then assert(f.active.status=='active')end
    if phase=='ending'then
        f.bridge();assert(#f.journalWrites==1)
    else
        assert(f.active.status=='active' and not f.player.controls.magic)
        local combatCount=0
        for _,package in ipairs(f.garding.packages)do
            if package.type=='Combat' and package.target==f.player then combatCount=combatCount+1 end
        end
        assert(combatCount==1,'current-load readiness must not stack a saved opponent Combat package')
    end
end

do
    local f=fixture()
    f.globals[profile.requestGlobal]=1
    f.global.engineHandlers.onUpdate(cfg.checkIntervalSeconds)
    assert(f.active.status=='preparing')
    local before=f.contact(f.garding,f.player,1000)
    assert(f.resolve(f.garding,before)==false and #f.native==0,
        'neither fighter may damage the other before readiness handshakes')
    f.global.engineHandlers.onUpdate(cfg.handshakeTimeoutSeconds+cfg.checkIntervalSeconds)
    assert(f.active.status=='ending' and f.globals[profile.resultGlobal]==3,
        'unacknowledged preparation must terminate within central timeout')
end

do
    local f=fixture();f.start()
    f.player.cell={name='elsewhere'};f.step()
    assert(f.globals[profile.resultGlobal]==3 and #f.journalWrites==0,
        'leaving the configured duel location cancels instead of awarding quest progress')
end

for _,spectator in ipairs({'other','creature'})do
    local f=fixture();f.start()
    local hit=f.contact(f[spectator],f.player,10000)
    assert(f.resolve(f[spectator],hit)==false and #f.native==0,
        'an active participant cannot harm an unrelated spectator during the bout')
    f.flush();assert(f.globals[profile.resultGlobal]==3)
end

do
    local f=fixture();local token=f.start()
    f.garding.packages[#f.garding.packages+1]={type='Wander'}
    f.player.owner.engineHandlers.onInactive();f.flush();f.step()
    assert(f.globals[profile.resultGlobal]==3 and #f.journalWrites==0)
    assert(#f.garding.packages==1 and f.garding.packages[1].type=='Wander')
    f.bridge();assert(f.active==nil)
    f.player.owner.engineHandlers.onConsume();f.flush()
    assert(f.globals[profile.resultGlobal]==0,'out-of-duel consumables do not open sessions')
    f.start();f.player.owner.engineHandlers.onConsume();f.flush()
    assert(f.globals[profile.resultGlobal]==3)
    f.bridge()
    f.global.eventHandlers.RequiemQuestDuelViolation({actor=f.player,token=token,reason='stale'})
    assert(f.active==nil)
end

do
    local f=fixture()
    local ok=pcall(function()
        f.withContext('global',function()f.types.Actor.stats.dynamic.health(f.garding).current=50 end)
    end)
    assert(not ok and f.globalResourceWrites==1,
        'fixture must enforce the actual read-only GObject dynamic-stat API')
    near(f.garding.health.current,100)
    f.withContext(f.garding,function()f.types.Actor.stats.dynamic.health(f.garding).current=80 end)
    near(f.garding.health.current,80);assert(f.localResourceWrites==1)
end

for _,maximum in ipairs({100,60})do
    local f=fixture();f.garding.health.current=80
    local token=f.start()
    local hit=f.contact(f.garding,f.player,30)
    assert(f.resolve(f.garding,hit));f.commit();near(f.garding.health.current,50)
    -- Leave the manor and unload Garding before the failed bout is acknowledged
    -- by native dialogue. GLOBAL may retain an owed reset, never write his HP.
    f.garding.inactive=true;f.garding.owner.engineHandlers.onInactive()
    f.player.cell={name='elsewhere'};f.flush();f.step()
    assert(f.globals[profile.resultGlobal]==3)
    assert(f.resets[f.garding.id].token==token and f.resets[f.garding.id].health==80)
    near(f.garding.health.current,50)
    f.bridge()
    assert(f.active==nil and f.resets[f.garding.id],
        'failed-bout reset must outlive native result acknowledgement and cell unload')
    local globalSave=copy(f.global.engineHandlers.onSave())
    assert(globalSave.pendingResets[f.garding.id].actor==f.garding)
    local actorSave=copy(f.garding.owner.engineHandlers.onSave())
    f.global.engineHandlers.onLoad(globalSave);f.garding.owner.engineHandlers.onLoad(actorSave)
    f.step();near(f.garding.health.current,50)
    assert(f.resets[f.garding.id] and f.globalResourceWrites==0)
    f.global.eventHandlers.RequiemQuestDuelResetDone({actor=f.other,token=token})
    f.global.eventHandlers.RequiemQuestDuelResetDone({actor=f.garding,token=token..'-stale'})
    assert(f.resets[f.garding.id],'wrong actor or stale token must not discharge owed health restoration')
    f.global.eventHandlers.RequiemQuestDuelResetDone({actor=f.garding,token=token})
    assert(f.resets[f.garding.id],
        'even the right actor/token acknowledgment must wait for observed native Health restoration')
    -- Re-enter before the NPC's first update. A wounded champion cannot be
    -- enrolled again until his own LocalScript has restored and acknowledged.
    f.player.cell=f.garding.cell;f.garding.inactive=false
    f.garding.health.base=maximum;f.garding.health.modified=maximum
    f.globals[profile.requestGlobal]=1
    f.global.engineHandlers.onUpdate(cfg.checkIntervalSeconds)
    assert(f.active==nil and f.resets[f.garding.id])
    near(f.garding.health.current,50)
    f.garding.owner.engineHandlers.onUpdate(cfg.checkIntervalSeconds)
    near(f.garding.health.current,math.min(80,maximum))
    assert(f.localResourceWrites==1 and f.globalResourceWrites==0)
    f.globals[profile.requestGlobal]=1
    f.global.engineHandlers.onUpdate(cfg.checkIntervalSeconds)
    assert(f.active==nil,'restored Health alone cannot substitute for the exact pending-reset acknowledgment')
    f.flush();assert(not f.resets[f.garding.id])
    local retry=f.start();assert(retry~=token)
    local saved=f.global.engineHandlers.onSave()
    near(saved.session.opponentStartHealth,math.min(80,maximum))
end

do
    local f=fixture();local S=f.spellTypes
    f.addSpell(f.garding,'autocalc-heal',S.Spell)
    f.addSpell(f.garding,'npc-power',S.Power)
    for _,kind in ipairs({'Ability','Disease','Blight','Curse'})do
        f.addSpell(f.garding,'keep-'..kind,S[kind])
    end
    f.addSpell(f.player,'player-spell',S.Spell);f.addSpell(f.player,'player-power',S.Power)
    f.addSpell(f.other,'other-spell',S.Spell);f.addSpell(f.other,'other-power',S.Power)
    f.start()
    assert(not f.garding.book['autocalc-heal'] and not f.garding.book['npc-power'],
        'NPC native autocalculated Spell and Power must be sealed before Combat')
    assert(f.player.book['player-spell'] and f.player.book['player-power'],
        'player spellbook remains unchanged under the separate native-control magic lock')
    assert(f.other.book['other-spell'] and f.other.book['other-power'],
        'unenrolled NPC spellbooks remain unchanged')
    for _,kind in ipairs({'Ability','Disease','Blight','Curse'})do
        assert(f.garding.book['keep-'..kind],kind..' must survive duel sealing')
    end
    f.addSpell(f.garding,'external-new-spell',S.Spell)
    f.step();assert(not f.garding.book['external-new-spell'],
        'a castable added during active combat must also be sealed')
    local globalSave=copy(f.global.engineHandlers.onSave())
    local saved=copy(f.garding.owner.engineHandlers.onSave())
    local playerSave=copy(f.player.owner.engineHandlers.onSave())
    for _,id in ipairs({'autocalc-heal','npc-power','external-new-spell'})do
        assert(saved.sealedSpells[id] and f.spellRemoves[id]==1)
    end
    f.global.engineHandlers.onLoad(globalSave);f.garding.owner.engineHandlers.onLoad(saved)
    f.player.owner.engineHandlers.onLoad(playerSave)
    f.step();f.step()
    assert(f.active.status=='active' and not f.garding.book['autocalc-heal'])
    f.player.owner.engineHandlers.onConsume();f.flush();f.step()
    for _,id in ipairs({'autocalc-heal','npc-power','external-new-spell'})do
        assert(f.garding.book[id] and f.spellAdds[id]==1,
            'ending must restore exactly the castable IDs this owner removed: '..id)
    end
    f.step();f.bridge();f.step()
    for _,id in ipairs({'autocalc-heal','npc-power','external-new-spell'})do
        assert(f.spellAdds[id]==1,'restoration must be idempotent after ending/current load')
    end
    assert(next(f.garding.owner.engineHandlers.onSave().sealedSpells)==nil)
end

do
    local f=fixture();local S=f.spellTypes
    f.addSpell(f.garding,'queued-autocalc',S.Spell)
    f.addSpell(f.garding,'queued-power',S.Power)
    f.addSpell(f.garding,'queued-ability',S.Ability)
    f.deferSpellChanges=true
    f.globals[profile.requestGlobal]=1;f.step();f.step()
    assert(f.active.status=='preparing' and #f.starts==0,
        'readiness cannot rely on queued spellbook removal before native castables disappear')
    f.flushSpellChanges();f.step();f.step()
    assert(f.active.status=='active' and #f.starts==1 and f.garding.book['queued-ability'])
    -- Leaving unloads the caster while restoration is still queued. Its saved
    -- exact ownership set must survive until reactivation confirms restoration.
    f.garding.owner.engineHandlers.onInactive();f.garding.inactive=true;f.flush()
    local saved=copy(f.garding.owner.engineHandlers.onSave())
    assert(saved.sealedSpells['queued-autocalc'] and saved.sealedSpells['queued-power'])
    assert(not f.garding.book['queued-autocalc'] and #f.pendingSpellActions>0)
    local globalSave=copy(f.global.engineHandlers.onSave())
    f.global.engineHandlers.onLoad(globalSave);f.garding.owner.engineHandlers.onLoad(saved)
    f.flushSpellChanges();f.garding.inactive=false;f.step();f.bridge();f.step()
    assert(f.garding.book['queued-autocalc'] and f.garding.book['queued-power']
        and f.garding.book['queued-ability'])
    assert(next(f.garding.owner.engineHandlers.onSave().sealedSpells)==nil,
        'current-load/exit cleanup must retire only confirmed restored ownership')
end

-- Exercise the real registration, Requiem's final boundary, installed native
-- difficulty formula and native onHit tail. Only armor math is a counted scale.
do
    local f=fixture();f.start()
    local victim,attacker=f.player,f.garding
    local source=read('scripts/Requiem/combat.lua')
    local nativePath=(os.getenv('REQUIEM_OPENMW_RESOURCES') or '/Applications/OpenMW.app/Contents/Resources/resources')
        ..'/vfs-mw/scripts/omw/combat/local.lua'
    local native=read(nativePath)
    local function between(text,first,last)
        local a=assert(text:find(first,1,true),first)
        return text:sub(a,assert(text:find(last,a+#first,true),last)-1)
    end
    local function compile(code,result,env)
        local fn=assert(loadstring(code..'\nreturn '..result))
        setfenv(fn,setmetatable(env,{__index=_G}));return fn()
    end
    local Combat=victim.I.Combat
    local calls={armor=0,difficulty=0,effects=0,commit=0}
    local core={getGMST=function(id)assert(id=='fDifficultyMult');return 5 end,
        getGameDifficulty=function()return 100 end,sound={playSound3d=function()end}}
    local baseDifficulty=compile(between(native,'local function adjustDamageForDifficulty(attack, defendant)',
        'local function spawnBloodEffect'), 'adjustDamageForDifficulty',{
        Player=f.types.Player,core=core,
        getDamage=function(a,k)return a.damage[k] or 0 end,
        setDamage=function(a,k,value)a.damage[k]=value end})
    local finalEnv={interface={},self=victim,I=victim.I,baseCombat={
        adjustDamageForDifficulty=function(attack,defendant)
            calls.difficulty=calls.difficulty+1;baseDifficulty(attack,defendant or victim)
        end},require=function(name)
            if name=='scripts.Requiem.elemental_hit_delivery'then return {isResolvedElemental=function()return false end}end
            if name=='scripts.Requiem.animal_combat'then return {resolved=function()end}end
            error('unexpected final boundary dependency '..name)
        end}
    Combat.adjustDamageForDifficulty=compile(between(source,'interface.adjustDamageForDifficulty = function',
        'function interface._onDurabilityReequipBroken'),'interface.adjustDamageForDifficulty',finalEnv)
    Combat.applyArmor=function(attack)
        calls.armor=calls.armor+1;attack.damage.health=attack.damage.health*.5
    end
    Combat.spawnBloodEffect=function()end
    f.types.Actor._onHit=function(_,attack)
        calls.commit=calls.commit+1
        f.native[#f.native+1]={victim=victim,damage=copy(attack.damage),successful=attack.successful}
    end
    local nativeTail=compile(assert(native:match('(local function onHit%b().-)\nI.Combat.addOnHitHandler')),
        'onHit',{Actor=f.types.Actor,Player=f.types.Player,I=victim.I,self=victim,core=core,
            godMode=function()return false end,getDamage=function(a,k)return a.damage[k] or 0 end})
    local handlers={function()calls.effects=calls.effects+1 end}
    Combat.addOnHitHandler=function(handler)handlers[#handlers+1]=handler end
    local registration=between(source,'-- Registered last: OpenMW runs later handlers first.',
        'if I.SkillProgression and I.SkillProgression.addSkillUsedHandler then')
    compile(registration,'true',{I=victim.I})
    assert(#handlers==2)
    local registrationEnd=assert(source:find('if I.SkillProgression and I.SkillProgression.addSkillUsedHandler then',1,true))
    assert(not source:sub(registrationEnd):find('I.Combat.addOnHitHandler(',1,true),
        'the duel veto must remain the final registered victim handler')
    local function dispatch(attack)
        for index=#handlers,1,-1 do if handlers[index](attack)==false then return false end end
        nativeTail(attack);return true
    end
    -- 50 * .5 armor * 6 actual native difficulty = 150. The final guard must
    -- cap this to 99 rather than cap first and then allow lethal difficulty.
    local hit=f.contact(victim,attacker,50)
    assert(dispatch(hit));near(hit.damage.health,99)
    assert(calls.armor==1 and calls.difficulty==1 and calls.effects==1 and calls.commit==1)
    near(victim.health.current,100)
    assert(dispatch(f.contact(victim,attacker,10000))==false)
    assert(calls.effects==1 and calls.commit==1,'post-surrender attack reached an effect owner or _onHit')
    f.commit();near(victim.health.current,1)
    f.flush();f.step();assert(f.globals[profile.resultGlobal]==2)
    f.bridge()
    f.player.health.current=100;f.start()
    local armed=f.contact(victim,attacker,10000,'melee',{weapon=true})
    assert(dispatch(armed)==false)
    assert(calls.effects==1 and calls.armor==1 and calls.commit==1,
        'an illegal weapon hit reached effects, armor or queued native damage')
end

-- A missing native script acknowledgment must not permanently lock controls
-- or silently award the quest. Its failed finish retains the champion reset.
do
    local f=fixture();f.start()
    assert(f.resolve(f.garding,f.contact(f.garding,f.player,10000)))
    f.commit();f.flush();f.step()
    assert(f.active.status=='ending' and f.globals[profile.resultGlobal]==1)
    f.step(cfg.endingTimeoutSeconds+cfg.checkIntervalSeconds)
    assert(f.active==nil and f.player.controls.magic)
    assert(f.globals[profile.resultGlobal]==0 and #f.journalWrites==0)
    assert(f.quests[profile.questId].stage==profile.questStage)
    f.step();near(f.garding.health.current,100)
    f.start()
end

-- Dialogue is deliberately UNPAUSED. Neither readiness nor combat may advance
-- until the PLAYER can act; elapsed reading time is not a handshake failure.
do
    local f=fixture();f.mode='Dialogue'
    f.globals[profile.requestGlobal]=1;f.step()
    assert(f.active.status=='preparing')
    for _=1,3 do f.step(cfg.handshakeTimeoutSeconds+1)end
    assert(f.active.status=='preparing' and #f.starts==0 and #f.outcomes==0)
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
    near(f.player.health.current,100)
    f.mode=nil;f.step();f.step()
    assert(f.active.status=='active' and #f.garding.packages==1)
end

for _,mode in ipairs({'Dialogue','Interface'})do
    local f=fixture();f.start();f.mode=mode
    -- The player-local veto closes the first frame before the GLOBAL event.
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
    f.flush();f.step()
    assert(f.active.suspended and #f.garding.packages==0)
    assert(f.resolve(f.garding,f.contact(f.garding,f.player,10000))==false)
    f.mode=nil;f.step();f.step()
    assert(not f.active.suspended and #f.garding.packages==1 and #f.starts==2)
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10)))
    f.commit();near(f.player.health.current,90)
end

-- Native StopCombat/result acknowledgment may precede an old animation Hit.
-- Keep pair-specific peace beyond the announcement and active-session clear.
for _,loser in ipairs({'player','garding'})do
    local f=fixture();f.start()
    local victim,attacker=f[loser],loser=='player' and f.garding or f.player
    assert(f.resolve(victim,f.contact(victim,attacker,10000)))
    f.commit();f.flush();f.step();f.bridge()
    assert(f.active==nil and f.ceasefire and f.player.controls.magic)
    for _=1,3 do
        f.garding.packages={{type='Combat',target=f.player}}
        assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
        assert(f.resolve(f.garding,f.contact(f.garding,f.player,10000))==false)
        f.step();assert(#f.garding.packages==0)
    end
    -- Even a packet already inside the stock final tail cannot bypass peace.
    local hit=f.contact(f.player,f.garding,10000)
    f.player.owner.interface.onResolvedDamage(hit);near(hit.damage.health,0)
    local saved=copy(f.global.engineHandlers.onSave())
    f.global.engineHandlers.onLoad(saved)
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
    assert(f.resolve(f.other,f.contact(f.other,f.player,10)))
    f.commit();near(f.other.health.current,90)
    f.player.cell={name='elsewhere'};f.step();assert(f.ceasefire==nil)
end

-- Ceasefire is a hit/package rule, not a perpetual NPC input controller.
-- Assigning NoAttack every idle frame replays stale native movement/rotation.
for _,loser in ipairs({'player','garding'})do
    local f=fixture();f.start()
    local victim,attacker=f[loser],loser=='player' and f.garding or f.player
    assert(f.resolve(victim,f.contact(victim,attacker,10000)))
    f.commit();f.flush();f.step();f.bridge();f.step()
    assert(f.active==nil and f.ceasefire)
    local wander={type='Wander',distance=100}
    f.garding.packages={wander}
    local guardLowers=0
    f.garding.I.RequiemGuard={lowerGuard=function()guardLowers=guardLowers+1 end}
    local writes=f.garding.controlWrites.use
    f.garding.controlValues.movement=.6;f.garding.controlValues.yawChange=.25
    for _=1,12 do f.step(.01)end
    assert(f.garding.controlWrites.use==writes and guardLowers==0,
        'peaceful native Wander/turning must receive no duel control writes or Guard resets')
    assert(f.garding.packages[1]==wander and #f.garding.packages==1)
    assert(f.garding.controls.movement==.6 and f.garding.controls.yawChange==.25)
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false,
        'quiet idle must retain the late-hit veto')

    -- An actually restarted partner Combat is still removed and canceled once.
    f.garding.packages[#f.garding.packages+1]={type='Combat',target=f.player}
    f.step()
    assert(#f.garding.packages==1 and f.garding.packages[1]==wander)
    assert(f.garding.controlWrites.use==writes+1 and guardLowers==1)
    writes=f.garding.controlWrites.use
    f.step();assert(f.garding.controlWrites.use==writes and guardLowers==1)

    -- A dormant partner package must not cancel a different active fight.
    local otherCombat={type='Combat',target=f.other}
    f.garding.packages={wander,{type='Combat',target=f.player},otherCombat}
    f.garding.controlValues.use=1
    f.step()
    assert(#f.garding.packages==2 and f.garding.packages[2]==otherCombat)
    assert(f.garding.controls.use==1 and f.garding.controlWrites.use==writes and guardLowers==1,
        'ceasefire must not override attacks or Guard against a different actor')

    local globalSave=copy(f.global.engineHandlers.onSave())
    local actorSave=copy(f.garding.owner.engineHandlers.onSave())
    f.global.engineHandlers.onLoad(globalSave);f.garding.owner.engineHandlers.onLoad(actorSave)
    f.garding.packages={wander};f.step();f.step()
    assert(f.garding.controlWrites.use==writes and guardLowers==1,
        'loading a settled ceasefire cannot reintroduce idle input writes')
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
end

-- Post-result grace protects queued punches, then ends without a cell exit.
-- Current save/load preserves the remaining grace rather than renewing it.
for _,loser in ipairs({'player','garding'})do
    local f=fixture();f.start()
    local victim,attacker=f[loser],loser=='player' and f.garding or f.player
    assert(f.resolve(victim,f.contact(victim,attacker,10000)))
    f.commit();f.flush();f.step();f.bridge()
    assert(f.active==nil and f.ceasefire)
    f.step(cfg.postDuelGraceSeconds*.6)
    assert(f.resolve(f.player,f.contact(f.player,f.garding,10000))==false)
    assert(f.resolve(f.garding,f.contact(f.garding,f.player,10000))==false)
    local saved=copy(f.global.engineHandlers.onSave())
    f.global.engineHandlers.onLoad(saved)
    f.step(cfg.postDuelGraceSeconds*.5)
    assert(f.ceasefire==nil,'grace must expire in the manor without a retry or departure')
    local fresh=f.contact(f.garding,f.player,30)
    assert(f.resolve(f.garding,fresh)~=false)
    near(fresh.damage.health,30)
    local retaliation=f.contact(f.player,f.garding,30)
    assert(f.resolve(f.player,retaliation)~=false)
    near(retaliation.damage.health,30)
end

-- The manor is independent of the Arena's admission/global flag. A queued
-- native Combat action must be observable before the player may land a punch.
assert(profile.cellName=='Vivec, St. Olms Haunted Manor' and profile.duelActiveGlobal==nil)
do
    local f=fixture();f.player.cell={name='Vivec, Arena Pit'};f.garding.cell=f.player.cell
    f.globals[profile.requestGlobal]=1;f.step();assert(f.active==nil)
end
do
    local f=fixture();f.globals.duelactive=1;f.deferCombat=true
    f.globals[profile.requestGlobal]=1;f.step();f.step()
    assert(f.active.status=='preparing' and f.active.combatStarting and #f.garding.packages==0)
    assert(f.resolve(f.garding,f.contact(f.garding,f.player,10000))==false,
        'player hit must wait until native Combat makes the agreed bout legal')
    f.global.eventHandlers.RequiemQuestDuelEngaged({actor=f.player,token=f.active.token})
    f.global.eventHandlers.RequiemQuestDuelEngaged({actor=f.garding,token=f.active.token..'-stale'})
    f.step();assert(f.active.status=='preparing')
    f.commitCombat();f.garding.owner.engineHandlers.onUpdate(.1);f.flush()
    assert(f.active.status=='active' and #f.garding.packages==1)
    assert(f.resolve(f.garding,f.contact(f.garding,f.player,10)))
    f.commit();near(f.garding.health.current,90)
    f.mode='Dialogue';f.step();f.step();assert(f.active.status=='preparing' and #f.garding.packages==0)
    f.mode=nil;f.step();f.step()
    assert(f.active.status=='preparing' and #f.garding.packages==0)
    f.commitCombat();f.garding.owner.engineHandlers.onUpdate(.1);f.flush()
    assert(f.active.status=='active' and #f.garding.packages==1 and #f.starts==2)
    f.player.owner.engineHandlers.onConsume({});f.flush();f.bridge()
    assert(f.globals.duelactive==1,'manor bout changed another Arena duel')
end

report('PASS quest duel owners: manor-only admission, native Combat confirmation before player damage/resume, untouched Arena state, exact session/pair and source gates, queued nonlethal Health, current saves/retries/reset receipts; unpaused menus, late-hit ceasefire and real final Combat/difficulty tail')
