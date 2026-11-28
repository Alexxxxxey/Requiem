-- Exercise the real Requiem onHit/animation callbacks: physical NONE must not
-- play root motion; streams/native magic leave physical Impact ownership alone.
local file = assert(io.open('scripts/Requiem/combat.lua', 'r'))
local source = file:read('*a')
file:close()
local function at(text)
    return assert(source:find(text, 1, true), 'missing '..text)
end
local queueStart = at('local function queueImpactOutcome(outcome)')
local prepareStart = at('local function prepareImpactResponse(attack)')
local nativeStart = at('local function isNativeHitRecoveryGroup(groupName)')
local updateStart = at('local function updateImpactResponse(dt)')
local selected = source:sub(queueStart, prepareStart-1)
    ..source:sub(prepareStart, nativeStart-1)
    ..source:sub(nativeStart, updateStart-1)
    ..'\nreturn queueImpactOutcome, prepareImpactResponse, modifyImpactAnimation, function() return pendingImpactOutcome end'
local combat = {ATTACK_SOURCE_TYPES={Magic='magic', Melee='melee', Ranged='ranged'}}
local env = setmetatable({
    I={Combat=combat}, impactCfg={pendingAnimationWindowSeconds=.75,
        customStaggerAnimationSpeed=1},
    pendingImpactOutcome=nil,pendingImpactTtl=0,DEBUG_LOGGING=false,equipmentRuntime={},
    require=function(name)
        if name=='scripts.Requiem.animal_combat' then return {new=function()return {} end} end
        return require(name)
    end,
}, {__index=_G})
env.physicalControl=require('scripts.Requiem.impact_reaction_state').new(
    env.impactCfg,function()return false end)
local chunk = assert(loadstring(selected))
setfenv(chunk, env)
local queue,prepare,animate,pending = chunk()

local tagged={sourceType='magic',requiemResolvedElemental=true,successful=true,
    attacker={},damage={health=2,fatigue=2}}
prepare(tagged)
assert(pending()==nil,'owned stream must not request HitRecovery handling')
local unrelated={speed=1}
animate('spellcast',unrelated)
assert(not unrelated.skip and pending()==nil)
local hit={speed=1}
animate('hit1',hit)
assert(not hit.skip and pending()==nil,'stream must not seize an unrelated hit animation')

prepare(tagged)
local swimHit={speed=1}
animate('swimhit2',swimHit)
assert(not swimHit.skip,'stream must not seize an unrelated swim hit animation')

prepare({sourceType='magic',successful=true,attacker={},damage={health=2}})
assert(pending()==nil,'ordinary magic must not use the owned-stream exception')
local nativeMagicHit={speed=1}
animate('hit1',nativeMagicHit)
assert(not nativeMagicHit.skip and nativeMagicHit.speed==1)

print('PASS owned elemental stream and native magic leave physical Impact animation ownership alone')

-- Both land/swim and numbered/unnumbered groups are native hit recovery.
-- In particular, mudcrab hit2 has lateral root motion: speed x20 cannot stand
-- in for NONE. A skipped group never enters the engine animation player.
for _,group in ipairs({'hit', 'hit1', 'hit2', 'Hit3', 'swimhit', 'swimhit2'}) do
    queue('NONE')
    local options={speed=1.7,startPoint=.1,priority=50}
    animate(group,options)
    assert(options.skip==true,'NONE played root motion for '..group)
    assert(options.speed==1.7 and options.startPoint==.1 and options.priority==50)
    assert(pending()==nil and env.pendingImpactTtl==0,'outcome was not consumed')
    local nextHit={speed=1}
    animate(group,nextHit)
    assert(not nextHit.skip and nextHit.speed==1,'consumed outcome leaked to another hit')
end
queue('NONE')
local defaultSpeed={}
animate('hit2',defaultSpeed)
assert(defaultSpeed.skip==true and defaultSpeed.speed==nil)

for _,group in ipairs({'spellcast','attack1','death1','block','knockdown','swimknockdown','hitfx','swimhitfx'}) do
    queue('NONE')
    local options={speed=1}
    animate(group,options)
    assert(not options.skip and options.speed==1 and pending()=='NONE',group..' was seized')
end
queue('NONE')
animate('hit1',nil)
assert(pending()=='NONE','invalid options consumed outcome')

for _,group in ipairs({'hit1','hit2','swimhit2'}) do
    env.impactCfg.customStaggerAnimationSpeed=.8
    queue('STAGGER')
    local options={speed=1.5}
    animate(group,options)
    assert(not options.skip and math.abs(options.speed-1.2)<1e-9 and pending()==nil,
        'chosen stagger must retain its configured animation speed')
end
for _,group in ipairs({'knockout','knockout2','swimknockout'}) do
    queue('KNOCKDOWN')
    local earlyHit={speed=1}
    animate('hit1',earlyHit)
    assert(not earlyHit.skip and earlyHit.speed==1 and pending()=='KNOCKDOWN')
    local options={speed=.7}
    animate(group,options)
    assert(not options.skip and options.speed==.7 and pending()==nil,
        'native knockout must remain engine-owned')
end
print('PASS physical NONE skips hit root motion; selected stagger, knockout and unrelated groups remain intact')
