-- Actual maintained owner, cost/rules, release, LOAD and MWE contracts.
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
local id,eye,muffle='requiem_illusion_blur','requiem_illusion_night_eye','requiem_illusion_muffle'
local def=assert(balance.illusion.spells[id],'Blur maintained definition missing')
local meta,profile=assert(catalog.get(id)),assert(profiles.get(id))
assert(meta.school=='illusion' and meta.rank=='apprentice' and meta.lifetime=='maintained')
assert(meta.tags.maintainedSelfBuff and meta.tags.illusionFamily=='vision' and not meta.tags.concentration)
assert(profile.managedSelfBuff and profile.releaseInterface=='RequiemMaintainedSelfBuff')
assert(profile.type=='release' and profile.releaseExecutor=='self-buff-direct' and profiles.quickCastEnabled(profile))
local empowerment=assert(profiles.empoweredDefinition(profile))
assert(empowerment.requiredPerk=='requiem.illusion.visual_manipulation')
near(profiles.prepareTime(profile,false),.35);near(profiles.prepareTime(profile,true),.35)

local actor={id='player',recordId='test',controls={},isValid=function()return true end}
actor.object=actor
local skill={base=0,modified=0}
local intelligence={base=30,modified=30}
local magicka,aggregate,active,pending,flags,equipment
local paused,dead,queued,failAdd,failModify,failCleanup,serial
local xp,adds,removes,modifies,spellPulses,skillUses,masteryCalls
local mastery,armorTrained,reduction,alcohol='none',false,0,1
local function add(t,data)
    assert(balance.illusion.spells[data.id] and #data.effects==1 and data.effects[1]==0)
    assert(data.caster==actor and data.stackable==false and data.ignoreReflect
        and data.ignoreResistances and data.ignoreSpellAbsorption)
    adds=adds+1;serial=serial+1
    local entry={id=data.id,activeSpellId=serial}
    if queued then pending[#pending+1]=entry else t[serial]=entry end
    if failAdd then error('marker failed after enqueue') end
end
local effects={modify=function(_,delta,effectId)
    assert(delta==math.floor(delta),'maintained effect API takes integer deltas')
    assert(effectId=='requiem_blur' or effectId=='nighteye' or effectId=='requiem_muffle')
    if failModify or (failCleanup and effectId=='requiem_blur' and delta<0) then error('modify failed') end
    modifies=modifies+1;aggregate[effectId]=(aggregate[effectId]or 0)+delta
end,getEffect=function(_,effectId)return {magnitude=aggregate[effectId]or 0}end}
local Actor={EQUIPMENT_SLOT={Helmet=1,Cuirass=2,Greaves=3,Boots=4,
        LeftPauldron=5,RightPauldron=6,LeftGauntlet=7,RightGauntlet=8},
    activeEffects=function()return effects end,activeSpells=function()return active end,
    isDead=function()return dead end,getEquipment=function()return equipment end,
    stats={attributes={intelligence=function()return intelligence end},
        dynamic={magicka=function()return magicka end}}}
local types={Actor=Actor,NPC={stats={skills={illusion=function()return skill end,
    restoration=function()return {base=0}end}}},
    Armor={objectIsInstance=function(o)return o.armor==true end}}
local core={magic={spells={records={}}},isWorldPaused=function()return paused end}
for _,spellId in ipairs({id,eye,muffle})do core.magic.spells.records[spellId]={id=spellId,cost=0}end
local I={RequiemActorPerks={isActive=function(perk)return flags[perk]==true end,
    hasMagicMastery=function(school,rank)
        assert(school=='illusion');masteryCalls[#masteryCalls+1]=rank;return rank==mastery
    end,getArmorCastingPenaltyMultipliers=function()return armorTrained and 0 or 1,1 end},
    RequiemAlcohol={getState=function()return {spellCostMultiplier=alcohol}end},
    RequiemLeveling={addSkillUseXp=function(school,amount,source)
        assert(school=='illusion' and source=='maintained-illusion');xp=xp+amount
    end},RequiemSpellNoise={emitCast=function(spellId)assert(spellId==id);spellPulses=spellPulses+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()skillUses=skillUses+1 end}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=actor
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
    magicka={current=100};aggregate={requiem_blur=7,nighteye=37,requiem_muffle=65,sanctuary=55}
    active=setmetatable({[0]={id='foreign-blur',activeSpellId=0},
        [-1]={id='foreign-eye',activeSpellId=-1},[-2]={id='foreign-muffle',activeSpellId=-2}},
        {__index={add=add,remove=function(t,key)removes=removes+1;t[key]=nil end}})
    pending,flags,equipment,masteryCalls={},{},{},{}
    paused,dead,queued,failAdd,failModify,failCleanup,serial=false,false,false,false,false,false,0
    xp,adds,removes,modifies,spellPulses,skillUses=0,0,0,0,0,0
    mastery,armorTrained,reduction,alcohol='none',false,0,1
    return dofile('scripts/Requiem/maintained_self_buff_actor.lua')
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
    near(aggregate.requiem_blur,7);near(aggregate.nighteye,37);near(aggregate.requiem_muffle,65)
    assert(count(id)==0 and count(eye)==0 and count(muffle)==0);foreign()
end

local provider=fresh()
for _,base in ipairs({0,25,50,100,200})do
    skill.base,skill.modified=base,10000;flags={}
    local preview=rules.preview(actor,id,false)
    near(preview.upkeep,2);assert(preview.magnitude==20 and not preview.empoweredAvailable)
    flags={['requiem.illusion.acoustic_manipulation']=true,['requiem.illusion.emotional_manipulation']=true}
    near(rules.preview(actor,id,false).upkeep,2)
    assert(not rules.preview(actor,id,true).empoweredAvailable)
    flags={['requiem.illusion.visual_manipulation']=true}
    preview=rules.preview(actor,id,true)
    near(preview.upkeep,3*(1-.25*math.min(base,100)/100));assert(preview.magnitude==40)
end
skill.base=100;flags={};mastery='novice'
near(rules.preview(actor,id,false).upkeep,2)
mastery='apprentice';near(rules.preview(actor,id,false).upkeep,.9)
for _,rank in ipairs(masteryCalls)do assert(rank=='apprentice','Blur used wrong mastery rank')end
flags={['requiem.illusion.visual_manipulation']=true}
near(rules.preview(actor,id,false).upkeep,.675)
intelligence.modified=80
near(rules.preview(actor,id,false).upkeep,.675*derived.intelligenceSpellCostMultiplier(80))
intelligence.modified=30;mastery='none';flags={}
local item={armor=true,weight=10};equipment={[4]=item,[8]=item}
local common=costs.getCostBreakdown(id,2)
near(common.armorEffectiveWeight,10)
near(rules.preview(actor,id,false).upkeep,common.finalCostRaw)
assert(common.rank=='apprentice' and common.armorMultiplier>1)
equipment={};reduction=20;alcohol=1.3
near(rules.preview(actor,id,false).upkeep,2*.8*1.3)
report('PASS: real Blur rules/common costs, apprentice-only mastery, Vision-only base-skill upkeep, fixed20/40, Intelligence/armor/equipment once')

for _,fps in ipairs({30,60,144})do
    provider=fresh()
    assert(provider.interface.applied(id,false) and provider.interface.applied(eye,false)
        and provider.interface.applied(muffle,false))
    near(aggregate.requiem_blur,27);near(aggregate.nighteye,87);near(aggregate.requiem_muffle,115)
    assert(adds==3 and xp==0 and magicka.current==100)
    for _=1,fps*10 do provider.engineHandlers.onUpdate(1/fps)end
    near(magicka.current,60);near(xp,3)
    assert(count(id)==1 and count(eye)==1 and count(muffle)==1)
    stopAll(provider)
end
report('PASS: three real maintained buffs retain independent ownership, foreign aggregates and FPS-independent combined cost/effect-time XP')

provider=fresh();flags={['requiem.illusion.visual_manipulation']=true};skill.base=100
assert(provider.interface.applied(id,true));provider.engineHandlers.onUpdate(1)
near(aggregate.requiem_blur,47);near(magicka.current,97.75);near(xp,.1)
flags={};provider.engineHandlers.onUpdate(1)
near(aggregate.requiem_blur,47);near(magicka.current,94.75);near(xp,.2)
magicka.current=0;assert(provider.interface.applied(id,false))
near(aggregate.requiem_blur,7);near(xp,.2);foreign()
provider=fresh();assert(not provider.interface.applied(id,true) and not provider.interface.applied(id,false,{kind='scroll'}))
assert(xp==0 and adds==0 and aggregate.requiem_blur==7)
report('PASS: empowered strength freezes while live upkeep loses respec discount; zero-Magicka toggle works, unauthorized empowerment/scrolls fail before ownership')

provider=fresh()
for _,spellId in ipairs({id,eye,muffle})do assert(provider.interface.applied(spellId,false))end
provider.engineHandlers.onUpdate(.25)
local saved=provider.engineHandlers.onSave()
local beforeMagicka,beforeXp,beforeAdds,beforeModifies=magicka.current,xp,adds,modifies
provider.engineHandlers.onLoad(saved)
assert(adds==beforeAdds and modifies==beforeModifies);near(magicka.current,beforeMagicka);near(xp,beforeXp)
paused=true;provider.engineHandlers.onUpdate(40);paused=false
near(magicka.current,beforeMagicka);near(xp,beforeXp)
removeMarker(id);provider.engineHandlers.onUpdate(1)
near(aggregate.requiem_blur,7);near(aggregate.nighteye,87);near(aggregate.requiem_muffle,115)
near(magicka.current,beforeMagicka-2);near(xp,beforeXp+.2)
assert(not provider.interface.isActive(id) and provider.interface.isActive(eye) and provider.interface.isActive(muffle))
stopAll(provider)
provider=fresh();for _,spellId in ipairs({id,eye,muffle})do assert(provider.interface.applied(spellId,false))end
magicka.current=2.5;provider.engineHandlers.onUpdate(1)
near(magicka.current,0);near(xp,.15);stopAll(provider)
provider.engineHandlers.onUpdate(1);near(xp,.15)
report('PASS: three-buff current save/pause/source Dispel, no native re-add/double delta/XP replay, deterministic final shared-Magicka fractions and same-frame cleanup')

provider=fresh();assert(provider.interface.applied(eye,false))
queued,failAdd=true,true;assert(not provider.interface.applied(id,false))
near(aggregate.requiem_blur,7);assert(not provider.interface.isActive(id))
flush();failAdd=false;provider.engineHandlers.onUpdate(.1)
assert(count(id)==0 and provider.interface.isActive(eye));near(xp,.01);foreign();stopAll(provider)
provider=fresh();queued=true;assert(provider.interface.applied(id,false))
provider.engineHandlers.onUpdate(.2);near(xp,0);near(magicka.current,100)
saved=provider.engineHandlers.onSave();provider.engineHandlers.onLoad(saved)
assert(adds==1 and aggregate.requiem_blur==27)
flush();queued=false;provider.engineHandlers.onUpdate(.25)
near(xp,.025);near(magicka.current,99.5);stopAll(provider)
provider=fresh();assert(provider.interface.applied(id,false))
saved=provider.engineHandlers.onSave();saved.states[id].markerElapsed=balance.illusion.markerRenewalSeconds
provider.engineHandlers.onLoad(saved);beforeModifies=modifies
provider.engineHandlers.onUpdate(.01)
assert(adds==2 and modifies==beforeModifies and count(id)==1);near(aggregate.requiem_blur,27)
stopAll(provider)
provider=fresh();assert(provider.interface.applied(id,false));failCleanup=true
assert(not provider.interface.stop(id,'test') and not provider.interface.isActive(id))
provider.engineHandlers.onUpdate(1);near(xp,0);near(magicka.current,100)
failCleanup=false;provider.engineHandlers.onUpdate(.1);stopAll(provider)
for _,reason in ipairs({'disabled-load','death','inactive'})do
    provider=fresh();for _,spellId in ipairs({id,eye,muffle})do assert(provider.interface.applied(spellId,false))end
    if reason=='disabled-load' then
        saved=provider.engineHandlers.onSave();balance.illusion.enabled=false;provider.engineHandlers.onLoad(saved)
        provider.engineHandlers.onUpdate(1);balance.illusion.enabled=true
    elseif reason=='death' then dead=true;provider.engineHandlers.onUpdate(1)
    else provider.engineHandlers.onInactive()end
    near(xp,0);near(magicka.current,100);stopAll(provider)
end
report('PASS: queued marker confirmation/current load, failed add/orphan isolation, renewal without added strength, cleanup retry and disabled/death/inactive cleanup')

provider=fresh();I.RequiemMaintainedSelfBuff=provider.interface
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
for _,perk in ipairs({'none','requiem.illusion.acoustic_manipulation','requiem.illusion.emotional_manipulation',
    'requiem.illusion.visual_manipulation'})do
    flags={[perk]=true};assert(releaseEnv.empoweredForReady(profile)==(perk==empowerment.requiredPerk))
end
for _,empowered in ipairs({false,true})do
    flags={['requiem.illusion.visual_manipulation']=empowered}
    for _,prepared in ipairs({false,true})do
        local token;if prepared then token='prepared';tokens[token]=true end
        beforeAdds,beforeXp=adds,xp
        assert(releaseEnv.executeProfiledRelease(id,profile,'blur-test',empowered,empowerment,token))
        assert(adds==beforeAdds+1 and xp==beforeXp and skillUses==0)
        near(aggregate.requiem_blur,7+(empowered and 40 or 20));provider.interface.stop(id,'test')
    end
end
flags={};tokens.failed=true;failAdd=true
assert(not releaseEnv.executeProfiledRelease(id,profile,'blur-test',false,empowerment,'failed'))
failAdd=false;provider.engineHandlers.onUpdate(.1)
assert(commits==4 and refunds==1 and spellPulses==4 and skillUses==0 and next(tokens)==nil)
near(aggregate.requiem_blur,7)
local npcEnv=setmetatable({I=I,profiles=profiles,lower=function(v)return tostring(v or ''):lower()end,
    perkActive=function(perk)return flags[perk]==true end},{__index=_G})
local npcSource=read('scripts/Requiem/casting_controller_npc.lua')
extract(npcSource,'chooseMode','executeDirect',npcEnv);extract(npcSource,'executeDirect','clearState',npcEnv)
assert(npcEnv.chooseMode(profile,'empowered')==nil)
flags={['requiem.illusion.visual_manipulation']=true}
assert(npcEnv.chooseMode(profile,'empowered')=='empowered')
assert(npcEnv.chooseMode(profile,'quick')=='quick')
assert(npcEnv.executeDirect(id,'self-buff-direct',{profile=profile,empowered=true}))
near(aggregate.requiem_blur,47);stopAll(provider)
report('PASS: real Normal/Quick/Prepared Empowered release routes, Vision-only permission, one provider application/no cast XP, failed-apply refund and NPC shared owner')

local contentSource=read('scripts/Requiem/content.lua')
local content={RANGE={Self=0},magicEffects={records={}},spells={TYPE={Spell=0},records={}}}
local effectDef=assert(balance.pureBonuses.effects.blur,'Blur custom aggregate definition missing')
local nativeTemplate={id=effectDef.template};content.magicEffects.records[effectDef.template]=nativeTemplate
content.magicEffects.records.fortifymagicka={id='fortifymagicka'}
local locChunk=assert(loadstring('return '..assert(contentSource:match('local effectLocalization%s*=%s*(%b{})'))))
local contentEnv=setmetatable({content=content,balance=balance,effectLocalization=locChunk(),
    L=function(k)return k end,LPreferred=function(k)return k end,
    requiemDebugEnabled=function()return false end},{__index=_G})
local registerEffect=extract(contentSource,'registerPureEffect','registerTestSpell',contentEnv)
assert(registerEffect('blur',effectDef))
local custom=assert(content.magicEffects.records.requiem_blur)
assert(custom.template==nativeTemplate and not custom.harmful and custom.school=='illusion')
assert(custom.unreflectable and not custom.allowsSpellmaking and not custom.allowsEnchanting)
assert(content.magicEffects.records[effectDef.template]==nativeTemplate,'native cosmetic template was modified')
local register=extract(contentSource,'registerCuratedIllusionSpell','registerCuratedAlterationSpell',contentEnv)
assert(register(meta))
local record=assert(content.spells.records[id]);local marker=assert(content.magicEffects.records[id..'_selector'])
assert(record.cost==0 and not record.isAutocalc and record.alwaysSucceedFlag and not record.starterSpellFlag)
assert(#record.effects==1 and record.effects[1].id==id..'_selector')
assert(record.effects[1].range==content.RANGE.Self and record.effects[1].area==0)
assert(record.effects[1].duration==balance.illusion.markerDurationSeconds)
assert(record.effects[1].magnitudeMin==1 and record.effects[1].magnitudeMax==1)
assert(marker.template==custom and not marker.harmful and marker.onSelf and not marker.onTouch and not marker.onTarget)
assert(not marker.allowsSpellmaking and not marker.allowsEnchanting)
local starter=0;for _,spell in ipairs(catalog.implemented())do if spell.id==id then starter=starter+1 end end
assert(starter==1 and #catalog.implemented()+#balance.magic.alteration.testBootstrap.additionalSpellIds==133)
assert(balance.magic.alteration.testBootstrap.debugCarryWeightBonus==50000)
report('PASS: actual LOAD custom aggregate and one inert Self marker, native template preservation, no payload duplication and starter133 with testing carry retained')

provider=fresh();local mwSource=read('scripts/Requiem/magic_window_extender_integration.lua')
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
local originalCap=balance.combat.avoidance.maxChance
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
    for _,case in ipairs({{false,'none',2,3,0,.75,'2','3'},
            {true,'none',1.5,2.25,25,.75,'1.5','2.25'},
            {true,'apprentice',.675,1.0125,25,.75,'0.68','1.01'},
            {false,'none',2,3,0,.65,'2','3'}})do
        skill.base=100;flags={['requiem.illusion.visual_manipulation']=case[1]};mastery=case[2]
        balance.combat.avoidance.maxChance=case[6]
        near(rules.preview(actor,id,false).upkeep,case[3]);near(rules.preview(actor,id,true).upkeep,case[4])
        local layout={name='tooltip',content={{name='effects',props={text='86400 seconds'}}}}
        uiEnv.makeTooltipModifier(mw)(id,layout)
        local block=assert(uiEnv.findNamedLayout(layout,'requiemSpellInfo'));local rows,texts={},{}
        for _,line in ipairs(block.content)do
            assert(not rows[line.name]);rows[line.name]=line;local text=assert(line.props.text);texts[#texts+1]=text
            assert(not text:find('{[%w_]+}'))
            for value in text:gmatch('[^\n]+')do local _,n=value:gsub('[^\128-\191]','');assert(n<=58,lang..' overflow: '..value)end
        end
        local function flat(name)return assert(rows[name],name..' row missing').props.text:gsub('\n',' ')end
        assert(flat(def.tooltipPrefix..'Normal'):find('20',1,true))
        assert(flat(def.tooltipPrefix..'Empowered'):find('40',1,true))
        assert(flat(def.tooltipPrefix..'Normal'):find(case[7]..(lang=='ru' and ' магии/с' or ' Magicka/s'),1,true),
            'normal rate row: '..flat(def.tooltipPrefix..'Normal'))
        assert(flat(def.tooltipPrefix..'Empowered'):find(case[8]..(lang=='ru' and ' магии/с' or ' Magicka/s'),1,true),
            'empowered rate row: '..flat(def.tooltipPrefix..'Empowered'))
        assert(flat('requiemIllusionFamilyScaling'):find(tostring(case[5]),1,true))
        assert(flat('requiemMaintainedScope'):find(tostring(case[6]*100)..'%',1,true),
            'Blur scope ignored the centralized avoidance cap')
        assert(rows.requiemMaintainedToggle and rows.requiemMaintainedExperience and rows.requiemFinalCost)
        assert(not rows.requiemChannelHold and not rows.requiemReleaseHold and not rows.requiemNightEyeNormal and not rows.requiemMuffleNormal)
        assert(not uiEnv.findNamedLayout(layout,'effects') and not table.concat(texts,'\n'):find('86400',1,true))
    end
end
balance.combat.avoidance.maxChance=originalCap
report('PASS: actual MWE RU/EN Blur20/40%, apprentice cost and live Vision upkeep, compact hands-free/effect-time XP rows without native service lifetime')
