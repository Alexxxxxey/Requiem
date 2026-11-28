-- Run from repository root with LuaJIT. Models engine VFX deduplication/reset.
local values, live = {}, {}
local created, removed, fail = 0, 0, false
package.loaded['openmw.self'] = {}
package.loaded['openmw.types'] = {Static={record=function()return {model='shield.nif'}end}}
package.loaded['openmw.animation'] = {
    addVfx=function(_,model,options)
        assert(model=='particles.nif' and options.loop)
        assert(options.vfxId=='requiem_mage_armor_actor_particles')
        if fail then error('animation unavailable') end
        if not live[options.vfxId] then created=created+1; live[options.vfxId]=true end
    end,
    removeVfx=function(_,id)live[id]=nil;removed=removed+1 end,
}
local defs, records = {}, {}
for i=1,3 do
    defs['mageArmor'..i]={id='armor'..i}
    records['armor'..i]={particle='white.dds'}
end
package.loaded['openmw.core']={magic={effects={records=records}}}
package.loaded['scripts.Requiem.balance_config']={pureBonuses={effects=defs,mageArmorVisual={model='particles.nif'}}}
package.loaded['scripts.Requiem.pure_bonuses']={effectMagnitude=function(_,key)return values[key] or 0 end}
local v=dofile('scripts/Requiem/casting_vfx.lua')
v.updateMageArmor();assert(created==0)
values.mageArmor1=40;v.updateMageArmor();assert(created==1)
for i=1,100 do v.updateMageArmor() end
assert(created==1) -- Reassertions do not restart particles.
live={};v.updateMageArmor();assert(created==2) -- Engine reset, unchanged rank.
v.stop('release');v.updateMageArmor();assert(created==2)
values.mageArmor1=0;values.mageArmor3=120;v.updateMageArmor();assert(created==3)
live={};fail=true;v.updateMageArmor();assert(created==3)
fail=false;v.updateMageArmor();assert(created==4) -- Retry after unavailable animation.
v.clearMageArmor();v.updateMageArmor();assert(created==5) -- Load/inactive.
values.mageArmor3=0;v.updateMageArmor();assert(next(live)==nil)
local before=removed;v.updateMageArmor();assert(removed==before)
print('PASS: engine reset recovery, deduplication, rank switch, retry, release isolation, load/inactive, expiry cleanup')
