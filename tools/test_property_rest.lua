-- Exercise the real policy and both sides of the native Rest admission gate.
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.propertyRest
local catalog=require('scripts.Requiem.property_catalog')
local cell={id="balmora, ra'virr: trader",isExterior=false}
local player={recordId='player',cell=cell,ranks={},expelled={},alive=true,controls=true,quests={}}
player.object=player
local globals={}
local types={NPC={getFactionRank=function(p,f)return p.ranks[f] or 0 end,
    isExpelled=function(p,f)return p.expelled[f] or false end},
    Player={quests=function(p)return p.quests end,CONTROL_SWITCH={Controls='Controls'},
        getControlSwitch=function(p)return p.controls end},
    Actor={isDead=function(p)return not p.alive end}}
package.loaded['openmw.types']=types
local rules=require('scripts.Requiem.property_rest_rules')
local grants={}
local function allowed(target,entry)
    return rules.allowed(player,target,entry or catalog.lookup(player.cell.id),cfg,player.quests,globals,grants)
end
assert(not allowed(),'an open shop must not admit time skip')
player.cell={id="seyda neen, fargoth's house",isExterior=false}
assert(not allowed(),'rest review must work outside the old access reviews')
assert(catalog.lookup(player.cell.id).reviewStatus=='PROPOSED','rest must not promote access')
local function bed(owner,global)
    return {cell=player.cell,owner=owner or {},globalVariable=global,isValid=function(b)return b.valid~=false end}
end
local free=bed()
assert(allowed(free),'native free beds remain permitted in a private building')
free.enabled=false;assert(not allowed(free));free.enabled=true
local owned=bed({recordId='fargoth'})
local ok,reason=allowed(owned)
assert(not ok and reason=='PropertyRestOwnedBed','foreign bed check cannot depend on witnesses')
assert(allowed(bed({recordId='player'})))
local rented=bed({recordId='innkeeper'},'rent_test')
assert(not allowed(rented));globals.rent_test=1;assert(allowed(rented))
globals.rent_test=0;assert(not allowed(rented),'expired rental')
local factionBed=bed({factionId='mages guild',factionRank=2})
player.ranks['mages guild']=1;assert(not allowed(factionBed))
player.ranks['mages guild']=2;assert(allowed(factionBed))
player.expelled['mages guild']=true;assert(not allowed(factionBed))
player.expelled['mages guild']=false
local foreignCell=player.cell
player.cell={id='new mod interior',isExterior=false};assert(allowed())
assert(not allowed(free),'bed cannot be used from another cell')
player.cell={id='@exterior:0,0',isExterior=true};assert(allowed())
for _,id in ipairs({'balmora, eight plates',"caldera, shenk's shovel",
    'balmora, guild of mages','mournhold, great bazaar','old mournhold: manor district'})do
    player.cell={id=id,isExterior=false};assert(allowed(),id)
end
for id,grant in pairs(cfg.housing)do
    player.cell={id=id,isExterior=false}
    assert(not allowed(nil,{restPolicy='RESTRICTED'}),id..' before grant')
    player.quests[grant.quest]={stage=grant.stage-1};assert(not allowed(nil,{restPolicy='RESTRICTED'}))
    player.quests[grant.quest].stage=grant.stage
    assert(allowed(nil,{restPolicy='RESTRICTED'}),id..' after grant')
    if grant.maxStage then
        player.quests[grant.quest].stage=grant.maxStage+1
        assert(not allowed(nil,{restPolicy='RESTRICTED'}),id..' excluded quest branch')
    end
    player.quests={}
end
player.cell=foreignCell
grants[player.cell.id]=true;assert(allowed() and allowed(owned));grants[player.cell.id]=nil
assert(allowed(nil,{restPolicy='RESTRICTED',ownerNpcIds={'player'}}))
assert(rules.allowed(player,owned,{}, {enabled=false},{},{}))

-- Deferred native UI changes/cross-context delivery, including repeat input.
local mode,requests,replies,messages,opens,prepared=nil,{},{},{},0,0
local usingBed,usingChair=false,false
function player:sendEvent(name,data)replies[#replies+1]={name,data}end
package.loaded['openmw.self']=player
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
    sendGlobalEvent=function(name,data)requests[#requests+1]={name,data}end}
package.loaded['openmw.ui']={showMessage=function(s)messages[#messages+1]=s end}
local I={UI={MODE={Rest='Rest'},getMode=function()return mode end,
    removeMode=function(m)assert(m=='Rest');mode=nil end,
    addMode=function(m,options)assert(m=='Rest');mode=m;opens=opens+1
        assert(options.target==nil or options.target.cell==player.cell)
    end},RequiemBed={prepareAdmission=function()prepared=prepared+1 end,finishAdmission=function()end,
        isUsingBed=function()return usingBed end},RequiemChair={isSeated=function()return usingChair end}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.world']={players={player},mwscript={getGlobalVariables=function()return globals end}}
local global=dofile('scripts/Requiem/property_rest_global.lua')
local owner=dofile('scripts/Requiem/property_rest_player.lua');I.RequiemPropertyRest=owner.interface
local function enter(target)
    mode='Rest';owner.eventHandlers.UiModeChanged({newMode=mode,arg=target})
end
local function deliver()
    local q=requests;requests={}
    for _,r in ipairs(q)do global.eventHandlers[r[1]](r[2])end
    local p=replies;replies={}
    for _,r in ipairs(p)do owner.eventHandlers[r[1]](r[2])end
end
enter();assert(mode==nil and #requests==1)
assert(not I.RequiemPropertyRest.check(nil) and #requests==1,'one shared pending decision')
owner.eventHandlers.UiModeChanged({oldMode='Rest'})
deliver();assert(mode==nil and opens==0 and #messages==1,'rejected wait stays closed')
enter();enter();assert(#requests==1 and mode==nil,'repeat Rest cannot bypass pending check')
deliver();assert(opens==0)
enter(free);deliver();assert(mode=='Rest' and opens==1 and prepared==1)
assert(I.RequiemPropertyRest.check(free),'exact original target')
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil
enter(rented);globals.rent_test=1;deliver();assert(mode=='Rest' and opens==2)
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil
globals.rent_test=0;enter(rented);deliver();assert(mode==nil and opens==2)
player.controls=false;usingBed=true;enter(free);deliver();assert(opens==3,'Rest while lying down')
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil;usingBed=false
enter(free);deliver();assert(opens==3,'unrelated disabled controls cannot reopen')
player.controls=true
enter(free);owner.eventHandlers.UiModeChanged({newMode='Inventory'});mode='Inventory'
deliver();assert(mode=='Inventory' and opens==3,'late approval cannot cover another menu')
mode=nil;enter(free);player.cell={id='other',isExterior=false};deliver()
assert(mode==nil and opens==3,'cell transition invalidates request')
player.cell=foreignCell;enter(free);owner.engineHandlers.onLoad();deliver()
assert(mode==nil and opens==3,'load discards pending admission')
enter(free);player.alive=false;deliver();assert(opens==3);player.alive=true
mode='Rest';assert(not I.RequiemPropertyRest.check(free))
owner.eventHandlers.UiModeChanged({newMode='Rest',arg=free})
deliver();assert(opens==4,'consumer callback order must not invalidate a pending request')
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil
enter(free)
local r=table.remove(requests,1);global.eventHandlers[r[1]](r[2])
free.valid=false;deliver();assert(opens==4,'deleted bed cannot be reopened by an earlier approval')
free.valid=true
player.cell={id='new mod interior',isExterior=false};mode='Rest'
owner.eventHandlers.UiModeChanged({newMode='Rest'})
assert(mode=='Rest' and #requests==0,'ordinary native rest needs no deferred reopen')
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil;player.cell=foreignCell
usingChair=true;player.controls=false
local count=opens
enter();deliver();assert(opens==count and not mode,'a chair cannot bypass foreign-property restrictions')
balance.propertyWatch.permittedCells[player.cell.id]=true
enter();deliver();assert(opens==count+1 and mode=='Rest','permitted seated waiting survives the native control lock')
owner.eventHandlers.UiModeChanged({oldMode='Rest'});mode=nil
enter();owner.interface.cancel();usingChair=false
deliver();assert(opens==count+1 and not mode,'standing cannot reopen a pending seated wait')
balance.propertyWatch.permittedCells[player.cell.id]=nil;player.controls=true
assert(owned.owner.recordId=='fargoth' and rented.owner.recordId=='innkeeper'
    and globals.rent_test==0,'no writes to native ownership or rental globals')
print('property rest: reviewed scope, live permissions, deferred admission and stale requests PASS')
