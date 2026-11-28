-- Native summaries must describe a payload without becoming another payload,
-- another charge quote or an ordinary learnable magic effect.
local balance=require('scripts.Requiem.balance_config')
balance.itemWorldSummary=balance.itemWorldSummary or{descriptionKeys={}}
local descriptions=balance.itemWorldSummary.descriptionKeys
descriptions.fixture_blocking='FixtureBlockingSummary'
local display=require('scripts.Requiem.equipment_display_effects')
local payload={{id='firedamage',range=1,area=0,duration=2,magnitudeMin=40,magnitudeMax=40},
    {id='firedamage',range=1,area=0,duration=1,magnitudeMin=5,magnitudeMax=5},
    {id='damagefatigue',range=1,area=0,duration=1,magnitudeMin=10,magnitudeMax=10}}
local rows=display.contactEffects(payload)
assert(#rows==2 and payload[1].range==1 and payload[1].magnitudeMin==40)
assert(rows[1].range==1 and rows[2].range==1,'Victim contact falsely advertises On Self')
assert(rows[1].id==display.markerId(payload[1])and rows[1].id~=rows[2].id)
assert(display.matchesContact(rows,payload))
assert(not display.matchesContact({},payload))
assert(#display.strip(rows)==0)
local falseRow={id=rows[1].id,range=0,area=0,duration=0,magnitudeMin=2,magnitudeMax=2}
assert(not display.isDisplayEffect(falseRow)and #display.strip({falseRow})==1)
falseRow={id=rows[1].id..'foreign',range=0,area=0,duration=0,magnitudeMin=0,magnitudeMax=0}
assert(not display.isDisplayEffect(falseRow),'a prefix granted display identity')
local note=display.descriptionEffect('fixture_blocking')
assert(display.isDisplayEffect(note))
rows[#rows+1]=note
assert(display.matchesContact(rows,payload,{'fixture_blocking'}))
assert(not display.matchesContact(rows,payload),'an unexpected summary was accepted')
local plain={id='restorehealth',range=0,area=0,duration=0,magnitudeMin=5,magnitudeMax=5}
local kept=display.strip({plain,note,rows[1]})
assert(#kept==1 and kept[1]==plain,'summary filtering changed the real constant effect')
assert(not pcall(display.descriptionEffect,'not_an_authored_description'))
local content={magicEffects={records={firedamage={name='Fire Damage'},
    damagefatigue={name='Damage Stamina'},restorehealth={name='Restore Health'}}}}
local function L(key,params)return params and 'On hit: '..params.effect or key end
assert(display.register(content,L,payload)==2)
assert(display.registerDescriptions(content,L)>=1)
for _,effect in ipairs(rows)do
    local definition=assert(content.magicEffects.records[effect.id])
    assert(definition.baseCost==0 and definition.harmful==false)
    assert(definition.hasMagnitude==false and definition.hasDuration==false
        and definition.hasAttribute==false and definition.hasSkill==false)
    assert(definition.allowsEnchanting==false and definition.allowsSpellmaking==false)
    assert(definition.onSelf==(effect.range==0)and definition.onTouch==(effect.range==1)
        and not definition.onTarget)
    for _,field in ipairs({'particle','castStatic','hitStatic','areaStatic','bolt',
        'castSound','hitSound','areaSound','boltSound'})do assert(definition[field]=='')end
end
assert(content.magicEffects.records[rows[1].id].name=='On hit: Fire Damage')
local mixed={{id='firedamage',range=0},{id='firedamage',range=1}}
local mixedRows=display.contactEffects(mixed)
assert(#mixedRows==2 and mixedRows[1].range==0 and mixedRows[2].range==1,
    'Real Self effects must stay separate from victim effects')
assert(display.matchesContact(mixedRows,mixed))
local victim=display.descriptionEffect('razorExecution')
local owner=display.descriptionEffect('blockMirror')
assert(victim.range==1 and owner.range==0 and display.isDisplayEffect(victim)and display.isDisplayEffect(owner))
victim.range=0;owner.range=1
assert(not display.isDisplayEffect(victim)and not display.isDisplayEffect(owner),
    'Incorrect recipients bypassed exact summary validation')
-- The existing native cost calculator is also used by rating/cost consumers:
-- with a zero base cost these extra rows contribute exactly zero.
local cost,charge=require('scripts.Requiem.native_enchantment_values').values(
    {isAutocalc=true,effects=rows},content.magicEffects.records,2,function()return 10 end)
assert(cost==0 and charge==0)
local catalog=require('scripts.Requiem.enchantment_catalog')
for _,effect in ipairs(rows)do
    assert(catalog.resolveEffect(effect)==nil,'a display row became learnable')
end
print('PASS: exact inert contact/description summaries, zero native cost/AI contribution, blank VFX, real-payload preservation and learning isolation')
