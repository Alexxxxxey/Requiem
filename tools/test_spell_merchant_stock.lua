-- Coverage and pricing through the production shop modules.
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local rules=require('scripts.Requiem.spell_buying_rules')
local stock=require('scripts.Requiem.spell_merchant_stock')
-- Placed factionless base-game services, excluding test cells and the Ranis quest trainer.
local independent={arrille=true,['erer darothril']=true,['ferise varo']=true,['idonea munia']=true,
    ["j'rasha"]=true,['leles birian']=true,['saras orelu']=true,['vaval selas']=true}
local masters={['erer darothril']=true,['leles birian']=true,['felen maryon']=true,
    ['jeanne andre']=true,['dileno lloran']=true,['nerile andaren']=true}
local counts,accessible,records={}, {}, {}
local merchants=0
for merchant,ids in pairs(stock) do
    merchants=merchants+1
    assert(#ids>0,merchant)
    local book={}
    for _,id in ipairs(ids) do
        local meta=assert(rules.publicSpell(id),id)
        assert(not book[id],merchant..' lists '..id..' twice')
        records[id]={id=id,name=id,type='Spell',cost=999}
        book[id]=records[id]
        counts[id]=(counts[id] or 0)+1
        if independent[merchant] then accessible[id]=true end
        if meta.rank=='master' then assert(masters[merchant],merchant..' teaches '..id) end
    end
    -- Retained vanilla IDs and Telekinesis must reach the real offer filter too.
    local offers=rules.available(records,'Spell',book,{},merchant)
    assert(#offers==#ids,merchant)
end
assert(merchants==96)
local upper={novice=12,apprentice=8,adept=5,expert=3,master=2}
local samples={}
-- Cross-check against the independent casting registry so an unlisted playable
-- spell cannot silently disappear from both the rank catalog and all vendors.
local private={
    [balance.mysticismAbsorbMagicka.staffSpellId]=true,
    [balance.channelItems.ashamanu.spellId]=true,
    [balance.staffTest.soultrap.spellId]=true,
    requiem_test_invisibility=true,
}
for id in pairs(balance.magicCasting.spells) do
    local meta=catalog.get(id)
    assert(private[id] or (meta and (meta.implemented==false or catalog.rankOrder[meta.rank])),
        'Castable spell lacks a reviewed purpose or school rank: '..id)
end
for _,meta in ipairs(catalog.implemented()) do
    assert(accessible[meta.id],meta.id..' is missing from independent base-game shops')
    local total=counts[meta.id]
    local expected=upper[meta.rank]
    if meta.rare then expected=meta.rank=='expert' and 2 or 3 end
    assert(total<=expected and (meta.rank=='master' or total==expected),meta.id..' frequency '..total)
    samples[meta.rank]=meta.id
end
local tele=balance.telekinesis.spellId
assert(accessible[tele] and counts[tele]==upper.apprentice and rules.publicSpell(tele).rank=='apprentice')
assert(not rules.publicSpell('requiem_test_invisibility') and not rules.publicSpell('fireball'))
assert(not rules.publicSpell('requiem_conj_summon_dremora_lord'))
local fields=require('scripts.Requiem.spell_buying_description').fields({meta=rules.publicSpell(tele)},nil,function(s)return s end)
assert(#fields==3 and fields[2].text:find('MagicRankApprentice') and fields[3].text=='SpellTelekinesisDescription')

-- Compare the live quote entry points for a spell and a regular item of equivalent value.
local report=print
local skill,haggling,disposition,barter=0,false,50,0
local npc={isMale=true}
local plain={objectIsInstance=function()return false end}
package.loaded['openmw.interfaces']={
    RequiemLeveling={getSkillBase=function()return skill end},
    RequiemPerks={getSpeechcraftStatus=function()return {haggling=haggling} end},
}
package.loaded['openmw.self']={}
package.loaded['openmw.types']={NPC={objectIsInstance=function()return true end,
    getDisposition=function()return disposition end,record=function()return npc end},
    Creature=plain,Armor=plain,Weapon=plain,Clothing=plain}
package.loaded['openmw.core']={magic={spells={records=records}},l10n=function()return function(k)return k end end,
    getGMST=function()return '' end}
package.loaded['openmw.ui']={}
package.loaded['openmw.async']={}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function()return barter end}
for _,name in ipairs({'equipment_stats','daedra_equipment_rules','guild_fence_rules'}) do
    package.loaded['scripts.Requiem.'..name]={}
end
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local account=require('scripts.Requiem.economy_barter_probe').interface
local targets={novice=300,apprentice=1000,adept=2000,expert=5000,master=15000}
for rank,target in pairs(targets) do
    local id=assert(samples[rank])
    local item={type={record=function()return {value=target/2.5} end}}
    local function compare(expected)
        assert(account.quoteSpellPurchase(npc,id)==expected,rank..' expected '..expected)
        assert(account.quoteItem(npc,item,1,true)==expected,rank..' differs from barter')
    end
    skill,haggling,disposition,barter=0,false,50,0
    compare(target)
    skill=100
    compare(target)
    haggling=true
    compare(target*.6)
    disposition,barter=100,50
    compare(math.floor(target/2.5*1.05+1e-7))
end
haggling,disposition,barter=false,50,0
assert(account.quoteSpellPurchase(npc,tele)==targets.apprentice)
report('PASS: 96 curricula, complete factionless coverage, tier rarity, ranked Telekinesis and five player-facing prices/discounts equal to ordinary trade')
