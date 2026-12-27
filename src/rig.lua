-- Shared skeleton helpers for the two fighters. Coordinates are local to the feet:
-- +x is forward (towards the opponent), -y is up.
local Rig = {}

local FIELDS = { "hx", "hy", "nx", "ny", "ff", "bf", "gx", "gy" }
Rig.FIELDS = FIELDS

-- hip x,y / neck x,y / front foot x / back foot x / grip x,y
function Rig.pose(hx, hy, nx, ny, ff, bf, gx, gy, ang)
    return { hx = hx, hy = hy, nx = nx, ny = ny, ff = ff, bf = bf, gx = gx, gy = gy, ang = ang }
end

function Rig.mix(a, b, u, out)
    out = out or {}
    for i = 1, #FIELDS do
        local k = FIELDS[i]
        out[k] = a[k] + (b[k] - a[k]) * u
    end
    if a.ang and b.ang then out.ang = a.ang + (b.ang - a.ang) * u end
    return out
end

-- kf = { { u, pose }, ... }
function Rig.sample(kf, u)
    if u <= kf[1][1] then return Rig.mix(kf[1][2], kf[1][2], 0) end
    for i = 2, #kf do
        local a, b = kf[i - 1], kf[i]
        if u <= b[1] then return Rig.mix(a[2], b[2], (u - a[1]) / (b[1] - a[1])) end
    end
    local last = kf[#kf][2]
    return Rig.mix(last, last, 0)
end

-- Two-bone IK: middle joint between a and b. bend = 1 or -1 picks the side.
function Rig.joint(x1, y1, x2, y2, l1, l2, bend)
    local dx, dy = x2 - x1, y2 - y1
    local d = math.max(0.01, math.sqrt(dx * dx + dy * dy))
    local reach = math.min(d, l1 + l2 - 0.01)
    local a = (l1 * l1 - l2 * l2 + reach * reach) / (2 * reach)
    local h = math.sqrt(math.max(0, l1 * l1 - a * a))
    return x1 + dx / d * a - dy / d * h * bend, y1 + dy / d * a + dx / d * h * bend
end

-- Pixel arc swept by a blade. samples = { { x, y, ang }, ... } oldest first, world space.
function Rig.trail(samples, facing, len, colors)
    local lg = love.graphics
    local n = #samples
    for i = 2, n do
        local a, b = samples[i - 1], samples[i]
        local age = (n - i) / math.max(1, n - 1) -- 0 newest .. 1 oldest
        local c = colors[math.min(#colors, 1 + math.floor(age * #colors))]
        local inner = len * (0.45 + 0.4 * age)
        lg.setColor(c)
        local ca, sa, cb, sb = math.cos(a[3]) * facing, math.sin(a[3]), math.cos(b[3]) * facing, math.sin(b[3])
        local x1, y1, x2, y2 = a[1] + ca * inner, a[2] + sa * inner, a[1] + ca * len, a[2] + sa * len
        local x3, y3, x4, y4 = b[1] + cb * len, b[2] + sb * len, b[1] + cb * inner, b[2] + sb * inner
        lg.polygon("fill", x1, y1, x2, y2, x3, y3)
        lg.polygon("fill", x1, y1, x3, y3, x4, y4)
    end
end

return Rig
