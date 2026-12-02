-- dps_hud: the radar panel's key.
--
-- The radar panel slides out of the law bar when its mark is clicked. A mark can only be
-- clicked while the pointer is free, and a driver's pointer is not. So the panel also has a
-- command, and a key the player can bind to it in the game's key settings. No key is set to
-- begin with, so it cannot clash with another script's.
--
-- The page shows the panel only for the law departments, so nothing is checked here. For
-- anyone else the message does nothing.

RegisterCommand('dps_radar', function()
    SendNUIMessage({ action = 'radar', toggle = true })
end, false)

RegisterKeyMapping('dps_radar', 'Police radar panel: open or close', 'keyboard', '')
