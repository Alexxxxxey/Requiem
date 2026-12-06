-- Actual catalog, native processing UI, GLOBAL material transaction and optional
-- Crafting Framework XP hooks. Only engine contexts/UI rendering are mocked.
local report = print
local balance = require('scripts.Requiem.balance_config')
local powders = require('scripts.Requiem.gem_powder_catalog').powders
local cfg = assert(balance.crafting.gemPowders)
assert(cfg.enabled == true and cfg.yield == 4 and #powders == 12)
local catalog = require('scripts.Requiem.crafting_recipe_catalog')
local powderRecipes, infos = {}, {}
local function info(id)
    id=string.lower(id)
    infos[id] = infos[id] or {id=id, name=id, icon='fixture.dds', value=1}
    return infos[id]
end
for _, recipe in ipairs(catalog.smelting) do
    assert(recipe.profession == 'smelting' and recipe.skillRequirement == 0)
    info(recipe.resultId)
    for _, ingredient in ipairs(recipe.ingredients) do info(ingredient.recordId) end
    if recipe.operation == 'gemGrinding' then
        assert(not powderRecipes[recipe.ingredients[1].recordId])
        powderRecipes[recipe.ingredients[1].recordId] = recipe
    end
end
for _, powder in ipairs(powders) do
    local recipe = assert(powderRecipes[powder.inputId])
    assert(recipe.resultCount == cfg.yield and recipe.craftingTime == cfg.craftingTime)
    assert(#recipe.ingredients == 1 and recipe.ingredients[1].recordId == powder.inputId)
    assert(recipe.ingredients[1].count == 1 and recipe.knowledge == nil and recipe.perkKey == nil)
    assert(powder.inputId ~= 't_ingmine_moonstonedae_01' and not powder.inputId:find('cursed',1,true))
end
for _, recipe in ipairs(catalog.smithing) do
    info(recipe.resultId)
    for _, ingredient in ipairs(recipe.ingredients) do info(ingredient.recordId) end
end

local F = {requests={}, replies={}, xp=0, skill=0, allowSmithing=false, hammerChecks=0,messages={}}
local player = {inv={objects={}}, id='player'}
function player:isValid() return true end
local processingUi
function player:sendEvent(name, data)
    F.replies[#F.replies+1] = {name=name, data=data}
    if name == 'RequiemSmithingCraftResult' and processingUi then processingUi.onCraftResult(data) end
end
local objectSerial = 0
local function makeObject(id, count)
    id=string.lower(id)
    objectSerial=objectSerial+1
    local object = {id='object:'..objectSerial, recordId=id, count=count}
    function object:isValid() return self.count > 0 end
    function object:remove(n)
        n=n or self.count
        assert(self.count >= n, 'fixture over-removal')
        self.count=self.count-n
    end
    function object:moveInto(destination)
        if F.failMove == self.recordId then error('fixture move failure') end
        local inventory=destination.inv or destination
        inventory.objects[#inventory.objects+1]=self
    end
    return object
end
local function inventory()
    local inv = {objects={}}
    function inv:countOf(id)
        id=string.lower(id)
        local n=0
        for _, object in ipairs(self.objects) do if object.recordId==id then n=n+object.count end end
        return n
    end
    function inv:findAll(id)
        id=string.lower(id)
        local out={}
        for _, object in ipairs(self.objects) do
            if object.recordId==id and object.count>0 then out[#out+1]=object end
        end
        return out
    end
    return inv
end
local function seed(id, count) player.inv.objects[#player.inv.objects+1]=makeObject(id,count) end
local function L(key, params)
    local value=key
    for k,v in pairs(params or {}) do value=value..' '..k..'='..tostring(v) end
    return value
end
local core = {l10n=function() return L end,
    sendGlobalEvent=function(name,data) F.requests[#F.requests+1]={name=name,data=data} end}
local ui = {screenSize=function()return {x=1600,y=900}end,TYPE={Text='Text',Flex='Flex'},ALIGNMENT={Center='Center',Start='Start',End='End'},
    texture=function(v)return v end,content=function(t)return setmetatable(t,{__index={add=table.insert}})end,showMessage=function(message,options)
        F.messages[#F.messages+1]={text=message,options=options}
    end}
function ui.create(layout)
    local element={layout=layout}
    function element:update() F.layout=self.layout end
    function element:destroy() if F.layout==self.layout then F.layout=nil end end
    F.layout=layout
    return element
end
local function visit(value, predicate)
    if type(value) ~= 'table' then return end
    if predicate(value) then return value end
    for _, child in ipairs(value.content or {}) do
        local found=visit(child,predicate)
        if found then return found end
    end
end
-- The workbench publishes craft/close actions to the screen-level action strip.
local actions = {}
local function action(label)
    for _, entry in ipairs(actions) do
        if entry.label == label and entry.enabled ~= false then return entry.run end
    end
end
local keyboardMenus={}
local function registerKeyboardMenu(owner,isOpen,expectedMode)
    for _,entry in ipairs(keyboardMenus) do
        if entry.owner==owner then entry.isOpen=isOpen;entry.mode=expectedMode or 'Interface';return end
    end
    keyboardMenus[#keyboardMenus+1]={owner=owner,isOpen=isOpen,mode=expectedMode or 'Interface'}
end
local function unregisterKeyboardMenu(owner)
    for index=#keyboardMenus,1,-1 do
        if keyboardMenus[index].owner==owner then table.remove(keyboardMenus,index) end
    end
end
local itemPicker = {readingHeight=function(_,_,height) return height end,disabledTextColor='gray',hideTooltip=function() end,
    cleanDisplayText=tostring,
    rightToolLayout=function(viewport) return {viewport=viewport,mainWidth=706,sideWidth=360,mainX=300,sideX=1200,availableHeight=viewport.y-32} end,
    sectionTabs=function(opts) return {tabs=opts} end,
    registerKeyboardMenu=registerKeyboardMenu,unregisterKeyboardMenu=unregisterKeyboardMenu,
    keyboardAllowed=function(owner)
        for index=#keyboardMenus,1,-1 do
            if keyboardMenus[index].isOpen()~=true then table.remove(keyboardMenus,index) end
        end
        local top=keyboardMenus[#keyboardMenus]
        return top~=nil and top.owner==owner and top.mode=='Interface'
    end,
    recordInfo=function(id) return infos[string.lower(id)] end,
    recordTooltipSpec=function(id, opts) return {recordId=id,title=opts and opts.title} end,
    itemRow=function(opts) return {row=opts,events=opts.onClick and {mouseClick=opts.onClick} or nil} end,
    area=function(content) return {content=content} end,
    fixedWindow=function(content,width,height) return {content=ui.content(content),props={size={x=width,y=height}}} end,
    resultCard=function(spec, opts) return {result=spec,resultOptions=opts} end,
    verticalScrollbar=function(opts) return {scrollbar=opts} end,
    wheelOffset=function(offset,maxOffset,vertical) return math.max(0,math.min(maxOffset,offset-vertical)) end}
local hammer={recordId='fixture_hammer',record={name='Fixture hammer'},count=1,
    item={id='fixture-hammer-copy'},condition=3,maxCondition=10}
local smithingTools={
    inventoryHammers=function() F.hammerChecks=F.hammerChecks+1; return {hammer} end,
    select=function(list) return list[1] end,cycle=function(list) return list[1] end,
    qualifies=function() return F.hammerAllowed~=false,{recordId=hammer.recordId,quality=0} end,
    hasSelectedHammer=function() return true end,
    prepareUse=function(actor,recordId,quality,item)
        assert(item==hammer.item and recordId==hammer.recordId,'UI lost its selected concrete hammer')
        return {cost=0}
    end}
local types={Actor={inventory=function(actor) return actor.inv end},NPC={stats={skills={
    armorer=function() return {base=F.skill} end}}},Item={},Repair={},
    Weapon={TYPE={LongBladeTwoHand=1,BluntTwoClose=2,BluntTwoWide=3,SpearTwoWide=4,
        AxeTwoHand=5,ShortBladeOneHand=6,MarksmanThrown=7,Arrow=8,Bolt=9},record=function() end},
    Armor={TYPE={Helmet=1,LPauldron=2,RPauldron=3,LGauntlet=4,RGauntlet=5,LBracer=6,
        RBracer=7,Boots=8,Cuirass=9},record=function() end}}
local I={MWUI={templates={textHeader={},textNormal={}}},
    UI={addMode=function() end,removeMode=function() end,getMode=function() return 'Interface' end},
    RequiemLeveling={getSkillBase=function() return F.skill end,
        getSkillProgress=function() return {learningMultiplier=2} end,
        addSkillXp=function(skill,xp) assert(skill=='armorer'); F.xp=F.xp+xp end},
    RequiemPerks={isActive=function() return F.allowSmithing end,
        hasSmithingKnowledge=function() return F.allowSmithing end}}
local section={getCopy=function()end,set=function() end,get=function() end}
local world={activeActors={},players={}}
function world.createObject(id,count)
    id=string.lower(id)
    if F.failCreate==id then error('fixture create failure') end
    assert(infos[id], 'unknown fixture record '..tostring(id))
    return makeObject(id,count)
end
local modules={['openmw.core']=core,['openmw.interfaces']=I,['openmw.self']=player,
    ['openmw.types']=types,['openmw.ui']=ui,['openmw.world']=world,
    ['openmw.async']={callback=function(_,fn) return fn end},
    ['openmw.util']={color={rgb=function()end},vector2=function(x,y) return {x=x,y=y} end},
    ['openmw.storage']={globalSection=function() return section end,playerSection=function() return section end},
    ['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end},
    ['scripts.Requiem.loadout_action_hints']={newMenu=function()
        return {update=function(_,entries) actions=entries; return 0 end,
            destroy=function() actions={} end,onFrame=function() end}
    end},
    ['scripts.Requiem.item_picker_ui']=itemPicker,
    ['scripts.Requiem.smithing_tools']=smithingTools,
    ['scripts.Requiem.equipment_stats']={materialKey=function() return 'basic' end},
    ['scripts.Requiem.ui_style']={},
    ['scripts.Requiem.service_pricing']={smithingCraftValue=function(_,n) return n end,
        serviceCost=function(value) return value end}}
for key,value in pairs(modules) do package.loaded[key]=value end
local smithingXp=require('scripts.Requiem.smithing_xp')
processingUi=dofile('scripts/Requiem/smithing_crafting_ui.lua')
local authority=dofile('scripts/Requiem/smithing_upgrade_global.lua')
local function reset()
    processingUi.close()
    player.inv=inventory()
    F.requests={};F.replies={};F.messages={};F.failMove=nil;F.failCreate=nil
    F.skill=0;F.allowSmithing=false;F.hammerChecks=0;F.hammerAllowed=true
end
local function flush()
    local requests=F.requests;F.requests={}
    for _, request in ipairs(requests) do
        local handler=authority.eventHandlers[request.name]
        if handler then handler(request.data) end
    end
end
local function clickCraft()
    processingUi.update(0);processingUi.update(0)
    local craft=assert(action('SmithingCraftButton'),'no actionable craft button')
    craft()
    return craft
end
local grindingCases = {}
for _, powder in ipairs(powders) do
    for _, inputId in ipairs({powder.inputId, powder.flawlessId}) do
        local title = powder.resultId
        if inputId == powder.flawlessId then title = title .. ' (' .. inputId .. ')' end
        table.insert(grindingCases, {inputId=inputId, resultId=powder.resultId, title=title})
    end
end
for _, powder in ipairs(grindingCases) do
    reset();seed(powder.inputId,1)
    local xp=F.xp
    processingUi.open('Requiem Smelting');processingUi.update(0);processingUi.update(0)
    assert(visit(F.layout,function(node)
        return node.row and node.row.selected and node.row.rightText=='x4'
            and node.row.title==powder.title and node.row.available==true
    end),'powder count missing from selected UI row')
    assert(visit(F.layout,function(node)
        return node.name=='smithingResultPreview' and node.result.title==powder.resultId..' ×4'
            and node.resultOptions.available==true
    end),'powder batch count missing from result card')
    assert(visit(F.layout,function(node)
        return node.row and node.row.detail and node.row.detail:find('SmithingProcessingRequirements',1,true)
    end),'processing UI displays a skill requirement')
    local craft=clickCraft()
    craft() -- rapid second click before GLOBAL acknowledgment
    assert(#F.requests==1,'pending UI sent duplicate material requests')
    assert(F.requests[1].data.resultCount==4 and #F.requests[1].data.ingredients==1)
    assert(visit(F.layout,function(node)
        return node.row and node.row.selected and node.row.available==false
    end),'pending selected recipe still shows available')
    assert(visit(F.layout,function(node)
        return node.name=='smithingResultPreview' and node.result.title==powder.resultId..' ×4'
            and node.resultOptions.available==false
    end),'pending result preview still shows available')
    assert(#F.messages==0,'Craft reported success before the authoritative result')
    flush()
    assert(#F.messages==1 and F.layout and F.messages[1].options.showInDialogue==false,
        'Craft must immediately use native notifications even while its menu is open')
    assert(F.messages[1].text:find('SmithingCraftCreated',1,true) and F.messages[1].text:find('count=4',1,true))
    assert(player.inv:countOf(powder.inputId)==0 and player.inv:countOf(powder.resultId)==4)
    assert(F.xp==xp and F.hammerChecks==0,'resource processing awarded XP or checked a hammer')
    local reply=F.replies[#F.replies].data
    assert(reply.ok==true)
    assert(visit(F.layout,function(node)
        return node.name=='smithingResultPreview' and node.result.title==powder.resultId..' ×4'
            and node.resultOptions.available==false
    end),'result preview stayed visually available after consuming its final gem')
    processingUi.onCraftResult(reply) -- late duplicate ACK cannot grant XP/items/messages
    assert(#F.messages==1,'Duplicate ACK repeated the result notification')
    assert(F.xp==xp and player.inv:countOf(powder.resultId)==4)
    processingUi.close();processingUi.open('smelting');processingUi.update(0);processingUi.update(0)
    assert(not action('SmithingCraftButton'),'consumed final gem still actionable')
    assert(visit(F.layout,function(node)
        return node.row and node.row.selected and node.row.available==false
    end),'selected recipe stayed visually available after consuming its final gem')
    assert(visit(F.layout,function(node)
        return node.name=='smithingResultPreview' and node.resultOptions.available==false
    end),'reopened unavailable result preview lost its availability state')
    local saved=authority.engineHandlers.onSave()
    authority.engineHandlers.onLoad(saved)
    assert(player.inv:countOf(powder.resultId)==4,'current load replayed processing output')
end
report('PASS: all 24 actual catalog/UI→GLOBAL recipes at Armorer0/no perks/no hammer; consume1→4, UI×4, pending/lateACK dedup, finalcopy/reopen and current-load no replay; zero Smithing XP')

local powder=powders[1]
local recipe=powderRecipes[powder.inputId]
for _, failure in ipairs({'missing','create','move'}) do
    reset()
    local xp=F.xp
    if failure~='missing' then seed(powder.inputId,1) end
    if failure=='create' then F.failCreate=powder.resultId end
    if failure=='move' then F.failMove=powder.resultId end
    if failure=='missing' then
        authority.eventHandlers.RequiemSmithingCraftRequest({actor=player,token=99,
            resultId=recipe.resultId,resultCount=recipe.resultCount,ingredients=recipe.ingredients,
            profession=recipe.profession,requiredToolQuality=0})
    else
        processingUi.open('smelting');clickCraft();flush()
    end
    local reply=assert(F.replies[#F.replies]).data
    assert(reply.ok==false)
    if failure~='missing' then
        assert(#F.messages==1 and F.layout and F.messages[1].text=='SmithingCraftTransactionFailed'
            and F.messages[1].options.showInDialogue==false,'Failed craft did not show its native notification')
    end
    assert(reply.reason==(failure=='missing' and 'missing_material'
        or failure=='create' and 'result_create_failed' or 'result_move_failed'))
    assert(player.inv:countOf(powder.inputId)==(failure=='missing' and 0 or 1))
    assert(player.inv:countOf(powder.resultId)==0 and F.xp==xp)
end
reset();seed(powder.inputId,1);seed(powder.inputId,1)
processingUi.open('smelting');clickCraft();flush()
assert(visit(F.layout,function(node)
    return node.row and node.row.selected and node.row.title==powder.resultId
        and node.row.available==true
end),'recipe availability did not recover after acknowledgment with remaining materials')
assert(visit(F.layout,function(node)
    return node.name=='smithingResultPreview' and node.result.title==powder.resultId..' ×4'
        and node.resultOptions.available==true
end),'result availability did not recover after acknowledgment with remaining materials')
clickCraft();flush()
assert(player.inv:countOf(powder.inputId)==0 and player.inv:countOf(powder.resultId)==8,
    'separate input stacks must produce exactly two batches')
assert(#F.messages==2 and F.messages[1].text==F.messages[2].text
    and F.messages[2].text:find('count=4',1,true),'Each notification must describe its own batch, without accumulation')
report('PASS: actual GLOBAL missing-input rejection and create/move exact refund; separate input stacks consume2→8')

-- A matching saved service receipt must notify over the still-open menu, with
-- this operation's count/payment. Unrelated or repeated replies stay silent.
reset()
local serviceXp=F.xp
for index,case in ipairs({
    {ok=true,serviceCost=7}, {ok=true,serviceCost=2},
    {reason='not-enough-gold',key='NpcServiceNotEnoughGold'},
    {reason='missing_tool',key='SmithingToolActionBlocked'},
    {reason='result_create_failed',key='SmithingCraftTransactionFailed'},
})do
    local token=9000+index
    processingUi.loadState({requestSerial=token,pendingRecipe={token=token,recipe=recipe,serviceMode=true}})
    processingUi.open('smelting',nil,{serviceMode=true,serviceActor={}})
    processingUi.onCraftResult({token=token+1,ok=true})
    assert(#F.messages==index-1,'Foreign result produced a notification')
    local reply={token=token,ok=case.ok,reason=case.reason,serviceCost=case.serviceCost}
    processingUi.onCraftResult(reply)
    local notice=assert(F.messages[index])
    assert(F.layout and notice.options.showInDialogue==false,'Service message was routed into underlying Dialogue')
    if case.ok then
        assert(notice.text:find('count=4',1,true) and notice.text:find('cost='..case.serviceCost,1,true),
            'Service notification accumulated another operation')
    else assert(notice.text==case.key,'Service failure showed the wrong localized message') end
    processingUi.onCraftResult(reply)
    assert(#F.messages==index,'Service result notification was repeated')
end
assert(F.xp==serviceXp,'Service receipt granted personal Smithing XP')
report('PASS: native per-operation success/failure notifications while menu is open, forced out of Dialogue; exact service cost and no foreign/duplicate reply notices')

reset()
local smelt=catalog.smelting[1]
for _, ingredient in ipairs(smelt.ingredients) do seed(ingredient.recordId,ingredient.count) end
local beforeSmelt=F.xp
processingUi.open('smelting');clickCraft();flush()
assert(player.inv:countOf(smelt.resultId)==smelt.resultCount and F.xp==beforeSmelt
    and F.hammerChecks==0,'ordinary smelting must also be ungated and grant no XP')
reset()
seed('t_ingmine_orecopper_01',2)
local copperXP=F.xp
processingUi.open('smelting');clickCraft();flush()
assert(player.inv:countOf('t_ingmine_orecopper_01')==0 and player.inv:countOf('rq_ingot_copper_01')==1)
assert(F.xp==copperXP and F.hammerChecks==0)
report('PASS: copper ore to ingot via forge UI and GLOBAL')
report('PASS: actual existing ore→ingot recipe at Armorer0 with no perk/tool or XP')

reset();F.skill=1000;F.allowSmithing=true
local smith=catalog.smithing[1]
info(smith.resultId).name='000 chosen smithing result'
local function selectSmithing()
    for _, ingredient in ipairs(smith.ingredients) do seed(ingredient.recordId,ingredient.count) end
    processingUi.open('smithing');processingUi.update(0);processingUi.update(0)
    for _=1,40 do
        if visit(F.layout,function(node) return node.row and node.row.selected
            and node.row.title==infos[smith.resultId].name end) then break end
        local tabs=assert(visit(F.layout,function(node)return node.tabs end),'cannot reach smithing material').tabs
        local active=1
        for index,tab in ipairs(tabs.tabs)do if tab.id==tabs.active then active=index;break end end
        tabs.onSelect(tabs.tabs[active%#tabs.tabs+1].id)
    end
    assert(visit(F.layout,function(node) return node.row and node.row.selected
        and node.row.title==infos[smith.resultId].name end),'smithing fixture was not selected')
end
selectSmithing()
local before=F.xp
clickCraft();flush()
local expected=smithingXp.breakdown(smith.resultId,'crafting',{
    complexity=smith.complexity=='normal' and 'ordinary' or smith.complexity,
    material=smith.material}).xp*2
assert(expected>0 and math.abs((F.xp-before)-expected)<1e-9,'ordinary crafting XP regression')
assert(player.inv:countOf(smith.resultId)==smith.resultCount and F.hammerChecks>0)
reset();F.skill=1000;F.allowSmithing=true;selectSmithing()
local beforeLoadXp=F.xp
clickCraft()
local waiting=processingUi.saveState()
assert(waiting.pendingRecipe and waiting.pendingRecipe.recipe.resultId==smith.resultId)
processingUi.loadState(waiting)
assert(not processingUi.isOpen(),'Loading an in-flight receipt must not reopen crafting windows')
flush()
assert(math.abs(F.xp-beforeLoadXp-expected)<1e-9 and player.inv:countOf(smith.resultId)==smith.resultCount)
assert(processingUi.saveState().pendingRecipe==nil and not processingUi.isOpen())
report('PASS: current crafting receipt survives UI close/load and awards output/XP once without reopening windows')
reset();F.skill=1000
processingUi.open('smithing')
assert(not action('SmithingCraftButton'),'ordinary crafting bypassed perk/book gate')
reset();F.allowSmithing=true
assert(smith.skillRequirement>0)
selectSmithing()
assert(not action('SmithingCraftButton'),'ordinary crafting bypassed skill gate')
reset();F.allowSmithing=true;F.skill=1000;F.hammerAllowed=false
selectSmithing()
assert(not action('SmithingCraftButton'),'ordinary crafting bypassed hammer gate')
report('PASS: actual ordinary smithing UI/GLOBAL retains skill/perk/tool gates and unchanged positive XP')

-- Optional OAAB absence must hide only missing powder recipes, preserving the
-- existing ordinary processing catalog and all four base-game powders.
for _, missing in ipairs({'input','result'}) do
    reset()
    local absent={}
    for _, row in ipairs(powders) do
        if row.inputId:sub(1,3)=='ab_' then
            local id=missing=='input' and row.inputId or row.resultId
            absent[id]=infos[id];infos[id]=nil
            if missing=='input' then
                absent[row.flawlessId]=infos[row.flawlessId];infos[row.flawlessId]=nil
            end
        end
    end
    processingUi.open('smelting')
    processingUi.update(0);processingUi.update(0) -- acquire the real Interface host before wheel input
    local shown={}
    for _=1,30 do
        local function collect(node)
            if node.row and node.row.tooltipKey and node.row.tooltipKey:find('craft-result-list|',1,true) then
                shown[node.row.tooltipSpec().recordId]=true
            end
            return false
        end
        visit(F.layout,collect)
        processingUi.onMouseWheel(-1,0)
    end
    local base,oaab=0,0
    for _, row in ipairs(powders) do
        if shown[row.resultId] then
            if row.inputId:sub(1,3)=='ab_' then oaab=oaab+1 else base=base+1 end
        end
    end
    assert(base==7 and oaab==0,'missing optional '..missing..' must hide exactly 5 OAAB powder recipes')
    for _, row in ipairs(catalog.smelting) do
        if row.operation~='gemGrinding' then assert(shown[row.resultId],'ordinary processing recipe disappeared') end
    end
    for id,record in pairs(absent) do infos[id]=record end
end
report('PASS: actual native UI hides 5 OAAB recipes when input or output absent, preserves the seven Morrowind/TD powders and original ore recipes')

local preview,finalize,professions
professions={}
I.CraftingFramework={registerProfession=function(p) professions[p.name]=p end,
    registerExpModifier=function(p) preview=p.func end,
    unregisterExpModifier=function() end,
    registerFinalizeCraftModifier=function(p) finalize=p.func end,
    unregisterFinalizeCraftModifier=function() end}
local cfRecipes=dofile('CF_recipes/requiem_vertical_slice.lua')
local cfPowders=0
for _, row in ipairs(cfRecipes) do
    local native=powderRecipes[row.ingredients[1].id]
    if native then
        cfPowders=cfPowders+1
        assert(row.id=='!'..native.resultId and row.profession=='Requiem Smelting' and row.count==native.resultCount)
        assert(row.experience==0 and #row.ingredients==1
            and row.ingredients[1].id==native.ingredients[1].recordId and row.ingredients[1].count==1)
        assert(row.hidden==nil and row.level==1,'CF minimum1 must have no perk/book gate')
    end
end
assert(cfPowders==24 and professions['Requiem Smelting'])
for _, key in ipairs({'openmw.camera','openmw.input','openmw.nearby',
    'scripts.Requiem.context_ui','scripts.Requiem.smithing_upgrade_rules',
    'scripts.Requiem.smithing_upgrade_cache','scripts.Requiem.guard_common'}) do package.loaded[key]={} end
package.loaded['scripts.Requiem.crafting_tooltips']={register=function() end}
package.loaded['scripts.Requiem.smithing_crafting_ui']=processingUi
local smithingHost=dofile('scripts/Requiem/smithing_upgrade.lua')
smithingHost.engineHandlers.onInit()
assert(preview and finalize,'actual optional CF XP hooks not registered')
for _, row in ipairs(cfRecipes) do
    if row.profession=='Requiem Smelting' then
        local xp=F.xp
        local previewContext={}
        preview(row,previewContext)
        assert(previewContext.modified.armorer==0,'CF processing preview leaks XP')
        local context={modified={resultId=row.id:sub(2),expBySkill={armorer=999}}}
        finalize(row,context);finalize(row,context)
        assert(F.xp==xp and next(context.modified.expBySkill)==nil,'CF processing granted XP')
    end
end
local ordinary
for _, row in ipairs(cfRecipes) do if row.profession=='Requiem Smithing' then ordinary=row;break end end
assert(ordinary)
local xp=F.xp
local context={modified={resultId=ordinary.id:sub(2),expBySkill={armorer=999}}}
finalize(ordinary,context)
assert(F.xp>xp and context.requiemSmithingXpAwarded==true and next(context.modified.expBySkill)==nil)
local awarded=F.xp
finalize(ordinary,context)
assert(F.xp==awarded,'optional CF ordinary smithing double-awarded XP')
report('PASS: actual optional CF 24 shared powder recipes, zero processing preview/finalize XP, ordinary Smithing positive XP and finalize dedup')

cfg.enabled=false
package.loaded['scripts.Requiem.crafting_recipe_catalog']=nil
local disabled=require('scripts.Requiem.crafting_recipe_catalog')
assert(#disabled.smelting==10,'disabled powders altered the 10 resource processing recipes')
cfg.enabled=true
package.loaded['scripts.Requiem.crafting_recipe_catalog']=nil
report('PASS: centralized enabled switch excludes 24 grinding recipes and retains 10 resource processing recipes')
