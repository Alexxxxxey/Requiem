-- Shared source identity and the actual active-effect consumer, without native
-- rendering. Character source-line reconciliation has its own owner/view test.
local identity=require('scripts.Requiem.magic_effect_source')
local types={Potion={records={potion={name='Potion'}}},Ingredient={records={food={name='Meal'}}},Book={records={scroll={}}}}
local core={magic={SPELL_TYPE={Spell=0,Ability=1,Power=2,Curse=3,Disease=4,Blight=5},spells={records={
    ability={type=1},spell={type=0},power={type=2},curse={type=3},disease={type=4}}}}}
local ctx={types=types,core=core,sign={name='The Mage',spells={'sign'}},race={name='Dunmer',spells={'racial'}},
    interfaces={RequiemFoodEffects={getSourceId=function()return 'food'end}}}
for _,entry in ipairs({{'sign','Birthsign','The Mage'},{'racial','Race','Dunmer'},
    {'potion','Potion'},{'scroll','Scroll'},{'food','Ingredient'},{'rq_food_bread','Food','Meal'},
    {'rq_intox_state_1','Alcohol'},{'ability','Ability'},{'spell','Spell'},{'power','Power'},
    {'curse','Curse'},{'disease','Disease'},{'unknown','UnknownSource'}})do
    local kind,name=identity.describe({id=entry[1],name='Native name'},ctx)
    assert(kind==entry[2]and name==(entry[3]or'Native name'),entry[1])
end
local kind,name=identity.describe({id='ench',name='Enchantment',item={type={record=function()return {name='Actual ring'}end}}},ctx)
assert(kind=='EnchantedItem'and name=='Actual ring')

local self={}
local active={
    {id='sign',name='Sign ability',activeSpellId=1,effects={{id='bonus',magnitudeThisFrame=2,index=1}}},
    {id='potion',name='Tonic',activeSpellId=2,temporary=true,effects={{id='bonus',magnitudeThisFrame=4,durationLeft=20,index=1}}},
    {id='rq_itx_strong_1200',name='Intoxication',activeSpellId=4,temporary=true,effects={{id='bonus',durationLeft=1200,index=0}}},
    {id='ench',name='Ring',activeSpellId=3,fromEquipment=true,effects={{id='bonus',magnitudeThisFrame=1,index=1}}},
}
types.Player={getBirthSign=function()return 'born'end,birthSigns={records={born=ctx.sign}}}
types.Actor={activeSpells=function(actor)assert(actor==self);return active end,activeEffects=function()return {}end}
core.magic.effects={records={bonus={name='Bonus',hasMagnitude=true}}}
core.l10n=function()return function(key,params)
    if key=='SourceLine'then return 'Source: '..params.source end
    return key
end end
local modules={['openmw.core']=core,['openmw.types']=types,['openmw.self']=self,['openmw.interfaces']={
    RequiemAlcohol={getState=function()return {remainingSeconds=1198}end}},
    ['scripts.Requiem.equipment_display_effects']={isDisplayId=function() return false end},
    ['scripts.Requiem.magic_effect_source']=identity,
    ['scripts.Requiem.magic_icons']={activeEffect=function()return 'icon'end},
    ['scripts.Requiem.magic_effect_presentation']={isHarmful=function()return false end,
        effectDetail=function(_,summary)return summary end},
    ['scripts.Requiem.inventory_enchantment_presentation']={effectText=function()return 'Effect'end},
    ['scripts.Requiem.scripted_magic_effects']={collect=function()return {},{}end}}
local chunk=assert(loadfile('scripts/Requiem/magic_active_effects.lua'))
setfenv(chunk,setmetatable({require=function(id)return assert(modules[id],id)end},{__index=_G}))
local consumer=chunk();local rows={};consumer.collect(rows)
assert(#rows==4 and rows[1].cells.source=='Birthsign'and rows[2].cells.source=='Potion'
    and rows[3].cells.source=='Alcohol'and rows[3].cells.remaining==1198 and rows[4].cells.source=='EnchantedItem')
assert(rows[2].cells.remaining==20 and rows[1].detail:find('The Mage',1,true))
print('PASS shared native source identity: sign/race, potion/ingredient/food, equipment actual name, scroll/spell/ability/power/curse/disease/unknown; actual active-effect view retains source labels, remaining time and rows')
