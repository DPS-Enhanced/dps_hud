-- dps_hud: the seatbelt.
--
--   B    buckle, or unbuckle. A player can change the key in Settings, Key Bindings, FiveM.
--
-- Unbuckled, a hard crash can throw the player through the windscreen. That is the game's own
-- behaviour, and it is on only while unbuckled. Buckled, the player is never thrown out.
--
-- The belt starts unbuckled every time the player gets in, so they have to remember to buckle.
-- It unbuckles by itself when they get out. Pressing a key before leaving a car is a step that
-- annoys more than it adds.
--
-- While the belt is off and the vehicle is moving, "Seatbelt off" joins the vehicle's bar. It
-- leaves when the player buckles. That is the reminder.
--
-- It takes no keyboard focus. It is one key press, read through the game. B is the customary
-- seatbelt key across FiveM servers.

local OWN <const> = 'dps_hud'

-- The game's own switch on a ped: may it be thrown through a windscreen in a crash.
local CAN_FLY_THROUGH_WINDSCREEN <const> = 32

-- Vehicles with no belt to wear: motorcycles, bicycles, boats, helicopters, planes, trains.
local NO_BELT <const> = { [8] = true, [13] = true, [14] = true, [15] = true, [16] = true, [21] = true }

-- Slower than this, in metres a second, the reminder stays away. About 10 mph.
local REMIND_ABOVE <const> = 4.5

local buckled = false

---@param vehicle integer?
---@return boolean hasBelt whether this is a vehicle a belt is worn in
local function hasBelt(vehicle)
    return vehicle ~= nil and vehicle ~= false and not NO_BELT[GetVehicleClass(vehicle)]
end

---@param on boolean
local function setBuckled(on)
    buckled = on
    SetPedConfigFlag(cache.ped, CAN_FLY_THROUGH_WINDSCREEN, not on)
    if on then ClearSlot(OWN, 'warning', 'seatbelt') end
end

lib.addKeybind({
    name = 'dps_seatbelt',
    description = 'Seatbelt: buckle or unbuckle',
    defaultKey = 'B',
    onPressed = function()
        if not hasBelt(cache.vehicle) then return end

        setBuckled(not buckled)
        lib.notify({ title = buckled and 'Seatbelt on' or 'Seatbelt off', type = buckled and 'success' or 'inform', duration = 1500 })
    end,
})

-- Getting in or out. The belt starts unbuckled, and it comes off when the player leaves.
lib.onCache('vehicle', function(vehicle)
    setBuckled(false)

    if not hasBelt(vehicle) then
        ClearSlot(OWN, 'warning', 'seatbelt')
        return
    end

    -- The reminder. Looked at twice a second, and only while the player is in a vehicle that
    -- has a belt. It ends when they get out.
    CreateThread(function()
        while cache.vehicle == vehicle do
            if not buckled and GetEntitySpeed(vehicle) > REMIND_ABOVE then
                SetSlot(OWN, 'warning', 'seatbelt', { text = 'Seatbelt off', level = 'look', glyph = 'belt' })
            else
                ClearSlot(OWN, 'warning', 'seatbelt')
            end

            Wait(500)
        end

        ClearSlot(OWN, 'warning', 'seatbelt')
    end)
end)

---Lets another script ask whether this player is buckled in, for example a crash script.
---@return boolean buckled
exports('HasSeatbelt', function()
    return buckled
end)
