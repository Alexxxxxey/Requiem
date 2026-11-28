local cfg=require('scripts.Requiem.balance_config').staffTest
local records={fire={enchant=cfg.enchantmentId},stream={enchant=cfg.stream.enchantmentId},healing={enchant=cfg.healing.enchantmentId},plain={enchant=''},foreign={enchant='other'}}
local ench={}
for _,profile in ipairs({cfg,cfg.stream,cfg.healing}) do
    ench[profile.enchantmentId]={charge=profile.maxCharge,cost=profile.chargeCost}
end
local types={Weapon={TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13},
    objectIsInstance=function(item)return item.weapon end,
    record=function(item)return records[item.recordId] end},Item={itemData=function(item)return item.data end}}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={}
package.loaded['openmw.core']={magic={RANGE={Self=0,Touch=1,Target=2},
    ENCHANTMENT_TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3},
    enchantments={records=ench}},l10n=function()return function(key)return key end end}
package.loaded['openmw.storage']={globalSection=function()
    return {get=function()return {}end,getCopy=function()return {}end}
end}
local rules=require('scripts.Requiem.staff_charge') -- uses the actual common recharge reader
local function item(id,value)
    return {recordId=id,weapon=true,isValid=function()return true end,data={enchantmentCharge=value}}
end
local staff=item('fire')
assert(rules.isStaff(staff) and not rules.isStaff(item('plain')) and not rules.isStaff(item('foreign')))
local full=assert(rules.inspect(staff));assert(full.currentCharge==cfg.maxCharge)
local receipt=assert(rules.reserve(staff));assert(staff.data.enchantmentCharge==cfg.maxCharge-cfg.chargeCost)
rules.rollback(receipt);assert(staff.data.enchantmentCharge==nil,'restore exact unused state')
staff.data.enchantmentCharge=cfg.chargeCost
assert(rules.reserve(staff));assert(staff.data.enchantmentCharge==0)
local none,reason=rules.reserve(staff);assert(not none and reason=='empty')
staff.data.enchantmentCharge=cfg.chargeCost-1;assert(not rules.reserve(staff))
staff.data.enchantmentCharge=cfg.maxCharge -- existing recharge writes the same field
assert(rules.reserve(staff));assert(staff.data.enchantmentCharge==cfg.maxCharge-cfg.chargeCost)
local locked=item('fire');locked.data=setmetatable({},{__newindex=function()error('read-only')end})
none,reason=rules.reserve(locked);assert(not none and reason=='write-failed')
local stream=item('stream',cfg.stream.chargeCost)
assert(rules.inspect(stream).profile==cfg.stream and rules.isStaff(stream))
assert(rules.reserve(stream));assert(stream.data.enchantmentCharge==0)
assert(not rules.reserve(stream),'stream cannot emit an unpaid interval')
assert(require('scripts.Requiem.staff_profiles').byKey('firesparks')==cfg.stream)
-- LOAD owns only its inert marker/ENCH; a real native Fire Damage is never in payload.
local heal=item('healing',600)
assert(rules.reserve(heal));assert(heal.data.enchantmentCharge==560)
local healTemplate={id='restorehealth'}
local fireTemplate={id='firedamage'}
local templates={firedamage=fireTemplate,restorehealth=healTemplate,absorbmagicka={id='absorbmagicka'},shield={id='shield'}}
for _,profile in ipairs(require('scripts.Requiem.staff_profiles').all())do
    local id=profile.markerTemplate or 'firedamage'
    templates[id]=templates[id] or {id=id}
    if profile.boundMarkerSpellId then
        local meta=assert(require('scripts.Requiem.spell_catalog').get(profile.spellId))
        templates[meta.markerEffectId]={id=meta.markerEffectId}
    end
end
local content={magicEffects={records=templates},spells={records={},TYPE={Spell=0}},
    enchantments={records={},TYPE={CastOnUse=1}},RANGE={Target=2,Self=0}}
package.loaded['openmw.content']=content
-- OpenMW LOAD does not provide openmw.types; pure profile/content lookup must not require it.
package.loaded['scripts.Requiem.staff_profiles']=nil
package.loaded['openmw.types']=nil
package.preload['openmw.types']=function()error('openmw.types is unavailable in LOAD')end
dofile('scripts/Requiem/staff_test_content.lua').engineHandlers.onContentFilesLoaded()
package.loaded['openmw.types']=types
package.preload['openmw.types']=nil
for _,profile in ipairs({cfg,cfg.stream,cfg.healing}) do
local marker=content.magicEffects.records[profile.markerEffectId]
local enchant=content.enchantments.records[profile.enchantmentId]
assert(marker.template==(profile.kind=='self' and healTemplate or fireTemplate) and not marker.harmful and not marker.hasMagnitude)
assert(marker.onSelf==(profile.kind=='self') and marker.onTarget==(profile.kind~='self') and not marker.allowsEnchanting and not marker.allowsSpellmaking)
assert(enchant.type==1 and enchant.charge==profile.maxCharge and enchant.cost==profile.chargeCost)
assert(enchant.effects[1].range==(profile.kind=='self' and 0 or 2))
assert(not enchant.isAutocalc and #enchant.effects==1 and enchant.effects[1].id==profile.markerEffectId)
end
assert(content.magicEffects.records.firedamage==fireTemplate)
print('PASS: native nil/full/exact/empty/recharge/write-failure/rollback and inert LOAD ENCH')
local artifact=content.enchantments.records[cfg.magnus.enchantmentId]
local marker=content.magicEffects.records[cfg.magnus.markerEffectId]
assert(artifact.charge==5700 and artifact.cost==6 and #artifact.effects==1
    and artifact.effects[1].id==cfg.magnus.markerEffectId)
assert(marker.template.id=='absorbmagicka' and marker.school=='mysticism' and not marker.harmful)
assert(content.magicEffects.records[cfg.magnus.spellId..'_selector'].onSelf)
