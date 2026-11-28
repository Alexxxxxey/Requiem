-- Active statuses with no native ActiveSpell. Read the player's local owners
-- so the Magic window and optional HUD present the same accepted instances.
local I=require('openmw.interfaces')
local icons=require('scripts.Requiem.magic_icons')
local M={}

local function append(result,owner)
    for _,status in ipairs(owner and owner.getActiveStatuses and owner.getActiveStatuses() or {}) do
        if status.remaining>0 and status.duration and status.duration>0 then
            result[#result+1]={kind=status.kind,key=status.key,nameKey=status.nameKey,spellId=status.spellId,
                nativeId=status.nativeId,remaining=status.remaining,duration=status.duration,
                effectId=status.effectId,hiddenEffectId=status.hiddenEffectId,
                power=status.power,healthDps=status.healthDps,magickaDps=status.magickaDps,
                sourceKey=status.sourceKey,sourceName=status.sourceName,clock=status.clock,
                icon=icons.activeEffect({id=status.iconId})}
        end
    end
end

function M.collect()
    local result={}
    append(result,I.RequiemElementalControl)
    append(result,I.RequiemTargetLight)
    append(result,I.RequiemIllusionControl)
    append(result,I.RequiemPotionPriority)
    local native={}
    for _,row in ipairs(result) do
        if row.nativeId then native[row.nativeId]=true end
        if row.hiddenEffectId then native['effect:'..row.hiddenEffectId]=true end
    end
    return result,native
end

return M
