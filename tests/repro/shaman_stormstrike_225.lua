local R = require("repro_world")

-- A bug report rebuilt in the class world (tools/repro.py --make-test shaman_stormstrike_225).
-- SHAMAN, EZ-CDM 0.1.0, Daylight UI 2.2.5, script proc, spell 1223031.
--
-- Improved Stormstrike's 15 s buff lands as 1238931, which the game's item for the
-- talent (1223031) never sees. On 2.2.5 the game's item drew the piece, so it never
-- showed. Daylight UI fixed it (dayightt/DaylightUI#187, 2.5.6; ee0d1425, 2.6): its
-- aura holder draws the piece in every case, the talent passive or not, and the card
-- leaves out the buff's up and missing rows. The owner confirmed it in game on 2.6.1
-- (2026-12-04): hidden while the buff is down, shown with its timer while it is up.
--
-- "shown" below is the piece's frame. The fake client shows its aura buttons before
-- any aura is assigned, so the trace can't show the hide; the ring is what it guards.
--
-- EZ-CDM's part: the holder's client buttons carry EZ-CDM's up glow ring, in the
-- rule's color, lit only while the buff is up.

local REPORT = "EZCDM1:e1MzOmFwaVtOMTtOMTQ7XVM2OmNoYWluc3t9UzU6Y2xhc3NTNjpTSEFNQU5TMzpkdWlTNToyLjIuNVMyOmV6UzU6MC4xLjBTNDpnYW1lW1M2OjEuNjAuMVM1OjcxMDM3TjE2MDAxO11TNjpoaWRkZW57fVM1Omtub3duW04zMjQ7TjMyNTtOOTA1O045NDU7TjI2NDU7TjgwNTA7TjgwNTI7TjgwNTM7TjgxMzQ7Ti0xMDQzMTtOLTEwNDMyO04xMDQ0NztOLTEwNDQ4O04xNzM2NDtOLTI5MjI4O04tNDEwMTU2O040MzcwMDk7TjEyMjMwMzE7Ti0xMjM4NjQwO04tMTIzODkzMTtdUzc6cGFzc2l2ZVtOMTIyMzAzMTtdUzY6cGllY2Vze04yMDAyNjQ7e1M1OnNoYXBlUzQ6aWNvbn1OMjAwMzExO3tTODpjbGlwR2xvd1RTMTM6Y2xpcEdsb3dDb2xvcltOMDtOMC43MzcyNTQ5MTc2MjE2MTI1NTtOMC44MDM5MjE1ODAzMTQ2MzYyMztdUzU6c2hhcGVTNDppY29ufU4yMDAzMTU7e1MxNDpyZWFkeUdsb3dDb2xvcltOMTtOMC42NTg4MjM1NDk3NDc0NjcwNDtOMC4wNTg4MjM1Mjk2MzA4OTk0Mjk7XVM1OnNoYXBlUzQ6aWNvblM1OnRyYWNrUzQ6Ym90aH1OMjAwMzIwO3tTNTpzaGFwZVM0Omljb259TjIwMDMyNDt7Uzg6Y2xpcEdsb3dUUzEzOmNsaXBHbG93Q29sb3JbTjE7TjAuMDc0NTA5ODA2OTMxMDE4ODI5O04wO11TNDpsb29re1MxMDpjb3VudENvbG9yW04xO04xO04xO119UzE0OnJlYWR5R2xvd0NvbG9yW04wLjgwMzkyMTU4MDMxNDYzNjIzO04wLjA5MDE5NjA4MDUwNTg0NzkzMTtOMC41NzI1NDkwNDUwODU5MDY5ODtdUzU6c2hhcGVTNDppY29ufU4yMDA1MDE7e1M1OnNoYXBlUzQ6aWNvbn1TODptYWluaGFuZHtTNTpzaGFwZVM0Omljb25TNjp1cEdsb3dUUzExOnVwR2xvd0NvbG9yW04wO04xO04wLjA1MDk4MDM5Mjg0MzQ4NDg3OTtdfX1TNTpydWxlc3tTMTA6Y29uZGl0aW9uc3tOMjAwMzE1O3tTODpjYW50Q2FzdHtTNDpncmF5VH19TjIwMDUwMTt7UzY6bm9NYW5he1M0OmJsdWVUfX19Uzc6ZmFsbE9mZntOMjAwMzExO3tTNDpsZWFkTjEwO1M1OnNvdW5kUzEwOmtpdDozMTY0ODJ9TjIwMDMyNDt7UzQ6bGVhZE41O1M1OnNvdW5kUzEwOmtpdDozMTY0Nzd9fVM5Omdsb3dTdHlsZXtOMjAwMzI0O3tTNjpyZWNhc3RTNTpjb21ldH1TODptYWluaGFuZHtTMjp1cFM3OnR3aW5rbGV9fVM2OnVwR2xvd3tOMjAwMzIwO1tOMDtOMC4wNTQ5MDE5NjEyMzcxOTIxNDc7TjAuODAzOTIxNTgwMzE0NjM2MjM7XX19UzM6c2V0TjE7UzQ6c3BlY04xO1M2OnNwZWxsc3tOMjAwMjY0O3tTNTpkcmF3blM0OmdhbWVTMjppZE4yNjQ1O1MzOmlkc1tOMjY0NTtOMTIzODY0MDtdUzU6c2hvd3NTNDpidWZmfU4yMDAzMTE7e1M1OmRyYXduUzQ6Z2FtZVMyOmlkTjgxMzQ7UzM6aWRzW04zMjQ7TjMyNTtOOTA1O045NDU7TjgxMzQ7TjEwNDMxO04xMDQzMjtdUzU6c2hvd3NTNDpidWZmfU4yMDAzMTU7e1M1OmRyYXduUzIyOmF1cmEgYW5kIGNvb2xkb3duIGljb25TMjppZE4xNzM2NDtTMzppZHNbTjE3MzY0O040MTAxNTY7XVM1OnNob3dzUzQ6Ym90aH1OMjAwMzIwO3tTNTpkcmF3blM0OmdhbWVTMjppZE4xMjIzMDMxO1MzOmlkc1tOMTIyMzAzMTtOMTIzODkzMTtdUzU6c2hvd3NTNDpidWZmfU4yMDAzMjQ7e1M1OmRyYXduUzQ6Z2FtZVMyOmlkTjEwNDQ3O1MzOmlkc1tOODA1MDtOODA1MjtOODA1MztOMTA0NDc7TjEwNDQ4O04yOTIyODtdUzU6c2hvd3NTNDpib3RofU4yMDA1MDE7e1M1OmRyYXduUzQ6Z2FtZVMyOmlkTjQzNzAwOTtTMzppZHNbTjQzNzAwOTtdfVM4Om1haW5oYW5ke1M2OmN1c3RvbVRTNTpkcmF3blM5OmF1cmEgaWNvblMzOmlkc3t9fX1TMTp2TjE7fQ=="

local EXPECT = [[
 1 idle
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=0/10
 2 proc up
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=1/10
 3 proc down
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=0/10
 4 enter combat
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=0/10
 5 proc up
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=1/10
 6 wait 4 s
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=1/10
 7 proc down
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=0/10
 8 leave combat
     Improved Stormst shown a=1.00 ready=- cd=- usable=- noPower=- proc=n up=- glow=n ring=0/10
]]

local KEY = 200320
local BLUE = { 0, 0.054901961237192147, 0.80392158031463623 }

T.test("repro shaman_stormstrike_225", function()
    R.Check(R.Trace(REPORT, { spell = 1223031, script = "proc" }), EXPECT)
end)

T.test("repro shaman_stormstrike_225: Daylight UI's holder draws it, so the up glow is EZ-CDM's ring", function()
    local w = R.Build(REPORT)
    T.eq(w.AB.CdmRows.DrawnBy(KEY), "aura icon")
    T.rgb(w.ns.Effects.Get(KEY), BLUE, "EZ-CDM's rule, in its color")
    T.falsy(w.AB.CdmData.Get(1).pieces[KEY].upGlow, "Daylight UI's upGlow off")
    T.truthy(w.ns.Effects.Drawn(KEY), "EZ-CDM's ring in the client's buttons")
end)

T.test("repro shaman_stormstrike_225: the same with the talent not passive", function()
    local w = R.Build(REPORT)
    local keep = C_Spell.IsSpellPassive
    C_Spell.IsSpellPassive = function() return false end
    local ok, out = pcall(R.Run, w, { KEY }, "proc")
    C_Spell.IsSpellPassive = keep
    assert(ok, out)
    R.Check(table.concat(out, "\n") .. "\n", EXPECT)
end)
