-- Actual central profiles; no engine, native payload or new balance owner.
local balance=require('scripts.Requiem.balance_config')
local summaries=require('scripts.Requiem.item_passive_summaries')
local function contains(rows,key)
    for _,row in ipairs(rows)do
        assert(type(row.key)=='string' and type(row.nameKey)=='string')
        if row.key==key then return true end
    end
    return false
end
local count=0
for _,profile in pairs(balance.blockingWards.profiles)do
    if profile.ward.reflectsProjectiles then
        for _,id in ipairs(profile.recordIds or {profile.recordId})do
            assert(contains(summaries.extras(id),'blockMirror'),id)
        end
        assert(contains(summaries.extras(profile.enchantmentId),'blockMirror'))
        count=count+1
    end
end
assert(count>0)
local reviewed=balance.enchantingMvp.reviewedUniqueMelee
local mage=assert(reviewed.byKey.magebane)
assert(contains(summaries.extras(mage.recordId),'equippedMagicResistance'))
assert(contains(summaries.extras(mage.enchantmentId),'equippedMagicResistance'))
assert(contains(summaries.extras(reviewed.byKey.bipolar.recordId),'fearThenCourage'))
assert(contains(summaries.extras(reviewed.byKey.suldreni.recordId),'frenzy'))
assert(contains(summaries.extras(reviewed.byKey.crescent.recordId),'slashingPenetration'))
for _,profile in pairs(balance.combat.impact.artifactWeapons)do
    local rows=summaries.extras(profile.recordId)
    assert(contains(rows,'staggerForce') and contains(rows,'powerKnockdown'),profile.recordId)
end
-- Do not add a second description of real CE effects or invent scripted
-- powers. Their existing native rows/quest script are authoritative.
for _,profile in ipairs({reviewed.byKey.fork,reviewed.byKey.skullcrusher,
    balance.staffTest.chrysamere})do
    assert(#summaries.extras(profile.recordId)==0,profile.recordId)
end
assert(#summaries.extras('mazed_band_end')==0)
assert(#summaries.extras('foreign item')==0 and #summaries.extras(nil)==0)
local ebony=balance.equipmentAuras.profiles.ebonyMail
local vampire=balance.equipmentAuras.profiles.vampiric
for _,profile in ipairs({ebony,vampire})do
    assert(#summaries.extras(profile.recordId)==0,'real aura CE row must survive separately')
end
local row=summaries.extras(mage.recordId)
row[1].key='corrupted';row[1].nameKey='corrupted'
assert(contains(summaries.extras(mage.recordId),'equippedMagicResistance'))
local ids=summaries.recordIds()
for n=2,#ids do assert(ids[n-1]<ids[n])end
ids[1]='corrupted'
assert(summaries.recordIds()[1]~='corrupted')
assert(contains(summaries.extras(string.upper(mage.recordId)),'equippedMagicResistance'))
print('PASS item passive summaries: exact blocking aliases, equipped resistance, mental contact, directional penetration, three physical artifacts; real CE/aura/script and active-owner properties remain separate')
