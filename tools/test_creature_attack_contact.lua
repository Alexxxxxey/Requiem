-- Exercise the real shared victim receiver: strict physical proof, current
-- receipts, native carrier diseases and the pre-existing hound contract.
local balance=require('scripts.Requiem.balance_config')
local hound=balance.creatures.predatorTactics.attacks
local rat={enabled=true,recordId='rat_diseased',contactTtl=1,reach=32,
    contactGeometry='surfaceGap',nativeDiseaseContact=true,
    normalVariants={normal1={group='attack1',attackType=0,damage=15}}}
local forager={enabled=true,recordId='kwama forager',contactTtl=1,reach=48,
    contactGeometry='surfaceGap',nativeDiseaseContact=true,
    normalVariants={normal1={group='attack1',attackType=0,damage=15}}}
local profiles={[hound.recordId]=hound,[rat.recordId]=rat,[forager.recordId]=forager}
local previousProfiles=package.loaded['scripts.Requiem.creature_attack_profiles']
local actualProfiles=require('scripts.Requiem.creature_attack_profiles')
package.loaded['scripts.Requiem.creature_attack_profiles']={resolve=function(id,b)
    assert(b==balance,'receiver must use the caller\'s balance configuration')
    return profiles[string.lower(tostring(id))] or actualProfiles.resolve(id,b)
end}
local contacts=require('scripts.Requiem.predator_attack_contact')
local random=math.random
local nextRoll,rolls=0,0
math.random=function(low,high)
    assert(low==0 and high==9999,'match native rollDice(10000)')
    rolls=rolls+1;return nextRoll
end
local vec={};vec.__index=vec
local function v(x,y,z)return setmetatable({x=x,y=y,z=z or 0},vec)end
function vec.__sub(a,b)return v(a.x-b.x,a.y-b.y,a.z-b.z)end
function vec:length()return math.sqrt(self.x*self.x+self.y*self.y+self.z*self.z)end
local E={Corprus='corprus',ResistCommonDisease='resistcommon',WeaknessToCommonDisease='weakcommon',
    ResistBlightDisease='resistblight',WeaknessToBlightDisease='weakblight',
    ResistCorprusDisease='resistcorprus',WeaknessToCorprusDisease='weakcorprus'}
local S={Disease='disease',Blight='blight',Ability='ability',Spell='spell'}
local common={id='disease-common',name='Common disease',type=S.Disease,effects={}}
local blight={id='disease-blight',name='Blight',type=S.Blight,effects={}}
local corprus={id='disease-corprus',name='Corprus',type=S.Disease,effects={{id=E.Corprus}}}
local ability={id='ordinary-ability',name='Ability',type=S.Ability,effects={}}
local serial=0
local function scenario(recordId,victimType)
    serial=serial+1
    local s={now=5,added={},known={},effects={},messages={},hits={},chance=10,carrierSpells={common}}
    local cell={};function cell:isInSameSpace(actor)return actor.cell==self end
    s.attacker={id='source-'..serial,recordId=recordId or rat.recordId,position=v(0,0),cell=cell,kind='creature'}
    function s.attacker:isValid()return not self.invalid end
    s.victim={id='victim-'..serial,position=v(0,200),cell=cell,kind=victimType or 'npc'}
    s.victimSpells=setmetatable({add=function(_,id)
        assert(type(id)=='string','permanent disease is added by native spell ID')
        s.known[id]=true;s.added[#s.added+1]=id
    end},{__index=function(_,id)return s.known[id] end})
    s.types={Creature={objectIsInstance=function(a)return a.kind=='creature' end},
        Player={objectIsInstance=function(a)return a.kind=='player' end},
        Actor={isDead=function(a)return a.dead==true end,
            spells=function(a)return a==s.attacker and s.carrierSpells or s.victimSpells end,
            activeEffects=function(a)
                assert(a==s.victim)
                return{getEffect=function(_,id)return{magnitude=s.effects[id] or 0}end}
            end}}
    s.core={magic={EFFECT_TYPE=E,SPELL_TYPE=S},getSimulationTime=function()return s.now end,
        getGMST=function(id)
            if id=='fDiseaseXferChance' then return s.chance end
            assert(id=='sMagicContractDisease','do not invent Endurance/MR scaling')
            return 'Contracted %s.'
        end}
    s.I={Combat={ATTACK_SOURCE_TYPES={Melee='melee'},onHit=function(attack)
        if s.expectKnownBeforeHit then assert(s.known[s.expectKnownBeforeHit],'native disease precedes Combat')end
        s.hits[#s.hits+1]=attack
    end}}
    package.loaded['openmw.ui']={showMessage=function(message)
        assert(s.victim.kind=='player','NPC and creature scripts cannot require the UI')
        s.messages[#s.messages+1]=message
    end}
    s.packet={attacker=s.attacker,serial=1,time=5,variant='normal1',surfaceGap=32,hitPos=v(0,32,10)}
    if recordId==hound.recordId then s.packet.variant='normal' end
    function s.receive(changes)
        local packet={};for k,val in pairs(s.packet)do packet[k]=val end
        for k,val in pairs(changes or {})do packet[k]=val end
        return contacts.receive(s.victim,packet,s.I,s.types,s.core,balance)
    end
    contacts.load(s.victim,nil)
    return s
end

-- The original hound receives the same attack and center-distance tolerance;
-- its config does not opt into disease rolls or strict surface-gap geometry.
local s=scenario(hound.recordId)
s.types.Actor.spells=function()error('hound carrier route must remain untouched')end
assert(s.receive() and #s.hits==1)
assert(s.hits[1].damage.health==hound.normal.damage)
assert(s.hits[1].strength==balance.combat.attackModes.normalSyntheticStrength)
assert(s.hits[1].requiemOwnedCreature==true,'shared receiver distinguishes owned hits from suppressed native events')
assert(not s.receive(),'one hound receipt still admits at most one contact')
s=scenario(hound.recordId);s.victim.position=v(0,hound.reach+hound.receiverRangeTolerance+1)
assert(not s.receive(),'old hound receiver guard remains active')

-- Large targets can have distant centers while the witnessed surface is close.
for _,kind in ipairs({'player','npc','creature'})do
    s=scenario(nil,kind);s.expectKnownBeforeHit=common.id
    assert(s.receive() and #s.hits==1 and #s.added==1)
    assert(s.hits[1].type==0 and s.hits[1].damage.health==15)
    if kind=='player'then assert(s.messages[1]=='Contracted Common disease.')
    else assert(#s.messages==0)end
    local before=rolls
    assert(not s.receive() and rolls==before,'duplicate packet cannot reroll infection')
    local saved=contacts.save(s.victim,s.core,balance)
    contacts.load(s.victim,saved)
    assert(not s.receive() and rolls==before,'current-save receipts prevent disease replay')
end

for _,change in ipairs({{surfaceGap=32.001},{surfaceGap=-1},{surfaceGap=0/0},
    {surfaceGap=math.huge},{time=3},{time=6},{time=0/0},{serial=0},{serial=1.5},
    {serial=math.huge},{variant='power'},{hitPos=false}})do
    s=scenario();local before=rolls
    assert(not s.receive(change) and rolls==before and #s.added==0 and #s.hits==0,
        'rejected contact must not infect or enter Combat')
end
s=scenario();s.packet.surfaceGap=nil;assert(not s.receive(),'surface proof is mandatory')
for _,which in ipairs({'dead-target','dead-source','invalid-source','different-space','unknown-source'})do
    s=scenario();local before=rolls
    if which=='dead-target'then s.victim.dead=true
    elseif which=='dead-source'then s.attacker.dead=true
    elseif which=='invalid-source'then s.attacker.invalid=true
    elseif which=='different-space'then s.attacker.cell={}
    else s.attacker.recordId='foreign-rat'end
    assert(not s.receive() and rolls==before and #s.added==0)
end

-- Forager and rat use their own proof limits, and a clean carrier stays clean.
for _,case in ipairs({{'kwama worker',40,30},{'kwama worker diseased',40,30},
    {'kwama worker blighted',40,44},{'kwama warrior',80,65},
    {'kwama warrior blighted',80,94},{'kwama warrior shurdan',80,94}})do
    s=scenario(case[1]);s.carrierSpells={}
    assert(s.receive({surfaceGap=case[2],nativeObserved=true}))
    assert(s.hits[1].damage.health==case[3],case[1])
    s=scenario(case[1]);local before=rolls
    assert(not s.receive({surfaceGap=case[2]+.01,nativeObserved=true}) and rolls==before)
end
for id,source in pairs(balance.creatures.animalBalance.sourceProfiles)do
    if source.family=='kwamaQueen' then
        s=scenario(id);local before=rolls
        assert(not s.receive({surfaceGap=0,nativeObserved=true}) and rolls==before
            and #s.hits==0 and #s.added==0,id..': stationary queen delivered a native contact')
    end
end
s=scenario(forager.recordId);s.carrierSpells={ability}
assert(s.receive({surfaceGap=48}) and #s.added==0)
s=scenario(forager.recordId);assert(not s.receive({surfaceGap=48.001}))
s=scenario();s.carrierSpells={};local before=rolls
assert(s.receive() and rolls==before and #s.added==0)
s=scenario();rat.attacksEnabled=false;before=rolls
assert(not s.receive() and rolls==before and #s.hits==0 and #s.added==0,'flee-only profiles cannot bite')
rat.attacksEnabled=nil
s=scenario();s.known[common.id]=true;before=rolls
assert(s.receive() and rolls==before and #s.added==0,'already known disease is not rolled again')

-- The six wild sources enter the same pre-defense Combat pipeline. Their
-- received damage comes from the species or blight profile at the actual Hit.
for _,case in ipairs({{'mudcrab',16,30},{'mudcrab-diseased',16,30,common},
    {'mudcrab_hrmudcrabnest',16,30},{'scrib',32,10},{'scrib diseased',32,10,common},
    {'scrib blighted',32,15,blight},
    {'alit',48,65},{'alit_diseased',48,65,common},{'alit_blighted',48,94,blight},
    {'kagouti',64,90},{'kagouti_diseased',64,90,common},{'kagouti_blighted',64,131,blight},
    {'kagouti_mating',64,90},{'kagouti_hrk',64,105},
    {'shalk',32,25},{'shalk_diseased',32,25,common},
    {'shalk_blighted',32,36,blight},{'shalk_diseased_hram',32,15,common}}) do
    local id,reach,damage,disease=unpack(case)
    s=scenario(id)
    s.carrierSpells=disease and {disease} or {}
    local beforeContact=rolls
    assert(not s.receive({surfaceGap=reach+.01}) and #s.hits==0 and rolls==beforeContact,id)
    s.expectKnownBeforeHit=disease and disease.id
    assert(s.receive({surfaceGap=reach}),id)
    assert(#s.hits==1 and s.hits[1].damage.health==damage and s.hits[1].requiemOwnedCreature,id)
    assert(#s.added==(disease and 1 or 0) and rolls==beforeContact+#s.added,id)
    assert(not s.receive({surfaceGap=reach}) and #s.hits==1,id..' duplicate contact')
end

-- Probability follows native transfer percentage and the matching resistance.
-- 10% => integer threshold1000 on roll0..9999, without an Endurance term.
s=scenario();nextRoll=1000;assert(s.receive() and #s.added==0)
s=scenario();nextRoll=999;assert(s.receive() and s.added[1]==common.id)
s=scenario();s.effects[E.ResistCommonDisease]=50;nextRoll=500
assert(s.receive() and #s.added==0)
s=scenario();s.effects[E.ResistCommonDisease]=50;nextRoll=499
assert(s.receive() and s.added[1]==common.id)
s=scenario();s.effects[E.ResistCommonDisease]=100;nextRoll=0;before=rolls
assert(s.receive() and #s.added==0 and rolls==before)
s=scenario();s.effects[E.ResistCommonDisease]=50;s.effects[E.WeaknessToCommonDisease]=50;nextRoll=999
assert(s.receive() and s.added[1]==common.id,'weakness offsets resistance before one roll')
s=scenario();s.carrierSpells={blight};s.effects[E.ResistCommonDisease]=100;nextRoll=0
assert(s.receive() and s.added[1]==blight.id,'common resistance cannot block blight')
s=scenario();s.carrierSpells={blight};s.effects[E.ResistBlightDisease]=100
assert(s.receive() and #s.added==0)
s=scenario();s.carrierSpells={corprus};s.effects[E.ResistCommonDisease]=100
assert(s.receive() and s.added[1]==corprus.id,'Corprus effect wins over common spell type')
s=scenario();s.carrierSpells={corprus};s.effects[E.ResistCorprusDisease]=100
assert(s.receive() and #s.added==0)
s=scenario();s.carrierSpells={common,blight,ability};s.effects[E.ResistCommonDisease]=100
assert(s.receive() and #s.added==1 and s.added[1]==blight.id,'each carried disease resolves independently')

-- Receipts retain each source profile's TTL, including across current load.
s=scenario();assert(s.receive());s.now=5.6
local saved=contacts.save(s.victim,s.core,balance)
assert(saved[tostring(s.attacker.id)] and saved[tostring(s.attacker.id)].ttl==rat.contactTtl)
contacts.load(s.victim,saved);assert(not s.receive(),'rat TTL may exceed hound TTL')
s.now=6.01;assert(next(contacts.save(s.victim,s.core,balance))==nil)

math.random=random
package.loaded['scripts.Requiem.creature_attack_profiles']=previousProfiles
print('Creature attack contact/disease: PASS')
