-- dps_hud: the page's side of the command box.
--
-- The command box, the bubbles over heads and the minimap ring belong to dps_chat. They are
-- drawn on the HUD's page, so the city needs one page for all of this and not two. Every page a
-- resource opens is one more layer over the game.
--
-- This file is only the bridge. dps_chat keeps every rule: which commands a player sees, what a
-- command does, who gets a bubble. Here its messages are passed to the page, the page's answers
-- are passed back, and keyboard focus is given and taken when it asks.

local OWNER <const> = 'dps_chat'

---Sends a message to the command box part of the page.
---@param message table
exports('ChatPage', function(message)
    if GetInvokingResource() ~= OWNER or type(message) ~= 'table' then return end
    message.part = 'chat'
    SendNUIMessage(message)
end)

---Gives the page the keyboard and the cursor, or takes them back.
---@param keyboard boolean
---@param cursor boolean
exports('ChatFocus', function(keyboard, cursor)
    if GetInvokingResource() ~= OWNER then return end
    SetNuiFocus(keyboard == true, cursor == true)
end)

-- What the page reports: a command to run, the box closed, the box or the ring was moved, and
-- "ready", which says the text field really has the keyboard. dps_chat waits for "ready" and
-- takes the keyboard back if it does not come.
for _, name in ipairs({ 'run', 'close', 'editDone', 'ringDone', 'ready' }) do
    RegisterNUICallback('chat_' .. name, function(data, cb)
        cb({ ok = true })
        TriggerEvent('dps_hud:chat', name, type(data) == 'table' and data or {})
    end)
end

-- If dps_chat stops while its box is open, do not leave the player without their keyboard.
AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= OWNER then return end
    SetNuiFocus(false, false)
    SendNUIMessage({ part = 'chat', action = 'close' })
    SendNUIMessage({ part = 'chat', action = 'bubbles', list = {} })
end)
