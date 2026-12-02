-- dps_hud: the keys on the on-duty bar.
--
-- The bar has three keys: the MDT, the calls on the dispatch board, and panic. The page draws
-- them and reports a click. This file does what the click asks for, or passes it on:
--
--   mdt     opens the tablet on the terminal for the player's job: the medical one for
--           medics and fire, the police one for everyone else. sd-tablet decides whether
--           the player may open it.
--   calls   is handled on the page: it brings the latest call back out. This file only
--           keeps its number right, from the board sd-phone already sends.
--   panic   asks dps_police to raise the call. The server decides who the player is, where
--           they are and how often they may send one. Nothing is decided here.
--
-- A driver's pointer is not free to click, so the MDT and panic also have a command each,
-- and a key the player can bind in the game's key settings. No key is set to begin with.

-- Jobs whose terminal is the medical one. Every other job with a terminal gets the police one.
local MEDICAL <const> = { sams = true, lsmc = true, lsfd = true, ambulance = true, ems = true, fire = true }

local function openTerminal()
    if GetResourceState('sd-tablet') ~= 'started' then return end

    local data = exports.qbx_core:GetPlayerData()
    local job = type(data) == 'table' and type(data.job) == 'table' and data.job.name or nil
    -- openApp waits on the server when the tablet is closed, so it has a thread of its own.
    CreateThread(function()
        exports['sd-tablet']:openApp(MEDICAL[job] and 'emsmdt' or 'mdt')
    end)
end

local function panic()
    TriggerServerEvent('police:server:panic')
end

RegisterNUICallback('law_key', function(data, cb)
    local key = type(data) == 'table' and data.key or nil
    if key == 'mdt' then openTerminal() elseif key == 'panic' then panic() end
    cb({})
end)

-- The whole board arrives whenever a unit or a call changes. Only the count is passed on.
RegisterNetEvent('sd-phone:client:mdt:dispatch', function(data)
    local calls = type(data) == 'table' and data.calls or nil
    SendNUIMessage({ action = 'board', calls = type(calls) == 'table' and #calls or 0 })
end)

RegisterCommand('dps_mdt', openTerminal, false)
RegisterKeyMapping('dps_mdt', 'MDT: open the terminal on the tablet', 'keyboard', '')

RegisterCommand('dps_panic', panic, false)
RegisterKeyMapping('dps_panic', 'Panic button: call every unit to you', 'keyboard', '')
