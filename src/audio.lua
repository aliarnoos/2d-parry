-- Procedurally generated cues (no asset files).
local Audio = { sources = {}, enabled = true }

local RATE = 44100
local TAU = math.pi * 2

local function noiseGen(seed)
    local s = seed
    return function()
        s = (s * 1103515245 + 12345) % 2147483648
        return (s / 1073741824) - 1
    end
end

local function make(dur, vol, fn)
    local n = math.floor(dur * RATE)
    local sd = love.sound.newSoundData(n, RATE, 16, 1)
    for i = 0, n - 1 do
        local v = fn(i / RATE) * vol
        if v > 1 then v = 1 elseif v < -1 then v = -1 end
        sd:setSample(i, v)
    end
    return love.audio.newSource(sd, "static")
end

function Audio.load()
    local nz = noiseGen(1)
    local exp, sin, floor = math.exp, math.sin, math.floor

    -- successful parry: two-operator FM steel clang (Mega Drive style) over a sharp click
    local rng = love.math.newRandomGenerator(3)
    local function fm(t, f, ratio, index) return sin(TAU * f * t + index * sin(TAU * f * ratio * t)) end
    Audio.sources.parry = make(0.6, 0.62, function(t)
        local click = t < 0.006 and (rng:random() * 2 - 1) * (1 - t / 0.006) or 0
        local clang = fm(t, 1244, 1.414, 5 * exp(-t * 22)) * exp(-t * 6.5)
        local ring = fm(t, 2794, 1.19, 1.6 * exp(-t * 10)) * exp(-t * 5)
        local body = fm(t, 415, 2.76, 3 * exp(-t * 30)) * exp(-t * 20)
        return 0.6 * click + 0.65 * clang + 0.35 * ring + 0.4 * body
    end)
    -- dull guard thud
    Audio.sources.thud = make(0.18, 0.8, function(t)
        return (sin(TAU * 95 * t) + 0.35 * nz()) * exp(-t * 28)
    end)
    -- perilous 800 Hz ping
    Audio.sources.ping = make(0.32, 0.45, function(t)
        local env = t < 0.24 and 1 or exp(-(t - 0.24) * 45)
        return sin(TAU * 800 * t) * env
    end)
    -- taking a hit: falling kick, crunchy held noise and a short pained growl
    local crunch = 0
    local step = 0
    Audio.sources.hit = make(0.38, 0.95, function(t)
        if step % 7 == 0 then crunch = rng:random() * 2 - 1 end
        step = step + 1
        local kick = sin(TAU * (55 * t + 170 / 28 * (1 - exp(-28 * t)))) * exp(-t * 11)
        local growl = t > 0.05 and fm(t, 150 - 130 * t, 0.5, 2.5) * exp(-(t - 0.05) * 12) or 0
        local v = 0.75 * kick + 0.7 * crunch * exp(-t * 20) + 0.35 * growl
        return floor(v * 24 + 0.5) / 24 -- coarse steps, like an 8-bit sample channel
    end)
    -- deathblow
    Audio.sources.deathblow = make(0.6, 0.6, function(t)
        return (sin(TAU * 520 * t) + 0.7 * sin(TAU * 780 * t) + 0.4 * nz()) * exp(-t * 6)
    end)
    -- posture break / stagger
    Audio.sources.posture = make(0.45, 0.6, function(t)
        return (sin(TAU * (330 - 160 * t) * t) + 0.3 * nz()) * exp(-t * 5)
    end)
    -- dodge whoosh
    Audio.sources.whoosh = make(0.16, 0.25, function(t)
        return nz() * sin(math.pi * t / 0.16)
    end)
    -- jump: short rising breath of cloth
    Audio.sources.jump = make(0.16, 0.3, function(t)
        return (sin(TAU * (170 + 900 * t) * t) * 0.6 + 0.4 * nz()) * exp(-t * 16) * math.min(1, t / 0.01)
    end)
    -- landing: soft step
    Audio.sources.land = make(0.1, 0.35, function(t)
        return (sin(TAU * 80 * t) + 0.3 * nz()) * exp(-t * 45)
    end)
    -- player swing
    Audio.sources.swing = make(0.1, 0.2, function(t)
        return nz() * exp(-t * 30)
    end)
    -- deflect pressed without a strike (quiet click)
    Audio.sources.click = make(0.04, 0.2, function(t)
        return sin(TAU * 2200 * t) * exp(-t * 120)
    end)
end

function Audio.play(name)
    if not Audio.enabled then return end
    local s = Audio.sources[name]
    if s then
        s:stop()
        s:play()
    end
end

return Audio
