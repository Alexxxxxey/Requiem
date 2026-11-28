-- Execute actual perk getters, description closures and UI consumers. Mechanics
-- live in Impact's own models; these fixtures cover their player-facing contract.
local function read(path)
    local file=assert(io.open(path));local text=file:read('*a');file:close();return text
end
local function number(value,fallback)return tonumber(value) or fallback or 0 end
local function near(a,b)assert(math.abs(a-b)<1e-8,tostring(a)..' ~= '..tostring(b))end
local function slice(text,first,last)
    local start=assert(text:find(first,1,true),first)
    local finish=assert(text:find(last,start+#first,true),last)
    return text:sub(start,finish-1)
end
local function execute(text,env)
    local fn=assert(loadstring(text));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local balance=require('scripts.Requiem.balance_config')
local perks=balance.perks
local source=read('scripts/Requiem/perk_framework_integration.lua')
local active={sneak={},armor={}}
local equipment,pieces={},0
local player={}
local env={balance=balance,cfg=perks,active=active,self=player,number=number,
    int=function(value,fallback)return math.floor(number(value,fallback))end,
    Actor={getEquipment=function(actor)assert(actor==player);return equipment end},
    Armor={TYPE={Shield=1},objectIsInstance=function(item)return item.armor end,
        record=function(item)return item.record end},
    armorWeightModel={getArmorSkillId=function(item)return item.skill end},
    armoredBodyPieceCount=function()return pieces end,
}
local acrobatics,heavyArmorWorn=execute(slice(source,'local function sneakHeavyArmorWorn()',
    'local function sneakFallDamageMultiplier()')
    ..'\nreturn sneakAcrobaticsKnockdownForceMultiplier,sneakHeavyArmorWorn',env)
local stagger=execute(slice(source,'local function juggernautSetStatus()',
    'local function athleticsFatigueMultiplier()')..'\nreturn incomingStaggerForceMultiplier',env)
local oldAcrobatics=perks.sneak.acrobatics.specialKnockdownForceMultiplier
local oldJuggernaut=perks.armor.juggernaut.incomingStaggerForceMultiplier
assert(oldAcrobatics==.5 and oldJuggernaut==.1)
near(acrobatics(),1)
active.sneak.acrobatics=true;near(acrobatics(),.5)
perks.sneak.acrobatics.specialKnockdownForceMultiplier=.35;near(acrobatics(),.35)
equipment={{armor=true,skill='lightarmor',record={type=2}}};near(acrobatics(),.35)
equipment={{armor=true,skill='heavyarmor',record={type=2}}};near(acrobatics(),1)
equipment={};active.sneak.acrobatics=false;near(acrobatics(),1)
active.armor.juggernaut=true
pieces=perks.armor.juggernaut.requiredArmoredBodyPieces-1;near(stagger(),1)
pieces=pieces+1;near(stagger(),.1)
perks.armor.juggernaut.incomingStaggerForceMultiplier=.25;near(stagger(),.25)
active.armor.juggernaut=false;near(stagger(),1)
perks.sneak.acrobatics.specialKnockdownForceMultiplier=oldAcrobatics
perks.armor.juggernaut.incomingStaggerForceMultiplier=oldJuggernaut

env.sneakHeavyArmorWorn=heavyArmorWorn
env.sneakAcrobaticsKnockdownForceMultiplier=acrobatics
local statusExpression=assert(source:match('getSneakStatus = (function%b()%s*.-%s*end),%s*getSneakAttackBonuses'))
local sneakStatus=execute('return '..statusExpression,env)
active.sneak.acrobatics=true
near(sneakStatus().acrobaticsKnockdownForceMultiplier,.5)
assert(sneakStatus().acrobaticsKnockdownChanceMultiplier==nil,'old chance status alias survived')
equipment={{armor=true,skill='heavyarmor',record={type=2}}}
near(sneakStatus().acrobaticsKnockdownForceMultiplier,1);equipment={}
for _,name in ipairs({'sneakAcrobaticsKnockdownForceMultiplier','incomingStaggerForceMultiplier'})do
    assert(source:find(name..' = '..name,1,true),'new public getter not exported')
end
for _,name in ipairs({'sneakAcrobaticsKnockdownChanceMultiplier','incomingStaggerChanceMultiplier',
    'specialKnockdownChanceMultiplier','acrobaticsKnockdownChanceMultiplier','staggerChancePercent'})do
    assert(not source:find(name,1,true),'old physical chance contract remains: '..name)
end

local captured={}
local descriptionEnv={balance=balance,number=number,
    int=function(value,fallback)return math.floor(number(value,fallback))end,
    marksmanCfg=perks.marksman,sneakCfg=perks.sneak,armorCfg=perks.armor,
    marksmanPowerShotReq=75,sneakAcrobaticsReq=75,armorJuggernautReq=100,
    descriptionWithVisibleRequirements=function(text)return text end,
    marksmanReqLines=function()return{}end,reqLines=function()return{}end,
    l10n=function(key,params)captured[key]=params or {};return key end,
}
local function description(id,prefix)
    local start=assert(source:find('            id = '..id..',',1,true))
    local expression=assert(source:sub(start):match('localizedDescription = (function%b()%s*.-%s*end),'))
    return execute((prefix or '')..'\nreturn '..expression,descriptionEnv)
end
local powerShot=description('powerShotId')
powerShot();near(captured.PerkMarksmanPowerShotDescription.forceBonus,100)
assert(captured.PerkMarksmanPowerShotDescription.chance==nil)
local oldPower=perks.marksman.powerShot.impactForceMultiplier
perks.marksman.powerShot.impactForceMultiplier=1.75
powerShot();near(captured.PerkMarksmanPowerShotDescription.forceBonus,75)
perks.marksman.powerShot.impactForceMultiplier=oldPower
local acrobaticsDescription=description('acrobaticsId')
acrobaticsDescription();near(captured.PerkSneakAcrobaticsDescription.knockdown,50)
perks.sneak.acrobatics.specialKnockdownForceMultiplier=.3
acrobaticsDescription();near(captured.PerkSneakAcrobaticsDescription.knockdown,70)
perks.sneak.acrobatics.specialKnockdownForceMultiplier=oldAcrobatics
local juggernautPrefix=slice(source,"        local juggernautId = 'requiem.armor.juggernaut'",
    '        registerTreePerk(framework, {')
description('juggernautId',juggernautPrefix)()
near(captured.PerkArmorJuggernautDescription.stagger,90)
perks.armor.juggernaut.incomingStaggerForceMultiplier=.4
description('juggernautId',juggernautPrefix)()
near(captured.PerkArmorJuggernautDescription.stagger,60)
perks.armor.juggernaut.incomingStaggerForceMultiplier=oldJuggernaut

-- Stability describes physical force and active-reaction protection only;
-- it must no longer advertise a post-recovery immunity interval.
local statsSource=read('scripts/Requiem/stats_window_integration.lua')
local statsEnv={balance=balance,number=number,
    fixed1=function(value)return string.format('%.1f',number(value))end,
    impactResistanceBreakdown=function()return{resistance=.4,coverageResistance=.1,
        massResistance=.15,trainingResistance=.1,externalResistance=.05,
        weightedArmorMass=42,armoredPieces=7,juggernaut=true}end,
    L=function(key,params)captured[key]=params or {};return key end,
}
local statsTooltip=execute(slice(statsSource,'local function impactResistanceTooltip(',
    'local function magicDefenseText()')..'\nreturn impactResistanceTooltip',statsEnv)
statsTooltip()
assert(captured.StatsImpactResistanceTooltip.immunity==nil)
assert(captured.StatsImpactResistanceTooltip.total=='40.0'
    and captured.StatsImpactResistanceTooltip.weightedMass=='42.0')

local stealth=read('scripts/Requiem/stealth_player.lua')
local profileChunk=slice(stealth,'    local acrobaticsKnockdownForceMultiplier = 1.0',
    '    local weaponNoiseMultiplier = 0.0')..'\nreturn acrobaticsKnockdownForceMultiplier'
local profileEnv={acrobatics=true,heavy=false,perkCfg=perks.sneak,number=number}
near(execute(profileChunk,profileEnv),.5)
profileEnv.heavy=true;near(execute(profileChunk,profileEnv),1)
assert(stealth:find('acrobaticsKnockdownForceMultiplier = acrobaticsKnockdownForceMultiplier',1,true))
assert(not stealth:find('specialKnockdownChanceMultiplier',1,true))

local diagnostic=read('scripts/Requiem/stealth_skill_test_starter_player.lua')
local lines={}
local diagnosticFn=execute(slice(diagnostic,'local function movementSnapshot(label)',
    'local function findArmor(recordId)')..'\nreturn movementSnapshot',{
    self=player,number=number,MOVE_TAG='fixture',requiemDebugEnabled=function()return true end,
    I={RequiemStealth={getSneakingProfile=function()return{
        acrobaticsKnockdownForceMultiplier=.5}end}},
    impactModel={calculateSpecialKnockdown=function(victim,attacker,rawForce)
        assert(victim==player and attacker==player and rawForce==1)
        return{forceBeforeAcrobatics=2,force=1,threshold=2,succeeds=false}
    end},perkFallMultiplier=function()return .75 end,
    print=function(text)lines[#lines+1]=text end,
})
diagnosticFn('actual')
assert(lines[1]:find('acroKDForce=0.50 impactKDForce=2.00->1.00 threshold=2.00 succeeds=false',1,true))
assert(not diagnostic:find('chanceBeforeAcrobatics',1,true))

local keys={'PerkBlockUnstoppableChargeDescription','PerkArmorRelentlessOnslaughtDescription',
    'PerkArmorJuggernautDescription','StatsImpactResistanceTooltip','PerkMarksmanPowerShotDescription',
    'PerkSneakAcrobaticsDescription','VolendrungImpactDescription',
    'PerkOneHandedStunningChargeDescription','PerkTwoHandedDevastatingCleaveDescription'}
for _,language in ipairs({'ru','en'})do
    local locale=read('l10n/Requiem/'..language..'.yaml')
    for _,key in ipairs(keys)do
        local _,count=locale:gsub('\n'..key..':','');assert(count==1,language..' '..key)
        local text=assert(locale:match('\n'..key..': ([^\n]+)'))
        for _,word in ipairs({'chance','roll','шанс','Шанс','вероят','Вероят'})do
            assert(not text:lower():find(word,1,true),language..' probability text in '..key)
        end
    end
    local stats=assert(locale:match('\nStatsImpactResistanceTooltip: ([^\n]+)'))
    local volendrung=assert(locale:match('\nVolendrungImpactDescription: ([^\n]+)'))
    local power=assert(locale:match('\nPerkMarksmanPowerShotDescription: ([^\n]+)'))
    assert(not stats:find('{immunity}',1,true) and not volendrung:find('{immunity}',1,true))
    assert(not volendrung:find('{chance}',1,true) and not volendrung:find('{cooldown}',1,true))
    assert(power:find('{forceBonus}',1,true) and not power:find('{chance}',1,true))
end
print('PASS physical Impact UI: actual Force getters/gates/status, live perk parameters, no post-recovery immunity text, stealth diagnostic and RU/EN non-probabilistic descriptions')
