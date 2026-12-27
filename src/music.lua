-- Background music, synthesised at load like every other sound (no asset files).
-- Slow and low: temple drone, taiko, plucked koto and a breathy shakuhachi in the
-- D "in" scale (D Eb G A Bb). Notes wrap around the buffer, so the loop has no seam.
local config = require("src.config")

local Music = { on = true }

local RATE = 22050
local BPM = 66
local BARS = 12
local TAU = math.pi * 2
local sin, exp, floor = math.sin, math.exp, math.floor

local BEAT = 60 / BPM
local N = floor(BARS * 4 * BEAT * RATE)
local LENGTH = N / RATE

local HZ = { D2 = 73.42, A2 = 110, Bb2 = 116.54, D3 = 146.83, Eb3 = 155.56, G3 = 196, A3 = 220, Bb3 = 233.08,
    D4 = 293.66, Eb4 = 311.13, G4 = 392, A4 = 440 }

-- { bar, beat, note, loudness }
local KOTO = {
    { 1, 1, "D3", 1 }, { 1, 3, "A3", 0.7 }, { 1, 3.5, "Bb3", 0.6 }, { 2, 1, "A3", 0.8 }, { 2, 3, "G3", 0.6 },
    { 3, 1, "Eb3", 0.9 }, { 3, 2.5, "G3", 0.6 }, { 3, 3, "A3", 0.7 }, { 4, 1, "D3", 0.9 }, { 4, 1.12, "A3", 0.5 },
    { 5, 1, "D3", 0.8 }, { 6, 3, "Bb2", 0.7 }, { 7, 1, "A2", 0.9 }, { 8, 3, "Eb3", 0.6 }, { 8, 4, "D3", 0.7 },
    { 9, 1, "D3", 1 }, { 9, 2, "D4", 0.6 }, { 9, 2.5, "Bb3", 0.6 }, { 9, 3, "A3", 0.7 }, { 10, 1, "G3", 0.8 },
    { 10, 2.5, "A3", 0.5 }, { 10, 3, "Eb3", 0.8 }, { 11, 1, "D3", 0.9 }, { 12, 1, "A2", 0.9 }, { 12, 3, "Eb3", 0.6 },
}
-- { bar, beat, note, beats, loudness }
local FLUTE = {
    { 5, 2, "A3", 2.5, 0.8 }, { 6, 1, "Bb3", 1, 0.7 }, { 6, 2, "A3", 2.5, 0.8 },
    { 7, 2, "D4", 2, 0.9 }, { 7, 4, "Eb4", 1, 0.8 }, { 8, 1, "D4", 2.5, 0.8 },
    { 11, 2, "G3", 1.5, 0.7 }, { 11, 3.5, "A3", 3.5, 0.8 },
}

local function compose()
    local rng = love.math.newRandomGenerator(11)
    local buf = {}
    for i = 0, N - 1 do buf[i] = 0 end
    local function at(bar, beat) return floor(((bar - 1) * 4 + beat - 1) * BEAT * RATE) end

    -- drone: frequencies snapped so a whole number of cycles fits the loop
    local function snap(f) return floor(f * LENGTH + 0.5) / LENGTH end
    local f1, f2, f3, slow = snap(HZ.D2), snap(HZ.D2 + 0.4), snap(HZ.A2), 3 / LENGTH
    for i = 0, N - 1 do
        local t = i / RATE
        local swell = 0.7 + 0.3 * sin(TAU * slow * t)
        buf[i] = swell * (0.11 * sin(TAU * f1 * t) + 0.09 * sin(TAU * f2 * t)
            + 0.03 * sin(TAU * 2 * f1 * t) + 0.05 * (1.3 - swell) * sin(TAU * f3 * t))
    end

    local function taiko(start, vol, low)
        local lp = 0
        for k = 0, floor(0.9 * RATE) do
            local t = k / RATE
            lp = lp + ((rng:random() * 2 - 1) - lp) * 0.12
            local body = sin(TAU * (low * t + 1.6 * (1 - exp(-t * 26)))) * exp(-t * 5.5)
            local i = (start + k) % N
            buf[i] = buf[i] + vol * (body + 0.8 * lp * exp(-t * 45)) * math.min(1, k / 20)
        end
    end
    for bar = 1, BARS do
        taiko(at(bar, 1), 0.42, 52)
        if bar % 2 == 0 then taiko(at(bar, 2.5), 0.16, 70) end
        taiko(at(bar, 3), 0.24, 60)
        if bar % 4 == 3 then taiko(at(bar, 4.5), 0.16, 70) end
    end
    -- slow accelerating roll into bars 5 and 9 and back to the top
    for _, bar in ipairs({ 4, 8, 12 }) do
        local beat, gap = 3.5, 0.42
        while beat < 4.95 do
            taiko(at(bar, beat), 0.07 + 0.09 * (beat - 3.5), 74)
            beat, gap = beat + gap, math.max(0.12, gap * 0.8)
        end
    end

    -- koto: Karplus-Strong string
    for _, n in ipairs(KOTO) do
        local period = RATE / HZ[n[3]]
        local size = floor(period)
        local line, prev = {}, 0
        for k = 0, size - 1 do
            prev = prev + ((rng:random() * 2 - 1) - prev) * 0.45
            line[k] = prev
        end
        local start, len = at(n[1], n[2]), floor(2.6 * RATE)
        -- read at a fractional step so the short delay line stays in tune
        local step, pos, last = size / period, 0, 0
        local idx = 0
        for k = 0, len do
            while idx <= pos do
                local c = idx % size
                line[c] = 0.996 * (0.5 * line[c] + 0.5 * line[(c + 1) % size])
                idx = idx + 1
            end
            last = line[floor(pos) % size]
            pos = pos + step
            local i = (start + k) % N
            buf[i] = buf[i] + 0.42 * n[4] * last * math.min(1, (len - k) / 2000)
        end
    end

    -- shakuhachi: soft tone that scoops up to pitch, late vibrato, breath noise
    for _, n in ipairs(FLUTE) do
        local f, dur = HZ[n[3]], n[4] * BEAT
        local start, phase, lp = at(n[1], n[2]), 0, 0
        for k = 0, floor(dur * RATE) do
            local t = k / RATE
            local env = math.min(1, t / 0.18) * math.min(1, (dur - t) / 0.35)
            local vib = 0.010 * math.min(1, t / 1.2) * sin(TAU * 4.6 * t)
            phase = phase + f * (1 - 0.05 * exp(-t * 11) + vib) / RATE
            lp = lp + ((rng:random() * 2 - 1) - lp) * 0.2
            local tone = sin(TAU * phase) + 0.22 * sin(TAU * 2 * phase) + 0.06 * sin(TAU * 3 * phase)
            local i = (start + k) % N
            buf[i] = buf[i] + 0.12 * n[5] * env * (tone + 0.5 * lp * (1 + exp(-t * 8)))
        end
    end

    -- hall echo (circular) and normalise
    local taps = { { 0.137, 0.22 }, { 0.311, 0.16 }, { 0.523, 0.11 }, { 0.797, 0.07 } }
    for _, tap in ipairs(taps) do tap[1] = floor(tap[1] * RATE) end
    local out, peak = {}, 0
    for i = 0, N - 1 do
        local v = buf[i]
        for j = 1, #taps do v = v + buf[(i - taps[j][1]) % N] * taps[j][2] end
        out[i] = v
        peak = math.max(peak, math.abs(v))
    end
    local data = love.sound.newSoundData(N, RATE, 16, 1)
    for i = 0, N - 1 do data:setSample(i, out[i] / peak * 0.95) end
    return data
end

function Music.load()
    Music.source = love.audio.newSource(compose(), "static")
    Music.source:setLooping(true)
    Music.source:setVolume(config.music.volume)
    Music.on = config.music.enabled
    if Music.on then Music.source:play() end
end

function Music.toggle()
    Music.on = not Music.on
    if Music.on then Music.source:play() else Music.source:pause() end
end

return Music
