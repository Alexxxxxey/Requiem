-- Exercise the authoritative transfer against mutable, stack-aware inventories.
local types={Actor={},Container={},Item={},Weapon={},Armor={}}
local function point(n)
    return setmetatable({n=n},{__sub=function(a,b) return {length=function() return math.abs(a.n-b.n) end} end})
end
local cell={isInSameSpace=function(self,o) return o.cell==self end}
local function object(id,kind)
    return {id=id,recordId=id,type=kind,owner={},record={},bag={},position=point(0),cell=cell,enabled=true,
        isValid=function(self)return not self.gone end}
end
for _,kind in pairs(types) do
    kind.objectIsInstance=function(o) return o.type==kind end
    kind.record=function(o) return o.record end
end
local player=object('player',types.Actor)
local chest=object('chest',types.Container)
local handlers={}
local last,approved,activation,broken,permission,authorizationRequest
function player:sendEvent(name,d)
    if name=='RequiemChestActivate' then approved=d.chest; return end
    if name=='RequiemCompanionAccount' then self.account=d.profit;return end
    if name=='RequiemChestPermission' then permission=d; return end
    assert(name=='RequiemChestResult');last=d
end
types.NPC={isWerewolf=function(p)return p.wolf end}
types.Actor.activeEffects=function() return {remove=function(_,id)assert(id=='invisibility');broken=true end} end
types.Actor.isDead=function(p) return p.dead end
types.Actor.isDeathFinished=function(p)return p.finished end
types.Creature={}
types.Actor.hasEquipped=function(p,o) return o.worn end
types.Actor.getSelectedEnchantedItem=function(p) return p.readied end
types.Container.isLocked=function(c) return c.locked end
types.Container.getTrapSpell=function(c) return c.trap end
types.Item.isCarriable=function(o) return not o.hidden end
types.Item.isRestocking=function(o) return o.restock end
types.Container.getCapacity=function(c) return c.capacity or 100 end
types.Container.getEncumbrance=function(c)
    local n=0
    for _,it in ipairs(c.bag) do n=n+it.count*it.record.weight end
    return n
end
types.Container.inventory=function(c) return {getAll=function()
    local out={};for i,o in ipairs(c.bag) do out[i]=o end;return out
end} end
local function item(from,id,count,weight)
    local o=object(id,types.Weapon);o.count=count;o.record.weight=weight or 1
    function o:moveInto(to)
        if to.failMove then error('fixture: destination unavailable') end
        if self.parentContainer then
            for i,obj in ipairs(self.parentContainer.bag)do
                if obj==self then table.remove(self.parentContainer.bag,i);break end
            end
        end
        if self.parentContainer==player then
            self.worn=false
            if player.readied==self then player.readied=nil end
        end
        self.parentContainer=to;to.bag[#to.bag+1]=self
    end
    function o:split(n)
        assert(n>0 and n<self.count)
        self.count=self.count-n
        local part=item(nil,self.recordId,n,self.record.weight)
        part.record.mwscript=self.record.mwscript
        if self.script then part.script={variables={onpcequip=self.script.variables.onpcequip}} end
        return part
    end
    if from then o:moveInto(from) end
    return o
end
local prepared,tracked=0,{}
package.loaded['openmw.core']={mwscripts={records={quest={text='if ( OnActivate )'},state={text='short localState'}}},getGMST=function()return 192 end}
local variables={permit=0}
package.loaded['openmw.world']={players={player},mwscript={getLocalScript=function(item)return item.script end,
    getGlobalVariables=function()return variables end}}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']={
    Activation={addHandlerForType=function(t,fn)handlers[t]=fn;if t==types.Container then activation=fn end end},
    RequiemPotionNormalization={isPending=function(it) return it.pending end},
    RequiemTheft={
        requestChestAction=function(data)authorizationRequest=data end,
        armChestAction=function(id,p,c)return id=='witness' and p==player and c==chest end,
        cancelAction=function()end,
        prepareChestWithdrawal=function(p,c,it,n)
            assert(p==player and c==chest and it.parentContainer==chest and n<=it.count)
            prepared=prepared+1
            if c.owner.recordId or c.owner.factionId then return {id=it.recordId,n=n} end
        end,
        trackChestWithdrawal=function(receipt)
            tracked[#tracked+1]=receipt
        end,
    },
}
package.loaded['scripts.Requiem.bound_weapon_records']={get=function()return false end}
package.loaded['scripts.Requiem.bound_equipment']={armorState=function()return false end}
package.loaded['scripts.Requiem.trade_rules']={
    valid=function(o)return o and o:isValid() end,
    quantity=function(n)return type(n)=='number' and n%1==0 and n>=1 and n<2^31 end,
    boundRecord=function(id)return id=='bound' end}
local controller=require('scripts.Requiem.chest_global')
local h=controller.eventHandlers
assert(activation(chest,player)==nil and not broken,'unknown objects retain ordinary activation')
h.RequiemChestCandidates{player=player,chests={chest}}
chest.locked=true;assert(activation(chest,player)==nil);chest.locked=nil
chest.trap='trap';assert(activation(chest,player)==nil);chest.trap=nil
chest.record.isOrganic=true;assert(activation(chest,player)==nil);chest.record.isOrganic=false
chest.record.mwscript='custom';assert(activation(chest,player)==nil);chest.record.mwscript=nil
player.wolf=true;assert(activation(chest,player)==nil);player.wolf=nil
assert(not broken and not approved and activation(chest,player)==false and approved==chest and broken)
local body=object('fallen',types.Actor)
body.dead,body.finished=true,true
assert(handlers[types.Creature](body,player)==nil)
h.RequiemChestCandidates{player=player,chests={},directAllowed=true}
for _,kind in ipairs({types.Creature,types.NPC}) do
    assert(handlers[kind](body,player)==false and approved==body)
    body.record.mwscript='state';assert(handlers[kind](body,player)==false)
    body.record.mwscript='quest';assert(handlers[kind](body,player)==nil);body.record.mwscript=nil
    body.finished=false;assert(handlers[kind](body,player)==nil);body.finished=true
    body.dead=false;assert(handlers[kind](body,player)==nil);body.dead=true
end
local session,request=1,0
local function open(c,direct)
    session=session+1
    h.RequiemTheftContainerMode{player=player,newMode='Container',target=c}
    h.RequiemChestOpened{player=player,chest=c,session=session,directHost=direct}
    if direct then
        h.RequiemTheftContainerMode{player=player,oldMode='Container',newMode='Container',target=c,containerStillOpen=true}
        h.RequiemTheftContainerMode{player=player,oldMode='Journal',newMode='Container',containerStillOpen=true}
    else
        h.RequiemTheftContainerMode{player=player,oldMode='Container',newMode='Interface'}
    end
end
local function act(action,it,count,extra)
    request=request+1
    local d={player=player,chest=chest,session=session,request=request,
        action=action,item=it,count=count,expected=it and it.count,
        theftRisk=chest.recordId=='stolen_goods' or (chest.owner.recordId~=nil or chest.owner.factionId~=nil)
            and (not chest.globalVariable or variables[chest.globalVariable]==0)}
    for k,v in pairs(extra or {})do d[k]=v end
    last=nil;authorizationRequest=nil;h.RequiemChestTransfer(d)
    if authorizationRequest then
        assert(not last,'restricted withdrawal must wait for perception')
        h.RequiemTheftChestReady{context=authorizationRequest,id='witness',ready=true}
    end
    return assert(last).reason
end
local arrows=item(chest,'arrow',11)
h.RequiemChestOpened{player=player,chest=chest,session=session}
assert(act('take',arrows,1)=='Changed','activation must have opened the target first')
open(chest,true)
assert(act('take',arrows,1)=='Done' and arrows.count==10 and last.soundItem=='arrow')
h.RequiemChestOpened{player=player,chest=chest,session=session}
assert(act('take',arrows,2,{request=request})=='Changed' and arrows.count==10)
assert(act('take',arrows,2,{expected=11})=='Changed' and #player.bag==1)
assert(act('take',arrows,10)=='Done' and #chest.bag==0)
local sword=item(player,'sword',1,4)
chest.capacity=3
assert(act('put',sword,1)=='Full' and sword.parentContainer==player and last.soundItem==nil)
chest.capacity=4-2^-21
assert(act('put',sword,1)=='Full' and #chest.bag==0)
chest.capacity=4;chest.record.isOrganic=true
assert(act('put',sword,1)=='Organic' and #chest.bag==0)
chest.record.isOrganic=false
sword.worn,player.readied=true,sword
sword.record.mwscript='enchanted_sword'
sword.script={variables={onpcequip=1}}
chest.capacity=4-2^-22 -- Native allows the next representable float.
assert(act('put',sword,1)=='Done' and sword.parentContainer==chest and not sword.worn and not player.readied)
assert(sword.script.variables.onpcequip==0)
local gem=item(chest,'gem',3)
gem.recordId='bound'
assert(act('take',gem,1)=='Bound' and gem.count==3)
assert(act('all')=='Bound' and sword.parentContainer==chest,'batch validation precedes any move')
gem.recordId='gem'
for _,variant in ipairs({{player,'position',point(4000)},{chest,'locked',true},{chest,'trap','fire'},
    {chest,'enabled',false},{chest,'cell',{}},{gem,'pending',true}}) do
    local obj,k=variant[1],variant[2];local before=obj[k];obj[k]=variant[3]
    assert(act('take',gem,1)=='Changed' and gem.count==3, k);obj[k]=before
end
local other=object('other',types.Container)
open(other)
assert(act('take',gem,1)=='Changed' and gem.count==3)
open(chest)
h.RequiemChestClosed{player=player,session=session}
assert(act('take',gem,1)=='Changed' and gem.count==3)
open(chest)
local firstLoot=chest.bag[1].recordId
assert(act('all')=='Done' and #chest.bag==0 and gem.parentContainer==player and sword.parentContainer==player)
assert(last.soundItem==firstLoot)
assert(act('all')=='Done' and last.soundItem==nil)
-- Deposits never record a crime, including equipped, scripted or owned items.
-- The theft owner receives one receipt only after each successful withdrawal.
local bolts=item(player,'bolt',4)
bolts.worn,player.readied=true,bolts
bolts.script={variables={onpcequip=1}}
bolts.record.mwscript='equip_ammo'
local before=prepared
for _,key in ipairs({'recordId','factionId'}) do
    chest.owner[key]='owner'
    assert(act('put',bolts,1)=='Done')
    local deposited=chest.bag[1]
    assert(deposited.script.variables.onpcequip==0 and bolts.script.variables.onpcequip==1)
    assert(bolts.worn and player.readied==bolts and not deposited.worn)
    assert(prepared==before)
    assert(act('take',deposited,1)=='Done' and deposited.parentContainer==player)
    assert(tracked[#tracked].id=='bolt' and tracked[#tracked].n==1)
    before=before+1
    chest.owner[key]=nil
end
assert(bolts.count==2 and #tracked==2)
-- Same UI after admission by a scripted opening, including evidence/restock.
chest.record.mwscript='quest_chest';chest.globalVariable='permit';chest.owner.factionId='imperial legion'
open(chest)
assert(permission.session==session and permission.chest==chest and permission.released==false)
local authorizedLoot=item(chest,'loot',3)
assert(act('take',authorizedLoot,1,{theftRisk=false})=='Changed' and authorizedLoot.count==3)
assert(act('all',nil,nil,{theftRisk=false})=='Changed','changed authorization cannot silently turn Take All into theft')
assert(authorizedLoot.parentContainer==chest)
authorizedLoot:moveInto(player)
variables.permit=1;controller.engineHandlers.onUpdate()
assert(permission.released==true)
chest.recordId='stolen_goods';bolts.owner.recordId='owner'
chest.failMove=true
assert(act('put',bolts,2)=='Changed' and bolts.parentContainer==player and bolts.worn)
assert(bolts.script.variables.onpcequip==1 and player.readied==bolts,'failed deposit retains equip flag')
chest.failMove=nil
assert(act('put',bolts,2)=='Done' and bolts.parentContainer==chest and not player.readied)
local restock=item(chest,'restocking_stock',4)
restock.restock=true;restock.record.mwscript='on_take';restock.owner.recordId='owner'
local invisible=item(chest,'invisible_light',1);invisible.hidden=true
player.failMove=true
assert(act('take',restock,4)=='Changed' and restock.parentContainer==chest and #tracked==2)
player.failMove=nil
assert(act('all')=='Done' and bolts.parentContainer==player and restock.parentContainer==player)
assert(invisible.parentContainer==chest and #tracked==4)
assert(tracked[3].id=='bolt' and tracked[3].n==2 and tracked[4].id=='restocking_stock' and tracked[4].n==4)
controller.engineHandlers.onLoad()
assert(act('put',gem,1)=='Changed' and gem.parentContainer==player)
local corpse=object('dead NPC',types.Actor)
corpse.dead=true
types.Actor.inventory=types.Container.inventory
local loot=item(corpse,'corpse loot',3)
local before=prepared
open(corpse)
local function corpseAct(action,it,n)
    return act(action,it,n,{chest=corpse,theftRisk=false})
end
assert(corpseAct('take',loot,1)=='Done' and loot.count==2)
local deposit=item(player,'deposit',1)
assert(corpseAct('put',deposit,1)=='Done' and deposit.parentContainer==corpse)
corpse.dead=false
assert(corpseAct('all')=='Changed' and loot.count==2)
corpse.dead=true
assert(corpseAct('all')=='Done' and #corpse.bag==0 and loot.parentContainer==player and prepared==before)

print('PASS: chest admission, stack/nonce/session checks, one/stack/all, float capacity, equipped and scripted transfers, owned/evidence chests and per-withdrawal theft receipts')

-- A living actor needs their own genuine companion mode. Native contract
-- value changes only after a successful move and survives closing the table.
chest=object('hireling',types.Actor)
chest.script={variables={minimumprofit=12}}
local helmet=item(chest,'iron helm',1)
helmet.record.value=20
open(chest);assert(act('take',helmet,1)=='Changed')
local function share()
    session=session+1
    h.RequiemTheftContainerMode{player=player,newMode='Companion',target=chest,companionStillOpen=true}
    h.RequiemChestOpened{player=player,chest=chest,session=session}
    h.RequiemTheftContainerMode{player=player,newMode='Interface',companionStillOpen=true}
end
share();assert(player.account==12)
player.failMove=true;assert(act('take',helmet,1)=='Changed' and player.account==12);player.failMove=nil
assert(act('take',helmet,1)=='Done' and player.account==-8)
assert(act('put',helmet,1)=='Done' and player.account==12)
h.RequiemTheftContainerMode{player=player,newMode='Dialogue',companionStillOpen=false}
assert(act('take',helmet,1)=='Changed')
chest.script=nil
share();assert(player.account==false and act('take',helmet,1)=='Done')
chest.dead=true;assert(act('put',helmet,1)=='Changed')
print('PASS native Companion admission, ordinary sharing and hireling contract accounting')
