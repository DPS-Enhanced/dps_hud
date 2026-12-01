-- dps_hud: race mode.
--
-- A half dial over the vehicle's bar: engine revs round the arc, the gear in the middle, and
-- boost on a car that has a turbo. The page draws it. See web/race.css.
--
-- Only a race car shows it. An ordinary car never does. A car is a race car when either:
--
--   its model is on the list below, or
--   another script has set `raceMode` on the vehicle:  Entity(vehicle).state:set('raceMode', true, true)
--
-- The second way is for a racing script, so it can switch the dial on for a car that is
-- entered in a race and off again after, without this list being touched.
--
-- Speed and fuel stay in the bar, where they always are. The dial adds to the bar and replaces
-- nothing.

---The models that always show the dial. Spawn names, lower case. Add or remove lines freely.
local RACE_CARS <const> = {
    'sultanrs',
    'elegy',
    'jester',
    'comet2',
    'banshee2',
    'kuruma',
}

-- The mod slot the game uses for a turbo.
local TURBO <const> = 18

---@type table<integer, boolean>
local isRaceModel <const> = {}
for i = 1, #RACE_CARS do isRaceModel[joaat(RACE_CARS[i])] = true end

---@param vehicle integer
---@return boolean
local function inRaceMode(vehicle)
    return isRaceModel[GetEntityModel(vehicle)] == true or Entity(vehicle).state.raceMode == true
end

local sent

---@param message table
local function send(message)
    local packed = json.encode(message)
    if packed == sent then return end
    sent = packed
    SendNUIMessage(message)
end

---A test view put a sample on the dial. Take it away, and let the real one be sent again.
AddEventHandler('dps_hud:raceAgain', function()
    sent = nil
    send({ action = 'race', on = false })
end)

-- Getting in or out of a vehicle. The loop below runs only while the player is driving a race
-- car, and ends when they get out. Nobody else pays for it.
lib.onCache('vehicle', function(vehicle)
    send({ action = 'race', on = false })
    if not vehicle then return end

    CreateThread(function()
        -- Wait for the seat to settle: the vehicle is known a moment before the seat is.
        Wait(500)

        while cache.vehicle == vehicle do
            if cache.seat == -1 and inRaceMode(vehicle) then
                -- The game counts gears from 0, which is reverse. The page shows R for less than 0.
                local gear = GetVehicleCurrentGear(vehicle)
                local message = {
                    action = 'race', on = true,
                    -- To two places, so the page is not sent a new message for every tiny change.
                    revs = math.floor(GetVehicleCurrentRpm(vehicle) * 100 + 0.5) / 100,
                    gear = gear == 0 and -1 or gear,
                }

                -- Boost is turbo pressure, and only a car with a turbo fitted has the inner arc.
                if IsToggleModOn(vehicle, TURBO) then
                    message.boost = math.floor(math.max(0.0, GetVehicleTurboPressure(vehicle)) * 20 + 0.5) / 20
                end

                send(message)
                -- Twenty times a second: a rev needle that lags looks wrong at once.
                Wait(50)
            else
                send({ action = 'race', on = false })
                Wait(1000)
            end
        end

        send({ action = 'race', on = false })
    end)
end)
