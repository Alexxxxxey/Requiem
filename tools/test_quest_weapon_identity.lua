-- Actual canonical metadata and smithing/poison decisions. Engine mutation
-- boundaries are mocked; this does not establish native quest progression.
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local setup=assert(read('tools/test_weapon_poison_identity.lua'):match('^(.-)\nlocal glass ='))
local run=assert(loadstring(setup..'\n'..[=[
local native={
 record('solvistapp',W.LongBladeOneHand,{mwscript=''}),
 record('sunder',W.BluntOneHand,{mwscript='ouch_sunder'}),
 record('keening',W.ShortBladeOneHand,{mwscript='ouch_keening'}),
 -- Its native per-instance OnActivate/done state summons the pickup ghost.
 record('silver dagger_hanin cursed',W.ShortBladeOneHand,{mwscript='BILL_MarksSpiritSummon'}),
}
local ordinary=record('nordic broadsword',W.LongBladeOneHand,{mwscript=''})
local stats=require('scripts.Requiem.equipment_stats')
local smithing=require('scripts.Requiem.smithing_upgrade_rules')
local database=require('scripts.Requiem.equipment_database')
local policy=assert(database.items.solvistapp)
assert(policy.preserveRecordId==true)
local count=0;for key in pairs(policy)do count=count+1;assert(key=='preserveRecordId')end
assert(count==1,'identity-only policy acquired unrelated physical/perk fields')
local actor={id='player'}
local function object(rec)
 local result=item('instance:'..rec.id,rec.id)
 result.parentContainer=actor;result.count=1;result.isValid=function()return true end
 return result
end
local solvi=object(native[1])
local entry=assert(stats.getEntry(solvi))
assert(entry.preserveRecordId and entry.artifact~=true and entry.supported and entry.upgradeable)
assert(entry.material=='nordic' and entry.temperMaterial=='nordic')
local resolved=smithing.resolve(solvi)
assert(resolved.upgradeable and resolved.preserveRecordId and not resolved.artifact)
assert(#resolved.requiredPerks==1 and resolved.requiredPerks[1]=='requiem.smithing.basic',
 'quest identity added an artifact/Legendary requirement')
local source=read('scripts/Requiem/weapon_poison_global.lua')
local identity=assert(source:match('(local function preserveIdentity.-)\nlocal function initialize'))
local coating=assert(source:match('(local function startCoating.-)\nlocal function applyBottle'))
local completed,generated=0,0
local current
local chunk=assert(loadstring(identity..'\n'..coating..'\nreturn startCoating,preserveIdentity'))
setfenv(chunk,setmetatable({Weapon=Weapon,equipmentStats=stats,
 boundEquipment=require('scripts.Requiem.bound_equipment'),origins={},
 valid=function(o)return o and o:isValid()end,
 finishCoating=function(weapon,_,_,_,owner)
  assert(weapon==current and owner==actor and weapon.recordId==current.recordId);completed=completed+1
 end,notify=function()end,world={createRecord=function()generated=generated+1;error('quest original was cloned')end},
},{__index=_G}))
local coat,preserve=chunk()
for _,rec in ipairs(native)do
 current=object(rec)
 assert(smithing.resolve(current).preserveRecordId and preserve(current))
 assert(coat(current,{name='fixture'},'test-proc',3,actor))
 assert(current.recordId==rec.id)
end
assert(completed==4 and generated==0)
assert(not preserve(object(ordinary)) and not smithing.resolve(object(ordinary)).preserveRecordId,
 'ordinary unprotected weapons lost their existing isolation/stacking path')
report('PASS quest weapon identity: actual shared metadata, Solvistapp protected smithing/poison route with original ID, ordinary Basic requirements/no artifact or physical overrides; existing Sunder/Keening/Hanin native-script protection retained without cloning their originals, unrelated weapon unchanged; quest gameplay UNTESTED')
]=]))
setfenv(run,setmetatable({read=read},{__index=_G}));run()
