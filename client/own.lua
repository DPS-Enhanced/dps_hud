-- dps_hud: the HUD's own parts.
--
-- Health, armour and the dials of whatever you are driving. They go through the same four slots
-- as every other script: there is no private path.
--
-- The rule: the HUD is empty when the player is fine. So health and fuel are "quiet" dials.
-- They hide while they are fine and show when they cross a mark or move.

local OWN <const> = 'dps_hud'
local ALIVE <const> = 1

---Settings a server owner may want to change. Each threshold is a number here.
local settings <const> = {
    healthLowBelow = 50,
    fuelLowBelow = 20,
    -- The minimap. In a vehicle it is always on. On foot it is off.
    minimapOnFoot = false,
    -- 'mph' or 'kmh'. A boat or an aircraft always shows knots.
    roadUnit = GetConvar('dps_hud:roadUnit', 'mph'),
}

local BOAT <const>, HELI <const>, PLANE <const> = 14, 15, 16

---@param name string
---@param values table
local function set(name, values)
    SetSlot(OWN, 'dial', name, values)
end

---@param name string
local function clear(name)
    ClearSlot(OWN, 'dial', name)
end

-- The player. Twice a second is plenty for health.
CreateThread(function()
    while true do
        local ped = cache.ped
        local maxHealth = math.max(101, GetEntityMaxHealth(ped))
        local health = math.max(0, math.floor((GetEntityHealth(ped) - 100) / (maxHealth - 100) * 100 + 0.5))

        set('health', { value = health, max = 100, kind = 'health', glyph = 'health', lowBelow = settings.healthLowBelow, quiet = true })
        set('armour', { value = GetPedArmour(ped), max = 100, kind = 'armour', glyph = 'armour', quiet = true })

        Wait(500)
    end
end)

-- The vehicle. Only the driver, pilot or skipper gets the dials.
local driving = false

local function stopDriving()
    if not driving then return end
    driving = false
    clear('speed')
    clear('fuel')
    clear('altitude')
end

CreateThread(function()
    local pageKnows

    while true do
        local vehicle = cache.vehicle
        local atTheWheel = vehicle and cache.seat == -1

        -- Checked against the game every time, not against what was last asked for. Another
        -- script, or a respawn, can turn the minimap back on behind the HUD's back.
        local wantRadar = (vehicle and true or false) or settings.minimapOnFoot
        if IsRadarHidden() == wantRadar then
            DisplayRadar(wantRadar)
        end

        -- The page moves the small rings out from under the minimap while it shows.
        if wantRadar ~= pageKnows then
            pageKnows = wantRadar
            SendNUIMessage({ action = 'map', on = wantRadar })
        end

        if atTheWheel then
            driving = true

            local class = GetVehicleClass(vehicle)
            local onWaterOrAir = class == BOAT or class == HELI or class == PLANE
            local metresPerSecond = GetEntitySpeed(vehicle)

            -- The script sends a raw speed and a kind. The unit is the HUD's to pick.
            local unit = onWaterOrAir and 'knots' or (settings.roadUnit == 'kmh' and 'km/h' or 'mph')
            local factor = onWaterOrAir and 1.94384 or (settings.roadUnit == 'kmh' and 3.6 or 2.236936)
            set('speed', { value = math.floor(metresPerSecond * factor + 0.5), kind = 'speed', label = unit })

            set('fuel', { value = math.floor(GetVehicleFuelLevel(vehicle) + 0.5), max = 100, kind = 'fuel', lowBelow = settings.fuelLowBelow, quiet = true })

            if class == HELI or class == PLANE then
                set('altitude', { value = math.floor(GetEntityHeightAboveGround(vehicle) * 3.28084 + 0.5), kind = 'altitude', unit = 'feet' })
            else
                clear('altitude')
            end

            Wait(100)
        else
            stopDriving()
            Wait(400)
        end
    end
end)

-- The game's own cash, job text, area, street and vehicle name. The HUD shows what matters of
-- these itself, so the game's versions are hidden. This is the one thing that must run every
-- frame: the game only offers "hide this for one frame".
local HIDE <const> = { 1, 3, 4, 6, 7, 8, 9, 13 }

CreateThread(function()
    while true do
        for i = 1, #HIDE do
            HideHudComponentThisFrame(HIDE[i])
        end
        Wait(0)
    end
end)

-- Going down hides the HUD. It does not clear it: a job is not over because you were shot, and
-- it leaves the screen free for the medical prompts. When you get up it all comes back.
AddStateBagChangeHandler('qbx_medical:deathState', ('player:%s'):format(cache.serverId), function(_, _, value)
    SetDown(value ~= nil and value ~= ALIVE)
end)

CreateThread(function()
    Wait(1000)
    local state = LocalPlayer.state['qbx_medical:deathState']
    SetDown(state ~= nil and state ~= ALIVE)
end)

-- Switching character clears everything a script set. A new character has no job running.
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    ClearOwner()
    SetDown(false)
end)
