-- Execute the real HUD owner and shared meter skin. Progression/input mutation
-- APIs are deliberately forbidden; native widgets and time are modeled.
local balance = require('scripts.Requiem.balance_config')
local function locale(language)
    local file=assert(io.open('l10n/Requiem/'..language..'.yaml'))
    local source=file:read('*a');file:close()
    local labels={}
    for key,value in source:gmatch('\n(SkillHud[%w_]+): "([^\n]*)"')do labels[key]=value end
    local context=newproxy(true)
    getmetatable(context).__call=function(_,key)return assert(labels[key],key)end
    return context
end
local function fixture(language)
    local state={ready=false,finished=false,time=0,bases={destruction=5,block=5},
        level={characterLevel=7,levelXp=25,levelXpRequired=100},reads=0,levelReads=0,
        layer={x=800,y=600},screen={x=1600,y=1200},created={},destroys=0}
    local function forbid()error('HUD attempted gameplay, input or progression ownership')end
    local function v2(x,y)return{x=x,y=y}end
    local function rgb(r,g,b)return{r=r,g=g,b=b}end
    local I={UI={getMode=forbid,setMode=forbid,addMode=forbid,removeMode=forbid},
        RequiemLeveling={isGameplayReady=function()return state.ready or state.finished end,
            getSkillBase=function(id)state.reads=state.reads+1;return state.bases[id]end,
            getSkillProgress=forbid,getState=function()state.levelReads=state.levelReads+1;return state.level end,
            addExperience=forbid},
        MWUI={templates={textNormal={},textHeader={},box={},boxSolidThick={},padding={}}}}
    local ui={TYPE={Text='text',Image='image',Container='container',Widget='widget'},
        ALIGNMENT={Start='start',Center='center',End='end'},texture=function(value)return value end,
        content=function(value)return value end,screenSize=function()return state.screen end,
        layers=setmetatable({indexOf=function(name)
            assert(name=='Notification','Use the existing native non-picking notification layer')
            if not state.layerMissing then return 1 end
        end},{__index=function(_,index)assert(index==1);return{size=state.layer}end}),
        create=function(layout)
            local element={layout=layout,updates=0}
            function element:update()assert(not self.destroyed);self.updates=self.updates+1 end
            function element:destroy()
                assert(not self.destroyed,'Destroy every HUD widget at most once')
                self.destroyed=true;state.destroys=state.destroys+1
            end
            state.created[#state.created+1]=element;state.element=element;return element
        end}
    local names=language=='ru' and {destruction='Разрушение',block='Блокирование'}
        or {destruction='Destruction',block='Block'}
    local modules={['openmw.interfaces']=I,['openmw.self']={},['openmw.types']={},
        ['openmw.core']={l10n=function(domain)assert(domain=='Requiem');return locale(language)end,
            getRealTime=function()return state.time end,pause=forbid,sendGlobalEvent=forbid},
        ['openmw.util']={vector2=v2,color={rgb=rgb,hex=function(value)
            return rgb(tonumber(value:sub(1,2),16)/255,tonumber(value:sub(3,4),16)/255,tonumber(value:sub(5,6),16)/255)
        end}},['openmw.ui']=ui,
        ['openmw.storage']={playerSection=function()return{get=function()return nil end}end},
        ['scripts.Requiem.guard_common']={uiSettingsGroupKey='test'},
        ['scripts.Requiem.balance_config']=balance,
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
        ['scripts.Requiem.skill_model']={activeIds=function()return{'destruction','block'}end,
            displayName=function(id)return names[id]end}}
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    local function load(path)local chunk=assert(loadfile(path));setfenv(chunk,env);return chunk()end
    modules['scripts.Requiem.chargen_progress']=load('scripts/Requiem/chargen_progress.lua')
    modules['scripts.Requiem.resource_meter']=load('scripts/Requiem/resource_meter.lua')
    local handlers=load('scripts/Requiem/skill_progress_hud.lua').engineHandlers
    state.handlers,state.interfaces,state.names=handlers,I,names
    function state.scan(dt)handlers.onUpdate(dt or .21)end
    function state.frame(time)if time then state.time=time end;handlers.onFrame(.01)end
    function state.increase(id)state.bases[id]=(state.bases[id]or 0)+1;state.scan()end
    return state
end
local function named(layout,name)
    if layout.name==name then return layout end
    for _,child in ipairs(layout.content or{})do local found=named(child,name);if found then return found end end
end
local function node(state,name)return assert(named(state.element.layout,name),name)end
local function checkLayout(state)
    local root=state.element.layout
    local screen=state.layerMissing and state.screen or state.layer
    local size=root.props.size
    local left=root.props.position.x-size.x/2
    local top=root.props.position.y-size.y/2
    assert(root.layer=='Notification' and left>=16 and top>=16
        and left+size.x<=screen.x-16 and top+size.y<=screen.y-16,
        'Center the whole popup inside the logical notification layer')
    assert(root.props.position.x==screen.x/2 and size.y==82 and top+size.y<screen.y*.35,
        'Keep the compact notification in the upper screen region')
    assert(root.type=='widget' and root.template==nil and #root.content==2,
        'Only the skill name/value and XP meter remain, without a panel backdrop')
    local function inspect(layout,parentSize)
        assert(not layout.events and layout.props.propagateEvents==true,
            'Display-only widgets must not own keyboard, mouse or focus handlers')
        local p=layout.props
        if parentSize then
            local position=p.position or{x=0,y=0}
            assert(position.x>=0 and position.y>=0 and position.x+p.size.x<=parentSize.x
                and position.y+p.size.y<=parentSize.y,'Every text/bar row must fit inside its panel')
        end
        if layout.type=='text' then
            assert(layout.template==state.interfaces.MWUI.templates.textNormal and p.textSize>=16
                and p.textShadow and p.multiline and p.wordWrap and not p.text:find('___',1,true),
                'Use native readable text without decorative underscore rules')
        end
        assert(layout.template~=state.interfaces.MWUI.templates.box
            and layout.template~=state.interfaces.MWUI.templates.boxSolidThick,
            'Neither popup nor XP track may bring back the old native frame')
        for _,child in ipairs(layout.content or{})do inspect(child,p.size)end
    end
    inspect(root)
    local title=node(state,'skillHudSkill').props
    assert(title.textSize==22 and title.textColor.r==.87 and title.textColor.g==.74 and title.textColor.b==.49)
    local bar=node(state,'skillHudCharacterXpBar').props
    assert(bar.size.y==18 and bar.autoSize==false)
    assert(bar.position.x+bar.size.x/2==size.x/2,'Keep the narrower XP meter centered below the skill name')
    local frame=node(state,'skillHudCharacterXpFrame').props
    assert(frame.position.x==2 and frame.position.y==2 and frame.size.x==bar.size.x-4
        and frame.size.y==14 and frame.color.r==0x84/255 and frame.color.g==0x74/255 and frame.color.b==0x57/255,
        'Character XP uses the same bronze inset frame as resource meters')
    assert(not named(root,'skillHudCharacterXp'),'Exact XP figures must not appear in the toast')
    assert(not named(root,'skillHudCharacterLevel') and not named(root,'skillHudIncreased'),
        'No character-level or skill-increased boilerplate remains')
    local fill=named(root,'skillHudCharacterXpFill')
    if fill then
        assert(fill.props.size.y==8 and fill.props.position.x==5 and fill.props.position.y==5)
        local light=node(state,'skillHudCharacterXpHighlight').props
        assert(light.size.y==2 and light.size.x==fill.props.size.x and light.alpha==.88)
    end
end

for _,language in ipairs({'ru','en'})do
    local s=fixture(language)
    s.scan();s.bases.destruction=10;s.scan();assert(#s.created==0)
    -- Final starting bases may be committed between HUD scans. Both the draft
    -- and first ready snapshot remain silent, including the tutorial room.
    s.bases.destruction=25;s.bases.block=15;s.ready=true;s.scan();assert(#s.created==0)
    s.increase('destruction');assert(#s.created==1 and not s.finished)
    checkLayout(s)
    assert(node(s,'skillHudSkill').props.text==s.names.destruction..' — 26')
    assert(#s.element.layout.content==2 and node(s,'skillHudSkill').props.textAlignH=='center')
    assert(node(s,'skillHudCharacterXpBar').props.size.x==140
        and node(s,'skillHudCharacterXpFill').props.size.x==33,
        'The resource-width meter uses its inset 130px fill for Character LevelXP (25/100)')
    s.finished=true;s.scan();assert(#s.created==1,'Native chargen completion replayed starting stats')
    s.increase('block');assert(#s.created==2 and s.destroys==1)
    local reads=s.reads
    s.scan(.10);s.frame(0);assert(s.reads==reads and #s.created==2)
    s.scan(.09);assert(s.reads==reads,'Keep the existing 5Hz skill scan')
    s.scan(.02);assert(s.reads==reads+2 and #s.created==2)
    s.level.levelXp=80;s.scan();assert(#s.created==2,'Partial XP must never announce a skill increase')
    s.bases.destruction=s.bases.destruction+1;s.bases.block=s.bases.block+3;s.scan()
    assert(#s.created==3 and node(s,'skillHudSkill').props.text==s.names.block..' — 19')
    s.scan();assert(#s.created==3,'Losing gains in the same scan must not become a new queue')
    s.bases.destruction=s.bases.destruction+1;s.bases.block=s.bases.block+1;s.scan()
    assert(#s.created==4 and node(s,'skillHudSkill').props.text==s.names.destruction..' — 28',
        'Equal gains preserve first-active-skill ordering and replace the current popup')
    local element=s.element
    reads=s.reads;local levelReads=s.levelReads
    s.frame(2.4);assert(element.updates==0 and element.layout.props.alpha==1)
    s.frame(2.75);assert(element.layout.props.alpha==.5 and s.reads==reads and s.levelReads==levelReads,
        'Paused-frame fading reads only real time, never progression owners')
    s.layer={x=1024,y=768};s.frame(2.8)
    assert(s.element==element and #s.created==4 and math.abs(element.layout.props.alpha-.4)<.00001)
    checkLayout(s)
    s.frame(3);assert(element.destroyed and s.destroys==4,'Resize must not restart the original 3-second timer')

    for _,route in ipairs({'onLoad','onInactive'})do
        s.increase('destruction');local old=s.element
        s.handlers[route]();s.handlers[route]();assert(old.destroyed)
        local count=#s.created;s.bases.destruction=s.bases.destruction+10;s.scan()
        assert(#s.created==count,'A load/inactive reset must silently establish the new current baseline')
        s.increase('destruction');assert(#s.created==count+1)
    end
    s.ready=false;s.finished=false;s.scan();assert(s.element.destroyed)
end

-- Geometry is driven by the same layer that renders the popup, even when the
-- backing window reports twice the logical dimensions on Retina.
local s=fixture('ru');s.ready=true;s.scan()
for _,size in ipairs({{640,480,136},{800,600,140},{960,540,168},{1024,768,179},{1600,900,280},{3840,2160,672}})do
    s.layer={x=size[1],y=size[2]};s.screen={x=size[1]*2,y=size[2]*2}
    s.increase('destruction');checkLayout(s)
    assert(node(s,'skillHudCharacterXpBar').props.size.x==size[3]
        and s.element.layout.props.position.x==size[1]/2,
        'Match the resource meter width at every logical viewport, including wide screens')
end
s.layerMissing=true;s.screen={x=800,y=600};s.frame();checkLayout(s)
for _,case in ipairs({{0,100,0},{.01,100,1},{150,100,130},{25,0,0},{-5,100,0}})do
    s.level.levelXp,s.level.levelXpRequired=case[1],case[2]
    s.increase('destruction')
    local fill=named(s.element.layout,'skillHudCharacterXpFill')
    assert((fill and fill.props.size.x or 0)==case[3],
        'Keep zero/minimum-positive/full and invalid-required Character XP bar behavior')
end
s.handlers.onLoad()
print('PASS skill HUD: upper centered skill name/value plus shared XP meter, no backdrop or extra labels/figures, RU+EN native text, non-picking layer, logical/Retina bounds, 5Hz base-only detection, silent chargen/load baseline, burst replacement, 3s real-time fade and resize without input/progression ownership')
