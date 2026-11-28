-- Execute the actual preflight, observer reply, owned pickup and receipt owners.
-- Native Crimes is a poison pill, including when its hypothetical result differs.
local mt={}
local function point(x)return setmetatable({x=x},mt)end
mt.__sub=function(a,b)return {length=function()return math.abs(a.x-b.x)end}end
local cell={isInSameSpace=function(c,o)return o.cell==c end}
local queue,actors,counts,stock,handlers={},{},{},{},{}
local synchronized
local readUses={}
local bookPermissions={}
local useHandlers={}
local now,bounty,notices,sounds,transfers,profileReady,paused=1,0,0,0,0,true,true
local types={Actor={},Player={},NPC={},Creature={},Container={},Item={}}
for _,name in ipairs({'Weapon','Armor','Clothing','Potion','Ingredient','Miscellaneous','Book',
    'Apparatus','Lockpick','Probe','Repair','Light'})do types[name]={}end
local function object(id,kind)
    return {id=id,recordId=id,type=kind,owner={},position=point(0),cell=cell,enabled=true,count=1,
        isValid=function(o)return not o.invalid end}
end
local p=object('player',types.Player)
local owner=object('owner',types.NPC)
owner.alarm,owner.class=100,'merchant'
actors={p,owner}
local I={Activation={addHandlerForType=function(t,h)handlers[t]=h end},
    ItemUsage={addHandlerForType=function(t,h)useHandlers[t]=h end},
    Crimes={commitCrime=function()error('native crime detection must not run')end}}
types.Player.objectIsInstance=function(o)return o and o.type==types.Player end
types.Player.getCrimeLevel=function()return bounty end
types.Player.setCrimeLevel=function(_,v)bounty=v end
types.NPC.objectIsInstance=function(o)return o and (o.type==types.NPC or o==p)end
types.NPC.isWerewolf=function(o)return o.wolf end
types.NPC.record=function(o)return {class=o.class}end
types.NPC.getFactionRank=function(_,f)return f=='guild' and 1 or 0 end
local expelled=0
types.NPC.expel=function(_,f)assert(f=='guild');expelled=expelled+1 end
types.Actor.isDead=function(o)return o.dead end
types.Container.objectIsInstance=function(o)return o.type==types.Container end
types.Container.isLocked=function(o)return o.locked end
types.Container.getTrapSpell=function(o)return o.trap end
types.Actor.objectIsInstance=function(o)return o.type==types.Player or o.type==types.NPC or o.type==types.Creature end
types.Actor.canMove=function(o)return not o.immobile end
types.Actor.isInActorsProcessingRange=function(o)return not o.inactive end
types.Actor.activeEffects=function()return {remove=function(_,e)assert(e=='invisibility')end}end
types.Actor.stats={ai={alarm=function(o)return {base=o.alarm}end,
    fight=function(o)return {base=o.fight or 0}end}}
types.Actor.inventory=function()return {countOf=function(_,id)return counts[id] or 0 end}end
types.Container.inventory=function()return {countOf=function(_,id)return stock[id] or 0 end}end
types.Item.isCarriable=function()return true end
types.Item.itemData=function(item)item.data=item.data or{};return item.data end
for _,kind in ipairs({types.Weapon,types.Armor,types.Clothing,types.Miscellaneous,types.Book})do
    kind.record=function(o)return {value=o.value or 10,mwscript=o.script,isScroll=o.isScroll,enchant=o.enchant}end
end
types.Book.objectIsInstance=function(o)return o.type==types.Book end
local gmst={fAlarmRadius=2000,iMaxActivateDist=192,fCrimeStealing=1,fFightStealing=1}
local core={getGMST=function(id)local v=assert(gmst[id],id);return v end,getSimulationTime=function()return now end,
    isWorldPaused=function()return paused end,
    sendGlobalEvent=function(name,data)queue[#queue+1]={name=name,data=data}end}
core.mwscripts={records={}}
for id,source in pairs(dofile('tools/fixtures/passive_pickup_scripts.lua'))do core.mwscripts.records[id]={text=source}end
local world={players={p},activeActors=actors,mwscript={getGlobalVariables=function()return {released=1}end}}
world.createObject=function(id,n)
    assert(id=='gold_001')
    return {moveInto=function(_,to)assert(to==p);counts.gold_001=(counts.gold_001 or 0)+n end}
end
package.loaded['openmw.core']=core
package.loaded['openmw.types']=types
package.loaded['openmw.world']=world
package.loaded['openmw.interfaces']=I
package.loaded['openmw.self']={object=p}
package.loaded['scripts.Requiem.inventory_sounds']={play=function()sounds=sounds+1 end}
package.loaded['openmw.ui']={showMessage=function()notices=notices+1 end}
core.l10n=function()return function(key)return key end end
package.loaded['scripts.Requiem.theft_confiscation']={new=function()return {
    response=function()end,begin=function()end,update=function()end,save=function()end,load=function()end}end}
local playerHost=dofile('scripts/Requiem/theft_player.lua')
I.RequiemStealth={getProfile=function()return profileReady and {version=1} or nil end}
function p:sendEvent(name,data)queue[#queue+1]={player=true,name=name,data=data}end
local global=dofile('scripts/Requiem/theft_global.lua')
local crime=require('scripts.Requiem.theft_crime')
local visual={distance=100,lineOfSight=true,inFront=true,visualRate=100,openActionVisualRate=100,
    awarenessVisualContact=true,awarenessScore=100,awarenessSampleAgeSeconds=0,
    cachedAwarenessVisualContact=true,sampleAgeSeconds=0,fresh=true,playerProfileReady=true,sneaking=true}
local replies,starts={},{}
local function host(a)
    local localI={AI={getTargets=function(kind)return kind=='Follow' and (a.follow or {}) or {}end,
        isFleeing=function()return false end,startPackage=function(d)starts[#starts+1]={a=a,data=d}end},
        RequiemStealthObserver={getAwarenessSnapshot=function()return {controlled=a.controlled,calmed=a.calmed}end,
            getWitnessVisualEvidence=function()if a.noSight then return nil,true end;return visual end}}
    package.loaded['openmw.self']=setmetatable({object=a},{__index=a})
    package.loaded['openmw.interfaces']=localI
    local script=dofile('scripts/Requiem/theft_crime_actor.lua')
    a.crimeScript=script
    a.localI=localI
    function a:sendEvent(name,data)queue[#queue+1]={actor=a,name=name,data=data,script=script}end
end
host(owner)
package.loaded['openmw.interfaces']=I
local authorized
local function dispatch(e)
    if e.player then
        if e.name=='RequiemBookPermission'then bookPermissions[#bookPermissions+1]=e.data end
        local fn=playerHost.eventHandlers[e.name]
        if fn then fn(e.data)end
    elseif e.actor then
        package.loaded['openmw.interfaces']=e.actor.localI
        if e.name=='RequiemTheftWitnessCheck' then e.script.witness(e.data)
        elseif e.name=='RequiemTheftReact' then e.script.react(e.data)end
        package.loaded['openmw.interfaces']=I
    elseif e.name=='RequiemTheftChestReady' then authorized=e.data
    elseif e.name=='UseItem' then readUses[#readUses+1]=e.data
    else
        if e.name=='RequiemTheftWitness' then replies[#replies+1]=e.data end
        local fn=global.eventHandlers[e.name]
        assert(fn,e.name);fn(e.data)
    end
end
local function drain()
    local loops=0
    if synchronized then synchronized()end
    while #queue>0 do
        loops=loops+1;assert(loops<100)
        local events=queue;queue={}
        for _,e in ipairs(events)do dispatch(e)end
        if synchronized then synchronized()end
    end
end
local function loose(id,kind)
    local it=object(id,kind or types.Weapon);it.owner.recordId='owner'
    function it:moveInto(to)
        assert(to==p)
        transfers=transfers+1
        local n=self.count;self.count=0
        -- The destination insertion is synchronized before the queued receipt.
        local id=self.recordId:find('gold_',1,true)==1 and 'gold_001' or self.recordId
        counts[id]=(counts[id] or 0)+n
    end
    function it:remove()transfers=transfers+1;self.count=0 end
    return it
end
local function pickup(it)
    local n=transfers
    assert(handlers[it.type](it,p)==false)
    assert(transfers==n,'must wait for fresh evidence before moving')
    drain()
end
-- First interaction has no profile: neither a transfer nor an unseen verdict.
profileReady=false
local sword=loose('sword')
pickup(sword);assert(transfers==0 and bounty==0 and sword.count==1)
profileReady=true
visual.lineOfSight=false
pickup(sword);assert(transfers==1 and bounty==0 and sounds==1)
assert(global.interface.getStolenItems(p).sword.owner==1)
-- Seen world pickup, whole stack, one action / one fine; duplicate activation.
visual.lineOfSight=true
sword=loose('arrows');sword.count=3
assert(handlers[types.Weapon](sword,p)==false)
assert(handlers[types.Weapon](sword,p)==false)
drain();assert(transfers==2 and bounty==30 and counts.arrows==3,
    ('transfer=%s bounty=%s arrows=%s candidate=%s ready=%s'):format(transfers,bounty,tostring(counts.arrows),
        tostring(replies[#replies].candidate),tostring(replies[#replies].ready)))
assert(global.interface.getStolenItems(p).arrows.owner==3)
-- Hearing/partial eye/Blindness do not identify a sneaking thief.
for _,change in ipairs({{awarenessScore=74},{cachedAwarenessVisualContact=false},{visualRate=0},
    {inFront=false},{invisibilityActive=true},{sampleAgeSeconds=2},{fresh=false}})do
    local old={};for k,v in pairs(change)do old[k]=visual[k];visual[k]=v end
    local before=bounty;pickup(loose('unseen'..transfers));assert(bounty==before)
    for k in pairs(change)do visual[k]=old[k]end
end
-- Unlike conspicuous Illusion casts, theft uses ordinary recognition even
-- while standing: an exposed action cannot manufacture a rear/partial eye.
visual.sneaking=false
visual.inFront=false
local exposedBefore=bounty;pickup(loose('exposed-rear'));assert(bounty==exposedBefore)
visual.inFront=true;visual.awarenessScore=20
pickup(loose('exposed-partial'));assert(bounty==exposedBefore)
visual.sneaking=true;visual.awarenessScore=100
-- Owner may witness; followers (including a companion chain) may not report.
owner.follow={p}
local before=bounty;pickup(loose('ally'));assert(bounty==before)
local leader=object('leader',types.Creature);host(leader)
leader.follow={p};actors[#actors+1]=leader;owner.follow={leader}
pickup(loose('chain'));assert(bounty==before)
owner.follow={};table.remove(actors)
-- Sleeping, dead, controlled and incapacitated actors cannot witness.
for _,key in ipairs({'dead','immobile','controlled','calmed','noSight'})do
    owner[key]=true;pickup(loose(key));assert(bounty==before);owner[key]=nil
end
-- No exact actor reply => deny, without silently falling back to native RNG.
local send=owner.sendEvent
owner.sendEvent=function()end
local unavailable=loose('missing-observer');pickup(unavailable)
assert(unavailable.count==1 and bounty==before)
owner.sendEvent=send
-- Special activations remain native and keep the old observational ledger.
local book=loose('book',types.Book)
book.script='quest-state'
assert(handlers[types.Book](book,p)==nil and book.count==1)
local quest=loose('quest');quest.script='questscript'
assert(handlers[types.Weapon](quest,p)==nil and quest.count==1)
local legal=loose('legal');legal.owner={}
assert(handlers[types.Weapon](legal,p)==nil)
-- Paused chest Take All: one frozen authorization, two verified receipts,
-- aggregate fine, duplicate receipt cannot replay, current save before settle.
local chest=object('chest',types.Container);chest.owner={recordId='owner',factionId='guild'}
local api=global.interface
local id=api.requestChestAction{player=p,chest=chest,request=1}
drain();assert(authorized.ready and authorized.id==id and paused)
assert(api.armChestAction(id,p,chest))
local a,b=loose('bolt'),loose('axe');a.count=2;stock.bolt=2;stock.axe=1
local ra=api.prepareChestWithdrawal(p,chest,a,2,id)
local rb=api.prepareChestWithdrawal(p,chest,b,1,id)
stock.bolt,stock.axe=0,0;counts.bolt,counts.axe=2,1
api.trackChestWithdrawal(ra);api.trackChestWithdrawal(rb);api.trackChestWithdrawal(ra)
api.cancelAction(id) -- a later partial Take All error cannot erase moved goods
local save=global.engineHandlers.onSave()
global.engineHandlers.onLoad(save)
drain();assert(bounty==before+30 and expelled==1)
assert(api.getStolenItems(p).bolt.owner==2 and api.getStolenItems(p).axe.owner==1)
local paid=bounty
crime.commit(id,30,owner,'guild');drain();assert(bounty==paid and expelled==1)
-- A failed transfer leaves no claim, fine or later replay after a bag increase.
id=api.requestChestAction{player=p,chest=chest,request=2};drain()
assert(api.armChestAction(id,p,chest))
local bad=loose('failed');stock.failed=1
local receipt=api.prepareChestWithdrawal(p,chest,bad,1,id)
api.trackChestWithdrawal(receipt);drain()
counts.failed=1;stock.failed=0;drain()
assert(bounty==paid and not api.getStolenItems(p).failed)
-- Changed space / movement during the preflight cannot authorize a stale action.
local drifting=loose('drifting')
assert(handlers[types.Weapon](drifting,p)==false)
p.position=point(1000);drain();assert(drifting.count==1 and bounty==paid)
p.position=point(0)
-- Shared public guard response, with no native detection call.
local guard=object('guard',types.NPC);guard.class='guard';guard.alarm=100
host(guard);actors[#actors+1]=guard
pickup(loose('guarded'));assert(bounty==paid+10 and starts[#starts].data.type=='Pursue')
-- Native singleton pile denomination versus an already-counted coin stack.
local gold=loose('gold_025',types.Miscellaneous);gold.value=25
pickup(gold);assert(counts.gold_001==25 and bounty==paid+35)
gold=loose('gold_025',types.Miscellaneous);gold.value=25;gold.count=40
pickup(gold);assert(counts.gold_001==65 and bounty==paid+75)
assert(not global.interface.getStolenItems(p).gold_025)
-- A confrontation started by this owner survives the current save and ends
-- after payment; unrelated targets/packages remain in place.
owner.fight=95
pickup(loose('owner-confrontation'))
local confrontation=owner.crimeScript.save();assert(confrontation and confrontation.player==p)
owner.crimeScript.load(nil);owner.crimeScript.load(confrontation)
local cleared=false
owner.localI.AI.filterPackages=function(fn)
    assert(fn{type='Wander'} and fn{type='Combat',target=guard})
    cleared=not fn{type='Combat',target=p}
end
bounty=0;owner.crimeScript.update()
assert(cleared and not owner.crimeScript.save())
-- Book activation still reaches native ActionRead, but the reader's actual
-- Take is authorized separately, including scripted books admitted for reading.
owner.fight=0
global.eventHandlers.RequiemBookReaderReady{player=p,ready=true}
local book=loose('owned-book',types.Book);book.script='quest-state'
assert(handlers[types.Book](book,p)==nil and book.count==1)
local function read(item,mode)
    global.eventHandlers.RequiemTheftContainerMode{player=p,newMode=mode or 'Book',target=item,readingStillOpen=true}
end
local function takeBook(item,session)
    global.eventHandlers.RequiemBookTake{player=p,item=item,session=session,count=item.count,expected=item.count}
end
read(book)
drain();assert(book.count==1 and not api.getStolenItems(p)['owned-book'] and bounty==0)
takeBook(book,101);assert(book.count==1);drain()
assert(counts['owned-book']==1 and api.getStolenItems(p)['owned-book'].owner==1 and bounty==10)
takeBook(book,101);drain();assert(bounty==10,'duplicate book click cannot repeat theft')
book=loose('unseen-book',types.Book)
visual.lineOfSight=false;read(book);takeBook(book,102);drain();visual.lineOfSight=true
assert(counts['unseen-book']==1 and bounty==10)
book=loose('legal-book',types.Book);book.owner={}
read(book);local replied=#replies;takeBook(book,103);drain()
assert(counts['legal-book']==1 and bounty==10 and #replies==replied)
book=loose('left-book',types.Book);read(book)
global.eventHandlers.RequiemTheftContainerMode{player=p,oldMode='Book',newMode='Interface'}
takeBook(book,104);drain();assert(book.count==1 and bounty==10)
-- Closing/reopening the same book cancels the old Take authorization.
book=loose('reopened-book',types.Book);read(book);takeBook(book,105)
global.eventHandlers.RequiemTheftContainerMode{player=p,oldMode='Book',newMode='Interface'}
read(book);drain();assert(book.count==1 and bounty==10)
-- A book opened from a chest inherits the chest's ownership, not the book's.
book=loose('stored-book',types.Book);book.owner={};book.parentContainer=chest;stock['stored-book']=1
local move=book.moveInto
function book:moveInto(to)stock['stored-book']=0;move(self,to)end
read(book,'Scroll');takeBook(book,106);drain()
assert(counts['stored-book']==1 and api.getStolenItems(p)['stored-book'].owner==1 and bounty==20)
-- Reading a book is not an authorization to take it from living pockets.
book=loose('pocket-book',types.Book);book.parentContainer=owner
read(book);takeBook(book,107);drain();assert(book.count==1 and bounty==20)
-- Partial world book stacks confirm the original remainder plus bag delta.
book=loose('book-pile',types.Book);book.count=3
function book:split(n)
    self.count=self.count-n
    local portion=loose(self.recordId,types.Book);portion.id=self.id..':part';portion.count=n
    return portion
end
read(book)
global.eventHandlers.RequiemBookTake{player=p,item=book,session=108,count=1,expected=3};drain()
assert(book.count==2 and counts['book-pile']==1 and api.getStolenItems(p)['book-pile'].owner==1 and bounty==30)
-- A failed split pickup restores the outgoing copies to the world, with no fine.
book=loose('failed-pile',types.Book);book.count=3
local restored=0
function book:split(n)
    self.count=self.count-n
    return {count=n,isValid=function()return true end,
        moveInto=function()error('destination unavailable')end,
        teleport=function(part,c,pos)assert(c==cell and pos==book.position);restored=restored+part.count end}
end
read(book)
global.eventHandlers.RequiemBookTake{player=p,item=book,session=109,count=1,expected=3};drain()
assert(book.count+restored==3 and bounty==30 and not api.getStolenItems(p)['failed-pile'])
-- Ordinary book activation now picks up, without a reader admission or native
-- ActionRead. It also works before the optional reader advertises readiness.
global.eventHandlers.RequiemBookReaderReady{player=p,ready=false}
local activationBook=loose('activated-book',types.Book)
local beforeFine=bounty
assert(handlers[types.Book](activationBook,p)==false)
assert(handlers[types.Book](activationBook,p)==false)
drain()
assert(counts['activated-book']==1 and bounty==beforeFine+10)
assert(api.getStolenItems(p)['activated-book'].owner==1)
activationBook=loose('activated-hidden-book',types.Book);visual.lineOfSight=false
beforeFine=bounty;pickup(activationBook);visual.lineOfSight=true
assert(counts['activated-hidden-book']==1 and bounty==beforeFine)
local repliesBefore=#replies
activationBook=loose('activated-legal-book',types.Book);activationBook.owner={}
assert(handlers[types.Book](activationBook,p)==false)
assert(handlers[types.Book](activationBook,p)==false,'queued duplicate must not fall through to native reading')
drain()
assert(counts['activated-legal-book']==1 and bounty==beforeFine and #replies==repliesBefore)
-- A temporary unavailable instance still follows pickup, never native Read.
-- Once settled, the same reference can be picked up normally.
activationBook=loose('moving-legal-book',types.Book);activationBook.owner={};activationBook.enabled=nil
assert(handlers[types.Book](activationBook,p)==false);drain()
assert(not counts['moving-legal-book'] and activationBook.count==1)
activationBook.enabled=true
assert(handlers[types.Book](activationBook,p)==false);drain()
assert(counts['moving-legal-book']==1)
activationBook=loose('activated-book-stack',types.Book);activationBook.count=3;activationBook.owner={}
assert(handlers[types.Book](activationBook,p)==false);drain()
assert(counts['activated-book-stack']==3)
activationBook=loose('failed-activation-book',types.Book);activationBook.owner={}
function activationBook:moveInto()error('book destination unavailable')end
assert(handlers[types.Book](activationBook,p)==false);drain()
assert(activationBook.count==1 and bounty==beforeFine and not counts['failed-activation-book'])
-- No reader was opened by any activation: inventory/skill read consumers have
-- received no read admission, and no BookTake request is needed for this path.
assert(notices>0)
-- Alternate F reading uses the public UseItem request, never activation,
-- transfer, a theft receipt or the native Crimes API. Native ActionRead itself
-- is outside this model; actual reading admission is tested by the consumers.
global.eventHandlers.RequiemBookReaderReady{player=p,ready=true}
global.eventHandlers.RequiemTheftContainerMode{player=p,newMode=nil}
book=loose('read-in-place',types.Book)
local fineBefore,movesBefore,repliesBefore=bounty,transfers,#replies
global.eventHandlers.RequiemBookRead{player=p,item=book};drain()
assert(#readUses==1 and readUses[1].object==book and readUses[1].actor==p and not readUses[1].force)
assert(book.count==1 and not book.parentContainer and not counts[book.recordId])
assert(bounty==fineBefore and transfers==movesBefore and #replies==repliesBefore
    and not api.getStolenItems(p)[book.recordId])
-- Authority rechecks state after the input ray, including reach, world source,
-- quest activation, werewolf restrictions and the installed reader handshake.
local function deny(set,reset)
    set();global.eventHandlers.RequiemBookRead{player=p,item=book};drain()
    assert(#readUses==1);reset()
end
deny(function()book.position=point(193)end,function()book.position=point(0)end)
deny(function()book.cell={}end,function()book.cell=cell end)
deny(function()book.parentContainer=owner end,function()book.parentContainer=nil end)
deny(function()book.count=0 end,function()book.count=1 end)
deny(function()book.invalid=true end,function()book.invalid=nil end)
deny(function()book.enabled=false end,function()book.enabled=true end)
deny(function()book.script='quest' end,function()book.script=nil end)
deny(function()book.globalVariable='quest' end,function()book.globalVariable=nil end)
deny(function()p.wolf=true end,function()p.wolf=nil end)
deny(function()p.dead=true end,function()p.dead=nil end)
deny(function()global.eventHandlers.RequiemBookReaderReady{player=p,ready=false}end,
    function()global.eventHandlers.RequiemBookReaderReady{player=p,ready=true}end)
read(book)
deny(function()end,function()end) -- an already open reader cannot be reopened
global.eventHandlers.RequiemTheftContainerMode{player=p,newMode=nil}
-- A camera/surface-admitted table book may have a farther reference origin.
-- Keep that input reach, but reject a book which moves farther before delivery.
book.position=point(205)
global.eventHandlers.RequiemBookRead{player=p,item=book,reach=204};drain();assert(#readUses==1)
global.eventHandlers.RequiemBookRead{player=p,item=book,reach=205};drain();assert(#readUses==2)
book.position=point(0)
-- Taking this same in-place book still goes through the ordinary owned reader
-- admission and crime/receipt owner, rather than authorizing a free pickup.
read(book);takeBook(book,110);drain()
assert(book.count==0 and bounty==fineBefore+10 and api.getStolenItems(p)[book.recordId].owner==1)
-- The reader's label receives the same GLOBAL-only quest permission used by
-- actual ownership checks. No response is admitted for an unrelated book.
book=loose('permission-caption-book',types.Book);book.globalVariable='released';read(book)
local beforeMoves,beforeFine=transfers,bounty
global.eventHandlers.RequiemBookPermission{player=p,item=book,session=111};drain()
assert(#bookPermissions==1 and bookPermissions[1].released==true and bookPermissions[1].item==book
    and bookPermissions[1].source==book and bookPermissions[1].session==111)
global.eventHandlers.RequiemBookPermission{player=p,item=loose('unread-permission-book',types.Book),session=111};drain()
assert(#bookPermissions==1)
book.parentContainer=chest;chest.globalVariable='released'
global.eventHandlers.RequiemBookPermission{player=p,item=book,session=111};drain()
assert(#bookPermissions==2 and bookPermissions[2].source==chest and bookPermissions[2].released==true)
assert(transfers==beforeMoves and bounty==beforeFine and not api.getStolenItems(p)[book.recordId])
local magicScroll=loose('magic-scroll',types.Book);magicScroll.isScroll=true;magicScroll.enchant='spell'
assert(useHandlers[types.Book](magicScroll,p)==false,'public Book use must not open magical-scroll reading')
assert(handlers[types.Book](magicScroll,p)==false,'magical scrolls must remain collectible')
drain();assert(counts['magic-scroll']==1)
magicScroll.enchant=''
assert(useHandlers[types.Book](magicScroll,p)==nil,'ordinary paper scrolls/notes retain native reading')
-- Exactly the six reviewed passive items reuse the actual crime/receipt owner.
-- The inserted reference keeps its attached script and existing local state;
-- native equip/add script dispatch itself still requires OpenMW acceptance.
local passiveRows={
    {'imperial cuirass_armor',types.Armor,'legionuniform'},
    {'imperial_chain_cuirass',types.Armor,'legionuniform'},
    {'silver_dukesguard_cuirass',types.Armor,'legionuniform'},
    {'indoril helmet',types.Armor,'ordinatoruniform'},
    {'bk_nerevarinenotice',types.Book,'enablenotice'},
    {'common_ring_01_mge',types.Clothing,'expelledmg'},
}
local function passive(row)
    local item=loose(row[1],row[2]);item.script=row[3]
    item.locals={onpcequip=0,onpc=1,myday=12,temp=3}
    return item
end
visual.lineOfSight=true
for _,row in ipairs(passiveRows)do
    local item=passive(row)
    local locals=item.locals
    local fine,moves,previous,soundBefore=bounty,transfers,counts[row[1]]or 0,sounds
    assert(handlers[item.type](item,p)==false)
    assert(handlers[item.type](item,p)==false,'duplicate activation fell through to native theft')
    assert(item.count==1 and transfers==moves,'passive pickup skipped witness preflight')
    drain()
    assert(bounty==fine+10 and transfers==moves+1 and sounds==soundBefore+1 and counts[row[1]]==previous+1,row[1])
    assert(item.script==row[3]and item.locals==locals and locals.onpc==1 and locals.myday==12,
        'moving a passive item rewrote its script/local state')
    assert(api.getStolenItems(p)[row[1]].owner==previous+1)
    visual.lineOfSight=false
    item=passive(row);pickup(item)
    assert(bounty==fine+10 and counts[row[1]]==previous+2 and api.getStolenItems(p)[row[1]].owner==previous+2,
        'unseen scripted theft used native detection or lost provenance')
    visual.lineOfSight=true
end
-- Legal armor keeps standard activation. A passive notice follows ordinary
-- book E pickup and F read, without introducing a read reward on E.
local item=passive(passiveRows[1]);item.owner={}
assert(handlers[item.type](item,p)==nil and item.count==1)
item=passive(passiveRows[5]);item.owner={}
local fine,moves,replied=bounty,transfers,#replies
assert(handlers[item.type](item,p)==false);drain()
assert(bounty==fine and transfers==moves+1 and #replies==replied)
global.eventHandlers.RequiemBookReaderReady{player=p,ready=true}
global.eventHandlers.RequiemTheftContainerMode{player=p,newMode=nil}
item=passive(passiveRows[5])
local readBefore=#readUses;moves=transfers
global.eventHandlers.RequiemBookRead{player=p,item=item};drain()
assert(#readUses==readBefore+1 and readUses[#readUses].object==item and item.count==1
    and bounty==fine and transfers==moves,'reading the passive notice became theft')
-- Exact IDs do not authorize a different or modified script, a different
-- record kind, or quest-permission activations.
for _,change in ipairs({function(o)o.script='questscript'end,function(o)o.globalVariable='quest'end,
    function(o)o.type=types.Weapon end,function(o)o.recordId='unreviewed_uniform'end})do
    item=passive(passiveRows[1]);change(item)
    assert(handlers[item.type](item,p)==nil and item.count==1)
end
local source=core.mwscripts.records.legionuniform.text
core.mwscripts.records.legionuniform.text=source..'\nActivate\n'
item=passive(passiveRows[1]);assert(handlers[item.type](item,p)==nil and item.count==1)
core.mwscripts.records.legionuniform.text=source
-- Revalidate after evidence: a changed source, unavailable profile or failed
-- move never causes a native retry, bounty or receipt.
item=passive(passiveRows[1]);assert(handlers[item.type](item,p)==false)
core.mwscripts.records.legionuniform.text=source..'\nActivate\n';drain()
assert(item.count==1 and bounty==fine)
core.mwscripts.records.legionuniform.text=source
item=passive(passiveRows[5]);assert(handlers[item.type](item,p)==false)
item.enabled=false;drain();assert(item.count==1 and bounty==fine,'notice visibility change was bypassed')
item=passive(passiveRows[1]);assert(handlers[item.type](item,p)==false)
item.globalVariable='quest';drain();assert(item.count==1 and bounty==fine,'quest gate changed during evidence')
profileReady=false;item=passive(passiveRows[6]);pickup(item)
assert(item.count==1 and bounty==fine);profileReady=true
item=passive(passiveRows[6]);function item:moveInto()error('passive destination unavailable')end
pickup(item);assert(item.count==1 and bounty==fine)
-- Current save/load cancels an uncommitted pickup; a new attempt succeeds
-- once and the confirmed claim survives another current-save roundtrip.
item=passive(passiveRows[1]);assert(handlers[item.type](item,p)==false)
local saved=global.engineHandlers.onSave();global.engineHandlers.onLoad(saved);drain()
assert(item.count==1 and bounty==fine)
pickup(item);assert(item.count==0 and bounty==fine+10)
saved=global.engineHandlers.onSave();global.engineHandlers.onLoad(saved);drain()
assert(bounty==fine+10 and api.getStolenItems(p)[item.recordId].owner==3)
print('PASS: owned theft preflight/recognition, six reviewed passive scripts with retained locals, seen/unseen/duplicate/failed/current-save transfers, changed-script/quest exclusions, ordinary book read and existing chest/guard consumers; no native crime roll')
if rawget(_G,'REQUIEM_TEST_MUSEUM')then
    REQUIEM_TEST_MUSEUM{types=types,world=world,core=core,global=global,player=p,handlers=handlers,
        counts=counts,loose=loose,drain=drain,api=api,object=object,
        counters=function()return {bounty=bounty,sounds=sounds,transfers=transfers}end,
        seen=function(value)visual.lineOfSight=value end,profile=function(value)profileReady=value end,
        synchronized=function(fn)synchronized=fn end}
end
