-- New data-driven Frenzy profile through actual prepared/Quick executor, bank,
-- reticle/SFP ownership and shared area relay. Geometry's complete regression
-- remains in the unchanged Mass Calm delivery model.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(math.abs(a-b)<1e-6,tostring(a)..' ~= '..tostring(b))end
local source=assert(read('tools/test_illusion_calm_mass_delivery.lua'):match('^(.-)\n%-%- Loading the shared bounds'))
source=source:gsub("local id='requiem_illusion_calm_mass'","local id='requiem_illusion_frenzy_mass'")
local established=assert(loadstring(source..'\nreturn transport'))()
local mind,emotion='requiem.illusion.mind_manipulation','requiem.illusion.emotional_manipulation'
local function transport()
    local f=established();local owned={}
    f.I.RequiemActorPerks.isActive=function(perk)return owned[perk]==true end
    f.setPerks=function(hasMind,hasEmotion)owned={[mind]=hasMind==true,[emotion]=hasEmotion==true}end
    return f
end
local id='requiem_illusion_frenzy_mass'
local balance=require('scripts.Requiem.balance_config')
for _,route in ipairs({'ready','quick'})do for _,case in ipairs({
    {mind=false,emotion=false,empowered=false,power=30},
    {mind=false,emotion=true,empowered=false,power=30},
    {mind=true,emotion=false,empowered=false,power=60},
    {mind=true,emotion=true,empowered=false,power=60},
    {mind=true,emotion=false,empowered=true,power=120},
    {mind=true,emotion=true,empowered=true,power=120},
})do if route=='ready' or not case.empowered then
    local empowered=case.empowered;local f=transport();f.setPerks(case.mind,case.emotion)
    local a=f.actor('frenzy-npc','npc','living',900)
    local b=f.actor('frenzy-creature','creature','living',950)
    local blocked=f.actor('blocked','npc','living',1000)
    local ordinaryRay=f.nearby.castRay
    f.nearby.actors={a,a,b,blocked,f.caster}
    f.nearby.castRay=function(from,to,options)
        if options.collisionType==nil then return ordinaryRay(from,to,options)end
        if to==blocked.position then return {hit=true,hitPos=from+(to-from)*.5}end
        return {hit=false}
    end
    local before=f.snapshot();local bolt,data,token=f.flight(id,empowered,route)
    near(before.magicka-f.snapshot().magicka,empowered and 112.5 or 75)
    assert(next(f.bank)==nil and #f.commits==1 and #f.refunds==0 and #f.rays==0 and data.target==nil)
    assert(f.snapshot().xp==0 and f.snapshot().native==0 and f.snapshot().vfx==0 and f.finalCount()==0)
    local carrier=f.launches[1]
    assert(carrier.spellId==id..'_projectile' and carrier.area==0 and carrier.isFree and carrier.unreflectable
        and not carrier.bounceEnabled and not carrier.piercing and carrier.muteCastVfx)
    near(carrier.startPos.z,120);near(carrier.direction.y,1)
    f.setPerks(false,true);f.caster.illusionBase=0
    local query=f.impact(bolt,f.vec(0,850,0),nil)
    near(query.radius,20*balance.detectLife.unitsPerFoot)
    near(query.center.y,850-balance.destructionAdept.surfaceOffset)
    local response=assert(f.query(query));assert(#response.targets==2 and not response.failed)
    f.replyArea(response)
    for _,actor in ipairs({a,b})do
        assert(#actor.events==1 and actor.events[1].name=='RequiemIllusionControlHit')
        local hit=actor.events[1].data
        assert(hit.spellId==id and hit.attacker==f.caster and hit.token==nil)
        near(hit.power,case.power);near(hit.wardPower,empowered and 112.5 or 75)
        near(hit.durationSeconds,30)
    end
    assert(a.events[1].data.sourceId~=b.events[1].data.sourceId and #blocked.events==0
        and f.finalCount()==1 and #f.commits==1 and #f.refunds==0)
    f.replyArea(response);f.impact(bolt,f.vec(0,900,0),a)
    assert(#a.events==1 and #b.events==1 and f.finalCount()==1 and #f.commits==1)
end end end
-- Prepared early cancellation is covered for every real profile by the
-- animation consumer. Here a launched empty burst stays paid and spends once.
local f=transport();local before=f.snapshot();local bolt=f.flight(id,false,'quick')
local query=f.impact(bolt,f.vec(0,850,0),nil);f.nearby.actors={}
f.replyArea(assert(f.query(query)))
near(before.magicka-f.snapshot().magicka,75)
assert(f.finalCount()==1 and #f.commits==1 and #f.refunds==0 and f.snapshot().xp==0)
report('PASS: actual normal Ready/Quick plus prepared empowered Mass Frenzy, Mind-only 30/60/120 without Emotion stacking, one 75/112.5 bank/ACK, reticle carrier native area0, incident-side 20ft relay, LOS/dedup/caster exclusions, per-victim nil tokens, empty burst/duplicate reply stay paid once')
