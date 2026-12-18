local stub = require("stub")
local CW = require("cdmworld")
local IPW = require("infopanelworld")

-- EZ-CDM/Drawer.lua: EZ mode as a drawer under Daylight UI's own CDM editor tray,
-- against Daylight UI's real Cooldown Manager, its editor and card, and the game's
-- own viewers (cdmworld, a warrior).

local SHOUT, REND, BLOCK, RAGE, CLAP, WALL = 6673, 772, 2565, 2687, 6343, 871
local ESSENTIAL, UTILITY, BUFFS = 0, 1, 2

local GOLD = { 1, 0.82, 0 }

-- Daylight UI with its info panel, the game's Cooldown Manager and EZ-CDM, logged in.
-- opts.noPanel leaves the info panel out.
local function world(opts)
    opts = opts or {}
    stub.neverSecretAuras = {}
    local DUI, ns = stub.LoadPlugin({ actionbars = true, infopanel = not opts.noPanel, login = false, before = function()
        stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true },
                        target = { name = "Boar", reaction = 2 } })
        CW.Install({ with = SHOUT, known = { SHOUT, REND, BLOCK, RAGE, CLAP, WALL }, showAll = true })
        for id, name in pairs({ [SHOUT] = "Battle Shout", [REND] = "Rend", [BLOCK] = "Shield Block",
                                [RAGE] = "Bloodrage", [CLAP] = "Thunder Clap", [WALL] = "Shield Wall" }) do
            stub.spells[id] = { name = name }
        end
        if not opts.noPanel then IPW.Install() end
    end })
    stub.FireEvent("PLAYER_LOGIN")
    DUI.Fade.SkipIntro()
    stub.RunTimers()
    return DUI, ns, ns.Drawer, stub.actionbars
end

-- A saved layout on talent set 1:
--   Rend - Thunder Clap - Shield Wall  (a group of three, running right)
--   Bloodrage                          (a bar on its own)
-- Thunder Clap glows gold when ready and fades on cooldown; its glow style is set too.
local function layoutWorld(opts)
    local DUI, ns, Drawer, AB = world(opts)
    local D = AB.CdmData
    local set = D.Ensure(1)
    local k = { rend = CW.ID(REND, ESSENTIAL), clap = CW.ID(CLAP, ESSENTIAL), wall = CW.ID(WALL, BUFFS),
        rage = CW.ID(RAGE, UTILITY), shout = CW.ID(SHOUT, BUFFS) }
    D.AddPiece(set, k.rend, "icon", 0, 0)
    D.AddPiece(set, k.clap, "icon", 0, 0)
    D.Hook(set, k.clap, k.rend, "right", "center")
    D.AddPiece(set, k.wall, "icon", 0, 0)
    D.Hook(set, k.wall, k.clap, "right", "center")
    D.AddPiece(set, k.rage, "bar", 0, -200)
    set.pieces[k.clap].track = "cooldown"
    D.SetSpellValue(set, k.clap, "readyGlow", true)
    D.SetSpellValue(set, k.clap, "readyGlowColor", GOLD)
    D.SetSpellValue(set, k.clap, "onCd", "fade")
    D.SetSpellValue(set, k.clap, "glowStyle", "comet")
    D.Changed(); AB.CdmRows.Refresh(); stub.RunTimers()
    return DUI, ns, Drawer, AB, k, set
end

-- The layout world with Daylight UI's editor open.
local function editorWorld(opts)
    local DUI, ns, Drawer, AB, k, set = layoutWorld(opts)
    T.truthy(AB.CdmEditor.Open(), "the editor opens")
    stub.RunTimers()
    return DUI, ns, Drawer, AB, k, set, AB.CdmEditor
end

local function noErrors() T.eq(#stub.errors, 0, tostring(stub.errors[1])) end

-- A table as text, keys sorted, so two reads compare byte for byte.
local function dump(v)
    if type(v) ~= "table" then return type(v) == "string" and string.format("%q", v) or tostring(v) end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        if type(a) ~= type(b) then return type(a) < type(b) end
        return a < b
    end)
    local out = {}
    for _, k in ipairs(keys) do out[#out + 1] = "[" .. dump(k) .. "]=" .. dump(v[k]) end
    return "{" .. table.concat(out, ",") .. "}"
end

local function db() return dump(DaylightUIDB) end

-- The body's shown pieces, in order.
local function body(Drawer)
    local out = {}
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b:IsShown() then out[#out + 1] = b end
    end
    return out
end

local function headRow(Drawer) return body(Drawer)[1] end

-- The empty state's text, or nil.
local function emptyText(Drawer)
    for _, b in ipairs(body(Drawer)) do
        if b.text and b.text.GetText and not b.spec and stub.Text(b.text) == Drawer.EMPTY then return b end
    end
end

local function spellPiece(Drawer)
    for _, b in ipairs(body(Drawer)) do
        if b.name and b.icon and b.key ~= nil then return b end
    end
end

-- Daylight UI's /cdm handler, wherever it took the command.
local function slashCdm()
    for key, fn in pairs(SlashCmdList) do
        for i = 1, 9 do
            local s = _G["SLASH_" .. key .. i]
            if type(s) ~= "string" then break end
            if string.lower(s) == "/cdm" then return fn end
        end
    end
end

-- ---------------------------------------------------------------------
-- Step 2: the drawer
-- ---------------------------------------------------------------------

T.test("drawer: attaches under the tray on the editor's open and detaches on close", function()
    local _, _, Drawer, AB, _, _, Ed = editorWorld()
    local d, clip = Drawer.Frame(), Drawer.Clip()
    T.truthy(d, "built on the editor's first open")
    T.truthy(Drawer.Shown(), "shown")
    T.eq(clip:GetParent(), Ed.Overlay(), "on the editor's own full-screen frame")
    T.eq(d:GetParent(), clip, "riding in the slide's window")
    T.eq(d:GetFrameLevel(), Ed.Tray():GetFrameLevel(), "the tray's level")
    T.eq(clip:GetFrameLevel(), Ed.Tray():GetFrameLevel())
    T.truthy(d:GetFrameLevel() < AB.CdmCard.Frame():GetFrameLevel(), "Daylight UI's card stays above it")
    T.truthy(d:IsMouseEnabled(), "a click on it never reaches the overlay")
    local p, rel, rp = clip:GetPoint(1)
    T.eq(p, "TOPLEFT"); T.eq(rel, Ed.Tray()); T.eq(rp, "BOTTOMLEFT", "out of the tray's bottom edge")
    p, rel, rp = clip:GetPoint(2)
    T.eq(p, "TOPRIGHT"); T.eq(rel, Ed.Tray()); T.eq(rp, "BOTTOMRIGHT")
    p, rel, rp = d:GetPoint(1)
    T.eq(p, "BOTTOMLEFT"); T.eq(rel, clip); T.eq(rp, "BOTTOMLEFT", "the drawer rides the window's far edge")
    T.eq(d:GetWidth(), Ed.Tray():GetWidth(), "the tray's width")
    T.eq(clip:GetHeight(), d:GetHeight(), "open by default, all the way")
    T.eq(Drawer.side, "below")
    Ed.Close()
    T.falsy(Drawer.Shown(), "the editor's Done hides it")
    T.falsy(clip:IsShown())
    T.falsy(Drawer.Tab():IsShown(), "and its tab")
    Ed.Open()
    T.truthy(Drawer.Shown(), "back with the editor")
    noErrors()
end)

T.test("drawer: shows when /cdm opens the editor, and a fight closes both", function()
    local _, _, Drawer, AB = layoutWorld()
    local cdm = slashCdm()
    T.truthy(cdm, "Daylight UI owns /cdm")
    cdm("")
    stub.RunTimers()
    T.truthy(AB.CdmEditor.IsOpen(), "/cdm opened the editor")
    T.truthy(Drawer.Shown(), "the drawer came with it")
    stub.EnterCombat()
    T.falsy(AB.CdmEditor.IsOpen(), "Daylight UI closes its editor for a fight")
    T.falsy(Drawer.Shown(), "and the drawer with it")
    stub.LeaveCombat()
    noErrors()
end)

T.test("drawer: the editor's functions are followed through Daylight UI's public hook", function()
    local DUI, ns, _, AB = layoutWorld()
    local Ed = AB.CdmEditor
    for name in pairs(ns.Bridge.EDITOR_HOOKS) do
        local found = false
        for _, path in ipairs(ns.Bridge.NEEDS) do found = found or path == "ActionBars.CdmEditor." .. name end
        T.truthy(found, name .. " is listed in Bridge.NEEDS")
    end
    -- A second plugin's hook on the same function keeps working beside EZ-CDM's.
    local seen = 0
    DUI.API.For("Other").Hook(Ed, "Select", function() seen = seen + 1 end)
    Ed.Open()
    Ed.Select(CW.ID(CLAP, ESSENTIAL))
    T.eq(seen, 1, "the other plugin's hook ran")
    T.eq(ns.Drawer.Key(), CW.ID(CLAP, ESSENTIAL), "and EZ-CDM's")
    T.falsy(ns.Bridge.HookEditor("Remove", function() end), "only the listed functions")
    noErrors()
end)

T.test("drawer: shows the empty state with nothing picked", function()
    local DUI, _, Drawer = editorWorld()
    T.isnil(Drawer.Key())
    T.falsy(headRow(Drawer).spec, "no header row: the tab folds it")
    local e = emptyText(Drawer)
    T.truthy(e, "the empty state")
    local ink = DUI.API.Colors().TEXT
    local r, g, b = e.text:GetTextColor()
    T.deq({ r, g, b }, { ink[1], ink[2], ink[3] }, "in TEXT")
    T.isnil(spellPiece(Drawer), "no spell")
    noErrors()
end)

T.test("drawer: follows the piece picked in the editor", function()
    local DUI, _, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.eq(Drawer.Key(), k.clap, "follows Select")
    local s = spellPiece(Drawer)
    T.truthy(s, "the spell's head")
    T.eq(stub.Text(s.name), "Thunder Clap")
    local ink = DUI.API.Colors().VALUE
    local r, g, b = s.name:GetTextColor()
    T.deq({ r, g, b }, { ink[1], ink[2], ink[3] }, "in VALUE")
    T.eq(s.icon:GetTexture(), Ed.SpellTexture(k.clap), "the editor's own icon")
    T.isnil(emptyText(Drawer), "no empty state")
    Ed.Select(k.rage)
    T.eq(stub.Text(spellPiece(Drawer).name), "Bloodrage", "another pick")
    Ed.Select(nil)
    T.isnil(Drawer.Key())
    T.truthy(emptyText(Drawer), "back to the empty state")
    -- The editor picks a spell it adds itself (Ed.Add), without Select.
    Ed.Add(k.shout, "icon")
    T.eq(Drawer.Key(), k.shout, "follows the editor's own pick")
    -- Removing the picked spell clears it.
    Ed.Remove(k.shout)
    T.isnil(Drawer.Key())
    T.eq(AB.CdmData.Get(1).pieces[k.shout], nil)
    noErrors()
end)

-- Runs the slide to its end.
local function settle(Drawer) stub.RunOnUpdate(Drawer.Slide().driver, 1) end

T.test("drawer tab: the info panel's fold tab, centered on the tray's bottom edge", function()
    local DUI, ns, Drawer, _, _, _, Ed = editorWorld()
    local tab, clip, d = Drawer.Tab(), Drawer.Clip(), Drawer.Frame()
    local Panel = stub.infopanel.Panel
    T.truthy(tab and tab:IsShown(), "shown with the drawer")
    T.eq(tab:GetParent(), Ed.Overlay())
    T.eq(tab:GetFrameLevel(), d:GetFrameLevel() - 1, "behind the drawer's edge, as the info panel tucks its tab")
    local T_ = ns.Bridge.BorderPx(d)
    local p, rel, rp, x, y = tab:GetPoint(1)
    T.eq(p, "TOP"); T.eq(rel, clip); T.eq(rp, "BOTTOM", "centered on the slide's far edge")
    T.eq(x, 0); T.eq(y, T_, "tucked behind the border")
    T.eq(tab:GetHeight(), Panel.TAB[1] + T_, "the fold tab's thickness")
    T.eq(stub.Text(tab.label), "EZ-CDM")
    local _, size = tab.label:GetFont()
    T.eq(size, DUI.Style.SIZE.small, "API.Text small")
    local label = DUI.API.Colors().LABEL
    T.deq({ tab.label:GetTextColor() }, { label[1], label[2], label[3], 1 }, "in LABEL")
    T.eq(#tab.chev, 2, "a chevron each side")
    for _, c in ipairs(tab.chev) do
        T.eq(c:GetTexture(), DUI.MEDIA .. "ui-chevron.png", "Daylight UI's chevron art")
        T.eq(c:GetWidth(), Panel.ARROW, "the fold tab's chevron size")
        T.deq({ c:GetVertexColor() }, { Panel.ARROW_COLOR[1], Panel.ARROW_COLOR[2], Panel.ARROW_COLOR[3], 1 },
            "the fold tab's chevron color")
        T.eq(c.__rotation, math.pi, "open: pointing up, where a click folds it")
    end
    local p1, r1, rp1 = tab.chev[1]:GetPoint(1)
    T.eq(p1, "RIGHT"); T.eq(r1, tab.label); T.eq(rp1, "LEFT", "chevron, EZ-CDM, chevron")
    p1, r1, rp1 = tab.chev[2]:GetPoint(1)
    T.eq(p1, "LEFT"); T.eq(r1, tab.label); T.eq(rp1, "RIGHT")
    T.truthy(tab:GetWidth() > tab.label:GetStringWidth() + 2 * Panel.ARROW, "room for the words and both chevrons")
    T.truthy(DUI.Style.GetShell(tab), "Daylight UI's shell")
    tab:GetScript("OnEnter")(tab)
    local ar, ag, ab = DUI.API.Accent()
    T.deq({ tab.chev[1]:GetVertexColor() }, { ar, ag, ab, 1 }, "the accent on hover, as the info panel's")
    tab:GetScript("OnLeave")(tab)
    T.deq({ tab.chev[1]:GetVertexColor() }, { Panel.ARROW_COLOR[1], Panel.ARROW_COLOR[2], Panel.ARROW_COLOR[3], 1 })
    noErrors()
end)

T.test("drawer tab: toggles the drawer, and the state is saved", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local tab, clip, d = Drawer.Tab(), Drawer.Clip(), Drawer.Frame()
    local full = d:GetHeight()
    T.truthy(Drawer.Expanded())
    tab:Click()
    T.eq(EZCDMDB.drawer, false, "saved folded")
    T.falsy(Drawer.Expanded())
    T.eq(Drawer.Slide().goal, 0, "sliding in")
    settle(Drawer)
    T.eq(Drawer.Slide().p, 0)
    T.falsy(clip:IsShown(), "folded away")
    T.truthy(tab:IsShown(), "the tab stays on the tray's edge")
    T.eq(tab.chev[1].__rotation, 0, "pointing down, where a click opens it")
    T.eq(d:GetHeight(), full, "drawn whole, ready to slide out")
    Ed.Close()
    Ed.Open()
    T.falsy(Drawer.Expanded(), "still folded after the editor closes and opens")
    T.eq(Drawer.Slide().p, 0, "the first layout jumps there")
    T.falsy(clip:IsShown())
    tab:Click()
    T.eq(EZCDMDB.drawer, true, "saved open")
    T.truthy(clip:IsShown(), "on its way out")
    settle(Drawer)
    T.eq(Drawer.Slide().p, 1)
    T.eq(clip:GetHeight(), d:GetHeight(), "all the way out")
    T.truthy(emptyText(Drawer), "the editor opened with nothing picked")
    noErrors()
end)

T.test("drawer tab: the slide uses the info panel's timing and grows out of the tray's edge", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local s, clip, d = Drawer.Slide(), Drawer.Clip(), Drawer.Frame()
    local Panel = stub.infopanel.Panel
    T.eq(s.dur, Panel.SLIDE, "Panel.SLIDE seconds")
    T.truthy(getmetatable(s) == getmetatable(DaylightUI.Motion.Slider(function() end)), "Daylight UI's Motion.Slider")
    local full = d:GetHeight()
    Drawer.Tab():Click()
    stub.RunOnUpdate(s.driver, Panel.SLIDE / 2)
    T.truthy(s.p > 0 and s.p < 1, "half way: " .. tostring(s.p))
    T.truthy(math.abs(clip:GetHeight() - s.p * full) < 0.01, "the window as tall as the slide")
    T.truthy(math.abs(d:GetAlpha() - s.p) < 0.0001, "the drawer fades with it, as the meter does")
    T.truthy(clip.__clips, "clipped while it moves")
    T.eq(d:GetHeight(), full, "the drawer keeps its height and rides the edge")
    stub.RunOnUpdate(s.driver, Panel.SLIDE)
    T.eq(s.p, 0)
    Drawer.Tab():Click()
    stub.RunOnUpdate(s.driver, Panel.SLIDE)
    T.eq(s.p, 1)
    T.falsy(clip.__clips, "at rest open, its shadow shows whole")
    noErrors()
end)

T.test("drawer: without the info panel, a header row with Daylight UI's chevron folds it", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld({ noPanel = true })
    T.isnil(ns.Bridge.FoldTab(), "no fold tab to borrow")
    T.truthy(ns.Bridge.Ready(), "EZ-CDM stays on")
    T.isnil(Drawer.Tab(), "no tab")
    T.isnil(Drawer.Slide(), "no slide")
    Ed.Select(k.clap)
    local row = headRow(Drawer)
    T.truthy(row.spec and row.chevron, "Daylight UI's row with its open/closed chevron")
    T.eq(stub.Text(row.text), "EZ")
    T.eq(row.spec.chevron, "open", "open by default")
    local tall = Drawer.Frame():GetHeight()
    T.truthy(Drawer.Parts().strip:IsShown(), "the strip shows while open")
    row:Click()
    T.eq(EZCDMDB.drawer, false, "saved collapsed")
    T.eq(#body(Drawer), 1, "only the header")
    T.eq(headRow(Drawer).spec.chevron, "closed", "the chevron turns")
    T.falsy(Drawer.Parts().strip:IsShown(), "no strip")
    T.truthy(Drawer.Frame():GetHeight() < tall, "shorter")
    T.eq(Drawer.Clip():GetHeight(), Drawer.Frame():GetHeight(), "the window fits it")
    headRow(Drawer):Click()
    T.eq(EZCDMDB.drawer, true)
    noErrors()
end)

T.test("drawer: over the tray when the screen has no room under it", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    local tray, o = Ed.Tray(), Ed.Overlay()
    -- The tray at its default spot, 16 px above the screen's bottom.
    tray.GetBottom = function() return 16 end
    tray.GetTop = function() return 16 + 120 end
    o.GetBottom = function() return 0 end
    o.GetTop = function() return 768 end
    Ed.Select(k.clap)
    local clip = Drawer.Clip()
    T.eq(Drawer.side, "above")
    local p, rel, rp = clip:GetPoint(1)
    T.eq(p, "BOTTOMLEFT"); T.eq(rel, tray); T.eq(rp, "TOPLEFT", "out of the tray's top edge")
    p, rel, rp = Drawer.Frame():GetPoint(1)
    T.eq(p, "TOPLEFT"); T.eq(rel, clip); T.eq(rp, "TOPLEFT", "riding its far edge")
    p, rel, rp = Drawer.Tab():GetPoint(1)
    T.eq(p, "BOTTOM"); T.eq(rel, clip); T.eq(rp, "TOP", "the tab on that edge")
    T.eq(Drawer.Tab().chev[1].__rotation, 0, "pointing down, where a click folds it")
    -- Dragged up the screen: under it again once the drag ends.
    tray.GetBottom = function() return 500 end
    tray.GetTop = function() return 620 end
    Ed.EndTrayMove()
    T.eq(Drawer.side, "below", "follows the tray's move")
    noErrors()
end)

T.test("drawer: steps aside while a + waits for a spell, as Daylight UI's card does", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    Ed.SetAttach(k.clap, "right")
    T.falsy(Drawer.Clip():IsShown(), "hidden while the + waits")
    T.falsy(Drawer.Tab():IsShown(), "its tab too")
    Ed.SetAttach(nil)
    T.truthy(Drawer.Clip():IsShown(), "back")
    T.truthy(Drawer.Tab():IsShown())
    noErrors()
end)

T.test("drawer: opening, picking and collapsing write nothing to Daylight UI", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    local before = db()
    Ed.Select(k.clap)
    Ed.Select(k.rage)
    Drawer.Tab():Click()
    Drawer.Tab():Click()
    T.eq(db(), before, "DaylightUIDB deep-equal")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Step 3: sentences, chips and live writes
-- ---------------------------------------------------------------------

-- The body's sentence blocks, in order.
local function sentences(Drawer)
    local out = {}
    for _, b in ipairs(body(Drawer)) do
        if b.line then out[#out + 1] = b end
    end
    return out
end

local function said(Drawer)
    local out = {}
    for _, b in ipairs(sentences(Drawer)) do out[#out + 1] = b.said end
    return table.concat(out, "\n")
end

-- Line i's Options row, or nil.
local function optionsOf(Drawer, i)
    local b = sentences(Drawer)[i]
    for _, o in ipairs(body(Drawer)) do
        if b and o.options == b.line then return o end
    end
end

-- Line i's word of a kind ("moment", "action", "sound", "color"), in its sentence or
-- its Options row ("and" is its "+ and").
local function wordOf(Drawer, i, kind)
    local b = sentences(Drawer)[i]
    for _, t in ipairs(b and b.tokens or {}) do
        if t.piece and t.piece.word == kind then return t end
    end
    local o = optionsOf(Drawer, i)
    for _, t in ipairs(o and o.tokens or {}) do
        if t.piece and t.piece.word == kind then return t end
    end
end

-- Line i's Options row as words: "Style: Ring · Color: #FFD100".
local function optionsText(Drawer, i)
    local o = optionsOf(Drawer, i)
    return o and (o.said:gsub("%s*%+ and$", "")) or nil
end

local function blockWith(Drawer, field)
    for _, b in ipairs(body(Drawer)) do
        if b[field] then return b end
    end
end

local function blocksWith(Drawer, field)
    local out = {}
    for _, b in ipairs(body(Drawer)) do
        if b[field] then out[#out + 1] = b end
    end
    return out
end

-- The see-through amount's word: Opacity in its fade line's Options row.
local function fadeWord(Drawer)
    for _, b in ipairs(blocksWith(Drawer, "options")) do
        for _, t in ipairs(b.tokens or {}) do
            if t.piece and t.piece.word == "fade" then return t end
        end
    end
end

-- Whether t is an Options box.
local function isBox(t) return t ~= nil and t.piece ~= nil and t.piece.box ~= nil end

-- A click beside Daylight UI's open menu: the press, then its catcher closes it.
local function menuAway(Drawer)
    Drawer.Press()
    DaylightUI.Widgets.CloseMenu()
end

-- Types text in the Options box that has the keyboard, and presses away (a commit).
local function typeBox(text)
    local box = stub.focus
    T.truthy(box and box.piece and box.piece.box, "an Options box has the keyboard")
    box:SetText(text)
    box:ClearFocus()
end

-- Daylight UI's open menu rows by key, or nil while no menu is open.
local function menuRows()
    local W = DaylightUI.Widgets
    if not W.menuOwner then return nil end
    local rows = {}
    for i = 1, W.MENU_MAX_ROWS do
        local r = W.MenuRow(i)
        if r and r:IsShown() and r.key ~= nil then rows[r.key] = r end
    end
    return rows
end

-- A drawer button: "line", "recipe" or "more" (•••). "group", "form" and "report"
-- sit behind •••: their stand-in clicks ••• and then that menu row. Each is nil while
-- the drawer doesn't offer it.
local function addLink(Drawer, kind)
    local b = blockWith(Drawer, "adds")
    local found
    for _, t in ipairs(b and b.tokens or {}) do
        if t.piece and t.piece.word == kind then return t end
        if t.piece and t.piece.word == "more" then found = t end
    end
    if not found then return nil end
    found:Click()
    local rows = menuRows()
    local row = rows and rows[kind]
    DaylightUI.Widgets.CloseMenu()
    if not row then return nil end
    return { more = found, Click = function()
        found:Click()
        menuRows()[kind]:Click()
    end }
end

-- The strip: its heading, chip keys in order, chips by key, or the hint alone.
local function strip(Drawer)
    local out = { keys = {}, chip = {} }
    for _, b in ipairs(Drawer.Parts().stripStack.pieces) do
        if b:IsShown() and b.tokens then
            if b.choices then
                for _, t in ipairs(b.tokens) do
                    out.keys[#out.keys + 1] = t.piece.key
                    out.chip[t.piece.key] = t
                end
            elseif b.shared then
                out.note = b.said
            elseif b.hint then
                out.hint = b.said
            else
                out.heading = b.said
            end
        end
    end
    -- A moment, condition, action, group, form or recipe word's choices are in the panel.
    for _, r in ipairs(Drawer.Panel().Rows()) do
        out.keys[#out.keys + 1] = tostring(r.key)
        out.chip[r.key] = r
    end
    out.panel = Drawer.Panel().Id()
    for _, n in ipairs(Drawer.Panel().Notes()) do
        if n.key == "shared" then out.note = n:GetText() end
    end
    -- An Options value's are in Daylight UI's menu.
    local W = DaylightUI.Widgets
    if W.menuOwner then
        for i = 1, W.MENU_MAX_ROWS do
            local r = W.MenuRow(i)
            if r and r:IsShown() and r.key ~= nil then
                out.keys[#out.keys + 1] = tostring(r.key)
                out.chip[r.key] = r
            end
        end
    end
    return out
end

local function keysText(list)
    local out = {}
    for i, k in ipairs(list) do out[i] = tostring(k) end
    return table.concat(out, " ")
end

-- keys in the panel's order: group by group, as Grammar.PanelGroups puts them.
local function panelOrder(G, word, keys)
    local out = {}
    for _, g in ipairs(G.PanelGroups(word, keys)) do
        for _, k in ipairs(g.keys) do out[#out + 1] = k end
    end
    return out
end

-- The word the panel was last open on, so a pick after a pick finds it again.
local lastPanel

-- The body's word with id, or nil.
local function wordById(Drawer, id)
    for _, b in ipairs(body(Drawer)) do
        for _, t in ipairs(b.tokens or {}) do
            if t.piece and t.piece.id == id and t:IsShown() then return t end
        end
    end
end

-- The word id the panel or Daylight UI's menu is open on, or nil.
local function openOn(Drawer)
    local P = Drawer.Panel()
    if P.IsOpen() then return P.Id() end
    local o = DaylightUI.Widgets.menuOwner
    return o and o.piece and o.piece.id or nil
end

-- Picks key in the strip, the panel or the menu. A pick closes the panel and the
-- menu, so a second pick on the same word clicks that word again first.
local function pick(Drawer, key)
    lastPanel = openOn(Drawer) or lastPanel
    local c = strip(Drawer).chip[key]
    if not c and not Drawer.Slot() and not openOn(Drawer) and lastPanel then
        local w = wordById(Drawer, lastPanel)
        if w then w:Click() end
        c = strip(Drawer).chip[key]
    end
    T.truthy(c, "the strip has " .. tostring(key))
    lastPanel = openOn(Drawer) or lastPanel
    c:Click()
end

local function pieceOf(key) return stub.actionbars.CdmData.Get(1).pieces[key] end
local function chainOf(key) return stub.actionbars.CdmData.Get(1).chains[key] end

-- What Daylight UI's own card reads for the picked piece.
local function cardReads(AB, field)
    for _, r in ipairs(AB.CdmCard.ROWS.show) do
        if r.item and r.item.key == "cdm.card." .. field then return r.item.get() end
    end
end

-- Every spell and group option Daylight UI's setters take, by field, in order.
local function spyWrites(AB)
    local log, D = {}, AB.CdmData
    local s, c = D.SetSpellValue, D.SetChainValue
    D.SetSpellValue = function(set, id, f, v) log[#log + 1] = f; return s(set, id, f, v) end
    D.SetChainValue = function(set, id, f, v) log[#log + 1] = "chain." .. f; return c(set, id, f, v) end
    return log, function() D.SetSpellValue, D.SetChainValue = s, c end
end

local function rgb(fs)
    local r, g, b = fs:GetTextColor()
    return { r, g, b }
end

T.test("drawer sentences: words are Daylight UI's links, when in blue, action in orange, joins in LABEL", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    local links = 0
    local keepLink = DUI.Widgets.Link
    DUI.Widgets.Link = function(...) links = links + 1; return keepLink(...) end
    Ed.Select(k.clap)
    DUI.Widgets.Link = keepLink
    T.truthy(links > 0, "Daylight UI's W.Link made the words")
    T.eq(said(Drawer), "When ready, glow.\nWhile on cooldown, fade.", "Grammar.Describe's wording, no how")
    local rules = ns.Draft.Rules(k.clap)
    for i, line in ipairs(rules.lines) do
        T.eq(sentences(Drawer)[i].said, ns.Grammar.Describe(line), "line " .. i .. " reads as Describe")
    end
    local m = wordOf(Drawer, 1, "moment")
    T.truthy(m.SetLabel and m.line, "a chosen word is Daylight UI's link, underline and all")
    local blue, orange = DUI.Style.GRADIENT[1], DUI.Style.GRADIENT[2]
    T.deq(rgb(m.text), { blue[1], blue[2], blue[3] }, "the moment in the gradient's blue")
    T.deq(rgb(wordOf(Drawer, 1, "action").text), { orange[1], orange[2], orange[3] }, "the action in its orange")
    T.eq(stub.Text(m.text), "When ready", "the moment is one phrase")
    local plain = 0
    local ink = DUI.API.Colors().LABEL
    for _, t in ipairs(sentences(Drawer)[1].tokens) do
        if not t.piece.kind then
            plain = plain + 1
            T.truthy(t.SetLabel, "plain words are drawn as Daylight UI's link draws its text")
            T.falsy(t:IsMouseEnabled(), "and take no mouse")
            T.deq(rgb(t.text), { ink[1], ink[2], ink[3] }, "joining words in LABEL")
        end
    end
    T.truthy(plain > 0, "the sentence has joining words")
    -- Daylight UI's own colors at paint time, never a copy.
    local keep = DUI.Style.GRADIENT[1]
    DUI.Style.GRADIENT[1] = { 0.2, 0.3, 0.4 }
    ns.Drawer.Refresh()
    T.deq(rgb(wordOf(Drawer, 1, "moment").text), { 0.2, 0.3, 0.4 }, "read from Style.GRADIENT")
    DUI.Style.GRADIENT[1] = keep
    ns.Drawer.Refresh()
    T.truthy(sentences(Drawer)[1].remove:IsShown(), "each line has Daylight UI's remove button")
    noErrors()
end)

T.test("drawer options: each line's quiet second row, label: value, then + and", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.eq(optionsText(Drawer, 1), "Style: Comet \194\183 Color: #FFD100 \194\183 Brightness: 100%", "the glow's how, from Grammar.RowOptions")
    T.eq(optionsText(Drawer, 2), "Opacity: " .. math.floor((ns.Bridge.Option({}, "cdAlpha") or 0) * 100 + 0.5) .. "%",
        "the spell's one see-through amount, on its fade line")
    T.eq(#blocksWith(Drawer, "fade"), 0, "no see-through sentence of its own")
    local o = optionsOf(Drawer, 1)
    T.eq(o.options, sentences(Drawer)[1].line, "under its own line")
    local order = {}
    for _, b in ipairs(body(Drawer)) do
        if b.line then order[#order + 1] = "line" elseif b.options then order[#order + 1] = "options" end
    end
    T.eq(table.concat(order, " "), "line options line options", "each sentence, then its row")
    local label, value = o.tokens[1], wordOf(Drawer, 1, "color")
    T.eq(label.piece.size, "small")
    local ink = DUI.API.Colors().LABEL
    T.deq(rgb(label.text), { ink[1], ink[2], ink[3] }, "labels in LABEL")
    T.truthy(value.SetLabel and value.line, "a value is Daylight UI's link")
    local _, size = value.text:GetFont()
    T.eq(size, DUI.Style.SIZE.small, "small")
    T.falsy(sentences(Drawer)[1].said:find("[%(%)]"), "no brackets in the sentence")
    local plus = wordOf(Drawer, 1, "and")
    T.truthy(plus and plus.SetLabel, "+ and is Daylight UI's link")
    T.eq(stub.Text(plus.text), "+ and")
    T.eq(o.tokens[#o.tokens], plus, "at the row's end")
    noErrors()
end)

-- Every piece of block b's first line: its top, height, text anchor and font, as one
-- string, so a row of pieces that differ in any of them shows as two.
local function pieceLooks(b)
    local looks, seen = {}, {}
    for _, t in ipairs(b.tokens) do
        local _, _, _, _, y = t:GetPoint(1)
        local fs = t.text
        if y == 0 or (y and y > -10) then
            local ap, rel, rp, ax, ay = fs:GetPoint(1)
            local file, size, flags = fs:GetFont()
            local look = table.concat({ "y=" .. tostring(y), "h=" .. tostring(t:GetHeight()),
                tostring(ap) .. ">" .. tostring(rp) .. "@" .. tostring(ax) .. "," .. tostring(ay),
                tostring(rel == t), tostring(file), "size=" .. tostring(size), "flags=" .. tostring(flags) }, " ")
            if not seen[look] then
                seen[look] = true
                looks[#looks + 1] = look
            end
        end
    end
    return looks
end

T.test("drawer flow: every piece of a sentence and of its Options row shares one size and one baseline", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "cooldown")
    for i = 1, 3 do
        local sb, ob = sentences(Drawer)[i], optionsOf(Drawer, i)
        T.truthy(ob, "line " .. i .. " has its Options row")
        for what, b in pairs({ sentence = sb, options = ob }) do
            local looks = pieceLooks(b)
            T.eq(#looks, 1, "line " .. i .. " " .. what .. ": one look for every piece: " .. table.concat(looks, " | "))
        end
        local _, bodySize = sb.tokens[1].text:GetFont()
        T.eq(bodySize, DUI.Style.SIZE.body, "line " .. i .. ": the sentence is body")
        local _, smallSize = ob.tokens[1].text:GetFont()
        T.eq(smallSize, DUI.Style.SIZE.small, "line " .. i .. ": the Options row is small")
    end
    noErrors()
end)

T.test("drawer options: a line with only its moment has + and from the start, and its condition joins", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local before = db()
    addLink(Drawer, "line"):Click()
    pick(Drawer, "cooldown")
    T.eq(sentences(Drawer)[3].said, "While on cooldown, choose what happens.")
    local o = optionsOf(Drawer, 3)
    T.truthy(o, "an unfinished line has its Options row")
    T.eq(#o.tokens, 1, "holding + and alone")
    local plus = wordOf(Drawer, 3, "and")
    T.eq(stub.Text(plus.text), "+ and")
    local label = DUI.API.Colors().LABEL
    T.deq(rgb(plus.text), { label[1], label[2], label[3] }, "in LABEL")
    plus:Click()
    local def = Drawer.Slot()
    T.eq(def.tab, "condition", "it opens on a condition")
    T.truthy(#def.tabs.condition.keys > 0, "conditions to add")
    local cond = def.tabs.condition.keys[1]
    pick(Drawer, cond)
    local said = sentences(Drawer)[3].said
    T.truthy(said:find("^While on cooldown and ") and said:find(", choose what happens%.$"), said)
    T.eq(db(), before, "still a blank, so nothing written")
    -- The action blank then offers the actions that take the condition; a pick writes the line.
    wordOf(Drawer, 3, "action"):Click()
    local blank = Drawer.Slot()
    local rest = ns.Draft.Rules(k.clap).lines
    local want = ns.Grammar.LineActions(ns.Grammar.Kind(k.clap),
        { { moment = "cooldown", clauses = { { cond = cond } } } }, rest)
    T.eq(table.concat(blank.keys, " "), table.concat(want, " "), "the actions that take it")
    pick(Drawer, blank.keys[1])
    local found
    for _, l in ipairs(ns.Draft.Rules(k.clap).lines) do
        if l.moment == "cooldown" and l.action == blank.keys[1] and l.clauses and l.clauses[1]
            and l.clauses[1].cond == cond then found = l end
    end
    T.truthy(found, "the line writes with its condition")
    noErrors()
end)

T.test("drawer options: + and's action tab on a line with no action picks its first", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "cooldown")
    wordOf(Drawer, 3, "and"):Click()
    local def = Drawer.Slot()
    T.truthy(#def.tabs.action.keys > 0, "actions to pick")
    Drawer.Panel().Tabs()[2]:Click()
    T.eq(Drawer.Slot().tab, "action")
    local a = Drawer.Slot().tabs.action.keys[1]
    pick(Drawer, a)
    local got
    for _, l in ipairs(ns.Draft.Rules(k.clap).lines) do
        if l.moment == "cooldown" and l.action == a then got = l end
    end
    T.truthy(got, "the blank takes the action and the line writes")
    T.falsy(said(Drawer):find("choose what happens", 1, true), "no blank left: " .. said(Drawer))
    noErrors()
end)

T.test("drawer sentences: + add a line gives blanks as plain words in the sentence, the first one open", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local before = db()
    local chips = 0
    local keepChip = DUI.Widgets.Chip
    DUI.Widgets.Chip = function(...) chips = chips + 1; return keepChip(...) end
    addLink(Drawer, "line"):Click()
    DUI.Widgets.Chip = keepChip
    T.eq(chips, 0, "no chip, no box")
    local blank = wordOf(Drawer, 3, "moment")
    T.truthy(blank.SetLabel and blank.line and not blank.SetOn, "a blank is Daylight UI's link")
    T.eq(stub.Text(blank.text), "choose a moment")
    local blue = DUI.Style.GRADIENT[1]
    T.deq(rgb(blank.text), { blue[1], blue[2], blue[3] }, "in its part's color")
    T.eq(stub.Text(wordOf(Drawer, 3, "action").text), "choose what happens")
    T.eq(sentences(Drawer)[3].said, "choose a moment, choose what happens.", "[choose a moment], [choose what happens].")
    T.eq(Drawer.Panel().Id(), "line:3:moment", "its panel opened")
    T.eq(db(), before, "a blank writes nothing")
    noErrors()
end)

T.test("drawer wording: every moment's panel row is its plain name, the sentence its phrase", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    local G = ns.Grammar
    Ed.Select(k.clap)
    addLink(Drawer, "line"):Click()
    local keys = strip(Drawer).keys
    T.truthy(#keys > 1, "the moments that fit")
    for _, m in ipairs(keys) do
        local kind = G.Kind(k.clap)
        if not Drawer.Slot() then wordOf(Drawer, 3, "moment"):Click() end
        T.eq(stub.Text(strip(Drawer).chip[m].text), G.PanelName("moment", m, nil, kind), m .. "'s row is its plain name")
        pick(Drawer, m)
        T.isnil(Drawer.Slot(), m .. ": a pick closes the panel")
        -- A moment that takes a number shows its words up to it; the number box follows.
        local want = G.MomentWords(m, nil, kind)
        local c = ns.Conditions.Get(m)
        if c and c.param then want = want:match("^(.-)%s*N") end
        T.eq(stub.Text(wordOf(Drawer, 3, "moment").text), want, m .. ": the sentence shows the same")
    end
    -- Always takes no comma: "Always show."
    wordOf(Drawer, 3, "moment"):Click()
    pick(Drawer, "always")
    T.eq(sentences(Drawer)[3].said, "Always choose what happens.")
    local m, a = wordOf(Drawer, 3, "moment"), wordOf(Drawer, 3, "action")
    local _, _, _, mx = m:GetPoint(1)
    local _, _, _, ax = a:GetPoint(1)
    T.truthy(ax > mx + m:GetWidth(), "a space between Always and its action")
    noErrors()
end)

T.test("drawer strip: lists exactly what Grammar.Words allows, the current one lit", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    local G = ns.Grammar
    Ed.Select(k.clap)
    local kind = G.Kind(k.clap)
    local moments, actions = {}, {}
    for _, w in ipairs(G.Words(kind, { drawer = true, more = true })) do
        moments[#moments + 1] = w.moment
        actions[w.moment] = w.actions
    end
    T.eq(keysText(strip(Drawer).keys), "", "nothing until a word is clicked")
    wordOf(Drawer, 1, "moment"):Click()
    local s = strip(Drawer)
    T.isnil(s.heading, "the panel, not the strip")
    T.eq(keysText(s.keys), keysText(panelOrder(G, "moment", moments)), "the moments that fit, by group")
    T.truthy(s.chip.ready.on, "the current one is lit")
    T.falsy(s.chip.cooldown.on)
    T.eq(stub.Text(s.chip.usable.text), "When castable again", "in the player's words")
    wordOf(Drawer, 1, "moment"):Click()
    T.isnil(Drawer.Slot(), "a second click closes it")
    T.eq(keysText(strip(Drawer).keys), "")
    wordOf(Drawer, 1, "action"):Click()
    T.eq(keysText(strip(Drawer).keys), keysText(panelOrder(G, "action", actions.ready)), "the actions that fit when ready")
    wordOf(Drawer, 1, "color"):Click()
    T.eq(keysText(strip(Drawer).keys), "accent pick gradient", "a glow's color, in Daylight UI's menu")
    T.isnil(Drawer.Slot(), "the menu closed the panel")
    menuAway(Drawer)
    wordOf(Drawer, 2, "action"):Click()
    T.eq(keysText(strip(Drawer).keys), keysText(panelOrder(G, "action", actions.cooldown)), "gray fits an icon on cooldown")
    fadeWord(Drawer):Click()
    T.eq(#strip(Drawer).keys, 0, "the see-through amount is a box, not chips")
    T.truthy(stub.focus and stub.focus.piece.word == "fade", "its box has the keyboard")
    addLink(Drawer, "group"):Click()
    T.eq(keysText(strip(Drawer).keys), "combat target group mounted where:instance where:world keep background", "every group word")
    addLink(Drawer, "form"):Click()
    T.eq(keysText(strip(Drawer).keys), keysText(kind.forms), "the stances it can hide in")
    -- A bar: gray isn't offered on cooldown.
    Ed.Select(k.rage)
    T.isnil(Drawer.Slot(), "another spell starts with no strip")
    addLink(Drawer, "line"):Click()
    pick(Drawer, "cooldown")
    wordOf(Drawer, 1, "action"):Click()
    local want
    for _, w in ipairs(G.Words(G.Kind(k.rage))) do
        if w.moment == "cooldown" then want = w.actions end
    end
    T.eq(keysText(strip(Drawer).keys), keysText(panelOrder(G, "action", want)), "a bar's cooldown actions")
    T.falsy(strip(Drawer).chip.gray, "no gray for a bar")
    -- A buff: its own moments.
    AB.CdmData.AddPiece(set, k.shout, "icon", 200, 0)
    Ed.Changed()
    Ed.Select(k.shout)
    addLink(Drawer, "line"):Click()
    local shoutMoments = {}
    for _, w in ipairs(G.Words(G.Kind(k.shout), { drawer = true, more = true })) do shoutMoments[#shoutMoments + 1] = w.moment end
    T.eq(keysText(strip(Drawer).keys), keysText(panelOrder(G, "moment", shoutMoments)), "a buff's moments")
    noErrors()
end)

-- No strip: no heading, no chips, only the hint.
local function noStrip(Drawer, why)
    local s = strip(Drawer)
    T.isnil(Drawer.Slot(), why)
    T.isnil(s.heading, why .. ": no heading")
    T.eq(#s.keys, 0, why .. ": no chips")
    T.eq(s.hint, Drawer.HINT, why .. ": only the hint")
end

T.test("drawer strip: shows only while a word is picked, else only the hint", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    -- Bloodrage has no lines.
    Ed.Select(k.rage)
    T.eq(#sentences(Drawer), 0, "a spell with no lines")
    noStrip(Drawer, "a spell with no lines")
    -- Picking a blank moment opens the panel; the strip keeps its hint.
    addLink(Drawer, "line"):Click()
    T.eq(Drawer.Panel().Id(), "line:1:moment", "picking a blank opens its panel")
    T.truthy(#strip(Drawer).keys > 0)
    T.isnil(strip(Drawer).heading, "no strip heading")
    T.eq(strip(Drawer).hint, Drawer.HINT, "the strip keeps its hint")
    -- Removing the line whose blank is open closes it.
    sentences(Drawer)[1].remove:Click()
    T.eq(#sentences(Drawer), 0)
    noStrip(Drawer, "the line went")
    T.falsy(Drawer.Panel().IsOpen(), "the panel went with it")
    -- A pick closes the panel.
    addLink(Drawer, "line"):Click()
    pick(Drawer, "cooldown")
    noStrip(Drawer, "after a moment pick")
    wordOf(Drawer, 1, "action"):Click()
    T.eq(Drawer.Panel().Id(), "line:1:action")
    pick(Drawer, "hide")
    noStrip(Drawer, "after a pick that writes")
    -- A group word opens the panel too.
    addLink(Drawer, "group"):Click()
    T.eq(Drawer.Panel().Id(), "group:+", "a group word's panel")
    T.isnil(strip(Drawer).heading, "no strip beside it")
    -- A change of spell.
    Ed.Select(k.clap)
    noStrip(Drawer, "another spell")
    addLink(Drawer, "group"):Click()
    T.truthy(Drawer.Slot())
    Ed.Select(nil)
    Ed.Select(k.clap)
    noStrip(Drawer, "the same spell picked again")
    -- Closing.
    wordOf(Drawer, 1, "moment"):Click()
    Ed.Close()
    Ed.Open()
    Ed.Select(k.clap)
    noStrip(Drawer, "after the editor closes")
    noErrors()
end)

T.test("drawer writes: a pick writes the right fields live, and Daylight UI's card reads them back", function()
    local _, ns, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local redraws, keep = 0, ns.Bridge.EditorChanged
    ns.Bridge.EditorChanged = function(...) redraws = redraws + 1; return keep(...) end
    local log, unspy = spyWrites(AB)
    local look = dump({ pieceOf(k.clap).glowStyle, pieceOf(k.clap).shape, pieceOf(k.clap).look })
    -- While on cooldown: see-through to hidden.
    wordOf(Drawer, 2, "action"):Click()
    pick(Drawer, "hide")
    T.eq(table.concat(log, ","), "onCd", "only the field that changed")
    T.eq(pieceOf(k.clap).onCd, "hide", "saved at once")
    T.eq(cardReads(AB, "onCd"), "hide", "Daylight UI's card reads it back")
    T.eq(redraws, 1, "the editor redrew")
    T.isnil(Drawer.Slot(), "the panel closes")
    T.eq(said(Drawer), "When ready, glow.\nWhile on cooldown, hide.", "drawn again from the layout")
    -- When ready to when castable again: the glow moves, its color with it.
    for i = #log, 1, -1 do log[i] = nil end
    wordOf(Drawer, 1, "moment"):Click()
    pick(Drawer, "usable")
    T.eq(table.concat(log, ","), "readyGlow,usableGlow,usableGlowColor")
    T.isnil(pieceOf(k.clap).readyGlow, "the ready glow is off (Daylight UI drops its default)")
    T.eq(pieceOf(k.clap).usableGlow, true)
    T.eq(pieceOf(k.clap).usableGlowColor[2], GOLD[2], "in gold")
    T.eq(cardReads(AB, "usableGlow"), true, "the card's Glow when usable")
    T.eq(cardReads(AB, "readyGlow"), false, "and its Glow")
    -- A new line writes once both blanks are filled.
    for i = #log, 1, -1 do log[i] = nil end
    addLink(Drawer, "line"):Click()
    pick(Drawer, "unusable")
    T.eq(#log, 0, "half a line writes nothing")
    T.eq(sentences(Drawer)[3].said, "When it can't be used, choose what happens.")
    wordOf(Drawer, 3, "action"):Click()
    pick(Drawer, "hide")
    T.eq(table.concat(log, ","), "onUnusable")
    T.eq(cardReads(AB, "onUnusable"), "hide", "the card's Not usable")
    T.eq(dump({ pieceOf(k.clap).glowStyle, pieceOf(k.clap).shape, pieceOf(k.clap).look }), look,
        "glow style, shape and look untouched")
    unspy()
    ns.Bridge.EditorChanged = keep
    noErrors()
end)

T.test("drawer writes: the see-through amount, a sound and a glow color", function()
    local _, _, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    fadeWord(Drawer):Click()
    typeBox("25")
    T.eq(pieceOf(k.clap).cdAlpha, 0.25, "Fade to 25%")
    T.eq(cardReads(AB, "cdAlpha"), 0.25)
    T.eq(stub.Text(fadeWord(Drawer).text), "25%")
    wordOf(Drawer, 1, "action"):Click()
    pick(Drawer, "sound")
    T.isnil(pieceOf(k.clap).readyGlow, "the glow made way")
    T.truthy(type(pieceOf(k.clap).readySound) == "string" and pieceOf(k.clap).readySound ~= "none", "a sound")
    T.eq(cardReads(AB, "readySound"), pieceOf(k.clap).readySound, "the card's Sound")
    local name = wordOf(Drawer, 1, "sound")
    T.truthy(name and stub.Text(name.text) ~= "", "the sound by name")
    -- A color from the picker.
    local keepPicker = rawget(_G, "ColorPickerFrame")
    local info
    _G.ColorPickerFrame = { SetupColorPickerAndShow = function(_, t) info = t end,
        GetColorRGB = function() return 1, 0, 0 end, HookScript = function() end }
    local ok, err = pcall(function()
        wordOf(Drawer, 1, "action"):Click()
        pick(Drawer, "glow")
        wordOf(Drawer, 1, "color"):Click()
        pick(Drawer, "pick")
        T.truthy(info, "Daylight UI's color picker opened")
        info.swatchFunc()
        T.deq(pieceOf(k.clap).readyGlowColor, { 1, 0, 0 }, "the picked color is saved")
        local word = wordOf(Drawer, 1, "color")
        T.eq(stub.Text(word.text), "#FF0000", "a pick reads as its hex code")
        local r, g, b = word.text:GetTextColor()
        T.deq({ r, g, b }, { 1, 0, 0 }, "in the color it names")
    end)
    _G.ColorPickerFrame = keepPicker
    assert(ok, err)
    noErrors()
end)

T.test("drawer default lines: a line Daylight UI does anyway stays, marked, and writes nothing", function()
    local DUI, _, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local before = db()
    local log, unspy = spyWrites(AB)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "always")
    wordOf(Drawer, 3, "action"):Click()
    pick(Drawer, "show")
    T.eq(#log, 0, "nothing written")
    T.eq(db(), before, "DaylightUIDB deep-equal")
    T.eq(sentences(Drawer)[3].said, "Always show.", "the line stays")
    local notes = blocksWith(Drawer, "default")
    T.eq(#notes, 1, "marked")
    T.eq(notes[1].said, "Daylight already does this.")
    T.eq(notes[1].default, 3, "under its line")
    local t = notes[1].tokens[1]
    T.eq(t.piece.size, "small")
    local label = DUI.API.Colors().LABEL
    T.deq(rgb(t.text), { label[1], label[2], label[3] }, "in LABEL")
    -- A second one, after it.
    addLink(Drawer, "line"):Click()
    pick(Drawer, "unusable")
    wordOf(Drawer, 4, "action"):Click()
    pick(Drawer, "show")
    T.eq(sentences(Drawer)[4].said, "When it can't be used, show.")
    T.eq(#blocksWith(Drawer, "default"), 2)
    T.eq(#log, 0, "still nothing written")
    -- Another write keeps them.
    wordOf(Drawer, 2, "action"):Click()
    pick(Drawer, "hide")
    T.eq(table.concat(log, ","), "onCd")
    T.eq(said(Drawer), "When ready, glow.\nWhile on cooldown, hide.\nAlways show."
        .. "\nWhen it can't be used, show.", "they stay through a write")
    -- A default line changed to something else writes, and reads back from the layout.
    for i = #log, 1, -1 do log[i] = nil end
    wordOf(Drawer, 4, "action"):Click()
    pick(Drawer, "hide")
    T.eq(table.concat(log, ","), "onUnusable")
    T.eq(pieceOf(k.clap).onUnusable, "hide")
    T.eq(#blocksWith(Drawer, "default"), 1, "only Always show is marked now")
    -- A later line that overrides a default one: the default one goes.
    addLink(Drawer, "line"):Click()
    pick(Drawer, "unusable")
    wordOf(Drawer, #sentences(Drawer), "action"):Click()
    pick(Drawer, "show")
    T.isnil(pieceOf(k.clap).onUnusable, "show wins, back to Daylight UI's default")
    T.eq(#blocksWith(Drawer, "default"), 2)
    -- It goes when another spell is picked, as an unfinished line does.
    Ed.Select(k.rage)
    Ed.Select(k.clap)
    T.eq(#blocksWith(Drawer, "default"), 0, "gone with another pick")
    T.eq(said(Drawer), "When ready, glow.\nWhile on cooldown, hide.")
    unspy()
    noErrors()
end)

T.test("drawer writes: removing a line clears its fields", function()
    local _, _, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local log, unspy = spyWrites(AB)
    sentences(Drawer)[1].remove:Click()
    T.eq(table.concat(log, ","), "readyGlow", "the glow, written back to Daylight UI's default")
    T.isnil(pieceOf(k.clap).readyGlow, "its setter drops the default")
    T.eq(cardReads(AB, "readyGlow"), false, "the card's Glow is off")
    T.eq(said(Drawer), "While on cooldown, fade.")
    -- An unfinished line goes without a write.
    addLink(Drawer, "line"):Click()
    local before = db()
    for i = #log, 1, -1 do log[i] = nil end
    sentences(Drawer)[2].remove:Click()
    T.eq(#log, 0, "nothing written")
    T.eq(db(), before, "DaylightUIDB deep-equal")
    T.eq(#sentences(Drawer), 1)
    unspy()
    noErrors()
end)

T.test("drawer: Grammar.Notes appear, small, in LABEL", function()
    local DUI, ns, Drawer, AB, k, set, Ed = editorWorld()
    AB.CdmData.SetSpellValue(set, k.clap, "usableGlow", true)
    Ed.Changed()
    Ed.Select(k.clap)
    local notes = ns.Grammar.Notes(ns.Draft.Rules(k.clap))
    T.eq(#notes, 1, "two glows that can show at once")
    local shownNotes = blocksWith(Drawer, "note")
    T.eq(#shownNotes, 1)
    T.eq(shownNotes[1].said, notes[1].text)
    local t = shownNotes[1].tokens[1]
    T.eq(t.piece.size, "small")
    local label = DUI.API.Colors().LABEL
    T.deq(rgb(t.text), { label[1], label[2], label[3] }, "in LABEL")
    noErrors()
end)

T.test("drawer writes: a refused write leaves DaylightUIDB unchanged and shows the reason", function()
    local DUI, _, Drawer, _, k, set, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 2, "action"):Click()
    local before = db()
    -- The fight starts as the word is picked, before the editor hears of it.
    stub.combat = true
    pick(Drawer, "hide")
    stub.combat = false
    T.eq(db(), before, "DaylightUIDB deep-equal")
    T.eq(Drawer.Refused().why, "combat")
    local lines = blocksWith(Drawer, "refusal")
    T.eq(lines[1].said, Drawer.REFUSED.combat, "the reason, in plain words")
    local bad = DUI.API.Colors().BAD
    T.deq(rgb(lines[1].tokens[1].text), { bad[1], bad[2], bad[3] }, "in BAD")
    T.eq(sentences(Drawer)[2].said, "While on cooldown, fade.", "the layout as it is")
    -- A line Daylight UI's card no longer offers this piece (Gray out on a bar) stays
    -- as it is: it shows in OFF and doesn't stop other writes.
    set.pieces[k.rage].desat = "grey"
    Ed.Changed()
    Ed.Select(k.rage)
    local grayWord = wordOf(Drawer, 1, "action")
    local off = DUI.API.Colors().OFF
    T.deq(rgb(grayWord.text), { off[1], off[2], off[3] }, "a word that doesn't fit is in OFF")
    addLink(Drawer, "line"):Click()
    pick(Drawer, "ready")
    wordOf(Drawer, 2, "action"):Click()
    pick(Drawer, "hide")
    T.isnil(Drawer.Refused(), "written")
    T.eq(pieceOf(k.rage).onReady, "hide")
    T.eq(pieceOf(k.rage).desat, "grey", "the bar's Gray out is left as it is")
    -- Daylight UI's setter won't take Gray out back on a bar: removing it is refused.
    before = db()
    sentences(Drawer)[2].remove:Click()
    T.eq(db(), before, "DaylightUIDB deep-equal")
    T.eq(Drawer.Refused().why, "rejected")
    lines = blocksWith(Drawer, "refusal")
    T.eq(lines[1].said, Drawer.REFUSED.other)
    noErrors()
end)

T.test("drawer group words: shown only when set; + a rule for its whole group adds one, and nothing moves", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.eq(#blocksWith(Drawer, "group"), 0, "no group words while none is set")
    T.eq(#blocksWith(Drawer, "groupHead"), 0, "and no group heading")
    T.truthy(addLink(Drawer, "group"), "behind •••")
    T.eq(Drawer.ADD_GROUP, "A rule for its whole group")
    local before = dump({ clap = pieceOf(k.clap), wall = pieceOf(k.wall), rend = pieceOf(k.rend) })
    addLink(Drawer, "group"):Click()
    T.eq(strip(Drawer).panel, "group:+", "the panel, under •••")
    local heads = {}
    for _, h in ipairs(Drawer.Panel().Heads()) do heads[#heads + 1] = h:GetText() end
    T.eq(table.concat(heads, " "), "WHEN LAYOUT", "the group words in two columns")
    T.eq(stub.Text(strip(Drawer).chip.combat.text), "Only show it in combat", "a row is its plain name")
    local note = ns.Draft.SHARED:format("Rend and Shield Wall")
    T.eq(strip(Drawer).note, note, "the group panel names the others first")
    pick(Drawer, "combat")
    T.eq(pieceOf(k.clap).parent, k.rend, "still in Rend's group")
    T.eq(chainOf(k.rend).combat, true, "the word is on the group")
    T.isnil(chainOf(k.clap), "no group of its own")
    T.eq(dump({ clap = pieceOf(k.clap), wall = pieceOf(k.wall), rend = pieceOf(k.rend) }), before,
        "every piece where it was")
    T.eq(Drawer.Key(), k.clap, "still picked")
    local lines = blocksWith(Drawer, "group")
    T.eq(#lines, 1)
    T.eq(lines[1].said, "Only show it in combat.")
    T.truthy(lines[1].remove:IsShown())
    T.eq(#blocksWith(Drawer, "shared"), 0, "the heading replaces the note under the lines")
    -- Shield Wall reads the same word: it is the group's.
    Ed.Select(k.wall)
    T.eq(blocksWith(Drawer, "group")[1].said, "Only show it in combat.")
    Ed.Select(k.clap)
    blocksWith(Drawer, "group")[1].remove:Click()
    T.falsy((chainOf(k.rend) or {}).combat == true, "removed from the group")
    T.eq(#blocksWith(Drawer, "group"), 0)
    T.eq(#blocksWith(Drawer, "groupHead"), 0)
    -- "where" takes one value; its strip swaps it.
    Ed.Select(k.rage)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "where:instance")
    T.eq(chainOf(k.rage).where, "instance")
    T.eq(blocksWith(Drawer, "group")[1].said, "Only in dungeons and raids.")
    blocksWith(Drawer, "group")[1].tokens[1]:Click()
    T.eq(keysText(strip(Drawer).keys), "combat target group mounted where:instance where:world keep background",
        "the panel's column order, the current one lit")
    T.truthy(strip(Drawer).chip["where:instance"].on)
    pick(Drawer, "where:world")
    T.eq(chainOf(k.rage).where, "world")
    addLink(Drawer, "group"):Click()
    T.eq(keysText(strip(Drawer).keys), "combat target group mounted keep background", "one where at a time")
    noErrors()
end)

T.test("drawer group background: on in Daylight's color, a pick with its opacity, and the card agrees", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    local D = AB.CdmData
    local function block()
        for _, b in ipairs(blocksWith(Drawer, "group")) do
            if b.group == "background" then return b end
        end
    end
    local function said() return block().said end
    local function colorWord()
        for _, t in ipairs(block().tokens) do
            if t.piece and t.piece.word == "color" then return t end
        end
    end
    -- The card's own color, set while the background is off, stays through an EZ-CDM write.
    D.SetChainValue(set, k.clap, "panelColor", { 0, 0, 1, 0.3 })
    Ed.Select(k.clap)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "target")
    T.deq(D.ChainValue(set, k.clap, "panelColor"), { 0, 0, 1, 0.3 }, "off: the card's color is left alone")
    D.SetChainValue(set, k.clap, "panelColor", D.CHAIN.panelColor)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "background")
    T.eq(D.ChainValue(set, k.clap, "panel"), true, "the card's Show")
    T.deq(D.ChainValue(set, k.clap, "panelColor"), D.CHAIN.panelColor, "Daylight's color")
    T.eq(said(), "Put a background behind the group in Daylight's color.")
    T.deq(ns.Draft.Rules(k.clap).group.background, true)
    -- A pick from Daylight UI's picker, with its opacity bar.
    local keepPicker = rawget(_G, "ColorPickerFrame")
    local info
    _G.ColorPickerFrame = { SetupColorPickerAndShow = function(_, t) info = t end,
        GetColorRGB = function() return 1, 0, 0 end, GetColorAlpha = function() return 0.5 end,
        HookScript = function() end }
    local ok, err = pcall(function()
        colorWord():Click()
        pick(Drawer, "pick")
        T.truthy(info and info.hasOpacity, "the picker opens with its opacity bar")
        info.swatchFunc()
        T.deq(D.ChainValue(set, k.clap, "panelColor"), { 1, 0, 0, 0.5 }, "the card's Color, opacity kept")
        T.eq(said(), "Put a background behind the group in #FF0000.")
        T.deq(ns.Draft.Rules(k.clap).group.background, { 1, 0, 0, 0.5 }, "read back from the card")
    end)
    _G.ColorPickerFrame = keepPicker
    assert(ok, err)
    -- Back to Daylight's color.
    colorWord():Click()
    pick(Drawer, "default")
    T.deq(D.ChainValue(set, k.clap, "panelColor"), D.CHAIN.panelColor)
    T.eq(said(), "Put a background behind the group in Daylight's color.")
    -- A color the card picks reads in the sentence; taking the sentence out turns
    -- the background off and leaves the color to the card.
    D.SetChainValue(set, k.clap, "panelColor", { 0, 1, 0, 0.8 })
    Drawer.Refresh()
    T.eq(said(), "Put a background behind the group in #00FF00.")
    block().remove:Click()
    T.eq(D.ChainValue(set, k.clap, "panel"), false, "off")
    T.deq(D.ChainValue(set, k.clap, "panelColor"), { 0, 1, 0, 0.8 }, "the card keeps its color")
    noErrors()
end)

T.test("drawer group words: a heading over them names every spell in the group", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "target")
    local heads = blocksWith(Drawer, "groupHead")
    T.eq(#heads, 1)
    T.eq(heads[1].said, "For its whole group: Rend, Thunder Clap, Shield Wall", "the group's spells, in Daylight UI's order")
    local t = heads[1].tokens[1]
    T.eq(t.piece.size, "small")
    local label = DaylightUI.API.Colors().LABEL
    T.deq(rgb(t.text), { label[1], label[2], label[3] }, "in LABEL")
    -- Over the group lines.
    local order = {}
    for _, b in ipairs(body(Drawer)) do
        if b.groupHead then order[#order + 1] = "head" elseif b.group then order[#order + 1] = "line" end
    end
    T.eq(table.concat(order, " "), "head line", "the heading sits over the group lines")
    -- A spell alone.
    Ed.Select(k.rage)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "combat")
    T.eq(blocksWith(Drawer, "groupHead")[1].said, "For this spell:", "alone")
    noErrors()
end)

T.test("drawer group rule: a faint line shows only with the group section", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.eq(#blocksWith(Drawer, "divider"), 0, "no rule without a group section")
    addLink(Drawer, "group"):Click()
    pick(Drawer, "target")
    local rules = blocksWith(Drawer, "divider")
    T.eq(#rules, 1, "one rule with a group section")
    T.eq(rules[1].line:GetHeight(), 1, "Daylight UI's 1 px rule")
    local order = {}
    for _, b in ipairs(body(Drawer)) do
        if b.divider then order[#order + 1] = "rule" elseif b.groupHead then order[#order + 1] = "head" end
    end
    T.eq(table.concat(order, " "), "rule head", "the rule sits over the group heading")
    -- A refill reuses it.
    Ed.Select(k.rage)
    Ed.Select(k.clap)
    T.eq(#blocksWith(Drawer, "divider"), 1, "never piles up")
    blocksWith(Drawer, "group")[1].remove:Click()
    T.eq(#blocksWith(Drawer, "divider"), 0, "gone with the section")
    noErrors()
end)

T.test("drawer form words: + hide it in a form adds one, its strip swaps it, remove drops it", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local forms = ns.Grammar.Kind(k.clap).forms
    T.truthy(forms and #forms >= 2, "a warrior's stances")
    addLink(Drawer, "form"):Click()
    pick(Drawer, forms[1])
    T.eq(pieceOf(k.clap)["hideIn" .. forms[1]], true)
    local line = blocksWith(Drawer, "form")[1]
    T.truthy(line.said:find("^Hide it while I'm in "), line.said)
    line.tokens[#line.tokens - 1]:Click()
    pick(Drawer, forms[2])
    T.isnil(pieceOf(k.clap)["hideIn" .. forms[1]], "swapped")
    T.eq(pieceOf(k.clap)["hideIn" .. forms[2]], true)
    blocksWith(Drawer, "form")[1].remove:Click()
    T.isnil(pieceOf(k.clap)["hideIn" .. forms[2]], "dropped")
    noErrors()
end)

T.test("drawer writes: a glow color back to the accent writes nil on Daylight UI 2.2.6 (API 1.15)", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 1, "color"):Click()
    pick(Drawer, "accent")
    T.isnil(pieceOf(k.clap).readyGlowColor, "the accent again")
    T.eq(pieceOf(k.clap).readyGlow, true, "still lit")
    T.eq(#blocksWith(Drawer, "notice"), 0, "no note")
    T.eq(sentences(Drawer)[1].said, "When ready, glow.")
    noErrors()
end)

T.test("drawer writes: on API 1.14 a glow color back to the accent says Daylight UI can't, small, in LABEL", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    DUI.API.minor = 14
    Ed.Select(k.clap)
    local before = db()
    wordOf(Drawer, 1, "color"):Click()
    pick(Drawer, "accent")
    T.eq(db(), before, "nothing written")
    local notes = blocksWith(Drawer, "notice")
    T.eq(#notes, 1)
    T.eq(notes[1].said, "Thunder Clap: Daylight UI can't set a glow back to the accent color, so it stays gold.")
    local label = DUI.API.Colors().LABEL
    T.deq(rgb(notes[1].tokens[1].text), { label[1], label[2], label[3] })
    Ed.Select(k.rage)
    Ed.Select(k.clap)
    T.eq(#blocksWith(Drawer, "notice"), 0, "gone with another pick")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- More conditions, step 2: buff extras and What it shows
-- ---------------------------------------------------------------------

-- The What it shows sentence and its word.
local function showsWord(Drawer)
    local b = blockWith(Drawer, "shows")
    for _, t in ipairs(b and b.tokens or {}) do
        if t.piece and t.piece.word == "shows" then return t, b end
    end
end

T.test("drawer shows: What it shows reads the card's pick, and a pick writes it live", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    Ed.Select(k.clap)
    local w, b = showsWord(Drawer)
    T.truthy(w, "a game piece takes What it shows")
    T.eq(b.said, "Show its cooldown.", "set to Cooldown")
    T.eq(cardReads(AB, "track"), "cooldown", "the card reads the same")
    w:Click()
    T.eq(strip(Drawer).panel, "shows", "the panel, under its word")
    T.eq(keysText(strip(Drawer).keys), "both cooldown buff", "the card's three, in its order")
    T.truthy(strip(Drawer).chip.cooldown.on, "the current one lit")
    local log, unspy = spyWrites(AB)
    pick(Drawer, "both")
    unspy()
    T.eq(table.concat(log, ","), "track", "only the pick")
    T.eq(cardReads(AB, "track"), "both", "Daylight UI's card reads it back")
    -- Thunder Clap's aura is a debuff on its targets (AuraLinks.spells).
    T.eq(select(2, showsWord(Drawer)).said, "Show its debuff, then its cooldown.")
    -- Buff only drops the lines a buff doesn't take, as the card clears them.
    pick(Drawer, "buff")
    T.eq(pieceOf(k.clap).track, "buff")
    T.eq(#sentences(Drawer), 0, "ready and cooldown lines went")
    T.isnil(pieceOf(k.clap).readyGlow); T.isnil(pieceOf(k.clap).onCd)
    -- A weapon enchant has no such row.
    AB.CdmData.AddPiece(set, "mainhand", "icon", 300, 0)
    Ed.Changed()
    Ed.Select("mainhand")
    T.isnil(showsWord(Drawer), "nothing to pick")
    noErrors()
end)

T.test("drawer buff extras: hide the sweep, color it (with its alpha), offered as the card does", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    AB.CdmData.AddPiece(set, k.shout, "icon", 300, 0)
    Ed.Changed()
    Ed.Select(k.shout)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "up")
    wordOf(Drawer, 1, "action"):Click()
    T.truthy(strip(Drawer).chip.nosweep and strip(Drawer).chip.tint, "both sweep words while active")
    T.eq(stub.Text(strip(Drawer).chip.nosweep.text), "Hide the sweep", "its plain name, capitalized")
    pick(Drawer, "nosweep")
    T.eq(pieceOf(k.shout).noDurationSwipe, true, "written live")
    T.eq(sentences(Drawer)[1].said, "While active, hide the sweep.")
    local keepPicker = rawget(_G, "ColorPickerFrame")
    local info
    _G.ColorPickerFrame = { SetupColorPickerAndShow = function(_, t) info = t end,
        GetColorRGB = function() return 0, 0, 1 end, GetColorAlpha = function() return 0.5 end,
        HookScript = function() end }
    local ok, err = pcall(function()
        pick(Drawer, "tint")
        T.isnil(pieceOf(k.shout).noDurationSwipe, "the sweep is back")
        T.eq(sentences(Drawer)[1].said, "While active, color the sweep.")
        T.eq(optionsText(Drawer, 1), "Color: accent", "its color in the Options row")
        wordOf(Drawer, 1, "color"):Click()
        pick(Drawer, "pick")
        T.truthy(info and info.hasOpacity, "the picker shows its opacity bar")
        info.swatchFunc()
        T.deq(pieceOf(k.shout).activeColor, { 0, 0, 1, 0.5 }, "color and alpha saved")
        T.deq(cardReads(AB, "activeColor"), { 0, 0, 1, 0.5 }, "the card's Highlight color")
    end)
    _G.ColorPickerFrame = keepPicker
    assert(ok, err)
    -- A bar: no sweep words; flash once Buff missing shows. The icon's color stays
    -- in the layout as an unfit line, so start the bar clean.
    pieceOf(k.shout).activeColor = nil
    AB.CdmData.SetShape(set, k.shout, "bar")
    Ed.Changed()
    Ed.Select(k.rage); Ed.Select(k.shout)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "missing")
    wordOf(Drawer, 1, "action"):Click()
    T.falsy(strip(Drawer).chip.flash, "not before Buff missing shows")
    pick(Drawer, "show")
    T.eq(pieceOf(k.shout).missing, true)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "missing")
    wordOf(Drawer, 2, "action"):Click()
    pick(Drawer, "flash")
    T.eq(pieceOf(k.shout).inactiveFlash, true, "the card's Flash")
    T.eq(cardReads(AB, "inactiveFlash"), true)
    noErrors()
end)

-- ---------------------------------------------------------------------
-- More conditions, step 3: look words
-- ---------------------------------------------------------------------

-- The glow style sentence's word, and its block.
local function styleWord(Drawer)
    local b = blockWith(Drawer, "style")
    for _, t in ipairs(b and b.tokens or {}) do
        if t.piece and t.piece.word == "style" then return t, b end
    end
end

T.test("drawer style: no spell style line; a line with no style names the spell's", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.isnil(styleWord(Drawer), "no Other glows use ... line")
    T.isnil(blockWith(Drawer, "style"))
    T.eq(optionsText(Drawer, 1), "Style: " .. ns.Grammar.StyleName("comet") .. " \194\183 Color: #FFD100 \194\183 Brightness: 100%",
        "the spell's saved Comet, by name")
    Ed.Select(k.rage)
    T.isnil(styleWord(Drawer), "Bloodrage doesn't glow")
    noErrors()
end)

T.test("drawer style: each glow line has its own style word, written live", function()
    local DUI, ns, Drawer, AB, k, _, Ed = editorWorld()
    AB.CdmData.SetSpellValue(AB.CdmData.Ensure(1), k.clap, "glowStyle", "breathe")
    Ed.Select(k.clap)
    local breathe = ns.Grammar.StyleName("breathe")
    T.eq(sentences(Drawer)[1].said, "When ready, glow.")
    T.eq(optionsText(Drawer, 1), "Style: " .. breathe .. " \194\183 Color: #FFD100 \194\183 Brightness: 100%", "the spell's style, by name")
    wordOf(Drawer, 1, "style"):Click()
    T.eq(DUI.Widgets.menuOwner, wordOf(Drawer, 1, "style"), "Daylight UI's menu, under its Options value")
    local want = {}
    for _, st in ipairs(ns.Bridge.GlowStyles()) do
        if not ns.Bridge.GLOW_MOVED[st.key] then want[#want + 1] = st.key end
    end
    T.eq(keysText(strip(Drawer).keys), keysText(want), "the styles EZ-CDM offers, nothing else")
    T.truthy(strip(Drawer).chip.breathe.check:IsShown(), "the spell's style ticked, in use")
    pick(Drawer, "twinkle")
    local profile = ns.Bridge.ProfileOf(1)
    T.deq(EZCDMDB.glowStyle[profile][k.clap], { ready = "twinkle" }, "EZ-CDM's, by moment")
    T.eq(pieceOf(k.clap).glowStyle, "breathe", "the piece's own style untouched")
    T.eq(sentences(Drawer)[1].said, "When ready, glow.")
    T.eq(optionsText(Drawer, 1), "Style: Twinkle \194\183 Color: #FFD100 \194\183 Brightness: 100%")
    -- The spell's style again: the line follows the spell once more.
    wordOf(Drawer, 1, "style"):Click()
    pick(Drawer, "breathe")
    T.isnil(EZCDMDB.glowStyle[profile], "cleared")
    T.eq(sentences(Drawer)[1].said, "When ready, glow.")
    -- Another action drops the style; a line that isn't a glow has no style word.
    pick(Drawer, "circle")
    wordOf(Drawer, 1, "action"):Click()
    pick(Drawer, "sound")
    T.isnil(wordOf(Drawer, 1, "style"), "no style on a sound")
    T.isnil(EZCDMDB.glowStyle[profile], "its style went with the glow")
    noErrors()
end)

T.test("drawer look: the cooldown's sweep and the almost-ready color, on cooldowns only", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "line"):Click()
    T.truthy(strip(Drawer).chip.almost, "a cooldown icon takes almost ready")
    pick(Drawer, "almost")
    wordOf(Drawer, 3, "action"):Click()
    T.eq(keysText(strip(Drawer).keys), "numbers")
    pick(Drawer, "numbers")
    T.eq(pieceOf(k.clap).look.low, true, "the card's Color when almost ready")
    T.eq(sentences(Drawer)[3].said, "When almost ready, color the numbers for the last 3 seconds.",
        "Daylight UI's own seconds")
    T.eq(optionsText(Drawer, 3), "Color: Daylight's color", "and its color")
    wordOf(Drawer, 3, "seconds"):Click()
    T.truthy(strip(Drawer).panel, "the panel, under its word")
    T.eq(#strip(Drawer).keys, 10, "1 to 10, as the card's slider")
    pick(Drawer, 5)
    T.eq(pieceOf(k.clap).look.lowAt, 5)
    wordOf(Drawer, 3, "color"):Click()
    T.eq(keysText(strip(Drawer).keys), "default pick")
    T.eq(stub.Text(strip(Drawer).chip.default.text), "Daylight's color")
    menuAway(Drawer)
    -- The cooldown's sweep.
    wordOf(Drawer, 2, "action"):Click()
    T.truthy(strip(Drawer).chip.nosweep and strip(Drawer).chip.nogcd, "both sweep words on cooldown")
    pick(Drawer, "nogcd")
    T.eq(pieceOf(k.clap).noGcd, true, "the card's Hide on global cooldown")
    -- A buff alone: no almost ready, though the card offers it there.
    AB.CdmData.AddPiece(set, k.shout, "icon", 300, 0)
    Ed.Changed()
    Ed.Select(k.shout)
    addLink(Drawer, "line"):Click()
    T.falsy(strip(Drawer).chip.almost, "only a spell cooldown's numbers take the color")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The one you last clicked is on top
-- ---------------------------------------------------------------------

-- Every script on a frame, by name.
local SCRIPT_NAMES = { "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnClick", "OnShow", "OnHide", "OnEvent",
    "OnUpdate", "OnKeyDown" }
local function scriptsOf(f)
    local out = {}
    for _, name in ipairs(SCRIPT_NAMES) do out[name] = f:GetScript(name) or false end
    return out
end

-- A mouse press with the mouse over f (nil: over nothing of EZ-CDM's).
local function press(f)
    if f then stub.MouseEnter(f) end
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    if f then stub.MouseLeave(f) end
end

T.test("drawer layers: a press over EZ-CDM lifts it, a press elsewhere lowers it", function()
    local _, ns, Drawer, AB, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local card = AB.CdmCard.Frame()
    local o = Ed.Overlay()
    local d, clip, tab, block = Drawer.Frame(), Drawer.Clip(), Drawer.Tab(), ns.Start.Frame()
    local function under()
        return not Drawer.Front() and d:GetFrameStrata() == o:GetFrameStrata()
            and tab:GetFrameStrata() == o:GetFrameStrata() and block:GetFrameStrata() == o:GetFrameStrata()
    end
    local function over()
        return Drawer.Front() and d:GetFrameStrata() == Drawer.LIFT and clip:GetFrameStrata() == Drawer.LIFT
            and tab:GetFrameStrata() == Drawer.LIFT and block:GetFrameStrata() == Drawer.LIFT
    end
    T.truthy(card:IsShown(), "Daylight UI's card shows for the pick")
    T.truthy(under(), "under the card to start with")
    T.truthy(Drawer.Watch():IsEventRegistered("GLOBAL_MOUSE_DOWN"), "EZ-CDM's own frame hears the press")
    press(clip)
    T.truthy(over(), "a press on the drawer: EZ-CDM's frames go above the card")
    T.eq(card:GetFrameStrata(), o:GetFrameStrata(), "the card itself is left as it was")
    T.eq(Drawer.LIFT, "FULLSCREEN", "under Daylight UI's menus (FULLSCREEN_DIALOG)")
    press(card)
    T.truthy(under(), "a press on Daylight UI's card: back under it")
    press(block)
    T.truthy(over(), "a press on the start block")
    press(nil)
    T.truthy(under(), "a press anywhere else")
    press(tab)
    T.truthy(over(), "a press on the tab")
    -- Only a press decides: the editor's redraw and pick leave it as it is.
    Ed.Draw()
    Ed.Select(k.rage)
    T.truthy(over(), "Daylight UI's redraw leaves it on top")
    -- A pick that writes keeps it on top too.
    Ed.Select(k.clap)
    wordOf(Drawer, 2, "action"):Click()
    pick(Drawer, "hide")
    T.eq(pieceOf(k.clap).onCd, "hide", "the pick wrote")
    T.truthy(over(), "its own write keeps it on top")
    -- A folded drawer is no target: the press is on what lies there.
    Drawer.Tab():Click()
    stub.RunOnUpdate(Drawer.Slide().driver, 1)
    clip.__over = true
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    clip.__over = nil
    T.truthy(under(), "a folded drawer's spot doesn't lift it")
    Ed.Close()
    T.falsy(Drawer.Front(), "the editor's close resets it")
    T.falsy(Drawer.Watch():IsEventRegistered("GLOBAL_MOUSE_DOWN"), "and stops listening")
    Ed.Open()
    T.truthy(under(), "and it opens under the card")
    noErrors()
end)

T.test("drawer layers: hover changes nothing", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    for _, f in ipairs({ Drawer.Frame(), Drawer.Clip(), Drawer.Tab(), ns.Start.Frame() }) do
        stub.MouseEnter(f)
        T.falsy(Drawer.Front(), "a hover doesn't lift it")
        stub.MouseLeave(f)
    end
    press(Drawer.Clip())
    for _, f in ipairs({ Ed.Overlay(), Ed.Tray() }) do
        stub.MouseEnter(f)
        stub.MouseLeave(f)
    end
    T.truthy(Drawer.Front(), "a hover on Daylight UI's frames doesn't lower it")
    noErrors()
end)

T.test("drawer layers: Daylight UI's frames' scripts are unchanged", function()
    local _, ns, _, AB, k = layoutWorld()
    local Ed = AB.CdmEditor
    -- Daylight UI's own editor and card, built with no EZ-CDM hook on them yet.
    local keepDrawer, keepStart = ns.Drawer.Attach, ns.Start.Attach
    ns.Drawer.Attach, ns.Start.Attach = function() end, function() end
    Ed.Open()
    Ed.Select(k.clap)
    local frames = { overlay = Ed.Overlay(), tray = Ed.Tray(), card = AB.CdmCard.Frame() }
    local before = {}
    for name, f in pairs(frames) do before[name] = scriptsOf(f) end
    Ed.Close()
    ns.Drawer.Attach, ns.Start.Attach = keepDrawer, keepStart
    -- EZ-CDM on, pressed, hovered and clicked.
    Ed.Open()
    Ed.Select(k.clap)
    press(ns.Drawer.Clip())
    press(nil)
    press(ns.Start.Frame())
    wordOf(ns.Drawer, 1, "moment"):Click()
    for name, f in pairs(frames) do
        local now = scriptsOf(f)
        for script, fn in pairs(before[name]) do
            T.eq(now[script], fn, name .. "'s " .. script .. " is untouched")
        end
        T.falsy(f:IsEventRegistered("GLOBAL_MOUSE_DOWN"), name .. " doesn't hear the press for EZ-CDM")
    end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Polish seen in the screenshots
-- ---------------------------------------------------------------------

T.test("drawer buttons: Add a line (the main one), Recipes, •••, a gap apart", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local b = blockWith(Drawer, "adds")
    local words = {}
    for _, t in ipairs(b.tokens) do words[#words + 1] = t.piece.word end
    T.eq(table.concat(words, " "), "line recipe more")
    T.eq(stub.Text(b.tokens[1].text), "Add a line")
    T.eq(stub.Text(b.tokens[2].text), "Recipes")
    T.eq(stub.Text(b.tokens[3].text), "•••")
    for i = 2, 3 do
        local _, rel, _, x = b.tokens[i]:GetPoint(1)
        T.eq(rel, b.tokens[i - 1], "beside the one before")
        T.eq(x, DUI.Win.Parts.GAP, "a gap apart")
    end
    noErrors()
end)

T.test("drawer buttons: ••• holds the rare actions that apply, in order", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "more"):Click()
    local W = DaylightUI.Widgets
    local keys = {}
    for i = 1, W.MENU_MAX_ROWS do
        local r = W.MenuRow(i)
        if r and r:IsShown() and r.key ~= nil then keys[#keys + 1] = r.key end
    end
    W.CloseMenu()
    T.eq(table.concat(keys, " "), "group form report settings", "a warrior has stances, so form too; settings last")
    noErrors()
end)

T.test("drawer polish: plain words are one run per line, so a gap is one space", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local hint
    for _, b in ipairs(Drawer.Parts().stripStack.pieces) do
        if b:IsShown() and b.hint then hint = b end
    end
    T.eq(hint.said, Drawer.HINT)
    local shown = {}
    for _, t in ipairs(hint.tokens) do shown[#shown + 1] = stub.Text(t.text) end
    T.deq(shown, { Drawer.HINT }, "one font string, Daylight UI's own spacing")
    noErrors()
end)

-- Records each list Daylight UI's menu opens with. Returns the record and its undo.
local function spyMenu()
    local W, seen = DaylightUI.Widgets, {}
    local keep = W.OpenMenu
    W.OpenMenu = function(owner, keys, values, current, onPick, ...)
        seen.keys, seen.values, seen.current, seen.onPick = keys, values, current, onPick
        return keep(owner, keys, values, current, onPick, ...)
    end
    return seen, function() W.OpenMenu = keep end
end

-- Picks key in Daylight UI's open menu: its row while in view, else the menu's own
-- pick as its row would call it.
local function menuPick(Drawer, seen, key)
    local row = strip(Drawer).chip[key]
    if row then return row:Click() end
    DaylightUI.Widgets.CloseMenu()
    seen.onPick(key)
end

T.test("drawer sound menu: a pick previews the sound and still picks it", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 1, "action"):Click()
    pick(Drawer, "sound")
    T.eq(optionsText(Drawer, 1):match("^Sound: ") and true, true, "the sound in the Options row")
    local played = {}
    local keep = DUI.Sound.Alert
    DUI.Sound.Alert = function(key) played[#played + 1] = key; return keep(key) end
    local seen, unspy = spyMenu()
    wordOf(Drawer, 1, "sound"):Click()
    T.eq(DUI.Widgets.menuOwner, wordOf(Drawer, 1, "sound"), "Daylight UI's menu")
    local kinds, keys = {}, seen.keys
    for _, key in ipairs(keys) do
        local kind = tostring(key):match("^(%a+):") or key
        if not kinds[kind] then kinds[kind] = key end
    end
    T.truthy(kinds.kit or kinds.file, "the list holds kit or file sounds")
    T.truthy(kinds.dui, "the list holds Daylight UI's own files")
    for _, kind in ipairs({ "kit", "file", "dui", "lsm" }) do
        local key = kinds[kind]
        if key then
            played = {}
            if not DUI.Widgets.menuOwner then wordOf(Drawer, 1, "sound"):Click() end
            menuPick(Drawer, seen, key)
            stub.RunTimers()
            T.deq(played, { key }, kind .. " plays its own key once")
            T.eq(pieceOf(k.clap).readySound, key, kind .. " still picks")
        end
    end
    -- None plays nothing but still picks.
    played = {}
    if not DUI.Widgets.menuOwner then wordOf(Drawer, 1, "sound"):Click() end
    menuPick(Drawer, seen, "none")
    stub.RunTimers()
    T.deq(played, {}, "None is silent")
    T.truthy(pieceOf(k.clap).readySound == nil or pieceOf(k.clap).readySound == "none", "None still picks")
    unspy()
    DUI.Sound.Alert = keep
    noErrors()
end)

T.test("drawer polish: the group words' panel holds every row inside its width", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    -- The group words are the longest names.
    addLink(Drawer, "group"):Click()
    local P = Drawer.Panel()
    local width = P.Frame():GetWidth()
    T.truthy(#P.Rows() == 8, "every group word")
    for _, r in ipairs(P.Rows()) do
        local _, _, _, x = r:GetPoint(1)
        T.truthy(x + r:GetWidth() <= width + 0.5, stub.Text(r.text) .. " inside the panel")
        T.truthy(r.text:GetStringWidth() <= r:GetWidth(), stub.Text(r.text) .. " fits its row")
    end
    noErrors()
end)

T.test("drawer: EZ-CDM's up glow on a holder piece reads as the line, with its ring note", function()
    local DUI, ns, Drawer, AB, k, set = layoutWorld()
    local D = AB.CdmData
    local RED = { 1, 0, 0 }
    local W = ns.Grammar.WORDING
    D.AddPiece(set, k.shout, "icon", 300, 0)
    CW.Setting("BuffIconCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    CW.Setting("BuffBarCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    D.SetSpellValue(set, k.shout, "upGlow", true)
    D.SetSpellValue(set, k.shout, "upGlowColor", RED)
    D.Changed(); AB.CdmRows.Refresh(); stub.RunTimers()
    T.eq(AB.CdmRows.DrawnBy(k.shout), "aura icon", "Daylight UI's aura icon holder draws Battle Shout")
    T.truthy(AB.CdmEditor.Open())
    stub.RunTimers()
    AB.CdmEditor.Select(k.shout)
    -- Daylight UI's own glow, set on its card, reads as the line with no note.
    T.eq(said(Drawer), "While active, glow.")
    T.truthy(optionsText(Drawer, 1):find("Color: #", 1, true), "its color in the Options row")
    T.isnil(blockWith(Drawer, "ezGlow"), "still Daylight UI's glow until the next write")
    T.truthy(ns.Draft.Write(k.shout, ns.Draft.Rules(k.shout)))
    ns.Bridge.EditorChanged(); stub.RunTimers()
    T.deq(ns.Effects.Get(k.shout), RED, "now EZ-CDM's rule")
    T.eq(said(Drawer), "While active, glow.", "the same line")
    local note = blockWith(Drawer, "ezGlow")
    T.truthy(note, "the ring note")
    T.eq(note.said, W.ezGlow)
    T.eq(note.ezGlow, 1, "under its line")
    T.eq(note.tokens[1].piece.size, "small")
    local label = DUI.API.Colors().LABEL
    T.deq(rgb(note.tokens[1].text), { label[1], label[2], label[3] }, "in LABEL")
    T.isnil(blockWith(Drawer, "ezReload"), "lit at once on the buttons made before the rule")
    noErrors()
end)

T.test("drawer: a ring the client won't take yet says it waits for a /reload", function()
    local _, ns, Drawer, AB, k, set = layoutWorld()
    local D = AB.CdmData
    local W = ns.Grammar.WORDING
    D.AddPiece(set, k.shout, "icon", 300, 0)
    CW.Setting("BuffIconCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    CW.Setting("BuffBarCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    D.Changed(); AB.CdmRows.Refresh(); stub.RunTimers()
    for _, btn in ipairs(AB.CdmAuras.Frame(k.shout).buttons) do
        btn.AddAuraShownAnimation = function() error("refused") end
    end
    T.truthy(AB.CdmEditor.Open())
    stub.RunTimers()
    AB.CdmEditor.Select(k.shout)
    T.truthy(ns.Draft.Write(k.shout, { lines = { { moment = "up", action = "glow", value = { 1, 0, 0 } } } }))
    ns.Bridge.EditorChanged(); stub.RunTimers()
    local wait = blockWith(Drawer, "ezReload")
    T.truthy(wait, "the note")
    T.eq(wait.said, W.ezGlowReload)
    T.eq(W.ezGlowReload, "It lights after a /reload. EZ asks for one as the editor closes.")
end)

-- Battle Shout drawn by Daylight UI's aura icon holder, with "While active,
-- glow in red" made EZ-CDM's combat ring. style: a glow style saved first.
local function ringWorld(style)
    local DUI, ns, Drawer, AB, k, set = layoutWorld()
    local D = AB.CdmData
    D.AddPiece(set, k.shout, "icon", 300, 0)
    CW.Setting("BuffIconCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    CW.Setting("BuffBarCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
    D.SetSpellValue(set, k.shout, "upGlow", true)
    D.SetSpellValue(set, k.shout, "upGlowColor", { 1, 0, 0 })
    if style then D.SetSpellValue(set, k.shout, "glowStyle", style) end
    D.Changed(); AB.CdmRows.Refresh(); stub.RunTimers()
    T.eq(AB.CdmRows.DrawnBy(k.shout), "aura icon")
    T.truthy(AB.CdmEditor.Open())
    stub.RunTimers()
    AB.CdmEditor.Select(k.shout)
    T.truthy(ns.Draft.Write(k.shout, ns.Draft.Rules(k.shout)))
    ns.Bridge.EditorChanged(); stub.RunTimers()
    T.truthy(ns.Effects.Get(k.shout), "EZ-CDM's combat ring")
    return DUI, ns, Drawer, AB, k
end

T.test("drawer style: an EZ-ringed piece offers no style, and no second ring note", function()
    local DUI, ns, Drawer = ringWorld()
    local W = ns.Grammar.WORDING
    T.isnil(styleWord(Drawer), "no style word to pick")
    T.isnil(wordOf(Drawer, 1, "style"), "the ring line has no style word of its own")
    T.isnil(blockWith(Drawer, "style"), "no Other glows use ... line")
    T.isnil(blockWith(Drawer, "styleNote"), "no one-style note")
    T.isnil(blockWith(Drawer, "ezRingStyle"), "the line's own note already says it is a ring")
    noErrors()
end)

T.test("drawer style: a saved style on an EZ-ringed piece stays", function()
    local _, ns, Drawer, AB, k = ringWorld("comet")
    T.isnil(styleWord(Drawer), "no style chips")
    local function saved() return AB.CdmData.Get(1).pieces[k.shout].glowStyle end
    T.eq(saved(), "comet", "left as it was")
    -- Another write from the drawer's rules keeps it.
    T.truthy(ns.Draft.Write(k.shout, ns.Draft.Rules(k.shout)))
    T.eq(saved(), "comet", "still Daylight UI's for the piece's other glows")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The fall-off lead and sound (fall-off-lead.md step 3)
-- ---------------------------------------------------------------------

-- fn runs with the game saying which spells are cast on an enemy (C_Spell.IsSpellHarmful).
local function withHarmful(set, fn)
    local keep = C_Spell.IsSpellHarmful
    C_Spell.IsSpellHarmful = function(id) return set[id] == true end
    local ok, err = pcall(fn)
    C_Spell.IsSpellHarmful = keep
    if not ok then error(err, 0) end
end

-- The fall-off notes under the picked piece's lines, by code, in order.
local function fallOffNotes(Drawer)
    local out = {}
    for _, b in ipairs(blocksWith(Drawer, "fallOff")) do out[#out + 1] = b.fallOff end
    return table.concat(out, " ")
end

-- Adds a line on Rend: "When about to fall off", then action.
local function addRecast(Drawer, action)
    addLink(Drawer, "line"):Click()
    pick(Drawer, "recast")
    local n = #sentences(Drawer)
    if not strip(Drawer).chip[action] then wordOf(Drawer, n, "action"):Click() end
    pick(Drawer, action)
    return n
end

T.test("drawer fall-off: the lead and the sound, picked in the drawer, round-trip", function()
    local _, ns, Drawer, AB, k, _, Ed = editorWorld()
    local W = ns.Grammar.WORDING
    withHarmful({ [REND] = true }, function()
        Ed.Select(k.rend)
        local glow = addRecast(Drawer, "glow")
        T.eq(sentences(Drawer)[glow].said, "When about to fall off, glow.", "the lead is no part of the sentence")
        T.eq(optionsText(Drawer, glow), "Alert: " .. W.daylightTiming .. " \194\183 Style: Ring \194\183 Color: accent",
            "no lead yet: Daylight UI's own timing, first")
        T.eq(pieceOf(k.rend).clipGlow, true, "Daylight UI's recast glow")
        wordOf(Drawer, glow, "lead"):Click()
        local box = wordOf(Drawer, glow, "lead")
        T.truthy(box.HasFocus and box:HasFocus(), "Daylight UI's number box in place of the value, with the keyboard")
        T.eq(box:GetText(), "", "blank: Daylight UI's timing")
        T.truthy(optionsOf(Drawer, glow).said:find("A whole number from 1 to 10.", 1, true), "its range beside it")
        typeBox("5")
        T.eq(optionsText(Drawer, glow), "Alert: 5 seconds \194\183 Style: Ring \194\183 Color: accent")
        local profile = ns.Bridge.ProfileOf(1)
        T.deq(EZCDMDB.fallOff[profile][k.rend], { lead = 5 }, "EZ-CDM's rule")
        -- A sound on the same moment takes the piece's lead, and joins the glow's line.
        local sound = addRecast(Drawer, "sound")
        T.eq(#sentences(Drawer), glow, "one line, two actions")
        sound = glow
        T.eq(sentences(Drawer)[glow].said, "When about to fall off, glow and play a sound.")
        T.eq(optionsText(Drawer, glow):match("^Alert: 5 seconds") and true, true, "the lead once, first")
        local rule = EZCDMDB.fallOff[profile][k.rend]
        T.eq(rule.lead, 5)
        T.truthy(type(rule.sound) == "string" and rule.sound ~= "none", "the first sound")
        local rules = ns.Draft.Rules(k.rend)
        T.eq(select(2, ns.Draft.Write(k.rend, rules)).changes, 0, "read back and written again: no change")
        -- The lead is one per piece: a pick on either line sets both.
        wordOf(Drawer, sound, "lead"):Click()
        typeBox("8")
        T.eq(optionsText(Drawer, glow):match("^Alert: 8 seconds") and true, true)
        T.eq(EZCDMDB.fallOff[profile][k.rend].lead, 8)
        -- Out of range: nothing written, the box stays with its range in BAD.
        wordOf(Drawer, sound, "lead"):Click()
        typeBox("11")
        T.eq(EZCDMDB.fallOff[profile][k.rend].lead, 8, "11 writes nothing")
        T.truthy(isBox(wordOf(Drawer, sound, "lead")), "the box stays")
        -- Back to Daylight UI's timing: the sound stays, the lead goes.

        wordOf(Drawer, sound, "lead"):SetFocus()
        typeBox("")
        T.isnil(EZCDMDB.fallOff[profile][k.rend].lead)
        T.eq(EZCDMDB.fallOff[profile][k.rend].sound, rule.sound)
        T.eq(sentences(Drawer)[sound].said, "When about to fall off, glow and play a sound.")
        T.eq(optionsText(Drawer, glow):match("^Alert: " .. W.daylightTiming) and true, true)
        -- Moved to another moment, a line drops its lead.
        wordOf(Drawer, glow, "lead"):Click()
        typeBox("3")
        wordOf(Drawer, glow, "moment"):Click()
        pick(Drawer, "up")
        T.isnil(ns.Draft.Rules(k.rend).lines[glow] and ns.Draft.Rules(k.rend).lines[glow].at)
    end)
    noErrors()
end)

T.test("drawer fall-off: each limit note shows only on the right piece kinds", function()
    local _, ns, Drawer, AB, k, set, Ed = editorWorld()
    local W = ns.Grammar.WORDING
    withHarmful({ [REND] = true }, function()
        -- Rend: the game's own icon draws it, a debuff you cast on the target.
        Ed.Select(k.rend)
        local glow = addRecast(Drawer, "glow")
        T.eq(fallOffNotes(Drawer), "own target", "Daylight's timing: Daylight UI's own handling")
        local notes = blocksWith(Drawer, "fallOff")
        T.eq(notes[1].said, W.fallOff.own)
        T.eq(notes[1].said, "Counts from your own cast.")
        T.eq(notes[2].said, "One timer per spell, not per target.")
        T.eq(notes[1].tokens[1].piece.size, "small")
        T.eq(notes[1].tokens[1].piece.color, "LABEL")
        -- A lead is EZ-CDM's rule. Daylight UI's buff moments cover Rend (its state
        -- reads down), so the clock runs from the landing and stops on a drop.
        T.eq(ns.Bridge.BuffState(k.rend), false, "Rend's state: down")
        wordOf(Drawer, glow, "lead"):Click()
        typeBox("5")
        T.eq(fallOffNotes(Drawer), "lands target", "a rule of EZ-CDM's, on the buff moments")
        T.eq(blocksWith(Drawer, "fallOff")[1].said, W.fallOff.lands)
        T.eq(blocksWith(Drawer, "fallOff")[1].said, "Counts from when it lands, and stops if it falls off early.")
        -- A second line on the same moment adds no second set of notes.
        addRecast(Drawer, "sound")
        T.eq(fallOffNotes(Drawer), "lands target", "once per piece")
        -- Back to Daylight UI's timing, the sound alone is still a rule.
        wordOf(Drawer, glow, "lead"):Click()
        typeBox("")
        T.eq(fallOffNotes(Drawer), "lands target", "a sound")
        -- Shield Wall: Daylight UI's holder draws its buff over the cooldown. No
        -- option needs its up or down, so no buff moment covers it.
        Ed.Select(k.wall)
        addRecast(Drawer, "glow")
        T.eq(AB.CdmRows.DrawnBy(k.wall), "aura and cooldown icon")
        T.eq(fallOffNotes(Drawer), "own early")
        wordOf(Drawer, #sentences(Drawer), "lead"):Click()
        typeBox("5")
        local _, _, from = ns.Bridge.BuffState(k.wall)
        T.isnil(DaylightUI.API.CooldownState(tostring(k.wall)).buffUp, "Shield Wall's state: Daylight UI says nothing")
        T.truthy(from == nil or from == "holder", "only its holder's word")
        T.falsy(ns.Effects.Covered(k.wall), "no buff moment covers it")
        T.eq(fallOffNotes(Drawer), "own early", "a rule, not covered: the cast clock")
        -- Battle Shout drawn by Daylight UI's aura icon holder.
        AB.CdmData.AddPiece(set, k.shout, "icon", 300, 0)
        CW.Setting("BuffIconCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
        CW.Setting("BuffBarCooldownViewer", "VisibleSetting", Enum.CooldownViewerVisibleSetting.Hidden)
        Ed.Changed(); stub.RunTimers()
        T.eq(AB.CdmRows.DrawnBy(k.shout), "aura icon")
        Ed.Select(k.shout)
        addRecast(Drawer, "glow")
        T.eq(fallOffNotes(Drawer), "own early")
        T.eq(blocksWith(Drawer, "fallOff")[2].said, "In a fight it can't tell if it falls off early.")
        -- No fall-off line, no notes.
        Ed.Select(k.clap)
        T.eq(fallOffNotes(Drawer), "")
    end)
    -- Rend again, with the game calling it not harmful: no target note. Its sound
    -- line keeps the rule's note.
    withHarmful({}, function()
        Ed.Select(k.rend)
        T.eq(AB.CdmRows.DrawnBy(k.rend), "game")
        T.eq(fallOffNotes(Drawer), "lands", "no target note")
    end)
    noErrors()
end)

T.test("drawer fall-off: not offered on a spell you never cast, as a proc", function()
    local _, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.wall)
    addLink(Drawer, "line"):Click()
    T.truthy(strip(Drawer).chip.recast, "Shield Wall, cast by you, takes it")
    local keep = C_Spell.IsSpellPassive
    C_Spell.IsSpellPassive = function() return true end
    local ok, err = pcall(function()
        local kind = ns.Draft.Kind(k.wall)
        T.falsy(kind.cast, "every id passive: never cast")
        -- Drawn by Daylight UI's holder, with a length from the game's data: a proc
        -- EZ-CDM draws, and nothing can time its end in a fight.
        T.truthy(kind.proc, "a proc EZ-CDM draws")
        T.truthy(ns.Bridge.FactLasts(k.wall), "its length is known")
        T.falsy(ns.Grammar.Fits(kind, "recast", "glow"))
        T.falsy(ns.Grammar.Fits(kind, "recast", "sound"))
        Ed.Select(k.rend)
        Ed.Select(k.wall)
        addLink(Drawer, "line"):Click()
        T.isnil(strip(Drawer).chip.recast, "no fall-off moment to pick")
    end)
    C_Spell.IsSpellPassive = keep
    if not ok then error(err, 0) end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- A proc EZ-CDM draws: no fall-off moment, and a note says why
-- (docs/tasks/done/scrap-proc-lead.md)
-- ---------------------------------------------------------------------

T.test("drawer fall-off: a proc EZ-CDM draws says why it has no fall-off moment", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    local W = ns.Grammar.WORDING
    -- Before: Shield Wall cast by you takes no such note.
    Ed.Select(k.wall)
    T.isnil(blockWith(Drawer, "fallOff"), "a spell you cast: no note")
    -- Shield Wall as a proc: every id passive, drawn by Daylight UI's holder.
    local keep = C_Spell.IsSpellPassive
    C_Spell.IsSpellPassive = function() return true end
    local ok, err = pcall(function()
        Ed.Select(k.rend)
        Ed.Select(k.wall)
        T.truthy(ns.Draft.Kind(k.wall).proc)
        local notes = blocksWith(Drawer, "fallOff")
        T.eq(#notes, 1, "one note, with no line on the piece")
        T.eq(notes[1].fallOff, "hidden")
        T.eq(notes[1].said, "The game hides this buff's timer in a fight, so EZ can't time its end.")
        T.eq(notes[1].said, W.fallOff.hidden)
        local label = DUI.API.Colors().LABEL
        T.deq(rgb(notes[1].tokens[1].text), { label[1], label[2], label[3] }, "small, in LABEL")
        -- The up ring is still offered, with its own note once set.
        addLink(Drawer, "line"):Click()
        T.truthy(strip(Drawer).chip.up, "While active is still there")
        T.isnil(strip(Drawer).chip.recast)
        T.isnil(blockWith(Drawer, "ezReload"), "no fall-off ring waiting for a /reload")
    end)
    C_Spell.IsSpellPassive = keep
    if not ok then error(err, 0) end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Recipes (docs/specs/recipes.md)
-- ---------------------------------------------------------------------

T.test("drawer recipes: + a recipe opens chips of the fitting recipes; a pick merges its lines", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    local G = ns.Grammar
    Ed.Select(k.clap)
    T.eq(said(Drawer), "When ready, glow.\n"
        .. "While on cooldown, fade.")
    local link = addLink(Drawer, "recipe")
    T.truthy(link, "the recipe link")
    T.eq(stub.Text(link.text), "Recipes")
    -- The second of the drawer's buttons.
    local order = {}
    for _, t in ipairs(blockWith(Drawer, "adds").tokens) do order[#order + 1] = t.piece.word .. ":" .. t.piece.kind end
    T.eq(table.concat(order, " "), "line:add recipe:add more:add")
    link:Click()
    local s = strip(Drawer)
    T.eq(s.panel, "recipe:+", "the panel, under Recipes")
    local heads = Drawer.Panel().Heads()
    T.eq(#heads, 1)
    T.eq(heads[1]:GetText(), "RECIPES", "one column under its heading")
    T.eq(keysText(s.keys), table.concat(G.Recipes(G.Kind(k.clap)), " "), "exactly the recipes that fit")
    T.eq(keysText(s.keys), "readyAlert outOfWay dimCooling canCast manaCheck almostThere nowUsable missingReminder fightOnly")
    T.eq(stub.Text(s.chip.readyAlert.text), "Ready alert", "the row names the recipe")
    T.eq(Drawer.Slot().kind, "recipe")
    -- Search finds a recipe by its name.
    Drawer.Panel().Search():SetText("mana")
    T.deq(Drawer.Panel().Matches(), { "manaCheck" }, "typing finds it")
    Drawer.Panel().Search():SetText("")
    pick(Drawer, "readyAlert")
    T.eq(Drawer.Slot().kind, "recipe", "a pick leaves the panel open")
    T.eq(Drawer.Panel().Id(), "recipe:+")
    T.eq(pieceOf(k.clap).readyGlow, true)
    T.eq(pieceOf(k.clap).readySound, "file:568016", "Daylight UI's Proc sound")
    -- The glow is replaced by one in the accent, which Daylight UI 2.2.6 writes back.
    T.isnil(pieceOf(k.clap).readyGlowColor, "the gold is gone")
    T.eq(said(Drawer), "When ready, glow and play a sound.\n"
        .. "While on cooldown, fade.",
        "the glow replaced, the sound added to its line, read back in the grammar's order")
    T.falsy(blockWith(Drawer, "notice"), "no accent note")
    -- Every word stays clickable.
    T.truthy(wordOf(Drawer, 1, "sound"), "the sound is a word to change")
    -- The same family: hide replaces the fade.
    pick(Drawer, "outOfWay")
    T.eq(pieceOf(k.clap).onCd, "hide")
    T.eq(#sentences(Drawer), 2, "nothing doubled")
    T.eq(sentences(Drawer)[2].said, "While on cooldown, hide.")
    -- The group recipe writes the group word.
    pick(Drawer, "fightOnly")
    T.eq(chainOf(k.rend).combat, true, "on the group")
    T.eq(blocksWith(Drawer, "group")[1].said, "Only show it in combat.")
    -- A bar has no numbers.
    Ed.Select(k.rage)
    addLink(Drawer, "recipe"):Click()
    T.falsy(strip(Drawer).chip.almostThere, "no Almost there on a bar")
    T.eq(keysText(strip(Drawer).keys), table.concat(G.Recipes(G.Kind(k.rage)), " "))
    -- A second click on the link closes the strip.
    addLink(Drawer, "recipe"):Click()
    T.isnil(Drawer.Slot())
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The "Copy report" link at the drawer's bottom
-- ---------------------------------------------------------------------

-- Copy report behind •••, or nil.
local function copyLink(Drawer) return addLink(Drawer, "report") end

T.test("drawer report: behind ••• while Daylight UI has its copy box", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    T.truthy(DUI.Profiles.ShowText, "the pinned Daylight UI has the box")
    T.isnil(blockWith(Drawer, "adds"), "the empty drawer shows no buttons")
    T.eq(ns.Grammar.WORDING.copyReport, "Copy report")
    Ed.Select(k.clap)
    T.truthy(copyLink(Drawer), "a spell's drawer has it too")
    noErrors()
end)

T.test("drawer report link: absent when ShowText doesn't resolve, back when it does", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    local keep = DUI.Profiles.ShowText
    DUI.Profiles.ShowText = nil
    T.falsy(ns.Bridge.ShowText("t", "h", "x"), "the Bridge answers nil")
    Ed.Select(k.clap)
    T.isnil(copyLink(Drawer), "not with a spell")
    Ed.Select(nil)
    T.isnil(blockWith(Drawer, "adds"), "no buttons with nothing picked")
    T.truthy(ns.Bridge.Ready(), "EZ-CDM stays on")
    DUI.Profiles.ShowText = keep
    Ed.Select(k.clap)
    Drawer.Refresh()
    T.truthy(copyLink(Drawer), "back once it resolves")
    local listed = false
    for _, p in ipairs(ns.Bridge.OPTIONAL) do listed = listed or p == "DaylightUI.Profiles.ShowText" end
    T.truthy(listed, "listed in Bridge.OPTIONAL")
    noErrors()
end)

T.test("drawer report link: a click hands the box its title, hint and an EZCDM1 report", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    local got
    DUI.Profiles.ShowText = function(title, hint, text) got = { title, hint, text } end
    Ed.Select(k.clap)
    copyLink(Drawer):Click()
    T.truthy(got, "ShowText ran")
    T.eq(got[1], "EZ-CDM report")
    T.eq(got[2], ns.Grammar.WORDING.copyReportHint)
    T.truthy(got[2]:find("GitHub issue", 1, true) and got[2]:find("Discord", 1, true), "the hint says where to paste")
    T.eq(type(got[3]), "string")
    T.eq(got[3]:sub(1, 7), "EZCDM1:", "the report's prefix")
    local t, why = ns.Report.Parse(got[3])
    T.truthy(t, "Report.Parse reads it: " .. tostring(why))
    noErrors()
end)

T.test("drawer report link: in combat a click opens nothing", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    local calls = 0
    DUI.Profiles.ShowText = function() calls = calls + 1 end
    Ed.Select(k.clap)
    local link = copyLink(Drawer)
    stub.combat = true
    link:Click()
    stub.combat = false
    T.eq(calls, 0, "refused in a fight")
    link:Click()
    T.eq(calls, 1, "and works after it")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The choice strip stays open (docs/tasks/strip-stays.md)
-- ---------------------------------------------------------------------

-- The sentence whose text starts with s, or nil.
local function sentenceStarting(Drawer, s)
    for i, b in ipairs(sentences(Drawer)) do
        if b.said:sub(1, #s) == s then return i, b end
    end
end

-- A mouse press with the mouse over a control of the drawer: the control, the
-- scroll frame it sits in and the drawer.
local function pressOn(Drawer, control, stackName)
    stub.MouseEnter(Drawer.Clip())
    local scroll = stackName and Drawer.Parts()[stackName].scroll
    if scroll then stub.MouseEnter(scroll) end
    stub.MouseEnter(control)
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    stub.MouseLeave(control)
    if scroll then stub.MouseLeave(scroll) end
    stub.MouseLeave(Drawer.Clip())
end

T.test("drawer panel: a pick writes and closes it; opened again, the new pick is lit", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    T.isnil(Drawer.Slot(), "closed to start with")
    wordOf(Drawer, 2, "action"):Click()
    T.eq(Drawer.Panel().Id(), "line:2:action")
    T.truthy(strip(Drawer).chip.fade.on, "see-through is lit")
    pick(Drawer, "hide")
    T.eq(pieceOf(k.clap).onCd, "hide", "the pick wrote")
    T.isnil(Drawer.Slot(), "the panel closed")
    T.falsy(Drawer.Panel().IsOpen())
    T.eq(sentences(Drawer)[2].said, "While on cooldown, hide.", "the sentence redrew")
    wordOf(Drawer, 2, "action"):Click()
    T.truthy(strip(Drawer).chip.hide.on, "the new pick is lit")
    T.falsy(strip(Drawer).chip.fade.on, "the old one is not")
    pick(Drawer, "fade")
    T.eq(pieceOf(k.clap).onCd, "fade")
    noErrors()
end)

T.test("drawer panel: a line the grammar moves, and a new line's blanks", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    -- "When ready" becomes "When castable again", which reads after the cooldown line.
    wordOf(Drawer, 1, "moment"):Click()
    pick(Drawer, "usable")
    local at = sentenceStarting(Drawer, "When castable again")
    T.eq(at, 2, "the line moved down")
    T.isnil(Drawer.Slot(), "the panel closed")
    wordOf(Drawer, 2, "moment"):Click()
    T.truthy(strip(Drawer).chip.usable.on and not strip(Drawer).chip.ready.on, "lit on its new moment")
    -- A pick from here changes that line, not the one now at index 1.
    pick(Drawer, "ready")
    T.eq(sentenceStarting(Drawer, "When ready"), 1, "back up")
    T.eq(pieceOf(k.clap).readyGlow, true)
    -- A new line: its first blank opens the panel; a pick closes it.
    addLink(Drawer, "line"):Click()
    T.eq(Drawer.Panel().Id(), "line:3:moment")
    pick(Drawer, "unusable")
    T.isnil(Drawer.Slot(), "half a line: the panel closed")
    T.eq(sentences(Drawer)[3].said, "When it can't be used, choose what happens.")
    wordOf(Drawer, 3, "action"):Click()
    pick(Drawer, "hide")
    T.eq(pieceOf(k.clap).onUnusable, "hide", "written once both were filled")
    T.isnil(Drawer.Slot())
    noErrors()
end)

T.test("drawer strip stays: a group word's strip follows it when it changes", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "group"):Click()
    pick(Drawer, "combat")
    T.eq(chainOf(k.rend).combat, true)
    T.eq(Drawer.Slot().id, "group:+", "the + strip stays for the next one")
    T.falsy(strip(Drawer).chip.combat, "the one just added is gone from it")
    pick(Drawer, "target")
    T.eq(#blocksWith(Drawer, "group"), 2, "two group words")
    local function groupWord(text)
        for _, b in ipairs(blocksWith(Drawer, "group")) do
            if b.said == text then return b.tokens[1] end
        end
    end
    groupWord("Only show it in combat."):Click()
    T.eq(Drawer.Slot().id, "group:combat")
    T.truthy(strip(Drawer).chip.combat.on, "its own word lit")
    pick(Drawer, "mounted")
    T.eq(chainOf(k.rend).mounted, true, "the word changed")
    T.falsy(chainOf(k.rend).combat == true, "and the old one went")
    T.eq(Drawer.Slot().id, "group:mounted", "the strip went to the new word")
    T.truthy(strip(Drawer).chip.mounted.on and not strip(Drawer).chip.combat.on)
    -- Daylight UI's own order can't move it: another pick from the same strip.
    pick(Drawer, "combat")
    T.eq(Drawer.Slot().id, "group:combat")
    T.eq(chainOf(k.rend).combat, true)
    noErrors()
end)

T.test("drawer strip stays: the spell's other words and the + links keep theirs open too", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    fadeWord(Drawer):Click()
    typeBox("25")
    T.eq(stub.Text(fadeWord(Drawer).text), "25%", "the box gives way to the value it wrote")
    fadeWord(Drawer):Click()
    T.eq(fadeWord(Drawer):GetText(), "25", "the box opens on the amount")
    typeBox("50")
    T.eq(pieceOf(k.clap).cdAlpha, 0.5)
    T.eq(stub.Text(fadeWord(Drawer).text), "50%", "the amount follows")
    addLink(Drawer, "recipe"):Click()
    pick(Drawer, "outOfWay")
    T.eq(pieceOf(k.clap).onCd, "hide")
    T.eq(Drawer.Slot().kind, "recipe", "a recipe's strip stays for the next recipe")
    pick(Drawer, "dimCooling")
    T.eq(pieceOf(k.clap).onCd, "fade", "and a second recipe lands")
    noErrors()
end)

T.test("drawer strip stays: scroll positions are kept while the spell and word are the same", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local B, S = Drawer.Parts().bodyStack, Drawer.Parts().stripStack
    local at = {}
    B.Scrolled = function() return 37 end
    S.Scrolled = function() return 21 end
    B.ScrollTo = function(_, v) at.body = v end
    S.ScrollTo = function(_, v) at.strip = v end
    addLink(Drawer, "group"):Click()
    T.eq(at.body, 37, "opening a strip leaves the body where it was")
    T.eq(at.strip, 0, "a strip just opened starts at its top")
    pick(Drawer, "combat")
    T.eq(at.body, 37, "a pick leaves the body where it was")
    T.eq(at.strip, 21, "and the strip too")
    addLink(Drawer, "form"):Click()
    T.eq(at.strip, 0, "another word's strip starts at the top")
    T.eq(at.body, 37)
    Ed.Select(k.rage)
    T.eq(at.body, 0, "another spell starts at the top")
    T.eq(at.strip, 0)
    noErrors()
end)

T.test("drawer strip closes: the same word again, another word switches it, a spell change, a fold", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local P = Drawer.Panel()
    wordOf(Drawer, 1, "moment"):Click()
    T.eq(P.Id(), "line:1:moment", "open")
    wordOf(Drawer, 1, "moment"):Click()
    T.isnil(Drawer.Slot(), "a click on the same word closes it")
    T.falsy(P.IsOpen())
    noStrip(Drawer, "the same word again")
    wordOf(Drawer, 1, "moment"):Click()
    T.eq(Drawer.Slot().kind, "moment")
    wordOf(Drawer, 1, "action"):Click()
    T.eq(Drawer.Slot().kind, "action", "a click on another word moves the panel")
    T.eq(P.Id(), "line:1:action")
    addLink(Drawer, "group"):Click()
    T.eq(P.Id(), "group:+", "the group panel takes over")
    wordOf(Drawer, 1, "action"):Click()
    T.truthy(P.IsOpen())
    Ed.Select(k.rend)
    noStrip(Drawer, "another spell")
    T.falsy(P.IsOpen())
    addLink(Drawer, "line"):Click()
    T.truthy(P.IsOpen())
    Drawer.Tab():Click()
    T.isnil(Drawer.Slot(), "a fold")
    T.falsy(P.IsOpen())
    Drawer.Tab():Click()
    noStrip(Drawer, "unfolded again")
    noErrors()
end)

T.test("drawer strip closes: the editor closing", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 2, "action"):Click()
    T.truthy(Drawer.Panel().IsOpen())
    Ed.Close()
    T.isnil(Drawer.Slot(), "closed with the editor")
    T.falsy(Drawer.Panel().IsOpen())
    Ed.Open()
    Ed.Select(k.clap)
    noStrip(Drawer, "back open")
    noErrors()
end)

T.test("drawer strip closes: a press in empty drawer space or outside it, not on a control", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    addLink(Drawer, "group"):Click()
    T.truthy(Drawer.Slot())
    -- A chip, a word, the + links, a remove button and the scroll bars are controls.
    stub.MouseEnter(Drawer.Panel().Frame())
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    stub.MouseLeave(Drawer.Panel().Frame())
    T.truthy(Drawer.Slot(), "a press on the panel keeps it")
    pick(Drawer, "target")
    T.truthy(Drawer.Slot() and chainOf(k.rend).target, "and the click still picks")
    pressOn(Drawer, wordOf(Drawer, 1, "moment"), "bodyStack")
    T.truthy(Drawer.Slot(), "a press on a word keeps it, its click moves it")
    wordOf(Drawer, 1, "moment"):Click()
    T.eq(Drawer.Slot().kind, "moment")
    -- The panel itself, a row and its search box.
    local P = Drawer.Panel()
    stub.MouseEnter(P.Frame())
    stub.MouseEnter(P.Rows()[1])
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    stub.MouseLeave(P.Rows()[1])
    stub.MouseLeave(P.Frame())
    T.truthy(Drawer.Slot() and P.IsOpen(), "a press on the panel keeps it")
    pressOn(Drawer, addLink(Drawer, "line"), "bodyStack")
    T.truthy(Drawer.Slot(), "a press on a button keeps it")
    pressOn(Drawer, sentences(Drawer)[1].remove, "bodyStack")
    T.truthy(Drawer.Slot(), "a press on a remove button keeps it")
    local bar = Drawer.Parts().stripStack.bar
    bar:EnableMouse(true)
    pressOn(Drawer, bar)
    T.truthy(Drawer.Slot(), "a press on the strip's scroll bar keeps it")
    -- Daylight UI's color picker, while it is up.
    local keepPicker = rawget(_G, "ColorPickerFrame")
    _G.ColorPickerFrame = { IsShown = function() return true end, IsMouseOver = function() return true end,
        HookScript = function() end }
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    _G.ColorPickerFrame = keepPicker
    T.truthy(Drawer.Slot(), "a press in the color picker keeps it")
    -- Empty space in the drawer.
    stub.MouseEnter(Drawer.Clip())
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    stub.MouseLeave(Drawer.Clip())
    noStrip(Drawer, "a press on empty drawer space")
    T.falsy(Drawer.Panel().IsOpen(), "the panel closed")
    T.eq(sentences(Drawer)[2].said, "While on cooldown, fade.", "the pick stays written")
    -- Anywhere outside.
    wordOf(Drawer, 1, "moment"):Click()
    T.truthy(Drawer.Slot())
    press(nil)
    noStrip(Drawer, "a press outside the drawer")
    -- With no strip open a press does nothing to the drawer.
    local before = Drawer.Frame():GetHeight()
    press(nil)
    T.eq(Drawer.Frame():GetHeight(), before)
    noErrors()
end)

T.test("drawer strip stays: a refused write closes it and says why", function()
    local _, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 2, "action"):Click()
    stub.combat = true
    pick(Drawer, "hide")
    stub.combat = false
    T.eq(Drawer.Refused().why, "combat")
    T.isnil(Drawer.Slot(), "closed, the reason in its place")
    T.eq(blocksWith(Drawer, "refusal")[1].said, Drawer.REFUSED.combat)
    noErrors()
end)

T.test("drawer sound menu: a pick plays its sound, and the menu opens again on it", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 1, "action"):Click()
    pick(Drawer, "sound")
    T.isnil(Drawer.Slot(), "the action panel closed")
    local played = {}
    local keep = DUI.Sound.Alert
    DUI.Sound.Alert = function(key) played[#played + 1] = key; return keep(key) end
    wordOf(Drawer, 1, "sound"):Click()
    local first, second
    for _, key in ipairs(strip(Drawer).keys) do
        if key ~= "none" and not first then first = key elseif key ~= "none" and not second and key ~= first then second = key end
    end
    pick(Drawer, first)
    stub.RunTimers()
    T.isnil(DUI.Widgets.menuOwner, "Daylight UI's menu closes on a pick")
    wordOf(Drawer, 1, "sound"):Click()
    T.truthy(strip(Drawer).chip[first].check:IsShown(), "the sound ticked")
    pick(Drawer, second)
    stub.RunTimers()
    T.deq(played, { first, second }, "each pick played its own sound")
    T.eq(pieceOf(k.clap).readySound, second)
    DUI.Sound.Alert = keep
    noErrors()
end)

-- A right-click on a chosen word puts it back to its blank (docs/tasks/w1-batch-a-fixes.md 6).
T.test("drawer right-click: a chosen word goes back to its blank; a blank stays", function()
    local DUI, _, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    local moment = wordOf(Drawer, 1, "moment")
    T.truthy(moment.__clicks and table.concat(moment.__clicks, " "):find("RightButtonUp", 1, true),
        "a chosen word takes right-clicks")
    local clicks = 0
    local keep = DUI.Sound.Play
    DUI.Sound.Play = function(name, ...) if name == "click" then clicks = clicks + 1 end return keep(name, ...) end
    moment:Click("RightButton")
    DUI.Sound.Play = keep
    T.eq(clicks, 1, "Daylight UI's link plays its own click")
    T.isnil(pieceOf(k.clap).readyGlow, "the glow line no longer writes")
    T.truthy(said(Drawer):find("choose a moment, glow", 1, true), "the moment is a blank again: " .. said(Drawer))
    local blank
    for i = 1, #sentences(Drawer) do
        local w = wordOf(Drawer, i, "moment")
        if w and stub.Text(w.text) == "choose a moment" then blank = w end
    end
    T.truthy(blank, "a blank")
    T.falsy(blank.__clicks and table.concat(blank.__clicks, " "):find("RightButtonUp", 1, true),
        "a blank has nothing to clear")
    -- The action word: the line keeps its moment.
    wordOf(Drawer, 1, "action"):Click("RightButton")
    T.truthy(said(Drawer):find("choose what happens", 1, true), "the action is a blank again: " .. said(Drawer))
    T.isnil(Drawer.Slot(), "a right-click opens no strip")
    noErrors()
end)

T.test("drawer sound menu: the row under the mouse plays, as on Daylight UI's card", function()
    local DUI, ns, Drawer, _, k, _, Ed = editorWorld()
    Ed.Select(k.clap)
    wordOf(Drawer, 1, "action"):Click()
    pick(Drawer, "sound")
    local played = {}
    local keep = DUI.Sound.Alert
    DUI.Sound.Alert = function(key) played[#played + 1] = key; return keep(key) end
    wordOf(Drawer, 1, "sound"):Click()
    local W = DUI.Widgets
    T.truthy(W.menuOwner, "Daylight UI's menu is open")
    local row
    for i = 1, W.MENU_MAX_ROWS do
        local r = W.MenuRow(i)
        if r and r:IsShown() and r.key ~= nil and r.key ~= "none" and DUI.Sound.IsAlert(r.key) then
            row = r
            break
        end
    end
    T.truthy(row, "a sound row in view")
    stub.MouseEnter(row)
    stub.RunTimers()
    T.eq(played[#played], row.key, "the hovered sound plays")
    -- Play Sounds off: a hover plays nothing.
    ns.Settings.Set("sounds", false)
    played = {}
    stub.MouseLeave(row)
    stub.MouseEnter(row)
    stub.RunTimers()
    T.eq(#played, 0, "nothing with sounds off")
    ns.Settings.Set("sounds", true)
    DUI.Sound.Alert = keep
    W.CloseMenu()
    noErrors()
end)

T.test("drawer options: Color reads accent in the accent, a pick as its hex code in that color", function()
    local DUI, ns, Drawer, AB, k, _, Ed = editorWorld()
    local G = ns.Grammar
    T.eq(G.Hex({ 0.5529412, 0, 0.0078431 }), "#8D0002")
    -- The world's Thunder Clap carries a gold glow color; this starts from none.
    AB.CdmData.SetSpellValue(AB.CdmData.Ensure(1), k.clap, "readyGlowColor", nil)
    T.eq(G.Hex({ 1, 1, 1 }), "#FFFFFF")
    T.eq(G.Hex({ 0, 0, 0 }), "#000000")
    Ed.Select(k.clap)
    T.truthy(ns.Draft.Write(k.clap, { lines = { { moment = "ready", action = "glow" } } }))
    Drawer.Refresh()
    local word = wordOf(Drawer, 1, "color")
    T.eq(stub.Text(word.text), "accent")
    local r, g, b = word.text:GetTextColor()
    local ar, ag, ab = DUI.API.Accent()
    T.deq({ r, g, b }, { ar, ag, ab }, "accent in the accent")
    T.truthy(ns.Draft.Write(k.clap, { lines = { { moment = "ready", action = "glow", value = { 0.2, 0.4, 1 } } } }))
    Drawer.Refresh()
    word = wordOf(Drawer, 1, "color")
    T.eq(stub.Text(word.text), "#3366FF")
    r, g, b = word.text:GetTextColor()
    T.deq({ r, g, b }, { 0.2, 0.4, 1 }, "the hex in its own color")
    -- The style word beside it keeps the row's plain text color.
    local style = wordOf(Drawer, 1, "style")
    local sr, sg, sb = style.text:GetTextColor()
    local text = DUI.API.Colors().TEXT
    T.deq({ sr, sg, sb }, { text[1], text[2], text[3] })
    noErrors()
end)

T.test("drawer options: a glow's Gradient starts from the accent, reads lettered, and each end takes a pick", function()
    local DUI, ns, Drawer, AB, k, _, Ed = editorWorld()
    local B = ns.Bridge
    Ed.Select(k.clap)
    T.truthy(ns.Draft.Write(k.clap, { lines = { { moment = "ready", action = "glow" } } }))
    Drawer.Refresh()
    wordOf(Drawer, 1, "color"):Click()
    pick(Drawer, "gradient")
    local start = B.StartPair()
    local p = AB.CdmData.Get(1).pieces[k.clap]
    T.eq(p.readyGlowMode, "gradient")
    T.deq(p.readyGlowGradient, start, "the accent's two ends")
    local word = wordOf(Drawer, 1, "color")
    T.eq((stub.Text(word.text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), "Gradient")
    T.eq(stub.Text(word.text), B.PairText(start, "Gradient"), "lettered from the first color to the second")
    local r, g, b = word.text:GetTextColor()
    T.deq({ r, g, b }, { 1, 1, 1 }, "on a white font, as Daylight UI letters a name")
    local keepPicker = rawget(_G, "ColorPickerFrame")
    local info
    _G.ColorPickerFrame = { SetupColorPickerAndShow = function(_, t) info = t end,
        GetColorRGB = function() return 1, 0, 0 end, HookScript = function() end }
    local ok, err = pcall(function()
        wordOf(Drawer, 1, "color"):Click()
        T.eq(keysText(strip(Drawer).keys), "accent pick gradient lo hi", "the two ends under a gradient")
        pick(Drawer, "hi")
        T.truthy(info, "Daylight UI's color picker opened")
        info.swatchFunc()
        local now = AB.CdmData.Get(1).pieces[k.clap].readyGlowGradient
        T.deq(now.hi, { 1, 0, 0 }, "the second color picked")
        T.deq(now.lo, start.lo, "the first one kept")
        T.deq(AB.CdmEffects.GlowPaint(AB.CdmData.Get(1).pieces[k.clap], "readyGlowColor"), now,
            "Daylight UI paints the pair")
    end)
    _G.ColorPickerFrame = keepPicker
    T.truthy(ok, tostring(err))
    noErrors()
end)
