-- dps_hud: the layout. Where each part of the HUD sits, set by an admin for the whole city.
--
-- An admin moves the parts of the HUD with the arrow keys and keeps the result. It is saved on
-- the server and sent to every player. Players never move anything. An admin can lock the
-- layout, and then it cannot be moved until an admin unlocks it.
--
--   /hudlayout            move the parts (admin)
--   /hudlayout lock       lock the layout (admin)
--   /hudlayout unlock     unlock it (admin)
--
-- Moving is done with keys read through the game. It does not take the keyboard or the mouse,
-- so the admin stays in control the whole time and cannot be trapped by it.
--
-- A move is kept as a share of the screen's height, so one layout fits every screen size.

---The parts that can be moved, in the order Tab steps through them.
PARTS = { 'map', 'top', 'rings', 'drive', 'warnings' }

local NAMES <const> = {
    map = 'the map and its ring',
    top = 'the job line and readouts',
    rings = 'the health rings',
    drive = 'the speedometer and fuel',
    warnings = 'the warnings',
}

---How far each part is moved from its own place: x to the right, y down.
---@type table<string, { x: number, y: number }>
Layout = {}
for i = 1, #PARTS do Layout[PARTS[i]] = { x = 0.0, y = 0.0 } end

-- Set when the layout changed. client/own.lua sees it, moves the map and tells the page.
LayoutChanged = false

local MOST <const> = 1.0   -- no part can be moved further than one screen height

---@param value any
---@return number? clean a move the page and the game can take
local function cleanMove(value)
    if type(value) ~= 'number' or value ~= value then return nil end
    return math.max(-MOST, math.min(MOST, value))
end

---Takes a layout from the server, or from the editor, and makes it the one in use.
---@param layout any
local function use(layout)
    if type(layout) ~= 'table' then return end

    for i = 1, #PARTS do
        local part = layout[PARTS[i]]
        local x, y = type(part) == 'table' and cleanMove(part.x), type(part) == 'table' and cleanMove(part.y)
        if x and y then Layout[PARTS[i]] = { x = x, y = y } end
    end

    LayoutChanged = true
end

RegisterNetEvent('dps_hud:layout', function(layout)
    use(layout)
end)

-- Ask for the city's layout once this player's game has started.
CreateThread(function()
    Wait(1500)
    TriggerServerEvent('dps_hud:layoutGet')
end)

-- The editor.
local UP <const>, DOWN <const>, LEFT <const>, RIGHT <const> = 172, 173, 174, 175
local NEXT <const> = 37                                              -- Tab
local FASTER <const>, KEEP <const>, UNDO <const> = 21, 191, 177     -- Shift, Enter, Backspace
local KEYS <const> = { UP, DOWN, LEFT, RIGHT, NEXT, KEEP, UNDO }

---The part being moved now, or nil. client/own.lua sends it to the page, which outlines it.
---@type string?
LayoutEditing = nil

local function copyLayout()
    local copy = {}
    for i = 1, #PARTS do copy[PARTS[i]] = { x = Layout[PARTS[i]].x, y = Layout[PARTS[i]].y } end
    return copy
end

---@param part string
local function showHelp(part)
    SetSlot('dps_hud', 'warning', 'layout', {
        text = ('Moving %s. Arrows move, Shift faster, Tab next part, Enter keeps for everyone, Backspace undoes.'):format(NAMES[part]),
        level = 'look',
    })
end

-- The server said this admin may move the layout.
RegisterNetEvent('dps_hud:layoutEdit', function()
    if LayoutEditing then return end

    local before, index = copyLayout(), 1
    LayoutEditing = PARTS[index]
    LayoutChanged = true
    showHelp(LayoutEditing)

    -- Sample values in every part, so each one can be seen while it is placed. The HUD is
    -- empty when the player is fine, and an empty part cannot be judged.
    ShowTestView('car')

    CreateThread(function()
        while LayoutEditing do
            for i = 1, #KEYS do DisableControlAction(0, KEYS[i], true) end

            -- One pixel a press. Five with Shift held.
            local _, screenHeight = GetActiveScreenResolution()
            local step = (IsControlPressed(0, FASTER) and 5 or 1) / screenHeight
            local part = Layout[LayoutEditing]
            local moved = true

            if IsDisabledControlJustPressed(0, UP) then part.y = math.max(-MOST, part.y - step)
            elseif IsDisabledControlJustPressed(0, DOWN) then part.y = math.min(MOST, part.y + step)
            elseif IsDisabledControlJustPressed(0, LEFT) then part.x = math.max(-MOST, part.x - step)
            elseif IsDisabledControlJustPressed(0, RIGHT) then part.x = math.min(MOST, part.x + step)
            elseif IsDisabledControlJustPressed(0, NEXT) then
                index = index % #PARTS + 1
                LayoutEditing = PARTS[index]
                showHelp(LayoutEditing)
            else
                moved = false
            end

            if moved then LayoutChanged = true end

            if IsDisabledControlJustPressed(0, KEEP) then
                LayoutEditing = nil
                TriggerServerEvent('dps_hud:layoutSave', copyLayout())
            elseif IsDisabledControlJustPressed(0, UNDO) then
                LayoutEditing = nil
                use(before)
            end

            Wait(0)
        end

        LayoutChanged = true
        ClearSlot('dps_hud', 'warning', 'layout')
        ShowTestView('off')
    end)
end)

RegisterCommand('hudlayout', function(_, args)
    local word = args[1] and args[1]:lower() or 'edit'
    if word ~= 'lock' and word ~= 'unlock' then word = 'edit' end

    -- The server decides who is an admin and whether the layout is locked.
    TriggerServerEvent('dps_hud:layoutAsk', word)
end, false)
