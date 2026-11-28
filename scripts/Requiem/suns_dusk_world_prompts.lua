-- Optional presentation adapter. Observe the exported interaction descriptors;
-- never call getActions twice (some Sun's Dusk providers have side effects).
local core=require('openmw.core')
local I=require('openmw.interfaces')
local input=require('openmw.input')
local ui=require('openmw.ui')
local L=core.l10n('Requiem')
local cfg=require('scripts.Requiem.balance_config').compatibility.sunsDusk.worldPrompts
local M={}
local globals,wrapped,samples={}, {}, {}
local enabled=false
local delegatedUntil=0
local element,stamp,oldX
local function visible()
    return enabled and I.UI.getMode()==nil and I.UI.isHudVisible() and not core.isWorldPaused()
        and not (globals.saveData and globals.saveData.playerInfo and globals.saveData.playerInfo.isInWerewolfForm)
end
local function target()
    local ray=globals.G_raycastResult
    local object=globals.G_raycastResultType and ray and ray.hitObject
    return object and object:isValid() and object.enabled~=false and object or nil
end
local labels={
    ['Bathe']='SDBathe',['Get Wet']='SDGetWet',['Dry off']='SDDryOff',
    ['Clean']='SDClean',['Infuse bath']='SDInfuseBath',['Use']='SDUse',
    ['Brew Tea']='SDBrewTea',['Brew Coffee']='SDBrewCoffee',['Add water']='SDAddWater',
    ['Add Firewood']='SDAddFirewood',['Light fire']='SDLightFire',
    ['Destroy Tent']='SDDestroyTent',['Destroy Bedroll']='SDDestroyBedroll',['Break down']='SDBreakDown',
}
local reasons={['improper clothing']='SDRemoveArmor',['need water/bath']='SDNeedBath',['bathe first']='SDBatheFirst'}
local wellLabels={
    ['Refill Water']='SDRefillWater',['Refill water']='SDRefillWater',
    ['Refill Saltwater']='SDRefillSaltwater',['Refill Suspicious Water']='SDRefillSuspiciousWater',
}
local function label(moduleId,action)
    local value=tostring(action.label or '')
    if moduleId=='well' then
        local key=wellLabels[value]
        return key and L(key) or nil -- Preserve unknown/custom liquid descriptions.
    end
    if moduleId=='consumable' then
        local price=value:match('%((%d+)g%)$')
        return L('SDConsume'),price and L('SDPurchasePrice',{price=price}) or nil
    end
    if moduleId=='musicItem' and value=='' then return L('SDPlay')end
    local base=value:match('^([^%(%)%[]+)') or value
    base=base:gsub('%s+$','')
    local key=labels[base]
    if not key then return nil end -- Unknown/custom providers keep their original UI.
    local detail
    for reason,reasonKey in pairs(reasons)do
        if value:find('('..reason..')',1,true)then detail=L(reasonKey)end
    end
    local charges=value:match('(%(%d+/%d+%))$') or value:match('(%[[^%]]+%])$')
    return L(key)..(charges and ' '..charges or ''),detail
end
local keyCodes={ToggleWeapon='F',ToggleSpell='R'}
local order={'ToggleWeapon','ToggleSpell','Activate','ShiftToggleWeapon','ShiftToggleSpell','ShiftActivate','Attack'}
local function keyLabel(key)
    if key=='Attack' then return L('SDAttack')end
    local base=key:gsub('^Shift','')
    -- Ordinary native activation is an unlabelled verb, like Talk/Open.
    -- A shifted action still needs its modifier, without an Activate keycap.
    if base=='Activate' then return key=='ShiftActivate' and 'Shift' or false end
    local code=input.KEY and input.KEY[keyCodes[base]]
    local name=code and input.getKeyName(code) or keyCodes[base]
    return (key:find('^Shift') and 'Shift + ' or '')..tostring(name)
end
function M.getPrompts(object)
    if not visible()then return nil end
    local current=target()
    if not current or object and object~=current then return nil end
    for _,provider in pairs(globals.G_worldInteractions)do
        if not wrapped[provider]then return nil end
    end
    local slots={}
    for moduleId,sample in pairs(samples)do
        if sample.object==current and globals.G_worldInteractions[moduleId]==sample.provider then
            for _,action in ipairs(sample.actions)do
                local key=action.preferred or 'ToggleWeapon'
                -- No public assigned-key accessor exists. Only replace unambiguous
                -- slots; contested/unknown/custom rows retain Sun's Dusk's full UI.
                if slots[key] or action.customContent then return nil end
                local known=false
                for _,slot in ipairs(order)do if slot==key then known=true end end
                if not known then return nil end
                local text,detail=label(moduleId,action)
                if not text then return nil end
                if action.disabled and not detail then detail=L('SDUnavailable')end
                slots[key]={object=current,kind='suns-dusk',key=keyLabel(key),binding=key,
                    action=text,detail=detail,disabled=not not action.disabled,
                    title=moduleId=='well' and L('SDWaterSource') or nil}
            end
        end
    end
    local rows={}
    for _,slot in ipairs(order)do if slots[slot]then rows[#rows+1]=slots[slot]end end
    return #rows>0 and rows or nil
end
function M.hasPrimaryAction(object)
    if not visible()then return false end
    local current=target()
    if not current or object and object~=current then return false end
    for moduleId,sample in pairs(samples)do
        if sample.object==current and globals.G_worldInteractions[moduleId]==sample.provider then
            for _,action in ipairs(sample.actions)do
                if (action.preferred or 'ToggleWeapon')=='ToggleWeapon' then return true end
            end
        end
    end
    return false
end
function M.setActive(value)
    delegatedUntil=value and core.getRealTime()+cfg.presentationLeaseSeconds or 0
end
local function hideOriginal(hide)
    -- Runtime-only presentation setting from getGlobals(); never persist or
    -- alter a dependency file. Move the entire original layout, including its
    -- custom children, so restoration is lossless on unsupported descriptors.
    if hide then
        if globals.TOOLTIP_RELATIVE_X~=cfg.hiddenRelativeX then
            oldX=globals.TOOLTIP_RELATIVE_X
            globals.TOOLTIP_RELATIVE_X=cfg.hiddenRelativeX
            globals.G_refreshTooltips()
        end
    elseif oldX~=nil then
        if globals.TOOLTIP_RELATIVE_X==cfg.hiddenRelativeX then
            globals.TOOLTIP_RELATIVE_X=oldX
            globals.G_refreshTooltips()
        end
        oldX=nil
    end
end
local function clear()
    if element then element:destroy();element=nil end
    stamp=nil
end
function M.release()
    delegatedUntil=0;clear();hideOriginal(false)
end
function M.reset()
    M.release();samples={}
end
function M.attach(g,version)
    if not cfg.enabled or version~=6 or type(g.G_worldInteractions)~='table'
        or type(g.G_refreshTooltips)~='function' or type(g.TOOLTIP_RELATIVE_X)~='number' then return false end
    globals=g;enabled=true
    for id,provider in pairs(g.G_worldInteractions)do
        if type(provider)=='table' and type(provider.canInteract)=='function' and type(provider.getActions)=='function'
            and not wrapped[provider]then
            local canInteract,getActions=provider.canInteract,provider.getActions
            provider.canInteract=function(...)
                samples[id]=nil
                return canInteract(...)
            end
            provider.getActions=function(object,...)
                local actions=getActions(object,...)
                samples[id]={object=object,provider=provider,actions=actions or {}}
                return actions -- Preserve original descriptors/handlers/disabled flags.
            end
            wrapped[provider]=true
        end
    end
    return true
end
function M.update()
    if not enabled then return end
    local rows=M.getPrompts()
    if not rows then clear();hideOriginal(false);return end
    if core.getRealTime()<delegatedUntil then
        clear();hideOriginal(true);return
    end
    local values={}
    for _,row in ipairs(rows)do values[#values+1]=(row.key or '')..row.action..tostring(row.detail)..tostring(row.disabled)end
    local nextStamp=table.concat(values,'\n')
    if nextStamp~=stamp then
        local layout=require('scripts.Requiem.context_ui').promptGroupLayout(rows)
        if element then element.layout=layout;element:update()else element=ui.create(layout,{noWarnUnused=true})end
        stamp=nextStamp
    end
    hideOriginal(true) -- Only after successful rendering.
end
return M
