-- §3 player: locomotion, deflect/guard with anti-spam tiers, quick-step, counter-slash.
-- States: idle, move, guard, deflect, dodge, attack, jump, hit
local config = require("src.config")
local Audio = require("src.audio")
local FX = require("src.fx")
local Art = require("src.player_art")
local U = require("src.util")

local Player = {}
Player.__index = Player

local P = config.player
local J = P.jump
-- launch speed and gravity (px/s, px/s^2) that give the configured height and air time
local JUMP_V = 4 * J.height / (J.ms / 1000)
local JUMP_G = 2 * JUMP_V / (J.ms / 1000)
local D = config.deflect

function Player.new()
    local self = setmetatable({}, Player)
    self:reset(0)
    return self
end

function Player:reset(T)
    self.x = P.start_x
    self.y, self.vy = 0, 0    -- height of the feet above the floor, px and px/s
    self.facing = 1
    self.state = "idle"
    self.stateT = T
    self.health = P.max_health
    self.posture = 0
    self.lastPostureT = -1e9
    self.guardHeld = false
    self.iframeFrom, self.iframeTo = -1, -1
    self.dodgeDir = 0
    self.attackDone = false
    self.lastPress = nil      -- { t, window, tier }
    self.lastPressT = -1e9
    self.streak = 0
    self.presses = {}         -- recent press times, for spam counting
    self.flashUntil = -1
    -- animation only
    self.parryT = -1e9        -- last successful parry
    self.parryStyle = "up"
    self.defeated = false
    self.vis = {}
end

-- Pick the parry animation: overhead catch for the cleave, otherwise alternate sides.
function Player:showParry(T, pattern)
    self.parryT = T
    if pattern == "ATK-03" then
        self.parryStyle = "high"
    else
        self.parryStyle = self.parryStyle == "up" and "down" or "up"
    end
end

function Player:setState(s, T)
    self.state = s
    self.stateT = T
end

function Player:canDefend()
    local s = self.state
    return s == "idle" or s == "move" or s == "guard" or s == "deflect" or s == "attack"
end

function Player:isGuarding()
    local s = self.state
    return self.guardHeld and (s == "idle" or s == "move" or s == "guard" or s == "deflect")
end

function Player:invulnerable(t)
    return t >= self.iframeFrom and t <= self.iframeTo
end

-- Window tier for a press at time t (§3.1 anti-spam).
function Player:nextTier(t)
    local gap = t - self.lastPressT
    local streak = self.streak
    if gap > D.idle_reset then
        streak = 0
    elseif gap <= D.spam_window then
        streak = streak + 1
    end
    return streak
end

-- Parry window in ms for a tier (1 = first press), scaled from the menu setting.
function Player.windowFor(tier)
    return math.floor(D.window * D.tiers[math.min(tier, #D.tiers)] + 0.5)
end

function Player:deflectPress(t)
    self.streak = self:nextTier(t)
    self.lastPressT = t
    local p = self.presses
    p[#p + 1] = t
    if #p > 16 then table.remove(p, 1) end

    if not self:canDefend() then return nil end
    local tier = math.min(self.streak + 1, #D.tiers)
    local press = { t = t, window = Player.windowFor(tier), tier = tier }
    self.lastPress = press
    self:setState("deflect", t)
    return press
end

function Player:dodgePress(t, axis)
    local s = self.state
    if not (s == "idle" or s == "move" or s == "guard" or s == "deflect") then return false end
    local dir = U.sign(axis)
    if dir == 0 then dir = -self.facing end -- no direction held: backstep
    self.dodgeDir = dir
    self.iframeFrom, self.iframeTo = t, t + P.dodge_iframes
    self:setState("dodge", t)
    Audio.play("whoosh")
    return true
end

function Player:attackPress(t)
    local s = self.state
    if not (s == "idle" or s == "move" or s == "guard" or s == "deflect") then return false end
    self.attackDone = false
    self:setState("attack", t)
    Audio.play("swing")
    return true
end

-- No defence and no i-frames in the air: only height or landing behind the boss avoids a strike.
function Player:jumpPress(t)
    local s = self.state
    if not J.enabled or self.y > 0 then return false end
    if not (s == "idle" or s == "move" or s == "guard" or s == "deflect") then return false end
    self.vy = JUMP_V
    self:setState("jump", t)
    Audio.play("jump")
    FX.dust(self.x, config.arena.floor_y, t)
    return true
end

function Player:airborne()
    return self.state == "jump" or self.y > 0
end

-- Vertical motion; runs in every state so a player hit in mid-air still falls.
function Player:updateAir(T, dt)
    if not self:airborne() then return end
    self.y = self.y + self.vy * dt - 0.5 * JUMP_G * dt * dt
    self.vy = self.vy - JUMP_G * dt
    if self.y <= 0 then
        self.y, self.vy = 0, 0
        if self.state == "jump" then self:setState("idle", T) end
        Audio.play("land")
        FX.dust(self.x, config.arena.floor_y, T)
    end
end

-- Keep the bodies apart. In the air the player may pass over the boss, and slides off
-- to the nearer side when coming down on top.
function Player:separate(boss, dt)
    if self.y > J.pass_height then return end
    local a = config.arena
    local side = boss.x >= self.x and -1 or 1
    -- never push the player into a wall
    local edge = boss.x + side * P.separation
    if edge < a.wall_left + 6 or edge > a.wall_right - 6 then
        side = -side
        edge = boss.x + side * P.separation
    end
    if (self.x - edge) * side >= 0 then return end
    if self.y > 0 and self.vy < 0 then
        local move = 260 * dt
        self.x = side > 0 and math.min(edge, self.x + move) or math.max(edge, self.x - move)
    else
        self.x = edge
    end
end

function Player:takeHit(T, damage)
    self.health = math.max(0, self.health - damage)
    self.flashUntil = T + 120
    self.iframeFrom, self.iframeTo = -1, -1
    self.vy = math.min(self.vy, 0)
    self:setState("hit", T)
end

function Player:addPosture(T, amount)
    self.posture = math.min(P.max_posture, self.posture + amount)
    self.lastPostureT = T
end

function Player:update(T, dt, input, boss, game)
    self.guardHeld = input.guardHeld()
    self:updateAir(T, dt)
    local s, el = self.state, T - self.stateT

    if s == "deflect" then
        if el >= D.pose_ms then
            self:setState(self.guardHeld and "guard" or "idle", T)
        end
    elseif s == "dodge" then
        self.x = self.x + self.dodgeDir * (P.dodge_distance / P.dodge_ms) * dt * 1000
        if el >= P.dodge_ms then self:setState("idle", T) end
    elseif s == "attack" then
        if not self.attackDone and el >= P.attack_active then
            self.attackDone = true
            game:playerStrike(T)
        end
        if el >= P.attack_ms then self:setState("idle", T) end
    elseif s == "hit" then
        if el >= P.hit_stun then self:setState(self.y > 0 and "jump" or "idle", T) end
    elseif s == "jump" then
        self.x = self.x + input.moveAxis() * J.speed * dt
    end

    s = self.state
    if s == "idle" or s == "move" or s == "guard" then
        local axis = input.moveAxis()
        local speed = self.guardHeld and P.guard_speed or P.speed
        self.x = self.x + axis * speed * dt
        if self.guardHeld then
            if s ~= "guard" then self:setState("guard", T) end
        elseif axis ~= 0 then
            if s ~= "move" then self:setState("move", T) end
        elseif s ~= "idle" then
            self:setState("idle", T)
        end
    end

    if s ~= "dodge" then
        self.facing = (boss.x >= self.x) and 1 or -1
    end

    if not self:isGuarding() and T - self.lastPostureT > P.posture_delay then
        self.posture = math.max(0, self.posture - P.posture_decay * dt)
    end

    -- walls and boss body
    local a = config.arena
    self.x = U.clamp(self.x, a.wall_left + 6, a.wall_right - 6)
    self:separate(boss, dt)
end

function Player:draw(T)
    Art.draw(self, T)
end

return Player
