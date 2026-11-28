-- Bottles and owned scrolls share the same lower-right effect overlay.
-- Scroll BOOKs keep their precomposed icon for native inventory widgets.
local types=require('openmw.types')
local magicIcons=require('scripts.Requiem.magic_icons')
local art=require('scripts.Requiem.magic_icon_catalog')
local bounds=art.inkBounds
local fullWidth={0,1}
local coatingIcon={'icons/requiem/magic/neutral/sketch_poison_bottle_damagehealth.png'}
local M={}

local function scrollGlyph(item,record)
    if item.type~=types.Book or not record.isScroll then return end
    local glyph=art.scrollGlyphs[item.recordId]
    if not glyph then return end
    -- Split only the actual Requiem composite. Disabled/unreplaced profiles
    -- and another mod's winning icon retain their own presentation.
    local supplied=record.icon and record.icon:lower():gsub('\\','/')
    if supplied==art.scrolls[item.recordId] then return glyph end
end

function M.base(item,record)
    return scrollGlyph(item,record) and 'icons/requiem/scroll_base.png' or record.icon
end

function M.effects(item,record)
    local glyph=scrollGlyph(item,record)
    if glyph then return {glyph,reservedSlots=1} end
    if item.type~=types.Potion or not record.effects then return nil end
    local consumables=require('scripts.Requiem.consumable_database')
    if consumables.isBeverage(item.recordId) or consumables.isSkooma(item.recordId) then return nil end
    return M.forEffects(record.effects)
end

function M.forEffects(entries)
    local icons
    for _,entry in ipairs(entries) do
        local icon=magicIcons.activeEffect(entry.effect)
        if icon and icon~='' and icon~='icons/requiem/blank_effect.dds' then
            icon=art.potionByIcon[icon] or icon
            icons=icons or {}
            icons[#icons+1]=icon
        end
    end
    return icons
end

-- Start on the lower-right shoulder of the bottle and continue towards the name.
-- Lists reserve three slots so common mixtures line up. Cards use the actual count.
function M.overlay(children,icons,x,y,size,texture,maxWidth,reservedSlots,poisoned)
    if poisoned then icons=coatingIcon;reservedSlots=1 end
    if not icons or #icons==0 then return size end
    reservedSlots=icons.reservedSlots or reservedSlots
    local ui=require('openmw.ui')
    local v2=require('openmw.util').vector2
    local slots=math.max(#icons,reservedSlots or 0)
    local start=size*.58
    local side=math.min(size*.625,(math.max(size,maxWidth)-start)/slots)
    local offset=0
    local previous
    for i,path in ipairs(icons) do
        local ink=bounds[path] or fullWidth
        if previous then
            -- Overlap transparent margins, leaving one UI pixel between the drawings.
            offset=offset+math.min(side,(previous[2]-ink[1])*side+1)
        end
        previous=ink
        local coatingTint=poisoned or art.potionTints[path]=='coating'
        children[#children+1]={name=poisoned and 'poisonMark' or 'potionEffect'..i,type=ui.TYPE.Image,props={
            color=coatingTint and require('openmw.util').color.rgb(.54,.92,.40) or nil,
            resource=texture(path),position=v2(x+start+offset,y+size-side),
            size=v2(side,side),propagateEvents=true}}
    end
    local width=reservedSlots and slots*side or offset+side
    return math.max(size,start+width)
end
return M
