-- §3.3 HUD: 16-bit style bars and text, all on the pixel canvas.
local config = require("src.config")
local Font = require("src.font")
local Input = require("src.input")

local HUD = { help = false, debug = false }

-- two-tone fills: { light, base, dark }
local GREEN = { { 0.75, 1, 0.6 }, { 0.3, 0.82, 0.38 }, { 0.12, 0.5, 0.3 } }
local LOW = { { 1, 0.75, 0.5 }, { 0.95, 0.3, 0.2 }, { 0.55, 0.1, 0.15 } }
local ORANGE = { { 1, 0.9, 0.5 }, { 0.95, 0.6, 0.2 }, { 0.6, 0.3, 0.12 } }
local GOLD = { { 1, 1, 0.75 }, { 0.98, 0.78, 0.28 }, { 0.65, 0.4, 0.12 } }
local RED = { { 1, 0.7, 0.6 }, { 1, 0.25, 0.2 }, { 0.6, 0.08, 0.12 } }

local HEALTH_W = 138

local function rect(c, x, y, w, h)
    love.graphics.setColor(c)
    love.graphics.rectangle("fill", x, y, w, h)
end

local function frame(x, y, w, h)
    rect({ 0.04, 0.03, 0.08 }, x - 3, y - 3, w + 6, h + 6)
    rect({ 0.78, 0.76, 0.86 }, x - 2, y - 2, w + 4, h + 4)
    rect({ 0.4, 0.38, 0.52 }, x - 1, y - 1, w + 3, h + 3)
    rect({ 0.1, 0.08, 0.16 }, x, y, w, h)
end

local function fill(x, y, w, h, c)
    if w <= 0 then return end
    rect(c[2], x, y, w, h)
    rect(c[1], x, y, w, 1)
    rect(c[3], x, y + h - math.max(1, math.floor(h / 3)), w, math.max(1, math.floor(h / 3)))
end

-- centred posture bar (fills from the middle out)
local function postureBar(cx, y, w, h, frac, colors)
    frame(cx - w / 2, y, w, h)
    local fw = math.floor(w * frac / 2 + 0.5)
    fill(cx - fw, y, fw * 2, h, colors)
    rect({ 1, 1, 1 }, cx - 1, y - 1, 2, h + 2)
end

-- health lost recently stays white for a moment, then drains
local lag = { value = 1, t = 0 }
local function healthLag(frac, T, hitT)
    local dt = math.max(0, T - lag.t)
    lag.t = T
    if frac >= lag.value then
        lag.value = frac
    elseif T - hitT > 350 then
        lag.value = math.max(frac, lag.value - dt / 1000 * 0.8)
    end
    return lag.value
end

function HUD.drawWorld(game, T)
    local p, b = game.player, game.boss
    local P = config.player
    local X = config.parries_to_kill

    -- player: health top-left, posture under the player area at the bottom
    local frac = p.health / P.max_health
    local w = math.floor(HEALTH_W * frac + 0.5)
    frame(12, 12, HEALTH_W, 8)
    rect({ 1, 0.95, 0.85 }, 12, 12, math.floor(HEALTH_W * healthLag(frac, T, p.flashUntil) + 0.5), 8)
    fill(12, 12, w, 8, frac <= 0.3 and LOW or GREEN)
    postureBar(120, 250, 120, 4, p.posture / P.max_posture, ORANGE)

    -- boss: posture bar top-centre plus one gem per required parry
    local done = X - b.remaining
    local broken = b.state == "stagger"
    postureBar(240, 12, 160, 6, broken and 1 or done / X, broken and RED or GOLD)
    local step = 11
    local x0 = 240 - (X - 1) * step / 2
    for i = 1, X do
        local cx, cy = math.floor(x0 + (i - 1) * step), 27
        local lit = i <= done
        for r = -4, 4 do rect({ 0.04, 0.03, 0.08 }, cx - (4 - math.abs(r)), cy + r, (4 - math.abs(r)) * 2 + 1, 1) end
        for r = -3, 3 do
            local c = lit and (r < 0 and { 1, 1, 0.75 } or { 0.95, 0.65, 0.2 }) or (r < 0 and { 0.36, 0.34, 0.48 } or { 0.22, 0.2, 0.32 })
            rect(c, cx - (3 - math.abs(r)), cy + r, (3 - math.abs(r)) * 2 + 1, 1)
        end
    end

    -- stagger countdown under the boss
    if broken then
        local left = math.max(0, b.staggerUntil - T) / config.boss.stagger_ms
        local x = math.floor(b.x) - 16
        frame(x, config.arena.floor_y + 10, 32, 3)
        fill(x, config.arena.floor_y + 10, math.floor(32 * left + 0.5), 3, RED)
    end
end

-- Why the last strike was not parried, in plain words (nil when there is nothing to explain).
local function reason(r)
    if r.outcome == "FailedDodge" then return "Red attack: dodge it, cannot parry" end
    if r.outcome == "OutOfRange" then return "Out of reach" end
    if r.outcome == "GuardBlock" then
        if not r.error then return "Blocked: tap again for each hit" end
        return string.format("Blocked: held for %d ms. Tap to parry", -r.error)
    end
    if r.outcome == "Miss" or r.outcome == "LateHit" then
        if not r.error then return "No parry press near this hit" end
        return string.format("Pressed %d ms too %s", math.abs(r.error), r.error < 0 and "early" or "late")
    end
end

function HUD.drawOverlay(game, T)
    local b = game.boss
    local dim = { 0.72, 0.72, 0.84 }
    local text = Font.print

    text(string.format("Vitality %d", game.player.health), 12, 25, dim)
    text("Posture", 120, 259, dim, "center")

    if b.state == "stagger" then
        text("Posture broken - deathblow!", 240, 36, { 1, 0.4, 0.3 }, "center")
    else
        text(b.remaining .. " parries remaining", 240, 36, { 1, 0.92, 0.7 }, "center")
    end

    text(string.format("Trial %d %s", game.trial, game.sequencer.mode), 468, 10, dim, "right")
    text(Input.deviceLabel():sub(1, 22), 468, 20, dim, "right")

    text(string.format("Parry %d ms", config.deflect.window), 468, 30, dim, "right")

    local r = game.lastRec
    if r then
        local err = r.error and string.format("%+.1f ms", r.error) or "--"
        local col = (r.outcome == "PerfectParry" or r.outcome == "PerfectDodge") and { 0.6, 1, 0.6 }
            or (r.outcome == "GuardBlock" and { 0.85, 0.85, 0.85 } or { 1, 0.5, 0.45 })
        text(string.format("%s  %s  %s", r.pattern, r.outcome:gsub("(%l)(%u)", "%1 %2"), err), 468, 259, col, "right")
        local why = reason(r)
        if why then text(why, 468, 248, { 1, 0.88, 0.4 }, "right") end
    end

    if game.banner and T < game.banner.untilT then
        local win = game.banner.text:find("victory")
        text(game.banner.text, 240, 82, win and { 1, 0.88, 0.4 } or { 1, 0.45, 0.4 }, "center", 2)
    end

    if HUD.debug then
        local p = game.player
        local tier = p:nextTier(T)
        local w = p.windowFor(tier + 1)
        local st = game.stats
        local lines = {
            string.format("sim %.0f ms  fps %d", T, love.timer.getFPS()),
            string.format("player %s  boss %s", p.state, b.state),
            string.format("next deflect window %d ms", w),
            p.lastPressT > 0 and string.format("last parry press %.0f ms ago", T - p.lastPressT) or "no parry press yet",
            string.format("parry %d guard %d hit %d dodge %d", st.parry, st.guard, st.hit, st.dodge),
        }
        if game.lastRec then
            lines[#lines + 1] = string.format("spam %d", game.lastRec.spam or 0)
        end
        for i, l in ipairs(lines) do text(l, 12, 38 + i * 10, { 0.6, 0.9, 1 }) end
    end

    if not HUD.help then
        text("F1 controls", 12, 36, { 0.5, 0.5, 0.64 })
    end
end

function HUD.drawHelp()
    local dim = { 0.72, 0.72, 0.84 }
    local text = Font.print
    local lines = {
        { "Controls" },
        { "Move", "A/D or arrows", "Left stick / d-pad" },
        { "Deflect", "Right mouse, K, Shift", "LB (hold = guard)" },
        { "Attack", "Left mouse, J", "RB (deathblow)" },
        { "Dodge", "Space, L, mid/side mouse", "B" },
        { "Jump", "W or up arrow", "A" },
        { "Restart", "R", "Start" },
        { "Mode", "M", "Back" },
        { "F1 help  F2 music  F3 debug  F11 fullscreen  Esc menu" },
    }
    frame(56, 58, 368, #lines * 13 + 10)
    for i, l in ipairs(lines) do
        local y = 52 + i * 13
        text(l[1], 66, y, (i == 1 or l[2]) and { 1, 0.88, 0.4 } or dim)
        if l[2] then
            text(l[2], 126, y)
            text(l[3], 292, y)
        end
    end
end

return HUD
