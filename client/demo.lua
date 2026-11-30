-- dps_hud: the test view. Sample values in every part of the HUD, for a test server.
--
-- The HUD is empty when the player is fine, so there is nothing to look at or to place. And
-- looking at the aircraft view needs an aircraft. This fills the parts with sample values:
--
--   /hudtest foot     on foot: low health, armour, a job, a warning
--   /hudtest car      the same, with speed and fuel
--   /hudtest air      an aircraft: speed in knots, height, fuel
--   /hudtest boat     a boat: speed in knots, fuel
--   /hudtest off      takes the samples away
--
-- The layout editor turns the car view on by itself, so every part can be seen while it is
-- placed, and takes it away again after.
--
-- It only shows samples on this player's own screen. It works only while the troubleshooting
-- log is on (`setr dps:log 1`), so it cannot be used on a live city.

local OWNER <const> = 'dps_hud_test'

---@type table<string, fun()>
local VIEWS <const> = {}

local function common()
    SetSlot(OWNER, 'dial', 'health', { value = 38, max = 100, kind = 'health', glyph = 'health', lowBelow = 50 })
    SetSlot(OWNER, 'tracker', 'job', { text = 'Tow the Sultan RS to Davis lot' })
    SetSlot(OWNER, 'readout', 'pay', { label = 'Pay', value = '$180' })
    SetSlot(OWNER, 'readout', 'time', { label = 'Time', countup = 252 })
end

function VIEWS.foot()
    common()
    SetSlot(OWNER, 'dial', 'armour', { value = 60, max = 100, kind = 'armour', glyph = 'armour' })
    SetSlot(OWNER, 'warning', 'note', { text = 'Meter expired', level = 'look', glyph = 'clock' })
end

function VIEWS.car()
    common()
    SetSlot(OWNER, 'dial', 'armour', { value = 60, max = 100, kind = 'armour', glyph = 'armour' })
    SetSlot(OWNER, 'dial', 'speed', { value = 47, kind = 'speed', label = 'mph' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 17, max = 100, kind = 'fuel', lowBelow = 20 })
    SetSlot(OWNER, 'warning', 'hook', { text = 'Hook not attached', level = 'look', glyph = 'hook' })
    SetSlot(OWNER, 'warning', 'fuel', { text = 'Low fuel', level = 'now', glyph = 'fuel' })
end

function VIEWS.air()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 124, kind = 'speed', label = 'knots' })
    SetSlot(OWNER, 'dial', 'altitude', { value = 1450, kind = 'altitude', unit = 'feet' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 62, max = 100, kind = 'fuel' })
    SetSlot(OWNER, 'warning', 'gear', { text = 'Gear up', level = 'quiet', glyph = 'gear' })
end

function VIEWS.boat()
    common()
    SetSlot(OWNER, 'dial', 'armour', { value = 60, max = 100, kind = 'armour', glyph = 'armour' })
    SetSlot(OWNER, 'dial', 'speed', { value = 22, kind = 'speed', label = 'knots' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 48, max = 100, kind = 'fuel' })
    SetSlot(OWNER, 'warning', 'anchor', { text = 'Anchor down', level = 'look', glyph = 'anchor' })
end

---Shows one of the test views, or takes the samples away.
---@param view string 'foot', 'car', 'air', 'boat' or 'off'
function ShowTestView(view)
    ClearOwner(OWNER)

    local show = VIEWS[view]
    if show then show() end
end

RegisterCommand('hudtest', function(_, args)
    if GetConvarInt('dps:log', 0) ~= 1 then return end

    local view = args[1] and args[1]:lower() or 'car'
    ShowTestView(view)
    HudLog(('test view: %s'):format(VIEWS[view] and view or 'off'))
end, false)

AddEventHandler('onClientResourceStop', function(resource)
    if resource == GetCurrentResourceName() then ClearOwner(OWNER) end
end)
