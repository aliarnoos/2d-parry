-- 5x7 arcade font (upper case only). Each glyph is five column bytes, low bit at the top.
local Font = {}

local GLYPHS = {
    [" "] = "0000000000", ["!"] = "00005F0000", ["'"] = "0000070000", ["("] = "001C224100", [")"] = "0041221C00",
    ["+"] = "08083E0808", [","] = "0050300000", ["-"] = "0808080808", ["."] = "0060600000", ["/"] = "2010080402",
    ["0"] = "3E5149453E", ["1"] = "00427F4000", ["2"] = "4261514946", ["3"] = "2141454B31", ["4"] = "1814127F10",
    ["5"] = "2745454539", ["6"] = "3C4A494930", ["7"] = "0171090503", ["8"] = "3649494936", ["9"] = "064949291E",
    [":"] = "0036360000", ["="] = "1414141414", ["?"] = "0201510906", ["%"] = "2313086462", ["|"] = "00007F0000",
    A = "7E1111117E", B = "7F49494936", C = "3E41414122", D = "7F4141221C", E = "7F49494941", F = "7F09090901",
    G = "3E4149497A", H = "7F0808087F", I = "00417F4100", J = "2040413F01", K = "7F08142241", L = "7F40404040",
    M = "7F020C027F", N = "7F0408107F", O = "3E4141413E", P = "7F09090906", Q = "3E4151215E", R = "7F09192946",
    S = "4649494931", T = "01017F0101", U = "3F4040403F", V = "1F2040201F", W = "3F4038403F", X = "6314081463",
    Y = "0708700807", Z = "6151494543",
}

function Font.load()
    local order = {}
    for ch in pairs(GLYPHS) do order[#order + 1] = ch end
    table.sort(order)
    -- ImageFont layout: glyphs separated by single columns of a marker colour
    local data = love.image.newImageData(#order * 6 + 1, 8)
    for y = 0, 7 do data:setPixel(0, y, 1, 0, 1, 1) end
    for i, ch in ipairs(order) do
        local x0 = (i - 1) * 6 + 1
        for col = 0, 4 do
            local bits = tonumber(GLYPHS[ch]:sub(col * 2 + 1, col * 2 + 2), 16)
            for y = 0, 6 do
                if math.floor(bits / 2 ^ y) % 2 == 1 then data:setPixel(x0 + col, y, 1, 1, 1, 1) end
            end
        end
        for y = 0, 7 do data:setPixel(x0 + 5, y, 1, 0, 1, 1) end
    end
    Font.font = love.graphics.newImageFont(data, table.concat(order), 1)
    Font.font:setFilter("nearest", "nearest")
end

local function clean(str)
    return (str:upper():gsub(".", function(ch) return GLYPHS[ch] and ch or "?" end))
end

function Font.width(str, scale)
    return (#str * 6 - 1) * (scale or 1)
end

-- Text with a one-pixel dark outline, on the virtual canvas.
function Font.print(str, x, y, color, align, scale)
    local lg = love.graphics
    scale = scale or 1
    str = clean(str)
    if align == "center" then x = x - Font.width(str, scale) / 2
    elseif align == "right" then x = x - Font.width(str, scale) end
    x, y = math.floor(x), math.floor(y)
    lg.setFont(Font.font)
    lg.setColor(0.04, 0.03, 0.08)
    for oy = -1, 1 do
        for ox = -1, 1 do
            if ox ~= 0 or oy ~= 0 then lg.print(str, x + ox * scale, y + oy * scale, 0, scale, scale) end
        end
    end
    lg.setColor(color or { 1, 1, 1 })
    lg.print(str, x, y, 0, scale, scale)
end

return Font
