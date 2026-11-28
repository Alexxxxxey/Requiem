-- Single seats measured in model space: seat centre Y/Z, foot Z, depth
-- in front of the centre, and facing (+Y/-Y; a backless stool can rotate).
local types=require('openmw.types')
local util=require('openmw.util')
local common=require('scripts.Requiem.bed_motion')
local balance=require('scripts.Requiem.balance_config')
local cushion=require('scripts.Requiem.cushion_motion')
local M={}
local rows={
    ['f/furn_com_chair_01.nif']={1,-8,-45,31,-1},
    ['f/furn_com_chair_02.nif']={0,14,-17,25,0},
    ['f/furn_com_chair_03.nif']={-2,-4,-36,20,-1},
    ['f/furn_de_chair_01.nif']={-5,-3,-37,24,-1},
    ['f/furn_de_chair_02.nif']={-4,1,-33,23,-1},
    ['f/furn_de_chair_03.nif']={0,-7,-44,26,-1},
    ['f/furn_dwrv_chair00.nif']={-6,10,-33,26,-1},
    ['f/furn_chieftains_chair.nif']={28,6,-42,39,1},
    ['f/furn_com_barstool.nif']={0,22,-22,17,0},
    ['f/furn_com_stool_01.nif']={0,19,-19,24,0},
    ['f/furn_com_stool_02.nif']={0,17,-17,18,0},
    ['f/furn_de_ex_stool_02.nif']={0,18,-19,23,0},
    ['f/furn_de_stool_01.nif']={0,22,-23,22,0},
    ['f/furn_de_stool_02.nif']={0,20,-20,20,0},
    ['f/furn_dwrv_stool00.nif']={0,18,-18,22,0},
    ['f/furn_dwrv_stool10.nif']={0,18,-18,22,0},
    ['hr/f/hr_furn_bre_p_chair1.nif']={-4,36,0,21,-1},
    ['tr/f/tr_furn_de_r_stool_02.nif']={0,24,-22,22,0},
    ['tr/f/tr_furn_de_r_stool_03.nif']={0,13,-33,23,-1},
}
rows['f/furn_stool_01.nif']=rows['f/furn_de_stool_01.nif']
rows['tr/f/tr_furn_com_chair_01.nif']=rows['f/furn_com_chair_01.nif']
rows['tr/f/tr_furn_de_r_stool_01.nif']=rows['f/furn_de_stool_01.nif']

-- Backless benches face across their short axis. All seat samples on a
-- model still refer to the same placed object and its single reservation.
local function bench(model,z,floor,depth,axis,points)
    rows[model]={0,z,floor,depth,0,benchAxis=axis,points=points}
end
local function planks(model,z,floor,depth,axis,span)
    local points={{0,0}}
    for _,offset in ipairs({-span,span}) do
        points[#points+1]=axis=='x' and {offset,0} or {0,offset}
    end
    bench(model,z,floor,depth,axis,points)
    local diningPoints={unpack(points)}
    for along=balance.chairs.benchSpacing,span-1,balance.chairs.benchSpacing do
        for _,x in ipairs({along,-along}) do
            diningPoints[#diningPoints+1]=axis=='x' and {x,0} or {0,x}
        end
    end
    rows[model].diningPoints=diningPoints
end
planks('f/furn_com_bench_01.nif',22,-22,14,'x',51)
planks('f/furn_com_bench_02.nif',19,-19,14,'x',39)
planks('f/furn_de_bench_01.nif',22,-22,14,'x',51)
planks('f/furn_de_bench_02.nif',19,-19,13,'y',19)
planks('f/furn_de_bench_03.nif',22,-23,16,'x',53)
planks('f/furn_de_bench_04.nif',19,-19,16,'x',20)
planks('f/furn_de_ex_bench_01.nif',19,-19,21,'x',49)
planks('f/furn_dwrv_bench00.nif',25,-17,13,'x',41)
planks('f/furn_dwrv_bench10.nif',27,-17,13,'y',19)
planks('pc/i/pc_in_ar_bench_01.nif',32,0,18,'x',40)
bench('pc/i/pc_in_ar_benchbrk_01.nif',32,0,18,'x',{{40,0},{-52,0}})
bench('x/ex_mh_bazaar_bench_01.nif',49,0,26,'y',{{-63,0},{-54,-110},{-54,110},{-34,-205},{-34,205}})

-- Measured native floor pads: nine square and seven round skins share geometry.
for i=1,9 do
    rows[string.format('f/furn_cushion_square_%02d.nif',i)]={0,i==3 and 13.841259 or 13.825680,.167362,40,0,
        kind='cushion',halfX=52,halfY=40}
end
for i=1,7 do
    rows[string.format('f/furn_cushion_round_%02d.nif',i)]={0,26.978661,-.164197,43.537415,0,
        kind='cushion',halfX=43.537415,halfY=43.537415,round=true}
end

for model,row in pairs(rows) do
    row.titleKey=row.kind=='cushion' and 'FurnitureCushion' or row.benchAxis and 'FurnitureBench' or model:find('stool',1,true) and 'FurnitureStool' or 'FurnitureChair'
end

local minUpZ=math.cos(math.rad(balance.chairs.maxTiltDegrees))
local function upright(chair)
    return (chair.rotation*util.vector3(0,0,1)).z>=minUpZ
end

function M.profile(chair)
    if not chair or not chair:isValid() or not chair.enabled or not types.Static.objectIsInstance(chair) then return end
    local model=types.Static.record(chair).model:lower():gsub('\\','/'):gsub('^meshes/','')
    local row=rows[model]
    return row and (row.kind=='cushion' and cushion.upright(chair) or row.kind~='cushion' and upright(chair)) and row or nil
end

local function probes(chair,fit,nearby,shift)
    local rotation=util.transform.rotateZ(fit.yaw)
    local origin=fit.seat+(shift or util.vector3(0,0,0))
    local scenery={ignore=chair,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door}
    local all={collisionType=scenery.collisionType}
    -- Vertical lines catch the upper face of a tabletop, including a thin
    -- mesh with no solid underside. Arms and knees can pass below that face.
    local function line(x,y,bottom,top,includeSeat)
        local p=origin+rotation*util.vector3(x*fit.height,y*fit.height,0)
        return not nearby.castRay(p+util.vector3(0,0,top*fit.height),
                                  p+util.vector3(0,0,bottom*fit.height),includeSeat and all or scenery).hit
    end
    -- A vertical wall or divider can have no upper face in the sampled
    -- height range. Sweep across its side faces between the end poses.
    local function across(x,y,z,includeSeat)
        local a=origin+util.vector3(0,0,z*fit.height)
        local b=a+rotation*util.vector3(x*fit.height,y*fit.height,0)
        local mask=includeSeat and all or scenery
        return not nearby.castRay(a,b,mask).hit and not nearby.castRay(b,a,mask).hit
    end
    return line,across
end

local function seatedClear(line,across,depth)
    local cfg=balance.chairs
    for _,sample in ipairs(cfg.clearanceSections) do
        for _,x in ipairs(cfg.bodyColumns) do
            if not line(x,sample[1],cfg.bodyBottom,sample[2])
                or not across(x,sample[1],sample[2]) then return false end
        end
    end
    -- A lateral entrance can be clear while the seated legs face a wall.
    -- Check every seat's final leg volume, including a freestanding bench;
    -- vertical rays alone cannot detect a wall whose top is above this band.
    for _,x in ipairs(cfg.shinColumns) do
        for _,y in ipairs(cfg.shinRows) do
            if not line(x,y,-depth+cfg.floorMargin,cfg.kneeHeight)
                or not across(x,y,-depth+cfg.floorMargin)
                or not across(x,y,cfg.kneeHeight) then return false end
        end
    end
    return true
end

local function passageClear(line,across,side,depth,frontStand)
    local cfg=balance.chairs
    local sideways=side~=0
    local distance=sideways and cfg.sideStand or frontStand or cfg.frontStand
    local steps=math.ceil(distance/cfg.sweepSpacing)
    for i=1,steps do
        local progress=i/steps
        local x=side*distance*progress
        local y=(sideways and cfg.sideBackset or distance)*progress
        -- Shoulders / hips sweep the full distance. Near the flank also
        -- check the leading knee at its folded height under the table.
        for _,width in ipairs(sideways and cfg.sideTorsoRows or cfg.bodyColumns) do
            local dx=sideways and x or width
            local dy=sideways and y+width or y
            -- Front clips already fit the measured seat, including models
            -- whose simplified collision fills the space over the cushion.
            -- Lateral entry must additionally clear the seat's own armrests.
            if not line(dx,dy,cfg.bodyBottom,cfg.transitionTop,sideways) then return false end
        end
        if sideways and not line(x,y+cfg.kneeForward,cfg.bodyBottom,cfg.kneeHeight) then return false end
    end
    -- At the first/last standing key both boots need the floor, not a chair
    -- plank, a table pedestal or another object below seat level.
    local x=side*distance
    local y=sideways and cfg.sideBackset or distance
    for _,dx in ipairs(cfg.bodyColumns) do
        if not line(x+dx,y,-depth+cfg.floorMargin,cfg.transitionTop,sideways) then return false end
    end
    return across(x,y,cfg.kneeHeight,sideways) and across(x,y,cfg.dividerHeight,sideways)
end

function M.clear(chair,fit,nearby,shift)
    local line,across=probes(chair,fit,nearby,shift)
    local depth=(fit.seat.z-fit.entry.z)/fit.height
    if fit.kind=='cushion' then
        local row=M.profile(chair)
        return row~=nil and cushion.clear(chair,row,fit,nearby,shift)
            and passageClear(line,across,0,depth,fit.frontStand)
    end
    return seatedClear(line,across,depth) and passageClear(line,across,fit.side or 0,depth)
end

local single={{0,0}}
local function approach(chair,seat,front,height,depth,delta,nearby,dining,admit,lateralFirst)
    local fit={seat=seat,yaw=math.atan2(front.x,front.y),height=height,dining=dining}
    local line,across=probes(chair,fit,nearby)
    if not seatedClear(line,across,depth) then return end
    local right=util.transform.rotateZ(fit.yaw)*util.vector3(1,0,0)
    local nearer=delta:dot(right)>=0 and 1 or -1
    local order=lateralFirst and {nearer,-nearer} or {0,nearer,-nearer}
    for _,side in ipairs(order) do
        if passageClear(line,across,side,depth) then
            fit.side=side
            if not admit or admit(fit) then return fit end
        end
    end
end

-- Look for an actual tabletop across the plank. Writing desks use the same
-- side-entry/support mode. A wall, a chest at the
-- same height, or a table beyond foot reach does not orient a bench.
local function workSurface(name)
    name=name:lower()
    return name:find('%f[%a]table%f[%A]') or name:find('%f[%a]desk%f[%A]')
end
local function tableDistance(chair,seat,front,height,nearby,reaches)
    local cfg=balance.chairs
    local options={ignore=chair,collisionType=nearby.COLLISION_TYPE.World}
    local low=util.vector3(0,0,cfg.tableRise[1]*height)
    local high=util.vector3(0,0,cfg.tableRise[2]*height)
    for _,reach in ipairs(reaches or cfg.tableReach) do
        local p=seat+front*(reach*height)
        local hit=nearby.castRay(p+high,p+low,options)
        local obj=hit.hitObject
        if obj and (types.Static.objectIsInstance(obj) or types.Container.objectIsInstance(obj)
            or types.Activator.objectIsInstance(obj)) then
            local model=obj.type.record(obj).model or ''
            if workSurface(obj.recordId) or workSurface(model) then
                return reach
            end
        end
    end
end

local function diningSeat(chair,actor,row,nearby,hit,height,axis,admit)
    local scale=chair.scale
    local depth=(row[2]-row[3])*scale/height
    local best,distance,paired
    local function consider(p)
        local seat=chair.position+chair.rotation*util.vector3(p[1]*scale,p[2]*scale,row[2]*scale)
        local d=(seat-(hit or actor.position)):length()
        if best and d>=distance then return end
        local delta=actor.position-seat
        local front=delta:dot(axis)>=0 and axis or -axis
        local near=tableDistance(chair,seat,front,height,nearby)
        local far=tableDistance(chair,seat,-front,height,nearby)
        if not near and not far then return end
        paired=true
        if far and (not near or far<near) then front=-front end
        local function facing(dir)
            local fit=approach(chair,seat,dir,height,depth,delta,nearby,true,admit)
            if fit then return fit end
            -- Keep the hips on the same plank, leaving room around the apron.
            for _,fraction in ipairs(balance.chairs.benchHipOffsets) do
                local inset=seat+dir*(row[4]*scale*fraction)
                if fraction>0 or tableDistance(chair,inset,dir,height,nearby) then
                    fit=approach(chair,inset,dir,height,depth,actor.position-inset,nearby,true,admit)
                end
                if fit then return fit end
            end
        end
        local fit=facing(front)
        if not fit and near and far then fit=facing(-front) end
        if fit then best,distance=fit,d end
    end
    for _,p in ipairs(row.diningPoints or row.points) do consider(p) end
    return best,paired
end

function M.seat(chair,actor,row,nearby,hit,admit)
    -- Cached profiles must not admit a chair that has since tipped over.
    if not upright(chair) then return end
    local scale=chair.scale
    local height=common.actorHeight(actor)
    if row.kind=='cushion' then
        local cfg=balance.chairs.cushions
        local _,width=common.actorScales(actor)
        if row.halfX*scale<(row.round and cfg.minRoundRadius or cfg.minHalfWidth)*width
            or row.halfY*scale<(row.round and cfg.minRoundRadius or cfg.minHalfDepth)*width
            or row.halfY*scale>cfg.maxHalfDepth*width
            or (row[2]-row[3])*scale/height>cfg.maxSeatHeight then return end
        local seat=chair.position+chair.rotation*util.vector3(0,0,row[2]*scale)
        local delta=actor.position-seat
        local yaw=math.atan2(delta.x,delta.y)
        if not row.round then
            -- Face one of the two broad edges: a diagonal standing key could
            -- put the heels through the square pad's longer corner diagonal.
            local forward=chair.rotation*util.vector3(0,1,0)
            if delta:dot(forward)<0 then forward=-forward end
            yaw=math.atan2(forward.x,forward.y)
        end
        local fit={seat=seat,yaw=yaw,height=height,width=width,side=0,
            kind='cushion',actorId=actor.id,rootForward=cfg.rootForward,frontStand=cfg.frontStand}
        local line,across=probes(chair,fit,nearby)
        if cushion.clear(chair,row,fit,nearby) and passageClear(line,across,0,(row[2]-row[3])*scale/height,cfg.frontStand)
            and (not admit or admit(fit)) then return fit end
        return
    end
    local axis
    if row.benchAxis then
        axis=chair.rotation*(row.benchAxis=='x' and util.vector3(0,1,0) or util.vector3(1,0,0))
        local fit,paired=diningSeat(chair,actor,row,nearby,hit,height,axis,admit)
        if paired then return fit end
    end
    local best,distance
    for _,p in ipairs(row.points or single) do
        local seat=chair.position+chair.rotation*util.vector3(p[1]*scale,(p[2]+row[1])*scale,row[2]*scale)
        local delta=actor.position-seat
        local front=chair.rotation*util.vector3(0,row[5],0)
        if row.benchAxis then
            front=axis
            if delta:dot(front)<0 then front=-front end
        elseif row[5]==0 then front=delta end
        local d=(seat-(hit or actor.position)):length()
        if not best or d<distance then
            local depth=(row[2]-row[3])*scale/height
            -- A fixed-facing chair can put its feet under a nearby tabletop,
            -- just like a dining bench. Prefer a supported open flank and
            -- retain the same collision-support compensation when settling.
            -- Stools still face the actor; benches keep their own chooser.
            local dining=not row.benchAxis and row[5]~=0
                and tableDistance(chair,seat,front,height,nearby,balance.chairs.chairTableReach)~=nil
            local fit=approach(chair,seat,front,height,depth,delta,nearby,dining,admit,dining)
            if not fit and row.benchAxis then
                fit=approach(chair,seat,-front,height,depth,delta,nearby)
            end
            if fit then best,distance=fit,d end
        end
    end
    return best
end

local function placeFit(chair,actor,row,nearby,fit)
    local scale,rotation=chair.scale,util.transform.rotateZ(fit.yaw)
    local bounds=types.Actor.getPathfindingAgentBounds(actor)
    local gap=row[4]*scale+math.max(bounds.halfExtents.x,bounds.halfExtents.y)+balance.chairs.entryClearance
    local x,y=0,gap
    if fit.side~=0 then
        x=fit.side*balance.chairs.sideStand*fit.height
        y=balance.chairs.sideBackset*fit.height
    end
    local entry=fit.seat+rotation*util.vector3(x,y,(row[3]-row[2])*scale)
    local rest=balance.nightRest
    local floor=nearby.castRay(entry+util.vector3(0,0,rest.floorProbeLift),entry-util.vector3(0,0,rest.floorProbeDepth),
        {ignore=chair,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door+nearby.COLLISION_TYPE.HeightMap})
    if floor.hit then entry=floor.hitPos end
    fit.entry=entry
    fit.anchor=fit.seat+rotation*util.vector3(0,(fit.rootForward or balance.chairs.rootForward)*(fit.width or fit.height),0)
    return fit
end

-- Shared admission used by the live controller and the opt-in placed audit.
-- A lateral dining pose also needs a supported standing/exit location.
function M.atFlank(actor,fit)
    local ext=types.Actor.getPathfindingAgentBounds(actor).halfExtents
    local delta=actor.position-fit.entry
    return types.Actor.isOnGround(actor) and math.abs(delta.z)<=balance.nightRest.walkArrival
        and delta.x^2+delta.y^2<=math.min(ext.x,ext.y,balance.chairs.sideStand*fit.height/2)^2
end
function M.canEnter(actor,fit,landing)
    if fit.side==0 then return true end
    if M.atFlank(actor,fit) then fit.aisle=actor.position;return true end
    local rot=util.transform.rotateZ(fit.yaw)
    local lift=util.vector3(0,0,types.Actor.getPathfindingAgentBounds(actor).halfExtents.z)
    for _,offset in ipairs(balance.chairs.benchAisleOffsets) do
        local goal=fit.entry+rot*util.vector3(offset[1]*fit.side,offset[2],0)*fit.height
        local floor=landing.standing(actor,goal)
        if floor and math.abs(floor.z-fit.entry.z)<=balance.nightRest.walkArrival and
            ((goal-fit.entry):length()<1 or landing.clearSegment(actor,goal+lift,fit.entry+lift)) then
            fit.aisle=floor
            return true
        end
    end
    return false
end
function M.fit(chair,actor,row,nearby,hit,canEnter)
    local _,width=common.actorScales(actor)
    local function admit(fit)
        fit.width=width
        placeFit(chair,actor,row,nearby,fit)
        return canEnter(fit)
    end
    local fit=M.seat(chair,actor,row,nearby,hit,canEnter and admit)
    if fit then fit.width=width;if not fit.entry then placeFit(chair,actor,row,nearby,fit) end end
    return fit
end

-- Clip tiers are in skeleton units; race height and placed scale both apply.
function M.inColumn(position,anchor)
    local d=position-anchor
    local cfg=balance.nightRest
    return d.x*d.x+d.y*d.y<=cfg.placementTolerance^2 and math.abs(d.z)<=cfg.maxBedDisplacement
end

-- Predict an external tabletop supporting the standing collision capsule.
-- The seated body can fit beneath it while the capsule overlaps its edge.
-- Sample its footprint, rather than only the centre or a walkable step height.
function M.supportZ(chair,actor,fit,nearby)
    local cfg=balance.chairs
    local ext=types.Actor.getPathfindingAgentBounds(actor).halfExtents
    local radius=math.max(ext.x,ext.y)
    local rise=util.vector3(0,0,cfg.supportProbeRise)
    local options={ignore=chair,collisionType=nearby.COLLISION_TYPE.World+nearby.COLLISION_TYPE.Door}
    local highest
    for _,offset in ipairs(cfg.supportProbeOffsets) do
        local bottom=fit.anchor+util.vector3(offset[1]*radius,offset[2]*radius,0)
        local hit=nearby.castRay(bottom+rise,bottom,options)
        if hit.hit and hit.hitNormal.z>=balance.spatialTeleport.minFloorNormalZ
            and (not highest or hit.hitPos.z>highest) then highest=hit.hitPos.z end
    end
    return highest
end

local function tier(v,lo,hi)return math.max(lo,math.min(hi,5*math.floor(v/5+.5))) end
local function seatTier(fit)
    return tier((fit.seat.z-fit.entry.z)/fit.height,fit.kind=='cushion' and 0 or 20,fit.kind=='cushion' and 40 or 80)
end
function M.standingKey(fit,root)
    local cfg=balance.chairs
    local side=fit.side or 0
    local x=side*cfg.sideStand
    local y=(side==0 and (fit.frontStand or cfg.frontStand) or cfg.sideBackset)-(fit.rootForward or cfg.rootForward)
    local z=tier((fit.seat.z-root.z)/fit.height,-80,80)-seatTier(fit)
    local route=side==1 and 'right' or side==-1 and 'left' or 'front'
    return root+util.transform.rotateZ(fit.yaw)*util.vector3(x*(fit.width or fit.height),y*(fit.width or fit.height),z*fit.height),
        'requiemstridechair'..route..((z+160)/5)
end
function M.dressCushionGroup(fit)
    return 'requiemcushionsidefold'..seatTier(fit)
end
function M.group(fit,z)
    local side=fit.side==1 and 'right' or fit.side==-1 and 'left' or ''
    local group=fit.cushionGroup or (fit.kind=='cushion' and 'requiemcushion' or 'requiemchair'..side)..seatTier(fit)
    local correction=tier((fit.seat.z-z)/fit.height,-80,80)
    if correction~=0 then group=group..(correction>0 and 'up' or 'down')..math.abs(correction) end
    return group
end
return M
