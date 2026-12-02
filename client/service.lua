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

local EMERGENCY_CLASS <const> = 18
local CHECK_MS <const> = 400

local dept          -- the department on duty for, or nil
local name, callsign
local extra = {}    -- rows other scripts have sent, by their key
local extraOrder = {}
local lights        -- 'off', 'lights' or 'siren' while in an emergency vehicle, else nil
local sent          -- what the page was last told, as one string, so nothing is sent twice

---Tells the page, but only when something has changed.
local function send()
    local message = { action = 'service' }

    if dept then
        local tools = {}
        if lights then tools[#tools + 1] = { tool = 'lights', state = lights } end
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

            Wait(CHECK_MS)
        else
            if lights then
                lights = nil
                send()
            end
            Wait(1500)
        end
    end
end)
