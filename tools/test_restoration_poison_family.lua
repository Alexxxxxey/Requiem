package.loaded['openmw.types']={Actor={activeEffects=function()return {getEffect=function()return nil end}end}}
package.loaded['openmw.interfaces']={}
-- Exercise the actual shared self-buff-direct branch, with a synthetic future rank.
local report=print
local balance=require('scripts.Requiem.balance_config')
local id=balance.restorationPoisonProtection.protection1.spellId
local profile=balance.magicCasting.spells[id]
local source=assert(io.open('scripts/Requiem/casting_controller_player.lua')):read('*a')
local releaseSource=assert(source:match(
    "(local function executeProfiledRelease.-)\n    if executor == 'bound%-weapon%-direct' then"))
local entries={}
local nextId=2
local removals,adds,charges,refunds,xp,noise=0,0,0,0,0,0
local lastCostMultiplier
local active=setmetatable(entries,{__index={
    remove=function(_,activeId)
        removals=removals+1
        for index,entry in ipairs(entries) do
            if entry.activeSpellId==activeId then table.remove(entries,index);return end
        end
    end,
    add=function(_,options)
        adds=adds+1;nextId=nextId+1
        assert(options.stackable==false and options.ignoreSpellAbsorption and
            options.ignoreReflect and options.ignoreResistances)
        entries[#entries+1]={id=options.id,activeSpellId=nextId}
    end,
}})
local messages={}
local I={RequiemRestorationHealing={canRelease=function()return true end,
    applied=function()return true end},
    RequiemSpellNoise={emitCast=function()noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},
        skillUsed=function(school)assert(school=='restoration');xp=xp+1 end}}
local env=setmetatable({profiles={releaseExecutor=function()return 'self-buff-direct'end},
    number=function(x,d)return tonumber(x) or d end,
    Actor={activeSpells=function()return active end},self={},I=I,
    mageArmorDurationPreview=function()return nil end,
    commitDirectMagicCost=function(_,multiplier)
        charges=charges+1;lastCostMultiplier=multiplier;return true
    end,
    commitReservedMagicCost=function()return true end,
    refundReservedMagicCost=function()refunds=refunds+1 end,
    playPreparedReleaseSound=function()end,setCastMode=function()end,
    cfg=balance.magicCasting,L=function(k)return k end,
    ui={showMessage=function(k)messages[#messages+1]=k end},
    requiemDebugEnabled=function()return false end,
},{__index=_G})
local chunk=assert(loadstring(releaseSource..'\nreturn false\nend\nreturn executeProfiledRelease'))
setfenv(chunk,env)
local release=chunk()
entries[1]={id='requiem_rest_healing_aura_1',activeSpellId=1}
entries[2]={id='vanilla_poison_resistance',activeSpellId=2}
assert(release(id,profile,'test',false,nil))
assert(charges==1 and adds==1 and removals==0 and xp==1 and noise==1)
assert(#entries==3 and entries[3].id==id)
local firstSource=entries[3].activeSpellId
assert(release(id,profile,'test',false,nil))
assert(charges==2 and adds==2 and removals==1 and xp==2 and noise==2)
assert(#entries==3 and entries[3].id==id and entries[3].activeSpellId~=firstSource)
assert(entries[1].id=='requiem_rest_healing_aura_1' and entries[2].id=='vanilla_poison_resistance')
assert(release(id,profile,'test',true,profile.empowered))
assert(charges==3 and adds==3 and removals==2 and xp==3 and noise==3)
assert(lastCostMultiplier==1.5)
assert(#entries==3 and entries[3].id==balance.restorationPoisonProtection.protection1.empoweredRecordId)
assert(release(id,profile,'test',false,nil))
assert(charges==4 and adds==4 and removals==3 and xp==4 and noise==4)
assert(#entries==3 and entries[3].id==id)
assert(release(id,profile,'test',true,profile.empowered))
assert(#entries==3 and entries[3].id==balance.restorationPoisonProtection.protection1.empoweredRecordId)
local strongerId='test_future_poison_protection_2'
local stronger={releaseExecutor='self-buff-direct',releaseInterface='RequiemRestorationHealing',
    directEffects={0},castSchool='restoration',exclusiveGroup=profile.exclusiveGroup,
    exclusiveFamilyStrength=2}
balance.magicCasting.spells[strongerId]=stronger
local previousRemovals=removals
assert(release(strongerId,stronger,'test',false,nil))
assert(#entries==3 and entries[3].id==strongerId and removals==previousRemovals+1)
local beforeCharge,beforeAdd=charges,adds
assert(not release(id,profile,'test',false,nil,'reserved'))
assert(refunds==1 and charges==beforeCharge and adds==beforeAdd and
    messages[#messages]=='RestorationProtectionStrongerActive')
assert(#entries==3 and entries[3].id==strongerId)
balance.magicCasting.spells[strongerId]=nil
report('PASS native Poison Protection recast refreshes once, Aura/native sources coexist, stronger replaces weaker and weaker cast refunds')
