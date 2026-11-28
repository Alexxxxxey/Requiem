-- Exercise the real IE modifier fragment, including reused tooltip layouts.
local function read(path)
    local f=assert(io.open(path));local text=f:read('*a');f:close();return text
end
local source=read('scripts/Requiem/inventory_extender_integration.lua')
local body=assert(source:match('local function patchBlockingReflectionTooltip(.-)\nlocal function ensureArmorTooltipIntegration'))
local cfg=require('scripts.Requiem.balance_config').blockingWards.profiles.warlockBlock
local calls=0
local env=setmetatable({
    require=function(name)
        assert(name=='scripts.Requiem.blocking_ward_sources')
        return {forItem=function(item)if item then return 'warlockBlock',cfg end end}
    end,
    tooltipInner=function(layout)return layout.content.padding.content.tooltip.content end,
    asLayout=function(child)return child.layout or child end,
    findNamed=function(rows,name)
        for _,row in ipairs(rows)do if row.name==name then return row end end
    end,
    l10n=function(key,params)
        assert(key==cfg.descriptionKey and params.power==100 and params.recharge==100)
        calls=calls+1;return 'Blocking reflection: '..params.power
    end,
    I={InventoryExtender={Templates={BASE={textParagraph='paragraph'}}}},
    ui={content=function(rows)return rows end},
    util={vector2=function(x,y)return {x=x,y=y}end},
}, {__index=_G})
local fn=assert(loadstring('return function'..body))
setfenv(fn,env);local patch=fn()
local layout={content={padding={content={tooltip={content={{name='foreign'}}}}}}}
local function rows()return layout.content.padding.content.tooltip.content end
assert(patch(true,layout)==layout and #rows()==2 and rows()[1].name=='foreign')
assert(rows()[2].template=='paragraph' and rows()[2].props.size.x==320 and rows()[2].props.autoSize)
patch(true,layout);assert(#rows()==2 and calls==2,'must update once without duplicate paragraphs')
patch(false,layout);assert(#rows()==1 and rows()[1].name=='foreign','must remove stale owned paragraph')
for _,lang in ipairs({'ru','en'})do
    assert(read('l10n/Requiem/'..lang..'.yaml'):find('\n'..cfg.descriptionKey..':',1,true))
end
print('PASS: real blocking reflection tooltip, central values, bounded paragraph, reuse cleanup and RU/EN')
