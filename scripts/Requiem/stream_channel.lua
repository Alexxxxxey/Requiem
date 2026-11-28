-- Maintained-provider extension: only emission timing, not input/resource ownership.
local core=require('openmw.core')
local self=require('openmw.self')
local types=require('openmw.types')
local I=require('openmw.interfaces')
local balance=require('scripts.Requiem.balance_config')
local castingStatus=require('scripts.Requiem.casting_status_rules')
local cfg=balance.destructionStreams
local ownedDelivery=require('scripts.Requiem.elemental_stream_player')
local aim=require('scripts.Requiem.elemental_projectile_aim')
local profiles=require('scripts.Requiem.spell_cast_profiles')
local M={}
local serial=0
local current
local function isStaffSource(source)
    return type(source)=='table' and source.kind=='staff'
end
function M.start(id,empowered,castSource,target)
    local staffMode=isStaffSource(castSource)
    if castingStatus.blocksMagic(self)
        or (not staffMode and castingStatus.blocksSpell(self,castSource)) then return false end
    if cfg.ownedDelivery.enabled ~= true or not cfg.spells[id] then
        print('[Requiem:ElementalStream] UNAVAILABLE | spell='..tostring(id)..' | owned delivery disabled')
        return false
    end
    serial=serial+1
    local controlPlayer=not staffMode and not target
    local enabled=controlPlayer and types.Player.getControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting)
    current={spell=id,target=target,controlPlayer=controlPlayer,token=tostring(self.id)..':'..tostring(core.getSimulationTime())..':'..serial,elapsed=0,fighting=enabled,xp=false,
        empowered=empowered==true,castSource=castSource,staffMode=staffMode}
    if controlPlayer then types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting,false) end
    current.sound=cfg.spells[id].sound
    core.sound.playSoundFile3d(current.sound,self,{loop=true,volume=cfg.sustainVolume})
    print('[Requiem:ElementalStream] START | spell='..id..' | owned ray')
    return true
end
function M.update(dt,paidDt)
    if not current then return end
    if castingStatus.blocksMagic(self)
        or (not current.staffMode and castingStatus.blocksSpell(self,current.castSource)) then M.stop('silence');return end
    if current.controlPlayer then types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting,false) end
    self.controls.use=0
    current.elapsed=current.elapsed+(current.staffMode and (paidDt or 0) or dt)
    ownedDelivery.update(dt)
    local def=cfg.spells[current.spell]
    local interval=def.tickInterval or cfg.tickInterval
    local count=math.floor((current.elapsed+1e-9)/interval)
    current.elapsed=math.max(0,current.elapsed-count*interval)
    if count<1 and not def.beam then return end
    local origin,direction,contact
    if current.target then
        local point
        origin,direction,point,contact=aim.atTarget(current.target,profiles.get(current.spell),current.empowered)
    elseif current.staffMode then origin,direction=aim.resolveStaff(def.rangeFeet or cfg.rangeFeet,
        require('scripts.Requiem.staff_profiles').byRecord(current.castSource.recordId)
            or require('scripts.Requiem.staff_profiles').bySpell(current.spell))
    elseif def.hitscan then origin,direction,contact=aim.resolveHitscan(def.rangeFeet,profiles.get(current.spell),current.empowered)
    else origin,direction,contact=aim.resolve(def.rangeFeet or cfg.rangeFeet,nil,profiles.get(current.spell),current.empowered) end
    if not origin then return end
    if def.hitscan then
        ownedDelivery.emitHitscan(current.spell,origin,direction,count,current.token,current.empowered,current.castSource,contact)
    else
        ownedDelivery.emit(current.spell,origin,direction,count,current.token,current.empowered,current.castSource,contact)
    end
end
function M.hit(data)
    if data.spellId and current and data.spellId~=current.spell then return end
    if current and cfg.spells[current.spell].transferResource and not data.transferred then return end
    if not current or data.token~=current.token or current.xp or current.staffMode then return end
    current.xp=true -- existing successful-use XP, at most once per channel, never in air.
    if I.SkillProgression then I.SkillProgression.skillUsed(cfg.spells[current.spell].school or 'destruction',{
        useType=I.SkillProgression.SKILL_USE_TYPES.Spellcast_Success}) end
end
function M.stop(reason)
    if not current then return end
    if cfg.spells[current.spell].beam then ownedDelivery.stopHitscan(current.token) end
    core.sound.stopSoundFile3d(current.sound,self)
    if ownedDelivery.resetStreams then ownedDelivery.resetStreams() else ownedDelivery.reset() end
    if current.controlPlayer then types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting,current.fighting~=false) end
    current=nil
end
function M.save()return current and current.controlPlayer and {fighting=current.fighting} or nil end
function M.reset(data)
    M.stop('reset')
    ownedDelivery.reset()
    for _,def in pairs(cfg.spells)do core.sound.stopSoundFile3d(def.sound,self)end
    if data then types.Player.setControlSwitch(self,types.Player.CONTROL_SWITCH.Fighting,data.fighting~=false) end
end
return M
