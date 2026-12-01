-- dps_hud: race mode.
--
-- A half dial over the vehicle's bar: engine revs round the arc, the gear in the middle, and
-- boost on a car that has a turbo. The page draws it. See web/race.css.
--
-- It is a mode the driver turns on and off:
--
--   /racemode    on or off. It can be given a key in Settings, Key Bindings, FiveM.
--
-- The choice is remembered on the player's own PC, so it is still on the next time they play.
-- It shows only while they are driving. On foot, or as a passenger, there is no dial.
--
-- A racing script can also switch the dial on for one car, whatever the driver has chosen, for
-- example for a car entered in a race:
--
--   Entity(vehicle).state:set('raceMode', true, true)
--
-- Speed and fuel stay in the bar, where they always are. The dial adds to the bar and replaces
-- nothing.

-- The mod slot the game uses for a turbo.
local TURBO <const> = 18

-- Where the driver's choice is kept on their own PC.
local KEPT_AS <const> = 'raceMode'

local chosen = GetResourceKvpInt(KEPT_AS) == 1

---@param vehicle integer
---@return boolean
local function inRaceMode(vehicle)
    return chosen or Entity(vehicle).state.raceMode == true
end

local function toggle()
    chosen = not chosen
    SetResourceKvpInt(KEPT_AS, chosen and 1 or 0)
    lib.notify({ id = 'dps_racemode', title = chosen and 'Race mode on' or 'Race mode off', type = 'inform', duration = 2000 })
end

RegisterCommand('racemode', toggle, false)
-- No key is set to begin with, so it cannot clash with a key a city already uses. A player
-- who wants one picks it in the game's key settings.
RegisterKeyMapping('racemode', 'Race mode: the rev dial on or off', 'keyboard', '')
TriggerEvent('chat:addSuggestion', '/racemode', 'Turn the rev dial on or off while you drive')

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
                -- Short enough that switching the mode on feels at once.
                Wait(250)
            end
        end

        send({ action = 'race', on = false })
    end)
end)
