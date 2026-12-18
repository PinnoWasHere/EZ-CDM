local addonName, ns = ...

-- EZ-CDM's settings, on its own page in its section under /dui's Plugins (the module
-- registered below, the plugin in EZ-CDM.lua). The values are the module's own Daylight UI
-- settings (me.Get and me.Set), so they follow the player's Daylight profile and its
-- Reset. Values saved in EZCDMDB.settings before 2.2.0 move over at login, once.
--
-- Where each setting acts:
--   startBlock  Start.Attach is wrapped here: off, the block detaches instead.
--   drawer      the drawer's saved open state is set as the editor closes and at login.
--   sounds      Bridge.PlayAlert and Bridge.PreviewAlert read it.
--   updateCheck the newer-version notice (Update.lua).
--   whatsNew    What's New after an update (News.lua).

local Bridge, Grammar = ns.Bridge, ns.Grammar
local API = DaylightUI.API
local WORDS = Grammar.WORDING.settings

local Settings = {}
ns.Settings = Settings

Settings.PAGE = addonName .. ".main"
Settings.LABELS = {
    startBlock = WORDS.startBlock, drawer = WORDS.drawer, sounds = WORDS.sounds,
    updateCheck = WORDS.updateCheck, whatsNew = WORDS.whatsNew, news = WORDS.news,
}
Settings.DEFAULTS = {
    startBlock = true, drawer = "last", sounds = true, updateCheck = true, whatsNew = true,
}

local me = API.For(addonName)

local function savedVars()
    if type(EZCDMDB) ~= "table" then EZCDMDB = {} end
    return EZCDMDB
end

-- ---------------------------------------------------------------------
-- Reading and writing
-- ---------------------------------------------------------------------

-- Values from before 2.2.0 still wait in EZCDMDB.settings until Settings.Move has
-- carried them into the profile; until then they win.
local function legacy()
    local saved = type(EZCDMDB) == "table" and EZCDMDB.settings
    return type(saved) == "table" and saved or nil
end

function Settings.Get(key)
    local old = legacy()
    if old and old[key] ~= nil and Settings.DEFAULTS[key] ~= nil then return old[key] end
    if Settings.DEFAULTS[key] == nil then return nil end
    local v = me.Get(addonName, key)
    if v == nil then return Settings.DEFAULTS[key] end
    return v
end

-- Drops saved settings that no longer exist, once EZCDMDB loads.
function Settings.Tidy()
    local saved = legacy()
    if not saved then return end
    for key in pairs(saved) do
        if Settings.DEFAULTS[key] == nil then saved[key] = nil end
    end
    if next(saved) == nil then EZCDMDB.settings = nil end
end

-- Carries each value saved before 2.2.0 into the current Daylight profile, then
-- forgets it. A value that doesn't go over (Daylight UI not ready) stays and is read
-- from EZCDMDB until the next try, so nothing is lost.
function Settings.Move()
    local saved = legacy()
    if not saved then return true end
    for key, value in pairs(saved) do
        if Settings.DEFAULTS[key] ~= nil then
            if value == Settings.DEFAULTS[key] or me.Set(addonName, key, value) == true then
                saved[key] = nil
            end
        end
    end
    if next(saved) == nil then EZCDMDB.settings = nil end
    return legacy() == nil
end

local loaded = CreateFrame("Frame")
loaded:RegisterEvent("ADDON_LOADED")
loaded:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    Settings.Tidy()
end)

-- What changes on screen the moment a setting does.
local APPLY = {}

function Settings.Set(key, value)
    if Settings.DEFAULTS[key] == nil then return false end
    local old = legacy()
    if old then
        -- A choice made now outranks the one waiting to move.
        old[key] = nil
        if next(old) == nil then EZCDMDB.settings = nil end
    end
    return me.Set(addonName, key, value) == true
end

function Settings.CanOpen() return type(API.OpenOptions) == "function" end

-- Opens EZ-CDM's page in /dui, scrolled to a setting's row when key names one.
function Settings.Open(key)
    if not Settings.CanOpen() then return false end
    return API.OpenOptions(Settings.PAGE, key) == true
end

-- Any change to the module's settings (a row, Reset, a profile) applies at once.
API.On("SettingChanged", function(scope, path)
    if scope == addonName and APPLY[path] then APPLY[path](Settings.Get(path)) end
end, "EZ-CDM")

-- ---------------------------------------------------------------------
-- Live
-- ---------------------------------------------------------------------

local Start, Drawer = ns.Start, ns.Drawer

local attach = Start.Attach
function Start.Attach(...)
    if Settings.Get("startBlock") == false then return Start.Detach() end
    return attach(...)
end

function APPLY.startBlock(on)
    if not Bridge.EditorOpen() then return end
    if on then Start.Attach() else Start.Detach() end
end

-- The drawer's open state for the editor's next open, unless it stays as left.
local function drawerStart()
    local how = Settings.Get("drawer")
    if how == "last" or Bridge.EditorOpen() then return end
    Drawer.SetExpanded(how == "open")
end
APPLY.drawer = drawerStart

-- ---------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------

-- Words search finds a row by besides its label and tip.
Settings.SEARCH = {
    startBlock = "ezcdm ez start blank layout cards tray",
    drawer = "ezcdm ez drawer sentences editor open closed",
    sounds = "ezcdm ez sound sounds audio mute alert preview",
    tour = "ezcdm ez tour guide replay help",
    updateCheck = "ezcdm ez update version newer notice guild",
    whatsNew = "ezcdm ez news changes update notes",
    news = "ezcdm ez news changes update notes",
}

local function toggle(key, tip)
    return { type = "toggle", key = key, label = Settings.LABELS[key], desc = tip,
        search = Settings.SEARCH[key] }
end

Settings.GROUPS = {
    { label = WORDS.editor, items = {
        toggle("startBlock", WORDS.startBlockTip),
        { type = "dropdown", key = "drawer", label = WORDS.drawer, desc = WORDS.drawerTip,
          values = { last = WORDS.drawerLast, open = WORDS.drawerOpen, closed = WORDS.drawerClosed },
          order = { "last", "open", "closed" }, search = Settings.SEARCH.drawer },
        -- The first-run tour again (Tour.lua), opening the editor.
        { type = "button", label = Grammar.WORDING.tour.replay, text = Grammar.WORDING.tour.replayShow,
          search = Settings.SEARCH.tour, func = function() ns.Tour.Replay() end },
    } },
    -- Its switch rides the card's title and the card closes with it.
    { label = WORDS.sounds, switch = "sounds", items = {
        toggle("sounds", WORDS.soundsTip),
    } },
    { label = WORDS.updates, items = {
        toggle("updateCheck", WORDS.updateCheckTip),
        toggle("whatsNew", WORDS.whatsNewTip),
        { type = "button", label = WORDS.news, text = WORDS.newsShow, search = Settings.SEARCH.news,
          func = function() ns.News.Show(true) end },
    } },
}

-- The module's defaults hold every setting's start value; its rows save by key.
DaylightUI:RegisterModule(addonName, { plugin = addonName, label = addonName,
    defaults = Settings.DEFAULTS,
    options = { pages = {
        { id = "main", label = WORDS.page, desc = WORDS.pageDesc, groups = Settings.GROUPS },
    } } })

-- The tour's skipped line names the Replay Tour row and EZ-CDM's section.
ns.Tour.WHERE = { Grammar.WORDING.tour.replay, addonName }

-- The drawer's start state, at login and as the editor closes. Old values move into
-- the profile first, and again a moment later if Daylight UI wasn't ready.
API.On("Login", function()
    if not Settings.Move() then C_Timer.After(1, Settings.Move) end
    drawerStart()
    if Bridge.Ready() then Bridge.HookEditor("Close", drawerStart) end
end, "EZ-CDM")
