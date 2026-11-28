-- Actual LOAD records -> shared effect formatter -> Active Effects details.
-- Numeric balance is read, never written, by the production presentation.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function strings(namespace,language)
    local result={}
    for key,value in ('\n'..read('l10n/'..namespace..'/'..language..'.yaml')):gmatch('\n([%w_]+): "([^\n]*)"')do
        result[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    return result
end
local language='ru'
local locales={}
for _,lang in ipairs({'ru','en'})do
    locales[lang]={Requiem=strings('Requiem',lang),RequiemMagic=strings('RequiemMagic',lang)}
end
local function L(namespace,key,params)
    return(assert(locales[language][namespace][key],namespace..':'..key):gsub('{([%w_]+)}',function(k)
        return tostring(assert(params and params[k],key..':'..k))
    end))
end
local function copy(value)
    if type(value)~='table'then return value end
    local r={};for k,v in pairs(value)do r[k]=copy(v)end;return r
end
local function store(rows)
    return setmetatable({},{__index=rows,__newindex=function(_,id,draft)
        local result=copy(draft.template or{})
        for k,v in pairs(draft)do if k~='template'then result[k]=copy(v)end end
        result.id=id;rows[id]=result
    end})
end
local active={}
local core={l10n=function(namespace)return function(k,p)return L(namespace,k,p)end end,
    magic={EFFECT_TYPE={},RANGE={Self=0,Touch=1,Target=2},SPELL_TYPE={Spell=1,Ability=4},
        effects={records={}},spells={records={}}}}
local interfaces={}
package.loaded['openmw.core']=core
package.loaded['openmw.interfaces']=interfaces
package.loaded['openmw.self']={}
package.loaded['openmw.ui']={}
package.loaded['openmw.util']={}
local function never()return false end
package.loaded['openmw.types']={Weapon={objectIsInstance=never},Armor={objectIsInstance=never},
    Clothing={objectIsInstance=never},Potion={records={}},Ingredient={records={}},
    Player={getBirthSign=function()end,birthSigns={records={}}},
    Actor={activeSpells=function()return active end,activeEffects=function()return{}end}}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local expected={
    light={},
    drunk={{'AlcoholPenaltySpellCost',{value='3'}},{'AlcoholPenaltyNoise',{value='5'}},
        {'AlcoholPenaltyAim',{value='0.15'}}},
    strong={{'AlcoholPenaltySpellCost',{value='7'}},{'AlcoholPenaltyAttackBlock',{value='5'}},
        {'AlcoholPenaltyNoise',{value='15'}},{'AlcoholPenaltyMovement',{value='2'}},
        {'AlcoholPenaltySprint',{value='3'}},{'AlcoholPenaltyAim',{value='0.3'}}},
    severe={{'AlcoholPenaltySpellCost',{value='30'}},{'AlcoholPenaltyAttackBlock',{value='25'}},
        {'AlcoholPenaltyNoise',{value='50'}},{'AlcoholPenaltyMovement',{value='10'}},
        {'AlcoholPenaltySprint',{value='15'}},{'AlcoholPenaltyAim',{value='1.2'}},
        {'AlcoholPenaltyFallTriggers',{interval='0.25'}},
        {'AlcoholPenaltyRecovery',{duration='3.5'}}},
}
local effectIds={'light','drunk','strong','severe'}
for _,lang in ipairs({'ru','en'})do
    language=lang
    local effects={drainfatigue={id='drainfatigue',name='Drain Fatigue',icon='icons/s/tx_s_drainfatigue.dds'}}
    local spells={}
    local content={RANGE=core.magic.RANGE,magicEffects={records=store(effects)},
        spells={TYPE=core.magic.SPELL_TYPE,records=store(spells)},potions={records={}}}
    package.loaded['openmw.content']=content
    core.magic.effects.records=content.magicEffects.records;core.magic.spells.records=content.spells.records
    local loader=dofile('scripts/Requiem/alcohol_content.lua')
    loader.engineHandlers.onContentFilesLoaded()
    local longest=assert(spells.rq_itx_severe_1935)
    assert(longest.effects[1].duration==1935 and longest.effects[1].id=='rq_intox_timer_severe')
    assert(spells.rq_itx_strong_1200.effects[1].duration==1200)
    for _,stage in ipairs(effectIds)do
        local id='rq_intox_timer_'..stage
        local record=assert(effects[id]);local text=record.description
        assert(not record.hasMagnitude and record.hasDuration and record.harmful)
        local wanted={L('Requiem','AlcoholActiveDescription')}
        for _,line in ipairs(expected[stage])do wanted[#wanted+1]=L('Requiem',line[1],line[2])end
        if stage=='light'then wanted[#wanted+1]=L('Requiem','AlcoholNoPenalties')end
        assert(text==table.concat(wanted,'\n'),stage..':'..text)
        assert(not text:find('{',1,true)and not text:find('_',1,true))
        local timer=assert(spells['rq_itx_'..stage..'_0100'])
        assert(#timer.effects==1 and timer.effects[1].id==id and timer.effects[1].duration==100)
        active={{id='rq_itx_'..stage..'_0100',name=timer.name,activeSpellId='timer-instance',temporary=true,
            effects={{id=id,index=0,magnitudeThisFrame=0,durationLeft=85}}}}
        local rows={};assert(require('scripts.Requiem.magic_active_effects').collect(rows)==nil)
        assert(#rows==1 and rows[1].detail:find(text,1,true),stage..' details lost description')
        assert(rows[1].cells.source==L('RequiemMagic','Alcohol') and rows[1].cellText.remaining=='1:25')
    end
    -- External base attributes can exceed the native record bank. The character
    -- window still displays the entire countdown from the gameplay owner.
    interfaces.RequiemAlcohol={getState=function()return {remainingSeconds=4600}end}
    local rows={};require('scripts.Requiem.magic_active_effects').collect(rows)
    assert(rows[1].cells.remaining==4600 and rows[1].cellText.remaining=='76:40')
    interfaces.RequiemAlcohol=nil
    -- Existing records get refreshed from the same current config, without
    -- replacing timers, icons or harmful/lifetime flags with a second system.
    local old=effects.rq_intox_timer_drunk
    local before=copy(balance.alcohol.stages.drunk)
    balance.alcohol.stages.drunk.spellCostIncreasePercent=9
    loader.engineHandlers.onContentFilesLoaded()
    assert(effects.rq_intox_timer_drunk.description:find(L('Requiem','AlcoholPenaltySpellCost',{value='9'}),1,true))
    assert(effects.rq_intox_timer_drunk.icon==old.icon and effects.rq_intox_timer_drunk.hasDuration==old.hasDuration)
    balance.alcohol.stages.drunk=before
end
report('PASS alcohol descriptions RU/EN: actual config-backed LOAD stage records, exact nonzero penalties/fall units, no-penalty light stage, refresh existing records and shared formatter -> Active Effects source/countdown/details')
