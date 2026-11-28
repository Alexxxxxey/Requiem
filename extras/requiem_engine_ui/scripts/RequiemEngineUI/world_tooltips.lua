-- Optional single world-card owner. A failed renderer restores native cards.
local ui=require('openmw.ui')
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').uiPresentation.worldCard
local M={}
local element,lastSignature,lastTarget,lastContextOnly,lastPrompts,nextRefresh,lastError
local lastSpec,lastObject,lastSeen,lastNativeFocus
local selection
local actorObject,actorSentAt,actorStateAt,actorInCombat
local actorRequestId=0
local function clearActorState()
    actorObject,actorSentAt,actorStateAt,actorInCombat=nil,nil,nil,nil
    actorRequestId=actorRequestId+1
end
local function api()
    local ok,value=pcall(function()return ui._requiemWorldTooltips end)
    if ok and value and value.version==1 then return value end
end
local function clear(keepActorState)
    if element then element:destroy();element=nil end
    lastSignature,lastTarget,lastContextOnly,lastPrompts,nextRefresh=nil,nil,nil,nil,nil
    lastSpec,lastObject,lastSeen,lastNativeFocus=nil,nil,nil,nil
    if not keepActorState then clearActorState()end
end
local function combatState(object,now)
    if not object then
        -- Retain only the same actor's still-fresh reply across a passive
        -- focus gap; expiry/clear and any different target discard it.
        if actorObject and (not lastSpec or lastObject~=actorObject)then clearActorState()end
        return nil
    end
    if not object:isValid() or object.enabled==false
        or not types.Actor.objectIsInstance(object) or types.Actor.isDead(object)then
        if actorObject then clearActorState()end
        return nil
    end
    if actorObject~=object then clearActorState();actorObject=object end
    if not actorSentAt or now>=actorSentAt+cfg.refreshSeconds then
        actorRequestId=actorRequestId+1;actorSentAt=now
        object:sendEvent('RequiemActorInspectRequest',{
            requester=self.object,interactionOnly=true,requestId=actorRequestId,
        })
    end
    if actorStateAt and now-actorStateAt<=cfg.actorStateSeconds then return actorInCombat end
end
function M.actorState(data)
    if type(data)~='table' or data.actor~=actorObject or data.requestId~=actorRequestId then return end
    actorInCombat=data.inCombat;actorStateAt=core.getRealTime();nextRefresh=nil
end
local function retainable(object)
    return object and object:isValid() and object.enabled~=false
        and (not object.count or object.count>0) and object.cell==self.cell
end
local function contextOwner(enabled)
    local context=I.RequiemContextActions
    if context then context.setWorldCardActive(enabled)end
    local survival=I.RequiemSunsDuskCompat
    if not enabled and survival and survival.setWorldPromptsActive then survival.setWorldPromptsActive(false)end
end
function M.release()
    clear();contextOwner(false)
    if selection then selection.release()end
    local owner=api()
    if owner then owner.suppress(self,false) end
end
function M.getTarget()
    local owner=api()
    return owner and owner.getTarget(self) or nil
end
local function promptSignature(prompt)
    if not prompt then return '' end
    return table.concat({prompt.key or '',prompt.action or '',prompt.detail or '',
        tostring(prompt.disabled),tostring(prompt.outOfRange),tostring(prompt.rangeLimited),
        tostring(prompt.activationInRange)},'\0')
end
local function signature(spec)
    if not spec then return '' end
    local parts={spec.title or '',spec.action or '',tostring(spec.owned)}
    for _,value in ipairs(spec.details or {})do parts[#parts+1]=value end
    for _,row in ipairs(spec.rows or {})do parts[#parts+1]=row.label..'='..tostring(row.value)end
    if spec.primary then
        parts[#parts+1]=promptSignature(spec.primary)
    end
    local context=spec.context
    if context then parts[#parts+1]=promptSignature(context)end
    for _,row in ipairs(spec.survival or {})do
        parts[#parts+1]=promptSignature(row)
    end
    local index=ui.layers and ui.layers.indexOf and ui.layers.indexOf('HUD')
    local logical=index and ui.layers[index].size
    return table.concat(parts,'\n')..'@'..tostring(ui.screenSize())..':'..tostring(logical)
end
-- Freeze only visible fields. Focus loss must not retain provider descriptors,
-- target references, callbacks or any authority to perform the displayed action.
local function displayPrompt(prompt)
    if prompt then return {key=prompt.key,action=prompt.action,detail=prompt.detail,disabled=prompt.disabled}end
end
local function displaySpec(spec)
    local copy={title=spec.title,action=spec.action,rows={},details={},
        primary=displayPrompt(spec.primary),context=displayPrompt(spec.context),survival={}}
    for _,row in ipairs(spec.rows or {})do
        copy.rows[#copy.rows+1]={label=row.label,value=row.value,icon=row.icon}
    end
    for _,detail in ipairs(spec.details or {})do copy.details[#copy.details+1]=detail end
    for _,row in ipairs(spec.survival or {})do copy.survival[#copy.survival+1]=displayPrompt(row)end
    return copy
end
local function update()
    local owner=api()
    local ok,supported=pcall(function()return owner and owner.selectionVersion==1 end)
    if ok and supported then
        selection=selection or require('scripts.RequiemEngineUI.world_selection')
        selection.update()
    elseif selection then selection.release()end
    if not owner then clear();contextOwner(false);return end
    if I.UI.getMode()~=nil or not I.UI.isHudVisible() or core.isWorldPaused() then
        clear();contextOwner(false);owner.suppress(self,true);return
    end
    local object=owner.getTarget(self)
    local now=core.getRealTime()
    local context=I.RequiemContextActions
    contextOwner(true)
    local preview,inReach
    if context and object then preview,inReach=context.refreshWorldPrompt(object) end
    local prompt=type(preview)=='table' and preview or context and context.getWorldPrompt(object)
    local survival=I.RequiemSunsDuskCompat
    local rows=survival and survival.getWorldPrompts and survival.getWorldPrompts(object)
    local contextOnly=object==nil
    -- A missed context ray keeps its old target briefly for its own HUD.
    -- That fading descriptor is not fresh presence for this card's timer.
    if contextOnly and prompt and prompt.fading then prompt=nil end
    if not object and prompt then object=prompt.object end
    if not object and rows then object=rows[1].object end
    if prompt and prompt.object~=object then prompt=nil end
    if rows and rows[1].object~=object then rows=nil end
    local promptParts={promptSignature(prompt),prompt and prompt.title or '',prompt and prompt.binding or '',tostring(inReach)}
    for _,row in ipairs(rows or {})do
        promptParts[#promptParts+1]=promptSignature(row)..'\0'..(row.binding or '')
    end
    local prompts=table.concat(promptParts,'\1')
    local inCombat=combatState(object,now)
    local model=require('scripts.RequiemEngineUI.world_card_model')
    if model.isHiddenActor(object,inCombat) then
        -- Combat/unknown actors have no card, including passive title grace.
        -- Keep polling this actor and suppress native/context caption fallbacks.
        clear(true)
        if survival and survival.setWorldPromptsActive then survival.setWorldPromptsActive(false)end
        owner.suppress(self,true);return
    end
    local rangeBlocked=inReach==false or model.isRangeBlocked(object,prompt,contextOnly)
    for _,row in ipairs(rows or {})do
        if row.outOfRange then rangeBlocked=true end
    end
    local lostObject=lastObject and not retainable(lastObject)
    local continuingNative=contextOnly and lastNativeFocus and object and object==lastObject
    local holdNative=continuingNative and not lostObject and now-lastSeen<cfg.hideDelaySeconds
    if object~=lastTarget or contextOnly~=lastContextOnly or prompts~=lastPrompts
        or not nextRefresh or now>=nextRefresh or lostObject then
        -- Native focus can disappear before the asynchronous context scan.
        -- Freeze the complete native card during that transition instead of
        -- replacing it with a context-only card that has no Open/Take row.
        local spec=not holdNative and not rangeBlocked and model.build(object,prompt or (rows and rows[1]),I.RequiemActorIdentity,contextOnly,inCombat) or nil
        if spec and rows then
            spec.context=nil
            if prompt and prompt.binding~='Activate' then spec.context=prompt end
            spec.survival={}
            for _,row in ipairs(rows)do
                if row.binding=='Activate' then spec.primary=row;spec.action=nil
                else spec.survival[#spec.survival+1]=row end
            end
        end
        local retained=false
        if spec then
            lastSpec,lastObject,lastSeen,lastNativeFocus=displaySpec(spec),object,now,not contextOnly
        elseif lastSpec and not lostObject and now-lastSeen<cfg.hideDelaySeconds then
            -- A short display-only grace period smooths gaps in native focus.
            -- Keep every visible line in place without retaining interaction.
            spec=lastSpec
            retained=true
        else
            lastSpec,lastObject,lastSeen,lastNativeFocus=nil,nil,nil,nil
        end
        local stamp=signature(spec)
        if object~=lastTarget or stamp~=lastSignature then
            if spec then
                local layout=require('scripts.Requiem.context_ui').worldCardLayout(spec,cfg)
                if element then element.layout=layout;element:update()
                else element=ui.create(layout,{noWarnUnused=true})end
            else clear()end
            lastSignature=stamp
        end
        lastTarget,lastContextOnly,lastPrompts=object,contextOnly,prompts;nextRefresh=now+cfg.refreshSeconds
        if retained then nextRefresh=math.min(nextRefresh,lastSeen+cfg.hideDelaySeconds)end
    end
    -- Sample actual presence every frame, independently of metadata refresh.
    if object and object==lastObject and not continuingNative and not rangeBlocked then lastSeen=now end
    if survival and survival.setWorldPromptsActive then survival.setWorldPromptsActive(rows~=nil and (element~=nil or rangeBlocked))end
    owner.suppress(self,true)
end
function M.update()
    local ok,err=pcall(update)
    if not ok then
        M.release()
        if err~=lastError then print('[RequiemEngineUI:WorldCard] '..tostring(err));lastError=err end
    end
end
function M.changed()nextRefresh=nil end
function M.load()M.release();lastError=nil end
return M
