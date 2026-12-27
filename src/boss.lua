-- §4 boss: approaches, runs data-driven attacks, staggers on posture break.
-- States: idle, approach, attack, stagger, dead
local config = require("src.config")
local Audio = require("src.audio")
local Events = require("src.events")
local FX = require("src.fx")
local Art = require("src.boss_art")
local U = require("src.util")

local Boss = {}
Boss.__index = Boss

local B = config.boss

function Boss.new()
    local self = setmetatable({}, Boss)
    self:reset(0)
    return self
end

function Boss:reset(T)
    self.x = B.start_x
    self.facing = -1
    self.state = "idle"
    self.stateT = T
    self.nextAt = T + B.start_delay
    self.attack = nil
    self.remaining = config.parries_to_kill
    self.flashUntil = -1
    self.staggerUntil = -1
    -- animation only
    self.moveT = -1e9     -- last time the boss was stepping
    self.recoilT = -1e9   -- last time a strike was parried
end

function Boss:setState(s, T)
    self.state = s
    self.stateT = T
end

function Boss:startAttack(def, T)
    self.attack = { def = def, start = T, fired = 0 }
    self:setState("attack", T)
    local impacts = {}
    for i, imp in ipairs(def.impacts) do impacts[i] = T + imp.at end
    if def.perilous then Audio.play("ping") end
    Events.emit("windup_start", { pattern = def.id, t = T, impacts = impacts })
end

function Boss:stagger(T)
    self.attack = nil
    self.staggerUntil = T + B.stagger_ms
    self:setState("stagger", T)
end

function Boss:update(T, dt, player, game)
    local dx = player.x - self.x
    local dist = math.abs(dx)
    local s = self.state

    if s == "idle" or s == "approach" then
        self.facing = dx >= 0 and 1 or -1
        if dist > B.engage then
            self.x = self.x + self.facing * B.speed * dt
            self.moveT = T
            if s ~= "approach" then self:setState("approach", T) end
        elseif s ~= "idle" then
            self:setState("idle", T)
        end
        if dist <= B.engage and T >= self.nextAt then
            self:startAttack(game.sequencer:next(), T)
        end
    elseif s == "attack" then
        local atk = self.attack
        local def = atk.def
        local el = T - atk.start
        local nextImp = def.impacts[atk.fired + 1]
        -- the player may have jumped over: turn to follow until the strike locks in
        if nextImp and dx * self.facing < -8 and el < nextImp.at - B.track_until then
            self.facing = -self.facing
        end
        -- keep closing distance during the wind-up, but lock in near the strike
        if nextImp and dist > B.engage and el < nextImp.at - B.track_until then
            self.x = self.x + self.facing * B.speed * dt
            self.moveT = T
        end
        while nextImp and el >= nextImp.at do
            atk.fired = atk.fired + 1
            FX.dust(self.x + self.facing * 24, config.arena.floor_y, T, nextImp.guard_posture >= 40)
            game:onImpact(self, nextImp, atk.start + nextImp.at, T)
            if self.state ~= "attack" then return end -- staggered by a parry
            nextImp = def.impacts[atk.fired + 1]
        end
        if el >= def.total then
            self.attack = nil
            self.nextAt = T + B.idle_between
            self:setState("idle", T)
        end
    elseif s == "stagger" then
        if T >= self.staggerUntil then
            game:onStaggerExpired(T)
        end
    end

    local a = config.arena
    self.x = U.clamp(self.x, a.wall_left + 10, a.wall_right - 10)
end

function Boss:currentPose(T)
    local s = self.state
    if s == "stagger" or s == "dead" then
        return "stagger", U.clamp((T - self.stateT) / B.stagger_ms, 0, 1)
    end
    if s == "attack" then
        local el = T - self.attack.start
        for _, seg in ipairs(self.attack.def.timeline) do
            if el < seg.to then
                return seg.pose, (el - seg.from) / (seg.to - seg.from)
            end
        end
        return "recover", 1
    end
    return "idle", 0
end

function Boss:isPerilousTelegraph()
    return self.state == "attack" and self.attack.def.perilous and self.attack.fired == 0
end

function Boss:draw(T)
    Art.draw(self, T)
end

return Boss
