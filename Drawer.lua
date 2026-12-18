local _, ns = ...

-- EZ mode inside Daylight UI's own CDM editor: a drawer that slides out of the
-- editor's spell tray, the same width. A tab on the tray's edge, the info panel's
-- fold tab, opens and folds it. It follows the piece picked in the editor and shows
-- that spell's lines. Each line is a calm sentence, then a quiet Options row: how it
-- looks or sounds (Grammar.RowOptions), and "+ and" at its end. Every word is
-- Daylight UI's link, a blank too, in its part's color (look.md, Sentence colors);
-- the plain words between are its link with the mouse off. A moment, condition or
-- action word opens the choice panel under it (Panel.lua), and so does "+ and", with
-- two tabs: a condition or another action. A pick there writes the spell at once
-- (Draft.Write) and closes it. An Options value opens its own picker: Daylight UI's
-- menu, its color or icon picker, or its number or text box in place of the value.
-- Any other word (a number, a group or form word) fills the strip at the drawer's
-- bottom with chips for the words that fit; a pick writes the same way, then the
-- editor redraws. The strip stays open on its word, with the new pick lit, until the
-- word is clicked again, another word or spell is picked, a press lands on empty
-- space, or the drawer folds or the editor closes. The drawer comes and goes with
-- the editor (/cdm too),
-- through Daylight UI's public hook on the editor's Open, Close, Select, Draw and
-- EndTrayMove. Every look is Daylight UI's, through ns.Bridge and API.md calls.
-- Without the info panel loaded, a header row with Daylight UI's chevron folds it.

local Bridge, Grammar, Draft, Effects, Panel = ns.Bridge, ns.Grammar, ns.Draft, ns.Effects, ns.Panel
local API = DaylightUI.API
local WORDING = Grammar.WORDING

local Drawer = {}
ns.Drawer = Drawer

-- Debug handle for an in-game check.
EZCDM_Drawer = Drawer

Drawer.HEAD = "EZ"
Drawer.TAB_LABEL = "EZ-CDM"
-- The strata EZ-CDM's frames take while clicked last, above Daylight UI's card and
-- under its menus (FULLSCREEN_DIALOG).
Drawer.LIFT = "FULLSCREEN"
Drawer.EMPTY = "Click a spell in your layout."
Drawer.HINT = "Click a word to change it."
Drawer.ADD_LINE = WORDING.addLine
Drawer.ADD_GROUP = WORDING.addGroup
Drawer.ADD_FORM = WORDING.addForm
Drawer.ADD_RECIPE = WORDING.addRecipe
Drawer.COPY_REPORT = WORDING.copyReport
Drawer.OPEN_SETTINGS = WORDING.openSettings
Drawer.MORE = WORDING.moreActions

-- The strip's heading per kind of word.
Drawer.HEADINGS = WORDING.headings
-- A color's menu: the accent, Daylight UI's own color (the numbers'), a pick, or
-- one that changes as it runs out (a fill's).
Drawer.COLOR_WORDS = { accent = WORDING.optionColors.accent, default = WORDING.daylightColor,
    pick = WORDING.pickColor, shift = WORDING.optionColors.shift, gradient = WORDING.optionColors.gradient }
-- The choice that takes a clause out, under the panel's columns.
Drawer.DROP = "\1drop"
-- The words whose choices open in the panel, and what Grammar calls them there.
-- "+ and" opens it on its tab's word.
Drawer.PANEL = { moment = "moment", clause = "condition", ["and"] = "condition", action = "action",
    group = "group", form = "form", recipe = "recipe", fillSource = "fillSource", shows = "shows",
    seconds = "seconds" }
-- Panel words whose choices take their names from the word's own values.
local OWN_NAMES = { group = true, form = true, recipe = true, fillSource = true, shows = true, seconds = true }
-- A flare's sound word for Proc Alerts' own sound.
Drawer.FLARE_SOUND = "\1procs"

-- Why a pick didn't write, in plain words.
Drawer.REFUSED = {
    combat = "You're in combat, so nothing changed.",
    unplaced = "That spell isn't in this layout any more.",
    problems = "Nothing changed. Fix the line below first.",
    other = "Daylight UI didn't take that change.",
}

-- API.md's text sizes in px, for a line's height before the client measures one.
local SIZE_PX = { small = 12, body = 13, head = 15 }
-- Stack:Text's line spacing (Parts.lua:473).
local SPACING = 3

local d            -- the drawer, built on the editor's first open
local clip         -- the slide's window, out of the tray's edge; d rides its far edge
local tab          -- the fold tab, while the info panel is loaded
local fold         -- the fold tab's measures (Bridge.FoldTab), or nil
local slider       -- the slide, 0 folded to 1 open
local placed       -- the slide has had its first layout since the editor opened
local fullH = 0    -- the drawer's height, open
local innerW       -- the stacks' width inside the drawer's sides
local front = false -- EZ-CDM's frames above Daylight UI's card
local on = false   -- attached to an open editor
local waiting      -- hidden while a + on the picked piece waits for a spell
local shown        -- the piece the drawer shows, or nil
local parts = {}   -- body, bodyStack, strip, stripStack, rule
local slot         -- the open strip: { id, kind, heading, keys, values, current, onPick, follow }
local pending = {} -- the shown spell's lines not finished yet, after its own
local kept = {}    -- the shown spell's finished lines that ask for Daylight UI's default
local refused      -- the last pick that didn't write: { why, text, notes }
local notices = {} -- what the last write couldn't do, in plain words
local openNext     -- a word id whose strip opens on the next draw
local drawn = {}   -- the word ids the body shows now; a strip lives only while its word does
local anchors = {} -- each drawn word id's link or chip, for the panel to open under
local stripFor     -- the word id the strip was last drawn for, so its scroll is kept across picks
local badNumber    -- the number word whose last typed number was out of range
local focusedFor   -- the number word whose box took the keyboard as it opened
local typed        -- the Options box open in place of its value: { id, text, bad, focused,
                   -- resume, current, clean, write }
local menuUp       -- Daylight UI's menu is open on an Options value

local function pad() return Bridge.Gap() or 0 end

-- A click on EZ-CDM's frames puts them on top (Drawer.Lift).
local function lift() Drawer.Lift() end

local function copy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = copy(x) end
    return c
end

local function upper(s) return s:sub(1, 1):upper() .. s:sub(2) end

-- ---------------------------------------------------------------------
-- Open state, saved in EZCDMDB.drawer (open unless collapsed)
-- ---------------------------------------------------------------------

local function savedVars()
    if type(EZCDMDB) ~= "table" then EZCDMDB = {} end
    return EZCDMDB
end

function Drawer.Expanded() return savedVars().drawer ~= false end

function Drawer.SetExpanded(open)
    savedVars().drawer = open and true or false
    Drawer.Refresh()
end

-- ---------------------------------------------------------------------
-- Measuring: hidden copies of each look, so a block's lines are known before
-- it is placed.
-- ---------------------------------------------------------------------

local meter
local function meterFrame()
    if not meter then
        meter = CreateFrame("Frame", nil, d)
        meter:Hide()
        meter.fs, meter.widgets = {}, {}
    end
    return meter
end

local function measure(text, size)
    local m = meterFrame()
    local fs = m.fs[size]
    if not fs then
        fs = API.Text(m, size, "LEFT")
        m.fs[size] = fs
    end
    fs:SetText(text)
    local w, h = fs:GetStringWidth(), fs:GetStringHeight()
    if type(w) ~= "number" then w = 0 end
    if type(h) ~= "number" or h <= 0 then h = SIZE_PX[size] end
    return w, math.ceil(h)
end

-- An Options box: "num" Daylight UI's number box, "words" its text box.
local BOX = { num = true, words = true }

local function newBox(kind, parent)
    local b = kind == "num" and API.Input(parent, { numeric = true, maxLetters = 3 })
        or API.Input(parent, { maxLetters = ns.Conditions.TEXT_MAX })
    b:SetWidth(b:GetHeight() * (kind == "num" and 3 or 6))
    return b
end

-- Plain words beside a control, by size: Daylight UI's link with the mouse off, so
-- they share its font, height and baseline.
local SAY = { body = "sayBody", small = "saySmall" }
local SAY_SIZE = { sayBody = "body", saySmall = "small" }

-- A word's look: "link" a sentence word, "value" an Options word, both in their own
-- color; "add" Daylight UI's plain link; "chip" a strip choice; "num" or "words" an
-- Options box; a SAY kind plain words.
local function newWidget(kind, parent)
    if kind == "chip" then return Bridge.Chip(parent, "") end
    if BOX[kind] then return newBox(kind, parent) end
    if SAY_SIZE[kind] then
        local w = Bridge.Link(parent, SAY_SIZE[kind], true)
        w:EnableMouse(false)
        return w
    end
    return Bridge.Link(parent, (kind == "add" or kind == "value") and "small" or "body", kind ~= "add")
end

local function label(w, kind, text)
    if BOX[kind] then return end
    if kind == "chip" then
        w.text:SetText(text)
        w.FitWidth()
    else
        w.SetLabel(text)
    end
end

local function widgetSize(kind, text)
    local m = meterFrame()
    local w = m.widgets[kind]
    if not w then
        w = newWidget(kind, m)
        m.widgets[kind] = w
    end
    label(w, kind, text)
    return math.ceil(w:GetWidth() or 0), math.ceil(w:GetHeight() or 0)
end

local removeW, removeH
local function removeSize()
    if not removeW then
        local r = Bridge.RemoveButton(meterFrame())
        removeW, removeH = r:GetWidth() or 0, r:GetHeight() or 0
        r:Hide()
    end
    return removeW, removeH
end

-- ---------------------------------------------------------------------
-- Flowing words. A piece is { text, size, color, kind, onClick, id, on }: kind
-- "link", "value", "add" or "chip" is one of Daylight UI's controls and never
-- breaks; plain text breaks between words. Controls side by side get the parts' gap.
-- In a block with a control, plain text is drawn as the link draws its text (SAY),
-- so every piece of a line has one font, one height and one baseline.
-- ---------------------------------------------------------------------

-- Whether a block holds a control.
local function mixed(pieces)
    for _, p in ipairs(pieces) do
        if p.kind then return true end
    end
    return false
end

local function flow(pieces, width)
    local bits, x, line, lineH = {}, 0, 0, 0
    local lastControl = false
    local say = mixed(pieces)
    for _, p in ipairs(pieces) do
        local size = p.size or "body"
        local sayKind = say and SAY[size] or nil
        local function sized(text)
            if sayKind then return widgetSize(sayKind, text) end
            return measure(text, size)
        end
        if p.kind then
            local w, h = widgetSize(p.kind, p.text)
            local before = lastControl and pad() or 0
            if x > 0 and x + before + w > width then x, line, before = 0, line + 1, 0 end
            x = x + before
            bits[#bits + 1] = { piece = p, x = x, line = line, w = w, h = h }
            x = x + w
            if h > lineH then lineH = h end
            lastControl = true
        elseif not p.text:find("%S") then
            -- A bare space between two controls is the font's own space.
            if x > 0 then
                local two = sized("x x")
                x = x + math.max(0, two - sized("xx"))
            end
            lastControl = false
        else
            -- Words go in runs, one per line, each measured whole: a word's own
            -- width and its neighbor's never add up to a wider gap.
            local run, runW, runH = "", 0, 0
            local function emit()
                if run == "" then return end
                bits[#bits + 1] = { piece = p, text = run, x = x, line = line, w = runW, h = runH, size = size,
                    say = sayKind }
                x = x + runW
                if runH > lineH then lineH = runH end
                run, runW = "", 0
            end
            for text in string.gmatch(p.text, "%s*%S+%s*") do
                local w, h = sized(run .. text)
                if x + w > width and (run ~= "" or x > 0) then
                    emit()
                    x, line = 0, line + 1
                    text = text:gsub("^%s+", "")
                    w, h = sized(text)
                end
                run, runW, runH = run .. text, w, h
            end
            emit()
            lastControl = false
        end
    end
    return bits, lineH, line + 1
end

-- The sentence's parts by color: "when" the moment and conditions in the gradient's
-- blue, "act" the action in its orange (look.md, Sentence colors).
local GRADIENT_END = { when = 1, act = 2 }

-- color: an ink name, "accent", a gradient end, or a picked { r, g, b } (a Color
-- value shows its own color).
local function paint(fs, color)
    if type(color) == "table" then
        fs:SetTextColor(color[1], color[2], color[3])
        return
    end
    if color == "accent" then
        fs:SetTextColor(API.Accent())
        return
    end
    if GRADIENT_END[color] then
        local r, g, b = Bridge.GradientEnd(GRADIENT_END[color])
        if r then
            fs:SetTextColor(r, g, b)
            return
        end
        color = "TEXT"
    end
    local ink = API.Colors()
    local c = ink[color or "TEXT"] or ink.TEXT
    fs:SetTextColor(c[1], c[2], c[3])
end

-- Ends an Options box with its text (made further down, with the Options row).
local finishBox

local function makeWords(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.pool = { small = {}, body = {}, link = {}, add = {}, value = {}, chip = {}, num = {}, words = {},
        sayBody = {}, saySmall = {} }
    b.remove = Bridge.RemoveButton(b)
    b.remove:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, 0)
    b.remove:SetScript("OnClick", function()
        lift()
        if b.onRemove then b.onRemove() end
    end)
    return b
end

local function token(b, bit)
    local p = bit.piece
    local key = p.kind or bit.say or bit.size
    local list = b.pool[key]
    b.n[key] = b.n[key] + 1
    local t = list[b.n[key]]
    if not t then
        if BOX[p.kind] then
            t = newWidget(p.kind, b)
            -- Enter or a press away commits; Escape writes nothing. A redraw hides the
            -- box, which takes its focus too; what was typed comes back with it.
            t:HookScript("OnEditFocusLost", function(self)
                local e = self.piece and self.piece.box
                if self.escaped then
                    self.escaped = nil
                    return
                end
                if not e then return end
                if not self:IsVisible() then
                    e.text, e.resume = self:GetText(), true
                    return
                end
                finishBox(e, self:GetText())
            end)
            t:SetScript("OnEscapePressed", function(self)
                local e = self.piece and self.piece.box
                if self:HasFocus() then
                    self.escaped = true
                    self:ClearFocus()
                end
                if e and typed == e then
                    typed = nil
                    Drawer.Refresh()
                end
            end)
        elseif bit.say then
            t = newWidget(bit.say, b)
        elseif p.kind then
            t = newWidget(p.kind, b)
            t:SetScript("OnClick", function(self, button)
                lift()
                local piece = self.piece
                if button == "RightButton" then
                    if piece and piece.onClear then piece.onClear() end
                    return
                end
                if piece and piece.onClick then piece.onClick(self) end
            end)
        else
            t = CreateFrame("Frame", nil, b)
            t.text = API.Text(t, bit.size, "LEFT")
            t.text:SetPoint("LEFT", t, "LEFT", 0, 0)
            t.text:SetWordWrap(false)
        end
        list[b.n[key]] = t
    end
    return t
end

-- A block of flowing words on stack s. opts.onRemove adds Daylight UI's remove
-- button on its right; opts.gap is the space above it. Returns the block: b.said
-- is its text, b.tokens its words and controls, each with .piece.
local function words(s, pieces, opts)
    opts = opts or {}
    local width = innerW or s:Width()
    local rh = 0
    if opts.onRemove then
        local rw
        rw, rh = removeSize()
        width = width - rw - pad()
    end
    local bits, lineH, lines = flow(pieces, width)
    local h = math.max(lines * lineH + (lines - 1) * SPACING, rh)
    local b = s:Piece("words", makeWords, h, opts.gap)
    for _, list in pairs(b.pool) do
        for _, t in ipairs(list) do t:Hide(); t.piece = nil end
    end
    b.n = { small = 0, body = 0, link = 0, add = 0, value = 0, chip = 0, num = 0, words = 0, sayBody = 0, saySmall = 0 }
    b.tokens = {}
    for _, bit in ipairs(bits) do
        local p = bit.piece
        local t = token(b, bit)
        if BOX[p.kind] then
            if not t:HasFocus() then t:SetText(p.box.text or "") end
        elseif p.kind then
            label(t, p.kind, p.text)
            -- A chosen word that has a blank to go back to takes a right-click too.
            if p.onClear then t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            else t:RegisterForClicks("LeftButtonUp") end
            if p.kind == "chip" then
                t.SetOn(p.on == true)
            elseif p.kind == "link" then
                paint(t.text, p.color or "accent")
            elseif p.kind == "value" then
                paint(t.text, p.color or "TEXT")
            end
        elseif bit.say then
            t.SetLabel(bit.text)
            paint(t.text, p.color or "TEXT")
        else
            t.text:SetText(bit.text)
            paint(t.text, p.color or "TEXT")
            t:SetSize(math.max(1, bit.w), lineH)
        end
        t.piece = p
        if p.kind and p.id then anchors[p.id] = t end
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", b, "TOPLEFT", bit.x, -(bit.line * (lineH + SPACING) + math.floor((lineH - bit.h) / 2)))
        t:Show()
        -- A box opens with the keyboard, its text picked, and takes it back after a redraw.
        if BOX[p.kind] and (not p.box.focused or p.box.resume) then
            local first = not p.box.focused
            p.box.focused, p.box.resume = true, nil
            t:SetFocus()
            if first then t:HighlightText() end
        end
        b.tokens[#b.tokens + 1] = t
    end
    -- A control beside the sentence (aside) is not part of what it says.
    local said = {}
    for _, p in ipairs(pieces) do
        if not p.aside then said[#said + 1] = p.text end
    end
    b.said = table.concat(said)
    -- A pooled block forgets what it stood for last time.
    b.options = nil
    b.line, b.group, b.form, b.note, b.notice, b.refusal, b.adds, b.fade, b.shared, b.choices, b.hint, b.default,
        b.groupHead, b.shows, b.style, b.ezGlow, b.ezReload = nil, nil, nil, nil, nil, nil, nil, nil, nil,
        nil, nil, nil, nil, nil, nil, nil, nil
    b.fallOff, b.copy, b.hidden, b.never, b.grayOwned = nil, nil, nil, nil, nil
    b.onRemove = opts.onRemove
    b.remove:SetShown(opts.onRemove ~= nil)
    return b
end

-- ---------------------------------------------------------------------
-- On top: whichever was clicked last, EZ-CDM's frames or Daylight UI's card
-- ---------------------------------------------------------------------

-- EZ-CDM's frames on the editor: the drawer (in its clip), the tab, the start block,
-- the choice panel.
local function frames()
    local start = ns.Start and ns.Start.Frame()
    return { clip, tab, start, Panel.Frame() }
end

local function setStrata(strata)
    for _, f in pairs(frames()) do f:SetFrameStrata(strata) end
end

-- Puts EZ-CDM's frames above Daylight UI's card.
function Drawer.Lift()
    if front or not clip then return end
    front = true
    setStrata(Drawer.LIFT)
end

-- Puts Daylight UI's card back on top.
function Drawer.Drop()
    if not front then return end
    front = false
    local o = Bridge.EditorOverlay()
    setStrata(o and o:GetFrameStrata() or "DIALOG")
end

-- Whether EZ-CDM's frames are on top.
function Drawer.Front() return front end

-- Whether the mouse is over a control the strip works with: a word or chip, a remove
-- button, a scroll bar, or Daylight UI's color picker.
local function overControl()
    if Panel.Over() then return true end
    for _, name in ipairs({ "bodyStack", "stripStack" }) do
        local s = parts[name]
        if s then
            if s.bar:IsMouseEnabled() and s.bar:IsMouseOver() then return true end
            if s.scroll:IsMouseOver() then
                for _, b in ipairs(s.pieces) do
                    if b:IsShown() and b.box and b.box:IsMouseOver() then return true end
                    if b:IsShown() and b.remove and b.remove:IsShown() and b.remove:IsMouseOver() then return true end
                    for _, t in ipairs(b.tokens or {}) do
                        if t.piece and t.piece.kind and t:IsShown() and t:IsMouseOver() then return true end
                    end
                end
            end
        end
    end
    local picker = rawget(_G, "ColorPickerFrame")
    return type(picker) == "table" and type(picker.IsShown) == "function" and picker:IsShown()
        and picker:IsMouseOver() or false
end

-- The number box while it has the keyboard, or nil.
local function typing()
    local s = parts.stripStack
    for _, b in ipairs(s and s.pieces or {}) do
        if b:IsShown() and b.box and b.box:HasFocus() then return b.box end
    end
end

-- The open Options box, or nil.
local function typedBox()
    local t = typed and anchors[typed.id]
    return t and BOX[t.piece and t.piece.kind] and t or nil
end

-- A mouse press anywhere decides: over one of EZ-CDM's frames it lifts them,
-- anywhere else it drops them, so a click on Daylight UI's card brings it back.
-- A press on empty space, inside the drawer or out, closes the open strip; a
-- number typed in its box is written first. A press away from an Options box
-- commits it, or closes it once it has lost the keyboard. A press while Daylight
-- UI's menu is open is that menu's pick or close.
function Drawer.Press()
    if menuUp then
        menuUp = false
        return
    end
    local box = typedBox()
    if typed and not (box and box:IsMouseOver()) then
        if box and box:HasFocus() then
            box:ClearFocus()
        else
            typed = nil
            Drawer.Refresh()
        end
    end
    local inside = false
    for _, f in pairs(frames()) do
        if f:IsVisible() and f:IsMouseOver() then inside = true end
    end
    if inside then Drawer.Lift() else Drawer.Drop() end
    if slot and not overControl() then
        local box = typing()
        if box then box:ClearFocus() end
        -- look-ok: Daylight UI's menu sound as a press beside it closes it (Options/Widgets.lua:3222)
        if Panel.IsOpen() then Bridge.PlaySound("dismiss") end
        slot = nil
        Drawer.Refresh()
    end
end

-- EZ-CDM's own listener for the game's GLOBAL_MOUSE_DOWN, on while the editor is open.
local watch = CreateFrame("Frame")
watch:SetScript("OnEvent", Drawer.Press)

-- ---------------------------------------------------------------------
-- The fold tab: the info panel's, on the drawer's edge (Panel.lua:138-160)
-- ---------------------------------------------------------------------

local function tintTab(hot)
    for _, c in ipairs(tab.chev) do
        if hot then c:SetVertexColor(API.Accent()) else c:SetVertexColor(fold.color[1], fold.color[2], fold.color[3]) end
    end
end

local function buildTab(o, level)
    tab = CreateFrame("Button", nil, o)
    -- Behind the drawer's and the tray's edge, as the info panel tucks its tab.
    tab:SetFrameLevel(math.max(0, level - 1))
    tab.chev = {}
    for i = 1, 2 do
        local c = tab:CreateTexture(nil, "OVERLAY")
        c:SetTexture(API.Media("ui-chevron.png"))
        c:SetSize(fold.arrow, fold.arrow)
        tab.chev[i] = c
    end
    tab.label = API.Text(tab, "small", "CENTER")
    tab.label:SetText(Drawer.TAB_LABEL)
    paint(tab.label, "LABEL")
    tab.chev[1]:SetPoint("RIGHT", tab.label, "LEFT", -pad(), 0)
    tab.chev[2]:SetPoint("LEFT", tab.label, "RIGHT", pad(), 0)
    tintTab(false)
    tab:SetScript("OnClick", function()
        lift()
        Drawer.SetExpanded(not Drawer.Expanded())
    end)
    tab:SetScript("OnEnter", function() tintTab(true) end)
    tab:SetScript("OnLeave", function() tintTab(false) end)
    tab:Hide()
end

-- The tab's size and art for border T and the drawer's side. Its chevrons point
-- where the drawer goes on a click, as the info panel's do.
local function layTab(T, under, open)
    local lw = tab.label:GetStringWidth()
    if type(lw) ~= "number" then lw = 0 end
    local w = math.ceil(lw) + 2 * (fold.arrow + pad()) + fold.tab[2] - fold.arrow
    local h = fold.tab[1] + T
    if tab.w ~= w or tab.h ~= h then
        tab.w, tab.h = w, h
        tab:SetSize(w, h)
        API.Skin(tab, { borderPx = fold.border })
    end
    -- The tucked side's border is hidden, so the words sit centered on the rest.
    tab.label:ClearAllPoints()
    tab.label:SetPoint("CENTER", tab, "CENTER", 0, (under and -T or T) / 2)
    local down = under ~= open
    for _, c in ipairs(tab.chev) do c:SetRotation(down and 0 or math.pi) end
end

-- ---------------------------------------------------------------------
-- The slide (the info panel's meter slide, Panel.lua:661-679)
-- ---------------------------------------------------------------------

local function applySlide()
    if not (clip and slider) then return end
    local p = slider.p
    clip:SetHeight(math.max(0.01, p * fullH))
    -- Clipped while it moves; at rest open the drawer's shadow shows whole.
    clip:SetClipsChildren(p < 1)
    d:SetAlpha(p)
    clip:SetShown(on and not waiting and (p > 0 or slider.goal == 1))
end

-- Toward open or folded. The first layout after the editor opens jumps there.
local function slide(open)
    local goal = open and 1 or 0
    if placed and tab:IsVisible() then slider:To(goal) else slider:Jump(goal) end
    placed = true
    applySlide()
end

-- ---------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------

local function build()
    if d then return d end
    local o, tray = Bridge.EditorOverlay(), Bridge.EditorTray()
    if not (o and tray) then return nil end
    fold = Bridge.FoldTab()
    local level = tray:GetFrameLevel()
    -- The tray's own level: Daylight UI's card stays above both until EZ-CDM is clicked.
    clip = CreateFrame("Frame", nil, o)
    clip:SetFrameLevel(level)
    d = CreateFrame("Frame", nil, clip)
    d:SetFrameLevel(level)
    -- A click here never reaches the overlay, where it would clear the pick.
    d:EnableMouse(true)
    Bridge.Shell(d, {})
    local edge = Bridge.Edge()
    local body = CreateFrame("Frame", nil, d)
    body:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
    body:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
    parts.body = body
    parts.bodyStack = Bridge.Stack(body, { top = pad(), bottom = pad(), side = edge })
    -- The strip: the drawer's bottom, under Daylight UI's divider.
    local strip = CreateFrame("Frame", nil, d)
    strip:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)
    strip:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 0)
    parts.strip = strip
    parts.rule = Bridge.Rule(strip)
    parts.rule:SetPoint("TOPLEFT", strip, "TOPLEFT", edge, 0)
    parts.rule:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -edge, 0)
    parts.stripStack = Bridge.Stack(strip, { top = pad(), bottom = pad(), side = edge })
    if fold then
        buildTab(o, level)
        slider = Bridge.Slider(applySlide, { dur = fold.slide, p = Drawer.Expanded() and 1 or 0 })
    end
    clip:Hide()
    return d
end

-- ---------------------------------------------------------------------
-- Placing: out of the tray's bottom edge, or its top when the screen has no room
-- below, as Daylight UI's banner does with the tray. The slide's window grows out
-- of that edge, the drawer rides its far edge, and the tab rides with it.
-- ---------------------------------------------------------------------

-- Anchors the drawer for a height of h. Returns the room on the side taken, or
-- nil when the client hasn't placed the tray yet.
local function place(h)
    local tray, o = Bridge.EditorTray(), Bridge.EditorOverlay()
    local tb, tt, ob, ot = tray:GetBottom(), tray:GetTop(), o:GetBottom(), o:GetTop()
    local below, above
    if type(tb) == "number" and type(tt) == "number" and type(ob) == "number" and type(ot) == "number" then
        below = tb - ob
        above = ot - (Bridge.EditorTop() or 0) - tt
    end
    local T = tab and Bridge.BorderPx(d) or 0
    if tab then h = h + fold.tab[1] end
    local under = below == nil or below >= h or below >= above
    clip:ClearAllPoints()
    d:ClearAllPoints()
    if under then
        clip:SetPoint("TOPLEFT", tray, "BOTTOMLEFT", 0, 0)
        clip:SetPoint("TOPRIGHT", tray, "BOTTOMRIGHT", 0, 0)
        d:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT", 0, 0)
        d:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 0, 0)
    else
        clip:SetPoint("BOTTOMLEFT", tray, "TOPLEFT", 0, 0)
        clip:SetPoint("BOTTOMRIGHT", tray, "TOPRIGHT", 0, 0)
        d:SetPoint("TOPLEFT", clip, "TOPLEFT", 0, 0)
        d:SetPoint("TOPRIGHT", clip, "TOPRIGHT", 0, 0)
    end
    if tab then
        -- Centered on the edge, tucked behind its border.
        tab:ClearAllPoints()
        if under then tab:SetPoint("TOP", clip, "BOTTOM", 0, T) else tab:SetPoint("BOTTOM", clip, "TOP", 0, -T) end
        layTab(T, under, Drawer.Expanded())
    end
    Drawer.side = under and "below" or "above"
    local room = under and below or above
    if room and tab then room = room - fold.tab[1] end
    return room
end

-- ---------------------------------------------------------------------
-- The strip and live writes
-- ---------------------------------------------------------------------

-- The open strip, or nil.
function Drawer.Slot() return slot end

-- Opens word id's strip, or closes it when it is the one open.
function Drawer.Choose(id, def)
    if slot and slot.id == id then
        slot = nil
    else
        slot = def
        def.id = id
        def.heading = Drawer.HEADINGS[def.kind] or ""
    end
    Drawer.Refresh()
end

-- The shown spell's rules: its own from the layout, then the lines that ask for
-- Daylight UI's default, then the lines not finished yet. Also returns the
-- defaults' first and last line numbers.
local function current()
    local rules = Draft.Rules(shown) or { lines = {}, group = {}, forms = {} }
    local first = #rules.lines + 1
    for _, l in ipairs(kept) do rules.lines[#rules.lines + 1] = copy(l) end
    local last = #rules.lines
    for _, l in ipairs(pending) do rules.lines[#rules.lines + 1] = copy(l) end
    return rules, first, last
end

local function refusal(why, report)
    local text = Drawer.REFUSED[why] or Drawer.REFUSED.other
    if why == "off" then text = Bridge.OffLine() or text end
    local notes = {}
    for _, n in ipairs(report and report.notes or {}) do
        if n.blocking then notes[#notes + 1] = n.words end
    end
    return { why = why, text = text, notes = notes }
end

-- The lines of a row (Grammar.Rows) in rules, in reading order.
local function rowLines(rules, row)
    local out = {}
    for p, x in ipairs(row) do out[p] = rules.lines[x] end
    return out
end

-- A row's id: its lowest line number. Its moment, number and clause words carry it.
local function rowId(row)
    local at = row[1]
    for _, x in ipairs(row) do
        if x < at then at = x end
    end
    return at
end

-- The words of a line that belong to its whole row, not to one action.
local ROW_WORDS = { moment = true, n = true, ["and"] = true, also = true, lead = true }
local function rowWord(what) return ROW_WORDS[what] or what:match("^clause%d") or what:match("^cn%d") end

-- Points the open strip at its word after a write. A line's word ids carry the
-- line's index, and the grammar can move the line, so target (the line the strip
-- is on) is found again. A group or form word's id carries the word, so it
-- follows the pick. A word that is gone closes the strip.
local function follow(target, open)
    if not slot then return end
    local was = slot.id
    local at, what = slot.id:match("^line:(%d+):(.+)$")
    if at then
        local line
        if target then
            local rules, _, last = current()
            for p, l in ipairs(open) do
                if l == target then line = last + p end
            end
            if not line then
                local key = Grammar.RowKey(target)
                for pass = 1, 2 do
                    for i = 1, last do
                        local l = rules.lines[i]
                        if not line and l.moment == target.moment and l.action == target.action
                            and (pass == 2 or Grammar.RowKey(l) == key) then line = i end
                    end
                end
            end
            -- A word of the whole line (its moment, clauses, number) goes by the line's
            -- lowest number (Grammar.Rows).
            if line and rowWord(what) then
                for _, row in ipairs(Grammar.Rows(rules.lines, Grammar.Kind(shown))) do
                    for _, x in ipairs(row) do
                        if x == line then line = rowId(row) end
                    end
                end
            end
        end
        if line then slot.id = "line:" .. line .. ":" .. what else slot = nil end
    elseif slot.follow and slot.picked ~= nil then
        slot.id = slot.follow(slot.picked)
    end
    if slot then
        -- The strip is the same one at its new id, so its scroll stays.
        if stripFor == was then stripFor = slot.id end
        slot.picked = nil
    end
end

-- Writes the shown spell's finished lines, group and form words at once. Lines
-- with a blank wait in the drawer. A write leaves the strip open on its word;
-- target is the line it is on. A refusal writes nothing, says why and closes it.
-- A line waits while a word is blank: its moment, its action, or a look's words or
-- icon.
local function blank(l)
    if l.moment == nil or l.action == nil then return true end
    local v = Grammar.ValueKind(l.moment, l.action)
    return (v == "text" or v == "icon") and l.value == nil
end

local function commit(rules, target)
    local done, open = {}, {}
    for _, l in ipairs(rules.lines) do
        if blank(l) then open[#open + 1] = l else done[#done + 1] = l end
    end
    pending, refused, notices = open, nil, {}
    local ok, why, report = Draft.Write(shown, { lines = done, group = rules.group, forms = rules.forms,
        shows = rules.shows, style = rules.style })
    if ok then
        report = why
        -- A line that asks for the default writes nothing and reads back as no line,
        -- so it stays in view while the spell is shown. One a later line overrides goes.
        local kind = Grammar.Kind(shown)
        local _, problems = Grammar.Compile({ lines = done }, kind)
        local beaten = {}
        for _, p in ipairs(problems) do
            if p.code == "twice" and p.line then beaten[p.line] = true end
        end
        kept = {}
        for i, l in ipairs(done) do
            if not beaten[i] and Grammar.IsDefault(l, kind) then kept[#kept + 1] = copy(l) end
        end
        follow(target, open)
    else
        refused, slot = refusal(why, report), nil
    end
    -- A color Daylight UI can't set back to the accent says so. That is the sweep's
    -- color, and a glow's before API 1.15.
    for _, n in ipairs(report and report.notes or {}) do
        if n.code == "accent" then notices[#notices + 1] = n.words end
    end
    if report and #report.changed > 0 then
        -- The editor redraws, and its Draw redraws the drawer.
        Bridge.EditorChanged()
    else
        Drawer.Refresh()
    end
    return ok, why
end

-- Changes the shown spell's rules and writes them. The strip stays on its word,
-- unless the change removes the line the word is on.
local function edit(fn)
    if shown == nil then return end
    local rules = current()
    local target = slot and rules.lines[tonumber(slot.id:match("^line:(%d+):") or "")]
    fn(rules)
    if target then
        local found = false
        for _, l in ipairs(rules.lines) do found = found or l == target end
        if not found then slot, target = nil, nil end
    end
    return commit(rules, target)
end

-- A strip chip: drops the word in. The strip stays open for the next pick.
local function drop(k)
    local t = slot
    if not t then return end
    if t.onChip then return t.onChip(k) end
    t.picked = k
    t.onPick(k)
end

-- The number strip's toggle: a percent, or a fixed health number.
Drawer.PERCENT = "percent"

-- A typed number: digits, with or without thousands commas ("250,000"). nil for
-- anything else.
function Drawer.ParseNumber(text)
    if type(text) ~= "string" then return nil end
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if text:find("^%d+$") then return tonumber(text) end
    -- Commas mark thousands: 1 to 3 digits first, then groups of 3.
    local first = true
    for group in (text .. ","):gmatch("([^,]*),") do
        if not (group:find("^%d%d%d$") or (first and group:find("^%d%d?%d?$"))) then return nil end
        first = false
    end
    if first then return nil end
    return tonumber((text:gsub(",", "")))
end

-- The number strip: Daylight UI's number box, and its range under it. A fixed
-- health number takes Daylight UI's text box instead, wide enough for
-- "999,999,999", since it may hold commas.
local function makeNumber(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.box = API.Input(b, { numeric = true, maxLetters = 3 })
    b.box:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.box:SetWidth(b.box:GetHeight() * 3)
    b.wide = API.Input(b, { maxLetters = #"999,999,999" })
    b.wide:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    b.wide:SetWidth(b.wide:GetHeight() * 6)
    b.wide:Hide()
    b.range = API.Text(b, "small", "LEFT")
    b.range:SetPoint("TOPLEFT", b.box, "BOTTOMLEFT", 0, -pad())
    -- Enter and a press away both take the box's focus, and that commits it.
    -- Escape takes it too, and writes nothing. A redraw hides the box, which takes
    -- its focus as well; what was typed comes back with the box (numberStrip).
    for _, box in ipairs({ b.box, b.wide }) do
        box:HookScript("OnEditFocusLost", function(self)
            if b.escaped then
                b.escaped = nil
                return
            end
            if not self:IsVisible() then
                b.resume, b.resumeIn = self:GetText(), self
                return
            end
            if b.onCommit then b.onCommit(Drawer.ParseNumber(self:GetText())) end
        end)
        box:SetScript("OnEscapePressed", function(self)
            b.escaped = true
            self:ClearFocus()
            if b.onEscape then b.onEscape() end
        end)
    end
    return b
end

-- The number box's height, from a box of Daylight UI's own.
local function inputHeight()
    local m = meterFrame()
    if not m.input then m.input = API.Input(m, { numeric = true }) end
    return math.ceil(m.input:GetHeight() or 0)
end

local function numberStrip(s, def)
    local p = def.range
    local _, textH = measure(WORDING.range, "small")
    local b = s:Piece("number", makeNumber, inputHeight() + pad() + textH, pad())
    b.onCommit, b.onEscape = nil, nil
    local health = def.unit == ns.Conditions.HEALTH
    local box = health and b.wide or b.box
    b.box:SetShown(not health)
    b.wide:SetShown(health)
    local shown = Grammar.NumberText(def.current or p.default, def.unit)
    -- A redraw while the player types keeps what is typed, and the focus. A switch
    -- between % and health brings the other box, with its own number.
    if b.resume ~= nil and focusedFor == def.id then
        box:SetText(b.resumeIn == box and b.resume or shown)
        box:SetFocus()
    elseif not (box:HasFocus() and focusedFor == def.id) then
        box:SetText(shown)
    end
    b.resume, b.resumeIn = nil, nil
    if health then
        b.range:SetText(WORDING.rangeHealth:format(Grammar.NumberText(p.min, def.unit), Grammar.NumberText(p.max, def.unit)))
    else
        b.range:SetText(WORDING.range:format(p.min, p.max))
    end
    paint(b.range, badNumber == def.id and "BAD" or "LABEL")
    b.onCommit = function(n)
        if slot ~= def or n == def.current then return end
        if not (n and n % 1 == 0 and n >= p.min and n <= p.max) then
            if badNumber ~= def.id then
                badNumber = def.id
                Drawer.Refresh()
            end
            return
        end
        badNumber = nil
        def.picked = n
        def.onPick(n)
    end
    b.onEscape = function()
        if slot ~= def then return end
        slot, badNumber = nil, nil
        Drawer.Refresh()
    end
    -- It opens with the keyboard, its number picked, ready to type over.
    if focusedFor ~= def.id then
        focusedFor = def.id
        box:SetFocus()
        box:HighlightText()
    end
    return b
end

local function fillStrip()
    local s = parts.stripStack
    s:Begin()
    if slot and not Drawer.PANEL[slot.kind] then
        words(s, { { text = slot.heading, size = "small", color = "LABEL" } })
        if slot.kind == "number" then
            numberStrip(s, slot)
        else
            focusedFor = nil
        end
        local pieces = {}
        for _, k in ipairs(slot.keys) do
            -- A number strip's chips are its % / health toggle, lit on its unit.
            local lit = slot.kind == "number" and slot.unitChip or slot.current
            pieces[#pieces + 1] = { kind = "chip", text = slot.values[k] or tostring(k), key = k,
                on = lit ~= nil and k == lit,
                onClick = function() drop(k) end }
        end
        if #pieces > 0 then words(s, pieces).choices = true end
        -- Parts the line can't take with what it holds, and why.
        for _, r in ipairs(slot.refused or {}) do
            words(s, { { text = WORDING.neverPart:format(r.words or Grammar.ClauseWords(r.cond), r.why), size = "small",
                color = "LABEL" } }).never = r.cond or r.action
        end
    else
        focusedFor = nil
        words(s, { { text = Drawer.HINT, size = "small", color = "LABEL" } }).hint = true
    end
    s:End()
    return s.height or 0
end

-- ---------------------------------------------------------------------
-- Sentences. Each line reads as Grammar.Describe says it; its words are
-- links, its blanks too, and each strip holds what Grammar.Words allows.
-- ---------------------------------------------------------------------

-- Each moment's phrase, the same on its chip and in the sentence.
local function momentNames(kind)
    local out = {}
    for m in pairs(WORDING.moments) do out[m] = (Grammar.MomentWords(m, nil, kind)) end
    return out
end

-- The moments the drawer offers, each fitting moment's actions, and every action
-- the offered moments take.
local function wordsFor(kind)
    local moments, actions, any, seen = {}, {}, {}, {}
    local view = { drawer = true, more = true }
    for _, w in ipairs(Grammar.Words(kind, view)) do
        moments[#moments + 1] = w.moment
        for _, a in ipairs(w.actions) do seen[a] = true end
    end
    for _, w in ipairs(Grammar.Words(kind)) do actions[w.moment] = w.actions end
    for _, a in ipairs(Grammar.ACTIONS) do
        if seen[a] then any[#any + 1] = a end
    end
    return moments, actions, any
end

-- A clause's or a moment's name on a chip ("my target is below N% health").
local function clauseNames(kind)
    local out = {}
    for _, c in ipairs(ns.Conditions.List()) do out[c.key] = Grammar.ClauseWords(c.key, nil, kind) end
    out[Drawer.DROP] = WORDING.dropClause
    return out
end

-- Puts cond in as clause j; a client one ends the line, so the clauses after it go.
local function setClause(line, j, cond)
    line.clauses = line.clauses or {}
    line.clauses[j] = { cond = cond }
    local c = ns.Conditions.Get(cond)
    if c and c.secrecy == "client" then
        for x = #line.clauses, j + 1, -1 do line.clauses[x] = nil end
    end
end

local function dropClause(line, j)
    if type(line.clauses) ~= "table" then return end
    table.remove(line.clauses, j)
    if #line.clauses == 0 then line.clauses = nil end
end

-- A phrase as pieces, its number (#) a word of its own: the text before it, the
-- number word, and the text after it, in color. Without a number, the phrase alone.
local function withNumber(phrase, n, wordFor, color)
    local before, after = phrase:match("^(.-)" .. Grammar.NUMBER_MARK .. "(.*)$")
    if not before then return { wordFor(phrase) } end
    local out = {}
    local lead = before:match("^(.-)%s*$")
    out[#out + 1] = wordFor(lead)
    if lead ~= before then out[#out + 1] = { text = before:sub(#lead + 1) } end
    out[#out + 1] = n
    if after ~= "" then out[#out + 1] = { text = after, color = color } end
    return out
end

-- Daylight UI's sound list: values and the keys in order, headings left out.
local function sounds()
    local values, order = Bridge.SoundChoices()
    local keys = {}
    for _, k in ipairs(type(order) == "table" and order or {}) do
        if not tostring(k):find("^head:") then keys[#keys + 1] = k end
    end
    return type(values) == "table" and values or {}, keys
end

local function firstSound()
    local _, keys = sounds()
    for _, k in ipairs(keys) do
        if k ~= "none" then return k end
    end
    return keys[1]
end

-- A line on a new moment or action. The value and the glow's own style go with an
-- action change; a sound line takes the first sound. The fall-off lead stays while
-- the line stays on "When it's about to fall off", and goes when it leaves.
-- An EZ-CDM condition's number and clauses: a new moment takes its own number's
-- default and keeps the clauses it can, none after a client one; a new action keeps
-- a client clause only where its effect is alpha-safe. kind is the piece's.
local function retarget(line, moment, action, kind)
    local keepAt = moment == "recast" and line.moment == "recast"
    if action ~= line.action then
        line.value, line.style = nil, nil
        if not keepAt then line.at = nil end
    end
    if line.moment == "recast" and moment ~= "recast" then line.at = nil end
    if moment ~= line.moment then line.n, line.unit = nil, nil end
    line.moment, line.action = moment, action
    if action == "sound" and line.value == nil then line.value = firstSound() end
    local C = ns.Conditions
    -- With no action yet the clauses wait for one, less any its moment rules out.
    if action == nil then
        local mk = Grammar.MomentCondition(moment)
        for j = #(type(line.clauses) == "table" and line.clauses or {}), 1, -1 do
            local k = line.clauses[j].cond
            if mk and (k == mk or C.Excludes(k, mk)) then dropClause(line, j) end
        end
        return
    end
    local ck = Grammar.ClauseRoot(line, kind)
    if not ck or C.Get(ck).secrecy == "client" then
        line.clauses = nil
    elseif type(line.clauses) == "table" then
        local safe = C.ClientSafe(ck, action)
        for j = #line.clauses, 1, -1 do
            local c = C.Get(line.clauses[j].cond)
            if line.clauses[j].cond == ck or (c and c.secrecy == "client" and not safe) then dropClause(line, j) end
        end
    end
end

-- The fall-off lead is one per piece: it goes on every "about to fall off" line.
local function setLead(rules, n)
    for _, l in ipairs(rules.lines) do
        if l.moment == "recast" then l.at = n end
    end
end

-- The piece's fall-off lead, from any line that has one.
local function leadOf(rules)
    for _, l in ipairs(rules.lines) do
        if l.moment == "recast" and l.at ~= nil then return l.at end
    end
end

-- A word: a link, chosen or a blank, in color (the accent by default), and the
-- strip or panel it opens.
local function word(text, id, def, chosen, color)
    def.writes = def.writes ~= false
    drawn[id] = true
    -- An open strip takes the fresh word, so its choices and lit pick are current.
    if openNext == id or (slot and slot.id == id) then
        openNext = nil
        slot = def
        def.id, def.heading = id, Drawer.HEADINGS[def.kind] or ""
    end
    return { kind = "link", text = text, id = id, color = color, word = def.kind,
        onClick = function() Drawer.Choose(id, def) end,
        onClear = chosen and def.clear and function()
            slot = nil
            def.clear()
        end or nil }
end

-- The glow styles EZ-CDM offers (Bridge.OfferedStyles) in the card's order, and every
-- style's label, so a piece's own style EZ no longer offers still reads by name.
local function styleChoices()
    local keys, values = {}, {}
    for _, st in ipairs(Bridge.GlowStyles() or {}) do values[st.key] = st.label end
    for _, st in ipairs(Bridge.OfferedStyles()) do keys[#keys + 1] = st.key end
    return keys, values
end

-- A number word: its strip is Daylight UI's number box. each(r, fn) calls fn on
-- each part ({ n, unit }: a line or a clause) the word writes. A condition that
-- takes a fixed health number adds the % / health chips; a switch starts the
-- part on the new unit's default number.
local function numberWord(id, key, n, unit, each, off)
    local C = ns.Conditions
    if not C.UnitFits(key, unit) then unit = nil end
    local now = C.NumberOf(key, n, unit)
    local keys, values = {}, {}
    if C.Range(key, C.HEALTH) then
        keys = { Drawer.PERCENT, C.HEALTH }
        values = { [Drawer.PERCENT] = WORDING.numberUnits.percent, [C.HEALTH] = WORDING.numberUnits.health }
    end
    local function write(fn) edit(function(r) each(r, fn) end) end
    return word(Grammar.NumberText(now, unit), id, { kind = "number", keys = keys, values = values, current = now,
        unit = unit, unitChip = unit or Drawer.PERCENT, range = C.Range(key, unit),
        onPick = function(x) write(function(p) p.n = x end) end,
        onChip = function(u)
            u = u ~= Drawer.PERCENT and u or nil
            if u == unit then return end
            write(function(p) p.n, p.unit = nil, u end)
        end,
        clear = function() write(function(p) p.n = nil end) end }, true, off or "VALUE")
end

-- Each of a row's lines in r, by its line numbers.
local function eachOf(r, row, fn)
    for _, x in ipairs(row) do fn(r.lines[x]) end
end

-- Removes the lines numbered in list from r.
local function removeLines(r, list)
    local sorted = {}
    for p, x in ipairs(list) do sorted[p] = x end
    table.sort(sorted, function(a, b) return a > b end)
    for _, x in ipairs(sorted) do table.remove(r.lines, x) end
end

-- The clauses a line with no action yet may take after before: those any action at
-- its moment could take, in registry order, and the ones none could, with why.
local function anyActionClauses(kind, line, before, view)
    local _, actions = wordsFor(kind)
    local can, why = {}, {}
    for _, a in ipairs(line.moment ~= nil and actions[line.moment] or {}) do
        local probe = { moment = line.moment, action = a, n = line.n, unit = line.unit, clauses = before }
        local keys, refused = Grammar.RowClauses(kind, { probe }, view)
        for _, k in ipairs(keys) do can[k] = true end
        for _, r in ipairs(refused) do
            if not why[r.cond] then why[r.cond] = r end
        end
    end
    local offered, refused = {}, {}
    for _, c in ipairs(ns.Conditions.List()) do
        if can[c.key] then offered[#offered + 1] = c.key
        elseif why[c.key] then refused[#refused + 1] = why[c.key] end
    end
    return offered, refused
end

-- The clauses a row may take at clause j (a new one past the end): those every
-- action's line may take (Grammar.RowClauses) and open before it, less those after
-- it, with its own first; the ones refused, with why.
local function rowClauseChoices(kind, lines, j)
    local first = lines[1]
    local clauses = type(first.clauses) == "table" and first.clauses or {}
    local before = {}
    for x = 1, j - 1 do before[x] = clauses[x] end
    local view = { drawer = true, more = true }
    local probes = {}
    for p, l in ipairs(lines) do probes[p] = { moment = l.moment, action = l.action, clauses = before } end
    local later = {}
    for x = j + 1, #clauses do later[clauses[x].cond] = true end
    local keys = {}
    if clauses[j] then keys[1] = clauses[j].cond end
    local offered, refusedAll
    if first.action == nil then
        offered, refusedAll = anyActionClauses(kind, first, before, view)
    else
        offered, refusedAll = Grammar.RowClauses(kind, probes, view)
    end
    for _, k in ipairs(offered) do
        if not later[k] and k ~= keys[1] then keys[#keys + 1] = k end
    end
    local refused = {}
    for _, r in ipairs(refusedAll) do
        if not later[r.cond] then
            r.words = Grammar.ClauseWords(r.cond, nil, kind)
            refused[#refused + 1] = r
        end
    end
    return keys, refused
end

-- A row on a new moment: each action that fits it stays, once, and with none the
-- moment's first action. The clauses every kept action keeps stay for all.
local function retargetRow(r, row, m, kind, actions)
    local keep, drop = {}, {}
    for _, x in ipairs(row) do
        local a = r.lines[x].action
        local fine = a == nil or Grammar.Fits(kind, m, a)
        for _, y in ipairs(keep) do
            if fine and a ~= nil and Grammar.ActionsClash({ moment = m, action = r.lines[y].action },
                { moment = m, action = a }) then fine = false end
        end
        if fine then keep[#keep + 1] = x else drop[#drop + 1] = x end
    end
    if #keep == 0 then
        keep[1] = table.remove(drop, 1)
        r.lines[keep[1]].action = actions[m] and actions[m][1]
    end
    local fewest
    for _, x in ipairs(keep) do
        local l = r.lines[x]
        retarget(l, m, l.action, kind)
        if m == "recast" and l.at == nil then l.at = leadOf(r) end
        if Grammar.RingOnly(kind, m) then l.style = nil end
        local n = type(l.clauses) == "table" and #l.clauses or 0
        if not fewest or n < fewest.n then fewest = { n = n, clauses = l.clauses } end
    end
    for _, x in ipairs(keep) do r.lines[x].clauses = fewest and copy(fewest.clauses) or nil end
    removeLines(r, drop)
end

-- Another action on line's line: its moment, number, clauses and lead, a sound's
-- first sound. One whose words aren't typed yet waits, its Words box open.
local openBox
local function addAction(line, a)
    local new = { moment = line.moment, action = a, n = line.n, unit = line.unit, at = line.at,
        clauses = copy(line.clauses) }
    if a == "sound" then new.value = firstSound() end
    edit(function(r) r.lines[#r.lines + 1] = new end)
    if Grammar.ValueKind(new.moment, a) ~= "text" then return end
    for p, l in ipairs(pending) do
        if l == new then
            local _, _, last = current()
            openBox("line:" .. (last + p) .. ":text", "")
        end
    end
end

-- ---------------------------------------------------------------------
-- The Options row: each pick's label and value under its sentence, the value a
-- plain link that opens its picker, then "+ and". A pick writes at once.
-- ---------------------------------------------------------------------

-- Opens Daylight UI's menu under word id, once no strip or panel is open. onHover(k),
-- when given, hears the row under the mouse (a sound list previews it).
local function openMenu(id, keys, values, current, onPick, onHover)
    if slot then
        slot = nil
        Drawer.Refresh()
    end
    local owner = anchors[id]
    if not (owner and owner:IsVisible()) then return end
    menuUp = true
    API.Menu(owner, keys, values, current, function(k)
        menuUp = false
        onPick(k)
    end, nil, onHover and { onHover = onHover } or nil)
end

-- Opens word id's box in place of its value, text in it.
openBox = function(id, text)
    slot, typed = nil, { id = id, text = text }
    Drawer.Refresh()
end

-- A box's text, cleaned: ok, and the value it writes.
finishBox = function(e, text)
    if typed ~= e then return end
    local ok, v = e.clean(text or "")
    if not ok then
        e.text, e.bad = text, true
        return Drawer.Refresh()
    end
    typed = nil
    if v == e.current then return Drawer.Refresh() end
    e.write(v)
end

-- A whole number from lo to hi; blank is nil when blank is true.
local function wholeIn(lo, hi, blankOk)
    return function(text)
        if blankOk and not text:find("%S") then return true, nil end
        local n = tonumber(text)
        if n and n % 1 == 0 and n >= lo and n <= hi then return true, n end
        return false
    end
end

-- A word in the sentence that opens Daylight UI's menu.
local function menuWord(text, id, kind, keys, values, current, onPick)
    drawn[id] = true
    return { kind = "link", text = text, id = id, word = kind,
        onClick = function() openMenu(id, keys, values, current, onPick) end }
end

-- The see-through amount (cdAlpha) as a whole percent: the first fade line's, else
-- Daylight UI's own.
local function opacityOf(rules)
    for _, l in ipairs(rules.lines) do
        if l.action == "fade" and type(l.value) == "number" then return math.floor(l.value * 100 + 0.5) end
    end
    return math.floor((Bridge.Option({}, "cdAlpha") or 0) * 100 + 0.5)
end

-- The one see-through amount rides on the first fade line's value, as
-- Grammar.Decompile puts it.
local function setOpacity(r, p)
    local set = false
    for _, l in ipairs(r.lines) do
        if l.action == "fade" then
            l.value = not set and p / 100 or nil
            set = true
        end
    end
end

-- The most seconds a fall-off lead may have.
local LEAD_MAX = Grammar.LEADS[#Grammar.LEADS]

-- Options pick o of line x as its value word, or as its box while open. Returns the
-- piece, and the box's hint while open.
local function optionWord(o, x, kind, rules, row)
    local line, L = rules.lines[x], ns.Looks
    local key, a = o.key, line.action
    local id = "line:" .. (key == "lead" and rowId(row) or x) .. ":" .. key
    drawn[id] = true
    local piece = { kind = "value", text = o.value, id = id, word = key }
    -- A Color value in its own color: "accent" in the accent, a pick's hex in the pick.
    if key == "color" then
        piece.color = o.rgb or (o.value == WORDING.optionColors.accent and "accent") or nil
        -- A gradient's word lettered from its first color to its second, on white.
        if o.pair then piece.text, piece.color = Bridge.PairText(o.pair, o.value), { 1, 1, 1 } end
    end
    local function menu(keys, values, now, onPick, onHover)
        piece.onClick = function() openMenu(id, keys, values, now, onPick, onHover) end
        return piece
    end
    local function boxed(spec)
        if typed and typed.id == id then
            typed.current, typed.clean, typed.write = spec.current, spec.clean, spec.write
            return { kind = spec.kind, text = "", id = id, word = key, box = typed }, spec.hint
        end
        piece.onClick = function() openBox(id, spec.text) end
        return piece
    end
    -- A field of a table value; a pick back at its default is left out.
    local function field(f, k, own)
        edit(function(r)
            local v = {}
            for g, y in pairs(type(r.lines[x].value) == "table" and r.lines[x].value or {}) do v[g] = y end
            if k == own then v[f] = nil else v[f] = k end
            r.lines[x].value = next(v) and v or nil
        end)
    end
    local function value(v) edit(function(r) r.lines[x].value = v end) end
    local valued = Grammar.ValueKind(line.moment, a)
    if key == "lead" then
        local at = leadOf(rules)
        piece.onClear = at ~= nil and function() edit(function(r) setLead(r, nil) end) end or nil
        return boxed({ kind = "num", text = at and tostring(at) or "", current = at, clean = wholeIn(1, LEAD_MAX, true),
            hint = WORDING.range:format(1, LEAD_MAX), write = function(n) edit(function(r) setLead(r, n) end) end })
    elseif key == "fade" then
        local now = opacityOf(rules)
        return boxed({ kind = "num", text = tostring(now), current = now, clean = wholeIn(0, 100),
            hint = WORDING.range:format(0, 100), write = function(p) edit(function(r) setOpacity(r, p) end) end })
    elseif key == "bright" then
        local now = math.floor((line.bright or 1) * 100 + 0.5)
        return boxed({ kind = "num", text = tostring(now), current = now, clean = wholeIn(10, 100),
            hint = WORDING.range:format(10, 100), write = function(p)
                edit(function(r) r.lines[x].bright = p < 100 and p / 100 or nil end)
            end })
    elseif key == "text" then
        local now = type(line.value) == "string" and line.value or nil
        return boxed({ kind = "words", text = now or "", current = now,
            clean = function(text)
                local v = ns.Conditions.CleanValue("text", text)
                return v ~= nil, v
            end,
            hint = WORDING.textRange:format(ns.Conditions.TEXT_MAX), write = value })
    elseif key == "icon" then
        piece.onClick = function()
            Bridge.PickIcon({ title = WORDING.iconTitle, first = { Bridge.SpellTexture(shown) }, current = line.value,
                onPick = value })
        end
        return piece
    elseif key == "style" then
        -- The style in use is ticked. The spell's own style puts the line back on it.
        local keys, values = styleChoices()
        local spell = rules.style or Bridge.Option({}, "glowStyle")
        piece.onClear = line.style ~= nil and function() edit(function(r) r.lines[x].style = nil end) end or nil
        return menu(keys, values, line.style or spell, function(k)
            edit(function(r) r.lines[x].style = k ~= spell and k or nil end)
        end)
    elseif key == "fillDir" then
        local _, _, dir = Grammar.FillPicks(line.value, kind, line)
        return menu(L.FILL_DIRS, WORDING.fillDirs, dir, function(k) field("dir", k, L.FILL_DIR) end)
    elseif key == "flashRepeat" then
        local color, again = Grammar.FlashPicks(line.value)
        return menu({ "once", "again" }, WORDING.flashRepeats, again and "again" or "once", function(k)
            local v = color and { color[1], color[2], color[3] } or {}
            if k == "again" then v.again = true end
            value(next(v) and v or nil)
        end)
    elseif key == "design" then
        local design = Grammar.FlarePicks(line.value)
        return menu(L.FLARE_DESIGNS, WORDING.flareDesigns, design, function(k) field("design", k, L.FLARE_DESIGN) end)
    elseif key == "anim" then
        local _, anim = Grammar.FlarePicks(line.value)
        return menu(L.FlareAnims(), WORDING.flareAnims, anim, function(k) field("anim", k, L.FLARE_ANIM) end)
    elseif key == "flareSound" then
        local _, _, sound = Grammar.FlarePicks(line.value)
        local sv, sk = sounds()
        local keys, values = { Drawer.FLARE_SOUND }, { [Drawer.FLARE_SOUND] = WORDING.flareSound }
        for _, k in ipairs(sk) do
            keys[#keys + 1] = k
            values[k] = sv[k]
        end
        return menu(keys, values, sound or Drawer.FLARE_SOUND, function(k)
            if k ~= Drawer.FLARE_SOUND then Bridge.PreviewAlert(k) end
            field("sound", k, Drawer.FLARE_SOUND)
        end, function(k)
            if k ~= Drawer.FLARE_SOUND then Bridge.HoverAlert(k) end
        end)
    elseif key == "sound" then
        local values, keys = sounds()
        return menu(keys, values, line.value, function(k)
            Bridge.PreviewAlert(k)
            value(k)
        end, Bridge.HoverAlert)
    elseif key == "color" and valued == "fill" then
        local _, _, _, color = Grammar.FillPicks(line.value, kind, line)
        local shift = color == L.FILL_SHIFT
        piece.onClear = color ~= nil and function() field("color", nil, nil) end or nil
        return menu({ "accent", "pick", "shift" }, Drawer.COLOR_WORDS,
            (color == nil and "accent") or (shift and "shift") or nil, function(k)
                if k == "accent" then return field("color", nil, nil) end
                if k == "shift" then return field("color", L.FILL_SHIFT, nil) end
                local start = (not shift and color) or { API.Accent() }
                Bridge.PickColor({ start[1], start[2], start[3] }, function(c) field("color", { c[1], c[2], c[3] }, nil) end)
            end)
    elseif key == "color" and valued == "flash" then
        local color, again = Grammar.FlashPicks(line.value)
        local function set(c)
            local v = c and { c[1], c[2], c[3] } or {}
            if again then v.again = true end
            value(next(v) and v or nil)
        end
        piece.onClear = color ~= nil and function() set(nil) end or nil
        return menu({ "accent", "pick" }, Drawer.COLOR_WORDS, color == nil and "accent" or nil, function(k)
            if k == "accent" then return set(nil) end
            local start = color or { API.Accent() }
            Bridge.PickColor({ start[1], start[2], start[3] }, set)
        end)
    elseif key == "color" and a == "numbers" then
        -- With none picked the numbers keep Daylight UI's own color.
        local daylight = Bridge.LookDefault("lowColor")
        piece.onClear = line.value ~= nil and function() value(nil) end or nil
        return menu({ "default", "pick" }, Drawer.COLOR_WORDS, line.value == nil and "default" or nil, function(k)
            if k == "default" then return value(nil) end
            local start = line.value or daylight or { API.Accent() }
            Bridge.PickColor({ start[1], start[2], start[3] }, function(c) value({ c[1], c[2], c[3] }) end)
        end)
    elseif key == "color" and a == "glow" and Bridge.GlowPairs() then
        -- A glow's color: the accent, one pick, or a gradient between two picks. A
        -- gradient's two ends show in the menu in their own colors.
        local pair = Bridge.IsPair(line.value) and line.value or nil
        piece.onClear = line.value ~= nil and function() value(nil) end or nil
        local keys, words = { "accent", "pick", "gradient" }, {}
        for k, w in pairs(Drawer.COLOR_WORDS) do words[k] = w end
        if pair then
            keys[#keys + 1], keys[#keys + 2] = "lo", "hi"
            words.lo = Bridge.PairText({ lo = pair.lo, hi = pair.lo }, WORDING.gradientFrom)
            words.hi = Bridge.PairText({ lo = pair.hi, hi = pair.hi }, WORDING.gradientTo)
        end
        local now = (line.value == nil and "accent") or (pair and "gradient") or nil
        return menu(keys, words, now, function(k)
            if k == "accent" then return value(nil) end
            if k == "gradient" then return value(pair and Bridge.CopyPair(pair) or Bridge.StartPair()) end
            if k == "lo" or k == "hi" then
                local start = pair[k]
                return Bridge.PickColor({ start[1], start[2], start[3] }, function(c)
                    local v = Bridge.CopyPair(pair)
                    v[k] = { c[1], c[2], c[3] }
                    value(v)
                end)
            end
            local start = (not pair and line.value) or { API.Accent() }
            Bridge.PickColor({ start[1], start[2], start[3] }, function(c) value({ c[1], c[2], c[3] }) end)
        end)
    elseif key == "color" then
        -- The sweep's color keeps an alpha, as the card's Highlight color does.
        local alpha = a == "tint"
        piece.onClear = line.value ~= nil and function() value(nil) end or nil
        return menu({ "accent", "pick" }, Drawer.COLOR_WORDS, line.value == nil and "accent" or nil, function(k)
            if k == "accent" then return value(nil) end
            local start = line.value or { API.Accent() }
            Bridge.PickColor({ start[1], start[2], start[3], alpha and start[4] or nil }, function(c)
                value({ c[1], c[2], c[3], alpha and c[4] or nil })
            end, alpha)
        end)
    end
    return piece
end

-- The line in row whose action is a.
local function lineOf(rules, row, a)
    for _, x in ipairs(row) do
        if rules.lines[x].action == a then return x end
    end
    return row[1]
end

-- "+ and" at a line's end: its panel's two tabs, the conditions the line may take
-- next and the actions that may join it. On a line with no action yet, the action
-- tab picks its first. nil while it can take neither.
local function andLink(kind, rules, row, lines)
    local first = lines[1]
    local blankAction = first.action == nil
    local ck = Grammar.ClauseRoot(first, kind)
    local clauses = (ck or blankAction) and type(first.clauses) == "table" and first.clauses or {}
    local ckeys, crefused = {}, {}
    if blankAction or (ck and Grammar.RowTakesClauses(lines, kind)) then
        ckeys, crefused = rowClauseChoices(kind, lines, #clauses + 1)
    end
    local akeys, arefused = Grammar.LineActions(kind, lines, rules.lines)
    for _, r in ipairs(arefused) do r.words = Grammar.ActionWords(first.moment, r.action) end
    local hasC, hasA = #ckeys + #crefused > 0, #akeys + #arefused > 0
    if not (hasC or hasA) then return nil end
    local id = "line:" .. rowId(row) .. ":and"
    local def = { kind = "and", tabs = {
        condition = { word = "condition", keys = ckeys, refused = crefused, off = not hasC,
            onPick = function(k)
                edit(function(r) eachOf(r, row, function(l) setClause(l, #clauses + 1, k) end) end)
            end },
        action = { word = "action", keys = akeys, refused = arefused, moment = first.moment, off = not hasA,
            onPick = function(k)
                if not blankAction then return addAction(first, k) end
                edit(function(r) retarget(r.lines[row[1]], r.lines[row[1]].moment, k, kind) end)
            end },
    } }
    -- It opens on a condition while there is one to add; a redraw keeps the tab.
    def.tab = ((#ckeys > 0 or not hasA) and hasC) and "condition" or "action"
    if slot and slot.id == id and slot.tab then def.tab = slot.tab end
    def.onPick = function(k) def.tabs[def.tab].onPick(k) end
    local p = word(WORDING.addAnd, id, def, false, "LABEL")
    p.kind = "value"
    return p
end

-- The quiet row under every line: its Options picks, "label: value", then "+ and".
-- A line not finished yet has no picks, so its row may hold "+ and" alone.
local function optionsRow(s, kind, rules, row)
    local lines = rowLines(rules, row)
    local opts = Grammar.RowOptions(lines, kind, rules.style or Bridge.Option({}, "glowStyle"))
    -- The spell's one opacity shows on its first fade line's row.
    local fadeAt, has = nil, false
    for x, l in ipairs(rules.lines) do
        if not fadeAt and l.action == "fade" then fadeAt = x end
    end
    for _, o in ipairs(opts) do has = has or o.key == "fade" end
    for _, x in ipairs(row) do
        if x == fadeAt and not has then
            opts[#opts + 1] = { key = "fade", label = WORDING.options.fade, value = opacityOf(rules) .. "%", action = "fade" }
        end
    end
    local pieces = {}
    for n, o in ipairs(opts) do
        if n > 1 then pieces[#pieces + 1] = { text = WORDING.optionsGap, size = "small", color = "LABEL" } end
        pieces[#pieces + 1] = { text = o.label .. ": ", size = "small", color = "LABEL" }
        local p, hint = optionWord(o, o.action and lineOf(rules, row, o.action) or row[1], kind, rules, row)
        pieces[#pieces + 1] = p
        if hint then
            pieces[#pieces + 1] = { text = " " .. hint, size = "small", color = typed.bad and "BAD" or "LABEL" }
        end
    end
    local plus = andLink(kind, rules, row, lines)
    if plus then pieces[#pieces + 1] = plus end
    if #pieces == 0 then return end
    local b = words(s, pieces)
    b.options, b.lines = rowId(row), row
    return b
end

local function sentence(s, kind, rules, row)
    local moments, actions, any = wordsFor(kind)
    local lines = rowLines(rules, row)
    local line = lines[1]
    local finished = line.moment ~= nil and line.action ~= nil
    local off = finished and not Grammar.Fits(kind, line.moment, line.action) and "OFF" or nil
    local id = "line:" .. rowId(row) .. ":"
    -- Daylight UI's own ready glow and sound take "and" too (Grammar.ClauseRoot).
    local ck = Grammar.ClauseRoot(line, kind)
    local C = ns.Conditions
    -- The moment's condition takes its number before an action is picked.
    local mk = ck or Grammar.MomentCondition(line.moment)
    local mu = mk and C.UnitFits(mk, line.unit) and line.unit or nil
    local phrase, joint = Grammar.MomentWords(line.moment, mk and C.Get(mk).param and Grammar.NUMBER_MARK, kind, mu)
    local pieces = {}
    local momentDef = {
        kind = "moment", keys = moments, values = momentNames(kind), current = line.moment,
        onPick = function(m)
            -- Each action stays while it fits the new moment; a blank stays blank.
            edit(function(r) retargetRow(r, row, m, kind, actions) end)
        end,
        clear = function() edit(function(r) eachOf(r, row, function(l) retarget(l, nil, l.action, kind) end) end) end }
    local nWord = mk and C.Get(mk).param and numberWord(id .. "n", mk, line.n, mu,
        function(r, fn) eachOf(r, row, fn) end, off)
    for _, p in ipairs(withNumber(phrase, nWord, function(text)
        return word(text, id .. "moment", momentDef, line.moment ~= nil, off or "when")
    end, off or "when")) do pieces[#pieces + 1] = p end
    -- "and" clauses, each its own word with its number. Each goes on every action's
    -- line; a line with no action yet holds them for its first.
    local clauses = (ck or line.action == nil) and type(line.clauses) == "table" and line.clauses or {}
    for j, cl in ipairs(clauses) do
        local keys, refused = rowClauseChoices(kind, lines, j)
        keys[#keys + 1] = Drawer.DROP
        local def = { kind = "clause", keys = keys, values = clauseNames(kind), current = cl.cond, refused = refused,
            onPick = function(k)
                edit(function(r)
                    eachOf(r, row, function(l)
                        if k == Drawer.DROP then dropClause(l, j) else setClause(l, j, k) end
                    end)
                end)
            end,
            clear = function() edit(function(r) eachOf(r, row, function(l) dropClause(l, j) end) end) end }
        local c = C.Get(cl.cond)
        local cu = c and C.UnitFits(cl.cond, cl.unit) and cl.unit or nil
        local w = c and c.param and numberWord(id .. "cn" .. j, cl.cond, cl.n, cu,
            function(r, fn) eachOf(r, row, function(l) fn(l.clauses[j]) end) end, off)
        pieces[#pieces + 1] = { text = " " .. WORDING.andWord .. " ", color = "LABEL" }
        local said = Grammar.ClauseWords(cl.cond, c and Grammar.NUMBER_MARK, kind, cu)
        for _, p in ipairs(withNumber(said, w, function(text)
            return word(text, id .. "clause" .. j, def, true, off or "when")
        end, off or "when")) do pieces[#pieces + 1] = p end
    end
    pieces[#pieces + 1] = { text = joint, color = "LABEL" }
    -- Each action: "A", "A and B", "A, B, and C".
    for p, x in ipairs(row) do
        local i, line = x, rules.lines[x]
        local id = "line:" .. i .. ":"
        if p > 1 then
            local sep = #row == 2 and " " .. WORDING.andWord .. " "
                or (p == #row and ", " .. WORDING.andWord .. " " or ", ")
            pieces[#pieces + 1] = { text = sep, color = "LABEL" }
        end
        -- The actions this one may become: any fitting the moment alone, else those that
        -- can stand with the line's other actions.
        local keys, refused = line.moment and actions[line.moment] or any, nil
        if #row > 1 then
            local others, rest = {}, {}
            for _, y in ipairs(row) do
                if y ~= x then others[#others + 1] = rules.lines[y] end
            end
            for _, l in ipairs(rules.lines) do
                if l ~= line then rest[#rest + 1] = l end
            end
            local can
            can, refused = Grammar.LineActions(kind, others, rest)
            keys = { line.action }
            for _, a in ipairs(can) do keys[#keys + 1] = a end
            for _, r in ipairs(refused) do r.words = Grammar.ActionWords(line.moment, r.action) end
        elseif line.action == nil and #clauses > 0 then
            -- A blank on a line with clauses offers the actions that take them.
            local rest = {}
            for _, l in ipairs(rules.lines) do
                if l ~= line then rest[#rest + 1] = l end
            end
            keys, refused = Grammar.LineActions(kind, { line }, rest)
            for _, r in ipairs(refused) do r.words = Grammar.ActionWords(line.moment, r.action) end
        end
        pieces[#pieces + 1] = word(line.action and Grammar.ActionWords(line.moment, line.action) or WORDING.chooseWhat,
            id .. "action", {
            kind = "action", keys = keys, values = Grammar.ActionNames(line.moment), refused = refused,
            current = line.action, moment = line.moment,
            onPick = function(a) edit(function(r) retarget(r.lines[i], r.lines[i].moment, a, kind) end) end,
            -- One of several actions goes; a line's only action goes back to its blank.
            clear = function()
                edit(function(r)
                    if #row > 1 then
                        table.remove(r.lines, i)
                    else
                        retarget(r.lines[i], r.lines[i].moment, nil, kind)
                    end
                end)
            end },
            line.action ~= nil, off or "act")
        local valued = line.moment ~= nil and line.action ~= nil and Grammar.ValueKind(line.moment, line.action) or nil
        if valued == "fill" then
            -- What it fills with stays in the sentence: "fill with remaining time".
            local L = ns.Looks
            local source = Grammar.FillPicks(line.value, kind, line)
            local sourceKeys, refused = Grammar.FillSources(kind, line)
            local sourceValues = {}
            for _, k in ipairs(L.FILL_SOURCES) do sourceValues[k] = Grammar.FillSourceWords(k, kind) end
            for _, r in ipairs(refused) do r.words, r.action = sourceValues[r.key], r.key end
            local own = sourceKeys[1] or L.FILL_SOURCE
            pieces[#pieces + 1] = { text = " " }
            pieces[#pieces + 1] = word(sourceValues[source] or tostring(source), id .. "fillSource", {
                kind = "fillSource", keys = sourceKeys, values = sourceValues, current = source, refused = refused,
                onPick = function(k)
                    edit(function(r)
                        local v = {}
                        for f, y in pairs(type(r.lines[i].value) == "table" and r.lines[i].value or {}) do v[f] = y end
                        if k == own then v.source = nil else v.source = k end
                        r.lines[i].value = next(v) and v or nil
                    end)
                end }, true, off or "VALUE")
        elseif line.action == "numbers" then
            -- The numbers' seconds stay in the sentence: "for the last 3 seconds".
            local at = line.at or Bridge.LookDefault("lowAt")
            local keys, values = {}, {}
            for n = 1, 10 do
                keys[n] = n
                values[n] = Grammar.Seconds(n)
            end
            pieces[#pieces + 1] = { text = " " .. WORDING.lastSeconds .. " ", color = "LABEL" }
            pieces[#pieces + 1] = word(Grammar.Seconds(at), id .. "seconds", {
                kind = "seconds", keys = keys, values = values, current = at,
                onPick = function(n) edit(function(r) r.lines[i].at = n end) end }, true, off or "VALUE")
        end
    end
    pieces[#pieces + 1] = { text = ".", color = "LABEL" }
    local b = words(s, pieces, { onRemove = function() edit(function(r) removeLines(r, row) end) end })
    b.line, b.lines = rowId(row), row
    optionsRow(s, kind, rules, row)
    -- A look Daylight UI keeps away now: a one-shot look while its motion is off, a
    -- flare while Proc Alerts is off. Each once.
    local noted = {}
    for _, l in ipairs(lines) do
        local lk = finished and Grammar.ClauseRoot(l, kind)
        local act = lk and l.action and ns.Conditions.Get(lk).actions[l.action]
        local e = act and ns.Conditions.Effect(act.effect)
        local why = e and e.offNote and e.offNote()
        if why and not noted[why] then
            noted[why] = true
            local n = words(s, { { text = WORDING[why], size = "small", color = "LABEL" } })
            n[why] = rowId(row)
        end
    end
    return b
end

-- What it shows, for a piece the card's What it shows row takes: one sentence,
-- always there, as the card's row is. A pick drops the lines that no longer fit,
-- as the card clears Buff missing (CdmCard.lua:378-383).
local function showsLine(s, kind, rules)
    if not Grammar.TakesShows(kind) then return end
    local now = rules.shows or kind.showing
    local values = {}
    for _, k in ipairs(Grammar.SHOWS) do values[k] = upper(Grammar.ShowsPhrase(k, kind)) end
    local b = words(s, {
        word(values[now] or tostring(now), "shows", { kind = "shows", keys = Grammar.ShowsChoices(kind), values = values,
            current = now, onPick = function(v)
                edit(function(r)
                    r.shows = v
                    local after = Draft.Kind(shown, v)
                    local keep = {}
                    for _, l in ipairs(r.lines) do
                        if l.moment == nil or l.action == nil or Grammar.Fits(after, l.moment, l.action) then
                            keep[#keep + 1] = l
                        end
                    end
                    r.lines = keep
                    local forms = {}
                    for _, f in ipairs(r.forms or {}) do
                        for _, x in ipairs(after.forms or {}) do
                            if x == f then forms[#forms + 1] = f end
                        end
                    end
                    r.forms = forms
                end)
            end }, true),
        { text = "." },
    })
    b.shows = true
end

-- Group words as strip keys: each on word, and "where" by its value.
local GROUP_KEYS, GROUP_VALUES = {}, {}
for _, w in ipairs(Grammar.GROUP) do
    if w == "where" then
        for _, x in ipairs(Grammar.WHERE) do
            local k = "where:" .. x
            GROUP_KEYS[#GROUP_KEYS + 1] = k
            GROUP_VALUES[k] = Grammar.GroupWords("where", x)
        end
    else
        GROUP_KEYS[#GROUP_KEYS + 1] = w
        GROUP_VALUES[w] = Grammar.GroupWords(w, true)
    end
end

local function setGroup(r, k, v)
    r.group = r.group or {}
    local where = k:match("^where:(.+)$")
    if where then r.group.where = v and where or nil else r.group[k] = v or nil end
end

-- A group word's color (Grammar.GROUP_COLOR) after its words: "in [Daylight's color]",
-- the pick in its own color. Daylight's color is the card's default; a pick keeps
-- its opacity, as the card's Color does.
local function groupColor(k, v)
    if not Grammar.GROUP_COLOR[k] then return nil end
    local id = "group:" .. k .. ":color"
    drawn[id] = true
    local picked = type(v) == "table" and v or nil
    local piece = { kind = "value", id = id, word = "color",
        text = picked and Grammar.Hex(picked) or WORDING.daylightColor, color = picked }
    local function set(c) edit(function(r) setGroup(r, k, c or true) end) end
    piece.onClear = picked and function() set(nil) end or nil
    piece.onClick = function()
        openMenu(id, { "default", "pick" }, Drawer.COLOR_WORDS, picked == nil and "default" or nil, function(x)
            if x == "default" then return set(nil) end
            local start = picked or Bridge.ChainDefault(Grammar.GROUP_COLOR[k])
            Bridge.PickColor({ start[1], start[2], start[3], start[4] }, function(c)
                set({ c[1], c[2], c[3], c[4] })
            end, true)
        end)
    end
    return piece
end

-- The group keys set on rules, in order.
local function groupSet(rules)
    local out, group = {}, rules.group or {}
    for _, k in ipairs(GROUP_KEYS) do
        local where = k:match("^where:(.+)$")
        if (where and group.where == where) or (not where and group[k]) then out[#out + 1] = k end
    end
    return out
end

-- A faint line (Daylight UI's rule) between the spell's lines and its group section.
local function makeRule(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.line = Bridge.Rule(b)
    b.line:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.line:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    return b
end

local function groupRule(s)
    local b = s:Piece("rule", makeRule, 1, pad())
    b.divider = true
    return b
end

-- Over the group words: every spell they apply to.
local function groupHead(s)
    groupRule(s)
    local names = Draft.GroupNames(shown)
    local text = #names > 1 and WORDING.wholeGroup:format(table.concat(names, ", ")) or WORDING.thisSpell
    words(s, { { text = text, size = "small", color = "LABEL" } }, { gap = pad() }).groupHead = true
end

-- Group words show only when set, one sentence each, under their heading.
local function groupLines(s, rules)
    local set = groupSet(rules)
    if #set > 0 then groupHead(s) end
    local taken, whereSet = {}, false
    for _, y in ipairs(set) do
        taken[y] = true
        whereSet = whereSet or y:find("^where:") ~= nil
    end
    for _, k in ipairs(set) do
        -- Its own word and every word not set yet, in their order. "where" takes one
        -- value, so its other value is offered only in its own panel.
        local keys = {}
        local isWhere = k:find("^where:") ~= nil
        for _, x in ipairs(GROUP_KEYS) do
            if x == k or (not taken[x] and (not x:find("^where:") or isWhere or not whereSet)) then
                keys[#keys + 1] = x
            end
        end
        local pieces = {
            word(upper(GROUP_VALUES[k]), "group:" .. k, { kind = "group", keys = keys, values = GROUP_VALUES,
                current = k, follow = function(x) return "group:" .. x end, onPick = function(x)
                    edit(function(r)
                        setGroup(r, k, false)
                        setGroup(r, x, true)
                    end)
                end,
                clear = function() edit(function(r) setGroup(r, k, false) end) end }, true),
        }
        local color = groupColor(k, (rules.group or {})[k])
        if color then
            pieces[#pieces + 1] = { text = " " .. WORDING.groupColor .. " " }
            pieces[#pieces + 1] = color
        end
        pieces[#pieces + 1] = { text = "." }
        local b = words(s, pieces, { onRemove = function() edit(function(r) setGroup(r, k, false) end) end })
        b.group = k
    end
end

-- The forms it hides in, one sentence each: "Hide it while I'm in [Bear Form]."
local function formNames()
    local names = {}
    for _, e in ipairs((Bridge.Forms() or {})[Bridge.MyClass() or ""] or {}) do names[e.key] = e.name or e.key end
    return names
end

local function formLines(s, kind, rules)
    if not (kind.forms and #kind.forms > 0) then return end
    local names = formNames()
    local chosen = {}
    for _, k in ipairs(rules.forms or {}) do chosen[k] = true end
    for _, k in ipairs(rules.forms or {}) do
        local keys = { k }
        for _, x in ipairs(kind.forms) do
            if not chosen[x] then keys[#keys + 1] = x end
        end
        local b = words(s, {
            { text = upper(Grammar.FormWords("")) },
            word(names[k] or k, "form:" .. k, { kind = "form", keys = keys, values = names, current = k,
                follow = function(x) return "form:" .. x end, onPick = function(x)
                    edit(function(r)
                        for j, y in ipairs(r.forms) do
                            if y == k then r.forms[j] = x; break end
                        end
                    end)
                end,
                clear = function()
                    edit(function(r)
                        for j, y in ipairs(r.forms) do
                            if y == k then table.remove(r.forms, j); break end
                        end
                    end)
                end }, true),
            { text = "." },
        }, { onRemove = function()
            edit(function(r)
                for j, y in ipairs(r.forms) do
                    if y == k then table.remove(r.forms, j); break end
                end
            end)
        end })
        b.form = k
    end
end

-- An add button's panel, built on every draw. The open one takes the fresh choices, so
-- what was just added is gone from it, and it stays open for the next pick.
local function adder(id, def)
    def.writes, def.stays = true, true
    drawn[id] = true
    if slot and slot.id == id then
        slot = def
        def.id, def.heading = id, Drawer.HEADINGS[def.kind] or ""
    end
    return def
end

-- The button row under the lines: Add a line, Recipes, •••, Daylight UI's buttons.
local BUTTONS = { "line", "recipe", "more" }
local BUTTON_TEXT = { line = Drawer.ADD_LINE, recipe = Drawer.ADD_RECIPE, more = Drawer.MORE }
-- Daylight UI's own button height (Options/Widgets.lua W.Button).
local BUTTON_H = 24

local function makeButtons(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.btn = {}
    for _, word in ipairs(BUTTONS) do
        local btn = API.Button(b, BUTTON_TEXT[word], BUTTON_H)
        btn.FitWidth()
        btn.piece = { kind = "add", word = word, text = BUTTON_TEXT[word] }
        btn:SetScript("OnClick", function()
            lift()
            if btn.piece.onClick then btn.piece.onClick() end
        end)
        b.btn[word] = btn
    end
    API.MainButton(b.btn.line, true)
    return b
end

-- Draws the button row. onClick[word] is each shown button's click; a word without
-- one hides its button.
local function buttonRow(s, onClick)
    local any = false
    for _, word in ipairs(BUTTONS) do any = any or onClick[word] ~= nil end
    if not any then return end
    local b = s:Piece("buttons", makeButtons, BUTTON_H, pad())
    b.tokens = {}
    local prev
    for _, word in ipairs(BUTTONS) do
        local btn = b.btn[word]
        btn:ClearAllPoints()
        if onClick[word] then
            btn.piece.onClick = onClick[word]
            if prev then btn:SetPoint("LEFT", prev, "RIGHT", pad(), 0)
            else btn:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0) end
            btn:Show()
            b.tokens[#b.tokens + 1] = btn
            prev = btn
        else
            btn.piece.onClick = nil
            btn:Hide()
        end
    end
    local more = b.btn.more
    anchors["recipe:+"], anchors["group:+"], anchors["form:+"], anchors.more = b.btn.recipe, more, more, more
    b.adds = true
    return b
end

-- Copy report: Daylight UI's copy box with the bug report in it, while this Daylight
-- UI has the box, and never in a fight.
local function copyReport()
    if InCombatLockdown() then return end
    Bridge.ShowText(WORDING.copyReportTitle, WORDING.copyReportHint, ns.Report.Build())
end

-- ••• opens Daylight UI's menu of rare actions, those that apply.
local function moreClick(choices)
    if #choices.keys == 0 then return nil end
    return function()
        openMenu("more", choices.keys, choices.values, nil, function(k) choices.onPick[k]() end)
    end
end

-- The rare actions behind •••: { keys, values, onPick }.
local function rareActions()
    local c = { keys = {}, values = {}, onPick = {} }
    local function add(k, text, fn)
        c.keys[#c.keys + 1] = k
        c.values[k], c.onPick[k] = text, fn
    end
    return c, add
end

-- The buttons for the shown spell: Add a line, Recipes, ••• (a rule for its whole
-- group, hide it in a form, copy report).
local function addLinks(s, kind, rules)
    local onClick = {}
    local rare, addRare = rareActions()
    local n = #rules.lines + 1
    onClick.line = function()
        pending[#pending + 1] = {}
        openNext = "line:" .. n .. ":moment"
        slot = nil
        Drawer.Refresh()
    end
    local set = groupSet(rules)
    local free = {}
    for _, k in ipairs(GROUP_KEYS) do
        local taken = false
        for _, y in ipairs(set) do
            taken = taken or y == k or (y:find("^where:") and k:find("^where:"))
        end
        if not taken then free[#free + 1] = k end
    end
    if #free > 0 then
        local def = adder("group:+", { kind = "group", keys = free, values = GROUP_VALUES,
            onPick = function(k) edit(function(r) setGroup(r, k, true) end) end })
        addRare("group", Drawer.ADD_GROUP, function() Drawer.Choose("group:+", def) end)
    end
    local recipes = Grammar.Recipes(kind)
    if #recipes > 0 then
        local def = adder("recipe:+", { kind = "recipe", keys = recipes, values = WORDING.recipes,
            onPick = function(k) edit(function(r) Grammar.ApplyRecipe(r, k) end) end })
        onClick.recipe = function() Drawer.Choose("recipe:+", def) end
    end
    if kind.forms and #kind.forms > 0 then
        local chosen, rest = {}, {}
        for _, k in ipairs(rules.forms or {}) do chosen[k] = true end
        for _, k in ipairs(kind.forms) do
            if not chosen[k] then rest[#rest + 1] = k end
        end
        if #rest > 0 then
            local def = adder("form:+", { kind = "form", keys = rest, values = formNames(),
                onPick = function(k)
                    edit(function(r)
                        r.forms = r.forms or {}
                        r.forms[#r.forms + 1] = k
                    end)
                end })
            addRare("form", Drawer.ADD_FORM, function() Drawer.Choose("form:+", def) end)
        end
    end
    if Bridge.CanShowText() then addRare("report", Drawer.COPY_REPORT, copyReport) end
    if ns.Settings and ns.Settings.CanOpen() then
        addRare("settings", Drawer.OPEN_SETTINGS, function() ns.Settings.Open() end)
    end
    onClick.more = moreClick(rare)
    buttonRow(s, onClick)
end

-- ---------------------------------------------------------------------
-- The choice panel, for a moment, condition or action word
-- ---------------------------------------------------------------------

-- A pick in the panel: the same write as the word's strip chip. The panel closes,
-- but an add button's stays open for the next pick, and a group or form word's
-- follows the word it picked.
local function panelPick(def, k)
    if slot ~= def then return end
    if not (def.stays or def.follow) then slot = nil end
    def.picked = k
    def.onPick(k)
end

-- "+ and"'s tabs, in order.
local AND_TABS = { "condition", "action" }

-- Opens the panel under the open word, or hides it while no panel word is open.
-- "+ and" shows its picked tab's choices under its two tabs.
local function showPanel()
    local word = slot and Drawer.PANEL[slot.kind]
    local anchor = word and anchors[slot.id]
    if not (anchor and anchor:IsVisible()) then return Panel.Hide() end
    local def = slot
    local src, tabs = def, nil
    if def.tabs then
        src = def.tabs[def.tab]
        word = src.word
        tabs = {}
        for i, k in ipairs(AND_TABS) do tabs[i] = { key = k, text = WORDING.andTabs[k], off = def.tabs[k].off } end
    end
    local keys, foot = {}, {}
    for _, k in ipairs(src.keys) do
        if k == Drawer.DROP then foot[#foot + 1] = k else keys[#keys + 1] = k end
    end
    local notes = {}
    local refusedHere = src.refused or {}
    if tabs and #keys == 0 and #foot == 0 and #refusedHere > 0 then

        -- Nothing to pick: one plain sentence, then one note per reason.
        notes[1] = { text = WORDING.nothingJoins, key = "nothing" }
        local order, byWhy = {}, {}
        for _, r in ipairs(refusedHere) do
            if not byWhy[r.why] then
                byWhy[r.why] = { key = r.cond or r.action }
                order[#order + 1] = r.why
            end
            local g = byWhy[r.why]
            g[#g + 1] = r.words or Grammar.ClauseWords(r.cond)
        end
        for _, why in ipairs(order) do
            local g = byWhy[why]
            local said = g[1]
            for i = 2, #g do said = said .. (i == #g and WORDING.neverLast or WORDING.neverJoin) .. g[i] end
            notes[#notes + 1] = { text = WORDING.neverPart:format(said, why), key = g.key }
        end
    else
        for _, r in ipairs(refusedHere) do
            notes[#notes + 1] = { text = WORDING.neverPart:format(r.words or Grammar.ClauseWords(r.cond), r.why),
                key = r.cond or r.action }
        end
    end
    local names, title = { [Drawer.DROP] = WORDING.dropClause }, nil
    if OWN_NAMES[def.kind] then
        for _, k in ipairs(keys) do names[k] = upper(def.values[k] or tostring(k)) end
        title = WORDING.groups[def.kind]
    end
    -- A group word applies to every spell in the group: the note names the others.
    local shared = def.kind == "group" and Draft.GroupNote(shown)
    if shared then table.insert(notes, 1, { text = shared, key = "shared" }) end
    Panel.Show(anchor, d, { id = def.id, word = word, keys = keys, current = src.current, kind = Grammar.Kind(shown),
        moment = src.moment, names = names, title = title, foot = foot, notes = notes,
        tabs = tabs, tab = def.tab,
        onTab = function(k)
            if slot ~= def then return end
            def.tab = k
            showPanel()
        end,
        onPick = function(k) panelPick(def, k) end,
        onDismiss = function()
            if slot ~= def then return end
            slot = nil
            Drawer.Refresh()
        end })
end

-- ---------------------------------------------------------------------
-- The body
-- ---------------------------------------------------------------------

-- The spell's icon and name.
local function makeSpell(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
    Bridge.CropIcon(b.icon)
    b.name = API.Text(b, "head", "LEFT")
    b.name:SetPoint("LEFT", b.icon, "RIGHT", pad(), 0)
    b.name:SetWordWrap(false)
    return b
end

local function spellHead(s, key)
    local name = Bridge.SpellName(key) or tostring(key)
    local _, h = measure(name, "head")
    local b = s:Piece("spell", makeSpell, h, pad())
    b.icon:SetTexture(Bridge.SpellTexture(key))
    b.icon:SetSize(h, h)
    b.name:SetText(name)
    paint(b.name, "VALUE")
    b.key = key
    return b
end

local function spellBody(s, key)
    spellHead(s, key)
    local kind = Grammar.Kind(key)
    local rules, first, last = current()
    showsLine(s, kind, rules)
    local fallOffNoted, buttonNoted = false, false
    for _, row in ipairs(Grammar.Rows(rules.lines, kind)) do
        sentence(s, kind, rules, row)
        local i, line = rowId(row), rules.lines[row[1]]
        local lines = rowLines(rules, row)
        local function any(fn)
            for _, l in ipairs(lines) do
                local v = fn(l)
                if v then return v end
            end
        end
        -- Daylight UI's own Gray out line while EZ-CDM owns the gray (Gray.lua).
        local owned = any(function(l) return Grammar.GrayOwnedNote(l, rules.lines) end)
        if owned then
            words(s, { { text = owned, size = "small", color = "LABEL" } }).grayOwned = i
        end
        -- A line its piece can't show, why, and the fixes. A spell button's note shows once.
        local hidden = any(function(l) return Grammar.HiddenNote(kind, l) end)
        if hidden and not (hidden.code == "button" and buttonNoted) then
            buttonNoted = buttonNoted or hidden.code == "button"
            local bits = { { text = hidden.text, size = "small", color = "LABEL" } }
            for _, fix in ipairs(hidden.fixes) do
                bits[#bits + 1] = { text = " ", size = "small" }
                if fix == "shows" then
                    bits[#bits + 1] = { kind = "add", text = Grammar.FixText(fix, kind), onClick = function()
                        edit(function(r) r.shows = "cooldown" end)
                    end }
                else
                    bits[#bits + 1] = { kind = "add", text = Grammar.FixText(fix, kind), onClick = function()
                        edit(function(r)
                            eachOf(r, row, function(l)
                                l.clauses = l.clauses or {}
                                l.clauses[#l.clauses + 1] = { cond = "noBuff" }
                            end)
                        end)
                    end }
                end
            end
            words(s, bits).hidden = i
        end
        -- What the fall-off moment can't know, once, under its first line.
        if line.moment == "recast" and not fallOffNoted then
            fallOffNoted = true
            for _, n in ipairs(Grammar.FallOffNotes(kind, rules.lines)) do
                words(s, { { text = n.text, size = "small", color = "LABEL" } }).fallOff = n.code
            end
        end
        -- Daylight UI does every action on the line anyway.
        local default = true
        for _, x in ipairs(row) do default = default and x >= first and x <= last end
        if default then
            words(s, { { text = WORDING.default, size = "small", color = "LABEL" } }).default = i
        end
        -- EZ-CDM draws this glow itself (Effects), so it shows in a fight too.
        local upGlow = any(function(l) return l.moment == "up" and l.action == "glow" end)
        if upGlow and Effects.Drawn(key) and Effects.Get(key) ~= nil then
            words(s, { { text = WORDING.ezGlow, size = "small", color = "LABEL" } }).ezGlow = i
            if Effects.Pending(key) then
                words(s, { { text = WORDING.ezGlowReload, size = "small", color = "LABEL" } }).ezReload = i
            end
        end
    end
    -- A proc EZ-CDM draws has no fall-off moment, and this says why.
    if kind.proc then
        words(s, { { text = WORDING.fallOff.hidden, size = "small", color = "LABEL" } }).fallOff = "hidden"
    end
    -- Proc Alerts lists this piece's proc, so it flares there.
    local procNote = Grammar.ProcAlertNote(kind)
    if procNote then words(s, { { text = procNote, size = "small", color = "LABEL" } }).procNote = true end
    groupLines(s, rules)
    formLines(s, kind, rules)
    addLinks(s, kind, rules)
    for _, note in ipairs(Grammar.Notes(rules)) do
        words(s, { { text = note.text, size = "small", color = "LABEL" } }).note = true
    end
    for _, text in ipairs(notices) do
        words(s, { { text = text, size = "small", color = "LABEL" } }).notice = true
    end
    if refused then
        words(s, { { text = refused.text, size = "small", color = "BAD" } }).refusal = true
        for _, n in ipairs(refused.notes) do
            words(s, { { text = n, size = "small", color = "WARN" } }).refusal = true
        end
    end
end

-- whole draws the spell; without the fold tab a header row folds it.
local function fillBody(whole)
    local s = parts.bodyStack
    s:Begin()
    if not tab then
        s:Row({ id = "ez:head", text = Drawer.HEAD, chevron = whole and "open" or "closed",
            onClick = function()
                lift()
                Drawer.SetExpanded(not Drawer.Expanded())
            end })
    end
    if whole then
        if shown == nil then
            s:Text(Drawer.EMPTY, { gap = tab and 0 or pad() })
        else
            spellBody(s, shown)
        end
    end
    s:End()
    return s.height or 0
end

-- ---------------------------------------------------------------------
-- Following the editor
-- ---------------------------------------------------------------------

-- Draws the drawer for the piece picked in the editor.
function Drawer.Refresh()
    if not (on and d) then return end
    if not Bridge.EditorOpen() then return Drawer.Detach() end
    -- A + waiting for a spell: Daylight UI's card steps aside, and so does the drawer.
    if Bridge.EditorAttach() then
        waiting = true
        Panel.Hide()
        clip:Hide()
        if tab then tab:Hide() end
        return
    end
    if waiting then
        waiting = nil
        for _, f in ipairs({ clip, tab }) do
            f:SetAlpha(0)
            f:Show()
            API.Fade(f, 1, "FAST")
        end
    end
    local key = Bridge.Selected()
    local same = key == shown
    if not same then
        shown, slot, pending, kept, refused, notices, openNext, typed = key, nil, {}, {}, nil, {}, nil, nil
    end
    -- The same spell and word redraw where they were scrolled to, so a pick doesn't jump.
    local bodyAt, stripAt = 0, 0
    if same then bodyAt, stripAt = parts.bodyStack:Scrolled(), parts.stripStack:Scrolled() end
    local tray = Bridge.EditorTray()
    local w = tray:GetWidth() or 0
    innerW = w - 2 * Bridge.Edge()
    d:SetWidth(w)
    parts.body:SetWidth(w)
    parts.strip:SetWidth(w)
    local open = Drawer.Expanded()
    if not open then slot, typed = nil, nil end
    -- With the fold tab the drawer is drawn whole and slides; without it, it folds
    -- to its header.
    local whole = open or tab ~= nil
    drawn, anchors = {}, {}
    local bodyH = pad() + fillBody(whole) + pad()
    -- The strip and a box show only while their word is on screen.
    if slot and not drawn[slot.id] then slot = nil end
    if typed and not drawn[typed.id] then typed = nil end
    openNext = nil
    local stripH = (whole and shown ~= nil) and (pad() + fillStrip() + pad()) or 0
    local room = place(bodyH + stripH)
    if room and room > 0 and bodyH + stripH > room then
        stripH = math.min(stripH, math.floor(room / 2))
        bodyH = room - stripH
    end
    parts.body:SetHeight(bodyH)
    parts.strip:SetHeight(math.max(1, stripH))
    parts.strip:SetShown(stripH > 0)
    fullH = bodyH + stripH
    d:SetHeight(fullH)
    parts.bodyStack:ScrollTo(bodyAt)
    local stay = slot ~= nil and slot.id == stripFor
    stripFor = slot and slot.id
    parts.stripStack:ScrollTo(stay and stripAt or 0)
    if slider then
        tab:Show()
        slide(open)
    else
        clip:SetHeight(fullH)
        clip:Show()
    end
    showPanel()
end

-- The editor picked another piece. Draw ran inside Select already, so this only
-- catches a pick the drawer hasn't drawn.
local function follow()
    if Bridge.Selected() ~= shown then Drawer.Refresh() end
end

-- Shows the drawer on the open editor.
-- Daylight UI's Open on an editor already open only shows another layout.
function Drawer.Attach()
    if not Bridge.EditorOpen() then return end
    if on then return Drawer.Refresh() end
    if not build() then return end
    on, waiting, shown, slot, pending, kept, refused, notices, openNext = true, nil, nil, nil, {}, {}, nil, {}, nil
    typed, menuUp = nil, false
    placed = false
    Drawer.Drop()
    watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
    clip:SetAlpha(1)
    d:SetAlpha(1)
    if tab then tab:SetAlpha(1) end
    Drawer.Refresh()
end

-- Hides it with the editor, a fight's close included.
function Drawer.Detach()
    on, waiting, shown, slot, pending, kept, refused, notices, openNext = false, nil, nil, nil, {}, {}, nil, {}, nil
    typed, menuUp = nil, false
    watch:UnregisterEvent("GLOBAL_MOUSE_DOWN")
    Panel.Hide()
    Drawer.Drop()
    if clip then clip:Hide() end
    if tab then tab:Hide() end
end

function Drawer.Frame() return d end
-- The choice panel the drawer opens under a word (Panel.lua).
function Drawer.Panel() return Panel end
-- The slide's window the drawer rides in, the fold tab (nil without the info
-- panel) and the slide.
function Drawer.Clip() return clip end
function Drawer.Tab() return tab end
-- EZ-CDM's own frame that hears GLOBAL_MOUSE_DOWN.
function Drawer.Watch() return watch end
function Drawer.Slide() return slider end
-- The drawer's parts once built: body, bodyStack, strip, stripStack, rule.
function Drawer.Parts() return parts end
function Drawer.Shown() return on and clip ~= nil and clip:IsShown() and d:IsShown() end
-- The piece the drawer shows, or nil.
function Drawer.Key() return shown end
-- The last pick that didn't write ({ why, text, notes }), or nil.
function Drawer.Refused() return refused end

-- Hooks go on once Daylight UI has started its modules and the Bridge is ready.
local function hookEditor()
    if not Bridge.Ready() then return end
    Bridge.HookEditor("Open", function() Drawer.Attach() end)
    Bridge.HookEditor("Close", function() Drawer.Detach() end)
    Bridge.HookEditor("Select", follow)
    Bridge.HookEditor("Draw", function() Drawer.Refresh() end)
    Bridge.HookEditor("EndTrayMove", function() Drawer.Refresh() end)
end

API.On("Login", hookEditor, "EZ-CDM")
