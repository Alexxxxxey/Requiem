-- Cosmetics only. The inventory and magic windows remain the owners of the pins.
local self = require('openmw.self')
local types = require('openmw.types')
local I = require('openmw.interfaces')
local anim = require('openmw.animation')
local vfs = require('openmw.vfs')
local stats = require('scripts.Requiem.equipment_stats')
local Actor, W = types.Actor, types.Weapon.TYPE
local M = {}
local mounts = {
    [W.ShortBladeOneHand]={'dagger','RqFavoriteDagger'},
    [W.LongBladeOneHand]={'sword','RqFavoriteSword'},
    [W.LongBladeTwoHand]={'sword','Bip01 LongBladeTwoClose'},
    [W.AxeOneHand]={'axe','RqFavoriteAxe'}, [W.AxeTwoHand]={'axe','Bip01 AxeTwoClose'},
    [W.BluntOneHand]={'mace','RqFavoriteMace'}, [W.BluntTwoClose]={'hammer','Bip01 BluntTwoClose'},
    [W.BluntTwoWide]={'staff','Bip01 BluntTwoWide'}, [W.SpearTwoWide]={'spear','Bip01 SpearTwoWide'},
    [W.MarksmanThrown]={'thrown','Bip01 MarksmanThrown'},
    [W.MarksmanBow]={'bow','Bip01 MarksmanBow'}, [W.MarksmanCrossbow]={'crossbow','Bip01 MarksmanCrossbow'},
}
local shieldMount = {'shield','RqFavoriteShield'}
local clubMount = {'club','RqFavoriteClub'}
local shortSwordMount = mounts[W.LongBladeOneHand]
local byRecord = {}
local chosen, shown = {}, {}
local function mountFor(item)
    if not item then return end
    if types.Armor.objectIsInstance(item) then
        if types.Armor.record(item).type == types.Armor.TYPE.Shield then return shieldMount end
    elseif types.Weapon.objectIsInstance(item) then
        local kind = types.Weapon.record(item).type
        if kind ~= W.BluntOneHand and kind ~= W.ShortBladeOneHand then return mounts[kind] end
        local id = item.recordId
        if not byRecord[id] then
            local profile = stats.getWeaponStats(item)
            profile = profile and profile.handlingProfile
            byRecord[id] = profile == 'club1H' and clubMount or
                (profile == 'shortsword1H' or profile == 'wakizashi1H') and shortSwordMount or mounts[kind]
        end
        return byRecord[id]
    end
end

function M.scan()
    chosen = {}
    local inventory, magic = I.RequiemInventoryWindow, I.RequiemMagicWindow
    local pins = inventory and inventory.getPinned() or {}
    local enchanted = magic and magic.getPinned().magicItems or {}
    if not next(pins) and not next(enchanted) then return end
    local favorites = I.RequiemFavorites
    for _,kind in ipairs({types.Weapon, types.Armor}) do
        for _,item in ipairs(Actor.inventory(self):getAll(kind)) do
            local id = item.id
            if not pins[id] and not enchanted[id] and favorites and favorites.sourceItemId then
                id = favorites.sourceItemId(id)
            end
            if pins[id] or enchanted[id] then
                local mount = mountFor(item)
                if mount and (not chosen[mount[1]] or id < chosen[mount[1]].id) then
                    local model = kind.record(item).model
                    if model and model ~= '' then
                        if kind == types.Weapon then
                            local sheath = model:lower():gsub('%.nif$', '_sh.nif')
                            if sheath ~= model:lower() and vfs.fileExists(sheath) then model = sheath end
                        end
                        chosen[mount[1]] = {id=id, item=item, model=model, bone=mount[2]}
                    end
                end
            end
        end
    end
end

local function remove(family)
    anim.removeVfx(self,'RequiemFavorite_'..family)
    shown[family] = nil
end

function M.clear()
    -- A save can restore persistent actor effects before this controller starts.
    for _,mount in pairs(mounts) do remove(mount[1]) end
    remove('shield')
    remove('club')
end

function M.display(right, left, movingShield)
    local weapon, armor = mountFor(right), mountFor(left)
    local function visible(family, entry)
        return entry and (not weapon or family ~= weapon[1]) and (not armor or family ~= armor[1])
            and not (movingShield and family == 'shield') and entry.item:isValid()
            and entry.item.count > 0 and entry.item.parentContainer == self.object
    end
    for family,entry in pairs(shown) do
        local target = chosen[family]
        if not visible(family,target) or target.model ~= entry.model or target.bone ~= entry.bone then remove(family) end
    end
    for family,entry in pairs(chosen) do
        if not shown[family] and visible(family,entry) and anim.hasBone(self,entry.bone) then
            anim.addVfx(self,entry.model,{boneName=entry.bone,loop=true,
                useAmbientLight=false,vfxId='RequiemFavorite_'..family})
            shown[family] = entry
        end
    end
end
return M
