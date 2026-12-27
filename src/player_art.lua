-- Player sprite: ronin with a red scarf. Purely visual; reads player state, never writes it
-- (apart from the private `vis` table used to smooth between poses).
local config = require("src.config")
local Pixel = require("src.pixel")
local Rig = require("src.rig")
local U = require("src.util")

local Art = {}

local BLADE, HILT = 31, 6
local PARRY_MS = 260
local C = config.player

local coat = Pixel.ramp(0x4B5C8C, 0x8093BF, 0xBCCAE6, 0xF4F8FF)
local hakama = Pixel.ramp(0x1C2C54, 0x2C4680, 0x4468AE, 0x6E94D6)
local skin = Pixel.ramp(0x8A5038, 0xBE7C56, 0xE8AC7E, 0xFFD4A8)
local scarf = Pixel.ramp(0x64121E, 0x9E1E28, 0xD83434, 0xFF7060)
local hair = Pixel.ramp(0x191426, 0x2C2440, 0x463A60, 0x6A5C88)
local HURT, WHITE = Pixel.color(0xFF5A50), Pixel.color(0xFFFFFF)
local KATANA = { grip = hakama + 1, guard = Pixel.color(0xD8A040), spine = Pixel.color(0x68749C),
    steel = Pixel.color(0xD4DEF0), edge = WHITE }
local KATANA_HOT = { grip = hakama + 1, guard = Pixel.color(0xFFE070), spine = Pixel.color(0xFFC040),
    steel = Pixel.color(0xFFF0A0), edge = WHITE }

local HEAD = {
    "....kkkkkk....",
    "..kkhHHhhhkk..",
    ".khhHLHhhhhhk.",
    "khhhHHhhhhhhhk",
    "khhhhhhhhhhhhk",
    "krrRRRRRRRRRRk",
    "khhhksSSSSSSk.",
    "khhkssSkkSkSk.",
    "khhkssSWkSWSk.",
    ".khkssSSSSSSSk",
    "..kksssSSSSSk.",
    "...ksssSkkSk..",
    "....kksssskk..",
    "......kkkk....",
}
local headKey = { k = Pixel.OUTLINE, h = hair + 1, H = hair + 2, L = hair + 3, r = scarf + 1, R = scarf + 2,
    s = skin + 1, S = skin + 2, W = WHITE }

local P = Rig.pose
local idle = P(-1, -20, 1, -35, 8, -7, 11, -25, -0.75)
local guard = P(-2, -18, -1, -33, 9, -10, 11, -28, -1.3)
local ready = P(-1, -18, 0, -33, 9, -9, 7, -22, -0.3)
local flick = P(1, -18, 3, -33, 11, -10, 14, -31, -1.6)
local cutHigh = P(-2, -20, -4, -35, 7, -8, -1, -42, -2.4)
local cutLow = P(5, -17, 10, -31, 15, -11, 21, -25, 0.3)
local cutEnd = P(5, -17, 9, -31, 15, -11, 18, -20, 0.8)
local reel = P(-5, -19, -13, -31, 7, -9, 3, -24, 0.7)
local buckle = P(-6, -16, -9, -29, 8, -12, 6, -17, 1.0)

local rise = P(0, -21, 3, -36, 6, -5, 8, -25, 0.9)
local tuck = P(-3, -19, 4, -30, 6, 0, 5, -20, 2.3)
local fall = P(-1, -21, 1, -36, 8, -8, 9, -30, -0.9)
local beaten = P(-3, -11, 3, -25, 9, -10, 12, -12, 1.0)

local ATTACK = { { 0, cutHigh }, { 0.12, cutHigh }, { 0.34, cutLow }, { 0.6, cutEnd }, { 1, idle } }
local HIT = { { 0, reel }, { 0.3, reel }, { 0.6, buckle }, { 1, idle } }
local DEFLECT = { { 0, ready }, { 0.35, flick }, { 1, guard } }
-- Successful parry: snap to contact, hold a beat, follow through, settle.
local PARRY = {
    high = {
        { 0, P(0, -16, 1, -30, 10, -11, 6, -46, -0.35) }, { 0.2, P(-3, -13, -2, -27, 10, -14, 4, -42, -0.15) },
        { 0.6, P(0, -18, 2, -33, 10, -11, 15, -40, -1.0) }, { 1, guard },
    },
    up = {
        { 0, P(2, -17, 5, -32, 13, -11, 17, -30, -1.1) }, { 0.2, P(-2, -16, 1, -31, 12, -14, 15, -33, -1.35) },
        { 0.6, P(0, -18, 1, -34, 11, -11, 12, -41, -2.1) }, { 1, guard },
    },
    down = {
        { 0, P(2, -17, 5, -32, 13, -11, 15, -36, -0.9) }, { 0.2, P(-2, -16, 1, -31, 12, -14, 14, -32, -0.7) },
        { 0.6, P(1, -17, 4, -32, 12, -11, 17, -22, 0.35) }, { 1, guard },
    },
}

function Art.load()
    Art.sprite = Pixel.new(128, 96, 64, 86)
end

local function parrying(pl, T)
    local s = pl.state
    return T - pl.parryT < PARRY_MS and (s == "deflect" or s == "guard" or s == "idle" or s == "move")
end

-- Returns the pose and whether it must be shown exactly (no smoothing).
local function target(pl, T)
    local s, el = pl.state, T - pl.stateT
    if pl.defeated then return beaten, false end
    if parrying(pl, T) then
        return Rig.sample(PARRY[pl.parryStyle] or PARRY.up, (T - pl.parryT) / PARRY_MS), true
    elseif s == "deflect" then
        return Rig.sample(DEFLECT, el / config.deflect.pose_ms), true
    elseif s == "attack" then
        return Rig.sample(ATTACK, el / C.attack_ms), true
    elseif s == "hit" then
        return Rig.sample(HIT, el / C.hit_stun), true
    elseif s == "jump" then
        if pl.vy > 190 then return rise, false end
        return pl.vy > -190 and tuck or fall, false
    elseif s == "dodge" then
        local d = pl.dodgeDir * pl.facing
        return P(0, -13, 9 * d, -25, 12, -13, 9 * d - 8, -14, 2.7), false
    end
    local p = s == "guard" and guard or idle
    local breath = math.floor(math.sin(T / 240) * 1.5 + 0.5) * 0.7
    return P(p.hx, p.hy, p.nx, p.ny + breath, p.ff, p.bf, p.gx, p.gy + breath, p.ang), false
end

local function render(pl, T)
    local v = pl.vis
    local want, exact = target(pl, T)
    local gap = T - (v.t or -1e9)
    if v.pose and not exact and gap >= 0 and gap < 200 then
        v.pose = Rig.mix(v.pose, want, 1 - math.exp(-gap / 25))
    else
        v.pose = want
    end
    -- horizontal speed drives the walk cycle and the scarf
    if v.x and gap > 0 and gap < 200 then
        local vx = (pl.x - v.x) / gap * 1000 * pl.facing
        v.vx = (v.vx or 0) + (vx - (v.vx or 0)) * (1 - math.exp(-gap / 60))
    elseif gap ~= 0 then
        v.vx = 0
    end
    v.t, v.x = T, pl.x

    local p, s = v.pose, Art.sprite
    local hx, hy, nx, ny = p.hx, p.hy, p.nx, p.ny
    local dx, dy = math.cos(p.ang), math.sin(p.ang)

    local ff, bf, fl, bl = p.ff, p.bf, 0, 0
    if pl.state == "move" or (pl.state == "guard" and math.abs(v.vx) > 5) then
        local ph = pl.x / 6 * pl.facing
        ff, bf = math.sin(ph) * 10 + 1, -math.sin(ph) * 10 - 1
        fl, bl = math.max(0, math.cos(ph)) * 4, math.max(0, -math.cos(ph)) * 4
    end

    if pl.state == "jump" then
        local tucked = math.abs(pl.vy) <= 190
        fl, bl = tucked and 9 or 3, tucked and 7 or 6
    end

    s:clear()

    -- scarf tails
    local pull = U.clamp(v.vx / 9, -14, 14)
    for i = 1, 2 do
        local w1 = math.sin(T / 130 + i * 1.7) * 2
        local w2 = math.sin(T / 130 + i * 1.7 - 1.2) * 3
        s:limb(scarf, { nx - 3, ny + 1, 2, nx - 9 - pull * 0.5, ny + 3 + i * 2 + w1, 2,
            nx - 16 - pull, ny + 6 + i * 4 - math.abs(pull) * 0.4 + w2, 1 })
    end
    -- topknot
    s:limb(hair, { nx - 4, ny - 11, 2, nx - 9 - pull * 0.2, ny - 13, 2, nx - 12 - pull * 0.3, ny - 9 + math.sin(T / 170), 1 })

    local function leg(hipx, foot, up)
        local ay = -4 - up
        local kx, ky = Rig.joint(hipx, hy, foot, ay, 10, 9, -1)
        s:limb(hair, { foot - 1, -1.6 - up, 1.4, foot + 4, -1.4 - up, 1 })
        s:limb(hakama, { hipx, hy, 5, kx, ky, 4.6, foot - 0.5, ay, 3.6 })
    end
    local function arm(sx, sy, tx, ty)
        local ex, ey = Rig.joint(sx, sy, tx, ty, 9, 10, 1)
        s:limb(coat, { sx, sy, 3.2, ex, ey, 3.4 })
        s:limb(hakama, { ex, ey, 2, tx, ty, 1.7 }, 3, hakama)
        s:limb(skin, { tx, ty, 1.4, tx + 0.1, ty, 1.4 })
    end

    arm(nx + 3, ny + 5, p.gx - dx * 4, p.gy - dy * 4)
    leg(hx - 2, bf, bl)
    s:limb(coat, { hx, hy - 1, 5, nx, ny + 5, 6 })
    leg(hx + 2, ff, fl)
    s:limb(hakama, { hx - 5, hy - 3, 1.4, hx + 5, hy - 3, 1.4 }) -- belt
    s:stamp(HEAD, headKey, nx - 6, ny - 14)
    s:limb(scarf, { nx - 4, ny + 1, 2.2, nx + 5, ny + 1, 2 })

    local hot = T - pl.parryT < 120 or (pl.state == "deflect" and T - pl.stateT < 50)
    s:sword(p.gx, p.gy, p.ang, HILT, BLADE, 1.5, hot and KATANA_HOT or KATANA)
    arm(nx - 3, ny + 5, p.gx, p.gy)

    local flash
    if T < pl.flashUntil then flash = (pl.flashUntil - T) > 70 and WHITE or HURT end
    s:upload(flash)
end

local TRAIL_WHITE = { { 1, 1, 1, 0.95 }, { 0.8, 0.9, 1, 0.7 }, { 0.5, 0.65, 0.95, 0.45 } }
local TRAIL_GOLD = { { 1, 1, 0.85, 0.95 }, { 1, 0.85, 0.35, 0.75 }, { 0.95, 0.5, 0.15, 0.45 } }

local function drawTrail(pl, T, fy)
    local kf, start, dur, colors
    if parrying(pl, T) then
        kf, start, dur, colors = PARRY[pl.parryStyle] or PARRY.up, pl.parryT, PARRY_MS, TRAIL_GOLD
    elseif pl.state == "deflect" then
        kf, start, dur, colors = DEFLECT, pl.stateT, config.deflect.pose_ms, TRAIL_WHITE
    elseif pl.state == "attack" then
        kf, start, dur, colors = ATTACK, pl.stateT, C.attack_ms, TRAIL_WHITE
    else
        return
    end
    local pts = {}
    for back = 48, 0, -4 do
        local t = T - back
        if t >= start then
            local p = Rig.sample(kf, (t - start) / dur)
            pts[#pts + 1] = { pl.x + pl.facing * p.gx, fy + p.gy, p.ang }
        end
    end
    if #pts > 2 and math.abs(pts[#pts][3] - pts[1][3]) > 0.3 then
        Rig.trail(pts, pl.facing, BLADE, colors)
    end
end

function Art.draw(pl, T)
    local lg = love.graphics
    local fy = config.arena.floor_y
    local x = math.floor(pl.x)

    lg.setColor(0, 0, 0, 0.35)
    local shrink = math.floor(pl.y / 14)
    lg.rectangle("fill", x - 13 + shrink, fy + 1, 26 - shrink * 2, 2)

    drawTrail(pl, T, fy)
    render(pl, T)

    -- quick-step after-images
    if pl.state == "dodge" then
        local speed = C.dodge_distance / C.dodge_ms
        local el = T - pl.stateT
        for i = 3, 1, -1 do
            local back = i * 28
            if el >= back then
                lg.setColor(0.35, 0.65, 1, 0.55 - i * 0.13)
                Art.sprite:draw(pl.x - pl.dodgeDir * speed * back, fy, pl.facing)
            end
        end
    end
    lg.setColor(1, 1, 1, pl:invulnerable(T) and 0.7 or 1)
    local y = fy - math.floor(pl.y + 0.5)
    local travel = (pl.vis.vx or 0) * pl.facing
    if pl.state == "jump" and math.abs(pl.vy) <= 190 and math.abs(travel) > 60 then
        -- somersault through the top of the arc, one quarter turn per frame
        local turn = math.min(3, math.floor((190 - pl.vy) / 380 * 4))
        Art.sprite:drawTurned(x, y, pl.facing, turn * (travel > 0 and 1 or -1), 22)
    else
        Art.sprite:draw(x, y, pl.facing)
    end
end

return Art
