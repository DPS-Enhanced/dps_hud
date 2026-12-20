-- dps_hud: the four slots.
--
-- A script sends plain values. The HUD decides how they look, where they sit and when they fade.
--
--   dial      a number, a unit, a ring       speed, altitude, fuel
--   readout   a label and a value            Lap 2 of 5
--   tracker   one line for what you are doing now
--   warning   lights up, then clears
--
-- Scripts do not call this file. They call dps_core (Hud, HudClear, HudFor, HudClearFor), and
-- dps_core calls the two exports at the bottom with the name of the script that asked. That
-- name is the owner. A script can only change or clear what it owns.
--
-- Nothing a script sends can carry a colour, a size, a position or markup: only the fields
-- listed for each slot are read, and every piece of text is cut to plain characters.

local SLOTS <const> = { dial = true, readout = true, tracker = true, warning = true }

---How many of each slot show at once. The rest wait their turn.
---Dials are the status strip and the vehicle's bar together. An aircraft alone is speed, fuel,
---height and climb, beside health and armour, so four was too few.
local SHOWN <const> = { dial = 8, readout = 3, tracker = 1, warning = 3 }
---The most readouts one script may have on screen, so one script cannot push another's off.
local READOUTS_PER_OWNER <const> = 2
---A countdown in its last seconds jumps the queue.
local URGENT_SECONDS <const> = 30
---How long a quiet dial stays after its value moved.
local QUIET_LINGER_MS <const> = 4000
---The most updates one script may send in a second.
local UPDATES_PER_SECOND <const> = 20
---The most things one script may have set at once.
local PER_OWNER <const> = 24

local DIAL_KINDS <const> = {
    speed = true, altitude = true, climb = true, fuel = true, heading = true, health = true, armour = true,
    hunger = true, thirst = true, stress = true, air = true, stamina = true, depth = true,
    -- A fact about the player and not a level, such as being cuffed: a word with no fill.
    state = true,
}
local LEVELS <const> = { quiet = 0, look = 1, now = 2 }
local OWN <const> = 'dps_hud'

---@class HudEntry
---@field owner string
---@field slot string
---@field id string
---@field v table the cleaned values
---@field order integer
---@field movedAt integer? when a quiet dial last moved

---@type table<string, HudEntry>
local entries = {}
local order = 0
local dirty = true
---Hidden while the player is down: a job is not over because you were shot.
local down = false

---@type table<string, { count: integer, at: integer }>
local spent = {}

-- ---------------------------------------------------------------------------------------------
-- Cleaning what a script sent
-- ---------------------------------------------------------------------------------------------

---@param value any
---@param limit integer
---@return string? text plain text, or nil when there is nothing usable
local function text(value, limit)
    if type(value) == 'number' then value = tostring(value) end
    if type(value) ~= 'string' then return nil end

    local clean = value:gsub('[%c<>]', ' '):gsub('~%a~', ''):gsub('%s+', ' '):gsub('^ ', '')
    clean = clean:sub(1, limit)
    return clean:find('%S') and clean or nil
end

---@param value any
---@return number? number a real, finite number
local function number(value)
    value = tonumber(value)
    if not value or value ~= value or math.abs(value) == math.huge then return nil end
    return value
end

---@param value any
---@return string? glyph a name from the HUD's own list. The page ignores a name it does not know.
local function glyph(value)
    return type(value) == 'string' and value:match('^[a-z_]+$') and #value <= 24 and value or nil
end

---Reads only the fields a slot takes. Anything else a script sent is dropped here.
---@param slot string
---@param values table
---@param before table? what this entry held, for a clock that is being stopped
---@return table? clean nil when the values are not usable
local function clean(slot, values, before)
    if slot == 'tracker' then
        local line = text(values.text, 80)
        return line and { text = line } or nil
    end

    if slot == 'warning' then
        local line = text(values.text, 40)
        if not line then return nil end

        local seconds = number(values.seconds)
        return {
            text = line,
            level = LEVELS[values.level] and values.level or 'look',
            glyph = glyph(values.glyph),
            seconds = seconds and math.max(1, math.min(seconds, 3600)) or nil,
        }
    end

    if slot == 'readout' then
        local label = text(values.label, 24)
        local out = { label = label, glyph = glyph(values.glyph) }
        local down, up = number(values.countdown), number(values.countup)

        if values.stop == true and before and before.clock then
            -- Freeze the clock where it is. The HUD only shows it. It decides nothing.
            out.label = label or before.label
            out.clock = { mode = before.clock.mode, base = before.clock.base, at = before.clock.at, stopped = GetGameTimer() }
            if before.clock.stopped then out.clock.stopped = before.clock.stopped end
        elseif down then
            out.clock = { mode = 'down', base = math.max(0, math.min(down, 359999)), at = GetGameTimer() }
        elseif up then
            out.clock = { mode = 'up', base = math.max(0, math.min(up, 359999)), at = GetGameTimer() }
        else
            out.value = text(values.value, 32)
            if not out.value then return nil end
        end

        return (out.label or out.value or out.clock) and out or nil
    end

    -- dial
    local value = number(values.value)
    if not value then return nil end

    local kind = DIAL_KINDS[values.kind] and values.kind or nil
    return {
        value = value,
        max = number(values.max),
        kind = kind,
        -- For speed the script sends a raw value and no unit. The HUD picks the unit.
        unit = kind ~= 'speed' and text(values.unit, 8) or nil,
        label = text(values.label, 16),
        glyph = glyph(values.glyph),
        lowBelow = number(values.lowBelow),
        highAbove = number(values.highAbove),
        quiet = values.quiet == true,
        water = values.water == true,
    }
end

---@param a table
---@param b table
---@return boolean same whether two sets of cleaned values say the same thing
local function same(a, b)
    for k, v in pairs(a) do
        if type(v) ~= 'table' and b[k] ~= v then return false end
    end
    for k, v in pairs(b) do
        if type(v) ~= 'table' and a[k] ~= v then return false end
    end
    return (a.clock == nil) == (b.clock == nil)
end

-- ---------------------------------------------------------------------------------------------
-- Setting and clearing
-- ---------------------------------------------------------------------------------------------

---@param owner string
---@return boolean allowed false when this script has sent too much this second
local function withinRate(owner)
    if owner == OWN then return true end

    local now = GetGameTimer()
    local bucket = spent[owner]
    if not bucket or now - bucket.at >= 1000 then
        spent[owner] = { count = 1, at = now }
        return true
    end

    bucket.count += 1
    return bucket.count <= UPDATES_PER_SECOND
end

---@param owner string
---@param slot string
---@param id string
---@return string key
local function keyOf(owner, slot, id)
    return ('%s\n%s\n%s'):format(owner, slot, id)
end

---@param owner string the script that owns it
---@param slot string
---@param id string
---@param values table
---@return boolean shown
function SetSlot(owner, slot, id, values)
    if type(owner) ~= 'string' or not SLOTS[slot] or type(values) ~= 'table' then return false end

    id = text(id, 32)
    if not id or not withinRate(owner) then return false end

    local key = keyOf(owner, slot, id)
    local entry = entries[key]
    local cleaned = clean(slot, values, entry and entry.v)
    if not cleaned then return false end

    if entry then
        -- Setting it again with the same values does nothing. This is what stops a script that
        -- repeats a warning every half second from flooding the screen.
        if same(entry.v, cleaned) and not (cleaned.clock and values.stop ~= true and (values.countdown or values.countup)) then
            return true
        end

        if slot == 'dial' and entry.v.value ~= cleaned.value then entry.movedAt = GetGameTimer() end
        -- The newest tracker wins, so one that changes moves to the front.
        if slot == 'tracker' then
            order += 1
            entry.order = order
        end

        entry.v = cleaned
    else
        local held = 0
        for _, other in pairs(entries) do
            if other.owner == owner then held += 1 end
        end
        if held >= PER_OWNER and owner ~= OWN then return false end

        order += 1
        entries[key] = { owner = owner, slot = slot, id = id, v = cleaned, order = order, movedAt = GetGameTimer() }
        entry = entries[key]
    end

    if slot == 'warning' then
        entry.until_ = cleaned.seconds and (GetGameTimer() + cleaned.seconds * 1000) or nil
    end

    dirty = true
    return true
end

---@param owner string
---@param slot string
---@param id string
---@return boolean cleared
function ClearSlot(owner, slot, id)
    if type(owner) ~= 'string' or not SLOTS[slot] then return false end

    id = text(id, 32)
    if not id then return false end

    local key = keyOf(owner, slot, id)
    if not entries[key] then return false end

    entries[key] = nil
    dirty = true
    return true
end

---Clears everything a script set. With no owner, everything that any script set: the HUD's own
---parts stay, because they are redrawn from the game anyway.
---@param owner string?
function ClearOwner(owner)
    for key, entry in pairs(entries) do
        if (owner and entry.owner == owner) or (not owner and entry.owner ~= OWN) then
            entries[key] = nil
            dirty = true
        end
    end
end

---@param isDown boolean
function SetDown(isDown)
    if down == isDown then return end
    down = isDown
    dirty = true
end

-- Only dps_core may call these. It passes the name of the script that asked.
exports('Set', function(owner, slot, id, values)
    if GetInvokingResource() ~= 'dps_core' then return false end
    return SetSlot(owner, slot, id, values)
end)

exports('Clear', function(owner, slot, id)
    if GetInvokingResource() ~= 'dps_core' then return false end
    return ClearSlot(owner, slot, id)
end)

-- When a script stops, everything it set is cleared.
AddEventHandler('onClientResourceStop', function(resource)
    ClearOwner(resource)
    spent[resource] = nil
end)

-- ---------------------------------------------------------------------------------------------
-- Deciding what shows
-- ---------------------------------------------------------------------------------------------

---@param entry HudEntry
---@param now integer
---@return number? seconds what a readout's clock reads now
local function clockNow(entry, now)
    local clock = entry.v.clock
    if not clock then return nil end

    local ran = ((clock.stopped or now) - clock.at) / 1000
    if clock.mode == 'down' then return math.max(0, clock.base - ran) end
    return clock.base + ran
end

---@param v table a dial's values
---@return string? level 'look' when it is past a mark, 'now' when it is far past
local function dialLevel(v)
    if v.lowBelow and v.value < v.lowBelow then
        return v.value < v.lowBelow / 2 and 'now' or 'look'
    end
    if v.highAbove and v.value > v.highAbove then
        local span = (v.max or v.highAbove * 1.25) - v.highAbove
        return (span > 0 and v.value > v.highAbove + span / 2) and 'now' or 'look'
    end
end

---Builds what the page should draw right now.
---@return table state
---@return boolean ticking true while something on screen depends on the time
local function visible()
    local now = GetGameTimer()
    local dials, readouts, trackers, warnings = {}, {}, {}, {}
    local ticking = false

    for key, entry in pairs(entries) do
        local v = entry.v

        if entry.slot == 'warning' then
            if entry.until_ and now >= entry.until_ then
                entries[key] = nil
            else
                if entry.until_ then ticking = true end
                warnings[#warnings + 1] = entry
            end
        elseif entry.slot == 'tracker' then
            trackers[#trackers + 1] = entry
        elseif entry.slot == 'readout' then
            readouts[#readouts + 1] = entry
        else
            local level = dialLevel(v)
            local lingering = now - (entry.movedAt or 0) < QUIET_LINGER_MS
            if v.quiet and lingering then ticking = true end
            -- A quiet dial hides while its value is fine. It shows when it crosses a mark, or
            -- for a few seconds after it moves.
            if not v.quiet or level or lingering then
                dials[#dials + 1] = entry
            end
        end
    end

    table.sort(warnings, function(a, b)
        if LEVELS[a.v.level] ~= LEVELS[b.v.level] then return LEVELS[a.v.level] > LEVELS[b.v.level] end
        return a.order < b.order
    end)
    table.sort(trackers, function(a, b) return a.order > b.order end)
    table.sort(dials, function(a, b)
        if (a.owner == OWN) ~= (b.owner == OWN) then return a.owner == OWN end
        return a.order < b.order
    end)
    table.sort(readouts, function(a, b)
        local ua = (a.v.clock and a.v.clock.mode == 'down' and not a.v.clock.stopped and clockNow(a, now) <= URGENT_SECONDS) == true
        local ub = (b.v.clock and b.v.clock.mode == 'down' and not b.v.clock.stopped and clockNow(b, now) <= URGENT_SECONDS) == true
        if ua ~= ub then return ua end
        return a.order < b.order
    end)

    local state = { down = down, dials = {}, readouts = {}, warnings = {} }

    for i = 1, math.min(#dials, SHOWN.dial) do
        local e = dials[i]
        state.dials[i] = {
            key = e.owner .. '/' .. e.id, value = e.v.value, max = e.v.max, kind = e.v.kind, unit = e.v.unit,
            label = e.v.label, glyph = e.v.glyph, level = dialLevel(e.v),
        }
    end

    local perOwner = {}
    for i = 1, #readouts do
        local e = readouts[i]
        perOwner[e.owner] = (perOwner[e.owner] or 0) + 1
        if perOwner[e.owner] <= READOUTS_PER_OWNER and #state.readouts < SHOWN.readout then
            local clock = e.v.clock
            if clock and not clock.stopped then ticking = true end
            state.readouts[#state.readouts + 1] = {
                key = e.owner .. '/' .. e.id, label = e.v.label, value = e.v.value, glyph = e.v.glyph,
                clock = clock and { mode = clock.mode, seconds = clockNow(e, now), running = not clock.stopped } or nil,
            }
        end
    end

    for i = 1, math.min(#warnings, SHOWN.warning) do
        local e = warnings[i]
        state.warnings[i] = { key = e.owner .. '/' .. e.id, text = e.v.text, level = e.v.level, glyph = e.v.glyph }
    end

    if trackers[1] then state.tracker = { key = trackers[1].owner .. '/' .. trackers[1].id, text = trackers[1].v.text } end

    return state, ticking
end

-- One loop sends the page what to draw, and only when something changed. While nothing on
-- screen depends on the time it sleeps for a second at a stretch.
CreateThread(function()
    local sent

    while true do
        local state, ticking = visible()

        if dirty or ticking then
            dirty = false
            local packed = json.encode(state)
            if packed ~= sent then
                sent = packed
                SendNUIMessage({ action = 'state', state = state })
            end
        end

        -- Sleep, but wake at once when something is set. While a clock or a fading dial is on
        -- screen, look again five times a second. Otherwise once a second.
        local waited, longest = 0, ticking and 200 or 1000
        while not dirty and waited < longest do
            Wait(50)
            waited += 50
        end
    end
end)
