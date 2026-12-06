-- Exercise the armed carry owner while native idle and turn clocks overlap.
local actor={controls={}}
local mask={LowerBody=1,Torso=2,LeftArm=4,RightArm=8,All=15}
local stance=1
local native,override,shield,first,twoHanded,missing
local weaponType=1
local rightItem={recordId="fixture"}
local playing,starts,speeds,counts,optionsByName={},{},{},{},{}
local swing, guard, leftOverlay
local animation={
    BONE_GROUP=mask,BLEND_MASK=mask,PRIORITY={Default=0,Movement=3,Jump=4,Hit=6,Weapon=7,Block=8,Knockdown=9},
    hasBone=function(_,name) return name~=missing end,
    hasAnimation=function() return true end,
    hasGroup=function(_,name) return name~=missing end,
    isPlaying=function(_,name) return playing[name]~=nil end,
    getCurrentTime=function(_,name) return playing[name] end,
    getSpeed=function(_,name) return speeds[name] or .5 end,
    setSpeed=function(_,name,value) speeds[name]=value end,
    cancel=function(_,name) playing[name]=nil end,
    getTextKeyTime=function(_,key)
        if key=='requiemshieldalignweapononehand: stop' then return 13 end
        if key=='weapononehand: unequip start' then return 14 end
        if key=='weapononehand: unequip stop' then return 14.9 end
        if key=='weapononehand: equip stop' then return 10.9 end
        if key:match('shield: grip phase$') then return 10+(key:match('sheath') and .58 or .42) end
        if key:match('shield: blade end$') then return 10+(key:match('sheath') and .30 or .70) end
        if key=='weapononehand: equip attach' then return 10.38 end
        local percent,mark=key:match('^rqdrawbelt(%d+): (%a+)$')
        if not percent then percent,mark=key:match('^rqcrouchbelt(%d+): (%a+)$') end
        if percent then return 32*(tonumber(percent)+(mark=='stop' and 1 or 0)) end
        if key:find(' plant',1,true) then
            local left=key:find('left plant',1,true)
            local side=key:find('runright:',1,true) or key:find('runleft:',1,true)
            return 10+(side and (left and .6 or .1) or (left and .2 or .7))
        end
        return key:match(': loop stop$') and 11 or key:match(': stop$') and 11 or 10
    end,
    getActiveGroup=function(_,lane)
        if leftOverlay and lane==mask.LeftArm then return leftOverlay end
        for _,name in ipairs({'requiemswordsheath','requiemsworddraw','rqcrouchdraw','rqcrouchdrawarmed','rqcrouchsheath','rqcrouchsheathright','rqcrouchsheathleft'}) do
            local active=playing[name..'shield'] and name..'shield' or name
            if playing[active] and (lane~=mask.LowerBody or optionsByName[active].blendMask==mask.All) then return active end
        end
        if lane==mask.LowerBody then
            for name in pairs(playing) do
                if name:match('^rqdrawbelt') or name:match('^rqcrouchbelt') then return name end
            end
        end
        if lane==mask.Torso then
            for name in pairs(playing) do
                if name:match('^requiemshieldalign') or name=='requiemsprintshieldcarry' then return name end
                if name:match('^requiembowposture') and not swing then return name end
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
    Actor={STANCE={Weapon=1},EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2},getStance=function() return stance end,
        isOnGround=function() return true end,isSwimming=function() return false end,canMove=function() return true end,
        getCurrentSpeed=function() return 150 end,
        getEquipment=function(_,slot) if slot==2 then return rightItem end return shield end},
    Weapon={TYPE={MarksmanBow=9,LongBladeOneHand=1,ShortBladeOneHand=2,AxeOneHand=7,BluntOneHand=3},objectIsInstance=function() return true end,record=function() return {type=weaponType} end},
}
package.loaded['scripts.Requiem.equipment_stats']={getWeaponStats=function(item)
    return {handlingProfile=item.recordId=='mace' and 'mace1H' or 'club1H'}
end}
package.loaded['scripts.Requiem.weapon_specializations']={forWeaponType=function()
    return {skill=twoHanded and 'twohanded' or 'onehanded'}
end}
package.loaded['openmw.interfaces']={AnimationController={playBlendedAnimation=function(name,options)
    -- Native and Lua full-body Movement at identical priority replace each
    -- other. Keep this boundary explicit in the empty-hand regression below.
    if name:match('^requiemground.*hh$') and options.priority==animation.PRIORITY.Movement then
        playing[native]=nil
    end
    optionsByName[name]=options
    starts[name]=options.startPoint
    counts[name]=(counts[name] or 0)+1
    playing[name]=10+(options.startPoint or 0)*(name=='requiemshieldalignweapononehand' and 3 or 1)
    local percent=name:match('^rqdrawbelt(%d+)$') or name:match('^rqcrouchbelt(%d+)$')
    if percent then playing[name]=32*(tonumber(percent)+options.startPoint) end
end}}
setmetatable(animation.PRIORITY,{__index=function(_,key)error('Unknown engine priority '..tostring(key))end})
local owner=require('scripts.Requiem.ground_carry_animation').new()
local function update() owner.update(.05,true) end
weaponType,twoHanded=9,true
assert(require('scripts.Requiem.ground_carry_animation').jumpCarry()=='bow')
weaponType=10
assert(require('scripts.Requiem.ground_carry_animation').jumpCarry()==nil)
weaponType,twoHanded=1,false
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

owner.reset(); playing={}; counts={}; guard=nil; shield=true; actor.controls={}
selectNative('idle1h');update()
selectNative('turnright1h');override=native;update();override=nil;update()
assert(playing.requiemgroundshieldturnright and playing.requiemshieldfrontturnright)
assert(optionsByName.requiemgroundshieldturnright.blendMask==mask.LowerBody)
speeds.turnright1h=.75;update()
assert(speeds.requiemgroundshieldturnright==.75 and speeds.requiemshieldfrontturnright==.75)
playing.requiemgroundshieldturnright=10.38
selectNative('turnleft1h');guard='requiemguardshield';update()
assert(not playing.requiemgroundshieldturnright and math.abs(starts.requiemgroundshieldturnleft-.62)<1e-6)
assert(playing.requiemshieldfrontturnleft and animation.getActiveGroup(actor,mask.LeftArm)==guard)
guard=nil;selectNative('idle1h');update()
assert(playing.requiemgroundshieldidle and not playing.requiemgroundshieldturnleft)
print('PASS shield turns follow native speed, reverse on the lifted foot and return to shield idle')

-- Only the left arm is occupied during an inventory shield change. Keep the
-- custom idle and sword grip alive while taking, replacing and stowing it.
owner.reset();playing={};counts={};guard=nil;shield=nil;actor.controls={}
selectNative('idle1h');update()
for _,clip in ipairs({'rqshieldonlytake','rqshieldonlyswap','rqshieldonlytake','rqshieldhandrest',
                      'rqshieldonlystow','rqshieldhandrest'}) do
    if clip=='rqshieldonlytake' then shield=true end
    if clip=='rqshieldonlystow' then shield=nil end
    leftOverlay=clip
    local body=shield and 'requiemgroundshieldidle' or 'requiemgroundidle'
    local grip=shield and 'requiemshieldfrontidle' or 'requiemcarryidle'
    update()
    assert(playing[body] and playing[grip],'lost combat stance during '..clip)
    local bodyCount,gripCount=counts[body],counts[grip]
    update()
    assert(counts[body]==bodyCount and counts[grip]==gripCount,'restarted combat stance during '..clip)
end
leftOverlay='unrelatedleftaction';update()
assert(not playing.requiemgroundidle,'unrelated left action should release the idle')
leftOverlay=nil;update();assert(playing.requiemgroundidle and playing.requiemcarryidle)
print('PASS standing shield-only equip, swap, stow and hand reset retain the armed idle and sword grip')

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

-- Straight shield Run follows the sword clock. A move onto a different
-- cardinal axis keeps the outgoing gait until the native direction changes.
for _,gait in ipairs({'idle','walkforward','walkback','runforward','runback','jogback'}) do
    owner.reset(); playing={}; counts={}; shield=true; guard=nil
    local idle=gait=='idle'
    local forward=gait:match('back$') and -1 or 1
    actor.controls={movement=idle and 0 or forward}
    selectNative(gait=='jogback' and 'requiemjogback' or gait..'1h'); update()
    local name='requiemgroundshield'..gait
    assert(playing[name],gait)
    if not idle then
        assert(optionsByName[name].blendMask==mask.LowerBody and playing[native],gait..' replaced native steps')
    end
    guard='requiemguardshield'; update(); guard=nil; update()
    assert(counts[name]==1 and playing[name],name..' restarted under Guard')
    if not idle then
        actor.controls={sideMovement=1}; update()
        assert(playing[name],'cardinal transfer lost outgoing shield stride')
        selectNative('runright1h');override=native;update();override=nil
        assert(playing.requiemgroundshieldrunright and not playing[name])
    end
end
for _,gait in ipairs({'idle','walkforward','walkback','runforward','runback','jogback','walkright','walkleft','runright','runleft'}) do
    owner.reset();playing={};counts={}
    local side=gait:match('left$') and -1 or gait:match('right$') and 1 or 0
    actor.controls={movement=(side~=0 or gait=='idle') and 0 or gait:match('back$') and -1 or 1,sideMovement=side}
    selectNative(gait=='jogback' and 'requiemjogback' or gait..'1h');update()
    local lower='requiemgroundshield'..gait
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
print('PASS lowered shield, Guard and release across all cardinal gaits, shared straight sword stride')

-- Charged swings can hold a key and skip to any of three follow-throughs.
playing={};counts={};shield=true;first=false;guard=nil;override=nil
selectNative('idle1h');owner.updateAction()
for _,src in ipairs({'weapononehand','jump1h','requiemjumpforward','requiemdodgestepshieldrunleft'}) do
    local offset=src=='weapononehand' and 1 or 0
    selectNative(src);playing[src]=10.2+offset
    local name='requiemshieldalign'..src
    owner.updateAction()
    assert(optionsByName[name].blendMask==mask.Torso and math.abs(starts[name]-(.2+offset)/ (src=='weapononehand' and 3 or 1))<1e-6)
    owner.updateAction();assert(speeds[name]==0 and counts[name]==1,'held source advanced or restarted')
    playing[src]=10.65+offset;owner.updateAction()
    assert(math.abs(starts[name]-(.65+offset)/(src=='weapononehand' and 3 or 1))<1e-6 and counts[name]==2,'follow-through missed clock change')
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
for _,reason in ipairs({'jump','first person','offhand','two-handed','missing'}) do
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
assert(playing.rqdrawbelt39 and math.abs(starts.rqdrawbelt39-10.37/32)<1e-8)
playing[override]=10.4;owner.updateAction()
local belt='rqdrawbelt44'
assert(not playing.rqdrawbelt39)
assert(optionsByName[belt].blendMask==mask.LowerBody and optionsByName[belt].priority==animation.PRIORITY.Movement+1)
assert(math.abs(starts[belt]-10.37/32)<1e-8)
owner.updateAction();assert(counts[belt]==1)
playing[override]=10.45;playing[stride]=10.42;owner.updateAction()
assert(not playing[belt] and math.abs(starts.rqdrawbelt50-10.42/32)<1e-8)
owner.reset();assert(not playing.rqdrawbelt50);override=nil
print('PASS walking draw keeps belt contact on the equip clock and legs on the stride clock')

-- OpenMW switches stance before the unequip clock finishes.
actor.controls={};stance=0;selectNative('weapononehand');playing[native]=14.3
local sheath='requiemswordsheath'
owner.updateAction();assert(playing[sheath] and optionsByName[sheath].blendMask==mask.All)
assert(math.abs(starts[sheath]-1/3)<1e-6 and not playing[draw])
playing[native]=14.91;owner.updateAction();assert(not playing[sheath])
actor.controls={sneak=true,movement=1};playing[native]=14.45
local sneak='requiemcrouchforward';playing[sneak]=10.26
owner.updateAction(sneak)
assert(playing.rqcrouchsheath and playing.rqcrouchbelt50 and not playing[sheath])
assert(optionsByName.rqcrouchsheath.blendMask==mask.Torso+mask.LeftArm+mask.RightArm)
assert(math.abs(starts.rqcrouchbelt50-10.26/32)<1e-8)
first=true;owner.updateAction(sneak);assert(not playing.rqcrouchsheath and not playing.rqcrouchbelt50);first=false
for gait,turn in pairs({rightforward='right',runrightforward='right',leftback='right',leftforward='left',rightback='left'}) do
    owner.reset();selectNative('weapononehand');playing[native]=14.3
    local stride='requiemcrouch'..gait;playing[stride]=10.26
    owner.updateAction(stride)
    local upper='rqcrouchsheath'..turn
    assert(playing[upper] and optionsByName[upper].blendMask==mask.Torso+mask.LeftArm+mask.RightArm,stride)
    playing[native]=14.91;owner.updateAction(stride);assert(not playing[upper],stride)
end
print('PASS standing and Sneak sheath follow native detach, retain the stride and release on a POV change')
stance=1;owner.reset()
-- The equip clock also drives a crouched draw and a step begun mid-reach.
for _,fixture in ipairs({{1,'sword','rqcrouchdraw'},{3,'armed','rqcrouchdrawarmed'}}) do
    weaponType=fixture[1];actor.controls={sneak=true};selectNative('weapononehand');playing[native]=10.18
    owner.updateAction();assert(playing[fixture[3]] and not playing[draw]);assert(optionsByName[fixture[3]].blendMask==mask.All)
    local step='requiemcrouchforward'..fixture[2];actor.controls.movement=1;playing[step]=10.26;playing[native]=10.36
    owner.updateAction(step);assert(playing.rqcrouchbelt40 and math.abs(starts.rqcrouchbelt40-10.26/32)<1e-8)
    assert(optionsByName[fixture[3]].blendMask==mask.Torso+mask.LeftArm+mask.RightArm)
    playing[native]=10.91;owner.updateAction(step);assert(not playing[fixture[3]] and not playing.rqcrouchbelt40)
    owner.reset()
end
local groundCarry=require('scripts.Requiem.ground_carry_animation')
local equipHook=groundCarry.onWeaponEquip
-- Combat and Stamina both poll the physical gate during every swing.
-- An observed native attack never needs the four transfer marker lookups.
owner.reset()
selectNative('weapononehand')
playing[native]=12
actor.controls={}
shield=nil
local markerReader=animation.getTextKeyTime
local markerReads=0
animation.getTextKeyTime=function(...)
    markerReads=markerReads+1
    return markerReader(...)
end
for _,direction in ipairs({'chop','slash','thrust'}) do
    equipHook(native,{startKey=direction..' start',stopKey=direction..' max attack'})
    for frame=1,60 do assert(not groundCarry.weaponTransferActive(owner)) end
end
assert(markerReads==0,'native transfer markers repeatedly scanned during a swing')
animation.getTextKeyTime=markerReader
shield=true;weaponType=1
for _,case in ipairs({{'equip',1,10.38,'requiemsworddrawshield'},{'unequip',0,14.4,'requiemswordsheathshield'}}) do
    for _,controls in ipairs({{}, {sneak=true}, {movement=1}, {sideMovement=-1}, {jump=true}}) do
        owner.reset();actor.controls=controls;stance=case[2]
        selectNative('weapononehand');playing[native]=case[3]
        local enabled=not controls.jump
        local group=controls.sneak and case[4]:gsub('requiemsword','rqcrouch') or case[4]
        local o={startKey=case[1]..' start',stopKey=case[1]..' stop',speed=1}
        equipHook('weapononehand',o)
        assert(groundCarry.weaponTransferActive(owner,true)==enabled,'Guard admission before the first transfer sample')
        owner.updateAction()
        assert((playing[group]~=nil)==enabled and o.speed==(enabled and (case[1]=='equip' and .315 or .18) or 1))
        if enabled then
            assert(optionsByName[group].blendMask==((controls.movement or controls.sideMovement) and mask.Torso+mask.LeftArm+mask.RightArm or mask.All))
            controls.movement=1;owner.updateAction();assert(playing[group])
            controls.sneak=false;actor.controls={};owner.updateAction();assert(playing[case[4]])
            actor.controls.jump=true;owner.updateAction();owner.updateAction();assert(playing.rqshieldmountrest)
        end
        actor.controls={};owner.updateAction();assert(not playing[case[4]])
        if enabled then
            assert(groundCarry.weaponTransferActive(owner,true),'Guard interrupted socket reset')
            playing.rqshieldmountrest=nil
            assert(not groundCarry.weaponTransferActive(owner,true),'Guard stayed locked after reset')
        end
    end
end
-- Losing the native clock midway must not release into the end posture.
owner.reset();actor.controls={};stance=0;shield=true
selectNative('weapononehand')
equipHook(native,{startKey='unequip start',stopKey='unequip stop',speed=1})
playing[native]=14.3;owner.updateAction()
assert(playing.requiemswordsheathshield)
local resets=counts.rqshieldmountrest or 0
selectNative('idle');owner.updateAction()
assert(counts.rqshieldmountrest==resets+1,'interrupted native clock selected a completed stow')
owner.reset();stance=1;shield=nil
weaponType=1;actor.controls={}
for _,case in ipairs({{'equip',false,nil,false,.315},{'equip',false,nil,true,.315},
    {'unequip',false,nil,false,.315},{'equip',true,nil,false,1},{'equip',false,true,false,.315},{'unequip',false,true,false,.18},{'equip',false,'torch',false,1},
    {'chop',false,nil,false,1}}) do
    actor.controls={movement=case[4] and 1 or 0}
    first,shield=case[2],case[3]
    local o={startKey=case[1]..' start',stopKey=case[1]..' stop',speed=.8}
    equipHook('weapononehand',o)
    assert(math.abs(o.speed-.8*case[5])<1e-8,case[1])
end
-- Integrate the actual native speed for both directions. The engine's hilt
-- event splits the sword motion; both halves must last as long as without a shield.
for _,event in ipairs({'equip','unequip'}) do
    local drawing=event=='equip'
    local firstKey=drawing and 10 or 14
    local function measure(withShield)
        owner.reset();actor.controls={};first=false;shield=withShield;stance=drawing and 1 or 0
        for name in pairs(playing) do
            if name:match('rest$') then playing[name]=nil end -- autoDisable between trials
        end
        selectNative('weapononehand')
        local o={startKey=event..' start',stopKey=event..' stop',speed=.8}
        equipHook(native,o);speeds[native]=o.speed
        local dt=.005
        local elapsed,blade,beforeGrip=0,0,0
        local t=0
        while t<.9 do
            playing[native]=firstKey+t
            owner.updateAction()
            assert(groundCarry.weaponTransferActive(owner),'physical input admitted before transfer end')
            assert(groundCarry.weaponTransferActive(owner,true)==(withShield==true),'shield-only Guard gate')
            local phase=drawing and t/.9 or 1-t/.9
            if not withShield or phase<.7 then blade=blade+dt end
            if phase<.42 then beforeGrip=beforeGrip+dt end
            elapsed=elapsed+dt;t=t+dt*speeds[native]
            assert(elapsed<12)
        end
        return elapsed,blade,beforeGrip
    end
    local plain,_,plainGrip=measure(nil)
    local full,blade,grip=measure(true)
    assert(math.abs(blade-plain)<.015 and math.abs(grip-plainGrip)<.015 and full>plain)
end
shield=nil;stance=1
print('PASS draw tempo scales the actual native equip and attach clock in the supported views and stances')

owner.reset();weaponType,twoHanded,shield,first,swing=9,true,nil,false,nil
for _,gait in ipairs({'runforward','runback','jogback'}) do
 local carrier=gait=='jogback' and 'requiemjogbackbow' or gait..'bow'
 selectNative(carrier)
 for _,side in ipairs({'left','right'}) do
  local posture='requiembowposture'..gait..side
  actor.controls={movement=gait=='runforward' and 1 or -1,sideMovement=side=='left' and -1 or 1,run=true}
  update()
  assert(playing[posture] and optionsByName[posture].blendMask==mask.Torso and playing[carrier])
  local entered=counts[posture];update();assert(counts[posture]==entered)
  swing='bowandarrow';update();assert(not playing[posture]);swing=nil;update()
  actor.controls.sideMovement=0;update();assert(not playing[posture])
 end
end
print('PASS diagonal bow Run follows all three gait clocks, yields to aiming and exits on straight input')

-- Only axes and maces use the right hip. A single clip restores the other
-- attachment on switches, even when the previous item was in first person.
owner.reset()
for _,case in ipairs({{7,'axe','axe'}, {3,'mace','mace'}, {3,'club',false}, {2,'dagger',false}}) do
    weaponType,rightItem.recordId=case[1],case[2]
    first,shield,twoHanded,swing=false,nil,false,nil
    owner.updateHipMount()
    local family=case[3]
    assert((groundCarry.hipWeaponEquipped() or false)==family)
    assert(playing['rqhip'..(family or 'reset')])
    if family then
        local group='rqhip'..family
        local before=counts[group]
        first=true;owner.updateHipMount();first=false;owner.updateHipMount()
        assert(counts[group]==before+1)
        for _,withShield in ipairs({false,true}) do
            for _,sneak in ipairs({false,true}) do
                for _,drawing in ipairs({true,false}) do
                    actor.controls={movement=1,sneak=sneak}
                    shield=withShield or nil
                    stance=drawing and 1 or 0
                    selectNative('weapononehand')
                    local event=drawing and 'equip' or 'unequip'
                    equipHook(native,{startKey=event..' start',stopKey=event..' stop',speed=1})
                    playing[native]=drawing and 10.36 or 14.4
                    owner.updateAction('requiemcroucharmedrightforward')
                    local base=sneak and (drawing and 'rqcrouchdrawarmed' or 'rqcrouchsheathright')
                        or (drawing and 'requiemsworddraw' or 'requiemswordsheath')
                    local name=base..family..(withShield and 'shield' or '')
                    assert(playing[name] and optionsByName[name].blendMask==mask.All-mask.LowerBody,name)
                    assert(groundCarry.weaponTransferActive(owner),'right-hip transfer lost input lock')
                    playing[native]=15;owner.updateAction()
                end
            end
        end
    end
end
print('PASS right hip routing, mount switches, guard and moving/crouched equip lanes')

owner.reset()
playing,override,swing,guard,leftOverlay,shield,first,rightItem={},nil,nil,nil,nil,nil,false,nil
stance,actor.controls=1,{movement=1,sideMovement=-1}
assert(groundCarry.jumpCarry()=='hh')
selectNative('walkforwardhh');update()
assert(playing.requiemgroundwalkforwardlefthh and playing.walkforwardhh)
assert(optionsByName.requiemgroundwalkforwardlefthh.blendMask==mask.All-mask.RightArm)
assert(optionsByName.requiemcarrywalkforwardlefthh.blendMask==mask.RightArm)
for tick=1,5 do
    playing.walkforwardhh=10+.1*tick
    playing.requiemgroundwalkforwardlefthh=playing.walkforwardhh
    update()
    assert(counts.requiemgroundwalkforwardlefthh==1 and counts.requiemcarrywalkforwardlefthh==1)
end
actor.controls.sideMovement=0;update()
assert(not playing.requiemgroundwalkforwardlefthh and not playing.requiemcarrywalkforwardlefthh)
assert(playing.walkforwardhh==10.5)
actor.controls={movement=0,sideMovement=1}
selectNative('runrighthh');update()
assert(playing.runrighthh and not playing.requiemgroundrunrighthh)
actor.controls.sideMovement=-1
selectNative('runlefthh');update()
assert(playing.runlefthh and not playing.runrighthh)
owner.reset()
selectNative('walklefthh');owner.update(.05,false)
assert(playing.walklefthh and playing.requiemgroundwalkstrafelefthh and playing.requiemcarrywalkstrafelefthh)
actor.controls.sneak=true;update()
assert(playing.walklefthh and not playing.requiemgroundwalkstrafelefthh and not playing.requiemcarrywalkstrafelefthh)
print('PASS empty-handed native clock survives diagonal, straight, reversal, alternate strafe and crouch handoffs')
-- The native equip request still runs and delivers its text keys while the
-- third-person HH stance or stride stays visible through the draw.
local function checkFistDraw()
    local function draw(firstKey,lastKey)
        return {startKey=firstKey,stopKey=lastKey,priority=7,blendMask=mask.All,speed=.8,autoDisable=true}
    end
    for _,gait in ipairs({'idlehh','walkforwardhh','runlefthh','requiemcrouchidlehh'}) do
        selectNative(gait)
        playing[gait]=10.37
        local o=draw('equip start','equip stop')
        equipHook('handtohand',o)
        assert(o.blendMask==0 and o.blendmask==0 and not o.skip)
        assert(o.startKey=='equip start' and o.stopKey=='equip stop' and o.priority==7 and o.speed==.8 and o.autoDisable)
        assert(playing[gait]==10.37,'drawing fists restarted the current stance or stride')
    end
    local lower={startkey='equip start',stopkey='equip stop',blendmask=mask.All}
    equipHook('handtohand',lower)
    assert(lower.blendmask==0 and lower.blendMask==0)
    for _,keys in ipairs({{'unequip start','unequip stop'},{'chop start','chop max attack'},
                          {'slash min attack','slash hit'},{'thrust start','thrust max attack'}}) do
        local o=draw(keys[1],keys[2])
        equipHook('handtohand',o)
        assert(o.blendMask==mask.All and not o.skip)
    end
    first=true
    local o=draw('equip start','equip stop')
    equipHook('handtohand',o)
    assert(o.blendMask==mask.All)
    first,shield=false,true
    equipHook('handtohand',o)
    assert(o.blendMask==mask.All)
    shield=nil
    o.skip=true
    equipHook('handtohand',o)
    assert(o.skip and o.blendMask==mask.All)
end
checkFistDraw()
print('PASS player fist draw keeps the native equip clock and exposes the current third-person HH stance or stride')
