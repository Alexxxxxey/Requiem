-- Reuse native actor/stat/queued-Combat boundaries from the existing transfer
-- fixture; execute the unchanged complete victim owner with the new provider.
local function read(path)local f=assert(io.open(path));local text=f:read('*a');f:close();return text end
local fixturePrefix=assert(read('tools/test_vampiric_transfer.lua'):match('^(.-)\n%-%- Receiver/caster symmetry'))
local model=assert(loadstring(fixturePrefix..'\n'..[=[
local poison=assert(balance.equipmentAuras.profiles.ebonyMail)
assert(poison.damageType=='poison' and poison.healthDps==5 and not poison.transferResource
    and poison.wardBypass==true and poison.resistance=='resistpoison'
    and poison.weakness=='weaknesstopoison')
local function hit(f,victim,owner,damage,id)
    local data=f.data(victim,owner,damage,id)
    data.spellId=poison.hitSpellId;data.absorptionMagicka=0
    f.deliver(victim,data);f.flush();return data
end
-- Every actor class uses one shared victim resolver. A nonprojectile aura
-- spends neither Ward nor Mirror; it never creates a health-transfer credit.
for _,victimRole in ipairs({'player','npc','creature'})do
    for _,ownerRole in ipairs({'player','npc','creature'})do
        if victimRole~=ownerRole then
            local f=fixture();local victim,owner=f[victimRole],f[ownerRole]
            owner.health.current=10;f.ward('block')
            victim.effects={reflect=100,resistmagicka=100,resistpoison=0}
            local data=hit(f,victim,owner,1.25)
            near(victim.health.current,100);near(owner.health.current,10)
            local wards,_,packets,claims,xp=f.counts()
            near(wards,0);near(packets,1);near(claims,0);near(xp,0);near(#f.receipts,0)
            f.deliver(victim,data);f.flush();near(select(3,f.counts()),1)
            f.commit();near(victim.health.current,98.75)
            f.load(victim);f.deliver(victim,data);f.flush();f.commit()
            near(victim.health.current,98.75)
            -- Forged health credit cannot reinterpret poison as absorption.
            f.replay(owner,{victim=victim,hitId=data.hitId,spellId=poison.hitSpellId,amount=50})
            near(owner.health.current,10);near(select(4,f.counts()),0)
        end
    end
end
-- The configured poison resistance/weakness (already corrected by the actor's
-- shared attribute bridge in game) is resolved once, without armor or MR being
-- applied a second time. No native Absorb, Damage or Poison effect is cast.
for _,case in ipairs({{0,0,5},{50,0,2.5},{75,25,2.5},{100,0,0},
    {100,50,2.5},{0,50,7.5},{150,0,0}})do
    local f=fixture();local victim,owner=f.npc,f.player
    victim.effects={resistpoison=case[1],weaknesstopoison=case[2],resistmagicka=100}
    owner.health.current=10
    hit(f,victim,owner,5);f.commit()
    near(victim.health.current,100-case[3]);near(owner.health.current,10)
    near(victim.magicka.current,100);near(victim.fatigue.current,100)
    near(#f.receipts,0);near(select(1,f.counts()),0)
end
local f=fixture();local victim,owner=f.npc,f.player
victim.magicka.current=10;owner.health.current=10
victim.effects={spellabsorption=100,weaknesstopoison=100}
hit(f,victim,owner,5);f.commit()
near(victim.health.current,100);near(victim.magicka.current,10);near(owner.health.current,10)
near(select(3,f.counts()),0);near(#f.receipts,0)
-- Both sources can damage in the same frame. Only the draining source gets
-- a bounded admitted credit; projected living Health prevents over-healing.
f=fixture();victim,owner=f.npc,f.player;local vampire=f.creature
victim.health.current=5;owner.health.current=10;vampire.health.current=10
hit(f,victim,owner,4)
f.hit(victim,vampire,4)
near(owner.health.current,10);near(vampire.health.current,11);near(#f.receipts,1)
assert(f.receipts[1].spellId==aura.hitSpellId)
f.commit();near(victim.health.current,0)
-- Packet fields cannot grant Ward bypass to an ordinary projectile. Existing
-- elemental/weapon contacts remain governed by their original definitions.
f=fixture();victim,owner=f.npc,f.player;f.ward('block')
f.deliver(victim,{hitId='poison-forgery',attacker=owner,damage=5,
    spellId='requiem_fire_cloak_cloak',wardBypass=true,damageType='poison'})
f.flush();near(select(1,f.counts()),1);near(select(3,f.counts()),0)
report('PASS: actual Ebony Mail poison victim/resolver/queued Combat, Player/NPC/biped; poison resistance/weakness and pooled absorption once, no projectile Ward/Mirror or HP credits/MP return/XP, replay/current-save, concurrent Vampiric projected HP and unchanged ordinary spell authorization')
]=]))
model()
