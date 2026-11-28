-- Exercise actual controller entry/fallback functions, not a copied guard.
local balance=require('scripts.Requiem.balance_config')
local molag=assert(balance.enchantingMvp.weaponOnStrike.molagBal)
local ownedProfiles={}
for _,profile in pairs(balance.enchantingMvp.weaponOnStrike)do
    if not profile.nativeStrike then ownedProfiles[#ownedProfiles+1]=profile end
end
local f=assert(io.open('scripts/Requiem/casting_controller_player.lua'))
local source=f:read('*a');f:close()
local chosen,spell,stance=nil,nil,true
local native,modeChanges=0,0
local callbacks={}
local env=setmetatable({
    Actor={getSelectedEnchantedItem=function()return chosen end},self={},
    staffCharge={isStaff=function(item)return item and item.staff==true or false end},
    strikeRules={meleeSource=function(item)if item and item.ownedHit then return {},{},{} end end},
    selectedSpellId=function()return spell end,spellStance=function()return stance end,
    profiles={get=function()return nil end},I={OSSC={triggerQuickCast=function()native=native+1;return true end}},
    cfg={},
    castingStatus={magicAttempt=function()return true end},
    channelSpellProvider=function()return nil end,
    setCastMode=function()modeChanges=modeChanges+1 end,
    async={callback=function(_,fn)return fn end},
    input={actions={OSSC_QuickCast=true},bindAction=function(key,fn)callbacks[key]=fn end},
    requiemDebugEnabled=function()return false end,
},{__index=_G})
env.I.MagExp_Player={Helpers={getSpellCastChance=function()return 100 end},consumeSpellCost=function()return true end}
env.core={sendGlobalEvent=function(name)assert(name=='MagExp_CastRequest');native=native+1 end}
env.camera={getPosition=function()return {}end,viewportToWorldVector=function()return {normalize=function()return {}end}end}
env.util={vector2=function()return {}end}
env.require=function(name)
    if name=='scripts.Requiem.staff_charge' then return env.staffCharge end
    if name=='scripts.Requiem.channel_item_profiles' then return {forItem=function()return nil end} end
    assert(name=='scripts.Requiem.bow_enchantments')
    return env.strikeRules
end
env.READY_USE_INPUT='RequiemPreparedUse'
env.gameplayInput=dofile('tools/gameplay_input_test_fixture.lua')(env.I,env.core,env.input)
env.gameplayInput.registerPhysical(env.READY_USE_INPUT,function()return env.rawResolvedUse end)
local function install(first,last)
    local body=assert(source:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    local loader=assert(loadstring(body..'\nreturn '..first));setfenv(loader,env);env[first]=loader()
end
for _,pair in ipairs({{'selectedStaffEnchantment','spellStance'},{'triggerUnprofiled','triggerNative'},
    {'triggerNative','profileUsesDirectExecutor'}, {'beginPress','updateHeld'}, {'endPress','resetReadyState'},
    {'beginReadyPress','updateReadyHeld'},
    {'bindReadyAction','setCastMode'}}) do install(pair[1],pair[2]) end
assert(env.bindReadyAction())
chosen={staff=true}
assert(env.selectedStaffEnchantment())
env.beginPress();assert(env.pressKind=='blocked','staff entered ordinary quick preparation')
env.resetPressState=function()env.pressKind=nil end
env.endPress();assert(env.pressKind==nil and native==0,'blocked press released through OSSC')
modeChanges=0
env.beginReadyPress();assert(env.readyProfile==nil)
assert(env.triggerUnprofiled('normal')==false and env.triggerNative('normal')==false)
assert(native==0 and modeChanges==0,'staff entered a native/OSSC fallback')
assert(callbacks.Use(nil,true)==false and env.rawReadyCast==false)
assert(callbacks.OSSC_QuickCast(nil,true)==false,'native OSSC binding bypassed staff gate')
-- Weapon stance still receives ordinary physical attack input.
stance=false;assert(callbacks.Use(nil,true)==true)
stance=true
-- Other enchanted items and ordinary learned spells remain eligible.
chosen={staff=false,type={record=function()return {enchant='native-enchant'}end}};assert(not env.selectedStaffEnchantment())
assert(callbacks.Use(nil,true)==true and callbacks.OSSC_QuickCast(nil,true)==true)
assert(env.triggerUnprofiled('normal') and native==1)
chosen={staff=true};spell='ordinary-spell'
assert(not env.selectedStaffEnchantment() and env.triggerUnprofiled('normal') and native==2)
-- Recheck at release: a selection changed after preparation cannot escape.
spell=nil;assert(env.triggerUnprofiled('normal')==false and native==2)
print('staff selected-enchantment Quick/Ready/native guards and ordinary magic isolation passed')

for _,profile in ipairs(ownedProfiles)do
chosen={ownedHit=true,recordId=profile.recordId};spell=nil;stance=true
local nativeBefore=native
assert(env.selectedStaffEnchantment(),'owned melee selector escaped the existing cast-source guard')
env.beginPress();assert(env.pressKind=='blocked','hit-only selector entered Quick preparation')
env.endPress();assert(env.pressKind==nil)
env.beginReadyPress();assert(env.readyProfile==nil,'hit-only selector entered Prepared/Ready casting')
assert(callbacks.Use(nil,true)==false and callbacks.OSSC_QuickCast(nil,true)==false)
assert(env.triggerUnprofiled('normal')==false and env.triggerNative('normal')==false and native==nativeBefore,
    'hit-only selector entered native/OSSC fallback')
stance=false;assert(callbacks.Use(nil,true)==true,'hit-only selector blocked ordinary physical attacks')
stance=true;spell='ordinary-spell'
assert(not env.selectedStaffEnchantment() and env.triggerUnprofiled('normal') and native==nativeBefore+1,
    'equipped hit-only weapon blocked a learned spell')
spell=nil;chosen={ownedHit=false}
assert(not env.selectedStaffEnchantment() and callbacks.Use(nil,true)==true
    and callbacks.OSSC_QuickCast(nil,true)==true,'unowned item was enrolled into the hit-only guard')
end
print('actual Goldbrand/Eltonbrand Use/Quick/Ready/fallback guards and learned-spell/physical-input isolation passed')
chosen={ownedHit=true,recordId=molag.recordId};spell=nil;stance=true
assert(env.selectedStaffEnchantment(),'Molag escaped the owned selector guard')
assert(callbacks.Use(nil,true)==false and callbacks.OSSC_QuickCast(nil,true)==false)

-- Exercise the actual staff frame/native item-use guard. A hit-only weapon
-- must stay outside equipped() and never start a middle-mouse cast.
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local staffSource=read('scripts/Requiem/staff_test_player.lua')
local sword={recordId=ownedProfiles[1].recordId,ownedHit=true,isValid=function()return true end}
local selected,equippedItem,selectedSpell,spellStance,held=sword,sword,nil,true,false
local starts,sourceChecks=0,0
local owner={object={},controls={use=77},ATTACK_TYPE={NoAttack=0}}
local hitRules={meleeSource=function(item)
    sourceChecks=sourceChecks+1
    if item and item.ownedHit then return {},{},{} end
end}
local frameEnv=setmetatable({isPlayer=true,self=owner,cfg={enabled=true},records={},state=nil,heldLast=false,cooldownUntil=0,
    castingStatus={blocksMagic=function()return false end},
    gameplayInput={allowed=function()return true end},
    heldInput=function()return held end,
    charge={isStaff=function(item)return item and item.staff or false end},
    profiles={forItem=function()return nil end},
    types={Actor={STANCE={Spell=1,Weapon=2},EQUIPMENT_SLOT={CarriedRight=1},
        getEquipment=function()return equippedItem end,getStance=function()return spellStance and 1 or 2 end,
        getSelectedSpell=function()return selectedSpell end,getSelectedEnchantedItem=function()return selected end}},
    require=function(name)assert(name=='scripts.Requiem.bow_enchantments');return hitRules end,
    input={getBooleanActionValue=function()return false end},core={getSimulationTime=function()return 0 end},
    promoteReady=function()end,start=function()starts=starts+1 end,allowed=function()return true end,
    weaponAttackPlaying=function()return false end,
},{__index=_G})
local function staffFunction(first,last)
    local body=assert(staffSource:match('(local function '..first..'%b().-)\nlocal function '..last),first)
    local loader=assert(loadstring(body..'\nreturn '..first));setfenv(loader,frameEnv);frameEnv[first]=loader()
end
staffFunction('equipped','sourceStillEquipped')
staffFunction('frame','update')
for _,profile in ipairs(ownedProfiles)do
sword={recordId=profile.recordId,ownedHit=true,isValid=function()return true end}
selected,equippedItem=sword,sword
owner.controls.use=77;frameEnv.frame();assert(owner.controls.use==0,'native Use could spend the hit-only selector charge')
assert(frameEnv.equipped()==nil,'hit-only weapon entered dedicated Weapon Casting')
frameEnv.cfg.enabled=false;owner.controls.use=77;frameEnv.frame()
assert(owner.controls.use==0,'staff toggle accidentally enabled the owned melee native selector')
frameEnv.cfg.enabled=true
end
selected={staff=true};owner.controls.use=77;frameEnv.frame();assert(owner.controls.use==0,'existing staff guard lost')
selected={ownedHit=false};owner.controls.use=77;frameEnv.frame()
assert(owner.controls.use==77,'foreign/native enchanted item was blocked')
selected={recordId=molag.recordId,ownedHit=true};owner.controls.use=77;frameEnv.frame()
assert(owner.controls.use==0,'owned Molag selector allowed native item use')
selected=sword;selectedSpell='ordinary-spell';sourceChecks=0;owner.controls.use=77;frameEnv.frame()
assert(owner.controls.use==77 and sourceChecks==0,'learned spell cast was blocked')
selectedSpell=nil;spellStance=false;held=true;frameEnv.heldLast=false;owner.controls.use=77;frameEnv.frame()
assert(owner.controls.use==77 and starts==0,'ordinary melee input or middle mouse gained a cast')

-- The actual refund observer must ignore both already-discounted owners. The
-- ordinary native weapon still receives its existing later refund.
local enchantingSource=read('scripts/Requiem/enchanting_player.lua')
local observer=assert(enchantingSource:match('(local function applyWeaponChargeEfficiency%b().-)\nlocal function onMouseWheel'))
local current={id='ordinary',charge=100,isValid=function()return true end}
local reads,writes=0,0
local refundActor={isValid=function()return true end}
local refundContext='player'
local nativeTypes={Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return current end,
    getSelectedEnchantedItem=function()return nil end},Weapon={objectIsInstance=function()return true end}}
nativeTypes.Item={itemData=function(item)return setmetatable({},{__newindex=function(_,key,value)
    assert(refundContext=='global','PLAYER wrote carried ItemData')
    assert(key=='enchantmentCharge');writes=writes+1;item.charge=value
end})end}
local nativeQuote={rechargeInfo=function(item)reads=reads+1;return {currentCharge=item.charge,maxCharge=100}end}
local strike={source=function(item)return item.bow end,meleeSource=function(item)return item.ownedHit end}
local registered={forItem=function(item)return item.staffSelector end}
local costs
local function refundRequire(name)
    if name=='scripts.Requiem.balance_config'then return balance end
    if name=='openmw.types'then return nativeTypes end
    if name=='openmw.self'then return refundActor end
    if name=='openmw.interfaces'then return {RequiemPerks={getEnchantingStatus=function()
        return {fundamentals=true,weaponChargeCostReduction=.4}end}}end
    if name=='scripts.Requiem.pure_bonuses'then return {effectMagnitude=function()return 0 end}end
    if name=='scripts.Requiem.bow_enchantments'then return strike end
    if name=='scripts.Requiem.staff_profiles'then return registered end
    if name=='scripts.Requiem.enchanting_rules'then return nativeQuote end
    if name=='scripts.Requiem.weapon_charge_cost'then return costs end
    error(name)
end
local costLoader=assert(loadfile('scripts/Requiem/weapon_charge_cost.lua'))
setfenv(costLoader,setmetatable({require=refundRequire},{__index=_G}));costs=costLoader()
local refundEnv=setmetatable({self=refundActor,cfg={debugLogging=false},Actor=nativeTypes.Actor,
    Weapon=nativeTypes.Weapon,require=refundRequire,rules=nativeQuote,objKey=function(item)return item.id end,
    core={sendGlobalEvent=function(name,data)
        assert(name=='RequiemEnchantingWeaponChargeObserved')
        refundContext='global';costs.refundNative(data);refundContext='player'
    end},
},{__index=_G})
local loadObserver=assert(loadstring(observer..'\nreturn applyWeaponChargeEfficiency'));setfenv(loadObserver,refundEnv)
local observe=loadObserver()
observe();current.charge=90;observe();assert(math.abs(current.charge-94)<.000001 and writes==1)
current={id=molag.recordId,ownedHit=true,charge=100,isValid=sword.isValid}
reads,writes=0,0;observe();current.charge=90;observe()
assert(current.charge==90 and reads==0 and writes==0,'owned Molag debit received a second charge refund')
for _,fixture in ipairs({{id='goldbrand',kind='ownedHit'},{id='eltonbrand',kind='ownedHit'},{id='razor',kind='ownedHit'},{id='bow',kind='bow'}})do
    current={id=fixture.id,charge=100,isValid=sword.isValid,[fixture.kind]=true}
    reads,writes=0,0;observe();current.charge=94;observe()
    assert(current.charge==94 and reads==0 and writes==0,'owned hit received a second charge discount: '..fixture.id)
end
current={id='staff_hasedoki_unique',staffSelector=true,charge=100,isValid=sword.isValid}
reads,writes=0,0;observe();current.charge=94;observe()
assert(current.charge==94 and reads==0 and writes==0,'paid artifact received a second native refund')
print('actual owned-melee native Use/no middle-mouse guard and single-discount refund exclusion passed')

-- Execute the actual LOAD registration block. Display-only custom effects stay
-- declared, but held selectors must expose no rows or native auto-payment.
local sourceContent=read('scripts/Requiem/content.lua')
local registerBody=assert(sourceContent:match(
    '(local function registerSupernaturalWeaponEffects.-)\nlocal function registerDaedraControlSpells'))
local fireTemplate={id='firedamage',harmful=true,hasMagnitude=true,hasDuration=true}
local originalEnchant={id='goldbrand',type=1,effects={{id='firedamage'}}}
local originalRazor={id="mehrune's razor_en",type=1,effects={{id='disintegratearmor'},{id='weaknesstopoison'},{id='poison'}}}
local originalElton={id='eltonbrand',type=1,effects={{id='firedamage'},{id='fortifyattack'},{id='restorefatigue'}}}
local originalMolag={id='mace of molag bal_en',type=1,effects={{id='absorbattribute'},{id='absorbmagicka'}}}
local content={magicEffects={records={firedamage=fireTemplate,restorehealth={},
    demoralizecreature={},demoralizehumanoid={},dispel={}}},
    enchantments={records={goldbrand=originalEnchant,eltonbrand=originalElton,["mehrune's razor_en"]=originalRazor,
        ['mace of molag bal_en']=originalMolag},TYPE={CastOnStrike=1,CastOnUse=2,ConstantEffect=3}},
    spells={records={},TYPE={Spell=1}},RANGE={Self=0,Touch=1,Target=2}}
local attackSpeedId=balance.pureBonuses.effects.attackSpeed.id
content.magicEffects.records[attackSpeedId]={id=attackSpeedId,original=true}
-- This artifact fixture excludes the independently tested original-payload registrar.
local loadBalance=setmetatable({enchantingMvp=setmetatable({remainingMeleeOnStrike={profiles={}}},
 {__index=balance.enchantingMvp})},{__index=balance})
local loadRegistration=assert(loadstring(registerBody..'\nreturn registerSupernaturalWeaponEffects'))
setfenv(loadRegistration,setmetatable({content=content,balance=loadBalance,LPreferred=function(key,params)
    if key=='GoldbrandEnchantDescription' then return tostring(params.damage)..' fire on hit' end
    if key=='MehrunesRazorEnchantDescription' then return tostring(params.chance)..'%: '..tostring(params.damage)..' irresistible health' end
    return key
end},{__index=_G}))
loadRegistration()()
for _,profile in ipairs(ownedProfiles)do
if not profile.hybridActivation then
-- Hybrids retain all native-use guards above; their sole ENCH LOAD owner and
-- positive activation route are exercised by the dedicated Scourge models.
local marker=assert(content.magicEffects.records[profile.effectId])
local selector=assert(content.enchantments.records[profile.enchantmentId])
local expectedDescription=profile.procChancePercent and profile.procChancePercent..'%: '..profile.damage..' irresistible health'
    or profile.damage..' fire on hit'
assert(marker.template==content.magicEffects.records[profile.markerTemplate or profile.effect]
    and marker.name==profile.nameKey and marker.description==expectedDescription and marker.school=='destruction')
assert(not marker.harmful and not marker.hasMagnitude and not marker.hasDuration
    and marker.isAppliedOnce and not marker.allowsEnchanting and not marker.allowsSpellmaking)
assert(marker.onSelf and not marker.onTouch and not marker.onTarget)
assert(fireTemplate.harmful and fireTemplate.hasMagnitude and fireTemplate.hasDuration,
    'native Fire Damage template was mutated')
assert(selector.type==content.enchantments.TYPE.CastOnUse and selector.isAutocalc==false
    and selector.cost==10 and selector.charge==1000)
assert(#selector.effects==0,'Custom contact selector retained an inert display row')
assert(content.spells.records[profile.hitSpellId]==nil,'weapon payload became a native public spell')
end
end
assert(content.enchantments.records.goldbrand==originalEnchant and content.enchantments.records.eltonbrand==originalElton,
    'museum/shared original ENCH changed')
assert(content.enchantments.records["mehrune's razor_en"]==originalRazor and #originalRazor.effects==3,
    'old native Razor poison/armor enchantment mutated')
assert(#originalElton.effects==3,'source ENCH was overwritten instead of replacing the original item link')
local selector=assert(content.enchantments.records[molag.enchantmentId])
assert(selector.type==content.enchantments.TYPE.CastOnUse and #selector.effects==0
 and selector.cost==15 and selector.charge==1500,'Molag selector advertises native AI effects')
local native=assert(content.enchantments.records[molag.enchantmentId..'_payload'])
assert(native.type==content.enchantments.TYPE.CastOnUse
    and native.isAutocalc==false and native.charge==1500 and native.cost==15)
local byEffect={}
assert(#native.effects==3,'owned Molag must preserve exactly the three approved payloads')
for _,effect in ipairs(native.effects)do
    assert(not byEffect[effect.id] and effect.range==content.RANGE.Touch and effect.area==0)
    byEffect[effect.id]=effect
end
assert(byEffect.soultrap and byEffect.soultrap.duration==3)
for _,id in ipairs({'absorbmagicka','absorbfatigue'})do
    local effect=assert(byEffect[id],id)
    assert(effect.duration==1 and effect.magnitudeMin==25 and effect.magnitudeMax==25)
end
assert(content.enchantments.records['mace of molag bal_en']==originalMolag and #originalMolag.effects==2,
    'shared original Molag ENCH changed')
assert(content.spells.records[molag.hitSpellId]==nil,'owned Molag acquired a duplicate public spell payload')
print('actual reviewed melee LOAD empty CastOnUse 1000/10 selectors, 30/45 Fire and 10%/500 Razor, no old FortifyAttack/RestoreFatigue payload, original-ENCH isolation passed')
print('owned Molag: real Soultrap3s plus fixed25 Magicka/Fatigue for1s, reserve1500/base15, native Use blocked/no second refund and unchanged original ENCH')

do
local native=0
-- Unprofiled fallback uses only the public SFP contract, one debit and one
-- free launch. A failed roll spends its one attempted cost without a payload.
env.I.OSSC=nil
local paid=0
env.I.MagExp_Player.consumeSpellCost=function()paid=paid+1;return true end
env.core.sendGlobalEvent=function(name,data)
 assert(name=='MagExp_CastRequest' and data.isFree==true and data.spellId==spell)
 native=native+1
end
chosen=nil;spell='ordinary-spell'
local before=native
assert(env.triggerUnprofiled('normal') and paid==1 and native==before+1)
env.I.MagExp_Player.Helpers.getSpellCastChance=function()return 0 end
assert(not env.triggerUnprofiled('normal') and paid==2 and native==before+1)
env.I.MagExp_Player.consumeSpellCost=function()paid=paid+1;return false end
assert(not env.triggerUnprofiled('normal') and paid==3 and native==before+1)
print('PASS: no-OSSC unprofiled public SFP launch, one payment, failed chance and unavailable resources')
end
