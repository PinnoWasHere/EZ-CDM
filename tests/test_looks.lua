local stub = require("stub")   -- T (test helpers) is a global set by tests/run.lua
local CW = require("cdmworld")
local W = require("classworld")

-- EZ-CDM/Looks.lua: the looks every condition's lines may end in (wave 1, effects
-- and looks, docs/tasks/w1-effects.md). One-shot looks fire once as their line turns
-- on, plain lines only; held looks stay while it is on, client lines too. Each is
-- drawn with Daylight UI's own builders on the piece's API.Attach holder, or on a
-- client line's layer.

local SHOUT, REND, CLAP = 6673, 772, 6343
local EXECUTE = 5308
local ESSENTIAL = 0
local GOLD = { 1, 0.8, 0.2 }

local ONCE = { "flash", "sparkle", "screen" }
local HELD = { "pulse", "border", "halo", "text", "swap", "fill" }

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.eq(stub.lockErrors, 0, "no call the client refuses")
end

local function L(moment, action, value) return { moment = moment, action = action, value = value } end
local function pass(AB) AB.CdmData.Changed(); AB.CdmRows.Refresh(); stub.RunTimers() end

local function usable(can, noPower)
    C_Spell.IsSpellUsable = function() return can, noPower end
end

local function gameSaysUsable()
    stub.FireEvent("SPELL_UPDATE_USABLE")
    stub.RunTimers()
end

-- Thunder Clap placed as an icon, logged in. motion: Daylight UI's motion switch.
-- lines go to Thunder Clap.
local function world(lines, motion)
    stub.neverSecretAuras = {}
    local DUI, ns = stub.LoadPlugin({ actionbars = true, before = function()
        stub.SetUnits({ player = { name = "Me", class = "WARRIOR", friend = true },
                        target = { name = "Boar", reaction = 2 } })
        CW.Install({ with = SHOUT, known = { SHOUT, REND, CLAP }, showAll = true })
        stub.spells[CLAP] = { name = "Thunder Clap" }
        stub.spells[REND] = { name = "Rend" }
    end })
    stub.RunTimers()
    DUI.DB.General().motion = motion ~= false
    usable(true, false)
    local AB = stub.actionbars
    local key = CW.ID(CLAP, ESSENTIAL)
    AB.CdmData.AddPiece(AB.CdmData.Ensure(1), key, "icon", 0, 0)
    pass(AB)
    if lines then
        local ok, why, report = ns.Draft.Write(key, { lines = lines })
        T.truthy(ok, tostring(why) .. " " .. tostring(report and report.notes[1] and report.notes[1].words))
        pass(AB)
    end
    return DUI, ns, AB, key
end

local function holderOf(DUI, ns, key) return DUI.API.Attach(ns.Conditions.FrameOf(key)) end

-- Not usable on, then off.
local function block() usable(false, false); gameSaysUsable() end
local function unblock() usable(true, false); gameSaysUsable() end

-- Daylight UI's shared tween driver run to the end.
local function finishTweens(DUI)
    local d = DUI.Motion.Driver()
    for _ = 1, 200 do
        if d then stub.RunOnUpdate(d, 0.05) end
    end
end

-- ---------------------------------------------------------------------
-- The registry
-- ---------------------------------------------------------------------

T.test("looks: the .toc loads Looks.lua after Overlay.lua and before Grammar", function()
    local _, files = stub.ReadToc(stub.PLUGIN_TOC)
    local at = {}
    for i, f in ipairs(files) do at[f] = i end
    T.truthy(at["Looks.lua"] and at["Looks.lua"] > at["Overlay.lua"], "after the wash and the gray copy")
    T.truthy(at["Looks.lua"] < at["Grammar.lua"], "before Grammar takes the actions")
end)

T.test("looks: ten looks, four once and plain only, six held and alpha-safe", function()
    local _, ns = world()
    local C = ns.Conditions
    local got = {}
    for _, l in ipairs(C.Looks()) do got[#got + 1] = l.action end
    T.eq(table.concat(got, ","), "flash,sparkle,screen,flare,pulse,border,halo,text,swap,fill", "the drawer's order")
    for _, a in ipairs({ "flash", "sparkle", "screen", "flare" }) do
        local e = C.Effect(a)
        T.truthy(e and e.edge, a .. " fires once")
        T.falsy(e and e.client, a .. " moves, so no client line takes it")
    end
    for _, a in ipairs(HELD) do
        local e = C.Effect(a)
        T.falsy(e and e.edge, a .. " is held")
        T.truthy(e and e.client, a .. " is alpha only")
        T.eq(type(e and e.shown), "function", a .. " says what it drew (Conditions.Visible)")
    end
    T.eq(C.Effect("text").value, "text")
    T.eq(C.Effect("swap").value, "icon")
    for _, a in ipairs({ "sparkle", "screen", "pulse", "border", "halo" }) do
        T.eq(C.Effect(a).value, "color", a .. " takes a color")
    end
    T.eq(C.Effect("flash").value, "flash", "flash takes a color and how often")
    T.truthy(C.Effect("flash").hides, "a repeating flash goes as its line turns off")
    noErrors()
end)

T.test("looks: every condition takes them; a client one only the held ones; a clause-only one none", function()
    local _, ns = world()
    local C = ns.Conditions
    for _, c in ipairs(C.List()) do
        local only = {}
        for _, a in ipairs(c.looks or {}) do only[a] = true end
        for _, l in ipairs(C.Looks()) do
            local has = c.actions[l.action] ~= nil
            if c.clauseOnly then
                T.falsy(has, c.key .. " is a clause only: no " .. l.action)
            elseif c.looks then
                T.eq(has, only[l.action] == true, c.key .. " takes only its own looks: " .. l.action)
            elseif c.secrecy == "client" then
                T.eq(has, C.Effect(l.effect).client == true, c.key .. " " .. l.action)
            else
                T.truthy(has, c.key .. " takes " .. l.action)
            end
        end
    end
    T.falsy(C.Fits("targetLow", "flash"), "no flash on a client moment")
    T.truthy(C.Fits("targetLow", "border"), "a border is alpha only")
    noErrors()
end)

T.test("looks: a look's value is cleaned as saved: a color, a few words, an icon", function()
    local _, ns = world()
    local C = ns.Conditions
    T.deq(C.CleanValue("color", { 1, 0.5, 0, 0.3 }), { 1, 0.5, 0 })
    T.isnil(C.CleanValue("color", "red"))
    T.eq(C.CleanValue("text", "  Kick!  "), "Kick!", "trimmed")
    T.eq(C.CleanValue("text", "|cffff0000Red"), "cffff0000Red", "no escape codes")
    T.isnil(C.CleanValue("text", ""), "nothing")
    T.isnil(C.CleanValue("text", string.rep("a", C.TEXT_MAX + 1)), "too long")
    T.eq(C.CleanValue("text", "ÄÖÜ"), "ÄÖÜ", "letters, not bytes")
    T.eq(C.CleanValue("icon", 136048), 136048)
    T.isnil(C.CleanValue("icon", -1))
    T.isnil(C.CleanValue("icon", "|T"), "no escape")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Saved rules from before pop and shake went (Conditions.VERSION 3)
-- ---------------------------------------------------------------------

-- The saved rules, made if need be, with version v and rules for keys.
local function saved(ns, v, rules)
    ns.Conditions.Rule("none")
    local profile = ns.Bridge.ProfileOf()
    EZCDMDB.conditionsVersion = v
    EZCDMDB.conditions[profile] = rules
    return EZCDMDB.conditions[profile]
end

T.test("looks migrate: saved pop and shake lines go; the rest of the rule stays as it was", function()
    local _, ns, _, key = world()
    local rules = saved(ns, 2, {
        [key] = { notUsable = { pop = true, flash = { value = GOLD } }, cantCast = { shake = true, border = true } },
        ["other"] = { noMana = { pop = true, shake = true } },
    })
    T.deq(ns.Conditions.Rule(key), { notUsable = { flash = { value = GOLD } }, cantCast = { border = true } },
        "a version 2 cantCast stays cantCast")
    T.eq(EZCDMDB.conditionsVersion, ns.Conditions.VERSION)
    T.deq(rules[key], { notUsable = { flash = { value = GOLD } }, cantCast = { border = true } }, "dropped as saved")
    T.isnil(rules.other, "a rule of pop and shake only goes whole")
    noErrors()
end)

T.test("looks migrate: a version 1 rule moves cantCast to notUsable and drops pop too", function()
    local _, ns, _, key = world()
    local rules = saved(ns, 1, { [key] = { cantCast = { pop = true, glow = true } } })
    T.deq(ns.Conditions.Rule(key), { notUsable = { glow = true } })
    T.deq(rules[key], { notUsable = { glow = true } })
    noErrors()
end)

T.test("looks migrate: the cooldownReset moment goes, and lines with it as a clause", function()
    local _, ns, _, key = world()
    local rules = saved(ns, 3, {
        [key] = { cooldownReset = { glow = true, sound = true },
                  notUsable = { glow = true, flash = { value = GOLD, clauses = { { cond = "cooldownReset" } } } } },
        ["other"] = { cooldownReset = { glow = true } },
    })
    T.deq(ns.Conditions.Rule(key), { notUsable = { glow = true } })
    T.eq(EZCDMDB.conditionsVersion, ns.Conditions.VERSION)
    T.eq(ns.Conditions.VERSION, 6)
    T.deq(rules[key], { notUsable = { glow = true } }, "dropped as saved")
    T.isnil(rules.other, "a rule of that moment only goes whole")
    noErrors()
end)

T.test("looks migrate: the targetInterruptible moment goes, and lines with it as a clause", function()
    local _, ns, _, key = world()
    local rules = saved(ns, 5, {
        [key] = { targetInterruptible = { glow = true, gray = true },
                  targetCasting = { glow = true, flash = { value = GOLD, clauses = { { cond = "targetInterruptible" } } } } },
        ["other"] = { targetInterruptible = { glow = true } },
    })
    T.deq(ns.Conditions.Rule(key), { targetCasting = { glow = true } })
    T.eq(EZCDMDB.conditionsVersion, ns.Conditions.VERSION)
    T.deq(rules[key], { targetCasting = { glow = true } }, "dropped as saved")
    T.isnil(rules.other, "a rule of that moment only goes whole")
    noErrors()
end)

T.test("looks migrate: a version 4 rule is left as it is", function()
    local _, ns, _, key = world()
    saved(ns, 4, { [key] = { notUsable = { flash = { value = GOLD } } } })
    T.deq(ns.Conditions.Rule(key), { notUsable = { flash = { value = GOLD } } })
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Grammar: words, values, round trips
-- ---------------------------------------------------------------------

T.test("looks grammar: lines compile, read back and say their words", function()
    local _, ns, _, key = world()
    local G, D = ns.Grammar, ns.Draft
    local lines = { L("unusable", "flash", GOLD), L("blocked", "text", "Kick!"), L("short", "swap", 136048),
                    L("unusable", "border") }
    local ok, why = D.Write(key, { lines = lines })
    T.truthy(ok, tostring(why))
    T.deq(ns.Conditions.Rule(key), {
        notUsable = { flash = { value = GOLD }, border = true },
        cantCast = { text = { value = "Kick!" } },
        noMana = { swap = { value = 136048 } },
    })
    local back = {}
    for _, l in ipairs(D.Rules(key).lines) do back[l.moment .. " " .. l.action] = l.value end
    T.deq(back["unusable flash"], GOLD)
    T.eq(back["blocked text"], "Kick!")
    T.eq(back["short swap"], 136048)
    T.eq(G.Describe(L("unusable", "flash", GOLD)), "When it can't be used, flash.")
    T.eq(G.Describe(L("blocked", "text", "Kick!")), "When not ready, show words.")
    T.eq(G.Describe(L("short", "swap", 136048)), "When low power, swap the icon.")
    T.eq(G.Describe(L("unusable", "halo")), "When it can't be used, light a halo.")
    noErrors()
end)

T.test("looks grammar: words and an icon must be picked; a bad value is refused", function()
    local _, ns = world()
    local G = ns.Grammar
    local function codes(p)
        local out = {}
        for _, x in ipairs(p) do out[#out + 1] = x.code end
        return table.concat(out, ",")
    end
    local _, p = G.Compile({ lines = { L("blocked", "text") } })
    T.eq(codes(p), "blank", "no words yet")
    _, p = G.Compile({ lines = { L("blocked", "swap") } })
    T.eq(codes(p), "blank", "no icon yet")
    _, p = G.Compile({ lines = { L("blocked", "text", string.rep("x", 40)) } })
    T.eq(codes(p), "value", "too many letters")
    _, p = G.Compile({ lines = { L("blocked", "pulse", "red") } })
    T.eq(codes(p), "value", "a color is three numbers")
    local f
    f, p = G.Compile({ lines = { L("blocked", "pulse") } })
    T.eq(codes(p), "")
    T.deq(f["ez:cantCast:pulse"], true, "no color: the accent")
    noErrors()
end)

T.test("looks grammar: a client clause goes only on a line whose look is held", function()
    local w = W.Build("WARRIOR")
    local G = w.ns.Grammar
    local _, p = G.Compile({ lines = { { moment = "targetEnemy", action = "flash",
        clauses = { { cond = "targetLow" } } } } })
    T.eq(p[1] and p[1].code, "secret", "a flash fires once; nothing tells it the secret turned on")
    _, p = G.Compile({ lines = { { moment = "targetEnemy", action = "border",
        clauses = { { cond = "targetLow" } } } } })
    T.eq(#p, 0, "a border is alpha only")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Once, as the line turns on
-- ---------------------------------------------------------------------

T.test("looks flash: Daylight UI's wash, flashed once as the line turns on, in its color", function()
    local DUI, ns, _, key = world({ L("unusable", "flash", GOLD) })
    T.isnil(ns.Looks.Fired(key, "flash"), "castable: nothing")
    block()
    local f = ns.Looks.Fired(key, "flash")
    T.truthy(f, "fired")
    local tex = f.shown
    T.eq(tex:GetParent():GetParent(), holderOf(DUI, ns, key), "on the piece's holder")
    local r, g, b, a = tex:GetVertexColor()
    if tex.__color then r, g, b, a = unpack(tex.__color) end
    T.truthy(tex.__duiFlash, "played by Motion.Flash")
    local at = f.at
    ns.Conditions.Refresh(key)
    T.eq(ns.Looks.Fired(key, "flash").at, at, "still on: no second flash")
    unblock()
    block()
    T.truthy(ns.Looks.Fired(key, "flash"), "on again: fires again")
    noErrors()
end)

T.test("looks once: motion off in Daylight UI keeps every one-shot look away", function()
    local _, ns, _, key = world({ L("unusable", "flash"),
        L("unusable", "sparkle"), L("unusable", "screen") }, false)
    block()
    for _, a in ipairs(ONCE) do T.isnil(ns.Looks.Fired(key, a), a .. ": nothing with motion off") end
    noErrors()
end)

T.test("looks sparkle: the twinkle glow for one lap, then out", function()
    local DUI, ns, _, key = world({ L("unusable", "sparkle", GOLD) })
    block()
    local f = ns.Looks.Fired(key, "sparkle")
    T.truthy(f, "fired")
    T.eq(f.shown:GetParent(), holderOf(DUI, ns, key), "its frame on the holder")
    T.eq(ns.Bridge.GlowLap("twinkle"), DUI.Widgets.GLOW_LAP.twinkle, "Daylight UI's lap")
    noErrors()
end)

T.test("looks screen: Daylight UI's vignette over the whole screen, in and out", function()
    local DUI, ns = world({ L("unusable", "screen", GOLD) })
    block()
    local edge = ns.Looks.Edge()
    T.truthy(edge, "the screen edge")
    T.eq(edge:GetParent(), UIParent, "over the screen")
    T.eq(edge.tex:GetTexture(), DUI.API.Media("portrait-vignette.png"), "Daylight UI's vignette art")
    T.falsy(edge:IsMouseEnabled(), "never takes a click")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Held while the line is on
-- ---------------------------------------------------------------------

T.test("looks held: each shows while its line is on and goes with it", function()
    local DUI, ns, _, key = world({ L("unusable", "pulse"), L("blocked", "border", GOLD), L("short", "halo"),
        L("unusable", "text", "Kick!"), L("blocked", "swap", 136048) })
    local C = ns.Conditions
    for _, id in ipairs({ "notUsable:pulse", "cantCast:border", "notUsable:text", "cantCast:swap" }) do
        T.falsy(C.Visible(key, id).lit, id .. ": off while castable")
    end
    block()
    for _, id in ipairs({ "notUsable:pulse", "cantCast:border", "notUsable:text", "cantCast:swap" }) do
        local v = C.Visible(key, id)
        T.truthy(v.lit and v.shown, id .. ": on")
    end
    local holder = holderOf(DUI, ns, key)
    T.eq(ns.Looks.Frame(holder, "text").words:GetText(), "Kick!", "the line's words")
    local swap = ns.Overlay.CopyOn(holder, "swap")
    T.eq(swap.tex:GetTexture(), 136048, "the picked icon")
    T.eq(swap.tex:IsDesaturated(), false)
    T.truthy(ns.Looks.Frame(holder, "border").shell, "a Style.Shell outline")
    unblock()
    for _, id in ipairs({ "notUsable:pulse", "cantCast:border", "notUsable:text", "cantCast:swap" }) do
        T.falsy(C.Visible(key, id).shown, id .. ": gone")
    end
    noErrors()
end)

T.test("looks pulse: Daylight UI's own pulse driver breathes it; still with motion off", function()
    local DUI, ns, AB, key = world({ L("unusable", "pulse") })
    block()
    local f = ns.Looks.Frame(holderOf(DUI, ns, key), "pulse")
    T.truthy(AB.CdmEffects.Flashing(f), "on CdmEffects.Flash's driver")
    unblock()
    T.falsy(AB.CdmEffects.Flashing(f), "off the driver with the line")
    local DUI2, ns2, AB2, key2 = world({ L("unusable", "pulse") }, false)
    block()
    local f2 = ns2.Looks.Frame(holderOf(DUI2, ns2, key2), "pulse")
    T.truthy(f2:IsShown(), "shown")
    T.falsy(AB2.CdmEffects.Flashing(f2), "motion off: still")
    noErrors()
end)

T.test("looks halo: Daylight UI's aura halo art behind the piece", function()
    local DUI, ns, _, key = world({ L("unusable", "halo", GOLD) })
    block()
    local f = ns.Looks.Frame(holderOf(DUI, ns, key), "halo")
    T.eq(f.tex:GetTexture(), DUI.Style.AURA_HALO, "Style.AURA_HALO")
    T.truthy(f:GetFrameLevel() < ns.Conditions.FrameOf(key):GetFrameLevel(), "behind the piece")
    noErrors()
end)

T.test("looks client: a held look hangs under the layer the game drives", function()
    local w = W.Build("WARRIOR")
    local key = CW.ID(EXECUTE, W.ESSENTIAL)
    local D = w.AB.CdmData
    if not D.Get(1).pieces[key] then D.AddPiece(D.Ensure(1), key, "icon", 0, 0) end
    w.Pass()
    local ok, why = w.ns.Draft.Write(key, { lines = { { moment = "targetLow", action = "border" },
        { moment = "targetLow", action = "text", value = "Low!" } } })
    T.truthy(ok, tostring(why))
    w.Pass()
    w.NewTarget()
    w.EnterCombat()
    w.Health("target", 0.1, "secret")
    for _, id in ipairs({ "targetLow:border", "targetLow:text" }) do
        local v = w.ns.Conditions.Visible(key, id)
        T.eq(v.alpha, w.ns.Conditions.SECRET, id .. ": the game's secret")
        T.truthy(v.layered, id .. ": under the driven layer")
    end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Cost
-- ---------------------------------------------------------------------

T.test("looks cost: no look runs an OnUpdate of its own", function()
    local DUI, ns, _, key = world({ L("unusable", "pulse"), L("unusable", "flash"), L("unusable", "sparkle"),
        L("blocked", "border"), L("blocked", "text", "Hi") })
    block()
    local holder = holderOf(DUI, ns, key)
    for _, name in ipairs({ "pulse", "flash", "border", "text" }) do
        local f = ns.Looks.Frame(holder, name)
        T.isnil(f and f.__scripts and f.__scripts.OnUpdate, name .. ": no OnUpdate")
    end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The drawer
-- ---------------------------------------------------------------------

local function editor(ns, AB, key)
    T.truthy(AB.CdmEditor.Open())
    stub.RunTimers()
    AB.CdmEditor.Select(key)
    stub.RunTimers()
    return ns.Drawer
end

local function sentences(Drawer)
    local out = {}
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b:IsShown() and b.line then out[#out + 1] = b end
    end
    return out
end

-- Line i's Options row, or nil.
local function optionsOf(Drawer, i)
    local b = sentences(Drawer)[i]
    for _, o in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b and o:IsShown() and o.options == b.line then return o end
    end
end

-- Line i's word of a kind, in its sentence or its Options row ("and" is "+ and").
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

local strip
strip = function(Drawer)
    local out = { keys = {}, chip = {} }
    for _, b in ipairs(Drawer.Parts().stripStack.pieces) do
        if b:IsShown() then
            if b.box then out.box = b.box; out.range = b.range end
            if b.tokens and b.choices then
                for _, t in ipairs(b.tokens) do
                    out.keys[#out.keys + 1] = tostring(t.piece.key)
                    out.chip[t.piece.key] = t
                end
            end
        end
    end
    -- A moment, condition or action word's choices are in the panel.
    for _, r in ipairs(Drawer.Panel().Rows()) do
        out.keys[#out.keys + 1] = tostring(r.key)
        out.chip[r.key] = r
    end
    return out
end

-- An Options value's choices are in Daylight UI's menu, while it is open.
local stripOnly = strip
strip = function(Drawer)
    local out = stripOnly(Drawer)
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

-- Line i's Options row as words, without its "+ and".
local function optionsText(Drawer, i)
    local o = optionsOf(Drawer, i)
    return o and (o.said:gsub("%s*%+ and$", "")) or nil
end

-- Types text in the Options box that has the keyboard, and presses away (a commit).
local function typeBox(text)
    local box = stub.focus
    T.truthy(box and box.piece and box.piece.box, "an Options box has the keyboard")
    box:SetText(text)
    box:ClearFocus()
end


T.test("looks drawer: the action panel offers the looks in their groups", function()
    local _, ns, AB, key = world({ L("unusable", "glow") })
    local Drawer = editor(ns, AB, key)
    wordOf(Drawer, 1, "action"):Click()
    local keys = " " .. table.concat(strip(Drawer).keys, " ") .. " "
    local groups = { flash = "effects", sparkle = "effects", pulse = "effects", halo = "effects", flare = "effects",
        border = "effects", text = "icon", swap = "icon", screen = "alerts" }
    for k, g in pairs(groups) do
        T.truthy(keys:find(" " .. k .. " ", 1, true), k .. ": " .. keys)
        T.eq(strip(Drawer).chip[k].group, g, k .. "'s column")
    end
    strip(Drawer).chip.halo:Click()
    T.deq(ns.Conditions.Rule(key), { notUsable = { halo = true } }, "written at once")
    T.eq(sentences(Drawer)[1].said, "When it can't be used, light a halo.")
    T.eq(optionsText(Drawer, 1), "Color: accent", "its color in the Options row")
    noErrors()
end)

T.test("looks drawer: words are typed in Daylight UI's box; too many letters write nothing", function()
    local DUI, ns, AB, key = world({ L("unusable", "glow") })
    local Drawer = editor(ns, AB, key)
    wordOf(Drawer, 1, "action"):Click()
    strip(Drawer).chip.text:Click()
    T.eq(sentences(Drawer)[1].said, "When it can't be used, show words.")
    T.eq(optionsText(Drawer, 1), "Words: type\226\128\166", "its words, blank, in the Options row")
    wordOf(Drawer, 1, "text"):Click()
    local box = wordOf(Drawer, 1, "text")
    T.truthy(box.piece.box and box.hint, "Daylight UI's own box, in place of the value")
    T.truthy(box:HasFocus(), "with the keyboard")
    typeBox(string.rep("x", 30))
    T.isnil(ns.Conditions.Rule(key), "too long: nothing written")
    local note
    for _, t in ipairs(optionsOf(Drawer, 1).tokens) do
        if t.text and t.text.GetText and (stub.Text(t.text) or ""):find("letters") then note = t end
    end
    T.truthy(note, "how many letters fit, beside it")
    local bad = DUI.API.Colors().BAD
    local r, g, b = note.text:GetTextColor()
    T.deq({ r, g, b }, { bad[1], bad[2], bad[3] }, "its note turns BAD")
    wordOf(Drawer, 1, "text"):SetFocus()
    typeBox("Kick!")
    T.deq(ns.Conditions.Rule(key), { notUsable = { text = { value = "Kick!" } } }, "written")
    T.eq(optionsText(Drawer, 1), "Words: Kick!")
    noErrors()
end)

T.test("looks drawer: the icon word opens Daylight UI's icon picker; its pick is written", function()
    local DUI, ns, AB, key = world({ L("unusable", "glow") })
    local asked
    DUI.Widgets.PickIcon = function(spec) asked = spec end
    local Drawer = editor(ns, AB, key)
    wordOf(Drawer, 1, "action"):Click()
    strip(Drawer).chip.swap:Click()
    T.eq(optionsText(Drawer, 1), "Icon: pick\226\128\166")
    wordOf(Drawer, 1, "icon"):Click()
    T.truthy(asked, "Widgets.PickIcon asked")
    T.eq(type(asked.onPick), "function")
    asked.onPick(136048)
    T.deq(ns.Conditions.Rule(key), { notUsable = { swap = { value = 136048 } } })
    noErrors()
end)

T.test("looks drawer: a one-shot look says so while Daylight UI's motion is off", function()
    local _, ns, AB, key = world({ L("unusable", "flash"), L("unusable", "border") }, false)
    local Drawer = editor(ns, AB, key)
    local notes = {}
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b:IsShown() and b.motionOff then notes[#notes + 1] = b.motionOff end
    end
    T.eq(#notes, 1, "under the flash line only")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Glow style and color per line (built before this task; checked here)
-- ---------------------------------------------------------------------

T.test("looks glow: an EZ-CDM glow line runs API.GlowAround in its own style and color", function()
    local DUI, ns, _, key = world({ { moment = "unusable", action = "glow", value = GOLD, style = "comet" },
        { moment = "short", action = "glow" } })
    local asked = {}
    local keep = DUI.API.GlowAround
    DUI.API.GlowAround = function(frame, on, opts)
        if on then asked[#asked + 1] = opts end
        return keep(frame, on, opts)
    end
    block()
    DUI.API.GlowAround = keep
    T.eq(asked[1] and asked[1].style, "comet", "the line's own style")
    T.deq(asked[1] and { asked[1].r, asked[1].g, asked[1].b }, GOLD, "the line's own color")
    T.deq(ns.Conditions.Rule(key).notUsable.glow, { value = GOLD, style = "comet" }, "saved per line")
    noErrors()
end)

T.test("looks glow: a 2.5.3 shape (Brackets) draws as Daylight UI draws it, not as Circling", function()
    local DUI, ns, _, key = world({ { moment = "unusable", action = "glow", value = GOLD, style = "bracket" } })
    T.truthy(DUI.Widgets.SIGNALS.bracket, "Daylight UI 2.5.3 has Brackets")
    local asked = {}
    local keep = DUI.Widgets.GlowAround
    DUI.Widgets.GlowAround = function(host, on, opts)
        if on then asked[#asked + 1] = opts end
        return keep(host, on, opts)
    end
    block()
    DUI.Widgets.GlowAround = keep
    local o = asked[#asked]
    T.truthy(o, "Daylight UI's glow lit")
    T.eq(o.style, "bracket", "Brackets, not Circling")
    T.deq(o.lo, GOLD, "the line's color")
    T.isnil(o.thick, "a shape brings its own sizes, as CdmEffects draws it")
    T.eq(ns.Conditions.Rule(key).notUsable.glow.style, "bracket")
    noErrors()
end)

T.test("looks glow: a softer ring draws Daylight UI's ring on a dim frame at its brightness", function()
    local DUI, ns = world({ { moment = "unusable", action = "glow", style = "ring", bright = 0.5 } })
    local Fx = stub.actionbars.CdmEffects
    local on = {}
    local keep = Fx.SetGlow
    Fx.SetGlow = function(item, lit, c)
        if lit then on[#on + 1] = item end
        return keep(item, lit, c)
    end
    block()
    Fx.SetGlow = keep
    local f = on[#on]
    T.truthy(f, "Daylight UI's ring lit")
    T.eq(f:GetAlpha(), 0.5, "on a frame at the line's brightness")
    noErrors()
end)

T.test("looks glow: a softer glow line draws on a dim frame at its brightness", function()
    local DUI, ns, _, key = world({ { moment = "unusable", action = "glow", style = "comet", bright = 0.4 } })
    local asked, where = {}, {}
    local W = DUI.Widgets
    local keep = W.GlowAround
    W.GlowAround = function(host, on, opts)
        if on then asked[#asked + 1], where[#where + 1] = opts, opts.frame end
        return keep(host, on, opts)
    end
    block()
    W.GlowAround = keep
    T.eq(ns.Conditions.Rule(key).notUsable.glow.bright, 0.4, "saved per line")
    local f = where[#where]
    T.truthy(f, "Daylight UI's strip lit")
    T.eq(f:GetAlpha(), 0.4, "on a frame at the line's brightness")
    T.truthy(f:GetParent() ~= nil and f:GetParent():GetAlpha() ~= nil, "a child over the line's target")
    noErrors()
end)

T.test("looks glow: Brightness shows on EZ-CDM's glow lines only, and round-trips", function()
    local _, ns = world({})
    local G = ns.Grammar
    local function brightOf(line)
        for _, o in ipairs(G.Options(line)) do if o.key == "bright" then return o.value end end
    end
    T.eq(brightOf({ moment = "unusable", action = "glow" }), "100%", "full by default")
    T.eq(brightOf({ moment = "unusable", action = "glow", bright = 0.4 }), "40%")
    T.eq(brightOf({ moment = "ready", action = "glow" }), "100%", "the ready glow too (Ready.lua draws it below 100%)")
    T.isnil(brightOf({ moment = "usable", action = "glow" }), "Daylight UI's usable glow takes none yet")
    T.falsy(G.IsBright(0.05), "under 10% refused")
    T.truthy(G.IsBright(1))
    noErrors()
end)

T.test("looks glow: a gradient glow line lights Daylight UI's strip from its first color to its second", function()
    local PAIR = { lo = { 1, 0, 0 }, hi = { 0, 0, 1 } }
    local DUI, ns, _, key = world({ { moment = "unusable", action = "glow", value = PAIR, style = "comet" } })
    local asked = {}
    local W = DUI.Widgets
    local keep = W.GlowAround
    W.GlowAround = function(host, on, opts)
        if on then asked[#asked + 1] = opts end
        return keep(host, on, opts)
    end
    block()
    W.GlowAround = keep
    T.deq(ns.Conditions.Rule(key).notUsable.glow, { value = PAIR, style = "comet" }, "the pair saved per line")
    local o = asked[#asked]
    T.truthy(o, "Daylight UI's strip lit")
    T.eq(o.style, "comet")
    T.deq(o.lo, PAIR.lo, "from the first color")
    T.deq(o.hi, PAIR.hi, "to the second")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Flash again and again (1.3.0, docs/tasks/r130-looks.md)
-- ---------------------------------------------------------------------

local AGAIN = { GOLD[1], GOLD[2], GOLD[3], again = true }

-- C_Timer.After's delays from now on, and the undo.
local function delays()
    local got, keep = {}, C_Timer.After
    C_Timer.After = function(d, fn) got[#got + 1] = d; return keep(d, fn) end
    return got, function() C_Timer.After = keep end
end

local function flashes(ns, key)
    local f = ns.Looks.Fired(key, "flash")
    return f and f.n or 0
end

T.test("looks flash: its value keeps a color and again; a 1.2.0 color loads as it was", function()
    local _, ns, _, key = world()
    local C = ns.Conditions
    T.deq(C.CleanValue("flash", GOLD), GOLD, "a bare color, as 1.2.0 saved it")
    T.deq(C.CleanValue("flash", { 1, 0.5, 0, 0.3, again = true }), { 1, 0.5, 0, again = true })
    T.deq(C.CleanValue("flash", { again = true }), { again = true }, "the accent, again and again")
    T.isnil(C.CleanValue("flash", { again = false }), "once in the accent is no value")
    T.isnil(C.CleanValue("flash", {}))
    T.isnil(C.CleanValue("flash", "red"))
    T.eq(C.VERSION, 6, "no migration")
    saved(ns, 6, { [key] = { notUsable = { flash = { value = GOLD } } } })
    T.deq(C.Rule(key), { notUsable = { flash = { value = GOLD } } }, "a 1.2.0 save reads unchanged")
    noErrors()
end)

T.test("looks flash: once never starts a beat", function()
    local DUI, ns, _, key = world({ L("unusable", "flash", GOLD) })
    local got, undo = delays()
    block()
    undo()
    T.eq(flashes(ns, key), 1, "one flash")
    T.falsy(ns.Looks.Beating(holderOf(DUI, ns, key), "notUsable:flash"))
    local every = ns.Bridge.GlowLap("twinkle") / 2
    for _, d in ipairs(got) do T.truthy(d ~= every, "no beat timer") end
    noErrors()
end)

T.test("looks flash: again and again beats twice each Twinkle lap while its line holds", function()
    local DUI, ns, _, key = world({ L("unusable", "flash", AGAIN) })
    local holder = holderOf(DUI, ns, key)
    local got, undo = delays()
    usable(false, false)
    stub.FireEvent("SPELL_UPDATE_USABLE")
    stub.RunTimersOnce(); stub.RunTimersOnce(); stub.RunTimersOnce()
    local n = flashes(ns, key)
    T.truthy(n >= 1, "flashed as it turned on")
    T.truthy(ns.Looks.Beating(holder, "notUsable:flash"), "beating")
    local lap = 0
    for _, d in ipairs(got) do if d == DUI.Widgets.GLOW_LAP.twinkle / 2 then lap = lap + 1 end end
    T.truthy(lap >= 1, "its beat is half Daylight UI's Twinkle lap")
    T.eq(DUI.Widgets.GLOW_LAP.twinkle / 2, 1.2, "1.2 s, as the owner approved")
    stub.RunTimersOnce()
    T.eq(flashes(ns, key), n + 1, "one more flash each beat")
    stub.RunTimersOnce()
    T.eq(flashes(ns, key), n + 2)
    local tex = ns.Looks.Fired(key, "flash").shown
    T.truthy(tex.__duiFlash, "each one Motion.Flash")
    undo()
    unblock()
    T.falsy(ns.Looks.Beating(holder, "notUsable:flash"), "off: the beat ends")
    local m = flashes(ns, key)
    stub.RunTimers()
    T.eq(flashes(ns, key), m, "no flash after the line turns off")
    noErrors()
end)

T.test("looks flash: motion off skips the beats, and they come back with it", function()
    local DUI, ns, _, key = world({ L("unusable", "flash", AGAIN) })
    block()
    local n = flashes(ns, key)
    DUI.DB.General().motion = false
    stub.RunTimersOnce(); stub.RunTimersOnce()
    T.eq(flashes(ns, key), n, "motion off: no flash")
    T.truthy(ns.Looks.Beating(holderOf(DUI, ns, key), "notUsable:flash"), "the beat waits")
    DUI.DB.General().motion = true
    stub.RunTimersOnce()
    T.eq(flashes(ns, key), n + 1, "motion on: flashing again")
    noErrors()
end)

T.test("looks flash: a line that goes ends its beat", function()
    local DUI, ns, AB, key = world({ L("unusable", "flash", AGAIN) })
    block()
    local holder = holderOf(DUI, ns, key)
    T.truthy(ns.Looks.Beating(holder, "notUsable:flash"), "beating")
    local ok = ns.Draft.Write(key, { lines = { L("unusable", "border") } })
    T.truthy(ok)
    pass(AB)
    T.falsy(ns.Looks.Beating(holder, "notUsable:flash"), "its line went: no beat")
    noErrors()
end)

T.test("looks flash drawer: \"once\" or \"again and again\", then its color", function()
    local _, ns, AB, key = world({ L("unusable", "flash") })
    local Drawer = editor(ns, AB, key)
    T.eq(sentences(Drawer)[1].said, "When it can't be used, flash.")
    T.eq(optionsText(Drawer, 1), "Repeat: once · Color: accent")
    wordOf(Drawer, 1, "flashRepeat"):Click()
    T.eq(table.concat(strip(Drawer).keys, " "), "once again")
    strip(Drawer).chip.again:Click()
    T.deq(ns.Conditions.Rule(key), { notUsable = { flash = { value = { again = true } } } }, "written at once")
    T.eq(optionsText(Drawer, 1), "Repeat: until it stops · Color: accent")
    T.eq(ns.Grammar.Describe(L("unusable", "flash", AGAIN)), "When it can't be used, flash.")
    -- Daylight UI's menu closes on a pick; it opens again on the word.
    wordOf(Drawer, 1, "flashRepeat"):Click()
    strip(Drawer).chip.once:Click()
    T.deq(ns.Conditions.Rule(key), { notUsable = { flash = true } }, "once in the accent: back to no value")
    noErrors()
end)
