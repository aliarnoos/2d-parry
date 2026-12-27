-- §4 attack repertoire as data. Steps run in order; an { impact = ... } step takes no time
-- and marks the window centre (collision). Edit timings here.
--
-- Sword angles (radians, relative to facing): 0 = forward, +pi/2 = straight down,
-- -pi/2 = straight up, ~pi = behind.
local A = {}

A.poses = {
    idle       = { { 0, 0.6 }, { 1, 0.6 } },
    -- katana cut: chamber over the shoulder, then slash down through the target
    windup_h   = { { 0, 0.6 }, { 0.5, -2.6 }, { 0.82, -2.75 }, { 1, 0.0 } },
    strike_h   = { { 0, 0.0 }, { 0.4, 0.8 }, { 1, 0.95 } },
    pause_h    = { { 0, 0.95 }, { 1, 1.0 } },
    -- returning cut: from the low finish, back past the hip and up
    windup_h2  = { { 0, 1.0 }, { 0.55, 2.5 }, { 1, 0.0 } },
    strike_up  = { { 0, 0.0 }, { 0.4, -0.7 }, { 1, -0.85 } },
    -- overhead: raise, stall at apex, 50 ms drop
    raise      = { { 0, 0.6 }, { 1, -2.05 } },
    hold       = { { 0, -2.05 }, { 1, -2.05 } },
    drop       = { { 0, -2.05 }, { 1, 0.35 } },
    strike_v   = { { 0, 0.35 }, { 1, 0.5 } },
    -- perilous low sweep
    perilous   = { { 0, 0.6 }, { 0.85, 2.95 }, { 1, -0.1 } },
    strike_sw  = { { 0, -0.1 }, { 1, -0.35 } },
    recover    = { { 0, 0.95 }, { 1, 0.6 } },
    recover_up = { { 0, -0.85 }, { 1, 0.6 } },
    recover_v  = { { 0, 0.5 }, { 1, 0.6 } },
    recover_sw = { { 0, -0.35 }, { 1, 0.6 } },
    stagger    = { { 0, 1.2 }, { 1, 1.35 } },
}

A.defs = {
    ["ATK-01"] = {
        name = "Standard Horizontal Slash",
        steps = {
            { pose = "windup_h", ms = 650 },
            { impact = true, damage = 25, guard_posture = 15 },
            { pose = "strike_h", ms = 150 },
            { pose = "recover", ms = 500 },
        },
    },
    ["ATK-02"] = {
        name = "Rhythmic Two-Hit Combo",
        steps = {
            { pose = "windup_h", ms = 600 },
            { impact = true, damage = 20, guard_posture = 12 },
            { pose = "strike_h", ms = 150 },
            { pose = "pause_h", ms = 100 },
            { pose = "windup_h2", ms = 200 }, -- second impact 450 ms after the first
            { impact = true, damage = 20, guard_posture = 12 },
            { pose = "strike_up", ms = 150 },
            { pose = "recover_up", ms = 500 },
        },
    },
    ["ATK-03"] = {
        name = "Delayed Overhead Cleave",
        steps = {
            { pose = "raise", ms = 700 },
            { pose = "hold", ms = 350 },
            { pose = "drop", ms = 50 },    -- impact at 1,100 ms (table + telemetry example)
            { impact = true, damage = 30, guard_posture = 40 }, -- "posture crush" on guard
            { pose = "strike_v", ms = 150 },
            { pose = "recover_v", ms = 600 },
        },
    },
    ["ATK-04"] = {
        name = "Perilous Horizontal Sweep",
        perilous = true,
        steps = {
            { pose = "perilous", ms = 800 },
            { impact = true, damage = 35, perilous = true },
            { pose = "strike_sw", ms = 150 },
            { pose = "recover_sw", ms = 600 },
        },
    },
}

A.order = { "ATK-01", "ATK-02", "ATK-03", "ATK-04" }

-- Precompute offsets: def.timeline (poses), def.impacts, def.total.
for id, def in pairs(A.defs) do
    def.id = id
    def.timeline, def.impacts = {}, {}
    local t = 0
    for _, s in ipairs(def.steps) do
        if s.impact then
            def.impacts[#def.impacts + 1] = {
                at = t,
                damage = s.damage,
                guard_posture = s.guard_posture or 0,
                perilous = s.perilous or false,
            }
        else
            def.timeline[#def.timeline + 1] = { pose = s.pose, from = t, to = t + s.ms }
            t = t + s.ms
        end
    end
    def.total = t
end

return A
