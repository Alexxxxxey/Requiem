---@omw-context player
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local ui=require('openmw.ui')
local util=require('openmw.util')
local async=require('openmw.async')
local picker=require('scripts.Requiem.item_picker_ui')
local cfg=require('scripts.Requiem.balance_config').mysticismTeleport
local L=core.l10n('Requiem')
local sequence=0
local pending,element,modeFrames,ownsMode
local selectedIndex
local optionCount,rebuildChoice=0,nil
local window=require('scripts.Requiem.service_window').new('RequiemTeleportChoice',function()return element end,
    function()return ownsMode and picker.keyboardAllowed('teleport-choice')end,function() if rebuildChoice then rebuildChoice() end end)
local function close()
    window.finish()
    picker.unregisterKeyboardMenu('teleport-choice')
    if element then element:destroy();element=nil end
    modeFrames=nil
    selectedIndex=nil
    optionCount,rebuildChoice=0,nil
    if ownsMode and I.UI and I.UI.getMode()=='Interface' then I.UI.removeMode('Interface') end
    ownsMode=false
end
local function choose(index)
    if not pending then return end
    local token=pending.token
    close()
    core.sendGlobalEvent('RequiemMysticismTeleportChoice',{actor=self.object,token=token,index=index})
    if not index then pending=nil end
end
local function menu(data)
    close()
    optionCount=#data.options
    local title=data.action=='mark' and (data.empowered and 'TeleportMarkChoose' or 'TeleportMarkReplace')
        or (data.action=='recall' and 'TeleportRecallChoose' or 'TeleportInterventionChoose')
    local rebuild
    local function layout()
        window.setActions({{id='confirm',label=L('TeleportConfirm'),key='E',enabled=selectedIndex~=nil,
            run=function()choose(selectedIndex)end},
            {id='cancel',label=L('TeleportCancel'),key='Escape',run=function()choose(nil)end}})
        local width,height=window.measure(560,290,350,236)
        local rowW=width-60
        local rowH=math.max(26,44+math.floor((height-290)/math.max(1,#data.options)))
        local rows={{type=ui.TYPE.Text,template=I.MWUI.templates.textHeader,
            props={text=L(title),size=util.vector2(rowW,26),autoSize=false,textAlignH=ui.ALIGNMENT.Center}}}
        local choiceRows={}
        local roman={'I','II','III'}
        for index,option in ipairs(data.options) do
            local label=option.point and option.point.name or L('TeleportEmpty')
            if label=='' then label=L('TeleportUnknownLocation') end
            if option.slot then label=roman[option.slot]..' — '..label end
            local rowIndex=index
            local selected=selectedIndex==index
            choiceRows[#choiceRows+1]=picker.selectionSlot({type=ui.TYPE.Text,template=I.MWUI.templates.textNormal,
                props={text=label,autoSize=false,size=util.vector2(rowW-12,rowH-6),wordWrap=true,
                    textAlignV=ui.ALIGNMENT.Center,
                    textColor=selected and picker.selectedTextColor or nil,propagateEvents=true}},
                rowW,rowH,selected,function()
                    if not element then return end
                    selectedIndex=rowIndex
                    rebuild()
                end,8,3)
        end
        if #choiceRows>0 then
            local listH=#choiceRows*rowH+(#choiceRows-1)*12
            local choices=picker.area({{type=ui.TYPE.Flex,
                props={horizontal=false,gap=12,autoSize=false,size=util.vector2(rowW,listH)},
                content=ui.content(choiceRows)}},rowW,listH,{padding=0})
            choices.name='teleportChoiceList'
            rows[#rows+1]=choices
        end
        local function button(key,enabled,action)
            return {type=ui.TYPE.Text,template=I.MWUI.templates.textHeader,
                props={text=L(key),autoSize=false,size=util.vector2(math.floor((rowW-12)/2),32),textSize=15,
                    textAlignH=ui.ALIGNMENT.Center,textAlignV=ui.ALIGNMENT.Center,
                    textColor=not enabled and picker.disabledTextColor or nil},
                events={mouseClick=async:callback(function()
                    if element and enabled then action() end
                    return false
                end)}}
        end
        return window.build(rows,{gap=12})
    end
    rebuild=function()
        if element then element.layout=layout();element:update() end
    end
    element=ui.create(layout())
    rebuildChoice=rebuild
    picker.registerKeyboardMenu('teleport-choice',function()return element~=nil end)
    modeFrames=2 -- same deferred Interface host used by existing Requiem pickers
end
local function release(id,empowered,castSource)
    if not cfg.spells[id] then return false end
    local externalPaid=castSource~=nil
    if externalPaid then
        if empowered==true or type(castSource)~='table' or castSource.kind~='enchantedItem' then return false end
        local def=require('scripts.Requiem.channel_item_profiles').byRecord(castSource.recordId)
        local api=I.RequiemChannelScrolls
        if not def or def.recordId~=castSource.recordId or def.spellId~=id
            or def.castType~='release' or def.school~='mysticism'
            or not api or type(api.isActiveSource)~='function' or type(api.consumeRelease)~='function'
            or type(core.sendGlobalEvent)~='function' then return false end
        local ok,active=pcall(api.isActiveSource,castSource)
        if not ok or active~=true then return false end
        -- Spend exactly once immediately before the existing GLOBAL dispatch.
        -- Missing marks, restrictions or a later menu cancellation remain paid.
        local consumed,accepted=pcall(api.consumeRelease,castSource,id)
        if not consumed or accepted~=true then return false end
    end
    if pending then choose(nil) end
    sequence=sequence+1
    -- Continuation/choice lifetime is independent of the now-spent item source.
    pending={token=sequence,spellId=id,externalPaid=externalPaid}
    if I.RequiemSpellNoise then I.RequiemSpellNoise.emitCast(id,empowered==true) end
    core.sendGlobalEvent('RequiemMysticismTeleportCast',{actor=self.object,token=sequence,spellId=id,empowered=empowered==true})
    return true
end
local function result(data)
    if not pending or data.token~=pending.token then return end
    if data.result=='CHOICE' then
        if pending.choiceReceived then return end
        pending.choiceReceived=true;menu(data);return
    end
    local externalPaid=pending.externalPaid
    pending=nil;close()
    if data.result=='SUCCESS' then
        if not externalPaid and I.SkillProgression then I.SkillProgression.skillUsed('mysticism',{useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
    else
        ui.showMessage(L(data.result=='NO_MARK' and 'TeleportNoMark' or data.result=='RESTRICTED' and 'TeleportRestricted' or 'TeleportFailed'))
    end
end
local function frame()
    if not pending then return end
    window.onFrame()
    if types.Actor.isDead(self) then choose(nil);return end
    if modeFrames then
        modeFrames=modeFrames-1
        if modeFrames<=0 then
            modeFrames=nil
            if not I.UI or I.UI.getMode()~=nil then choose(nil);return end
            I.UI.addMode('Interface',{windows={}});ownsMode=true
        end
    elseif element and ownsMode and I.UI.getMode()~='Interface' then choose(nil) end
end
local function reset() pending=nil;close() end
local function onKeyPress(event)
    if window.onKeyPress and window.onKeyPress(event)then return true end
    if not pending or not element or not ownsMode or not picker.keyboardAllowed('teleport-choice') then return end
    local direction=picker.navigationDirection(event)
    if not direction then return end
    local nextIndex=picker.selectionStep(optionCount,selectedIndex,direction,0,math.max(1,optionCount))
    if nextIndex and nextIndex~=selectedIndex then
        selectedIndex=nextIndex
        rebuildChoice()
    end
end
return {interfaceName='RequiemMysticismTeleport',interface={release=release},
    eventHandlers={RequiemMysticismTeleportResult=result},
    engineHandlers={onFrame=frame,onLoad=reset,onInit=reset,onKeyPress=onKeyPress}}
