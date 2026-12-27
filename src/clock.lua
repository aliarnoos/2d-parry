-- Fixed-step simulation clock (§1.2). Gameplay reads Clock.now (sim ms), never frame dt.
-- Input events are stamped with Clock.real() when they arrive, on the same timeline,
-- so timing windows are measured at sub-tick precision.
local Clock = {}

function Clock.init(hz, max_lag_ms)
    Clock.step = 1000 / hz
    Clock.max_lag = max_lag_ms or 250
    Clock.tick = 0
    Clock.now = 0
    Clock.offset = 0
    Clock.epoch = love.timer.getTime()
end

-- Wall time in sim ms (minus any skipped stalls).
function Clock.real()
    return (love.timer.getTime() - Clock.epoch) * 1000 - Clock.offset
end

-- Runs fn(now_ms, step_seconds) once per due tick.
function Clock.advance(fn)
    local real = Clock.real()
    local lag = real - Clock.now
    if lag > Clock.max_lag then
        Clock.offset = Clock.offset + (lag - Clock.max_lag)
        real = Clock.real()
    end
    local dt = Clock.step / 1000
    while Clock.now + Clock.step <= real do
        Clock.tick = Clock.tick + 1
        Clock.now = Clock.tick * Clock.step
        fn(Clock.now, dt)
    end
end

return Clock
