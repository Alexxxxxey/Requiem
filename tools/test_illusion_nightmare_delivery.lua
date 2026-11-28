-- Actual prepared/Quick release, frozen Pain snapshot, targeted reticle carrier
-- and existing transaction/result ownership; real victim damage has its model.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_calm_mass_delivery.lua'):match('^(.-)\n%-%- Loading the shared bounds'))
source=source:gsub("local id='requiem_illusion_calm_mass'","local id='requiem_illusion_nightmare'")
local established=assert(loadstring(source..'\nreturn transport'))()
local id='requiem_illusion_nightmare'
local function transport()
    package.loaded['scripts.Requiem.elemental_projectile_aim']=nil
    local f=established();local owned={}
    f.I.RequiemActorPerks.isActive=function(perk)return owned[perk]==true end
    f.setPerks=function(pain,mind,emotion)
        owned={['requiem.illusion.pain_and_suffering']=pain==true,
            ['requiem.illusion.mind_manipulation']=mind==true,['requiem.illusion.emotional_manipulation']=emotion==true}
    end
    return f
end
local balance=require('scripts.Requiem.balance_config')
local def=balance.illusion.controls[id]
assert(def.kind=='nightmare' and def.slot=='nightmare' and not def.impactArea and def.durationSeconds==15)
for _,route in ipairs({'ready','quick'})do for _,case in ipairs({
    {pain=false,mind=false,emotion=false,empowered=false,power=5},
    {pain=false,mind=true,emotion=true,empowered=false,power=5},
    {pain=true,mind=false,emotion=false,empowered=false,power=10},
    {pain=true,mind=true,emotion=true,empowered=false,power=10},
    {pain=true,mind=false,emotion=false,empowered=true,power=20},
    {pain=true,mind=true,emotion=true,empowered=true,power=20},
})do if route=='ready' or not case.empowered then
    local f=transport();f.setPerks(case.pain,case.mind,case.emotion)
    local before=f.snapshot();local bolt,data,token=f.flight(id,case.empowered,route)
    near(before.magicka-f.snapshot().magicka,case.empowered and 112.5 or 75)
    assert(next(f.bank)==nil and #f.commits==1 and #f.refunds==0 and #f.rays==0
        and data.target==nil and f.finalCount()==0 and f.snapshot().xp==0)
    local carrier=f.launches[1]
    assert(carrier.spellId==id..'_projectile' and carrier.area==0 and carrier.isFree and carrier.unreflectable
        and not carrier.bounceEnabled and not carrier.piercing and carrier.muteCastVfx)
    near(carrier.direction.y,1);near(carrier.startPos.z,120)
    f.setPerks(false,true,true);f.caster.illusionBase=0
    local target=f.actor('moving-high-level-sleeper','creature','living',3000)
    f.impact(bolt,target.position,target)
    assert(#target.events==1 and target.events[1].name=='RequiemIllusionControlHit' and #f.queries==0)
    local hit=target.events[1].data
    assert(hit.attacker==f.caster and hit.token==data.token and hit.spellId==id and hit.sourceId)
    near(hit.power,case.power);near(hit.durationSeconds,15);near(hit.wardPower,case.empowered and 112.5 or 75)
    -- A victim owner, covered by the actor model, supplies the public result.
    f.answer(data,'APPLIED');assert(f.finalCount()==1 and #f.commits==1 and #f.refunds==0)
    f.impact(bolt,target.position,target);f.answer(data,'APPLIED')
    assert(#target.events==1 and #f.commits==1 and f.snapshot().xp==0 and f.snapshot().native==0)
end end end
for _,failure in ipairs({'wall','empty','expired','load','not-sleeping'})do
    local f=transport();local before=f.snapshot();local bolt,data=f.flight(id,false,'quick')
    if failure=='wall' then f.impact(bolt,f.vec(0,850,0),{isValid=function()return true end})
    elseif failure=='empty' then f.impact(bolt,nil,nil)
    elseif failure=='expired' then f.server.eventHandlers.MagExp_ProjectileExpired({projectileId=bolt})
    elseif failure=='load' then
        local saved=f.server.engineHandlers.onSave();f.client.engineHandlers.onLoad();f.server.engineHandlers.onLoad(saved)
        local target=f.actor('late-sleeper','npc','living',900);f.impact(bolt,target.position,target)
        assert(#target.events==0)
    else
        local target=f.actor('awake','npc','living',900);f.impact(bolt,target.position,target)
        f.answer(data,'SPENT','not-sleeping')
    end
    near(before.magicka-f.snapshot().magicka,75)
    assert(next(f.bank)==nil and #f.commits==1 and #f.refunds==0 and f.snapshot().xp==0 and f.snapshot().native==0)
end
for _,failure in ipairs({'missing-sfp','false-launch','throw-launch','wall-aim'})do
    local f=transport();local before=f.snapshot();local events=#f.events
    if failure=='missing-sfp' then f.I.MagExp=nil
    elseif failure=='wall-aim' then f.setBlocked(true)
    else f.setLaunchFailure(failure=='false-launch' and 'false' or 'throw')end
    assert(f.execute(id,f.profile,'quick',false,f.profile.empowered,nil,nil))
    if #f.events>events then f.dispatch()end
    assert(math.abs(f.snapshot().magicka-before.magicka)<1e-6,failure..' magicka='..f.snapshot().magicka..' commits='..#f.commits..' refunds='..#f.refunds..' launches='..#f.launches)
    assert(next(f.bank)==nil and #f.commits==0 and #f.refunds==1 and #f.launches==0)
end
report('PASS: actual normal Ready/Quick plus prepared empowered Nightmare Pain5/10/20 without Mind/Emotion stacking, one75/112.5 reservation/launch ACK, frozen distant recipient snapshot, reticle inert area0 carrier; duplicate/miss/awake/load stay spent, preflight failure refunds once, no cast XP/native damage bypass')
