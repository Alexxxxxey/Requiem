-- Actual class-start spell view against public UI surfaces. Ownership, native
-- stages and spell acquisition are checked by the chargen controller tests.
local function read(path)local file=assert(io.open(path));local value=file:read('*a');file:close();return value end
local function walk(node,predicate)
    if predicate(node)then return node end
    for _,child in ipairs(node.content or {})do local found=walk(child,predicate);if found then return found end end
end
local function named(root,name)return assert(walk(root,function(node)return node.name==name end),name)end
local function hintAction(view,opts,id)
    for _,action in ipairs(view.actions(opts))do if action.id==id then return action end end
    error('Missing hint '..id)
end
local function fixture(language)
    local labels={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do labels[key]=value end
    local function L(key,params)
        return (labels[key]or key):gsub('{([%w_]+)}',function(name)return tostring(params and params[name]or '{'..name..'}')end)
    end
    local ui={TYPE={Container='Container',Image='Image',Widget='Widget',Text='Text',TextEdit='TextEdit'},
        ALIGNMENT={Center='Center',Start='Start'},content=function(value)return value end}
    local async={callback=function(_,fn)return fn end}
    local picker={disabledTextColor='disabled',texture=function(path)return path end}
    function picker.selectionAreaAlpha()return .12 end
    function picker.selectionSlot(inner,w,h,chosen,fn,x,y)
        inner.props.position={x=x,y=y}
        return {type='Container',props={size={x=w,y=h},chosen=chosen},content={inner},
            events={mouseClick=function()fn()end}}
    end
    function picker.verticalScrollbar(opts)
        return {type='Container',props={size={x=22,y=opts.height}},
            events={advance=function(value)opts.onOffsetChanged(math.max(0,math.min(value,
                math.max(0,opts.totalRows-opts.visibleRows))))end}}
    end
    function picker.sectionTabs(opts)
        assert(opts.variant==nil and opts.textSize==nil,
            'Starting schools must use the standard centered title and smaller neighbor names')
        local children={}
        local current=1
        for index,tab in ipairs(opts.tabs)do if tab.id==opts.active then current=index end end
        local visible={}
        if #opts.tabs>2 then visible[#visible+1]=opts.tabs[(current-2)%#opts.tabs+1]
        elseif #opts.tabs==2 and current==2 then visible[#visible+1]=opts.tabs[1]end
        visible[#visible+1]=opts.tabs[current]
        if #opts.tabs>2 then visible[#visible+1]=opts.tabs[current%#opts.tabs+1]
        elseif #opts.tabs==2 and current==1 then visible[#visible+1]=opts.tabs[2]end
        local width=(opts.width-(#visible-1)*opts.gap)/#visible
        for index,tab in ipairs(visible)do
            assert(not tab.label:find('+ ',1,true),'Tab titles must not contain completion prefixes')
            children[#children+1]={type='Container',name=opts.name..'.'..tab.id,
                props={position={x=(index-1)*(width+opts.gap),y=0},size={x=width,y=opts.height},text=tab.label},
                events={mouseClick=function()if opts.enabled and tab.id~=opts.active then opts.onSelect(tab.id)end end}}
        end
        return {type='Container',name=opts.name,props={size={x=opts.width,y=opts.height}},content=children}
    end
    local I={MWUI={templates={textNormal={},textHeader={},textParagraph={}}},
        MagicWindow={TooltipBuilders={SPELL=function(id)
            return {content={{name='requiemSpellInfo',content={
                {props={text='Full effect for '..id}},
                {props={text=('Complete long description. '):rep(100)}},
            }}}}
        end}}}
    local modules={['scripts.Requiem.magic_icons']=require('scripts.Requiem.magic_icons'),['openmw.async']=async,['openmw.core']={l10n=function()return L end},
        ['openmw.interfaces']=I,['openmw.ui']=ui,['openmw.util']={vector2=function(x,y)return {x=x,y=y}end},
        ['scripts.Requiem.item_picker_ui']=picker,
        ['scripts.Requiem.loadout_columns']={categoryIcon=function(id)return 'school/'..id end},
        ['scripts.Requiem.ui_style']={flatPanelTemplate=function()return {}end,flatPanelAlpha=function()return .6 end},
        }
    local env=setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G})
    for _,id in ipairs({'perk_text_layout','item_detail_card','spell_buying_description'}) do
        local chunk=assert(loadfile('scripts/Requiem/'..id..'.lua'));setfenv(chunk,env)
        modules['scripts.Requiem.'..id]=chunk()
    end
    local shared=assert(loadfile('scripts/Requiem/spell_picker_ui.lua'));setfenv(shared,env)
    modules['scripts.Requiem.spell_picker_ui']=shared()
    local chunk=assert(loadfile('scripts/Requiem/starting_spell_ui.lua'));setfenv(chunk,env)
    return chunk(),L
end
local function assertBounds(root,screen)
    local offset={x=(screen.x-root.props.size.x)/2,y=(screen.y-root.props.size.y)/2}
    local function visit(node,x,y)
        local p=node.props or {};local position=p.position or {x=0,y=0}
        x,y=x+position.x,y+position.y
        if p.size then
            assert(p.size.x>0 and p.size.y>0,'Every viewport must remain usable')
            assert(x>=0 and y>=0 and x+p.size.x<=screen.x+.001 and y+p.size.y<=screen.y+.001,
                'Visible starting-spell controls must fit the logical viewport: '..tostring(node.name))
        end
        for _,child in ipairs(node.content or {})do visit(child,x,y)end
    end
    visit(root,offset.x,offset.y)
end
local allSchools={'alteration','conjuration','destruction','illusion','mysticism','restoration'}
for _,language in ipairs({'ru','en'})do
    local view,L=fixture(language)
    for _,screen in ipairs({{x=640,y=480},{x=800,y=600},{x=1280,y=800},{x=1728,y=1084}})do
        for _,count in ipairs({1,3,4,6})do
            local schools={};for index=1,count do schools[index]=allSchools[index]end
            local offers={}
            for index=1,20 do offers[index]={id='spell'..index,name='A long spell name '..index,
                icon=index==2 and 'effects/real.dds' or nil,meta={school=schools[1],rank='novice',descriptionKey='LongEffect'}}end
            local chosen,switched,offset,confirmed,focused,back=nil,nil,nil,0,nil,0
            local choices={[schools[1]]='spell2'}
            local opts={screen=screen,schools=schools,choices=choices,activeSchool=schools[1],offers=offers,
                onSchool=function(value)switched=value end,onSelect=function(value)chosen=value end,
                onOffset=function(value)offset=value end,onConfirm=function()confirmed=confirmed+1 end,
                onBack=function()back=back+1 end,
                onListFocus=function(value)focused=value end,canConfirm=false}
            local panel=view.build(opts)
            assert(hintAction(view,opts,'startingSpellBack').key=='Backspace' and hintAction(view,opts,'startingSpellContinue').key=='E')
            assert(not walk(panel,function(node)return node.name=='startingSpellBack' or node.name=='startingSpellContinue'end),
                'Back and Continue belong to the separate screen-bottom hint strip')
            assertBounds(panel,screen)
            assert(choices[schools[1]]=='spell2' and chosen==nil and switched==nil and confirmed==0,
                'Building the view must never acquire spells or change the draft')
            local function hasIcon(node,path)
                return walk(node,function(n)return n.type=='Image' and n.props.resource==path end)
            end
            assert(hasIcon(named(panel,'startingSpellChoice.spell2'),'effects/real.dds'))
            assert(named(panel,'detailIcon').props.resource=='effects/real.dds')
            assert(named(panel,'detailIcon').props.size.x==44 and named(panel,'startingSpellName').props.text==offers[2].name)
            assert(hasIcon(named(panel,'startingSpellChoice.spell1'),require('scripts.Requiem.magic_icons').school(schools[1])))
            assert(named(panel,'startingSpellStatus').props.text==L('ChargenStartingSpellsProgress',{chosen=1,total=count}))
            local tabs=0
            walk(panel,function(node)
                if node.name and node.name:match('^startingSpellTabs%.%d+%.[a-z]+$')then tabs=tabs+1 end
                return false
            end)
            assert(tabs==math.min(3,count),'Standard tabs show the current school and its distinct neighbors')
            assert(named(panel,'startingSpellTabs.1.'..schools[1]).props.text==L('SpellSchool'..schools[1]))
            assert(not walk(panel,function(node)
                return node.name and (node.name:lower():find('cancel')or node.name:lower():find('close'))
            end),'The mandatory stage exposes no gameplay bypass control')
            hintAction(view,opts,'startingSpellBack').run({button=3});assert(back==0)
            hintAction(view,opts,'startingSpellBack').run({button=1});assert(back==1,
                'Back to class selection is available even with incomplete school choices')
            local detail=named(panel,'startingSpellDescription')
            assert(detail.type=='TextEdit' and detail.props.readOnly and detail.props.multiline
                and detail.props.wordWrap and detail.props.autoSize==false)
            assert(detail.props.text:find('Full effect for spell2',1,true) and #detail.props.text>1000,
                'Full public spell prose remains in one native scrollable viewport')
            hintAction(view,opts,'startingSpellContinue').run({button=1});assert(confirmed==0)
            named(panel,'startingSpellChoice.spell3').events.mouseClick({button=1});assert(chosen=='spell3')
            named(panel,'startingSpellList').events.mouseMove({});assert(focused==true)
            detail.events.mouseMove({});assert(focused==false)
            local list=named(panel,'startingSpellList')
            list.content[#list.content].events.advance(100)
            assert(offset==20-view.metrics(screen,count).visibleRows)
            if count>1 then
                named(panel,'startingSpellTabs.1.'..schools[2]).events.mouseClick({button=1})
                assert(switched==schools[2])
            end
            -- Every school remains reachable by the same neighboring-title
            -- selector even when only three titles fit the standard strip.
            for index,school in ipairs(schools)do
                opts.activeSchool=school;panel=view.build(opts)
                local nextSchool=schools[index%#schools+1]
                if count>1 then
                    named(panel,'startingSpellTabs.1.'..nextSchool).events.mouseClick({button=1})
                    assert(switched==nextSchool)
                end
            end
            opts.activeSchool=schools[1]
            opts.canConfirm=true;panel=view.build(opts)
            hintAction(view,opts,'startingSpellContinue').run({button=3});assert(confirmed==0)
            hintAction(view,opts,'startingSpellContinue').run({button=1});assert(confirmed==1)
            opts.locked=true;chosen=nil;offset=nil;switched=nil;panel=view.build(opts)
            hintAction(view,opts,'startingSpellContinue').run({button=1})
            hintAction(view,opts,'startingSpellBack').run({button=1})
            named(panel,'startingSpellChoice.spell3').events.mouseClick({button=1})
            named(panel,'startingSpellList').content[#list.content].events.advance(100)
            if count>1 then named(panel,'startingSpellTabs.1.'..schools[2]).events.mouseClick({button=1})end
            assert(confirmed==1 and back==1 and chosen==nil and offset==nil and switched==nil,
                'Locked confirmation, Back, tabs, rows and scrolling cannot dispatch actions')
            opts.locked=false;opts.offers={};opts.choices={};opts.canConfirm=false;opts.errorText='Native grant failed'
            panel=view.build(opts);assertBounds(panel,screen)
            assert(named(panel,'startingSpellStatus').props.text=='Native grant failed')
            assert(walk(panel,function(node)return node.props and node.props.text==L('ChargenStartingSpellsEmpty')end))
            hintAction(view,opts,'startingSpellContinue').run({button=1});assert(confirmed==1)
        end
    end
end
print('PASS class starting-spell view: standard neighboring school titles, every school reachable, incomplete Back, strict Continue, full native prose, locked guards, scroll bounds, errors/empty catalogs and RU/EN logical/Retina geometry')
