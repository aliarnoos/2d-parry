-- Tiny event bus. Hooks for haptics (§5) and telemetry (§6) subscribe here.
-- Events emitted:
--   windup_start   { pattern, t, impacts = {absolute sim ms, ...} }
--   impact_resolved{ trial, pattern, t_windup, t_center, t_input, error, outcome, spam, perilous }
--                    outcome "Cancelled": undecided when an earlier parry broke the boss's posture
--   trial_start    { trial, t, window }
--   trial_end      { trial, t, result }
local Events = { handlers = {} }

function Events.on(name, fn)
    local list = Events.handlers[name]
    if not list then
        list = {}
        Events.handlers[name] = list
    end
    list[#list + 1] = fn
end

function Events.emit(name, payload)
    local list = Events.handlers[name]
    if list then
        for i = 1, #list do list[i](payload) end
    end
    local any = Events.handlers["*"]
    if any then
        for i = 1, #any do any[i](name, payload) end
    end
end

return Events
