-- dps_hud: the player's body on the status strip.
--
-- Health and armour are always on the strip, set in own.lua. This file adds what joins the
-- strip only while it matters, and leaves when it does not:
--
--   food and water    when either is low
--   stress            only at a real extreme
--   bleeding          while the player is bleeding
--   injured           while a body part is badly hurt
--
--   stamina           while it is being used, and until it has filled back up
--   air               while the player is underwater
--   cuffed            while the player is in handcuffs
--
-- Food, water and stress are read when the game says they changed. Injuries come from
-- dps_core, which watches the medical script. Cuffed comes from the player's own record.
-- Stamina and air are the two the game only gives when asked, so one loop asks four times a
-- second.

local OWN <const> = 'dps_hud'

---The marks. A status joins the strip when it passes its mark.
local marks <const> = {
    -- Food and water run from 100, full, down to 0.
    foodLowBelow = 25,
    waterLowBelow = 25,
    -- Stress runs from 0 up to 100. It should take a lot to show: only when the player is
    -- near the limit of what a person can take.
    stressHighAbove = 85,
    -- A body part is hurt from 1, sore, to 4, severe. It shows from this.
    injuredFrom = 3,
}

---@param id string
---@param values table
local function show(id, values)
    SetSlot(OWN, 'dial', id, values)
end

---@param id string
local function hide(id)
    ClearSlot(OWN, 'dial', id)
end

-- ---------------------------------------------------------------------------------------------
-- Food, water, stress
-- ---------------------------------------------------------------------------------------------

---@param value any
local function food(value)
    local level = tonumber(value)
    if level and level < marks.foodLowBelow then
        show('hunger', { value = math.floor(level + 0.5), max = 100, kind = 'hunger', glyph = 'hunger', lowBelow = marks.foodLowBelow })
    else
        hide('hunger')
    end
end

---@param value any
local function water(value)
    local level = tonumber(value)
    if level and level < marks.waterLowBelow then
        show('thirst', { value = math.floor(level + 0.5), max = 100, kind = 'thirst', glyph = 'thirst', lowBelow = marks.waterLowBelow })
    else
        hide('thirst')
    end
end

---@param value any
local function stress(value)
    local level = tonumber(value)
    if level and level > marks.stressHighAbove then
        show('stress', { value = math.floor(level + 0.5), max = 100, kind = 'stress', glyph = 'stress', highAbove = marks.stressHighAbove })
    else
        hide('stress')
    end
end

local bag <const> = ('player:%s'):format(cache.serverId)

AddStateBagChangeHandler('hunger', bag, function(_, _, value) food(value) end)
AddStateBagChangeHandler('thirst', bag, function(_, _, value) water(value) end)
AddStateBagChangeHandler('stress', bag, function(_, _, value) stress(value) end)

-- ---------------------------------------------------------------------------------------------
-- Bleeding and injuries
-- ---------------------------------------------------------------------------------------------

---@param injuries table? what dps_core reports: bleed 0 to 4, and each hurt part 1 to 4
local function conditions(injuries)
    local bleed = type(injuries) == 'table' and tonumber(injuries.bleed) or 0

    if bleed > 0 then
        -- The fill is what is left. A light bleed is past its mark. A heavy one is far past.
        show('bleeding', { value = 100 - bleed * 25, max = 100, label = 'Bleeding', glyph = 'low', lowBelow = 100 })
    else
        hide('bleeding')
    end

    local worst = 0
    if type(injuries) == 'table' and type(injuries.parts) == 'table' then
        for _, severity in pairs(injuries.parts) do
            worst = math.max(worst, tonumber(severity) or 0)
        end
    end

    if worst >= marks.injuredFrom then
        show('injured', { value = (4 - worst) * 25 + 10, max = 100, label = 'Injured', glyph = 'health', lowBelow = 100 })
    else
        hide('injured')
    end
end

AddEventHandler('dps_core:injuriesChanged', conditions)

-- ---------------------------------------------------------------------------------------------
-- Stamina and air
-- ---------------------------------------------------------------------------------------------

-- Stamina joins the strip once this much of it is used, and leaves once it is full again.
local STAMINA_SHOWS_BELOW <const> = 92
local STAMINA_LOW_BELOW <const> = 25
local AIR_LOW_BELOW <const> = 30

CreateThread(function()
    local staminaShown = false
    -- The most air seen on this dive. The game gives seconds of air left and not a share, and
    -- the amount a player starts with can differ, so the top is whatever the dive began with.
    local airAtStart

    while true do
        local player, ped = cache.playerId, cache.ped

        -- The game counts stamina used, from 0 to 100. The strip shows what is left.
        local left = 100 - GetPlayerSprintStaminaRemaining(player)
        if left < STAMINA_SHOWS_BELOW or (staminaShown and left < 99.5) then
            staminaShown = true
            show('stamina', { value = math.floor(left + 0.5), max = 100, kind = 'stamina', glyph = 'stamina', lowBelow = STAMINA_LOW_BELOW })
        elseif staminaShown then
            staminaShown = false
            hide('stamina')
        end

        if IsPedSwimmingUnderWater(ped) then
            local seconds = math.max(0, GetPlayerUnderwaterTimeRemaining(player))
            if not airAtStart or seconds > airAtStart then airAtStart = math.max(seconds, 1) end

            show('air', { value = math.floor(seconds / airAtStart * 100 + 0.5), max = 100, kind = 'air', glyph = 'air', lowBelow = AIR_LOW_BELOW })
        elseif airAtStart then
            airAtStart = nil
            hide('air')
        end

        Wait(250)
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Cuffed
-- ---------------------------------------------------------------------------------------------

---@param on any
local function cuffed(on)
    if on == true then
        show('cuffed', { value = 1, max = 1, kind = 'state', label = 'Cuffed', glyph = 'cuffs' })
    else
        hide('cuffed')
    end
end

-- The police script keeps "in handcuffs" in the player's own record. qbx_core sends the whole
-- record to the player's game each time something in it changes.
RegisterNetEvent('QBCore:Player:SetPlayerData', function(data)
    cuffed(type(data) == 'table' and type(data.metadata) == 'table' and data.metadata.ishandcuffed)
end)

-- ---------------------------------------------------------------------------------------------
-- Start, and a change of character
-- ---------------------------------------------------------------------------------------------

local function readAll()
    local state = LocalPlayer.state
    food(state.hunger)
    water(state.thirst)
    stress(state.stress)

    if GetResourceState('qbx_core') == 'started' then
        local ok, data = pcall(function() return exports.qbx_core:GetPlayerData() end)
        cuffed(ok and type(data) == 'table' and type(data.metadata) == 'table' and data.metadata.ishandcuffed)
    end

    if GetResourceState('dps_core') == 'started' then
        conditions(exports.dps_core:GetInjuries())
    end
end

CreateThread(function()
    -- The HUD starts before dps_core. Give it a moment before the first read.
    Wait(2000)
    readAll()
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', readAll)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    for _, id in ipairs({ 'hunger', 'thirst', 'stress', 'bleeding', 'injured', 'cuffed' }) do hide(id) end
end)
