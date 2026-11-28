-- Real LOAD/catalog/brewing/knowledge paths for ordinary potion concealment.
local report=print
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for k,v in pairs(value)do out[k]=copy(v)end;return out
end
local function compiled(source,env)
    local chunk=assert(loadstring(source));setfenv(chunk,setmetatable(env,{__index=_G}));return chunk()
end
local balance=require('scripts.Requiem.balance_config')
local effects=require('scripts.Requiem.alchemy_mvp_effects')
local catalog=require('scripts.Requiem.potion_catalog')
local replacements=require('scripts.Requiem.potion_replacements')
local data=require('scripts.Requiem.alchemy_mvp_data')
local def=assert(effects.get('invisibility'))
assert(def.magicEffectId=='requiem_potion_invisibility' and def.templateEffectId=='invisibility')
assert(def.profile=='invisibility' and def.noMagnitude and effects.isCraftable('invisibility','potion'))
local contentSource=read('scripts/Requiem/content.lua')
local registration=assert(contentSource:match('(local function registerPotionInvisibilityEffect%b().-)\nlocal function registerPureEffect'))
assert(contentSource:find('local potionInvisibilityRegistered,potionInvisibilityReason=registerPotionInvisibilityEffect()',1,true),
    'LOAD handler must invoke the registration')
local scripts=read('Requiem.omwscripts')
assert(scripts:find('LOAD: scripts/Requiem/content.lua',1,true)<scripts:find('LOAD: scripts/Requiem/potion_catalog_content.lua',1,true))
local playerSource=read('scripts/Requiem/alchemy_mvp_player.lua')
local known=assert(playerSource:match('(local function effectKnown%b().-)\nlocal function copyKnowledge'))
local presentation=assert(playerSource:match('(local function effectRecord%b().-)\nlocal function ingredientRecord'))
local globalSource=read('scripts/Requiem/alchemy_mvp_global.lua')
local brewing=assert(globalSource:match('(local function potionForGroups%b().-)\nlocal function copyCache'))
for _,lang in ipairs({'ru','en'})do
    local strings={}
    for key,value in read('l10n/Requiem/'..lang..'.yaml'):gmatch('\n([%w_]+): "([^\n]*)"')do
        assert(not strings[key],lang..' duplicate '..key)
        strings[key]=value:gsub('\\n','\n'):gsub('\\"','"')
    end
    local function L(key,params)
        return (assert(strings[key],lang..' missing '..key):gsub('{([%w_]+)}',function(p)
            return tostring(assert(params and params[p],key..' missing '..p))
        end))
    end
    local native={id='invisibility',name=lang=='ru' and 'Невидимость' or 'Invisibility',
        icon='native-invisibility-icon',school='illusion',harmful=false,
        hasDuration=true,hasMagnitude=false,isAppliedOnce=false}
    local reflection={id='reflect',name='Native Reflect',harmful=false}
    local nativeCopy=copy(native)
    local rawEffects={invisibility=native,reflect=reflection}
    local drafts={}
    local magicStore=setmetatable({},{__index=rawEffects,__newindex=function(_,id,draft)
        drafts[id]=draft
        local record=copy(draft.template or {})
        for k,v in pairs(draft)do if k~='template' then record[k]=copy(v)end end
        record.id=id;rawEffects[id]=record
    end})
    local potions={
        t_nor_potion_invisibility_c={name='Old alias',effects={{id='invisibility',duration=999}}},
        t_nor_potion_invisibility_q={name='Old alias',effects={{id='invisibility',duration=999}}},
        quest_native_invisibility={name='Unique foreign potion',effects={{id='invisibility',duration=99}}},
    }
    local foreign=potions.quest_native_invisibility
    local content={magicEffects={records=magicStore},potions={records=potions},RANGE={Self=0}}
    local register=compiled(registration..'\nreturn registerPotionInvisibilityEffect',
        {balance=balance,content=content,LPreferred=L})
    assert(register())
    local marker=assert(rawEffects[def.magicEffectId])
    assert(drafts[def.magicEffectId].template==native and marker.name==native.name and marker.icon==native.icon)
    assert(marker.description==strings.AlchemyPotionInvisibilityEffectDescription)
    assert(marker.school=='illusion' and marker.hasDuration and not marker.hasMagnitude and not marker.harmful)
    assert(not marker.hasAttribute and not marker.hasSkill and not marker.isAppliedOnce
        and not marker.casterLinked and not marker.nonRecastable and marker.unreflectable)
    assert(marker.onSelf and not marker.onTouch and not marker.onTarget
        and not marker.allowsSpellmaking and not marker.allowsEnchanting)
    assert(rawEffects.invisibility==native and rawEffects.reflect==reflection)
    for k,v in pairs(nativeCopy)do assert(native[k]==v,'native Invisibility changed: '..k)end
    local enabled=balance.alchemyMvp.enabled;balance.alchemyMvp.enabled=false
    assert(register()==false);balance.alchemyMvp.enabled=enabled
    rawEffects.invisibility=nil
    local ok,reason=register();assert(not ok and reason=='native-invisibility-template-missing')
    rawEffects.invisibility=native
    local core={l10n=function()return L end,magic={effects={records=rawEffects}}}
    package.loaded['openmw.core']=core;package.loaded['openmw.content']=content
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    dofile('scripts/Requiem/potion_catalog_content.lua').engineHandlers.onContentFilesLoaded()
    for i,tier in ipairs(catalog.tierOrder)do
        local record=assert(potions[catalog.recordId('invisibility',tier)])
        assert(#record.effects==1 and record.effects[1].id==def.magicEffectId)
        assert(record.effects[1].duration==({10,15,20,30,45})[i] and record.effects[1].range==0)
        assert(record.effects[1].magnitudeMin==nil and record.effects[1].magnitudeMax==nil)
        assert(record.name:find(native.name,1,true) and not record.isAutocalc)
    end
    for _,alias in ipairs({'t_nor_potion_invisibility_c','t_nor_potion_invisibility_q'})do
        assert(potions[alias].template==potions[replacements.targetId(alias)])
        assert(potions[alias].template.effects[1].id==def.magicEffectId)
    end
    assert(potions.quest_native_invisibility==foreign and foreign.effects[1].id=='invisibility')
    local knowledge={}
    local api=compiled(known..'\n'..presentation..'\nreturn {slots=ingredientEffectSlots,learn=learnSlot,icon=effectIcon}',
        {cfg=balance.alchemyMvp,knowledge=knowledge,data=data,effectCatalog=effects,core=core,L=L,
            lower=function(v)return v:lower()end,texture=function(path)return path end})
    local invisIngredients=0
    for id,row in pairs(data.ingredients)do
        for _,effect in ipairs(row.effects)do if effect.key=='invisibility' then
            invisIngredients=invisIngredients+1
            local slots=api.slots(id);assert(#slots==4)
            assert(not slots[effect.slot].known and slots[effect.slot].key==nil)
            assert(api.learn(id,effect.slot))
            slots=api.slots(id)
            assert(slots[effect.slot].known and slots[effect.slot].key=='invisibility'
                and slots[effect.slot].name==native.name and slots[effect.slot].icon==native.icon)
            assert(not api.learn(id,effect.slot),'knowledge must remain once per ingredient slot')
        end end
    end
    assert(invisIngredients==7 and data.findEffect('requiem_gem_powder_blackpearl','invisibility')
        and api.icon('invisibility')==native.icon)
    local created=0
    local types={Potion={records=potions,createRecordDraft=function(draft)
        local record=copy(draft.template);for k,v in pairs(draft)do if k~='template' then record[k]=copy(v)end end
        return record
    end}}
    local make=compiled(brewing..'\nreturn potionForGroups',
        {potionCatalog=catalog,potionRules=require('scripts.Requiem.potion_balance_rules'),effectCatalog=effects,types=types,L=L,generatedPotionCache={},
            tierNameKeys={standard='AlchemyMvpTierStandard'},
            effectName=function(key)return key=='invisibility' and L(def.nameKey) or key end,
            world={createRecord=function(draft)created=created+1;draft.id='Generated:invisibility:'..created;potions[draft.id]=draft;return draft end}})
    local id=assert(make({{key='invisibility'},{key='restoreHealth'}},'standard'))
    local mixture=assert(potions[id]);assert(#mixture.effects==2 and mixture.name:find(native.name,1,true))
    assert(mixture.effects[1].id==def.magicEffectId and mixture.effects[1].duration==20
        and mixture.effects[1].magnitudeMin==0 and mixture.effects[1].magnitudeMax==0)
    assert(mixture.effects[2].id=='restorehealth')
    assert(make({{key='restoreHealth'},{key='invisibility'}},'standard')==id and created==1)
end
report('PASS: inert potion Invisibility LOAD marker and native icon/name/Reflect preservation; five unchanged lifetimes/no magnitude, approved aliases and foreign native potion protection')
report('PASS: real RU/EN ingredient knowledge slots/icons and actual multi-effect brewing preserve logical Invisibility with the inert marker')
