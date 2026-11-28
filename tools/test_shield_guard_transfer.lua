-- Actual shared victim receiver/resolver/Combat tail and source-local credit.
-- Native HitAction is queued: this proves bounded final-resolved transfer,
-- not an exact post-native Health-loss acknowledgment.
local report=print
local balance=require('scripts.Requiem.balance_config')
local shield=assert(balance.blockingItems.profiles.bloodFeast)
local aura=assert(balance.equipmentAuras.profiles.vampiric)
assert(shield.lifeSteal==5 and shield.transferResource=='health'
    and shield.damageType=='magic' and shield.wardBypass==true)
local delivery=require('scripts.Requiem.elemental_hit_delivery')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local combat=read('scripts/Requiem/combat.lua')
local first=assert(combat:find('interface.adjustDamageForDifficulty = function',1,true))
local last=assert(combat:find('function interface._onDurabilityReequipBroken',first,true))
local successfulTail=combat:sub(first,last-1)

local function fixture()
    local current,queue,actions,actors=nil,{},{},{}
    local counts={ward=0,contact=0,damage=0,guard=0,cloak=0,xp=0,visual=0}
    local receipts,space={},{}
    local function actor(id,kind)
        local a={id=id,recordId=id,kind=kind,effects={},allow=true,generation=1,
            pending={guard={},cloak={}},health={base=100,modifier=0,current=100},
            fatigue={base=100,modifier=0,current=100},magicka={base=100,modifier=0,current=100},
            position={x=0,y=0,z=0},space=space}
        a.object=a
        a.isValid=function(s)return not s.invalid end
        a.cell={isInSameSpace=function(_,other)return a.space==other.space end}
        a.sendEvent=function(s,name,data)
            queue[#queue+1]={actor=s,name=name,data=data}
            if name=='RequiemHealthTransferred'then receipts[#receipts+1]=data end
        end
        actors[#actors+1]=a;return a
    end
    local p,n,c=actor('player','player'),actor('npc','npc'),actor('biped','creature')
    local Actor={objectIsInstance=function(a)return a and a.kind~=nil end,
        isDead=function(a)return a.dead==true end,isInActorsProcessingRange=function()return true end,
        activeSpells=function()return{}end,
        activeEffects=function(a)return{getEffect=function(_,id)return{magnitude=a.effects[id]or 0}end}end,
        stats={dynamic={}}}
    for _,key in ipairs({'health','fatigue','magicka'})do
        Actor.stats.dynamic[key]=function(a)
            assert(a==current,'only the victim/caster local owner may access dynamic stats')
            return a[key]
        end
    end
    package.loaded['openmw.types']={Actor=Actor,
        Player={objectIsInstance=function(a)return a.kind=='player'end},
        NPC={objectIsInstance=function(a)return a.kind=='npc'end},
        Creature={objectIsInstance=function(a)return a.kind=='creature'end,
            record=function()return{isBiped=true}end},
        Weapon={TYPE={}},Armor={},Clothing={TYPE={}},Static={record=function()return nil end}}
    package.loaded['openmw.animation']={addVfx=function()counts.visual=counts.visual+1 end,removeVfx=function()end}
    package.loaded['openmw.debug']={isGodMode=function()return current.godmode==true end}
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    package.loaded['scripts.Requiem.ward_actor_rules']=nil
    package.loaded['scripts.Requiem.elemental_hit_delivery']=delivery
    package.loaded['scripts.Requiem.bow_enchantments']={weaponDefinition=function()return nil end}
    package.loaded['openmw.core']={isWorldPaused=function()return false end,
        magic={effects={records={}}},
        sound={isSoundPlaying=function()return false end,stopSound3d=function()end},
        sendGlobalEvent=function(name)
            if name=='RequiemElementalStreamWardCheck'then counts.ward=counts.ward+1
            elseif name=='RequiemElementalStreamVisualImpact'then counts.visual=counts.visual+1 end
        end}
    local Combat={ATTACK_SOURCE_TYPES={Magic='magic'}}
    Combat.onHit=function(attack)
        assert(current and attack.requiemResolvedElemental)
        if (attack.damage.health or 0)>0 then
            counts.damage=counts.damage+1
            if current.returnFalse then return end
            if current.cancel then attack.successful=false end
            if current.finalScale then attack.damage.health=attack.damage.health*current.finalScale end
        elseif attack.attacker then counts.contact=counts.contact+1 end
        if attack.successful and not current.godmode then current.successfulTail(attack,current)end
        local damage={};for key,value in pairs(attack.damage)do damage[key]=value end
        actions[#actions+1]={actor=current,successful=attack.successful,damage=damage,attacker=attack.attacker}
    end
    for _,a in ipairs(actors)do
        local function claim(owner,data)
            counts[owner]=counts[owner]+1
            local token=a.pending[owner][data.hitId]
            if not a.allow or not token or token.victim~=data.victim
                or token.spellId~=data.spellId or token.generation~=a.generation then return false end
            a.pending[owner][data.hitId]=nil;return true
        end
        local I={Combat=Combat,
            RequiemGuard={acceptHealthTransfer=function(data)return claim('guard',data)end},
            RequiemElementalCloak={acceptHealthTransfer=function(data)return claim('cloak',data)end}}
        a.interfaces=I
        local tail=assert(loadstring(successfulTail..'\nreturn interface.adjustDamageForDifficulty'))
        setfenv(tail,setmetatable({interface={},self=a,I=I,
            baseCombat={adjustDamageForDifficulty=function()error('Magical transfer used physical difficulty')end}},
            {__index=_G}))
        a.successfulTail=tail()
        package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=a;current=a
        a.api=dofile('scripts/Requiem/elemental_stream_actor.lua')
    end
    local serial=0
    local f={player=p,npc=n,creature=c,counts=counts,receipts=receipts}
    function f.issue(victim,owner,source,amount)
        source=source or 'guard';serial=serial+1
        local def=source=='guard'and shield or aura
        local id=source..':'..owner.id..':'..owner.generation..':'..serial
        owner.pending[source][id]={victim=victim,spellId=def.hitSpellId,generation=owner.generation}
        return{hitId=id,attacker=owner,spellId=def.hitSpellId,damage=amount or shield.lifeSteal,
            resourceDamage=0,absorptionMagicka=0,hitPos=victim.position}
    end
    function f.deliver(victim,data)current=victim;victim.api.eventHandlers.RequiemElementalStreamHit(data)end
    function f.flush()
        local iterations=0
        while #queue>0 do
            iterations=iterations+1;assert(iterations<1000,'event loop')
            local event=table.remove(queue,1);current=event.actor
            if event.name=='RequiemStreamHit'then counts.xp=counts.xp+1
            elseif event.actor.api.eventHandlers[event.name]then
                event.actor.api.eventHandlers[event.name](event.data)
            end
        end
    end
    function f.commit()
        for _,action in ipairs(actions)do
            if action.successful and not action.actor.godmode then
                for key,amount in pairs(action.damage)do
                    if amount>=.001 then action.actor[key].current=action.actor[key].current-amount end
                end
                if action.actor.health.current<1 then action.actor.health.current=0;action.actor.dead=true end
            end
        end
        actions={}
    end
    function f.hit(victim,owner,source,amount)
        local data=f.issue(victim,owner,source,amount);f.deliver(victim,data);f.flush();return data
    end
    function f.credit(owner,data)current=owner;owner.api.eventHandlers.RequiemHealthTransferred(data)end
    function f.load(a)
        current=a;local saved=a.api.engineHandlers.onSave();a.api.engineHandlers.onLoad(saved)
        a.pending={guard={},cloak={}};a.generation=a.generation+1
    end
    return f
end

-- Actual receiver and local-only writes are shared by Player, NPC and bipeds.
for _,victimRole in ipairs({'player','npc','creature'})do
    for _,ownerRole in ipairs({'player','npc','creature'})do
        if victimRole~=ownerRole then
            local f=fixture();local victim,owner=f[victimRole],f[ownerRole]
            owner.health.current=10
            local data=f.hit(victim,owner)
            near(owner.health.current,15);near(victim.health.current,100)
            near(f.counts.guard,1);near(f.counts.cloak,0);near(f.counts.xp,0)
            near(f.counts.ward,0);near(f.counts.visual,0);near(f.counts.contact,1)
            f.deliver(victim,data);f.flush();near(owner.health.current,15)
            f.commit();near(victim.health.current,95)
            f.credit(owner,f.receipts[1]);near(owner.health.current,15)
            f.load(owner);f.credit(owner,f.receipts[1]);near(owner.health.current,15)
        end
    end
end

local f=fixture();local v,o=f.npc,f.player;o.health.current=10
v.effects={resistmagicka=50};f.hit(v,o);near(o.health.current,12.5)
v.effects={spellabsorption=100};f.hit(v,o);near(o.health.current,12.5)
v.effects={resistmagicka=100};f.hit(v,o);near(o.health.current,12.5)
v.effects={weaknesstomagicka=50};f.hit(v,o);near(o.health.current,20)
v.effects={reflect=100};f.hit(v,o);near(o.health.current,25)
f.commit();near(v.health.current,85)
near(f.counts.ward,0);near(f.counts.cloak,0);near(f.counts.xp,0);near(f.counts.visual,0)

-- Final resolved admission, God mode and projected living Health cap the heal.
for _,case in ipairs({{cancel=true,expected=0},{returnFalse=true,expected=0},
    {finalScale=0,expected=0},{finalScale=.5,expected=2.5},{finalScale=2,expected=5}})do
    f=fixture();v=f.npc;o=f.player;o.health.current=10
    v.cancel=case.cancel;v.returnFalse=case.returnFalse;v.finalScale=case.finalScale
    f.hit(v,o);near(o.health.current,10+case.expected)
end
f=fixture();v=f.player;o=f.npc;v.godmode=true;o.health.current=10
f.hit(v,o);near(o.health.current,10);f.commit();near(v.health.current,100)
f=fixture();v=f.npc;o=f.player;v.health.current=2;o.health.current=10
local data=f.issue(v,o);f.deliver(v,data);f.commit();assert(v.dead)
f.flush();near(o.health.current,12)
f=fixture();v=f.npc;v.health.current=5;o=f.player;o.health.current=10
local second=f.creature;second.health.current=20
f.hit(v,o,'guard',4);f.hit(v,second,'guard',4);f.hit(v,o)
near(o.health.current,14);near(second.health.current,21);f.commit();near(v.health.current,0)

-- The exact authored definition chooses one source owner, never a fallback.
f=fixture();v=f.npc;o=f.player;o.health.current=10
data=f.issue(v,o)
o.pending.cloak[data.hitId]=o.pending.guard[data.hitId];o.pending.guard[data.hitId]=nil
f.deliver(v,data);f.flush();near(o.health.current,10)
near(f.counts.guard,1);near(f.counts.cloak,0)
data=f.issue(v,o,'cloak')
o.pending.guard[data.hitId]=o.pending.cloak[data.hitId];o.pending.cloak[data.hitId]=nil
f.deliver(v,data);f.flush();near(o.health.current,10)
near(f.counts.guard,1);near(f.counts.cloak,1)
data=f.issue(v,o);o.interfaces.RequiemGuard=nil
o.pending.cloak[data.hitId]=o.pending.guard[data.hitId]
f.deliver(v,data);f.flush();near(o.health.current,10)
near(f.counts.guard,1);near(f.counts.cloak,1)

-- Receipt delivery cannot refill a dead/departed/unequipped owner or overfill.
for _,reason in ipairs({'source','death','cell','invalid','load'})do
    f=fixture();v=f.npc;o=f.player;o.health.current=10
    data=f.issue(v,o);f.deliver(v,data)
    if reason=='source'then o.allow=false elseif reason=='death'then o.dead=true
    elseif reason=='cell'then o.space={} elseif reason=='invalid'then v.invalid=true
    else f.load(o)end
    f.flush();near(o.health.current,10)
end
f=fixture();v=f.npc;o=f.player;o.health.current=99
f.hit(v,o);near(o.health.current,100)
o.health.current=110;f.hit(v,o);near(o.health.current,110)
for _,amount in ipairs({0,-1,math.huge,0/0})do
    f.credit(o,{victim=v,hitId='invalid',spellId=shield.hitSpellId,amount=amount})
end
near(f.counts.guard,2)
f.credit(o,{victim=v,hitId='forged',spellId=shield.hitSpellId,amount=5});near(o.health.current,110)
f.credit(o,{victim=v,hitId='returned',spellId=shield.hitSpellId,amount=5,reflected=true})
near(f.counts.guard,3)
report('PASS Guard shield transfer: actual victim resolver/Combat tail and local credit; Player/NPC/biped symmetry, MR50 -> 2.5, weakness/absorption/native Reflect isolation, final admission/godmode/kill/projected caps, exact Guard versus Cloak owner routing, missing owner/replay/load/source/lifecycle guards; no Ward/Mirror, Destruction XP or heavy impact VFX. Native queued damage remains a bounded final-resolved transfer.')
