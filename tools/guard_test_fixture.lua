-- Shared actual-Guard fixture. Only the OpenMW boundaries are simulated.
local balance=require('scripts.Requiem.balance_config')
balance.combat.guard.debugLogging=false
balance.combat.guard.npcAi.debugLogging=false
balance.combat.guard.visualFeedback.enabled=false
balance.blockingWards=balance.blockingWards or {enabled=true,profiles={}}
balance.blockingWards.profiles.guardFixtureShield={sourceType='shield',recordId='fixture_shield',enchantmentId='fixture_en',ward={}}
balance.blockingWards.profiles.guardFixtureRing={sourceType='ring',recordId='fixture_ring',enchantmentId='fixture_en',ward={}}
local function fixture(kind)
    local f={paused=false,held=false,menu=nil,movable=true,dead=false,chargen=true,
        stance=1,knockout=false,fleeing=false,missingAnimation=false,plays={},playing={},activeGroups={},progress={},speeds={},cancelled={},use=false,sounds=0,sparks=0,biped=kind=='creature'}
    local Actor={STANCE={Weapon=1,Spell=2},EQUIPMENT_SLOT={CarriedRight=1,CarriedLeft=2}}
    local Player,NPC,Creature={},{},{}
    local W={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,BluntOneHand=3,
        BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
        MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11}
    local Weapon={TYPE=W,objectIsInstance=function(o)return o and o.kind=='weapon'end,record=function(o)return o.record end}
    local Armor={objectIsInstance=function(o)return o and o.kind=='shield'end,record=function(o)return o.record end}
    local fatigue={current=100,base=100,modifier=0}
    local self={id='actor',kind=kind,recordId=kind,type=kind=='npc' and NPC or kind=='creature' and Creature or Player,
        equipment={},ATTACK_TYPE={NoAttack=0},controls={use=0},isValid=function()return true end}
    self.object=self
    self.position=setmetatable({x=0,y=0,z=0},{__sub=function(a,b)return{x=a.x-b.x,y=a.y-b.y,z=a.z-b.z}end})
    self.rotation={inverse=function()return setmetatable({},{__mul=function(_,v)return v end})end}
    function self:sendEvent() f.sentEvents=(f.sentEvents or 0)+1 end
    function Actor.getEquipment(_,slot) return slot and self.equipment[slot] or self.equipment end
    function Actor.objectIsInstance(o)return o==self end
    function Actor.getStance()return f.stance end
    function Actor.canMove()return f.movable end
    function Actor.isDead()return f.dead end
    Actor.stats={dynamic={fatigue=function()return fatigue end,health=function()return {current=100}end},attributes={}}
    function Player.isCharGenFinished()return f.chargen end
    function Player.objectIsInstance(o)return o==self and kind=='player' end
    function NPC.objectIsInstance(o)return o==self and kind~='creature' end
    NPC.stats={skills={block=function()assert(kind~='creature','Creature read unsupported NPC Block stat');return {modified=0}end}}
    function Creature.objectIsInstance(o)return o==self and kind=='creature' end
    function Creature.record(o)return {id=o.recordId,isBiped=f.biped,canUseWeapons=true}end
    local I={UI={getMode=function()return f.menu end},
        RequiemLeveling={isGameplayReady=function()return f.chargen or f.paperReady==true end},
        RequiemSprintInput={isGuardPressed=function()return f.held end},
        Combat={ATTACK_SOURCE_TYPES={Melee=1,Ranged=2}},
        AI={isFleeing=function()return f.fleeing end}}
    local textKey
    I.AnimationController={addTextKeyHandler=function(_,fn)textKey=fn end,
        playBlendedAnimation=function(name,options)
            if f.errorGroup==name then error('fixture animation failure') end
            if f.vetoGroup==name then options.skip=true;return end
            f.plays[#f.plays+1]={name=name,options=options};f.playing[name]=true
            f.speeds[name]=options.speed or 1
            if (options.blendMask==1 or options.blendMask==3) and f.activeGroups[1]~='torch' then f.activeGroups[1]=name end
            if options.blendMask==2 or options.blendMask==3 then f.activeGroups[2]=name end
        end}
    package.loaded['openmw.core']={isWorldPaused=function()return f.paused end,sound={playSoundFile3d=function()f.sounds=f.sounds+1 end}}
    package.loaded['openmw.self']=self
    package.loaded['openmw.camera']={MODE={FirstPerson=1,ThirdPerson=2,Preview=3},
        getMode=function()return f.cameraMode or 2 end,
        getYaw=function()return f.yaw or 0 end,getExtraYaw=function()return f.extraYaw or 0 end}
    package.loaded['openmw.types']={Actor=Actor,Player=Player,NPC=NPC,Creature=Creature,Weapon=Weapon,Armor=Armor}
    package.loaded['openmw.interfaces']=I
    package.loaded['openmw.nearby']={actors={}}
    package.loaded['openmw.input']={getBooleanActionValue=function(action)if action=='Use' then return f.use else return f.held end end}
    package.loaded['openmw.animation']={BONE_GROUP={LeftArm=1,RightArm=2,Torso=3},PRIORITY={Block=1},
        BLEND_MASK={LeftArm=1,RightArm=2,Torso=4},hasGroup=function()return not f.missingAnimation end,hasAnimation=function()return true end,
        isPlaying=function(_,name)return f.playing[name]==true end,
        cancel=function(_,name)
            f.cancelled[#f.cancelled+1]=name;f.playing[name]=nil
            for lane,group in pairs(f.activeGroups)do if group==name then f.activeGroups[lane]='idle1h' end end
        end,
        getActiveGroup=function(_,lane)return f.activeGroups[lane] or 'idle1h' end,
        getTextKeyTime=function(_,key)return key:match(': stop$') and 1 or 0 end,
        getCurrentTime=function(_,name)return f.playing[name] and (f.progress[name] or 0) or -1 end,
        getSpeed=function(_,name)return f.speeds[name] end,
        getCompletion=function()return f.completion or 1 end,
        addVfx=function()f.sparks=f.sparks+1 end}
    package.loaded['scripts.Requiem.debug_log']={enabled=function()return false end,print=function()end}
    package.loaded['scripts.Requiem.native_knockout']={isActive=function()return f.knockout end}
    package.loaded['scripts.Requiem.derived_attributes']={}
    package.loaded['scripts.Requiem.pure_bonuses']={get=function()return {}end}
    package.loaded['scripts.Requiem.guard']=nil
    package.loaded['scripts.Requiem.cast_animation']=nil
    package.loaded['scripts.Requiem.gameplay_input']=nil
    package.loaded['scripts.Requiem.chargen_progress']=nil
    package.loaded['scripts.Requiem.ward_actor_rules']=nil
    local guard=require('scripts.Requiem.guard')
    f.key=function(group,key)textKey(group,key)end
    f.guard=guard;f.api=guard.interface;f.self=self;f.fatigue=fatigue;f.Actor=Actor;f.I=I;f.W=W
    function f.weapon(id,weaponType)
        return {id=id,kind='weapon',record={type=weaponType,health=100,weight=10}}
    end
    function f.shield(id)return {id=id,kind='shield',record={health=100,weight=10}}end
    function f.ready()
        f.held=true
        local raise=#f.plays+1
        assert(f.api.raiseGuard())
        assert(f.api.getState()=='RAISING' and not f.api.isWardReady())
        local group=f.plays[raise].name
        textKey('wrong-group','stop');assert(f.api.getState()=='RAISING')
        textKey(group,'stop');assert(f.api.isReady())
        return group
    end
    return f
end
return fixture
