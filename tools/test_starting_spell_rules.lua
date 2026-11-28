-- Actual canonical spell catalog/public filter; no native state is mutated.
local catalog=require('scripts.Requiem.spell_catalog')
local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.starting_spell_rules')
local cfg=assert(balance.chargen.startingSpells)
assert(cfg.choicesPerSchool==1 and cfg.rank=='novice')

local function equal(actual,expected)
    assert(#actual==#expected)
    for index,value in ipairs(expected) do assert(actual[index]==value) end
end
equal(rules.schools({'destruction','onehanded','alteration'},
    {'restoration','destruction','enchant','alchemy'}),{'alteration','destruction','restoration'})
equal(rules.schools({illusion=true,conjuration=true,alchemy=true},
    {mysticism=true,destruction=false,armor=true}),{'conjuration','illusion','mysticism'})
equal(rules.schools({'enchanting','enchant','alchemy','handtohand'},{}),{})
equal(rules.schools(nil,nil),{})

local records={}
for _,entry in ipairs(catalog.implemented()) do
    records[entry.id]={id=entry.id,type='Spell',name=entry.id,effects={{effect={icon=entry.id..'.dds'}}}}
end
local schools={'alteration','conjuration','destruction','illusion','mysticism','restoration'}
local choices={}
for _,school in ipairs(schools) do
    local options=rules.available(school,records,'Spell')
    assert(#options>0,'Every current school must have an eligible Novice spell: '..school)
    local seen={}
    for _,entry in ipairs(options) do
        assert(not seen[entry.id],'Canonical identity is offered once')
        seen[entry.id]=true
        assert(entry.meta.school==school and entry.meta.rank=='novice')
        assert(entry.id:match('^requiem_') and not entry.id:match('^requiem_test_'))
        assert(entry.icon==require('scripts.Requiem.magic_icon_catalog').spells[entry.id])
        assert(entry.name==records[entry.id].name and entry.descriptionKey==entry.meta.descriptionKey)
        assert(rules.canChoose(school,entry.id,records,'Spell'))
    end
    choices[school]=options[1].id
    -- Display metadata is detached; UI annotations cannot change eligibility.
    options[1].meta.rank='master'
    assert(rules.canChoose(school,options[1].id,records,'Spell').rank=='novice')
end
assert(rules.validate(schools,{},choices,records,'Spell'))
assert(rules.validate({'armor','onehanded'},{'smithing'},nil,records,'Spell'))
local ok,reason,school=rules.validate({'destruction'},{'restoration'},{},records,'Spell')
assert(not ok and reason=='missing' and school=='destruction')
assert(not rules.validate({'destruction'},{},{destruction=choices.destruction,illusion=choices.illusion},records,'Spell'))
assert(not rules.validate({'destruction'},{},{destruction={choices.destruction}},records,'Spell'))
assert(not rules.validate({'destruction'},{},{destruction=choices.restoration},records,'Spell'))
assert(not rules.validate({'destruction'},{},{destruction='requiem_firebolt'},records,'Spell'))
assert(not rules.canChoose('enchanting',choices.destruction,records,'Spell'))
assert(not rules.canChoose('destruction','vanilla_fireball',records,'Spell'))
assert(not rules.canChoose('destruction','requiem_test_fake',records,'Spell'))
assert(#rules.available('destruction',nil,'Spell')==0)
assert(#rules.available('destruction',records,nil)==0)
assert(not rules.validate({'destruction'},{},{destruction=choices.destruction},nil,'Spell'))

local id=choices.destruction
local record=records[id]
records[id]=nil
assert(not rules.canChoose('destruction',id,records,'Spell'))
records[id]={type='Ability',name='Private ability'}
assert(not rules.canChoose('destruction',id,records,'Spell'))
records[id]=record

-- No spellbook parameter: even already-known eligible spells remain valid
-- selections. Native learning/idempotence belongs to the chargen owner.
assert(rules.validate({'destruction'},{'destruction'},{destruction=id},records,'Spell'))

-- Public implementation/canonical metadata remains authoritative if a catalog
-- contains an old duplicate or an unfinished/private entry.
local originalImplemented=catalog.implemented
local originalGet=catalog.get
catalog.get=function(spellId)
    if spellId=='requiem_test_fake' or spellId=='vanilla_fireball' then
        return {id=spellId,school='destruction',rank='novice'}
    elseif spellId=='requiem_starting_unfinished' then
        return {id=spellId,school='destruction',rank='novice',implemented=false}
    end
    return originalGet(spellId)
end
catalog.implemented=function()
    local entries=originalImplemented()
    entries[#entries+1]={id=id,school='restoration',rank='master'}
    entries[#entries+1]={id='requiem_test_fake',school='destruction',rank='novice'}
    entries[#entries+1]={id='vanilla_fireball',school='destruction',rank='novice'}
    entries[#entries+1]={id='requiem_starting_unfinished',school='destruction',rank='novice'}
    return entries
end
records.requiem_test_fake={type='Spell',name='Test'}
records.vanilla_fireball={type='Spell',name='Vanilla'}
records.requiem_starting_unfinished={type='Spell',name='Unfinished'}
local count=0
for _,entry in ipairs(rules.available('destruction',records,'Spell')) do
    if entry.id==id then count=count+1 end
    assert(entry.id~='requiem_test_fake' and entry.id~='vanilla_fireball')
    assert(entry.id~='requiem_starting_unfinished')
end
assert(count==1)
catalog.implemented=originalImplemented
catalog.get=originalGet
local meta=catalog.get(id)
local originalFlag=meta.implemented
meta.implemented=false
assert(not rules.canChoose('destruction',id,records,'Spell'))
meta.implemented=originalFlag
assert(rules.canChoose('destruction',id,records,'Spell'))

-- A bad developer choice-count/rank must not bypass the mandatory stage.
cfg.choicesPerSchool=0
assert(not rules.validate({}, {}, {}, records,'Spell'))
cfg.choicesPerSchool=1
cfg.rank='apprentice'
assert(#rules.available('destruction',records,'Spell')==0)
cfg.rank='novice'
print('PASS class starting-spell rules: unique selected schools, all six public Novice catalogs, canonical/native filtering, exact mandatory choices, known-spell admissibility and detached metadata')
