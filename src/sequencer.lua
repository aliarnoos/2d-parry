-- §4.2 attack sequencing.
--  scripted: balanced 4x4 Latin square, starting row picked by participant number,
--            rows played in order and repeated. Every participant with the same
--            number gets the identical sequence.
--  adaptive: seeded weighted bag. Within each block every pattern appears
--            block_size/4 times; weights favour the patterns used least so far.
local Attacks = require("src.attacks")

local Sequencer = {}
Sequencer.__index = Sequencer

local SQUARE = {
    { 1, 2, 4, 3 },
    { 2, 3, 1, 4 },
    { 3, 4, 2, 1 },
    { 4, 1, 3, 2 },
}

function Sequencer.new(cfg)
    local self = setmetatable({}, Sequencer)
    self.cfg = cfg
    self:setMode(cfg.mode)
    return self
end

function Sequencer:setMode(mode)
    self.mode = mode
    self.rng = love.math.newRandomGenerator(self.cfg.seed)
    self.count = 0
    self.row = ((self.cfg.participant - 1) % 4) + 1
    self.col = 0
    self:newBlock()
end

function Sequencer:toggleMode()
    self:setMode(self.mode == "scripted" and "adaptive" or "scripted")
end

function Sequencer:newBlock()
    local quota = math.max(1, math.floor(self.cfg.block_size / #Attacks.order))
    self.remaining = {}
    for i = 1, #Attacks.order do self.remaining[i] = quota end
end

function Sequencer:next()
    self.count = self.count + 1
    local idx
    if self.mode == "scripted" then
        self.col = self.col + 1
        if self.col > 4 then
            self.col = 1
            self.row = (self.row % 4) + 1
        end
        idx = SQUARE[self.row][self.col]
    else
        local total = 0
        for i = 1, #self.remaining do total = total + self.remaining[i] end
        if total == 0 then
            self:newBlock()
            for i = 1, #self.remaining do total = total + self.remaining[i] end
        end
        local r = self.rng:random() * total
        for i = 1, #self.remaining do
            r = r - self.remaining[i]
            if r < 0 then idx = i break end
        end
        idx = idx or #self.remaining
        self.remaining[idx] = self.remaining[idx] - 1
    end
    return Attacks.defs[Attacks.order[idx]]
end

return Sequencer
