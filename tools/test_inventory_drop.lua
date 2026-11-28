-- Exercise the real GLOBAL commit with an inventory object and its split copy.
local vec = {}
vec.__index=vec
local function v(x,y,z) return setmetatable({x=x,y=y,z=z},vec) end
function vec.__sub(a,b) return v(a.x-b.x,a.y-b.y,a.z-b.z) end
function vec:length() return math.sqrt(self.x^2+self.y^2+self.z^2) end
local errors, dropped = {}, {}
local player={id='p',cell={id='cell'},position=v(0,0,0)}
function player:sendEvent(key,reason)
    assert(key=='RequiemInventoryDropFailed')
    errors[#errors+1]=reason
end
local types, regular={},{}
local weapon={objectIsInstance=function(item)return item.weapon end}
local armor={objectIsInstance=function(item)return item.armor end}
function regular.record(item) return {mwscript=item.scriptId} end
types.Weapon=weapon;types.Armor=armor
types.Actor={isDead=function(actor)return actor.dead end}
types.Player={CONTROL_SWITCH={Controls='controls'},getControlSwitch=function()return not player.frozen end}
types.NPC={isWerewolf=function()return false end}
types.Item={isCarriable=function(item)return not item.hidden end}
package.loaded['openmw.types']=types
package.loaded['openmw.util']={vector3=v}
package.loaded['openmw.world']={players={player},mwscript={getLocalScript=function(item)return item.script end}}
package.loaded['openmw.interfaces']={RequiemPotionNormalization={isPending=function(item)return item.pending end}}
package.loaded['scripts.Requiem.trade_rules']={boundRecord=function(id)return id=='bound' end,
    quantity=function(n)return type(n)=='number' and n>=1 and n==math.floor(n) end}
package.loaded['scripts.Requiem.bound_weapon_records']={get=function(id)return id=='temporary' end}
package.loaded['scripts.Requiem.bound_equipment']={armorState=function(item)return item.temporary end}
local drop=dofile('scripts/Requiem/inventory_drop_global.lua').eventHandlers.RequiemInventoryDrop
local function make(n)
    local item={id='item',recordId='sword',type=regular,count=n,parentContainer=player,owner='victim',
        charge=12,equipped=true,startingPosition=v(4,5,6),startingRotation={}}
    function item:isValid() return not self.deleted end
    function item:getBoundingBox() return {center=v(5,7,8),halfSize=v(3,3,4)} end
    function item:split(q)
        assert(q>=1 and self.count>q)
        local one=make(q);one.id='separated';one.parentContainer=nil
        one.failed=self.failed;one.startingRotation=self.startingRotation
        if self.script then one.script={variables={onpcdrop=self.script.variables.onpcdrop}} end
        self.count=self.count-q
        function one:moveInto(dest) assert(dest==player);item.count=item.count+q end
        return one
    end
    function item:teleport(cell,pos,options)
        assert(cell==player.cell and options.rotation==self.startingRotation)
        assert(pos.x==9 and pos.y==18 and pos.z==2,'mesh bottom must meet the chosen surface')
        if self.failed then error('placement failed') end
        self.parentContainer=nil;self.equipped=false
        dropped[#dropped+1]=self
    end
    return item
end
local function request(item,overrides)
    local data={player=player,item=item,count=item.count,amount=1,cellId='cell',position=v(10,20,0)}
    for key,value in pairs(overrides or {}) do data[key]=value end
    drop(data)
    return data
end
local stack=make(3);local first=request(stack)
assert(stack.count==2 and stack.equipped and stack.parentContainer==player and #dropped==1)
assert(dropped[1]~=stack and dropped[1].count==1 and dropped[1].charge==12 and dropped[1].owner=='victim')
drop(first);assert(stack.count==2 and #dropped==1,'replayed debit')
local single=make(1);request(single);assert(dropped[2]==single and not single.equipped)
local function reject(item,key,extra)
    local n,amount=#errors,item.count
    request(item,extra)
    assert(#errors==n+1 and errors[#errors]==key and item.count==amount and #dropped==2,key)
end
for _,prop in ipairs({'deleted','hidden','pending'}) do
    local item=make(2);item[prop]=true;reject(item,'DropUnavailable')
end
local stale=make(2);stale.parentContainer={};reject(stale,'DropUnavailable')
local hiddenRobe=make(1);hiddenRobe.recordId='werewolfrobe';reject(hiddenRobe,'DropUnavailable')
reject(make(2),'DropUnavailable',{cellId='elsewhere'})
reject(make(2),'DropNoGround',{position=v(600,0,0)})
local foreign=make(2);request(foreign,{player={}});assert(#dropped==2 and foreign.count==2)
player.frozen=true;reject(make(2),'DropUnavailable');player.frozen=false
local bound=make(1);bound.recordId='bound';reject(bound,'DropBound')
bound.recordId='temporary';bound.weapon=true;reject(bound,'DropBound')
bound.weapon=false;bound.armor=true;bound.temporary=true;reject(bound,'DropBound')
local scripted=make(1);scripted.scriptId='quest';reject(scripted,'DropUnsupported')
local failed=make(3);failed.failed=true;reject(failed,'DropUnavailable')
reject(make(3),'DropUnavailable',{amount=0});reject(make(3),'DropUnavailable',{amount=4})
reject(make(3),'DropUnavailable',{amount=1.5})
scripted.script={variables={onpcdrop=2}};scripted.failed=true
reject(scripted,'DropUnavailable');assert(scripted.script.variables.onpcdrop==2)
scripted.failed=false;scripted.count=2
request(scripted)
assert(dropped[3]~=scripted and dropped[3].script.variables.onpcdrop==1 and scripted.script.variables.onpcdrop==2)
request(scripted);assert(dropped[4]==scripted and scripted.script.variables.onpcdrop==1)
local ordinary=make(1);ordinary.scriptId='ordinary';ordinary.script={variables={}}
request(ordinary);assert(dropped[5]==ordinary and not ordinary.script.variables.onpcdrop)
local split=make(7);request(split,{amount=3})
assert(split.count==4 and split.equipped and dropped[6].count==3)
request(split,{amount=4});assert(dropped[7]==split and not split.equipped and split.count==4)
print('PASS: chosen ground-drop amounts, stack and equipment identity, floor offset, stale/foreign/bound cases, script protection and rollback')
