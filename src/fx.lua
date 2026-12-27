-- Point-of-collision pixel effects with fixed lifespans <= 120 ms (§2.2).
-- Uses its own RNG so visuals never touch simulation determinism.
local config = require("src.config")

local FX = { parts = {}, shapes = {} }

local floor = math.floor

function FX.init()
    FX.rng = love.math.newRandomGenerator(7)
    FX.clear()
end

-- opts: gravity (px/s^2), dir + arc (radians) for a cone, streak (draw a motion line), size
function FX.burst(x, y, T, color, n, speed, life, opts)
    life = math.min(life or config.fx_life_ms, config.fx_life_ms)
    opts = opts or {}
    for _ = 1, n do
        local a = (opts.dir or 0) + (FX.rng:random() - 0.5) * (opts.arc or math.pi * 2)
        local v = speed * (0.4 + 0.6 * FX.rng:random())
        FX.parts[#FX.parts + 1] = {
            x = x, y = y,
            vx = math.cos(a) * v, vy = math.sin(a) * v,
            g = opts.gravity or 0,
            t0 = T, life = life * (0.6 + 0.4 * FX.rng:random()),
            color = color, streak = opts.streak,
            size = opts.size or (FX.rng:random() < 0.3 and 2 or 1),
        }
    end
end

local function shape(kind, x, y, T, dir)
    FX.shapes[#FX.shapes + 1] = { kind = kind, x = floor(x), y = floor(y), t0 = T, dir = dir }
end

-- Successful parry: star flash, shock ring and a fan of hot sparks. dir = side the boss is on.
function FX.parry(x, y, T, dir)
    shape("ring", x, y, T)
    shape("star", x, y, T)
    local up = dir > 0 and -0.7 or math.pi + 0.7
    FX.burst(x, y, T, { 1, 0.85, 0.3 }, 16, 420, nil, { dir = up, arc = 2.4, gravity = 900, streak = true })
    FX.burst(x, y, T, { 1, 1, 0.9 }, 10, 260, nil, { gravity = 700, streak = true })
    FX.burst(x, y, T, { 1, 0.45, 0.15 }, 8, 160, nil, { gravity = 500, size = 2 })
end

function FX.guard(x, y, T)
    shape("spark", x, y, T)
    FX.burst(x, y, T, { 0.7, 0.72, 0.85 }, 8, 130, nil, { gravity = 500 })
end

-- Player struck: slash mark and blood thrown away from the boss (dir = away).
function FX.hit(x, y, T, dir)
    shape("gash", x, y, T, dir)
    local away = dir > 0 and -0.35 or math.pi + 0.35
    FX.burst(x, y, T, { 0.9, 0.12, 0.16 }, 18, 330, nil, { dir = away, arc = 1.6, gravity = 900, streak = true })
    FX.burst(x, y, T, { 0.6, 0.05, 0.12 }, 8, 150, nil, { gravity = 600, size = 2 })
end

-- Boss foot plant / blade biting the floor.
function FX.dust(x, y, T, heavy)
    FX.burst(x, y, T, { 0.56, 0.55, 0.64 }, heavy and 12 or 6, heavy and 190 or 100, nil,
        { dir = -math.pi / 2, arc = 2.8, gravity = 700, size = 2 })
    if heavy then
        FX.burst(x, y, T, { 0.33, 0.33, 0.43 }, 8, 280, nil, { dir = -math.pi / 2, arc = 1.6, gravity = 1200, size = 3 })
    end
end

function FX.deathblow(x, y, T)
    shape("cross", x, y, T)
    shape("ring", x, y, T)
    FX.burst(x, y, T, { 1, 0.2, 0.2 }, 30, 420, nil, { gravity = 600, streak = true })
    FX.burst(x, y, T, { 1, 1, 1 }, 12, 220)
end

function FX.update(T)
    for _, list in ipairs({ "parts", "shapes" }) do
        local keep = {}
        for _, p in ipairs(FX[list]) do
            if T - p.t0 < (p.life or config.fx_life_ms) then keep[#keep + 1] = p end
        end
        FX[list] = keep
    end
end

function FX.clear()
    FX.parts, FX.shapes = {}, {}
end

-- tapered ray from r1 to r2 along (dx, dy)
local function ray(x, y, dx, dy, r1, r2, fat)
    for r = r1, r2 do
        local w = r < r1 + (r2 - r1) * 0.45 and fat or 1
        local o = floor(w / 2)
        love.graphics.rectangle("fill", floor(x + dx * r) - o, floor(y + dy * r) - o, w, w)
    end
end

local function ring(x, y, r, gapEvery)
    local n = math.max(12, floor(r * 6.3))
    for i = 0, n - 1 do
        if i % gapEvery ~= 0 then
            local a = i / n * math.pi * 2
            love.graphics.rectangle("fill", floor(x + math.cos(a) * r), floor(y + math.sin(a) * r), 1, 1)
        end
    end
end

local draw = {}

function draw.star(s, u)
    local lg = love.graphics
    local frame = u < 0.3 and 1 or u < 0.65 and 2 or 3
    local long, inner = ({ 13, 21, 25 })[frame], ({ 0, 3, 14 })[frame]
    local fat = ({ 7, 4, 2 })[frame]
    lg.setColor(frame == 3 and { 1, 0.55, 0.15 } or { 1, 0.9, 0.4 })
    for i = 0, 7 do
        local a = i * math.pi / 4
        ray(s.x, s.y, math.cos(a), math.sin(a), inner, i % 2 == 0 and long or long * 0.55, fat)
    end
    if frame < 3 then
        lg.setColor(1, 1, 1)
        for i = 0, 3 do
            local a = i * math.pi / 2
            ray(s.x, s.y, math.cos(a), math.sin(a), 0, long * 0.6, fat - 2)
        end
    end
end

function draw.ring(s, u)
    love.graphics.setColor(1, 0.95, 0.7)
    ring(s.x, s.y, 8 + 22 * u, u < 0.5 and 99 or 2)
    if u < 0.6 then
        love.graphics.setColor(1, 0.7, 0.25)
        ring(s.x, s.y, 6 + 20 * u, 3)
    end
end

function draw.spark(s, u)
    love.graphics.setColor(0.8, 0.82, 0.92)
    for i = 0, 3 do
        local a = i * math.pi / 2 + math.pi / 4
        ray(s.x, s.y, math.cos(a), math.sin(a), u * 6, 5 + u * 5, 2)
    end
end

function draw.gash(s, u)
    local dx, dy = s.dir * 0.8, 0.6
    local half = u < 0.3 and 12 or 18
    love.graphics.setColor(0.85, 0.08, 0.12)
    ray(s.x, s.y, dx, dy, 0, half, 5) ray(s.x, s.y, -dx, -dy, 0, half, 5)
    if u < 0.6 then
        love.graphics.setColor(1, 0.95, 0.9)
        ray(s.x, s.y, dx, dy, 0, half - 4, 3) ray(s.x, s.y, -dx, -dy, 0, half - 4, 3)
    end
end

function draw.cross(s, u)
    local len = 20 + 40 * math.min(1, u * 3)
    for i, sx in ipairs({ 1, -1 }) do
        love.graphics.setColor(i == 1 and { 1, 1, 1 } or { 1, 0.35, 0.3 })
        ray(s.x, s.y, 0.85 * sx, 0.5, 0, len, 4) ray(s.x, s.y, -0.85 * sx, -0.5, 0, len, 4)
    end
end

function FX.draw(T)
    local lg = love.graphics
    for _, s in ipairs(FX.shapes) do
        draw[s.kind](s, math.max(0, T - s.t0) / config.fx_life_ms)
    end
    for _, p in ipairs(FX.parts) do
        local age = math.max(0, T - p.t0) / 1000
        local c = p.color
        lg.setColor(c)
        local function at(a) return p.x + p.vx * a, p.y + p.vy * a + 0.5 * p.g * a * a end
        local x, y = at(age)
        if p.streak then
            local x0, y0 = at(math.max(0, age - 0.018))
            lg.line(floor(x0) + 0.5, floor(y0) + 0.5, floor(x) + 0.5, floor(y) + 0.5)
        else
            lg.rectangle("fill", floor(x), floor(y), p.size, p.size)
        end
    end
end

return FX
