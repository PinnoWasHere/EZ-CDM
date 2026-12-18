local addonName, ns = ...

-- The one file that touches Daylight UI's internals (anything not in API.md).
-- docs/reference/daylight-internals.md lists each one, row for row with NEEDS.
-- If an update drops one, EZ-CDM switches itself off with one chat line.

local Bridge = {}
ns.Bridge = Bridge

-- Debug handle for an in-game check (/run print(EZCDM_Bridge.Ready())).
EZCDM_Bridge = Bridge

-- Every internal EZ-CDM calls, as "<root>.<path>". The root "DaylightUI" is the
-- core table; any other root is that module's ns (DaylightUI:GetModule(root).ns).
Bridge.NEEDS = {
    "ActionBars.Cooldowns",
    -- Reads
    "ActionBars.CdmData.SETS",
    "ActionBars.CdmData.CurrentIndex",
    "ActionBars.CdmData.Get",
    "ActionBars.CdmData.Profiles",
    "ActionBars.CdmData.Profile",
    "ActionBars.CdmData.Use",
    "ActionBars.CdmData.MyClass",
    "ActionBars.CdmData.CHAIN",
    "ActionBars.CdmRows.Tracked",
    "ActionBars.CdmCustom.Is",
    "ActionBars.CdmOwn.Track",
    "ActionBars.CdmOwn.Entry",
    "ActionBars.CdmOwn.SpellOf",
    "ActionBars.CdmEffects.Get",
    "ActionBars.CdmEffects.FORMS",
    "DaylightUI.Sound.AlertChoices",
    "ActionBars.CdmData.Root",
    "ActionBars.CdmData.Subtree",
    "ActionBars.CdmEditor.SpellName",
    "ActionBars.CdmCustom.CanTrack",
    "ActionBars.CdmAuras.SpellIDs",
    "ActionBars.CdmCustom.Totem",
    "ActionBars.CdmData.PieceLook",
    "ActionBars.CdmCard.Fallback",
    "ActionBars.CdmCard.ROWS",
    "ActionBars.CdmEffects.GlowMode",
    "DaylightUI.Style.AccentPair",
    -- Writes
    "ActionBars.CdmData.Ensure",
    "ActionBars.CdmData.SetSpellValue",
    "ActionBars.CdmData.SetTrack",
    "ActionBars.CdmData.SetChainValue",
    "ActionBars.CdmData.SetLook",
    "ActionBars.CdmData.CopyProfile",
    "ActionBars.CdmData.NewProfile",
    "ActionBars.CdmData.Assign",
    -- Looks
    "DaylightUI.Style.Shell",
    "DaylightUI.Style.CropIcon",
    -- Window parts
    "DaylightUI.Win.EDGE",
    "DaylightUI.Win.Parts.Stack",
    "DaylightUI.Widgets.DeleteButton",
    "ActionBars.CdmEditor.SpellTexture",
    "DaylightUI.Widgets.OpenColorPicker",
    "DaylightUI.Win.Parts.Rule",
    "DaylightUI.Win.Parts.GAP",
    -- Start block
    "ActionBars.CdmEditor.Open",
    -- Drawer: the editor functions EZ-CDM hooks (me.Hook), then what it reads
    "ActionBars.CdmEditor.Close",
    "ActionBars.CdmEditor.Select",
    "ActionBars.CdmEditor.Draw",
    "ActionBars.CdmEditor.EndTrayMove",
    "ActionBars.CdmEditor.IsOpen",
    "ActionBars.CdmEditor.Selected",
    "ActionBars.CdmEditor.Attach",
    "ActionBars.CdmEditor.Tray",
    "ActionBars.CdmEditor.Overlay",
    "ActionBars.CdmCard.TOP",
    -- Drawer: sentences, chips and live writes
    "ActionBars.CdmEditor.Changed",
    "DaylightUI.Widgets.Link",
    "DaylightUI.Widgets.Chip",
    "DaylightUI.Style.SIZE",
    -- Drawer: the sentence's when and action words, the Daylight gradient's two ends
    "DaylightUI.Style.GRADIENT",
    -- Drawer: the fold tab and its slide
    "DaylightUI.Motion.Slider",
    "DaylightUI.Style.BorderPx",
    "DaylightUI.Pixel.Px",
    -- Effects: the up glow EZ-CDM builds inside a holder's client aura buttons
    "ActionBars.CdmEffects.MakeSlide",
    "ActionBars.CdmEffects.GLOW_PAD",
    "DaylightUI.Style.PaintAccent",
    "ActionBars.CdmAuras.Frame",
    "ActionBars.CdmRows.DrawnBy",
    "DaylightUI.Restricted",
    "DaylightUI.AfterRestrictions",
    "DaylightUI.SafeCall",
    -- Effects: the /reload question as the editor closes, Daylight UI's own question box
    "DaylightUI.Widgets.Ask",
    -- Effects: the fall-off lead and its sound on Daylight UI's recast clock (me.Wrap)
    "ActionBars.CdmAuras.ClipDue",
    "ActionBars.CdmAuras.Clip",
    "ActionBars.CdmEffects.ClipGlows",
    "DaylightUI.Sound.Alert",
    "DaylightUI.Sound.AlertSample",
    "ActionBars.CdmAuras.Told",
    -- Effects: a glow style per moment (me.Wrap)
    "ActionBars.CdmEffects.GlowStyle",
    "ActionBars.CdmEffects.SetDown",
    "ActionBars.CdmEffects.EndPass",
    -- Effects: an aura's length, for the fall-off clock on Daylight UI's buff moments
    "ActionBars.CdmCustom.Fact",
    -- Grammar: a buff another class puts on you is never your proc
    "ActionBars.CdmCustom.IsGroup",
    -- Grammar: a spell with no cooldown and no buff (a spell button)
    "ActionBars.CdmCustom.Family",
    "ActionBars.CdmCustom.Learned",
    "ActionBars.CdmOwn.HasCooldown",
    -- Effects: a pass once the fall-off clock stops on a buff's drop
    "ActionBars.CdmRows.Refresh",
    -- Overlay: the washes' blue and strength
    "DaylightUI.Style.PowerColor",
    "ActionBars.Skin.FLASH_ALPHA",
    -- Overlay: the gray, a desaturated copy of the piece's own icon and its shade
    "ActionBars.CdmRows.pieceInfo",
    "ActionBars.Cooldowns.IconOf",
    "ActionBars.Skin.SHADE_FILE",
    "ActionBars.Skin.SHADE",
    -- Conditions: my totem is up (which totem a slot holds, from your own casts)
    "ActionBars.CdmCustom.TotemUp",
    -- Looks: Daylight UI's motion, pulse, glow laps, halo, shell border, icon picker
    "DaylightUI.Motion.On",
    "DaylightUI.Motion.Flash",
    "ActionBars.CdmEffects.Flash",
    "DaylightUI.Widgets.GLOW_LAP",
    "DaylightUI.Style.AURA_HALO",
    "DaylightUI.Style.PlaceAuraHalo",
    "DaylightUI.Style.LightShell",
    "DaylightUI.Style.SetShellColors",
    "DaylightUI.Widgets.PickIcon",
    -- Looks and the glow at Daylight UI's own visible strength: the Cooldown Manager's
    -- ring and its glow size, the ready ping's flash, Daylight UI's text sizing
    "ActionBars.CdmEffects.SetGlow",
    "ActionBars.CdmEffects.GLOW_SCALE",
    "DaylightUI.Pixel.Px",
    "ActionBars.Ping.FLASH_ALPHA",
    "ActionBars.Skin.COOLDOWN_SIZE",
    "DaylightUI.Style.SetTextSize",
    -- Overlay: a Breathing glow on a host EZ-CDM keeps, so its breath can be its own
    "DaylightUI.Widgets.GlowAround",
    -- Ready: an owned ready glow gives way to Daylight UI's own glows, and an owned
    -- ready sound keeps Daylight UI's gap between a piece's sounds
    "ActionBars.CdmEffects.GlowShown",
    "ActionBars.CdmEffects.SOUND_GAP",
    -- Looks: the progress fill's thin bar, as Daylight UI fills its own bars
    "DaylightUI.Style.PaintAccentBar",
    "DaylightUI.Style.SetBarGradient",
    "DaylightUI.Style.SetBarColor",
    "DaylightUI.Widgets.BAR_H",
    "DaylightUI.SafeReturn",
    -- Looks: a fill whose color shifts with the amount, painted as Daylight UI's health
    -- bar paints its gradient
    "DaylightUI.Style.NoteFill",
    "DaylightUI.Style.Neutral",
    -- Panel: the choice panel under a word, built from Daylight UI's menu parts
    -- (buildMenu, W.OpenMenu): the rows' rounded band, the drop it slides in from,
    -- the heading's capitals, its slide-in, Escape and sounds
    "DaylightUI.Widgets.Round",
    "DaylightUI.Widgets.MENU_DROP",
    "DaylightUI.Style.Upper",
    "DaylightUI.Motion.EscapeFor",
    "DaylightUI.Motion.EscapeShown",
    "DaylightUI.Win.Keys",
    "DaylightUI.Win.KeysOn",
    "DaylightUI.Sound.Play",
    -- Panel: the "+ and" panel's two tabs, Daylight UI's standard text tab
    "DaylightUI.Widgets.Tab",
}

-- NEEDS entries that are tables kept by a lowercase name.
Bridge.TABLES = { ["ActionBars.CdmRows.pieceInfo"] = true }

-- Internals EZ-CDM uses when their module is loaded, as "<root>.<path>" like NEEDS.
-- One missing doesn't switch EZ-CDM off; the call behind it answers nil and the
-- drawer keeps its plain header. The info panel's fold tab (DaylightUI_InfoPanel,
-- an addon of its own a player can turn off) lends its look and slide. The copy
-- box (Profiles.ShowText) is in the core, but a Daylight UI without it hides the
-- drawer's Copy report link.
Bridge.OPTIONAL = {
    "InfoPanel.Panel.TAB",
    "InfoPanel.Panel.ARROW",
    "InfoPanel.Panel.ARROW_COLOR",
    "InfoPanel.Panel.SLIDE",
    "InfoPanel.Panel.XP_BORDER",
    "DaylightUI.Profiles.ShowText",
    -- The first-run tour on Daylight UI's own tour engine (Tour.lua). Without it,
    -- no tour.
    "DaylightUI.Tour.Run",
    "DaylightUI.Tour.Running",
    "DaylightUI.Tour.Stop",
    "DaylightUI.Tour.Pop",
    "ActionBars.CdmEditor.PreviewOf",
    -- Where the tour's demo spell goes: right of the drawer, with room for Daylight
    -- UI's settings card on its right, so the card never covers the drawer. Without
    -- them, the demo takes the editor's own free spot.
    "ActionBars.CdmData.Layout",
    "ActionBars.CdmData.LOOK",
    "ActionBars.CdmCard.W",
    "ActionBars.CdmCard.GAP",
    -- The start block buttons' tooltips, as Daylight UI's cards show theirs. Without
    -- them, no tooltip.
    "DaylightUI.Widgets.Tooltip",
    "DaylightUI.Widgets.HideTooltip",
    -- The tour's demo spell: picked from the tray, added as the tray adds one, and
    -- removed from its profile. Without them, the tour runs on the player's spells.
    "ActionBars.CdmEditor.Spells",
    "ActionBars.CdmEditor.Add",
    "ActionBars.CdmData.RemovePiece",
    -- The glow's Circling light and Breathing breath (Bridge.CircleLight, Bridge.Breath).
    -- Without them, Daylight UI's numbers as the Bridge keeps them.
    "Nameplates.Plate.CIRCLE_SCALE",
    "Chat.Feel.BREATH",
    -- Proc Alerts' animations (Bridge.FlareAnimFits), in DaylightUI_Procs, an addon of
    -- its own. Without it, the Daylight UI version says.
    "Procs.Data.ANIMS",
    -- The shifting fill color: Daylight UI's health gradient and its low-time beat.
    -- Without them, a curve of API.Colors' BAD, WARN and GOOD, and Bridge.LOW_TICK.
    "DaylightUI.Health.GradientCurve",
    "ActionBars.Cooldowns.LOW_TICK",
    -- A sound menu plays the row under the mouse (Bridge.HoverAlert), as Daylight UI's
    -- card does; the menu calls its opts.onHover (Options/Widgets.lua). Without it, a
    -- sound plays only once picked.
    "DaylightUI.Sound.AlertHover",
    -- Daylight UI 2.5.3's glow shapes (Brackets, Ticks, Ripple, Band, Chase, Dashes),
    -- drawn as its own Cooldown Manager draws them. Without it, no shapes.
    "DaylightUI.Widgets.SIGNALS",
    -- A holder that tells its buff by its own button: its buff asked live
    -- (Bridge.BuffState), and a wrap that hears it change (Bridge.WrapAuraChanged).
    -- Without them, what the pass last told the holder.
    "ActionBars.CdmAuras.IsUp",
    "ActionBars.CdmAuras.AuraChanged",
    -- A spell added by ID that puts up no aura shows its cooldown (Bridge.WrapTrack).
    -- Without it, Daylight UI shows it as a buff.
    "ActionBars.CdmCustom.Track",
}

-- The table a root name stands for, or nil.
local function rootOf(name)
    local DUI = _G.DaylightUI
    if type(DUI) ~= "table" then return nil end
    if name == "DaylightUI" then return DUI end
    if type(DUI.GetModule) ~= "function" then return nil end
    local mod = DUI:GetModule(name)
    return type(mod) == "table" and mod.ns or nil
end

local function isValueName(part) return part:match("^[%u_]+$") ~= nil end

-- The value at a dotted path, or nil when any part is missing.
function Bridge.Resolve(path)
    local cur
    for part in string.gmatch(path, "[^%.]+") do
        if cur == nil then
            cur = rootOf(part)
        elseif type(cur) == "table" then
            cur = cur[part]
        else
            return nil
        end
        if cur == nil then return nil end
    end
    return cur
end

-- Whether a path resolves to what its form promises: "<module>.<Part>" is a table,
-- a last part in capitals is a value, and anything else is a function.
local function present(path)
    local v = Bridge.Resolve(path)
    if Bridge.TABLES[path] then return type(v) == "table" end
    local _, dots = path:gsub("%.", "")
    if dots == 1 and path:match("^[^%.]+") ~= "DaylightUI" then return type(v) == "table" end
    if isValueName(path:match("([^%.]+)$")) then return v ~= nil end
    return type(v) == "function"
end

local function missingFrom(list)
    local out = {}
    for _, path in ipairs(list) do
        if not present(path) then out[#out + 1] = path end
    end
    return out
end

-- Every NEEDS entry this Daylight UI lacks, in NEEDS order.
function Bridge.Missing() return missingFrom(Bridge.NEEDS) end
-- Every OPTIONAL entry it lacks, in order.
function Bridge.MissingOptional() return missingFrom(Bridge.OPTIONAL) end

-- Whether Daylight UI's Cooldown Manager is running (set at its login).
function Bridge.CdmOn()
    local CD = Bridge.Resolve("ActionBars.Cooldowns")
    return type(CD) == "table" and CD.enabled == true
end

-- The public API version EZ-CDM is built on (EZ-CDM.lua's needs). 1.14 brings the
-- Cooldown Manager's buff moments and state.
Bridge.API_NEEDS = { 1, 14 }

-- The public API's version, major and minor, or nil without Daylight UI.
function Bridge.ApiVersion()
    local API = _G.DaylightUI and _G.DaylightUI.API
    if type(API) ~= "table" or type(API.major) ~= "number" or type(API.minor) ~= "number" then return nil end
    return API.major, API.minor
end

-- Whether the public API is the one EZ-CDM needs: same major, minor as new or newer.
function Bridge.ApiFits()
    local major, minor = Bridge.ApiVersion()
    return major == Bridge.API_NEEDS[1] and minor >= Bridge.API_NEEDS[2]
end

-- Whether Daylight UI's setter takes nil for a glow color, which sets it back to the
-- accent. API 1.15 (Daylight UI 2.2.6) brings it.
function Bridge.GlowResets()
    local major, minor = Bridge.ApiVersion()
    return major == 1 and minor >= 15
end

-- Whether Daylight UI has Proc Alerts' calls: API 1.16 (Daylight UI 2.3.0) brings
-- them. The flare look is offered only then.
function Bridge.ProcAlertsFit()
    local major, minor = Bridge.ApiVersion()
    local API = _G.DaylightUI and _G.DaylightUI.API
    return major == 1 and minor >= 16 and type(API.ProcAlerts) == "function" and type(API.For) == "function"
end

-- The Daylight UI release each newer flare animation came in.
Bridge.FLARE_ANIM_FROM = { strike = "2.4.1" }

local function versionParts(v)
    local a, b, c = tostring(v or ""):match("^v?(%d+)%.(%d+)%.(%d+)")
    if not a then return nil end
    return { tonumber(a), tonumber(b), tonumber(c) }
end

-- Whether the loaded Daylight UI is release v or newer, by its toc's Version.
function Bridge.DaylightAtLeast(v)
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    local have, want = versionParts(get and get("DaylightUI", "Version")), versionParts(v)
    if not (have and want) then return false end
    for i = 1, 3 do
        if have[i] ~= want[i] then return have[i] > want[i] end
    end
    return true
end

-- Whether Proc Alerts takes animation anim: its own list (Procs.Data.ANIMS), or with
-- that unread, the release the animation came in.
function Bridge.FlareAnimFits(anim)
    local anims = Bridge.Resolve("Procs.Data.ANIMS")
    if type(anims) == "table" then return anims[anim] ~= nil end
    local from = Bridge.FLARE_ANIM_FROM[anim]
    return from == nil or Bridge.DaylightAtLeast(from)
end

-- Whether the player has Proc Alerts on: its list answers nil while the module or
-- its "Show proc alerts" is off (API.md, Proc Alerts).
function Bridge.ProcAlertsOn()
    return Bridge.ProcAlertsFit() and _G.DaylightUI.API.ProcAlerts() ~= nil
end

-- Whether Daylight UI's Proc Alerts lists a piece: its spell, or any id the piece holds,
-- is one of the list's spellIDs (API.ProcAlerts, API 1.16). A proc the player switched
-- off one by one doesn't count. False while Proc Alerts is off or too old to say.
function Bridge.ProcAlertListed(key)
    if not Bridge.ProcAlertsFit() then return false end
    local list = _G.DaylightUI.API.ProcAlerts()
    if type(list) ~= "table" then return false end
    local ids = Bridge.SpellIDs(key)
    local spell = Bridge.SpellOf(key)
    for _, e in ipairs(list) do
        local id = e.spellID
        if type(id) == "number" and e.enabled ~= false and (id == spell or (type(ids) == "table" and ids[id])) then
            return true
        end
    end
    return false
end

-- True when the API fits, every internal is there and the Cooldown Manager is on.
function Bridge.Ready()
    return Bridge.ApiFits() and #Bridge.Missing() == 0 and Bridge.CdmOn()
end

-- The one chat line, or nil when ready.
function Bridge.OffLine()
    if not Bridge.ApiFits() then
        local major, minor = Bridge.ApiVersion()
        return string.format("EZ-CDM is off: it needs Daylight UI's API %d.%d (this one is %s).",
            Bridge.API_NEEDS[1], Bridge.API_NEEDS[2], major and (major .. "." .. minor) or "unknown")
    end
    local missing = Bridge.Missing()
    if #missing > 0 then
        local more = #missing > 1 and string.format(" (and %d more)", #missing - 1) or ""
        return string.format("EZ-CDM is off: this Daylight UI has no %s%s.", missing[1], more)
    end
    if not Bridge.CdmOn() then
        return "EZ-CDM is off: Daylight UI's Cooldown Manager is off."
    end
end

-- Checked once Daylight UI has finished loading, so its Cooldown Manager has started.
-- An API too old gets no line of EZ-CDM's. Daylight UI printed its own "needs a
-- newer DaylightUI" as EZ-CDM registered (Plugins.Fits).
function Bridge.Check()
    local line = Bridge.OffLine()
    Bridge.off = line ~= nil
    if line and Bridge.ApiFits() and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(line) end
    return not Bridge.off
end

-- ---------------------------------------------------------------------
-- Reads. Each returns Daylight UI's own answer, or nil when that internal is gone.
-- ---------------------------------------------------------------------

local function call(path, ...)
    local fn = Bridge.Resolve(path)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end

-- The talent set shown now (1 or 2), and how many there are.
function Bridge.CurrentIndex() return call("ActionBars.CdmData.CurrentIndex") end
function Bridge.SetCount() return Bridge.Resolve("ActionBars.CdmData.SETS") end

-- Talent set g's layout (current when nil). Read only: with no profile picked it is
-- an unsaved scratch set, so writes go through the calls below.
function Bridge.Layout(g) return call("ActionBars.CdmData.Get", g or Bridge.CurrentIndex()) end

-- The class's profiles by name, { { id, name } } (the player's class when nil).
function Bridge.Profiles(class) return call("ActionBars.CdmData.Profiles", class) end
-- A profile { name, class, set }, or nil.
function Bridge.Profile(id) return call("ActionBars.CdmData.Profile", id) end
-- The profile id talent set g uses (current when nil), or nil.
function Bridge.ProfileOf(g) return call("ActionBars.CdmData.Use", g or Bridge.CurrentIndex()) end
-- The player's class token, or nil before it is known.
function Bridge.MyClass() return call("ActionBars.CdmData.MyClass") end

-- Whether a placed piece's buff can be told up or down: true, false, or nil when
-- the last pass didn't draw it.
function Bridge.Tracked(id) return call("ActionBars.CdmRows.Tracked", id) end
-- Whether a key is Daylight UI's own piece ("s<id>", "i<id>", named families). Its
-- track values differ from a game piece's (Bridge.SetTrack against Bridge.SetSpellValue).
function Bridge.IsCustom(key) return call("ActionBars.CdmCustom.Is", key) and true or false end
-- What a piece shows ("both", "cooldown", "buff", "totem"), or nil for a plain
-- cooldown. piece is its saved table (or a draft one), nil when not placed.
function Bridge.Shows(key, piece) return call("ActionBars.CdmOwn.Track", key, piece) end
-- The game's or Daylight UI's entry for a key ({ kind, aura, ... }), or nil when the
-- spell isn't known.
function Bridge.Entry(key) return call("ActionBars.CdmOwn.Entry", key) end
-- The spell a key casts, or nil (a weapon enchant has none).
function Bridge.SpellOf(key) return call("ActionBars.CdmOwn.SpellOf", key) end
-- A piece's option, or its default.
function Bridge.Option(piece, field) return call("ActionBars.CdmEffects.Get", piece, field) end

-- A glow's color pick ("readyGlow"...): "accent", "solid" or "gradient". Daylight UI
-- paints a saved color only under "solid". Nil before Daylight UI 2.5.2, which
-- painted any saved color.
function Bridge.GlowMode(piece, glow) return call("ActionBars.CdmEffects.GlowMode", piece, glow) end

local function isRGB(c)
    return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

-- A glow's two colors, { lo = {r,g,b}, hi = {r,g,b} }.
function Bridge.IsPair(v) return type(v) == "table" and isRGB(v.lo) and isRGB(v.hi) end
function Bridge.CopyPair(v)
    return { lo = { v.lo[1], v.lo[2], v.lo[3] }, hi = { v.hi[1], v.hi[2], v.hi[3] } }
end
function Bridge.SamePair(a, b)
    local function same(x, y) return x[1] == y[1] and x[2] == y[2] and x[3] == y[3] end
    return Bridge.IsPair(a) and Bridge.IsPair(b) and same(a.lo, b.lo) and same(a.hi, b.hi)
end

-- Whether Daylight UI glows take two colors (2.5.2's color pick).
function Bridge.GlowPairs() return type(Bridge.Resolve("ActionBars.CdmEffects.GlowMode")) == "function" end

-- What a glow paints: {r,g,b}, a pair, or nil for the accent.
function Bridge.GlowColor(piece, glow)
    local mode = Bridge.GlowMode(piece, glow)
    if mode == "gradient" then
        local pair = Bridge.Option(piece, glow .. "Gradient")
        return Bridge.IsPair(pair) and Bridge.CopyPair(pair) or nil
    end
    local c = Bridge.Option(piece, glow .. "Color")
    if type(c) ~= "table" then return nil end
    if mode ~= nil and mode ~= "solid" then return nil end
    return c
end

-- A pair's middle, {r,g,b}: a halo's one color.
function Bridge.PairMid(v)
    local a, b = v.lo, v.hi
    return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, (a[3] + b[3]) / 2 }
end

-- The accent's two ends as a pair, else its one color twice: where a new
-- gradient starts (CdmCard.Fallback starts a card's the same way).
function Bridge.StartPair()
    local accentPair = Bridge.Resolve("DaylightUI.Style.AccentPair")
    local lo, hi
    if type(accentPair) == "function" then lo, hi = accentPair() end
    if isRGB(lo) and isRGB(hi) then return Bridge.CopyPair({ lo = lo, hi = hi }) end
    local r, g, b = DaylightUI.API.Accent()
    return { lo = { r, g, b }, hi = { r, g, b } }
end

-- Text lettered from lo to hi, by Daylight UI's Gradients.Text method (Gradients.lua:319),
-- on a picked pair. Draw it with a white font color.
function Bridge.PairText(v, text)
    if not Bridge.IsPair(v) or type(text) ~= "string" or text == "" then return text end
    local lo, hi, chars, out = v.lo, v.hi, {}, {}
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do chars[#chars + 1] = ch end
    local n = #chars
    local function byte(x) return math.floor(math.max(0, math.min(1, x)) * 255 + 0.5) end
    for i, ch in ipairs(chars) do
        local t = n > 1 and (i - 1) / (n - 1) or 0.5
        out[i] = string.format("|cff%02x%02x%02x%s|r", byte(lo[1] + (hi[1] - lo[1]) * t),
            byte(lo[2] + (hi[2] - lo[2]) * t), byte(lo[3] + (hi[3] - lo[3]) * t), ch)
    end
    return table.concat(out)
end

-- The pick a glow needs so Daylight UI paints it as EZ-CDM asks, or nil when it
-- already does. A pair needs "gradient", a color "solid", none "accent". An unset
-- pick follows a saved color already, so a color or none leaves it unset.
function Bridge.GlowModeFor(piece, glow, color)
    if type(piece) ~= "table" then return nil end
    local cur = Bridge.GlowMode(piece, glow)
    if cur == nil then return nil end
    if Bridge.IsPair(color) then return cur ~= "gradient" and "gradient" or nil end
    if piece[glow .. "Mode"] == nil then return nil end
    local want = color ~= nil and "solid" or "accent"
    if cur == want then return nil end
    return want
end

-- A group option's default, or nil.
function Bridge.ChainDefault(field)
    local t = Bridge.Resolve("ActionBars.CdmData.CHAIN")
    if type(t) == "table" then return t[field] end
end
-- Forms, stances and stealth by class token ({ key, name, ... }, saved as hideIn<key>).
function Bridge.Forms() return Bridge.Resolve("ActionBars.CdmEffects.FORMS") end
-- The sound list: values, order, titles (headings in order are "head:" keys).
function Bridge.SoundChoices() return call("DaylightUI.Sound.AlertChoices") end

-- The first piece of key's group on talent set g's layout (key itself when free).
function Bridge.Root(key, g)
    local set = Bridge.Layout(g)
    if type(set) == "table" then return call("ActionBars.CdmData.Root", set, key) end
end
-- key and every piece hanging off it, key first.
function Bridge.Subtree(key, g)
    local set = Bridge.Layout(g)
    if type(set) == "table" then return call("ActionBars.CdmData.Subtree", set, key) end
end
-- A piece's name as Daylight UI's editor shows it, or nil.
function Bridge.SpellName(key) return call("ActionBars.CdmEditor.SpellName", key) end
-- Whether Daylight UI's own piece picks what it shows (Bridge.SetTrack takes it).
function Bridge.CanTrack(key) return call("ActionBars.CdmCustom.CanTrack", key) == true end
-- Every spell id a piece answers to, { [id] = true }: its spell, ranks and linked
-- ids. A cast of one of them starts its recast clock (CdmAuras.lua:1278-1295).
function Bridge.SpellIDs(key) return call("ActionBars.CdmAuras.SpellIDs", key) end
-- Whether a piece is another class's buff on you: the tray's Group buffs
-- (CdmCustom.IsGroup). The player never casts it, so it is no proc of theirs.
function Bridge.IsGroup(key) return call("ActionBars.CdmCustom.IsGroup", key) == true end

-- The family of Daylight UI's own piece (CdmCustom.Family): its spell ids (ids), and
-- user for one added by ID. nil for a game piece.
function Bridge.Family(key)
    local f = call("ActionBars.CdmCustom.Family", key)
    return type(f) == "table" and f or nil
end

-- Whether a placed spell has neither a cooldown nor a buff, as a heal: a spell of
-- Daylight UI's own (CdmCustom) that you know, with no real cooldown
-- (CdmOwn.HasCooldown), and either on none of its class lists, which hold every
-- class spell with a cooldown or a duration (an added spell's family says onYou),
-- or one its spell data says only hits. Never an item, weapon, totem, pet or group.
-- known(), when given, answers first for a spell it knows (the client's own tables,
-- Grammar.Kind): true or false, nil to leave it to Daylight UI's facts.
function Bridge.SpellButton(key, known)
    if not Bridge.IsCustom(key) or Bridge.IsTotem(key) then return false end
    local f = call("ActionBars.CdmCustom.Family", key)
    if type(f) ~= "table" or f.item or f.weapon or f.group or f.pet or f.element or f.merged then return false end
    local sid = call("ActionBars.CdmCustom.Learned", key)
    if type(sid) ~= "number" then return false end
    local said = type(known) == "function" and known() or nil
    if said ~= nil then return said end
    if call("ActionBars.CdmOwn.HasCooldown", sid) then return false end
    local fact = call("ActionBars.CdmCustom.Fact", sid)
    if type(fact) == "table" then return fact.noaura == true and fact.on == nil end
    return f.onYou == true
end
-- Whether a piece's spell is a totem. A totem picks what it shows from its own rows,
-- not the card's What it shows (CdmCard.lua:251-265).
function Bridge.IsTotem(key)
    local sid = Bridge.SpellOf(key)
    return sid ~= nil and call("ActionBars.CdmCustom.Totem", sid) ~= nil
end

-- Whether this totem spell's totem stands now: true or false, nil for a spell that
-- is no timed totem. Daylight UI tells the slot's totem from your own casts, since
-- the slot's spell is secret in a fight; whether a slot holds one never is.
function Bridge.TotemUp(sid)
    if sid == nil or call("ActionBars.CdmCustom.Totem", sid) == nil then return nil end
    return call("ActionBars.CdmCustom.TotemUp", sid) ~= nil
end

-- The standing totem's seconds left and whole length (its GetTotemDuration object),
-- or nil. In a fight the object's answers are secret, and they come back as they are.
function Bridge.TotemTime(sid)
    if sid == nil or call("ActionBars.CdmCustom.Totem", sid) == nil then return nil end
    local d = call("ActionBars.CdmCustom.TotemUp", sid)
    if d == nil or issecretvalue(d) or type(d.GetRemainingDuration) ~= "function"
        or type(d.GetTotalDuration) ~= "function" then return nil end
    return d:GetRemainingDuration(), d:GetTotalDuration()
end

-- A look key's value for a placed piece as the card reads it (CdmCard.lua:228-234):
-- its own, its group's, else Daylight UI's fallback.
function Bridge.PieceLook(key, field)
    local set = Bridge.Layout()
    local v
    if type(set) == "table" and type(set.pieces) == "table" and set.pieces[key] then
        v = call("ActionBars.CdmData.PieceLook", set, key, field)
    end
    if v == nil then v = Bridge.LookDefault(field) end
    return v
end
-- What a look key shows before it's set (Card.Fallback): low false, lowAt 3 s,
-- lowColor Daylight UI's BAD ink...
function Bridge.LookDefault(field) return call("ActionBars.CdmCard.Fallback", field) end

-- The glow styles the card's Style row offers, { { key, label } }, in its order:
-- Ring, Daylight UI's default, then API.GlowStyles()'s (CdmCard.lua:499-504).
function Bridge.GlowStyles()
    local rows = Bridge.Resolve("ActionBars.CdmCard.ROWS")
    for _, row in ipairs(type(rows) == "table" and type(rows.look) == "table" and rows.look or {}) do
        local item = row.item
        if type(item) == "table" and item.key == "cdm.card.glowStyle" and type(item.choices) == "function" then
            local values, order = item.choices()
            local out = {}
            for _, k in ipairs(type(order) == "table" and order or {}) do
                out[#out + 1] = { key = k, label = values[k] or k }
            end
            return out
        end
    end
end

-- Styles EZ-CDM no longer offers, and the style a saved one moves to (owner,
-- 2026-11-25). Comet looks like Circling, and Shine is too faint on an icon.
Bridge.GLOW_MOVED = { comet = "circle", shine = "ring" }

-- The glow styles EZ-CDM's strips offer: GlowStyles less GLOW_MOVED.
function Bridge.OfferedStyles()
    local out = {}
    for _, st in ipairs(Bridge.GlowStyles() or {}) do
        if not Bridge.GLOW_MOVED[st.key] then out[#out + 1] = st end
    end
    return out
end

-- ---------------------------------------------------------------------
-- Writes. Each refuses in combat and while switched off, and returns true (or
-- the new thing) on success, else false and a reason:
--   "combat"    in combat
--   "off"       an internal is missing or the Cooldown Manager is off
--   "set"       not a talent set number
--   "unsaved"   no profile could be saved (the class isn't known yet)
--   "rejected"  Daylight UI refused it (no such piece, a bad value, or an option
--               the piece's shape doesn't take)
-- g is the talent set (current when nil). Nothing shows until the editor redraws
-- (Bridge.EditorChanged).
-- ---------------------------------------------------------------------

local function canWrite()
    if InCombatLockdown() then return false, "combat" end
    if not Bridge.Ready() then return false, "off" end
    return true
end

-- Whether g is a talent set number.
local function isSet(g)
    return type(g) == "number" and g >= 1 and g <= (Bridge.SetCount() or 0) and g % 1 == 0
end

-- Talent set g's saved layout, made a profile first if it has none (Daylight UI's
-- editor does this before any change).
local function savedSet(g)
    local ok, why = canWrite()
    if not ok then return nil, why end
    g = g or Bridge.CurrentIndex()
    if not isSet(g) then return nil, "set" end
    local set = call("ActionBars.CdmData.Ensure", g)
    if not Bridge.ProfileOf(g) then return nil, "unsaved" end
    return set
end

-- Talent set g's saved profile id, made first if it has none, as savedSet does
-- before a write. Returns nil and a reason when it can't be.
function Bridge.SavedProfile(g)
    local set, why = savedSet(g)
    if not set then return nil, why end
    return Bridge.ProfileOf(g)
end

local function answer(done)
    if done then return true end
    return false, "rejected"
end

-- One spell option (CdmData.SPELL_FIELDS). A value equal to the default is removed.
-- For a game piece "track" is both / cooldown / buff / totem.
function Bridge.SetSpellValue(g, key, field, value)
    local set, why = savedSet(g)
    if not set then return false, why end
    return answer(call("ActionBars.CdmData.SetSpellValue", set, key, field, value))
end

-- One look key of a piece, its own (CdmData.LOOK_FIELDS), as the card's Look tab
-- writes it (CdmCard.lua:166-169). Daylight UI keeps even a value equal to its
-- fallback, so a key goes back by writing Bridge.LookDefault.
function Bridge.SetLook(g, key, field, value)
    local set, why = savedSet(g)
    if not set then return false, why end
    return answer(call("ActionBars.CdmData.SetLook", set, key, field, value, false))
end

-- What Daylight UI's own piece (Bridge.IsCustom) shows: cooldown, aura or both.
function Bridge.SetTrack(g, key, track)
    local set, why = savedSet(g)
    if not set then return false, why end
    return answer(call("ActionBars.CdmData.SetTrack", set, key, track))
end

-- One group option (CdmData.CHAIN_FIELDS), set from any piece in the group onto the
-- group, as Daylight UI's Group tab does (CdmCard.lua:174-184).
function Bridge.SetChainValue(g, key, field, value)
    local set, why = savedSet(g)
    if not set then return false, why end
    return answer(call("ActionBars.CdmData.SetChainValue", set, key, field, value))
end

-- fn() runs before EZ-CDM points a talent set at another profile (the start
-- block's Blank and Load). The tour takes its demo spell out of the old layout then.
local switchHooks = {}
function Bridge.BeforeSwitch(fn) switchHooks[#switchHooks + 1] = fn end
local function switching()
    for _, fn in ipairs(switchHooks) do fn() end
end

-- fn(from, id) runs once profile from has been copied into the new profile id.
local copyHooks = {}
function Bridge.AfterCopy(fn) copyHooks[#copyHooks + 1] = fn end

-- Copies profile from into a new one (named name, or its name made unique) and
-- picks the copy for talent set g. g's own layout isn't saved first, so a set with
-- none gets no extra profile. Every other profile is left as it was. Returns the
-- new profile's id.
function Bridge.CopyAndAssign(g, from, name)
    local ok, why = canWrite()
    if not ok then return false, why end
    g = g or Bridge.CurrentIndex()
    if not isSet(g) then return false, "set" end
    if not Bridge.Profile(from) then return false, "rejected" end
    switching()
    local id = call("ActionBars.CdmData.CopyProfile", from, name)
    if not id then return false, "rejected" end
    if not call("ActionBars.CdmData.Assign", g, id) then return false, "rejected" end
    for _, fn in ipairs(copyHooks) do fn(from, id) end
    return id
end

-- Talent set g uses profile id from now on. Every profile is left as it was.
function Bridge.Assign(g, id)
    local ok, why = canWrite()
    if not ok then return false, why end
    g = g or Bridge.CurrentIndex()
    if not isSet(g) then return false, "set" end
    if not Bridge.Profile(id) then return false, "rejected" end
    switching()
    return answer(call("ActionBars.CdmData.Assign", g, id))
end

-- Makes a new empty profile for the player's class (named name, made unique; Daylight
-- UI's own name when empty) and picks it for talent set g. Every other profile is
-- left as it was. Returns the new profile's id.
function Bridge.NewAndAssign(g, name)
    local ok, why = canWrite()
    if not ok then return false, why end
    g = g or Bridge.CurrentIndex()
    if not isSet(g) then return false, "set" end
    local class = Bridge.MyClass()
    if not class then return false, "unsaved" end
    switching()
    local id = call("ActionBars.CdmData.NewProfile", name, class)
    if not id then return false, "rejected" end
    if not call("ActionBars.CdmData.Assign", g, id) then return false, "rejected" end
    return id
end

-- ---------------------------------------------------------------------
-- Looks, passed straight through.
-- ---------------------------------------------------------------------

-- Daylight UI's frame shell on frame (the editor's tray wears it).
function Bridge.Shell(frame, opts) return call("DaylightUI.Style.Shell", frame, opts) end
-- Daylight UI's crop for a square spell icon texture.
function Bridge.CropIcon(tex) return call("DaylightUI.Style.CropIcon", tex) end

-- ---------------------------------------------------------------------
-- Window parts (Windows/Frame.lua, Windows/Parts.lua), passed straight through.
-- ---------------------------------------------------------------------

-- The window kit's side margin in px.
function Bridge.Edge() return Bridge.Resolve("DaylightUI.Win.EDGE") end

-- Daylight UI's window content (Windows/Parts.lua): a scrolling column of blocks
-- wearing W.Scroll (s:Begin, s:Section, s:Line, s:Piece, s:End). inset: top,
-- bottom, side.
function Bridge.Stack(page, inset) return call("DaylightUI.Win.Parts.Stack", page, inset) end
-- The list's remove button: a small rounded box with an X that turns red on hover.
-- The caller places it and sets OnClick.
function Bridge.RemoveButton(parent) return call("DaylightUI.Widgets.DeleteButton", parent) end
-- A piece key's icon as Daylight UI's editor shows it (a question mark when unknown).
function Bridge.SpellTexture(key) return call("ActionBars.CdmEditor.SpellTexture", key) end
-- The game's color picker as Daylight UI opens it, starting at { r, g, b }.
-- onChange({ r, g, b }) runs on each pick (once on release for a drag), and with
-- the start color on Cancel. alpha adds the opacity bar, and colors come as
-- { r, g, b, a }, as the card's colors with alpha (CdmCard.lua:703).
-- The picker opens above EZ-CDM's frames, which a click lifts to FULLSCREEN (Drawer.LIFT),
-- and takes its own strata back as it closes.
Bridge.PICKER_STRATA = "FULLSCREEN_DIALOG"
local pickerStrata  -- the picker's own strata, kept from its first EZ-CDM open
function Bridge.PickColor(start, onChange, alpha)
    local result = call("DaylightUI.Widgets.OpenColorPicker", start, onChange, alpha == true)
    local cp = rawget(_G, "ColorPickerFrame")
    if type(cp) == "table" and cp.SetFrameStrata then
        if not pickerStrata then
            pickerStrata = cp:GetFrameStrata()
            cp:HookScript("OnHide", function(self) self:SetFrameStrata(pickerStrata) end)
        end
        cp:SetFrameStrata(Bridge.PICKER_STRATA)
        cp:Raise()
    end
    return result
end
-- The faint 1 px divider Daylight UI's windows draw between areas. The caller
-- anchors it.
function Bridge.Rule(parent, vertical) return call("DaylightUI.Win.Parts.Rule", parent, vertical) end
-- The window parts' gap between blocks in px.
function Bridge.Gap() return Bridge.Resolve("DaylightUI.Win.Parts.GAP") end


-- ---------------------------------------------------------------------
-- Daylight UI's CDM editor
-- ---------------------------------------------------------------------

-- Opens the editor on talent set g (current when nil). An open editor shows g's
-- layout again, as Daylight UI does after an import. Daylight UI refuses in combat
-- and while its Cooldown Manager is off, with its own chat line. Returns true when open.
function Bridge.OpenEditor(g)
    return call("ActionBars.CdmEditor.Open", g or Bridge.CurrentIndex()) == true
end

-- The editor functions EZ-CDM follows. after(...) runs after Daylight UI's own,
-- through Daylight UI's public hook (API.For(...).Hook); an error in it names
-- EZ-CDM. Returns the hook's handle, or false.
Bridge.EDITOR_HOOKS = { Open = true, Close = true, Select = true, Draw = true, EndTrayMove = true }
local me
function Bridge.HookEditor(name, after)
    local Ed = Bridge.Resolve("ActionBars.CdmEditor")
    if not (Bridge.EDITOR_HOOKS[name] and type(Ed) == "table") then return false end
    me = me or _G.DaylightUI.API.For(addonName)
    return me.Hook(Ed, name, after)
end

-- Whether the editor is open.
function Bridge.EditorOpen() return call("ActionBars.CdmEditor.IsOpen") == true end
-- The piece picked in the editor, or nil.
function Bridge.Selected() return call("ActionBars.CdmEditor.Selected") end
-- Whether a + on the picked piece waits for a spell (the card steps aside then).
function Bridge.EditorAttach() return call("ActionBars.CdmEditor.Attach") ~= nil end
-- The editor's spell tray and the full-screen frame it sits on, once built.
function Bridge.EditorTray() return call("ActionBars.CdmEditor.Tray") end
function Bridge.EditorOverlay() return call("ActionBars.CdmEditor.Overlay") end
-- The edited layout's pieces as boxes { x, y (top), w, h } from the screen's center,
-- or nil.
function Bridge.LayoutBoxes()
    local set = Bridge.Layout()
    if type(set) ~= "table" then return nil end
    return call("ActionBars.CdmData.Layout", set)
end

-- A new icon's size, and Daylight UI's settings card's width and its gap from a spell.
function Bridge.IconSize()
    local look = Bridge.Resolve("ActionBars.CdmData.LOOK")
    return type(look) == "table" and look.size or nil
end
function Bridge.CardWidth() return Bridge.Resolve("ActionBars.CdmCard.W") end
function Bridge.CardGap() return Bridge.Resolve("ActionBars.CdmCard.GAP") end

-- Daylight UI's tooltip on owner (a title and a line under it), and its hide.
function Bridge.Tooltip(owner, title, desc) return call("DaylightUI.Widgets.Tooltip", owner, title, desc) end
function Bridge.HideTooltip() return call("DaylightUI.Widgets.HideTooltip") end
-- The room the editor keeps clear at the screen's top for its title and banner.
function Bridge.EditorTop() return Bridge.Resolve("ActionBars.CdmCard.TOP") end
-- After a write: the live layout follows, then the editor and its card redraw, as
-- after a change on Daylight UI's own card.
function Bridge.EditorChanged() return call("ActionBars.CdmEditor.Changed") end

-- Daylight UI's text link at size ("small", "body"...): quiet text whose underline
-- grows from the left on hover. own keeps the caller's text color, a little dim at
-- rest. b.SetLabel(text) sizes it; the caller sets OnClick.
function Bridge.Link(parent, size, own)
    local sizes = Bridge.Resolve("DaylightUI.Style.SIZE")
    return call("DaylightUI.Widgets.Link", parent, type(sizes) == "table" and sizes[size] or nil,
        own and { own = true } or nil)
end
-- Daylight UI's chip: a small rounded pill that lights on hover and fills with
-- the accent while on (b.SetOn). b.FitWidth() sizes it; the caller sets OnClick.
function Bridge.Chip(parent, text) return call("DaylightUI.Widgets.Chip", parent, text) end
-- One end of the Daylight gradient as r, g, b, read at paint time: 1 its blue, 2 its
-- orange. nil when this Daylight UI has no such end.
function Bridge.GradientEnd(i)
    local g = Bridge.Resolve("DaylightUI.Style.GRADIENT")
    local c = type(g) == "table" and g[i]
    if type(c) == "table" then return c[1], c[2], c[3] end
end

-- ---------------------------------------------------------------------
-- The choice panel (Panel.lua): Daylight UI's menu parts, passed straight through
-- ---------------------------------------------------------------------

-- Daylight UI's rounded rectangle texture on parent, the menu rows' hover band.
function Bridge.Round(parent, layer) return call("DaylightUI.Widgets.Round", parent, layer) end
-- The px a menu drops out of its owner as it opens.
function Bridge.MenuDrop() return Bridge.Resolve("DaylightUI.Widgets.MENU_DROP") end
-- A heading's text in capitals, as the menu's heading rows show it.
function Bridge.Upper(text) return call("DaylightUI.Style.Upper", text) end
-- Fades frame in while it glides from dx, dy back to rest (visual only): API.SlideIn (1.32).
function Bridge.SlideIn(frame, dx, dy, dur)
    local API = _G.DaylightUI and _G.DaylightUI.API
    if not (API and API.SlideIn) then return false end
    return API.SlideIn(frame, dx, dy, dur)
end
-- A hidden stand-in in the game's Escape list; close() runs when Escape hides it.
-- Bridge.EscapeShown(esc, on) shows it while the panel is open.
function Bridge.EscapeFor(close) return call("DaylightUI.Motion.EscapeFor", close) end
function Bridge.EscapeShown(esc, on)
    if esc then return call("DaylightUI.Motion.EscapeShown", esc, on) end
end
-- Daylight UI's window keys on frame: handler(key) answers true for a key it takes.
-- Out of a fight Escape stops there, so the editor under the panel stays.
-- Bridge.KeysOn(frame, on) turns them on while the panel is open.
function Bridge.Keys(frame, handler) return call("DaylightUI.Win.Keys", frame, handler) end
function Bridge.KeysOn(frame, on) return call("DaylightUI.Win.KeysOn", frame, on) end
-- One of Daylight UI's interface sounds by name ("click", "dismiss").
function Bridge.PlaySound(name) return call("DaylightUI.Sound.Play", name) end
-- Daylight UI's standard text tab: LABEL at rest, VALUE on hover, the accent with
-- its underline when picked (b.Pick), dimmed by b.SetOff. b.FitWidth(pad) sizes it;
-- the caller places it and sets OnClick.
function Bridge.Tab(parent, text, opts) return call("DaylightUI.Widgets.Tab", parent, text, opts) end

-- Whether Daylight UI has its copy box.
function Bridge.CanShowText() return type(Bridge.Resolve("DaylightUI.Profiles.ShowText")) == "function" end
-- Daylight UI's copy box (Profiles.ShowText): title, a hint line, and text shown
-- selected and read-only. Answers nil when this Daylight UI has no box.
function Bridge.ShowText(title, hint, text) return call("DaylightUI.Profiles.ShowText", title, hint, text) end

-- ---------------------------------------------------------------------
-- The info panel's fold tab and slide (DaylightUI_InfoPanel/Panel.lua)
-- ---------------------------------------------------------------------

-- The fold tab's measures, or nil while the info panel isn't loaded:
-- { tab = { thickness, length }, arrow = chevron px, color = { r, g, b },
--   slide = seconds, border = the tab's borderPx for API.Skin }.
function Bridge.FoldTab()
    for _, path in ipairs(Bridge.OPTIONAL) do
        if path:find("^InfoPanel%.") and not present(path) then return nil end
    end
    return {
        tab = Bridge.Resolve("InfoPanel.Panel.TAB"),
        arrow = Bridge.Resolve("InfoPanel.Panel.ARROW"),
        color = Bridge.Resolve("InfoPanel.Panel.ARROW_COLOR"),
        slide = Bridge.Resolve("InfoPanel.Panel.SLIDE"),
        border = Bridge.Resolve("InfoPanel.Panel.XP_BORDER"),
    }
end

-- Daylight UI's slide: s.p eases from 0 (in) to 1 (out) and apply(s) runs on each
-- step. s:To(goal) slides, s:Jump(goal) goes straight there. opts: p, dur.
function Bridge.Slider(apply, opts) return call("DaylightUI.Motion.Slider", apply, opts) end

-- A shelled frame's border in screen px, as the info panel tucks its tab behind one.
function Bridge.BorderPx(frame)
    local px = call("DaylightUI.Style.BorderPx", frame)
    if type(px) ~= "number" then return 0 end
    return call("DaylightUI.Pixel.Px", frame, px) or 0
end

-- ---------------------------------------------------------------------
-- The up glow inside a holder's client aura buttons (CdmAuras, CdmEffects)
-- ---------------------------------------------------------------------

-- What draws a placed piece since the last pass: "game", "aura icon", "aura and
-- cooldown icon", "aura bar" and so on, or nil.
function Bridge.DrawnBy(key) return call("ActionBars.CdmRows.DrawnBy", key) end

-- Whether a piece's aura icon holder shows its aura in the client's own buttons:
-- true when it made client containers (h.containers, CdmAuras.lua:444), false when
-- Daylight UI draws the piece on its own face instead (h.face, made at :414, 422,
-- 449 and 466 for the pet, a weapon enchant, a summon and a debuff on you, never
-- with a container). nil with no holder yet, or none of either (a holder still
-- waiting for a fight to end, CdmAuras.lua:458-466).
function Bridge.ClientButtons(key)
    local h = call("ActionBars.CdmAuras.Frame", key)
    if type(h) ~= "table" then return nil end
    if type(h.containers) == "table" and #h.containers > 0 then return true end
    if h.face ~= nil then return false end
    return nil
end

-- Whether the client has auras locked now: in combat or under its restrictions.
-- A client aura button and everything on it refuse addon code then.
function Bridge.Restricted() return call("DaylightUI.Restricted") == true end
-- Runs fn now, or once restrictions lift. A later call with the same key replaces
-- a waiting one.
function Bridge.AfterRestrictions(fn, key) return call("DaylightUI.AfterRestrictions", fn, key) end

-- Whether the game holds auras secret now (C_Secrets.ShouldAurasBeSecret). A client
-- aura button refuses addon code then (DenyTaintedAccessWhenAurasAreSecret), also
-- between fights in a PvP match.
function Bridge.AurasSecret()
    local S = _G.C_Secrets
    if type(S) ~= "table" or type(S.ShouldAurasBeSecret) ~= "function" then return false end
    local yes = S.ShouldAurasBeSecret()
    if type(issecretvalue) == "function" and issecretvalue(yes) then return true end
    return yes == true
end

-- Runs fn(...) through Daylight UI's SafeCall: an error goes to its bug report.
-- Returns whether it ran without one.
function Bridge.SafeCall(fn, ...) return call("DaylightUI.SafeCall", fn, ...) == true end

-- Runs fn(...) through Daylight UI's SafeReturn: true and fn's answers, or false after
-- an error, which goes to its bug report.
function Bridge.SafeReturn(fn, ...)
    local safe = Bridge.Resolve("DaylightUI.SafeReturn")
    if type(safe) ~= "function" then return false end
    return safe(fn, ...)
end

-- Daylight UI's own question box (Options/Widgets.lua W.Ask) asking for a /reload.
-- Its Reload is a secure /reload button, since addon code can't reload on this
-- client, and it waits out a fight. onLater runs on the other answer.
function Bridge.AskReload(key, text, yes, later, onLater)
    return call("DaylightUI.Widgets.Ask", { key = key, text = text, yes = yes, no = later, reload = true,
                                            onNo = onLater })
end

-- A note in the same box, with a title and one button: What's New and the newer
-- version notice. It waits its turn behind a question that is up. False when this
-- Daylight UI has no box.
function Bridge.Note(key, title, text, okay)
    if type(Bridge.Resolve("DaylightUI.Widgets.Ask")) ~= "function" then return false end
    call("DaylightUI.Widgets.Ask", { key = key, title = title, text = text, yes = okay, no = false })
    return true
end

-- The game's own spell alert ring (ActionButtonSpellAlerts.xml: its loop atlas and
-- flipbook), drawn inside a holder's client aura buttons: { atlas, rows, columns,
-- frames, loop = seconds per turn, pad = how far it reaches past each edge, as a
-- share of the item's short side (Daylight UI's GLOW_PAD) }. Workaround: Daylight UI's
-- own ring runs on an OnUpdate, which a client button's shown animation can't play
-- (docs/tasks/client-ring.md).
Bridge.RING_ART = { atlas = "UI-HUD-ActionBar-Proc-Loop-Flipbook", rows = 6, columns = 5, frames = 30, loop = 1 }
function Bridge.RingArt()
    local pad = Bridge.Resolve("ActionBars.CdmEffects.GLOW_PAD")
    if type(pad) ~= "number" then return nil end
    local art = { pad = pad }
    for k, v in pairs(Bridge.RING_ART) do art[k] = v end
    return art
end

-- Paints a texture in the accent, as Daylight UI's ring takes it: a gradient
-- accent runs across it, else the one color.
function Bridge.PaintAccent(tex) return call("DaylightUI.Style.PaintAccent", tex, 1) end

-- fn(btn, key, size) runs inside the client's initializeFrame for each button an
-- aura icon holder (CdmAuras) is given, after Daylight UI dresses it, the one time
-- the button isn't locked under restrictions. key is the holder's piece and size
-- the button's side in px, as Daylight UI sets it (h.size), or nil. Hooked on
-- CdmEffects.MakeSlide, the last call of that dressing, through Daylight UI's
-- public hook. Aura bars (CdmBars) call it too and are skipped. Returns the hook's
-- handle, or false.
function Bridge.HookAuraButtons(fn)
    local Fx = Bridge.Resolve("ActionBars.CdmEffects")
    if type(Fx) ~= "table" or type(Fx.MakeSlide) ~= "function" then return false end
    me = me or _G.DaylightUI.API.For(addonName)
    return me.Hook(Fx, "MakeSlide", function(btn, h)
        local key = type(h) == "table" and h.id or nil
        if key ~= nil and call("ActionBars.CdmAuras.Frame", key) == h then
            local size = h.size
            fn(btn, key, type(size) == "number" and size or nil)
        end
    end)
end

-- ---------------------------------------------------------------------
-- The recast clock (CdmAuras, CdmEffects)
-- ---------------------------------------------------------------------

-- The clock functions EZ-CDM wraps, each by the table that holds it. Daylight UI
-- calls each by table lookup (CdmAuras.lua:1400, 1419; CdmRows.lua:626, 630, 930,
-- 883), so a wrap sees every call.
--   ClipDue(h, sid)  whether it's time to recast, and if not, when
--   Clip(h, sid)     the pass's answer for one holder or watch
--   ClipGlows(p)     whether a piece's pass runs the clock
--   Told(h, up)      what the game's item says, up or down; a down drops the clock
-- Bridge.Clip calls Clip as the pass does, for a pass that skips it on a "down".
-- h.id is the piece key and h.endsAt the end the clock keeps, both plain numbers
-- Daylight UI sets itself (CdmAuras.lua:580, 1212). h.watch is true on the watch of
-- a piece the game's item draws (:518).
Bridge.CLOCK_WRAPS = { ClipDue = "ActionBars.CdmAuras", Clip = "ActionBars.CdmAuras",
                       ClipGlows = "ActionBars.CdmEffects", Told = "ActionBars.CdmAuras" }

-- The clock's answer for holder or watch h now, as a pass asks it (CdmAuras.Clip,
-- wraps included): due, and when not, a wake for the moment it will be.
function Bridge.Clip(h, sid) return call("ActionBars.CdmAuras.Clip", h, sid) end

-- Wraps name, listed in list, with fn(original, ...) through Daylight UI's public
-- wrap (API.For(...).Wrap). A wrap that errors falls back to Daylight UI's own.
-- Returns the handle, or false.
local function wrapListed(list, name, fn)
    local path = list[name]
    local tbl = path and Bridge.Resolve(path)
    if type(tbl) ~= "table" or type(tbl[name]) ~= "function" or type(fn) ~= "function" then return false end
    me = me or _G.DaylightUI.API.For(addonName)
    return me.Wrap(tbl, name, fn)
end

-- Wraps one of the clock functions (Bridge.CLOCK_WRAPS).
function Bridge.WrapClock(name, fn) return wrapListed(Bridge.CLOCK_WRAPS, name, fn) end

-- Wraps CdmAuras.AuraChanged with fn(original), the check Daylight UI runs on every
-- aura change, a target change and a fight's end (CdmAuras.lua:1378, called by
-- table lookup at :1411, 1816, 1818). Workaround, dui-prs/holder-buff-state.md.
Bridge.AURA_WRAPS = { AuraChanged = "ActionBars.CdmAuras" }
function Bridge.WrapAuraChanged(fn) return wrapListed(Bridge.AURA_WRAPS, "AuraChanged", fn) end

-- Wraps CdmCustom.Track(id, set) with fn(original, id, set): what Daylight UI's own
-- piece shows, "cooldown", "aura" or "both". Daylight UI calls it by table lookup
-- (CdmCustom.lua:919, 929, 946; CdmCard.lua:394; CdmEditor.lua:144; CdmOwn.lua:156).
-- Workaround, dui-prs/added-spell-no-aura.md.
Bridge.TRACK_WRAPS = { Track = "ActionBars.CdmCustom" }
function Bridge.WrapTrack(fn) return wrapListed(Bridge.TRACK_WRAPS, "Track", fn) end

-- Plays a sound key from Daylight UI's list (Bridge.SoundChoices), as its own
-- piece sounds do (CdmEffects.lua:863-870).
-- Plays nothing while the player has EZ-CDM's sounds off (Settings "sounds").
function Bridge.PlayAlert(key)
    if not Bridge.SoundsOn() then return end
    return call("DaylightUI.Sound.Alert", key)
end

-- Plays a sound key as Daylight UI's own piece sound, whatever EZ-CDM's sounds
-- setting: the player's own Daylight UI ready sound while EZ-CDM plays it (Ready.lua).
function Bridge.DaylightAlert(key) return call("DaylightUI.Sound.Alert", key) end

-- The least seconds between two of a piece's sounds (CdmEffects.SOUND_GAP).
function Bridge.SoundGap() return Bridge.Resolve("ActionBars.CdmEffects.SOUND_GAP") end

-- Whether Daylight UI lights a glow of its own on a piece's frame now
-- (CdmEffects.GlowShown on the item the frame holds, CdmRows.pieceInfo): proc, buff,
-- castable or ready.
function Bridge.DaylightGlowLit(frame)
    local info = Bridge.Resolve("ActionBars.CdmRows.pieceInfo")
    info = type(info) == "table" and type(frame) == "table" and info[frame] or nil
    local item = type(info) == "table" and type(info.item) == "table" and info.item or frame
    return call("ActionBars.CdmEffects.GlowShown", item) == true
end

-- Whether EZ-CDM's sounds are on (Settings.lua; on before it loads).
function Bridge.SoundsOn()
    local S = ns.Settings
    return not (S and S.Get("sounds") == false)
end

-- Previews a sound key as Daylight UI's own list does (Sound.AlertSample): the newest
-- request plays and cuts off the one before. None, or sounds off, plays nothing.
function Bridge.PreviewAlert(key)
    if key == nil or key == "none" or not Bridge.SoundsOn() then return end
    if type(Bridge.Resolve("DaylightUI.Sound.AlertSample")) == "function" then
        return call("DaylightUI.Sound.AlertSample", key)
    end
    return Bridge.PlayAlert(key)
end

-- Previews the sound row under the mouse in Daylight UI's menu, after the short wait
-- its own card's sound lists use (Sound.AlertHover). None, a heading, or sounds off
-- plays nothing.
function Bridge.HoverAlert(key)
    if key == nil or key == "none" or not Bridge.SoundsOn() then return end
    if type(Bridge.Resolve("DaylightUI.Sound.AlertHover")) ~= "function" then return end
    return call("DaylightUI.Sound.AlertHover", key)
end

-- ---------------------------------------------------------------------
-- A glow style per moment (CdmEffects)
-- ---------------------------------------------------------------------

-- The glow functions EZ-CDM wraps. Daylight UI calls each by table lookup
-- (CdmEffects.lua:509; CdmRows.lua:1056, 1061, 1063), so a wrap sees every call.
--   GlowStyle(button)                    the style a lit glow takes; button is the
--                                        piece's saved table, nil on an aura holder
--   SetDown(item, piece, isDown, isDue)  what a pass tells an item; it lights the
--                                        item's glow before it returns
--   EndPass(told)                        after a pass; items not in told forget it
Bridge.GLOW_WRAPS = { GlowStyle = "ActionBars.CdmEffects", SetDown = "ActionBars.CdmEffects",
                      EndPass = "ActionBars.CdmEffects" }

-- Wraps one of the glow functions (Bridge.GLOW_WRAPS).
function Bridge.WrapGlow(name, fn) return wrapListed(Bridge.GLOW_WRAPS, name, fn) end

-- ---------------------------------------------------------------------
-- An aura's length (CdmAuras, CdmCustom)
-- ---------------------------------------------------------------------

local function seconds(v)
    if type(v) ~= "number" or (type(issecretvalue) == "function" and issecretvalue(v)) then return nil end
    return v > 0 and v or nil
end

-- A piece's aura icon holder (CdmAuras.Frame), or nil where the game's item draws it.
function Bridge.AuraHolder(key)
    local h = call("ActionBars.CdmAuras.Frame", key)
    return type(h) == "table" and h or nil
end

-- How long a piece's aura lasts as its aura icon holder last read it (h.auraLasts,
-- set from a plain read, CdmAuras.lua:1011), or nil before a read this session.
function Bridge.AuraLasts(key)
    local h = call("ActionBars.CdmAuras.Frame", key)
    return type(h) == "table" and seconds(h.auraLasts) or nil
end

-- How long a piece's aura lasts by the game's data (CdmSpells.FACTS through
-- CdmCustom.Fact), over every id it answers to, or nil when the data has none.
function Bridge.FactLasts(key)
    local ids = Bridge.SpellIDs(key)
    local list = {}
    for id in pairs(type(ids) == "table" and ids or {}) do
        if type(id) == "number" then list[#list + 1] = id end
    end
    table.sort(list)
    local sid = Bridge.SpellOf(key)
    if type(sid) == "number" then table.insert(list, 1, sid) end
    for _, id in ipairs(list) do
        local fact = call("ActionBars.CdmCustom.Fact", id)
        local n = type(fact) == "table" and seconds(fact.lasts) or nil
        if n then return n end
    end
end

-- ---------------------------------------------------------------------
-- The Cooldown Manager's buff moments (public, API.md 1.14)
-- ---------------------------------------------------------------------

-- up(spellID, key) on CooldownBuffUp and down(spellID, key) on CooldownBuffDown: a
-- piece's buff or debuff turns up or down, as the game's own item says, plain in a
-- fight. key is the piece's key as a string. Returns true when both are registered,
-- false on an API older than 1.14.
function Bridge.OnBuff(up, down)
    local API = _G.DaylightUI and _G.DaylightUI.API
    if not (Bridge.ApiFits() and type(API.On) == "function") then return false end
    local a = API.On("CooldownBuffUp", up, addonName)
    local b = API.On("CooldownBuffDown", down, addonName)
    return a ~= nil and b ~= nil
end

-- What draws a piece through Daylight UI's aura holder (CdmRows HOLDS, and the
-- buff over a cooldown icon).
Bridge.HOLDER_DRAWS = { ["aura icon"] = true, ["aura bar"] = true, ["aura and cooldown bar"] = true,
                        ["aura and cooldown icon"] = true }

-- Whether holder h tells its buff by its own button with none of Daylight UI's
-- buff options on, so nothing keeps its h.up fresh but a live ask (CdmAuras.IsUp).
function Bridge.SelfWord(h)
    return type(h) == "table" and h.selfWord == true and not h.wantsUp
        and type(Bridge.Resolve("ActionBars.CdmAuras.IsUp")) == "function"
end

-- What a shown piece's buff reads now (API.CooldownState): true up, false down, or
-- nil when the piece isn't on show or the game won't say. Then what draws it, and
-- "holder" when the answer is the aura holder's.
--
-- Workaround (docs/reference/dui-prs/holder-buff-state.md): Daylight UI's pass
-- reports a holder's buff to CooldownState only while one of its own buff options
-- needs it (CdmRows.lua:1354-1359, holder.wantsUp). The pass still tells the
-- holder the game's word each time (CdmAuras.Told, h.up), so that is read here.
-- A holder with no game item tells its buff by its own button (h.selfWord), and
-- with no option on nothing keeps its h.up fresh (CdmAuras.lua:1395), so it is
-- asked live (CdmAuras.IsUp).
function Bridge.BuffState(key)
    local API = _G.DaylightUI and _G.DaylightUI.API
    if key == nil or not (Bridge.ApiFits() and type(API.CooldownState) == "function") then return nil end
    local state = API.CooldownState(tostring(key))
    if type(state) ~= "table" then return nil end
    local up = state.buffUp
    if type(up) == "boolean" then return up, state.drawnBy end
    if Bridge.HOLDER_DRAWS[state.drawnBy] then
        -- Holders go by the piece's key as Daylight UI keeps it: a number for a game piece.
        local h = Bridge.AuraHolder(tonumber(key) or key)
        up = nil
        if type(h) == "table" then
            up = h.up
            if Bridge.SelfWord(h) then up = call("ActionBars.CdmAuras.IsUp", h) end
        end
        if type(up) == "boolean" and not (type(issecretvalue) == "function" and issecretvalue(up)) then
            return up, state.drawnBy, "holder"
        end
    end
    return nil, state.drawnBy
end

-- What a shown piece reads now (API.CooldownState): usable (castable now), noPower
-- (only short of power) and onCooldown (a real cooldown, never the global one), each
-- true, false, or nil where the game won't say. All nil while the piece isn't on show.
function Bridge.UsableState(key)
    local API = _G.DaylightUI and _G.DaylightUI.API
    if key == nil or not (Bridge.ApiFits() and type(API.CooldownState) == "function") then return nil end
    local state = API.CooldownState(tostring(key))
    if type(state) ~= "table" then return nil end
    local usable, noPower, onCooldown = state.usable, state.noPower, state.onCooldown
    if type(usable) ~= "boolean" then usable = nil end
    if type(noPower) ~= "boolean" then noPower = nil end
    if type(onCooldown) ~= "boolean" then onCooldown = nil end
    return usable, noPower, onCooldown
end

-- ---------------------------------------------------------------------
-- The washes' look (Overlay)
-- ---------------------------------------------------------------------

-- Daylight UI's mana blue, softened as its power bars show it (Style.PowerColor).
function Bridge.ManaColor() return call("DaylightUI.Style.PowerColor", "MANA") end

-- Daylight UI's wash strength, the auto attack wash on its action buttons
-- (Skin.FLASH_ALPHA).
function Bridge.WashAlpha() return Bridge.Resolve("ActionBars.Skin.FLASH_ALPHA") end

-- The icon texture of the item that draws a piece's frame now: the game's item or
-- Daylight UI's own cooldown icon (CdmRows.pieceInfo, Cooldowns.IconOf), or nil.
function Bridge.PieceIcon(frame)
    local info = Bridge.Resolve("ActionBars.CdmRows.pieceInfo")
    info = type(info) == "table" and type(frame) == "table" and info[frame] or nil
    local item = type(info) == "table" and info.item or nil
    if type(item) ~= "table" then return nil end
    return (call("ActionBars.Cooldowns.IconOf", item))
end

-- Daylight UI's inner shadow over a CDM icon (Skin.SHADE_FILE at Skin.SHADE).
function Bridge.IconShade()
    return Bridge.Resolve("ActionBars.Skin.SHADE_FILE"), Bridge.Resolve("ActionBars.Skin.SHADE")
end

-- Asks Daylight UI for a pass on the next frame (CdmRows.Refresh, coalesced).
function Bridge.Refresh() return call("ActionBars.CdmRows.Refresh") end

-- ---------------------------------------------------------------------
-- The looks (Looks.lua)
-- ---------------------------------------------------------------------

-- Whether the player has motion on (Daylight UI's general.motion, Motion.On).
function Bridge.MotionOn() return call("DaylightUI.Motion.On") ~= false end

-- Daylight UI's flash: a texture at full alpha fading to nothing (Motion.Flash).
function Bridge.Flash(tex, dur) return call("DaylightUI.Motion.Flash", tex, dur) end

-- Daylight UI's pulse on its own shared driver, the empty bar's "flash it"
-- (CdmEffects.Flash): part's alpha breathes while holder is shown.
function Bridge.Pulse(holder, part, on) return call("ActionBars.CdmEffects.Flash", holder, part, on) end

-- The seconds one lap of a glow style takes (Widgets.GLOW_LAP).
function Bridge.GlowLap(style)
    local laps = Bridge.Resolve("DaylightUI.Widgets.GLOW_LAP")
    local v = type(laps) == "table" and laps[style] or nil
    return type(v) == "number" and v or nil
end

-- Daylight UI's halo behind an aura button: its art (Style.AURA_HALO), and its place
-- round a frame w px wide (Style.PlaceAuraHalo).
function Bridge.HaloArt() return Bridge.Resolve("DaylightUI.Style.AURA_HALO") end
function Bridge.PlaceHalo(halo, frame, w) return call("DaylightUI.Style.PlaceAuraHalo", halo, frame, w) end

-- A shell's border in the accent (Style.LightShell) or in a color (Style.SetShellColors).
function Bridge.LightShell(s) return call("DaylightUI.Style.LightShell", s) end
function Bridge.ShellColor(s, color) return call("DaylightUI.Style.SetShellColors", s, color, nil) end

-- A Daylight UI bar in the accent, as Daylight UI paints one (Style.PaintAccentBar), or
-- in a color with its gradient off (Style.SetBarGradient, Style.SetBarColor).
function Bridge.BarColor(bar, color)
    if type(color) ~= "table" then return call("DaylightUI.Style.PaintAccentBar", bar) end
    call("DaylightUI.Style.SetBarGradient", bar, false)
    return call("DaylightUI.Style.SetBarColor", bar, color[1], color[2], color[3])
end

-- The bar animation (Flow, Tide...) a fill wears: the one the player picked in Daylight UI
-- for the bar it looks like, their power bar for a power fill and their cast bar for a
-- time-left fill. "By power type" is Flow, as Daylight UI shows it. Returns the style key
-- worn, "none" when there is none or motion is off. API.BarMotion, API.SettingInfo (1.32, 1.26).
local MOTION_ROWS = {
    power = { "power", "personal.barFx.power.style" },
    time = { "cast", "playerCastbar.barFx.style" },
}
function Bridge.BarMotionPick(source)
    local API = _G.DaylightUI and _G.DaylightUI.API
    local row = MOTION_ROWS[source]
    if not (API and API.SettingInfo and row) then return "none" end
    local info = API.SettingInfo("UnitFrames", row[2])
    local pick = type(info) == "table" and info.value or "none"
    if pick == "auto" then pick = "flow" end
    return type(pick) == "string" and pick or "none"
end

-- Puts that animation on f's bar for a fill from source. Returns the style key worn.
function Bridge.BarMotion(bar, source)
    local API = _G.DaylightUI and _G.DaylightUI.API
    local row = MOTION_ROWS[source]
    if not (API and API.BarMotion and row) then return "none" end
    local style = Bridge.BarMotionPick(source)
    if not API.BarMotion(bar, row[1], style, row[1] == "power" and "player" or nil) then
        style = "none"
        API.BarMotion(bar, row[1], "none")
    end
    return style
end

-- A Daylight UI bar made ready for a color that shifts with the amount: gradient off,
-- the empty part neutral, as Daylight UI's health bar lays its gradient (UnitFrames
-- Colors.lua).
function Bridge.ShiftBar(bar)
    call("DaylightUI.Style.SetBarGradient", bar, false)
    local r, g, b = call("DaylightUI.Style.Neutral")
    if r then call("DaylightUI.Style.SetBarColor", bar, r, g, b) end
end

-- Paints a Daylight UI bar's fill in a color the game evaluated from a curve, a secret
-- too, as Daylight UI's Health.ApplyGradient does, and tells its bar effects the color
-- (Style.NoteFill).
local function paintShift(bar, col)
    local r, g, b = col:GetRGB()
    bar:SetStatusBarColor(r, g, b, 1)
    call("DaylightUI.Style.NoteFill", bar:GetStatusBarTexture(), col)
end
function Bridge.ShiftColor(bar, col)
    if type(col) ~= "table" or type(col.GetRGB) ~= "function" then return false end
    return Bridge.SafeCall(paintShift, bar, col)
end

-- Daylight UI's health gradient as a client color curve (Health.GradientCurve), or nil.
function Bridge.GradientCurve() return (call("DaylightUI.Health.GradientCurve")) end

-- Seconds between a shifting time-left fill's repaints: Daylight UI's low-time beat
-- (Cooldowns.LOW_TICK). LOW_TICK is its number when Daylight UI has none.
Bridge.LOW_TICK = 0.1
function Bridge.LowTick()
    local v = Bridge.Resolve("ActionBars.Cooldowns.LOW_TICK")
    return type(v) == "number" and v > 0 and v or Bridge.LOW_TICK
end

-- Daylight UI's thin bar height (Widgets.BAR_H).
function Bridge.BarHeight() return Bridge.Resolve("DaylightUI.Widgets.BAR_H") end

-- The standing totem's duration object for a totem spell, or nil. The game fills a bar
-- from it (StatusBar:SetTimerDuration), so its answers are never read here.
function Bridge.TotemDuration(sid)
    if sid == nil or call("ActionBars.CdmCustom.Totem", sid) == nil then return nil end
    local d = call("ActionBars.CdmCustom.TotemUp", sid)
    if type(d) == "nil" or (type(issecretvalue) == "function" and issecretvalue(d)) then return nil end
    return d
end

-- The light size and strip width the Cooldown Manager gives a glow on a piece w by h
-- (CdmEffects.GLOW_SCALE of the short side, the strip never under 2 px, as
-- styleGlow lays it). Circling's light is Bridge.CircleLight instead. nil for a size
-- that isn't a plain positive number.
function Bridge.GlowShape(frame, w, h, style)
    local sc = Bridge.Resolve("ActionBars.CdmEffects.GLOW_SCALE")
    local px = Bridge.Resolve("DaylightUI.Pixel.Px")
    if type(sc) ~= "table" or type(px) ~= "function" then return nil end
    local secret = type(issecretvalue) == "function" and issecretvalue or function() return false end
    if type(w) ~= "number" or type(h) ~= "number" or secret(w) or secret(h) then return nil end
    local short = math.min(w, h)
    if short <= 0 then return nil end
    local size = style == "circle" and Bridge.CircleLight() or sc.size
    return short * size, math.max(px(frame, 2), short * sc.thick)
end

-- Circling's light on an EZ glow, a share of the short side: the nameplate target's
-- circling light (Plate.CIRCLE_SCALE.size), brighter than the Cooldown Manager's 0.7.
-- Owner, 2026-11-25. CIRCLE_LIGHT is Daylight UI's number for when nameplates are off.
Bridge.CIRCLE_LIGHT = 0.9
function Bridge.CircleLight()
    local sc = Bridge.Resolve("Nameplates.Plate.CIRCLE_SCALE")
    local v = type(sc) == "table" and sc.size
    return type(v) == "number" and v > 0 and v or Bridge.CIRCLE_LIGHT
end

-- Seconds one breath of an EZ Breathing glow takes: Daylight UI's breath, the unread
-- chat tab's pulse (Chat Feel.BREATH), quicker than the Breathing glow's 2.8 s lap.
-- Owner, 2026-11-25. BREATH is Daylight UI's number for when chat is off.
Bridge.BREATH = 2.4
function Bridge.Breath()
    local v = Bridge.Resolve("Chat.Feel.BREATH")
    return type(v) == "number" and v > 0 and v or Bridge.BREATH
end

-- Daylight UI's aura halo on f, behind piece, as an aura button's halo sits behind
-- its button: Style.AURA_HALO in ADD, one level under the piece, placed by
-- Style.PlaceAuraHalo for the piece's width. Returns the texture.
function Bridge.HaloBehind(f, piece)
    if not f.tex then
        f.tex = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        f.tex:SetBlendMode("ADD")
    end
    f.tex:SetTexture(Bridge.HaloArt())
    if type(piece) ~= "table" then return f.tex end
    local secret = type(issecretvalue) == "function" and issecretvalue or function() return false end
    local level = piece:GetFrameLevel()
    if type(level) == "number" and not secret(level) then f:SetFrameLevel(math.max(0, level - 1)) end
    local w = piece:GetWidth()
    if type(w) == "number" and not secret(w) and w > 0 then
        Bridge.PlaceHalo(f.tex, f, w)
    elseif not f.tex:GetPoint(1) then
        f.tex:SetAllPoints(f)
    end
    return f.tex
end

-- The halo's alpha: the breath's curve at the host's clock (0 at the bottom, 1 at
-- the top, as Chat's breath runs), times the glow's fade in and out.
local function breatheHalo(host)
    local h = host.ezHalo
    if not (h and h.tex and type(host.glowAt) == "number" and type(host.glowFade) == "number") then return end
    h.tex:SetAlpha((0.5 - 0.5 * math.cos(host.glowAt * 2 * math.pi)) * host.glowFade)
end

-- A glow style round frame on a host EZ-CDM keeps, laid as API.GlowAround lays one
-- (API.lua:1162-1179), one lap in lap seconds. Workaround: API.GlowAround takes no
-- lap, and Widgets.GLOW_LAP is every glow's (docs/reference/dui-prs/glow-lap.md).
-- The lap rides on the host's own clock (glowDriver, glowAt, glowStyle).
--
-- opts.halo = { piece = frame, r, g, b } lays Daylight UI's aura halo behind the
-- piece, breathing with the strip (owner, 2026-11-25). It goes with the glow.
local paced = setmetatable({}, { __mode = "k" })
function Bridge.PacedHost(frame) return paced[frame] end
function Bridge.PacedHalo(frame)
    local host = paced[frame]
    return host and host.ezHalo or nil
end
function Bridge.PacedGlow(frame, on, opts, lap)
    local glow = Bridge.Resolve("DaylightUI.Widgets.GlowAround")
    local px = Bridge.Resolve("DaylightUI.Pixel.Px")
    if type(glow) ~= "function" or type(px) ~= "function" or type(frame) ~= "table" then return false end
    opts = type(opts) == "table" and opts or {}
    local host = paced[frame]
    if not host then
        if on == false then return true end
        host = {}
        paced[frame] = host
    end
    local num = function(x) return type(x) == "number" and x or nil end
    local c, hi
    if Bridge.IsPair(opts.pair) then
        c, hi = opts.pair.lo, opts.pair.hi
    elseif num(opts.r) and num(opts.g) and num(opts.b) then
        c = { opts.r, opts.g, opts.b }
    end
    if Bridge.IsShape(opts.style) then
        glow(host, on ~= false, { style = opts.style, frame = frame, parent = frame, layer = "OVERLAY", sub = 7,
            lo = c, hi = hi })
    else
        glow(host, on ~= false, {
            style = opts.style, frame = frame, parent = frame, layer = "OVERLAY", sub = 7,
            inset = 0, thick = num(opts.thick) or px(frame, 2), size = num(opts.size), lo = c, hi = hi,
        })
    end
    host.ezLap = num(lap)
    local d = host.glowDriver
    local halo = type(opts.halo) == "table" and opts.halo or nil
    if on ~= false and d then
        if halo then
            local h = host.ezHalo
            if not h then
                h = CreateFrame("Frame", nil, frame)
                h:SetAllPoints(frame)
                host.ezHalo = h
            end
            local tex = Bridge.HaloBehind(h, halo.piece)
            tex:SetVertexColor(num(halo[1]) or 1, num(halo[2]) or 1, num(halo[3]) or 1)
            breatheHalo(host)
            h:SetShown(d:IsShown())
        elseif host.ezHalo then
            host.ezHalo:Hide()
        end
    end
    if d and not host.ezPaced then
        host.ezPaced = true
        d:HookScript("OnHide", function()
            if host.ezHalo then host.ezHalo:Hide() end
        end)
        d:HookScript("OnUpdate", function(_, dt)
            -- The halo takes the clock the strip was just drawn at.
            breatheHalo(host)
            local laps = Bridge.Resolve("DaylightUI.Widgets.GLOW_LAP")
            local base = type(laps) == "table" and laps[host.glowStyle]
            if not (host.ezLap and type(base) == "number" and type(host.glowAt) == "number") then return end
            host.glowAt = (host.glowAt + dt * (1 / host.ezLap - 1 / base)) % 1
        end)
    end
    return true
end

-- Whether Daylight UI's Cooldown Manager draws a glow style as its ring: Ring itself,
-- a style that isn't loaded, or motion off (CdmEffects.GlowStyle).
local asStyle = {}
-- Whether a style is one of Daylight UI 2.5.3's shapes (Widgets.SIGNALS). A shape
-- brings its own sizes, so it is drawn with none (CdmEffects styleGlow).
function Bridge.IsShape(style)
    local sig = Bridge.Resolve("DaylightUI.Widgets.SIGNALS")
    return type(style) == "string" and type(sig) == "table" and sig[style] ~= nil
end

function Bridge.IsRing(style)
    if style == nil or style == "ring" then return true end
    local opts = asStyle[style]
    if not opts then
        opts = { glowStyle = style }
        asStyle[style] = opts
    end
    return call("ActionBars.CdmEffects.GlowStyle", opts) == "ring"
end

-- Daylight UI's ring glow on any frame (CdmEffects.SetGlow), in c = { r, g, b }, a pair
-- { lo, hi } (Daylight UI 2.5.2) or the accent. API.Glow lays it on a Daylight UI frame's holder; a line's layer is EZ-CDM's.
function Bridge.RingGlow(frame, on, c) return call("ActionBars.CdmEffects.SetGlow", frame, on, c) end

-- The ready ping's flash brightness (Ping.FLASH_ALPHA), Daylight UI's flash over an icon.
function Bridge.FlashAlpha() return Bridge.Resolve("ActionBars.Ping.FLASH_ALPHA") end

-- Sizes a font string to the Cooldown Manager's cooldown numbers (Skin.COOLDOWN_SIZE)
-- with Daylight UI's own Style.SetTextSize. False when it isn't a number.
function Bridge.CooldownTextSize(fs)
    local size = Bridge.Resolve("ActionBars.Skin.COOLDOWN_SIZE")
    if type(size) ~= "number" then return false end
    call("DaylightUI.Style.SetTextSize", fs, size)
    return true
end

-- Daylight UI's icon picker (Widgets.PickIcon): spec = { title, first, current, onPick }.
function Bridge.PickIcon(spec) return call("DaylightUI.Widgets.PickIcon", spec) end

-- ---------------------------------------------------------------------
-- The tour engine (Tour.lua), the one Daylight UI's /cdm layout tour runs on
-- ---------------------------------------------------------------------

-- Whether this Daylight UI has its tour engine.
function Bridge.CanTour()
    for _, name in ipairs({ "Run", "Running", "Stop", "Pop" }) do
        if type(Bridge.Resolve("DaylightUI.Tour." .. name)) ~= "function" then return false end
    end
    return true
end
-- Runs a list of stops on Daylight UI's tour card (Tour.Run). False when it can't
-- start now: another tour runs, a fight, or no engine.
function Bridge.RunTour(list, opts) return call("DaylightUI.Tour.Run", list, opts) == true end
-- Whether a tour runs: the one under key, or any when key is nil.
function Bridge.TourRunning(key) return call("DaylightUI.Tour.Running", key) == true end
-- Ends the running tour at once, as a fight does. Not a skip.
function Bridge.StopTour() return call("DaylightUI.Tour.Stop") end
-- text in the tour's accent, as its cards name a button or a command.
function Bridge.TourPop(text) return call("DaylightUI.Tour.Pop", text) or text end
-- A placed piece's frame in the editor, or nil.
function Bridge.PiecePreview(key) return call("ActionBars.CdmEditor.PreviewOf", key) end

-- ---------------------------------------------------------------------
-- The tour's demo spell
-- ---------------------------------------------------------------------

-- Whether this Daylight UI can place and remove a demo spell.
function Bridge.CanDemo()
    for _, path in ipairs({ "ActionBars.CdmEditor.Spells", "ActionBars.CdmEditor.Add",
                            "ActionBars.CdmData.RemovePiece" }) do
        if type(Bridge.Resolve(path)) ~= "function" then return false end
    end
    return true
end

-- The open editor's tray: { id, kind, aura, name, placed, unlearned, custom }, in
-- its order (CdmEditor.Spells).
function Bridge.TraySpells() return call("ActionBars.CdmEditor.Spells") end

-- Picks a piece in the open editor (nil for none).
function Bridge.Select(key) return call("ActionBars.CdmEditor.Select", key) end

-- Adds key to the open editor's layout as shape, at x, y (its top left from the
-- screen's center) or else a free spot, as a tray pick does (CdmEditor.Add). The
-- editor picks it.
function Bridge.AddPiece(key, shape, x, y)
    local ok, why = canWrite()
    if not ok then return false, why end
    if not Bridge.EditorOpen() then return false, "rejected" end
    local set = Bridge.Layout()
    if type(set) ~= "table" or type(set.pieces) ~= "table" or set.pieces[key] then return false, "rejected" end
    call("ActionBars.CdmEditor.Add", key, shape, x, y)
    return answer(set.pieces[key] ~= nil)
end

-- The top-level keys of profile id's layout, { [k] = true }, or nil.
function Bridge.LayoutKeys(id)
    local p = Bridge.Profile(id)
    if not p then return nil end
    local keys = {}
    for k in pairs(p.set) do keys[k] = true end
    return keys
end

-- Removes key from profile id's layout when it's there (CdmData.RemovePiece).
-- keys, from Bridge.LayoutKeys before key came: a plain value Daylight UI added to
-- the layout since goes too (tracksKept, its mark once a layout first holds a
-- piece). The open editor drops its pick of key and redraws.
function Bridge.RemovePiece(id, key, keys)
    local ok, why = canWrite()
    if not ok then return false, why end
    local p = Bridge.Profile(id)
    if not (p and type(p.set.pieces) == "table") then return false, "rejected" end
    if p.set.pieces[key] then call("ActionBars.CdmData.RemovePiece", p.set, key) end
    if type(keys) == "table" then
        for k, v in pairs(p.set) do
            if type(v) ~= "table" and not keys[k] then p.set[k] = nil end
        end
    end
    if Bridge.EditorOpen() then
        if Bridge.Selected() == key then Bridge.Select(nil) end
        Bridge.EditorChanged()
    else
        Bridge.Refresh()
    end
    return true
end

local API = _G.DaylightUI and _G.DaylightUI.API
if type(API) == "table" and type(API.On) == "function" then
    API.On("Login", Bridge.Check, "EZ-CDM")
end
