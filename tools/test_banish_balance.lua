-- Actual spell detector/LOAD records: every canonical Daedra at/below20 emits
-- world-capable removal, while stronger Daedra retain the200 fallback damage.
local report=print
local balance=require('scripts.Requiem.balance_config')
local cfg=balance.perks.conjuration.daedraControl
local catalog=require('scripts.Requiem.spell_catalog')
local id='requiem_conj_banish_daedra'
assert(catalog.get(id).rank=='adept')
local caster={id='caster'}
local Actor={stats={dynamic={},level=function(a)return {current=a.level}end}}
Actor.stats.dynamic.health=function(a)return a.health end
local events={}
local core={l10n=function()return function(key)return key end end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.core']=core
package.loaded['openmw.types']={Actor=Actor}
package.loaded['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end}
local serial=0
local function run(level,summoned,daedra)
    serial=serial+1;events={}
    local victim={recordId='victim',level=level,health={current=1000}}
    Actor.activeSpells=function()return {{id=id,activeSpellId=serial,caster=caster}}end
    package.loaded['openmw.self']=victim
    package.loaded['openmw.interfaces']={RequiemActorTags={has=function(tag)
        return tag=='daedra' and daedra or tag=='summoned' and summoned or false
    end}}
    local detector=dofile('scripts/Requiem/conjuration_daedra_control.lua')
    detector.engineHandlers.onInit();detector.engineHandlers.onUpdate(.05)
    local count=#events;local hp=victim.health.current
    detector.engineHandlers.onUpdate(.05)
    assert(#events==count and victim.health.current==hp,'same marker applied twice')
    return victim,events
end
for _,summoned in ipairs({false,true})do
    for _,level in ipairs({1,19,20})do
        local victim,sent=run(level,summoned,true)
        assert(victim.health.current==1000 and #sent==1)
        assert(sent[1].name=='RequiemBanishSummonedActor' and sent[1].data.power==20)
        assert(sent[1].data.actor==victim and sent[1].data.source==caster
            and sent[1].data.allowWorldDaedra==true,'ordinary Daedra removal permission missing')
    end
    for _,level in ipairs({21,30,50})do
        local victim,sent=run(level,summoned,true)
        assert(#sent==0 and victim.health.current==800,'stronger Daedra must receive200')
    end
    for _,level in ipairs({1,20,21,50})do
        local victim,sent=run(level,summoned,false)
        assert(#sent==0 and victim.health.current==1000,'non-Daedra changed')
    end
end
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local body=assert(read('scripts/Requiem/content.lua'):match(
    '(local function registerDaedraControlSpells.-)\nlocal function onContentFilesLoaded'))
local content={magicEffects={records={dispel={},commandcreature={}}},
    spells={records={},TYPE={Spell=1}},RANGE={Target=2}}
local register=assert(loadstring(body..'\nreturn registerDaedraControlSpells'))
setfenv(register,setmetatable({balance=balance,content=content,LPreferred=function(key,params)
    if key=='SpellBanishDaedraDescription' then
        assert(params.power==20 and params.damage==200,'native description uses stale numbers')
    end
    return key
end},{__index=_G}))
register()()
local banish=content.spells.records[id]
assert(banish.cost==80 and banish.effects[1].magnitudeMin==20 and banish.effects[1].magnitudeMax==20)
local command=content.spells.records.requiem_conj_command_daedra
assert(command.cost==120 and command.effects[1].magnitudeMin==30 and command.effects[1].duration==60)
assert(cfg.banishPower==20 and cfg.banishFallbackMagicDamage==200)
report('PASS: Banish all ordinary/summoned canonical Daedra<=20 removal; above20 damage200, non-Daedra unchanged; exact spell permission, tag/caster/dedup and actual LOAD magnitude/description; Adept/cost80 and Command unchanged')
