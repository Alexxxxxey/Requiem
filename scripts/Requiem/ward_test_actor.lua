-- Attached only to the generated ward test enemy; actor stats require local self.
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local cfg=require('scripts.Requiem.balance_config').reflectChannel.enemyTest
return {eventHandlers={RequiemWardTestStart=function(data)
    for key,value in pairs({magicka=cfg.magicka,health=cfg.health})do
        local stat=types.Actor.stats.dynamic[key](self)
        stat.base=value;stat.current=value
    end
    types.Actor.stats.ai.fight(self).base=cfg.fight
    types.Actor.stats.ai.flee(self).base=cfg.flee
    I.AI.startPackage({type='Combat',target=data.target,cancelOther=true})
end}}
