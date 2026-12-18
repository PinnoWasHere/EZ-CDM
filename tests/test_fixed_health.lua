local stub = require("stub")   -- T (test helpers) is a global set by tests/run.lua
local CW = require("cdmworld")
local W = require("classworld")

-- Fixed health (docs/specs/fixed-health.md): "my target is below 250,000 health" and
-- "I'm below 20,000 health". Health is secret, so the line's layer hangs in a clip
-- window that a StatusBar (0 to health, value n) places over the icon only when full.
-- The fake game keeps UnitHealth secret always (secret_api), as seen in game. It
-- doesn't draw a StatusBar, so shows() models the client's: full when value >= max.
-- Covers Conditions.lua (the drive, the saved flag), Grammar.lua (the words) and
-- Drawer.lua (the number strip's toggle).

local EXECUTE, LIGHTNING_BOLT = 5308, 403

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.eq(stub.lockErrors, 0, "no call the client refuses")
end

-- A class logged in with spell id placed as an icon: a catalogue spell by its
-- Essential row, any other by its tray key (as test_batch_b places them).
local function place(class, id)
    local w = W.Build(class)
    local key
    local r = w.Row(id)
    if r and r.category == W.ESSENTIAL then
        key = CW.ID(r.spell, r.category)
    else
        stub.knownSpells[id] = true
        stub.spells[id] = stub.spells[id] or { name = "Spell " .. id }
        key = assert(w.AB.CdmEditor.KeyForID("spell", tostring(id)))
    end
    w.AB.CdmData.AddPiece(w.AB.CdmData.Ensure(1), key, "icon", 0, 0)
    w.Pass()
    return w, key
end

local function rule(w, key, line)
    line.action = line.action or "glow"
    local ok, why = w.ns.Draft.Write(key, { lines = { line } })
    w.Pass()
    return ok, why
end

-- unit's health in hit points; the game hands it back secret.
local function health(w, unit, hp)
    stub.units[unit] = stub.units[unit] or {}
    stub.units[unit].health = hp
    stub.FireEvent("UNIT_HEALTH", unit)
    for _ = 1, 3 do stub.RunTimers() end
    w.Pass()
end

-- Whether the line's layer shows through its window now: the layer and its window
-- are on show and the bar is full, as the client fills a StatusBar.
local function shows(w, key, id)
    local C = w.ns.Conditions
    local layer = C.Layer(key, id)
    if not layer then return false end
    local rig = C.RigOf(layer)
    T.truthy(rig, "a fixed health line has its window")
    T.truthy(layer:GetParent() == rig.window, "the layer hangs in the window")
    if not layer:IsVisible() then return false end
    local _, max = rig.bar:GetMinMaxValues()
    return stub.Plain(rig.bar:GetValue()) >= stub.Plain(max)
end

-- ---------------------------------------------------------------------
-- The saved rule
-- ---------------------------------------------------------------------

T.test("fixed health: the unit flag saves beside n; old rules read as %", function()
    local w, key = place("WARRIOR", EXECUTE)
    local C, D = w.ns.Conditions, w.ns.Draft
    T.truthy(rule(w, key, { moment = "targetLow", n = 400000, unit = "health" }))
    T.deq(C.Rule(key), { targetLow = { glow = { n = 400000, unit = "health" } } })
    local back
    for _, l in ipairs(D.Rules(key).lines) do if l.moment == "targetLow" then back = l end end
    T.eq(back.n, 400000)
    T.eq(back.unit, "health", "reads back with its unit")
    T.truthy(rule(w, key, { moment = "targetLow", unit = "health" }))
    T.deq(C.Rule(key), { targetLow = { glow = { unit = "health" } } }, "the health default saves no n")
    T.eq(C.NumberOf("targetLow", nil, "health"), 250000)
    T.eq(C.NumberOf("playerLow", nil, "health"), 20000)
    -- An old rule, saved before the flag: n is a percent.
    T.truthy(rule(w, key, { moment = "targetLow", n = 35 }))
    T.deq(C.Rule(key), { targetLow = { glow = { n = 35 } } })
    T.eq(C.Lines(key)[1].parts[1].unit, nil, "no unit: a percent")
    -- Ranges: % stays 1 to 99; health runs 1 to at least 10,000,000.
    T.falsy(C.NumberFits("targetLow", 250000), "250000 isn't a percent")
    T.truthy(C.NumberFits("targetLow", 10000000, "health"))
    T.truthy(C.NumberFits("targetLow", C.HEALTH_MAX, "health"))
    T.falsy(C.NumberFits("targetLow", C.HEALTH_MAX + 1, "health"))
    T.falsy(C.NumberFits("targetLow", 0, "health"))
    T.falsy(C.UnitFits("powerLow", "health"), "power takes no health number")
    local ok = rule(w, key, { moment = "targetLow", n = 99, unit = "mana" })
    T.falsy(ok, "an unknown unit is refused")
    -- In a clause too.
    T.truthy(rule(w, key, { moment = "targetBoss", clauses = { { cond = "targetLow", n = 300000, unit = "health" } } }))
    T.deq(C.Rule(key), { targetBoss = { glow = { clauses = { { cond = "targetLow", n = 300000, unit = "health" } } } } })
    noErrors()
end)

T.test("fixed health: the words read the number in full", function()
    local w, key = place("WARRIOR", EXECUTE)
    local G, kind = w.ns.Grammar, w.ns.Grammar.Kind(key)
    T.eq(G.Describe({ moment = "targetLow", action = "glow", n = 250000, unit = "health" }, kind),
        "When my target is below 250,000 health, glow.")
    T.eq(G.Describe({ moment = "playerLow", action = "glow", n = 20000, unit = "health" }, kind),
        "When I'm below 20,000 health, glow.")
    T.eq(G.Describe({ moment = "targetLow", action = "glow", unit = "health" }, kind),
        "When my target is below 250,000 health, glow.", "the default in full")
    T.eq(G.Describe({ moment = "targetLow", action = "glow", n = 20 }, kind),
        "When my target is below 20% health, glow.", "a percent as before")
    T.eq(G.Describe({ moment = "targetBoss", action = "glow",
        clauses = { { cond = "targetLow", n = 1234567, unit = "health" } } }, kind),
        "When my target is a boss and my target is below 1,234,567 health, glow.")
    T.eq(G.NumberText(999, "health"), "999")
    T.eq(G.NumberText(1000, "health"), "1,000")
    T.eq(G.NumberText(999999999, "health"), "999,999,999")
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The drive
-- ---------------------------------------------------------------------

T.test("fixed health: my target lit at or below the number, dark above, none and dead dark", function()
    local w, key = place("WARRIOR", EXECUTE)
    T.truthy(rule(w, key, { moment = "targetLow", n = 250000, unit = "health" }))
    local id = "targetLow:glow"
    w.KillTarget()
    T.falsy(shows(w, key, id), "no target: dark")
    w.NewTarget()
    health(w, "target", 900000)
    T.truthy(issecretvalue(UnitHealth("target")), "the game keeps the target's health secret")
    T.falsy(shows(w, key, id), "900,000: dark")
    health(w, "target", 250001)
    T.falsy(shows(w, key, id), "one over: dark")
    health(w, "target", 250000)
    T.truthy(shows(w, key, id), "at the number: lit")
    health(w, "target", 1200)
    T.truthy(shows(w, key, id), "under: lit")
    local rig = w.ns.Conditions.RigOf(w.ns.Conditions.Layer(key, id))
    T.truthy(issecretvalue(select(2, rig.bar:GetMinMaxValues())), "the bar runs to the secret health")
    T.eq(rig.bar:GetValue(), 250000, "and holds the plain number")
    w.EnterCombat()
    health(w, "target", 100)
    T.truthy(shows(w, key, id), "in a fight too")
    stub.units.target.dead = true
    health(w, "target", 0)
    T.falsy(shows(w, key, id), "dead: dark")
    w.KillTarget()
    T.falsy(shows(w, key, id), "target gone: dark")
    noErrors()
end)

T.test("fixed health: I'm lit at or below my number", function()
    local w, key = place("SHAMAN", LIGHTNING_BOLT)
    T.truthy(rule(w, key, { moment = "playerLow", n = 20000, unit = "health" }))
    local id = "playerLow:glow"
    health(w, "player", 50000)
    T.falsy(shows(w, key, id), "50,000: dark")
    health(w, "player", 20000)
    T.truthy(shows(w, key, id), "20,000: lit")
    w.EnterCombat()
    health(w, "player", 30000)
    T.falsy(shows(w, key, id), "30,000 in a fight: dark")
    health(w, "player", 5)
    T.truthy(shows(w, key, id), "5 in a fight: lit")
    noErrors()
end)

T.test("fixed health: a plain part gates, the fixed part draws; % and back moves the layer", function()
    local w, key = place("WARRIOR", EXECUTE)
    local C = w.ns.Conditions
    T.truthy(rule(w, key, { moment = "targetBoss", clauses = { { cond = "targetLow", n = 300000, unit = "health" } } }))
    local id = "targetBoss:glow"
    w.NewTarget()
    health(w, "target", 1000)
    T.falsy(C.Lit(key), "not a boss: not lit")
    w.Unit("target", { boss = true })
    health(w, "target", 1000)
    T.truthy(shows(w, key, id), "a boss at 1,000")
    health(w, "target", 400000)
    T.falsy(shows(w, key, id), "a boss at 400,000")
    -- The same line as a percent: its layer goes back on the holder.
    T.truthy(rule(w, key, { moment = "targetBoss", clauses = { { cond = "targetLow", n = 30 } } }))
    w.Health("target", 0.1)
    local layer = C.Layer(key, id)
    T.truthy(layer:GetParent() == w.DUI.API.Attach(C.FrameOf(key)), "a percent layer hangs on the holder")
    T.eq(stub.Plain(layer:GetAlpha()), 1, "and its alpha is the curve's")
    noErrors()
end)

T.test("fixed health: Sample says secret, and the log has the health", function()
    local w, key = place("WARRIOR", EXECUTE)
    local C = w.ns.Conditions
    w.KillTarget()
    T.eq(C.Sample("targetLow", key, 250000, "health"), false, "no target: dark")
    w.NewTarget()
    health(w, "target", 1000)
    T.eq(C.Sample("targetLow", key, 250000, "health"), C.SECRET)
    T.eq(C.Get("targetLow").detail(key).health, C.SECRET)
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Every glow style, and no secret geometry
-- ---------------------------------------------------------------------

-- Every frame and region under f, f included.
local function tree(f, out)
    out = out or {}
    out[#out + 1] = f
    for _, r in ipairs({ f:GetRegions() }) do out[#out + 1] = r end
    for _, c in ipairs({ f:GetChildren() }) do tree(c, out) end
    return out
end

T.test("fixed health: every glow style EZ offers lights through the window, its geometry plain", function()
    local w, key = place("WARRIOR", EXECUTE)
    local C, B = w.ns.Conditions, w.ns.Bridge
    local id = "targetLow:glow"
    T.truthy(rule(w, key, { moment = "targetLow", n = 250000, unit = "health" }))
    w.NewTarget()
    health(w, "target", 1000)
    local layer = C.Layer(key, id)
    local rig = C.RigOf(layer)
    -- In game the fill's size comes from a secret range, so the fill and the window
    -- anchored to it read back secret. A read of either then errors on use.
    stub.HeldSecret(rig.bar:GetStatusBarTexture())
    stub.HeldSecret(rig.window)
    local styles = {}
    for _, st in ipairs(B.OfferedStyles()) do styles[#styles + 1] = st.key end
    T.truthy(#styles >= 4, "Ring, Circling, Breathing, Twinkle at least")
    local looks = {}
    for _, s in ipairs(styles) do looks[#looks + 1] = { style = s } end
    looks[#looks + 1] = { style = "breathe", bright = 0.5 }
    looks[#looks + 1] = { style = "twinkle", value = { 1, 0, 0 } }
    for _, look in ipairs(looks) do
        local line = { moment = "targetLow", n = 250000, unit = "health", style = look.style, bright = look.bright,
                       value = look.value }
        T.truthy(rule(w, key, line), look.style)
        health(w, "target", 1000)
        T.truthy(shows(w, key, id), look.style .. ": lit")
        local v = C.Visible(key, id)
        T.truthy(v.lit and v.layered, look.style .. ": drawn under the layer")
        T.falsy(issecretvalue(layer:GetWidth()), look.style .. ": the layer's size is plain")
        for _, f in ipairs(tree(layer)) do
            for i = 1, f:GetNumPoints() do
                local _, rel = f:GetPoint(i)
                T.truthy(rel ~= rig.window and rel ~= rig.bar and rel ~= rig.bar:GetStatusBarTexture(),
                    look.style .. ": nothing on the layer anchors through the fill")
            end
        end
        health(w, "target", 900000)
        T.falsy(shows(w, key, id), look.style .. ": dark above")
    end
    noErrors()
end)

-- ---------------------------------------------------------------------
-- The drawer: the number strip's % / health toggle
-- ---------------------------------------------------------------------

local function editor(w, key)
    T.truthy(w.AB.CdmEditor.Open())
    stub.RunTimers()
    w.AB.CdmEditor.Select(key)
    stub.RunTimers()
    return w.ns.Drawer
end

local function sentence(Drawer, i)
    local n = 0
    for _, b in ipairs(Drawer.Parts().bodyStack.pieces) do
        if b:IsShown() and b.line then
            n = n + 1
            if n == i then return b end
        end
    end
end

local function wordOf(Drawer, i, kind)
    for _, t in ipairs((sentence(Drawer, i) or {}).tokens or {}) do
        if t.piece and t.piece.word == kind then return t end
    end
end

-- The number strip: its shown box, range line and toggle chips.
local function numberStrip(Drawer)
    local out = { chip = {} }
    for _, b in ipairs(Drawer.Parts().stripStack.pieces) do
        if b:IsShown() then
            if b.box then
                out.box = b.box:IsShown() and b.box or b.wide
                out.range = b.range
            end
            if b.tokens and b.choices then
                for _, t in ipairs(b.tokens) do out.chip[t.piece.key] = t end
            end
        end
    end
    return out
end

-- The number strip, opened on line 1's number word unless it is open.
local function opened(Drawer)
    if not numberStrip(Drawer).box then wordOf(Drawer, 1, "number"):Click() end
    return numberStrip(Drawer)
end

local function enter(box)
    local fn = box.__scripts and box.__scripts.OnEnterPressed
    if fn then fn(box) end
    stub.RunTimers()
end

T.test("fixed health: the number strip toggles % and health; 250000 and 250,000 both type", function()
    local w, key = place("WARRIOR", EXECUTE)
    local C, D = w.ns.Conditions, w.ns.Drawer
    T.truthy(rule(w, key, { moment = "targetLow" }))
    local Drawer = editor(w, key)
    T.eq(sentence(Drawer, 1).said, "When my target is below 20% health, glow.")
    wordOf(Drawer, 1, "number"):Click()
    local s = numberStrip(Drawer)
    T.truthy(s.chip.percent and s.chip.health, "the % and health chips")
    T.truthy(s.chip.percent.piece.on, "% is lit on an old line")
    T.eq(stub.Text(s.range), "A whole number from 1 to 99.")
    s.chip.health:Click()
    stub.RunTimers()
    T.deq(C.Rule(key), { targetLow = { glow = { unit = "health" } } }, "health, at its default")
    T.eq(sentence(Drawer, 1).said, "When my target is below 250,000 health, glow.")
    s = numberStrip(Drawer)
    T.truthy(s.chip.health.piece.on, "health is lit")
    T.eq(stub.Text(s.range), "A whole number from 1 to 999,999,999.")
    T.eq(s.box:GetText(), "250,000", "the box shows it in full")
    s.box:SetFocus(); s.box:SetText("300000"); enter(s.box)
    T.deq(C.Rule(key), { targetLow = { glow = { n = 300000, unit = "health" } } }, "300000 typed")
    s = opened(Drawer)
    s.box:SetFocus(); s.box:SetText("1,250,000"); enter(s.box)
    T.deq(C.Rule(key), { targetLow = { glow = { n = 1250000, unit = "health" } } }, "1,250,000 typed")
    T.eq(sentence(Drawer, 1).said, "When my target is below 1,250,000 health, glow.")
    s = opened(Drawer)
    s.box:SetFocus(); s.box:SetText("12,50"); enter(s.box)
    T.deq(C.Rule(key), { targetLow = { glow = { n = 1250000, unit = "health" } } }, "a bad number writes nothing")
    T.eq(D.ParseNumber("250,000"), 250000)
    T.eq(D.ParseNumber("250000"), 250000)
    T.isnil(D.ParseNumber("2,50000"))
    T.isnil(D.ParseNumber("abc"))
    s = numberStrip(Drawer)
    s.chip.percent:Click()
    stub.RunTimers()
    T.deq(C.Rule(key), { targetLow = { glow = true } }, "back to %, at its default")
    T.eq(sentence(Drawer, 1).said, "When my target is below 20% health, glow.")
    noErrors()
end)
