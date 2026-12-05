fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dps_hud'
author 'DPS Enhanced'
description 'The DPS HUD. One HUD owns the screen and scripts send it plain values through four slots: dial, readout, tracker, warning. Empty when the player is fine.'
repository 'https://github.com/DPS-Enhanced/dps_hud'
version '0.11.0'
license 'GPL-3.0-or-later'

shared_script '@ox_lib/init.lua'

client_scripts {
    'client/log.lua',
    'client/slots.lua',
    'client/layout.lua',
    -- Steps the whole HUD back while a photo tool, cutscene or faded screen has the game's HUD hidden.
    'client/stepback.lua',
    'client/demo.lua',
    'client/own.lua',
    'client/body.lua',
    'client/seatbelt.lua',
    'client/carry.lua',
    'client/race.lua',
    -- On duty: the department's colour, the duty block and the tools panel.
    'client/service.lua',
    -- The key that opens and closes the radar panel on the law bar.
    'client/radar.lua',
    -- A dispatch call on the HUD as it comes in, and the key that answers an urgent one.
    'client/incoming.lua',
    -- The keys on the on-duty bar: the MDT, the count of calls, and panic.
    'client/lawkeys.lua',
    -- For a test server: writes what the game says about its minimap to the troubleshooting log.
    'client/mapcheck.lua',
    'client/sound.lua',
    'client/chat.lua',
}

server_scripts {
    -- Where each part of the HUD sits, set by an admin for the whole city.
    'server/layout.lua',
    -- Test server only: live tuning of the minimap. Does nothing unless `setr dps:log 1`.
    'server/tune.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/hud.css',
    'web/strip.css',
    'web/drive.css',
    'web/nav.css',
    'web/weapon.css',
    'web/race.css',
    'web/raceswap.css',
    'web/service.css',
    'web/call.css',
    'web/lawcorner.css',
    'web/radar.css',
    'web/radar.js',
    'web/incoming.css',
    'web/incoming.js',
    'web/medkeys.css',
    'web/log.js',
    'web/hud.js',
    'web/chat.css',
    'web/chat.js',
    'web/fonts/*',
    'web/sounds/*.ogg',
}

-- The round mask for the minimap. From ps-hud by Project Sloth, GPL-3.0, converted to the
-- Enhanced file format with the Cfx converter. It is in stream_enhanced, so the game loads it
-- by itself.

dependency 'ox_lib'
