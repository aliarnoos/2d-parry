-- §2.1 single-screen arena: flat floor, two walls, no scrolling.
-- The moonlit courtyard is painted once into a texture and never animates, in muted
-- low-contrast tones, so nothing behind the fighters competes with their motion.
local config = require("src.config")

local Arena = {}

local BAYER = {
    { 0, 8, 2, 10 }, { 12, 4, 14, 6 }, { 3, 11, 1, 9 }, { 15, 7, 13, 5 },
}

local function rgb(hex)
    return { math.floor(hex / 65536) % 256 / 255, math.floor(hex / 256) % 256 / 255, hex % 256 / 255 }
end

local SKY = { rgb(0x10122A), rgb(0x171A36), rgb(0x202342), rgb(0x2B2C4E), rgb(0x383556) }
local MOON = { rgb(0x4A4A6C), rgb(0x5E5F80), rgb(0x74768F) }
local RIDGE_FAR, RIDGE_NEAR = rgb(0x262847), rgb(0x1D1E38)
local ROOF, ROOF_LIT, HALL = rgb(0x15152A), rgb(0x2C2D4A), rgb(0x1B1B33)
local WALL = { rgb(0x23233B), rgb(0x2B2B45), rgb(0x34344F) }
local STONE = { rgb(0x2E2F42), rgb(0x3A3B4F), rgb(0x47485C), rgb(0x5C5D70) }
local WOOD = { rgb(0x17111C), rgb(0x2A1D28), rgb(0x3E2A33), rgb(0x553A3D) }
local BRASS = rgb(0x8A6B3C)

local function paint()
    local W, H = config.virtual_w, config.virtual_h
    local fy = config.arena.floor_y
    local img = love.image.newImageData(W, H)
    local function px(x, y, c)
        x, y = math.floor(x), math.floor(y)
        if x >= 0 and y >= 0 and x < W and y < H then img:setPixel(x, y, c[1], c[2], c[3], 1) end
    end
    local function rect(x, y, w, h, c)
        for j = y, y + h - 1 do for i = x, x + w - 1 do px(i, j, c) end end
    end
    -- ordered dither between neighbouring colours of a ramp, v in [0, 1]
    local function dither(ramp, v, x, y)
        local f = math.max(0, math.min(0.9999, v)) * (#ramp - 1)
        local i = math.floor(f)
        local t = (BAYER[y % 4 + 1][x % 4 + 1] + 0.5) / 16
        return ramp[math.min(#ramp, i + 1 + (f - i > t and 1 or 0))]
    end

    for y = 0, fy - 1 do
        for x = 0, W - 1 do px(x, y, dither(SKY, y / 175, x, y)) end
    end

    local mx, my, mr = 362, 78, 27
    for y = my - mr, my + mr do
        for x = mx - mr, mx + mr do
            local dx, dy = x - mx, y - my
            if dx * dx + dy * dy <= mr * mr then
                px(x, y, dither(MOON, 0.75 - (dx + dy) / (mr * 3.2), x, y))
            end
        end
    end

    for x = 0, W - 1 do
        local far = 138 - 20 * math.sin(x / 71 + 0.6) - 8 * math.sin(x / 23) - 2 * math.sin(x / 7)
        for y = math.floor(far), fy - 1 do px(x, y, RIDGE_FAR) end
        local near = 162 - 12 * math.sin(x / 53 + 2.4) - 4 * math.sin(x / 13)
        for y = math.floor(near), fy - 1 do px(x, y, RIDGE_NEAR) end
    end

    -- pagoda silhouette
    local cx = 104
    rect(cx - 1, 62, 2, 14, ROOF)
    local y = 76
    for tier = 1, 4 do
        local half = 16 + tier * 6
        for j = 0, 7 do
            local w = math.floor(half * (0.45 + 0.55 * (j / 7) ^ 1.6))
            rect(cx - w, y + j, w * 2, 1, ROOF)
        end
        rect(cx - half, y + 7, half * 2, 1, ROOF_LIT)
        px(cx - half - 1, y + 6, ROOF_LIT) px(cx + half, y + 6, ROOF_LIT)
        local body = 9 + tier * 4
        rect(cx - body, y + 8, body * 2, 17, HALL)
        for i = -body + 3, body - 4, 6 do rect(cx + i, y + 12, 2, 13, ROOF) end
        y = y + 25
    end

    -- courtyard wall with a tiled coping
    local top = fy - 38
    rect(0, top, W, 38, WALL[1])
    for x = 0, W - 1 do
        for j = 0, 5 do
            px(x, top - 6 + j, (x + (j > 2 and 4 or 0)) % 8 == 0 and ROOF or (j == 0 and WALL[3] or WALL[2]))
        end
        px(x, top, ROOF) px(x, top + 1, ROOF)
        px(x, fy - 5, ROOF)
    end
    for x = 52, W - 1, 66 do rect(x, top + 2, 5, 36, WALL[2]) rect(x, top + 2, 1, 36, WALL[3]) end

    -- stone floor: courses widen towards the viewer
    local fh = H - fy
    for yy = fy, H - 1 do
        for x = 0, W - 1 do px(x, yy, dither(STONE, 0.62 - (yy - fy) / fh * 0.55, x, yy)) end
    end
    rect(0, fy, W, 1, STONE[4])
    local yy, row = fy + 1, 0
    for _, h in ipairs({ 5, 8, 12, 18, 24 }) do
        rect(0, yy + h - 1, W, 1, STONE[1])
        local spread = 1 + (yy - fy) / fh * 0.9
        for k = -12, 12 do
            local gx = (k + (row % 2) * 0.5) * 44
            for j = 0, h - 2 do
                px(W / 2 + gx * (spread + j / fh * 0.9), yy + j, STONE[1])
            end
        end
        yy, row = yy + h, row + 1
    end

    -- timber gate posts are the arena walls
    local a = config.arena
    local function post(x, w)
        for i = 0, w - 1 do
            local v = 1 - math.abs(i / (w - 1) - 0.4) * 1.7
            for j = 0, fy + 5 do px(x + i, j, dither(WOOD, v, x + i, math.floor(j / 3))) end
        end
        rect(x, 0, 1, fy + 6, WOOD[1]) rect(x + w - 1, 0, 1, fy + 6, WOOD[1])
        for _, by in ipairs({ 46, 150 }) do
            rect(x, by, w, 7, WOOD[1]) rect(x, by + 1, w, 1, BRASS)
            for i = 3, w - 3, 6 do rect(x + i, by + 3, 2, 2, BRASS) end
        end
        rect(x, fy, w, 7, STONE[1]) rect(x, fy, w, 1, STONE[3])
    end
    post(0, a.wall_left)
    post(a.wall_right, W - a.wall_right)

    local out = love.graphics.newImage(img)
    out:setFilter("nearest", "nearest")
    return out
end

function Arena.load()
    Arena.image = paint()
end

function Arena.draw()
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(Arena.image, 0, 0)
end

return Arena
