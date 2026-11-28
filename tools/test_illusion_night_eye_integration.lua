package.loaded['openmw.types']={Actor={activeEffects=function()return {getEffect=function()return nil end}end}}
package.loaded['openmw.interfaces']={}
-- Real Requiem release/LOAD/tooltip branches with engine/UI/payment spies.
-- These checks do not validate native Night Eye rendering in OpenMW.
local report=print
local function read(path)
    local f=assert(io.open(path));local source=f:read('*a');f:close();return source
end
local function near(actual,expected)
    assert(type(actual)=='number' and math.abs(actual-expected)<.000001,
        tostring(actual)..' ~= '..tostring(expected))
end
local function extract(source,name,nextName,env)
    local body=assert(source:match('(local function '..name..'%b().-)\nlocal function '..nextName),name)
    local chunk=assert(loadstring(body..'\nreturn '..name));setfenv(chunk,env)
    local fn=chunk();env[name]=fn;return fn
end
local balance=require('scripts.Requiem.balance_config')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local catalog=require('scripts.Requiem.spell_catalog')
local id='requiem_illusion_night_eye'
local profile=assert(profiles.get(id),'Night Eye release profile missing')
local meta=assert(catalog.get(id),'Night Eye catalog entry missing')
assert(profile.type=='release' and profile.releaseExecutor=='self-buff-direct')
assert(profile.managedSelfBuff==true and profile.releaseInterface=='RequiemMaintainedSelfBuff')
assert(profile.castSchool=='illusion' and profiles.quickCastEnabled(profile))
local empowered=assert(profiles.empoweredDefinition(profile))
assert(empowered.requiredPerk=='requiem.illusion.visual_manipulation')
assert(meta.school=='illusion' and meta.rank=='novice' and meta.lifetime=='maintained')
assert(not (meta.tags and meta.tags.concentration),'hands-free buff is a release spell')

local controller=read('scripts/Requiem/casting_controller_player.lua')
local nativeAdds,nativeRemoves,skillUses,sounds,noise,providerCalls=0,0,0,0,0,0
local commits,refunds,reserves,directPayments=0,0,0,0
local providerMode,eligibility='success','allowed'
local active={add=function()nativeAdds=nativeAdds+1;error('native release payload')end,
    remove=function()nativeRemoves=nativeRemoves+1;error('native release removal')end}
local actor={id='player'}
local I={SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
    skillUsed=function()skillUses=skillUses+1 end},
    RequiemSpellNoise={emitCast=function(spellId)assert(spellId==id);noise=noise+1 end}}
local paidTokens={}
local provider={canRelease=function(spellId)
    assert(spellId==id)
    if eligibility=='error' then error('eligibility error') end
    return eligibility=='allowed','IllusionMaintainedUnavailable'
end,applied=function(spellId,isEmpowered,castSource)
    assert(spellId==id and castSource==nil)
    providerCalls=providerCalls+1
    if providerMode=='error' then error('provider error') end
    return providerMode=='success',providerMode=='success' and 'enabled' or 'IllusionMaintainedUnavailable'
end}
I.RequiemMaintainedSelfBuff=provider
local env=setmetatable({profiles=profiles,I=I,self=actor,cfg=balance.magicCasting,
    Actor={activeSpells=function()return active end},
    number=function(v,d)return tonumber(v)or d end,requiemDebugEnabled=function()return false end,
    ui={showMessage=function()end},L=function(k)return k end,
    reserveDirectMagicCost=function(spellId,multiplier)
        assert(spellId==id and (multiplier==1 or multiplier==1.5))
        reserves=reserves+1;local token='direct-'..reserves;paidTokens[token]=true
        return true,token,0
    end,
    commitDirectMagicCost=function()directPayments=directPayments+1;return true end,
    commitReservedMagicCost=function(token,spellId)
        assert(spellId==id and paidTokens[token]);paidTokens[token]=nil;commits=commits+1;return true
    end,
    refundReservedMagicCost=function(token)
        assert(paidTokens[token]);paidTokens[token]=nil;refunds=refunds+1;return true
    end,
    playPreparedReleaseSound=function(spellId)assert(spellId==id);sounds=sounds+1 end,
    setCastMode=function()end,
},{__index=_G})
extract(controller,'executeProfiledRelease','requestScrollRelease',env)
extract(controller,'empoweredForReady','channelSpellProvider',env)
local flags={}
env.hasPerk=function(perk)return flags[perk]==true end
for _,owned in ipairs({'none','requiem.illusion.novice','requiem.illusion.empowered_casting',
    'requiem.illusion.visual_manipulation'}) do
    flags={[owned]=true}
    assert(env.empoweredForReady(profile)==(owned=='requiem.illusion.visual_manipulation'),
        'Night Eye empowerment must require Visual Manipulation only')
end
for _,isEmpowered in ipairs({false,true}) do
    for _,prepared in ipairs({false,true}) do
        for _,failure in ipairs({'none','missing','refused','error','eligibility','eligibility-error'}) do
            eligibility=failure=='eligibility' and 'refused'
                or failure=='eligibility-error' and 'error' or 'allowed'
            providerMode=failure=='refused' and 'refused' or failure=='error' and 'error' or 'success'
            if failure=='missing' then I.RequiemMaintainedSelfBuff=nil
            else I.RequiemMaintainedSelfBuff=provider end
            local c,r,p,s,n=commits,refunds,providerCalls,sounds,noise
            local token
            if prepared then token='prepared-'..c..'-'..r;paidTokens[token]=true end
            local ok,result=pcall(env.executeProfiledRelease,id,profile,'regression',
                isEmpowered,empowered,token)
            assert(ok,'managed provider failure escaped controller: '..tostring(result))
            assert(result==(failure=='none'),failure..' release outcome')
            if failure=='none' then
                assert(commits==c+1 and refunds==r and providerCalls==p+1)
                assert(sounds==s+1 and noise==n+1)
            else
                -- A Quick failure before a transaction needs no refund; once
                -- the provider runs, both preparation modes remain refundable.
                assert(commits==c and sounds==s and noise==n)
                assert(refunds==r+((prepared or failure=='refused' or failure=='error') and 1 or 0))
            end
            assert(nativeAdds==0 and nativeRemoves==0 and skillUses==0 and directPayments==0,
                'maintained release duplicated native payload, cast XP or irrevocable payment')
            assert(next(paidTokens)==nil,'release retained payment owner')
        end
    end
end
report('PASS: actual Night Eye release provider routing, Visual-only empowerment, no native effect/cast XP, refundable Quick/Prepared failures')

local content={RANGE={Self=0},magicEffects={records={nighteye={id='nighteye',school='illusion'}}},
    spells={TYPE={Spell=0},records={}}}
local nativeEye=content.magicEffects.records.nighteye
local contentEnv=setmetatable({content=content,balance=balance,LPreferred=function(k)return k end},{__index=_G})
local register=extract(read('scripts/Requiem/content.lua'),'registerCuratedIllusionSpell',
    'registerCuratedAlterationSpell',contentEnv)
assert(register(meta))
assert(not register({id='not-a-supported-spell',tags={maintainedSelfBuff=true}}))
local record=assert(content.spells.records[id])
local selector=assert(content.magicEffects.records[id..'_selector'])
assert(record.type==content.spells.TYPE.Spell and record.cost==0)
assert(record.isAutocalc==false and record.alwaysSucceedFlag==true and not record.starterSpellFlag)
assert(#record.effects==1 and record.effects[1].id==id..'_selector')
local effect=record.effects[1]
assert(effect.range==content.RANGE.Self and effect.area==0)
assert(effect.duration==balance.illusion.markerDurationSeconds)
assert(effect.magnitudeMin==1 and effect.magnitudeMax==1,'public spell must not duplicate real illumination')
assert(selector.school=='illusion' and selector.baseCost==0 and selector.harmful==false)
assert(selector.onSelf==true and selector.onTouch==false and selector.onTarget==false)
assert(selector.allowsSpellmaking==false and selector.allowsEnchanting==false)
assert(selector.hasDuration==true and selector.template==nativeEye)
assert(content.magicEffects.records.nighteye==nativeEye and nativeEye.id=='nighteye',
    'native Night Eye data used by races/potions was replaced')
local implemented=0
for _,entry in ipairs(catalog.forSchool('illusion',true))do
    if entry.id==id then implemented=implemented+1 end
end
assert(implemented==1 and meta.tags.maintainedSelfBuff==true)
report('PASS: actual LOAD registers one inert Illusion/Self marker, config lifetime/zero activation and maintained catalog; native Night Eye stays independent')

local npcEnv=setmetatable({I=I,profiles=profiles,
    lower=function(v)return tostring(v or ''):lower()end,
    perkActive=function(perk)return flags[perk]==true end,
},{__index=_G})
local npcSource=read('scripts/Requiem/casting_controller_npc.lua')
extract(npcSource,'chooseMode','executeDirect',npcEnv)
extract(npcSource,'executeDirect','clearState',npcEnv)
flags={};assert(npcEnv.chooseMode(profile,'empowered')==nil)
flags={['requiem.illusion.visual_manipulation']=true}
assert(npcEnv.chooseMode(profile,'empowered')=='empowered')
local quickMode,quickPower=npcEnv.chooseMode(profile,'quick')
assert(quickMode=='quick' and quickPower==false)
eligibility='allowed';providerMode='success';I.RequiemMaintainedSelfBuff=provider
assert(npcEnv.executeDirect(id,'self-buff-direct',{profile=profile,empowered=false}))
providerMode='error'
local npcOk,npcResult=pcall(npcEnv.executeDirect,id,'self-buff-direct',{profile=profile,empowered=true})
assert(npcOk and npcResult==false,'NPC must contain maintained provider errors')
assert(nativeAdds==0 and nativeRemoves==0 and skillUses==0)
report('PASS: actual NPC managed release and Visual-only empowered/normal Quick modes')

-- Exercise the actual public MWE modifier with the real shared power preview.
-- Common armor/mastery cost is a controlled spy so changes in final upkeep
-- must reach both preview rows instead of showing the configured raw rate.
local factor=1
package.loaded['openmw.interfaces']=I
package.loaded['openmw.types']={Actor={activeSpells=function()return active end},
    NPC={stats={skills={illusion=function()return {base=100}end,
        restoration=function()return {base=0}end}}}}
package.loaded['scripts.Requiem.magic_cost_rules']={getChannelCost=function(spellId,rate)
    assert(spellId==id);return rate*factor
end}
local illusionRules=require('scripts.Requiem.illusion_rules')
local mwSource=read('scripts/Requiem/magic_window_extender_integration.lua')
local uiEnv=setmetatable({balance=balance,spellCatalog=catalog,self=actor,I={
    RequiemMagicCost={getCostBreakdown=function(spellId)
        assert(spellId==id);return {school='illusion',rank='novice',baseCost=0,finalCost=0}
    end}},core={magic={spells={records={[id]=record}}}},
    ui={TYPE={Flex=1},ALIGNMENT={Start=1},content=function(v)return v end},
    util={round=function(v)return math.floor(v+.5)end,vector2=function(x,y)return {x,y}end},
    rankL10nKeys=catalog.rankNameKeys,
    alterationPerks=require('scripts.Requiem.alteration_perks'),
    knock=require('scripts.Requiem.knock'),
    perkActive=function(perk)return flags[perk]==true end,
    hasAlterationPerk=function()return false end,
    channelPreview=function()return nil end,summonDurationPreview=function()return nil end,
    boundDurationPreview=function()return nil end,mageArmorDurationPreview=function()return nil end,
},{__index=_G})
for _,pair in ipairs({{'number','rankLabel'},{'rankLabel','rounded'},
    {'rounded','percentFromMultiplier'},{'secondsLabel','textLine'},
    {'textLine','intervalV'},{'intervalV','findNamedLayout'},
    {'findNamedLayout','insertBeforeEffects'},{'insertBeforeEffects','removeNativeEffectsBlock'},
    {'removeNativeEffectsBlock','abilityCooldownLabel'},{'makeTooltipModifier','customPercentEffectIds'}})do
    extract(mwSource,pair[1],pair[2],uiEnv)
end
local breakdownBody=assert(mwSource:match('(local function breakdown.-)\nlocal alterationPerks'))
local breakdownChunk=assert(loadstring(breakdownBody..'\nreturn breakdown'))
setfenv(breakdownChunk,uiEnv);uiEnv.breakdown=breakdownChunk()
local mw={Templates={BASE={textNormal={}}},Constants={Colors={DEFAULT='normal',POSITIVE='positive'}}}
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],'duplicate localization key '..key)
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    assert(strings[meta.nameKey] and strings[meta.descriptionKey])
    uiEnv.l10n=function(key,params)
        local value=assert(strings[key],lang..' missing '..tostring(key))
        return (value:gsub('{([%w_]+)}',function(k)
            return tostring(assert(params and params[k],key..' missing '..k))
        end))
    end
    for _,case in ipairs({{1,false,1,1.5,'1','1.5','0'},
        {1,true,.75,1.125,'0.75','1.12','25'},
        {2,true,1.5,2.25,'1.5','2.25','25'}}) do
        factor=case[1];flags={['requiem.illusion.visual_manipulation']=case[2]}
        local normal=illusionRules.preview(actor,id,false,uiEnv.perkActive)
        local empoweredPreview=illusionRules.preview(actor,id,true,uiEnv.perkActive)
        near(normal.upkeep,case[3]);near(empoweredPreview.upkeep,case[4])
        assert(normal.magnitude==50 and empoweredPreview.magnitude==100)
        local layout={name='tooltip',content={{name='effects',props={text='86400 seconds'}}}}
        uiEnv.makeTooltipModifier(mw)(id,layout)
        local block=assert(uiEnv.findNamedLayout(layout,'requiemSpellInfo'))
        local rows={}
        local all={}
        for _,line in ipairs(block.content)do
            assert(not rows[line.name],id..' duplicate row '..line.name);rows[line.name]=line
            local text=assert(line.props.text);all[#all+1]=text
            assert(not text:find('{[%w_]+}'),lang..' unresolved tooltip placeholder')
        end
        local function flat(name)return assert(rows[name],name..' row missing').props.text:gsub('\n',' ')end
        assert(flat('requiemNightEyeNormal'):find('50',1,true))
        assert(flat('requiemNightEyeNormal'):find(case[5],1,true))
        assert(flat('requiemNightEyeEmpowered'):find('100',1,true))
        assert(flat('requiemNightEyeEmpowered'):find(case[6],1,true))
        assert(flat('requiemIllusionFamilyScaling'):find(case[7],1,true))
        assert(rows.requiemMaintainedToggle and rows.requiemMaintainedExperience)
        assert(rows.requiemFinalCost and not rows.requiemChannelHold and not rows.requiemReleaseHold)
        assert(not uiEnv.findNamedLayout(layout,'effects'),'native marker lifetime is still visible')
        assert(not table.concat(all,'\n'):find('86400',1,true),'marker lifetime presented as spell gameplay')
        for _,line in ipairs(block.content)do
            for text in line.props.text:gmatch('[^\n]+')do
                local _,length=text:gsub('[^\128-\191]','')
                assert(length<=58,lang..' tooltip overflow: '..text)
            end
        end
    end
end
report('PASS: real MWE RU/EN maintained strength/upkeep/scaling, shared cost changes, hands-free toggle/XP, no native marker lifetime or held-cast hints')
