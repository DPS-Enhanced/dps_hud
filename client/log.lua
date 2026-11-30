-- dps_hud: what the HUD writes to the troubleshooting log.
--
-- The log itself lives in dps_core. It is off until the server sets `setr dps:log 1`. A warning
-- or an error is always written. See the dps_core README.
--
-- Two things go through here: lines from this script, and anything that goes wrong inside the
-- page. An error in the page used to be written nowhere, so a fault there could not be read.

---@param message string
---@param level? 'info' | 'warn' | 'error'
function HudLog(message, level)
    -- The HUD starts before dps_core, so the log may not be there yet in the first moments.
    if GetResourceState('dps_core') ~= 'started' then return end

    exports.dps_core:Log(message, level)
end

-- The page reports its own errors, and what it did with keyboard focus.
local LEVELS <const> = { info = true, warn = true, error = true }

RegisterNUICallback('screen_log', function(data, cb)
    cb({ ok = true })

    if type(data) ~= 'table' or type(data.message) ~= 'string' then return end

    HudLog('page: ' .. data.message, LEVELS[data.level] and data.level or 'info')
end)

-- If dps_core says "let go", the HUD lets go. The HUD never takes the keyboard by itself, but
-- its page can be asked to by dps_chat. See client/chat.lua.
AddEventHandler('dps_core:unstick', function()
    SetNuiFocus(false, false)
    SendNUIMessage({ part = 'chat', action = 'close' })
end)
