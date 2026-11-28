-- Execute the real pure reader and maximum-resource owner. Native aggregate
-- effects/stats are mocked, while equip/remove/save and regen use real owners.
local function read(path)
    local f=assert(io.open(path));local value=f:read('*a');f:close();return value
end
local fixture=assert(read('tools/test_daedra_normal_weapons.lua'):match('^(.-)\n%-%- Ordinary, quest/unique'))
local run=assert(loadstring(fixture..'\n'..[=[
Creature.record=function(a)return {isBiped=a.biped==true}end
Actor.activeSpells=function()return {}end
package.loaded['scripts.Requiem.pure_bonuses']=nil
package.loaded['scripts.Requiem.ward_actor_rules']=nil
local pure=require('scripts.Requiem.pure_bonuses')
local defs=balance.pureBonuses.effects
assert(defs.maxMagickaPenalty.id=='requiem_reduce_max_magicka')
local function set(a,key,value)a.values[assert(defs[key]).id]=value end
local function make(kind,base,external,current,biped)
    local a,owner=fixture({id='max-magicka-penalty-fixture',kind='creature',creatureType='daedra'},kind)
    a.biped=biped~=false and kind==Creature
    local s=a.resources.magicka;s.base=base;s.modifier=external;s.current=current
    tick(owner)
    return a,owner,s
end
local function check(s,modifier,current)
    near(s.modifier,modifier);near(s.current,current)
    assert(s.base+s.modifier>=0,'owned penalty made a negative maximum')
end
local function loaded(a,owner)
    local saved=snapshot(owner.engineHandlers.onSave())
    local reloaded=install(a,saved);tick(reloaded)
    return reloaded,saved
end
for _,kind in ipairs({Player,NPC,Creature})do
    -- A pure penalty is a nonhostile capacity drawback. Its positive magnitude
    -- is separate from Fortify and remains unchanged by extreme wearer MR.
    local a,owner,s=make(kind,100,10,70)
    a.values.ResistMagicka=1000
    set(a,'maxMagickaPenalty',100);set(a,'magickaRegeneration',50)
    local values=pure.get(a,'maxMagicka','maxMagickaPenalty','magickaRegenerationPercent')
    near(values.maxMagicka,0);near(values.maxMagickaPenalty,100)
    near(values.magickaRegenerationPercent,50)
    tick(owner);check(s,-90,10)
    for _=1,8 do tick(owner);check(s,-90,10)end
    local saved;owner,saved=loaded(a,owner);check(s,-90,10)
    near(saved.ownedResourceModifier.magicka,-100)
    near(saved.ownedMagickaFortifyBonus,0)
    -- Changing an independent native source never gets swallowed or removed.
    s.modifier=s.modifier+25;tick(owner);check(s,-65,10)
    set(a,'maxMagickaPenalty',0);tick(owner);check(s,35,10)
    owner=loaded(a,owner);check(s,35,10)
    for _=1,3 do
        set(a,'maxMagickaPenalty',100);tick(owner);check(s,-65,10)
        set(a,'maxMagickaPenalty',0);tick(owner);check(s,35,10)
    end
    near(pure.get(a).magickaRegenerationPercent,50)

    -- Positive Fortify still adds/removes its flat current amount. Toggling a
    -- penalty with an already-worn Fortify never grants that amount again.
    a,owner,s=make(kind,200,7,87)
    set(a,'maxMagicka',25);tick(owner);check(s,32,112)
    set(a,'maxMagickaPenalty',100);tick(owner);check(s,-68,112)
    s.current=90
    owner,saved=loaded(a,owner);check(s,-68,90)
    near(saved.ownedResourceModifier.magicka,-75)
    near(saved.ownedMagickaFortifyBonus,25)
    set(a,'maxMagickaPenalty',0);tick(owner);check(s,32,90)
    set(a,'maxMagicka',0);tick(owner);check(s,7,65)
    set(a,'maxMagickaPenalty',100);tick(owner);check(s,-93,65)
    set(a,'maxMagicka',100);tick(owner);check(s,7,165)
    set(a,'maxMagicka',0);tick(owner);check(s,-93,65)
    -- One equipment update can replace both sources while their signed net
    -- modifier crosses zero; positive-current ownership remains independent.
    set(a,'maxMagicka',25);set(a,'maxMagickaPenalty',0)
    tick(owner);check(s,32,90)
    set(a,'maxMagicka',0);set(a,'maxMagickaPenalty',100)
    tick(owner);check(s,-93,65)
    set(a,'maxMagickaPenalty',0);tick(owner);check(s,7,65)

    -- Saturating at zero tracks only the real applied modifier. Native source
    -- and base changes under the penalty retain their independent ownership.
    a,owner,s=make(kind,60,10,50)
    set(a,'maxMagickaPenalty',100);tick(owner);check(s,-60,0)
    owner,saved=loaded(a,owner);check(s,-60,0)
    near(saved.ownedResourceModifier.magicka,-70)
    s.modifier=s.modifier+9;tick(owner);check(s,-60,0)
    near(owner.engineHandlers.onSave().ownedResourceModifier.magicka,-79)
    set(a,'maxMagicka',25);tick(owner);check(s,-56,4)
    owner,saved=loaded(a,owner);check(s,-56,4)
    near(saved.ownedResourceModifier.magicka,-75)
    near(saved.ownedMagickaFortifyBonus,25)
    set(a,'maxMagickaPenalty',0);tick(owner);check(s,44,4)
    set(a,'maxMagicka',0);tick(owner);check(s,19,0)
    set(a,'maxMagickaPenalty',100);tick(owner);check(s,-60,0)
    s.base=120;tick(owner);check(s,-81,0)
    s.current=20;tick(owner);check(s,-81,20)
    set(a,'maxMagickaPenalty',0);tick(owner);check(s,19,20)

    -- The ordinary Magicka regen owner uses the new maximum with its existing
    -- percentage rate. The penalty introduces no regeneration-rate modifier.
    a,owner,s=make(kind,200,0,50)
    set(a,'magickaRegeneration',50)
    package.loaded['openmw.self']=a
    local regen=dofile('scripts/Requiem/magicka_regen.lua')
    local percent=regen.interface.getBreakdown().finalPercentPerSecond
    regen.engineHandlers.onUpdate(1);near(s.current,50+200*percent/100)
    set(a,'maxMagickaPenalty',100);tick(owner)
    near(regen.interface.getBreakdown().finalPercentPerSecond,percent)
    local previous=s.current;regen.engineHandlers.onUpdate(1)
    near(s.current,previous+100*percent/100)
    set(a,'maxMagickaPenalty',0);tick(owner)
    previous=s.current;regen.engineHandlers.onUpdate(1)
    near(s.current,previous+200*percent/100)
    a.resources.health.current=0
    set(a,'maxMagickaPenalty',100);tick(owner)
    local mp=s.current;regen.engineHandlers.onUpdate(1)
    near(a.resources.health.current,0);near(s.current,mp)
end
-- The same effect remains outside nonbiped creatures' native resource owner.
local a,owner,s=make(Creature,100,10,70,false)
set(a,'maxMagickaPenalty',100);set(a,'maxMagicka',25)
tick(owner);check(s,10,70)
owner=loaded(a,owner);check(s,10,70)
-- Negative/invalid magnitudes are neutral, consistent with other pure effects.
set(a,'maxMagickaPenalty',-100);near(pure.get(a).maxMagickaPenalty,0)
report('PASS: real pure/max-resource/regen owners for Player/NPC/biped; separate positive and penalty reads, signed zero-floor ownership, foreign sources, repeated equip/swap/current save-load, no penalty-removal refill, unchanged Fortify/current and regen percentages, dead/nonbiped gates; native gameplay UNTESTED')
]=]))
assert(xpcall(run,debug.traceback))
