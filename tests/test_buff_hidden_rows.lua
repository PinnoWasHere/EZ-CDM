local stub = require("stub")   -- T (test helpers) is a global set by tests/run.lua
local CW = require("cdmworld")
local W = require("classworld")

-- Buff sentences on a piece whose game buff rows are hidden in Edit Mode. No game
-- item answers for its buff, so Daylight UI's aura holder tells up from down by its
-- own client button (CdmAuras.CanSay, h.selfWord; CdmRows.lua:1297-1319 at v3.0.2):
-- read plainly out of a fight, and in one by its button's shown animation
-- (CdmAuras.IsUp) or your cast (castUp). Each sentence offered there is driven up
-- and down here, in a fight too.

local WATER_SHIELD, CLEARCASTING = 408510, 12536
local RAID = "file:567397"

local function noErrors()
    T.eq(#stub.errors, 0, tostring(stub.errors[1]))
    T.eq(stub.lockErrors, 0, "no call the client refuses")
end

-- class's piece for spell id as an icon, the game's buff rows hidden; track is its
-- What it shows, nil to keep the default.
local function place(class, id, track)
    local w = W.Build(class, { hidden = true })
    w.DUI.DB.General().motion = false
    local D = w.AB.CdmData
    local r = assert(w.Row(id))
    local key = CW.ID(r.spell, r.category)
    D.AddPiece(D.Ensure(1), key, "icon", 0, 0)
    if track then D.Get(1).pieces[key].track = track end
    w.Pass()
    return w, key
end

local function write(w, key, lines)
    local ok, why = w.ns.Draft.Write(key, { lines = lines })
    T.truthy(ok, tostring(why))
    w.Pass()
end

local function L(moment, action, extra)
    local l = { moment = moment, action = action }
    for k, v in pairs(extra or {}) do l[k] = v end
    return l
end

-- Daylight UI's own glow on the piece now (API.CooldownState).
local function glowing(w, key)
    local st = w.DUI.API.CooldownState(tostring(key))
    return type(st) == "table" and st.glowing == true
end

-- EZ-CDM's ring turning in the holder's client button. The fake game hands a buff
-- to the first button (classworld w.BuffUp); its spare buttons never get one.
local function ring(w, key)
    local h = w.AB.CdmAuras.Frame(key)
    local btn = h and h.buttons and h.buttons[1]
    local r = btn and w.ns.Effects.Ring(btn)
    return r ~= nil and r.anim:IsPlaying() and btn:IsShown()
end

local function lit(w, key, id)
    for _, v in pairs(w.ns.Conditions.Lit(key) or {}) do
        if v == id then return true end
    end
    return false
end

local function wait(w, s)
    stub.Advance(s)
    for _ = 1, 3 do stub.RunTimers() end
    w.Pass()
end

local function selfWord(w, key)
    local h = w.AB.CdmAuras.Frame(key)
    T.truthy(h and h.selfWord, "its holder tells the buff by its own button")
    T.eq(w.ns.Bridge.Tracked(key), true)
end

-- ---------------------------------------------------------------------
-- Water Shield as Cooldown and buff ("aura and cooldown icon")
-- ---------------------------------------------------------------------

T.test("hidden rows: Water Shield offers every buff sentence its card has", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    selfWord(w, key)
    local G = w.ns.Grammar
    local kind = G.Kind(key)
    for _, m in ipairs({ { "up", "glow" }, { "up", "fill" }, { "ends", "glow" }, { "ends", "sound" },
                         { "missing", "glow" }, { "recast", "glow" }, { "recast", "sound" } }) do
        T.truthy(G.Fits(kind, m[1], m[2]), m[1] .. " " .. m[2] .. " offered")
    end
    T.truthy(w.ns.Conditions.Get("noBuff").fits(kind), "\"its buff is off\" offered")
    noErrors()
end)

T.test("hidden rows: Water Shield's While active glow comes and goes with the buff, in a fight too", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    write(w, key, { L("up", "glow") })
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 })
    T.truthy(ring(w, key), "up: the ring")
    w.BuffDown(WATER_SHIELD)
    T.falsy(ring(w, key), "down")
    w.EnterCombat()
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 })
    T.truthy(ring(w, key), "up in a fight")
    w.BuffDown(WATER_SHIELD)
    T.falsy(ring(w, key), "down in a fight")
    w.LeaveCombat()
    noErrors()
end)

T.test("hidden rows: Water Shield's missing glow lights while it is down, in a fight too", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    write(w, key, { L("missing", "glow") })
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 }); w.Pass()
    T.falsy(glowing(w, key), "up: no missing glow")
    w.BuffDown(WATER_SHIELD); w.Pass()
    T.truthy(glowing(w, key), "down: the missing glow")
    w.EnterCombat()
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 }); w.Pass()
    T.falsy(glowing(w, key), "up in a fight")
    w.BuffDown(WATER_SHIELD); w.Pass()
    T.truthy(glowing(w, key), "down in a fight")
    w.LeaveCombat()
    noErrors()
end)

T.test("hidden rows: Water Shield's \"and its buff is off\" follows the buff, in a fight too", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    write(w, key, { L("inCombat", "glow", { clauses = { { cond = "noBuff" } } }) })
    w.EnterCombat(); w.Pass()
    T.truthy(lit(w, key, "inCombat:glow"), "in a fight, no buff: lit")
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 }); w.Pass()
    T.falsy(lit(w, key, "inCombat:glow"), "the buff up: dark")
    w.BuffDown(WATER_SHIELD); w.Pass()
    T.truthy(lit(w, key, "inCombat:glow"), "the buff gone: lit again")
    w.LeaveCombat()
    noErrors()
end)

T.test("hidden rows: Water Shield's fall-off glow and sound come 5 s before its end, in a fight", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    write(w, key, { L("recast", "glow", { at = 5 }), L("recast", "sound", { at = 5, value = RAID }) })
    T.deq(w.ns.Effects.FallOff(key), { lead = 5, sound = RAID }, "the rule")
    local got = {}
    local keep = w.DUI.Sound.Alert
    w.DUI.Sound.Alert = function(k) got[#got + 1] = k; return keep(k) end
    w.EnterCombat()
    -- In a fight the aura's own time is hidden: the end runs from your cast and the
    -- game's data (CdmAuras castUp), ten minutes.
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 })
    wait(w, 594.9)
    T.falsy(glowing(w, key), "5.1 s left: not yet")
    T.eq(#got, 0)
    wait(w, 0.2)
    T.truthy(glowing(w, key), "4.9 s left: lit")
    T.deq(got, { RAID }, "the sound with it")
    w.BuffDown(WATER_SHIELD); w.Pass()
    T.falsy(glowing(w, key), "the buff gone: out")
    w.LeaveCombat()
    noErrors()
end)

T.test("hidden rows: Water Shield's wears-off sound plays as it drops in a fight", function()
    local w, key = place("SHAMAN", WATER_SHIELD, "both")
    write(w, key, { L("ends", "sound", { value = RAID }) })
    local got = {}
    local keep = w.DUI.Sound.Alert
    w.DUI.Sound.Alert = function(k) got[#got + 1] = k; return keep(k) end
    w.EnterCombat()
    w.Cast(WATER_SHIELD); w.BuffUp(WATER_SHIELD, { duration = 600 }); w.Pass()
    T.eq(#got, 0, "up: quiet")
    w.BuffDown(WATER_SHIELD); w.Pass()
    T.deq(got, { RAID }, "down: the sound, once")
    w.LeaveCombat()
    noErrors()
end)

-- ---------------------------------------------------------------------
-- Clearcasting, a proc ("aura icon")
-- ---------------------------------------------------------------------

T.test("hidden rows: Clearcasting offers its buff words; no fall-off or time left for a proc", function()
    local w, key = place("MAGE", CLEARCASTING)
    selfWord(w, key)
    local G = w.ns.Grammar
    local kind = G.Kind(key)
    T.truthy(kind.proc, "a proc EZ-CDM draws")
    for _, m in ipairs({ { "up", "glow" }, { "up", "sound" }, { "ends", "glow" }, { "ends", "sound" },
                         { "missing", "glow" }, { "missing", "show" } }) do
        T.truthy(G.Fits(kind, m[1], m[2]), m[1] .. " " .. m[2] .. " offered")
    end
    -- In a fight a proc's button says only up or down: no end to count from
    -- (CdmAuras.IsUp keeps none; castUp is for your own cast).
    T.falsy(G.Fits(kind, "recast", "glow"), "no fall-off moment")
    local keys, refused = G.FillSourcesAt(kind, "buff")
    T.eq(#keys, 0)
    T.eq(refused[1] and refused[1].key, "time", "time left refused, with why")
    noErrors()
end)

T.test("hidden rows: Clearcasting's While active glow comes and goes with the proc, in a fight too", function()
    local w, key = place("MAGE", CLEARCASTING)
    write(w, key, { L("up", "glow") })
    w.Proc(CLEARCASTING)
    T.truthy(ring(w, key), "the proc: lit")
    w.BuffDown(CLEARCASTING)
    T.falsy(ring(w, key), "used: out")
    w.EnterCombat()
    w.Proc(CLEARCASTING)
    T.truthy(ring(w, key), "a proc in a fight: lit")
    w.BuffDown(CLEARCASTING)
    T.falsy(ring(w, key), "used in a fight: out")
    w.LeaveCombat()
    noErrors()
end)

T.test("hidden rows: Clearcasting's missing glow lights while no proc is up, in a fight too", function()
    local w, key = place("MAGE", CLEARCASTING)
    write(w, key, { L("missing", "glow") })
    w.Proc(CLEARCASTING); w.Pass()
    T.falsy(glowing(w, key), "the proc: no missing glow")
    w.BuffDown(CLEARCASTING); w.Pass()
    T.truthy(glowing(w, key), "none up: the missing glow")
    w.EnterCombat()
    w.Proc(CLEARCASTING); w.Pass()
    T.falsy(glowing(w, key), "a proc in a fight")
    w.BuffDown(CLEARCASTING); w.Pass()
    T.truthy(glowing(w, key), "used in a fight")
    w.LeaveCombat()
    noErrors()
end)
