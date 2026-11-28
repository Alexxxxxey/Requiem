-- Actual maintained provider -> custom aggregate -> actual stealth resolver,
-- followed by real LOAD/release/MWE branches. Native engine/UI are mocked.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function near(a,b)assert(type(a)=='number' and math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local function extract(source,name,nextName,env)
    local body=assert(source:match('(local function '..name..'%b().-)\nlocal function '..nextName),name)
    local loader=assert(loadstring(body..'\nreturn '..name));setfenv(loader,env)
    local fn=loader();env[name]=fn;return fn
end
local balance=require('scripts.Requiem.balance_config')
local id,eye='requiem_illusion_muffle','requiem_illusion_night_eye'
local def=assert(balance.illusion.spells[id],'maintained Muffle config absent')
assert(def.effectId=='requiem_muffle' and def.normalMagnitude==50 and def.empoweredMagnitude==100)
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local profile,meta=assert(profiles.get(id)),assert(catalog.get(id))
assert(profile.managedSelfBuff and profile.releaseInterface=='RequiemMaintainedSelfBuff')
assert(meta.school=='illusion' and meta.rank=='novice' and meta.lifetime=='maintained')
local empower=assert(profiles.empoweredDefinition(profile))
assert(empower.requiredPerk=='requiem.illusion.acoustic_manipulation')

local magicka={current=100,base=100,modifier=0}
local native={requiem_muffle=0,nighteye=37}
local sneakStat={base=100,modifier=0,damage=0,progress=.4}
local illusionStat={base=25,modified=250}
local heavy,racial,paused,dead=false,false,false,false
local xp,nativeAdds,nativeRemoves,skillUsed,spellPulses=0,0,0,0,0
local flags={}
local costFactor=1
local snapshots={}
local actor={id='player',controls={sneak=true},cell={isExterior=false},
    isValid=function()return true end}
actor.object=actor
local serial=0
local active=setmetatable({[0]={id='external-potion',activeSpellId=0,temporary=true}}, {__index={
    add=function(t,data)
        assert(balance.illusion.spells[data.id] and data.effects[1]==0 and #data.effects==1)
        assert(data.caster==actor and data.stackable==false and data.ignoreReflect)
        nativeAdds=nativeAdds+1;serial=serial+1
        t[serial]={id=data.id,activeSpellId=serial,temporary=true}
    end,
    remove=function(t,key)nativeRemoves=nativeRemoves+1;t[key]=nil end,
    isSpellActive=function(t,spellId)
        for _,entry in pairs(t)do if entry.id==spellId then return true end end
        return false
    end,
}})
local effects={modify=function(_,delta,effectId)
    assert(delta==math.floor(delta),'native delta must be an integer')
    assert(effectId=='requiem_muffle' or effectId=='nighteye')
    native[effectId]=(native[effectId]or 0)+delta
end,getEffect=function(_,effectId)return {magnitude=native[effectId]or 0}end}
local Actor={activeEffects=function()return effects end,activeSpells=function()return active end,
    spells=function()return racial and {req_race_khajiit_grace={}}or {}end,
    getEquipment=function()return heavy and {{type='Armor'}}or {}end,
    getCurrentSpeed=function()return 0 end,isDead=function()return dead end,
    stats={dynamic={magicka=function()return magicka end}},}
local types={Actor=Actor,
    NPC={stats={skills={sneak=function()return sneakStat end,illusion=function()return illusionStat end,
        restoration=function()return {base=0}end}}},
    Armor={TYPE={Shield='shield'},objectIsInstance=function(o)return o.type=='Armor'end,
        record=function()return {type='cuirass'}end},Light={objectIsInstance=function()return false end}}
local core={magic={spells={records={[id]={id=id,cost=0},[eye]={id=eye,cost=0}}}},
    getGameTime=function()return 43200 end,isWorldPaused=function()return paused end,
    sendGlobalEvent=function(name,data)
        assert(name=='RequiemPlayerStealthProfileUpdate');snapshots[#snapshots+1]=data
    end}
local I={RequiemPerks={isActive=function(perk)return flags[perk]==true end},
    RequiemLeveling={getSkillBase=function(skill)assert(skill=='sneak');return sneakStat.base end,
        addSkillUseXp=function(school,amount)
            assert(school=='illusion');xp=xp+amount
        end},
    RequiemSpellNoise={getState=function()return {multiplier=1.5,spellId='fireball',school='destruction'}end,
        emitCast=function(spellId)assert(spellId==id);spellPulses=spellPulses+1 end},
    RequiemWeaponNoise={getState=function()return {multiplier=2.25,weaponClass='twoHanded',recordId='test-weapon'}end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()skillUsed=skillUsed+1 end}}
package.loaded['openmw.types']=types;package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']=I;package.loaded['openmw.self']=actor
package.loaded['openmw.nearby']={items={}};package.loaded['openmw.util']={}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
package.loaded['scripts.Requiem.armor_class']={getSkillId=function()return 'heavyarmor'end}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(spellId,rate)
    assert(balance.illusion.spells[spellId]);return rate*costFactor
end}
local rules=require('scripts.Requiem.illusion_rules')
local provider=dofile('scripts/Requiem/maintained_self_buff_actor.lua')
I.RequiemMaintainedSelfBuff=provider.interface
local stealth=dofile('scripts/Requiem/stealth_player.lua')
I.RequiemStealth=stealth.interface
stealth.engineHandlers.onInit()
local function state(sneak)
    actor.controls.sneak=sneak
    return stealth.interface.getProfile()
end
local function checkNoise(p,percent,sneak)
    near(p.muffleMagicActivePercent,math.min(100,percent))
    near(p.muffleMagicPercent,sneak and math.min(100,percent)or 0)
    near(p.emittedNoiseMultiplier,sneak and balance.stealthPrototype.sneakMovementNoiseMultiplier
        *(1-math.min(100,percent)/100)or 1)
    near(p.spellNoiseMultiplier,1.5);near(p.weaponNoiseMultiplier,2.25)
end
for _,external in ipairs({0,50,100})do
    for _,isEmpowered in ipairs({false,true})do
        native.requiem_muffle=external;racial=external==50
        flags={['requiem.illusion.acoustic_manipulation']=isEmpowered}
        local beforeXp,adds=xp,nativeAdds
        assert(provider.interface.applied(id,isEmpowered))
        near(native.requiem_muffle,external+(isEmpowered and 100 or 50))
        assert(nativeAdds==adds+1 and xp==beforeXp,'activation must add only its marker with no cast XP')
        for _,sneak in ipairs({false,true})do
            for _,armor in ipairs({false,true})do
                heavy=armor
                checkNoise(state(sneak),external+(isEmpowered and 100 or 50),sneak)
            end
        end
        local saved=provider.engineHandlers.onSave()
        provider.engineHandlers.onLoad(saved)
        near(native.requiem_muffle,external+(isEmpowered and 100 or 50))
        provider.engineHandlers.onUpdate(.25)
        near(xp-beforeXp,def.xpPerSecond*.25)
        assert(provider.interface.applied(id,false)) -- recast toggles off even if perk changed
        near(native.requiem_muffle,external)
        checkNoise(state(true),external,true)
        assert(active[0].id=='external-potion','foreign source was removed')
    end
end
heavy,racial=false,false;flags={}
native.requiem_muffle=0
assert(provider.interface.applied(id,false) and provider.interface.applied(eye,false))
near(native.requiem_muffle,50);near(native.nighteye,87)
provider.interface.stop(id,'test')
near(native.requiem_muffle,0);near(native.nighteye,87)
assert(provider.interface.isActive(eye) and not provider.interface.isActive(id))
provider.interface.stop(eye,'test');near(native.nighteye,37)
assert(skillUsed==0)
report('PASS: actual provider/custom aggregate/stealth chain; Sneak-only50/100 clamp, foreign Khajiit/boots magnitude, heavy armor, independent spell/weapon noise, save/toggle and concurrent Night Eye ownership')

-- An actual controller release must delegate marker/delta/XP ownership once.
local commits,refunds=0,0
local ownedTokens={}
local releaseEnv=setmetatable({profiles=profiles,I=I,self=actor,Actor=Actor,core=core,
    cfg=balance.magicCasting,number=function(v,d)return tonumber(v)or d end,
    requiemDebugEnabled=function()return false end,ui={showMessage=function()end},L=function(k)return k end,
    playPreparedReleaseSound=function()end,setCastMode=function()end,
    hasPerk=function(perk)return flags[perk]==true end,
    reserveDirectMagicCost=function(spellId)
        assert(spellId==id);ownedTokens.quick=true;return true,'quick',0
    end,
    commitReservedMagicCost=function(token)
        assert(ownedTokens[token]);ownedTokens[token]=nil;commits=commits+1;return true
    end,
    refundReservedMagicCost=function(token)
        assert(ownedTokens[token]);ownedTokens[token]=nil;refunds=refunds+1;return true
    end,
    commitDirectMagicCost=function()error('managed Muffle used irrevocable native payment')end,
},{__index=_G})
local controller=read('scripts/Requiem/casting_controller_player.lua')
extract(controller,'executeProfiledRelease','requestScrollRelease',releaseEnv)
extract(controller,'empoweredForReady','channelSpellProvider',releaseEnv)
flags={['requiem.illusion.visual_manipulation']=true}
assert(not releaseEnv.empoweredForReady(profile),'Vision must not empower Muffle')
flags={['requiem.illusion.acoustic_manipulation']=true}
assert(releaseEnv.empoweredForReady(profile))
for _,empowered in ipairs({false,true})do
    local beforeXp,adds,pulses=xp,nativeAdds,spellPulses
    assert(releaseEnv.executeProfiledRelease(id,profile,'test',empowered,empower))
    assert(nativeAdds==adds+1 and spellPulses==pulses+1 and xp==beforeXp and skillUsed==0)
    near(native.requiem_muffle,empowered and 100 or 50)
    provider.interface.stop(id,'test');near(native.requiem_muffle,0)
end
flags={};ownedTokens.prepared=true
local beforeXp,adds=xp,nativeAdds
assert(not releaseEnv.executeProfiledRelease(id,profile,'test',true,empower,'prepared'))
assert(refunds==1 and commits==2 and xp==beforeXp and nativeAdds==adds and skillUsed==0)
near(native.requiem_muffle,0);assert(next(ownedTokens)==nil)
report('PASS: actual managed Muffle release, Acoustic-only empowerment, one custom marker/no native duplicate/cast XP and refundable unauthorized empowerment')

local content={RANGE={Self=0},spells={TYPE={Spell=0},records={}},
    magicEffects={records={requiem_muffle={id='requiem_muffle'},nighteye={id='nighteye'}}},
    enchantments={TYPE={ConstantEffect=2},records={tenpaceboots_en={id='original-boots-enchant'}}}}
local contentEnv=setmetatable({content=content,balance=balance,
    pureEffects=balance.pureBonuses.effects,LPreferred=function(k)return k end,
    requiemDebugEnabled=function()return false end},{__index=_G})
local contentSource=read('scripts/Requiem/content.lua')
extract(contentSource,'registerCuratedIllusionSpell','registerCuratedAlterationSpell',contentEnv)
extract(contentSource,'registerMuffleSpellAndTenPaceEnchant','registerSmithingRecipeBooks',contentEnv)
local oldEnchant=content.enchantments.records.tenpaceboots_en
local registered,boots=contentEnv.registerMuffleSpellAndTenPaceEnchant()
assert(registered==false and boots==true,'old timed Muffle must stop registering without losing boots')
assert(content.spells.records[id]==nil)
local bootsRecord=content.enchantments.records.tenpaceboots_en
assert(bootsRecord.template==oldEnchant and bootsRecord.type==content.enchantments.TYPE.ConstantEffect)
assert(#bootsRecord.effects==1 and bootsRecord.effects[1].id=='requiem_muffle')
assert(bootsRecord.effects[1].magnitudeMin==100 and bootsRecord.effects[1].magnitudeMax==100)
assert(contentEnv.registerCuratedIllusionSpell(meta))
local spell=assert(content.spells.records[id])
assert(spell.type==content.spells.TYPE.Spell and spell.cost==0 and #spell.effects==1)
local marker=spell.effects[1]
assert(marker.id==id..'_selector' and marker.range==content.RANGE.Self and marker.area==0)
assert(marker.duration==balance.illusion.markerDurationSeconds)
assert(marker.magnitudeMin==1 and marker.magnitudeMax==1,'marker duplicated actual Muffle strength')
local effect=assert(content.magicEffects.records[marker.id])
assert(effect.school=='illusion' and effect.harmful==false and effect.baseCost==0)
assert(effect.onSelf==true and effect.onTarget==false and effect.onTouch==false)
assert(not effect.allowsSpellmaking and not effect.allowsEnchanting)
-- Registration order cannot bring the old payload back after the curated one.
registered,boots=contentEnv.registerMuffleSpellAndTenPaceEnchant()
assert(registered==false and boots==true and content.spells.records[id]==spell)
local racialMagnitude
for _,racialSpell in ipairs(require('scripts.Requiem.racial_traits').profile('khajiit').spells)do
    if racialSpell.id=='req_race_khajiit_grace' then
        for _,racialEffect in ipairs(racialSpell.effects)do
            if racialEffect.id=='requiem_muffle' then racialMagnitude=racialEffect.magnitude end
        end
    end
end
assert(racialMagnitude==balance.racialTraits.khajiit.mufflePercent and racialMagnitude==50)
local presentation=assert(require('scripts.Requiem.spell_presentation').get(id))
assert(presentation.rank=='novice' and presentation.school=='illusion' and presentation.lifetime=='maintained')
assert(not presentation.legacy and presentation.mechanicsKey~='SpellMuffleMechanics')
assert(not (presentation.values and presentation.values.duration==60))
report('PASS: real LOAD replaces timed spell with inert maintained selector, keeps Ten Pace100/Khajiit50, and removes legacy60s presentation')

local mwSource=read('scripts/Requiem/magic_window_extender_integration.lua')
local uiEnv=setmetatable({balance=balance,spellCatalog=catalog,self=actor,
    I={RequiemMagicCost={getCostBreakdown=function(spellId)
        assert(spellId==id);return {school='illusion',rank='novice',baseCost=0,finalCost=0}
    end}},core=core,
    ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(v)return v end},
    util={round=function(v)return math.floor(v+.5)end,vector2=function(x,y)return {x,y}end},
    rankL10nKeys=catalog.rankNameKeys,
    alterationPerks=require('scripts.Requiem.alteration_perks'),knock=require('scripts.Requiem.knock'),
    perkActive=function(perk)return flags[perk]==true end,hasAlterationPerk=function()return false end,
    channelPreview=function()return nil end,summonDurationPreview=function()return nil end,
    boundDurationPreview=function()return nil end,mageArmorDurationPreview=function()return nil end,
},{__index=_G})
for _,pair in ipairs({{'number','rankLabel'},{'rankLabel','rounded'},
    {'rounded','percentFromMultiplier'},{'secondsLabel','textLine'},{'textLine','intervalV'},
    {'intervalV','findNamedLayout'},{'findNamedLayout','insertBeforeEffects'},
    {'insertBeforeEffects','removeNativeEffectsBlock'},
    {'removeNativeEffectsBlock','abilityCooldownLabel'},{'makeTooltipModifier','customPercentEffectIds'}})do
    extract(mwSource,pair[1],pair[2],uiEnv)
end
local body=assert(mwSource:match('(local function breakdown.-)\nlocal alterationPerks'))
local loader=assert(loadstring(body..'\nreturn breakdown'));setfenv(loader,uiEnv)
uiEnv.breakdown=loader()
local mw={Templates={BASE={textNormal={}}},Constants={Colors={DEFAULT='normal',POSITIVE='positive'}}}
illusionStat.base=100
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],'duplicate key '..key)
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    assert(strings[meta.nameKey] and strings[meta.descriptionKey])
    uiEnv.l10n=function(key,params)
        local value=assert(strings[key],lang..' missing '..tostring(key))
        return (value:gsub('{([%w_]+)}',function(k)
            return tostring(assert(params and params[k],key..' missing '..k))
        end))
    end
    for _,case in ipairs({{1,'none',1,1.5,'1','1.5','0'},
        {1,'vision',1,1.5,'1','1.5','0'},
        {1,'acoustic',.75,1.125,'0.75','1.12','25'},
        {2,'acoustic',1.5,2.25,'1.5','2.25','25'}})do
        costFactor=case[1]
        flags={['requiem.illusion.visual_manipulation']=case[2]=='vision',
            ['requiem.illusion.acoustic_manipulation']=case[2]=='acoustic'}
        near(rules.preview(actor,id,false).upkeep,case[3])
        near(rules.preview(actor,id,true).upkeep,case[4])
        local layout={name='tooltip',content={{name='effects',props={text='86400 seconds'}}}}
        uiEnv.makeTooltipModifier(mw)(id,layout)
        local block=assert(uiEnv.findNamedLayout(layout,'requiemSpellInfo'))
        local rows,texts={},{}
        for _,line in ipairs(block.content)do
            assert(not rows[line.name],'duplicate row '..line.name);rows[line.name]=line
            local text=assert(line.props.text);texts[#texts+1]=text
            assert(not text:find('{[%w_]+}'),lang..' unresolved placeholder')
            for value in text:gmatch('[^\n]+')do
                local _,length=value:gsub('[^\128-\191]','')
                assert(length<=58,lang..' tooltip overflow: '..value)
            end
        end
        local function flat(name)return assert(rows[name],name..' row missing').props.text:gsub('\n',' ')end
        assert(flat('requiemMuffleNormal'):find('50%',1,true))
        assert(flat('requiemMuffleNormal'):find(case[5],1,true))
        assert(flat('requiemMuffleEmpowered'):find('100%',1,true))
        assert(flat('requiemMuffleEmpowered'):find(case[6],1,true))
        assert(flat('requiemIllusionFamilyScaling'):find(case[7],1,true))
        assert(rows.requiemMaintainedToggle and rows.requiemMaintainedExperience and rows.requiemFinalCost)
        assert(not rows.requiemChannelHold and not rows.requiemReleaseHold and not rows.requiemLegacyMechanics)
        assert(not rows.requiemNightEyeNormal and not rows.requiemNightEyeEmpowered)
        assert(not uiEnv.findNamedLayout(layout,'effects'),'native service lifetime remains visible')
        local all=table.concat(texts,'\n')
        assert(not all:find('86400',1,true) and not all:find('60 ',1,true),'old/service lifetime shown')
        assert(not all:find(lang=='en' and 'Night Eye' or 'Ночное зрение',1,true))
        assert(not all:find(lang=='en' and 'Visual Manipulation' or 'Обманом зрения',1,true))
        assert(all:find(lang=='en' and 'sneaking' or 'крадетесь',1,true)
            or all:find(lang=='ru' and 'скрытности' or 'sneak',1,true),lang..' Sneak-only scope absent')
    end
end
report('PASS: actual MWE RU/EN Muffle50/100%, live upkeep, Acoustic-only scaling, compact maintained toggle/XP, no Night Eye/legacy60s/native86400/held-cast wording')
