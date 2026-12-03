-- dps_hud: on duty.
--
-- When a player goes on duty for an emergency department, the HUD shifts and stays that way
-- until they go off duty: the department's colour in place of orange, a duty block at the
-- front of the strip with the callsign, and a small tools panel over the vehicle's bar.
--
-- The page already knows how to draw all of it (web/service.css, useService in web/hud.js).
-- This file is what tells it. It reads the job and the duty state from qbx_core, and the
-- lights and siren from the vehicle.
--
-- Other scripts add a tool with an export. A radar or a plate reader sends its own row:
--   exports.dps_hud:ServiceTool('radar', { tool = 'radar', front = 54, rear = 38 })
--   exports.dps_hud:ServiceTool('radar', nil)   -- take it away
-- The page decides how a row is drawn. A script never draws on the HUD itself.

-- Which department a job belongs to. The name on the left is the job's name in qbx_core. The
-- one on the right is one of the departments the page can draw.
local DEPARTMENT <const> = {
    police = 'police',
    lspd = 'police',
    bcso = 'sheriff',
    sheriff = 'sheriff',
    sasp = 'highway',
    highway = 'highway',
    trooper = 'highway',
    ambulance = 'ems',
    ems = 'ems',
    sams = 'ems',
    lsmc = 'ems',
    lsfd = 'fire',
    fire = 'fire',
    parks = 'parks',
    sapr = 'parks',
    fishandwildlife = 'parks',
}

-- The law departments. Their dial is a speedometer, with a boost line on a car with a turbo.
local LAW <const> = { police = true, sheriff = true, highway = true }
-- The vehicle mod slot a turbo is fitted in.
local TURBO <const> = 18

local EMERGENCY_CLASS <const> = 18
local CHECK_MS <const> = 400

local dept          -- the department on duty for, or nil
local name, callsign
local extra = {}    -- rows other scripts have sent, by their key
local extraOrder = {}
local lights        -- 'off', 'lights' or 'siren' while in an emergency vehicle, else nil
local sent          -- what the page was last told, as one string, so nothing is sent twice
local dialSent      -- the same, for the emergency dial
local dialExtra = {} -- what other scripts have sent for the dial: a target's speed, or a call

-- The emergency dial: on duty in an emergency vehicle, a half dial over the vehicle's bar. It
-- takes the race dial's place. This file fills in the light bar and the vehicle's own state.
-- A radar or a dispatch script fills in the middle:
--   exports.dps_hud:ServiceDial({ target = 71 })                                  -- a chase
--   exports.dps_hud:ServiceDial({ call = { dist = '0.8', unit = 'mi', eta = '1:40' } })
--   exports.dps_hud:ServiceDial(nil)                                              -- neither
---@param vehicle integer 0 when not in an emergency vehicle
local function sendDial(vehicle)
    local message = { action = 'call', on = false }

    if dept and vehicle ~= 0 and lights then
        -- Tyres: the share of the four main wheels that are not burst.
        local sound = 0
        for _, wheel in ipairs({ 0, 1, 4, 5 }) do
            if not IsVehicleTyreBurst(vehicle, wheel, false) then sound = sound + 1 end
        end

        message.on = true
        message.lights = lights
        message.own = math.floor(GetEntitySpeed(vehicle) * 2.236936 + 0.5)
        -- Engine health runs from 1000, new, to 0. Rounded to tenths so it is not sent each tick.
        message.engine = math.floor(math.max(0, math.min(1000, GetVehicleEngineHealth(vehicle))) / 100 + 0.5) / 10
        message.tyres = sound / 4
        -- Boost for the law dial, on a car with a turbo. To the nearest
        -- twentieth, so a steady engine does not send a new message every time.
        if LAW[dept] then
            if IsToggleModOn(vehicle, TURBO) then
                message.boost = math.floor(math.max(0.0, GetVehicleTurboPressure(vehicle)) * 20 + 0.5) / 20
            end
        end
        message.target = tonumber(dialExtra.target)
        message.call = type(dialExtra.call) == 'table' and dialExtra.call or nil
        message.water = tonumber(dialExtra.water)
    end

    local now = json.encode(message)
    if now == dialSent then return end
    dialSent = now
    SendNUIMessage(message)
end

---What the middle of the emergency dial shows, from a radar or a dispatch script.
---@param values table? { target = mph } or { call = { dist, unit, eta } }, or nil for neither
exports('ServiceDial', function(values)
    dialExtra = type(values) == 'table' and values or {}
end)

---Tells the page, but only when something has changed.
local function send()
    local message = { action = 'service' }

    if dept then
        -- In an emergency vehicle the lights are on the dial's light bar, so they are not
        -- repeated as a row here.
        local tools = {}
        for i = 1, #extraOrder do
            local row = extra[extraOrder[i]]
            if row then tools[#tools + 1] = row end
        end

        message.dept = dept
        message.name = name
        message.callsign = callsign
        message.tools = tools
    end

    local now = json.encode(message)
    if now == sent then return end
    sent = now
    SendNUIMessage(message)
end

-- Every DPS screen takes the department's colour while its player is on duty, not only the HUD:
-- a menu, the inventory, a job's own screen. The HUD is the one place that works the department
-- out, so it tells the rest. A script listens for the event, and asks once when it starts:
--   AddEventHandler('dps_hud:service', function(department) ... end)   -- nil when off duty
--   local department = exports.dps_hud:ServiceDepartment()
-- The department is one of: police, sheriff, highway, parks, ems, fire.
local told = false   -- what the others were last told, so they hear only of a change

local function tellOthers()
    local now = dept or false
    if now == told then return end
    told = now
    TriggerEvent('dps_hud:service', dept)
end

---The department this player is on duty for, or nil.
---@return string?
exports('ServiceDepartment', function()
    return dept
end)

---Works out the department from what qbx_core holds about the player.
---@param data table? the player's data, or nil when no character is loaded
local function readPlayer(data)
    local job = type(data) == 'table' and data.job or nil

    if type(job) == 'table' and job.onduty and DEPARTMENT[job.name] then
        dept = DEPARTMENT[job.name]
        name = type(job.label) == 'string' and job.label or job.name
        local sign = type(data.metadata) == 'table' and data.metadata.callsign or nil
        callsign = (type(sign) == 'string' and sign ~= '' and sign ~= 'NO CALLSIGN') and sign or nil
    else
        dept, name, callsign = nil, nil, nil
    end

    send()
    tellOthers()
end

local function readNow()
    local ok, data = pcall(function() return exports.qbx_core:GetPlayerData() end)
    readPlayer(ok and data or nil)
end

-- qbx_core sends the whole of the player's data whenever any of it changes: the job, the duty
-- state, the callsign.
RegisterNetEvent('QBCore:Player:SetPlayerData', readPlayer)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', readNow)
RegisterNetEvent('QBCore:Client:OnPlayerUnload', function() readPlayer(nil) end)
RegisterNetEvent('QBCore:Client:SetDuty', function() SetTimeout(100, readNow) end)

---A row for the tools panel, from another script. `row` is nil to take it away.
---@param key string
---@param row table?
exports('ServiceTool', function(key, row)
    if type(key) ~= 'string' then return end

    if type(row) == 'table' then
        if not extra[key] then extraOrder[#extraOrder + 1] = key end
        extra[key] = row
    elseif extra[key] then
        extra[key] = nil
        for i = #extraOrder, 1, -1 do
            if extraOrder[i] == key then table.remove(extraOrder, i) end
        end
    end

    send()
end)

-- Lights and siren. Looked at only while on duty, a few times a second, and only sent on when
-- it changes. Off duty this loop sleeps.
CreateThread(function()
    readNow()

    while true do
        if dept then
            local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
            local state

            if vehicle ~= 0 and GetVehicleClass(vehicle) == EMERGENCY_CLASS then
                if not IsVehicleSirenOn(vehicle) then
                    state = 'off'
                elseif IsVehicleSirenAudioOn(vehicle) then
                    state = 'siren'
                else
                    state = 'lights'
                end
            end

            if state ~= lights then
                lights = state
                send()
            end

            sendDial(state and vehicle or 0)
            Wait(CHECK_MS)
        else
            if lights then
                lights = nil
                send()
            end
            sendDial(0)
            Wait(1500)
        end
    end
end)
