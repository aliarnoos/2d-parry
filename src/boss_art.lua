-- Boss sprite: an armoured oni swordsman. Purely visual; reads boss state, never writes it.
-- The sword angle always comes from Attacks.poses, so the telegraph timing is the attack data.
local config = require("src.config")
local Attacks = require("src.attacks")
local Pixel = require("src.pixel")
local Rig = require("src.rig")
local U = require("src.util")

local Art = {}

local BLADE, HILT = 42, 8
local RECOIL_MS = 220
local TRAIL_MS = 60

local steel = Pixel.ramp(0x2B2A4C, 0x454478, 0x6A6BA8, 0x9FA6DA)
local cloth = Pixel.ramp(0x1F1A33, 0x33294F, 0x4A3B6E, 0x67548F)
local cape = Pixel.ramp(0x231536, 0x3A2154, 0x542F70, 0x74448F)
local gold = Pixel.ramp(0x6B431C, 0xA8702A, 0xE0A83E, 0xFFE48A)
local bone = Pixel.ramp(0x75604F, 0xB09A7C, 0xDCCBA6, 0xFFF6DA)
local AMBER, RED = Pixel.color(0xFFC23A), Pixel.color(0xFF3B30)
local FLASH = Pixel.color(0xFFF3B8)
local HURT = Pixel.color(0xFF6A5A)
local BLADE_CYAN = { grip = cloth + 1, guard = gold + 2, spine = Pixel.color(0x55608C),
    steel = Pixel.color(0xC4CEE4), edge = Pixel.color(0xF2FBFF) }
local BLADE_RED = { grip = cloth + 1, guard = gold + 2, spine = Pixel.color(0x7A1622),
    steel = Pixel.color(0xFF5A46), edge = Pixel.color(0xFFD0A0) }

local HEAD = {
    "........k.......k.",
    ".......kGk.....kGk",
    ".......kGk.....kGk",
    ".......kgGk...kGgk",
    "....kkkkkgGkkkGgk.",
    "...klllllkgGGGgk..",
    "..kllmmmmmkgggkk..",
    ".kllmmmmmmmkkkddk.",
    ".klmmmmmmmmmmmddk.",
    "kkmmmmmmmmmmmmddkk",
    "kGGGGGGGGGGGGGGGGk",
    "kyyyyyyyyyyyyyyyyk",
    ".kmmdkkkkkkkkkkkk.",
    "kmmddkbbkkbwwkkk..",
    "kmmddkbwEEkwEEk...",
    "kmdddkbwwwwwwwwk..",
    "kmmddkbwkkkkkkwk..",
    "kmdddkbbWkWkWkWk..",
    ".kkkkkkbbwwwwwk...",
    ".......kbbbbbk....",
    "........kkkkk.....",
}
local headKey = {
    k = Pixel.OUTLINE, d = steel, m = steel + 1, l = steel + 2, y = gold, g = gold + 1, G = gold + 3,
    b = bone + 1, w = bone + 2, W = bone + 3, E = AMBER,
}

-- Body key poses: hip, neck, feet, grip
local P = Rig.pose
local idle = P(0, -30, 3, -52, 11, -10, 15, -35)
local coil = P(-4, -26, -3, -48, 10, -15, -8, -34)      -- drawn back to the hip
local chamber = P(-4, -28, -4, -51, 8, -14, -2, -55)     -- sword laid back over the shoulder
local cut = P(7, -25, 14, -46, 22, -15, 22, -40)        -- full extension at impact
local through = P(8, -23, 15, -43, 23, -15, 20, -29)     -- low finish of the downward cut
local rising = P(6, -27, 11, -48, 22, -15, 20, -48)       -- high finish of the returning cut
local lift = P(-1, -31, 0, -54, 9, -11, 6, -62)
local apex = P(-3, -32, -4, -55, 7, -12, 1, -68)
local cleave = P(9, -23, 17, -42, 24, -15, 25, -34)
local cleaved = P(9, -22, 18, -40, 24, -15, 25, -31)
local low = P(-6, -20, -3, -41, 11, -18, -9, -25)       -- deep crouch for the sweep
local sweep = P(7, -19, 15, -39, 25, -17, 24, -24)
local slump = P(-3, -21, 7, -39, 12, -13, 17, -25)
local kneel = P(-5, -15, 5, -33, 13, -16, 17, -20)

local BODY = {
    idle      = { { 0, idle }, { 1, idle } },
    windup_h  = { { 0, idle }, { 0.5, chamber }, { 0.82, chamber }, { 1, cut } },
    windup_h2 = { { 0, through }, { 0.55, coil }, { 1, cut } },
    strike_h  = { { 0, cut }, { 0.4, through }, { 1, through } },
    strike_up = { { 0, cut }, { 0.4, rising }, { 1, rising } },
    pause_h   = { { 0, through }, { 1, through } },
    raise     = { { 0, idle }, { 0.6, lift }, { 1, apex } },
    hold      = { { 0, apex }, { 1, apex } },
    drop      = { { 0, apex }, { 1, cleave } },
    strike_v  = { { 0, cleave }, { 1, cleaved } },
    perilous  = { { 0, idle }, { 0.5, low }, { 0.85, low }, { 1, sweep } },
    strike_sw = { { 0, sweep }, { 1, sweep } },
    recover    = { { 0, through }, { 1, idle } },
    recover_up = { { 0, rising }, { 1, idle } },
    recover_v  = { { 0, cleaved }, { 1, idle } },
    recover_sw = { { 0, sweep }, { 1, idle } },
    stagger   = { { 0, through }, { 0.06, slump }, { 0.16, kneel }, { 1, kneel } },
}
-- Part of each pose in which the blade is really swinging (draws the smear).
local SWING = { windup_h = 0.82, windup_h2 = 0.55, drop = 0, perilous = 0.85,
    strike_h = 0, strike_up = 0, strike_v = 0, strike_sw = 0 }

local function sample(boss, T)
    local name, u = boss:currentPose(T)
    local p = Rig.sample(BODY[name], u)
    p.ang = U.keyframes(Attacks.poses[name], u)
    return p, name, u
end

function Art.load()
    Art.sprite = Pixel.new(200, 144, 100, 134)
end

local function render(boss, T)
    local s = Art.sprite
    local p, name = sample(boss, T)
    local attacking = boss.state == "attack"
    local perilous = attacking and boss.attack.def.perilous
    local down = boss.state == "stagger" or boss.state == "dead"

    -- a parried blade bounces back; settles well before the next strike of the combo
    local since = T - boss.recoilT
    if since < RECOIL_MS and not down then
        local k = 1 - since / RECOIL_MS
        k = k * k * math.min(1, since / 25)
        p.ang = p.ang - 1.5 * k
        p.nx, p.ny = p.nx - 8 * k, p.ny + 1 * k
        p.hx, p.gx, p.gy = p.hx - 4 * k, p.gx - 7 * k, p.gy - 7 * k
    end

    -- breathing (heavier when broken), stepped like sprite frames
    local breath = math.floor(math.sin(T / (down and 90 or 260)) * 1.5 + 0.5)
    if not attacking then p.ny, p.gy = p.ny + breath * 0.7, p.gy + breath * 0.7 end
    -- strain while holding the overhead stance
    if name == "hold" then p.gx = p.gx + math.floor(T / 40) % 2 end

    -- footwork whenever the boss is covering ground
    local walk = U.clamp(1 - (T - boss.moveT) / 90, 0, 1)
    local ph = boss.x / 7 * boss.facing
    local ff = p.ff + math.sin(ph) * 8 * walk
    local bf = p.bf - math.sin(ph) * 8 * walk
    local fl = math.max(0, math.cos(ph)) * 4 * walk
    local bl = math.max(0, -math.cos(ph)) * 4 * walk

    s:clear()
    local hx, hy, nx, ny = p.hx, p.hy, p.nx, p.ny
    local dx, dy = math.cos(p.ang), math.sin(p.ang)

    -- cape: hangs from the shoulders, streams back when moving or lunging
    local sway = math.sin(T / 210) * 2
    local drag = 5 * walk + math.max(0, nx - 4) * 0.7
    s:limb(cape, { nx - 5, ny + 3, 6, (nx + hx) / 2 - 10 - drag * 0.5, (ny + hy) / 2, 7,
        hx - 13 - drag + sway * 0.5, hy + 8, 7, hx - 16 - drag * 1.6 + sway, math.min(-5, hy + 21), 4 })

    local function leg(hipx, foot, up)
        local ay = -5 - up
        local kx, ky = Rig.joint(hipx, hy, foot, ay, 16, 15, -1)
        s:limb(steel, { kx, ky, 4, foot, ay, 3 }, 4, gold + 1)
        s:limb(cloth, { hipx, hy, 7, kx, ky, 6 })
        s:limb(cloth, { foot - 2, -2.5 - up, 2, foot + 5, -2 - up, 1.6 })
    end
    local function arm(sx, sy, tx, ty)
        local ex, ey = Rig.joint(sx, sy, tx, ty, 14, 14, 1)
        s:limb(cloth, { sx, sy, 4.5, ex, ey, 4 })
        s:limb(steel, { ex, ey, 3.6, tx, ty, 3 }, 3, gold)
        s:limb(bone, { tx, ty, 2.2, tx + 0.1, ty, 2.2 })
    end

    local offx, offy = p.gx - dx * 6, p.gy - dy * 6
    arm(nx + 5, ny + 6, offx, offy)
    leg(hx - 3, bf, bl)

    -- torso, belt, hanging skirt plates
    s:limb(steel, { hx, hy - 3, 8, nx, ny + 8, 10 }, 4, steel)
    leg(hx + 3, ff, fl)
    s:limb(steel, { hx - 6, hy, 5, hx - 10, hy + 11, 5 }, 4, gold + 1)
    s:limb(steel, { hx + 7, hy, 5, hx + 10 + math.max(0, ff - 14) * 0.4, hy + 11, 5 }, 4, gold + 1)
    s:limb(steel, { hx, hy + 1, 5, hx, hy + 13, 5 }, 4, gold + 1)
    s:limb(gold, { hx - 8, hy - 2, 2, hx + 8, hy - 2, 2 })
    s:limb(gold, { nx + 4, ny + 9, 2, nx + 4.1, ny + 9, 2 }) -- chest crest

    headKey.E = down and Pixel.OUTLINE or (perilous and RED or AMBER)
    local nod = down and 3 or 0
    s:stamp(HEAD, headKey, nx - 7 + nod, ny - 20 + nod)

    s:sword(p.gx, p.gy, p.ang, HILT, BLADE, 2, perilous and BLADE_RED or BLADE_CYAN)
    arm(nx - 4, ny + 6, p.gx, p.gy)
    -- shoulder guard over the near arm
    s:limb(steel, { nx - 5, ny + 4, 6, nx - 7 + (p.gx - nx) * 0.12, ny + 13, 6 }, 4, gold + 1)

    local flash
    if T < boss.flashUntil then flash = boss.state == "dead" and HURT or FLASH end
    s:upload(flash)
    return p
end

-- Smear left by the blade over the last TRAIL_MS, sampled from the real animation.
local TRAIL_CYAN = { { 1, 1, 1, 0.95 }, { 0.62, 1, 1, 0.75 }, { 0.35, 0.65, 0.95, 0.5 }, { 0.3, 0.35, 0.7, 0.3 } }
local TRAIL_RED = { { 1, 0.95, 0.8, 0.95 }, { 1, 0.5, 0.3, 0.8 }, { 0.9, 0.15, 0.15, 0.55 }, { 0.5, 0.05, 0.15, 0.35 } }

local function drawTrail(boss, T, fy)
    if boss.state ~= "attack" or T - boss.recoilT < TRAIL_MS * 2 then return end
    local pts = {}
    for back = TRAIL_MS, 0, -4 do
        local t = T - back
        if t >= boss.attack.start then
            local p, name, u = sample(boss, t)
            if SWING[name] and u >= SWING[name] then
                pts[#pts + 1] = { boss.x + boss.facing * p.gx, fy + p.gy, p.ang }
            end
        end
    end
    -- only while the blade is still moving fast
    if #pts > 2 and math.abs(pts[#pts][3] - pts[1][3]) > 0.25 then
        Rig.trail(pts, boss.facing, BLADE, boss.attack.def.perilous and TRAIL_RED or TRAIL_CYAN)
    end
end

-- 危 (danger)
local KANJI = {
    "....##.......",
    "...#######...",
    "..##....##...",
    ".##....##....",
    "#############",
    ".##..........",
    ".##.#######..",
    ".##.##...##..",
    ".##.##...##..",
    ".##.##.####..",
    ".#..##.....##",
    "##..##.....##",
    "#....########",
}

local function drawKanji(cx, cy, scale, color)
    local lg = love.graphics
    local x0, y0 = math.floor(cx - 13 * scale / 2), math.floor(cy - 13 * scale / 2)
    local function pass(ox, oy, c)
        lg.setColor(c)
        for j, row in ipairs(KANJI) do
            for a, b in row:gmatch("()#+()") do
                lg.rectangle("fill", x0 + (a - 1) * scale + ox, y0 + (j - 1) * scale + oy, (b - a) * scale, scale)
            end
        end
    end
    for _, o in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 2, 2 } }) do pass(o[1], o[2], { 0.12, 0, 0.03 }) end
    pass(0, 0, color)
end

-- Flickering pixel flames along the blade and shoulders during the perilous telegraph.
local function drawAura(boss, p, T, fy)
    local lg = love.graphics
    local frame = math.floor(T / 45)
    local c, s = math.cos(p.ang) * boss.facing, math.sin(p.ang)
    for i = 0, 17 do
        local h = (math.sin(i * 12.9898 + frame * 78.233) * 43758.5453) % 1
        local d = 6 + i * (BLADE - 6) / 17
        local x = boss.x + boss.facing * p.gx + c * d
        local y = fy + p.gy + s * d
        local tall = 2 + math.floor(h * 8)
        lg.setColor(0.75, 0.08, 0.12)
        lg.rectangle("fill", math.floor(x) - 1, math.floor(y - tall), 2, tall)
        lg.setColor(1, 0.5, 0.2)
        lg.rectangle("fill", math.floor(x) - 1, math.floor(y - tall * 0.5), 1, math.ceil(tall * 0.5))
    end
end

function Art.draw(boss, T)
    local lg = love.graphics
    local fy = config.arena.floor_y
    local x = math.floor(boss.x)

    lg.setColor(0, 0, 0, 0.35)
    lg.rectangle("fill", x - 20, fy + 1, 40, 2)
    lg.rectangle("fill", x - 15, fy + 3, 30, 1)

    drawTrail(boss, T, fy)
    local p = render(boss, T)
    if boss:isPerilousTelegraph() then drawAura(boss, p, T, fy) end
    lg.setColor(1, 1, 1)
    Art.sprite:draw(x, fy, boss.facing)

    if boss.state == "attack" then
        local el = T - boss.attack.start
        -- glint running up the blade as any wind-up begins (attack onset, not a strike cue)
        if el < 200 then
            local d = 8 + (BLADE - 8) * el / 200
            local gx = math.floor(x + boss.facing * (p.gx + math.cos(p.ang) * d))
            local gy = math.floor(fy + p.gy + math.sin(p.ang) * d)
            lg.setColor(1, 1, 1)
            lg.rectangle("fill", gx - 3, gy, 7, 1)
            lg.rectangle("fill", gx, gy - 3, 1, 7)
            lg.rectangle("fill", gx - 1, gy - 1, 3, 3)
        end
        if boss:isPerilousTelegraph() then
            local scale = el < 40 and 4 or el < 80 and 3 or 2
            local hot = math.floor(T / 60) % 2 == 0
            drawKanji(x, fy - 100, scale, hot and { 1, 0.16, 0.16 } or { 1, 0.45, 0.3 })
        end
    end
end

return Art
