-- Real NPC animation -> stamina -> shared Hit geometry -> victim receipt.
-- Engine native animation ordering/deduction are explicitly modeled below.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local source=assert(read('tools/test_owned_melee_contact.lua'):match('^(.-)\n%-%- Late approach'))
local harness=assert(loadstring(source..'\nreturn {fixture=fixture,load=loadModule,vector=vector}'))()
local balance=require('scripts.Requiem.balance_config')
local handling=require('scripts.Requiem.melee_handling_rules')
local vector,loadModule=harness.vector,harness.load
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local function fixture()
    local f=harness.fixture()
    local m=f.modules;local T,I=m['openmw.types'],m['openmw.interfaces'];local A=T.Actor
    f.actor.type=T.NPC;f.actor.id='npc'
    function f.actor:getBoundingBox()return{center=self.position+vector(0,0,40),halfSize=vector(10,10,40)}end
    f.hooks,f.textKeys,f.animationEnded={},{},{}
    -- Any accidental player-only import in the NPC contact owner fails here.
    for _,name in ipairs({'openmw.input','openmw.camera','openmw.ui','openmw.storage','scripts.Requiem.gameplay_input'})do m[name]=nil end
    f.fatigue={current=100,base=100,modifier=0}
    A.stats.dynamic.fatigue=function()return f.fatigue end
    A.getEncumbrance=function()return 20 end;A.getCapacity=function()return 100 end
    A.getStance=function()return 1 end;A.STANCE={Weapon=1}
    T.Weapon.TYPE.MarksmanThrown=11
    T.NPC.objectIsInstance=function(v)return v.type==T.NPC end
    T.NPC.record=function(v)return v end
    T.NPC.isWerewolf=function()return f.werewolf==true end
    T.NPC.stats={skills={}}
    m['scripts.Requiem.native_knockout']={isActive=function()return false end}
    m['scripts.Requiem.armor_weight']={}
    m['scripts.Requiem.marksman_weapon_class']={classify=function()return 'heavy'end}
    m['scripts.Requiem.equipment_stats'].getLogicalWeight=function()return 10 end
    f.equipped.record.weight=20 -- Deliberately different logical/native weights.
    local gmst=m['openmw.core'].getGMST
    m['openmw.core'].getGMST=function(name)
        local costs={fFatigueAttackBase=2,fFatigueAttackMult=3,fWeaponFatigueMult=.1}
        return costs[name] or gmst(name)
    end
    I.RequiemAlcohol={getState=function()return {attackBlockStaminaCostMultiplier=f.alcohol or 1}end}
    local bonuses=m['scripts.Requiem.pure_bonuses'].get
    m['scripts.Requiem.pure_bonuses'].get=function(...)
        local b=bonuses(...);b.staminaCostReductionPercent=f.reduction or 0;return b
    end
    f.stamina=loadModule('scripts/Requiem/combat_stamina.lua',m);I.RequiemAttackStamina=f.stamina.interface
    m['openmw.animation'].setSpeed=function(_,group,speed)f.playbackSpeed=speed end
    for _,d in ipairs({'chop','slash','thrust'})do
        for key,time in pairs({start=0,['min attack']=.2,['max attack']=1,['min hit']=1.2,hit=1.4,
            ['small follow start']=1.4,['small follow stop']=1.6,['medium follow start']=1.4,['medium follow stop']=1.8,
            ['large follow start']=1.4,['large follow stop']=2})do f.keyTimes[d..' '..key]=time end
    end
    I.RequiemCombatAccuracy={refresh=function()f.accuracyRefresh=(f.accuracyRefresh or 0)+1 end}
    m['scripts.Requiem.npc_melee_attack']=loadModule('scripts/Requiem/npc_melee_attack.lua',m)
    f.consumer=loadModule('scripts/Requiem/ranged_handling.lua',m);f.api=f.consumer.interface;I.RequiemNpcMelee=f.api
    f.assist=loadModule('scripts/Requiem/charge_contact_assist.lua',m)
    assert(not f.assist.engineHandlers.onFrame,'NPC registered a player-frame/input handler')
    f.enemies={};I.AI={getTargets=function(kind)assert(kind=='Combat');return f.enemies end}
    function f:enemy(id,x,y)
        local t=self:target(id,x,y);t.type=T.Player
        function t:getBoundingBox()error('FP victim render bounds must not be consulted')end
        self.enemies[#self.enemies+1]=t;return t
    end
    function f:ended(first,last,time,completion)
        for _,fn in ipairs(self.animationEnded)do fn('weapononehand',{startKey=first,stopKey=last,time=time,completion=completion or 1})end
    end
    function f:release(strength,nativeStrength,direction,endedFirst)
        direction=direction or 'chop';self.direction=direction;self.nativeStrength=nativeStrength or 0
        self:play(direction..' start',direction..' max attack')
        if endedFirst then self:ended(direction..' start',direction..' max attack',.2+.8*strength)end
        local opt=self:play(direction..' max attack',direction..' hit',{startPoint=(1-self.nativeStrength)*.5})
        if not endedFirst then
            assert(opt.speed==0 and not opt.skip and opt.startPoint>0,'native pending release must remain playing past max boundary')
            self:ended(direction..' start',direction..' max attack',.2+.8*strength)
        else self.playbackSpeed=opt.speed end
        local state=assert(self.api.getMeleeStrikeState())
        self.expectedCost=(state.mode=='POWER' and 10.5 or 3.7)*(1-(self.reduction or 0)/100)*(self.alcohol or 1)
        return state
    end
    function f:hit()
        local before=self.fatigue.current
        self.fatigue.current=math.max(0,before-(2+.2*3+20*self.nativeStrength*.1))
        self:key(self.direction..' hit');self:flush()
        near(self.fatigue.current,math.max(0,before-self.expectedCost))
    end
    return f
end

do
    local f=fixture()
    local function swing()
        f:release(.2)
        f:play('chop small follow start','chop small follow stop')
        f:ended('chop medium follow start','chop medium follow stop',1.8)
    end
    swing()
    assert(f.markerReads==7,'contact and phase speed should share the seven distinct installed keys')
    swing()
    assert(f.markerReads==7,'another swing with the same rig must reuse all markers')
    for _,field in ipairs({'race','isMale','model'}) do
        local before=f.markerReads
        f.actor[field]=field=='isMale' or field..'-changed'
        swing();assert(f.markerReads==before+7,'stale NPC animation bank after '..field)
    end
    f.werewolf=true
    swing();assert(f.markerReads==35,'transformed NPC reused the previous bank')
    f.consumer.engineHandlers.onInactive()
    swing();assert(f.markerReads==42,'inactive NPC retained the old bank')
    f.consumer.engineHandlers.onLoad(f.consumer.engineHandlers.onSave())
    swing();assert(f.markerReads==49,'loaded NPC retained the old bank')
end
report('PASS: NPC contact and tempo reuse seven distinct native keys across attacks and refresh after rig, form, inactive and load changes')

for _,direction in ipairs({'chop','slash','thrust'})do
    for _,power in ipairs({false,true})do
        local f=fixture();f:enemy('target',0,40)
        local state=f:release(power and .8 or .2,.65,direction)
        assert(state.mode==(power and 'POWER' or 'NORMAL'));near(state.rawCharge,power and 1 or .5)
        local paid=power and 10.5 or 3.7;near(f.fatigue.current,100)
        local p=handling.tempoProfile(f.equipped.stats.handlingProfile)
        near(f.playbackSpeed,.4*(1-balance.combat.attackTempo.npc.releaseStartFraction)/(power and p.powerStrikeSeconds or p.normalStrikeSeconds))
        f.actor.controls.use=1;f.stamina.engineHandlers.onUpdate(2);f.actor.controls.use=0;f.stamina.engineHandlers.onUpdate(0)
        near(f.fatigue.current,100) -- Old input clock must never charge/refund this swing.
        f:hit();f:key(direction..' hit');f:flush();near(f.fatigue.current,100-paid);assert(#f.hits==1)
        assert(f.hits[1].attack.requiemMeleeMode==state.mode)
        local opt=f:play(direction..' small follow start',direction..' small follow stop')
        assert(opt.startKey==direction..(power and ' large' or ' medium')..' follow start')
    end
end
report('PASS: NPC exact ended-time mode, all directions, mode-specific Strike/Follow, one discrete payment plus exact native-weight reconciliation, shared receipt and duplicate Hit guard')

for _,endedFirst in ipairs({false,true}) do
    local f=fixture(); f.swimming=true; f:enemy('target',0,40)
    local state=f:release(1,.75,'slash',endedFirst)
    assert(state.mode=='NORMAL' and state.attackType=='Thrust')
    f:key('slash hit'); assert(#f.hits==0)
    f.direction='thrust'; f:hit(); assert(#f.hits==1)
    near(f.fatigue.current,96.3)
    assert(f:play('slash large follow start','slash large follow stop').stopKey=='thrust medium follow stop')
end

for _,amount in ipairs({0,5,10.499,10.5,100})do
    local f=fixture();f:enemy('target',0,40);f.fatigue.current=amount
    local state=f:release(1,0,'slash',true)
    assert(state.mode==(amount>=10.5 and 'POWER' or 'NORMAL'))
    near(f.fatigue.current,amount)
    f:hit();near(f.fatigue.current,math.max(0,amount-(amount>=10.5 and 10.5 or 3.7)))
    f.fatigue.current=100 -- Regeneration after release cannot upgrade the mode.
    f:key('slash hit');assert(f.hits[1].attack.requiemMeleeMode==state.mode)
end
local modified=fixture();modified.reduction=25;modified.alcohol=1.5;modified.fatigue.current=10.5*.75*1.5
assert(modified:release(1).mode=='POWER');modified:hit();near(modified.fatigue.current,0)
report('PASS: full Power affordability including racial/alcohol factors, exact boundary and permanent downgrade; zero Fatigue allows ordinary fallback')

-- After Follow or interruption a previous swing must consume no updates,
-- gear/ownership queries or repeated cancellation calls in a crowd.
for _,interrupted in ipairs({false,true}) do
    local f=fixture(); f:enemy('opponent',0,40); f:release(.8)
    if interrupted then
        f:ended('chop max attack','chop hit',1.1,.25)
    else
        f:hit()
        local opt=f:play('chop small follow start','chop small follow stop')
        f:ended(opt.startKey,opt.stopKey,2,1)
    end
    local gearReads, cancelCalls = 0, 0
    local actor=f.modules['openmw.types'].Actor
    local gear=actor.getEquipment
    actor.getEquipment=function(...) gearReads=gearReads+1; return gear(...) end
    local stamina=f.modules['openmw.interfaces'].RequiemAttackStamina
    local cancel=stamina.cancelNpcMelee
    stamina.cancelNpcMelee=function(...) cancelCalls=cancelCalls+1; return cancel(...) end
    for frame=1,60 do
        f.consumer.engineHandlers.onUpdate(.016)
        f.stamina.engineHandlers.onUpdate(.016)
        f:key('sound left','runforward')
    end
    assert(gearReads==0 and cancelCalls==0 and not f.api.getMeleeStrikeState())
    assert(f:release(.2).serial==2)
end

local approach=fixture();local target=approach:enemy('late',0,150)
approach:release(.2,.75);target.position=vector(0,40,0);approach:hit();assert(#approach.hits==1)
for _,kind in ipairs({'retreat','behind','wall','neutral','different-cell','dead','high'})do
    local f=fixture();local t=f:enemy(kind,0,50);f:release(.8)
    if kind=='retreat'then t.position=vector(0,150,0)
    elseif kind=='behind'then t.position=vector(0,-50,0)
    elseif kind=='wall'then f:wall(0,25,40,40,1,60)
    elseif kind=='neutral'then f.enemies={}
    elseif kind=='different-cell'then t.cell={}
    elseif kind=='dead'then t.dead=true
    else t.position=vector(0,50,150)end
    f:hit();assert(#f.hits==0,kind)
end
local changed=fixture();local old=changed:enemy('old',0,45);local new=changed:enemy('new',0,150)
changed:release(.8);old.position=vector(0,150,0);new.position=vector(0,45,0);changed:hit();assert(changed.hits[1].target==new)
report('PASS: late approach/replacement, retreat, rear arc, physical wall, AI enemies only, dead/space/height rejects; FP victim needs no render/camera access')

local small=fixture();local tiny=small:target('small-creature',0,45)
tiny.body={halfSize=vector(8,8,5),offset=vector(0,0,5)}
small.enemies={tiny};small:release(.2);small:hit();assert(small.hits[1].target==tiny)
local humanoid=fixture();local npcTarget=humanoid:target('npc-victim',0,45)
humanoid.enemies={npcTarget};humanoid:release(.8);humanoid:hit();assert(humanoid.hits[1].target==npcTarget)
report('PASS: the same NPC contact owner reaches another NPC and a low creature through physical body-height samples')

-- Native DynamicStat clamps at zero. With extreme discounts and a larger
-- native fee its exact pre-clamp amount is unavailable; never fabricate a
-- positive refund from zero. This conservative edge remains documented.
local discount=fixture();discount.reduction=100;discount.fatigue.current=1
discount:release(.2);discount.fatigue.current=0;discount:key();near(discount.fatigue.current,0)

for _,cancel in ipairs({'interrupted','swap','dead','load'})do
    local f=fixture();f:enemy('target',0,40);local s=f:release(.8)
    if cancel=='interrupted'then f:ended('chop max attack','chop hit',1.1,.25)
    elseif cancel=='swap'then f.equipped=nil
    elseif cancel=='dead'then f.actor.dead=true
    else
        local saved=f.consumer.engineHandlers.onSave();local contacts=f.assist.engineHandlers.onSave()
        local payment=f.stamina.engineHandlers.onSave()
        f.consumer.engineHandlers.onLoad(saved);f.assist.engineHandlers.onLoad(contacts);f.stamina.engineHandlers.onLoad(payment)
        f.stamina.engineHandlers.onUpdate(0)
    end
    f.consumer.engineHandlers.onUpdate(0)
    local paid=f.fatigue.current;f:key();f:flush();assert(#f.hits==0,cancel);near(f.fatigue.current,paid)
    if cancel=='load'then assert(f:release(.2).serial>s.serial);f:hit();assert(#f.hits==1)end
end
local f=fixture();local before=f.fatigue.current;f:play('chop start','chop max attack');f.actor.dead=true
f:ended('chop start','chop max attack',.5,.5);f:key();near(f.fatigue.current,before)
report('PASS: pre-release interruption is free, committed interruption/swap/death cancels contact; current-load clears pending attacks without replay and preserves monotonic identity')
return {fixture=fixture}
