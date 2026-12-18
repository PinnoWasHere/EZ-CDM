-- The Daylight UI release the suite runs against. Its test harness loads from a
-- checkout at this tag (tests/ez_harness.lua). CI clones the tag; locally, point
-- DUI_ROOT at a checkout or clone it into .daylight/DaylightUI.
return {
    tag = "v3.0.2",
    version = "3.0.2",
    commit = "c183343",
    repo = "https://github.com/dayightt/DaylightUI",
}
