-- Read-only audit of the real enchanting preview/commit rules. Native record
-- facts and world availability are supplied by audit_enchant_bases.py.
-- Run from the project root through tools/check_project.py --test <this file>.
local inputPath=os.getenv('REQUIEM_ENCHANT_AUDIT_BASES') or '/tmp/requiem-enchant-comparison/bases.lua'
local outputPath=os.getenv('REQUIEM_ENCHANT_AUDIT_CRAFTED') or '/tmp/requiem-enchant-comparison/crafted.json'
local input=assert(loadfile(inputPath))()
local records,effects,enchants,creatures={},{},{},{}
local function copy(value)
    if type(value)~='table' then return value end
    local out={};for key,v in pairs(value)do out[key]=copy(v)end;return out
end
local function api(kind)
    return {objectIsInstance=function(o)return o and records[o.recordId] and records[o.recordId].kind==kind end,
        record=function(o)return records[type(o)=='string' and o or o.recordId]end}
end
local types={Weapon=api('weapon'),Armor=api('armor'),Clothing=api('clothing'),
    Book=api('book'),Miscellaneous=api('misc'),Item={itemData=function(o)return o.data end},
    Creature={record=function(id)return creatures[id]end}}
types.Weapon.TYPE={ShortBladeOneHand=0,LongBladeOneHand=1,LongBladeTwoHand=2,
    BluntOneHand=3,BluntTwoClose=4,BluntTwoWide=5,SpearTwoWide=6,AxeOneHand=7,AxeTwoHand=8,
    MarksmanBow=9,MarksmanCrossbow=10,MarksmanThrown=11,Arrow=12,Bolt=13}
types.Armor.TYPE={Helmet=0,Cuirass=1,LPauldron=2,RPauldron=3,Greaves=4,Boots=5,
    LGauntlet=6,RGauntlet=7,Shield=8,LBracer=9,RBracer=10}
types.Clothing.TYPE={Pants=0,Shoes=1,Shirt=2,Belt=3,Robe=4,RGlove=5,LGlove=6,
    Skirt=7,Ring=8,Amulet=9}
package.loaded['openmw.types']=types
package.loaded['openmw.core']={magic={effects={records=effects},enchantments={records=enchants},
    RANGE={Self=0,Touch=1,Target=2},ENCHANTMENT_TYPE={CastOnUse=1,CastOnStrike=2,ConstantEffect=3}}}
package.loaded['openmw.interfaces']={}
package.loaded['openmw.storage']={globalSection=function()return{
    get=function()end,getCopy=function()end}end}
local balance=require('scripts.Requiem.balance_config')
local catalog=require('scripts.Requiem.enchantment_catalog')
local active=require('scripts.Requiem.active_item_enchanting')
local staffs=require('scripts.Requiem.staff_enchanting')
local rules=require('scripts.Requiem.enchanting_rules')
local function object(id,data)
    return{recordId=id,id='audit:'..id,data=data or {},isValid=function()return true end}
end
for _,rec in ipairs(assert(input.records))do records[rec.id]=rec end
records.__audit_gem={id='__audit_gem',kind='misc'}
local function soul(power,id)
    id=id or '__audit_soul_'..tostring(power)
    creatures[id]={id=id,name=id,soulValue=power}
    return object('__audit_gem',{soul=id})
end
local ordinaryReference=assert(balance.enchantingMvp.creation.ordinarySoulReference)
assert(type(ordinaryReference.id)=='string'and type(ordinaryReference.power)=='number'and ordinaryReference.power>0)
local nativeReference,excludedStrongerSouls=nil,0
for _,row in ipairs(assert(input.souls))do
    if row.id==ordinaryReference.id then
        assert(row.power==ordinaryReference.power and row.baseHealth>0 and row.availability~='unknown',
            'Ordinary soul reference must match an available living native creature')
        nativeReference=copy(row)
    end
    if row.power>ordinaryReference.power then excludedStrongerSouls=excludedStrongerSouls+1 end
end
assert(nativeReference,'Missing native ordinary soul reference: '..ordinaryReference.id)
local souls,soulByPower={},{}
for _,row in ipairs(assert(input.souls))do
    -- Ordinary comparison scope only. Runtime gates remain wholly inside the
    -- actual shared rules; the separate synthetic600 growth probe below must
    -- continue to pass and never enters these world-reference ranges.
    if row.power>0 and row.power<=ordinaryReference.power and row.availability~='unknown'and(row.baseHealth or 0)>0 then
        local previous=soulByPower[row.power]
        local dead=row.id:find('dead',1,true)~=nil
        local oldDead=previous and previous.id:find('dead',1,true)~=nil
        if not previous or oldDead and not dead or oldDead==dead and row.id<previous.id then
            soulByPower[row.power]={id=row.id,power=row.power,object=soul(row.power,row.id)}
        end
    end
end
for _,row in pairs(soulByPower)do souls[#souls+1]=row end
table.sort(souls,function(a,b)return a.power==b.power and a.id<b.id or a.power<b.power end)
assert(#souls>0,'Need real positive capturable souls')
-- These are public API flags of existing supported engine/custom records. The
-- ordinary custom records all expose magnitude; active/staff selectors do not.
for key,def in pairs(catalog.entries)do
    if def.policy=='learnable'then
        if active.get(key)then
            local id=active.markerEffect(key);effects[id]={id=id,hasMagnitude=false,hasDuration=false}
        else
            for _,id in ipairs(def.aliases or{})do
                effects[id]={id=id,hasMagnitude=not staffs.get(key) and key~='soul_trap',
                    hasDuration=not staffs.get(key)}
            end
        end
    end
end
local tiers={}
for _,name in ipairs({'fundamentals','experienced','expert','master'})do
    local p=balance.perks.enchanting[name]
    tiers[#tiers+1]={key=name,skill=p.minimumBaseSkill,maxSoulPower=p.maxSoulPower,
        options={maxSoulPower=p.maxSoulPower,allowDual=name=='master'}}
end
local calls=0
local function plan(rec,gem,key,options,second)
    calls=calls+1
    return rules.creationPlan(object(rec.id),gem,second and{key,second}or{key},options)
end
local function endpoint(p,rec,s)
    return{magnitude=p.magnitude,duration=p.duration,normalPower=p.normalPowerValue,
        power=p.powerValue,capacity=p.capacity,soulPower=s.power,soulId=s.id,
        baseId=rec.id,baseName=rec.name,charge=p.charge,cost=p.cost,trigger=p.trigger,
        fixed=p.activeItem==true or p.staffProfile~=nil}
end
local function less(a,b)
    if a.magnitude~=b.magnitude then return a.magnitude<b.magnitude end
    if a.duration~=b.duration then return a.duration<b.duration end
    if a.power~=b.power then return a.power<b.power end
    if a.soulPower~=b.soulPower then return a.soulPower<b.soulPower end
    return a.baseId<b.baseId
end
local function limits(bases,key,tier)
    local out={skill=tier.skill,perk=tier.key,soulCap=tier.maxSoulPower,validPairs=0}
    for _,rec in ipairs(bases)do
        for _,s in ipairs(souls)do
            if s.power<=tier.maxSoulPower then
                local p=plan(rec,s.object,key,tier.options)
                if p then
                    if not p.activeItem and not p.staffProfile then
                        assert(p.normalPowerValue>=1)
                        assert(p.magnitude>=1 or key=='soul_trap'and p.duration>=1,'Positive budget produced no gameplay strength: '..key)
                    end
                    local e=endpoint(p,rec,s);out.validPairs=out.validPairs+1
                    if not out.minimum or less(e,out.minimum)then out.minimum=e end
                    if not out.maximum or less(out.maximum,e)then out.maximum=e end
                    if not out.minimumCharge or p.charge<out.minimumCharge then out.minimumCharge=p.charge end
                    if not out.maximumCharge or p.charge>out.maximumCharge then out.maximumCharge=p.charge end
                end
            end
        end
    end
    return out
end
local keys={};for key,def in pairs(catalog.entries)do if def.policy=='learnable'then keys[#keys+1]=key end end
table.sort(keys)
local result={schemaVersion=1,source='actual scripts.Requiem.enchanting_rules.creationPlan',
    inputPath=inputPath,ordinarySoulReference={id=ordinaryReference.id,power=ordinaryReference.power,
        validatedNativeCreature=nativeReference,excludedStrongerNativeRows=excludedStrongerSouls,auditScopeOnly=true},notes={
        'Skill changes soul gates and weapon charge efficiency, not direct enchantment power.',
        'Only real eligible bases and supplied world/craft availability and souls determine reachable ranges.',
        'Ordinary Soul Reference is comparison metadata, not a runtime ceiling: stronger souls remain subject to the existing perk gates.',
        'Fixed staff/active spell payloads are profiles, never zero-strength attacks.',
        'Active apparel uses effective magic-school skill25; staff school skills/perks remain their existing separate execution inputs.',
        'A known effect archetype is assumed; source learning availability is audited separately.',
        'No NPC service, potions, temporary skill boosts, native Reflect, or duplicate stacking assumed.'},
    tiers=copy(tiers),keys={},variants={},rejectedBases={}}
for _,tier in ipairs(result.tiers)do tier.options=nil end
local eligible={}
for _,rec in ipairs(input.records)do
    local ok,reason,_,kind=rules.canEnchantItem(object(rec.id))
    if ok and rec.availability~='unknown' then
        eligible[#eligible+1]={record=rec,kind=kind}
    else result.rejectedBases[#result.rejectedBases+1]={id=rec.id,reason=ok and 'availability-unconfirmed'or reason}end
end
local counts={passive=0,weapon=0,staff=0,active=0}
for _,key in ipairs(keys)do
    local def=catalog.get(key)
    local row={key=key,nameKey=def.nameKey,ordinaryPassive=def.ordinaryPassive or false,
        aliases=copy(def.aliases),applyTo=copy(def.applyTo),variants={}}
    result.keys[#result.keys+1]=row
    local groups={}
    for _,entry in ipairs(eligible)do
        local rec,kind=entry.record,entry.kind
        if rules.effectCompatible(key,kind,rec)then
            local mode=staffs.get(key)and'staff'or active.get(key)and'active'or kind=='weapon'and'weapon'or'passive'
            local name=mode..':'..kind
            groups[name]=groups[name]or{mode=mode,kind=kind,all={},unique={}}
            local g=groups[name];g.all[#g.all+1]=rec
            local cap=rules.capacity(object(rec.id),rec,kind)
            -- Same subtype/capacity shares all single-effect creation gates;
            -- retain every real base ID separately for provenance/reachability.
            local signature=tostring(rec.type)..':'..tostring(cap)
            if not g.unique[signature]or rec.id<g.unique[signature].id then g.unique[signature]=rec end
        end
    end
    for _,groupName in ipairs({'weapon:weapon','passive:armor','passive:clothing','staff:staff','active:armor','active:clothing'})do
        local g=groups[groupName]
        if g then
            local bases={};for _,rec in pairs(g.unique)do bases[#bases+1]=rec end
            table.sort(bases,function(a,b)return a.id<b.id end)
            local v={key=key,mode=g.mode,kind=g.kind,baseCount=#g.all,representativeBaseCount=#bases,
                baseIds={},tiers={},compatibleSlots={}}
            for _,rec in ipairs(g.all)do v.baseIds[#v.baseIds+1]=rec.id end;table.sort(v.baseIds)
            if g.kind=='armor'or g.kind=='clothing'then
                for _,s in ipairs(rules.compatibleApparelSlots(key))do v.compatibleSlots[#v.compatibleSlots+1]=s.key end
            end
            for _,tier in ipairs(tiers)do
                local range=limits(bases,key,tier);v.tiers[#v.tiers+1]=range
                if range.minimum and not v.minimumSkill then v.minimumSkill=tier.skill;v.minimumPerk=tier.key;v.atMinimumSkill=copy(range)end
            end
            v.atMaximumSkill=copy(v.tiers[#v.tiers])
            v.reachable=v.minimumSkill~=nil
            if g.mode=='staff'then
                v.minimumCapacity=def.minimumCapacity;v.minimumSoulPower=def.minimumSoulPower
                v.rank=def.rank;v.spellId=def.spellId
            elseif g.mode=='active'then
                v.minimumCapacity=def.minimumCapacity;v.minimumSoulPower=def.minimumSoulPower
                local r=balance.channelItems.creation.forms[key]
                v.form=copy(r)
                for _,template in ipairs(balance.channelItems.profiles)do
                    if template.recordId==r.templateId then v.spellId=template.spellId;break end
                end
                assert(v.spellId,'Missing active form template: '..key)
            elseif g.mode=='passive'then v.scale=copy(balance.enchantingMvp.creation.passiveMagnitudeScales[key])
            elseif g.mode=='weapon'then v.scale=copy(balance.enchantingMvp.creation.weaponMagnitudeScales[key])end
            if g.mode=='staff'or g.mode=='active'then
                -- Profiles must describe a real reachable plan. A found
                -- template's charge or a synthetic600-soul profile would give
                -- fictitious reserves when the available soul ceiling is400.
                local e=v.atMaximumSkill.maximum
                if e then
                    local entry={recordId='generated:audit_'..key,enchantmentId='generated:audit_en_'..key,
                        effectKey=key,baseId=e.baseId,sourceKind=g.kind,sourceType=records[e.baseId].type,
                        charge=e.charge}
                    v.profile=assert((g.mode=='staff'and staffs.profile or active.profile)(entry))
                    v.profileScenario={skill=100,baseId=e.baseId,soulPower=e.soulPower,charge=e.charge}
                    assert(v.profile.spellId==v.spellId and v.profile.maxCharge==e.charge)
                    assert(v.profile.chargeCost==e.cost,'Profile/creation cost mismatch: '..key)
                else v.profileUnavailableReason='no-reachable-crafting-plan'end
            end
            if g.mode=='passive'or g.mode=='weapon'then
                v.noAbsolutePowerCeiling=true
                v.ordinarySoulReference=copy(balance.enchantingMvp.creation.ordinarySoulReference)
                local best
                for _,rec in ipairs(bases)do
                    if not best or rules.capacity(object(rec.id),rec,g.kind)>rules.capacity(object(best.id),best,g.kind)then best=rec end
                end
                -- Boundary probes use an actually eligible base; this is a
                -- mathematical positive-soul limit, separate from world souls.
                local zero,why=plan(best,soul(0),key,{maxSoulPower=600})
                assert(not zero and why=='zero-soul-power')
                local p=assert(plan(best,soul(0.001),key,{maxSoulPower=600}))
                v.positiveBudgetBoundary=endpoint(p,best,{id='theoretical-positive-soul',power=0.001})
                -- Counterexample only: no such new world item or captured soul
                -- is added. An unmanaged native-capacity600 recipient plus an
                -- allowed600 soul must reach raw60, above the former raw50.
                local probe=copy(best)
                probe.id='__audit_growth_'..g.mode..'_'..key
                probe.enchantCapacity=600
                records[probe.id]=probe
                local growth=assert(plan(probe,soul(600),key,{maxSoulPower=600}))
                local converted=assert((g.mode=='weapon'and rules.weaponMagnitude or rules.passiveMagnitude)(key,60))
                assert(growth.normalPowerValue==60 and growth.powerValue==60)
                assert((key=='soul_trap'and growth.duration or growth.magnitude)==converted)
                local referencePower=assert(v.atMaximumSkill.maximum.normalPower)
                v.rawGrowth60Probe={syntheticNonWorld=true,rawPower=growth.normalPowerValue,
                    value=converted,sourceCapacity=600,soulPower=600,
                    referenceRawPower=referencePower,
                    valueAtReference=assert((g.mode=='weapon'and rules.weaponMagnitude or rules.passiveMagnitude)(key,
                        referencePower))}
                local candidates={}
                for _,other in ipairs(keys)do if other~=key and not staffs.get(other)and not active.get(other)then candidates[#candidates+1]=other end end
                local maximumSoul
                for _,s in ipairs(souls)do if s.power<=tiers[#tiers].maxSoulPower then maximumSoul=s end end
                assert(maximumSoul)
                for _,other in ipairs(candidates)do
                    local dual=plan(best,maximumSoul.object,key,{maxSoulPower=600,allowDual=true},other)
                    if dual then
                        local locked,why=plan(best,maximumSoul.object,key,{maxSoulPower=600,allowDual=false},other)
                        assert(not locked and why=='dual-effect-locked')
                        v.dual={otherKey=other,multiplier=dual.dualMultiplier,normalPower=dual.normalPowerValue,
                            power=dual.effects[1].powerValue,magnitude=dual.effects[1].magnitude,
                            duration=dual.effects[1].duration,baseId=best.id,capacity=dual.capacity,
                            soulPower=maximumSoul.power,soulId=maximumSoul.id};break
                    end
                end
            end
            row.variants[#row.variants+1]=#result.variants+1
            result.variants[#result.variants+1]=v;counts[g.mode]=counts[g.mode]+1
        end
    end
    assert(#row.variants>0,'No eligible actual recipient for learnable key '..key)
end
assert(#keys==107,'Audit learnable form count changed: '..#keys)
for _,id in ipairs({'iron arrow','iron bolt','steel dart'})do
    if records[id]then
        local ok,reason=rules.canEnchantItem(object(id))
        assert(not ok and reason=='unsupported-weapon-type','Ammo/thrown must not become a recipient: '..id)
    end
end
result.counts={keys=#keys,variants=#result.variants,byMode=counts,eligibleBases=#eligible,
    providedBases=#input.records,providedSouls=#input.souls,distinctAvailableSoulPowers=#souls,creationPlanCalls=calls}
result.availableSoulPowers={}
for _,s in ipairs(souls)do result.availableSoulPowers[#result.availableSoulPowers+1]={id=s.id,power=s.power}end
result.config=copy(balance.enchantingMvp.creation)
local function json(v)
    local t=type(v)
    if t=='nil'then return'null'end
    if t=='boolean'or t=='number'then return tostring(v)end
    if t=='string'then return'"'..v:gsub('[%z\1-\31\\"]',function(c)
        local esc={['"']='\\"',['\\']='\\\\',['\n']='\\n',['\r']='\\r',['\t']='\\t'}
        return esc[c]or string.format('\\u%04x',c:byte())end)..'"'end
    assert(t=='table','Cannot export '..t)
    local n=0;for k in pairs(v)do if type(k)~='number'or k<1 or k%1~=0 then n=-1;break end;n=math.max(n,k)end
    local parts={}
    if n>=0 then for i=1,n do parts[#parts+1]=json(v[i])end;return'['..table.concat(parts,',')..']'end
    local names={};for key in pairs(v)do names[#names+1]=key end;table.sort(names)
    for _,key in ipairs(names)do parts[#parts+1]=json(key)..':'..json(v[key])end
    return'{'..table.concat(parts,',')..'}'
end
local out=assert(io.open(outputPath,'w'));out:write(json(result),'\n');out:close()
print(string.format('PASS: crafted-enchantment audit %d keys/%d variants, %d actual creation plans -> %s',#keys,#result.variants,calls,outputPath))
