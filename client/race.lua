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

-- The button at the front of the vehicle's bar. The page sends this when it is clicked. It can
-- be clicked only while the command box is open, which is when the pointer is free.
RegisterNUICallback('race_toggle', function(_, cb)
    cb({ ok = true })
    toggle()
end)

-- ---------------------------------------------------------------------------------------------
-- The extra indicators: tyres, pedals, and the small readings above the dial
-- ---------------------------------------------------------------------------------------------

local MPH <const> = 2.236936
-- The page draws the tyres front pair then rear pair. The game numbers a car's four wheels
-- 0 to 3 for wear, and uses 0, 1, 4 and 5 for "is this tyre burst".
local WHEELS <const> = { { wear = 0, burst = 0 }, { wear = 1, burst = 1 }, { wear = 2, burst = 4 }, { wear = 3, burst = 5 } }
-- The game's controls for the throttle and the brake.
local THROTTLE <const>, BRAKE <const> = 71, 72

-- Slower than this, in metres a second, the car counts as standing still.
local STANDSTILL <const> = 0.5
-- A slide counts above this speed, in metres a second, and this angle, in degrees.
local DRIFT_ABOVE_SPEED <const>, DRIFT_ABOVE_ANGLE <const> = 8.0, 12.0
-- How long a reading stays above the dial, in milliseconds.
local SHOW_FOR <const> = 6000

-- The player's best 0 to 60, kept on their own PC, in tenths of a second. 0 means none yet.
local BEST_SPRINT <const> = 'raceBestSprint'

---One drive's worth of what the readings need to remember. Made new each time the player
---gets into a vehicle.
---@return table
local function newRun()
    return {
        -- The 0 to 60: armed at a standstill, timed from the moment the car moves.
        armed = false, startedAt = nil, sprint = nil, sprintUntil = 0, sprintBest = false,
        -- The best slide of this drive.
        driftBest = 0,
        -- The top speed of this drive, and when it was last shown.
        top = 0, topShown = 0, topUntil = 0,
        -- The quarter mile: how far the car has gone since the standstill it was armed at.
        distance = 0.0, quarter = nil, quarterUntil = 0, quarterBest = false, quarterDone = false,
        -- For G force: the car's own speed across and along, and when it was last read.
        lastAcross = nil, lastAlong = nil, lastAt = nil, gx = 0.0, gy = 0.0,
        -- Whether the "engine hot" warning is up, so it is cleared once and not every tick.
        hot = false,
    }
end

-- How long a lamp stays lit after the thing it shows has stopped, in milliseconds.
local LAMP_HOLD <const> = 900
-- The drift reading: how long a slide must last before it shows, how often its number may
-- change, and how long it stays after the slide ends. All in milliseconds.
local DRIFT_AFTER <const> = 350
local DRIFT_EVERY <const> = 300
local DRIFT_HOLD <const> = 1800

-- A quarter of a mile, in metres.
local QUARTER_MILE <const> = 402.336
-- The player's best quarter mile, kept on their own PC, in tenths of a second.
local BEST_QUARTER <const> = 'raceBestQuarter'
-- One G, in metres a second every second.
local ONE_G <const> = 9.81
-- G force is smoothed, so the dot glides and does not jump on every bump. Nearer 1 is quicker.
local G_QUICKNESS <const> = 0.35
-- The game's control for the handbrake.
local HANDBRAKE <const> = 76
-- The engine is hot above this. The game counts engine temperature in degrees.
local ENGINE_HOT_ABOVE <const> = 110.0
-- The driven wheels count as spinning when the fastest wheel turns this much quicker than the
-- car is moving, in metres a second.
local SPIN_MARGIN <const> = 3.0

---@param n number
---@param step number
---@return number rounded to the nearest step, so tiny changes do not send a new message
local function toStep(n, step) return math.floor(n / step + 0.5) * step end

---The tyres, the pedals and the readings, added to the message for the page.
---@param message table
---@param vehicle integer
---@param run table
local function addExtras(message, vehicle, run)
    local now = GetGameTimer()
    local speed = GetEntitySpeed(vehicle)
    local mph = speed * MPH

    -- Tyres: 1 is sound, toward 0 is worn, below 0 is burst.
    local tyres = {}
    for i = 1, #WHEELS do
        if IsVehicleTyreBurst(vehicle, WHEELS[i].burst, false) then
            tyres[i] = -1
        else
            -- Asked for with care: if this build of the game does not answer, the tyre counts
            -- as sound and the rest of the dial carries on.
            local ok, health = pcall(GetTyreHealth, vehicle, WHEELS[i].wear)
            tyres[i] = (ok and type(health) == 'number') and toStep(math.max(0.0, math.min(1.0, health / 1000.0)), 0.25) or 1
        end
    end
    message.tyres = tyres

    -- Pedals.
    message.throttle = toStep(GetControlNormal(0, THROTTLE), 0.1)
    message.brake = toStep(GetControlNormal(0, BRAKE), 0.1)

    -- The handbrake lamp.
    message.handbrake = IsControlPressed(0, HANDBRAKE) == true or IsControlPressed(0, HANDBRAKE) == 1

    -- The wheelspin lamp: the game's own "this car is in a burnout", or a wheel turning much
    -- quicker than the car is moving. The wheel speed is asked for with care, like tyre wear.
    local spinning = IsVehicleInBurnout(vehicle) == true or IsVehicleInBurnout(vehicle) == 1
    if not spinning and message.throttle >= 0.5 then
        for wheel = 0, 3 do
            local ok, wheelSpeed = pcall(GetVehicleWheelSpeed, vehicle, wheel)
            if ok and type(wheelSpeed) == 'number' and math.abs(wheelSpeed) > speed + SPIN_MARGIN then
                spinning = true
                break
            end
        end
    end
    -- Held: the wheels grip and slip many times a second, so the raw answer flickers. Seen in
    -- game, the lamp blinked in and out and could not be read. Once it lights it stays lit for
    -- a moment after the last slip, so it reads as one steady "you are spinning".
    if spinning then run.spinUntil = now + LAMP_HOLD end
    message.spin = now < (run.spinUntil or 0)

    -- The handbrake lamp is held the same way, so a tap still shows.
    if message.handbrake then run.handUntil = now + LAMP_HOLD end
    message.handbrake = now < (run.handUntil or 0)

    -- G force: how quickly the car's own speed across and along is changing. Across is the
    -- push in a corner. Along is the push under power or under braking.
    local own = GetEntitySpeedVector(vehicle, true)
    if run.lastAt and now > run.lastAt then
        local seconds = (now - run.lastAt) / 1000.0
        -- The driver is pushed the opposite way to the change, so both are turned round.
        local across = -((own.x - run.lastAcross) / seconds) / ONE_G
        local along = -((own.y - run.lastAlong) / seconds) / ONE_G
        run.gx = run.gx + (across - run.gx) * G_QUICKNESS
        run.gy = run.gy + (along - run.gy) * G_QUICKNESS
    end
    run.lastAcross, run.lastAlong, run.lastAt = own.x, own.y, now
    message.g = { x = toStep(run.gx, 0.1), y = toStep(run.gy, 0.1) }

    -- Engine temperature: a warning on the vehicle's bar while it runs hot. Asked for with care.
    local okTemp, temperature = pcall(GetVehicleEngineTemperature, vehicle)
    local hot = okTemp and type(temperature) == 'number' and temperature > ENGINE_HOT_ABOVE
    if hot and not run.hot then
        SetSlot('dps_hud', 'warning', 'enginehot', { text = 'Engine hot', level = 'look', glyph = 'engine' })
    elseif run.hot and not hot then
        ClearSlot('dps_hud', 'warning', 'enginehot')
    end
    run.hot = hot == true

    local chips = {}

    -- The quarter mile. It shares the standstill the 0 to 60 arms at: the distance starts
    -- from nothing there, and the time is taken when the car has covered a quarter of a mile.
    -- It keeps its own start time, because the 0 to 60 lets go of its clock at 60 and a
    -- quarter mile takes longer than that.
    if speed < STANDSTILL then
        run.distance, run.quarterDone, run.launchedAt = 0.0, false, nil
    elseif not run.quarterDone then
        run.launchedAt = run.launchedAt or now
        run.distance = run.distance + speed * ((now - (run.lastMoved or now)) / 1000.0)
        if run.distance >= QUARTER_MILE then
            local tenths = math.floor((now - run.launchedAt) / 100 + 0.5)
            local best = GetResourceKvpInt(BEST_QUARTER)
            run.quarterBest = best == 0 or tenths < best
            if run.quarterBest then SetResourceKvpInt(BEST_QUARTER, tenths) end
            run.quarter, run.quarterUntil, run.quarterDone = tenths, now + SHOW_FOR, true
        end
    end
    run.lastMoved = now

    -- 0 to 60. It arms only from a real standstill, and disarms if the car stops again first.
    if speed < STANDSTILL then
        run.armed, run.startedAt = true, nil
    elseif run.armed then
        run.startedAt = run.startedAt or now
        if mph >= 60.0 then
            local tenths = math.floor((now - run.startedAt) / 100 + 0.5)
            local best = GetResourceKvpInt(BEST_SPRINT)
            run.sprintBest = best == 0 or tenths < best
            if run.sprintBest then SetResourceKvpInt(BEST_SPRINT, tenths) end
            run.sprint, run.sprintUntil = tenths, now + SHOW_FOR
            run.armed, run.startedAt = false, nil
        end
    end
    if run.sprint and now < run.sprintUntil then
        chips[#chips + 1] = { label = '0-60', value = ('%.1f s'):format(run.sprint / 10), hot = run.sprintBest }
    end
    if run.quarter and now < run.quarterUntil then
        chips[#chips + 1] = { label = '1/4 mile', value = ('%.1f s'):format(run.quarter / 10), hot = run.quarterBest }
    end

    -- Drift: the angle between where the car points and where it is going.
    if speed > DRIFT_ABOVE_SPEED then
        local velocity = GetEntityVelocity(vehicle)
        local forward = GetEntityForwardVector(vehicle)
        local dot = (forward.x * velocity.x + forward.y * velocity.y) / math.max(0.01, math.sqrt(velocity.x * velocity.x + velocity.y * velocity.y))
        local angle = math.deg(math.acos(math.max(-1.0, math.min(1.0, dot))))

        -- Past a right angle the car is going backwards, which is not a slide.
        if angle > DRIFT_ABOVE_ANGLE and angle < 90.0 then
            run.slidingSince = run.slidingSince or now

            -- A slide has to last a moment before it counts, so a twitch of the wheel does not
            -- flash a reading up. Then the number changes a few times a second, not twenty.
            if now - run.slidingSince >= DRIFT_AFTER then
                local whole = math.floor(angle + 0.5)
                run.driftBest = math.max(run.driftBest, whole)
                if not run.driftAt or now - run.driftAt >= DRIFT_EVERY then
                    run.driftShown, run.driftAt = whole, now
                end
                run.driftUntil = now + DRIFT_HOLD
            end
        else
            run.slidingSince = nil
        end
    else
        run.slidingSince = nil
    end

    -- The drift reading stays up for a moment after the slide ends, so it can be read.
    if run.driftShown and now < (run.driftUntil or 0) then
        chips[#chips + 1] = { label = 'Drift', value = ('%d°'):format(run.driftShown) }
        chips[#chips + 1] = { label = 'Best', value = ('%d°'):format(run.driftBest) }
    end

    -- Top speed of this drive. Shown once the run is over: when the car has dropped 10 mph
    -- under a top it has not shown yet.
    if mph > run.top then run.top = mph end
    if run.top >= 60.0 and run.top - run.topShown >= 5.0 and mph < run.top - 10.0 then
        run.topShown, run.topUntil = run.top, now + SHOW_FOR
    end
    if now < run.topUntil and #chips < 3 then
        chips[#chips + 1] = { label = 'Top', value = ('%d mph'):format(math.floor(run.topShown + 0.5)) }
    end

    if #chips > 0 then message.chips = chips end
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

        local run = newRun()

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

                addExtras(message, vehicle, run)
                send(message)
                -- Twenty times a second: a rev needle that lags looks wrong at once.
                Wait(50)
            else
                send({ action = 'race', on = false })
                -- The "engine hot" warning belongs to race mode, so it goes when the mode does.
                if run.hot then
                    run.hot = false
                    ClearSlot('dps_hud', 'warning', 'enginehot')
                end
                -- Short enough that switching the mode on feels at once.
                Wait(250)
            end
        end

        send({ action = 'race', on = false })
        if run.hot then ClearSlot('dps_hud', 'warning', 'enginehot') end
    end)
end)
