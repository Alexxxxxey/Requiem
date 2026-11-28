-- Run the real personal-menu input lease with GUI-delivered and consumed keys.
local common=require('scripts.Requiem.guard_common')
local keyboard,mouse,controller={},{},{}
local mode,owner,binding
local visible={}
local keys={F=9,E=8,R=21,Enter=40,W=26,A=4,S=22,D=7,
    UpArrow=82,DownArrow=81,LeftArrow=80,RightArrow=79,PageUp=75,PageDown=78}
local ctrl=false
package.loaded['openmw.input']={KEY=keys,isKeyPressed=function(code)return keyboard[code] or false end,
    isCtrlPressed=function()return ctrl end,isAltPressed=function()return false end,
    isShiftPressed=function()return false end,isSuperPressed=function()return false end,
    isMouseButtonPressed=function(id)return mouse[id] or false end,
    isControllerButtonPressed=function(id)return controller[id] or false end}
package.loaded['openmw.storage']={playerSection=function(name)
    assert(name=='OMWInputBindings')
    return {get=function(_,id)assert(id==common.markFavoriteBindingSettingKey);return binding end}
end}
package.loaded['openmw.self']={}
package.loaded['openmw.types']={Actor={isDead=function()return false end},
    Player={getControlSwitch=function()return true end,CONTROL_SWITCH={Controls='Controls'}}}
package.loaded['openmw.interfaces']={UI={WINDOW={Inventory='Inventory',Magic='Magic',Stats='Stats',Map='Map'},
    getMode=function()return mode end,getWindowsForMode=function()return {Inventory='Inventory',Magic='Magic'} end,
    isWindowVisible=function(window)return visible[window] end,addMode=function(id)mode=id end,
    removeMode=function(id)if id==mode then mode=nil end end}}
package.loaded['scripts.Requiem.item_picker_ui']={keyboardAllowed=function(id)return owner==id end,
    registerKeyboardMenu=function(id)owner=id end,unregisterKeyboardMenu=function(id)if owner==id then owner=nil end end}

local factory=require('scripts.Requiem.loadout_window_host')
for _,permission in ipairs({'Inventory','Magic'}) do
    local marks,other,uses,drops=0,0,0,0
    local moves={}
    local focused,shown
    local view={setActiveCheck=function(check)focused=check end,
        isOpen=function()return shown end,show=function()shown=true end,hide=function()shown=false end,
        onFrame=function()end,onKeyPress=function(e)
            if e.code==keys.E then
                if not e.withCtrl then uses=uses+1 end
            elseif e.code==keys.R then
                if not e.withCtrl then drops=drops+1 end
            elseif e.code==keys.W or e.code==keys.A or e.code==keys.S or e.code==keys.D then
                if not e.withCtrl then moves[#moves+1]=e.code end
            else other=other+1 end
        end,
        onFavoriteShortcut=function()assert(focused() and shown);marks=marks+1 end}
    local host=factory.new(permission,view)
    local function press(code)keyboard[code]=true;host.onKeyPress{code=code} end
    local function release(code)keyboard[code]=false;host.onKeyRelease{code=code} end
    local function frame()host.onFrame(.016) end
    binding={device='keyboard',button=keys.F}
    keyboard[keys.F]=true
    keyboard[keys.E]=true
    keyboard[keys.R]=true
    keyboard[keys.W]=true
    keyboard[keys.UpArrow]=true
    assert(host.open());press(keys.F);frame();frame();press(keys.F)
    press(keys.UpArrow);assert(other==0,'opening arrow repeated before release');release(keys.UpArrow)
    assert(marks==0 and uses==0 and drops==0 and #moves==0,'held opening key')
    release(keys.W)
    for i,name in ipairs({'W','A','S','D'}) do
        local code=keys[name]
        keyboard[code]=true
        if i%2==0 then press(code) end
        frame();press(code);frame()
        assert(#moves==i and moves[i]==code,'lost or duplicated physical '..name..' in '..permission)
        keyboard[code]=false;frame() -- release can be consumed too
    end
    ctrl=true;keyboard[keys.D]=true;frame();ctrl=false;frame()
    assert(#moves==4,'releasing a modifier moved the selection')
    release(keys.D);press(keys.D);release(keys.D);assert(#moves==5,'short navigation tap before a frame')
    release(keys.R);keyboard[keys.R]=true;frame();frame()
    if permission=='Inventory' then
        assert(drops==1);press(keys.R);assert(drops==1,'direct + poll dropped twice')
        release(keys.R);press(keys.R);frame();assert(drops==2,'poll + direct dropped twice')
    else assert(drops==0,'magic polled inventory drop key') end
    release(keys.R)
    release(keys.E);press(keys.E);frame();press(keys.E);frame()
    assert(uses==1,'repeat or poll duplicated the primary action')
    release(keys.E);keyboard[keys.E]=true;frame();press(keys.E);assert(uses==2,'GUI-consumed E')
    release(keys.E);ctrl=true;keyboard[keys.E]=true;frame();ctrl=false;frame();assert(uses==2,'modified E')
    release(keys.E);press(keys.E);release(keys.E);assert(uses==3,'quick E tap')
    release(keys.F);press(keys.F);frame();press(keys.F);frame();assert(marks==1,'repeated event/poll')
    release(keys.F);press(keys.F);release(keys.F);frame();assert(marks==2,'tap before the next frame')
    keyboard[keys.F]=true;frame();frame();keyboard[keys.F]=false;frame()
    assert(marks==3,'GUI-consumed key via polling')
    binding={device='keyboard',button=keys.Enter}
    press(keys.F);release(keys.F);assert(marks==3 and other==1,'old binding')
    press(keys.Enter);release(keys.Enter);assert(marks==4 and other==1,'bound Enter used item as well')
    binding={device='mouse',button=4}
    mouse[4]=true;frame();frame();mouse[4]=false;frame();assert(marks==5)
    binding={device='controller',button=0}
    controller[0]=true;frame();frame();controller[0]=false;frame();assert(marks==6)
    binding={button=41}
    press(keys.F);release(keys.F);frame();assert(marks==6,'cleared binding')
    binding={device='keyboard',button=keys.E}
    press(keys.E);frame();release(keys.E);frame();assert(marks==7 and uses==3,'favorite bound to E used an item')
    local expectedDrops=drops
    binding.button=keys.R
    press(keys.R);frame();release(keys.R);frame();assert(marks==8 and drops==expectedDrops,'favorite bound to R dropped an item')
    binding.button=keys.S
    keyboard[keys.S]=true;frame();press(keys.S);frame();release(keys.S)
    assert(marks==9 and #moves==5,'rebinding the favorite key to S also moved a row')
    binding={device='mouse',button=1}
    assert(view.isFavoriteClick())
    mouse[1]=true;frame();frame();mouse[1]=false;frame();assert(marks==9,'left-clicked tab or drag marked a row')
    binding={device='keyboard',button=keys.F};assert(not view.isFavoriteClick())
    for _,name in ipairs({'UpArrow','DownArrow','LeftArrow','RightArrow','PageUp','PageDown'}) do
        local before=other
        press(keys[name]);frame();press(keys[name]);press(keys[name]);release(keys[name])
        assert(other==before+3,'suppressed native key repeat: '..name)
    end
    owner='overlay';press(keys.E);release(keys.E);press(keys.R);release(keys.R);press(keys.F);release(keys.F);frame()
    assert(not shown and marks==9 and uses==3 and drops==expectedDrops,'foreign menu')
    mode=nil;assert(host.open());frame();visible.Map=true
    press(keys.F);release(keys.F);frame();assert(not shown and marks==9,'native map')
    visible.Map=nil;mode=nil;assert(host.open());frame();host.close()
    press(keys.F);release(keys.F);frame();assert(marks==9 and not shown,'closed menu')
end
print('PASS: Inventory/Magic mark and WASD keys, fresh press and short tap, GUI polling, remap/clear, hidden and foreign focus, mouse/controller')
