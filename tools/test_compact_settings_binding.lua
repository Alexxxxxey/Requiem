-- Actual compact renderer through installed OpenMW's public Settings row.
-- Engine input/storage are modeled; no user settings or game files are changed.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function readonlyArgument(value)
    -- Match the read-only storage proxy accepted by native Settings renderers.
    local proxy=newproxy(true)
    getmetatable(proxy).__index=value
    getmetatable(proxy).__newindex=function()error('Read-only renderer argument')end
    return proxy
end
local source=read('/Applications/OpenMW.app/Contents/Resources/resources/vfs/scripts/omw/settings/menu.lua')
local rowSource=assert(source:match('(local function renderSetting%b().-)\nlocal groupLayoutName'))
local function walk(node,predicate)
    if predicate(node)then return node end
    for _,child in ipairs(node.content or{})do local found=walk(child,predicate);if found then return found end end
end
local function translations(language)
    local labels={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        labels[key]=value:gsub('\\n','\n')
    end
    return function(key,params)
        return ((labels[key]or key):gsub('{([%w_]+)}',function(name)return tostring(assert(params and params[name]))end))
    end
end
for _,language in ipairs({'ru','en'})do
    local L=translations(language)
    local saved,renderers,rows,values={},{},{},{}
    local actions={favorite={name=string.rep('Long action title ',90),description=string.rep('Long action description ',180)},
        secondary={name='Other action'}}
    local input={KEY={Escape=1,F=9},actions=actions,triggers={sample={}},CONTROLLER_BUTTON={}}
    for index,name in ipairs({'A','B','X','Y','Back','Guide','Start','LeftStick','RightStick',
        'LeftShoulder','RightShoulder','DPadUp','DPadDown','DPadLeft','DPadRight'})do input.CONTROLLER_BUTTON[name]=index-1 end
    input.getKeyName=function(code)return code==9 and'F'or'Key '..tostring(code)end
    local function vector(x,y)return {x=x,y=y}end
    local ui={TYPE={Text='Text',TextEdit='TextEdit',Flex='Flex',Container='Container'},ALIGNMENT={Center='Center'},
        content=function(children)return setmetatable(children,{__index={add=table.insert}})end}
    local templates={textNormal={type='Text'},textHeader={type='Text'},textParagraph={type='TextEdit'},
        box={type='Container'},padding={type='Container'},interval={}}
    local I={MWUI={templates=templates}}
    local storage={playerSection=function(section)
        assert(section=='OMWInputBindings')
        return {get=function(_,id)return saved[id]end,set=function(_,id,value)saved[id]=value end}
    end}
    package.loaded['openmw.core']={l10n=function()return L end}
    package.loaded['openmw.storage']=storage;package.loaded['openmw.input']=input
    package.loaded['openmw.interfaces']=I;package.loaded['openmw.ui']=ui
    package.loaded['openmw.util']={vector2=vector};package.loaded['openmw.async']={callback=function(_,fn)return fn end}
    local compact=dofile('scripts/Requiem/settings_binding.lua')
    local foreign=function()return 'foreign renderer'end
    renderers.inputBinding=foreign
    I.Settings={registerRenderer=function(key,fn)assert(not renderers[key]);renderers[key]=fn end}
    local handlers=compact.register(I.Settings)
    assert(renderers.inputBinding==foreign,'The global stock renderer must not be replaced')
    local group={key='Settings_Test',l10n='Requiem'}
    local definitions={favorite={key='favorite',renderer=compact.rendererKey,name='SettingsMarkFavoriteName',
        description='SettingsMarkFavoriteDescription',argument={type='action',key='favorite'}},
        secondary={key='secondary',renderer=compact.rendererKey,name='SettingsPerkMenuKeyName',
            description='SettingsPerkMenuKeyDescription',argument={type='action',key='secondary'}}}
    local nativeRender,render
    local sets=0
    local env={ui=ui,util={vector2=vector},I=I,core=package.loaded['openmw.core'],renderers=renderers,
        common={getArgumentSection=function(global,key)
            assert(not global and key==group.key)
            return {get=function(_,id)return readonlyArgument(definitions[id].argument)end}
        end},interval={template=templates.interval},growingIntreval={external={grow=1}},
        setSettingValue=function(global,key,id,value)
            assert(not global and key==group.key and value==id)
            values[id]=value;sets=sets+1;render(id)
        end}
    setmetatable(env,{__index=_G})
    local chunk=assert(loadstring(rowSource..'\nreturn renderSetting'));setfenv(chunk,env);nativeRender=chunk()
    render=function(id)rows[id]=nativeRender(group,definitions[id],values[id]or id,false);return rows[id]end
    local function control(id)return assert(walk(rows[id],function(n)return n.name=='requiemBinding.'..id end))end
    local function caption(id)return assert(walk(control(id),function(n)return n.props and n.props.text~=nil end))end
    local function click(id,button)control(id).events.mouseClick({button=button or 1})end
    saved.favorite={device='keyboard',button=9,type='action',key='favorite'}
    render('favorite');render('secondary')
    assert(caption('favorite').props.text=='F'and caption('secondary').props.text==L('SettingsBindingUnassigned'))
    local box=control('favorite');local text=caption('favorite')
    assert(text.props.size.x==120 and text.props.autoSize and text.props.multiline and text.props.wordWrap
        and text.props.readOnly,'Every physical key/device label has fixed wrapping width')
    local count=0
    walk(box,function(node)
        if node.props and node.props.text then count=count+1
            assert(not node.props.text:find('Long action',1,true))
        end
        return false
    end)
    assert(count==1,'Only the key belongs on the right; title and description remain on the left')
    local left=rows.favorite.content[1]
    assert(left.content[1].props.text==L(definitions.favorite.name)
        and left.content[3].props.text==L(definitions.favorite.description)and left.content[3].props.size.x==300)
    assert(not walk(rows.favorite,function(node)return node.props and node.props.text==actions.favorite.description end),
        'The original unwrapped description must not widen the native Settings row')
    local before=saved.favorite
    local stale=box.events.mouseClick
    caption('favorite').events.mouseClick({button=1})
    assert(saved.favorite==before and caption('favorite').props.text==L('SettingsBindingWaiting'),
        'Beginning capture keeps the old assignment until a new press commits')
    handlers.onKeyPress({code=25})
    assert(saved.favorite.device=='keyboard'and saved.favorite.button==25 and saved.favorite.key=='favorite'
        and caption('favorite').props.text=='Key 25')
    local snapshot=sets;stale({button=1});handlers.onKeyPress({code=99});assert(sets==snapshot)
    click('favorite');handlers.onKeyPress({code=1})
    assert(saved.favorite.device==nil and saved.favorite.type=='action'and saved.favorite.key=='favorite'
        and caption('favorite').props.text==L('SettingsBindingUnassigned'))
    click('favorite');handlers.onMouseButtonPress(2)
    assert(saved.favorite.device=='mouse'and saved.favorite.button==2 and caption('favorite').props.text==L('SettingsBindingMouseMiddle'))
    click('favorite');handlers.onControllerButtonPress(input.CONTROLLER_BUTTON.DPadUp)
    assert(saved.favorite.device=='controller'and caption('favorite').props.text==L('SettingsBindingController',
        {button=L('SettingsBindingControllerDPadUp')}))
    before=saved.favorite
    click('favorite');handlers.onStateChanged();handlers.onKeyPress({code=30})
    assert(saved.favorite==before,'A game-state change cancels capture without altering the binding')
    handlers.onStateChanged();click('favorite');handlers.onKeyPress({code=9})
    assert(saved.favorite.device=='keyboard'and saved.favorite.button==9,'Cached Settings buttons remain usable after state changes')
    snapshot=sets;click('favorite',3);handlers.onKeyPress({code=22});assert(snapshot==sets)
    click('secondary');handlers.onKeyPress({code=35})
    assert(saved.secondary.key=='secondary'and saved.favorite.button==9,'Each setting retains its own exact action and storage ID')
end
print('PASS compact settings RU/EN: actual public Settings row, read-only storage arguments, no duplicate/unwrapped action metadata, bounded key labels, keyboard/mouse/controller rebind, Escape clear, exact persistence, stale callbacks, state-change cancellation and cached buttons; foreign renderer unchanged')
