-- Permanent Bear Scent uses the existing Life effect and complete HUD owner.
-- Native engine equipment aggregation is represented by the worn-effect ledger;
-- this is a focused model, not confirmation of in-game rendering/equipment.
local report=print
local balance=require('scripts.Requiem.balance_config')
local function read(path)local f=assert(io.open(path));local s=f:read('*a');f:close();return s end
local function compile(source,env)
    local fn=assert(loadstring(source));setfenv(fn,setmetatable(env,{__index=_G}));return fn()
end
local profile
for _,p in ipairs(balance.enchantingMvp.helmetPassives.profiles)do
    if p.recordId=='bm bear helmet eddard'then profile=p end
end
assert(profile,'Missing reviewed Bear Scent helmet')
assert(profile.sourceFile=='Bloodmoon.esm'and profile.sourceArmorType==0)
assert(profile.trigger=='constant'and profile.disenchantable==false)
assert(#profile.effects==1 and profile.effects[1].id==balance.detectLife.effectId
    and profile.effects[1].magnitude==50)

local nativeDetectAnimal={id='detectanimal',native=true}
local content={magicEffects={records={detectanimal=nativeDetectAnimal,detectkey={},detectenchantment={}}},
    spells={records={},TYPE={Spell=1}},enchantments={records={},TYPE={ConstantEffect=3}},RANGE={Self=0}}
local effectLedger,helmetWorn={},false
package.loaded['openmw.content']=content
package.loaded['openmw.core']={l10n=function()return function(k)return k end end,
    isWorldPaused=function()return false end,
    sendGlobalEvent=function()error('Passive detection must not request payment or activation')end}
package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
-- Actual LOAD execution installs the passive effect before content.lua's later
-- onContentFilesLoaded callback assigns its dependent constant enchantment.
dofile('scripts/Requiem/detect_life_content.lua')
local passive=assert(content.magicEffects.records[balance.detectLife.effectId])
assert(passive.template==nativeDetectAnimal and passive.isAppliedOnce==false)
assert(passive.hasMagnitude and not passive.hasDuration and passive.onSelf
    and not passive.onTarget and not passive.onTouch and not passive.harmful)
assert(not passive.allowsEnchanting and not passive.allowsSpellmaking)
assert(content.magicEffects.records.detectanimal==nativeDetectAnimal)
local source=read('scripts/Requiem/content.lua')
local first=assert(source:find('local function registerWornItemPassives',1,true))
local last=assert(source:find('local function registerSanguineArtifacts',first,true))
local originals={}
for _,p in ipairs(balance.enchantingMvp.helmetPassives.profiles)do
    local id=p.sourceEnchantmentId or p.enchantmentId
    if not originals[id]then originals[id]={id=id};content.enchantments.records[id]=originals[id]end
    for _,e in ipairs(p.effects)do
        local id=e.id or assert(balance.pureBonuses.effects[e.key]).id
        content.magicEffects.records[id]=content.magicEffects.records[id]or{id=id}
    end
end
local register=compile(source:sub(first,last-1)..'\nreturn registerWornItemPassives',
    {content=content,pureEffects=balance.pureBonuses.effects})
register(balance.enchantingMvp.helmetPassives)
local enchantment=assert(content.enchantments.records[profile.enchantmentId])
assert(enchantment.type==3 and enchantment.cost==0 and enchantment.charge==0
    and enchantment.isAutocalc==false and #enchantment.effects==1)
local helmetEffect=enchantment.effects[1]
assert(helmetEffect.id==balance.detectLife.effectId and helmetEffect.range==0
    and helmetEffect.duration==0 and helmetEffect.magnitudeMin==50 and helmetEffect.magnitudeMax==50)
for id,original in pairs(originals)do assert(content.enchantments.records[id]==original)end
report('PASS: actual detection LOAD plus common helmet constant ENCH; own passive Life50, no native DetectAnimal payload, no charge/cast, unchanged shared source enchantments')

local vectorMethods={}
local vectorMT={__index=vectorMethods}
local function vector(x,y,z)return setmetatable({x=x or 0,y=y or 0,z=z or 0},vectorMT)end
function vectorMT.__add(a,b)return vector(a.x+b.x,a.y+b.y,a.z+b.z)end
function vectorMT.__sub(a,b)return vector(a.x-b.x,a.y-b.y,a.z-b.z)end
function vectorMT.__mul(a,b)return vector(a.x*b,a.y*b,a.z*b)end
function vectorMethods:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
function vectorMethods:normalize()return self*(1/self:length())end
function vectorMethods:dot(other)return self.x*other.x+self.y*other.y+self.z*other.z end
local unitsPerFoot=balance.detectLife.unitsPerFoot
local function actor(id,feet,kind,record)
    return{id=id,recordId=id,kind=kind or'NPC',record=record or{},position=vector(0,feet*unitsPerFoot,0),
        isValid=function()return true end}
end
local player=actor('player',0)
local boundary=actor('living boundary',50)
local outside=actor('living outside',50.01)
local distant=actor('living distant',100)
local vampire=actor('vampire',20);vampire.spells={['vampire attributes']={}}
local undead=actor('ghost',20,'Creature',{type=2})
local daedra=actor('scamp',20,'Creature',{type=1})
local construct=actor('centurion_sphere',20,'Creature',{type=0,model='r\\Sphere_Centurions.NIF'})
local dead=actor('dead living',20);dead.dead=true
package.loaded['openmw.self']=player
package.loaded['openmw.nearby']={actors={player,boundary,outside,distant,vampire,undead,daedra,construct,dead},
    castRay=function()error('Life must preserve detection through walls')end}
local Actor={isDead=function(a)return a.dead==true end,spells=function(a)return a.spells or{}end,
    activeEffects=function(a)return{getEffect=function(_,id)
        local magnitude=effectLedger[id]or 0
        if a==player and helmetWorn and id==helmetEffect.id then magnitude=magnitude+helmetEffect.magnitudeMin end
        return{magnitude=magnitude}
    end}end}
package.loaded['openmw.types']={Actor=Actor,
    Player={objectIsInstance=function(a)return a==player end},
    NPC={objectIsInstance=function(a)return a.kind=='NPC'end,record=function(a)return a.record end},
    Creature={objectIsInstance=function(a)return a.kind=='Creature'end,record=function(a)return a.record end,
        TYPE={Undead=2,Daedra=1,Humanoid=3}}}
local allMarkers={}
local function liveCount()
    local n=0;for _,m in ipairs(allMarkers)do if not m.destroyed and m.layout.props.visible then n=n+1 end end;return n
end
package.loaded['openmw.ui']={TYPE={Image='image'},texture=function(def)return def end,
    screenSize=function()return{x=1920,y=1080}end,
    layers={indexOf=function()return 1 end,insertAfter=function()error('Existing HUD layer should be reused')end},
    create=function(layout)
        local marker={layout=layout,update=function()end,destroy=function(m)m.destroyed=true end}
        allMarkers[#allMarkers+1]=marker;return marker
    end}
package.loaded['openmw.util']={vector2=vector,vector3=vector,color={rgb=function(...)return{...}end}}
package.loaded['openmw.camera']={getPosition=function()return vector()end,
    viewportToWorldVector=function()return vector(0,1,0)end,
    worldToViewportVector=function()return vector(0.5,0.5,1)end}
package.loaded['scripts.Requiem.detection_actor']=nil
local hud=dofile('scripts/Requiem/detect_life_player.lua')
local frame=hud.engineHandlers.onFrame
hud.engineHandlers.onInit();frame(0.2)
assert(hud.interface.getMagnitudeFeet()==0 and liveCount()==0)
helmetWorn=true;frame(0.2)
assert(hud.interface.getMagnitudeFeet()==50 and liveCount()==1,
    'Passive Life must include living exactly50ft; exclude outside, vampires, undead, daedra, constructs, dead and player')
outside.position=vector(0,49*unitsPerFoot,0);frame(0.2);assert(liveCount()==2)
-- No charging/skill/held input is needed. Independent channel range is a max,
-- never an addition to the artifact radius; removing either source retains the other.
effectLedger[balance.detectLife.channelEffectId]=150;frame(0.2)
assert(hud.interface.getMagnitudeFeet()==150 and liveCount()==3)
helmetWorn=false;frame(0.2);assert(hud.interface.getMagnitudeFeet()==150 and liveCount()==3)
effectLedger[balance.detectLife.channelEffectId]=nil;frame(0.2)
assert(hud.interface.getMagnitudeFeet()==0 and liveCount()==0)
helmetWorn=true;frame(0.2);assert(liveCount()==2)
hud.engineHandlers.onLoad({});assert(liveCount()==0 and helmetWorn)
frame(0.2);assert(hud.interface.getMagnitudeFeet()==50 and liveCount()==2,
    'Current load must rebuild passive markers without a new cast or losing the worn effect')
hud.engineHandlers.onInactive();assert(liveCount()==0)
frame(0.2);assert(liveCount()==2)
helmetWorn=false;frame(0.2);assert(liveCount()==0)
report('PASS: complete actual HUD owner; equip/remove, inclusive50ft boundary, canonical living-only targets/through walls, channel max/coexistence, current-load and inactive cleanup; no payment or activation')
