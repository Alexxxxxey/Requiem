-- Actual AttackTempo -> animation Hit owner -> queued victim adapter. Native
-- actor geometry, key dispatch and Combat entry are modeled, not engine damage.
local report = print
local tempoModel = dofile('tools/test_melee_handling_tempo.lua')
local balance = require('scripts.Requiem.balance_config')
local cfg = assert(balance.combat.meleeContact)
-- Keep the existing gameplay/ray-cost assertions about the contact resolver;
-- diagnostic-only probes are exercised by the dedicated marker integration.
local diagnosticEnabled = cfg.diagnostics.enabled
cfg.diagnostics.enabled = false
assert(cfg.enabled and cfg.reachSafetyMultiplier == 1 and cfg.recentHitLimit == 256)
local function near(a,b) assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b)) end
local vectorMeta = {}
local function vector(x,y,z) return setmetatable({x=x,y=y,z=z},vectorMeta) end
function vectorMeta.__add(a,b) return vector(a.x+b.x,a.y+b.y,a.z+b.z) end
function vectorMeta.__sub(a,b) return vector(a.x-b.x,a.y-b.y,a.z-b.z) end
local rotationMeta = {}
local function rotation(yaw,pitch,inverted)
    return setmetatable({yaw=yaw or 0,pitch=pitch or 0,inverted=inverted},rotationMeta)
end
function rotationMeta.__index(value,key)
    if key=='getYaw'then return function()return value.yaw end end
    if key=='getPitch'then return function()return value.pitch end end
    if key=='inverse'then return function()return rotation(value.yaw,value.pitch,not value.inverted)end end
end
function rotationMeta.__mul(r,v)
    local cy,sy,cp,sp=math.cos(r.yaw),math.sin(r.yaw),math.cos(r.pitch),math.sin(r.pitch)
    if r.inverted then
        local x,y=v.x*cy-v.y*sy,v.x*sy+v.y*cy
        return vector(x,y*cp-v.z*sp,y*sp+v.z*cp)
    end
    local y,z=v.y*cp+v.z*sp,-v.y*sp+v.z*cp
    return vector(v.x*cy+y*sy,-v.x*sy+y*cy,z)
end
local function box(object,visual)
    local body=visual and object.visualBody or object.body
    return{center=object.position+body.offset,halfSize=body.halfSize}
end
-- Segment/AABB slab intersection: actual physics surfaces are independent of
-- render bounds and the exterior navigator's shared default agent dimensions.
local function rayFraction(from,to,bounds)
    local low,high=0,1
    local inside=true
    for _,axis in ipairs({'x','y','z'})do
        local minimum,maximum=bounds.center[axis]-bounds.halfSize[axis],bounds.center[axis]+bounds.halfSize[axis]
        inside=inside and from[axis]>minimum and from[axis]<maximum
        local delta=to[axis]-from[axis]
        if math.abs(delta)<1e-9 then
            if from[axis]<minimum or from[axis]>maximum then return nil end
        else
            local a,b=(minimum-from[axis])/delta,(maximum-from[axis])/delta
            if a>b then a,b=b,a end
            low,high=math.max(low,a),math.min(high,b)
            if low>high then return nil end
        end
    end
    if inside then return nil end -- Bullet rays do not report a containing shape.
    return low
end
local function loadModule(path, modules)
    local chunk = assert(loadfile(path))
    setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],name)end,
        print=modules.__manualPrint or print},{__index=_G}))
    return chunk()
end
local function fixture(bonuses)
    local weapon = tempoModel.item(tempoModel.cases[2])
    weapon.record.id=weapon.recordId; weapon.record.reach=.5; weapon.stats.reach=.5
    for _,kind in ipairs({'chop','slash','thrust'}) do
        weapon.record[kind..'MinDamage']=10; weapon.record[kind..'MaxDamage']=30
    end
    function weapon:isValid()return self.valid~=false end
    local f=tempoModel.controller(weapon,bonuses)
    f.queue,f.hits,f.rayQueries,f.navBoundsQueries,f.logs={}, {},0,0,{}
    local modules=f.modules
    f.manualLogs,f.messages,f.bindings,f.now={},{},{},0
    modules.__manualPrint=function(message)f.manualLogs[#f.manualLogs+1]=message end
    local common=require('scripts.Requiem.guard_common')
    local nativeUse=modules['openmw.input'].getBooleanActionValue
    modules['openmw.input'].getBooleanActionValue=function(action)
        if action==common.meleeContactMarkActionKey then return f.customMarkHeld==true end
        return nativeUse(action)
    end
    modules['openmw.input'].KEY={F8=65}
    modules['openmw.input'].isKeyPressed=function(key)assert(key==65);return f.markHeld==true end
    modules['openmw.interfaces'].UI={getMode=function()return f.uiMode end}
    modules['openmw.core'].getRealTime=function()return f.now end
    modules['openmw.core'].getSimulationTime=function()return f.now end
    modules['openmw.core'].l10n=function()return function(key,params)return{key=key,params=params}end end
    modules['openmw.ui']={showMessage=function(value)f.messages[#f.messages+1]=value end}
    modules['scripts.Requiem.guard_common']=common
    modules['scripts.Requiem.melee_contact_diagnostics']=require('scripts.Requiem.melee_contact_diagnostics')
    local types=modules['openmw.types']
    types.Player,types.NPC={},{}
    local actor=f.actor
    actor.id='player';actor.type=types.Player;actor.object=actor;actor.actor=true
    function actor:sendEvent(name,data)
        assert(name=='RequiemMeleeContactDiagnostic',name)
        f.assist.eventHandlers[name](data)
    end
    actor.position=vector(0,0,0);actor.rotation=rotation()
    actor.body={halfSize=vector(10,10,40),offset=vector(0,0,40)}
    function actor:getBoundingBox()error('first-person player has no full visual body bounds')end
    function actor:isValid()return self.valid~=false end
    f.spaceChecks,f.angleReads=0,0
    local cell={isInSameSpace=function(value,object)
        f.spaceChecks=f.spaceChecks+1
        return object.cell==value
    end}
    actor.cell=cell
    types.Actor.objectIsInstance=function(value)return value and value.actor==true end
    types.Actor.isDead=function(value)return value.dead==true end
    types.Actor.getPathfindingAgentBounds=function()
        f.navBoundsQueries=f.navBoundsQueries+1
        return{halfExtents=vector(29.28,28.48,66.5)} -- Native exterior navmesh default, NOT body size.
    end
    types.Actor.stats.attributes={strength=function()return{modified=30}end}
    modules['openmw.core'].getGMST=function(name)
        if name=='fCombatAngleZ' then f.angleReads=f.angleReads+1 end
        return assert(({fCombatDistance=100,fCombatAngleZ=60,fDamageStrengthBase=.5,fDamageStrengthMult=1})[name],name)
    end
    modules['openmw.core'].magic={enchantments={records={}},ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}}
    modules['scripts.Requiem.staff_profiles']={forItem=function(item)return item.staffProfile end}
    modules['scripts.Requiem.smithing_upgrade_cache']={originalRecordId=function(item)return item.originalRecordId or item.recordId end}
    modules['scripts.Requiem.bound_weapon_records']={get=function()end}
    modules['scripts.Requiem.native_enchantment_values']=require('scripts.Requiem.native_enchantment_values')
    modules['scripts.Requiem.equipment_display_effects']=require('scripts.Requiem.equipment_display_effects')
    modules['scripts.Requiem.item_passive_summaries']=require('scripts.Requiem.item_passive_summaries')
    modules['openmw.storage']={globalSection=function()return{get=function()return{}end}end,
        playerSection=function()return{get=function(_,key)return f.bindings[key]end}end}
    local rules=loadModule('scripts/Requiem/bow_enchantments.lua',modules)
    modules['scripts.Requiem.bow_enchantments']=rules
    function f:elementalSource(profile)
        local source=self.equipped
        source.recordId=profile.recordId;source.record.id=profile.recordId
        source.record.enchant=profile.enchantmentId
        local visible={id=profile.enchantmentId,type=modules['openmw.core'].magic.ENCHANTMENT_TYPE.CastOnUse,
            isAutocalc=false,cost=profile.cost,charge=profile.charge,effects={}}
        local payload={id=profile.enchantmentId..'_payload',type=visible.type,isAutocalc=false,
            cost=profile.cost,charge=profile.charge,
            effects={{id=profile.element,range=1,duration=balance.enchantingMvp.elementalMelee.durationSeconds,
                magnitudeMin=profile.damage,magnitudeMax=profile.damage,area=0}}}
        visible.effects=require('scripts.Requiem.equipment_display_effects').contactEffects(payload.effects)
        local records=modules['openmw.core'].magic.enchantments.records
        records[visible.id]=visible;records[payload.id]=payload
        return visible,payload
    end
    local nearby={actors={}}
    f.walls={}
    function nearby.castRay(from,point,options)
        f.rayQueries=f.rayQueries+1
        if f.rayError then error('native ray failure') end
        local candidates={actor}
        for _,target in ipairs(nearby.actors)do candidates[#candidates+1]=target end
        for _,wall in ipairs(f.walls)do candidates[#candidates+1]=wall end
        local best,first=nil,math.huge
        for _,object in ipairs(candidates)do
            if object~=options.ignore and object.cell==actor.cell and not object.dead then
                local fraction=rayFraction(from,point,box(object,false))
                if fraction and fraction<first then best,first=object,fraction end
            end
        end
        if not best then return{hit=false}end
        return{hit=true,hitObject=best,hitPos=vector(from.x+(point.x-from.x)*first,
            from.y+(point.y-from.y)*first,from.z+(point.z-from.z)*first)}
    end
    modules['openmw.nearby']=nearby
    modules['openmw.util']={vector3=vector}
    modules['openmw.camera']={getTrackedPosition=function()
        return vector(actor.position.x,actor.position.y,actor.position.z+(f.trackedHeight or 68))
    end,getPosition=function()error('orbited third-person camera cannot be an actor eye/body origin')end}
    local Combat={ATTACK_TYPES={Chop='Chop',Slash='Slash',Thrust='Thrust'},ATTACK_SOURCE_TYPES={Melee='melee',Ranged='ranged'}}
    function Combat.onHit(attack)
        f.hits[#f.hits+1]={attack=attack,target=f.currentVictim}
        if f.combatError then error('later Combat rejection') end
    end
    modules['openmw.interfaces'].Combat=Combat
    modules['openmw.interfaces'].RequiemAttackTempo=f.api
    modules['scripts.Requiem.debug_log']={print=function(message)f.logs[#f.logs+1]=message end,enabled=function()return true end}
    modules['scripts.Requiem.melee_contact_geometry']=require('scripts.Requiem.melee_contact_geometry')
    modules['scripts.Requiem.creature_attack_profiles']=require('scripts.Requiem.creature_attack_profiles')
    f.rules=rules
    modules['scripts.Requiem.gameplay_input']=loadModule('scripts/Requiem/gameplay_input.lua',modules)
    f.assist=loadModule('scripts/Requiem/charge_contact_assist.lua',modules)
    assert(#f.textKeys==1,'general contacts registered another controller/key owner')
    function f:target(id,x,y,z)
        local target={id=id,actor=true,type=types.NPC,position=vector(x,y,z or 0),cell=cell}
        target.object=target
        target.body={halfSize=vector(10,10,40),offset=vector(0,0,40)}
        function target:getBoundingBox()return box(self,true)end
        function target:isValid()return self.valid~=false end
        function target:sendEvent(name,data)
            assert(name=='RequiemMeleeContact')
            f.queue[#f.queue+1]={victim=self,data=data}
        end
        target.adapter=loadModule('scripts/Requiem/charge_contact_fallback.lua',modules)
        nearby.actors[#nearby.actors+1]=target
        return target
    end
    function f:wall(x,y,z,hx,hy,hz)
        local wall={recordId='wall',position=vector(x,y,z),cell=cell,
            body={offset=vector(0,0,0),halfSize=vector(hx,hy,hz)}}
        self.walls[#self.walls+1]=wall
        return wall
    end
    function f:key(key,group)
        for _,handler in ipairs(self.textKeys)do handler(group or 'weapononehand',key or 'weapononehand: chop hit')end
    end
    function f:contactFrame(dt)self.assist.engineHandlers.onFrame(dt or 0)end
    function f:flush()
        while #self.queue>0 do
            local event=table.remove(self.queue,1);self.currentVictim=event.victim
            event.victim.adapter.onFallback(event.victim,event.data)
        end
    end
    function f:strike(mode,kind)
        kind=kind or 'chop'
        local normal=self.api.getCurrentNormalWindupSeconds()
        local power=self.api.getCurrentPowerThresholdSeconds()
        if mode=='POWER'then self:power(power+1e-6)else self:normal((normal+power)/2)end
        self:play(kind..' max attack',kind..' hit')
        local state=self.api.getMeleeStrikeState()
        assert(state.active and state.weapon==weapon and state.mode==mode)
        return state
    end
    return f
end

-- Late approach/retreat/change are determined only at the Hit key. A queued
-- receipt is not re-targeted or rejected for movement after that observation.
local approach=fixture()
local a=approach:target('a',0,130)
approach:strike('NORMAL');assert(approach.rayQueries==0)
a.position=vector(0,40,0);approach:key();approach:key()
assert(#approach.queue==1 and approach.queue[1].data.weapon==approach.equipped)
local first=approach.queue[1].data
near(first.rawCharge,.5);assert(first.mode=='NORMAL'and first.attackType=='Chop')
a.position=vector(0,500,0);approach:flush()
assert(#approach.hits==1 and approach.hits[1].target==a)
local physical=approach.hits[1].attack
near(physical.damage.health,70) -- (10+(30-10)*.5) * (.5+30*.1)
assert(physical.requiemOwnedMelee and physical.requiemMeleeMode=='NORMAL'
    and physical.requiemContactId==first.contactId and physical.weapon==first.weapon)
assert(not a.adapter.onFallback(a,first),'duplicate receipt reached Combat twice')
local retreat=fixture();local r=retreat:target('r',0,40)
retreat:strike('NORMAL');r.position=vector(0,130,0);retreat:key()
r.position=vector(0,40,0);retreat:key();retreat:flush();assert(#retreat.hits==0)
local change=fixture();local old=change:target('old',0,40);local new=change:target('new',0,130)
change:strike('POWER','slash');old.position=vector(0,130,0);new.position=vector(0,40,0)
change:key('slash hit');change:flush()
assert(#change.hits==1 and change.hits[1].target==new)
near(change.hits[1].attack.damage.health,105)
assert(change.hits[1].attack.type=='Slash'and change.hits[1].attack.requiemMeleeMode=='POWER')
report('PASS: actual release/Hit/queued Combat selects late approach, rejects retreat and acquires changed target; exact item/direction/Normal-Power, interpolation, Hit receipt/dedup')

-- Only a validated player-to-creature hit lends its already resolved weapon
-- row to the victim. Model the equipment API at both ends of the event.
do
    local f = fixture()
    local types = f.modules['openmw.types']
    types.Creature = {}
    local target = f:target('hound', 0, 40)
    target.type = types.Creature
    local weapon = f.equipped
    local entry = {kind = 'weapon', supported = true, craftable = true, material = 'iron'}
    weapon.stats.entry = entry
    local equipment = f.modules['scripts.Requiem.equipment_stats']
    local snapshots, scopes = 0, 0
    function equipment.meleeContactSnapshot(stats, id)
        assert(stats == weapon.stats and stats.entry == entry and id == weapon.recordId)
        snapshots = snapshots + 1
        return {recordId = id, entry = entry}
    end
    function equipment.tryMeleeContact(record, metadata, callback, victim, attack)
        assert(record == weapon.record and metadata.recordId == record.id)
        assert(metadata.entry.material == 'iron' and victim == target and attack.weapon == weapon)
        scopes = scopes + 1
        return pcall(callback, victim, attack)
    end
    f:strike('NORMAL')
    f:key()
    local receipt = assert(f.queue[1]).data
    assert(snapshots == 1 and receipt.weaponMetadata.recordId == weapon.recordId and scopes == 0)
    local id = receipt.weaponId
    receipt.weaponId = 'different-weapon'
    assert(not target.adapter.onFallback(target, receipt))
    assert(scopes == 0 and #f.hits == 0, 'invalid weapon identity reached combat metadata scope')
    receipt.weaponId = id
    f:flush()
    assert(scopes == 1 and #f.hits == 1 and f.hits[1].target == target)
    near(f.hits[1].attack.damage.health, 70)
    assert(not target.adapter.onFallback(target, receipt) and scopes == 1 and #f.hits == 1)

    -- The same armed player hitting an NPC still gets a normal physical hit.
    local npc = fixture()
    npc.equipped.stats.entry = entry
    npc:target('guard', 0, 40)
    npc:strike('NORMAL')
    npc:key()
    assert(npc.queue[1].data.weaponMetadata == nil)
    npc:flush()
    assert(#npc.hits == 1)
end
report('PASS: validated player-to-creature Hit transports the resolved weapon row once; wrong identity and duplicate receipts never enter its scope; NPC contact keeps ordinary damage')

local exterior=fixture()
local large=exterior:target('large-native-body',0,110)
large.body={halfSize=vector(10,80,20),offset=vector(0,0,20)}
exterior:strike('NORMAL');exterior:key();exterior:flush()
assert(#exterior.hits==1,'short weapon used exterior navmesh radius instead of the actual nearby actor surface')
assert(exterior.navBoundsQueries==0,'contact read navigator defaults as physical dimensions')
report('PASS: short weapon reaches the real large exterior body surface without consulting shared pathfinding bounds')

-- Diagnostic capture observes all candidates at Hit, including actors outside
-- its reporting radius. Physics still owns the nearest admitted surface.
for _,diagnostic in ipairs({true,false}) do
    cfg.diagnostics.enabled=diagnostic
    local crowd=fixture()
    for i=1,29 do crowd:target('far-'..i,0,1200+i*50) end
    local nearTarget=crowd:target('near',0,40)
    crowd:strike('NORMAL')
    crowd:contactFrame(.01) -- the earlier strike snapshot has its own pose
    crowd.spaceChecks,crowd.angleReads=0,0
    crowd:key();crowd:flush()
    assert(#crowd.hits==1 and crowd.hits[1].target==nearTarget)
    near(crowd.hits[1].attack.hitPos.y,30)
    -- Thirty selection reads, then the sender and victim each validate the receipt.
    assert(crowd.spaceChecks==32 and crowd.angleReads==1,
        ('Hit repeated candidate validation or pitch settings: %d space, %d GMST'):format(crowd.spaceChecks,crowd.angleReads))
end

-- Native animation release can precede the onUpdate button-up observation.
-- A later weapon/timing change cannot reclassify that already released Normal.
local provisional=fixture();provisional:target('provisional',0,40)
local releasedWeapon=provisional.equipped
releasedWeapon.stats.handlingProfile='warhammer2H';releasedWeapon.stats.speedProfile='warhammer2H'
releasedWeapon.record.type=4
provisional:press(.4);provisional.held=false;provisional.actor.controls.use=0
provisional:play('chop max attack','chop hit')
local faster=tempoModel.item(tempoModel.cases[1]);function faster:isValid()return true end
provisional.equipped=faster
assert(provisional.api.getCurrentMeleeMode()=='NORMAL')
provisional:update(0)
assert(provisional.api.getCurrentMeleeMode()=='NORMAL')
near(provisional.api.getPowerMovementLockState().postReleaseRemainingSeconds,0)
for _,handler in ipairs(provisional.animationEnded)do
    handler('weapononehand',{startKey='chop start',stopKey='chop max attack',completion=1})
end
assert(provisional.api.getMeleeStrikeState().active,'previous Windup completion canceled the new Strike')
provisional.equipped=releasedWeapon;provisional:key();provisional:flush()
assert(#provisional.hits==1 and provisional.hits[1].attack.requiemMeleeMode=='NORMAL')
report('PASS: native release-before-update order freezes exact source/Normal mode and ignores completion of the preceding Windup')

-- Current logical Reach, forward arc, actor bounds, walls and space all qualify
-- at Hit. The existing Charge sweep is the only allowed earlier witness.
local geometry=fixture()
local chosen=geometry:target('chosen',0,69)
geometry:strike('NORMAL');geometry:key('chop min hit');geometry:key('chop hit','spellcast')
assert(#geometry.queue==0);geometry:key();geometry:flush()
assert(#geometry.hits==1 and geometry.hits[1].target==chosen)
near(geometry.hits[1].attack.hitPos.y,59);near(geometry.hits[1].attack.hitPos.z,40)
for _,case in ipairs({{'behind',0,-40},{'side',40,5},{'far',0,71},{'high',0,20,170},
    {'dead',0,40},{'other-cell',0,40},{'wall',0,40},{'visual-weapon-radius',0,71},{'distant',0,1000}})do
    local f=fixture();local target=f:target(case[1],case[2],case[3],case[4])
    if case[1]=='dead'then target.dead=true
    elseif case[1]=='other-cell'then target.cell={}
    elseif case[1]=='wall'then f:wall(0,20,40,20,1,100)
    elseif case[1]=='visual-weapon-radius'then
        target.visualBody={halfSize=vector(1000,1000,40),offset=vector(0,0,40)}
        f.actor.visualBody=target.visualBody
    end
    f:strike('NORMAL');f:key();f:flush();assert(#f.hits==0,case[1])
    assert(f.navBoundsQueries==0)
    if case[1]=='far'then
        local log=f.logs[#f.logs]
        assert(log:find('route=hit-key',1,true)and log:find('reason=reach',1,true)
            and log:find('gap=51.00 reach=50.00',1,true),log)
    elseif case[1]=='distant'then
        assert(f.rayQueries==4,'distant physical rejection exceeded the two bounded body-height samples')
        assert(f.logs[#f.logs]:find('reason=reach',1,true)
            and f.logs[#f.logs]:find('gap=980.00 reach=50.00',1,true),
            'distant actor was not rejected by its actual opposed physics surfaces')
    elseif case[1]=='visual-weapon-radius'then
        assert(f.logs[#f.logs]:find('reason=reach',1,true),'visual weapon bounds granted physical reach')
    end
end
-- Native user mark2 / swing24: the racer rendering box starts201.705 above
-- the tracked player body, yet both actual opposed surfaces are within115.2.
-- Use the captured world pose/visual bounds and an independent physical box
-- with the recorded target-bottom/player-top planes; no reach slack or native
-- navigator dimensions may stand in for those observed physical surfaces.
local function shiftedRacerFixture(reach)
    local f=fixture()
    f.actor.position=vector(4308.596680,-51911.945312,1128.595459)
    f.actor.rotation=rotation(1.709002,-1.102046)
    f.actor.body={halfSize=vector(40,40,66.5),offset=vector(0,0,66.5)}
    f.trackedHeight=1247.950195-f.actor.position.z
    f.equipped.stats.reach=reach/100;f.equipped.record.reach=reach/100
    local target=f:target('shifted-cliff-racer',4396.219238,-51928.429688,1197.209473)
    target.body={halfSize=vector(80,80,100),offset=vector(0,0,1340.961548-target.position.z+100)}
    local minX,maxX,minY,maxY=4304.954590,4760.419434,-52142.074219,-51723.839844
    local bottom,top=1449.655518,1618.321045
    target.visualBody={halfSize=vector((maxX-minX)/2,(maxY-minY)/2,(top-bottom)/2),
        offset=vector((maxX+minX)/2-target.position.x,(maxY+minY)/2-target.position.y,
            (top+bottom)/2-target.position.z)}
    return f,target
end
local shifted,shiftedTarget=shiftedRacerFixture(115.2)
shifted:strike('NORMAL');shifted:key();shifted:flush()
assert(#shifted.hits==1 and shifted.hits[1].target==shiftedTarget,
    'displaced rendering bounds rejected a genuine native-shaped racer surface contact')
local observed=shifted.hits[1].attack.hitPos
assert(math.abs(observed.z-1340.961548)<.001)
assert(math.abs(observed.x-4349.001465)<.01 and math.abs(observed.y+51919.546875)<.01)
-- Derive the tighter second ray's actual surface gap in the same copied pose.
local sourceMiddle=shifted.actor.position.z+shifted.trackedHeight/2
local targetMiddle=shiftedTarget.position.z+shiftedTarget.visualBody.offset.z
local closest=assert(require('scripts.Requiem.melee_contact_geometry').surfaceGap(
    shifted.modules['openmw.nearby'],shifted.actor,shiftedTarget,
    vector(shifted.actor.position.x,shifted.actor.position.y,sourceMiddle),
    vector(shiftedTarget.position.x,shiftedTarget.position.y,targetMiddle)))
assert(math.abs(closest-81.962956)<.01 and closest<115.2)
for _,offset in ipairs({-.001,0,.001})do
    local f,target=shiftedRacerFixture(closest+offset)
    f:strike('NORMAL');f:key();f:flush()
    if offset<0 then
        assert(#f.hits==0 and f.logs[#f.logs]:find('reason=reach',1,true),
            'displaced rendering bounds bypassed strict physical Reach')
    else
        assert(#f.hits==1 and f.hits[1].target==target,
            'physical Reach boundary was rejected by displaced rendering bounds')
    end
end
report('PASS: native-shaped airborne racer with shifted rendering bounds uses exact physics surfaces; original115.2 range and tighter physical boundary preserved without slack')
local low=fixture();low.actor.rotation=rotation(0,math.rad(80))
local lowTarget=low:target('low-downward',10,40)
lowTarget.body={halfSize=vector(10,10,10),offset=vector(0,0,10)}
low:strike('NORMAL');low:key();low:flush()
assert(#low.hits==1,'looking down distorted the horizontal cone for a low creature')
near(low.hits[1].attack.hitPos.z,10)
local yaw=fixture();yaw.actor.rotation=rotation(math.pi/2,0);yaw:target('yaw',40,0)
yaw:strike('NORMAL');yaw:key();yaw:flush();assert(#yaw.hits==1,'nonzero actor yaw reversed the front cone')
local uphill=fixture();local upper=uphill:target('uphill-low',0,40,60)
upper.body={halfSize=vector(10,10,10),offset=vector(0,0,10)}
uphill:strike('NORMAL');uphill:key();uphill:flush()
assert(#uphill.hits==1,'feet height difference incorrectly rejected overlapping bodies on a slope')
near(uphill.hits[1].attack.hitPos.z,68)
local downhill=fixture();downhill.actor.rotation=rotation(0,math.rad(45))
local lower=downhill:target('downhill-low',0,40,-30)
lower.body={halfSize=vector(10,10,10),offset=vector(0,0,10)}
downhill:strike('NORMAL');downhill:key();downhill:flush();assert(#downhill.hits==1,'separate body-height intervals lost a nearby target')
local lookingAway=fixture();lookingAway.actor.rotation=rotation(0,-math.rad(80))
local away=lookingAway:target('low-looking-up',10,40)
away.body=lowTarget.body
lookingAway:strike('NORMAL');lookingAway:key();assert(#lookingAway.queue==0)
assert(lookingAway.logs[#lookingAway.logs]:find('reason=pitch',1,true))
local eyeBlocked=fixture();eyeBlocked:target('visible-surface-hidden-eye',0,40)
eyeBlocked:wall(0,15,54,20,1,3)
eyeBlocked:strike('NORMAL');eyeBlocked:key();assert(#eyeBlocked.queue==0)
assert(eyeBlocked.logs[#eyeBlocked.logs]:find('reason=line-of-sight',1,true))
local fallbackHeight=fixture()
local overhead=fallbackHeight:target('centre-height-fallback',0,40,80)
overhead.visualBody={halfSize=vector(10,10,80),offset=vector(0,0,0)}
fallbackHeight:strike('NORMAL');fallbackHeight:key();fallbackHeight:flush()
assert(#fallbackHeight.hits==1 and fallbackHeight.rayQueries==4,
    'failed overlap-height surface did not try the single bounded body-centre sample')
for _,which in ipairs({'source','target'})do
    local f=fixture();local target=f:target('exact-'..which..'-surface',0,40)
    local object=which=='source'and f.actor or target
    object.visualBody=object.body
    object.body={halfSize=vector(10,10,40),offset=vector(200,0,40)}
    f:strike('NORMAL');f:key();assert(#f.queue==0,'unconfirmed '..which..' physics body granted contact')
    assert(f.logs[#f.logs]:find('reason='..which..'-surface',1,true))
end
local failedRay=fixture();failedRay:target('visible?',0,40);failedRay.rayError=true
failedRay:strike('NORMAL');failedRay:key();assert(#failedRay.queue==0)
local switched=fixture();switched:target('switch',0,40);switched:strike('NORMAL')
local another=tempoModel.item(tempoModel.cases[2]);function another:isValid()return true end
switched.equipped=another;switched:key();assert(#switched.queue==0,'same record replaced the release object')
local interrupted=fixture();interrupted:target('interrupted',0,40);interrupted:strike('NORMAL')
for _,handler in ipairs(interrupted.animationEnded)do
    handler('weapononehand',{startKey='chop max attack',stopKey='chop hit',completion=.4})
end
interrupted:key();assert(#interrupted.queue==0)
report('PASS: physical AABB-ray surface gap/actual hit position; exterior nav default excluded; yaw/downward pitch/low bodies/slopes, visual-weapon radius ignored, separate eye LOS, exact source/key/cancel guards and actionable MISS reason')

local evading=fixture({sprint=true,charge=true})
evading.actor.controls.movement=1
evading:target('in reach',0,40)
assert(evading:strike('POWER','thrust').chargeWindowActive)
evading:contactFrame(.01)
evading.dodging=true
evading.api.onPhysicalDodgeStarted()
assert(evading.api.getMeleeStrikeState().cancelled and not evading.api.getChargeStrikeState().active)
evading:key('thrust hit');evading:contactFrame(.1)
evading.dodging=false;evading:key('thrust hit');evading:flush()
assert(#evading.hits==0,'Dodge left a pending Power contact or swept Charge target')

local charge=fixture({sprint=true,charge=true})
charge.actor.controls.movement=1;charge.actor.controls.run=true
local crossed=charge:target('crossed',0,40)
local state=charge:strike('POWER','thrust');assert(state.chargeActive and state.chargeWindowActive)
charge:contactFrame(.01);crossed.position=vector(0,-130,0)
charge:key('thrust hit');charge:key('thrust hit');charge:contactFrame(1);charge:flush()
assert(#charge.hits==1 and charge.hits[1].target==crossed)
near(charge.hits[1].attack.hitPos.y,30);near(charge.hits[1].attack.hitPos.z,40)
assert(charge.actor.controls.movement==1 and charge.actor.controls.run==true,'contact changed Charge locomotion')
local sweep=fixture({sprint=true,charge=true});sweep.actor.controls.movement=1
local tunnel=sweep:target('tunnel',0,40);sweep:strike('POWER');sweep:contactFrame(.01)
tunnel.position=vector(0,-130,0)
sweep:update(1);sweep:contactFrame(balance.combat.powerAttackMovement.chargeContactAssist.nativeHitGraceSeconds+1e-6)
sweep:key();sweep:flush();assert(#sweep.hits==1)
local cancel=fixture({sprint=true,charge=true});cancel.actor.controls.movement=1
cancel:target('cancel',0,40);cancel:strike('POWER');cancel:contactFrame(.01)
for _,handler in ipairs(cancel.animationEnded)do
    handler('weapononehand',{startKey='chop max attack',stopKey='chop hit',completion=.3})
end
cancel:contactFrame(1);cancel:key();assert(#cancel.queue==0,'canceled Charge replayed its swept witness')
report('PASS: one shared Charge swept witness/Hit/terminal fallback, no duplicate native replay, cancellation and unchanged locomotion')

-- Current-save counter survives timing reset. Saved victim receipts suppress a
-- delivery already processed; saving a candidate cannot recreate it on load.
local save=fixture();local victim=save:target('save',0,40)
save:strike('NORMAL');save:key();local savedPacket=save.queue[1].data;save:flush()
local playerSave=save.assist.engineHandlers.onSave();local victimSave=victim.adapter.save()
save:reset();save.assist.engineHandlers.onLoad(playerSave);victim.adapter.load(victimSave)
save:contactFrame(1);save:key();assert(#save.queue==0)
assert(not victim.adapter.onFallback(victim,savedPacket))
save:strike('NORMAL');save:key();assert(save.queue[1].data.contactId~=savedPacket.contactId)
assert(save.queue[1].data.serial==savedPacket.serial,'test did not exercise reset attack serial')
save:flush();assert(#save.hits==2)
local queued=fixture({sprint=true,charge=true});queued.actor.controls.movement=1
queued:target('queued',0,40);queued:strike('POWER');queued:contactFrame(.01)
local pendingSave=queued.assist.engineHandlers.onSave()
queued:reset();queued.assist.engineHandlers.onLoad(pendingSave);queued:contactFrame(1);assert(#queued.queue==0)
local errorCase=fixture();local errorVictim=errorCase:target('error',0,40)
errorCase:strike('NORMAL');errorCase:key();local failedPacket=errorCase.queue[1].data
errorCase.combatError=true;errorCase:flush()
assert(#errorCase.hits==1 and not errorVictim.adapter.onFallback(errorVictim,failedPacket))
report('PASS: saved monotonic contact identity/current-save victim receipts, no resumed candidate/contact, and consume before Combat error')

local guards=fixture();local guarded=guards:target('guards',0,40)
guards:strike('NORMAL');guards:key();local packet=guards.queue[1].data
local function altered(field,value)
    local copy={};for key,entry in pairs(packet)do copy[key]=entry end;copy[field]=value;return copy
end
for _,change in ipairs({{'weaponId','wrong'}, {'serial',0}, {'serial',1.5}, {'mode','OTHER'},
    {'rawCharge',1},{'contactId','owned-melee:other:1'},{'contactId','owned-melee:player:0'},
    {'attackType','garbage'},{'hitPos',false}})do
    assert(not guarded.adapter.onFallback(guarded,altered(change[1],change[2])),change[1])
end
local Combat=guards.modules['openmw.interfaces'].Combat
local native={attacker=guards.actor,weapon=guards.equipped,sourceType=Combat.ATTACK_SOURCE_TYPES.Melee}
assert(guarded.adapter.suppressNative(native))
native.requiemOwnedMelee=true;assert(not guarded.adapter.suppressNative(native));native.requiemOwnedMelee=nil
native.sourceType=Combat.ATTACK_SOURCE_TYPES.Ranged;assert(not guarded.adapter.suppressNative(native))
native.sourceType=Combat.ATTACK_SOURCE_TYPES.Melee
native.attacker={type=guards.modules['openmw.types'].NPC};assert(guarded.adapter.suppressNative(native))
balance.combat.meleeContact.npc.enabled=false;assert(not guarded.adapter.suppressNative(native))
balance.combat.meleeContact.npc.enabled=true
local held=guards.equipped
held.record.enchant='external-strike';guards.modules['openmw.core'].magic.enchantments.records['external-strike']={type=1}
assert(not guards.rules.ownsPhysicalContact(held));native.attacker=guards.actor
assert(not guarded.adapter.suppressNative(native),'unreviewed native strike lost its existing owner')
held.record.enchant=nil;held.record.type=5;held.staffProfile={kind='channel'}
assert(not guards.rules.ownsPhysicalContact(held),'casting staff acquired a melee contact owner')
report('PASS: actual shared physical ownership, packet/identity/type/mode guards, early native suppression scope, unsupported native strike/casting staff isolation')

local isolated=fixture()
local profile=balance.enchantingMvp.elementalMelee.profiles[1]
local visible,payload=isolated:elementalSource(profile)
local _,logical,descriptor=isolated.rules.meleeSource(isolated.equipped)
assert(require('scripts.Requiem.equipment_display_effects').matchesContact(visible.effects,payload.effects)
    and logical.id==visible.id and logical.effects==payload.effects
    and descriptor.payloadEnchantmentId==payload.id,'logical source lost isolated payload authority')
isolated.modules['openmw.core'].magic.enchantments.records[payload.id]=nil
assert(isolated.rules.meleeSource(isolated.equipped)==nil,'missing payload granted enchantment authority')
assert(isolated.rules.ownsPhysicalContact(isolated.equipped),'missing magic payload disabled physical weapon contact')
report('PASS: inert visible summaries/private real payload source proxy; missing payload rejects magic authority while preserving physical ownership')

-- Forced native misses zero the engine's attack strength and can request a
-- fully skipped Strike plus small follow. The owned route recovers the actual
-- released Normal/Power visual; its gameplay timings remain unchanged.
local function visualKeys(f,direction,minimum)
    f.keyTimes[direction..' start']=0
    f.keyTimes[direction..' max attack']=1
    f.keyTimes[direction..' min hit']=minimum and 1.1 or nil
    f.keyTimes[direction..' hit']=1.25
    for name,duration in pairs({small=.25,medium=.65,large=.90})do
        f.keyTimes[direction..' '..name..' follow start']=1.25
        f.keyTimes[direction..' '..name..' follow stop']=1.25+duration
    end
end
local function releaseVisual(f,mode,direction)
    local normal=f.api.getCurrentNormalWindupSeconds()
    local power=f.api.getCurrentPowerThresholdSeconds()
    if mode=='POWER'then f:power(power+1e-6)else f:normal((normal+power)/2)end
    return f:play(direction..' max attack',direction..' hit',{startPoint=1,startpoint=1})
end
for _,direction in ipairs({'chop','slash','thrust'})do
    for _,mode in ipairs({'NORMAL','POWER'})do
        local f=fixture();visualKeys(f,direction,true)
        local expected=tempoModel.expected(tempoModel.cases[2])
        local strike=releaseVisual(f,mode,direction)
        local point=mode=='POWER'and 0 or .2 -- (1-.5)*(1.1-1)/(1.25-1)
        near(strike.startPoint,point);near(strike.startpoint,point)
        local duration=mode=='POWER'and expected.powerStrike or expected.normalStrike
        near(.25*(1-strike.startPoint)/strike.speed,duration)
        local before=f.api.getPowerMovementLockState().postReleaseRemainingSeconds
        local follow=f:play(direction..' small follow start',direction..' small follow stop',{
            startkey=direction..' small follow start',stopkey=direction..' small follow stop',startpoint=1})
        local size=mode=='POWER'and'large'or'medium'
        assert(follow.startKey==direction..' '..size..' follow start'and follow.startkey==follow.startKey)
        assert(follow.stopKey==direction..' '..size..' follow stop'and follow.stopkey==follow.stopKey)
        near(follow.startPoint,0);near(follow.startpoint,0)
        if mode=='POWER'then
            near(follow.speed,balance.combat.attackTempo.powerRecoveryNativeVisualPlaybackSpeed)
            near(before,expected.powerStrike+expected.powerRecovery)
        else near(.65/follow.speed,expected.normalRecovery)end
        near(f.api.getPowerMovementLockState().postReleaseRemainingSeconds,before)
    end
end
local missing=fixture();visualKeys(missing,'chop',false)
missing.keyTimes['chop medium follow start']=nil;missing.keyTimes['chop medium follow stop']=nil
local start=releaseVisual(missing,'NORMAL','chop');near(start.startPoint,.5)
local follow=missing:play('chop small follow start','chop small follow stop')
assert(follow.startKey=='chop small follow start'and follow.stopKey=='chop small follow stop')
for _,kind in ipairs({'foreign-native','unarmed','ranged','staff-cast'})do
    local f=fixture();visualKeys(f,'chop',true)
    if kind=='foreign-native'then
        f.equipped.record.enchant='unsupported-native'
        f.modules['openmw.core'].magic.enchantments.records['unsupported-native']={type=1}
    elseif kind=='unarmed'then f.equipped=nil
    elseif kind=='ranged'then f.equipped.record.type=9 end
    if kind~='ranged'then
        f:normal((f.api.getCurrentNormalWindupSeconds()+f.api.getCurrentPowerThresholdSeconds())/2)
    end
    local options=f:play('chop max attack','chop hit',{startPoint=1,requiemStaffCast=kind=='staff-cast'})
    near(options.startPoint,1)
    local native=f:play('chop small follow start','chop small follow stop',{requiemStaffCast=kind=='staff-cast'})
    assert(native.startKey=='chop small follow start'and native.stopKey=='chop small follow stop',kind)
end
report('PASS: native-failure startPoint1 repaired from released Normal/Power and min-hit ratio for all directions; medium/large follows preserve central phase/mechanical timing, missing-key and non-owned/ranged/unarmed/staff isolation')
cfg.diagnostics.enabled = diagnosticEnabled
return {fixture=fixture, vector=vector}
