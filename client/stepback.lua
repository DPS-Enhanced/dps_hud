-- DPS HUD: stepping back.
--
-- The HUD is a page laid over the game, not part of the game's own HUD. When a photo tool, a
-- cutscene or a character creator tells the game to hide its HUD, the page never hears it and
-- stays on top. So the HUD watches the game and steps back, the whole page faded out, whenever:
--
--   1. any script hides the game's HUD (DisplayHud(false) or HideHudAndRadarThisFrame),
--   2. the screen is faded to black, or fading,
--   3. a cutscene or a character switch is playing,
--   4. one of our scripts asks: exports.dps_hud:Away('owner', true), and false to let go.
--
-- It comes back when all of them have cleared. A camera being moved is not on the list on
-- purpose: the fleet workshop and some menus use cameras where the HUD is wanted.
--
-- StepBackTick() is called from the every-frame loop in client/own.lua. HideHudAndRadarThisFrame
-- only lasts one frame, and scripts run in an order nobody controls, so one frame that says
-- "shown" is not believed: the game's HUD must stay shown for LET_GO_MS before the HUD returns.

local LET_GO_MS <const> = 300

---Who asked the HUD to step back: owner name to the resource that asked.
---@type table<string, string>
local asked = {}

local hiddenSeenAt = -LET_GO_MS
local current -- the reason the HUD is stepped back now, or nil when it is shown

---True while the HUD is stepped back. client/own.lua keeps the minimap off while it is.
StepBack = false

---Why the HUD should step back this frame, or nil.
---@return string?
local function reason()
    local now = GetGameTimer()
    if IsHudHidden() then hiddenSeenAt = now end
    if now - hiddenSeenAt < LET_GO_MS then return 'the game hud is hidden' end

    if IsScreenFadedOut() or IsScreenFadingOut() then return 'the screen is faded' end
    if IsCutsceneActive() or IsCutscenePlaying() then return 'a cutscene is playing' end
    if IsPlayerSwitchInProgress() then return 'a character switch is playing' end

    local owner = next(asked)
    if owner then return ('%s asked'):format(owner) end
    return nil
end

function StepBackTick()
    local why = reason()
    if why == current then return end

    -- A change of reason while stepped back needs no message; only back and forth does.
    local wasBack = current ~= nil
    current = why
    if wasBack == (why ~= nil) then return end

    StepBack = why ~= nil
    SendNUIMessage({ action = 'stepback', on = StepBack })
    HudLog(StepBack and ('hud steps back: %s'):format(why) or 'hud is back')
end

---Asks the HUD to step back, or lets it come back. Each owner is counted on its own, so two
---scripts can hold it back at once and it returns only when both have let go.
---@param owner string a name for whoever asks, such as 'fleet' or 'clothing'
---@param on boolean
exports('Away', function(owner, on)
    if type(owner) ~= 'string' or owner == '' then return end
    asked[owner] = on and (GetInvokingResource() or GetCurrentResourceName()) or nil
end)

-- A script that stops while holding the HUD back lets go of it.
AddEventHandler('onClientResourceStop', function(resource)
    for owner, by in pairs(asked) do
        if by == resource then asked[owner] = nil end
    end
end)
