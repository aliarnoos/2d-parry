local config = require("src.config")
local Clock = require("src.clock")
local Input = require("src.input")
local Audio = require("src.audio")
local Music = require("src.music")
local FX = require("src.fx")
local Display = require("src.display")
local Arena = require("src.arena")
local HUD = require("src.hud")
local Font = require("src.font")
local BossArt = require("src.boss_art")
local PlayerArt = require("src.player_art")
local Game = require("src.game")
local Menu = require("src.menu")

local game

function love.load()
    love.keyboard.setKeyRepeat(false)
    Display.init()
    Audio.load()
    Music.load()
    FX.init()
    Font.load()
    Arena.load()
    BossArt.load()
    PlayerArt.load()
    Clock.init(config.tick_hz, config.max_lag_ms)
    for _, js in ipairs(love.joystick.getJoysticks()) do Input.joystickadded(js) end
    game = Game.new(Clock.now)
    Menu.onStart = function()
        Menu.close()
        Input.releaseAll()
        Audio.play("parry")
        game:startTrial(Clock.now)
    end
    Menu.open()
end

local function openMenu()
    game:abandon(Clock.now)
    Menu.open()
end

function love.update()
    Clock.advance(function(T, dt) game:tick(T, dt) end)
    if Menu.active then Menu.update() end
    if game.state == "waiting" and not Menu.active then openMenu() end
end

function love.draw()
    local T = Clock.now
    Display.begin()
    Arena.draw()
    game.boss:draw(T)
    game.player:draw(T)
    FX.draw(T)
    if Menu.active then
        Menu.draw(game)
    else
        HUD.drawWorld(game, T)
        HUD.drawOverlay(game, T)
    end
    if HUD.help then HUD.drawHelp() end
    Display.finish()
end

local function system(action)
    if Menu.active and (action == "restart" or action == "mode") then return end
    if action == "back" then
        if HUD.help then HUD.help = false
        elseif Menu.active then love.event.quit()
        else openMenu() end
    elseif action == "restart" then
        game:restart(Clock.now)
    elseif action == "mode" then
        game.sequencer:toggleMode()
        game:restart(Clock.now)
    elseif action == "help" then
        HUD.help = not HUD.help
    elseif action == "music" then
        Music.toggle()
    elseif action == "debug" then
        HUD.debug = not HUD.debug
    elseif action == "fullscreen" then
        Display.toggleFullscreen()
    end
end

local systemKeys = {
    escape = "back", r = "restart", m = "mode",
    f1 = "help", f2 = "music", f3 = "debug", f11 = "fullscreen",
}

function love.keypressed(key, _, isrepeat)
    if systemKeys[key] and not isrepeat then return system(systemKeys[key]) end
    if Menu.active then return Menu.keypressed(key, isrepeat) end
    Input.keypressed(key, isrepeat)
end

function love.keyreleased(key) Input.keyreleased(key) end

function love.mousemoved(x, y)
    if Menu.active then Menu.mousemoved(x, y) end
end

function love.mousepressed(x, y, button)
    if Menu.active then return Menu.mousepressed(x, y, button) end
    Input.mousepressed(button)
end

function love.mousereleased(_, _, button)
    Menu.release()
    Input.mousereleased(button)
end

function love.gamepadpressed(js, button)
    if Menu.active then return Menu.gamepadpressed(button) end
    if button == "start" then return system("restart") end
    if button == "back" then return system("mode") end
    Input.gamepadpressed(js, button)
end

function love.gamepadaxis(_, axis, v)
    if Menu.active then Menu.gamepadaxis(axis, v) end
end

function love.gamepadreleased(js, button)
    Menu.release()
    Input.gamepadreleased(js, button)
end

function love.focus(f)
    if not f then Input.releaseAll() end
end

function love.joystickadded(js) Input.joystickadded(js) end
function love.joystickremoved(js) Input.joystickremoved(js) end
function love.resize(w, h) Display.resize(w, h) end
