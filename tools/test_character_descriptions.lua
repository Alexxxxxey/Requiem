-- Actual canonical skill model under native-shaped records; descriptions must
-- explain current functions and never inherit stale native descriptions.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local prefix=assert(read('tools/test_class_stat_preview.lua'):match('^(.-)\nlocal program='))
local run=assert(loadstring(prefix..'\n'..[=[
local attributes=require('scripts.Requiem.character_attribute_presentation')
assert(#attributes.order==7)
local function plain(text)
    assert(type(text)=='string'and #text>10)
    local lower=text:lower()
    for _,word in ipairs({'requiem','morrowind','vanilla','legacy','original game','больше не','отключены','пока не'})do
        assert(not lower:find(word,1,true),'Player description contains implementation/comparison prose: '..word)
    end
end
for _,record in ipairs(records)do record.description='Stale native Requiem description' end
for _,language in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..language..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do strings[key]=value end
    local function L(key)return assert(strings[key],language..':'..key)end
    local definitions=skillModel.activeDefinitions(L)
    assert(#definitions==19)
    local seen={}
    for _,definition in ipairs(definitions)do
        plain(definition.description)
        assert(definition.description==skillModel.displayDescription(definition.id,L))
        assert(skillModel.hasDisplayOverride(definition.id),'Every active skill owns its current description')
        assert(not seen[definition.id]);seen[definition.id]=true
    end
    for _,entry in ipairs(attributes.order)do
        assert(entry.id~='luck'and entry.labelKey~='AttributeLuck')
        plain(L(entry.labelKey..'DescriptionRequiem'))
        plain(attributes.contribution(entry.id,{
            personality={dispositionBonus=0},
            strength={attributeMeleeDamagePercent=10,attributeCarryBonus=10,attributeHandToHandFlatBonus=2},
            intelligence={spellCostReductionPercent=10},willpower={attributeMagickaRegenPercent=10,attributeMagicResistancePercent=10},
            agility={attributeShortBladeDamagePercent=10,attributeRangedDamagePercent=10},speed={attributeMovementPercent=10},
            endurance={attributeDiseaseResistancePercent=10,attributePoisonResistancePercent=10,attributeFatigueRegenPercent=10},
        },function(key,params)return(L(key):gsub('{([%w_]+)}',function(k)return assert(params[k])end))end,
            {value=30,getGMST=function(key)return({fDispPersonalityBase=50,fDispPersonalityMult=.5})[key]end}))
    end
    assert(strings.AttributeLuck==nil and strings.AttributeLuckDescriptionRequiem==nil,
        'Retired Luck has no player-facing localized label or explanation')
end
print('PASS current RU/EN descriptions: all19 canonical skills override stale native prose; all7 attributes describe function without game names/comparison text; no Luck label/description')
]=]))
run()
