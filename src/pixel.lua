-- Tiny software rasteriser for 16-bit style sprites: every fighter is drawn into a small
-- palette-indexed buffer (hard edges, 4-tone ramps, dark outlines), then uploaded as a texture.
local ffi = require("ffi")

local Pixel = {}
Pixel.__index = Pixel

local floor, ceil, sqrt, max, min = math.floor, math.ceil, math.sqrt, math.max, math.min

-- Shared palette. Index 0 is transparent, 1 is the outline colour.
local palette = ffi.new("uint32_t[256]")
local count = 1

local function pack(hex)
    local r, g, b = floor(hex / 65536) % 256, floor(hex / 256) % 256, hex % 256
    return r + g * 256 + b * 65536 + 255 * 16777216 -- rgba8, little endian
end

-- Registers a colour, returns its palette index.
function Pixel.color(hex)
    palette[count] = pack(hex)
    count = count + 1
    return count - 1
end

Pixel.OUTLINE = Pixel.color(0x0C0A14)
local OUTLINE = Pixel.OUTLINE

-- Registers a dark-to-light 4-tone ramp, returns the index of the darkest tone.
function Pixel.ramp(a, b, c, d)
    local base = Pixel.color(a)
    Pixel.color(b) Pixel.color(c) Pixel.color(d)
    return base
end

-- ox, oy: the sprite's origin (feet centre) inside the buffer.
function Pixel.new(w, h, ox, oy)
    local self = setmetatable({ w = w, h = h, ox = ox, oy = oy }, Pixel)
    self.buf = ffi.new("uint8_t[?]", w * h)
    self.data = love.image.newImageData(w, h)
    self.ptr = ffi.cast("uint32_t*", self.data:getFFIPointer())
    self.image = love.graphics.newImage(self.data)
    self.image:setFilter("nearest", "nearest")
    return self
end

function Pixel:clear()
    ffi.fill(self.buf, self.w * self.h, 0)
end

function Pixel:plot(x, y, c)
    x, y = floor(x + self.ox + 0.5), floor(y + self.oy + 0.5)
    if x >= 0 and y >= 0 and x < self.w and y < self.h then
        self.buf[y * self.w + x] = c
    end
end

function Pixel:rect(x, y, w, h, c)
    for j = 0, h - 1 do
        for i = 0, w - 1 do self:plot(x + i, y + j, c) end
    end
end

-- Tapered capsule. flat: single colour; otherwise base is a ramp lit from above-front.
-- bands: every Nth pixel along the axis is drawn in `trim` (lamellar armour, wrappings).
function Pixel:capsule(base, x1, y1, r1, x2, y2, r2, flat, bands, trim)
    local ox, oy, w, h, buf = self.ox, self.oy, self.w, self.h, self.buf
    x1, y1, x2, y2 = x1 + ox, y1 + oy, x2 + ox, y2 + oy
    local rm = max(r1, r2)
    local xa, xb = max(0, floor(min(x1, x2) - rm)), min(w - 1, ceil(max(x1, x2) + rm))
    local ya, yb = max(0, floor(min(y1, y2) - rm)), min(h - 1, ceil(max(y1, y2) + rm))
    local dx, dy = x2 - x1, y2 - y1
    local len2 = dx * dx + dy * dy
    local len = sqrt(len2)
    for y = ya, yb do
        for x = xa, xb do
            local px, py = x - x1, y - y1
            local t = len2 > 0 and (px * dx + py * dy) / len2 or 0
            if t < 0 then t = 0 elseif t > 1 then t = 1 end
            local r = r1 + (r2 - r1) * t
            local nx, ny = px - dx * t, py - dy * t
            if nx * nx + ny * ny <= r * r then
                local c = base
                if not flat then
                    local lit = (nx * 0.45 - ny * 0.9) / r
                    c = base + (lit > 0.55 and 3 or lit > 0.0 and 2 or lit > -0.55 and 1 or 0)
                    if bands and floor(t * len) % bands == bands - 1 then c = trim or base end
                end
                buf[y * w + x] = c
            end
        end
    end
end

-- Chain of capsules sharing one outline. pts = { x, y, r, x, y, r, ... }
function Pixel:limb(base, pts, bands, trim)
    for i = 1, #pts - 3, 3 do
        self:capsule(OUTLINE, pts[i], pts[i + 1], pts[i + 2] + 1, pts[i + 3], pts[i + 4], pts[i + 5] + 1, true)
    end
    for i = 1, #pts - 3, 3 do
        self:capsule(base, pts[i], pts[i + 1], pts[i + 2], pts[i + 3], pts[i + 4], pts[i + 5], false, bands, trim)
    end
end

-- rows: strings; key: char -> palette index. Spaces and dots are transparent.
function Pixel:stamp(rows, key, x, y)
    x, y = floor(x + 0.5), floor(y + 0.5)
    for j = 1, #rows do
        local row = rows[j]
        for i = 1, #row do
            local c = key[row:sub(i, i)]
            if c then self:plot(x + i - 1, y + j - 1, c) end
        end
    end
end

-- Sword from the hand (gx, gy) along `ang`. curve bows the blade away from the edge.
-- c = { grip, guard, spine, steel, edge }
function Pixel:sword(gx, gy, ang, hilt, len, curve, c)
    local dx, dy = math.cos(ang), math.sin(ang)
    local nx, ny = -dy, dx -- towards the cutting edge
    local function at(d, o)
        local u = d / len
        local bow = d > 0 and -curve * 4 * u * (1 - u) or 0
        return gx + dx * d + nx * (o + bow), gy + dy * d + ny * (o + bow)
    end
    for d = -hilt - 1, len + 1, 0.5 do
        for o = -2, 2 do
            local x, y = at(d, o)
            self:plot(x, y, OUTLINE)
        end
    end
    for d = 4, len, 0.5 do
        local tip = d > len - 3
        local x, y
        if not tip then x, y = at(d, -1) self:plot(x, y, c.spine) end
        x, y = at(d, 0) self:plot(x, y, c.steel)
        x, y = at(d, 1) self:plot(x, y, c.edge)
    end
    for d = -hilt, 3, 0.5 do
        for o = -0.5, 0.5 do
            local x, y = at(d, o)
            self:plot(x, y, floor(d + hilt) % 3 == 2 and c.guard or c.grip)
        end
    end
    for o = -3, 3, 0.5 do
        local x, y = at(3.5, o)
        self:plot(x, y, c.guard)
    end
end

-- flash: optional palette index that replaces every non-outline colour (hit flash).
function Pixel:upload(flash)
    local buf, ptr = self.buf, self.ptr
    local fc = flash and palette[flash]
    for i = 0, self.w * self.h - 1 do
        local c = buf[i]
        if c == 0 then ptr[i] = 0
        elseif fc and c ~= OUTLINE then ptr[i] = fc
        else ptr[i] = palette[c] end
    end
    self.image:replacePixels(self.data)
end

-- turns: quarter turns about a point `pivot` px above the feet (somersaults stay pixel-exact)
function Pixel:drawTurned(x, y, facing, turns, pivot)
    love.graphics.draw(self.image, floor(x), floor(y) - pivot, turns * math.pi / 2, facing, 1, self.ox, self.oy - pivot)
end

function Pixel:draw(x, y, facing)
    love.graphics.draw(self.image, floor(x), floor(y), 0, facing, 1, self.ox, self.oy)
end

return Pixel
