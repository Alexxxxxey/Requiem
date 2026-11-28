---@omw-context player npc creature
-- Same victim-local owner for every opt-in quest duel. Physical damage remains
-- in the stock Combat tail; only its final amount is bounded before _onHit.
local self=require('openmw.self')
local core=require('openmw.core')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local rules=require('scripts.Requiem.quest_duel_rules')
local cfg=require('scripts.Requiem.balance_config').questDuels
local Actor,Player=types.Actor,types.Player
local token,terminal,readyToken,startedToken=nil,false,nil,nil
local checkElapsed=0
local magicBefore=nil
local lastPartner=nil
local sealedSpells={}
local availableSent=nil
local engagedToken=nil
local ledgerBase,ledgerDamage,ledgerAge=nil,0,0
local observes=Player.objectIsInstance(self)
for _,p in pairs(cfg.profiles) do
    if tostring(self.recordId):lower()==p.opponentRecordId then observes=true;break end
end
local M={}
local function send(name,data)core.sendGlobalEvent(name,data)end
local function actorObject()return self.object or self end
local function resetLedger()ledgerBase,ledgerDamage,ledgerAge=nil,0,0 end
local function restoreSpells()
    if not next(sealedSpells) then return end
    local book=Actor.spells(self)
    for id in pairs(sealedSpells) do
        if book[id] then sealedSpells[id]=nil else book:add(id) end
    end
end
local function sealSpells()
    if Player.objectIsInstance(self) then return true end
    local book=Actor.spells(self)
    local castable=core.magic.SPELL_TYPE
    local remove={}
    for _,spell in pairs(book) do
        if spell.type==castable.Spell or spell.type==castable.Power then
            remove[#remove+1]=spell.id
        end
    end
    for _,id in ipairs(remove) do sealedSpells[id]=true;book:remove(id) end
    -- Spellbook changes may be queued by the engine. Never start native Combat
    -- until it actually exposes no selectable magical actions.
    for _,spell in pairs(book) do
        if spell.type==castable.Spell or spell.type==castable.Power then return false end
    end
    return true
end
local function magicLock(lock)
    if not Player.objectIsInstance(self) then return end
    local key=Player.CONTROL_SWITCH.Magic
    if lock and magicBefore==nil then
        magicBefore=Player.getControlSwitch(self,key)
        Player.setControlSwitch(self,key,false)
    elseif not lock and magicBefore~=nil then
        Player.setControlSwitch(self,key,magicBefore);magicBefore=nil
    end
end
local function stopCombat(partner)
    if not partner then return false end
    local interrupted=false
    if I.AI and I.AI.filterPackages then
        local active=I.AI.getActivePackage and I.AI.getActivePackage()
        interrupted=active~=nil and active.type=='Combat' and rules.id(active.target)==partner
        I.AI.filterPackages(function(p)
            return p.type~='Combat' or rules.id(p.target)~=partner
        end)
    end
    return interrupted
end
local function playerAvailable()
    if not Player.objectIsInstance(self) then return true end
    return I.UI and type(I.UI.getMode)=='function' and I.UI.getMode()==nil
        and not core.isWorldPaused()
end
local function cancelActions(stopUse)
    if I.RequiemGuard and I.RequiemGuard.lowerGuard then I.RequiemGuard.lowerGuard('duel ended',false) end
    if stopUse~=false and self.controls then self.controls.use=self.ATTACK_TYPE.NoAttack end
end
local function holdCombat(partner,stopUse)
    stopCombat(partner)
    cancelActions(stopUse)
    startedToken,engagedToken=nil,nil
end
local function confirmCombat(data)
    if Player.objectIsInstance(self) or not data.combatStarting or data.suspended
        or startedToken~=data.token or engagedToken==data.token then return end
    local package=I.AI and I.AI.getActivePackage and I.AI.getActivePackage()
    if package and package.type=='Combat' and rules.id(package.target)==data.playerId then
        engagedToken=data.token
        send('RequiemQuestDuelEngaged',{actor=actorObject(),token=data.token})
    end
end
local function sync()
    local data=rules.active(self)
    if not data then
        local peace=rules.ceasefire(self)
        if token then
            holdCombat(peace and rules.partnerId(peace,self) or lastPartner,not Player.objectIsInstance(self))
        elseif peace then
            -- Even an unchanged use setter marks the whole native controls
            -- snapshot dirty, overriding this frame's AI movement/turning.
            -- Keep the hit veto and remove only partner Combat; touch inputs
            -- again only if that partner actually became the active target.
            local interrupted=stopCombat(rules.partnerId(peace,self))
            if interrupted and not Player.objectIsInstance(self) then cancelActions() end
        end
        restoreSpells()
        magicLock(false)
        token,terminal,readyToken,startedToken,availableSent,engagedToken=nil,false,nil,nil,nil,nil
        resetLedger();return nil
    end
    lastPartner=rules.partnerId(data,self)
    if token~=data.token then
        token,terminal,readyToken,startedToken,availableSent,engagedToken=data.token,false,nil,nil,nil,nil
        resetLedger()
        if I.RequiemCastingController and I.RequiemCastingController.interrupt then
            I.RequiemCastingController.interrupt('quest duel')
        end
        Actor.clearSelectedCastable(self)
        Actor.setStance(self,Actor.STANCE.Weapon)
    end
    local available=playerAvailable()
    if Player.objectIsInstance(self) and availableSent~=available then
        availableSent=available
        send('RequiemQuestDuelAvailability',{actor=actorObject(),token=data.token,available=available})
    end
    magicLock(true)
    if data.status=='ending' then
        holdCombat(rules.partnerId(data,self));restoreSpells();return data
    end
    if (data.status=='preparing' and not data.combatStarting) or data.suspended or not available then holdCombat(lastPartner) end
    local sealed=sealSpells()
    if data.status=='preparing' and readyToken~=token then
        if not available then return data end
        if not sealed then return data end
        if not M.checkEquipment() then return data end
        readyToken=token
        send('RequiemQuestDuelReady',{actor=actorObject(),token=token})
    end
    return data
end
function M.checkEquipment(equipment)
    local data=rules.active(self);if not data then return true end
    local reason=rules.admissionReason(self,equipment)
    local abilities=I.RequiemAbilities
    if not reason and abilities and abilities.isToggleActive and abilities.isToggleActive('mystic_dodge') then reason='effects' end
    if reason then terminal=true;rules.reportViolation(self,reason);return false end
    return true
end
function M.beforeHit(attack)
    local data=sync()
    if not data then
        local peace=rules.ceasefire(self)
        if peace and attack and rules.id(attack.attacker)==rules.partnerId(peace,self) then return false end
        -- An enrolled attacker cannot use the bout as cover to hit a spectator.
        if attack and attack.successful==true and rules.active(attack.attacker) then
            rules.reportViolation(attack.attacker,'interference');return false
        end
        return true
    end
    if not attack or attack.successful~=true then return true end
    local partner=rules.partnerId(data,self)
    local source=I.Combat.ATTACK_SOURCE_TYPES
    if terminal or data.status~='active' or data.suspended or not playerAvailable() then return false end
    if rules.id(attack.attacker)~=partner or attack.weapon or attack.ammo
        or attack.sourceType~=source.Melee then
        terminal=true
        rules.reportViolation(self,'interference')
        return false
    end
    if not M.checkEquipment() then return false end
    local reason=rules.admissionReason(attack.attacker)
    if reason then
        terminal=true;rules.reportViolation(attack.attacker,reason);return false
    end
    attack.requiemQuestDuelToken=data.token
    return true
end
function M.onResolvedDamage(attack)
    local data=rules.active(self)
    if not attack or not attack.damage then return end
    if not data then
        local peace=rules.ceasefire(self)
        if peace and rules.id(attack.attacker)==rules.partnerId(peace,self) then
            attack.damage.health,attack.damage.fatigue,attack.damage.magicka=0,0,0
        end
        return
    end
    local damage=attack.damage
    if terminal or data.status~='active' or data.suspended or not playerAvailable()
        or attack.requiemQuestDuelToken~=data.token then
        damage.health,damage.fatigue,damage.magicka=0,0,0;return
    end
    local health=Actor.stats.dynamic.health(self)
    local current=math.max(0,tonumber(health.current) or 0)
    -- Native HitAction is queued. Reserve all hits at the observed Health until
    -- the engine shows a new value or two simulation updates have elapsed.
    if ledgerBase~=current then ledgerBase,ledgerDamage=current,0 end
    ledgerAge=0
    local projected=math.max(0,current-ledgerDamage)
    local p=rules.profile(data.profileId)
    local maximum=math.max(0,(tonumber(health.base) or 0)+(tonumber(health.modifier) or 0))
    local floor=math.max(cfg.minimumHealth,p.minimumHealth or 0)
    local threshold=math.max(floor,maximum*(p.surrenderHealthRatio or cfg.surrenderHealthRatio))
    local incoming=math.max(0,tonumber(damage.health) or 0)
    local admitted=math.min(incoming,math.max(0,projected-floor))
    damage.health,damage.fatigue,damage.magicka=admitted,0,0
    ledgerDamage=ledgerDamage+admitted
    if incoming>0 and projected-admitted<=threshold then
        terminal=true
        send('RequiemQuestDuelOutcome',{actor=actorObject(),token=data.token,
            outcome=rules.id(self)==data.opponentId and 'win' or 'loss',
            healthBefore=current,projectedHealth=projected-admitted})
    end
end
local function update(dt)
    if not observes then return end
    if core.isWorldPaused() then return end
    local reset=rules.pendingReset(self)
    if reset then
        local h=Actor.stats.dynamic.health(self)
        if h.current>0 then
            h.current=math.max(h.current,math.min((h.base or 0)+(h.modifier or 0),reset.health))
            send('RequiemQuestDuelResetDone',{actor=actorObject(),token=reset.token})
        end
    end
    local data=sync();if not data then return end
    confirmCombat(data)
    ledgerAge=ledgerAge+1;if ledgerAge>=cfg.damageLedgerFrames then resetLedger() end
    checkElapsed=checkElapsed+math.max(0,tonumber(dt) or 0)
    if checkElapsed>=cfg.checkIntervalSeconds then
        checkElapsed=0
        if data.status=='active' and not M.checkEquipment() then return end
    end
end
return {interfaceName='RequiemQuestDuel',interface=M,engineHandlers={
    onUpdate=update,
    onConsume=function()if rules.active(self) then terminal=true;rules.reportViolation(self,'consumable') end end,
    onInactive=function()
        if rules.active(self) then rules.reportViolation(self,'left') end
        if lastPartner then holdCombat(lastPartner,false) end
        restoreSpells()
        magicLock(false)
    end,
    onSave=function()return {token=token,terminal=terminal,magicBefore=magicBefore,sealedSpells=sealedSpells}end,
    onLoad=function(data)
        token=data and data.token;terminal=data and data.terminal==true or false
        magicBefore=data and data.magicBefore
        sealedSpells=data and data.sealedSpells or {}
        readyToken,startedToken,availableSent,engagedToken=nil,nil,nil,nil;resetLedger()
    end,
},eventHandlers={RequiemQuestDuelNotice=function(data)
    if Player.objectIsInstance(self) and type(data)=='table' and type(data.key)=='string' then
        require('openmw.ui').showMessage(core.l10n('Requiem')(data.key))
    end
end,RequiemQuestDuelCombat=function(data)
    local active=sync()
    if not active or active.token~=data.token or active.status~='preparing'
        or not active.combatStarting or active.suspended
        or rules.id(self)~=active.opponentId or rules.id(data.target)~=active.playerId then return end
    if startedToken~=active.token and I.AI and I.AI.startPackage then
        startedToken=active.token
        stopCombat(active.playerId)
        I.AI.startPackage({type='Combat',target=data.target,cancelOther=false})
    end
    confirmCombat(active)
end}}
