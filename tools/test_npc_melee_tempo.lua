local contactCfg=require('scripts.Requiem.balance_config').combat.meleeContact.npc
local contactEnabled=contactCfg.enabled;contactCfg.enabled=false
-- Actual actor animation consumer; engine phase keys are modeled, not visuals.
local report=print
local balance=require('scripts.Requiem.balance_config')
local handling=require('scripts.Requiem.melee_handling_rules')
local function near(a,b,label)
    assert(type(a)=='number' and math.abs(a-b)<1e-8,(label or '')..': '..tostring(a)..' ~= '..tostring(b))
end
local typeNames={'ShortBladeOneHand','LongBladeOneHand','LongBladeTwoHand','BluntOneHand',
    'BluntTwoClose','BluntTwoWide','SpearTwoWide','AxeOneHand','AxeTwoHand','MarksmanBow','MarksmanCrossbow','MarksmanThrown'}
local familyTypes={shortBlade1H=0,longBlade1H=1,longBlade2H=2,blunt1H=3,warhammer2H=4,
    staff2H=5,spear2H=6,axe1H=7,axe2H=8}
local function fixture(profileId)
    local f={haste=0,slow=1,shortHaste=0,missing=false,statsReads=0}
    local Player,NPC,Creature={},{},{}
    local self={type=NPC}
    NPC.record=function()return self end
    NPC.isWerewolf=function()return false end
    local target=profileId and handling.get(profileId)
    local item={weapon=true,record={type=target and familyTypes[target.tempoProfile] or 1,speed=4},
        stats={handlingProfile=profileId}}
    f.item=item;f.actor=self;f.Player=Player;f.NPC=NPC;f.Creature=Creature
    local Weapon={TYPE={},objectIsInstance=function(v)return v and v.weapon end,record=function(v)return v.record end}
    for i,name in ipairs(typeNames) do Weapon.TYPE[name]=i-1 end
    local types={Player=Player,NPC=NPC,Creature=Creature,Weapon=Weapon,
        Actor={EQUIPMENT_SLOT={CarriedRight=1},getEquipment=function()return f.item end,
            isSwimming=function()return false end}}
    local keys={start=0,['max attack']=1.2,hit=1.5,['small follow start']=1.5,['small follow stop']=1.8,
        ['medium follow start']=1.5,['medium follow stop']=2.1,['large follow start']=1.5,['large follow stop']=2.4}
    local modules={
        ['openmw.self']=self,['openmw.types']=types,
        ['openmw.animation']={hasAnimation=function()return true end,getTextKeyTime=function(a,key)
            assert(a==self)
            if f.missing then return -1 end
            return keys[key:match(': %a+ (.*)$')] or -1
        end},
        ['openmw.interfaces']={AnimationController={addPlayBlendedAnimationHandler=function(h)f.hook=h end}},
        ['scripts.Requiem.balance_config']=balance,
        ['scripts.Requiem.melee_handling_rules']=handling,
        ['scripts.Requiem.swim_melee']=require('scripts.Requiem.swim_melee'),
        ['scripts.Requiem.attack_animation_keys']=require('scripts.Requiem.attack_animation_keys'),
        ['scripts.Requiem.equipment_stats']={getWeaponStats=function(v)f.statsReads=f.statsReads+1;return v.stats end},
        ['scripts.Requiem.pure_bonuses']={get=function()return {attackSpeedPercent=f.haste,attackSlowMultiplier=f.slow}end,
            effectMagnitude=function()return f.shortHaste end},
        ['scripts.Requiem.marksman_weapon_class']={classify=function()return 'heavy' end},
        ['scripts.Requiem.debug_log']={print=function()end,enabled=function()return false end},
    }
    local chunk=assert(loadfile('scripts/Requiem/ranged_handling.lua'))
    setfenv(chunk,setmetatable({require=function(name)return assert(modules[name],name)end},{__index=_G}))
    f.consumer=chunk()
    function f:play(first,last,extra,group)
        local options={startKey=first,stopKey=last,speed=4}
        for k,v in pairs(extra or {})do options[k]=v end
        self.hook(group or 'weapononehand',options)
        return options
    end
    return f
end

local count=0
for id in pairs(balance.combat.meleeHandling.profiles) do
    count=count+1
    local f=fixture(id)
    local p=handling.tempoProfile(id)
    for _,direction in ipairs({'chop','slash','thrust'}) do
        for _,bonus in ipairs({{0,1,0},{25,.8,15}}) do
            f.haste,f.slow,f.shortHaste=unpack(bonus)
            local mult=(1+(f.haste+(f.item.record.type==0 and f.shortHaste or 0))/100)*f.slow
            local opt=f:play(direction..' start',direction..' max attack')
            near(opt.speed,1.2/p.powerWindupSeconds*mult,id..' windup')
            for _,offset in ipairs({0,.25,.75}) do
                opt=f:play(direction..' max attack',direction..' hit',{startPoint=offset},'swimweapontwohand')
                near(opt.speed,.3*(1-offset)/p.normalStrikeSeconds*mult,id..' remaining strike')
                near(opt.startPoint,offset,'preserve native strength/offset')
            end
            for _,follow in ipairs({{'small',.3},{'medium',.6},{'large',.9}}) do
                opt=f:play(direction..' '..follow[1]..' follow start',direction..' '..follow[1]..' follow stop')
                near(opt.speed,follow[2]/p.normalRecoverySeconds*mult,id..' recovery')
            end
        end
    end
    assert(not f.consumer.interface and not f.consumer.engineHandlers.onSave,'tempo-only route saves no attack state')
end
assert(count==19)
report('PASS: 19 managed NPC subtypes, three directions, remaining Strike offsets, every Follow size, swim groups and haste/typed haste/slow compose once')

local f=fixture('straightSword1H')
local p=handling.tempoProfile('straightSword1H')
local npc=balance.combat.attackTempo.npc
npc.phaseMultipliers.windup=2
npc.phaseMultipliers.strike=.5
npc.phaseMultipliers.recovery=1.5
near(f:play('chop start','chop max attack').speed,1.2/(p.powerWindupSeconds*2))
near(f:play('chop max attack','chop hit').speed,.3/(p.normalStrikeSeconds*.5))
near(f:play('chop large follow start','chop large follow stop').speed,.9/(p.normalRecoverySeconds*1.5))
for key in pairs(npc.phaseMultipliers) do npc.phaseMultipliers[key]=1 end
-- Each callback resolves its actual equipped source, including after load/swap.
f.item.stats={handlingProfile='warhammer2H'};f.item.record.type=4
near(f:play('chop start','chop max attack').speed,1.2/handling.tempoProfile('warhammer2H').powerWindupSeconds)
for family,kind in pairs(familyTypes) do
    f.item.stats={};f.item.record.type=kind
    near(f:play('slash max attack','slash hit').speed,.3/balance.combat.attackTempo.profiles[family].normalStrikeSeconds)
end
f.item.stats={speedProfile='shortBlade1H'};f.item.record.type=1
near(f:play('chop max attack','chop hit').speed,.3/balance.combat.attackTempo.profiles.shortBlade1H.normalStrikeSeconds)
report('PASS: independent developer phase tuning, fresh source after swap/load, explicit profile and nine unmanaged families')

f=fixture('straightSword1H');f.haste=20;f.slow=.75
local fallback=4*1.2*.75
f.missing=true
near(f:play('chop start','chop max attack').speed,fallback,'missing installed keys')
f.missing=false
near(f:play('chop start','chop max attack').speed,1.2/p.powerWindupSeconds*1.2*.75,'retry after missing installed keys')
near(f:play('chop max attack','chop hit',{startPoint=1}).speed,fallback,'empty segment')
npc.enabled=false
near(f:play('chop start','chop max attack').speed,fallback,'disabled feature')
npc.enabled=true
for _,g in ipairs({'idle','spellcast','hit1','death1','walkforward','runforward','weapononehand'}) do
    near(f:play('start','stop',nil,g).speed,4,'nonattack '..g)
end
near(f:play('chop start','chop max attack',{requiemStaffCast=true}).speed,4,'cosmetic staff')
f.actor.type=f.Player
near(f:play('chop start','chop max attack').speed,4,'player keeps own owner')
f.actor.type=f.Creature
near(f:play('chop start','chop max attack').speed,fallback,'armed creature remains native')
f.actor.type=f.NPC;f.item=nil
near(f:play('chop start','chop max attack',nil,'handtohand').speed,4*.75,'unarmed unchanged')
f=fixture('straightSword1H');f.item.record.type=9;f.haste=20;f.slow=.75
near(f:play('equip start','equip stop',nil,'bowandarrow').speed,4*14/27,'NPC bow equip')
near(f:play('shoot start','shoot max attack',nil,'weaponbow').speed,
    4*balance.combat.rangedHandling.animationSpeedMultiplier.bow.heavy*1.2*.75,'ranged unchanged')
f=fixture('straightSword1H')
local options={startkey='chop max attack',stopkey='chop hit',startpoint=.25,speed=4}
f.hook('weapononehand',options)
near(options.speed,.3*.75/p.normalStrikeSeconds,'engine lowercase option aliases')
report('PASS: disabled/missing-key native route, no player/creature/unarmed/ranged/casting/locomotion takeover, existing option aliases')

contactCfg.enabled=contactEnabled
