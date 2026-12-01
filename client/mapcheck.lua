-- dps_hud: what the game says about its own minimap, for the troubleshooting log.
--
-- For one fault: in a car the ring and the rest of the HUD showed, but the game's map inside
-- the ring was empty. Only the game can say why. This asks it a few plain questions twice a
-- second and writes one line whenever an answer changes, so getting in or out of a vehicle
-- shows which fact flipped.
--
-- It runs only while the troubleshooting log is on (`setr dps:log 1`), so it never runs on a
-- live city. It changes nothing. It only asks.

if GetConvarInt('dps:log', 0) ~= 1 then return end

---Asks the game one question. A build of the game that does not know the question gives
---"unknown" for that one, and the rest still get asked.
---@param ask function
---@param ... any
---@return string answer
local function answer(ask, ...)
    local ok, value = pcall(ask, ...)
    if not ok then return 'unknown' end
    if value == true or value == 1 then return 'yes' end
    if value == false or value == 0 then return 'no' end
    return tostring(value)
end

CreateThread(function()
    local last

    while true do
        local ped = cache.ped
        local vehicle = cache.vehicle

        local facts = ('in vehicle %s, class %s, seat %s | map hidden %s, map drawing %s, big map %s, big map full %s, map setting on %s | interior %s, paused %s | game hud hidden %s, a screen has the keyboard %s, inventory open %s, inventory busy %s'):format(
            vehicle and 'yes' or 'no',
            vehicle and answer(GetVehicleClass, vehicle) or '-',
            vehicle and tostring(cache.seat) or '-',
            answer(IsRadarHidden),
            answer(IsMinimapRendering),
            answer(IsBigmapActive),
            answer(IsBigmapFull),
            answer(IsRadarPreferenceSwitchedOn),
            answer(GetInteriorFromEntity, ped),
            answer(IsPauseMenuActive),
            answer(IsHudHidden),
            answer(IsNuiFocused),
            tostring(LocalPlayer.state.invOpen),
            tostring(LocalPlayer.state.invBusy))

        if facts ~= last then
            last = facts
            HudLog('map check: ' .. facts)
        end

        Wait(500)
    end
end)
