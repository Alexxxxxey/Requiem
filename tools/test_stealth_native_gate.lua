local rawPrint=print
-- Exercise the actual PLAYER resolver / update / lifecycle, not a parallel profile.
local cfg=require('scripts.Requiem.balance_config').stealthPrototype
local stat={base=100,modifier=0,damage=0,progress=.4}
local mastered,heavy=false,false
local snapshots={}
package.loaded['scripts.Requiem.debug_log']={enabled=function() return false end,print=function() end}
package.loaded['scripts.Requiem.armor_class']={getSkillId=function() return 'heavyarmor' end}
package.loaded['scripts.Requiem.armor_weight']={getRawWeight=function(item) return item.weight or 0 end}
package.loaded['openmw.core']={getGameTime=function() return 43200 end,sendGlobalEvent=function(event,data)
    assert(event=='RequiemPlayerStealthProfileUpdate');snapshots[#snapshots+1]=data
end}
package.loaded['openmw.self']={controls={sneak=true},cell={isExterior=false}}
package.loaded['openmw.nearby']={items={}}
package.loaded['openmw.util']={}
package.loaded['openmw.types']={Actor={
    getEquipment=function() return heavy and {{type='Armor'}} or {} end,
    activeSpells=function() return {isSpellActive=function() return false end} end,
    activeEffects=function() return {getEffect=function() return {magnitude=0} end} end,
    spells=function() return {} end,getCurrentSpeed=function() return 0 end},
    Armor={TYPE={Shield='shield'},objectIsInstance=function(o) return o.type=='Armor' end,record=function() return {type='cuirass'} end},
    Light={objectIsInstance=function() return false end},NPC={stats={skills={sneak=function() return stat end}}}}
local interfaces={RequiemPerks={isActive=function(id) return mastered and id=='requiem.sneak.stealth_1' end},
    RequiemLeveling={getSkillBase=function(id) assert(id=='sneak');return stat.base end}}
package.loaded['openmw.interfaces']=interfaces
local player=dofile('scripts/Requiem/stealth_player.lua')
interfaces.RequiemStealth=player.interface
player.engineHandlers.onInit()
assert(stat.damage==100 and stat.base==100 and stat.progress==.4)
assert(player.interface.getSourceSneak()==100 and not snapshots[#snapshots].sneakMastery)
assert(snapshots[#snapshots].skillDetectionMultiplier==1 and snapshots[#snapshots].nativeSneakSkill==0)
for i=1,50 do player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds) end
assert(stat.damage==100,'actual update must not compound adapter damage')
local save=player.engineHandlers.onSave()
player=dofile('scripts/Requiem/stealth_player.lua');interfaces.RequiemStealth=player.interface
player.engineHandlers.onLoad(save)
assert(stat.damage==100 and player.interface.getSourceSneak()==100,'actual load re-resolves exactly once')
mastered=true;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(stat.damage==0 and snapshots[#snapshots].sneakMastery and snapshots[#snapshots].skillDetectionMultiplier<1)
heavy=true;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(stat.damage==100 and snapshots[#snapshots].skillScalingBlockedByHeavyArmor and snapshots[#snapshots].skillDetectionMultiplier==1)
heavy=false;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds);assert(stat.damage==0)
mastered=false;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds);assert(stat.damage==100)
cfg.nativeSneakPerkGateEnabled=false;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds);assert(stat.damage==0)
-- Actual Stats Window skill builder preserves native tooltip, external colors,
-- and source skill. Isolate only the small builder's unrelated UI dependencies.
local file=assert(io.open('scripts/Requiem/stats_window_integration.lua'));local text=file:read('*a');file:close()
local body=assert(text:match([[(local function skillLine%(skillId%).-
end)

if supported then
SW%.modifySection]]))
local builder=assert(loadstring('return function(SW,C,I,types,self,skillModel,core,requiemSkillLine)\n'..body..'\nreturn skillLine end'))()
local nativeTooltip=function() return 'native base/progress tooltip' end
local make=builder({LineBuilders={SKILL=function() return {value=function() return {string='0'} end,tooltip=nativeTooltip} end}},
    {Colors={POSITIVE='positive',DAMAGED='damaged'}},interfaces,package.loaded['openmw.types'],package.loaded['openmw.self'],
    {hasCustomDisplayName=function() return false end},{stats={Skill={records={sneak=true,alchemy=true}}}},function() error('wrong builder') end)
cfg.nativeSneakPerkGateEnabled=true;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
local line=make('sneak');assert(line.value().string=='100' and not line.value().color and line.tooltip==nativeTooltip)
local canonicalTooltip=function()return'Current canonical skill description'end
local canonical=builder({LineBuilders={SKILL=function()return{value=function()return{string='native value'}end,tooltip=nativeTooltip}end},
    TooltipBuilders={HEADER=true}}, {Colors={POSITIVE='positive',DAMAGED='damaged'}},interfaces,
    package.loaded['openmw.types'],package.loaded['openmw.self'],
    {hasCustomDisplayName=function()return false end},{stats={Skill={records={sneak=true,alchemy=true}}}},
    function()return{tooltip=canonicalTooltip}end)
assert(canonical('sneak').tooltip==canonicalTooltip and canonical('sneak').value().string=='100'
    and canonical('alchemy').value().string=='native value',
    'Canonical description overrides retain native values and the source-Sneak adapter')
stat.modifier=15;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(line.value().string=='115' and line.value().color=='positive')
stat.modifier=0;stat.damage=stat.damage+20;player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(line.value().string=='80' and line.value().color=='damaged')
assert(make('alchemy').value().string=='0','unrelated native skill row untouched')

-- A light piece or shield can change movement noise without changing the
-- heavy-armor gate. Exercise the normal publication path for those changes.
local types=package.loaded['openmw.types']
local weight=require('scripts.Requiem.armor_weight')
local armorClass=require('scripts.Requiem.armor_class')
local lightPiece={type='Armor',part='cuirass',skill='lightarmor',weight=6}
local shield={type='Armor',part='shield',skill='heavyarmor',weight=8}
local equipment={lightPiece,lightPiece,shield,{type='Clothing',weight=5}}
local weightReads=0
weight.getRawWeight=function(item) weightReads=weightReads+1;return item.weight end
armorClass.getSkillId=function(item) return item.skill end
types.Actor.getEquipment=function() return equipment end
types.Armor.record=function(item) return {type=item.part} end
local before=#snapshots
player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(#snapshots==before+1 and snapshots[#snapshots].wornArmorWeight==14 and weightReads==2)
assert(not snapshots[#snapshots].heavyArmorWorn,'shield counts for hearing independently of the heavy-armor gate')
player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(#snapshots==before+1,'unchanged clothing must not add another broadcast')
shield.weight=8.00001
player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(#snapshots==before+2 and snapshots[#snapshots].wornArmorWeight==6+shield.weight)
equipment={}
player.engineHandlers.onUpdate(cfg.stealthProfileRefreshSeconds)
assert(#snapshots==before+3 and snapshots[#snapshots].wornArmorWeight==0)
rawPrint('PASS: actual stealth PLAYER profile/update/mastery/armor/config/load and Stats Window source-skill row')
