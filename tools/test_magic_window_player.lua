-- Actual personal Magic controller with native data and shared view/lease mocked.
local actor, book, held = {}, {}, {id='42', recordId='scroll', count=3}
local function rec(id, kind, school) return {id=id, name=id, type=kind, cost=11,
    effects={{id='effect',effect={school=school,icon='icon.dds'}}}} end
local cloak=rec('cloak',1,'restoration')
local power=rec('racial',5,'illusion')
local passive=rec('passive',2,'alteration')
local known={cloak,power,passive}
setmetatable(known,{__index=function(t,k)
    if k=='canUsePower' then return function()return false end end
    for _,s in ipairs(t)do if s.id==k then return s end end
end})
held.isValid=function()return true end
held.type={record=function()return {name='Scroll',icon='scroll.dds',enchant='scrollEn'}end}
local wand={id='43',recordId='wand',count=1,isValid=held.isValid,
    type={record=function()return {name='Wand',enchant='wandEn'}end}}
local items={held,wand}
local chosenItem, chosenSpell
actor.spells=function()return known end
actor.getSelectedSpell=function()return chosenSpell end
actor.getSelectedEnchantedItem=function()return chosenItem end
actor.setSelectedSpell=function(_,s)chosenSpell=s;chosenItem=nil end
actor.setSelectedEnchantedItem=function(_,i)chosenItem=i;chosenSpell=nil end
local aggregate={{id='fortify',affectedSkill='blade',magnitude=4,magnitudeBase=4,magnitudeModifier=0},
    {id='fortifyattack',magnitude=10007,magnitudeBase=10000,magnitudeModifier=7}}
local active={}
actor.activeEffects=function()return aggregate end
actor.activeSpells=function()return active end
local function loc(_,_)return function(k,params)
    if params and params.source then return 'Source: '..params.source end
    if params and params.value then return (params.name or k)..' '..params.value end
    return params and params.amount and params.amount..'/s' or k
end end
package.loaded['openmw.core']={l10n=loc,magic={SPELL_TYPE={Spell=1,Power=5},
    spells={records={cloak=cloak}},
    enchantments={records={scrollEn={effects={}},wandEn={effects={}}}},effects={records={fortifyattack={name='Attack',hasMagnitude=true},fortify={name='Fortify',hasMagnitude=true,school='restoration'}}}},
    stats={Skill={records={blade={name='Blades'}}}}}
package.loaded['openmw.types']={Actor=actor, Potion={records={brew={},resistbrew={}}}, Ingredient={records={bread={name='Rye bread'}}},
    Book={records={}},Player={getBirthSign=function()return 'lover'end,birthSigns={records={lover={name='Lover',spells={'love'}}}}}}
package.loaded['openmw.self']={object={}}
package.loaded['openmw.interfaces']={RequiemCombatAccuracy={getBreakdown=function()
    return {appliedFortifyAttack=10000,appliedSanctuary=0,appliedDodgeSanctuary=0} end},
    RequiemFoodEffects={getSourceId=function()return 'bread' end}}
package.loaded['scripts.Requiem.magic_window_extender_integration']={interface={getSpellFields=function(id)
    if id=='cloak' then return {{text='live cost'}}end end,selectableItems=function()return items end,
    getListCost=function(record)assert(record.id=='cloak');return 7.25,true end,
    getItemDescription=function()return 'scroll cost'end}}
package.loaded['scripts.Requiem.spell_presentation']={get=function(id)
    if id=='cloak'then return {school='destruction',rank='adept'}end end}
package.loaded['scripts.Requiem.inventory_enchantment_presentation']={effectText=function(e)return e.id..' '..tostring(e.magnitudeMin) end}
package.loaded['scripts.Requiem.channel_scroll_rules']={byRecord=function(id)
    if id=='scroll' then return {school='mysticism'} end
end}
package.loaded['scripts.Requiem.channel_item_profiles']={forItem=function(item)
    if item==wand then return {school='destruction'} end
end, descriptionParams=function(_,item) assert(item==wand);return {charge=12,maxCharge=20} end}
local quoteReads=0
local itemQuote={current=12.5,maximum=20,cost=3,text='12.5 / 20'}
package.loaded['scripts.Requiem.item_charge_presentation']={forItem=function(item)
    assert(item==wand,'Only a finite charged item should request an inventory charge quote')
    quoteReads=quoteReads+1
    return itemQuote
end}
local spec
package.loaded['scripts.Requiem.loadout_window_view']={new=function(s)spec=s;return {}end}
package.loaded['scripts.Requiem.loadout_window_host']={new=function(id)
    assert(id=='Magic');local noop=function()end
    return {reset=noop,open=noop,close=noop,isOpen=function()return true end,onFrame=noop,onKeyPress=noop,onMouseWheel=noop}
end}
local owner=dofile('scripts/Requiem/magic_window_player.lua');owner.engineHandlers.onInit()
assert(spec.inventoryRows==true,'Magic must use the same row/icon metrics as Inventory')
assert(spec.rememberTab==true,'Personal Magic must retain its tab in memory')
local favorite=owner.interface.getCustomSpell('cloak')
assert(favorite.name==cloak.name and favorite.effects==cloak.effects and not owner.interface.getCustomSpell('absent'))
assert(#spec.rows('all')==2 and #spec.rows('restoration')==0 and #spec.rows('mysticism')==0)
for _,tab in ipairs(spec.tabs) do
    assert((spec.tabAvailability()[tab.id]==true)==(#spec.rows(tab.id)>0),'availability for '..tab.id)
end
local c=spec.rows('destruction')[1];local p=spec.rows('powers')[1];local i=spec.rows('magicItems')[1]
do
    local art=require('scripts.Requiem.magic_icon_catalog')
    local itemTypes=package.loaded['openmw.types']
    local bookType,recordId,record=itemTypes.Book,held.recordId,held.type.record
    itemTypes.Book=held.type;held.recordId='requiem_scroll_fireball'
    held.type.record=function()return {name='Scroll',isScroll=true,enchant='scrollEn',icon=art.scrolls[held.recordId]}end
    local row=spec.rows('magicItems')[1]
    assert(row.icon=='icons/requiem/scroll_base.png' and row.effectIcons[1]==art.scrollGlyphs[held.recordId])
    assert(row.effectIcons.reservedSlots==1)
    itemTypes.Book,held.recordId,held.type.record=bookType,recordId,record
end
assert(c.icon=='icon.dds')
local card=require('scripts.Requiem.spell_buying_description')
local entry={id=cloak.id,meta={school='destruction',rank='adept'}}
assert(c.detail()==card.text(entry,owner.interface,loc()))
cloak.effects={{effect={school='destruction',icon=''}},{effect={icon='next.dds'}}}
assert(spec.rows('destruction')[1].icon=='next.dds')
cloak.effects={}
assert(spec.rows('destruction')[1].icon==require('scripts.Requiem.magic_icons').school('destruction'))
assert(c.detail()=='live cost' and p.detail():find('PowerSpent',1,true) and i.detail()=='scroll cost')
assert(c.cells.rank==50 and c.cellText.rank=='MagicRankAdept' and c.cells.cost==7.25 and c.cellText.cost=='7.25/s')
assert(c.cells.school=='SpellSchooldestruction' and p.cells.status==0 and not p.cells.cost)
assert(not i.cells.count and not i.cells.charge and i.name=='Scroll x 3' and i.sortName=='Scroll')
held.count=1;assert(spec.rows('magicItems')[1].name=='Scroll');held.count=3
local w=spec.rows('magicItems')[2]
assert(w.name=='Wand' and w.cells.charge==12 and w.cellText.charge=='12 / 20')
assert(w.charge()==itemQuote and quoteReads==1,'Magic uses the same exact charge/cost quote as Inventory')
itemQuote={current=0,maximum=20,cost=3,text='0 / 20'}
assert(w.charge()==itemQuote and quoteReads==2,'A depleted magic item retains its live zero-charge bar')
assert(i.charge()==nil and not c.charge and not p.charge and quoteReads==2,
    'Scrolls, spells and powers must not gain rechargeable-item bars')
wand.count=0;assert(w.charge()==nil and quoteReads==2);wand.count=1
assert(#spec.actions(i)==2 and #spec.actions(w)==2)
assert(spec.tabs[#spec.tabs].id=='effects')
local cols=spec.columns('effects')
assert(#cols==3 and cols[2].id=='remaining' and cols[3].id=='source')
local function src(id,name,remaining)
    return {id=id,name=name,activeSpellId='instance'..id,temporary=remaining~=nil,
        effects={{id='fortifyattack',index=0,durationLeft=remaining,magnitudeThisFrame=7}}}
end
active={src('cloak','Cloak',12.3),src('brew','Potion A',7),src('love','Love'),src('rq_food_flour_raw','Flour',125),
    src('amulet','Amulet')}
active[5].fromEquipment=true
local byId={}
for _,row in ipairs(spec.rows('effects')) do byId[row.id]=row end
local timed=byId['effect:instancecloak:0']
assert(timed.tint==nil,'beneficial effects must retain their ordinary presentation')
assert(timed.cells.source=='Spell' and timed.detail:find('Source: Spell\nCloak\n',1,true) and timed.cellText.remaining=='0:13' and timed.cells.remaining==13)
assert(byId['effect:instancebrew:0'].cells.source=='Potion' and byId['effect:instancebrew:0'].detail:find('Potion A',1,true))
assert(byId['effect:instancelove:0'].cellText.remaining=='Permanent' and byId['effect:instancelove:0'].cells.source=='Birthsign' and byId['effect:instancelove:0'].detail:find('Lover',1,true))
assert(byId['effect:instancerq_food_flour_raw:0'].cells.source=='Food' and byId['effect:instancerq_food_flour_raw:0'].detail:find('Rye bread',1,true))
assert(byId['effect:instanceamulet:0'].cells.source=='EnchantedItem' and byId['effect:instanceamulet:0'].detail:find('Amulet',1,true) and not byId['aggregate:fortifyattack:'])
assert(byId['aggregate:fortify:blade'].name=='Fortify (Blades)' and not spec.toggleFavorite(timed))
active={};aggregate[2].magnitudeModifier=0;aggregate[2].magnitude=10000
assert(#spec.rows('effects')==1)
local original=aggregate
aggregate={aggregate[2]}
assert(not spec.tabAvailability().effects)
local interfaces=package.loaded['openmw.interfaces']
interfaces.RequiemElementalControl={getActiveStatuses=function()
    return {{kind='burning',key='burning',nameKey='ElementalBurningName',iconId='firedamage',spellId='cloak',remaining=2.3,duration=3}}
end}
assert(spec.tabAvailability().effects)
local burn=spec.rows('effects')[1]
assert(burn.id=='scripted:burning' and burn.name=='ElementalBurningName' and burn.cellText.remaining=='0:03')
assert(burn.detail:find(cloak.name,1,true) and burn.icon==require('scripts.Requiem.magic_icons').activeEffect({id='firedamage'}))
assert(burn.tint==require('scripts.Requiem.magic_effect_presentation').adverseColor)
interfaces.RequiemElementalControl=nil
local accuracy=package.loaded['openmw.interfaces'].RequiemCombatAccuracy
accuracy.getBreakdown=function()return {appliedFortifyAttack=-100000,appliedSanctuary=0,appliedDodgeSanctuary=20000}end
aggregate={{id='fortifyattack',magnitudeBase=-100000,magnitudeModifier=0,magnitude=0}}
assert(not spec.tabAvailability().effects)
local first=src('cloak','Cloak',4.1)
local second=src('cloak','Cloak',19)
second.activeSpellId='second-cast'
active={first,second}
local concurrent=spec.rows('effects')
assert(#concurrent==2 and concurrent[1].id~=concurrent[2].id)
local times={}
for _,row in ipairs(concurrent) do times[row.cellText.remaining]=true end
assert(times['0:05'] and times['0:19'])
-- Reproduce both potions with racial fire resistance and an independent direct frost bonus.
local records=package.loaded['openmw.core'].magic.effects.records
local offsets={feather=180,spellabsorption=20,resistfire=20,resistfrost=25,resistshock=25}
package.loaded['openmw.interfaces'].RequiemDerivedAttributes={getPresentationOffsets=function()return offsets end}
local function aggregateEffect(id,base,modifier)
    records[id]={name=id,hasMagnitude=true}
    return {id=id,magnitudeBase=base,magnitudeModifier=modifier,magnitude=base+modifier}
end
aggregate={aggregateEffect('feather',180,0),aggregateEffect('spellabsorption',20,0),aggregateEffect('resistfire',20,75),
    aggregateEffect('resistfrost',31,0),aggregateEffect('resistshock',25,0),aggregateEffect('spent',0,0)}
records.spent.hasMagnitude=false
local function sourceEffect(id,name,effect,remaining)
    local spell=src(id,name,remaining);spell.effects[1].id=effect
    records[effect]=records[effect] or {name=effect,hasMagnitude=true}
    return spell
end
-- Native hostile effects and inert Requiem poison carriers use the HUD policy.
records.paralyze={name='Paralysis',hasMagnitude=false,harmful=true}
records.requiem_poison_paralysis={name='Poison paralysis',hasMagnitude=false,harmful=false}
active={sourceEffect('enemy','Enemy paralysis','paralyze',12),
    sourceEffect('poison','Poison','requiem_poison_paralysis',8)}
for _,row in ipairs(spec.rows('effects')) do
    if row.id:match('^effect:') then assert(row.tint=='bf5542',row.id) end
end
active={sourceEffect('brew','Exclusive Spell Absorption','requiem_spell_absorption',270),
    sourceEffect('resistbrew','Exclusive Resist Magicka','resistmagicka',270),
    sourceEffect('racial','Born of Ash','resistfire'),sourceEffect('rq_itx_light_0130','Intoxication','intox',130)}
local uiRows=spec.rows('effects')
assert(#uiRows==5)
local rowsById={};for _,row in ipairs(uiRows) do rowsById[row.id]=row end
assert(rowsById['effect:instancebrew:0'].cells.source=='Potion' and rowsById['effect:instanceracial:0'])
assert(rowsById['effect:instancerq_itx_light_0130:0'].cells.source=='Alcohol')
assert(rowsById['aggregate:resistfrost:'].detail:find('resistfrost +6',1,true) and rowsById['effect:instanceresistbrew:0'])
active={};aggregate={original[1]}
assert(not spec.activate(nil) and not spec.activate(spec.rows('effects')[1]))
assert(spec.toggleFavorite(c) and spec.toggleFavorite(c))
spec.actions(c)[1].run();assert(chosenSpell==cloak)
assert(spec.activate(i) and chosenItem==held and not chosenSpell)
spec.actions(c)[2].run();spec.actions(p)[2].run();spec.actions(i)[2].run()
assert(spec.toggleFavorite(w) and #spec.rows('favorites')==2)
for _,tab in ipairs(spec.tabs) do
    for _,column in ipairs(spec.columns(tab.id)) do assert(column.id~='count') end
    if tab.id~='magicItems' then
        for _,row in ipairs(spec.rows(tab.id)) do assert(row.kind~='magicItems',tab.id) end
    end
end
local snapshot=owner.interface.getPinned();snapshot.spells.cloak=nil;assert(owner.interface.getPinned().spells.cloak)
spec.actions(p)[3].run();assert(#spec.rows('powers')==0 and #spec.rows('hidden')==1)
local save=owner.engineHandlers.onSave();owner.engineHandlers.onInit();assert(#spec.rows('favorites')==0)
for key in pairs(save) do assert(key=='pinned' or key=='hidden','Magic view state must not enter saves') end
owner.engineHandlers.onLoad(save);assert(#spec.rows('favorites')==1 and #spec.rows('hidden')==1)
assert(owner.interface.getPinned().magicItems[held.id] and owner.interface.getPinned().magicItems[wand.id])
assert(spec.rows('magicItems')[1].marked and spec.rows('magicItems')[2].marked and not save.hidden.magicItems)
spec.actions(spec.rows('hidden')[1])[3].run();assert(#spec.rows('favorites')==2)
items={};chosenItem=nil;assert(not spec.activate(i) and not spec.actions(i)[1].run() and not chosenItem)
table.remove(known,1);chosenSpell=nil;spec.actions(c)[1].run();assert(not chosenSpell,'stale spell selected')
assert(#spec.rows('favorites')==1)
print('PASS: independently owned spell/power/scroll/active-effect views, canonical schools, exact selection, favorites/hide/load and stale actions')
