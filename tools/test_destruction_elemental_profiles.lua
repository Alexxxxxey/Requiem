local balance=require('scripts.Requiem.balance_config')
local rules=require('scripts.Requiem.destruction_perk_rules')
local catalog=require('scripts.Requiem.spell_catalog')
local active={}
local skill=100
package.loaded['openmw.self']={kind='player'}
package.loaded['openmw.types']={Actor={objectIsInstance=function()return true end,
    activeEffects=function()return {getEffect=function()return {magnitude=0}end}end},
    NPC={stats={skills={destruction=function()
    return {base=skill,modified=150}
end}}}}
package.loaded['openmw.interfaces']={RequiemActorPerks={
    isActive=function(id)return active[id]==true end,
}}
local caster=require('scripts.Requiem.elemental_caster_profile')
local ids={
    fire={'requiem.destruction.pyromancy','requiem.destruction.fire_mastery'},
    frost={'requiem.destruction.cryomancy','requiem.destruction.frost_mastery'},
    shock={'requiem.destruction.electromancy','requiem.destruction.lightning_mastery'},
}
for _,meta in ipairs(catalog.spells) do
    if meta.school=='destruction' then
        assert(meta.tags.element,'missing elemental catalog tag: '..meta.id)
        local element=meta.tags.element
        for _,id in ipairs(ids[element]) do active[id]=true end
        local damage,resource,profile=caster.payload(meta.id..'_bolt',40,20)
        assert(damage==52 and resource==26 and profile.baseSkill==100,
            'additive +30% for '..meta.id)
        active[ids[element][2]]=nil
        damage,resource=caster.payload(meta.id..'_segment',40,20)
        assert(damage==50 and resource==25,'base +25% for '..meta.id)
        active[ids[element][1]]=nil
        damage,resource=caster.payload(meta.id..'_cloak',40,20)
        assert(damage==40 and resource==20,'no implicit raw-skill bonus: '..meta.id)
    end
end
-- Paid staff beams and travelling streams retain the wielder's Destruction
-- skill at emission and impact. Scrolls still use their declared virtual skill.
local staffs=require('scripts.Requiem.staff_profiles')
for _,key in ipairs({'felen','marion','hellfire','wooden_war'}) do
    local staff=assert(staffs.byKey(key))
    local source={kind='staff',recordId=staff.recordId}
    local element=catalog.get(staff.spellId).tags.element
    active[ids[element][1]]=true
    skill=80
    local launched=caster.profile(staff.spellId,source)
    local damage,resource,impact=caster.payload(staff.spellId..'_segment',40,20,source,launched)
    assert(launched.baseSkill==skill and impact.baseSkill==skill and damage==48 and resource==24,key)
    active[ids[element][1]]=nil
end
local scroll=balance.channelScrolls.fireball
assert(caster.profile(scroll.spellId,{kind='scroll',recordId=scroll.recordId}).baseSkill==25)
assert(not pcall(caster.profile,'requiem_iceshock',{kind='scroll',recordId=scroll.recordId}))
skill=25
active['requiem.destruction.pyromancy']=true
local damage=caster.payload('requiem_firesparks_segment',40,0)
assert(damage==42.5)
assert(balance.destructionPerks.elementalPowerPerBaseSkillPercent==.25)
assert(rules.threshold('frost','master')==100)
print('PASS: every Destruction spell tagged; caster base skill, additive 25%+5%, no implicit bonus, linked resource scaling')
