-- Actual optional notification owner, real locales and current-save lifecycle.
local cfg=require('scripts.Requiem.balance_config').uiPresentation.locationDiscovery
local function fixture(language)
    local f=assert(io.open('extras/requiem_engine_ui/l10n/RequiemEngineUI/'..language..'.yaml'))
    local locale=f:read('*a');f:close()
    assert(not locale:find('LocationDiscovered:',1,true),'obsolete discovery heading retained')
    local state={time=0,ready=false,hud=true,size={x=960,y=540},sounds=0,views={}}
    local self={}
    local function vector(x,y)return {x=x,y=y}end
    local function forbid()error('notification took gameplay/input ownership')end
    local ui={TYPE={Text='text',Image='image',Widget='widget'},ALIGNMENT={Center=1},
        content=function(v)return v end,texture=function(v)return v end,screenSize=function()return state.size end,
        layers={indexOf=function(name)assert(name=='Notification');return 1 end},
        create=function(layout)
            local e={layout=layout};function e:update()assert(not self.destroyed)end
            function e:destroy()self.destroyed=true end
            state.views[#state.views+1]=e;return e
        end}
    setmetatable(ui.layers,{__index=function()return {size=state.size}end})
    package.loaded['openmw.ui']=ui;package.loaded['openmw.self']=self
    package.loaded['openmw.core']={getRealTime=function()return state.time end,
        isWorldPaused=function()return state.paused end,l10n=forbid,sendGlobalEvent=forbid}
    package.loaded['openmw.interfaces']={UI={getMode=function()return state.mode end,
        isHudVisible=function()return state.hud end,addMode=forbid,removeMode=forbid},MWUI={templates={textNormal={}}}}
    package.loaded['openmw.util']={vector2=vector,color={rgb=function()return {}end}}
    local function noSound()state.sounds=state.sounds+1;error('discovery played audio')end
    package.loaded['openmw.ambient']={playSound=noSound,playSoundFile=noSound,streamMusic=noSound}
    package.loaded['scripts.Requiem.chargen_progress']={isGameplayReady=function()return state.ready end}
    local module=dofile('extras/requiem_engine_ui/scripts/RequiemEngineUI/location_discovery.lua')
    local function cell(id,name,exterior,display)
        self.cell={id=id,name=name,isExterior=exterior,displayName=display or name,worldSpaceId='world'}
        module.update()
    end
    local function step(seconds)state.time=state.time+seconds;module.update()end
    cell('intro','Intro',false);assert(#state.views==0)
    state.ready=true;module.update();assert(#state.views==0,'intro/interior announced')
    local townName=language=='ru' and 'Сейда Нин' or 'Seyda Neen'
    cell('0,0','Seyda Neen',true,townName)
    local view=assert(state.views[#state.views])
    assert(view.layout.layer=='Notification' and #view.layout.content==2,'heading or extra text remains')
    assert(view.layout.content[1].name=='locationName' and view.layout.content[1].props.text==townName)
    assert(view.layout.content[1].props.position.y==0 and view.layout.props.relativePosition.y<.5)
    step(cfg.fadeInSeconds);assert(view.layout.props.alpha==1)
    cell('0,1','Seyda Neen',true,townName)
    assert(state.views[#state.views]==view and not view.destroyed,'town cells duplicated discovery')
    state.mode='Inventory';step(1);assert(view.destroyed)
    step(20);state.mode=nil;module.update();view=state.views[#state.views];assert(not view.destroyed)
    state.paused=true;step(10);assert(view.destroyed);state.paused=false;module.update()
    state.hud=false;step(10);assert(state.views[#state.views].destroyed);state.hud=true;module.update()
    state.size={x=320,y=240};module.update();view=state.views[#state.views]
    assert(view.layout.props.size.x<=320 and view.layout.content[1].props.textSize==cfg.compactTitleSize)
    step(cfg.durationSeconds);assert(view.destroyed)
    local before=#state.views
    cell('1,1','',true);assert(#state.views==before,'unnamed grid discovered')
    cell('cave','Cave',false);assert(#state.views==before,'interior discovered')
    assert(not module.save()['interior:cave'],'interior was recorded')
    cell('0,0','Seyda Neen',true);assert(#state.views==before,'visited return announced')
    state.mode='Console';cell('ruin','Ruin',true)
    cell('room','Ruin room',false);state.mode=nil;module.update()
    assert(#state.views==before,'exterior pending banner leaked into an interior')
    state.mode='Console';cell('other','Other ruin',true);state.mode=nil;module.update()
    assert(#state.views==before+1 and state.views[#state.views].layout.content[1].props.text=='Other ruin')
    local saved=module.save();local copy=module.save();copy['exterior:world:seyda neen']=nil
    assert(module.save()['exterior:world:seyda neen'],'save result aliases live set')
    module.load(saved);module.update();assert(state.views[#state.views].destroyed,'load replayed discovery')
    before=#state.views;cell('0,0','Seyda Neen',true);assert(#state.views==before)
    cell('new','New place',true);assert(#state.views==before+1)
    module.release();assert(state.views[#state.views].destroyed)
    before=#state.views;module.update();assert(#state.views==before,'inactive reset replayed discovery')
    module.load(nil);module.update();assert(#state.views==before+1,'fresh state retained another character visits')
    assert(state.sounds==0,'location notification attempted audio')
end
fixture('ru');fixture('en')
print('PASS location discovery RU/EN: first visit, exterior-only grouping, no heading/audio, interior cancellation, menu/pause/HUD/fade/resize, pending replacement and current-save isolation')
