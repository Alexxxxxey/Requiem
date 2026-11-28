local function read(p)local f=assert(io.open(p));local s=f:read('*a');f:close();return s end
dofile('tools/test_mark_slots.lua')
local rules=require('scripts.Requiem.intervention_rules')
local points={{x=8192,y=8192,name='NE'},{x=-8192,y=-8192,name='SW'},{x=0,y=0,name='center'},{x=8192,y=-8192,name='SE'}}
for _,p in ipairs(points)do p.z=0;p.cellId=p.name end
local sorted=rules.nearest({x=0,y=0},points,3)
assert(sorted[1].name=='center' and sorted[2].name=='SW' and sorted[3].name=='SE')
local adapter={cell=function(id)return{id=id}end,markers=function(c,n)return c.id=='b' and {{cellId='b',x=0,y=0,z=0,name=n}}or{}end,
 doors=function(c)return c.id=='a' and {{id='b'},{id='a'}}or{}end,exterior=function(n)return points end}
assert(rules.resolve({id='a'}, {}, 'almsivi',1,adapter)[1].name=='almsivi')
adapter.doors=function()return{{id='ext',exterior=true,position={x=0,y=0}}}end
assert(rules.resolve({id='a'}, {}, 'divine',1,adapter)[1].name=='center')
local cfg=require('scripts.Requiem.balance_config').mysticismTeleport
local replies={};local position={cellId='A',x=1,y=2,z=3,yaw=1,name='A'}
local allowed=true;local moves={};local poolCount=3
local actor={id='player',isValid=function()return true end,sendEvent=function(_,_,data)replies[#replies+1]=data end}
package.loaded['scripts.Requiem.teleport_destination']={allowed=function()return allowed end,capture=function()return position end,
 toPoint=function(_,p)if not allowed then return false end;moves[#moves+1]=p;return true end}
package.loaded['scripts.Requiem.intervention_destinations']={resolve=function(_,network,limit)
 local out={};for i=1,math.min(poolCount,limit)do out[i]={name=network..i,cellId=network,x=i,y=0,z=0,yaw=0}end;return out end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=print}
local server=dofile('scripts/Requiem/mysticism_teleport_global.lua')
local token=0
local function cast(id,emp)token=token+1;server.eventHandlers.RequiemMysticismTeleportCast({actor=actor,token=token,spellId=id,empowered=emp});return replies[#replies]end
local function choose(i)server.eventHandlers.RequiemMysticismTeleportChoice({actor=actor,token=token,index=i})end
assert(cast('recall').result=='NO_MARK')
assert(cast('mark').result=='SUCCESS');assert(server.engineHandlers.onSave().active==1)
assert(cast('recall').result=='SUCCESS' and moves[#moves].name=='A')
for slot=2,3 do
 position={cellId='place'..slot,x=slot,y=0,z=0,yaw=slot,name='place'..slot}
 assert(cast('mark',true).result=='CHOICE');choose(slot)
end
local saved=server.engineHandlers.onSave();assert(#saved.slots==3 and saved.active==3)
server.engineHandlers.onLoad(saved);saved.slots[1].x=999
assert(server.engineHandlers.onSave().slots[1].x==1)
local reply=cast('mark',false);assert(#reply.options==3);choose(nil)
assert(server.engineHandlers.onSave().active==3)
cast('mark',false);choose(2);assert(server.engineHandlers.onSave().active==2)
cast('recall',true);choose(1);local n=#moves;choose(2);assert(#moves==n and server.engineHandlers.onSave().active==1)
cast('recall');assert(moves[#moves].name=='A')
for _,network in ipairs({'almsivi','divine'})do for count=1,4 do
 poolCount=count;local id=network=='almsivi' and 'almsivi intervention' or 'divine intervention'
 assert(cast(id).result=='SUCCESS' and moves[#moves].name==network..1)
 reply=cast(id,true)
 if count==1 then assert(reply.result=='SUCCESS')else assert(#reply.options==math.min(count,3));choose(2);assert(moves[#moves].name==network..2)end
end end
cast('recall',true);n=#moves;allowed=false;choose(1);assert(#moves==n and replies[#replies].result=='RESTRICTED')
assert(cast('mark',true).result=='RESTRICTED')
allowed=true
cast('recall',true);server.engineHandlers.onLoad(server.engineHandlers.onSave());n=#moves;choose(1);assert(#moves==n)
print('PASS: global Mark/Recall 0–3 slots, replacement, active, detached save/load, cancel, duplicate choice, restrictions; Intervention separate pools 1/2/3+ normal/empowered')
-- Actual ability-direct controller path: one commit and no native dispatch.
package.loaded['openmw.types']={Actor={activeEffects=function()return {getEffect=function()end} end}}
package.loaded['openmw.interfaces']={}
local src=read('scripts/Requiem/casting_controller_player.lua')
local body=assert(src:match('(local function executeProfiledRelease%b().-)\nlocal function '))
local profiles=require('scripts.Requiem.spell_cast_profiles')
local commits,refunds,releases=0,0,0
local env=setmetatable({profiles=profiles,I={RequiemMysticismTeleport={release=function()releases=releases+1 end}},
 number=function(v,d)return tonumber(v)or d end,
 commitReservedMagicCost=function()commits=commits+1;return true end,
 refundReservedMagicCost=function()refunds=refunds+1 end,
 commitDirectMagicCost=function()commits=commits+1;return true end,
 playPreparedReleaseSound=function()end,setCastMode=function()end},{__index=_G})
local fn=assert(loadstring(body..'\nreturn executeProfiledRelease'));setfenv(fn,env);local execute=fn()
for id in pairs(cfg.spells)do
 local p=profiles.get(id);assert(p.empowered.requiredPerk=='requiem.mysticism.empowered_teleportation')
 for _,emp in ipairs({false,true})do local before=commits;assert(execute(id,p,'test',emp,p.empowered,123));assert(commits==before+1)end
end
assert(releases==8 and commits==8 and refunds==0)
print('PASS: actual ability executor commits once, eight releases, shared empowerment perk gate; no native/OSSC path')
-- Actual player continuation/UI: one noise per release, XP only once on success.
local events,noise,xp={},0,0
local mode,layout
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,sendGlobalEvent=function(n,d)events[#events+1]={n,d}end}
package.loaded['openmw.self']={object=actor}
package.loaded['openmw.types']={Actor={isDead=function()return false end}}
package.loaded['openmw.interfaces']={RequiemSpellNoise={emitCast=function()noise=noise+1 end},
 SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end},
 UI={getMode=function()return mode end,addMode=function()mode='Interface'end,removeMode=function()mode=nil end},
 MWUI={templates={textNormal={},textHeader={}}}}
package.loaded['openmw.ui']={TYPE={Text=1,Flex=2},ALIGNMENT={Center=1},content=function(x)return x end,create=function(l)layout=l.content[1].content;return{destroy=function()end,update=function(e)layout=e.layout.content[1].content end}end,showMessage=function()end}
package.loaded['openmw.util']={vector2=function(x,y)return{x=x,y=y}end}
package.loaded['openmw.async']={callback=function(_,f)return f end}
package.loaded['scripts.Requiem.item_picker_ui']={fixedWindow=dofile('tools/fixtures/floating_window_ui.lua'),selectedTextColor='selected',disabledTextColor='disabled',
 area=function(rows)return {content=rows}end,
 registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,
 selectionSlot=function(inner,w,h,selected,onClick)return {selected=selected,content={inner},events={mouseClick=onClick}}end}
local player=dofile('scripts/Requiem/mysticism_teleport_player.lua')
local function choice(index)return layout[2].content[1].content[index]end
player.interface.release('mark',true);assert(noise==1)
local t=events[#events][2].token
player.eventHandlers.RequiemMysticismTeleportResult({token=t,result='CHOICE',action='mark',empowered=true,options={{slot=1},{slot=2},{slot=3}}})
player.engineHandlers.onFrame();player.engineHandlers.onFrame();assert(mode=='Interface')
local eventCount=#events
layout[#layout].content[1].events.mouseClick();assert(#events==eventCount) -- confirm disabled initially
choice(2).events.mouseClick();assert(#events==eventCount and mode=='Interface' and choice(2).selected)
assert(choice(2).content[1].props.textColor=='selected')
choice(1).events.mouseClick();assert(choice(1).selected and not choice(2).selected and #events==eventCount)
choice(2).events.mouseClick()
local confirm=layout[#layout].content[1].events.mouseClick
confirm();confirm();assert(#events==eventCount+1 and events[#events][2].index==2 and not mode and noise==1)
player.eventHandlers.RequiemMysticismTeleportResult({token=t,result='SUCCESS'})
player.eventHandlers.RequiemMysticismTeleportResult({token=t,result='SUCCESS'});assert(xp==1)
player.interface.release('recall',true);t=events[#events][2].token
player.eventHandlers.RequiemMysticismTeleportResult({token=t,result='CHOICE',action='recall',options={{slot=1,point={name='A'}},{slot=2,point={name='B'}}}})
player.engineHandlers.onFrame();player.engineHandlers.onFrame();mode=nil;player.engineHandlers.onFrame()
assert(events[#events][1]=='RequiemMysticismTeleportChoice' and events[#events][2].index==nil and xp==1)
player.eventHandlers.RequiemMysticismTeleportResult({token=t,result='SUCCESS'});assert(xp==1)
print('PASS: player selection-before-confirm, disabled empty confirmation, reselection, double-click guard, menu ownership/deferred host, Escape cancellation, one noise, duplicate/late XP suppression')
-- Exercise GLOBAL engine adapter and shared destination primitive.
local types={Static={},Door={isTeleport=function(d)return d.dest~=nil end,destCell=function(d)return d.dest end,destPosition=function(d)return d.position end},
 Player={objectIsInstance=function()return true end,isTeleportingEnabled=function()return allowed end},Actor={isDead=function()return false end}}
local function cell(id,ext,objects)
 return{id=id,name=id,displayName=id,isExterior=ext,getAll=function(_,kind)return objects[kind] or {}end}
end
local cells={};local rotation={getYaw=function()return .5 end}
local a=cell('origin',true,{})
local temple=cell('temple',true,{})
local divine=cell('fort',true,{})
local function marker(id,c,x)
 return{id=id,count=1,isValid=function()return c.loaded==true end,recordId=id,cell=c,position={x=x,y=0,z=0},rotation=rotation}
end
local tm=marker('TempleMarker',temple,8192);local dm=marker('DivineMarker',divine,16384)
temple.getAll=function()temple.loaded=true;return {}end -- engine hides markers from enumeration
divine.getAll=function()divine.loaded=true;return {}end
cells={a,temple,divine}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={regions={records={}},contentFiles={has=function(f)return f=='fixture.esm'end},getFormId=function(f,i)return f..':'..i end}
package.loaded['openmw.util']={vector3=function(x,y,z)return{x=x,y=y,z=z}end,transform={rotateZ=function(yaw)return yaw end}}
package.loaded['openmw.world']={cells=cells,getCellById=function(id)for _,c in ipairs(cells)do if c.id==id then return c end end end}
package.loaded['scripts.Requiem.intervention_reference_index']={
 {file='fixture.esm',index=1,record='templemarker',cell={x=1,y=0}},
 {file='fixture.esm',index=2,record='divinemarker',cell={x=2,y=0}},
 {file='missing.esm',index=3,record='templemarker',cell={x=3,y=0}},
}
package.loaded['openmw.world'].getExteriorCell=function(x)return x==1 and temple or divine end
package.loaded['openmw.world'].getObjectByFormId=function(id)return id=='fixture.esm:1' and tm or dm end
assert(not tm:isValid() and not dm:isValid())
package.loaded['scripts.Requiem.teleport_destination']=nil
package.loaded['scripts.Requiem.intervention_destinations']=nil
local destinations=require('scripts.Requiem.intervention_destinations')
local traveller={cell=a,position={x=0,y=0,z=0},rotation=rotation,isValid=function()return true end,
 teleport=function(_,c,pos,yaw)assert(c==temple and pos.x==8192 and yaw==.5)end}
assert(destinations.resolve(traveller,'almsivi',3)[1].cellId=='temple')
assert(destinations.resolve(traveller,'divine',3)[1].cellId=='fort')
local dest=require('scripts.Requiem.teleport_destination')
assert(dest.toPoint(traveller,dest.capture(tm)))
allowed=false;assert(not dest.toPoint(traveller,dest.capture(tm)))
tm.count=0;assert(#destinations.resolve(traveller,'almsivi',3)==0)
print('PASS: hidden markers excluded from getAll, unloaded cell registration before FormId resolution, separate pools, missing content/deleted reference exclusion, live coordinates and teleport guard')
