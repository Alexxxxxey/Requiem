-- Actual PLAYER visual consumer with public OpenMW UI/actor APIs mocked.
-- This verifies state/layer/layout ownership, not native screen rendering.
local balance = require('scripts.Requiem.balance_config')
local original = assert(balance.illusion.blindPenalty.playerVisual)
assert(original.enabled == true and original.maxOpacity == .60
    and original.powerExponent == .5 and original.fadeInSeconds == .2
    and original.fadeOutSeconds == .2)
local effectId = balance.illusion.blindPenalty.effectId
local maxPower = balance.illusion.blindPenalty.maxPower

local function near(actual, expected)
    assert(math.abs(actual - expected) < 1e-9, tostring(actual) .. ' ~= ' .. tostring(expected))
end

local function fixture()
    local f = { magnitude = 0, paused = false, dead = false, reads = {},
        creates = 0, updates = 0, destroys = 0, textures = 0, insertions = 0,
        layers = { 'Scene', 'FadeToBlack', 'HitOverlay', 'HUD', 'Windows', 'Console' },
        elements = {}, cfg = {} }
    for key, value in pairs(original) do f.cfg[key] = value end
    balance.illusion.blindPenalty.playerVisual = f.cfg
    local actor = {}
    package.loaded['openmw.self'] = actor
    package.loaded['openmw.core'] = { isWorldPaused = function()
        if f.pauseError then error('pause unavailable') end
        return f.paused
    end }
    package.loaded['openmw.interfaces'] = { UI = { getMode = function()
        if f.modeError then error('UI unavailable') end
        return f.mode
    end } }
    package.loaded['openmw.types'] = { Actor = {
        isDead = function(value)
            assert(value == actor)
            if f.deadError then error('actor unavailable') end
            return f.dead
        end,
        activeEffects = function(value)
            assert(value == actor)
            if f.effectsError then error('effects unavailable') end
            if f.noEffects then return nil end
            return { getEffect = function(_, id)
                f.reads[#f.reads + 1] = id
                assert(id == effectId, 'never query builtin Blind')
                if f.queryError then error('effect unavailable') end
                return f.magnitude == nil and nil or { magnitude = f.magnitude }
            end }
        end,
    } }
    package.loaded['openmw.util'] = {
        vector2 = function(x, y) return { x = x, y = y } end,
        color = { rgb = function(r, g, b) return { r = r, g = g, b = b } end },
    }
    local layers = {
        indexOf = function(name)
            for index, value in ipairs(f.layers) do if value == name then return index end end
        end,
        insertBefore = function(before, name, options)
            assert(before == 'HUD' and name == 'RequiemBlindness')
            assert(options.interactive == false, 'full-screen layer must pass through all mouse input')
            assert(not f.layerOptions, 'own layer must be reused across reload/cleanup')
            f.layerOptions = options
            f.insertions = f.insertions + 1
            for index, value in ipairs(f.layers) do
                if value == before then table.insert(f.layers, index, name); return end
            end
            error('missing HUD')
        end,
    }
    package.loaded['openmw.ui'] = { layers = layers, TYPE = { Image = 'Image' },
        texture = function(def)
            assert(def.path == 'textures/Requiem/white.png')
            f.textures = f.textures + 1
            return def
        end,
        create = function(layout)
            f.creates = f.creates + 1
            if f.createError then error('create failed') end
            assert(layout.layer == 'RequiemBlindness' and layout.type == 'Image')
            local props = layout.props
            assert(props.relativeSize.x == 1 and props.relativeSize.y == 1,
                'relative viewport size must follow resize/UI scaling without pixel polling')
            assert(props.size == nil and props.propagateEvents == false)
            assert(props.color.r == 0 and props.color.g == 0 and props.color.b == 0)
            assert(layout.events == nil, 'visual must not claim keyboard/mouse handlers')
            local element = { layout = layout }
            function element:update()
                assert(not self.destroyed)
                if f.updateError then error('update failed') end
                f.updates = f.updates + 1
            end
            function element:destroy()
                assert(not self.destroyed)
                self.destroyed = true
                f.destroys = f.destroys + 1
            end
            f.elements[#f.elements + 1] = element
            f.last = element
            return element
        end,
    }
    f.script = dofile('scripts/Requiem/blindness_player.lua')
    function f:frame(dt) self.script.engineHandlers.onFrame(dt) end
    function f:alpha() return self.last and not self.last.destroyed and self.last.layout.props.alpha or 0 end
    return f
end

-- No sources means no texture/widget/layer allocation or UI update work.
local f = fixture()
for _ = 1, 120 do f:frame(1 / 60) end
assert(f.creates == 0 and f.textures == 0 and f.insertions == 0 and f.updates == 0)
f.magnitude = nil; f:frame(.2)
f.magnitude = -20; f:frame(.2)
assert(f.creates == 0)

-- Normal and Empowered use the same magnitude formula as a constant item.
f.magnitude = 20; f:frame(.1)
near(f:alpha(), .60 * math.sqrt(20 / maxPower) / 2)
f:frame(.1); near(f:alpha(), .60 * math.sqrt(20 / maxPower))
assert(f.insertions == 1 and f.layers[4] == 'RequiemBlindness' and f.layers[5] == 'HUD')
local stableUpdates = f.updates
for _ = 1, 120 do f:frame(1 / 60) end
assert(f.updates == stableUpdates and f.creates == 1 and f.textures == 1)
f.magnitude = 40; f:frame(.2); near(f:alpha(), .60 * math.sqrt(40 / maxPower))
f.magnitude = 100; f:frame(.2); near(f:alpha(), .60)
f.magnitude = 10000; f:frame(.2); near(f:alpha(), .60)
assert(f:alpha() < 1, 'even stacked extreme blindness must preserve partial world visibility')
f.magnitude = 0; f:frame(.1); near(f:alpha(), .30)
f:frame(.1); assert(f.destroys == 1 and f:alpha() == 0)
f:frame(1); assert(f.creates == 1 and f.destroys == 1)
f.magnitude = 100; f:frame(.2)
assert(f.insertions == 1 and f.textures == 1 and f.creates == 2)

-- Menus/pause suppress the visual immediately, including paused onFrame calls.
for _, mode in ipairs({ 'Inventory', 'Console', 'Dialogue', 'Interface', 'MainMenu' }) do
    f.mode = mode; f:frame(.1)
    assert(f.last.layout.props.visible == false)
    local updates = f.updates
    f:frame(10); assert(f.updates == updates)
    f.mode = nil; f:frame(0)
    assert(f.last.layout.props.visible == true); near(f:alpha(), .60)
end
f.paused = true; f:frame(.1); assert(f.last.layout.props.visible == false)
f.paused = false; f:frame(0); assert(f.last.layout.props.visible == true)
f.mode = 'Inventory'; f.magnitude = 0; f:frame(0)
assert(f.last.destroyed, 'an ended source in a menu must not reappear after closing it')
local creates = f.creates
f.magnitude = 100; f:frame(10); assert(f.creates == creates)
f.mode = nil; f:frame(.2); near(f:alpha(), .60)

-- Rendering errors and unavailable effects/actors clear rather than stick.
for _, flag in ipairs({ 'effectsError', 'queryError', 'deadError', 'noEffects', 'dead' }) do
    local one = fixture(); one.magnitude = 100; one:frame(.2)
    one[flag] = true; one:frame(.01); assert(one.last.destroyed and one:alpha() == 0, flag)
    one[flag] = false; one:frame(.2); near(one:alpha(), .60)
end
for _, value in ipairs({ 0 / 0, math.huge, -math.huge, 'invalid' }) do
    local one = fixture(); one.magnitude = 100; one:frame(.2)
    one.magnitude = value; one:frame(.1); assert(one.last.destroyed)
end
for _, flag in ipairs({ 'modeError', 'pauseError' }) do
    local one = fixture(); one.magnitude = 100; one:frame(.2)
    one[flag] = true; one:frame(.1); assert(one.last.layout.props.visible == false)
    one[flag] = false; one:frame(0); assert(one.last.layout.props.visible == true)
end
local one = fixture(); one.magnitude = 100; one.createError = true; one:frame(.2)
assert(not one.last); one.createError = false; one:frame(.2); near(one:alpha(), .60)
one.updateError = true; one.magnitude = 20; one:frame(.1); assert(one.last.destroyed)
one.updateError = false; one:frame(.2); near(one:alpha(), .60 * math.sqrt(20 / maxPower))

-- Enabled/config guards must never allow full black or keep an existing veil.
local invalid = {
    { 'enabled', false }, { 'maxOpacity', 1 }, { 'maxOpacity', math.huge },
    { 'maxOpacity', 0 }, { 'maxOpacity', -1 }, { 'powerExponent', 0 },
    { 'powerExponent', 0 / 0 }, { 'fadeInSeconds', -1 }, { 'fadeOutSeconds', math.huge },
}
for _, pair in ipairs(invalid) do
    local bad = fixture(); bad.magnitude = 100; bad:frame(.2)
    bad.cfg[pair[1]] = pair[2]; bad:frame(.1); assert(bad.last.destroyed)
end
local instant = fixture(); instant.cfg.fadeInSeconds = 0; instant.cfg.fadeOutSeconds = 0
instant.cfg.maxOpacity = .3; instant.cfg.powerExponent = 1
instant.magnitude = 20; instant:frame(0); near(instant:alpha(), .3 * 20 / maxPower)
instant.magnitude = 0; instant:frame(0); assert(instant.last.destroyed)

-- Bad/zero dt cannot advance fades or allocate an invisible widget.
for _, value in ipairs({ 0, -1, 0 / 0, math.huge, -math.huge, 'invalid', false }) do
    local zero = fixture(); zero.magnitude = 100; zero:frame(value)
    assert(zero.creates == 0 and zero:alpha() == 0)
    zero:frame(.1); near(zero:alpha(), .30)
    zero:frame(value); near(zero:alpha(), .30)
end
local zero = fixture(); zero.magnitude = 100; zero:frame(nil); assert(zero.creates == 0)

-- Loading re-derives visuals from restored effects without persistent handles,
-- source mutation or an old veil. Inactive clears synchronously as well.
local saved = fixture(); saved.magnitude = 100; saved:frame(.2)
assert(saved.script.engineHandlers.onSave == nil and saved.script.eventHandlers == nil)
saved.script.engineHandlers.onLoad({ opacity = 1, element = {} })
assert(saved.last.destroyed); saved:frame(.1); near(saved:alpha(), .30)
saved.script.engineHandlers.onInactive(); assert(saved.last.destroyed)
saved.magnitude = 0; saved:frame(.2); assert(saved.creates == 2 and saved.insertions == 1)

balance.illusion.blindPenalty.playerVisual = original
print('PASS: custom Blind PLAYER visual magnitude/fades/cap, noninteractive below-HUD relative overlay, menu/pause suppression, idle no allocation/update, failure/death/config and derived current-load cleanup')
print('UNTESTED: native OpenMW opacity, HUD readability, viewport scaling and menu/mouse rendering')
