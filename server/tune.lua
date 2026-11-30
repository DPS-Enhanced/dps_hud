-- dps_hud: live tuning of the minimap's place and size. For a test server only.
--
-- Lining the round map up with its ring is done by looking. Without this, each new set of
-- numbers costs a server restart and a rejoin. With it, the numbers are read from tune.json in
-- this resource every two seconds and sent to every player's game, which moves the map at once.
--
-- It runs only while the troubleshooting log is on (`setr dps:log 1`). With the log off this
-- file does nothing, so it cannot run on a live city.
--
-- tune.json holds any of: lift, ringLeft, ringTop, ringSize (numbers), and map, mask, blur
-- (each a list of four numbers). When the numbers are right they are written into client/own.lua
-- and tune.json is emptied.

if GetConvarInt('dps:log', 0) ~= 1 then return end

local RESOURCE <const> = GetCurrentResourceName()

CreateThread(function()
    local last

    while true do
        local raw = LoadResourceFile(RESOURCE, 'tune.json')

        if raw and raw ~= last then
            last = raw

            local ok, data = pcall(json.decode, raw)
            if ok and type(data) == 'table' and next(data) then
                TriggerClientEvent('dps_hud:tune', -1, data)
                print('[dps_hud] minimap tuning sent to every player')
            end
        end

        Wait(2000)
    end
end)
