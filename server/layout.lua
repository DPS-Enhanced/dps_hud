-- dps_hud: the layout, on the server.
--
-- Where each part of the HUD sits is one setting for the whole city. An admin sets it from
-- their own game. It is kept here, sent to every player, and can be locked.
--
-- Every event here comes from a player's game, so nothing in it is trusted. The server decides
-- who is an admin, whether the layout is locked, and what a valid layout is.

local PARTS <const> = { 'map', 'top', 'rings', 'drive', 'warnings' }
local MOST <const> = 1.0
local KEY_LAYOUT <const>, KEY_LOCKED <const> = 'layout', 'layout_locked'
local ASK_GAP_MS <const> = 1000

---@type table<string, { x: number, y: number }>
local layout = {}
local locked = GetResourceKvpInt(KEY_LOCKED) == 1

---@type table<integer, integer>
local lastAsk = {}

---@param value any
---@return number? clean
local function cleanMove(value)
    if type(value) ~= 'number' or value ~= value then return nil end
    return math.max(-MOST, math.min(MOST, math.floor(value * 100000 + 0.5) / 100000))
end

---Builds a layout holding only the known parts and valid numbers. Anything else is dropped.
---@param given any
---@return table<string, { x: number, y: number }>? clean nil when a part is missing or wrong
local function cleanLayout(given)
    if type(given) ~= 'table' then return nil end

    local clean = {}
    for i = 1, #PARTS do
        local part = given[PARTS[i]]
        if type(part) ~= 'table' then return nil end

        local x, y = cleanMove(part.x), cleanMove(part.y)
        if not x or not y then return nil end

        clean[PARTS[i]] = { x = x, y = y }
    end

    return clean
end

-- The saved layout, or every part in its own place.
do
    local saved = GetResourceKvpString(KEY_LAYOUT)
    local ok, decoded = pcall(json.decode, saved or '')
    layout = ok and cleanLayout(decoded) or {}

    for i = 1, #PARTS do
        layout[PARTS[i]] = layout[PARTS[i]] or { x = 0.0, y = 0.0 }
    end
end

---@param src integer
---@return boolean
local function isAdmin(src)
    return IsPlayerAceAllowed(src, 'admin')
end

---@param src integer
---@return boolean tooSoon
local function tooSoon(src)
    local now = GetGameTimer()
    if lastAsk[src] and now - lastAsk[src] < ASK_GAP_MS then return true end
    lastAsk[src] = now
    return false
end

---@param src integer
---@param text string
---@param kind? 'inform' | 'error' | 'success'
local function tell(src, text, kind)
    TriggerClientEvent('ox_lib:notify', src, { title = 'HUD layout', description = text, type = kind or 'inform' })
end

RegisterNetEvent('dps_hud:layoutGet', function()
    local src = source
    if tooSoon(src) then return end

    TriggerClientEvent('dps_hud:layout', src, layout)
end)

RegisterNetEvent('dps_hud:layoutAsk', function(word)
    local src = source
    if tooSoon(src) then return end

    if not isAdmin(src) then
        tell(src, 'Only an admin can change the HUD layout.', 'error')
        return
    end

    if word == 'lock' or word == 'unlock' then
        locked = word == 'lock'
        SetResourceKvpInt(KEY_LOCKED, locked and 1 or 0)
        tell(src, locked and 'The layout is locked.' or 'The layout is unlocked.', 'success')
        print(('[dps_hud] layout %s by player %d'):format(locked and 'locked' or 'unlocked', src))
        return
    end

    if locked then
        tell(src, 'The layout is locked. Use /hudlayout unlock first.', 'error')
        return
    end

    TriggerClientEvent('dps_hud:layoutEdit', src)
end)

RegisterNetEvent('dps_hud:layoutSave', function(given)
    local src = source
    if tooSoon(src) or not isAdmin(src) or locked then return end

    local clean = cleanLayout(given)
    if not clean then return end

    layout = clean
    SetResourceKvp(KEY_LAYOUT, json.encode(layout))
    TriggerClientEvent('dps_hud:layout', -1, layout)

    tell(src, 'Kept for everyone. Use /hudlayout lock to stop it being moved.', 'success')
    print(('[dps_hud] layout saved by player %d: %s'):format(src, json.encode(layout)))
end)

AddEventHandler('playerDropped', function()
    lastAsk[source] = nil
end)
