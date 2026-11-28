-- Actual teleport continuation/GLOBAL Mark state and Restoration healing owner.
-- Engine UI/native Cure APIs and the paid receipt authority are modeled here;
-- controller preparation and native-charge transactions have separate models.
local report=print
local balance=require('scripts.Requiem.balance_config')
local items=require('scripts.Requiem.channel_item_profiles')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
local events,replies={},{}
local mode,layout
local noise,xp,spent,sequence=0,0,0,0
local receipt
local actor={id='player',category='living',health={current=100,base=200,modifier=0},
    fatigue={current=20,base=200,modifier=0},active={},position={x=1,y=2,z=3}}
actor.object=actor
function actor:isValid()return true end
function actor:sendEvent(name,data)replies[#replies+1]={name=name,data=data}end
local function matches(source)
    return receipt and type(source)=='table' and source.kind=='enchantedItem'
        and source.token==receipt.token and source.recordId==receipt.recordId
end
local authority={isActiveSource=function(source)return matches(source) and receipt.phase=='paid' or false end,
    consumeRelease=function(source,id)
        if not matches(source) or receipt.phase~='paid' or id~=receipt.spellId then return false end
        receipt.phase='consumed';spent=spent+1;return true
    end}
local I={RequiemChannelScrolls=authority,
    RequiemSpellNoise={emitCast=function(_,empowered)assert(not empowered);noise=noise+1 end},
    SkillProgression={SKILL_USE_TYPES={Spellcast_Success=1},skillUsed=function()xp=xp+1 end},
    UI={getMode=function()return mode end,addMode=function()mode='Interface'end,removeMode=function()mode=nil end},
    MWUI={templates={textNormal={},textHeader={}}}}
local core={l10n=function()return function(key)return key end end,
    isWorldPaused=function()return false end,
    sendGlobalEvent=function(name,data)events[#events+1]={name=name,data=data}end}
package.loaded['openmw.core']=core
package.loaded['openmw.self']=actor
package.loaded['openmw.types']={Actor={isDead=function(a)return a.dead==true end}}
package.loaded['openmw.interfaces']=I
package.loaded['openmw.ui']={TYPE={Text=1,Flex=2},ALIGNMENT={Center=1},content=function(value)return value end,
    create=function(value)
        layout=value.content[1].content
        return{destroy=function()end,update=function(element)layout=element.layout.content[1].content end}
    end,showMessage=function()end}
package.loaded['openmw.util']={vector2=function(x,y)return{x=x,y=y}end}
package.loaded['openmw.async']={callback=function(_,callback)return callback end}
package.loaded['scripts.Requiem.item_picker_ui']={fixedWindow=dofile('tools/fixtures/floating_window_ui.lua'),
    area=function(rows)return {content=rows}end,
    registerKeyboardMenu=function()end,unregisterKeyboardMenu=function()end,
    selectedTextColor='selected',disabledTextColor='disabled',selectionSlot=function(inner,w,h,selected,click)
        return{selected=selected,content={inner},events={mouseClick=click}}
    end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
local allowed=true
local moves,networkCalls={},{}
local point={cellId='A',x=1,y=2,z=3,yaw=0,name='A'}
package.loaded['scripts.Requiem.teleport_destination']={allowed=function()return allowed end,
    capture=function()return point end,toPoint=function(_,destination)
        if not allowed then return false end;moves[#moves+1]=destination;return true
    end}
package.loaded['scripts.Requiem.intervention_destinations']={resolve=function(_,network,limit)
    networkCalls[#networkCalls+1]={network=network,limit=limit}
    return{{cellId=network,x=0,y=0,z=0,yaw=0,name=network..'-nearest'}}
end}
local teleport=dofile('scripts/Requiem/mysticism_teleport_player.lua')
local global=dofile('scripts/Requiem/mysticism_teleport_global.lua')
local function sourceFor(def)
    sequence=sequence+1
    receipt={token=tostring(sequence),recordId=def.recordId,spellId=def.spellId,phase='paid'}
    return{kind='enchantedItem',token=receipt.token,recordId=receipt.recordId}
end
local function flush()
    while #events>0 or #replies>0 do
        while #events>0 do
            local event=table.remove(events,1);assert(global.eventHandlers[event.name],event.name)(event.data)
        end
        while #replies>0 do
            local event=table.remove(replies,1);assert(teleport.eventHandlers[event.name],event.name)(event.data)
        end
    end
end
local teleports={assert(items.byRecord('amulet of mark')),assert(items.byRecord('amulet of recall')),
    assert(items.byRecord('amulet of almsivi intervention')),assert(items.byRecord('amulet of divine intervention')),
    assert(items.byRecord("adusamsi's_ring")),assert(items.byRecord('mark_ring')),assert(items.byRecord('recall_ring'))}
for _,def in ipairs(teleports)do
    local source=sourceFor(def)
    local before=spent
    for _,invalid in ipairs({{kind='scroll',token=source.token,recordId=source.recordId},
        {kind='enchantedItem',token='forged',recordId=source.recordId},
        {kind='enchantedItem',token=source.token,recordId='foreign'}})do
        assert(not teleport.interface.release(def.spellId,false,invalid))
    end
    assert(not teleport.interface.release(def.spellId,true,source))
    assert(not teleport.interface.release('not-a-teleport',false,source))
    assert(spent==before and #events==0)
    assert(teleport.interface.release(def.spellId,false,source))
    assert(spent==before+1 and receipt.phase=='consumed' and #events==1)
    assert(not teleport.interface.release(def.spellId,false,source),'a duplicate paid source cannot dispatch again')
    receipt=nil -- Deferred result no longer depends on the closed source.
    local request=events[1]
    flush()
    global.eventHandlers[request.name](request.data);flush()
    assert(xp==0)
end
assert(global.engineHandlers.onSave().slots[1].cellId=='A')
assert(#moves==5 and networkCalls[1].network=='almsivi' and networkCalls[2].network=='divine'and networkCalls[3].network=='divine')
assert(networkCalls[1].limit==1 and networkCalls[2].limit==1)
-- No mark/restriction after the accepted dispatch are still spent attempts.
global.engineHandlers.onLoad(nil)
local recall=teleports[2]
local before=spent
assert(teleport.interface.release(recall.spellId,false,sourceFor(recall)));flush()
assert(spent==before+1 and xp==0 and #moves==5)
allowed=false
assert(teleport.interface.release(teleports[1].spellId,false,sourceFor(teleports[1])));flush()
assert(spent==before+2 and xp==0);allowed=true
-- Normal item Mark uses the same three existing slots and replacement menu.
local saved={slots={},active=2}
for index=1,3 do saved.slots[index]={cellId='old'..index,x=index,y=0,z=0,yaw=0,name='old'..index}end
global.engineHandlers.onLoad(saved)
local mark=teleports[1]
assert(teleport.interface.release(mark.spellId,false,sourceFor(mark)));flush();receipt=nil
teleport.engineHandlers.onFrame();teleport.engineHandlers.onFrame();assert(mode=='Interface')
layout[2].content[1].content[2].events.mouseClick();layout[#layout].content[1].events.mouseClick();flush()
saved=global.engineHandlers.onSave()
assert(saved.slots[2].cellId=='A' and saved.slots[1].cellId=='old1' and saved.active==2 and xp==0)
-- Escape/cancel and load discard choices without refunding or applying again.
for _,cancel in ipairs({'escape','load','death'})do
    before=spent
    assert(teleport.interface.release(mark.spellId,false,sourceFor(mark)));flush();receipt=nil
    teleport.engineHandlers.onFrame();teleport.engineHandlers.onFrame();assert(mode=='Interface')
    local oldToken=sequence
    if cancel=='escape' then mode=nil;teleport.engineHandlers.onFrame();flush()
    elseif cancel=='death' then actor.dead=true;teleport.engineHandlers.onFrame();flush();actor.dead=false
    else global.engineHandlers.onLoad(global.engineHandlers.onSave());teleport.engineHandlers.onLoad()end
    assert(spent==before+1 and xp==0)
    teleport.eventHandlers.RequiemMysticismTeleportResult({token=oldToken,result='SUCCESS'});assert(xp==0)
end
-- Ordinary spell success still grants one XP; no item path changes its result.
I.RequiemSpellNoise.emitCast=function()noise=noise+1 end
global.engineHandlers.onLoad(nil)
assert(teleport.interface.release('mark',false));flush();assert(xp==1)
report('PASS: seven actual charged teleport sources including Adusamsi/Mark/Recall rings consume exact paid release once, share GLOBAL Mark slots/nearest network, survive closed source through selection, spend no-mark/restricted/cancel/load attempts, suppress item XP, preserve ordinary spell XP and duplicate guards')

-- Actual Restoration owner: fixed50 Health and existing native disease cures.
local curePackets,attempts,impacts={},0,0
local failNative=false
core.magic={SPELL_TYPE={Spell=0},RANGE={Self=0},spells={records={}},effects={records={
    restorehealth={hitStatic='heal'},curecommondisease={hitStatic='common'},cureblightdisease={hitStatic='blight'}}}}
for _,key in ipairs({'common','blight'})do
    local cure=balance.restorationDiseaseCure[key]
    core.magic.spells.records[cure.selfId]={type=0,effects={{id=cure.effectId,range=0,area=0,
        duration=0,magnitudeMin=0,magnitudeMax=0}}}
end
setmetatable(actor.active,{__index={add=function(_,packet)
    attempts=attempts+1
    assert(packet.caster==actor and packet.stackable and packet.effects[1]==0 and #packet.effects==1)
    assert(packet.ignoreResistances and packet.ignoreSpellAbsorption and packet.ignoreReflect)
    if failNative then error('native cure rejected after dispatch')end
    curePackets[#curePackets+1]=packet
    if packet.id==balance.restorationDiseaseCure.common.selfId then actor.common=false
    elseif packet.id==balance.restorationDiseaseCure.blight.selfId then actor.blight=false
    else error('an unapproved native payload was dispatched')end
end,remove=function()error('item healing must not manually purge active spell sources')end}})
local types=package.loaded['openmw.types']
types.Actor.activeSpells=function(a)return a.active end
types.Actor.stats={dynamic={health=function(a)return a.health end,fatigue=function(a)return a.fatigue end,
    magicka=function()error('item healing must not read Magicka')end}}
types.Static={record=function(id)return{model=id..'.nif'}end}
types.NPC={stats={skills={restoration=function()error('item healing must not read Restoration skill')end}}}
I.RequiemPerks={isActive=function()error('fixed item healing must not consult Restoration perks')end}
package.loaded['scripts.Requiem.detection_actor']={classify=function(a)return not a.dead and a.category or nil end}
package.loaded['openmw.animation']={addVfx=function()impacts=impacts+1 end,removeVfx=function()end}
local restoration=dofile('scripts/Requiem/restoration_healing_player.lua')
local ashamanu=assert(items.byRecord('amulet of ashamanu (unique)'))
local heal=restoration.interface.releaseItem
for _,invalid in ipairs({{kind='scroll',recordId=ashamanu.recordId},{kind='staff',recordId=ashamanu.recordId},
    {kind='enchantedItem',recordId='foreign'},{kind='enchantedItem',recordId=ashamanu.recordId,token='forged'}})do
    assert(not heal(ashamanu.spellId,invalid))
end
assert(not heal(ashamanu.spellId,nil))
local source=sourceFor(ashamanu);before=spent
assert(not heal(teleports[1].spellId,source) and spent==before)
for _,category in ipairs({'undead','daedra','construct'})do
    actor.category=category;assert(not heal(ashamanu.spellId,source) and spent==before)
end
actor.category='living';actor.dead=true;assert(not heal(ashamanu.spellId,source));actor.dead=false
local common=core.magic.spells.records[balance.restorationDiseaseCure.common.selfId]
common.effects[1].id='curecorprusdisease'
assert(not heal(ashamanu.spellId,source) and spent==before)
common.effects[1].id='curecommondisease'
local sourceApi=I.RequiemChannelScrolls
for _,method in ipairs({'isActiveSource','consumeRelease'})do
    local original=sourceApi[method];sourceApi[method]=function()error('authority unavailable')end
    assert(not heal(ashamanu.spellId,source) and spent==before);sourceApi[method]=original
end
actor.health.current=100;actor.fatigue.current=20
actor.common=true;actor.blight=true;actor.corprus=true;actor.poison=true
local noiseBefore,xpBefore=noise,xp
assert(heal(ashamanu.spellId,source))
near(actor.health.current,150);near(actor.fatigue.current,20)
assert(not actor.common and not actor.blight and actor.corprus and actor.poison)
assert(spent==before+1 and noise==noiseBefore+1 and xp==xpBefore and #curePackets==2)
assert(not heal(ashamanu.spellId,source));near(actor.health.current,150)
-- Full health is a valid cure cast; fixed healing still obeys current maximum.
actor.health.current=190;assert(heal(ashamanu.spellId,sourceFor(ashamanu)));near(actor.health.current,200)
actor.common=true;assert(heal(ashamanu.spellId,sourceFor(ashamanu)));near(actor.health.current,200);assert(not actor.common)
-- Once dispatch begins, even a native Cure failure is paid and cannot retry.
actor.health.current=100;failNative=true;source=sourceFor(ashamanu);before=spent
assert(heal(ashamanu.spellId,source));near(actor.health.current,150)
assert(spent==before+1 and not heal(ashamanu.spellId,source));failNative=false
local state=restoration.engineHandlers.onSave()
local health,oldNoise=actor.health.current,noise
restoration.engineHandlers.onLoad(state);restoration.engineHandlers.onUpdate(1)
near(actor.health.current,health);assert(noise==oldNoise and xp==xpBefore)
report('PASS: actual Ashamanu Self fixed50 Health/cap plus exact native Common/Blight cure provenance; living/identity/payload/authority preflight remains refundable, dispatch once/spent on failure, no Corprus/Poison purge, Restoration skill/perks/Respite/Magicka/XP or save/load replay')
-- Created healing and the two disease cures share the same authenticated
-- release owner, but each form applies only its own ordinary effect.
local crafted={}
I.RequiemEnchanting={getCraftedItemProfile=function(id)return crafted[id]end}
local activeItems=require('scripts.Requiem.active_item_enchanting')
for _,key in ipairs({'item_restore_health','item_cure_common','item_cure_blight'})do
    local entry={kind='active-item',recordId='Generated:'..key,enchantmentId='Generated:'..key..'-en',
        baseId='plain amulet',sourceKind='clothing',sourceType=9,effectKey=key,charge=600}
    local profile=assert(activeItems.profile(entry));crafted[entry.recordId]=profile
    actor.health.current=100;actor.fatigue.current=20;actor.common=true;actor.blight=true
    actor.corprus=true;actor.poison=true
    local count=#curePackets
    local source=sourceFor(profile);local before=spent
    assert(heal(profile.spellId,source) and spent==before+1)
    assert(not heal(profile.spellId,source),'generated restoration release replayed')
    near(actor.health.current,key=='item_restore_health'and 150 or 100)
    near(actor.fatigue.current,20)
    assert(actor.common==(key~='item_cure_common')and actor.blight==(key~='item_cure_blight'))
    assert(actor.corprus and actor.poison and xp==xpBefore)
    assert(#curePackets==count+(key=='item_restore_health'and 0 or 1))
end
report('PASS: generated Restore Health/Common Cure/Blight Cure profiles reuse paid Restoration release exactly once, isolate their own effect, preserve Corprus/Poison and suppress skill/perk/Magicka/XP')
