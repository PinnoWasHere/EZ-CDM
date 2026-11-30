local _, ns = ...

-- The "wash" effect for EZ-CDM's conditions (Conditions.lua), on Daylight UI's
-- API.Attach holder of the piece's frame, or on a line's layer when a client part
-- drives it. opts = { id, color } or { id, look = "desat" }: one look per id.
--   tint   a color laid over the icon at Daylight UI's wash strength, in and out
--          with API.Fade at its FAST speed. mana is Daylight UI's mana blue
--          (Style.PowerColor("MANA")).
--   desat  the gray: a desaturated copy of the piece's own icon (Bridge.PieceIcon)
--          with its texture, crop, color and masks, and Daylight UI's shade over
--          it. It sits at the icon's own frame level, so the swipe, the numbers
--          and the border stay on top. It shows and goes at once, as the game's
--          own gray does, and follows the icon as it swaps (SPELL_UPDATE_ICON).
-- The "glow" effect runs Daylight UI's Cooldown Manager glow round the holder, or
-- round a line's layer, whose alpha a client part sets: its ring, or a light style
-- at its size. Motion off gives the ring, as Daylight UI's own glows.
-- The "sound" effect plays a sound line once as it turns on.

local Bridge, Conditions = ns.Bridge, ns.Conditions

local Overlay = {}
ns.Overlay = Overlay

-- Debug handle for an in-game check.
EZCDM_Overlay = Overlay

local API = _G.DaylightUI and _G.DaylightUI.API

-- Holder -> { [id] = texture }.
local washes = setmetatable({}, { __mode = "k" })

-- A color name -> r, g, b from Daylight UI, or nil.
Overlay.COLORS = {
    mana = function() return Bridge.ManaColor() end,
}

-- Target -> { [id] = { frame, tex, shade, masks, key } }: the gray copies.
local copies = setmetatable({}, { __mode = "k" })

local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) end

local function dropMask(c, i)
    c.tex:RemoveMaskTexture(c.masks[i])
    c.shade:RemoveMaskTexture(c.masks[i])
    c.masks[i] = nil
end

-- One mask of ours per mask on the icon: its file, laid where the icon's is.
local function copyMasks(c, icon)
    local n = type(icon.GetNumMaskTextures) == "function" and icon:GetNumMaskTextures() or 0
    if secret(n) then return end
    for i = 1, n do
        local m = icon:GetMaskTexture(i)
        local mine = c.masks[i]
        if not mine then
            mine = c.frame:CreateMaskTexture()
            c.masks[i] = mine
            c.tex:AddMaskTexture(mine)
            c.shade:AddMaskTexture(mine)
        end
        local file = m and m:GetTexture()
        if file ~= nil and not secret(file) then
            mine:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        end
        mine.over = m or icon
        mine:ClearAllPoints()
        mine:SetAllPoints(mine.over)
    end
    for i = #c.masks, n + 1, -1 do dropMask(c, i) end
end

-- A plain copy on a piece no item draws (an aura icon holder's piece, where the
-- client's own button holds the icon): the spell's texture as the editor shows it,
-- cropped as Daylight UI crops an icon, over the whole target. False with none.
local function standIn(c, frame)
    local file = c.file
    if file == nil then file = Bridge.SpellTexture(tonumber(c.key) or c.key) end
    if not frame or file == nil then return false end
    c.tex:ClearAllPoints()
    c.tex:SetAllPoints(c.frame)
    c.tex:SetTexture(file)
    Bridge.CropIcon(c.tex)
    c.tex:SetVertexColor(1, 1, 1, 1)
    c.tex:SetDesaturated(false)
    for i = #c.masks, 1, -1 do dropMask(c, i) end
    c.over = c.frame
    return true
end

-- Lays the copy on the piece's icon as it is now. Plain values only, so a secret
-- texture or crop keeps the last one. False when the piece has no icon; a plain
-- copy then stands in with the spell's texture.
local function follow(c)
    local frame = Conditions.FrameOf(c.key)
    local icon = frame and Bridge.PieceIcon(frame)
    if not icon then return c.plain == true and standIn(c, frame) end
    c.over = icon
    local owner = icon:GetParent()
    if owner then
        c.frame:SetFrameStrata(owner:GetFrameStrata())
        local level = owner:GetFrameLevel()
        if type(level) == "number" and not secret(level) then c.frame:SetFrameLevel(level) end
    end
    c.tex:ClearAllPoints()
    c.tex:SetAllPoints(icon)
    local file = c.file
    if file == nil then file = icon:GetTexture() end
    if file ~= nil and not secret(file) then c.tex:SetTexture(file) end
    local coords = { icon:GetTexCoord() }
    if #coords > 0 and not secret(coords[1]) then c.tex:SetTexCoord(unpack(coords)) end
    local r, g, b, a = icon:GetVertexColor()
    if r ~= nil and not secret(r) then c.tex:SetVertexColor(r, g, b, a) end
    c.tex:SetDesaturated(not c.plain)
    copyMasks(c, icon)
    return true
end

-- The game's item swaps its icon on these (CooldownViewer.lua RefreshSpellTexture).
-- Each copy follows a frame later, once the item has.
local swaps = CreateFrame("Frame")
local listening = false
swaps:SetScript("OnEvent", function()
    C_Timer.After(0, function()
        for _, set in pairs(copies) do
            for _, c in pairs(set) do follow(c) end
        end
    end)
end)

-- plain: a copy in the icon's own color with no shade (Looks.lua's swap), else
-- the gray.
local function copyFor(target, id, key, plain)
    local set = copies[target]
    if not set then
        set = {}
        copies[target] = set
    end
    local c = set[id]
    if not c then
        local f = CreateFrame("Frame", nil, target)
        f:SetAllPoints(target)
        f:SetAlpha(0)
        local tex = f:CreateTexture(nil, "ARTWORK")
        local shade = f:CreateTexture(nil, "ARTWORK", nil, 3)
        shade:SetAllPoints(tex)
        if plain then
            shade:Hide()
        else
            local file, alpha = Bridge.IconShade()
            if file then shade:SetTexture(file) end
            shade:SetVertexColor(0, 0, 0, alpha or 0)
        end
        c = { frame = f, tex = tex, shade = shade, masks = {}, plain = plain and true or nil }
        set[id] = c
        if not listening then
            listening = true
            swaps:RegisterEvent("SPELL_UPDATE_ICON")
            swaps:RegisterEvent("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED")
        end
    end
    c.key = key
    return c
end

-- The gray copy at full strength, or gone, at once, as the game's own gray.
local function gray(target, on, opts)
    local id = opts.id
    local c = on and opts.key ~= nil and copyFor(target, id, opts.key) or (copies[target] and copies[target][id])
    if not c then return end
    if on and not follow(c) then on = false end
    API.Fade(c.frame, on and 1 or 0, 0)
end

local function textureFor(holder, id)
    local set = washes[holder]
    if not set then
        set = {}
        washes[holder] = set
    end
    local t = set[id]
    if not t then
        t = holder:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints(holder)
        t:SetAlpha(0)
        set[id] = t
    end
    return t
end

local function draw(holder, on, opts)
    local id = opts.id or opts.color
    if id == nil then return end
    if opts.look == "desat" then return gray(holder, on, opts) end
    local t = on and textureFor(holder, id) or (washes[holder] and washes[holder][id])
    if not t then return end
    if on then
        local color = Overlay.COLORS[opts.color]
        local r, g, b
        if color then r, g, b = color() end
        if r then t:SetColorTexture(r, g, b, 1) end
    end
    API.Fade(t, on and (Bridge.WashAlpha() or 0) or 0, "FAST")
end

local function clear(holder)
    for _, t in pairs(washes[holder] or {}) do API.Fade(t, 0, "FAST") end
    for _, c in pairs(copies[holder] or {}) do
        if not c.plain then API.Fade(c.frame, 0, 0) end
    end
end

-- A copy of a piece's icon on target, in the icon's own color, laid on the icon as
-- it is now, at alpha 0 for the caller to show. Each mask remembers what it lies on
-- (over). file shows another icon in its place (nil: the icon's own). nil when the
-- piece has no icon.
function Overlay.IconCopy(target, id, key, file)
    local c = copyFor(target, id, key, true)
    c.file = file
    if not follow(c) then return nil end
    return c
end

-- The copy IconCopy made on target, or nil.
function Overlay.CopyOn(target, id) return copies[target] and copies[target][id] or nil end

-- For tests: a piece's wash textures by id, once drawn.
function Overlay.Washes(key)
    local frame = Conditions.FrameOf(key)
    local holder = frame and API.Attach(frame)
    return holder and washes[holder] or nil
end

-- For tests: a piece's gray copy on its holder ({ frame, tex, shade, masks }), once drawn.
function Overlay.Copy(key, id)
    local frame = Conditions.FrameOf(key)
    local holder = frame and API.Attach(frame)
    return holder and copies[holder] and copies[holder][id] or nil
end

-- What the gray shows on target, out of a fight (Conditions.Visible), or nil for a
-- tint:
--   copy  the copy is desaturated and on show
--   same  its texture and crop are the icon's
--   game  the piece's own icon is grayed by the game or Daylight UI
local function grayCheck(target, opts)
    if opts.look ~= "desat" then return nil end
    local c = copies[target] and copies[target][opts.id]
    local frame = Conditions.FrameOf(opts.key)
    local icon = frame and Bridge.PieceIcon(frame)
    local out = { copy = false, same = false }
    if icon then
        local d = icon:IsDesaturated()
        if not secret(d) then out.game = d == true end
    end
    if not c then return out end
    local a = c.frame:GetAlpha()
    out.copy = c.tex:IsDesaturated() == true and c.frame:IsVisible() == true and not secret(a) and a > 0
    if icon then
        local x, y = { c.tex:GetTexCoord() }, { icon:GetTexCoord() }
        local same = c.tex:GetTexture() == icon:GetTexture() and #x == #y
        for i = 1, #x do same = same and x[i] == y[i] end
        out.same = same
    end
    return out
end

if type(API) == "table" then
    Conditions.RegisterEffect({
        key = "wash",
        -- A wash covers an icon. It is alpha only, so a client part may drive it.
        fits = function(kind) return kind.shape == "icon" end,
        client = true,
        draw = draw,
        clear = clear,
        shown = function(target, opts)
            local id = opts.id or opts.color
            if opts.look == "desat" then
                local c = copies[target] and copies[target][id]
                return c and c.frame or nil
            end
            return washes[target] and washes[target][id] or nil
        end,
        check = grayCheck,
    })
    -- A glow round the icon in the line's color (the accent when none) and style (the
    -- piece's when none), as Daylight UI's Cooldown Manager glows a piece:
    --   ring    its ring (Ring, a style not loaded, or motion off: CdmEffects.GlowStyle),
    --           API.Glow on the piece's holder, CdmEffects.SetGlow on a line's layer
    --   lights  API.GlowAround sized by the Cooldown Manager's GLOW_SCALE (Circling's
    --           light at Bridge.CircleLight)
    --   paced   Breathing, on Bridge.PacedGlow at Daylight UI's breath (Bridge.Breath),
    --           with Daylight UI's aura halo behind the piece breathing with the strip
    -- A gradient (a pair) rings through Bridge.RingGlow on the holder, and its lights run
    -- on Bridge.PacedGlow at Daylight UI's own pace. Workaround: API.Glow and
    -- API.GlowAround take one color (docs/reference/dui-prs/glow-pair.md).
    -- It decorates the whole piece, so it shows on either face. Alpha only, so a client
    -- part may drive it. Another line's off leaves a lit glow alone. A light glow put
    -- out goes a frame later, so a line that lights the same target in the same pass
    -- keeps it lit: Daylight UI's GlowAround keeps fading out when asked on again at once.
    -- A line below full brightness draws on a dim frame over its target, whose alpha is
    -- the brightness: the target's own alpha is the line's on and off. Its ring goes
    -- through Bridge.RingGlow and its lights through Bridge.PacedGlow. Workaround:
    -- Daylight UI's glows take no brightness (docs/reference/dui-prs/glow-bright.md).
    local glowing = setmetatable({}, { __mode = "k" })
    -- Target -> { [how] = surface }: light glows going out next frame.
    local going = setmetatable({}, { __mode = "k" })
    local dims = setmetatable({}, { __mode = "k" })

    local function dimOf(target, bright)
        local d = dims[target]
        if not d then
            d = CreateFrame("Frame", nil, target)
            d:SetAllPoints(target)
            dims[target] = d
        end
        d:SetAlpha(bright)
        d:Show()
        return d
    end

    local LIGHTS = { lights = true, paced = true, pair = true, dimLights = true, shape = true }

    local function lightsOff(surface, how)
        if how == "lights" then API.GlowAround(surface, false) else Bridge.PacedGlow(surface, false) end
    end

    local function goneNow(target)
        local set = going[target]
        going[target] = nil
        for how, surface in pairs(set or {}) do lightsOff(surface, how) end
    end

    local function glowOff(target, now)
        local was = glowing[target]
        if not was then return end
        glowing[target] = nil
        local surface = was.surface or target
        if LIGHTS[was.how] then
            if now then return lightsOff(surface, was.how) end
            going[target] = going[target] or {}
            going[target][was.how] = surface
            C_Timer.After(0, function()
                local set = going[target]
                if not (set and set[was.how]) then return end
                set[was.how] = nil
                if next(set) == nil then going[target] = nil end
                lightsOff(surface, was.how)
            end)
        elseif was.how == "api" then
            API.Glow(was.frame, false)
        else
            Bridge.RingGlow(surface, false)
        end
    end

    local function glowClear(target)
        glowOff(target, true)
        goneNow(target)
    end

    Conditions.RegisterEffect({
        key = "glow",
        client = true,
        anyFace = true,
        draw = function(target, on, opts)
            if not on then
                local was = glowing[target]
                if was and was.line ~= nil and opts.line ~= nil and was.line ~= opts.line then return end
                return glowOff(target)
            end
            local pair = Bridge.IsPair(opts.value) and opts.value or nil
            local c = not pair and type(opts.value) == "table" and opts.value or nil
            local frame = Conditions.FrameOf(opts.key)
            local ring = Bridge.IsRing(opts.style)
            local how = ring and (frame and API.Attach(frame) == target and "api" or "layer")
                or (opts.style == "breathe" and not opts.ready and "paced" or "lights")
            -- A 2.5.3 shape goes where Daylight UI draws it; API.GlowAround takes lights only.
            if how == "lights" and Bridge.IsShape(opts.style) then how = "shape" end
            local bright = type(opts.bright) == "number" and opts.bright < 1 and opts.bright or nil
            if (pair or bright) and how == "api" then how = "apiPair"
            elseif bright and how ~= "layer" then how = "dimLights"
            elseif pair and how == "lights" then how = "pair" end
            local surface = target
            if how == "apiPair" then surface = API.Attach(frame) end
            if bright then surface = dimOf(surface, bright) end
            local was = glowing[target]
            if was and (was.how ~= how or (was.surface or target) ~= surface) then glowOff(target) end
            if going[target] then going[target][how] = nil end
            local paint = pair and Bridge.CopyPair(pair) or (c and { c[1], c[2], c[3] }) or nil
            if how == "api" then
                API.Glow(frame, true, c and c[1], c and c[2], c and c[3])
            elseif how == "apiPair" or how == "layer" then
                Bridge.RingGlow(surface, true, paint)
            else
                local w, h
                if frame then w, h = frame:GetWidth(), frame:GetHeight() end
                local size, thick = Bridge.GlowShape(surface, w, h, opts.style)
                local o = { style = opts.style, r = c and c[1], g = c and c[2], b = c and c[3], size = size, thick = thick,
                    pair = pair }
                if how == "paced" then
                    local hr, hg, hb
                    local mid = pair and Bridge.PairMid(pair)
                    if mid then hr, hg, hb = mid[1], mid[2], mid[3]
                    elseif c then hr, hg, hb = c[1], c[2], c[3] else hr, hg, hb = API.Accent() end
                    o.halo = { piece = frame, hr, hg, hb }
                    Bridge.PacedGlow(target, true, o, Bridge.Breath())
                elseif how == "dimLights" then
                    if opts.style == "breathe" and not opts.ready then
                        local mid = pair and Bridge.PairMid(pair) or c or { API.Accent() }
                        o.halo = { piece = frame, mid[1], mid[2], mid[3] }
                        Bridge.PacedGlow(surface, true, o, Bridge.Breath())
                    else
                        Bridge.PacedGlow(surface, true, o)
                    end
                elseif how == "pair" or how == "shape" then
                    Bridge.PacedGlow(target, true, o)
                else API.GlowAround(target, true, o) end
            end
            glowing[target] = { how = how, frame = frame, line = opts.line, surface = surface }
        end,
        clear = glowClear,
        shown = function(target) return glowing[target] and target or nil end,
    })
    -- A sound line: Daylight UI's alert (opts.value, a Sound.AlertChoices key),
    -- played once as the line turns on. An owned ready sound (opts.ready) keeps
    -- Daylight UI's gap between a piece's sounds, so two never play at once; the
    -- player's own Daylight UI line (opts.daylight) plays whatever EZ-CDM's setting.
    local heardAt = {}
    Conditions.RegisterEffect({
        key = "sound",
        edge = true,
        draw = function(_, on, opts)
            if not (on and type(opts.value) == "string") then return end
            if opts.ready then
                local now, gap = GetTime(), Bridge.SoundGap() or 0
                local k = tostring(opts.key)
                if heardAt[k] and now - heardAt[k] < gap then return end
                heardAt[k] = now
            end
            if opts.daylight then Bridge.DaylightAlert(opts.value) else Bridge.PlayAlert(opts.value) end
        end,
        clear = function() end,
    })
end
