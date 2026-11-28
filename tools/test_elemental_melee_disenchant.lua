-- Real shared analysis + PLAYER menu + GLOBAL consumption/creation/recharge.
-- The existing harness supplies engine objects; no item grants are exercised.
local ui=dofile('tools/test_staff_enchanting_ui.lua')
local f=ui.f
local balance=require('scripts.Requiem.balance_config')
local cfg=assert(balance.enchantingMvp.elementalMelee)
local protected={claymore_iceblade_unique=true,dagger_fang_unique=true,cloudcleaver_unique=true,
    ['dwarven war axe_redas']=true,banhammer_unique=true,stormkiss=true}
local expectedKeys={firedamage='fire_damage',frostdamage='frost_damage',shockdamage='shock_damage'}
local byElement,results={},{}
local reviewed={}
for _,profile in ipairs(cfg.profiles)do reviewed[profile.recordId]=true end
local nativeSend=f.actor.sendEvent
function f.actor:sendEvent(name,data)
    results[name]=data
    nativeSend(self,name,data)
end
local function source(profile,id)
    id=id or profile.recordId
    f.records[id]={id=id,name=id,kind='weapon',type=f.types.Weapon.TYPE.LongBladeOneHand,
        enchant=profile.enchantmentId}
    local payload={id=profile.enchantmentId,type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,
        charge=profile.charge,cost=profile.cost,isAutocalc=false,
        effects={{id=profile.element,range=f.core.magic.RANGE.Touch,duration=cfg.durationSeconds,
            magnitudeMin=profile.damage,magnitudeMax=profile.damage,area=0}}}
    if reviewed[profile.recordId]then
        payload.id=profile.enchantmentId..'_payload';f.enchants[payload.id]=payload
        f.enchants[profile.enchantmentId]={id=profile.enchantmentId,
            type=f.core.magic.ENCHANTMENT_TYPE.CastOnUse,isAutocalc=false,
            charge=profile.charge,cost=profile.cost,effects={}}
    else f.enchants[profile.enchantmentId]=payload end
    f.effects[profile.element]={id=profile.element,hasMagnitude=true,hasDuration=true}
    return f.object(id)
end
local function commit(item,teaches,options)
    local data={actor=f.actor,item=item,token=987,hasFundamentals=true,
        recordId=item.recordId,enchantId=f.records[item.recordId].enchant,teaches=teaches}
    for key,value in pairs(options or {})do data[key]=value end
    f.global.eventHandlers.RequiemEnchantingDisenchant(data)
    ui.flush()
    return assert(results.RequiemEnchantingDisenchantResult)
end
local allowed,blocked=0,0
assert(#cfg.profiles==111)
for _,profile in ipairs(cfg.profiles)do
    local item=source(profile)
    local row=assert(f.rules.disenchantPlan(item))
    assert(row.allowed==not protected[profile.recordId],profile.recordId..': '..tostring(row.reason))
    if protected[profile.recordId]then
        blocked=blocked+1
        assert(not commit(item,{'fire_damage','staff_requiem_fireball'}).ok and item.count==1)
    else
        allowed=allowed+1;byElement[profile.element]=byElement[profile.element] or profile
        local key=assert(expectedKeys[profile.element])
        assert(profile.teaches==key and #row.teaches==1 and row.teaches[1]==key)
        local known=assert(f.rules.disenchantPlan(item,{[key]=true}))
        assert(not known.allowed and known.reason=='already-known' and item.count==1)
        local result=commit(item,{'shield','staff_requiem_lightning_ray','invented-effect'})
        assert(result.ok and item.count==0 and #result.teaches==1 and result.teaches[1]==key,
            'GLOBAL trusted a supplied learned key instead of the actual source')
    end
    -- Register origins through the actual save-backed poison/tempering cache.
    -- Names and a copied private ENCH alone grant no permission.
    for _,kind in ipairs({'poison','temper'})do
        local id='Generated:'..kind..':'..profile.recordId
        if kind=='poison'then
            local section=f.storageSections.RequiemWeaponPoisonCache
            section.origins=section.origins or {};section.origins[string.lower(id)]=profile.recordId
        else
            local section=f.storageSections.RequiemSmithingUpgradeCache
            section.variants=section.variants or {};section.variants[string.lower(id)]={originalRecordId=profile.recordId}
        end
        local derived=source(profile,id)
        local derivedPlan=assert(f.rules.disenchantPlan(derived))
        assert(derivedPlan.allowed==not protected[profile.recordId],'derived source bypassed its original policy')
        local result=commit(derived,{'shield'})
        assert(result.ok==not protected[profile.recordId])
        assert(derived.count==(protected[profile.recordId] and 1 or 0))
        if result.ok then assert(#result.teaches==1 and result.teaches[1]==expectedKeys[profile.element])end
    end
end
assert(allowed==105 and blocked==6)
local fire=assert(byElement.firedamage)
for _,options in ipairs({{hasFundamentals=false},{recordId='changed'},{enchantId='changed'}})do
    local item=source(fire)
    assert(not commit(item,{'fire_damage'},options).ok and item.count==1,'transaction identity/perk gate was bypassed')
end
local unowned=source(fire);unowned.parentContainer={}
assert(not commit(unowned,{'fire_damage'}).ok and unowned.count==1)
for _,id in ipairs({'foreign-copy','Generated:unregistered-copy'})do
    local item=source(fire,id)
    assert(not f.rules.disenchantPlan(item).allowed)
    assert(not commit(item,{'fire_damage'}).ok and item.count==1)
end
f.enchants.generic_fire={effects={{id='firedamage'}}}
local altered=source(fire)
f.records[altered.recordId].enchant='generic_fire'
assert(not commit(altered,{'fire_damage'}).ok and altered.count==1,'reviewed source accepted an unrelated ENCH')
local scripted=source(fire);f.records[scripted.recordId].mwscript='quest-script'
assert(not commit(scripted,{'fire_damage'}).ok and scripted.count==1)
f.records[scripted.recordId].mwscript=nil
local mixed=source(fire)
f.enchants[fire.enchantmentId..'_payload'].effects[#f.enchants[fire.enchantmentId..'_payload'].effects+1]={id='frostdamage'}
assert(not commit(mixed,{'fire_damage'}).ok and mixed.count==1,'reviewed single-element source accepted a mixed payload')
for _,id in ipairs({'katana_goldbrand_unique','katana_bluebrand_unique','sunder','keening',
    'mace of molag bal_unique','dwarven_hammer_volendrung','daedric_scourge_unique'})do
    local profile={recordId=id,enchantmentId='artifact-test-'..id,element='firedamage',charge=100,cost=10,damage=10}
    for _,derived in ipairs({false,true})do
        local recordId=derived and 'Generated:protected-'..id or id
        local item=source(profile,recordId)
        if derived then
            local section=f.storageSections.RequiemSmithingUpgradeCache
            section.variants[string.lower(recordId)]={originalRecordId=id}
        end
        assert(not commit(item,{'fire_damage'}).ok and item.count==1,'artifact protection bypassed: '..id)
    end
end
local outside={recordId='unreviewed-generic-outside-family',enchantmentId='generic_fire',element='firedamage',
    charge=10,cost=1,damage=1}
assert(f.rules.disenchantPlan(source(outside)).allowed,'unrelated generic policy was globally replaced')
print('PASS:111 reviewed sources,105 allow/six protected, actual registered poison/temper origins, exact private ENCH, artifact guards, known dedup, mixed/script/foreign rejection and authoritative learned archetypes')

-- Protected sources remain visible with the existing localized special-item
-- status rather than disappearing under the unsupported-effect filter.
ui.clearInventory();ui.clearState()
local protectedItems={}
for _,profile in ipairs(cfg.profiles)do
    if protected[profile.recordId]then protectedItems[#protectedItems+1]=source(profile)end
end
assert(ui.client().interface.openDisenchant())
for _,item in ipairs(protectedItems)do
    local row=ui.itemRow(item)
    assert(not row.available and row.detail=='EnchantingStatusSpecialItem',item.recordId..' lost protected-source presentation')
end

-- Each element learns through the actual menu, then creates and recharges an
-- ordinary weapon through the existing creation transaction with owned contact.
for element,profile in pairs(byElement)do
    ui.clearInventory();ui.clearState()
    source(profile).count=0 -- Restore an ordinary native source after negative fixtures.
    local key=expectedKeys[element]
    ui.learn(profile.recordId,key)
    local client=ui.client()
    local state=client.engineHandlers.onSave()
    assert(state.known[key] and not state.known.staff_requiem_fireball)
    client.engineHandlers.onLoad(state)
    assert(client.interface.isKnown(key),'current PLAYER save lost ordinary knowledge')
    local duplicate=source(profile)
    assert(client.interface.openDisenchant())
    local knownRow=assert(ui.find(function(node)return node.item==duplicate and node.onClick end))
    assert(not knownRow.available and knownRow.detail=='EnchantingStatusKnown')
    local base,soul=f.object('sword'),f.gem(100)
    assert(client.interface.openEnchant());ui.choose(base)
    ui.tab('soul');ui.choose(soul)
    ui.tab('effect');ui.chooseEffect(key)
    ui.click('EnchantingCreateButton');ui.flush()
    local crafted
    for _,item in ipairs(f.objects)do
        local rec=f.records[item.recordId]
        if item.count>0 and rec and item.recordId:find('Generated:',1,true) and rec.enchant
            and not require('scripts.Requiem.staff_profiles').forItem(item)then crafted=item end
    end
    assert(crafted and base.count==0 and soul.count==0)
    local visible=f.enchants[f.records[crafted.recordId].enchant]
    assert(#visible.effects==0,'created melee advertises native AI effects')
    local _,enchant,descriptor=require('scripts.Requiem.bow_enchantments').meleeSource(crafted)
    assert(enchant and descriptor.payloadEnchantmentId)
    assert(enchant.type==f.core.magic.ENCHANTMENT_TYPE.CastOnUse and #enchant.effects==1)
    assert(enchant.effects[1].id==element and enchant.effects[1].range==f.core.magic.RANGE.Touch)
    assert(enchant.effects[1].magnitudeMin==10 and enchant.effects[1].magnitudeMax==10,
        'found source strength leaked into learned archetype power')
    assert(enchant.charge==100 and enchant.cost==10)
    crafted.data.enchantmentCharge=50
    local rechargeSoul=f.gem(10)
    f.global.eventHandlers.RequiemEnchantingRecharge({actor=f.actor,item=crafted,soulGem=rechargeSoul,
        hasFundamentals=true,token=988})
    ui.flush()
    assert(results.RequiemEnchantingRechargeResult.ok and crafted.data.enchantmentCharge==60 and rechargeSoul.count==0)
end
print('PASS:actual PLAYER menu→GLOBAL learn/create/recharge for all three archetypes; real Touch payload/owned transport/fixed created power, known-source dedup and current PLAYER save retained')
