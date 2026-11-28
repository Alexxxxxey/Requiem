-- Execute the registered GLOBAL bridge with native state and sign APIs mocked.
local startingRules=require('scripts.Requiem.starting_spell_rules')
local spellCatalog=require('scripts.Requiem.spell_catalog')
local function fixture()
    local sent, mutation = {}, {set=0,add=0,remove=0}
    local vars = {state=11,rwdone=1,timer=0.7}
    local native = {recordId='CharGenClassNPC',variables=vars}
    local sign = 'old'
    local spells = {old_spell=true,shared_spell=true}
    function spells:add(id)
        mutation.add=mutation.add+1
        if mutation.failAdd or mutation.failFor==id then error('fixture spell-add failure')end
        if mutation.noWriteFor==id then return end
        if mutation.deferred then mutation.flush=function() self[id]=true end;return end
        self[id]=true
        if mutation.applyThenFail==id then error('fixture error after applying')end
    end
    function spells:remove(id)
        mutation.remove=mutation.remove+1
        if mutation.failRemove then error('fixture spell-remove failure')end
        if mutation.deferred then mutation.flush=function() self[id]=nil end;return end
        self[id]=nil
    end
    local player = {sendEvent=function(_,name,data)sent[#sent+1]={name=name,data=data}end}
    local records={}
    for _,meta in ipairs(spellCatalog.implemented())do records[meta.id]={id=meta.id,type='Spell'}end
    local world = {players={player},activeActors={{}},mwscript={getLocalScript=function()return native end}}
    local types = {Player={birthSigns={records={
        old={name='Old',spells={'old_spell','shared_spell'}},
        new={name='New',spells={'new_spell','shared_spell'}},
    }},getBirthSign=function()
        if mutation.failGet then error('fixture sign read failure')end
        return sign
    end,setBirthSign=function(_,id)
        mutation.set=mutation.set+1
        if mutation.fail then error('fixture setBirthSign failure')end
        sign=id
    end},Actor={spells=function()return spells end}}
    local env=setmetatable({require=function(name)
        if name=='openmw.world'then return world end
        if name=='openmw.types'then return types end
        if name=='openmw.core'then return {magic={spells={records=records},SPELL_TYPE={Spell='Spell'}},
            sendGlobalEvent=function(name,data) assert(name=='Requiem_VerifyBirthsignSpell' and not mutation.verify);mutation.verify=data end}end
        if name=='scripts.Requiem.starting_spell_rules'then return startingRules end
        if name=='scripts.Requiem.debug_log'then return {print=function()end,enabled=function()return false end}end
        error(name)
    end},{__index=_G})
    local function loadBridge()
        local chunk=assert(loadfile('scripts/Requiem/chargen_bridge.lua'));setfenv(chunk,env)
        return chunk()
    end
    return loadBridge(),vars,sent,mutation,spells,world,function()return sign end,loadBridge,records
end

-- Name alone does not bypass the held class stage: PLAYER sends this event
-- only after confirming its staged mechanical choices.
do
    local b,v,s=fixture()
    b.engineHandlers.onUpdate();b.engineHandlers.onUpdate()
    assert(#s==1 and s[1].name=='Requiem_OpenNativeChargenClassMenu' and v.state==11)
    b.eventHandlers.Requiem_NativeChargenClassCreated{id='',name='Name'}
    assert(v.state==11)
    b.engineHandlers.onUpdate();assert(#s==2)
    b.eventHandlers.Requiem_NativeChargenClassCreated{id='runtime_class',name='Странник'}
    assert(v.state==12 and v.rwdone==2 and v.timer==0)
    b.engineHandlers.onUpdate();assert(#s==2,'class release must not offer sign before native state13')
    b.eventHandlers.Requiem_NativeChargenClassCreated{id='runtime_class',name='Duplicate'}
    assert(v.state==12)
end

-- Preserve unexpected native class holds instead of forcibly advancing them.
do
    local b,v,s=fixture();v.rwdone=0
    b.engineHandlers.onUpdate();assert(#s==0 and v.state==11)
    v.rwdone=1;b.engineHandlers.onUpdate();assert(#s==1)
    b.eventHandlers.Requiem_NativeChargenClassRetry();b.engineHandlers.onUpdate();assert(#s==2)
end

-- Original speech/menu stages offer the custom sign exactly once; current-load
-- and PLAYER inactive retry reoffer without saving a transient requested flag.
do
    local b,v,s=fixture();v.rwdone=2
    for _,state in ipairs({12,14,15,18,-1})do
        v.state=state;b.engineHandlers.onUpdate();assert(#s==0)
    end
    v.state=13
    b.engineHandlers.onUpdate();b.engineHandlers.onUpdate()
    assert(#s==1 and s[1].name=='Requiem_OpenBirthsignMenu' and v.state==13)
    b.eventHandlers.Requiem_NativeBirthsignRetry();b.engineHandlers.onUpdate();assert(#s==2)
    b.engineHandlers.onLoad();b.engineHandlers.onUpdate();assert(#s==3)
    b.engineHandlers.onNewGame();b.engineHandlers.onUpdate();assert(#s==4)
    v.state=14;b.engineHandlers.onUpdate();v.state=13;b.engineHandlers.onUpdate();assert(#s==5)
end

-- The held native sign stage is a prerequisite BEFORE any spell/sign write.
for _,state in ipairs({11,12,14,15,-1})do
    local b,v,s,m,spells=fixture();v.state=state
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(m.set==0 and m.remove==0 and m.add==0 and spells.old_spell)
    assert(v.state==state and #s==1 and not s[1].data.ok and s[1].data.nativeStage)
end
do
    local b,v,s,m,spells=fixture();v.state=13
    b.eventHandlers.Requiem_ApplyBirthSign{id='missing',nativeStage=true}
    assert(v.state==13 and m.set==0 and m.add==0 and m.remove==0 and spells.old_spell)
    assert(not s[1].data.ok and s[1].data.nativeStage and s[1].data.id=='missing')
end

-- Only a successful application releases the native hold; preserve shared sign
-- sources and the original class completion marker while advancing to15.
do
    local b,v,s,m,spells,_,getSign=fixture();v.state=13;v.rwdone=2
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(m.set==1 and m.remove==1 and m.add==1 and getSign()=='new')
    assert(not spells.old_spell and spells.shared_spell and spells.new_spell)
    assert(v.state==15 and v.timer==0 and v.rwdone==2)
    assert(#s==1 and s[1].name=='Requiem_BirthSignApplied' and s[1].data.ok
        and s[1].data.nativeStage and s[1].data.id=='new' and s[1].data.oldId=='old')
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(m.set==1 and m.add==1 and m.remove==1 and v.state==15 and s[2].data.ok,
        'duplicate application must acknowledge the receipt without mutation')
end

-- Save after GLOBAL committed/released the stage but before PLAYER received its
-- acknowledgement. A fresh VM restores only this receipt and re-acks the exact
-- same request after native progression, without a second grant or state write.
do
    local b,v,s,m,spells,_,getSign,reload=fixture();v.state=13;v.rwdone=2
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    local saved=b.engineHandlers.onSave()
    assert(saved.nativeBirthsignReceipt.id=='new' and saved.nativeBirthsignReceipt.oldId=='old')
    local nextBridge=reload();nextBridge.engineHandlers.onLoad(saved)
    -- The original queued event is intentionally lost at the save boundary.
    for index=#s,1,-1 do s[index]=nil end
    v.state=18;v.timer=0.5
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(#s==1 and s[1].data.ok and s[1].data.nativeStage and s[1].data.oldId=='old')
    assert(v.state==18 and v.timer==0.5 and m.set==1 and m.add==1 and m.remove==1
        and getSign()=='new' and spells.new_spell)
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='old',nativeStage=true}
    assert(not s[2].data.ok and m.set==1 and m.add==1 and m.remove==1)
    -- A copied snapshot cannot mutate the owner receipt by reference.
    saved.nativeBirthsignReceipt.id='old'
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(s[3].data.ok and m.set==1)
    -- Replacing the current native sign invalidates the old receipt match.
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='old'}
    local sets,adds,removes=m.set,m.add,m.remove
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(not s[#s].data.ok and m.set==sets and m.add==adds and m.remove==removes)
end
-- Fresh new-game/reset state never accepts a receipt from a different session.
do
    local b,v,s,m=fixture();v.state=13
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    b.engineHandlers.onNewGame()
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(not s[#s].data.ok and m.set==1)
end
do
    local b,v,s,m=fixture();v.state=13;m.fail=true
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(v.state==13 and not s[1].data.ok and s[1].data.nativeStage)
end
for _,failure in ipairs({'failAdd','failRemove'})do
    local b,v,s,m=fixture();v.state=13;m[failure]=true
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(v.state==13 and not s[1].data.ok and s[1].data.nativeStage)
    m[failure]=false
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(v.state==15 and s[2].data.ok,'retry must finish the held native stage')
end

-- The existing explicit generic sign API remains independent of native chargen.
do
    local b,v,s,m=fixture();v.state=-1
    b.eventHandlers.Requiem_ApplyBirthSign{id='new'}
    assert(m.set==1 and v.state==-1 and s[1].data.ok and not s[1].data.nativeStage)
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true}
    assert(not s[2].data.ok and m.set==1,'a matching native sign alone is not a committed receipt')
end

local function starterPayload(records)
    local alteration=startingRules.available('alteration',records,'Spell')
    local destruction=startingRules.available('destruction',records,'Spell')
    assert(#alteration>=2 and #destruction>=2)
    return {major={'destruction'},minor={'alteration'},choices={
        alteration=alteration[1].id,destruction=destruction[1].id}},alteration,destruction
end
local function clone(value)
    if type(value)~='table'then return value end
    local result={};for key,item in pairs(value)do result[key]=clone(item)end;return result
end

-- Validate every class-school choice before even removing an old birthsign
-- source. Missing/foreign/higher/private/non-Spell entries cannot commit.
for _,bad in ipairs({'missing','extra','school','higher','private','type','payload','array'})do
    local b,v,s,m,spells,_,_,_,records=fixture();v.state=13
    local payload=starterPayload(records)
    if bad=='missing'then payload.choices.alteration=nil
    elseif bad=='extra'then payload.choices.restoration=payload.choices.alteration
    elseif bad=='school'then payload.choices.alteration=payload.choices.destruction
    elseif bad=='higher'then payload.choices.destruction='requiem_firebolt'
    elseif bad=='private'then payload.choices.destruction='requiem_test_fake'
    elseif bad=='type'then records[payload.choices.destruction].type='Ability'
    elseif bad=='payload'then payload.extra=true
    elseif bad=='array'then payload.major={destruction=true}end
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(v.state==13 and m.set==0 and m.add==0 and m.remove==0 and spells.old_spell
        and not s[1].data.ok and not b.engineHandlers.onSave().nativeBirthsignReceipt,bad)
end

-- Initial selections are only granted at the irreversible sign confirmation.
-- A partial failure keeps the exact payload/sign bound to the existing receipt,
-- retains13 and continues after current-save restore without duplicate writes.
do
    local b,v,s,m,spells,_,getSign,reload,records=fixture();v.state=13
    local payload,alternatives=starterPayload(records)
    local first,last=payload.choices.alteration,payload.choices.destruction
    m.failFor=last
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(v.state==13 and getSign()=='new' and spells[first] and not spells[last]
        and m.set==1 and m.remove==1 and m.add==3 and not s[1].data.ok)
    local saved=b.engineHandlers.onSave()
    assert(saved.nativeBirthsignReceipt.signSet and not saved.nativeBirthsignReceipt.complete
        and saved.nativeBirthsignReceipt.oldId=='old'
        and saved.nativeBirthsignReceipt.startingSpells.choices.alteration==first)
    local changed=clone(payload);changed.choices.alteration=alternatives[2].id
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=changed}
    b.eventHandlers.Requiem_ApplyBirthSign{id='old',nativeStage=true,startingSpells=payload}
    assert(not s[2].data.ok and not s[3].data.ok and m.set==1 and m.add==3 and m.remove==1)
    local nextBridge=reload();nextBridge.engineHandlers.onLoad(saved)
    saved.nativeBirthsignReceipt.startingSpells.choices.alteration=alternatives[2].id
    assert(nextBridge.engineHandlers.onSave().nativeBirthsignReceipt.startingSpells.choices.alteration==first,
        'Current receipt owns a detached immutable payload')
    m.failFor=nil;m.applyThenFail=last
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(v.state==15 and s[#s].data.ok and spells[first] and spells[last]
        and m.set==1 and m.remove==1 and m.add==4,
        'Verified native add succeeds even if its call throws after applying')
    local complete=nextBridge.engineHandlers.onSave()
    assert(complete.nativeBirthsignReceipt.complete)
    -- Completed retries never re-set or add, even before native state advances.
    v.state=13
    nextBridge.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(s[#s].data.ok and v.state==13 and m.set==1 and m.add==4 and m.remove==1)
    v.state=18
    local restored=reload();restored.engineHandlers.onLoad(complete)
    restored.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(s[#s].data.ok and v.state==18 and m.set==1 and m.add==4 and m.remove==1)
    restored.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=changed}
    local extra=clone(payload);extra.choices.restoration=first
    restored.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=extra}
    assert(not s[#s-1].data.ok and not s[#s].data.ok and m.set==1 and m.add==4)
end

-- OpenMW commits each spell write between Lua updates, even in the paused picker.
do
    local b,v,s,m,spells,_,_,_,records=fixture();v.state=13;m.deferred=true
    local payload=starterPayload(records)
    local request={id='new',nativeStage=true,startingSpells=payload}
    b.eventHandlers.Requiem_ApplyBirthSign(request)
    for _=1,4 do
        assert(v.state==13 and #s==0 and m.verify)
        b.eventHandlers.Requiem_ApplyBirthSign(request)
        local check=m.verify;m.verify=nil
        m.flush()
        b.eventHandlers.Requiem_VerifyBirthsignSpell(check)
    end
    assert(v.state==15 and #s==1 and s[1].data.ok and not m.verify)
    assert(m.set==1 and m.remove==1 and m.add==3 and spells.new_spell
        and spells[payload.choices.alteration] and spells[payload.choices.destruction])
end
-- An already-known choice is valid and is never added again. A success return
-- without actual spellbook membership must retain the native hold for retry.
do
    local b,v,s,m,spells,_,_,_,records=fixture();v.state=13
    local payload=starterPayload(records)
    spells[payload.choices.alteration]=true
    m.noWriteFor=payload.choices.destruction
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(#s==0 and m.verify)
    b.eventHandlers.Requiem_VerifyBirthsignSpell(m.verify);m.verify=nil
    assert(v.state==13 and not s[1].data.ok and m.set==1 and m.add==2)
    m.noWriteFor=nil
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=payload}
    assert(v.state==15 and s[2].data.ok and m.set==1 and m.add==3
        and spells[payload.choices.destruction])
end
do
    local b,v,s,m=fixture();v.state=13
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,
        startingSpells={major={'onehanded','block'},minor={'sneak'},choices={}}}
    assert(v.state==15 and s[1].data.ok and m.add==1,'A nonmagic class adds only its birthsign source')
end
do
    local b,v,s,m,_,_,_,_,records=fixture();v.state=13;m.failGet=true
    b.eventHandlers.Requiem_ApplyBirthSign{id='new',nativeStage=true,startingSpells=starterPayload(records)}
    assert(v.state==13 and not s[1].data.ok and m.set==0 and m.add==0 and m.remove==0,
        'An unreadable old native sign cannot authorize destructive replacement')
end

print('PASS: native class11→12, original sign13→15 hold, strict pre-mutation gate, once-only offers, current-load/retry and pending-ack receipt, no duplicate grant, authenticated ack and generic sign API')
print('PASS class starting spell commit: exact school/Novice preflight, immutable sign+selection receipt, partial native failure/current-save retry, verified grants, known choices and completed replay without writes')
