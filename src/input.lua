-- Keyboard, mouse and Xbox (SDL gamepad) input.
-- Presses are queued with a timestamp taken the moment the callback fires;
-- the simulation drains them tick by tick. Held state (movement, guard) is polled.
local Clock = require("src.clock")
local config = require("src.config")

local Input = {
    queue = {},
    joystick = nil,
    device = "keyboard", -- last device used: "keyboard" | "mouse" | "gamepad"
}

Input.keys = {
    left = { "a", "left" },
    right = { "d", "right" },
    deflect = { "k", "lshift", "rshift" },
    attack = { "j" },
    dodge = { "space", "l" },
    jump = { "w", "up" },
}

-- love mouse buttons: 1 left, 2 right, 3 middle, 4/5 side buttons
Input.mouse = { [1] = "attack", [2] = "deflect", [3] = "dodge", [4] = "dodge", [5] = "dodge" }

-- SDL gamepad names (Xbox layout): LB, RB, B, A
Input.pad = { leftshoulder = "deflect", rightshoulder = "attack", b = "dodge", a = "jump" }

local keyToAction = {}
for action, list in pairs(Input.keys) do
    if action ~= "left" and action ~= "right" then
        for _, k in ipairs(list) do keyToAction[k] = action end
    end
end

-- Guard (deflect held) is tracked from the same timestamped stream as presses,
-- so a button that goes down mid-frame is never seen as "held" before its press.
Input.held = {}

local function push(action, src)
    Input.queue[#Input.queue + 1] = { a = action, t = Clock.real(), src = src }
end

function Input.keypressed(key, isrepeat)
    if isrepeat then return end
    local action = keyToAction[key]
    if action then
        Input.device = "keyboard"
        push(action, "k:" .. key)
    elseif key == "a" or key == "d" or key == "left" or key == "right" then
        Input.device = "keyboard"
    end
end

function Input.keyreleased(key)
    if keyToAction[key] == "deflect" then push("release", "k:" .. key) end
end

function Input.mousepressed(button)
    local action = Input.mouse[button]
    if action then
        Input.device = "mouse"
        push(action, "m:" .. button)
    end
end

function Input.mousereleased(button)
    if Input.mouse[button] == "deflect" then push("release", "m:" .. button) end
end

function Input.gamepadpressed(js, button)
    Input.joystick = js
    Input.device = "gamepad"
    local action = Input.pad[button]
    if action then push(action, "g:" .. button) end
end

function Input.gamepadreleased(_, button)
    if Input.pad[button] == "deflect" then push("release", "g:" .. button) end
end

-- Window lost focus: release events may never arrive.
function Input.releaseAll()
    Input.held = {}
end

function Input.joystickadded(js)
    if js:isGamepad() and not Input.joystick then
        Input.joystick = js
    end
end

function Input.joystickremoved(js)
    for src in pairs(Input.held) do
        if src:sub(1, 2) == "g:" then Input.held[src] = nil end
    end
    if Input.joystick == js then
        Input.joystick = nil
        for _, other in ipairs(love.joystick.getJoysticks()) do
            if other:isGamepad() and other:isConnected() then
                Input.joystick = other
                break
            end
        end
    end
end

-- Calls fn(action, t) for every queued press stamped at or before sim time T.
function Input.drain(T, fn)
    local q = Input.queue
    if #q == 0 then return end
    local keep = {}
    local real = Clock.real()
    for i = 1, #q do
        local e = q[i]
        if e.t > real then e.t = T end -- stamped before a stall skip; clamp
        if e.t <= T then
            if e.a == "deflect" then
                Input.held[e.src] = true
                fn(e.a, e.t)
            elseif e.a == "release" then
                Input.held[e.src] = nil
            else
                fn(e.a, e.t)
            end
        else
            keep[#keep + 1] = e
        end
    end
    Input.queue = keep
end

-- Drop queued presses (trial reset). Releases are kept so held state stays correct.
function Input.clear()
    local keep = {}
    for _, e in ipairs(Input.queue) do
        if e.a == "release" then keep[#keep + 1] = e end
    end
    Input.queue = keep
end

local function anyKeyDown(list)
    return love.keyboard.isDown(unpack(list))
end

-- Horizontal movement in [-1, 1]. Only the left stick X / d-pad are read (§2.3).
function Input.moveAxis()
    local kb = (anyKeyDown(Input.keys.right) and 1 or 0) - (anyKeyDown(Input.keys.left) and 1 or 0)
    if kb ~= 0 then return kb end
    local js = Input.joystick
    if js and js:isConnected() then
        if js:isGamepadDown("dpright") then return 1 end
        if js:isGamepadDown("dpleft") then return -1 end
        local x = js:getGamepadAxis("leftx")
        local dz = config.input.deadzone
        if math.abs(x) > dz then
            local s = x > 0 and 1 or -1
            return s * math.min(1, (math.abs(x) - dz) / (1 - dz))
        end
    end
    return 0
end

function Input.guardHeld()
    return next(Input.held) ~= nil
end

function Input.deviceLabel()
    if Input.device == "gamepad" then
        local js = Input.joystick
        return "Controller" .. (js and (": " .. js:getName()) or "")
    elseif Input.device == "mouse" then
        return "Keyboard + Mouse"
    end
    return "Keyboard"
end

return Input
