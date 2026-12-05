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
    -- The minimap stays on, on foot and in a vehicle. Set this to false for a vehicle only.
    minimapOnFoot = true,
    -- 'mph' or 'kmh'. A boat or an aircraft always shows knots.
    roadUnit = GetConvar('dps_hud:roadUnit', 'mph'),
    -- 'block' is the vehicle's bar: a joined strip with speed as its end block. 'ring' is the
    -- older small round speedometer. 'number' is the older large plain number.
    speedStyle = 'block',
    -- How far out the minimap looks. A bigger number shows more of the map around you.
    -- A little further out on foot than in a vehicle.
    radarZoomOnFoot = 1200,
    radarZoomInVehicle = 1100,
}

-- How far the big map in the pause menu can zoom, at each of its five steps. Set once. The
-- first number of each row is the zoom. These suit a postal map, where the codes must stay
-- readable when zoomed in.
local MAP_ZOOM_STEPS <const> = { 0.96, 1.6, 8.6, 12.3, 22.3 }

CreateThread(function()
    for step = 1, #MAP_ZOOM_STEPS do
        SetMapZoomDataLevel(step - 1, MAP_ZOOM_STEPS[step], 0.9, 0.08, 0.0, 0.0)
    end
end)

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

        -- Health is always on the strip. Armour is on it while there is any, and leaves when
        -- it is gone. Their fill is the level, so a full segment says "fine" at a glance.
        set('health', { value = health, max = 100, kind = 'health', glyph = 'health', lowBelow = settings.healthLowBelow })

        local armour = GetPedArmour(ped)
        if armour > 0 then
            set('armour', { value = armour, max = 100, kind = 'armour', glyph = 'armour' })
        else
            clear('armour')
        end

        Wait(500)
    end
end)

-- The vehicle. Only the driver, pilot or skipper gets the dials.
local driving = false

-- What the page was last told about the heading arc, so it is only told again on a change.
local navSent

local function stopDriving()
    if not driving then return end
    driving = false
    clear('speed')
    clear('fuel')
    clear('altitude')
    clear('climb')
    clear('depth')
    ClearSlot(OWN, 'warning', 'engine')
    ClearSlot(OWN, 'warning', 'toolow')

    -- The heading arc goes with the vehicle.
    navSent = nil
    SendNUIMessage({ action = 'nav', mode = 'foot' })
end

-- The game counts engine health from 1000, perfect, down. Below the first mark the engine is
-- hurt. Below the second it is about to stop.
local ENGINE_HURT_BELOW <const> = 400.0
local ENGINE_DYING_BELOW <const> = 150.0

-- "Too low" in a plane: this close to the ground, in metres, while sinking this fast, in
-- metres a second. A normal approach to land sinks far slower, so it does not set it off.
local TOO_LOW_UNDER <const> = 120.0
local TOO_LOW_SINKING <const> = -10.0

local METRES_TO_FEET <const> = 3.28084
local METRES_A_SECOND_TO_FEET_A_MINUTE <const> = 196.85
-- A helicopter slower than this, in metres a second, is treated as trying to hover.
local HOVER_BELOW <const> = 5.0

---The compass bearing from one place to another: 0 is north, 90 is east.
---@param from vector3
---@param to vector3
---@return integer degrees
local function bearingTo(from, to)
    return math.floor(math.deg(math.atan(to.x - from.x, to.y - from.y)) + 0.5) % 360
end

---Tells the page about the heading arc: the half moon over the speed and fuel that a boat or
---an aircraft gets. Which way the nose points, where the waypoint is, and for an aircraft how
---it is banked and pitched, or how it is drifting if it is a helicopter trying to hover.
---Sent only when something the page draws has changed.
---@param vehicle integer
---@param class integer the vehicle's class
---@param metresPerSecond number
local function sendNav(vehicle, class, metresPerSecond)
    local flying = class == HELI or class == PLANE
    local coords = GetEntityCoords(vehicle)

    -- The game's heading runs the other way round to a compass.
    local heading = math.floor(360.0 - GetEntityHeading(vehicle) + 0.5) % 360

    local bearing
    if IsWaypointActive() then
        local blip = GetFirstBlipInfoId(8)
        if DoesBlipExist(blip) then bearing = bearingTo(coords, GetBlipInfoIdCoord(blip)) end
    end

    local message = { action = 'nav', mode = flying and 'air' or 'sea', heading = heading, bearing = bearing }

    if class == HELI and metresPerSecond < HOVER_BELOW then
        -- How fast it is sliding, as the helicopter sees it: to its right, and forward.
        local slide = GetEntitySpeedVector(vehicle, true)
        message.hover = { right = math.floor(slide.x * 10 + 0.5) / 10, forward = math.floor(slide.y * 10 + 0.5) / 10 }
    elseif flying then
        message.roll = math.floor(GetEntityRoll(vehicle) + 0.5)
        message.pitch = math.floor(GetEntityPitch(vehicle) + 0.5)
    end

    local packed = json.encode(message)
    if packed ~= navSent then
        navSent = packed
        SendNUIMessage(message)
    end
end

local BICYCLE <const> = 13
local WIDE <const> = 16 / 9

-- The round minimap in the top left corner. Each layer is { x, y, width, height } as the game
-- takes them, measured from the bottom left of the safe zone.
-- The ring is where the page draws its ring and the N: left and top are the gap from the safe
-- zone's corner, size is the ring's width, all as a share of the screen's height.
--
-- These are a first setting and have not been checked in game yet. They are in one place so
-- they can be tuned by looking.
local ROUND <const> = {
    -- The game hangs the map from the bottom of the safe zone, and ps-hud does the same. The
    -- three layers below are ps-hud's bottom-anchored numbers, resized, then slid up to the
    -- top corner.
    --
    -- drop is how far below the top of the safe zone the layers' base line sits, as a share of
    -- the screen's height. The ring is measured from the top of the safe zone and the map from
    -- the bottom, so the slide up is worked out from the player's own safe zone each time.
    -- With a fixed slide the map and the ring drifted apart when that setting changed. Seen in
    -- game.
    drop = 0.288,
    --
    -- Fitted in game with live tuning (server/tune.lua) on a 2560x1440 screen, until the map
    -- filled the ring on all four sides. What each layer turned out to be on Enhanced:
    --   map   the icons and the player's arrow. Changing its height stretches the icons and
    --         does not change the circle.
    --   mask  the round cut-out.
    --   blur  the window the map's tiles show through. Its width and height ARE the circle's
    --         width and height. Moving it off screen takes the whole map away.
    map  = { -0.0099, -0.024, 0.141, 0.2025 },
    mask = {  0.1574,  0.000, 0.051, 0.157 },
    blur = {  0.0004,  0.0203, 0.19225, 0.299 },
    -- Placed by hand in game by the owner with /hudring, on a 2560x1440 screen.
    ringLeft = 0.0113,
    ringTop = 0.0437,
    ringSize = 0.205,
}

---Where the minimap is drawn, as parts of the screen from 0 to 1. Worked out from what the
---game reports, so it is right on any screen: 1080p, 1440p, 4K or an ultrawide.
---The map sits in the top left corner. See placeMinimap.
---@return number left, number top, number width, number height
local function minimapBox()
    local aspect = GetAspectRatio(false)
    -- The player's safe-zone setting pulls the game's HUD in from the edges by this much.
    local margin = (1.0 - GetSafeZoneSize()) * 0.5

    local left = margin
    -- On a screen wider than 16:9 the game keeps its HUD inside the middle 16:9 of the screen.
    if aspect > WIDE + 0.01 then
        local band = WIDE / aspect
        left = (1.0 - band) / 2 + margin * band
    end

    -- The round map is as wide as it is tall. Its size is a share of the screen's height.
    -- The last two are the safe area's own side and top gaps. Every part of the HUD keeps
    -- inside them, on both sides, so the whole HUD moves with the screen and its settings.
    -- An admin can move the map and its ring together. See client/layout.lua.
    local moved = Layout.map
    return left + (ROUND.ringLeft + moved.x) / aspect, margin + ROUND.ringTop + moved.y, ROUND.ringSize / aspect, ROUND.ringSize, left, margin
end

---Makes the game's minimap round and moves it to the top left corner. The game anchors it
---bottom left and draws it as a rectangle.
---
---The map, its mask and its blur are three layers and move together. The round shape comes
---from a small texture that replaces the game's rectangular mask. The game then needs a
---moment in big-map mode to redraw.
---
---The round mask texture and the sizes are from ps-hud by Project Sloth (GPL-3.0).
local function placeMinimap()
    RequestStreamedTextureDict('circlemap', false)

    local waited = 0
    while not HasStreamedTextureDictLoaded('circlemap') and waited < 2000 do
        Wait(50)
        waited += 50
    end

    if HasStreamedTextureDictLoaded('circlemap') then
        SetMinimapClipType(1)
        -- Only the map's own mask. ps-hud also replaces 'radarmask1g', the blur layer's mask.
        -- That texture does not exist on Enhanced and asking for it is an error.
        AddReplaceTexture('platform:/textures/graphics', 'radarmasksm', 'circlemap', 'radarmasksm')
    else
        HudLog('the round map texture did not load: the map stays rectangular', 'warn')
    end

    -- Anchored to the bottom left, as the game and ps-hud do, then slid up. A smaller number
    -- is higher on the screen.
    local margin = (1.0 - GetSafeZoneSize()) * 0.5
    local lift = 1.0 - 2 * margin - ROUND.drop
    local m, k, b = ROUND.map, ROUND.mask, ROUND.blur
    -- An admin's move of the map, as the game takes it: across as a share of the screen's
    -- width, down as a share of its height.
    local across, down = Layout.map.x / GetAspectRatio(false), Layout.map.y
    SetMinimapComponentPosition('minimap', 'L', 'B', m[1] + across, m[2] - lift + down, m[3], m[4])
    SetMinimapComponentPosition('minimap_mask', 'L', 'B', k[1] + across, k[2] - lift + down, k[3], k[4])
    SetMinimapComponentPosition('minimap_blur', 'L', 'B', b[1] + across, b[2] - lift + down, b[3], b[4])

    SetRadarBigmapEnabled(true, false)
    Wait(50)
    SetRadarBigmapEnabled(false, false)

    HudLog('minimap set round, top left')
end

---@param n number
---@return number rounded to four places, so a tiny wobble does not send a new message
local function round4(n)
    return math.floor(n * 10000 + 0.5) / 10000
end

-- The game's own north marker is hidden. The page draws an N on the ring.
SetBlipAlpha(GetNorthRadarBlip(), 0)

local mapShown = false

-- North. The map turns with the camera, so the N travels round the ring. Looked at ten times a
-- second while the map shows, and sent only when it has moved by two degrees or more.
CreateThread(function()
    local sent

    while true do
        if mapShown then
            local degrees = math.floor(GetGameplayCamRot(2).z + 0.5) % 360
            if not sent or math.abs(degrees - sent) >= 2 then
                sent = degrees
                SendNUIMessage({ action = 'north', degrees = degrees })
            end
            Wait(100)
        else
            sent = nil
            Wait(500)
        end
    end
end)

---The postal code here, from dps_core. The HUD holds no postal data itself.
---@return string? postal
local function postalHere()
    if GetResourceState('dps_core') ~= 'started' then return nil end

    local ok, code = pcall(function()
        return exports.dps_core:GetPostal()
    end)

    return ok and code and tostring(code) or nil
end

-- The street, the area and the postal code under the map. Looked at once a second while the
-- map shows, and sent only when one of them changed.
CreateThread(function()
    local sent

    while true do
        if mapShown then
            local coords = GetEntityCoords(cache.ped)
            local street = GetStreetNameFromHashKey((GetStreetNameAtCoord(coords.x, coords.y, coords.z)))
            local area = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
            local postal = postalHere()

            local packed = ('%s|%s|%s'):format(street, area, postal)
            if packed ~= sent then
                sent = packed
                SendNUIMessage({ action = 'place', street = street, area = area, postal = postal })
            end
        else
            sent = nil
        end

        Wait(1000)
    end
end)

-- Live tuning, for a test server. The server sends new numbers for the map's place and size
-- and the map moves at once. See server/tune.lua. It only ever arrives while the server has
-- the troubleshooting log on.
local retune = false

---@param value any
---@return boolean
local function isNumber(value)
    return type(value) == 'number' and value == value and value > -5 and value < 5
end

RegisterNetEvent('dps_hud:tune', function(data)
    if type(data) ~= 'table' then return end

    for _, name in ipairs({ 'drop', 'ringLeft', 'ringTop', 'ringSize' }) do
        if isNumber(data[name]) then ROUND[name] = data[name] end
    end

    for _, name in ipairs({ 'map', 'mask', 'blur' }) do
        local four = data[name]
        if type(four) == 'table' and isNumber(four[1]) and isNumber(four[2]) and isNumber(four[3]) and isNumber(four[4]) then
            ROUND[name] = { four[1], four[2], four[3], four[4] }
        end
    end

    retune = true
    HudLog(('tuned: drop %.4f map %.4f %.4f %.4f %.4f mask %.4f %.4f %.4f %.4f blur %.4f %.4f %.4f %.4f'):format(
        ROUND.drop, ROUND.map[1], ROUND.map[2], ROUND.map[3], ROUND.map[4],
        ROUND.mask[1], ROUND.mask[2], ROUND.mask[3], ROUND.mask[4],
        ROUND.blur[1], ROUND.blur[2], ROUND.blur[3], ROUND.blur[4]))
end)

-- /hudring: move the ring by hand, for a test server. The ring is nudged with the arrow keys
-- until it sits on the map, and the numbers are written to the log so they can be made the
-- default. Like live tuning, it works only while the troubleshooting log is on.
--
-- It does not take the keyboard or the mouse. The keys are read through the game, so the
-- player stays in control the whole time and cannot be trapped by it.
local UP <const>, DOWN <const>, LEFT <const>, RIGHT <const> = 172, 173, 174, 175
local BIGGER <const>, SMALLER <const> = 10, 11          -- Page Up, Page Down
local FASTER <const>, SAVE <const>, CANCEL <const> = 21, 191, 177   -- Shift, Enter, Backspace
local RING_KEYS <const> = { UP, DOWN, LEFT, RIGHT, BIGGER, SMALLER, SAVE, CANCEL }

local movingRing = false
-- Set when only the ring moved: the page is told again, and the game's map is left alone.
local resend = false

RegisterCommand('hudring', function()
    if movingRing or GetConvarInt('dps:log', 0) ~= 1 then return end
    movingRing = true

    local before = { ROUND.ringLeft, ROUND.ringTop, ROUND.ringSize }
    SetSlot(OWN, 'warning', 'ringmove', {
        text = 'Arrows move the ring. Shift is faster. Page Up and Down size it. Enter keeps. Backspace undoes.',
        level = 'look',
    })

    CreateThread(function()
        while movingRing do
            for i = 1, #RING_KEYS do DisableControlAction(0, RING_KEYS[i], true) end

            -- One pixel a press. Five with Shift held.
            local _, screenHeight = GetActiveScreenResolution()
            local step = (IsControlPressed(0, FASTER) and 5 or 1) / screenHeight
            local moved = true

            if IsDisabledControlJustPressed(0, UP) then ROUND.ringTop -= step
            elseif IsDisabledControlJustPressed(0, DOWN) then ROUND.ringTop += step
            elseif IsDisabledControlJustPressed(0, LEFT) then ROUND.ringLeft -= step
            elseif IsDisabledControlJustPressed(0, RIGHT) then ROUND.ringLeft += step
            elseif IsDisabledControlJustPressed(0, BIGGER) then ROUND.ringSize += step
            elseif IsDisabledControlJustPressed(0, SMALLER) then ROUND.ringSize -= step
            else moved = false end

            if moved then resend = true end

            if IsDisabledControlJustPressed(0, SAVE) then
                movingRing = false
                HudLog(('ring kept by hand: ringLeft %.4f ringTop %.4f ringSize %.4f'):format(ROUND.ringLeft, ROUND.ringTop, ROUND.ringSize), 'warn')
            elseif IsDisabledControlJustPressed(0, CANCEL) then
                movingRing = false
                ROUND.ringLeft, ROUND.ringTop, ROUND.ringSize = before[1], before[2], before[3]
                resend = true
            end

            Wait(0)
        end

        ClearSlot(OWN, 'warning', 'ringmove')
    end)
end, false)

CreateThread(function()
    local pageKnows, placedFor

    while true do
        if retune then
            retune = false
            placedFor, pageKnows = nil, nil
        end

        if resend then
            resend = false
            pageKnows = nil
        end

        -- The layout changed: an admin moved a part, or the city's layout arrived. The map is
        -- placed again and the page is told where every part now sits.
        if LayoutChanged then
            LayoutChanged = false
            placedFor, pageKnows = nil, nil
            SendNUIMessage({ action = 'layout', layout = Layout, editing = LayoutEditing or false })
        end

        -- Placed once, and again if the screen size changes. A new size resets the game's HUD.
        local screenWidth, screenHeight = GetActiveScreenResolution()
        local screen = screenWidth .. 'x' .. screenHeight
        -- The safe zone is part of it: a player can change that in the game's settings.
        screen = ('%s safe %.3f'):format(screen, GetSafeZoneSize())
        if screen ~= placedFor then
            placedFor = screen
            placeMinimap()
        end

        local vehicle = cache.vehicle
        local isBicycle = vehicle and GetVehicleClass(vehicle) == BICYCLE
        local atTheWheel = vehicle and cache.seat == -1 and not isBicycle

        -- Before a character is loaded, and while the pause menu is open, the HUD is away.
        -- The same while the inventory is open, so the HUD does not show through behind it.
        -- And while the HUD has stepped back for a photo, a cutscene or a faded screen
        -- (client/stepback.lua), so the minimap goes with it.
        local away = IsPauseMenuActive() or LocalPlayer.state.isLoggedIn ~= true or LocalPlayer.state.invOpen == true
            or StepBack

        -- Checked against the game every time, not against what was last asked for. Another
        -- script, or a respawn, can turn the minimap back on behind the HUD's back.
        local wantRadar = not away and ((vehicle and not isBicycle and true or false) or settings.minimapOnFoot)
        if IsRadarHidden() == wantRadar and not IsPauseMenuActive() then
            DisplayRadar(wantRadar)
        end

        -- Coming back from away, for example when the inventory closes. Seen in game: the map
        -- was switched back on here, but the game went on saying it was hidden and the ring
        -- stayed empty. So on the way back the map is switched on plainly, whatever the game
        -- answered above, and the round map is set up again, which is the step that makes the
        -- game redraw it. What the game says before and after goes in the troubleshooting log.
        if wantRadar and not mapShown and not IsPauseMenuActive() then
            local before = IsRadarHidden()
            DisplayRadar(true)
            local after = IsRadarHidden()
            HudLog(('map back on: the game said hidden %s (a %s) before, hidden %s after, inventory open %s'):format(
                tostring(before), type(before), tostring(after), tostring(LocalPlayer.state.invOpen)))
            placeMinimap()
        end

        -- The page is told where the minimap is, so the small rings sit beside it and never on
        -- it. Sent only when something changed.
        mapShown = wantRadar

        local left, top, width, height, safeSide, safeTop = minimapBox()
        local packed = ('%s %s %.4f %.4f %.4f %.4f %.4f %.4f'):format(wantRadar, away, left, top, width, height, safeSide, safeTop)
        if packed ~= pageKnows then
            pageKnows = packed
            SendNUIMessage({
                action = 'map', on = wantRadar, away = away,
                left = round4(left), top = round4(top), width = round4(width), height = round4(height),
                safeSide = round4(safeSide), safeTop = round4(safeTop),
                speedStyle = settings.speedStyle,
            })
            HudLog(('minimap %s, hud %s, box left %.3f top %.3f width %.3f height %.3f, screen %s'):format(
                wantRadar and 'on' or 'off', away and 'away' or 'shown', left, top, width, height, screen))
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

            -- Fuel is always in the vehicle's bar. Its fill is the level.
            set('fuel', { value = math.floor(GetVehicleFuelLevel(vehicle) + 0.5), max = 100, kind = 'fuel', lowBelow = settings.fuelLowBelow })

            if class == HELI or class == PLANE then
                -- A helicopter is flown by its height above the ground. A plane by its height
                -- above the sea.
                if class == HELI then
                    set('altitude', { value = math.floor(GetEntityHeightAboveGround(vehicle) * METRES_TO_FEET + 0.5), kind = 'altitude', unit = 'ft agl' })
                else
                    set('altitude', { value = math.floor(GetEntityCoords(vehicle).z * METRES_TO_FEET + 0.5), kind = 'altitude', unit = 'ft' })
                end

                -- Climb or sink, to the nearest ten feet a minute, so it does not flicker.
                local sink = GetEntityVelocity(vehicle).z
                local climb = sink * METRES_A_SECOND_TO_FEET_A_MINUTE
                set('climb', { value = math.floor(climb / 10 + 0.5) * 10, kind = 'climb', unit = 'fpm' })

                -- A plane close to the ground and dropping fast.
                if class == PLANE and sink < TOO_LOW_SINKING and GetEntityHeightAboveGround(vehicle) < TOO_LOW_UNDER then
                    SetSlot(OWN, 'warning', 'toolow', { text = 'Too low', level = 'now', glyph = 'low' })
                else
                    ClearSlot(OWN, 'warning', 'toolow')
                end
            else
                clear('altitude')
                clear('climb')
            end

            -- A boat reads the water under it: from the surface down to the bed.
            if class == BOAT then
                local at = GetEntityCoords(vehicle)
                local found, bed = GetGroundZFor_3dCoord(at.x, at.y, at.z, true)
                if found and at.z > bed then
                    set('depth', { value = math.floor(at.z - bed + 0.5), kind = 'depth', unit = 'm deep' })
                else
                    clear('depth')
                end
            end

            -- A hurt engine joins the bar as a warning, and turns red when it is about to stop.
            local engine = GetVehicleEngineHealth(vehicle)
            if engine < ENGINE_HURT_BELOW then
                SetSlot(OWN, 'warning', 'engine', { text = 'Engine damaged', level = engine < ENGINE_DYING_BELOW and 'now' or 'look', glyph = 'engine' })
            else
                ClearSlot(OWN, 'warning', 'engine')
            end

            -- A boat or an aircraft gets the heading arc. A car does not.
            if onWaterOrAir then
                sendNav(vehicle, class, metresPerSecond)
            elseif navSent then
                navSent = nil
                SendNUIMessage({ action = 'nav', mode = 'foot' })
            end

            Wait(100)
        else
            stopDriving()
            -- Quicker while the ring is being moved by hand, so it follows each key press.
            Wait((movingRing or LayoutEditing) and 50 or 400)
        end
    end
end)

-- The game's own cash, job text, area, street and vehicle name. The HUD shows what matters of
-- these itself, so the game's versions are hidden. This is the one thing that must run every
-- frame: the game only offers "hide this for one frame".
local HIDE <const> = { 1, 3, 4, 6, 7, 8, 9, 13 }

-- Two more of the game's own parts, hidden only while a weapon is in hand.
local GAME_WEAPON_ICON <const> = 2
local GAME_CROSSHAIR <const> = 14

-- The game also draws its own health and armour bars under the minimap. The HUD shows both as
-- rings, so the game's bars are told to hide. Like the text above, the game only offers this
-- for one frame at a time. 3 means "no bars".
local NO_BARS <const> = 3

CreateThread(function()
    local minimap = RequestScaleformMovie('minimap')

    while true do
        -- Before this frame's hiding below: it hides parts of the game's HUD, never all of it,
        -- so it cannot make the HUD step back by itself.
        StepBackTick()

        for i = 1, #HIDE do
            HideHudComponentThisFrame(HIDE[i])
        end

        BeginScaleformMovieMethod(minimap, 'SETUP_HEALTH_ARMOUR')
        ScaleformMovieMethodAddParamInt(NO_BARS)
        EndScaleformMovieMethod()

        -- The minimap's zoom. The game pulls it back to its own as speed changes, so it is
        -- set here, in the loop that already runs every frame, and not in a loop of its own.
        SetRadarZoom(cache.vehicle and settings.radarZoomInVehicle or settings.radarZoomOnFoot)

        -- With a weapon in hand the HUD draws the weapon and the crosshair itself, so the
        -- game's own weapon icon with its ammo count, and its crosshair, are hidden. The two
        -- flags are kept by client/carry.lua. A scoped weapon keeps the game's own view.
        if WeaponOut then
            HideHudComponentThisFrame(GAME_WEAPON_ICON)
            if not KeepGameCrosshair then HideHudComponentThisFrame(GAME_CROSSHAIR) end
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
