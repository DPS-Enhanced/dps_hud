-- dps_hud: what the player carries and how they are heard.
--
--   voice    the first segment of the strip: how far the voice carries, lit while talking
--   ammo     joins the strip only while a weapon that takes ammunition is in hand
--   money    a line beside the map for a few seconds when cash or the bank changes
--
-- Each one is fed by the script that owns it: dps_comms for voice, the inventory for the
-- weapon, qbx_core for money. The HUD only shows what they say.

local OWN <const> = 'dps_hud'

-- ---------------------------------------------------------------------------------------------
-- Voice
-- ---------------------------------------------------------------------------------------------

-- dps_comms keeps the talking distance in the player's state as { index, distance, mode }.
-- The furthest distance is worked out from the ones seen, so no setting is copied from it.
local furthest = 15.0
local talking, onRadio = false, false
local voiceSent

local function sendVoice()
    local proximity = LocalPlayer.state.proximity

    local message
    if type(proximity) == 'table' and type(proximity.mode) == 'string' then
        local distance = tonumber(proximity.distance) or 0
        furthest = math.max(furthest, distance)

        local channel = tonumber(LocalPlayer.state.radioChannel) or 0
        message = {
            action = 'voice',
            mode = (onRadio and channel > 0) and ('Radio %d'):format(channel) or proximity.mode,
            share = distance / furthest,
            talking = talking or onRadio,
            radio = onRadio,
        }
    else
        -- No voice script is running. The segment is not shown.
        message = { action = 'voice' }
    end

    local packed = json.encode(message)
    if packed ~= voiceSent then
        voiceSent = packed
        SendNUIMessage(message)
    end
end

AddStateBagChangeHandler('proximity', ('player:%s'):format(cache.serverId), function()
    -- The new value is in the state a moment after this fires.
    SetTimeout(0, sendVoice)
end)

-- A test view put a sample in the voice segment. Send the real one again.
AddEventHandler('dps_hud:voiceAgain', function()
    voiceSent = nil
    sendVoice()
end)

-- dps_comms fires this when the radio key is pressed and released.
AddEventHandler('pma-voice:radioActive', function(active)
    onRadio = active == true
    sendVoice()
end)

-- Whether the player is talking. The game has to be asked. Five times a second is enough to
-- look instant, and the page is only told when it changes.
CreateThread(function()
    Wait(2500)
    sendVoice()

    while true do
        local now = NetworkIsPlayerTalking(cache.playerId)
        if now ~= talking then
            talking = now
            sendVoice()
        end

        Wait(200)
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Ammo
-- ---------------------------------------------------------------------------------------------

-- Below this share of a full clip, the segment passes its low mark.
local LOW_CLIP <const> = 0.25

local weapon

-- The inventory says which weapon is in hand, or that there is none.
AddEventHandler('ox_inventory:currentWeapon', function(item)
    weapon = (type(item) == 'table' and item.hash and type(item.metadata) == 'table' and item.metadata.ammo) and item or nil

    if not weapon then
        ClearSlot(OWN, 'dial', 'ammo')
        return
    end

    -- While a weapon is out, the rounds in it are read five times a second. The loop ends
    -- when the weapon is put away, so nothing runs with empty hands.
    local mine = weapon
    CreateThread(function()
        while weapon == mine do
            local ped = cache.ped
            local _, inClip = GetAmmoInClip(ped, mine.hash)
            local clipSize = GetMaxAmmoInClip(ped, mine.hash, true)
            local total = GetAmmoInPedWeapon(ped, mine.hash)

            inClip = math.max(0, inClip or 0)
            clipSize = math.max(1, clipSize or 1)

            SetSlot(OWN, 'dial', 'ammo', {
                value = inClip, max = clipSize, glyph = 'ammo',
                -- In the clip, then what is left to load.
                label = ('%d / %d'):format(inClip, math.max(0, total - inClip)),
                lowBelow = clipSize * LOW_CLIP,
            })

            Wait(200)
        end
    end)
end)

-- ---------------------------------------------------------------------------------------------
-- Money
-- ---------------------------------------------------------------------------------------------

local SHOW_MS <const> = 5000
local NAMES <const> = { cash = 'Cash', bank = 'Bank' }
local shown = 0

---@param amount number
---@return string text with a comma every three digits
local function withCommas(amount)
    local text = tostring(math.floor(math.abs(amount) + 0.5))
    local out = text:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (out:gsub('^,', ''))
end

-- qbx_core fires this for the HUD whenever a player's money changes.
RegisterNetEvent('hud:client:OnMoneyChange', function(moneyType, amount, isMinus)
    local name = NAMES[moneyType]
    amount = tonumber(amount)
    if not name or not amount or amount == 0 then return end

    SetSlot(OWN, 'readout', 'money', { label = name, value = ('%s$%s'):format(isMinus and '-' or '+', withCommas(amount)) })

    -- It leaves after a few seconds, unless a newer change has taken its place.
    shown += 1
    local mine = shown
    SetTimeout(SHOW_MS, function()
        if shown == mine then ClearSlot(OWN, 'readout', 'money') end
    end)
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    weapon = nil
    ClearSlot(OWN, 'dial', 'ammo')
    ClearSlot(OWN, 'readout', 'money')
end)
