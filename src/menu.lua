-- Main menu, shown before each fight. Keyboard, mouse and gamepad.
local config = require("src.config")
local Audio = require("src.audio")
local Display = require("src.display")
local Font = require("src.font")
local Music = require("src.music")
local U = require("src.util")

local Menu = { active = false, index = 1, openedAt = 0, stick = {} }

local M = config.menu
local X, W, Y0, STEP = 100, 280, 74, 16

-- Fine steps for short windows, coarse ones above config.menu.coarse_from.
local function adjustWindow(dir)
    local d = config.deflect
    local coarse = d.window > M.coarse_from or (d.window == M.coarse_from and dir > 0)
    d.window = U.clamp(d.window + dir * (coarse and M.coarse_step or M.window_step), M.window_min, M.window_max)
end

-- change: left/right on the row. confirm: enter/A/click (defaults to change(1)).
local ITEMS = {
    { label = "Start fight", confirm = function() Menu.onStart() end },
    { label = "Parry window", value = function() return config.deflect.window .. " ms" end,
        change = adjustWindow, confirm = function() end },
    { label = "After fight", value = function() return M.after_fight == "menu" and "Menu" or "Next trial" end,
        change = function() M.after_fight = M.after_fight == "menu" and "next" or "menu" end },
    { label = "Music", value = function() return Music.on and "On" or "Off" end,
        change = function() Music.toggle() end },
    { label = "Quit", confirm = function() love.event.quit() end },
}

function Menu.open()
    Menu.active = true
    Menu.index = 1
    Menu.openedAt = love.timer.getTime()
    love.keyboard.setKeyRepeat(true) -- hold left/right to scrub the parry window
end

function Menu.close()
    Menu.active = false
    Menu.held = nil
    love.keyboard.setKeyRepeat(false)
end

function Menu.action(a)
    local item = ITEMS[Menu.index]
    if a == "up" or a == "down" then
        Menu.index = (Menu.index - 1 + (a == "up" and -1 or 1)) % #ITEMS + 1
        Audio.play("click")
    elseif a == "left" or a == "right" then
        if item.change then
            item.change(a == "left" and -1 or 1)
            Audio.play("click")
        end
    elseif a == "confirm" then
        -- ignore buttons still being mashed from the fight that just ended
        if love.timer.getTime() - Menu.openedAt < 0.35 then return end
        if item.confirm then item.confirm() else item.change(1) Audio.play("click") end
    end
end

-- Holding left/right on a gamepad or the mouse repeats, like a held key.
local function hold(a)
    Menu.action(a)
    Menu.held = (a == "left" or a == "right") and { a = a, next = love.timer.getTime() + 0.4 } or nil
end

function Menu.release()
    Menu.held = nil
end

function Menu.update()
    local h, now = Menu.held, love.timer.getTime()
    if h and now >= h.next and Menu.index == 2 then -- the parry window row
        h.next = now + 0.05
        Menu.action(h.a)
    end
end

local KEYS = {
    up = "up", w = "up", down = "down", s = "down", left = "left", a = "left", right = "right", d = "right",
    ["return"] = "confirm", kpenter = "confirm", space = "confirm",
}
local PAD = { dpup = "up", dpdown = "down", dpleft = "left", dpright = "right", a = "confirm", start = "confirm" }

function Menu.keypressed(key, isrepeat)
    local a = KEYS[key]
    if a and not (isrepeat and a == "confirm") then Menu.action(a) end
end

function Menu.gamepadpressed(button)
    if PAD[button] then hold(PAD[button]) end
end

function Menu.gamepadaxis(axis, v)
    if axis ~= "leftx" and axis ~= "lefty" then return end
    local dir = math.abs(v) > 0.6 and U.sign(v) or (math.abs(v) < 0.4 and 0 or Menu.stick[axis])
    if dir ~= Menu.stick[axis] then
        Menu.stick[axis] = dir
        Menu.release()
        if dir and dir ~= 0 then
            hold(axis == "lefty" and (dir < 0 and "up" or "down") or (dir < 0 and "left" or "right"))
        end
    end
end

local function rowAt(sx, sy)
    local x, y = Display.toVirtual(sx, sy)
    local i = math.floor((y - Y0 + 4) / STEP) + 1
    if x >= X and x < X + W and ITEMS[i] then return i, x end
end

function Menu.mousemoved(sx, sy)
    Menu.index = rowAt(sx, sy) or Menu.index
end

function Menu.mousepressed(sx, sy, button)
    local i, x = rowAt(sx, sy)
    if button ~= 1 or not i then return end
    Menu.index = i
    if ITEMS[i].change then
        -- left arrow decreases, anywhere right of it increases
        hold(x < X + 170 and x >= X + 130 and "left" or "right")
    else
        Menu.action("confirm")
    end
end

function Menu.draw(game)
    local lg = love.graphics
    local text = Font.print
    local dim, gold = { 0.72, 0.72, 0.84 }, { 1, 0.88, 0.4 }

    text("Parry Testbed", 240, 20, gold, "center", 3)
    local note = game.banner and ("Last fight: " .. game.banner.text) or "Set the parry window, then start"
    text(note, 240, 50, dim, "center")

    lg.setColor(0.04, 0.03, 0.08)
    lg.rectangle("fill", X - 12, Y0 - 12, W + 24, #ITEMS * STEP + 38)
    lg.setColor(0.6, 0.58, 0.72)
    lg.rectangle("line", X - 10.5, Y0 - 10.5, W + 21, #ITEMS * STEP + 35)

    for i, item in ipairs(ITEMS) do
        local y = Y0 + (i - 1) * STEP
        local on = i == Menu.index
        if on then
            lg.setColor(0.42, 0.1, 0.16)
            lg.rectangle("fill", X - 6, y - 4, W + 12, STEP - 1)
        end
        local c = on and { 1, 1, 1 } or dim
        text(item.label, X + 4, y, c)
        if item.value then
            text(item.value(), X + 210, y, on and gold or c, "center")
            for _, side in ipairs({ -1, 1 }) do
                lg.setColor(on and gold or { 0.45, 0.43, 0.56 })
                local ax = X + 210 + side * 54
                for k = 0, 3 do lg.rectangle("fill", ax - side * k, y + 3 - k, 1, k * 2 + 1) end
            end
        end
    end

    -- timing strip: +-1000 ms around the impact, the gold part counts as a parry
    local y, cx = Y0 + #ITEMS * STEP + 4, X + 210
    local half = config.deflect.window / 2
    text(string.format("+/- %d ms from impact", half), X + 4, y, dim)
    lg.setColor(0.24, 0.22, 0.34)
    lg.rectangle("fill", cx - 50, y + 1, 101, 5)
    lg.setColor(0.98, 0.78, 0.28)
    local w = math.floor(half / 20 + 0.5)
    lg.rectangle("fill", cx - w, y + 1, w * 2 + 1, 5)
    lg.setColor(1, 1, 1)
    lg.rectangle("fill", cx, y - 1, 1, 9)

    text("Arrows / d-pad: choose and adjust   Enter / A: confirm", 240, 259, dim, "center")
end

return Menu
