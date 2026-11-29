local stub = require("stub")
local CW = require("cdmworld")

-- EZ-CDM/Panel.lua: the choice panel a moment, condition or action word opens under
-- itself in the drawer (docs/specs/editor-2.0.md, task ui2-panel), against Daylight
-- UI's real Cooldown Manager editor (cdmworld, a warrior).

local SHOUT, REND, RAGE, CLAP = 6673, 772, 2687, 6343
local ESSENTIAL, UTILITY, BUFFS = 0, 1, 2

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

-- Thunder Clap (glows when ready, fades on cooldown), Rend, Bloodrage as a bar and
-- Battle Shout, with Daylight UI's editor open on Thunder Clap.
local function world()
    stub.neverSecretAuras = {}
    local DUI, ns = stub.LoadPlugin({ actionbars = true, infopanel = true, login = false, before = function()
        stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true },
                        target = { name = "Boar", reaction = 2 } })
        CW.Install({ with = SHOUT, known = { SHOUT, REND, RAGE, CLAP }, showAll = true })
        for id, name in pairs({ [SHOUT] = "Battle Shout", [REND] = "Rend", [RAGE] = "Bloodrage",
                                [CLAP] = "Thunder Clap" }) do
            stub.spells[id] = { name = name }
        end
        require("infopanelworld").Install()
    end })
    stub.FireEvent("PLAYER_LOGIN")
    DUI.Fade.SkipIntro()
    stub.RunTimers()
    -- Motion off: a link's underline and the slide land at once.
    DUI.DB.General().motion = false
    local AB = stub.actionbars
    local D = AB.CdmData
    local set = D.Ensure(1)
    local k = { rend = CW.ID(REND, ESSENTIAL), clap = CW.ID(CLAP, ESSENTIAL), rage = CW.ID(RAGE, UTILITY),
        shout = CW.ID(SHOUT, BUFFS) }
    D.AddPiece(set, k.rend, "icon", 0, 0)
    D.AddPiece(set, k.clap, "icon", 0, 0)
    D.Hook(set, k.clap, k.rend, "right", "center")
    D.AddPiece(set, k.rage, "bar", 0, -200)
    D.AddPiece(set, k.shout, "icon", 200, 0)
    set.pieces[k.clap].track = "cooldown"
    D.SetSpellValue(set, k.clap, "readyGlow", true)
    D.SetSpellValue(set, k.clap, "onCd", "fade")
    D.Changed(); AB.CdmRows.Refresh(); stub.RunTimers()
    T.truthy(AB.CdmEditor.Open(), "the editor opens")
    stub.RunTimers()
    AB.CdmEditor.Select(k.clap)
    return DUI, ns, ns.Drawer, AB, k
end

local function sentences(Drawer)
    local out = {}
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b:IsShown() and b.line then out[#out + 1] = b end
    end
    return out
end

-- Line i's word of a kind, in its sentence or its Options row ("and" is "+ and").
local function wordOf(Drawer, i, kind)
    local b = sentences(Drawer)[i]
    for _, t in ipairs(b and b.tokens or {}) do
        if t.piece and t.piece.word == kind then return t end
    end
    for _, o in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b and o:IsShown() and o.options == b.line then
            for _, t in ipairs(o.tokens or {}) do
                if t.piece and t.piece.word == kind then return t end
            end
        end
    end
end

-- The panel's rows by key, and their keys in order.
local function rows(P)
    local keys, by = {}, {}
    for _, r in ipairs(P.Rows()) do
        keys[#keys + 1] = r.key
        by[r.key] = r
    end
    return keys, by
end

-- + add a line: its blank moment opens the panel.
local function addLine(Drawer)
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        for _, t in ipairs(b:IsShown() and b.tokens or {}) do
            if t.piece and t.piece.word == "line" then return t:Click() end
        end
    end
end

local function count(list)
    local n = {}
    for _, k in ipairs(list) do n[k] = (n[k] or 0) + 1 end
    return n
end

-- ---------------------------------------------------------------------
-- Step 1: the frame, its columns, its place
-- ---------------------------------------------------------------------

T.test("panel: a moment opens three columns, one per group, each choice once", function()
    local DUI, ns, Drawer, _, k = world()
    local G, P = ns.Grammar, Drawer.Panel()
    local moment = wordOf(Drawer, 1, "moment")
    moment:Click()
    T.truthy(P.IsOpen(), "open")
    T.eq(P.Id(), "line:1:moment")
    local def = Drawer.Slot()
    local heads = P.Heads()
    local groups = G.PanelGroups("moment", def.keys)
    T.eq(#heads, #groups, "a heading per group")
    T.truthy(#heads >= 2 and #heads <= 3, "The spell, My target, Me: those with a choice")
    for i, h in ipairs(heads) do
        T.eq(stub.Text(h), DUI.Style.Upper(groups[i].heading), "heading " .. i .. " in capitals")
        local r, g, b = h:GetTextColor()
        T.deq({ r, g, b }, { DUI.API.Accent() }, "in the accent")
    end
    local keys, by = rows(P)
    T.eq(#keys, #def.keys, "every choice")
    for key, n in pairs(count(keys)) do T.eq(n, 1, tostring(key) .. " once") end
    for _, key in ipairs(def.keys) do T.truthy(by[key], tostring(key) .. " shown") end
    for _, r in ipairs(P.Rows()) do
        T.eq(r.group, G.GroupOf("moment", r.key), r.key .. " under its own heading")
        T.eq(stub.Text(r.text), G.PanelName("moment", r.key, nil, G.Kind(k.clap)), r.key .. ": its plain name")
    end
    -- The current one: the accent and Daylight UI's tick.
    T.truthy(by.ready.on and by.ready.check:IsShown(), "ready ticked")
    local r, g, b = by.ready.text:GetTextColor()
    T.deq({ r, g, b }, { DUI.API.Accent() }, "in the accent")
    T.falsy(by.cooldown.check:IsShown(), "only the current one")
    local ink = DUI.API.Colors().TEXT
    r, g, b = by.cooldown.text:GetTextColor()
    T.deq({ r, g, b }, { ink[1], ink[2], ink[3] }, "the rest in TEXT")
    -- Rend, a spell on my target, takes moments from all three groups.
    stub.actionbars.CdmEditor.Select(k.rend)
    addLine(Drawer)
    local groupsOf = {}
    for _, h in ipairs(P.Heads()) do groupsOf[#groupsOf + 1] = h.group end
    T.eq(table.concat(groupsOf, " "), "spell target me", "three columns")
    keys = rows(P)
    T.eq(#keys, #Drawer.Slot().keys, "every choice")
    for key, n in pairs(count(keys)) do T.eq(n, 1, tostring(key) .. " once") end
    noErrors()
end)

T.test("panel: an action opens Effects, Icon and Alerts; a condition its three groups", function()
    local _, ns, Drawer = world()
    local G, P = ns.Grammar, Drawer.Panel()
    wordOf(Drawer, 1, "action"):Click()
    local def = Drawer.Slot()
    local heads = {}
    for _, h in ipairs(P.Heads()) do heads[#heads + 1] = h.group end
    T.eq(table.concat(heads, " "), "effects icon alerts")
    local keys = rows(P)
    T.eq(#keys, #def.keys, "every action once")
    for key, n in pairs(count(keys)) do T.eq(n, 1, key .. " once") end
    for _, r in ipairs(P.Rows()) do
        T.eq(stub.Text(r.text), G.PanelName("action", r.key, nil, nil, "ready"), r.key)
    end
    -- "+ and" opens on a condition, with "remove" left for a clause of its own.
    wordOf(Drawer, 1, "and"):Click()
    T.eq(P.Id(), "line:1:and")
    def = Drawer.Slot()
    T.eq(def.tab, "condition")
    keys = rows(P)
    T.eq(#keys, #def.tabs.condition.keys, "every condition once")
    for key, n in pairs(count(keys)) do T.eq(n, 1, key .. " once") end
    for _, r in ipairs(P.Rows()) do
        T.eq(r.group, G.GroupOf("condition", r.key), r.key .. " in its moment's group")
    end
    noErrors()
end)

T.test("panel: it fits the drawer's 632 px, as wide as the drawer, every row inside it", function()
    local _, ns, Drawer, AB, k = world()
    local P = Drawer.Panel()
    T.eq(Drawer.Frame():GetWidth(), 632, "the drawer is the tray's width")
    local function check(what)
        local f = P.Frame()
        T.eq(f:GetWidth(), 632, what .. ": the drawer's width")
        local gap = ns.Bridge.Gap()
        local groups = P.Columns()
        local _, fits, total = P.Widths(groups, 632 - 2 * gap)
        T.truthy(fits, what .. ": the columns fit (" .. total .. " px)")
        for _, r in ipairs(P.Rows()) do
            local _, _, _, x = r:GetPoint(1)
            T.truthy(x >= gap and x + r:GetWidth() <= 632 - gap + 0.5, what .. ": " .. r.key .. " inside")
            local need = r.text:GetStringWidth() + 3 * gap + P.TICK
            T.truthy(need <= r:GetWidth() + 0.5, what .. ": " .. r.key .. "'s name fits its row")
        end
    end
    for _, key in ipairs({ k.clap, k.rage, k.shout, k.rend }) do
        AB.CdmEditor.Select(key)
        if not sentences(Drawer)[1] then addLine(Drawer) end
        local m = wordOf(Drawer, 1, "moment")
        if not Drawer.Slot() then m:Click() end
        check(tostring(key) .. " moment")
        -- Every moment, then every action it takes.
        for _, km in ipairs(Drawer.Slot().keys) do
            if not P.IsOpen() then wordOf(Drawer, 1, "moment"):Click() end
            local row
            for _, r in ipairs(P.Rows()) do if r.key == km then row = r end end
            row:Click()
            local a = wordOf(Drawer, 1, "action")
            if a then
                a:Click()
                check(tostring(key) .. " " .. km .. " action")
                a:Click()
            end
        end
    end
    noErrors()
end)

T.test("panel: under its word with a gap, over the lines below, above the drawer", function()
    local _, ns, Drawer = world()
    local P = Drawer.Panel()
    local gap = ns.Bridge.Gap()
    local moment = wordOf(Drawer, 1, "moment")
    moment:Click()
    local f = P.Frame()
    T.eq(f:GetParent(), stub.actionbars.CdmEditor.Overlay(), "on the editor's full-screen frame")
    T.eq(f:GetFrameStrata(), Drawer.Frame():GetFrameStrata(), "the drawer's strata")
    T.truthy(f:GetFrameLevel() > Drawer.Frame():GetFrameLevel(), "over the drawer's lines")
    -- Screen edges as the client gives them: a 768 px tall screen, the drawer at x 300.
    local function edges(fr, l, b, t)
        fr.GetLeft = function() return l end
        fr.GetBottom = function() return b end
        fr.GetTop = function() return t end
    end
    edges(f:GetParent(), 0, 0, 768)
    edges(Drawer.Frame(), 300, 100, 700)
    edges(moment, 324, 500, 520)
    Drawer.Refresh()
    T.eq(wordOf(Drawer, 1, "moment"), moment, "the same word")
    local h = f:GetHeight()
    T.truthy(h > 0)
    local p, rel, rp, x, y = f:GetPoint(1)
    T.eq(p, "TOPLEFT"); T.eq(rel, moment); T.eq(rp, "BOTTOMLEFT", "hung from the word")
    T.eq(x, 300 - 324, "level with the drawer")
    T.eq(y, -gap, "a gap under the word")
    T.truthy(f.under, "room below: under it")
    -- A word low on the screen: over it instead.
    edges(moment, 324, 40, 60)
    Drawer.Refresh()
    _, _, _, x, y = f:GetPoint(1)
    T.falsy(f.under, "no room below: over the word")
    T.eq(40 + y, 60 + gap + h, "its top a gap and its height over the word")
    -- No room either way: kept on screen.
    edges(f:GetParent(), 0, 0, 400)
    edges(moment, 324, 200, 220)
    Drawer.Refresh()
    _, _, _, x, y = f:GetPoint(1)
    T.eq(200 + y, h, "its bottom on the screen's bottom")
    noErrors()
end)

T.test("panel: Daylight UI's menu shell, slide-in and sounds", function()
    local DUI, _, Drawer = world()
    local P = Drawer.Panel()
    local slides, shells, sounds = {}, 0, {}
    local keepSlide, keepShell, keepPlay = DUI.Motion.SlideIn, DUI.Style.Shell, DUI.Sound.Play
    DUI.Motion.SlideIn = function(f, dx, dy, dur, ...) slides[#slides + 1] = { f, dx, dy, dur }; return keepSlide(f, dx, dy, dur, ...) end
    DUI.Style.Shell = function(...) shells = shells + 1; return keepShell(...) end
    DUI.Sound.Play = function(name, ...) sounds[#sounds + 1] = name; return keepPlay(name, ...) end
    wordOf(Drawer, 1, "moment"):Click()
    T.eq(shells, 1, "the menu's shell")
    T.eq(#slides, 1, "it slides in")
    T.eq(slides[1][1], P.Frame())
    T.eq(slides[1][3], DUI.Widgets.MENU_DROP, "down out of the word, as a menu drops")
    T.eq(slides[1][4], DUI.API.Speed.FAST)
    Drawer.Refresh()
    T.eq(#slides, 1, "a redraw on the same word doesn't slide again")
    for i = #sounds, 1, -1 do sounds[i] = nil end
    P.Rows()[1]:Click()
    T.truthy(table.concat(sounds, " "):find("click", 1, true), "a pick clicks")
    DUI.Motion.SlideIn, DUI.Style.Shell, DUI.Sound.Play = keepSlide, keepShell, keepPlay
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Step 2: search
-- ---------------------------------------------------------------------

T.test("panel search: Daylight UI's search box; typing swaps the columns for plain-named matches", function()
    local DUI, ns, Drawer, _, k = world()
    local G, P = ns.Grammar, Drawer.Panel()
    local made
    local keep = DUI.API.Input
    DUI.API.Input = function(parent, opts, ...)
        if type(opts) == "table" and opts.search then made = opts end
        return keep(parent, opts, ...)
    end
    wordOf(Drawer, 1, "moment"):Click()
    DUI.API.Input = keep
    local cols = #P.Heads()
    T.truthy(made, "API.Input with search")
    T.eq(made.hint, P.HINT, "Or type what you mean")
    local box = P.Search()
    T.truthy(box.isSearch and box.icon, "Daylight UI's search box")
    local _, _, _, _, boxY = box:GetPoint(1)
    for _, r in ipairs(P.Rows()) do
        local _, _, _, _, y = r:GetPoint(1)
        T.truthy(boxY < y - P.ROW + 0.5, "under the columns")
    end
    local def = Drawer.Slot()
    box:SetText("not ready")
    local want = G.Find("moment", "not ready", def.keys, G.Kind(k.clap))
    T.truthy(#want >= 2, "the search finds some")
    T.deq(P.Matches(), want, "Grammar.Find's matches")
    T.eq(#P.Heads(), 0, "the columns gave way")
    local names = {}
    for i, r in ipairs(P.Rows()) do
        T.eq(r.key, want[i])
        names[#names + 1] = stub.Text(r.text)
        T.eq(stub.Text(r.text), G.PanelName("moment", r.key, nil, G.Kind(k.clap)), "a plain name")
        T.falsy(stub.Text(r.text):find("[%(%)·:]"), "never a gloss")
    end
    T.truthy(table.concat(names, "|"):find("When not ready", 1, true), table.concat(names, "|"))
    -- A match picks like any row.
    local before = Drawer.Slot()
    T.truthy(before, "still open while typing")
    box:SetText("zzzz")
    T.eq(#P.Rows(), 0, "nothing matches")
    box:SetText("")
    T.eq(#P.Heads(), cols, "cleared: the columns are back")
    noErrors()
end)

T.test("panel search: a match picks and closes; a fresh open starts with an empty box", function()
    local _, ns, Drawer, _, k = world()
    local P = Drawer.Panel()
    wordOf(Drawer, 2, "moment"):Click()
    P.Search():SetText("can't be used")
    local hit
    for _, r in ipairs(P.Rows()) do if r.key == "unusable" then hit = r end end
    T.truthy(hit, "found by its name")
    hit:Click()
    T.falsy(P.IsOpen(), "closed")
    T.eq(stub.actionbars.CdmData.Get(1).pieces[k.clap].onUnusable, "fade", "written")
    wordOf(Drawer, 1, "moment"):Click()
    T.eq(P.Search():GetText(), "", "a new open: an empty box")
    T.truthy(#P.Heads() >= 2, "and the columns")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Step 3: wired into the drawer
-- ---------------------------------------------------------------------

-- Picks key on line 1's word through the panel in one world, and through the word's
-- own onPick (the strip's chip path) in another. Returns both saves.
local function both(what, key)
    local _, _, Drawer = world()
    wordOf(Drawer, 1, what):Click()
    local row
    for _, r in ipairs(Drawer.Panel().Rows()) do if r.key == key then row = r end end
    T.truthy(row, what .. " offers " .. tostring(key))
    row:Click()
    T.falsy(Drawer.Panel().IsOpen(), "the pick closes the panel")
    T.isnil(Drawer.Slot())
    local viaPanel = dump(DaylightUIDB)
    _, _, Drawer = world()
    wordOf(Drawer, 1, what):Click()
    local def = Drawer.Slot()
    def.picked = key
    def.onPick(key)
    return viaPanel, dump(DaylightUIDB)
end

T.test("panel picks: each writes the same rule the old strip chip did", function()
    for _, case in ipairs({ { "moment", "usable" }, { "action", "pulse" }, { "and", "playerLow" } }) do
        local a, b = both(case[1], case[2])
        T.eq(a, b, case[1] .. " " .. case[2] .. ": the same save")
    end
    noErrors()
end)

T.test("panel picks: a clause's remove row takes the clause out", function()
    local _, ns, Drawer, _, k = world()
    local P = Drawer.Panel()
    wordOf(Drawer, 1, "and"):Click()
    local row
    for _, r in ipairs(P.Rows()) do if r.key == "playerLow" then row = r end end
    row:Click()
    T.truthy(wordOf(Drawer, 1, "clause"), "a clause word")
    wordOf(Drawer, 1, "clause"):Click()
    local drop
    for _, r in ipairs(P.Rows()) do if r.key == Drawer.DROP then drop = r end end
    T.truthy(drop and drop.foot, "remove sits under the columns")
    T.eq(stub.Text(drop.text), ns.Grammar.WORDING.dropClause)
    drop:Click()
    T.isnil(wordOf(Drawer, 1, "clause"), "taken out")
    T.falsy(P.IsOpen())
    noErrors()
end)

T.test("panel closes: Escape (Daylight UI's keys, then the game's), a press outside, the word again", function()
    local _, _, Drawer, AB, k = world()
    local P = Drawer.Panel()
    wordOf(Drawer, 1, "moment"):Click()
    local f = P.Frame()
    T.truthy(f.keys and f.keys:IsKeyboardEnabled() ~= nil, "Daylight UI's window keys on the panel")
    f.keys:GetScript("OnKeyDown")(f.keys, "ESCAPE")
    T.falsy(P.IsOpen(), "Escape closes it")
    T.isnil(Drawer.Slot())
    T.eq(AB.CdmEditor.Selected(), k.clap, "the editor keeps its pick")
    T.truthy(AB.CdmEditor.IsOpen(), "and stays open")
    -- Another key passes through.
    wordOf(Drawer, 1, "moment"):Click()
    T.falsy(f.keys:GetScript("OnKeyDown")(f.keys, "A"), "not taken")
    T.truthy(P.IsOpen())
    -- In a fight the game's Escape hides the stand-in, which closes it.
    f.escape:Hide()
    T.falsy(P.IsOpen(), "the game's Escape closes it")
    -- A press outside.
    wordOf(Drawer, 1, "moment"):Click()
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    T.falsy(P.IsOpen(), "a press outside closes it")
    T.eq(AB.CdmEditor.Selected(), k.clap)
    -- The same word again.
    wordOf(Drawer, 1, "moment"):Click()
    wordOf(Drawer, 1, "moment"):Click()
    T.falsy(P.IsOpen(), "a second click on the word closes it")
    noErrors()
end)

T.test("panel held word: a link's underline stays drawn while its panel is open", function()
    local _, _, Drawer = world()
    local P = Drawer.Panel()
    local moment = wordOf(Drawer, 1, "moment")
    T.falsy(moment.line:IsShown(), "no underline at rest")
    moment:Click()
    stub.RunTimers()
    T.eq(P.Held(), moment, "held")
    T.truthy(moment.line:IsShown(), "its own underline, drawn")
    moment:GetScript("OnLeave")(moment)
    stub.RunTimers()
    T.truthy(moment.line:IsShown(), "the mouse leaving doesn't take it away")
    -- Another word moves the hold.
    local action = wordOf(Drawer, 1, "action")
    action:Click()
    stub.RunTimers()
    T.eq(P.Held(), action)
    T.falsy(moment.line:IsShown(), "the first one let go")
    T.truthy(action.line:IsShown())
    -- Closed: let go, and the link hovers as before.
    stub.FireEvent("GLOBAL_MOUSE_DOWN", "LeftButton")
    stub.RunTimers()
    T.isnil(P.Held())
    T.falsy(action.line:IsShown(), "let go on close")
    action:GetScript("OnEnter")(action)
    stub.RunTimers()
    T.truthy(action.line:IsShown(), "hover still draws it")
    action:GetScript("OnLeave")(action)
    stub.RunTimers()
    T.falsy(action.line:IsShown(), "and leaving takes it away")
    noErrors()
end)

T.test("panel held word: a blank's underline stays while its panel is open", function()
    local _, _, Drawer = world()
    addLine(Drawer)
    local blank = wordOf(Drawer, 3, "moment")
    T.truthy(blank.SetLabel and blank.line, "a link")
    T.truthy(Drawer.Panel().IsOpen())
    T.eq(Drawer.Panel().Held(), blank, "its underline held")
    T.truthy(blank.line:IsShown(), "drawn")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- "+ and": its two tabs (ui2-lines)
-- ---------------------------------------------------------------------

T.test("panel + and: Daylight UI's two tabs, a condition and another action, each its own columns", function()
    local DUI, ns, Drawer, _, k = world()
    local G, P = ns.Grammar, Drawer.Panel()
    local made = 0
    local keepTab = DUI.Widgets.Tab
    DUI.Widgets.Tab = function(...) made = made + 1; return keepTab(...) end
    local plus = wordOf(Drawer, 1, "and")
    T.eq(stub.Text(plus.text), "+ and")
    plus:Click()
    DUI.Widgets.Tab = keepTab
    T.truthy(made >= 2, "Daylight UI's W.Tab made them")
    local tabs = P.Tabs()
    T.eq(#tabs, 2, "two tabs")
    T.eq(stub.Text(tabs[1].text), "a condition")
    T.eq(stub.Text(tabs[2].text), "another action")
    T.truthy(tabs[1].picked and not tabs[2].picked, "it opens on a condition")
    T.eq(P.Held(), plus, "+ and's underline held")
    local _, _, _, _, tabY = tabs[1]:GetPoint(1)
    for _, h in ipairs(P.Heads()) do
        local _, _, _, _, y = h:GetPoint(1)
        T.truthy(y < tabY, "the columns sit under the tabs")
    end
    local condKeys = Drawer.Slot().tabs.condition.keys
    T.eq(#P.Rows(), #condKeys, "the conditions the line may take")
    -- Another action: the action groups, the actions that may join the line.
    tabs[2]:Click()
    T.truthy(P.IsOpen(), "a tab's click keeps the panel")
    T.eq(Drawer.Slot().tab, "action")
    T.truthy(P.Tabs()[2].picked and not P.Tabs()[1].picked)
    local heads = {}
    for _, h in ipairs(P.Heads()) do heads[#heads + 1] = h.group end
    T.eq(heads[1], "effects", "the action groups")
    local want = G.LineActions(G.Kind(k.clap), { ns.Draft.Rules(k.clap).lines[1] }, ns.Draft.Rules(k.clap).lines)
    T.eq(#P.Rows(), #want, "the actions that may join it")
    -- The search follows the tab.
    P.Search():SetText("pulse")
    local hit
    for _, r in ipairs(P.Rows()) do if r.key == "pulse" then hit = r end end
    T.truthy(hit, "found on this tab")
    hit:Click()
    T.falsy(P.IsOpen(), "a pick closes it")
    T.eq(sentences(Drawer)[1].said, "When ready, glow and pulse.", "the action joins the line")
    -- Back to the condition tab, a pick adds a clause to every action of the line.
    wordOf(Drawer, 1, "and"):Click()
    T.eq(Drawer.Slot().tab, "condition", "a fresh open starts on a condition")
    local row
    for _, r in ipairs(P.Rows()) do if r.key == "formBattle" then row = r end end
    T.truthy(row, "Battle Stance offered")
    row:Click()
    local said = sentences(Drawer)[1].said
    T.truthy(said:find("^When ready and ") and said:find(", glow and pulse%.$"), said)
    local n = 0
    for _, l in ipairs(ns.Draft.Rules(k.clap).lines) do
        if l.clauses and l.clauses[1] and l.clauses[1].cond == "formBattle" then n = n + 1 end
    end
    T.eq(n, 2, "on both actions' lines")
    noErrors()
end)

T.test("panel + and: a tab with nothing to offer is dimmed", function()
    local _, _, Drawer = world()
    local P = Drawer.Panel()
    -- While on cooldown, fade.
    wordOf(Drawer, 2, "and"):Click()
    local def = Drawer.Slot()
    T.truthy(def, "+ and opens")
    local tabs = P.Tabs()
    T.eq(#tabs, 2)
    for i, key in ipairs({ "condition", "action" }) do
        T.eq(tabs[i].off == true, def.tabs[key].off == true, key .. ": dimmed only with nothing to offer")
    end
    if def.tabs.condition.off then T.eq(def.tab, "action", "it opens on the tab that has choices") end
    noErrors()
end)
