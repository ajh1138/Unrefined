local addonName, ns = ...

local PREFIX = "|cff33ff99Unrefined|r: "
function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Emote tokens accepted by DoEmote(), keyed by our internal setting names.
ns.EMOTE_TOKENS = {
    bonk = "BONK",
    bored = "BORED",
    burp = "BURP",
    cackle = "CACKLE",
    chicken = "CHICKEN",
    cough = "COUGH",
    drool = "DROOL",
    fart = "FART",
    fist = "SHAKEFIST",
    glare = "GLARE",
    gloat = "GLOAT",
    golfclap = "GOLFCLAP",
    guffaw = "GUFFAW",
    knuckles = "CRACK",
    lick = "LICK",
    mock = "MOCK",
    moon = "MOON",
    picknose = "NOSEPICK",
    poke = "POKE",
    rasp = "RASP",
    rude = "RUDE",
    scratch = "SCRATCH",
    shifty = "SHIFTY",
    shoo = "SHOO",
    smack = "SMACK",
    snarl = "SNARL",
    sniff = "SNIFF",
    snort = "SNORT",
    snub = "SNUB",
    spit = "SPIT",
    squeal = "SQUEAL",
    tap = "TAP",
    taunt = "TAUNT",
    yawn = "YAWN",
}
-- Alphabetical by display label (see EMOTE_LABELS below), since this drives the order
-- checkboxes appear in on the options panel (and the order /urf status lists them in).
ns.EMOTE_ORDER = {
    "bonk", "bored", "burp", "cackle", "chicken", "cough", "knuckles", "drool", "fart", "glare",
    "gloat", "golfclap", "guffaw", "lick", "mock", "moon", "picknose", "poke", "rasp", "rude",
    "scratch", "fist", "shifty", "shoo", "smack", "snarl", "sniff", "snort", "snub", "spit", "squeal",
    "tap", "taunt", "yawn",
}
ns.EMOTE_LABELS = {
    bonk = "Bonk",
    bored = "Bored",
    burp = "Burp",
    cackle = "Cackle",
    chicken = "Chicken",
    cough = "Cough",
    drool = "Drool",
    fart = "Fart",
    fist = "Shake Fist",
    glare = "Glare",
    gloat = "Gloat",
    golfclap = "Golf Clap",
    guffaw = "Guffaw",
    knuckles = "Crack Knuckles",
    lick = "Lick",
    mock = "Mock",
    moon = "Moon",
    picknose = "Pick Nose",
    poke = "Poke",
    rasp = "Rasp",
    rude = "Rude Gesture",
    scratch = "Scratch",
    shifty = "Shifty",
    shoo = "Shoo",
    smack = "Smack",
    snarl = "Snarl",
    sniff = "Sniff",
    snort = "Snort",
    snub = "Snub",
    spit = "Spit",
    squeal = "Squeal",
    tap = "Tap Foot",
    taunt = "Taunt",
    yawn = "Yawn",
}
-- Maps a slash-command word to its internal emote key, for the handful that don't match directly.
ns.EMOTE_ALIASES = { nose = "picknose", pest = "shoo", shakefist = "fist", crack = "knuckles" }

local defaults = {
    enabled = true,
    emotes = {}, -- filled in below: every emote starts off
    minMinutes = 5,
    maxMinutes = 7,
    allowInCombat = false,
    allowInDungeons = true,
    allowInPvP = false,
    emoteOnZoneChange = false,
    allowWhilePlayerTargeted = false,
    allowWhileFriendlyNPCTargeted = true,
    debug = false,
}
-- Emotes are opt-in, so ones added in an update stay off until the player picks them.
for key in pairs(ns.EMOTE_TOKENS) do
    defaults.emotes[key] = false
end

-- Fills in any missing keys in UnrefinedDB from defaults without clobbering saved values.
local function ApplyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            ApplyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-- ns.db is the active settings table: the account-wide one if this character opted in,
-- otherwise the per-character UnrefinedDB. The opt-in flag itself lives in UnrefinedDB.
function ns.SelectDB()
    if UnrefinedDB.useAccountWide then
        ns.db = UnrefinedAccountDB
    else
        ns.db = UnrefinedDB
    end
end

local function DeepCopy(src)
    if type(src) ~= "table" then return src end
    local out = {}
    for k, v in pairs(src) do out[k] = DeepCopy(v) end
    return out
end

function ns.SetAccountWide(enable)
    enable = enable and true or false
    if enable and not UnrefinedAccountDB.initialized then
        -- First use: the current character's settings become the shared set.
        for k, v in pairs(UnrefinedDB) do
            if k ~= "useAccountWide" then
                UnrefinedAccountDB[k] = DeepCopy(v)
            end
        end
        UnrefinedAccountDB.initialized = true
    end
    UnrefinedDB.useAccountWide = enable
    ns.SelectDB()
    ns.FixRange()
    ns.RerollNext()
    if ns.RefreshPanel then ns.RefreshPanel() end
end

local function ClampMinutes(n)
    n = tonumber(n) or 1
    if n < 1 then n = 1 end
    if n > 30 then n = 30 end
    return math.floor(n + 0.5)
end
ns.ClampMinutes = ClampMinutes

-- True while inside a 5-player dungeon or raid instance (not scenarios, arenas, or battlegrounds).
local function IsInDungeonOrRaid()
    local inInstance, instanceType = IsInInstance()
    return inInstance and (instanceType == "party" or instanceType == "raid")
end

-- True while inside a battleground or arena.
local function IsInPvPInstance()
    local inInstance, instanceType = IsInInstance()
    return inInstance and (instanceType == "pvp" or instanceType == "arena")
end

-- True while channeling the Fishing spell (spell ID 7620, same regardless of pole equipped).
local FISHING_SPELL_ID = 7620
local function IsFishing()
    local channelName = UnitChannelInfo("player")
    if not channelName then return false end
    local info = C_Spell.GetSpellInfo(FISHING_SPELL_ID)
    return info ~= nil and channelName == info.name
end

-- Keeps min <= max after any edit (options panel or slash command).
function ns.FixRange()
    ns.db.minMinutes = ClampMinutes(ns.db.minMinutes)
    ns.db.maxMinutes = ClampMinutes(ns.db.maxMinutes)
    if ns.db.minMinutes > ns.db.maxMinutes then
        ns.db.minMinutes, ns.db.maxMinutes = ns.db.maxMinutes, ns.db.minMinutes
    end
end

local function EnabledEmoteList()
    local list = {}
    for _, key in ipairs(ns.EMOTE_ORDER) do
        if ns.db.emotes[key] then
            table.insert(list, key)
        end
    end
    return list
end

-- Shuffle-bag randomization: drains a shuffled queue of the currently-enabled emotes so
-- every one gets used equally often over time, then reshuffles once the bag runs dry.
-- Plain uniform-random picking can cluster (the same emote popping up 3 times in 5 picks
-- while another rarely shows), which a bag avoids.
local bag = {}
local lastEmoteKey

local function ShuffleBag(list)
    local shuffled = {}
    for i, key in ipairs(list) do
        shuffled[i] = key
    end
    for i = #shuffled, 2, -1 do
        local j = math.random(i)
        shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
    end
    -- table.remove(bag) below pops from the end, so the last slot is drawn first;
    -- swap it out if it matches the previous pick, to avoid a repeat at the bag seam.
    local n = #shuffled
    if lastEmoteKey and n > 1 and shuffled[n] == lastEmoteKey then
        local swapWith = math.random(n - 1)
        shuffled[n], shuffled[swapWith] = shuffled[swapWith], shuffled[n]
    end
    return shuffled
end

local function PickEmote(list)
    -- The enabled set may have changed since the bag was filled (an emote toggled
    -- mid-bag), so drop anything no longer valid before drawing.
    local enabledSet = {}
    for _, key in ipairs(list) do
        enabledSet[key] = true
    end
    for i = #bag, 1, -1 do
        if not enabledSet[bag[i]] then
            table.remove(bag, i)
        end
    end

    if #bag == 0 then
        bag = ShuffleBag(list)
    end

    local pick = table.remove(bag)
    lastEmoteKey = pick
    return pick
end

local activeTimer

local function ScheduleNext()
    ns.FixRange()
    if activeTimer then
        activeTimer:Cancel()
        activeTimer = nil
    end
    local minSec = ns.db.minMinutes * 60
    local maxSec = ns.db.maxMinutes * 60
    local delay = minSec + math.random() * (maxSec - minSec)
    ns.nextEmoteTime = GetTime() + delay
    activeTimer = C_Timer.NewTimer(delay, ns.TriggerEmote)
end
ns.ScheduleNext = ScheduleNext

-- Re-picks the next scheduled time using the current interval settings.
-- Call this after the min/max interval changes so the pending wait reflects the new range.
function ns.RerollNext()
    if ns.nextEmoteTime then
        ScheduleNext()
    end
end

-- Returns seconds remaining until the next scheduled check, or nil if the timer hasn't started yet.
function ns.GetSecondsUntilNext()
    if not ns.nextEmoteTime then return nil end
    local remaining = ns.nextEmoteTime - GetTime()
    if remaining < 0 then remaining = 0 end
    return remaining
end

-- Friendly to the player's eye: any living NPC that's friendly or can't be attacked, which takes in
-- yellow-named ones that UnitIsFriend says no to. UnitPlayerControlled rules out players and pets.
local function IsFriendlyNPCTargeted()
    if not UnitExists("target") or UnitPlayerControlled("target") or UnitIsDeadOrGhost("target") then
        return false
    end
    return UnitIsFriend("player", "target") or not UnitCanAttack("player", "target")
end

-- In debug mode, says why an emote didn't happen. Returns false so gates can return it directly.
local function Skip(reason)
    if ns.db.debug then
        ns.Print("debug: emote skipped, " .. reason)
    end
    return false
end

-- Shared gating for any emote trigger, scheduled or event-driven.
local function CanEmoteNow()
    if not ns.db.enabled then return Skip("Unrefined is disabled") end
    if IsInDungeonOrRaid() and not ns.db.allowInDungeons then return Skip("you're in a dungeon or raid") end
    if IsInPvPInstance() and not ns.db.allowInPvP then return Skip("you're in a battleground or arena") end

    local inCombat = UnitAffectingCombat("player") or InCombatLockdown()
    if inCombat and not ns.db.allowInCombat then return Skip("you're in combat") end

    if UnitIsDeadOrGhost("player") then return Skip("you're dead") end

    if IsFishing() then return Skip("you're fishing") end

    if UnitExists("target") and UnitIsPlayer("target") and not ns.db.allowWhilePlayerTargeted then
        return Skip("a player is targeted")
    end

    if not ns.db.allowWhileFriendlyNPCTargeted and IsFriendlyNPCTargeted() then
        return Skip("a friendly NPC is targeted")
    end

    return true
end

local function DoRandomEmote()
    local list = EnabledEmoteList()
    if #list > 0 then
        local pick = PickEmote(list)
        local token = ns.EMOTE_TOKENS[pick]
        local ok, err = pcall(DoEmote, token)
        if ns.db.debug then
            if UnitExists("target") then
                ns.Print(("debug: target %s, friend %s, attackable %s, player-controlled %s"):format(
                    tostring(UnitName("target")), tostring(UnitIsFriend("player", "target")),
                    tostring(UnitCanAttack("player", "target")), tostring(UnitPlayerControlled("target"))))
            end
            if ok then
                ns.Print(("debug: picked %s (token %s)"):format(ns.EMOTE_LABELS[pick], token))
            else
                ns.Print(("debug: %s (token %s) FAILED: %s"):format(ns.EMOTE_LABELS[pick], token, tostring(err)))
            end
        end
    else
        Skip("no emotes are selected")
    end
end

function ns.TriggerEmote()
    if CanEmoteNow() then
        DoRandomEmote()
    end
    ScheduleNext()
end

-- Fires on ZONE_CHANGED_NEW_AREA, independent of the scheduled timer.
local function OnZoneChanged()
    if ns.db.emoteOnZoneChange and CanEmoteNow() then
        DoRandomEmote()
    end
end

local function RemindIfNoEmotes()
    if ns.db.enabled and #EnabledEmoteList() == 0 then
        ns.Print("Don't forget to choose some emotes in the Unrefined options panel!")
    end
end

-- PLAYER_ENTERING_WORLD also fires on every loading screen; this only runs on the first.
local started = false
local function StartIfNeeded()
    if not started then
        started = true
        ScheduleNext()
        RemindIfNoEmotes()
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("ADDON_ACTION_BLOCKED")
frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
frame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == addonName then
        if type(UnrefinedDB) ~= "table" then UnrefinedDB = {} end
        if type(UnrefinedAccountDB) ~= "table" then UnrefinedAccountDB = {} end
        ApplyDefaults(UnrefinedDB, defaults)
        if UnrefinedDB.useAccountWide == nil then UnrefinedDB.useAccountWide = false end
        ApplyDefaults(UnrefinedAccountDB, defaults)
        ns.SelectDB()
        ns.FixRange()
        if ns.BuildOptionsPanel then
            ns.BuildOptionsPanel()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        StartIfNeeded()
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        OnZoneChanged()
    elseif (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") and arg1 == addonName then
        -- The game only counts these in the AddOns list; name the call so it can be tracked down.
        if ns.db and ns.db.debug then
            ns.Print(("debug: the game blocked %s (%s)"):format(tostring(arg2), event))
        end
    end
end)
