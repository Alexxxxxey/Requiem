-- Actual maintained owner/cost, stealth, input/release, LOAD and MWE contracts.
-- Engine queues/effect aggregation are modeled; native gameplay is not claimed.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function extract(source,name,nextName,env)
    local body=assert(source:match('(local function '..name..'%b().-)\nlocal function '..nextName),name)
    local chunk=assert(loadstring(body..'\nreturn '..name));setfenv(chunk,env)
    local fn=chunk();env[name]=fn;return fn
end
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local id,eye,muffle,blur='requiem_illusion_invisibility','requiem_illusion_night_eye','requiem_illusion_muffle','requiem_illusion_blur'
local def=assert(balance.illusion.spells[id],'Invisibility maintained definition missing')
local meta,profile=assert(catalog.get(id)),assert(profiles.get(id))
assert(meta.school=='illusion' and meta.rank=='adept' and meta.lifetime=='maintained')
assert(meta.tags.maintainedSelfBuff and meta.tags.illusionFamily=='vision' and not meta.tags.concentration)
assert(profile.managedSelfBuff and profile.releaseInterface=='RequiemMaintainedSelfBuff')
assert(profile.type=='release' and profile.releaseExecutor=='self-buff-direct' and profiles.quickCastEnabled(profile))
assert(not profiles.empoweredDefinition(profile),'Invisibility must have no empowered mode')
near(profiles.prepareTime(profile,false),.35);near(profiles.prepareTime(profile,true),.35)

local actor={id='player',recordId='test',controls={sneak=true,movement=0,sideMovement=0},cell={isExterior=false},isValid=function()return true end}
actor.object=actor
local skill={base=0,modified=0}
local intelligence={base=30,modified=30}
local magicka,aggregate,active,pending,flags,equipment
local paused,dead,queued,failAdd,failModify,failCleanup,serial
local xp,adds,removes,modifies,spellPulses,skillUses,masteryCalls
local mastery,armorTrained,reduction,alcohol='none',false,0,1
local inputState,triggerHandlers,controlSwitches,uiMode={},{},{},nil
local function add(t,data)
    assert(balance.illusion.spells[data.id] and #data.effects==1 and data.effects[1]==0)
    assert(data.caster==actor and data.stackable==false and data.ignoreReflect
        and data.ignoreResistances and data.ignoreSpellAbsorption)
    adds=adds+1;serial=serial+1
    local entry={id=data.id,activeSpellId=serial,caster=data.caster}
    if queued then pending[#pending+1]=entry else t[serial]=entry end
    if failAdd then error('marker failed after enqueue') end
end
local effects={modify=function(_,delta,effectId)
    assert(delta==math.floor(delta),'maintained effect API takes integer deltas')
    assert(effectId=='chameleon' or effectId=='requiem_blur' or effectId=='nighteye' or effectId=='requiem_muffle')
    if failModify or (failCleanup and effectId=='chameleon' and delta<0) then error('modify failed') end
    modifies=modifies+1;aggregate[effectId]=(aggregate[effectId]or 0)+delta
end,getEffect=function(_,effectId)return {magnitude=aggregate[effectId]or 0}end}
local Actor={STANCE={Nothing=0,Weapon=1,Spell=2},getStance=function()return actor.stance or 0 end,
    getSelectedSpell=function()return actor.selectedSpell end,EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,
        LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},
    activeEffects=function()return effects end,activeSpells=function()return active end,
    isDead=function()return dead end,getEquipment=function()return equipment end,
    getCurrentSpeed=function()return 0 end,spells=function()return {}end,
    stats={attributes={intelligence=function()return intelligence end},
        dynamic={magicka=function()return magicka end}}}
local types={Actor=Actor,NPC={stats={skills={illusion=function()return skill end,
    sneak=function()return {base=100,damage=0,modifier=0,progress=0}end,
    restoration=function()return {base=0}end}}},
    Armor={TYPE={Shield='shield'},record=function()return {type='cuirass'}end,
    objectIsInstance=function(o)return o.armor==true end},
    Light={objectIsInstance=function()return false end},
    Player={objectIsInstance=function(o)return o==actor end,CONTROL_SWITCH={Controls='controls',Fighting='fighting',Magic='magic'},
    getControlSwitch=function(_,key)return controlSwitches[key]~=false end}}
local snapshots={}
local core={magic={spells={records={}},EFFECT_TYPE={Invisibility='invisibility',Chameleon='chameleon'}},
    getGameTime=function()return 43200 end,isWorldPaused=function()return paused end,
    sendGlobalEvent=function(name,data)assert(name=='RequiemPlayerStealthProfileUpdate');snapshots[#snapshots+1]=data end}
for _,spellId in ipairs({id,eye,muffle,blur})do core.magic.spells.records[spellId]={id=spellId,cost=0}end
local I={RequiemActorPerks={isActive=function(perk)return flags[perk]==true end,
    hasMagicMastery=function(school,rank)
        assert(school=='illusion');masteryCalls[#masteryCalls+1]=rank;return rank==mastery
    end,getArmorCastingPenaltyMultipliers=function()return armorTrained and 0 or 1,1 end},
    RequiemAlcohol={getState=function()return {spellCostMultiplier=alcohol}end},
    RequiemLeveling={addSkillUseXp=function(school,amount,source)
        assert(school=='illusion' and source=='maintained-illusion');xp=xp+amount
    end},RequiemSpellNoise={getState=function()return {multiplier=1.5,spellId='fireball',school='destruction'}end,emitCast=function(spellId)assert(spellId==id);spellPulses=spellPulses+1 end},
    RequiemWeaponNoise={getState=function()return {multiplier=2.25,weaponClass='twoHanded',recordId='test'}end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()skillUses=skillUses+1 end}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
I.RequiemPerks=I.RequiemActorPerks
package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=actor
package.loaded['openmw.nearby']={items={}};package.loaded['openmw.util']={}
package.loaded['openmw.animation']={}
package.loaded['openmw.input']={ACTION={Use='use',Activate='activate'},
    isActionPressed=function(action)return inputState[action]==true end,
    getBooleanActionValue=function(action)return inputState[action:lower()]==true end,
    registerTriggerHandler=function(key,callback)triggerHandlers[key]=callback end}
package.loaded['openmw.async']={callback=function(_,fn)return fn end}
I.UI={getMode=function()return uiMode end}
package.loaded['scripts.Requiem.armor_class']={getSkillId=function()return 'lightarmor'end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.armor_weight']={
    getItemBreakdown=function(_,item)return {effectiveWeight=item.weight,skillId='lightarmor'}end,
    getArmorSkillId=function()return 'lightarmor'end}
package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end,
    effectMagnitude=function(_,key)
        assert(key=='spellCostReduction' or key=='spellCostReductionIllusion')
        return key=='spellCostReduction' and reduction or 0
    end}
local rules=require('scripts.Requiem.illusion_rules')
local costs=require('scripts.Requiem.magic_cost_rules')
local derived=require('scripts.Requiem.derived_attributes')
local function fresh()
    skill.base,skill.modified=0,0;intelligence.base,intelligence.modified=30,30
    magicka={current=100};aggregate={chameleon=0,invisibility=0,requiem_blur=7,nighteye=37,requiem_muffle=65,sanctuary=55}
    active=setmetatable({[0]={id='foreign-blur',activeSpellId=0,caster={}},
        [-1]={id='foreign-eye',activeSpellId=-1},[-2]={id='foreign-muffle',activeSpellId=-2}},
        {__index={add=add,remove=function(t,key)removes=removes+1;t[key]=nil end,
        isSpellActive=function(t,spellId)for _,e in pairs(t)do if e.id==spellId then return true end end;return false end}})
    pending,flags,equipment,masteryCalls={},{},{},{}
    paused,dead,queued,failAdd,failModify,failCleanup,serial=false,false,false,false,false,false,0
    xp,adds,removes,modifies,spellPulses,skillUses=0,0,0,0,0,0
    mastery,armorTrained,reduction,alcohol='none',false,0,1
    inputState,triggerHandlers,controlSwitches,uiMode={},{},{},nil;actor.stance=0;actor.selectedSpell=nil;actor.controls={sneak=true,movement=0,sideMovement=0}
    I.RequiemStealth=nil
    local provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
    I.RequiemMaintainedSelfBuff=provider.interface
    local stealth=dofile('scripts/Requiem/stealth_player.lua');I.RequiemStealth=stealth.interface
    stealth.engineHandlers.onInit();snapshots={}
    return provider,stealth
end
local function flush()for _,entry in ipairs(pending)do active[entry.activeSpellId]=entry end;pending={}end
local function count(spellId)local n=0;for _,entry in pairs(active)do if entry.id==spellId then n=n+1 end end;return n end
local function removeMarker(spellId)for key,entry in pairs(active)do if entry.id==spellId then active[key]=nil end end end
local function foreign()
    assert(active[0].id=='foreign-blur' and active[-1].id=='foreign-eye' and active[-2].id=='foreign-muffle')
    near(aggregate.sanctuary,55)
end
local function stopAll(provider)
    provider.interface.stop(nil,'test')
    near(aggregate.chameleon,0);near(aggregate.requiem_blur,7);near(aggregate.nighteye,37);near(aggregate.requiem_muffle,65)
    assert(count(id)==0 and count(eye)==0 and count(muffle)==0 and count(blur)==0);foreign()
end


local provider,stealth=fresh()
for _,base in ipairs({0,25,50,100,200})do
    skill.base,skill.modified=base,10000;flags={}
    local preview=rules.preview(actor,id,false)
    near(preview.upkeep,3);assert(preview.magnitude==74 and not preview.empoweredAvailable)
    for _,perk in ipairs({'requiem.illusion.acoustic_manipulation','requiem.illusion.emotional_manipulation','requiem.illusion.mind_manipulation'})do
        flags={[perk]=true};near(rules.preview(actor,id,false).upkeep,3)
    end
    flags={['requiem.illusion.visual_manipulation']=true}
    for _,empowered in ipairs({false,true})do
        preview=rules.preview(actor,id,empowered)
        near(preview.upkeep,3*(1-.25*math.min(base,100)/100))
        assert(preview.magnitude==74 and not preview.empoweredAvailable,'forged empowered preview changed fixed Invisibility')
    end
end
skill.base=100;flags={};mastery='apprentice'
near(rules.preview(actor,id,false).upkeep,3)
mastery='adept';near(rules.preview(actor,id,false).upkeep,1.35)
for _,rank in ipairs(masteryCalls)do assert(rank=='adept','Invisibility used wrong mastery rank')end
flags={['requiem.illusion.visual_manipulation']=true}
near(rules.preview(actor,id,false).upkeep,1.0125)
intelligence.modified=80
near(rules.preview(actor,id,false).upkeep,1.0125*derived.intelligenceSpellCostMultiplier(80))
intelligence.modified=30;mastery='none';flags={}
local item={armor=true,weight=10};equipment={[4]=item,[8]=item}
local common=costs.getCostBreakdown(id,3)
assert(common.rank=='adept' and common.armorMultiplier>1);near(common.armorEffectiveWeight,10)
near(rules.preview(actor,id,false).upkeep,common.finalCostRaw)
equipment={};reduction=20;alcohol=1.3
near(rules.preview(actor,id,false).upkeep,3*.8*1.3)
report('PASS: real fixed Invisibility rules, no empowerment, base-only Vision upkeep and shared Adept/Intelligence/armor/equipment/cost modifiers')

local function profileState(sneak)
    actor.controls.sneak=sneak
    return stealth.interface.getProfile()
end
local function checkHearing(p,before)
    near(p.emittedNoiseMultiplier,before.emittedNoiseMultiplier)
    near(p.spellNoiseMultiplier,1.5);near(p.weaponNoiseMultiplier,2.25)
end
for _,fps in ipairs({30,60,144})do
    provider,stealth=fresh()
    local before=profileState(true)
    assert(provider.interface.applied(id,false))
    near(aggregate.chameleon,74);assert(adds==1 and xp==0 and magicka.current==100)
    provider.engineHandlers.onUpdate(0)
    assert(provider.interface.isConcealed())
    local p=profileState(true)
    assert(p.invisibilityActive and p.invisibilityCombatCompatible and p.invisibilitySource=='requiem')
    checkHearing(p,before)
    for _=1,fps*10 do provider.engineHandlers.onUpdate(1/fps)end
    near(magicka.current,70);near(xp,1)
    assert(provider.interface.isConcealed() and count(id)==1)
    -- Equipment and selected casting state are irrelevant to maintained ownership.
    equipment={[4]={armor=true,weight=1}};actor.controls.sneak=false
    assert(provider.interface.isConcealed() and provider.interface.isActive(id))
    local outside=profileState(false);assert(outside.invisibilityActive)
    near(outside.spellNoiseMultiplier,1.5);near(outside.weaponNoiseMultiplier,2.25)
    magicka.current=0;assert(provider.interface.applied(id,false),'empty Magicka prevented own toggle')
    near(aggregate.chameleon,0);assert(not provider.interface.isConcealed())
    near(xp,1);foreign()
end
report('PASS: confirmed maintained concealment gives74 cosmetic Chameleon without native hidden threshold, hands-free/equipment continuation, independent hearing and30/60/144FPS paid XP')

for _,foreignCham in ipairs({0,20,74,100})do
    provider,stealth=fresh();aggregate.chameleon=foreignCham
    active[-3]={id='foreign-chameleon',activeSpellId=-3,caster={}}
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    near(aggregate.chameleon,math.max(74,foreignCham))
    assert(provider.interface.isConcealed())
    local saved=provider.engineHandlers.onSave();local a,m=adds,modifies
    provider.engineHandlers.onLoad(saved);provider.engineHandlers.onUpdate(0)
    assert(adds==a and modifies==m and active[-3].id=='foreign-chameleon')
    provider.interface.stop(id,'test');near(aggregate.chameleon,foreignCham)
    assert(not provider.interface.isConcealed() and active[-3].id=='foreign-chameleon')
    assert(profileState(false).invisibilityActive==(foreignCham>=75))
end
provider,stealth=fresh()
local legacy=balance.stealthPrototype.stealthSkillTestBootstrap.invisibilityTestSpellId
assert(legacy and legacy~=id and profiles.get(legacy).releaseInterface~='RequiemMaintainedSelfBuff')
aggregate.chameleon=74;active[-3]={id=legacy,activeSpellId=-3,caster=actor}
assert(profileState(false).invisibilitySource=='requiem')
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(.5)
near(aggregate.chameleon,74);near(xp,.05);near(magicka.current,98.5)
provider.interface.stop(id,'test');near(aggregate.chameleon,74)
assert(active[-3].id==legacy and profileState(false).invisibilityActive)
aggregate.chameleon=0;active[-3]=nil;assert(not profileState(false).invisibilityActive)
-- Recompose just our current delta as external cosmetics start/expire.
provider,stealth=fresh();aggregate.chameleon=74
active[-3]={id=legacy,activeSpellId=-3,caster=actor}
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(.25)
near(aggregate.chameleon,74);assert(provider.engineHandlers.onSave().states[id].magnitude==0)
aggregate.chameleon=0;active[-3]=nil;provider.engineHandlers.onUpdate(.25)
near(aggregate.chameleon,74);assert(provider.interface.isConcealed())
aggregate.chameleon=104;active[-3]={id='foreign-thirty',activeSpellId=-3,caster={}}
provider.engineHandlers.onUpdate(.25);near(aggregate.chameleon,74)
assert(provider.engineHandlers.onSave().states[id].magnitude==44)
local dynamicSaved=provider.engineHandlers.onSave();local dynamicAdds,dynamicMods=adds,modifies
provider.engineHandlers.onLoad(dynamicSaved);provider.engineHandlers.onUpdate(0)
assert(adds==dynamicAdds and modifies==dynamicMods);near(aggregate.chameleon,74)
aggregate.chameleon=44;active[-3]=nil;provider.engineHandlers.onUpdate(.25)
near(aggregate.chameleon,74);provider.interface.stop(id,'test');near(aggregate.chameleon,0)
assert(xp==.1 and not profileState(false).invisibilityActive)
provider,stealth=fresh();aggregate.invisibility=1
active[-3]={id='foreign-native-invisibility',activeSpellId=-3}
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
assert(profileState(false).invisibilitySource=='requiem+native' and not profileState(false).invisibilityCombatCompatible)
provider.interface.stop(id,'test');near(aggregate.invisibility,1)
assert(profileState(false).invisibilitySource=='native' and active[-3])
report('PASS: exact owned Chameleon contribution/current save cleanup, foreign magic preserved, legacy74+maintained does not create148 native hiding and old expiry remains independent')

provider,stealth=fresh();queued=true
active[-3]={id=id,activeSpellId=-3,caster={}}
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(.1)
assert(not provider.interface.isConcealed(),'foreign same-ID marker confirmed our queued cast')
near(xp,0);near(magicka.current,100)
flush();queued=false;provider.engineHandlers.onUpdate(.1);assert(provider.interface.isConcealed())
provider.interface.stop(id,'test');assert(active[-3] and active[-3].caster~=actor,'foreign same-ID marker removed')
near(aggregate.chameleon,0)
provider,stealth=fresh();queued=true
assert(provider.interface.applied(id,false))
assert(not provider.interface.isConcealed(),'queued marker already concealed')
provider.engineHandlers.onUpdate(.2);near(xp,0);near(magicka.current,100)
local saved=provider.engineHandlers.onSave();local a,m=adds,modifies
provider.engineHandlers.onLoad(saved)
assert(not provider.interface.isConcealed() and adds==a and modifies==m)
paused=true;provider.engineHandlers.onUpdate(40);paused=false
near(xp,0);near(magicka.current,100)
flush();queued=false;provider.engineHandlers.onUpdate(.25)
assert(provider.interface.isConcealed());near(xp,.025);near(magicka.current,99.25)
saved=provider.engineHandlers.onSave();a,m=adds,modifies
provider.engineHandlers.onLoad(saved)
assert(adds==a and modifies==m and xp==.025)
provider.engineHandlers.onUpdate(.25);near(xp,.05);near(magicka.current,98.5)
removeMarker(id);provider.engineHandlers.onUpdate(.5)
near(aggregate.chameleon,0);near(xp,.05);near(magicka.current,98.5)
assert(not provider.interface.isConcealed());foreign()
provider,stealth=fresh();assert(provider.interface.applied(id,false));magicka.current=1.5
provider.engineHandlers.onUpdate(1)
near(magicka.current,0);near(xp,.05);near(aggregate.chameleon,0)
provider.engineHandlers.onUpdate(1);near(xp,.05)
report('PASS: queued exact-marker confirmation, current save/load without reinjection or XP replay, paused/unconfirmed no payment, Dispel and partial final-Magicka stop')

provider,stealth=fresh();queued,failAdd=true,true
assert(not provider.interface.applied(id,false));near(aggregate.chameleon,0)
flush();failAdd=false;provider.engineHandlers.onUpdate(.1)
assert(count(id)==0 and not provider.interface.isConcealed());near(xp,0)
provider,stealth=fresh();assert(provider.interface.applied(id,false));failCleanup=true
assert(not provider.interface.stop(id,'test') and not provider.interface.isConcealed())
provider.engineHandlers.onUpdate(1);near(xp,0);near(magicka.current,100)
failCleanup=false;provider.engineHandlers.onUpdate(.1);near(aggregate.chameleon,0)
for _,reason in ipairs({'disabled-load','death','inactive','missing-marker'})do
    provider,stealth=fresh();assert(provider.interface.applied(id,false))
    if reason=='disabled-load' then
        saved=provider.engineHandlers.onSave();balance.illusion.enabled=false
        provider.engineHandlers.onLoad(saved);provider.engineHandlers.onUpdate(1);balance.illusion.enabled=true
    elseif reason=='death' then dead=true;provider.engineHandlers.onUpdate(1)
    elseif reason=='inactive' then provider.engineHandlers.onInactive()
    else removeMarker(id);provider.engineHandlers.onUpdate(balance.illusion.sourceGraceSeconds+1)end
    near(xp,0);near(magicka.current,100);near(aggregate.chameleon,0)
    assert(not provider.interface.isActive(id) and not provider.interface.isConcealed());foreign()
end
provider,stealth=fresh()
for _,spellId in ipairs({id,eye,muffle,blur})do assert(provider.interface.applied(spellId,false))end
provider.engineHandlers.onUpdate(1);near(magicka.current,93);near(xp,.4)
provider.interface.stop(id,'test');near(aggregate.chameleon,0)
assert(provider.interface.isActive(eye) and provider.interface.isActive(muffle) and provider.interface.isActive(blur))
stopAll(provider)
report('PASS: failed-add/orphan and cleanup-retry, disabled/death/inactive/missing marker, concurrent four-buff ownership with foreign sources retained')
provider,stealth=fresh();I.RequiemMaintainedSelfBuff=provider.interface
local commits,refunds,reserves=0,0,0
local tokens={}
local releaseEnv=setmetatable({profiles=profiles,I=I,self=actor,Actor=Actor,core=core,cfg=balance.magicCasting,
    number=function(v,d)return tonumber(v)or d end,requiemDebugEnabled=function()return false end,
    ui={showMessage=function()end},L=function(k)return k end,
    hasPerk=function(perk)return flags[perk]==true end,
    reserveDirectMagicCost=function(spellId,mult)
        assert(spellId==id and (mult==1 or mult==1.5));reserves=reserves+1
        local token='release-'..reserves;tokens[token]=true;return true,token,0
    end,commitReservedMagicCost=function(token)assert(tokens[token]);tokens[token]=nil;commits=commits+1;return true end,
    refundReservedMagicCost=function(token)assert(tokens[token]);tokens[token]=nil;refunds=refunds+1;return true end,
    commitDirectMagicCost=function()error('managed release paid outside refundable reservation')end,
    playPreparedReleaseSound=function()end,setCastMode=function()end,
},{__index=_G})
local controller=read('scripts/Requiem/casting_controller_player.lua')
extract(controller,'executeProfiledRelease','requestScrollRelease',releaseEnv)
extract(controller,'empoweredForReady','channelSpellProvider',releaseEnv)
flags={['requiem.illusion.visual_manipulation']=true}
assert(not releaseEnv.empoweredForReady(profile))
local animation=require('scripts.Requiem.cast_animation')
for _,mode in ipairs({'quick','preparedNormal'})do
    assert(animation.resolve(profile,mode),'normal/quick animation missing')
end
assert(not profiles.empoweredDefinition(profile))
for _,prepared in ipairs({false,true})do
    local token;if prepared then token='prepared';tokens[token]=true end
    local beforeAdds,beforeXp=adds,xp
    assert(releaseEnv.executeProfiledRelease(id,profile,'invisibility-test',false,nil,token))
    assert(adds==beforeAdds+1 and xp==beforeXp and skillUses==0)
    near(aggregate.chameleon,74);provider.interface.stop(id,'test')
end
flags={};tokens.failed=true;failAdd=true
assert(not releaseEnv.executeProfiledRelease(id,profile,'invisibility-test',false,nil,'failed'))
failAdd=false;provider.engineHandlers.onUpdate(.1)
assert(commits==2 and refunds==1 and spellPulses==2 and skillUses==0 and next(tokens)==nil)
near(aggregate.chameleon,0)
assert(not provider.interface.applied(id,true),'forged empowerment acquired invisibility')
assert(not provider.interface.applied(id,false,{kind='scroll'}),'unsupported maintained scroll acquired invisibility')
report('PASS: real Quick/Normal release and animation route, one refundable managed application, own-toggle path and no empowered/cast-XP/native duplicate')


local contentSource=read('scripts/Requiem/content.lua')
local content={RANGE={Self=0},magicEffects={records={chameleon={id='chameleon',school='illusion'}}},
    spells={TYPE={Spell=0},records={}}}
local nativeTemplate=content.magicEffects.records.chameleon
local contentEnv=setmetatable({content=content,balance=balance,LPreferred=function(k)return k end,
    requiemDebugEnabled=function()return false end},{__index=_G})
local register=extract(contentSource,'registerCuratedIllusionSpell','registerCuratedAlterationSpell',contentEnv)
assert(register(meta))
local record=assert(content.spells.records[id]);local marker=assert(content.magicEffects.records[id..'_selector'])
assert(record.cost==0 and not record.isAutocalc and record.alwaysSucceedFlag and not record.starterSpellFlag)
assert(#record.effects==1 and record.effects[1].id==id..'_selector')
assert(record.effects[1].range==content.RANGE.Self and record.effects[1].area==0)
assert(record.effects[1].duration==balance.illusion.markerDurationSeconds)
assert(record.effects[1].magnitudeMin==1 and record.effects[1].magnitudeMax==1)
assert(marker.template==nativeTemplate and not marker.harmful and marker.onSelf and not marker.onTouch and not marker.onTarget)
assert(not marker.allowsSpellmaking and not marker.allowsEnchanting)
assert(content.magicEffects.records.chameleon==nativeTemplate and not nativeTemplate.template)
local starter,illusions=0,0
for _,spell in ipairs(catalog.implemented())do
    if spell.id==id then starter=starter+1 end
    if spell.school=='illusion' then illusions=illusions+1 end
end
assert(starter==1 and illusions==21)
assert(balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
local legacyFound=false
for _,spellId in ipairs(balance.magic.alteration.testBootstrap.additionalSpellIds)do if spellId==legacy then legacyFound=true end end
assert(legacyFound,'legacy invisibility utility starter removed')
report('PASS: actual LOAD Invisibility one inert Self selector, native Chameleon untouched, unique starter/Illusion21 plus original invisibility utility and test carry retained')

provider,stealth=fresh();local mwSource=read('scripts/Requiem/magic_window_extender_integration.lua')
local uiEnv=setmetatable({balance=balance,spellCatalog=catalog,self=actor,core=core,
    I={RequiemMagicCost={getCostBreakdown=costs.getCostBreakdown}},
    ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(v)return v end},
    util={round=function(v)return math.floor(v+.5)end,vector2=function(x,y)return {x,y}end},
    rankL10nKeys=catalog.rankNameKeys,alterationPerks=require('scripts.Requiem.alteration_perks'),
    knock=require('scripts.Requiem.knock'),perkActive=function(perk)return flags[perk]==true end,
    hasAlterationPerk=function()return false end,channelPreview=function()return nil end,
    summonDurationPreview=function()return nil end,boundDurationPreview=function()return nil end,
    mageArmorDurationPreview=function()return nil end},{__index=_G})
for _,pair in ipairs({{'number','rankLabel'},{'rankLabel','rounded'},{'rounded','percentFromMultiplier'},
    {'percentFromMultiplier','breakdown'},
    {'secondsLabel','textLine'},{'textLine','intervalV'},{'intervalV','findNamedLayout'},
    {'findNamedLayout','insertBeforeEffects'},{'insertBeforeEffects','removeNativeEffectsBlock'},
    {'removeNativeEffectsBlock','abilityCooldownLabel'},{'makeTooltipModifier','customPercentEffectIds'}})do
    extract(mwSource,pair[1],pair[2],uiEnv)
end
local breakdown=assert(loadstring(assert(mwSource:match('(local function breakdown.-)\nlocal alterationPerks'))..'\nreturn breakdown'))
setfenv(breakdown,uiEnv);uiEnv.breakdown=breakdown()
local mw={Templates={BASE={textNormal={}}},Constants={Colors={DEFAULT='normal',POSITIVE='positive'}}}
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],lang..' duplicate '..key);strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    assert(strings[meta.nameKey] and strings[meta.descriptionKey])
    uiEnv.l10n=function(key,params)
        return (assert(strings[key],lang..' missing '..tostring(key)):gsub('{([%w_]+)}',function(k)
            return tostring(assert(params and params[k],key..' missing '..k))end))
    end
    for _,case in ipairs({{false,'none','3',0},{true,'none','2.25',25},{true,'adept','1.01',25}})do
        skill.base=100;flags={['requiem.illusion.visual_manipulation']=case[1]};mastery=case[2]
        local layout={name='tooltip',content={{name='effects',props={text='86400 seconds Chameleon74'}}}}
        uiEnv.makeTooltipModifier(mw)(id,layout)
        local block=assert(uiEnv.findNamedLayout(layout,'requiemSpellInfo'));local rows,texts={},{}
        for _,line in ipairs(block.content)do
            assert(not rows[line.name]);rows[line.name]=line;local text=assert(line.props.text);texts[#texts+1]=text
            assert(not text:find('{[%w_]+}'))
            for value in text:gmatch('[^\n]+')do local _,n=value:gsub('[^\128-\191]','');assert(n<=58,lang..' overflow: '..value)end
        end
        local function flat(name)return assert(rows[name],name..' row missing').props.text:gsub('\n',' ')end
        assert(flat(def.tooltipPrefix..'Normal'):find(case[3]..(lang=='ru' and ' магии/с' or ' Magicka/s'),1,true))
        assert(flat('requiemIllusionFamilyScaling'):find(tostring(case[4]),1,true))
        assert(rows.requiemMaintainedToggle and rows.requiemMaintainedExperience and rows.requiemFinalCost)
        assert(rows.requiemMaintainedScope and not rows[def.tooltipPrefix..'Empowered'])
        assert(not rows.requiemChannelHold and not rows.requiemReleaseHold)
        local joined=table.concat(texts,'\n')
        assert(not uiEnv.findNamedLayout(layout,'effects') and not joined:find('86400',1,true))
        assert(not joined:find('74',1,true),'technical cosmetic74 visible in ordinary tooltip')
    end
end
report('PASS: actual MWE RU/EN Adept/fixed concealment/hands-free/rate/live Vision rows fit, no empowered row or technical Chameleon/marker lifetime')

-- Native weapon/action dispatch is represented only by the assertion *after*
-- the real PLAYER handlers. No hit or successful interaction is required.
for _,weapon in ipairs({'unarmed','sword','bow','crossbow'})do
    provider,stealth=fresh();assert(provider.interface.applied(id,false) and provider.interface.applied(eye,false))
    provider.engineHandlers.onUpdate(0);actor.stance=Actor.STANCE.Weapon
    actor.weaponClass=weapon;inputState.use=true
    local publications=#snapshots
    provider.engineHandlers.onFrame()
    assert(not provider.interface.isConcealed() and not provider.interface.isActive(id),weapon..' attempt remained invisible')
    assert(provider.interface.isActive(eye) and xp==0 and aggregate.chameleon==0)
    assert(#snapshots>publications and not snapshots[#snapshots].invisibilityActive,
        'weapon dispatch reached stale shared stealth profile')
    provider.interface.stop(eye,'test')
end
for _,mode in ipairs({'primary-trigger','legacy-action'})do
    provider,stealth=fresh();assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    local dispatch=mode=='primary-trigger' and assert(triggerHandlers.Activate)
        or function()provider.engineHandlers.onInputAction('activate')end
    dispatch() -- The eventual container/pickup activation may be blocked.
    assert(not provider.interface.isActive(id) and not provider.interface.isConcealed() and xp==0)
    assert(not snapshots[#snapshots].invisibilityActive,'blocked activation still published concealment')
end
for _,gate in ipairs({'pause','ui','controls','fighting','spell-prepare'})do
    provider,stealth=fresh();assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    actor.stance=Actor.STANCE.Weapon;inputState.use=true
    if gate=='pause' then paused=true
    elseif gate=='ui' then uiMode='Inventory'
    elseif gate=='controls' then controlSwitches.controls=false
    elseif gate=='fighting' then controlSwitches.fighting=false
    else actor.stance=Actor.STANCE.Spell end
    provider.engineHandlers.onFrame();provider.engineHandlers.onInputAction('use')
    assert(provider.interface.isConcealed(),gate..' caused an attack despite closed control/stance gate')
    if gate~='fighting' and gate~='spell-prepare' then triggerHandlers.Activate();assert(provider.interface.isConcealed())end
    paused=false;uiMode=nil;controlSwitches={};provider.interface.stop(id,'test')
end
report('PASS: real PLAYER before-dispatch Use/frame and Activate trigger/action hooks reveal on melee/unarmed/ranged misses/blocked interactions, preserve other buffs, and respect pause/UI/control/preparation gates')

-- Use the real shared pronunciation hook, including its disabled/quiet gates.
-- Every runtime consumer calls this interface only on an actual release/start.
local oldNoise=I.RequiemSpellNoise
core.magic.effects={records={nativeharm={id='nativeharm',school='illusion',harmful=true},
    nativefriendly={id='nativefriendly',school='illusion',harmful=false}}}
for _,spellId in ipairs({id,eye,'requiem_illusion_fear_target','requiem_illusion_sleep_target','requiem_illusion_calm_mass','requiem_illusion_fear_mass','requiem_illusion_frenzy_mass','requiem_illusion_sleep_mass','requiem_illusion_nightmare','requiem_illusion_courage_touch','requiem_firesparks'})do
    core.magic.spells.records[spellId]={id=spellId,cost=0,effects={{id='nativefriendly'}}}
end
core.magic.spells.records['native-hostile']={id='native-hostile',effects={{id='nativeharm'}}}
core.magic.spells.records['native-friendly']={id='native-friendly',effects={{id='nativefriendly'}}}
local nativeSkillUsed,nativeKey
I.AnimationController={addTextKeyHandler=function(_,fn)nativeKey=fn end}
package.loaded['openmw.debug']={isGodMode=function()return false end}
I.SkillProgression.addSkillUsedHandler=function(fn)nativeSkillUsed=fn end
local noise=dofile('scripts/Requiem/spell_noise_player.lua')
I.RequiemSpellNoise=noise.interface
local noiseCfg=balance.stealthPrototype.spellCastingNoise
local originalNoiseEnabled=noiseCfg.enabled
for _,case in ipairs({{spell='requiem_illusion_fear_target'},
        {spell='requiem_illusion_fear_target',quiet=true},
        {spell='requiem_illusion_fear_target',disabled=true},
        {spell='requiem_illusion_sleep_target'},
        {spell='requiem_illusion_sleep_target',quiet=true},
        {spell='requiem_illusion_sleep_target',disabled=true},
        {spell='requiem_illusion_calm_mass'},
        {spell='requiem_illusion_calm_mass',quiet=true},
        {spell='requiem_illusion_calm_mass',disabled=true},
        {spell='requiem_illusion_fear_mass'},
        {spell='requiem_illusion_fear_mass',quiet=true},
        {spell='requiem_illusion_fear_mass',disabled=true},
        {spell='requiem_illusion_frenzy_mass'},
        {spell='requiem_illusion_frenzy_mass',quiet=true},
        {spell='requiem_illusion_frenzy_mass',disabled=true},
        {spell='requiem_illusion_sleep_mass'},
        {spell='requiem_illusion_sleep_mass',quiet=true},
        {spell='requiem_illusion_sleep_mass',disabled=true},
        {spell='requiem_illusion_nightmare'},
        {spell='requiem_illusion_nightmare',quiet=true},
        {spell='requiem_illusion_nightmare',disabled=true},{spell='native-hostile'}})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    flags={[noiseCfg.quietIllusionPerkId]=case.quiet==true};noiseCfg.enabled=case.disabled~=true
    noise.interface.emitCast(case.spell,false)
    assert(not provider.interface.isConcealed() and aggregate.chameleon==0 and xp==0)
    if case.quiet then assert(noise.interface.getState().silent and noise.interface.getState().multiplier==0)end
end
noiseCfg.enabled=originalNoiseEnabled
for _,spellId in ipairs({eye,'requiem_illusion_courage_touch','native-friendly'})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    noise.interface.emitCast(spellId,false)
    assert(not provider.interface.isConcealed() and aggregate.chameleon==0,'successful spell did not reveal: '..spellId)
    provider.interface.stop(id,'test')
end
provider,stealth=fresh();noise.engineHandlers.onInit()
assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
local beforeXp=xp
assert(releaseEnv.executeProfiledRelease(id,profile,'own-toggle',false,nil))
assert(not provider.interface.isActive(id) and xp==beforeXp and aggregate.chameleon==0)
assert(noise.interface.getState().spellId==id,'own recast did not use the same harmless cast classification')
report('PASS: actual shared spell-noise release hook reveals hostile catalog/native spells before silence/disabled gates, reveals friendly casts and preserves own toggle without extra XP')

-- Rejected stream delivery must preserve concealment.
local channelSource=read('scripts/Requiem/detect_channel_player.lua')
local startAllowed,animated,streamAccepted,channelStarts=true,true,true,0
local channelEnv
channelEnv=setmetatable({I=I,Actor=Actor,self=actor,balance=balance,
    castingStatus={blocksMagic=function()return false end,magicAttempt=function()return true end,blocksSpell=function()return false end},
    providers={test={name='test',spellId='requiem_firesparks',effectId='fire',magnitude=1,
        channel={stream=true,upkeepPerSecond=10}}},
    number=function(v,d)return tonumber(v)or d end,
    canStart=function()return startAllowed,'blocked' end,
    isStaffSource=function()return false end,chargeApi=function()return nil end,
    validScrollSource=function()return true end,removeOwned=function()return true end,
    modifyEffect=function()return true end,animationStart=function()return animated end,
    ui={showMessage=function()end},L=function(k)return k end,
    castVfx={maintainHands=function()end,start=function()end},
    costRules={getChannelCost=function(_,rate)return rate end},log=function()end,
    channelRules={},refreshMovement=function()end,stop=function()channelEnv.activeProvider=nil end,
    stream={start=function(spellId)
        assert(spellId=='requiem_firesparks' and provider.interface.isConcealed()
            and snapshots[#snapshots].invisibilityActive,'stream preflight revealed the caster')
        channelStarts=channelStarts+1;return streamAccepted
    end},
},{__index=_G})
Actor.canMove=function()return true end
extract(channelSource,'start','setExternalActive',channelEnv)
for _,failure in ipairs({'canStart','animation','delivery','none'})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    channelEnv.activeProvider=nil;startAllowed=failure~='canStart';animated=failure~='animation';streamAccepted=failure~='delivery'
    local starts=channelStarts
    local ok=channelEnv.start('test','channel-prepared',{})
    assert(ok==(failure=='none'))
    if failure=='canStart' or failure=='animation' then
        assert(provider.interface.isConcealed() and channelStarts==starts,'failed preflight revealed without an accepted attack start')
    else assert(provider.interface.isConcealed()==(failure=='delivery') and channelStarts==starts+1 and xp==0)end
    provider.interface.stop(id,'test')
end
I.RequiemSpellNoise=oldNoise
report('PASS: actual DetectChannel start→real shared pronunciation→maintained owner ordering; no preflight reveal, failed delivery stays hidden, accepted stream reveals')

-- Run the actual targeted release, including fixed-scroll identity/preflight.
-- Transport remains a spy: this checks reveal ordering, not native projectiles.
I.RequiemSpellNoise=noise.interface
local scrollAuthorized,boltAccepted,boltCalls,rayImmediate=true,true,0,false
local pendingRay
local scrollConsumed=0
local scrollSource={kind='scroll',token=1,recordId='requiem_scroll_firebolt'}
local vector=setmetatable({normalize=function(v)return v end},{__mul=function(a)return a end,__add=function(a)return a end})
I.RequiemChannelScrolls={isActiveSource=function(s)return scrollAuthorized and s==scrollSource end,
    consumeRelease=function(s)assert(s==scrollSource);scrollConsumed=scrollConsumed+1;return true end}
local targetEnv=setmetatable({I=I,self=actor,core=core,profiles=profiles,catalog=catalog,
    cfg=balance.magicCasting.targeted,scrollRules=require('scripts.Requiem.channel_scroll_rules'),
    knock=require('scripts.Requiem.knock'),restorationPerks={healingSpell=function()return false end},
    pending={},sequence=0,generation=0,finish=function()end,
    elementalAim={resolveBolt=function()return vector,vector end},
    ownedDelivery={emitBolt=function(spellId,_,_,_,empowered,source)
        assert(spellId=='requiem_firebolt' and empowered==false and source==scrollSource)
        assert(provider.interface.isConcealed(),'offensive scroll revealed before launch succeeded')
        boltCalls=boltCalls+1;return boltAccepted
    end},
    camera={getPosition=function()return vector end,viewportToWorldVector=function()return vector end},
    util={vector2=function()return {}end},async={callback=function(_,f)return f end},
    nearby={asyncCastRenderingRay=function(callback)
        pendingRay=callback
        if rayImmediate then callback({hitObject=actor,hitPos=vector})end
    end},
},{__index=_G})
extract(read('scripts/Requiem/targeted_spells_player.lua'),'release','result',targetEnv)
core.magic.spells.records.requiem_firebolt={id='requiem_firebolt',effects={{id='nativeharm'}}}
for _,case in ipairs({'unauthorized','launch-failed','launched'})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    scrollAuthorized=case~='unauthorized';boltAccepted=case~='launch-failed';local before=boltCalls
    local accepted=targetEnv.release('requiem_firebolt',true,nil,scrollSource)
    assert(accepted==(case=='launched'))
    if case=='unauthorized' then assert(provider.interface.isConcealed() and boltCalls==before)
    else assert(provider.interface.isConcealed()==(case=='launch-failed') and boltCalls==before+1 and xp==0)end
    provider.interface.stop(id,'test')
end
-- A paid Knock scroll reveals once with either callback ordering.
core.magic.spells.records.requiem_alt_knock_1={id='requiem_alt_knock_1',effects={{id='nativefriendly'}}}
local dispatched=0
local sendEvent=core.sendGlobalEvent
core.sendGlobalEvent=function(name,data)
    if name=='RequiemTargetedSpellCast' then
        assert(data.spellId=='requiem_alt_knock_1' and data.castSource.recordId==scrollSource.recordId)
        assert(scrollConsumed==1 and noise.interface.getState().spellId==data.spellId)
        assert(not provider.interface.isConcealed(),'accepted Knock scroll did not reveal')
        dispatched=dispatched+1
    else sendEvent(name,data)end
end
for _,immediate in ipairs({false,true})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    local knockScroll=assert(require('scripts.Requiem.channel_scroll_rules').bySpell('requiem_alt_knock_1'))
    scrollSource={kind='scroll',token=2,recordId=knockScroll.recordId}
    scrollAuthorized,rayImmediate,scrollConsumed=true,immediate,0
    local before=dispatched
    assert(targetEnv.release('requiem_alt_knock_1',true,nil,scrollSource))
    if not immediate then assert(dispatched==before);pendingRay({hitObject=actor,hitPos=vector})end
    assert(dispatched==before+1 and scrollConsumed==1 and not provider.interface.isConcealed() and xp==0)
    provider.interface.stop(id,'test')
end
core.sendGlobalEvent=sendEvent;I.RequiemSpellNoise=oldNoise
report('PASS: actual targeted scroll identity/preflight→shared noise→offensive launch ordering; failed launch and unauthorized source stay hidden, accepted immediate/async Knock reveals')

-- Input alone must preserve concealment for both native and managed casts.
I.RequiemSpellNoise=noise.interface
for _,spellId in ipairs({'native-hostile','native-friendly','requiem_firebolt',id,'requiem_firesparks'})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    actor.stance=Actor.STANCE.Spell;actor.selectedSpell=assert(core.magic.spells.records[spellId])
    local beforeAdds,beforeXp=adds,xp
    provider.engineHandlers.onInputAction('use') -- Spell stance is not a weapon.
    noise.engineHandlers.onInputAction('use')
    assert(provider.interface.isConcealed(),spellId..' input attempt revealed before success')
    assert(adds==beforeAdds and xp==beforeXp)
    if spellId=='native-hostile' or spellId=='native-friendly' then
        nativeSkillUsed('illusion',{useType=1,scale=1})
        assert(not provider.interface.isConcealed(),'confirmed native cast failed to reveal')
    end
    if spellId~='native-hostile' and spellId~='native-friendly' then
        assert(noise.interface.getState().remaining==0,'managed preparation emitted/revealed before release')
    end
    provider.interface.stop(id,'test')
end
core.magic.SPELL_TYPE={Spell=0,Power=5};core.magic.RANGE={Self=0,Touch=1,Target=2}
local guaranteed={id='native-guaranteed',type=0,alwaysSucceedFlag=true,cost=10,effects={{range=0}}}
for _,case in ipairs({'mana','silence','wrong-key','release'}) do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    actor.stance=Actor.STANCE.Spell;actor.selectedSpell=guaranteed
    magicka.current=case=='mana' and 1 or 50
    aggregate.silence=case=='silence' and 1 or 0
    noise.engineHandlers.onInputAction('use')
    assert(provider.interface.isConcealed())
    nativeKey('spellcast',case=='wrong-key' and 'target release' or 'spellcast: self release')
    assert(provider.interface.isConcealed()==(case~='release'),case)
end
I.RequiemSpellNoise=oldNoise

-- A failed synchronous recapping write cannot erase tracked native ownership,
-- charge another frame, or advertise full concealment during cleanup retry.
provider,stealth=fresh();assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
aggregate.chameleon=104;active[-3]={id='foreign-thirty',activeSpellId=-3,caster={}}
failModify=true;provider.engineHandlers.onUpdate(1)
assert(not provider.interface.isConcealed() and not provider.interface.isActive(id))
local failedSaved=provider.engineHandlers.onSave()
assert(failedSaved.states[id].stopping and failedSaved.states[id].magnitude==74)
near(aggregate.chameleon,104);near(xp,0);near(magicka.current,100)
provider.engineHandlers.onLoad(failedSaved);failModify=false;provider.engineHandlers.onUpdate(1)
near(aggregate.chameleon,30);assert(active[-3] and count(id)==0 and not provider.interface.isConcealed())
near(xp,0);near(magicka.current,100)
report('PASS: native Use-attempt gate, managed Spell preparation deferred to release, and current-save reconcile-failure cleanup retains only foreign Chameleon')


-- Raw native InputEvent is delivered before engine GUI/magic controls checks.
-- This guard must not reveal merely by clicking a menu or disabled controls.
I.RequiemSpellNoise=noise.interface
for _,gate in ipairs({'pause','ui','controls','magic','dead'})do
    provider,stealth=fresh();noise.engineHandlers.onInit()
    assert(provider.interface.applied(id,false));provider.engineHandlers.onUpdate(0)
    actor.stance=Actor.STANCE.Spell;actor.selectedSpell=core.magic.spells.records['native-hostile']
    if gate=='pause' then paused=true
    elseif gate=='ui' then uiMode='Inventory'
    elseif gate=='controls' then controlSwitches.controls=false
    elseif gate=='magic' then controlSwitches.magic=false
    else dead=true end
    noise.engineHandlers.onInputAction('use')
    assert(provider.interface.isActive(id) and aggregate.chameleon==74 and noise.interface.getState().remaining==0,
        gate..' native raw input revealed despite engine blocking cast')
    near(xp,0);near(magicka.current,100)
    paused,dead=false,false;uiMode=nil;controlSwitches={};provider.interface.stop(id,'test')
end
I.RequiemSpellNoise=oldNoise
report('PASS: real raw-native Use input pause/GUI/Controls/Magic/dead guards prevent menu clicks/disabled casting from revealing or emitting noise')
