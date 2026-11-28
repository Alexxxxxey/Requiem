-- Real config/rules and cumulative PLAYER receiver; mock only engine actors.
local cfg=require('scripts.Requiem.balance_config')
local id='requiem_illusion_calm_touch'
local def=assert(cfg.illusion.controls[id])
local actor={id='caster',kind='player',isValid=function()return true end}
local target={id='target',kind='npc',level=10,category='living',
    isValid=function(o)return o.valid~=false end}
local skill={base=0,modified=250}
local resist,weakness,xp,calls=0,0,0,0
local I={RequiemLeveling={addSkillUseXp=function(school,value,source)
    assert(school=='illusion' and source=='timed-illusion-control');xp=xp+value;calls=calls+1
end}}
local types={Actor={objectIsInstance=function(o)return o.kind~=nil end,
    isDead=function(o)return o.dead==true end,
    stats={level=function(o)return {current=o.level}end},
    activeEffects=function()return {getEffect=function(_,key)
        assert(key=='resistmagicka' or key=='weaknesstomagicka')
        return {magnitude=key=='resistmagicka' and resist or weakness}
    end}end},
    Player={objectIsInstance=function(o)return o.kind=='player'end},
    NPC={stats={skills={illusion=function()return skill end}}}}
package.loaded['openmw.types']=types
package.loaded['openmw.interfaces']=I
package.loaded['scripts.Requiem.magic_cost_rules']={}
package.loaded['scripts.Requiem.detection_actor']={classify=function(o)return o.category end}
local rules=require('scripts.Requiem.illusion_control_rules')
local function near(a,b)assert(math.abs(a-b)<1e-7,tostring(a)..' ~= '..tostring(b))end
for _,base in ipairs({0,25,50,100,200}) do
    skill.base=base
    near(rules.preview(actor,id,false,false).power,10)
    near(rules.preview(actor,id,true,false).power,10)
    local expected=10*(1+math.min(100,base)/100)
    near(rules.preview(actor,id,false,true).power,expected)
    near(rules.preview(actor,id,true,true).power,expected*2)
end
assert(rules.eligible(target,actor))
assert(not rules.eligible(actor,actor))
for _,category in ipairs({'undead','daedra','construct'}) do
    target.category=category;assert(not rules.eligible(target,actor))
end
target.category='living';target.dead=true;assert(not rules.eligible(target,actor));target.dead=false
target.valid=false;assert(not rules.eligible(target,actor));target.valid=true
near(rules.targetLevel(target),10)
for _,pair in ipairs({{0,0,10},{50,0,5},{100,0,0},{150,0,0},{50,30,8},{0,25,12.5}}) do
    resist,weakness=pair[1],pair[2];near(rules.effectivePower(target,10),pair[3])
end
local receiver=dofile('scripts/Requiem/illusion_effect_xp_player.lua')
local send=receiver.eventHandlers.RequiemIllusionEffectTimeXp
local function tick(sequence,seconds)
    send({spellId=id,target=target,sourceId='requiem:illusion:'..sequence,totalSeconds=seconds})
end
for _,fps in ipairs({30,60,144}) do
    receiver.engineHandlers.onInit();xp=0
    for frame=1,fps*3 do tick(1,frame/fps)end
    near(xp,.3)
    local saved=receiver.engineHandlers.onSave();receiver.engineHandlers.onLoad(saved)
    tick(1,3);near(xp,.3);tick(1,3.25);near(xp,.325)
    tick(2,.1);near(xp,.335);tick(1,4);near(xp,.335)
    tick(2,.1);near(xp,.335)
end
receiver.engineHandlers.onInit();xp=0
local leveling=I.RequiemLeveling;I.RequiemLeveling=nil
tick(1,1);I.RequiemLeveling=leveling;tick(1,2);near(xp,.1)
tick(1,1000);tick(1,0/0);tick(1,-1);near(xp,.1)
print('PASS: Calm base-only family power, eligibility, single MR/weakness and no empowerment leakage')
print('PASS: timed XP FPS, replacement ordering, current-save dedup, invalid reports and no missing-API debt')
