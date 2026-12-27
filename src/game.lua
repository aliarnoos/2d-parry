-- Trial orchestration and impact resolution (§3.1, §3.3, §4).
local config = require("src.config")
local Input = require("src.input")
local Audio = require("src.audio")
local Events = require("src.events")
local FX = require("src.fx")
local Player = require("src.player")
local Boss = require("src.boss")
local Sequencer = require("src.sequencer")

local Game = {}
Game.__index = Game

-- The longest a strike waits for a late press: half the widest window.
local function lateMs()
    return config.deflect.window / 2
end

function Game.new(T)
    local self = setmetatable({}, Game)
    self.sequencer = Sequencer.new(config.sequencer)
    self.player = Player.new()
    self.boss = Boss.new()
    self.trial = 0
    self.banner = nil
    self.lastRec = nil
    self.stats = { parry = 0, guard = 0, hit = 0, dodge = 0 }
    self.pending = {}      -- undefended strikes waiting for a late press, oldest first
    self.state = "waiting" -- until startTrial, called from the menu
    self.player:reset(T or 0)
    self.boss:reset(T or 0)
    return self
end

function Game:startTrial(T)
    self.trial = self.trial + 1
    self.player:reset(T)
    self.boss:reset(T)
    self.pending = {}
    self.consumedT = nil
    self.state = "play"
    Input.clear()
    FX.clear()
    Events.emit("trial_start", { trial = self.trial, t = T, window = config.deflect.window })
end

function Game:endTrial(T, result)
    if self.state ~= "play" then return end
    local toMenu = config.menu.after_fight == "menu"
    self.state = toMenu and "finished" or "resetting"
    self.resetAt = T + (toMenu and config.menu.result_ms or config.reset_ms)
    self.player.defeated = result:find("defeat") ~= nil
    self.pending = {}
    self.banner = { text = result, untilT = T + config.banner_ms }
    Events.emit("trial_end", { trial = self.trial, t = T, result = result })
end

-- Leave the current fight for the menu.
function Game:abandon(T)
    if self.state == "play" then
        self.banner = nil
        Events.emit("trial_end", { trial = self.trial, t = T, result = "Abandoned" })
    end
    self.state = "waiting"
    self.pending = {}
    self.player:reset(T)
    self.boss:reset(T)
    FX.clear()
end

function Game:restart(T)
    self.state = "play"
    self:startTrial(T)
end

function Game:tick(T, dt)
    Input.drain(T, function(action, t) self:onAction(action, t, T) end)

    if self.state == "resetting" then
        if T >= self.resetAt then self:startTrial(T) end
    elseif self.state == "finished" then
        self.player:updateAir(T, dt)
        if T >= self.resetAt then self.state = "waiting" end
    elseif self.state == "play" then
        self.player:update(T, dt, Input, self.boss, self)
        if self.state == "play" then self.boss:update(T, dt, self.player, self) end
        while self.state == "play" and self.pending[1] and T >= self.pending[1].deadline do
            local pd = table.remove(self.pending, 1)
            self:applyHit(pd.rec, "Miss", pd.imp, T)
        end
    end
    FX.update(T)
end

function Game:onAction(action, t, T)
    if self.state ~= "play" then return end
    local p = self.player
    if action == "deflect" then
        local press = p:deflectPress(t)
        if press and self.pending[1] then
            self:checkLatePress(press, T)
        elseif press then
            Audio.play("click")
        end
    elseif action == "dodge" then
        p:dodgePress(t, Input.moveAxis())
    elseif action == "jump" then
        p:jumpPress(t)
    elseif action == "attack" then
        p:attackPress(t)
    end
end

local function contactPoint(boss, player)
    return player.x + (boss.x >= player.x and 20 or -20), config.arena.floor_y - 38
end

-- Called by the boss at the tick an impact is due. Timp is the exact scheduled
-- collision time (window centre); T is the current tick.
function Game:onImpact(boss, imp, Timp, T)
    local p = self.player
    local def = boss.attack.def
    local rec = {
        trial = self.trial,
        pattern = def.id,
        t_windup = boss.attack.start,
        t_center = Timp,
        perilous = imp.perilous,
        window = p.lastPress and p.lastPress.window or nil,
    }
    local dx = p.x - boss.x
    if math.abs(dx) > config.boss.reach or (dx >= 0 and 1 or -1) ~= boss.facing then
        return self:resolve(rec, "OutOfRange", T)
    end

    if p.y > config.player.jump.safe_height then -- jumped clear of the blade
        return self:resolve(rec, "OutOfRange", T)
    end

    if p:invulnerable(Timp) then
        rec.t_input = p.iframeFrom
        self.stats.dodge = self.stats.dodge + 1
        return self:resolve(rec, "PerfectDodge", T)
    end

    if imp.perilous then
        return self:applyHit(rec, "FailedDodge", imp, T)
    end

    local press = p.lastPress
    if press and press.used then press = nil end -- one press parries one strike
    if press and p:canDefend() and math.abs(press.t - Timp) <= press.window / 2 then
        return self:parry(rec, press, T)
    end
    if press and press.t > Timp then
        rec.t_input = press.t
        return self:applyHit(rec, "LateHit", imp, T)
    end
    if p:isGuarding() then
        return self:guard(rec, press, imp, T)
    end
    -- no defence yet: give a late press up to lateMs() to land inside its window
    self.pending[#self.pending + 1] = { rec = rec, imp = imp, t = Timp, deadline = Timp + lateMs() }
end

function Game:checkLatePress(press, T)
    local pd = table.remove(self.pending, 1)
    if press.t - pd.t <= press.window / 2 then
        self:parry(pd.rec, press, T)
    else
        pd.rec.t_input = press.t
        self:applyHit(pd.rec, "LateHit", pd.imp, T)
    end
end

function Game:parry(rec, press, T)
    local p, boss = self.player, self.boss
    rec.t_input = press.t
    rec.window = press.window
    press.used = true
    p:setState("deflect", T)
    p:showParry(T, rec.pattern)
    boss.flashUntil = T + 50
    boss.recoilT = T
    boss.remaining = math.max(0, boss.remaining - 1)
    self.stats.parry = self.stats.parry + 1
    local cx, cy = contactPoint(boss, p)
    FX.parry(cx, cy, T, p.facing)
    Audio.play("parry")
    self:resolve(rec, "PerfectParry", T)
    if boss.remaining == 0 then
        -- posture broke while a later strike was still undecided: it no longer counts
        local open = self.pending
        self.pending = {}
        for _, pd in ipairs(open) do self:resolve(pd.rec, "Cancelled", T) end
        boss:stagger(T)
        Audio.play("posture")
    end
end

function Game:guard(rec, press, imp, T)
    local p = self.player
    rec.t_input = press and press.t or nil
    p:addPosture(T, imp.guard_posture)
    self.stats.guard = self.stats.guard + 1
    local cx, cy = contactPoint(self.boss, p)
    FX.guard(cx, cy, T)
    Audio.play("thud")
    self:resolve(rec, "GuardBlock", T)
    if p.posture >= config.player.max_posture then
        self:endTrial(T, "Posture broken - defeat")
    end
end

function Game:applyHit(rec, outcome, imp, T)
    local p = self.player
    if not rec.t_input then
        local press = p.lastPress
        if press and math.abs(press.t - rec.t_center) <= 500 then rec.t_input = press.t end
    end
    p:takeHit(T, imp.damage)
    self.stats.hit = self.stats.hit + 1
    FX.hit(p.x, config.arena.floor_y - 26 - p.y, T, -p.facing)
    Audio.play("hit")
    self:resolve(rec, outcome, T)
    if p.health <= 0 then
        self:endTrial(T, "Health depleted - defeat")
    end
end

function Game:resolve(rec, outcome, T)
    rec.outcome = outcome
    rec.t_resolved = T
    rec.error = rec.t_input and (rec.t_input - rec.t_center) or nil
    -- extraneous L1 presses in the 500 ms before impact (plus the late window),
    -- not counting presses already spent on an earlier strike or the one used here
    local from = math.max(rec.t_center - 500, self.consumedT or -1e9)
    local n = 0
    for _, pt in ipairs(self.player.presses) do
        if pt > from and pt <= rec.t_center + lateMs() and pt ~= rec.t_input then n = n + 1 end
    end
    rec.spam = n
    if rec.t_input and (outcome == "PerfectParry" or outcome == "GuardBlock" or outcome == "LateHit") then
        self.consumedT = rec.t_input
    end
    self.lastRec = rec
    Events.emit("impact_resolved", rec)
end

-- Player's counter-slash reaches its active frame.
function Game:playerStrike(T)
    local p, boss = self.player, self.boss
    if math.abs(boss.x - p.x) > config.player.attack_reach then return end
    if boss.state == "stagger" then
        boss:setState("dead", T)
        boss.flashUntil = T + 120
        FX.deathblow(boss.x, config.arena.floor_y - 34, T)
        Audio.play("deathblow")
        self:endTrial(T, "Deathblow - victory")
    else
        -- no chip damage: the only win condition is the posture break
        local cx, cy = contactPoint(boss, p)
        FX.guard(cx, cy + 10, T)
        Audio.play("thud")
    end
end

function Game:onStaggerExpired(T)
    self:endTrial(T, "Deathblow missed")
end

return Game
