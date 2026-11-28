-- All public spells with an actor recipient, including area attacks and Cloaks.
-- Exercise the manual request, preparation, release and cancellation for both
-- non-player caster classes. Receiver and flight tests cover the called owners.
local source=assert(io.open('tools/test_illusion_control_actor.lua')):read('*a')
local fixture=assert(loadstring(source:match('^(.-)\nlocal f=fixture%(%)')..'\nreturn fixture'))()
local catalog=require('scripts.Requiem.spell_catalog')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local checked=0
for _,kind in ipairs({'npc','creature'}) do
    local f=fixture({kind=kind})
    local types=package.loaded['openmw.types']
    types.Actor.EQUIPMENT_SLOT={CarriedLeft=0,CarriedRight=1}
    types.Actor.getEquipment=function()return nil end
    types.Actor.EQUIPMENT_SLOT={CarriedLeft=1,CarriedRight=2}
    types.Actor.getEquipment=function()return nil end -- Reviewed casters have both hands free.
    f.victim.ATTACK_TYPE={NoAttack=0}
    package.loaded['scripts.Requiem.magic_cost_rules']={getCostBreakdown=function()return {finalCost=5}end}
    package.loaded['scripts.Requiem.casting_vfx']={update=function()end,release=function()end,start=function()return true,{} end,stop=function()end}
    package.loaded['scripts.Requiem.cast_animation']={resolve=function()return {} end,new=function()
        local phase='none'
        return {start=function()phase='hold';return true end,resume=function()phase='recovery' end,
            adoptChannelHold=function()assert(phase=='recovery');phase='hold';return true end,
            adoptChannelHold=function()phase='hold';return true end,
            phase=function()return phase end,cancel=function()phase='none' end,update=function()end}
    end}
    local reached,channel
    f.interfaces.RequiemTargetedSpells={releaseAt=function(id,target)
        local p=profiles.get(id)
        assert(target==(p.ownedNova and f.victim or f.player),id)
        reached=id;return true
    end}
    f.interfaces.RequiemElementalCloak={cast=function(id)reached=id;return true end}
    f.interfaces.RequiemDetectChannel={setExternalActive=function(active,_,provider,options)
        channel=active
        if active then assert(options.target==f.player);reached=provider end
        return true
    end,isActive=function()return channel end}
    types.Actor.setStance=function()end
    local owner=dofile('scripts/Requiem/casting_controller_npc.lua')
    for _,spell in ipairs(catalog.implemented()) do
        local id=spell.id
        local p=assert(profiles.get(id),id)
        local targeted=p.releaseExecutor=='targeted-direct' and not p.targetSelf and p.targetEffect~='knock'
        local sustained=p.channel and (p.channel.stream or p.channel.touchTarget)
        if targeted or sustained or p.releaseInterface=='RequiemElementalCloak' then
            reached=nil;f.victim.magicka.current=100
            owner.engineHandlers.onInit()
            assert(owner.interface.requestCast(id,f.player,{mode=profiles.quickCastEnabled(p) and 'quick' or 'ready'}),id)
            owner.engineHandlers.onUpdate(20)
            owner.engineHandlers.onUpdate(.01)
            assert(reached==id,id)
            if sustained then
                assert(channel and f.victim.magicka.current==100,'upkeep belongs to provider: '..id)
                assert(owner.interface.cancelCast() and not channel)
            else assert(f.victim.magicka.current==95,id) end
            checked=checked+1
        end
    end
    f.close()
end
assert(checked>=106)
print('PASS actor-targeted release/channel dispatches: '..checked)
