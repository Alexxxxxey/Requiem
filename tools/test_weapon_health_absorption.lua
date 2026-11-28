-- Actual final LOAD -> source authentication -> paid GLOBAL native delivery.
-- OpenMW executes Absorb Health itself. This model verifies its real effect ID,
-- recipients and payment, not native stat timing/permanence or live gameplay.
local function read(path)
    local file=assert(io.open(path));local value=file:read('*a');file:close();return value
end
local registered=dofile('tools/test_equipment_world_summaries.lua')
local prefix=assert(read('tools/test_bow_enchantments.lua'):match('^(.-)\nlocal a=attack%(%)'))
prefix=prefix:gsub('types.Weapon.TYPE.ShortBladeOneHand=1','types.Weapon.TYPE.ShortBladeOneHand=0',1)
local run=assert(loadstring(prefix..'\n'..[=[
local expected={umbra=15,blackHands=15,queenBats=20,gravedigger=20,
    dagothDagger=15,shadowsting=20,bloodAxe=20}
local rules=require('scripts.Requiem.bow_enchantments')
local profiles=balance.enchantingMvp.reviewedUniqueMelee.profiles
local sourceCount=0
for _,profile in ipairs(profiles)do
    local nativeAbsorb
    for _,effect in ipairs(profile.effects)do
        if effect.id=='absorbhealth'then nativeAbsorb=effect end
    end
    if nativeAbsorb then
        sourceCount=sourceCount+1
        local wanted=assert(expected[profile.key],'Unreviewed health-absorption source: '..profile.key)
        assert(nativeAbsorb.magnitude==wanted and nativeAbsorb.duration==1)
        for _,suffix in ipairs({'','_payload'})do
            local id=profile.enchantmentId..suffix
            local actual=assert(registered.content.enchantments.records[id],id)
            assert(actual.type==registered.content.enchantments.TYPE.CastOnUse)
            enchantments[id]=f.copy(actual)
            enchantments[id].id=id
            enchantments[id].type=core.magic.ENCHANTMENT_TYPE.CastOnUse
        end
        f.records[profile.recordId]={id=profile.recordId,kind='weapon',name=profile.key,
            type=profile.sourceWeaponType,enchant=profile.enchantmentId}
        local item=f.object(profile.recordId)
        item.data.enchantmentCharge=profile.charge
        local record,logical,source=rules.meleeSource(item)
        assert(record and source.sourceKind=='reviewed-unique' and source.generic)
        local request={actor=shooter,target=victim,weapon=item,
            contactId='health-absorption:'..profile.key,hitPos=victim.position,reduction=0}
        local before=#spells
        global.meleeHit(request)
        assert(#spells==before+1,profile.key..' must deliver once to its victim')
        local delivered=spells[#spells]
        local params=delivered.params
        assert(delivered.target==victim and params.caster==shooter and params.item==item)
        assert(params.ignoreReflect==true and params.ignoreResistances==false
            and params.ignoreSpellAbsorption==false and params.stackable==false)
        local carrier=assert(f.records[params.id])
        assert(carrier.enchant==profile.enchantmentId..'_payload'
            and params.id~=profile.recordId,'Displayed summary replaced the real payload')
        local payload=assert(enchantments[carrier.enchant])
        local count=0
        for _,index in ipairs(params.effects)do
            local effect=assert(payload.effects[index+1])
            assert(effect.id~='drainhealth' and effect.id~='fortifyhealth',
                'Health absorption became a temporary drain/fortify surrogate')
            if effect.id=='absorbhealth'then
                count=count+1
                assert(effect.range==core.magic.RANGE.Touch and effect.area==0
                    and effect.duration==1 and effect.magnitudeMin==wanted
                    and effect.magnitudeMax==wanted)
            end
        end
        assert(count==1,profile.key..' lost native Absorb Health')
        near(item.data.enchantmentCharge,profile.charge-profile.cost)
        -- Retries are terminal receipts, not another transfer or debit.
        global.meleeHit(request)
        assert(#spells==before+1)
        near(item.data.enchantmentCharge,profile.charge-profile.cost)
        item.data.enchantmentCharge=profile.cost-1
        request.contactId=request.contactId..':empty'
        global.meleeHit(request)
        assert(#spells==before+1)
        near(item.data.enchantmentCharge,profile.cost-1)
        -- Native payload indices must never include the inert world captions.
        assert(#logical.effects==#payload.effects)
    end
end
assert(sourceCount==7)
print('PASS seven actual LOAD health-absorption weapons: native Absorb Health15/20 over1s, exact caster/victim/source, ordinary native defenses, no temporary drain/fortify surrogate, one debit and replay/empty protection; engine timing/permanence remains native-gameplay UNTESTED')
]=],'@tools/test_weapon_health_absorption.lua:delivery'))
setfenv(run,setmetatable({registered=registered},{__index=_G}))
run()
