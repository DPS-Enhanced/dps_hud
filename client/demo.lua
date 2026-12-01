-- dps_hud: the test view. Sample values in every part of the HUD, for a test server.
--
-- The HUD is empty when the player is fine, so there is nothing to look at or to place. And
-- looking at the aircraft view needs an aircraft. This fills the parts with sample values:
--
--   /hudtest foot     on foot: low health, armour, a job, a warning
--   /hudtest body     on foot, in a bad way: hungry, thirsty, stressed, bleeding, injured
--   /hudtest states   stamina, air, and cuffed
--   /hudtest weapon   a pistol with a low clip, the crosshair, on the radio, just paid
--   /hudtest car      speed and fuel, low fuel, seatbelt off
--   /hudtest race     race mode: the rev dial, the gear, and boost
--   /hudtest air      a plane: knots, height, climb, the heading dial and the horizon
--   /hudtest heli     a helicopter holding a hover: the same, with the hover mark
--   /hudtest boat     a boat: knots, fuel, the heading dial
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

-- A test view may put sample values in the voice segment and the heading dial. These are
-- not slots, so they are remembered here and put back when the view is taken away.
local sentVoice, sentNav, sentWeapon, sentRace = false, false, false, false

---@param mode string
---@param share number
---@param talking boolean?
---@param radio boolean?
local function voice(mode, share, talking, radio)
    sentVoice = true
    SendNUIMessage({ action = 'voice', mode = mode, share = share, talking = talking == true, radio = radio == true })
end

---@param values table mode, heading, bearing, roll, pitch, hover
local function nav(values)
    sentNav = true
    values.action = 'nav'
    SendNUIMessage(values)
end

local function common()
    SetSlot(OWNER, 'dial', 'health', { value = 38, max = 100, kind = 'health', glyph = 'health', lowBelow = 50 })
    SetSlot(OWNER, 'dial', 'armour', { value = 60, max = 100, kind = 'armour', glyph = 'armour' })
    SetSlot(OWNER, 'tracker', 'job', { text = 'Tow the Sultan RS to Davis lot' })
    SetSlot(OWNER, 'readout', 'pay', { label = 'Pay', value = '$180' })
    SetSlot(OWNER, 'readout', 'time', { label = 'Time', countup = 252 })
end

function VIEWS.foot()
    common()
    SetSlot(OWNER, 'warning', 'note', { text = 'Meter expired', level = 'look', glyph = 'clock' })
end

function VIEWS.body()
    common()
    SetSlot(OWNER, 'dial', 'hunger', { value = 18, max = 100, kind = 'hunger', glyph = 'hunger', lowBelow = 25 })
    SetSlot(OWNER, 'dial', 'thirst', { value = 9, max = 100, kind = 'thirst', glyph = 'thirst', lowBelow = 25 })
    SetSlot(OWNER, 'dial', 'stress', { value = 92, max = 100, kind = 'stress', glyph = 'stress', highAbove = 85 })
    SetSlot(OWNER, 'dial', 'bleeding', { value = 50, max = 100, label = 'Bleeding', glyph = 'low', lowBelow = 100 })
    SetSlot(OWNER, 'dial', 'injured', { value = 35, max = 100, label = 'Injured', glyph = 'health', lowBelow = 100 })
end

function VIEWS.states()
    common()
    SetSlot(OWNER, 'dial', 'stamina', { value = 46, max = 100, kind = 'stamina', glyph = 'stamina', lowBelow = 25 })
    SetSlot(OWNER, 'dial', 'air', { value = 22, max = 100, kind = 'air', glyph = 'air', lowBelow = 30 })
    SetSlot(OWNER, 'dial', 'cuffed', { value = 1, max = 1, kind = 'state', label = 'Cuffed', glyph = 'cuffs' })
end

function VIEWS.weapon()
    common()
    SetSlot(OWNER, 'readout', 'money', { label = 'Cash', value = '+$180' })
    voice('Radio 3', 0.47, true, true)
    -- A pistol with a low clip, and the crosshair as it is while firing.
    sentWeapon = true
    SendNUIMessage({ action = 'weapon', name = 'Pistol', type = 'pistol', clip = 3, max = 12, left = 48 })
    SendNUIMessage({ action = 'aim', on = true, spread = 1.0 })
end

function VIEWS.race()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 131, kind = 'speed', label = 'mph' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 74, max = 100, kind = 'fuel', lowBelow = 20 })
    -- Fifth gear, pulling, with a turbo on boost.
    sentRace = true
    SendNUIMessage({
        action = 'race', on = true, revs = 0.7, gear = 5, boost = 0.65,
        -- Rear tyres worn, on the throttle, and two readings above the dial.
        tyres = { 1, 1, 0.25, 0.25 }, throttle = 0.9, brake = 0,
        -- Wheels spinning, pushed back and to the right, and two readings above the dial.
        spin = true, handbrake = false, g = { x = 0.5, y = -0.6 },
        chips = { { label = '0-60', value = '4.8 s', hot = true }, { label = '1/4 mile', value = '12.4 s' } },
    })
end

function VIEWS.car()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 47, kind = 'speed', label = 'mph' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 17, max = 100, kind = 'fuel', lowBelow = 20 })
    SetSlot(OWNER, 'warning', 'seatbelt', { text = 'Seatbelt off', level = 'look', glyph = 'belt' })
    SetSlot(OWNER, 'warning', 'fuel', { text = 'Low fuel', level = 'now', glyph = 'fuel' })
end

function VIEWS.air()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 124, kind = 'speed', label = 'knots' })
    SetSlot(OWNER, 'dial', 'altitude', { value = 1450, kind = 'altitude', unit = 'ft' })
    SetSlot(OWNER, 'dial', 'climb', { value = 600, kind = 'climb', unit = 'fpm' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 62, max = 100, kind = 'fuel' })
    SetSlot(OWNER, 'warning', 'gear', { text = 'Gear up', level = 'quiet', glyph = 'gear' })
    nav({ mode = 'air', heading = 68, bearing = 95, roll = -12, pitch = 6 })
end

function VIEWS.heli()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 2, kind = 'speed', label = 'knots' })
    SetSlot(OWNER, 'dial', 'altitude', { value = 180, kind = 'altitude', unit = 'ft agl' })
    SetSlot(OWNER, 'dial', 'climb', { value = -40, kind = 'climb', unit = 'fpm' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 71, max = 100, kind = 'fuel' })
    nav({ mode = 'air', heading = 310, bearing = 285, roll = 3, pitch = -2, hover = { right = 1.4, forward = -0.8 } })
end

function VIEWS.boat()
    common()
    SetSlot(OWNER, 'dial', 'speed', { value = 22, kind = 'speed', label = 'knots' })
    SetSlot(OWNER, 'dial', 'fuel', { value = 48, max = 100, kind = 'fuel' })
    SetSlot(OWNER, 'warning', 'anchor', { text = 'Anchor down', level = 'look', glyph = 'anchor' })
    nav({ mode = 'sea', heading = 204, bearing = 230 })
end

---Shows one of the test views, or takes the samples away.
---@param view string one of the names above, or 'off'
function ShowTestView(view)
    ClearOwner(OWNER)

    -- Put the real voice segment and heading dial back before the next view.
    if sentNav then
        sentNav = false
        SendNUIMessage({ action = 'nav', mode = 'foot' })
    end
    if sentVoice then
        sentVoice = false
        TriggerEvent('dps_hud:voiceAgain')
    end
    if sentWeapon then
        sentWeapon = false
        SendNUIMessage({ action = 'weapon' })
        SendNUIMessage({ action = 'aim', on = false, spread = 0 })
        TriggerEvent('dps_hud:weaponAgain')
    end
    if sentRace then
        sentRace = false
        TriggerEvent('dps_hud:raceAgain')
    end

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
