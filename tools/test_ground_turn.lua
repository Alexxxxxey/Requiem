-- Exercise the armed carry owner while native idle and turn clocks overlap.
local actor={controls={}}
local mask={LowerBody=1,Torso=2,LeftArm=4,RightArm=8,All=15}
local native,override,shield,first,twoHanded,missing
local playing,starts,speeds,counts,optionsByName={},{},{},{},{}
local swing, guard
local animation={
    BONE_GROUP=mask,BLEND_MASK=mask,PRIORITY={Default=0,Movement=3,Jump=4,Hit=6,Weapon=7,Block=8,Knockdown=9},
    hasAnimation=function() return true end,
    hasGroup=function(_,name) return name~=missing end,
    isPlaying=function(_,name) return playing[name]~=nil end,
    getCurrentTime=function(_,name) return playing[name] end,
    getSpeed=function(_,name) return speeds[name] or .5 end,
    setSpeed=function(_,name,value) speeds[name]=value end,
    cancel=function(_,name) playing[name]=nil end,
    getTextKeyTime=function(_,key)
        if key=='weapononehand: equip stop' then return 10.9 end
        if key=='weapononehand: equip attach' then return 10.38 end
        local percent,mark=key:match('^rqdrawbelt(%d+): (%a+)$')
        if percent then return 32*(tonumber(percent)+(mark=='stop' and 1 or 0)) end
        if key:find(' plant',1,true) then
            local left=key:find('left plant',1,true)
            local side=key:find('runright:',1,true) or key:find('runleft:',1,true)
            return 10+(side and (left and .6 or .1) or (left and .2 or .7))
        end
        return key:match(': loop stop$') and 11 or key:match(': stop$') and 11 or 10
    end,
    getActiveGroup=function(_,lane)
        local draw='requiemsworddraw'
        if playing[draw] and (lane~=mask.LowerBody or optionsByName[draw].blendMask==mask.All) then return draw end
        if lane==mask.LowerBody then
            for name in pairs(playing) do
                if name:match('^rqdrawbelt') then return name end
            end
        end
        if lane==mask.Torso then
            for name in pairs(playing) do
                if name:match('^requiemshieldalign') or name=='requiemsprintshieldcarry' then return name end
            end
        end
        if guard and (lane==mask.LeftArm or lane==mask.RightArm and not guard:match('^requiemguardshield')) then return guard end
        if lane==mask.LeftArm then
            for name in pairs(playing) do
                if name:match('^requiemshieldgrip') then return name end
            end
        end
        if swing and lane~=mask.LowerBody then return swing end
        if override then return override end
        if lane~=mask.LowerBody then
            for name in pairs(playing) do
                if name:match('^requiemshieldfront') then return name end
            end
        end
        for name in pairs(playing) do
            if name:match('^requiemgroundshield') then return name end
            if lane==mask.RightArm and name:match('^requiemcarry') then return name end
            if name:match('^requiemgroundrunright$') or name:match('^requiemgroundrunleft$')
                or name:match('^requiemgroundwalkright$') or name:match('^requiemgroundwalkleft$') then return name end
            if lane~=mask.RightArm and name:match('^requiemground') then return name end
        end
        return native
    end,
}
package.loaded['openmw.animation']=animation
package.loaded['openmw.self']=actor
package.loaded['openmw.camera']={MODE={FirstPerson=1},getMode=function() return first and 1 or 2 end}
package.loaded['openmw.types']={
    Armor={TYPE={Shield=1},objectIsInstance=function(item) return item==true end,
        record=function() return {type=1} end},
    Actor={STANCE={Weapon=1},EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},getStance=function() return 1 end,
        isOnGround=function() return true end,isSwimming=function() return false end,canMove=function() return true end,
        getCurrentSpeed=function() return 150 end,
        getEquipment=function(_,slot) if slot==2 then return {} end return shield end},
    Weapon={objectIsInstance=function() return true end,record=function() return {type=1} end},
}
package.loaded['scripts.Requiem.weapon_specializations']={forWeaponType=function()
    return {skill=twoHanded and 'twohanded' or 'onehanded'}
end}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(name,options)
    optionsByName[name]=options
    starts[name]=options.startPoint
    counts[name]=(counts[name] or 0)+1
    playing[name]=10+options.startPoint
    local percent=name:match('^rqdrawbelt(%d+)$')
    if percent then playing[name]=32*(tonumber(percent)+options.startPoint) end
end}}
setmetatable(animation.PRIORITY,{__index=function(_,key)error('Unknown engine priority '..tostring(key))end})
local owner=require('scripts.Requiem.ground_carry_animation').new()
local function update() owner.update(.05,true) end
local function selectNative(name)
    if native and native~='idle1h' then playing[native]=nil end
    native=name
    playing[native]=10.02
end
selectNative('idle1h')
update()
assert(playing.requiemgroundidle)
selectNative('turnright1h')
override=native
assert(owner.isMoving(),'native turn should wake the idle update')
update()
override=nil
assert(starts.requiemgroundturnright==0 and starts.requiemcarryturnright==0)
speeds.turnright1h=.85
update()
assert(speeds.requiemgroundturnright==.85 and speeds.requiemcarryturnright==.85)
playing.requiemgroundturnright=10.38
selectNative('turnleft1h')
update()
assert(math.abs(starts.requiemgroundturnleft-.62)<1e-6)
assert(starts.requiemcarryturnleft==starts.requiemgroundturnleft and not playing.requiemgroundturnright)
selectNative('idle1h')
update()
assert(playing.requiemgroundidle and not playing.requiemgroundturnleft)

selectNative('turnright1h')
override=native
update()
override=nil
for _,reason in ipairs({'shield','two-handed','first person','movement','sneak','jump','attack'}) do
    assert(playing.requiemgroundturnright)
    shield,first,twoHanded=reason=='shield',reason=='first person',reason=='two-handed'
    actor.controls={movement=reason=='movement' and 1 or 0,sneak=reason=='sneak',jump=reason=='jump'}
    override=reason=='attack' and 'weapononehand' or nil
    update()
    assert(not playing.requiemgroundturnright and not playing.requiemcarryturnright,reason)
    shield,first,twoHanded,override=nil,nil,nil,nil
    actor.controls={}
    update()
end
owner.reset()
missing='requiemcarryturnright'
update()
assert(not playing.requiemgroundturnright and playing.turnright1h,'unavailable carry must release to native')
print('PASS stationary one-handed turns, native rates, reversal phase, reset and action handoffs')

-- OpenMW can spend several updates in the native run entrance.
for _,direction in ipairs({'forward','back'}) do
    owner.reset(); missing=nil; playing={}
    local carrier='run'..direction..'1h'
    actor.controls={run=true,movement=direction=='forward' and 1 or -1}
    local keys=animation.getTextKeyTime
    animation.getTextKeyTime=function(object,key)
        if key==carrier..': start' then return 9.8 end
        return keys(object,key)
    end
    selectNative(carrier); playing[carrier]=9.86; update()
    for _,prefix in ipairs({'requiemground','requiemcarry'}) do
        local options=optionsByName[prefix..'run'..direction]
        assert(options and options.startKey=='start' and math.abs(options.startPoint-.05)<1e-6,
            'missing first frames of '..carrier)
    end
    animation.getTextKeyTime=keys
end

for _,pair in ipairs({{'runforward',1,'right',1},{'runback',-1,'left',-1}}) do
    owner.reset();missing=nil;playing={};counts={}
    local carrier=pair[1]..'1h'
    local diagonal='requiemground'..pair[1]..pair[3]
    local side='requiemgroundrun'..pair[3]
    actor.controls={run=true,movement=pair[2],sideMovement=pair[4]}
    selectNative(carrier);update()
    playing[diagonal]=10.35
    actor.controls.movement=0;update()
    assert(playing[diagonal]==10.35,'inserted a straight gait ahead of the side run')
    selectNative('run'..pair[3]..'1h');override=native;update();override=nil
    assert(math.abs(starts[side]-.75)<1e-6,'diagonal-to-side lost the supporting foot')
    for _,cut in ipairs({'requiemgroundchopright','requiemgroundchopleft'}) do
        swing=cut;update();assert(counts[side]==1 and playing[side])
    end
    swing=nil
    actor.controls.movement=pair[2];update()
    assert(counts[side]==1 and playing[side],'replayed stock side while waiting for the diagonal')
    playing[side]=10.8
    selectNative(carrier);override=native;update();override=nil
    assert(math.abs(starts[diagonal]-.4)<1e-6 and starts[carrier]==starts[diagonal])
    swing='requiemgroundchopleft';update();swing=nil;update()
    assert(counts[diagonal]==2 and playing[diagonal],'attack restarted the diagonal')
end
print('PASS continuous armed runs during both cuts and both diagonal/side handoffs with matching footsteps')

-- Guard has priority on both arms. Raising and lowering mid-stride must
-- leave the same foot planted and let the carry hand resume on release.
for _,case in ipairs({
    {'idle1h','idle',0,0}, {'turnleft1h','turnleft',0,0},
    {'walkforward1h','walkforward',1,0}, {'walkleft1h','walkleft',0,-1},
    {'requiemjogback','jogback',-1,0}, {'runforward1h','runforwardright',1,1},
    {'runright1h','runright',0,1},
}) do
    for _,family in ipairs({'requiemguardsword','requiemguardsupported'}) do
        owner.reset(); playing={}; counts={}
        actor.controls={movement=case[3],sideMovement=case[4]}
        selectNative(case[1]); update()
        local body='requiemground'..case[2]
        assert(playing[body],body)
        playing[body]=10.37
        for _,arms in ipairs({family,family,family..'lower',false}) do
            guard=arms; update()
            assert(playing[body]==10.37 and counts[body]==1,body..' restarted under '..tostring(arms))
            if arms then assert(animation.getActiveGroup(actor,mask.RightArm)==arms) end
        end
    end
end
owner.reset();playing={};actor.controls={}
selectNative('idle1h');guard='requiemguardsupported';update()
assert(playing.requiemgroundidle,'stopping with Guard already up lost the armed idle')
guard='requiemcastwardright';update()
assert(not playing.requiemgroundidle,'a foreign action was treated as a one-handed Guard')
print('PASS one-handed stance, turn, walk and run keep their footwork through weapon Guard')

for _,gait in ipairs({'walkleft','walkright','runleft','runright'}) do
    owner.reset(); playing={}; counts={}; guard=nil; shield=true
    local side=gait:match('left$') and -1 or 1
    actor.controls={movement=0,sideMovement=side,run=gait:match('^run')~=nil}
    selectNative(gait..'1h'); owner.update(.05,false)
    local group='requiemgroundshield'..gait
    assert(playing[group] and not playing[native],gait)
    for _,cut in ipairs({'requiemshieldchopright','requiemshieldchopleft'}) do
        swing=cut; update()
        assert(playing[group] and counts[group]==1,'shield cut restarted the gait')
    end
    swing=nil
    guard='requiemguardshield'; update()
    assert(counts[group]==1 and playing[group],'raising the shield restarted the stride')
    guard=nil;shield=nil;update()
    assert(not playing[group],'shield gait remained after unequipping it')
    shield='torch';update();assert(not playing[group])
    shield=true;twoHanded=true;update();assert(not playing[group])
    twoHanded=false; actor.controls.movement=1;update()
    assert((playing[group]~=nil)==(gait:match('^walk')~=nil),'native lateral step during a diagonal transfer')
end
for _,withShield in ipairs({false,true}) do
    for _,gait in ipairs({'walkleft','walkright','runleft','runright'}) do
        owner.reset(); playing={}; shield=withShield or nil; guard=nil
        local foot=gait:match('left$') or 'right'
        actor.controls={movement=0,sideMovement=foot=='left' and -1 or 1}
        selectNative('jump1h'); owner.update(.05,true,foot)
        selectNative(gait..'1h'); update()
        local group='requiemground'..(withShield and 'shield' or '')..gait
        assert(optionsByName[group].startKey=='loop start')
        if gait:match('^walk') then
            local capture=withShield and gait or foot=='left' and 'walkright' or 'walkleft'
            local distance=require('scripts.Requiem.balance_config').movement.shieldStrafeDistance[capture]
            assert(math.abs(optionsByName[group].speed*distance-150)<1e-6,'gait cadence: '..group)
        end
        local plant=animation.getTextKeyTime(actor,group..': '..foot..' plant')
        assert(math.abs(starts[group]-(plant-10))<1e-6,'touchdown started on the wrong foot: '..group)
    end
end
print('PASS four shield strafes, shield Guard and off-hand changes')

for _,direction in ipairs({'forward','back'}) do
    for _,side in ipairs({'left','right'}) do
        owner.reset(); playing={}; counts={}; shield=true; guard=nil
        local f=direction=='forward' and 1 or -1
        local s=side=='right' and 1 or -1
        local walk='requiemgroundshieldwalk'..direction
        local strafe='requiemgroundshieldwalk'..side
        actor.controls={movement=f,sideMovement=s}
        selectNative('walk'..direction..'1h');update()
        assert(playing[walk] and playing['requiemshieldfrontwalk'..direction],walk)
        playing[walk]=10.37
        actor.controls.sideMovement=0;update()
        actor.controls.sideMovement=-s;update()
        guard='requiemguardshield';actor.controls.run=true;update()
        assert(playing['requiemshieldfrontwalk'..direction] and playing[walk]==10.37 and counts[walk]==1)
        guard=nil;actor.controls.run=false;actor.controls.sideMovement=s;actor.controls.movement=0;update()
        assert(playing[walk]==10.37)
        selectNative('walk'..side..'1h');override=native;update();override=nil
        assert(math.abs(starts[strafe]-.37)<1e-6 and not playing[walk])
        playing[strafe]=10.63;actor.controls.movement=f;update()
        assert(counts[strafe]==1)
        selectNative('walk'..direction..'1h');override=native;update();override=nil
        assert(math.abs(starts[walk]-.63)<1e-6 and counts[walk]==2 and not playing[strafe])
        actor.controls.run=true
        selectNative('run'..direction..'1h');override=native;update();override=nil;update()
        assert(not playing[walk] and playing[native] and playing['requiemshieldfront'..native])
    end
end
print('PASS four shield walking diagonals, steady foot phase, strafe transfers, Guard-limited walk and diagonal Run')

-- Straight shield Run is independently reversible. A move onto a different
-- cardinal axis keeps the outgoing gait until the native direction changes.
local config=require('scripts.Requiem.balance_config').movement
assert(config.shieldStraightRunEnabled==false,'the trial straight Run must be off by default')
config.shieldStraightRunEnabled=true
for _,gait in ipairs({'idle','walkforward','walkback','runforward','runback','jogback'}) do
    owner.reset(); playing={}; counts={}; shield=true; guard=nil
    local idle=gait=='idle'
    local forward=gait:match('back$') and -1 or 1
    actor.controls={movement=idle and 0 or forward}
    selectNative(gait=='jogback' and 'requiemjogback' or gait..'1h'); update()
    local name='requiemgroundshield'..(gait=='jogback' and 'runback' or gait)
    assert(playing[name],gait)
    guard='requiemguardshield'; update(); guard=nil; update()
    assert(counts[name]==1 and playing[name],name..' restarted under Guard')
    if not idle then
        actor.controls={sideMovement=1}; update()
        assert(playing[name],'cardinal transfer lost outgoing shield stride')
        selectNative('runright1h');override=native;update();override=nil
        assert(playing.requiemgroundshieldrunright and not playing[name])
    end
end
config.shieldStraightRunEnabled=false
for _,gait in ipairs({'idle','walkforward','walkback','runforward','runback','jogback','walkright','walkleft','runright','runleft'}) do
    owner.reset();playing={};counts={}
    local side=gait:match('left$') and -1 or gait:match('right$') and 1 or 0
    actor.controls={movement=(side~=0 or gait=='idle') and 0 or gait:match('back$') and -1 or 1,sideMovement=side}
    selectNative(gait=='jogback' and 'requiemjogback' or gait..'1h');update()
    local stock=gait=='runforward' or gait=='runback' or gait=='jogback'
    local lower=stock and native or 'requiemgroundshield'..gait
    local posture='requiemshieldfront'..(lower:match('^requiemgroundshield(.+)$') or lower)
    local opts=assert(optionsByName[posture])
    assert(opts.blendMask==mask.Torso+mask.LeftArm+mask.RightArm and opts.priority==animation.PRIORITY.Movement+1)
    assert(animation.getActiveGroup(actor,mask.LeftArm)==posture and owner.ownsGroup(posture),gait)
    playing[lower]=10.36
    for _,state in ipairs({'requiemguardshield','requiemguardshieldhit','requiemguardshieldbash','requiemguardshieldlower',false}) do
        guard=state;update()
        assert(animation.getActiveGroup(actor,mask.Torso)==posture and counts[posture]==1,gait)
        assert(animation.getActiveGroup(actor,mask.RightArm)==posture,gait)
        assert(animation.getActiveGroup(actor,mask.LeftArm)==(state or posture),gait)
        assert(animation.getActiveGroup(actor,mask.LowerBody)==lower and playing[lower]==10.36,gait)
    end
    swing='requiemcastwardleft';update()
    assert(not playing[posture],'spell must own its lanes');swing=nil;update()
    shield=nil;update();assert(not playing[posture]);shield=true
end
owner.reset()
actor.controls={}
selectNative('idle1h');update()
first=true;update();assert(not playing.requiemshieldfrontidle);first=false
missing='requiemshieldfrontidle';update()
assert(playing.requiemgroundshieldidle and not playing.requiemshieldfrontidle)
missing=nil;update();assert(playing.requiemshieldfrontidle)
local stage='lift16'
require('openmw.interfaces').RequiemGuard={getGroundShieldPose=function() return stage end}
guard='requiemguardshield'
update()
local fitted='requiemguardshieldposeidlelift16'
local opts=assert(optionsByName[fitted])
assert(opts.blendMask==mask.LeftArm and opts.priority==animation.PRIORITY.Block+1)
update()
assert(counts[fitted]==1,'held shield pose restarted each frame')
stage='bash3';update()
assert(playing.requiemguardshieldposeidlebash3 and counts.requiemshieldfrontidle,'bash lost its gait')
first=true;update();assert(not playing.requiemguardshieldposeidlebash3)
first=false;guard=nil
local restored=require('scripts.Requiem.ground_carry_animation').new()
playing.requiemshieldfrontwalkright=10.4
playing.requiemguardshieldposewalkrightlift16=10.4
override='knockout'
restored.reset();assert(not playing.requiemshieldfrontidle,'restored posture survived reset')
assert(not playing.requiemshieldfrontwalkright,'hidden shield torso loop survived reset')
assert(not playing.requiemguardshieldposewalkrightlift16,'hidden shield arm survived reset')
print('PASS lowered shield, Guard and release across all cardinal gaits, restored straight Run and independent trial switch')

-- Charged swings can hold a key and skip to any of three follow-throughs.
playing={};counts={};shield=true;first=false;guard=nil;override=nil
selectNative('idle1h');owner.updateAction()
for _,src in ipairs({'weapononehand','jump1h','requiemjumpforward','requiemdodgestepshieldrunleft'}) do
    selectNative(src);playing[src]=10.2
    local name='requiemshieldalign'..src
    owner.updateAction()
    assert(optionsByName[name].blendMask==mask.Torso and math.abs(starts[name]-.2)<1e-6)
    owner.updateAction();assert(speeds[name]==0 and counts[name]==1,'held source advanced or restarted')
    playing[src]=10.65;owner.updateAction()
    assert(math.abs(starts[name]-.65)<1e-6 and counts[name]==2,'follow-through missed clock change')
    shield=false;owner.updateAction();assert(not playing[name] and playing[src])
    shield=true;owner.updateAction();first=true;owner.updateAction();assert(not playing[name])
    first=false
end
print('PASS shield actions follow held and segmented clocks, release native arms, first person and off-hand changes')

-- Both outfit clocks use the same upper-body motion. Equipping the shield
-- mid-stride must adopt that foot phase and leave the lower-body loop alone.
playing={};counts={};shield=nil;first=false
for _,src in ipairs({'requiemsprintforward','requiemsprintforwarddress'}) do
    selectNative(src);playing[src]=10.35
    owner.updateAction()
    local sword,plate='requiemsprintswordcarry','requiemsprintshieldcarry'
    assert(owner.ownsGroup(sword) and optionsByName[sword].blendMask==mask.RightArm)
    assert(math.abs(starts[sword]-.35)<1e-6 and optionsByName[sword].forceLoop)
    shield=true;owner.updateAction()
    assert(not playing[sword] and owner.ownsGroup(plate) and math.abs(starts[plate]-.35)<1e-6)
    assert(optionsByName[plate].blendMask==mask.Torso+mask.LeftArm+mask.RightArm)
    local count=counts[plate]
    playing[plate]=10.01;playing[src]=10.01;owner.updateAction()
    assert(counts[plate]==count and speeds[plate]~=0,'sprint overlay restarted or froze at loop seam')
    shield='torch';owner.updateAction();assert(not playing[plate] and playing[src])
    shield=nil;twoHanded=true;owner.updateAction();assert(not playing[sword]);twoHanded=false
    owner.updateAction();first=true;owner.updateAction();assert(not playing[sword]);first=false
end
print('PASS one-handed Sprint and dress clocks, free arm, shield handoff, loop seam, torch, two-handed and first person')

playing={};counts={};shield=true;first=true
for _,src in ipairs({'idle1h','walkleft1h','runback1h','sneakforward1h','jump1h','weapononehand','requiemdodgeleft','hit2','knockdown'}) do
    selectNative(src);playing[src]=10.35
    owner.updateAction();owner.updateAction()
    local name='requiemshieldgrip'..src
    assert(playing[name] and counts[name]==1 and optionsByName[name].blendMask==mask.LeftArm,src)
    assert(math.abs(starts[name]-.35)<1e-6 and speeds[name]==0,src)
end
guard='requiemguardshield';owner.updateAction()
assert(not playing.requiemshieldgripknockdown)
guard=nil;selectNative('idle1h');owner.updateAction();assert(owner.ownsGroup('requiemshieldgripidle1h'))
swing='requiemshieldchopright';owner.updateAction();assert(not playing.requiemshieldgripidle1h)
swing=nil;owner.updateAction();shield=false;owner.updateAction()
assert(not playing.requiemshieldgripidle1h and playing.idle1h)
shield=true;owner.updateAction();first=false;owner.updateAction();assert(not playing.requiemshieldgripidle1h)
print('PASS first-person shield grip follows native clocks and yields to Guard, sword cuts, equipment and camera changes')

owner.reset();playing={};counts={};shield=nil;first=false
actor.controls={}
selectNative('weapononehand')
local draw='requiemsworddraw'
playing[native]=10.2;owner.updateAction()
assert(optionsByName[draw].blendMask==mask.All and math.abs(starts[draw]-.2/.9)<1e-6 and owner.isMoving())
owner.updateAction();assert(counts[draw]==1 and speeds[draw]==0)
actor.controls.movement=1
owner.updateAction()
assert(optionsByName[draw].blendMask==mask.Torso+mask.LeftArm+mask.RightArm and counts[draw]==2)
playing[native]=10.91;owner.updateAction();assert(not playing[draw] and playing[native])
playing[native]=10.3
for _,reason in ipairs({'sneak','jump','first person','offhand','two-handed','missing'}) do
    actor.controls={sneak=reason=='sneak',jump=reason=='jump'}
    first,twoHanded=reason=='first person',reason=='two-handed'
    shield=reason=='offhand' and 'torch' or nil
    missing=reason=='missing' and draw or nil
    owner.updateAction();assert(not playing[draw],reason)
end
missing=nil;owner.updateAction();assert(playing[draw])
owner.reset();assert(not playing[draw] and playing[native])
print('PASS one-handed draw clock, stationary and moving masks, native equip end, equipment and camera handoffs')

playing={};counts={};actor.controls={movement=1}
selectNative('walkforward1h');update()
local stride='requiemgroundwalkforward'
assert(playing[stride]);playing[stride]=10.37
override='weapononehand';playing[override]=10.35;owner.updateAction()
assert(not playing.rqdrawbelt39)
playing[override]=10.4;owner.updateAction()
local belt='rqdrawbelt44'
assert(optionsByName[belt].blendMask==mask.LowerBody and optionsByName[belt].priority==animation.PRIORITY.Movement+1)
assert(math.abs(starts[belt]-10.37/32)<1e-8)
owner.updateAction();assert(counts[belt]==1)
playing[override]=10.45;playing[stride]=10.42;owner.updateAction()
assert(not playing[belt] and math.abs(starts.rqdrawbelt50-10.42/32)<1e-8)
owner.reset();assert(not playing.rqdrawbelt50);override=nil
print('PASS walking draw keeps belt contact on the equip clock and legs on the stride clock')

local equipHook=require('scripts.Requiem.ground_carry_animation').onWeaponEquip
for _,case in ipairs({{'equip',false,nil,false,.7},{'equip',false,nil,true,.7},
    {'unequip',false,nil,false,1},{'equip',true,nil,false,1},{'equip',false,true,false,1},
    {'chop',false,nil,false,1}}) do
    actor.controls={movement=case[4] and 1 or 0}
    first,shield=case[2],case[3]
    local o={startKey=case[1]..' start',stopKey=case[1]..' stop',speed=.8}
    equipHook('weapononehand',o)
    assert(math.abs(o.speed-.8*case[5])<1e-8,case[1])
end
print('PASS draw tempo scales the actual native equip and attach clock in the supported views and stances')
