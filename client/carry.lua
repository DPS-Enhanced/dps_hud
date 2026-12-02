-- dps_hud: what the player carries and how they are heard.
--
--   voice    the first segment of the strip: shown while talking, and for a moment when the talking distance changes
--   weapon   the last segment of the strip, only while a weapon is in hand, and a crosshair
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

-- The weapon in hand is the last segment of the strip: an outline of its type, its name, and
-- rounds in the clip then rounds left to load. The page draws it. See web/weapon.css.
--
-- The game's own weapon icon, ammo count and crosshair are hidden by the every-frame loop in
-- own.lua, which reads the two flags below. A sniper's scope keeps the game's own view.

---True while a weapon is in hand: the game's weapon icon and ammo count are hidden.
WeaponOut = false
---True while the game's own crosshair should be left alone, for a scoped weapon.
KeepGameCrosshair = false

-- A hash can arrive signed or unsigned. Both sides are cut to 32 bits before they are compared.
---@param hash integer
---@return integer
local function u32(hash) return hash & 0xFFFFFFFF end

-- The game's weapon groups, and the outline the page draws for each.
local TYPE_OF_GROUP <const> = {
    [u32(`GROUP_PISTOL`)] = 'pistol', [u32(`GROUP_STUNGUN`)] = 'pistol',
    [u32(`GROUP_SMG`)] = 'smg',
    [u32(`GROUP_RIFLE`)] = 'rifle', [u32(`GROUP_MG`)] = 'rifle', [u32(`GROUP_SNIPER`)] = 'rifle', [u32(`GROUP_HEAVY`)] = 'rifle',
    [u32(`GROUP_SHOTGUN`)] = 'shotgun',
    [u32(`GROUP_MELEE`)] = 'melee', [u32(`GROUP_UNARMED`)] = 'melee',
    [u32(`GROUP_THROWN`)] = 'thrown', [u32(`GROUP_FIREEXTINGUISHER`)] = 'thrown', [u32(`GROUP_PETROLCAN`)] = 'thrown',
}
local SNIPER <const> = u32(`GROUP_SNIPER`)

local weapon
local weaponSent, aimSent

---@param message table
local function sendWeapon(message)
    local packed = json.encode(message)
    if packed == weaponSent then return end
    weaponSent = packed
    SendNUIMessage(message)
end

---@param on boolean
---@param spread number 0, steady, to 1, moving or firing
local function sendAim(on, spread)
    local packed = ('%s %.1f'):format(on, spread)
    if packed == aimSent then return end
    aimSent = packed
    SendNUIMessage({ action = 'aim', on = on, spread = spread })
end

local function weaponAway()
    weapon = nil
    WeaponOut, KeepGameCrosshair = false, false
    sendWeapon({ action = 'weapon' })
    sendAim(false, 0)
end

-- The inventory says which weapon is in hand, or that there is none.
AddEventHandler('ox_inventory:currentWeapon', function(item)
    if type(item) ~= 'table' or not item.hash then
        weaponAway()
        return
    end

    weapon = item

    local group = u32(GetWeapontypeGroup(item.hash))
    local kind = TYPE_OF_GROUP[group] or 'pistol'
    local name = type(item.label) == 'string' and item.label or 'Weapon'
    -- A weapon that takes ammunition carries a round count. A knife or a thrown one does not.
    local takesAmmo = type(item.metadata) == 'table' and item.metadata.ammo ~= nil and kind ~= 'melee' and kind ~= 'thrown'

    WeaponOut = true
    KeepGameCrosshair = group == SNIPER

    -- While a weapon is out it is read ten times a second: fast enough that the clip follows
    -- each shot. The loop ends when the weapon is put away, so nothing runs with empty hands.
    local mine = item
    CreateThread(function()
        while weapon == mine do
            local ped = cache.ped

            if takesAmmo then
                local _, inClip = GetAmmoInClip(ped, mine.hash)
                local clipSize = GetMaxAmmoInClip(ped, mine.hash, true)
                local total = GetAmmoInPedWeapon(ped, mine.hash)
                inClip = math.max(0, inClip or 0)

                sendWeapon({
                    action = 'weapon', name = name, type = kind,
                    clip = inClip, max = math.max(1, clipSize or 1), left = math.max(0, total - inClip),
                    reloading = IsPedReloading(ped) == true or IsPedReloading(ped) == 1,
                })
            else
                sendWeapon({ action = 'weapon', name = name, type = kind, clip = 0, max = 0, left = 0 })
            end

            -- The crosshair: only while aiming, and never for a knife or a scope.
            local aiming = takesAmmo and not KeepGameCrosshair and IsPlayerFreeAiming(cache.playerId)
            if aiming then
                local unsteady = IsPedShooting(ped) or GetEntitySpeed(ped) > 1.5
                sendAim(true, unsteady and 1.0 or 0.0)
            else
                sendAim(false, 0)
            end

            Wait(100)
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
    weaponAway()
    ClearSlot(OWN, 'readout', 'money')
end)

-- A test view put a sample weapon on the strip. Send the real one again.
AddEventHandler('dps_hud:weaponAgain', function()
    weaponSent, aimSent = nil, nil
    if not weapon then
        sendWeapon({ action = 'weapon' })
        sendAim(false, 0)
    end
end)
