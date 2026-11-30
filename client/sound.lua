-- dps_hud: short sounds.
--
-- The HUD's page plays them, so the city needs no second hidden page only for sound. Every page
-- a resource opens is one more layer over the game, even when it shows nothing.
--
-- dps_lib still decides who hears what, on the server. This only hands the sound to the page.

---Plays one of the short sounds for this player.
---@param name string a file in web/sounds, without the ending
---@param volume number 0 to 0.6
---@return boolean played
exports('Sound', function(name, volume)
    -- Only dps_lib may ask. It has already checked the name against its list.
    if GetInvokingResource() ~= 'dps_lib' then return false end
    if type(name) ~= 'string' or type(volume) ~= 'number' then return false end

    SendNUIMessage({ action = 'sound', name = name, volume = volume })
    return true
end)
