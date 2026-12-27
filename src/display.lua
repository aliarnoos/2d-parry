-- §2.2/2.3 static viewport: 480x270 canvas scaled to fill any window or screen, keeping 16:9
-- (black bars on other shapes). Whole-number scales (e.g. 1920x1080 = 4x) are pixel exact.
-- In between, the canvas is first enlarged with nearest filtering to the next whole number and
-- then smoothly reduced to size, so pixels stay sharp and even instead of varying in width.
local config = require("src.config")

local Display = { scale = 1, ox = 0, oy = 0, w = 0, h = 0 }

local VW, VH = config.virtual_w, config.virtual_h

function Display.init()
    love.graphics.setDefaultFilter("nearest", "nearest", 0)
    -- size used when not fullscreen: 80% of the desktop
    local dw, dh = love.window.getDesktopDimensions()
    local s = math.max(1, 0.8 * math.min(dw / VW, dh / VH))
    love.window.setMode(math.floor(VW * s), math.floor(VH * s), {
        resizable = true, vsync = 0, minwidth = VW, minheight = VH,
        highdpi = true, usedpiscale = false, -- draw in real screen pixels
    })
    -- a separate step: asking for both at once can leave the picture at the windowed size
    if config.fullscreen then love.window.setFullscreen(true, "desktop") end
    love.graphics.setLineStyle("rough")
    Display.canvas = love.graphics.newCanvas(VW, VH)
    Display.resize(love.graphics.getDimensions())
end

function Display.resize(w, h)
    Display.w, Display.h = w, h
    local scale = math.min(w / VW, h / VH)
    Display.scale = scale
    Display.ox = math.floor((w - VW * scale) / 2 + 0.5)
    Display.oy = math.floor((h - VH * scale) / 2 + 0.5)

    local whole = math.ceil(scale - 1e-6)
    if Display.big then Display.big:release() end
    Display.big = nil
    if whole - scale > 1e-6 then
        Display.whole = whole
        Display.big = love.graphics.newCanvas(VW * whole, VH * whole)
        Display.big:setFilter("linear", "linear")
    end
end

function Display.toggleFullscreen()
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
end

function Display.begin()
    -- checked every frame, so no resize or monitor change can be missed
    local w, h = love.graphics.getDimensions()
    if w ~= Display.w or h ~= Display.h then Display.resize(w, h) end
    love.graphics.setCanvas(Display.canvas)
    love.graphics.clear(0, 0, 0, 1)
end

function Display.finish()
    local lg = love.graphics
    lg.setColor(1, 1, 1, 1)
    if Display.big then
        lg.setCanvas(Display.big)
        lg.draw(Display.canvas, 0, 0, 0, Display.whole, Display.whole)
    end
    lg.setCanvas()
    lg.clear(0, 0, 0, 1)
    if Display.big then
        local s = Display.scale / Display.whole
        lg.draw(Display.big, Display.ox, Display.oy, 0, s, s)
    else
        lg.draw(Display.canvas, Display.ox, Display.oy, 0, Display.scale, Display.scale)
    end
end

-- screen -> virtual coordinates (mouse)
function Display.toVirtual(x, y)
    return (x - Display.ox) / Display.scale, (y - Display.oy) / Display.scale
end

return Display
