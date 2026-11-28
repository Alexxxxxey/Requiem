-- Class-only starting spell view. The existing chargen controller owns the
-- draft, mandatory stage, save state, host mode and callback generation guards.
local core=require('openmw.core')
local ui=require('openmw.ui')
local util=require('openmw.util')
local picker=require('scripts.Requiem.item_picker_ui')
local style=require('scripts.Requiem.ui_style')
local browser=require('scripts.Requiem.spell_picker_ui')
local text=browser.text
local L=core.l10n('Requiem')
local M={}

function M.metrics(screen,schoolCount,placement,bottomInset)
    local width,height=math.min(1040,screen.x-40),math.min(720,screen.y-40)
    if placement then
        width,height=placement.size(screen,width,height,math.min(620,width),math.min(390,height),nil,
            screen.y-(bottomInset or 0))
    end
    local bodyY=112
    local bodyHeight=math.max(72,height-bodyY-70)
    local innerWidth=width-40
    return {width=width,height=height,innerWidth=innerWidth,bodyY=bodyY,
        bodyHeight=bodyHeight,listWidth=math.floor((innerWidth-16)*.43),
        visibleRows=math.max(1,math.floor(bodyHeight/browser.rowHeight))}
end

-- Terminal commands are projected by the chargen owner's bottom hint strip.
-- Physical terminal keys retain all mandatory selection/commit gates; Escape
-- still cannot bypass this stage.
function M.actions(opts)
    local function action(id,label,enabled,callback)
        return {id=id,label=label,key=id=='startingSpellBack' and 'Backspace' or 'E',enabled=enabled,run=function(event)
            if event and event.button and event.button~=1 then return end
            if enabled and not opts.locked and type(callback)=='function' then callback() end
        end}
    end
    return {
        action('startingSpellBack',L('ChargenBack'),not opts.locked,opts.onBack),
        action('startingSpellContinue',L('ChargenStartingSpellsContinue'),
            opts.canConfirm==true and not opts.locked,opts.onConfirm),
    }
end

function M.build(opts)
    local schools,choices,offers=opts.schools or {},opts.choices or {},opts.offers or {}
    local school=opts.activeSchool or schools[1]
    local selectedId=opts.selectedId or choices[school]
    local g=M.metrics(opts.screen,#schools,opts.placement,opts.bottomInset)
    local content={
        text(L('ChargenStartingSpellsTitle'),20,10,g.innerWidth,32,22,true,true),
        text(L('ChargenStartingSpellsHint'),20,42,g.innerWidth,24,15,false,true),
    }
    local tabs={}
    local completed=0
    for _,id in ipairs(schools)do
        if choices[id] then completed=completed+1 end
        tabs[#tabs+1]={id=id,label=L('SpellSchool'..id)}
    end
    local list=browser.build{
        prefix='startingSpell',width=g.innerWidth,height=g.bodyHeight+40,
        tabs=tabs,activeSchool=school,offers=offers,selectedId=selectedId,offset=opts.offset,
        emptyText=L('ChargenStartingSpellsEmpty'),locked=opts.locked,
        onSchool=opts.onSchool,onSelect=opts.onSelect,onOffset=opts.onOffset,onListFocus=opts.onListFocus,
    }
    list.props.position=util.vector2(20,g.bodyY-40)
    content[#content+1]=list

    local footer=text(opts.errorText or L('ChargenStartingSpellsProgress',{chosen=completed,total=#schools}),
        20,g.height-62,g.innerWidth,58,15,false,true)
    footer.name='startingSpellStatus';content[#content+1]=footer
    content[1].name='startingSpellTitle'
    return {type=ui.TYPE.Widget,name='startingSpellPanel',
        template=style.flatPanelTemplate{alpha=style.flatPanelAlpha(),fixed=true},
        props={relativePosition=util.vector2(.5,.5),anchor=util.vector2(.5,.5),
            size=util.vector2(g.width,g.height),propagateEvents=false},
        content=ui.content(content)},content[1]
end

return M
