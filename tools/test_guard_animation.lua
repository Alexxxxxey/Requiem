-- Actual Guard owner: own groups, arm masks, animation-only bash and recovery.
local report=print
local fixture=require('tools.guard_test_fixture')
local balance=require('scripts.Requiem.balance_config')
local function last(f)return f.plays[#f.plays]end
local function shield()
    local f=fixture('player');f.self.equipment[2]=f.shield('shield');f.ready()
    f.guard.engineHandlers.onFrame();return f
end

-- Every supported weapon family routes to an own group with arm lanes only.
local groups={'supported','sword','greatsword','supported','axe','polearm','polearm','supported','axe'}
for kind=0,8 do
    local f=fixture('player');f.self.equipment[1]=f.weapon('weapon',kind)
    local group=f.ready();assert(group=='requiemguard'..groups[kind+1],group)
    assert(last(f).options.blendMask==3 and last(f).options.priority[3]==nil,'claimed torso/camera')
    f.api.lowerGuard();assert(last(f).name==group..'lower' and last(f).options.autoDisable)
    assert(not f.playing[group],'stale guard survived lowering')
end
local f=shield();local base=last(f).name
assert(base=='requiemguardshield' and last(f).options.blendMask==1)
local fp=f.fatigue.current;local window=f.api.getPerfectWindowRemaining()
f.use=true;f.self.controls.use=1;f.guard.engineHandlers.onFrame()
assert(f.api.getShieldMotion()=='bash' and last(f).name=='requiemguardshieldbash')
assert(last(f).options.blendMask==1 and last(f).options.priority[2]==nil and last(f).options.priority[3]==nil)
assert(f.self.controls.use==0 and f.fatigue.current==fp and f.api.getPerfectWindowRemaining()==window)
assert((f.sentEvents or 0)==0 and f.sounds==0 and f.sparks==0,'animation emitted a combat effect')
local plays=#f.plays
for i=1,3 do f.guard.engineHandlers.onFrame()end
assert(#f.plays==plays,'held attack restarted the bash')
f.key('foreign','stop');assert(f.api.getShieldMotion()=='bash')
f.key('requiemguardshieldbash','hit');assert((f.sentEvents or 0)==0 and f.fatigue.current==fp)
f.key('requiemguardshieldbash','stop')
assert(not f.api.getShieldMotion() and f.api.isReady() and f.api.getPerfectWindowRemaining()==window)
assert(last(f).name==base and last(f).options.speed==0 and last(f).options.startPoint==1)
f.guard.engineHandlers.onFrame();assert(last(f).name==base,'held Use queued a second bash')
f.use=false;f.guard.engineHandlers.onFrame();f.use=true;f.guard.engineHandlers.onFrame()
assert(f.api.getShieldMotion()=='bash','second distinct press was lost')

-- Releasing Guard cancels the movement and consumes Use until its own release.
f.held=false;f.guard.engineHandlers.onUpdate(0)
assert(f.api.getState()=='IDLE' and not f.api.getShieldMotion() and not f.playing.requiemguardshieldbash)
f.self.controls.use=1;f.guard.engineHandlers.onFrame();assert(f.self.controls.use==0)
f.use=false;f.guard.engineHandlers.onFrame();f.self.controls.use=1;f.use=true;f.guard.engineHandlers.onFrame()
assert(f.self.controls.use==1,'ordinary attack remained suppressed after a new press')

-- A press during RAISING is consumed and never queued at READY.
f=fixture('player');f.held=true;f.self.equipment[2]=f.shield('shield');assert(f.api.raiseGuard())
f.use=true;f.guard.engineHandlers.onFrame();f.key('requiemguardshield','stop');f.guard.engineHandlers.onFrame()
assert(not f.api.getShieldMotion())
f.api.lowerGuard();f.self.equipment[2]=nil;f.self.equipment[1]=f.weapon('sword',1);f.ready()
f.use=false;f.guard.engineHandlers.onFrame();f.use=true;f.guard.engineHandlers.onFrame()
assert(not f.api.getShieldMotion(),'weapon guard allowed a shield bash')

-- Equipment/menus/incapacitation invalidate a pending movement and restoration.
for _,reason in ipairs({'equipment','menu','dead','movable','stance','knockout','fatigue'})do
    f=shield();assert(f.api.playShieldBash())
    if reason=='equipment'then f.self.equipment[2]=f.shield('other')
    elseif reason=='menu'then f.menu='Inventory'
    elseif reason=='fatigue'then f.fatigue.current=0
    elseif reason=='stance'then f.stance=2
    elseif reason=='movable'then f.movable=false
    else f[reason]=true end
    f.key('requiemguardshieldbash','stop')
    assert(not f.api.getShieldMotion() and f.api.getState()=='IDLE',reason)
end
for _,method in ipairs({'onLoad','onInactive'})do
    f=shield();assert(f.api.playShieldBash());f.use=true
    f.guard.engineHandlers[method]()
    assert(not f.api.getShieldMotion() and not f.playing.requiemguardshieldbash and not f.api.isReady())
    f.ready();f.guard.engineHandlers.onFrame();assert(not f.api.getShieldMotion(),'load/inactive replayed held Use')
end
for _,failure in ipairs({'missing','veto','error'})do
    f=shield()
    if failure=='missing'then f.missingAnimation=true
    elseif failure=='veto'then f.vetoGroup='requiemguardshieldbash'
    else f.errorGroup='requiemguardshieldbash'end
    assert(not f.api.playShieldBash() and not f.api.getShieldMotion(),failure)
    assert(f.api.isReady(),'failed preview changed Guard mechanics')
end
f=shield();assert(f.api.playShieldBash())
f.guard.engineHandlers.onUpdate(balance.combat.guard.animation.shieldBashSeconds+.3)
assert(not f.api.getShieldMotion() and f.api.isReady(),'missing terminal key left a stuck motion')

-- Rebuilding the view resumes motion progress and restores a lost held pose,
-- while native terminal states and foreign authored owners are left alone.
f=shield();local plays=#f.plays
f.playing.requiemguardshield=nil
f.guard.engineHandlers.onUpdate(0)
assert(#f.plays==plays,'replayed a still-owned terminal pose')
f.activeGroups[1]='idle1h';f.guard.engineHandlers.onUpdate(0)
assert(#f.plays==plays+1 and last(f).options.startPoint==1)
f.activeGroups[1]='requiemcastwardright';f.playing.requiemguardshield=nil
plays=#f.plays;f.guard.engineHandlers.onUpdate(0);assert(#f.plays==plays,'stole a foreign authored lane')
f.activeGroups[1]='idle1h';f.guard.engineHandlers.onUpdate(0)
assert(f.api.playShieldBash());f.progress.requiemguardshieldbash=.35
f.guard.engineHandlers.onUpdate(.05)
f.playing.requiemguardshieldbash=nil;f.activeGroups[1]='idle1h'
local window=f.api.getPerfectWindowRemaining()
f.guard.engineHandlers.onUpdate(.05)
assert(last(f).name=='requiemguardshieldbash' and last(f).options.startPoint==.35)
assert(f.api.getPerfectWindowRemaining()<=window,'camera rebuild reopened Perfect')
f=shield();assert(f.api.playShieldBash())
f.playing.requiemguardshieldbash=nil;f.activeGroups[1]='requiemcastwardleft'
local plays=#f.plays
f.guard.engineHandlers.onUpdate(balance.combat.guard.animation.shieldBashSeconds+.3)
assert(not f.api.getShieldMotion() and #f.plays==plays and f.activeGroups[1]=='requiemcastwardleft','timeout stole a foreign authored lane')
f.activeGroups[1]='idle1h';f.guard.engineHandlers.onUpdate(0)
assert(last(f).name=='requiemguardshield')
f=fixture('player');f.held=true;f.vetoGroup='requiemguardunarmed'
assert(not f.api.raiseGuard() and f.api.getState()=='IDLE','veto left Guard stuck RAISING')
f=fixture('player');f.self.equipment[1]=f.weapon('sword',1);f.ready()
f.activeGroups[1]='torch';f.activeGroups[2]='idle1h';f.playing.requiemguardsword=nil
f.guard.engineHandlers.onUpdate(0)
assert(f.activeGroups[1]=='torch' and f.activeGroups[2]=='requiemguardsword')
local plays=#f.plays;f.guard.engineHandlers.onUpdate(0)
assert(#f.plays==plays,'torch caused a held-pose replay loop')

-- Real shield contact uses own recoil and returns without a fresh Perfect.
f=shield();balance.combat.guard.visualFeedback.enabled=true
f.api.applyToAttack({successful=true,sourceType=1,attacker={position={x=0,y=10,z=0},sendEvent=function()end},damage={health=1}})
assert(f.api.getShieldMotion()=='hit' and last(f).name=='requiemguardshieldhit' and f.sparks==0)
f.key('requiemguardshieldhit','stop');assert(f.api.isReady() and not f.api.getShieldMotion())
f.api.applyToAttack({successful=true,sourceType=1,attacker={position={x=0,y=10,z=0},sendEvent=function()end},damage={health=1}})
assert(f.api.getShieldMotion()=='hit');f.use=true;f.guard.engineHandlers.onFrame()
assert(f.api.getShieldMotion()=='bash' and not f.playing.requiemguardshieldhit,'recoil swallowed a deliberate bash')
f.key('requiemguardshieldbash','stop');assert(f.api.isReady())
balance.combat.guard.visualFeedback.enabled=false
report('PASS own Guard routes/masks, animation-only shield bash press/hold/return, interruption/menu/load/source/veto/failsafe and shield recoil; no bash combat effects.')
