-- dps_hud: a dispatch call, as it comes in.
--
-- The dispatch board lives in sd-phone. When a call is raised it tells every terminal on that
-- board, and this listens to the same announcement, so the HUD shows the call without the
-- tablet being open. Nothing is asked for and no loop runs. Without sd-phone the announcement
-- never comes and this does nothing.
--
-- Only what the HUD shows is passed on to the page.

RegisterNetEvent('sd-phone:client:mdt:call', function(data)
    local call = type(data) == 'table' and data.call
    if type(call) ~= 'table' then return end

    SendNUIMessage({
        action = 'incoming',
        call = {
            id = call.id,
            code = call.code,
            type = call.type,
            priority = call.priority,
            location = call.location,
        },
    })
end)

-- The most urgent calls stay on screen until they are answered. A driver's pointer is not
-- free to click one, so answering also has a command, and a key the player can bind to it in
-- the game's key settings. No key is set to begin with, so it cannot clash with another script's.
RegisterCommand('dps_call', function()
    SendNUIMessage({ action = 'incoming', answer = true })
end, false)

RegisterKeyMapping('dps_call', 'Dispatch call on the HUD: answer and clear', 'keyboard', '')
