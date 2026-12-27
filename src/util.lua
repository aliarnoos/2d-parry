local U = {}

function U.clamp(v, a, b)
    if v < a then return a end
    if v > b then return b end
    return v
end

function U.lerp(a, b, u)
    return a + (b - a) * u
end

function U.sign(x)
    if x > 0 then return 1 elseif x < 0 then return -1 end
    return 0
end

-- kf = { {u, value}, ... } with u ascending in [0, 1]
function U.keyframes(kf, u)
    if u <= kf[1][1] then return kf[1][2] end
    for i = 2, #kf do
        local a, b = kf[i - 1], kf[i]
        if u <= b[1] then
            local s = (u - a[1]) / (b[1] - a[1])
            return a[2] + (b[2] - a[2]) * s
        end
    end
    return kf[#kf][2]
end

return U
