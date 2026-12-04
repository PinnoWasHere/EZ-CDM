local _, ns = ...

-- The choice panel. A click on a moment, condition or action word opens it right
-- under that word, over the lines below. It shows the word's choices in grouped
-- columns (Grammar.PanelGroups) and a search box under them. Typing swaps the
-- columns for the matches (Grammar.Find), plain names only. A pick, Escape or a
-- press outside closes it. The drawer owns what is open (Drawer slot); the panel
-- only draws it and hands back the pick. A "+ and" panel has two tabs over its
-- columns, a condition or another action, and a tab's click hands back its key.
--
-- Built from Daylight UI's own menu parts through ns.Bridge: its shell, heading
-- rows, slide-in, Escape handling and sounds, its text tabs, and API.Input for the
-- search box.
-- The columns and the rows' hover band are EZ-CDM's own (look sheet, Owner-approved
-- additions, 2026-11-28 Moment panel).

local Bridge, Grammar = ns.Bridge, ns.Grammar
local API = DaylightUI.API

local Panel = {}
ns.Panel = Panel

-- Daylight UI's menu row height and its tick's size (Options/Widgets.lua:3284, 3316).
Panel.ROW = 26
Panel.TICK = 14
-- The hover band: the menu's soft wash (Options/Widgets.lua:3301).
Panel.HOVER = { 1, 1, 1, 0.06 }
Panel.HINT = "Or type what you mean"
Panel.NONE = "Nothing matches that."

local f      -- the panel, built on its first open
local shown  -- what it shows: { id, word, keys, current, kind, moment, foot, notes, tabs, tab, onTab,
             -- onPick, onDismiss }
local held   -- the link whose underline is held while the panel is open
local quiet  -- the search box is being cleared by the panel, not typed in

local function pad() return Bridge.Gap() or 0 end

-- ---------------------------------------------------------------------
-- The held underline: W.Link's own hover, kept drawn while the panel is open
-- ---------------------------------------------------------------------

local function release()
    local l = held
    held = nil
    if l and l.ezLeave and not l:IsMouseOver() then l.ezLeave(l) end
end

local function hold(link)
    if held == link then return end
    release()
    if not (link and link.line and link.GetScript) then return end
    local enter = link:GetScript("OnEnter")
    if not enter then return end
    -- The link's own OnLeave waits while it is held.
    if not link.ezLeave then
        link.ezLeave = link:GetScript("OnLeave")
        link:SetScript("OnLeave", function(self, ...)
            if held ~= self and self.ezLeave then return self.ezLeave(self, ...) end
        end)
    end
    held = link
    enter(link)
end

-- The link held now, or nil.
function Panel.Held() return held end

-- ---------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------

local function dismiss()
    if not (f and f:IsShown()) then return end
    Bridge.PlaySound("dismiss") -- look-ok: Daylight UI's menu sound on a dismiss (Options/Widgets.lua:3222)
    local s = shown
    Panel.Hide()
    if s and s.onDismiss then s.onDismiss() end
end

local function makeRow()
    local r = CreateFrame("Button", nil, f)
    r:SetHeight(Panel.ROW)
    r.hl = Bridge.Round(r, "BACKGROUND")
    r.hl:SetAllPoints(r)
    local c = Panel.HOVER
    r.hl:SetVertexColor(c[1], c[2], c[3], c[4])
    r.hl:Hide()
    r.text = API.Text(r, "body", "LEFT")
    r.text:SetPoint("LEFT", r, "LEFT", pad(), 0)
    r.text:SetPoint("RIGHT", r, "RIGHT", -(2 * pad() + Panel.TICK), 0)
    r.text:SetWordWrap(false)
    r.check = r:CreateTexture(nil, "ARTWORK")
    r.check:SetTexture(API.Media("ui-check.png")) -- look-ok: Daylight UI's menu tick (Options/Widgets.lua:3316)
    r.check:SetSize(Panel.TICK, Panel.TICK)
    r.check:SetPoint("RIGHT", r, "RIGHT", -pad(), 0)
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    r:SetScript("OnClick", function(self)
        local s, k = shown, self.key
        if not s then return end
        Bridge.PlaySound("click") -- look-ok: Daylight UI's menu row sound (Options/Widgets.lua:3339)
        Panel.Hide()
        s.onPick(k)
    end)
    return r
end

local place

local function build(parent)
    f = CreateFrame("Frame", nil, parent)
    f:EnableMouse(true)
    Bridge.Shell(f, {})
    f.rows, f.heads, f.notes, f.tabs = {}, {}, {}, {}
    f.none = API.Text(f, "small", "LEFT")
    f.search = API.Input(f, { search = true, hint = Panel.HINT, onChange = function(text)
        if quiet or not shown then return end
        shown.query = text
        -- The matches change its height, so it is placed again.
        f.under = place(shown.anchor, shown.host, Panel.Fill())
    end })
    -- Escape closes the panel first and the editor under it stays, as with
    -- Daylight UI's menus: its keys out of a fight, the game's Escape in one.
    Bridge.Keys(f, function(key)
        if key ~= "ESCAPE" then return false end
        dismiss()
        return true
    end)
    f.escape = Bridge.EscapeFor(dismiss)
    f:Hide()
end

-- ---------------------------------------------------------------------
-- Filling
-- ---------------------------------------------------------------------

local function textWidth(fs)
    local w = fs:GetStringWidth()
    return type(w) == "number" and math.ceil(w) or 0
end

local function lineHeight(fs, size)
    local h = fs:GetStringHeight()
    return type(h) == "number" and h > 0 and math.ceil(h) or (size == "small" and 12 or 13)
end

-- The pooled parts, all hidden.
local function reset()
    for _, list in ipairs({ f.rows, f.heads, f.notes, f.tabs }) do
        for _, x in ipairs(list) do x:Hide() end
    end
    f.none:Hide()
    f.n = { rows = 0, heads = 0, notes = 0, tabs = 0 }
end

local function nextRow()
    f.n.rows = f.n.rows + 1
    local r = f.rows[f.n.rows]
    if not r then
        r = makeRow()
        f.rows[f.n.rows] = r
    end
    return r
end

local function nextHead()
    f.n.heads = f.n.heads + 1
    local h = f.heads[f.n.heads]
    if not h then
        h = API.Text(f, "small", "LEFT")
        h:SetWordWrap(false)
        f.heads[f.n.heads] = h
    end
    return h
end

local function nextNote()
    f.n.notes = f.n.notes + 1
    local t = f.notes[f.n.notes]
    if not t then
        t = API.Text(f, "small", "LEFT")
        t:SetWordWrap(true)
        f.notes[f.n.notes] = t
    end
    return t
end

local function nextTab()
    f.n.tabs = f.n.tabs + 1
    local b = f.tabs[f.n.tabs]
    if not b then
        b = Bridge.Tab(f, "")
        b:SetScript("OnClick", function(self)
            local s = shown
            if s and s.onTab and s.tab ~= self.key then s.onTab(self.key) end
        end)
        f.tabs[f.n.tabs] = b
    end
    return b
end

local function paint(fs, color)
    if color == "accent" then
        fs:SetTextColor(API.Accent())
        return
    end
    local c = API.Colors()[color] or API.Colors().TEXT
    fs:SetTextColor(c[1], c[2], c[3])
end

-- A choice row: its plain name, the current one in the accent with the tick.
local function row(k, name, x, y, w)
    local r = nextRow()
    r.key, r.name = k, name
    r.on = shown.current ~= nil and k == shown.current
    r.piece = { key = k }
    r.text:SetText(name)
    paint(r.text, r.on and "accent" or "TEXT")
    r.check:SetShown(r.on)
    if r.on then Bridge.PaintAccent(r.check) end
    r.hl:Hide()
    r:SetWidth(w)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    r:Show()
    return r
end

-- A row's width for its name: the text and its insets, the tick's room.
local function rowWidth(name)
    local m = f.measure
    if not m then
        m = API.Text(f, "body", "LEFT")
        m:Hide()
        f.measure = m
    end
    m:SetText(name)
    return textWidth(m) + 3 * pad() + Panel.TICK
end

local function headWidth(text)
    local m = f.measureHead
    if not m then
        m = API.Text(f, "small", "LEFT")
        m:Hide()
        f.measureHead = m
    end
    m:SetText(text)
    return textWidth(m) + 2 * pad()
end

local function nameOf(k)
    if shown.names and shown.names[k] then return shown.names[k] end
    return Grammar.PanelName(shown.word, k, nil, shown.kind, shown.moment)
end

-- The columns: each group's heading and its choices. A choice in no group goes
-- in the last column, so none is ever left out.
function Panel.Columns()
    if not shown then return {} end
    local groups = Grammar.PanelGroups(shown.word, shown.keys)
    local seen = {}
    for _, g in ipairs(groups) do
        for _, k in ipairs(g.keys) do seen[k] = true end
    end
    local rest = {}
    for _, k in ipairs(shown.keys) do
        if not seen[k] then rest[#rest + 1] = k end
    end
    if #rest > 0 then
        if #groups == 0 then groups[1] = { key = "other", heading = shown.title or "", keys = {} } end
        local last = groups[#groups].keys
        for _, k in ipairs(rest) do last[#last + 1] = k end
    end
    return groups
end

-- Column widths for inner px: each column's widest row or heading, the room left
-- over shared out. Also returns whether they fit.
function Panel.Widths(groups, inner)
    local gap = pad()
    local want, total = {}, 0
    for i, g in ipairs(groups) do
        local w = headWidth(Bridge.Upper(g.heading or "") or "")
        for _, k in ipairs(g.keys) do w = math.max(w, rowWidth(nameOf(k))) end
        want[i] = w
        total = total + w
    end
    local room = inner - gap * math.max(0, #groups - 1)
    local spare = #groups > 0 and math.floor((room - total) / #groups) or 0
    local out = {}
    for i, w in ipairs(want) do out[i] = spare >= 0 and w + spare or math.floor(room / #groups) end
    return out, total <= room, total
end

-- Lays the panel out for what it shows and returns its height.
function Panel.Fill()
    if not (f and shown) then return 0 end
    reset()
    local edge, gap = pad(), pad()
    local width = f:GetWidth() or 0
    local inner = width - 2 * edge
    local y = -edge
    -- The tabs, left to right; one with nothing to offer is dimmed.
    if shown.tabs then
        local x, tall = edge, 0
        for _, t in ipairs(shown.tabs) do
            local b = nextTab()
            b.key = t.key
            b.text:SetText(t.text)
            b.FitWidth(2 * pad())
            b.SetOff(t.off == true)
            b.Pick(t.key == shown.tab)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
            b:Show()
            x = x + (b:GetWidth() or 0) + gap
            tall = math.max(tall, b:GetHeight() or 0)
        end
        y = y - tall - gap
    end
    local query = shown.query or ""
    if query:find("%S") then
        -- The matches, one under another, plain names only.
        local found = Grammar.Find(shown.word, query, shown.keys, shown.kind, shown.moment, shown.names)
        for _, k in ipairs(found) do
            row(k, nameOf(k), edge, y, inner)
            y = y - Panel.ROW
        end
        if #found == 0 then
            f.none:SetText(Panel.NONE)
            paint(f.none, "LABEL")
            f.none:ClearAllPoints()
            f.none:SetPoint("LEFT", f, "TOPLEFT", edge + pad(), y - Panel.ROW / 2)
            f.none:Show()
            y = y - Panel.ROW
        end
        f.matches = found
    else
        f.matches = nil
        local groups = Panel.Columns()
        local widths = Panel.Widths(groups, inner)
        local x, deepest = edge, 0
        for i, g in ipairs(groups) do
            local h = nextHead()
            h:SetText(Bridge.Upper(g.heading or "") or "")
            paint(h, "accent")
            h:ClearAllPoints()
            h:SetPoint("LEFT", f, "TOPLEFT", x + pad(), y - Panel.ROW / 2)
            h:Show()
            h.group = g.key
            local cy = y - Panel.ROW
            for _, k in ipairs(g.keys) do
                local r = row(k, nameOf(k), x, cy, widths[i])
                r.group = g.key
                cy = cy - Panel.ROW
            end
            deepest = math.max(deepest, y - cy)
            x = x + widths[i] + gap
        end
        y = y - deepest
        -- A choice of the word itself under the columns ("remove this part").
        for _, k in ipairs(shown.foot or {}) do
            row(k, nameOf(k), edge, y, inner).foot = true
            y = y - Panel.ROW
        end
        -- Choices the line can't take, and why.
        for _, note in ipairs(shown.notes or {}) do
            local t = nextNote()
            t.key = note.key
            t:SetWidth(inner - 2 * pad())
            t:SetText(note.text)
            paint(t, "LABEL")
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f, "TOPLEFT", edge + pad(), y - gap)
            t:Show()
            y = y - gap - lineHeight(t, "small")
        end
    end
    f.search:ClearAllPoints()
    f.search:SetPoint("TOPLEFT", f, "TOPLEFT", edge, y - gap)
    f.search:SetWidth(inner)
    local ih = f.search:GetHeight() or 0
    y = y - gap - ih - edge
    local h = math.ceil(-y)
    f:SetHeight(h)
    return h
end

-- ---------------------------------------------------------------------
-- Placing: under the word, or over it when the screen has no room below, as
-- Daylight UI's menu flips. Always as wide as host (the drawer) and level with it.
-- ---------------------------------------------------------------------

local function num(...)
    for i = 1, select("#", ...) do
        if type((select(i, ...))) ~= "number" then return false end
    end
    return true
end

place = function(anchor, host, h)
    local gap = pad()
    local o = f:GetParent()
    local ab, at, al, hl = anchor:GetBottom(), anchor:GetTop(), anchor:GetLeft(), host:GetLeft()
    local ob, ot = o:GetBottom(), o:GetTop()
    f:ClearAllPoints()
    if not num(ab, at, al, hl, ob, ot) then
        f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
        return true
    end
    local below, above = ab - gap - ob, ot - at - gap
    local under = below >= h or below >= above
    -- Kept on screen: an edge that would run off moves it back in.
    local top = under and ab - gap or at + gap + h
    top = math.max(math.min(top, ot), ob + h)
    f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", hl - al, top - ab)
    return under
end

-- ---------------------------------------------------------------------
-- Opening and closing
-- ---------------------------------------------------------------------

-- Opens the panel on anchor (the word's link or chip), as wide as host, or fills
-- it again when it is open on the same word. s: id, word ("moment", "condition" or
-- "action"), keys, current, kind, moment (an action's), names (a choice's own
-- name), foot (keys under the columns), notes ({ text, key } for a choice the word
-- can't take), tabs ({ key, text, off }) with tab (the one picked) and onTab(key),
-- onPick(k), onDismiss().
function Panel.Show(anchor, host, s)
    if not f then build(Bridge.EditorOverlay() or UIParent) end
    local fresh = not (f:IsShown() and shown and shown.id == s.id)
    if not fresh then s.query = shown.query end
    s.anchor, s.host = anchor, host
    shown = s
    if fresh then
        quiet = true
        f.search:SetText("")
        quiet = nil
        s.query = ""
    end
    f:SetFrameStrata(host:GetFrameStrata())
    f:SetFrameLevel(host:GetFrameLevel() + 20)
    f:SetWidth(host:GetWidth() or 0)
    local h = Panel.Fill()
    local under = place(anchor, host, h)
    hold(anchor)
    f:Show()
    if fresh then
        Bridge.KeysOn(f, true)
        Bridge.EscapeShown(f.escape, true)
        local drop = Bridge.MenuDrop() or 0
        Bridge.SlideIn(f, 0, under and drop or -drop, API.Speed.FAST)
    end
    f.under = under
end

-- Closes it without a word: a pick, or the drawer drawing no panel.
function Panel.Hide()
    release()
    shown = nil
    if not f then return end
    if f:IsShown() then
        Bridge.KeysOn(f, false)
        Bridge.EscapeShown(f.escape, false)
    end
    if f.search:HasFocus() then f.search:ClearFocus() end
    f:Hide()
end

function Panel.IsOpen() return f ~= nil and f:IsShown() end
-- The word id the panel is open on, or nil.
function Panel.Id() return Panel.IsOpen() and shown and shown.id or nil end
function Panel.Frame() return f end
function Panel.Search() return f and f.search end
-- Whether the mouse is over the panel.
function Panel.Over() return Panel.IsOpen() and f:IsMouseOver() end
-- The choice rows shown now, columns left to right, then the rows under them.
local function list(name)
    local out = {}
    if not Panel.IsOpen() then return out end
    for i = 1, f.n and f.n[name] or 0 do out[i] = f[name][i] end
    return out
end

function Panel.Rows() return list("rows") end
-- The group headings shown now: { text, group }.
function Panel.Heads() return list("heads") end
-- The notes shown now, each with the .key of the choice it is about.
function Panel.Notes() return list("notes") end
-- The tabs shown now, each with its .key.
function Panel.Tabs() return list("tabs") end
-- The search's keys, while typing; nil while the columns show.
function Panel.Matches() return Panel.IsOpen() and f.matches or nil end
