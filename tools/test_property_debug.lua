-- LuaJIT model: diagnostic-only interior scan, ownership uncertainty and trigger.
local config=require('scripts.Requiem.balance_config').propertyDebug
local rules=require('scripts.Requiem.property_debug_rules')
assert(config.enabled==true)
assert(rules.nameMatch("Balmora, Arrille's Tradehouse",'Arrille','arrille',config)=='FULL')
assert(rules.nameMatch('Балмора, Дом Кая Косадеса','Кай Косадес','caius',config)=='PARTIAL')
assert(rules.nameMatch('Seyda Neen, Census Office','Arrille','arrille',config)=='NONE')
assert(rules.furnitureKind('furn_bed_01',nil,nil,config)=='bed')
assert(rules.furnitureKind('furn_table_01',nil,nil,config)=='furniture')
assert(rules.furnitureKind('stable_01',nil,nil,config)==nil)
assert(rules.furnitureKind('rock_01',nil,nil,config)==nil)
local role,services=rules.npcRole({Barter=true,Travel=false},'trader',config)
assert(role=='merchant' and #services==1 and services[1]=='Barter')

local core={API_REVISION=129,l10n=function() return function(key) return key end end}
local kinds={}
for _,name in ipairs({'NPC','Door','Container','Activator','Static','Weapon','Armor',
    'Clothing','Potion','Ingredient','Miscellaneous','Book','Apparatus','Lockpick',
    'Probe','Repair','Light'}) do kinds[name]={name=name} end
kinds.NPC.record=function(obj) return obj.record end
kinds.Activator.record=function(obj) return obj.record end
kinds.Static.record=function(obj) return obj.record end
local emptyOwner={recordId=nil,factionId=nil,factionRank=nil}
local badOwner=setmetatable({},{__index=function() error('read denied') end})
local interior={id='balmora, arrilles tradehouse',name="Balmora, Arrille's Tradehouse",
    displayName="Balmora, Arrille's Tradehouse",isExterior=false,objects={}}
interior.objects.NPC={{recordId='arrille',record={name='Arrille',class='trader',
    servicesOffered={Barter=true,Travel=false}},enabled=true}}
interior.objects.Door={{recordId='door_01',owner=emptyOwner,enabled=true}}
interior.objects.Container={{recordId='chest_01',owner={recordId='arrille'},enabled=true}}
interior.objects.Activator={{recordId='furn_bed_01',owner={recordId='arrille'},
    record={name='Bed',model='furniture/bed.nif'},enabled=true}}
interior.objects.Static={{recordId='furn_table_01',owner=emptyOwner,
    record={model='furniture/table.nif'},enabled=true}}
interior.objects.Weapon={{recordId='iron_sword',owner=emptyOwner,count=2,enabled=true},
    {recordId='steel_dagger',owner=badOwner,enabled=true},
    {recordId='silver_dagger',enabled=true}}
function interior:getAll(kind) return self.objects[kind.name] or {} end
local exterior={id='seyda_neen',name='Seyda Neen',isExterior=true}
local player={cell=exterior}
local world={players={player}}
package.loaded['openmw.core']=core
package.loaded['openmw.world']=world
package.loaded['openmw.types']=kinds
local logged={}
local realPrint=print
print=function(line) logged[#logged+1]=line end
local global=require('scripts.Requiem.property_debug_global')
local function count(pattern)
    local n=0
    for _,line in ipairs(logged) do if line:find(pattern,1,true) then n=n+1 end end
    return n
end
local function has(pattern) return count(pattern)>0 end
global.engineHandlers.onUpdate(0.1)
assert(#logged==0)
player.cell=interior
global.engineHandlers.onUpdate(0.2)
assert(#logged==0)
global.engineHandlers.onUpdate(0.2)
assert(count('BEGIN | reason=ENTER')==1)
assert(has('NPC | recordId=arrille | name=Arrille')
    and has('nameMatch=FULL | displayNameMatch=FULL | recordIdMatch=FULL'))
assert(has('category=doors | refs=1 | units=1 | owned=0 | unowned=1'))
assert(has('category=containers | refs=1 | units=1 | owned=1 | unowned=0'))
assert(has('category=beds_furniture | refs=2 | units=2 | owned=1 | unowned=1'))
assert(has('category=loose_items | refs=3 | units=4 | owned=0 | unowned=1'))
assert(has('scanComplete=true'))
assert(has('unreadable=2') and has('OWNERSHIP_READ_ERROR | category=loose_items'))
assert(has('owner.recordId=arrille | owner.factionId=- | owner.factionRank=-'))
assert(has('HYPOTHESIS | result=MIXED | confidence=LOW_INCOMPLETE'))
assert(has('furniture=HEURISTIC_BY_ACTIVATOR_STATIC_ID_NAME_MODEL'))
global.engineHandlers.onUpdate(2)
assert(count('BEGIN | reason=ENTER')==1)
global.eventHandlers.RequiemPropertyDebugReport({})
assert(count('BEGIN | reason=COMMAND')==1)
local guild={id='balmora, mages guild',name='Balmora, Mages Guild',
    displayName='Balmora, Mages Guild',isExterior=false,
    objects={Door={{recordId='guild_door',owner={factionId='mages guild',factionRank=2}}}}}
guild.getAll=interior.getAll
player.cell=guild
global.engineHandlers.onUpdate(0.4)
assert(has('owner.recordId=- | owner.factionId=mages guild | owner.factionRank=2'))
assert(has('HYPOTHESIS | result=FACTION'))
player.cell=exterior
global.engineHandlers.onUpdate(1)
global.eventHandlers.RequiemPropertyDebugReport({})
assert(has('SKIP | reason=exterior'))
print=realPrint

local events={}
core.sendGlobalEvent=function(event,data) events[#events+1]={event,data} end
package.loaded['openmw.ui']={CONSOLE_COLOR={Info=1},printToConsole=function() end}
local command=require('scripts.Requiem.property_debug_player')
command.engineHandlers.onConsoleCommand('', 'lua rqproperty')
command.engineHandlers.onConsoleCommand('', 'lua somethingelse')
assert(#events==1 and events[1][1]=='RequiemPropertyDebugReport')

local faction,evidence,confidence=rules.hypothesis({cellName='Balmora, Mages Guild',
    npcs={},scanErrors={},categories={doors={owners={{factionId='mages guild',count=2}}}}},config)
assert(faction=='FACTION' and confidence=='PROVISIONAL' and #evidence>0)
local private=rules.hypothesis({cellName="Balmora, Caius Cosades' House",
    npcs={{match='FULL',services={}}},scanErrors={},categories={}},config)
local public=rules.hypothesis({cellName='Balmora, Eight Plates Tavern',
    npcs={{match='NONE',services={'Barter'}}},scanErrors={},categories={}},config)
local unknown=rules.hypothesis({cellName='Unnamed Interior',
    npcs={},scanErrors={},categories={}},config)
assert(private=='PRIVATE' and public=='PUBLIC_BUSINESS' and unknown=='UNKNOWN')
print('property debug: interior trigger, command, matching, furniture, separate ownership and uncertainty pass')
