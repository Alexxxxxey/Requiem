-- Drive the production HUD across asynchronous combat replies and camera changes.
local function vec(x,y,z)
    local mt={}
    mt.__add=function(a,b)return vec(a.x+b.x,a.y+b.y,a.z+b.z)end
    mt.__sub=function(a,b)return vec(a.x-b.x,a.y-b.y,a.z-b.z)end
    return setmetatable({x=x,y=y,z=z,dot=function(a,b)return a.x*b.x+a.y*b.y+a.z*b.z end,
        length=function(a)return math.sqrt(a:dot(a))end},mt)
end
local now,wall,offset=0,false,0
local player,actors,drawn={},{},{}
local function actor(id,x,title)
    local a={id=id,title=title,enabled=true,cell={},position=vec(x,20,0),hp=60,
        scale=1,weaponLift=15,bodyHeight=40}
    a.validityReads=0
    function a:isValid()
        self.validityReads=self.validityReads+1
        return true
    end
    function a:getBoundingBox()
        return {center=self.position+vec(self.weaponLift,0,0),halfSize=vec(5,5,self.bodyHeight+self.weaponLift)}
    end
    function a:sendEvent(event,data)
        assert(event=='RequiemActorInspectRequest' and data.requester==player and data.combatTargetOnly)
        self.request=data.requestId
    end
    actors[#actors+1]=a
    return a
end
package.loaded['openmw.util']={vector2=vec,vector3=vec,bitOr=function()return 7 end}
package.loaded['openmw.self']={object=player,position=vec(200,20,0),cell={isInSameSpace=function()return true end}}
package.loaded['openmw.core']={getRealTime=function()return now end}
package.loaded['openmw.ui']={screenSize=function()return vec(1000,600)end}
package.loaded['openmw.camera']={getPosition=function()return vec(0,0,0)end,
    viewportToWorldVector=function()return vec(0,1,0)end,
    worldToViewportVector=function(head)return vec(head.x+offset,240-head.z)end}
package.loaded['openmw.nearby']={actors=actors,COLLISION_TYPE={World=1,Door=2,HeightMap=4,Actor=8},
    castRay=function(from,to,options)
        if options.collisionType==8 then
            for _,a in ipairs(actors) do
                if a.position==to and not a.noCollider then
                    assert(from.z>to.z+a.bodyHeight)
                    return {hit=true,hitObject=a,hitPos=to+vec(0,0,a.bodyHeight)}
                end
            end
            return {hit=false}
        end
        assert(options.collisionType==7);return {hit=wall}
    end}
package.loaded['openmw.types']={Actor={isDead=function(a)return a.dead end,stats={dynamic={
    health=function(a)return {current=a.hp,base=100,modifier=20}end}}}}
package.loaded['openmw.interfaces']={RequiemActorIdentity={name=function(a)return a.title end}}
package.loaded['scripts.RequiemHUD.hud_view']={enemy=function(id,pos,name,hp,maximum,distance)
    drawn[id]=pos and {pos=pos,name=name,hp=hp,maximum=maximum,distance=distance}
end}
local hud=dofile('optional/requiem_hud/scripts/RequiemHUD/enemy_health.lua')
local a,b,c=actor('one',200,'Fargoth'),actor('two',600,'Wood Elf'),actor('three',750,'Mudcrab')
local function frame(t)now=t;hud.frame(vec(500,300))end
local function reply(actor,active,id)hud.changed{actor=actor,attacking=active,requestId=id or actor.request}end
frame(0);assert(a.request and b.request and c.request and not next(drawn))
reply(a,true);reply(b,true);reply(c,false);frame(.01)
assert(drawn.one.hp==60 and drawn.one.maximum==120 and drawn.one.name=='Fargoth' and drawn.two.name=='Wood Elf' and not drawn.three)
assert(drawn.one.distance==0 and drawn.two.distance==400)
assert(drawn.one.pos.x==100 and drawn.one.pos.y==100)
a.weaponLift=80;frame(.015);assert(drawn.one.pos.x==100 and drawn.one.pos.y==100)
a.position=vec(210,20,12);offset=100;frame(.02);assert(drawn.one.pos.x==155 and drawn.one.pos.y==94)
a.scale=2;a.bodyHeight=80;frame(.03);assert(drawn.one.pos.y==74)
wall=true;frame(.12);assert(not next(drawn))
wall=false;b.hp=30;b.position=vec(602,20,0);frame(.23)
assert(drawn.two.hp==30 and drawn.two.maximum==120 and drawn.two.distance==400)
b.position=vec(650,20,0)
c.noCollider=true
frame(.32);reply(a,false);reply(a,true,a.request-1);reply(c,true);frame(.33)
assert(not drawn.one and drawn.two.distance==450 and drawn.three)
local originalY=drawn.three.pos.y
c.weaponLift=70;frame(.34);assert(drawn.three.pos.y==originalY)
c.position=vec(750,-10,0);b.dead=true;frame(.35);assert(not next(drawn))
c.position=vec(1200,20,0);frame(.45);assert(not drawn.three)
c.position=vec(200,20,0);frame(.50);assert(drawn.three)
frame(1.6);assert(not next(drawn),'expired combat replies must hide plates')
hud.reset();reply(c,true);frame(1.61);assert(not next(drawn))
print('PASS concurrent attacker health, identity, projection/scale, obstruction, target change, death, expiry and reset')

-- A crowded view still polls combat targets on the normal discovery clock.
-- Between scans, neutral and pending actors require no native validity reads.
hud.reset()
local crowd={}
for i=1,20 do crowd[i]=actor('crowd'..i,200+i,'Resident') end
frame(2)
for i,resident in ipairs(crowd) do
    if i<20 then reply(resident,i<=3) end
    resident.validityReads=0
end
for i=1,12 do frame(2+i/60) end
for i,resident in ipairs(crowd) do
    assert(resident.validityReads==(i<=3 and 12 or 0),'neutral frame polling '..i)
end
frame(2.31)
reply(crowd[20],true)
frame(2.32)
assert(drawn.crowd20,'newly confirmed attacker must appear on the next frame')
reply(crowd[1],false)
assert(not drawn.crowd1,'former attacker must lose its bar')
hud.reset()
assert(not next(drawn))
print('PASS crowded HUD scans, pending and neutral actors, promotion and removal')

-- Inspect the actual widget tree, including the renderer's update cache.
local ui=package.loaded['openmw.ui']
ui.TYPE={Widget=1,Image=2,Text=3};ui.ALIGNMENT={Center=1}
ui.texture=function(args)return args.path end
ui.content=function(children)return children end
local node
ui.create=function(layout)
    node={layout=layout,update=function()end}
    return node
end
package.loaded['openmw.util'].color={hex=function(code)return code end}
package.loaded['openmw.core'].l10n=function()return function(key)return key end end
package.loaded['openmw.interfaces'].MWUI={templates={textNormal={}}}
local view=dofile('optional/requiem_hud/scripts/RequiemHUD/hud_view.lua')
local function plate(distance,current,maximum)
    local point=vec(600,300)
    view.enemy('one',point,'Fargoth',current,maximum,distance,vec(1600,900))
    local rows=node.layout.content
    local width=rows[2].props.size.x
    local label=rows[#rows].props
    assert(label.position.y==rows[2].props.position.y and label.size.y==rows[2].props.size.y)
    assert(node.layout.props.position.y+node.layout.props.size.y==point.y-5)
    return width,label.text
end
local near,caption=plate(0,75,120)
assert(caption=='75 / 120')
local middle=plate(800,75,120)
local far=plate(1600,75,120)
assert(near>middle and middle>far and far==plate(9000,75,120))
local _,before=plate(0,5000,10000)
local _,after=plate(0,5001,10000)
assert(before=='5000 / 10000' and after=='5001 / 10000')
local _,alive=plate(1600,.4,200);assert(alive=='1 / 200')
local _,empty=plate(1600,0,0);assert(empty=='0 / 0')
print('PASS actual enemy bars shrink with distance, remain anchored and refresh the current / maximum caption')
