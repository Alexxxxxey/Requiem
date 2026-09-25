---@omw-context player
-- Morrowind Requiem v0.96z81gy ACTOR INSPECTOR CONSOLE
-- lua rqq            : complete selected-actor report
-- lua requieminspect : compatibility alias for the complete report
-- lua requiemtags    : compact tag-only alias

print = require('scripts.Requiem.debug_log').print
requiemDebugEnabled = require('scripts.Requiem.debug_log').enabled

local self = require('openmw.self')
local types = require('openmw.types')
local ui = require('openmw.ui')
local NPC, Creature, Player = types.NPC, types.Creature, types.Player

local function p(text,color) pcall(ui.printToConsole,tostring(text),color or ui.CONSOLE_COLOR.Info) end
local function actor(obj)
    if not obj then return false end
    for _,T in ipairs({NPC,Creature,Player}) do local ok,v=pcall(T.objectIsInstance,obj); if ok and v then return true end end
    return false
end
local function cmd(s) s=string.lower(tostring(s or '')):gsub('^%s+',''):gsub('%s+$',''):gsub('^lua%s+',''); return s end
local function fmt(v) if type(v)=='number' then return string.format('%.2f',v):gsub('%.?0+$','') end return tostring(v or '') end
local function label(item) if not item then return '?' end; local n=tostring(item.name or ''); local id=tostring(item.id or ''); if n~='' and n~=id then return n..' ['..id..']' end; return id end
local function header(s) p(''); p('=== '..s..' ===',ui.CONSOLE_COLOR.Success) end
local function line(k,v) p(string.format('%-18s %s',k..':',tostring(v))) end
local function stat(s) if type(s)~='table' then return '-' end; return string.format('%s (base %s, mod %s)',fmt(s.current),fmt(s.base),fmt(s.modified)) end
local function join(t) return type(t)=='table' and (#t>0 and table.concat(t,', ') or '<none>') or '<none>' end

local function printTags(data)
    local r=data.record or {}; header('REQUIEM ACTOR TAGS'); line('Name',r.name~='' and r.name or r.id); line('Record ID',r.id); line('Kind',r.kind); line('Tags',join(data.tags))
end

local function printReport(d)
    local r=d.record or {}; header('REQUIEM ACTOR INSPECTOR')
    line('Name',r.name~='' and r.name or r.id); line('Record ID',r.id); line('Kind',r.kind); line('Level',(d.combat or {}).level or '?')
    if r.race and r.race~='' then line('Race',r.race) end; if r.class and r.class~='' then line('Class',r.class) end
    if r.creatureType and r.creatureType~='' then line('Creature type',r.creatureType) end
    if r.model and r.model~='' then line('Model',r.model) end; if r.soulValue then line('Soul value',r.soulValue) end
    line('Flags',string.format('essential=%s persistent=%s respawn=%s autocalc=%s',tostring(r.essential),tostring(r.persistent),tostring(r.respawning),tostring(r.autocalc)))
    if r.script and r.script~='' then line('MWScript',r.script) end

    header('TAGS / REQUIEM PERKS'); line('Tags',join(d.tags)); line('Perks',join(d.perks))

    header('RESOURCES / STATE'); local c=d.combat or {}; local rs=d.resources or {}
    line('Health',stat(rs.health)); line('Magicka',stat(rs.magicka)); line('Fatigue',stat(rs.fatigue))
    line('State',string.format('dead=%s knocked=%s hitRecovery=%s swimming=%s onGround=%s stance=%s',tostring(c.dead),tostring(c.knockedDown),tostring(c.hitRecovery),tostring(c.swimming),tostring(c.onGround),tostring(c.stance)))
    line('Speed',string.format('current %s | walk %s | run %s',fmt(c.currentSpeed),fmt(c.walkSpeed),fmt(c.runSpeed)))
    line('Carry',string.format('%s / %s',fmt(c.encumbrance),fmt(c.capacity))); line('Barter gold',fmt(c.barterGold))

    header('ATTRIBUTES'); local a=d.attributes or {}; local parts={}
    for _,id in ipairs({'strength','intelligence','willpower','agility','speed','endurance','personality','luck'}) do if a[id] then parts[#parts+1]=id..'='..stat(a[id]) end end
    for _,v in ipairs(parts) do p('  '..v) end

    header('SKILLS'); local keys={}; for k in pairs(d.skills or {}) do keys[#keys+1]=k end; table.sort(keys)
    for _,k in ipairs(keys) do p('  '..k..'='..stat(d.skills[k])) end

    header('AI / FACTIONS'); local ai=d.ai or {}; for _,k in ipairs({'hello','fight','flee','alarm'}) do if ai[k] then line(k,stat(ai[k])) end end
    if #(d.factions or {})==0 then p('  <no faction data>') else for _,f in ipairs(d.factions) do p(string.format('  %s | rank=%s rep=%s expelled=%s',f.id,fmt(f.rank),fmt(f.reputation),tostring(f.expelled))) end end

    header('EQUIPMENT'); if #(d.equipment or {})==0 then p('  <none>') else for _,e in ipairs(d.equipment) do p(string.format('  %-12s %s',e.slot..':',label(e.item))) end end

    header('KNOWN MAGIC'); local m=d.magic or {}; for _,bucket in ipairs({'abilities','powers','spells','diseases','blights','curses'}) do
        local list=m[bucket] or {}; p(string.format('  [%s] %d',string.upper(bucket),#list)); for _,sp in ipairs(list) do p(string.format('    %s | cost=%s',label(sp),fmt(sp.cost))) end
    end

    header('ACTIVE SPELL SOURCES'); if #(d.activeSpells or {})==0 then p('  <none>') else for _,sp in ipairs(d.activeSpells) do
        p(string.format('  %s | equipment=%s | activeId=%s',sp.id,tostring(sp.fromEquipment),sp.activeSpellId))
        for _,fx in ipairs(sp.effects or {}) do
            local extra=''; if fx.attribute~='' then extra=' attr='..fx.attribute elseif fx.skill~='' then extra=' skill='..fx.skill end
            p(string.format('    -> %s | mag=%s | left=%ss/%ss%s',fx.name~='' and fx.name or fx.id,fmt(fx.magnitude),fmt(fx.left),fmt(fx.duration),extra))
        end
    end end

    header('ACTIVE EFFECT TOTALS'); if #(d.activeEffects or {})==0 then p('  <none>') else for _,fx in ipairs(d.activeEffects) do
        local extra=''; if fx.attribute~='' then extra=' attr='..fx.attribute elseif fx.skill~='' then extra=' skill='..fx.skill end
        p(string.format('  %s [%s] = %s (base=%s mod=%s)%s',fx.name~='' and fx.name or fx.id,fx.id,fmt(fx.magnitude),fmt(fx.base),fmt(fx.modifier),extra))
    end end

    header('INVENTORY'); p(string.format('  total stack count=%s | resolved=%s | unique records=%d',fmt(d.inventoryTotal),tostring(d.inventoryResolved),#(d.inventory or {})))
    local cap=80; for i,e in ipairs(d.inventory or {}) do if i>cap then p(string.format('  ... %d more records omitted',#d.inventory-cap)); break end; p(string.format('  x%-4s %s',fmt(e.count),label(e))) end
    p(''); p('=== END REQUIEM ACTOR INSPECTOR ===',ui.CONSOLE_COLOR.Success)
end

local function onConsoleCommand(mode,command,selectedObject)
    local c=cmd(command); if c~='rqq' and c~='requieminspect' and c~='requiemtags' then return end
    if not actor(selectedObject) then p('[Requiem Inspector] Select an NPC or creature in the console first.',ui.CONSOLE_COLOR.Error); return end
    selectedObject:sendEvent('RequiemActorInspectRequest',{requester=self, tagsOnly=(c=='requiemtags')})
end
local function onResponse(data)
    if type(data)~='table' then return end
    if data.tagsOnly then printTags(data) else printReport(data) end
    if requiemDebugEnabled() then print(string.format('[Requiem:ActorInspector] record=%s kind=%s tags=%s perks=%s',tostring((data.record or {}).id),tostring((data.record or {}).kind),join(data.tags),join(data.perks))) end
end

return {engineHandlers={onConsoleCommand=onConsoleCommand},eventHandlers={RequiemActorInspectResponse=onResponse}}
