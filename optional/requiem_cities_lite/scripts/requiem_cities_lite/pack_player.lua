local core = require('openmw.core')
if not core.contentFiles.has('Requiem_Cities_Lite.omwaddon') then return {} end
local I = require('openmw.interfaces')
local types = require('openmw.types')
local self = require('openmw.self')
local nearby = require('openmw.nearby')
local util = require('openmw.util')
local ui = require('openmw.ui')
local anim = require('openmw.animation')
local input = require('openmw.input')
local ambient = require('openmw.ambient')
local cfg = require('scripts.Requiem.balance_config').packGuar
local L = core.l10n('RequiemCitiesLite')
local topic = core.contentFiles.has('Requiem_Cities_Lite_RU.omwaddon') and 'вьючный гуар' or 'pack guar'
local owned, mode, lastDanger, lastSource, elapsed = nil, nil, nil, nil, 0
local function danger()
    local threat = I.RequiemThreat
    return threat and (threat.isInCombat() or threat.isEngineCombat()) or false
end
local function update(dt)
    if not owned then return end
    elapsed = elapsed + dt
    if elapsed < cfg.updateSeconds then return end
    elapsed = 0
    local active = self.cell.isExterior and danger()
    local state = active and I.RequiemThreat.getState()
    local source = state and (state.state == 'SEARCHING' or state.state == 'COMBAT') and state.sourceId or nil
    if active ~= lastDanger or source ~= lastSource then
        lastDanger,lastSource=active,source
        core.sendGlobalEvent('RqCityPackDanger',{player=self.object,danger=active,source=source})
    end
end
local function whistleSound()
    local group = 'rqcitywhistle'
    if types.Actor.getStance(self) == types.Actor.STANCE.Nothing and anim.hasGroup(self,group) then
        I.AnimationController.playBlendedAnimation(group,{blendMask=anim.BLEND_MASK.RightArm,
            priority=anim.PRIORITY.Storm,loops=0,autoDisable=true})
    end
    ambient.playSoundFile('Sound/RequiemCitiesLite/guar_whistle.wav')
end
local function findRoad(e)
    local point
    if self.cell.isExterior and not danger() then
        -- Outside, OpenMW builds the default navigation mesh. The animal may
        -- still be in an unloaded region when we search beside the owner.
        local options = {includeFlags=nearby.NAVIGATOR_FLAGS.Walk,
            searchAreaHalfExtents=util.vector3(cfg.navSearch,cfg.navSearch,cfg.navSearch)}
        local back = self.rotation * util.vector3(0,-1,0)
        for _,angle in ipairs({0,math.pi/4,-math.pi/4,math.pi/2,-math.pi/2}) do
            local offset = util.vector3(back.x*math.cos(angle)-back.y*math.sin(angle),
                back.x*math.sin(angle)+back.y*math.cos(angle),0)*cfg.arrivalDistance
            local near = nearby.findNearestNavMeshPosition(self.position+offset,options)
            if near and (not self.cell.hasWater or near.z > self.cell.waterLevel) then
                local status = nearby.findPath(near,self.position,options)
                if status == nearby.FIND_PATH_STATUS.Success then point=near; break end
            end
        end
    end
    core.sendGlobalEvent('RqCityPackArrival',{player=self.object,point=point,danger=danger(),issued=e.issued})
end
local function init()
    owned,mode,lastDanger,lastSource,elapsed=nil,nil,nil,nil,0
    types.Player.addTopic(self,topic)
end
local function describe(actor)
    if not mode or actor ~= owned or not actor:isValid() or types.Actor.isDead(actor) then return end
    local order=self.cell.isExterior and not danger() and mode or nil
    return L('inspectPacks'),order and L(order=='follow' and 'commandWait' or 'commandFollow'),order
end
input.registerTriggerHandler('RequiemCallPackGuar',require('openmw.async'):callback(function()
    if owned and not I.UI.getMode() and not core.isWorldPaused() then
        core.sendGlobalEvent('RqCityPackCall',{player=self.object,danger=danger()})
    end
end))
return {interfaceName='RequiemPackGuar',interface={
    describe=describe,
    command=function(actor,expected)
        local _,_,order=describe(actor)
        if order and expected==order then
            core.sendGlobalEvent('RqCityPackCommand',{player=self.object,actor=actor,expected=order,
                reach=(self.position-actor.position):length(),danger=danger()})
        end
    end,
},engineHandlers={
    onInit=init,onLoad=init,onUpdate=update,
},eventHandlers={
    RqCityPackOwned=function(e)
        if owned~=e.animal then lastDanger=nil end
        owned,mode=e.animal,e.mode
    end,
    RqCityPackCargo=function(a)
        if a:isValid() and not types.Actor.isDead(a) and self.cell:isInSameSpace(a) and not I.UI.getMode() then
            I.UI.addMode('Companion',{target=a})
        end
    end,
    RqCityPackWhistleSound=whistleSound, RqCityPackFindRoad=findRoad,
    RqCityPackMessage=function(key) ui.showMessage(L(key)) end,
}}
