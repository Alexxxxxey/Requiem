-- Execute installed read-only SD parser/provider against the Cities public TSV.
local root="/Users/aleksey/Downloads/Sun's Dusk/"
local path='optional/requiem_cities/SD_statics/Requiem_Cities.txt'
types={Static={records={}},Activator={records={}},Light={records={}},NPC={records={}},Creature={records={}}};log=function()end
core={contentFiles={has=function(name)return name=='Requiem_Cities.omwaddon'end},getFormId=function(name,n)assert(n==0x3741);return 'xxxxxxxtest-basin'end}
vfs={pathsWithPrefix=function(prefix)local once=false;return function()if not once then once=true;return path end end end,open=function(p)return io.open(p)end}
assert(loadfile(root..'scripts/SunsDusk/staticsParser.lua'))()
assert(dbStatics['test-basin'].bath);assert(dbStatics['t_com_furn_basin_01']==nil)
local file=assert(io.open(root..'scripts/SunsDusk/player_modules/p_clean.lua'));local source=file:read('*all');file:close()
local classifier=assert(source:match('(local function isBathStatic.-\nend)'))
local first=assert(source:find('G_worldInteractions.bathStatic =',1,true));local last=assert(source:find('-- --------------------- world interaction registration - wash basins',first,true))
G_worldInteractions={};saveData={m_temp={water={wetness=0}}};isWearingBathingClothing=function()return true end
local actual='local cleanData={};local bathMenuElement=nil\n'..classifier..'\n'..source:sub(first,last-1)
assert(loadstring(actual))()
local p=G_worldInteractions.bathStatic;local b={id='test-basin',recordId='t_com_furn_basin_01'}
assert(p.canInteract(b,'Static'));assert(not p.canInteract(b,'Miscellaneous'));assert(not p.canInteract({id='another-basin',recordId=b.recordId},'Static'))
local a=p.getActions(b,'Static')[1];assert(a.label=='Bathe'and a.preferred=='ToggleWeapon'and not a.disabled)
print('PASS exact placed washstand: actual SD TSV parser and bathStatic provider recognise only Cities ref 0x3741, F/ToggleWeapon action; no external source edits')
