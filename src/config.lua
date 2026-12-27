-- All tunables in one place. Times are milliseconds of simulation time,
-- distances are virtual pixels (480x270 canvas).
return {
    tick_hz = 120,          -- §1.2 deterministic step
    max_lag_ms = 250,       -- stalls longer than this are skipped, not simulated

    virtual_w = 480,
    virtual_h = 270,
    fullscreen = true,      -- start filling the screen; F11 switches to a window

    arena = {
        floor_y = 222,
        wall_left = 28,
        wall_right = 452,
    },

    parries_to_kill = 8,    -- "X" deflections to break posture

    deflect = {
        window = 150,           -- §3.1 full parry window, centred on impact (set in the main menu)
        tiers = { 1, 110 / 150, 80 / 150 }, -- share of the window left per spam tier (150/110/80)
        spam_window = 450,
        idle_reset = 500,
        pose_ms = 150,
    },

    player = {
        start_x = 170,
        speed = 90,             -- px/s
        guard_speed = 45,
        max_health = 200,
        max_posture = 100,
        posture_decay = 12,     -- per second, after posture_delay without guarding
        posture_delay = 1000,
        dodge_ms = 220,
        dodge_iframes = 150,    -- §3.2, from frame 0
        dodge_distance = 50,
        attack_ms = 320,
        attack_active = 110,    -- moment the slash connects
        attack_reach = 64,      -- must cover boss.engage so a deathblow lands from fighting range
        hit_stun = 300,
        separation = 22,        -- min distance to the boss
        jump = {
            enabled = true,     -- false removes the jump (e.g. for spec-exact study sessions)
            height = 92,        -- apex of the feet; the boss is about 76 tall
            ms = 640,
            speed = 150,        -- px/s sideways while airborne
            pass_height = 50,   -- feet above this may cross over the boss
            safe_height = 60,   -- feet above this are out of reach of every strike
        },
    },

    boss = {
        start_x = 310,
        speed = 60,
        engage = 58,            -- starts an attack inside this distance
        reach = 68,             -- strike hits the player inside this distance
        track_until = 220,      -- keeps closing distance until this long before an impact
        start_delay = 1200,
        idle_between = 700,
        stagger_ms = 1200,      -- §3.3 deathblow window
    },

    sequencer = {
        mode = "scripted",      -- "scripted" | "adaptive"
        participant = 1,        -- picks the Latin-square starting row
        seed = 20261222,
        block_size = 8,         -- adaptive: each block contains every pattern equally
    },

    menu = {
        window_min = 40,
        window_max = 2000,
        window_step = 10,
        coarse_from = 300,      -- from here up the menu moves in coarse_step
        coarse_step = 50,
        after_fight = "menu",   -- "menu" | "next" (automatic reset within reset_ms, §3.3)
        result_ms = 1500,       -- how long the result stays up before the menu returns
    },

    music = {
        enabled = true,
        volume = 0.3,           -- kept under the parry, hit and perilous cues
    },

    fx_life_ms = 120,           -- §2.2
    reset_ms = 150,             -- §3.3 (< 200 ms)
    banner_ms = 1800,

    input = {
        deadzone = 0.3,
    },
}
