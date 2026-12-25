local addonName, ns = ...

local RefreshPanel

local function CreateCheckbox(parent, label, tooltip)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    local text = check:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", check, "RIGHT", 4, 0)
    text:SetText(label)
    if tooltip then
        check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label)
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        check:SetScript("OnLeave", GameTooltip_Hide)
    end
    return check
end

local function CreateMinuteBox(parent)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetSize(40, 20)
    box:SetMaxLetters(2)
    box:SetFontObject(ChatFontNormal)
    box:SetTextColor(1, 1, 1, 1)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(4, 4, 0, 0)
    return box
end

function ns.BuildOptionsPanel()
    if ns.optionsBuilt then return end
    ns.optionsBuilt = true

    local panel = CreateFrame("Frame")
    panel.name = "Unrefined"

    -- Shared column spacing for every 2-column checkbox row on this panel, so column 2
    -- lines up at the same x position on every row regardless of that row's labels.
    local COLUMN_WIDTH = 260

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Unrefined")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subtitle:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText("Makes your character burp, fart, pick their nose, and more, at random intervals.")

    local accountCheck = CreateCheckbox(panel, "Use Account-Wide Settings", "Share one set of settings across every character that enables this option. Turning it on for the first time copies this character's current settings into the shared set.")
    accountCheck:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", -2, -12)
    accountCheck:SetScript("OnClick", function(self)
        ns.SetAccountWide(self:GetChecked())
    end)

    local enabledCheck = CreateCheckbox(panel, "Enable Unrefined", "Turns all random emotes on or off.")
    enabledCheck:SetPoint("TOPLEFT", accountCheck, "BOTTOMLEFT", 0, -12)
    enabledCheck:SetScript("OnClick", function(self)
        ns.db.enabled = self:GetChecked() and true or false
    end)

    local zoneCheck = CreateCheckbox(panel, "Emote on Zone Change", "Also trigger an emote whenever you enter a new zone.")
    zoneCheck:SetPoint("TOPLEFT", enabledCheck, "TOPLEFT", COLUMN_WIDTH, 0)
    zoneCheck:SetScript("OnClick", function(self)
        ns.db.emoteOnZoneChange = self:GetChecked() and true or false
    end)

    -- Combat, dungeons and PvP stack in column 1; the two targeting options stack in column 2.
    local combatCheck = CreateCheckbox(panel, "Allow During Combat", "Allow emotes to trigger while you are in combat.")
    combatCheck:SetPoint("TOPLEFT", enabledCheck, "BOTTOMLEFT", 0, -20)
    combatCheck:SetScript("OnClick", function(self)
        ns.db.allowInCombat = self:GetChecked() and true or false
    end)

    local dungeonCheck = CreateCheckbox(panel, "Allow in Dungeons/Raids", "Allow emotes to trigger while inside a dungeon or raid instance.")
    dungeonCheck:SetPoint("TOPLEFT", combatCheck, "BOTTOMLEFT", 0, -8)
    dungeonCheck:SetScript("OnClick", function(self)
        ns.db.allowInDungeons = self:GetChecked() and true or false
    end)

    local pvpCheck = CreateCheckbox(panel, "Allow in Battlegrounds/Arenas", "Allow emotes to trigger while inside a battleground or arena.")
    pvpCheck:SetPoint("TOPLEFT", dungeonCheck, "BOTTOMLEFT", 0, -8)
    pvpCheck:SetScript("OnClick", function(self)
        ns.db.allowInPvP = self:GetChecked() and true or false
    end)

    local targetCheck = CreateCheckbox(panel, "Allow While Targeting a Player", "Allow emotes to trigger while you have another player character targeted.")
    targetCheck:SetPoint("TOPLEFT", enabledCheck, "BOTTOMLEFT", COLUMN_WIDTH, -20)
    targetCheck:SetScript("OnClick", function(self)
        ns.db.allowWhilePlayerTargeted = self:GetChecked() and true or false
    end)

    local npcCheck = CreateCheckbox(panel, "Allow While Targeting a Friendly NPC", "Allow emotes to trigger while you have a friendly NPC targeted.")
    npcCheck:SetPoint("TOPLEFT", targetCheck, "BOTTOMLEFT", 0, -8)
    npcCheck:SetScript("OnClick", function(self)
        ns.db.allowWhileFriendlyNPCTargeted = self:GetChecked() and true or false
    end)

    local conditionChecks = {
        allowInCombat = combatCheck,
        allowInDungeons = dungeonCheck,
        allowInPvP = pvpCheck,
        allowWhilePlayerTargeted = targetCheck,
        allowWhileFriendlyNPCTargeted = npcCheck,
    }

    local intervalHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    intervalHeader:SetPoint("TOPLEFT", pvpCheck, "BOTTOMLEFT", 2, -20)
    intervalHeader:SetText("Random Interval (minutes, 1-30)")

    local minLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    minLabel:SetPoint("TOPLEFT", intervalHeader, "BOTTOMLEFT", 0, -10)
    minLabel:SetText("Minimum")

    local minBox = CreateMinuteBox(panel)
    minBox:SetPoint("TOPLEFT", minLabel, "BOTTOMLEFT", 0, -4)

    local maxLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    maxLabel:SetPoint("LEFT", minLabel, "RIGHT", 60, 0)
    maxLabel:SetText("Maximum")

    local maxBox = CreateMinuteBox(panel)
    maxBox:SetPoint("TOPLEFT", maxLabel, "BOTTOMLEFT", 0, -4)

    local function CommitMinBox(self)
        ns.db.minMinutes = ns.ClampMinutes(self:GetNumber())
        ns.FixRange()
        ns.RerollNext()
        self:ClearFocus()
        RefreshPanel()
    end
    local function CommitMaxBox(self)
        ns.db.maxMinutes = ns.ClampMinutes(self:GetNumber())
        ns.FixRange()
        ns.RerollNext()
        self:ClearFocus()
        RefreshPanel()
    end

    minBox:SetScript("OnEnterPressed", CommitMinBox)
    minBox:SetScript("OnEditFocusLost", CommitMinBox)
    minBox:SetScript("OnEscapePressed", function(self) self:ClearFocus(); RefreshPanel() end)

    maxBox:SetScript("OnEnterPressed", CommitMaxBox)
    maxBox:SetScript("OnEditFocusLost", CommitMaxBox)
    maxBox:SetScript("OnEscapePressed", function(self) self:ClearFocus(); RefreshPanel() end)

    -- Emotes live at the bottom of the panel, below everything else.
    local emoteHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    emoteHeader:SetPoint("TOPLEFT", minBox, "BOTTOMLEFT", -2, -20)
    emoteHeader:SetText("Emotes")

    -- The emote list sits in a scroll frame that fills the rest of the panel, so it
    -- keeps working no matter how many emotes get added.
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", emoteHeader, "BOTTOMLEFT", 0, -8)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnSizeChanged", function(self, w)
        content:SetWidth(math.max(w, 1))
    end)

    local EMOTE_COLUMNS = 4
    local EMOTE_COLUMN_WIDTH = 140
    local ROW_HEIGHT = 28
    local emoteChecks = {}
    -- Fill down each column, then move right. When the count doesn't divide evenly,
    -- the leftmost columns take one extra row.
    local baseRows = math.floor(#ns.EMOTE_ORDER / EMOTE_COLUMNS)
    local extra = #ns.EMOTE_ORDER % EMOTE_COLUMNS
    local col, row = 0, 0
    for _, key in ipairs(ns.EMOTE_ORDER) do
        local check = CreateCheckbox(content, ns.EMOTE_LABELS[key], "Allow the " .. ns.EMOTE_LABELS[key] .. " emote to trigger.")
        check:SetPoint("TOPLEFT", content, "TOPLEFT", col * EMOTE_COLUMN_WIDTH, -row * ROW_HEIGHT)
        check:SetScript("OnClick", function(self)
            ns.db.emotes[key] = self:GetChecked() and true or false
        end)
        emoteChecks[key] = check

        row = row + 1
        if row >= baseRows + (col < extra and 1 or 0) then
            col, row = col + 1, 0
        end
    end
    content:SetHeight(math.ceil(#ns.EMOTE_ORDER / EMOTE_COLUMNS) * ROW_HEIGHT)

    RefreshPanel = function()
        accountCheck:SetChecked(UnrefinedDB.useAccountWide)
        enabledCheck:SetChecked(ns.db.enabled)
        zoneCheck:SetChecked(ns.db.emoteOnZoneChange)
        for key, check in pairs(emoteChecks) do
            check:SetChecked(ns.db.emotes[key])
        end
        for key, check in pairs(conditionChecks) do
            check:SetChecked(ns.db[key])
        end
        minBox:SetNumber(ns.db.minMinutes)
        minBox:SetTextColor(1, 1, 1, 1)
        minBox:SetCursorPosition(0)
        maxBox:SetNumber(ns.db.maxMinutes)
        maxBox:SetTextColor(1, 1, 1, 1)
        maxBox:SetCursorPosition(0)
    end

    panel:SetScript("OnShow", RefreshPanel)
    panel.OnRefresh = RefreshPanel
    RefreshPanel()

    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)

    ns.optionsCategory = category
    ns.RefreshPanel = RefreshPanel
end

function ns.OpenOptions()
    if not ns.optionsCategory then return end
    Settings.OpenToCategory(ns.optionsCategory:GetID())
end
