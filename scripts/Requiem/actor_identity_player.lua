---@omw-context player
-- Share introductions per reference between the optional HUD and world card.
local types=require('openmw.types')
local UI=require('openmw.interfaces').UI
local L=require('openmw.core').l10n('Requiem')
local known={}
-- TES3 has no named/unnamed NPC flag. Exact role labels keep named guards,
-- respawning named actors and duplicate quest records under introduction rules.
-- RU labels reviewed against the three official masters; EN aliases describe
-- the same roles. Unknown add-on titles deliberately keep the ordinary policy.
local roleTitles={}
for _,title in ipairs({
    'Guard','Охранник','Стражник','Imperial Guard','Имперский стражник',
    'Guard Captain','Капитан Стражи','Ordinator','Ординатор',
    'High Ordinator','Высший ординатор','Ordinator Guard','Стражник-Ординатор',
    'Hlaalu Guard','Стражник Хлаалу','Hlaalu Sharpshooter','Стражник-стрелок Хлаалу',
    'Redoran Guard','Стражник Редорана','Redoran Sharpshooter','Редоранский стражник-стрелок',
    'Telvanni Guard','Стражник Телванни',"Duke's Guard",'Герцогский Стражник',
    'Buoyant Armiger','Вечный Страж','Royal Guard','Королевский страж',
    'Elite Guard','Элитный страж','Company Guard','Стражник Компании',
    'Skaal Honor Guard','Скаал Почетный Страж','Skaal Tracker','Скаал Следопыт',
    'Skaal Hunter','Скаал Охотник','Dreamer','Видящий','Спящий',
    'Dreamer Guard','Страж Видящих','Dreamer Worker','Видящий-Рабочий',
    'Cattle','Скотина','Vampire','Вампир','Werewolf','Оборотень',
    'Assassin','Ассассин','Ассасин','Dark Brotherhood Assassin','Ассассин Тёмного Братства',
    'Berserker','Берсеркер','Smuggler','Контрабандист','Reaver','Грабитель',
    'Worshipper','Верующий','Miner','Шахтер','Шахтёр','Thirsk Worker','Рабочий Тирска',
    'Fryse Hag','Фризовая ведьма','Necromancer Apprentice','Ученик некроманта',
    'A Shady Smuggler','Подозрительный Контрабандист','Smuggler Boss','Главарь Контрабандистов',
    'Dead Body','Мертвое тело','Dead Hero','Мертвый Герой','Dead Ordinator','Мертвый Ординатор',
    'Dead Adventurer','Мертвый Авантюрист','Dead Miner','Мертвый Шахтер',
    'Dead Smuggler','Мертвый Контрабандист','Dead Ship Captain','Капитан Корабля',
})do roleTitles[title]=true end
local function npc(actor)
    return actor and actor:isValid() and types.NPC.objectIsInstance(actor)
end
local object={}
function object.name(actor)
    local record=actor.type.record(actor)
    if not npc(actor) or known[tostring(actor.id)] or roleTitles[record.name] then return record.name end
    local race=types.NPC.races.records[record.race]
    return race and race.name or L('ActorUnknownNpc')
end
function object.changed(data)
    if type(data)~='table' or data.newMode~='Dialogue' or not npc(data.arg) then return end
    local actual=UI.getMode()=='Dialogue'
    for _,mode in ipairs(UI.modes or {})do if mode=='Dialogue' then actual=true end end
    if actual and not types.Actor.isDead(data.arg) then known[tostring(data.arg.id)]=true end
end
function object.save()
    local copy={};for id in pairs(known)do copy[id]=true end;return copy
end
function object.load(data)
    known={}
    if type(data)=='table' then
        for id,value in pairs(data)do if type(id)=='string' and value==true then known[id]=true end end
    end
end
return {interfaceName='RequiemActorIdentity',interface={version=1,name=object.name},
    eventHandlers={UiModeChanged=object.changed},
    engineHandlers={onSave=object.save,onLoad=object.load,onInit=function()known={}end}}
