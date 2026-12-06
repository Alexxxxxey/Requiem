-- Column values come from the personal window owners. Keep display formatting
-- separate from sorting so prices, charges and weights compare numerically.
local async = require('openmw.async')
local ui = require('openmw.ui')
local util = require('openmw.util')
local picker = require('scripts.Requiem.item_picker_ui')
local potionIcon = require('scripts.Requiem.potion_icon')
local categoryIcon = require('scripts.Requiem.loadout_columns').categoryIcon
local favoriteIcon,stolenIcon,offerIcon = categoryIcon('favorites'),categoryIcon('stolen'),categoryIcon('trade')
local stolenColor = util.color.rgb(.95,.39,.34)
local readBookIcon = categoryIcon('read_book')
local readBookColor = util.color.rgb(.66,.85,.72)
local v2 = util.vector2
local M = {}

-- One visual scale for Inventory, Magic and both exchange panes.
-- Other table callers retain their existing metrics unless they opt in.
function M.inventoryMetrics(compact)
    if compact then return 30,24,13 end
    return 40,32,16
end

function M.detailHeight(available, listMinimum, compact, actionSpace)
    local preferred=math.max(240,math.floor(available*.32))
    local reading=picker.readingHeight(available,listMinimum,compact and 80 or 120,preferred)
    return math.min(math.max(actionSpace or 0,reading),math.max(1,available-listMinimum))
end

local letters = {}
local upper = 'АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ'
local lower = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя'
for i=1,#lower,2 do
    -- A one-byte collation weight keeps Ё between Е and Ж in both cases.
    local rank = string.char(128+(i-1)/2)
    letters[upper:sub(i,i+1)],letters[lower:sub(i,i+1)] = rank,rank
end

local function key(value)
    if type(value) ~= 'string' then return value end
    return (value:lower():gsub('[\208\209][\128-\191]',letters))
end

function M.sorted(rows, id, descending)
    local keys, names, result = {}, {}, {}
    for i,row in ipairs(rows) do
        names[row] = key(row.sortName or row.name)
        keys[row] = id == 'name' and names[row] or key(row.cells and row.cells[id])
        result[i] = row
    end
    table.sort(result,function(a,b)
        local aOffer,bOffer=(a.offerCount or 0)>0,(b.offerCount or 0)>0
        if aOffer~=bOffer then return aOffer end
        if aOffer and (a.offerOrder or 0)~=(b.offerOrder or 0) then return (a.offerOrder or 0)>(b.offerOrder or 0) end
        local av,bv = keys[a],keys[b]
        if av ~= bv then
            if av == nil then return false end
            if bv == nil then return true end
            if descending then return av > bv end
            return av < bv
        end
        if names[a] ~= names[b] then return names[a] < names[b] end
        return a.id < b.id
    end)
    return result
end

local function cellText(row,id)
    if id == 'name' then return row.name end
    local formatted = row.cellText and row.cellText[id]
    if formatted ~= nil then return tostring(formatted) end
    local value = row.cells and row.cells[id]
    if value == nil then return '—' end
    return tostring(value)
end

function M.signature(row,columns)
    local parts={row.theftRisk and 'risk' or '',row.stolenCount or 0,row.bookRead and 'read' or '',row.poisoned and 'poison' or '',row.tint or ''}
    if row.effectIcons then parts[#parts+1]=table.concat(row.effectIcons,'|') end
    for _,column in ipairs(columns) do parts[#parts+1]=cellText(row,column.id) end
    return table.concat(parts,'\t')
end

-- Keep Name pinned. A narrow window cycles whole groups of columns, so even
-- the last field remains readable and sortable without horizontal dragging.
local function columnLayout(columns, width, page)
    local desired, minName = 0, math.min(170,math.floor(width*.45))
    for i=2,#columns do desired=desired+columns[i].width end
    local paged = desired>width-minName
    local nextWidth = paged and 28 or 0
    local budget = math.max(1,width-minName-nextWidth)
    local groups,used={{}},0
    for i=2,#columns do
        local group=groups[#groups]
        local w=math.min(columns[i].width,budget)
        if used+w>budget and #group>0 then
            group={}; groups[#groups+1]=group; used=0
        end
        group[#group+1]={column=columns[i],width=w}
        used=used+w
    end
    page=math.min(page,#groups)
    local fields=groups[page]
    local nameWidth=width-nextWidth
    for _,field in ipairs(fields) do nameWidth=nameWidth-field.width end
    local layout={{column=columns[1],x=0,width=nameWidth}}
    local x=nameWidth
    for _,field in ipairs(fields) do
        field.x=x
        x=x+field.width
        layout[#layout+1]=field
    end
    return layout,page,#groups,nextWidth
end

function M.entries(opts)
    local fields,page,pages,nextWidth=columnLayout(opts.columns,opts.width,opts.sort.page)
    opts.sort.page=page
    local entries={}
    local function label(name,value,x,y,w,h,size,color,center)
        local node=opts.text(name,value,x,y,w,h,size,color,center)
        node.props.multiline=false
        node.props.wordWrap=false
        return node
    end
    for _,field in ipairs(fields) do
        local column=field.column
        local isSort=opts.sort.id==column.id
        local caption=column.shortLabel or column.label
        local head=label('column.'..column.id, caption,field.x+2,0,field.width-4,opts.headerHeight,
            opts.fontSize,isSort and picker.accentColor or picker.selectedTextColor,column.id~='name')
        head.props.propagateEvents=false
        head.events={mouseClick=async:callback(function(event)
            if not event or not event.button or event.button==1 then opts.onSort(column.id) end
            return false
        end)}
        entries[#entries+1]=head
        if isSort then
            -- A three-line triangle stays visible with either installed font.
            for line=1,3 do
                local y=opts.sort.descending and line or 4-line
                entries[#entries+1]={type=ui.TYPE.Image,props={resource=picker.texture('white'),
                    color=picker.accentColor,position=v2(field.x+field.width/2-4+line,opts.headerHeight-5+y),
                    size=v2(7-2*line,1),propagateEvents=true}}
            end
        end
    end
    if pages>1 then
        local nextCol=label('nextColumns','>',opts.width-nextWidth,0,nextWidth,opts.headerHeight,
            opts.fontSize+4,picker.accentColor,true)
        nextCol.props.propagateEvents=false
        nextCol.events={mouseClick=async:callback(function(event)
            if not event or not event.button or event.button==1 then opts.onPage(page%pages+1) end
            return false
        end)}
        entries[#entries+1]=nextCol
    end
    for i=opts.offset+1,math.min(#opts.rows,opts.offset+opts.pageSize) do
        local row=opts.rows[i]
        local chosen=row.id==opts.selected
        local children={}
        if chosen then
            children[#children+1]={name='rowHighlight',type=ui.TYPE.Image,props={size=v2(opts.width,opts.rowHeight-1),
                resource=picker.texture('white'),color=picker.accentColor,alpha=.18,propagateEvents=true}}
        end
        if row.equipped then
            local stripe=picker.selectionAccent(true,opts.rowHeight)
            stripe.name='equippedMark'
            children[#children+1]=stripe
        end
        local tint=row.tint and util.color.hex(row.tint)
        local icon=picker.texture(row.icon)
        local side=math.min(opts.iconSize or 24,opts.rowHeight-4)
        if icon then
            local y=(opts.rowHeight-side)/2
            children[#children+1]={name='rowIcon',type=ui.TYPE.Image,props={position=v2(5,y),
                size=v2(side,side),resource=icon,color=tint,propagateEvents=true}}
        end
        for _,field in ipairs(fields) do
            local name=field.column.id=='name'
            local inset=name and side+9 or 2
            local markWidth=0
            if name then
                local function mark(id,texture,color)
                    markWidth=markWidth+18
                    children[#children+1]={name=id,type=ui.TYPE.Image,props={
                        position=v2(field.x+field.width-markWidth,math.floor((opts.rowHeight-16)/2)),
                        size=v2(16,16),resource=picker.texture(texture),color=color,propagateEvents=true}}
                end
                if row.marked then mark('favoriteMark',favoriteIcon,picker.accentColor) end
                if row.theftRisk or (row.stolenCount or 0)>0 then mark('theftMark',stolenIcon,stolenColor) end
                if (row.offerCount or 0)>0 then mark('offerMark',offerIcon,picker.accentColor) end
                if row.bookRead then mark('readBookMark',readBookIcon,readBookColor) end
                if icon and (row.effectIcons or row.poisoned) then
                    local maxWidth=(field.width-markWidth-9)*.45
                    inset=9+potionIcon.overlay(children,row.effectIcons,5,(opts.rowHeight-side)/2,
                        side,picker.texture,maxWidth,3,row.poisoned)
                end
            end
            children[#children+1]=label('cell.'..field.column.id,cellText(row,field.column.id),
                field.x+inset,0,math.max(1,field.width-inset-markWidth-2),opts.rowHeight,opts.fontSize,
                tint or (row.disabled and picker.disabledTextColor or (chosen and picker.selectedTextColor or nil)),not name)
        end
        entries[#entries+1]={type=ui.TYPE.Widget,name='row.'..row.id,props={
            position=v2(0,opts.headerHeight+(i-opts.offset-1)*opts.rowHeight),size=v2(opts.width,opts.rowHeight)},
            content=ui.content(children),events={mouseMove=async:callback(function()
                opts.onHover(i,row.id,true)
                return false
            end),focusLoss=async:callback(function()
                opts.onHover(i,row.id,false)
                return false
            end),mouseClick=async:callback(function(event)
                if not event or not event.button or event.button==1 then opts.onActivate(i,row.id,event) end
                return false
            end)}}
    end
    return entries
end

return M
