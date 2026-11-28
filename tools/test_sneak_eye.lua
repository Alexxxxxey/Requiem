-- Real Threat aggregate and existing eye renderer: hearing/search is a display
-- cue, never a new detection score, hostility, combat or elemental target.
local rawPrint=print
local logMessages={}
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local now=0
local player={recordId='player',controls={sneak=true}}
local I={}
local elements,crosshairs,textures={},{},{}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return true end,print=function(message) logMessages[#logMessages+1]=message end}
package.loaded['openmw.core']={getSimulationTime=function() return now end,l10n=function() return function(key) return key end end}
package.loaded['openmw.self']=player
package.loaded['openmw.interfaces']=I
package.loaded['openmw.util']={vector2=function(x,y) return {x=x,y=y} end,
    color={rgb=function(r,g,b) return {r=r,g=g,b=b} end,hex=function(h) return h end}}
package.loaded['openmw.ui']={TYPE={Image='Image',Text='Text'},texture=function(t)
        textures[t.path]=(textures[t.path] or 0)+1;return t.path
    end,
    create=function(layout)
        local e={layout=layout,updates=0}
        function e:update() self.updates=self.updates+1 end
        function e:destroy() self.destroyed=true end
        elements[#elements+1]=e;return e
    end,showMessage=function() end}
package.loaded['openmw.camera']={showCrosshair=function(v) crosshairs[#crosshairs+1]=v end}
package.loaded['openmw.nearby']={}
package.loaded['openmw.types']={}
local threat=dofile('scripts/Requiem/threat_state.lua');I.RequiemThreat=threat.interface
local hud=dofile('scripts/Requiem/sneak_eye_hud.lua')
local tint=cfg.sneakEyeOwnedTintEnabled;cfg.sneakEyeOwnedTintEnabled=false
local hostility=dofile('scripts/Requiem/elemental_hostility.lua')
local function reset()
    threat.engineHandlers.onLoad();hud.engineHandlers.onLoad()
end
local function pulse(fields)
    local p={sourceId='civilian',sourceRecordId='guard',sourceName='Guard',state='UNAWARE',stateLevel=0,
        awarenessScore=0,score=0,awarenessVisualContact=false,awarenessDetected=false,
        engineCombat=false,ttl=cfg.pulseTtlSeconds}
    for k,v in pairs(fields or {}) do p[k]=v end
    threat.eventHandlers.Requiem_ThreatPulse(p);threat.engineHandlers.onUpdate(.1)
    return p
end
local function element(name)
    for index=#elements,1,-1 do
        local e=elements[index]
        if not e.destroyed and e.layout.name==name then return e end
    end
end
local function render(kind)
    hud.engineHandlers.onFrame()
    local e=assert(element('RequiemSneakEye'))
    assert(e.layout.props.visible and e.layout.props.resource=='textures/Requiem/stealth_eye/'..kind..'.png',kind)
    assert(crosshairs[#crosshairs]==false,'existing Sneak eye replaces native crosshair')
    return e
end
local function neutral()
    local s=threat.interface.getState()
    assert(s.state=='UNAWARE' and s.score==0 and not s.isDetected and not s.isThreatened and not s.isInCombat)
    assert(not threat.interface.isEngineCombat() and not threat.interface.isDetectedBy('civilian'))
    assert(not hostility.isHostile({id='civilian'}),'UI-only cue cannot become an elemental attack target')
    local observer=threat.interface.getObserverState('civilian')
    if observer then assert(observer.awarenessScore==0 and not observer.detected and not observer.visualContact) end
end
reset();pulse();assert(threat.interface.getAwareness().openness==0);render('closed');neutral()
local heard=pulse({noiseRate=cfg.noiseMinimumEffectiveRate,invisibilityActive=true})
local a=threat.interface.getAwareness()
assert(a.reason=='heard' and a.openness==cfg.sneakEyeAttentionOpenness and not a.visualContact and a.score==0)
local half=render('searching');assert(half.layout.props.size.y>cfg.sneakEyeMinSearchingHeight
    and half.layout.props.size.y<cfg.sneakEyeHeight);neutral()
-- A quiet update removes fresh sound immediately; active watch search/turn is
-- retained only when its read-only metadata says the NPC is still reacting.
pulse({noiseRate=0});render('closed');neutral()
pulse({propertyAttention='searching',invisibilityActive=true,noiseRate=0})
a=threat.interface.getAwareness();assert(a.reason=='property-searching' and a.openness==cfg.sneakEyeAttentionOpenness)
render('searching');neutral()
pulse({propertyAttention='heard',noiseRate=0});render('searching');neutral()
pulse({propertyAttention='unknown',noiseRate=0});render('closed');neutral()
pulse({noiseRate=cfg.noiseMinimumEffectiveRate/2});render('closed');neutral()
local threshold=cfg.noiseMinimumEffectiveRate;cfg.noiseMinimumEffectiveRate=0
pulse({noiseRate=0});render('closed');cfg.noiseMinimumEffectiveRate=threshold
-- Existing visual confidence must not be reduced by a weaker display cue.
pulse({awarenessScore=70,awarenessVisualContact=true,noiseRate=threshold})
assert(threat.interface.getAwareness().openness>cfg.sneakEyeAttentionOpenness);render('searching')
pulse({awarenessScore=100,awarenessVisualContact=true,awarenessDetected=true,noiseRate=threshold,propertyAttention='searching'})
assert(threat.interface.getAwareness().openness==1);render('open')
assert(not threat.interface.isInCombat() and threat.interface.isDetectedBy('civilian'))
pulse({awarenessScore=100,awarenessVisualContact=false,invisibilityActive=true,noiseRate=threshold})
assert(threat.interface.getAwareness().openness<cfg.sneakEyeOpenThreshold,'hearing and residual confidence without vision never fully open the eye')
render('searching')
-- Current TTL, zero-TTL clear and load keep no stale half-eye search.
reset();pulse({propertyAttention='searching'});now=now+cfg.pulseTtlSeconds
threat.engineHandlers.onUpdate(.1);render('closed');neutral()
pulse({propertyAttention='searching'});pulse({propertyAttention='searching',noiseRate=threshold,ttl=0})
render('closed');neutral()
pulse({propertyAttention='searching'});threat.engineHandlers.onLoad();threat.engineHandlers.onUpdate(.1)
render('closed');neutral()
-- Strongest observer wins the eye; sound alone never changes combat flags.
reset();pulse({noiseRate=threshold})
pulse({sourceId='other',awarenessVisualContact=true,awarenessScore=100,awarenessDetected=true})
assert(threat.interface.getAwareness().sourceId=='other');render('open')
pulse({sourceId='other',ttl=0});render('searching');neutral()
-- Existing hostile search decay and combat/non-combat arbitration remain.
pulse({sourceId='enemy',state='SEARCHING',stateLevel=2,score=100,searchElapsed=0})
assert(threat.interface.isInCombat() and hostility.isHostile({id='enemy'}));render('searching')
pulse({sourceId='enemy',state='SEARCHING',stateLevel=2,score=100,searchElapsed=cfg.searchGiveUpSeconds})
assert(threat.interface.getAwareness().sourceId=='civilian','live audible cue can outweigh fading hostile search')
pulse({sourceId='enemy',state='COMBAT',stateLevel=4,score=100})
assert(threat.interface.isInCombat());render('searching')
pulse({sourceId='enemy',state='COMBAT',stateLevel=4,score=100,awarenessVisualContact=true,awarenessDetected=true})
render('open');assert(threat.interface.isDetected())
-- Presentation remains configurable inside the existing half-eye band.
reset();local openness=cfg.sneakEyeAttentionOpenness;cfg.sneakEyeAttentionOpenness=.6
pulse({noiseRate=threshold});assert(threat.interface.getAwareness().openness==.6);render('searching')
cfg.sneakEyeAttentionOpenness=1
pulse({noiseRate=threshold});assert(threat.interface.getAwareness().openness<cfg.sneakEyeOpenThreshold);render('searching')
cfg.sneakEyeAttentionOpenness=openness
-- Optional presentation keeps the existing detector and native ownership cue.
local styled=true
local eyeStyle={closed='textures/Requiem/hud/eye_closed.png',searching='textures/Requiem/hud/eye_searching.png',
    open='textures/Requiem/hud/eye_open.png',width=54,height=27,minSearchingHeight=11,alpha=.94,color='d8ccb2',
    dot='textures/target.dds',dotSize=27}
I.RequiemHUD={getCenterStyle=function()return styled and {eye=eyeStyle} or nil end}
reset();pulse();hud.engineHandlers.onFrame()
local styledEye=assert(element('RequiemSneakEye'))
local dot=assert(element('RequiemSneakDot'))
local function fixedDot()
    local p=dot.layout.props
    assert(p.visible and p.resource==eyeStyle.dot and p.size.x==27 and p.size.y==27 and p.alpha==1,
        'the native reticle texture is a fixed 27px overlay independent of the eyelid')
    assert(p.relativePosition.x==.5 and p.relativePosition.y==.5 and p.anchor.x==.5 and p.anchor.y==.5)
end
fixedDot()
assert(styledEye.layout.props.resource==eyeStyle.closed and styledEye.layout.props.size.x==54
    and styledEye.layout.props.size.y==27 and styledEye.layout.props.color==eyeStyle.color)
pulse({noiseRate=threshold});hud.engineHandlers.onFrame()
assert(styledEye.layout.props.resource==eyeStyle.searching and styledEye.layout.props.size.y>11
    and styledEye.layout.props.size.y<27,'optional eye follows the same partial-openness band')
fixedDot()
pulse({awarenessScore=100,awarenessVisualContact=true,awarenessDetected=true});hud.engineHandlers.onFrame()
assert(styledEye.layout.props.resource==eyeStyle.open and styledEye.layout.props.size.y==27)
fixedDot()
local updates=styledEye.updates
local dotUpdates=dot.updates
hud.engineHandlers.onFrame()
assert(styledEye.updates==updates and dot.updates==dotUpdates,'stable presentation does not redraw')
assert(textures[eyeStyle.closed]==1 and textures[eyeStyle.searching]==1 and textures[eyeStyle.open]==1,
    'optional texture resources are cached')
assert(textures[eyeStyle.dot]==1,'the reticle texture is shared and cached across eye states')
styled=false;render('open')
assert(styledEye.layout.props.size.x==cfg.sneakEyeWidth and type(styledEye.layout.props.color)=='table',
    'disabling the optional HUD immediately restores the core eye')
assert(not dot.layout.props.visible,'the separate dot is hidden with the optional presentation')
styled=true;hud.engineHandlers.onFrame();assert(styledEye.layout.props.size.x==54)
fixedDot()
eyeStyle.width=60;eyeStyle.color='ffffff';hud.engineHandlers.onFrame()
assert(styledEye.layout.props.size.x==60 and styledEye.layout.props.color=='ffffff',
    'presentation-only size and color changes redraw the current eye')
fixedDot()
I.RequiemHUD.getCenterStyle=function()error('Unavailable optional presentation')end
render('open')
assert(not dot.layout.props.visible)
I.RequiemHUD.getCenterStyle=function()return {eye=eyeStyle}end
local mode,showHud=nil,true
I.UI={getMode=function()return mode end,isHudVisible=function()return showHud end}
mode='Inventory';hud.engineHandlers.onFrame()
assert(not styledEye.layout.props.visible and crosshairs[#crosshairs]==true)
assert(not dot.layout.props.visible)
mode=nil;showHud=false;hud.engineHandlers.onFrame();assert(not styledEye.layout.props.visible)
assert(not dot.layout.props.visible)
showHud=true;hud.engineHandlers.onFrame();assert(styledEye.layout.props.visible)
fixedDot()
local point=setmetatable({},{__add=function(a)return a end,__mul=function(a)return a end,
    __index={normalize=function(a)return a end}})
local camera=package.loaded['openmw.camera']
camera.getPosition=function()return point end;camera.viewportToWorldVector=function()return point end
camera.MODE={FirstPerson=1};camera.getMode=function()return 1 end
package.loaded['openmw.core'].getGMST=function()return 192 end
package.loaded['openmw.types'].Item={objectIsInstance=function()return true end}
package.loaded['openmw.nearby'].castRenderingRay=function()return {hitObject={
    owner={recordId='merchant'},recordId='owned-chest',isValid=function()return true end}}end
cfg.sneakEyeOwnedTintEnabled=true;hud.engineHandlers.onFrame()
assert(styledEye.layout.props.color==cfg.sneakEyeOwnedColor,'owned targets retain the core crime-red cue')
assert(dot.layout.props.color==cfg.sneakEyeOwnedColor,'the dot retains the same crime-red cue')
cfg.sneakEyeOwnedTintEnabled=false
hud.engineHandlers.onFrame();fixedDot()
assert(dot.layout.props.color.r==1 and dot.layout.props.color.g==1 and dot.layout.props.color.b==1,
    'the baked-ivory dot uses white modulation, independent of the eyelid tint')
hud.engineHandlers.onLoad();assert(styledEye.destroyed and dot.destroyed)
hud.engineHandlers.onFrame();assert(element('RequiemSneakEye').layout.props.resource==eyeStyle.open)
dot=assert(element('RequiemSneakDot'));fixedDot()
I.RequiemHUD=nil;I.UI=nil;render('open')
assert(not dot.layout.props.visible)
player.controls.sneak=false;hud.engineHandlers.onFrame()
assert(element('RequiemSneakEye').layout.props.visible==false and crosshairs[#crosshairs]==true)
cfg.sneakEyeOwnedTintEnabled=tint
local logs=table.concat(logMessages,'\n')
for _,reason in ipairs({'heard','property-searching','visible','hidden'}) do
    assert(logs:find('[Requiem:SneakEye] AWARENESS | reason='..reason,1,true),reason..' must be diagnosable in the log')
end
print=rawPrint
print('Sneak Eye: awareness and core invariants, optional presentation toggle/cache/resize/tint, crime cue, menu/HUD suppression and load pass')
