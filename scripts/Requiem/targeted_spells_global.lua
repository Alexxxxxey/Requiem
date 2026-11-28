---@omw-context global
local types = require('openmw.types')
local core = require('openmw.core')
local I = require('openmw.interfaces')
local world = require('openmw.world')
local profiles = require('scripts.Requiem.spell_cast_profiles')
local scrollRules = require('scripts.Requiem.channel_scroll_rules')
local balance = require('scripts.Requiem.balance_config')
local debugLog = require('scripts.Requiem.debug_log')
local mobility = require('scripts.Requiem.mobility_spells')
local projectiles = require('scripts.Requiem.projectile_delivery')
local surfaceLight = require('scripts.Requiem.surface_light_global')
local healing = require('scripts.Requiem.restoration_healing')
local auraFamily = require('scripts.Requiem.restoration_aura_state')
local castingCfg = require('scripts.Requiem.balance_config').magicCasting
local nativePending = {}
-- This counter is saved independently from transient cast/ray ownership. A
-- current-save load must never reuse a timed effect's XP/source identity.
local illusionSourceSequence = 0
local illusionCrime = require('scripts.Requiem.illusion_crime_global')
local nativeTimeout = require('scripts.Requiem.balance_config').magicCasting.targeted.nativeApplicationTimeout
local function controlSnapshot(data)
    local snapshot=data.illusionControlPower
    local power=type(snapshot)=='table' and tonumber(snapshot.power)
    local duration=type(snapshot)=='table' and tonumber(snapshot.durationSeconds)
    local wardPower=type(snapshot)=='table' and tonumber(snapshot.wardPower)
    if not power or not duration or not wardPower or power~=power or duration~=duration
        or wardPower~=wardPower or power==math.huge or duration==math.huge
        or wardPower==math.huge or power<=0 or duration<=0 or wardPower<0 then return end
    return power,duration,wardPower
end
local effects = { knock = require('scripts.Requiem.knock'), mobility=mobility,
    native={apply=function(target,id,empowered,data)
        if not target or not types.Actor.objectIsInstance(target) or types.Actor.isDead(target) then
            return {result='INVALID_TARGET'}
        end
        -- The owned projectile Ward has already decided reflection. Keep one
        -- native absorption/resistance outcome, caster and existing Daedra handler.
        local before={}
        for _,entry in pairs(types.Actor.activeSpells(target)) do before[entry.activeSpellId]=true end
        types.Actor.activeSpells(target):add({id=id,caster=data.actor,effects={0},
            ignoreReflect=data.projectileWardChecked==true})
        nativePending[#nativePending+1]={target=target,id=id,data=data,before=before,elapsed=0}
        return {result='PENDING'}
    end},
}
effects['native-cure']={apply=function(target,id,empowered,data)
    if not target or not types.Actor.objectIsInstance(target) or types.Actor.isDead(target) then
        return {result='INVALID_TARGET'}
    end
    if not healing.canReceiveHealing(target) then return {result='INVALID_CATEGORY'} end
    if (target.position-data.actor.position):length()>castingCfg.touchRange then
        return {result='OUT_OF_RANGE'}
    end
    -- OpenMW's native CureCommon/Blight effect purges the corresponding
    -- permanent disease spell and active source. No synthetic disease flag,
    -- second spell-absorption roll or hostile hit is introduced.
    local ids={id}
    local panacea=balance.restorationPanacea
    if panacea and id==panacea.spellId then
        local def=scrollRules.restorationDefinition(id,data.castSource,'touch')
        if not def or def.restorationKind~='panacea' then return {result='ERROR'} end
        ids=panacea.cureSpellIds
        -- Check the complete owned combination before applying its first cure.
        -- Reuse the ordinary Touch records so poison-source cleanup sees the
        -- same cure identity; never introduce a separate disease/removal owner.
        if type(ids)~='table' or #ids~=3 then return {result='ERROR'} end
        local expected={'curecommondisease','cureblightdisease','curepoison'}
        for index,cureId in ipairs(ids)do
            local record=core.magic.spells.records[cureId]
            if not record or not record.effects or #record.effects~=1
                or record.effects[1].id~=expected[index] then return {result='ERROR'} end
        end
    end
    for _,cureId in ipairs(ids)do
        types.Actor.activeSpells(target):add({
            id=cureId,effects={0},caster=data.actor,stackable=true,
            ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true,
        })
    end
    return {result='APPLIED'}
end}
effects['healing-aura']={apply=function(target,id,empowered,data)
    if not target or not types.Actor.objectIsInstance(target) or types.Actor.isDead(target) then
        return {result='INVALID_TARGET'}
    end
    if not healing.canReceiveHealing(target) then return {result='INVALID_CATEGORY'} end
    if (target.position-data.actor.position):length()>castingCfg.touchRange then
        return {result='OUT_OF_RANGE'}
    end
    local aura=auraFamily.definition(id)
    if not aura then return {result='ERROR'} end
    if auraFamily.strongerSource(target,aura.familyStrength) then
        return {result='STRONGER_ACTIVE'}
    end
    local active=types.Actor.activeSpells(target)
    local removeIds={}
    for _,item in ipairs(auraFamily.sources(target)) do
        if item.definition.familyStrength<=aura.familyStrength and item.entry.activeSpellId then
            removeIds[#removeIds+1]=item.entry.activeSpellId
        end
    end
    for _,activeId in ipairs(removeIds) do active:remove(activeId) end
    active:add({id=id,effects={0},caster=data.actor,stackable=false,
        ignoreResistances=true,ignoreSpellAbsorption=true,ignoreReflect=true})
    target:sendEvent('RequiemHealingAuraApplied',{spellId=id,power=data.restorationPower})
    return {result='APPLIED'}
end}
effects['mental-control']={apply=function(target,id,empowered,data)
    local rules=require('scripts.Requiem.illusion_control_rules')
    local def=rules.definition(id)
    if not def then return {result='ERROR'} end
    local eligible,reason=rules.eligible(target,data.actor,def)
    if eligible and data.staffKey then
        local staff=require('scripts.Requiem.staff_profiles').byKey(data.staffKey)
        if staff and staff.animalsOnly then
            eligible=types.Creature.objectIsInstance(target)
                and types.Creature.record(target).type==types.Creature.TYPE.Creatures
            reason='ineligible-category'
        end
    end
    if not eligible then
        return {result=reason=='ineligible-category' and 'INVALID_CATEGORY' or 'INVALID_TARGET'}
    end
    if def.delivery~='projectile' and (target.position-data.actor.position):length()>castingCfg.touchRange then
        return {result='OUT_OF_RANGE'}
    end
    -- Family perks belong to the caster's local context, as with Restoration
    -- power. The release carries that frozen, rules-built snapshot.
    local power,duration,wardPower=controlSnapshot(data)
    if not power then return {result='ERROR'} end
    illusionSourceSequence=illusionSourceSequence+1
    local sourceId='requiem:illusion:'..tostring(illusionSourceSequence)
    if rules.isCrimeControl(def) then illusionCrime.begin(sourceId,data.actor,target,id) end
    target:sendEvent('RequiemIllusionControlHit',{
        attacker=data.actor,spellId=id,
        sourceId=sourceId,
        power=power,durationSeconds=duration,wardPower=wardPower,token=data.token,
        fromScroll=data.fromScroll==true,
        fromStaff=data.staffKey~=nil,
        absorptionMagicka=require('scripts.Requiem.spell_absorption').value(id,empowered,data.castSource,
            data.staffKey and require('scripts.Requiem.staff_profiles').byKey(data.staffKey)),
    })
    -- The victim owns the single absorption/MR decision and application
    -- reply. No native hostile payload or cast XP is added here.
    return {result='PENDING'}
end}

-- One-shot presentation at the actual surface hit; never apply native magic.
local function hitVfx(profile, position)
    if not position or not profile.vfxEffectId then return end
    local visual = core.magic.effects.records[profile.vfxEffectId]
    if not visual then return end
    local staticId = visual.hitStatic
    if not staticId or staticId == '' then staticId = visual.castStatic end
    if not staticId or staticId == '' then return end
    local record = types.Static.record(staticId)
    if not record or not record.model or record.model == '' then return end
    world.vfx.spawn(record.model, position, {
        particleTextureOverride = tostring(visual.particle or ''), loop = false,
    })
end

local function apply(data, projectileHit)
    local actor = data.actor
    if not actor or not actor:isValid()
        or not types.Actor.objectIsInstance(actor) then return end
    local profile = profiles.get(data.spellId)
    if profiles.releaseExecutor(profile) ~= 'targeted-direct' then return end
    local effect = effects[profile.targetEffect]
    if not effect then return end
    local empowered = data.empowered == true and profiles.empoweredDefinition(profile) ~= nil
    local target = data.target
    if target and (not target:isValid() or not actor.cell or not actor.cell:isInSameSpace(target)) then target = nil end
    local ok, result = pcall(effect.apply, target, data.spellId, empowered, data)
    if not ok then
        debugLog.print('[Requiem:TargetedSpells] ERROR | ' .. tostring(result))
        result = { result = 'ERROR' }
    end
    if debugLog.enabled() then
        debugLog.print(string.format('[Requiem:TargetedSpells] CAST | spell=%s | empowered=%s | target=%s | tier=%s | maxTier=%s | RESULT=%s',
            tostring(data.spellId), tostring(empowered), tostring(target and target.recordId or '-'),
            tostring(result.tier or '-'), tostring(result.maxTier or '-'), result.result))
    end
    -- A resisted/too-strong cast still struck the surface. VFX errors must not
    -- prevent the gameplay result/XP reply or turn an unlock into a failed cast.
    local visualOk, visualError = pcall(function()
        if not projectileHit and
            (not (profile.targetEffect=='native-cure' or profile.targetEffect=='healing-aura')
                or result.result=='APPLIED') then
            hitVfx(profile,data.hitPosition)
        end
    end)
    if not visualOk then debugLog.print('[Requiem:TargetedSpells] VFX ERROR | ' .. tostring(visualError)) end
    if result.result=='PENDING' or data.reflected==true then return end
    result.token = data.token
    actor:sendEvent('RequiemTargetedSpellResult', result)
end

local function applyArea(data,targets)
    local profile=profiles.get(data.spellId)
    if not profile or profile.delivery~='projectile' or profile.impactArea~=true
        or profile.targetEffect~='mental-control' or not controlSnapshot(data) then return 0 end
    local count=0
    for _,row in ipairs(targets) do
        -- One cast result belongs to the area release. Each victim owns its
        -- independent control/defense/source/XP lifecycle, with no payment token.
        local victimData={actor=data.actor,spellId=data.spellId,empowered=data.empowered,
            illusionControlPower=data.illusionControlPower,hitPosition=row.point,
            staffKey=data.staffKey,fromScroll=data.fromScroll}
        local ok,result=pcall(effects['mental-control'].apply,row.target,data.spellId,
            data.empowered==true,victimData)
        if ok and result and result.result=='PENDING' then count=count+1
        elseif not ok then debugLog.print('[Requiem:TargetedSpells] AREA ERROR | '..tostring(result)) end
    end
    return count
end

local function updateNative(dt)
    if core.isWorldPaused() then return end
    for i=#nativePending,1,-1 do
        local p=nativePending[i]; p.elapsed=p.elapsed+dt
        local applied=false
        if p.target:isValid() then
            for _,entry in pairs(types.Actor.activeSpells(p.target)) do
                if entry.id==p.id and not p.before[entry.activeSpellId] then applied=true;break end
            end
        end
        if applied or p.elapsed>=nativeTimeout or not p.target:isValid() then
            if p.data.reflected~=true and p.data.actor:isValid() then p.data.actor:sendEvent('RequiemTargetedSpellResult',{
                token=p.data.token,result=applied and 'APPLIED' or 'NO_EFFECT'}) end
            table.remove(nativePending,i)
        end
    end
end

local function cast(data)
    local profile=profiles.get(data.spellId)
    if profiles.releaseExecutor(profile)~='targeted-direct' then return end
    if not data.actor or not data.actor:isValid() or not types.Actor.objectIsInstance(data.actor) then return end
    if not types.Player.objectIsInstance(data.actor) and (data.staffKey or data.castSource) then return end
    -- Only the in-flight owner can create a checked/reflected continuation.
    data.projectileWardChecked=nil;data.reflected=nil
    if data.staffKey then
        local staffs=require('scripts.Requiem.staff_profiles')
        local staff=staffs.byKey(data.staffKey)
        local weapon=types.Actor.getEquipment(data.actor,types.Actor.EQUIPMENT_SLOT.CarriedRight)
        if not staff or staffs.forItem(weapon)~=staff or not staffs.hasSpell(staff,data.spellId)
            or data.castSource~=nil then return end
        data.empowered=false
        if data.illusionControlPower and staff.powerMultiplier then
            data.illusionControlPower.power=data.illusionControlPower.power*staff.powerMultiplier
            data.illusionControlPower.wardPower=data.illusionControlPower.wardPower*staff.powerMultiplier
        end
    end
    if data.castSource ~= nil then
        local source=data.castSource
        if type(source)=='table' and source.kind=='enchantedItem' then
            local item=require('scripts.Requiem.channel_item_profiles').byRecord(source.recordId)
            local payments=I.RequiemItemPayments
            if not item or item.recordId~=source.recordId or item.spellId~=data.spellId
                or item.castType~='release' or item.knockMaxTier==nil
                or profile.targetEffect~='knock' or profile.delivery=='projectile'
                or effects.knock.maxTier(data.spellId,false,source)==nil
                or not payments or type(payments.claimRelease)~='function'
                or not payments.claimRelease(data.actor,source,data.spellId) then return end
            data.empowered=false
            data.fromScroll=false
            data.fromItem=true
            data.knockMaxTier=item.knockMaxTier
        else
            local def=type(source)=='table' and scrollRules.byRecord(source.recordId)
            local payments=I.RequiemScrollPayments
            local daedraScroll=scrollRules.daedraDefinition(data.spellId,source)
                and profile.targetEffect=='native' and profile.delivery=='projectile'
            local projectileScroll=(data.spellId=='requiem_alt_burden' or daedraScroll) and profile.delivery=='projectile'
            local knockScroll=profile.targetEffect=='knock' and profile.delivery~='projectile'
                and effects.knock.maxTier(data.spellId,false,source)~=nil
            local illusionScroll=profile.targetEffect=='mental-control'
                and type(scrollRules.illusionDefinition)=='function'
                and scrollRules.illusionDefinition(data.spellId,source,
                    profile.delivery=='projectile' and 'target' or 'touch')
            local restorationScroll=scrollRules.restorationDefinition(data.spellId,source,'touch')
                and profile.delivery=='touch'
                and (profile.targetEffect=='native-cure' or profile.targetEffect=='healing-aura')
            if not (projectileScroll or knockScroll or restorationScroll or illusionScroll) or not def or def.castType~='release'
                or def.recordId~=source.recordId or def.spellId~=data.spellId
                or source.kind~='scroll' or not payments
                or type(payments.claimRelease)~='function'
                or not payments.claimRelease(data.actor,source,data.spellId) then return end
            -- Claiming the exact receipt precedes transport/application and rejects
            -- duplicate casts. Knock resolves its ceiling from this catalog record;
            -- numeric event fields have no authority. Failed hits stay spent.
            data.empowered=false
            data.fromScroll=(illusionScroll~=nil and illusionScroll~=false) or daedraScroll~=nil and daedraScroll~=false
            if illusionScroll then
                -- Only the local perk-ownership bit is a caster snapshot. Power,
                -- duration, Ward and XP are reconstructed from the authenticated
                -- central record and common virtual school skill.
                local snapshot=data.illusionControlPower
                data.illusionControlPower=require('scripts.Requiem.illusion_control_rules').preview(
                    data.actor,data.spellId,false,
                    type(snapshot)=='table' and snapshot.familyPerkAvailable==true,source)
            end
            data.knockMaxTier=knockScroll and def.knockMaxTier or nil
        end
    else
        data.fromScroll=false
        data.fromItem=false
        data.empowered=data.empowered==true and profiles.empoweredDefinition(profile)~=nil
    end
    if profile.targetEffect=='surface-light' then
        local ok,launched=pcall(surfaceLight.launch,data)
        if not ok then debugLog.print('[Requiem:SurfaceLight] LAUNCH_FAILED | '..tostring(launched)) end
        data.actor:sendEvent('RequiemTargetedSpellResult',{
            token=data.token,result=ok and launched and 'APPLIED' or 'ERROR'})
    elseif profile.delivery=='projectile' then
        if profile.targetEffect=='mental-control' and not controlSnapshot(data) then
            data.actor:sendEvent('RequiemTargetedSpellResult',{token=data.token,result='ERROR'})
            return
        end
        projectiles.launch(data)
    else apply(data) end
end
return {
    eventHandlers={
        RequiemTargetedSpellCast=cast,
        RequiemSurfaceLightPosition=surfaceLight.position,
        RequiemTargetedProjectileWardResult=function(data)
            if data.spellId=='requiem_alt_light_target' then surfaceLight.wardResult(data)
            else projectiles.wardResult(data,apply) end
        end,
        RequiemTargetedAreaTargets=function(data)projectiles.areaResponse(data,applyArea)end,
        RequiemIllusionCrimeWitness=illusionCrime.witness,
        RequiemIllusionCrimeConfirmed=illusionCrime.confirm,
        MagExp_ProjectileCollision=function(data)projectiles.collision(data,apply)end,
        MagExp_ProjectileExpired=projectiles.expired,
    },
    engineHandlers={
        onUpdate=function(dt)projectiles.update(dt);mobility.update(dt);updateNative(dt);illusionCrime.update(dt);surfaceLight.update(dt)end,
        onSave=function()return {illusionSourceSequence=illusionSourceSequence,illusionCrime=illusionCrime.save(),
            surfaceLights=surfaceLight.save()}end,
        onLoad=function(saved)
            projectiles.reset();mobility.reset();nativePending={}
            surfaceLight.load(saved and saved.surfaceLights)
            illusionCrime.load(saved and saved.illusionCrime)
            illusionSourceSequence=math.max(0,math.floor(tonumber(saved and saved.illusionSourceSequence) or 0))
        end,
    },
}
