-- Mage Nuggets WotLK backports for the Sinus_Iridum fork.
-- Donor behavior reviewed from Mage Nuggets 2.0, 2.39, 3.42 and 10.0.1.
-- This file intentionally uses only WotLK 3.3.5a-era APIs/mechanics.

local MNBP = {}
local MNBP_Initialized = false
local MNBP_PanelsReady = false
local MNBP_ClassPanels = {}
local MNBP_SlashWrapped = false
local MNBP_Preview = false
local MNBP_PreviewMode = nil
local MNBP_PreviewUntil = 0
local MNBP_PreviewPersistent = false
local MNBP_LastHeldPreviewRefresh = 0
local MNBP_KnownSpells = {}
local MNBP_KnownSpellsBuiltAt = 0
local MNBP_LastUtilityUpdate = 0
local MNBP_LastCooldownUpdate = 0
local MNBP_LastManaGemUpdate = 0
local MNBP_LastDruidUpdate = 0

local MANA_SAPPHIRE_ID = 33312

local COOLDOWN_SPELLS = {
    { key = "arcanePower", id = 12042, label = "Arcane Power", spec = "arcane" },
    { key = "presenceOfMind", id = 12043, label = "Presence of Mind", spec = "arcane" },
    { key = "blink", id = 1953, label = "Blink" },
    { key = "counterspell", id = 2139, label = "Counterspell" },
    { key = "evocation", id = 12051, label = "Evocation" },
    { key = "invisibility", id = 66, label = "Invisibility" },
    { key = "mirrorImage", id = 55342, label = "Mirror Image" },
    { key = "combustion", id = 11129, label = "Combustion", spec = "fire" },
    { key = "blastWave", id = 11113, label = "Blast Wave", spec = "fire" },
    { key = "dragonsBreath", id = 31661, label = "Dragon's Breath", spec = "fire" },
    { key = "icyVeins", id = 12472, label = "Icy Veins", spec = "frost" },
    { key = "iceBarrier", id = 11426, label = "Ice Barrier", spec = "frost" },
    { key = "deepFreeze", id = 44572, label = "Deep Freeze", spec = "frost" },
    { key = "coldSnap", id = 11958, label = "Cold Snap", spec = "frost" },
    { key = "iceBlock", id = 45438, label = "Ice Block" },
    { key = "frostNova", id = 122, label = "Frost Nova" },
    { key = "coneOfCold", id = 120, label = "Cone of Cold" },
    { key = "waterElemental", id = 31687, label = "Summon Water Elemental", spec = "frost" },
    { key = "freeze", id = 33395, label = "Freeze", spec = "frost" },
}

local DRUID_BALANCE_ROWS = {
    { key = "moonfire", id = 8921, label = "Moonfire", kind = "debuff" },
    { key = "insectSwarm", id = 5570, label = "Insect Swarm", kind = "debuff" },
    { key = "starfall", id = 48505, label = "Starfall", kind = "cooldown" },
    { key = "forceOfNature", id = 33831, label = "Force of Nature", kind = "cooldown" },
    { key = "innervate", id = 29166, label = "Innervate", kind = "cooldown" },
}

local PROC_SOUND_DEFAULTS = {
    hotstreak = { toggle = "bpHotStreakSound", file = "hotstreak.mp3" },
    impact = { toggle = "bpImpactSound", file = "impact.mp3" },
    fingers = { toggle = "bpFoFSound", file = "fof.mp3" },
    brainfreeze = { toggle = "bpBrainFreezeSound", file = "brainfreeze.mp3" },
    missile = { toggle = "bpMissileBarrageSound", file = "magic.mp3" },
}

local function MNBP_Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00BFFFMage |cff00FF00Nuggets|r: " .. tostring(message))
    end
end

local function MNBP_Trim(text)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

local function MNBP_EnsureDefaults()
    if not MageNugz then
        return
    end

    local defaults = {
        bpCooldownEnabled = true,
        bpCooldownCombatOnly = false,
        bpCooldownScale = 1.0,
        bpCooldownWidth = 250,
        bpCooldownHeight = 128,
        bpCooldownResizeEnabled = false,
        bpCooldownSort = "soonest",
        bpPriestDispelFeedback = false,
        bpShamanPurgeFeedback = false,
        bpManaGemEnabled = true,
        bpManaGemCombatOnly = false,
        bpSpellstealFocusEnabled = true,
        bpExtendedCC = true,
        bpStatCombatOnly = false,
        mageArmorToggle = true,
        bpPolyBreakSound = false,
        bpHotStreakSound = false,
        bpImpactSound = false,
        bpFoFSound = false,
        bpBrainFreezeSound = false,
        bpMissileBarrageSound = false,
        bpPriestNotifyPowerInfusion = true,
        bpPriestNotifyPainSuppression = true,
        bpPriestNotifyGuardianSpirit = true,
        bpPriestPowerInfusionText = "Power Infusion Cast On You",
        bpPriestPainSuppressionText = "Pain Suppression Cast On You",
        bpPriestGuardianSpiritText = "Guardian Spirit Cast On You",
        bpDruidBalanceEnabled = false,
        bpDruidBalanceCombatOnly = false,
        bpDruidBalanceMoonkinOnly = false,
        bpDruidBalanceScale = 1.0,
        bpDruidMoonfireEnabled = true,
        bpDruidInsectSwarmEnabled = true,
        bpDruidStarfallEnabled = true,
        bpDruidForceOfNatureEnabled = true,
        bpDruidInnervateEnabled = true,
        bpClampFramesToScreen = false,
        bpSnapFramesToGrid = false,
    }

    for key, value in pairs(defaults) do
        if MageNugz[key] == nil then
            MageNugz[key] = value
        end
    end

    -- v1.02.000 exposed one combined Extended CC switch. Preserve its value
    -- when splitting Shackle / Hex / Hibernate into their class pages.
    if MageNugz.bpPriestShackleEnabled == nil then MageNugz.bpPriestShackleEnabled = MageNugz.bpExtendedCC ~= false end
    if MageNugz.bpShamanHexEnabled == nil then MageNugz.bpShamanHexEnabled = MageNugz.bpExtendedCC ~= false end
    if MageNugz.bpDruidHibernateEnabled == nil then MageNugz.bpDruidHibernateEnabled = MageNugz.bpExtendedCC ~= false end

    -- v1.02.000 used one Focus utility switch for Mage/Shaman/Priest. Split it
    -- by class while preserving the existing value during migration.
    if MageNugz.bpMageFocusUtilityEnabled == nil then MageNugz.bpMageFocusUtilityEnabled = MageNugz.bpSpellstealFocusEnabled ~= false end
    if MageNugz.bpPriestFocusUtilityEnabled == nil then MageNugz.bpPriestFocusUtilityEnabled = MageNugz.bpSpellstealFocusEnabled ~= false end
    if MageNugz.bpShamanFocusUtilityEnabled == nil then MageNugz.bpShamanFocusUtilityEnabled = MageNugz.bpSpellstealFocusEnabled ~= false end

    if type(MageNugz.bpCooldownSpells) ~= "table" then
        MageNugz.bpCooldownSpells = {}
    end
    for _, spell in ipairs(COOLDOWN_SPELLS) do
        if MageNugz.bpCooldownSpells[spell.key] == nil then
            MageNugz.bpCooldownSpells[spell.key] = true
        end
    end
end

local function MNBP_SetCooldownPreset(preset)
    if not MageNugz then return end
    MageNugz.bpCooldownSpells = MageNugz.bpCooldownSpells or {}
    for _, spell in ipairs(COOLDOWN_SPELLS) do
        local enabled
        if preset == "all" then
            enabled = true
        elseif preset == "none" then
            enabled = false
        elseif preset == "arcane" or preset == "fire" or preset == "frost" then
            -- Shared Mage cooldowns stay enabled in a spec preset; tree-specific
            -- cooldowns are limited to the requested WotLK talent tree.
            enabled = (spell.spec == nil or spell.spec == preset)
        else
            enabled = MageNugz.bpCooldownSpells[spell.key] ~= false
        end
        MageNugz.bpCooldownSpells[spell.key] = enabled
    end
    if MNBP_ApplyProfile then MNBP_ApplyProfile() end
end

local function MNBP_SetCooldownSort(mode)
    if not MageNugz then return end
    if mode ~= "soonest" and mode ~= "longest" and mode ~= "name" then mode = "soonest" end
    MageNugz.bpCooldownSort = mode
    if MNBP_ApplyProfile then MNBP_ApplyProfile() end
end

local function MNBP_CooldownSortLabel()
    if not MageNugz or MageNugz.bpCooldownSort == nil or MageNugz.bpCooldownSort == "soonest" then return "Soonest first" end
    if MageNugz.bpCooldownSort == "longest" then return "Longest first" end
    if MageNugz.bpCooldownSort == "name" then return "A-Z" end
    return "Soonest first"
end

local function MNBP_SetBackdrop(frame)
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 16,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0, 0, 0, 0.85)
end

local function MNBP_MakeMovable(frame)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if not MageNugz or MageNugz.lockFrames ~= true or MNBP_Preview == true then
            self:StartMoving()
        end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if MNProfiles_SaveFramePosition then
            MNProfiles_SaveFramePosition(self)
        end
    end)
end

local function MNBP_RegisterProfileFrame(frameName, x, y)
    if MNProfiles_RegisterMovableFrame then
        MNProfiles_RegisterMovableFrame(frameName, {
            point = "CENTER",
            relativeTo = "UIParent",
            relativePoint = "CENTER",
            x = x or 0,
            y = y or 0,
        })
    end
end

local function MNBP_LayoutCooldownFrame()
    local frame = MNBPCooldownFrame
    if not frame or not frame.rows then return end

    local width = frame:GetWidth() or 250
    local height = frame:GetHeight() or 128
    local rowWidth = math.max(160, width - 16)
    local availableHeight = math.max(96, height - 28)
    local step = math.max(16, math.min(28, availableHeight / 6))
    local rowHeight = math.max(15, math.min(24, step - 1))

    for i, row in ipairs(frame.rows) do
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -21 - ((i - 1) * step))
        row:SetWidth(rowWidth)
        row:SetHeight(rowHeight)
        local iconSize = math.max(14, math.min(21, rowHeight - 1))
        row.icon:SetWidth(iconSize)
        row.icon:SetHeight(iconSize)
        row.name:SetWidth(math.max(70, rowWidth - 76))
    end
end

local function MNBP_CreateCooldownFrame()
    if MNBPCooldownFrame then
        return
    end

    local frame = CreateFrame("Frame", "MNBPCooldownFrame", UIParent)
    frame:SetWidth(tonumber(MageNugz and MageNugz.bpCooldownWidth) or 250)
    frame:SetHeight(tonumber(MageNugz and MageNugz.bpCooldownHeight) or 128)
    frame:SetResizable(true)
    frame:SetMinResize(190, 128)
    frame:SetMaxResize(430, 260)
    frame:SetPoint("CENTER", UIParent, "CENTER", 310, 90)
    MNBP_SetBackdrop(frame)
    MNBP_MakeMovable(frame)
    frame:Hide()

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -7)
    title:SetText("Cooldowns")

    frame.rows = {}
    for i = 1, 6 do
        local row = CreateFrame("Frame", nil, frame)
        row:SetWidth(234)
        row:SetHeight(16)
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -21 - ((i - 1) * 17))

        local bar = CreateFrame("StatusBar", nil, row)
        bar:SetAllPoints(row)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        bar:SetAlpha(0.22)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetWidth(15)
        icon:SetHeight(15)
        icon:SetPoint("LEFT", row, "LEFT", 0, 0)

        local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        name:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        name:SetWidth(155)
        name:SetJustifyH("LEFT")

        local time = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        time:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        time:SetWidth(48)
        time:SetJustifyH("RIGHT")

        row.bar = bar
        row.icon = icon
        row.name = name
        row.time = time
        row:Hide()
        frame.rows[i] = row
    end

    local resize = CreateFrame("Button", "MNBPCooldownResizeHandle", frame)
    resize:SetWidth(16)
    resize:SetHeight(16)
    resize:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resize:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resize:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and MageNugz and MageNugz.bpCooldownResizeEnabled == true then
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resize:SetScript("OnMouseUp", function(self)
        frame:StopMovingOrSizing()
        if MageNugz then
            MageNugz.bpCooldownWidth = math.floor((frame:GetWidth() or 250) + 0.5)
            MageNugz.bpCooldownHeight = math.floor((frame:GetHeight() or 128) + 0.5)
        end
        MNBP_LayoutCooldownFrame()
        if MNProfiles_SaveFramePosition then MNProfiles_SaveFramePosition(frame) end
    end)
    frame.resizeHandle = resize
    MNBP_LayoutCooldownFrame()

    MNBP_RegisterProfileFrame("MNBPCooldownFrame", 310, 90)
end

local function MNBP_CreateManaGemFrame()
    if MNBPManaGemFrame then
        return
    end

    local frame = CreateFrame("Frame", "MNBPManaGemFrame", UIParent)
    frame:SetWidth(190)
    frame:SetHeight(42)
    frame:SetPoint("CENTER", UIParent, "CENTER", 310, -55)
    MNBP_SetBackdrop(frame)
    MNBP_MakeMovable(frame)
    frame:Hide()

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(28)
    icon:SetHeight(28)
    icon:SetPoint("LEFT", frame, "LEFT", 6, 2)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Gem_Sapphire_02")

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 5, 1)
    title:SetText("Mana Sapphire")

    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 5, 3)
    bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 3)
    bar:SetHeight(4)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetMinMaxValues(0, 120)
    bar:SetValue(0)

    -- Put the count/time on a higher child frame so the cooldown bar can never
    -- wash the text out, regardless of status-bar draw order.
    local textLayer = CreateFrame("Frame", nil, frame)
    textLayer:SetAllPoints(frame)
    textLayer:SetFrameLevel(frame:GetFrameLevel() + 5)

    local state = textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    state:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -1)
    state:SetWidth(92)
    state:SetJustifyH("LEFT")
    state:SetTextColor(1, 1, 1)
    state:SetShadowOffset(1, -1)

    local time = textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    time:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -7, -18)
    time:SetWidth(55)
    time:SetJustifyH("RIGHT")
    time:SetShadowOffset(1, -1)

    frame.stateText = state
    frame.cooldownText = time
    frame.cooldownBar = bar
    MNBP_RegisterProfileFrame("MNBPManaGemFrame", 310, -55)
end

local function MNBP_CreateDruidBalanceFrame()
    if MNBPDruidBalanceFrame then
        return
    end

    local frame = CreateFrame("Frame", "MNBPDruidBalanceFrame", UIParent)
    frame:SetWidth(250)
    frame:SetHeight(126)
    frame:SetPoint("CENTER", UIParent, "CENTER", -310, 40)
    MNBP_SetBackdrop(frame)
    MNBP_MakeMovable(frame)
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -7)
    title:SetText("Balance Druid")

    frame.rows = {}
    for i, info in ipairs(DRUID_BALANCE_ROWS) do
        local row = CreateFrame("Frame", nil, frame)
        row:SetWidth(234)
        row:SetHeight(17)
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -24 - ((i - 1) * 19))

        local bar = CreateFrame("StatusBar", nil, row)
        bar:SetAllPoints(row)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(0)
        bar:SetAlpha(0.20)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetWidth(16)
        icon:SetHeight(16)
        icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        local _, _, spellIcon = GetSpellInfo(info.id)
        icon:SetTexture(spellIcon or "Interface\\Icons\\INV_Misc_QuestionMark")

        local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        name:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        name:SetWidth(145)
        name:SetJustifyH("LEFT")
        name:SetText(info.label)

        local state = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        state:SetPoint("RIGHT", row, "RIGHT", -2, 0)
        state:SetWidth(62)
        state:SetJustifyH("RIGHT")

        row.bar = bar
        row.icon = icon
        row.name = name
        row.state = state
        row.info = info
        row:Hide()
        frame.rows[i] = row
    end

    MNBP_RegisterProfileFrame("MNBPDruidBalanceFrame", -310, 40)
end

local function MNBP_CreateFocusUtilityFrame()
    if MNBPSpellStealFocusFrame then
        return
    end

    local frame = CreateFrame("Frame", "MNBPSpellStealFocusFrame", UIParent)
    frame:SetWidth(150)
    frame:SetHeight(90)
    frame:SetPoint("CENTER", UIParent, "CENTER", 160, 0)
    MNBP_SetBackdrop(frame)
    MNBP_MakeMovable(frame)
    frame:Hide()

    local title = frame:CreateFontString("MNBPSpellStealFocusFrameTitleText", "ARTWORK", "GameFontNormal")
    title:SetPoint("TOP", frame, "TOP", 0, -6)
    title:SetText("FOCUS SPELLSTEAL")

    local buff = frame:CreateFontString("MNBPSpellStealFocusFrameBuffText", "ARTWORK", "GameFontHighlightSmall")
    buff:SetPoint("TOP", title, "BOTTOM", 0, -7)
    buff:SetWidth(138)
    buff:SetJustifyH("CENTER")
    buff:SetJustifyV("TOP")

    frame.titleText = title
    frame.buffText = buff
    MNBP_RegisterProfileFrame("MNBPSpellStealFocusFrame", 160, 0)
end

local function MNBP_BuildKnownSpellSet()
    MNBP_KnownSpells = {}
    local function scanBook(bookType)
        local index = 1
        while index <= 500 do
            local name = GetSpellName(index, bookType)
            if not name then
                break
            end
            MNBP_KnownSpells[name] = true
            index = index + 1
        end
    end
    scanBook(BOOKTYPE_SPELL)
    if BOOKTYPE_PET then
        scanBook(BOOKTYPE_PET)
    end
    MNBP_KnownSpellsBuiltAt = GetTime()
end

local function MNBP_GetCooldownEntries()
    if (GetTime() - MNBP_KnownSpellsBuiltAt) > 10 then
        MNBP_BuildKnownSpellSet()
    end

    local entries = {}
    for _, spell in ipairs(COOLDOWN_SPELLS) do
        if MageNugz.bpCooldownSpells[spell.key] ~= false then
            local name, _, icon = GetSpellInfo(spell.id)
            if name and MNBP_KnownSpells[name] then
                local start, duration, enabled = GetSpellCooldown(name)
                if enabled == 1 and start and duration and duration > 1.6 then
                    local remaining = (start + duration) - GetTime()
                    if remaining > 0.05 then
                        table.insert(entries, {
                            name = name,
                            icon = icon,
                            remaining = remaining,
                            duration = duration,
                            key = spell.key,
                            spec = spell.spec,
                        })
                    end
                end
            end
        end
    end
    local sortMode = MageNugz.bpCooldownSort or "soonest"
    table.sort(entries, function(a, b)
        if sortMode == "longest" then
            if a.remaining == b.remaining then return tostring(a.name) < tostring(b.name) end
            return a.remaining > b.remaining
        elseif sortMode == "name" then
            local an, bn = string.lower(tostring(a.name or "")), string.lower(tostring(b.name or ""))
            if an == bn then return a.remaining < b.remaining end
            return an < bn
        end
        if a.remaining == b.remaining then return tostring(a.name) < tostring(b.name) end
        return a.remaining < b.remaining
    end)
    return entries
end

local function MNBP_UpdateCooldownMonitor()
    if not MNBPCooldownFrame or not MageNugz then
        return
    end

    MNBPCooldownFrame:SetScale(tonumber(MageNugz.bpCooldownScale) or 1)

    if MNBP_Preview and (MNBP_PreviewMode == "all" or MNBP_PreviewMode == "cooldowns" or string.find(MNBP_PreviewMode or "", "spec_", 1, true) == 1) then
        local previewSpells = {}
        local previewSpec = string.match(MNBP_PreviewMode or "", "^spec_(.+)$")
        for _, spell in ipairs(COOLDOWN_SPELLS) do
            if not previewSpec or spell.spec == previewSpec then
                table.insert(previewSpells, spell)
            end
        end
        for i, row in ipairs(MNBPCooldownFrame.rows) do
            local spell = previewSpells[i]
            if spell then
                local name, _, icon = GetSpellInfo(spell.id)
                row.name:SetText(name or spell.label)
                row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                row.time:SetText((i * 7) .. "s")
                row.bar:SetMinMaxValues(0, 42)
                row.bar:SetValue(i * 7)
                row:Show()
            else
                row:Hide()
            end
        end
        if table.getn(previewSpells) > 0 then MNBPCooldownFrame:Show() else MNBPCooldownFrame:Hide() end
        return
    end

    if MageNugz.bpCooldownEnabled == false then
        MNBPCooldownFrame:Hide()
        return
    end
    if MageNugz.bpCooldownCombatOnly and not UnitAffectingCombat("player") then
        MNBPCooldownFrame:Hide()
        return
    end

    local entries = MNBP_GetCooldownEntries()
    for i, row in ipairs(MNBPCooldownFrame.rows) do
        local entry = entries[i]
        if entry then
            row.name:SetText(entry.name)
            row.icon:SetTexture(entry.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            if entry.remaining >= 60 then
                row.time:SetText(string.format("%dm", math.ceil(entry.remaining / 60)))
            else
                row.time:SetText(string.format("%.1fs", entry.remaining))
            end
            row.bar:SetMinMaxValues(0, entry.duration)
            row.bar:SetValue(entry.remaining)
            row:Show()
        else
            row:Hide()
        end
    end

    if #entries > 0 then
        MNBPCooldownFrame:Show()
    else
        MNBPCooldownFrame:Hide()
    end
end

local function MNBP_UpdateManaGem()
    if not MNBPManaGemFrame or not MageNugz then
        return
    end

    local _, classToken = UnitClass("player")
    if classToken ~= "MAGE" or MageNugz.bpManaGemEnabled == false then
        MNBPManaGemFrame:Hide()
        return
    end
    if MageNugz.bpManaGemCombatOnly and not UnitAffectingCombat("player") and not (MNBP_Preview and MNBP_PreviewMode == "all") then
        MNBPManaGemFrame:Hide()
        return
    end

    if MNBP_Preview and MNBP_PreviewMode == "all" then
        MNBPManaGemFrame.stateText:SetText("3 charges")
        MNBPManaGemFrame.cooldownText:SetText("READY")
        MNBPManaGemFrame.cooldownBar:SetMinMaxValues(0, 120)
        MNBPManaGemFrame.cooldownBar:SetValue(120)
        MNBPManaGemFrame:Show()
        return
    end

    local count = GetItemCount(MANA_SAPPHIRE_ID) or 0
    local start, duration, enabled = GetItemCooldown(MANA_SAPPHIRE_ID)
    local remaining = 0
    if start and duration and start > 0 and duration > 0 then
        remaining = (start + duration) - GetTime()
        if remaining < 0 then
            remaining = 0
        end
    end

    if remaining > 0.05 then
        MNBPManaGemFrame.stateText:SetText(string.format("%d charge%s", count, count == 1 and "" or "s"))
        MNBPManaGemFrame.cooldownText:SetText(string.format("%.0fs", remaining))
        MNBPManaGemFrame.cooldownBar:SetMinMaxValues(0, duration)
        MNBPManaGemFrame.cooldownBar:SetValue(remaining)
    elseif count > 0 then
        MNBPManaGemFrame.stateText:SetText(string.format("%d charge%s", count, count == 1 and "" or "s"))
        MNBPManaGemFrame.cooldownText:SetText("READY")
        MNBPManaGemFrame.cooldownBar:SetMinMaxValues(0, 120)
        MNBPManaGemFrame.cooldownBar:SetValue(120)
    else
        MNBPManaGemFrame.stateText:SetText("0 charges")
        MNBPManaGemFrame.cooldownText:SetText("EMPTY")
        MNBPManaGemFrame.cooldownBar:SetMinMaxValues(0, 120)
        MNBPManaGemFrame.cooldownBar:SetValue(0)
    end
    MNBPManaGemFrame:Show()
end

local DRUID_ROW_SETTINGS = {
    moonfire = "bpDruidMoonfireEnabled",
    insectSwarm = "bpDruidInsectSwarmEnabled",
    starfall = "bpDruidStarfallEnabled",
    forceOfNature = "bpDruidForceOfNatureEnabled",
    innervate = "bpDruidInnervateEnabled",
}

local function MNBP_FormatShortTime(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then return "READY" end
    if seconds >= 60 then return string.format("%dm", math.ceil(seconds / 60)) end
    if seconds >= 10 then return string.format("%ds", math.ceil(seconds)) end
    return string.format("%.1fs", seconds)
end

local function MNBP_IsKnownSpellName(name)
    if not name then return false end
    if (GetTime() - MNBP_KnownSpellsBuiltAt) > 10 then
        MNBP_BuildKnownSpellSet()
    end
    return MNBP_KnownSpells[name] == true
end

local function MNBP_GetPlayerDebuffRemaining(unit, spellId)
    if not UnitExists(unit) then return 0, 0 end
    local wantedName = GetSpellInfo(spellId)
    if not wantedName then return 0, 0 end

    for i = 1, 40 do
        local name, _, _, _, _, duration, expirationTime, caster = UnitDebuff(unit, i)
        if not name then break end
        if name == wantedName and (caster == nil or caster == "player") then
            local remaining = (tonumber(expirationTime) or 0) - GetTime()
            if remaining < 0 then remaining = 0 end
            return remaining, tonumber(duration) or 0
        end
    end
    return 0, 0
end

local function MNBP_IsInMoonkinForm()
    local moonkinName = GetSpellInfo(24858)
    if not moonkinName then return false end
    return UnitBuff("player", moonkinName) ~= nil
end

local function MNBP_UpdateDruidBalance()
    if not MNBPDruidBalanceFrame or not MageNugz then return end

    local preview = MNBP_Preview and (MNBP_PreviewMode == "all" or MNBP_PreviewMode == "druid")
    local _, classToken = UnitClass("player")
    if not preview then
        if classToken ~= "DRUID" or MageNugz.bpDruidBalanceEnabled ~= true then
            MNBPDruidBalanceFrame:Hide()
            return
        end
        if MageNugz.bpDruidBalanceCombatOnly == true and not UnitAffectingCombat("player") then
            MNBPDruidBalanceFrame:Hide()
            return
        end
        if MageNugz.bpDruidBalanceMoonkinOnly == true and not MNBP_IsInMoonkinForm() then
            MNBPDruidBalanceFrame:Hide()
            return
        end
    end

    MNBPDruidBalanceFrame:SetScale(tonumber(MageNugz.bpDruidBalanceScale) or 1)
    local shown = 0
    for i, row in ipairs(MNBPDruidBalanceFrame.rows or {}) do
        local info = row.info
        local settingKey = info and DRUID_ROW_SETTINGS[info.key]
        local enabled = preview or not settingKey or MageNugz[settingKey] ~= false
        local spellName, _, spellIcon = info and GetSpellInfo(info.id)
        local learned = preview or MNBP_IsKnownSpellName(spellName)

        if enabled and spellName and learned then
            row.name:SetText(spellName or info.label)
            row.icon:SetTexture(spellIcon or "Interface\\Icons\\INV_Misc_QuestionMark")
            if preview then
                local synthetic = ({ 14, 9, 42, 95, 67 })[i] or 20
                row.state:SetText(i <= 2 and (synthetic .. "s") or MNBP_FormatShortTime(synthetic))
                row.bar:SetMinMaxValues(0, math.max(1, synthetic * 1.5))
                row.bar:SetValue(synthetic)
            elseif info.kind == "debuff" then
                local remaining, duration = MNBP_GetPlayerDebuffRemaining("target", info.id)
                if remaining > 0 then
                    row.state:SetText(MNBP_FormatShortTime(remaining))
                    row.bar:SetMinMaxValues(0, math.max(1, duration > 0 and duration or remaining))
                    row.bar:SetValue(remaining)
                else
                    row.state:SetText("--")
                    row.bar:SetMinMaxValues(0, 1)
                    row.bar:SetValue(0)
                end
            else
                local start, duration, usable = GetSpellCooldown(spellName)
                local remaining = 0
                if usable == 1 and start and duration and duration > 1.6 then
                    remaining = (start + duration) - GetTime()
                    if remaining < 0 then remaining = 0 end
                end
                if remaining > 0.05 then
                    row.state:SetText(MNBP_FormatShortTime(remaining))
                    row.bar:SetMinMaxValues(0, math.max(1, duration))
                    row.bar:SetValue(remaining)
                else
                    row.state:SetText("READY")
                    row.bar:SetMinMaxValues(0, 1)
                    row.bar:SetValue(0)
                end
            end
            row:Show()
            shown = shown + 1
        else
            row:Hide()
        end
    end

    if shown > 0 then MNBPDruidBalanceFrame:Show() else MNBPDruidBalanceFrame:Hide() end
end

local function MNBP_AuraTimeText(expirationTime)
    if not expirationTime or expirationTime == 0 then
        return ""
    end
    local remaining = math.floor((expirationTime - GetTime()) + 0.5)
    if remaining < 0 then
        remaining = 0
    end
    if remaining > 60 then
        return " +60s"
    end
    return " " .. remaining .. "s"
end

local function MNBP_ScanUtilityUnit(unit, mode)
    if not UnitExists(unit) or not UnitCanAttack("player", unit) then
        return {}
    end

    local results = {}
    local i = 1
    while i <= 40 do
        local name, _, _, _, debuffType, _, expirationTime, _, isStealable = UnitAura(unit, i, "HELPFUL")
        if not name then
            break
        end
        local valid = false
        if mode == "MAGE" then
            valid = (isStealable == 1)
        elseif mode == "SHAMAN" or mode == "PRIEST" then
            valid = (debuffType == "Magic")
        end
        if valid then
            table.insert(results, name .. MNBP_AuraTimeText(expirationTime))
        end
        i = i + 1
    end
    return results
end

function MNBP_UpdateUtilityMonitor()
    -- Preview owns these frames while active. The normal 0.5s aura scanner must
    -- not hide them just because the real target/focus currently has no buff.
    if MNBP_Preview and (MNBP_PreviewMode == "all" or MNBP_PreviewMode == "priest" or MNBP_PreviewMode == "shaman") then
        local previewTitle = "Spellsteal"
        if MNBP_PreviewMode == "priest" then
            previewTitle = "Dispel"
        elseif MNBP_PreviewMode == "shaman" then
            previewTitle = "Purgeable"
        else
            local _, previewClass = UnitClass("player")
            if previewClass == "SHAMAN" then previewTitle = "Purgeable" end
            if previewClass == "PRIEST" then previewTitle = "Dispel" end
        end
        if MNSpellSteal_Frame then
            if MNSpellSteal_FrameTitleText then MNSpellSteal_FrameTitleText:SetText(previewTitle) end
            if MNSpellSteal_FrameBuffText then MNSpellSteal_FrameBuffText:SetText("Preview Buff  15s") end
            MNSpellSteal_Frame:Show()
        end
        if MNBPSpellStealFocusFrame then
            MNBPSpellStealFocusFrame.titleText:SetText("Focus " .. previewTitle)
            MNBPSpellStealFocusFrame.buffText:SetText("Preview Buff  15s")
            MNBPSpellStealFocusFrame:Show()
        end
        return
    end

    if not MageNugz or MageNugz.ssMonitorToggle ~= true then
        if MNSpellSteal_Frame then MNSpellSteal_Frame:Hide() end
        if MNBPSpellStealFocusFrame then MNBPSpellStealFocusFrame:Hide() end
        return
    end

    local _, classToken = UnitClass("player")
    local mode = classToken
    if mode ~= "MAGE" and mode ~= "SHAMAN" and mode ~= "PRIEST" then
        if MNSpellSteal_Frame then MNSpellSteal_Frame:Hide() end
        if MNBPSpellStealFocusFrame then MNBPSpellStealFocusFrame:Hide() end
        return
    end

    local title
    if mode == "MAGE" then
        title = "Spellsteal"
    elseif mode == "SHAMAN" then
        title = "Purgeable"
    else
        title = "Dispel"
    end

    local targetBuffs = MNBP_ScanUtilityUnit("target", mode)
    if MNSpellSteal_FrameTitleText then
        MNSpellSteal_FrameTitleText:SetText(title)
    end
    if #targetBuffs > 0 then
        MNSpellSteal_FrameBuffText:SetText(table.concat(targetBuffs, "\n"))
        MNSpellSteal_Frame:Show()
    else
        MNSpellSteal_Frame:Hide()
    end

    if not MNBPSpellStealFocusFrame then
        return
    end
    local focusSetting = "bpMageFocusUtilityEnabled"
    if mode == "PRIEST" then
        focusSetting = "bpPriestFocusUtilityEnabled"
    elseif mode == "SHAMAN" then
        focusSetting = "bpShamanFocusUtilityEnabled"
    end
    if MageNugz[focusSetting] == false then
        MNBPSpellStealFocusFrame:Hide()
        return
    end
    local focusBuffs = MNBP_ScanUtilityUnit("focus", mode)
    if #focusBuffs > 0 then
        MNBPSpellStealFocusFrame.titleText:SetText("Focus " .. title)
        MNBPSpellStealFocusFrame.buffText:SetText(table.concat(focusBuffs, "\n"))
        MNBPSpellStealFocusFrame:Show()
    else
        MNBPSpellStealFocusFrame:Hide()
    end
end

local function MNBP_UpdateStatVisibility()
    if not MageNugz or not MageNugSP_Frame then
        return
    end
    if MageNugz.spMonitorToggle ~= true then
        MageNugSP_Frame:Hide()
        return
    end
    if MageNugz.bpStatCombatOnly and not UnitAffectingCombat("player") and not (MNBP_Preview and MNBP_PreviewMode == "all") then
        MageNugSP_Frame:Hide()
    else
        MageNugSP_Frame:Show()
    end
end

function MNBP_PlayProcSound(kind)
    if not MageNugz then
        return
    end
    local info = PROC_SOUND_DEFAULTS[kind]
    if info and MageNugz[info.toggle] == true then
        PlaySoundFile("Interface\\AddOns\\MageNuggets\\Sounds\\" .. info.file)
        return
    end
    if MageNugz.procSoundToggle == true and MageNugz.procSound then
        PlaySoundFile("Interface\\AddOns\\MageNuggets\\Sounds\\" .. MageNugz.procSound)
    end
end

function MNBP_PlayPolyBreakSound()
    if MageNugz and MageNugz.bpPolyBreakSound == true then
        PlaySoundFile("Interface\\AddOns\\MageNuggets\\Sounds\\sheep.mp3")
    end
end

local CC_SPELLS = {
    [9484] = { name = "Shackle", duration = 30, icon = "Interface\\Icons\\Spell_Nature_Slow", setting = "bpPriestShackleEnabled" },
    [9485] = { name = "Shackle", duration = 40, icon = "Interface\\Icons\\Spell_Nature_Slow", setting = "bpPriestShackleEnabled" },
    [10955] = { name = "Shackle", duration = 50, icon = "Interface\\Icons\\Spell_Nature_Slow", setting = "bpPriestShackleEnabled" },
    [2637] = { name = "Hibernate", duration = 20, icon = "Interface\\Icons\\Spell_Nature_Sleep", setting = "bpDruidHibernateEnabled" },
    [18657] = { name = "Hibernate", duration = 30, icon = "Interface\\Icons\\Spell_Nature_Sleep", setting = "bpDruidHibernateEnabled" },
    [18658] = { name = "Hibernate", duration = 40, icon = "Interface\\Icons\\Spell_Nature_Sleep", setting = "bpDruidHibernateEnabled" },
    [51514] = { name = "Hex", duration = 30, icon = "Interface\\Icons\\Spell_Shaman_Hex", setting = "bpShamanHexEnabled" },
}

local POLY_SPELLS = {
    [118] = true, [12824] = true, [12825] = true, [12826] = true,
    [28272] = true, [28271] = true, [61305] = true, [61721] = true, [61780] = true,
}

local function MNBP_TryAuraDuration(destName, spellId, fallback)
    if destName and UnitExists("target") and UnitName("target") == destName then
        local spellName = GetSpellInfo(spellId)
        if spellName then
            local _, _, _, _, _, duration, expirationTime = UnitDebuff("target", spellName)
            if expirationTime and expirationTime > GetTime() then
                return expirationTime - GetTime()
            elseif duration and duration > 0 then
                return duration
            end
        end
    end
    return fallback
end

local function MNBP_HandleCombatLog(...)
    local _, eventType, _, sourceName, _, _, destName = select(1, ...)
    local spellId = select(9, ...)
    if not spellId then
        return
    end

    if eventType == "SPELL_AURA_APPLIED" or eventType == "SPELL_AURA_REFRESH" then
        if sourceName == UnitName("player") then
            local cc = CC_SPELLS[spellId]
            if cc and MageNugz and MageNugz.polyToggle == true and MageNugz[cc.setting] ~= false then
                local duration = MNBP_TryAuraDuration(destName, spellId, cc.duration)
                if MNBP_CoreSetCCMonitor then
                    MNBP_CoreSetCCMonitor(cc.name, destName, duration, cc.icon)
                end
            end
        end

        if destName == UnitName("player") and sourceName ~= UnitName("player") then
            if spellId == 10060 then
                -- Original WotLK core already handles Power Infusion received + thank-you.
            elseif spellId == 33206 and MageNugz and MageNugz.consoleTextEnabled == true then
                DEFAULT_CHAT_FRAME:AddMessage("|cff0000FFPain Suppression By:|cffFFFFFF " .. tostring(sourceName))
            elseif spellId == 47788 and MageNugz and MageNugz.consoleTextEnabled == true then
                DEFAULT_CHAT_FRAME:AddMessage("|cff0000FFGuardian Spirit By:|cffFFFFFF " .. tostring(sourceName))
            end
        end
    elseif eventType == "SPELL_AURA_REMOVED" or eventType == "SPELL_AURA_BROKEN" or eventType == "SPELL_AURA_BROKEN_SPELL" then
        if sourceName == UnitName("player") and CC_SPELLS[spellId] and MNBP_CoreClearCCMonitor then
            MNBP_CoreClearCCMonitor()
        end
    elseif eventType == "SPELL_DISPEL" and sourceName == UnitName("player") then
        local _, classToken = UnitClass("player")
        local feedbackEnabled = (classToken == "PRIEST" and MageNugz and MageNugz.bpPriestDispelFeedback == true)
            or (classToken == "SHAMAN" and MageNugz and MageNugz.bpShamanPurgeFeedback == true)
        if feedbackEnabled then
            local extraSpellId, extraSpellName = select(12, ...), select(13, ...)
            local removed = nil
            if extraSpellId and GetSpellLink then removed = GetSpellLink(extraSpellId) end
            if not removed or removed == "" then removed = extraSpellName or "buff" end
            local verb = classToken == "SHAMAN" and "Purged" or "Dispelled"
            local targetName = destName or "target"
            if MageNugz.consoleTextEnabled == true and DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("|cffFFFFFF" .. verb .. " " .. tostring(removed) .. " from " .. tostring(targetName))
            end
            if GetCVar and GetCVar("enableCombatText") == "1" and CombatText_AddMessage then
                CombatText_AddMessage(verb .. ": " .. tostring(removed), CombatText_StandardScroll, 0.10, 0.65, 1, "sticky", nil)
            end
        end
    elseif eventType == "SPELL_CAST_SUCCESS" and sourceName == UnitName("player") and destName and destName ~= UnitName("player") then
        if spellId == 10060 and MageNugz.bpPriestNotifyPowerInfusion ~= false then
            local text = MNBP_Trim(MageNugz.bpPriestPowerInfusionText)
            if text ~= "" then SendChatMessage(text, "WHISPER", nil, destName) end
        elseif spellId == 33206 and MageNugz.bpPriestNotifyPainSuppression ~= false then
            local text = MNBP_Trim(MageNugz.bpPriestPainSuppressionText)
            if text ~= "" then SendChatMessage(text, "WHISPER", nil, destName) end
        elseif spellId == 47788 and MageNugz.bpPriestNotifyGuardianSpirit ~= false then
            local text = MNBP_Trim(MageNugz.bpPriestGuardianSpiritText)
            if text ~= "" then SendChatMessage(text, "WHISPER", nil, destName) end
        end
    end
end

function MNBP_IsPreviewActive()
    return MNBP_Preview == true
end

local function MNBP_StartPreview(mode, persistent)
    MNBP_Preview = true
    MNBP_PreviewMode = mode
    MNBP_PreviewPersistent = persistent and true or false
    MNBP_PreviewUntil = MNBP_PreviewPersistent and 0 or (GetTime() + 20)
    if MNProfiles_ApplyFrameInteraction then MNProfiles_ApplyFrameInteraction(true) end
    if MNBPOptionsLayoutModeStatus then MNBPOptionsLayoutModeStatus:SetText(persistent and "Layout mode: active" or "Preview: active") end
end

local function MNBP_HidePreviewFrames()
    local mode = MNBP_PreviewMode
    MNBP_Preview = false
    MNBP_PreviewMode = nil
    MNBP_PreviewUntil = 0
    MNBP_PreviewPersistent = false
    if MNProfiles_ApplyFrameInteraction then MNProfiles_ApplyFrameInteraction(false) end
    if MNBPOptionsLayoutModeStatus then MNBPOptionsLayoutModeStatus:SetText("Layout mode: inactive") end

    if mode == "cooldowns" then
        if MNBPCooldownFrame then MNBPCooldownFrame:Hide() end
        MNBP_UpdateCooldownMonitor()
        return
    elseif mode == "druid" then
        if MNBPDruidBalanceFrame then MNBPDruidBalanceFrame:Hide() end
        if MNBP_CoreClearCCMonitor then MNBP_CoreClearCCMonitor() end
        MNBP_UpdateDruidBalance()
        return
    end

    if (mode == "priest" or mode == "shaman") and MNBP_CoreClearCCMonitor then
        MNBP_CoreClearCCMonitor()
    end

    local frames = {
        MageNugPolyFrame,
        MageNugImpactProcFrame,
        MageNugBFProcFrame,
        MageNugProcFrame,
        MageNugMBProcFrame,
        MageNugFoFProcFrame,
        MageNugAB_Frame,
        MageNugScorch_Frame,
        MageNugClearcast_Frame,
        MageNugSmallLB_Frame,
        MageNugLBTemplate_Anchor,
        MageNugMI_Frame,
        MageNugWE_Frame,
        MNSpellSteal_Frame,
        MNBPSpellStealFocusFrame,
        MNBPCooldownFrame,
        MNBPManaGemFrame,
        MNBPDruidBalanceFrame,
    }
    for _, frame in ipairs(frames) do
        if frame then frame:Hide() end
    end
    MNBP_UpdateStatVisibility()
    MNBP_UpdateCooldownMonitor()
    MNBP_UpdateManaGem()
    MNBP_UpdateUtilityMonitor()
    MNBP_UpdateDruidBalance()
end

function MNBP_ShowAdditionalPreviewFrames()
    if not MNBP_Preview then
        MNBP_StartPreview("all", false)
    end
    MNBP_UpdateUtilityMonitor()
    MNBP_UpdateCooldownMonitor()
    MNBP_UpdateManaGem()
    MNBP_UpdateStatVisibility()
    MNBP_UpdateDruidBalance()
end

local function MNBP_ShowPreviewFrames(persistent)
    MNBP_StartPreview("all", persistent)
    if ShowConfigFrames then
        ShowConfigFrames()
    else
        MNBP_ShowAdditionalPreviewFrames()
    end
end

function MNBP_EnableLayoutMode()
    MNBP_HidePreviewFrames()
    MNBP_ShowPreviewFrames(true)
end

function MNBP_DisableLayoutMode()
    MNBP_HidePreviewFrames()
end

local function MNBP_ShowCooldownPreview(persistent)
    MNBP_StartPreview("cooldowns", persistent)
    MNBP_UpdateCooldownMonitor()
end

local function MNBP_ShowDruidPreview(persistent)
    MNBP_HidePreviewFrames()
    MNBP_StartPreview("druid", persistent)
    MNBP_UpdateDruidBalance()
    if MNBP_CoreSetCCMonitor then
        MNBP_CoreSetCCMonitor("Hibernate", "Preview Target", 20, "Interface\\Icons\\Spell_Nature_Sleep")
    end
end

local function MNBP_RefreshClassCCPreview(mode)
    if not MNBP_CoreSetCCMonitor then return end
    if mode == "priest" then
        MNBP_CoreSetCCMonitor("Shackle", "Preview Target", 20, "Interface\\Icons\\Spell_Nature_Slow")
    elseif mode == "shaman" then
        MNBP_CoreSetCCMonitor("Hex", "Preview Target", 20, "Interface\\Icons\\Spell_Shaman_Hex")
    elseif mode == "druid" then
        MNBP_CoreSetCCMonitor("Hibernate", "Preview Target", 20, "Interface\\Icons\\Spell_Nature_Sleep")
    end
end

local function MNBP_ShowPriestPreview(persistent)
    MNBP_HidePreviewFrames()
    MNBP_StartPreview("priest", persistent)
    MNBP_UpdateUtilityMonitor()
    MNBP_RefreshClassCCPreview("priest")
end

local function MNBP_ShowShamanPreview(persistent)
    MNBP_HidePreviewFrames()
    MNBP_StartPreview("shaman", persistent)
    MNBP_UpdateUtilityMonitor()
    MNBP_RefreshClassCCPreview("shaman")
end

local function MNBP_ShowMageSpecPreview(spec)
    MNBP_HidePreviewFrames()
    MNBP_StartPreview("spec_" .. spec, false)
    if MNBP_CoreShowMageSpecPreview then
        MNBP_CoreShowMageSpecPreview(spec)
    end
    MNBP_UpdateCooldownMonitor()
end

local function MNBP_GetContent(parent)
    return parent and parent.MNBPContent or parent
end

local function MNBP_UpdateScrollBarVisibility(scroll, yRange)
    if not scroll or not scroll.GetName then return end
    local bar = _G[scroll:GetName() .. "ScrollBar"]
    if not bar then return end
    local range = tonumber(yRange)
    if range == nil and scroll.GetVerticalScrollRange then
        range = scroll:GetVerticalScrollRange()
    end
    if (range or 0) > 1 then
        bar:Show()
    else
        bar:Hide()
    end
end

local function MNBP_CreateScrollableContent(panel, contentName, contentHeight)
    local scroll = CreateFrame("ScrollFrame", contentName .. "ScrollFrame", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, 4)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local range = self:GetVerticalScrollRange() or 0
        local nextValue = current - (delta * 28)
        if nextValue < 0 then nextValue = 0 end
        if nextValue > range then nextValue = range end
        self:SetVerticalScroll(nextValue)
    end)
    if scroll.HookScript then
        scroll:HookScript("OnScrollRangeChanged", function(self, xRange, yRange)
            MNBP_UpdateScrollBarVisibility(self, yRange)
        end)
    end

    local content = CreateFrame("Frame", contentName, scroll)
    content:SetHeight(contentHeight or 520)
    content:SetWidth(420)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, width, height)
        local newWidth = math.max(320, (tonumber(width) or 420) - 4)
        content:SetWidth(newWidth)
        MNBP_UpdateScrollBarVisibility(self)
    end)

    panel.MNBPScrollFrame = scroll
    panel.MNBPContent = content
    return content
end

local function MNBP_WrapLegacyPanel(category, content, contentHeight)
    if not category or not content or content.MNBPLegacyScrollable then return end

    local scrollName = (content.GetName and content:GetName() or "MNBPLegacy") .. "ScrollFrame"
    local scroll = CreateFrame("ScrollFrame", scrollName, category, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", category, "TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", category, "BOTTOMRIGHT", -28, 4)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local range = self:GetVerticalScrollRange() or 0
        local nextValue = current - (delta * 28)
        if nextValue < 0 then nextValue = 0 end
        if nextValue > range then nextValue = range end
        self:SetVerticalScroll(nextValue)
    end)
    if scroll.HookScript then
        scroll:HookScript("OnScrollRangeChanged", function(self, xRange, yRange)
            MNBP_UpdateScrollBarVisibility(self, yRange)
        end)
    end

    content:ClearAllPoints()
    content:SetParent(scroll)
    content:SetPoint("TOPLEFT", scroll, "TOPLEFT", 0, 0)
    content:SetHeight(contentHeight or 520)
    content:SetWidth(420)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, width, height)
        content:SetWidth(math.max(320, (tonumber(width) or 420) - 4))
        MNBP_UpdateScrollBarVisibility(self)
    end)

    content.MNBPLegacyScrollable = true
    content.MNBPScrollFrame = scroll
end

local function MNBP_SetupLegacyScrolling()
    -- Long 1.86 pages were authored for a fixed-size options canvas. Wrap the
    -- existing inner frames instead of changing every original control anchor.
    MNBP_WrapLegacyPanel(msgOptions, MageNugMsgOptionFrame, 690)
    MNBP_WrapLegacyPanel(mageOptions, MageNugOptionsFrame, 500)
    MNBP_WrapLegacyPanel(statmonOptions, MageNugStatMonOptionFrame, 500)
    MNBP_WrapLegacyPanel(mnOptions, MageNugOption2Frame, 560)

    -- Sounds is short enough to remain fixed; clipping it in a scroll frame only
    -- adds unnecessary chrome at common resolutions.
end

local function MNBP_CreatePreviewButton(parent, name, textValue, width, x, y, onClick)
    local anchorParent = MNBP_GetContent(parent)
    local button = _G[name] or CreateFrame("Button", name, anchorParent, "UIPanelButtonTemplate")
    if button:GetParent() ~= anchorParent then button:SetParent(anchorParent) end
    button:SetWidth(width)
    button:SetHeight(22)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", anchorParent, "TOPLEFT", x, y)
    button:SetText(textValue)
    button:SetScript("OnClick", onClick)
    return button
end

local function MNBP_AttachLegacyPreviewControls()
    if not MageNugOptionsFrameButton1 or not MageNugOptionsFrame then return end
    MageNugOptionsFrameButton1:SetWidth(100)
    MageNugOptionsFrameButton1:ClearAllPoints()
    MageNugOptionsFrameButton1:SetPoint("TOPLEFT", MageNugOptionsFrame, "TOPLEFT", 20, -405)
    MageNugOptionsFrameButton1:SetText("Preview 20s")
    MageNugOptionsFrameButton1:SetScript("OnClick", function() MNBP_ShowPreviewFrames(false) end)
    MNBP_CreatePreviewButton(MageNugOptionsFrame, "MNBPLegacyPersistentPreviewButton", "Persistent Preview", 120, 130, -405, function() MNBP_ShowPreviewFrames(true) end)
    MNBP_CreatePreviewButton(MageNugOptionsFrame, "MNBPLegacyDisablePreviewButton", "Disable Preview", 105, 260, -405, MNBP_HidePreviewFrames)
    MNBP_CreatePreviewButton(MageNugOptionsFrame, "MNBPFirePreviewButton", "Preview Fire", 100, 20, -435, function() MNBP_ShowMageSpecPreview("fire") end)
    MNBP_CreatePreviewButton(MageNugOptionsFrame, "MNBPFrostPreviewButton", "Preview Frost", 105, 130, -435, function() MNBP_ShowMageSpecPreview("frost") end)
    MNBP_CreatePreviewButton(MageNugOptionsFrame, "MNBPArcanePreviewButton", "Preview Arcane", 100, 245, -435, function() MNBP_ShowMageSpecPreview("arcane") end)
end

local function MNBP_CreateCheckbox(parent, name, label, x, y, getter, setter, tooltip)
    local anchorParent = MNBP_GetContent(parent)
    local check = CreateFrame("CheckButton", name, anchorParent, "OptionsCheckButtonTemplate")
    check:SetPoint("TOPLEFT", anchorParent, "TOPLEFT", x, y)
    local text = _G[name .. "Text"]
    if text then text:SetText(label) end
    check:SetScript("OnClick", function(self)
        setter(self:GetChecked() == 1)
        MNBP_ApplyProfile()
    end)
    if tooltip then
        check:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label)
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        check:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    check.MNBPGetter = getter
    return check
end

local function MNBP_CreateEditBox(parent, name, label, x, y, width, settingKey)
    local anchorParent = MNBP_GetContent(parent)
    local title = anchorParent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", anchorParent, "TOPLEFT", x, y)
    title:SetText(label)
    local edit = CreateFrame("EditBox", name, anchorParent, "InputBoxTemplate")
    edit:SetWidth(width or 250)
    edit:SetHeight(20)
    edit:SetAutoFocus(false)
    edit:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 5, -4)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEnterPressed", function(self)
        MageNugz[settingKey] = self:GetText()
        self:ClearFocus()
    end)
    edit:SetScript("OnEditFocusLost", function(self)
        if MageNugz then MageNugz[settingKey] = self:GetText() end
    end)
    edit.MNBPSettingKey = settingKey
    return edit
end

local function MNBP_CreatePanel(frameName, tabName, titleText, descriptionText, contentHeight)
    local panel = CreateFrame("Frame", frameName)
    panel.name = tabName
    panel.parent = "Mage Nuggets"
    InterfaceOptions_AddCategory(panel)
    panel.checks = {}
    panel.edits = {}

    local content = MNBP_CreateScrollableContent(panel, frameName .. "Content", contentHeight or 420)

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(titleText)

    local desc = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -7)
    desc:SetWidth(360)
    desc:SetJustifyH("LEFT")
    desc:SetText(descriptionText)

    panel:SetScript("OnShow", function() MNBP_ApplyProfile() end)
    table.insert(MNBP_ClassPanels, panel)
    return panel
end

local function MNBP_AddKeyCheck(panel, name, label, x, y, key, tooltip)
    local c = MNBP_CreateCheckbox(panel, name, label, x, y,
        function() return MageNugz and MageNugz[key] ~= false end,
        function(value) MageNugz[key] = value end,
        tooltip)
    table.insert(panel.checks, c)
    return c
end

local function MNBP_SetAllMessageToggles(enabled)
    if not MageNugz then return end
    local keys = {
        "slowfallMsg1Toggle", "slowfallMsg2Toggle", "slowfallMsg3Toggle",
        "focusMagicNotify1Toggle", "focusMagicNotify2Toggle", "focusMagicNotify3Toggle",
        "focusMagicThanks1Toggle", "focusMagicThanks2Toggle",
        "innervateThanks1Toggle", "innervateThanks2Toggle",
        "powerInfusionThanks1Toggle",
    }
    for _, key in ipairs(keys) do MageNugz[key] = enabled and true or false end
    if MNThankYouMessagesRefreshUI then MNThankYouMessagesRefreshUI() end
end

local function MNBP_AddOptionsConvenience()
    if not MageNugOption2Frame or MNBPOptionsResetPositions then return end

    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsResetPositions", "Reset Positions", 120, 20, -260, function()
        if MNProfiles_ResetPositions then MNProfiles_ResetPositions() end
    end)
    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsRescueFrames", "Rescue Frames", 120, 150, -260, function()
        if MNProfiles_RescueOffScreenFrames then MNProfiles_RescueOffScreenFrames() end
    end)
    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsLayoutMode", "Layout Mode", 120, 20, -292, function()
        MNBP_EnableLayoutMode()
    end)
    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsDisablePreview", "Disable Preview", 120, 150, -292, function()
        MNBP_DisableLayoutMode()
    end)
    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsEnableMessages", "Enable Messages", 120, 20, -324, function() MNBP_SetAllMessageToggles(true) end)
    MNBP_CreatePreviewButton(MageNugOption2Frame, "MNBPOptionsDisableMessages", "Disable Messages", 120, 150, -324, function() MNBP_SetAllMessageToggles(false) end)

    local content = MNBP_GetContent(MageNugOption2Frame)
    local status = content:CreateFontString("MNBPOptionsLayoutModeStatus", "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", content, "TOPLEFT", 20, -360)
    status:SetWidth(350)
    status:SetJustifyH("LEFT")
    status:SetText("Layout mode: inactive")

    local hint = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", content, "TOPLEFT", 20, -378)
    hint:SetWidth(350)
    hint:SetJustifyH("LEFT")
    hint:SetText("Layout Mode keeps monitor previews visible and temporarily overrides Lock Frames / Click Through while you arrange them.")

    MNBP_CreateCheckbox(MageNugOption2Frame, "MNBPOptionsClampFramesCheck", "Keep movable frames inside the screen", 20, -430,
        function() return MageNugz and MageNugz.bpClampFramesToScreen == true end,
        function(value) MageNugz.bpClampFramesToScreen = value end,
        "Uses WoW's frame clamping for every Mage Nuggets movable frame. Disabled by default so existing layouts are not changed unless you opt in.")
    MNBP_CreateCheckbox(MageNugOption2Frame, "MNBPOptionsSnapGridCheck", "Snap moved frames to a 10px grid", 20, -460,
        function() return MageNugz and MageNugz.bpSnapFramesToGrid == true end,
        function(value) MageNugz.bpSnapFramesToGrid = value end,
        "When enabled, a frame snaps to 10-pixel X/Y coordinates when you finish dragging it. Existing saved positions are left untouched until that frame is moved.")
end

local function MNBP_CreateClassPanels()
    if MNBP_PanelsReady then return end

    -- Mage ---------------------------------------------------------------
    local magePanel = MNBP_CreatePanel(
        "MNBPMagePanel", "Mage 2", "Mage 2 - Additional WotLK Features",
        "Additional Mage features adapted for WotLK 3.3.5a while preserving the original Mage 1 page and its 1.86 behavior.", 430
    )

    local mageContent = MNBP_GetContent(magePanel)

    -- Treat Mage 2 as two real columns instead of sharing the first row with a
    -- heading. This keeps long left-column labels from colliding with the proc
    -- sound section at narrow Interface Options widths / larger UI scales.
    local utilityTitle = mageContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    utilityTitle:SetPoint("TOPLEFT", mageContent, "TOPLEFT", 16, -82)
    utilityTitle:SetText("Mage utilities")

    local soundTitle = mageContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    soundTitle:SetPoint("TOPLEFT", mageContent, "TOPLEFT", 250, -82)
    soundTitle:SetText("Dedicated proc sounds")

    MNBP_AddKeyCheck(magePanel, "MNBPStatCombatOnlyCheck", "Stat Monitor: only in combat", 16, -106, "bpStatCombatOnly", "Keeps the original WotLK stat calculations; this only changes visibility.")
    MNBP_AddKeyCheck(magePanel, "MNBPMageArmorCheck", "Mage Armor warning", 16, -138, "mageArmorToggle", "Warn when entering combat without a WotLK mage armor buff.")
    MNBP_AddKeyCheck(magePanel, "MNBPMageFocusUtilityCheck", "Focus Spellsteal monitor", 16, -170, "bpMageFocusUtilityEnabled", "Adds a focus-unit Spellsteal monitor alongside the original target monitor.")
    MNBP_AddKeyCheck(magePanel, "MNBPManaGemCheck", "Mana Sapphire monitor", 16, -202, "bpManaGemEnabled", "Tracks WotLK Mana Sapphire item 33312 and its item cooldown.")
    MNBP_AddKeyCheck(magePanel, "MNBPManaGemCombatCheck", "Mana Sapphire: only in combat", 40, -234, "bpManaGemCombatOnly", nil)
    MNBP_AddKeyCheck(magePanel, "MNBPPolyBreakSoundCheck", "Polymorph break sound", 16, -266, "bpPolyBreakSound", "Uses the later Mage Nuggets sheep sound only for WotLK Polymorph variants.")

    local soundChecks = {
        { "MNBPHotStreakSoundCheck", "Hot Streak", "bpHotStreakSound", -106 },
        { "MNBPImpactSoundCheck", "Impact", "bpImpactSound", -138 },
        { "MNBPFoFSoundCheck", "Fingers of Frost", "bpFoFSound", -170 },
        { "MNBPBrainFreezeSoundCheck", "Brain Freeze", "bpBrainFreezeSound", -202 },
        { "MNBPMissileSoundCheck", "Missile Barrage", "bpMissileBarrageSound", -234 },
    }
    for _, info in ipairs(soundChecks) do
        MNBP_AddKeyCheck(magePanel, info[1], info[2], 250, info[4], info[3], "If disabled, the original generic Proc Sound remains the fallback.")
    end

    MNBP_CreatePreviewButton(magePanel, "MNBPMageTempPreviewButton", "Preview 20s", 105, 16, -326, function() MNBP_ShowPreviewFrames(false) end)
    MNBP_CreatePreviewButton(magePanel, "MNBPMagePersistentPreviewButton", "Persistent Preview", 125, 131, -326, function() MNBP_ShowPreviewFrames(true) end)
    MNBP_CreatePreviewButton(magePanel, "MNBPMageDisablePreviewButton", "Disable Preview", 110, 266, -326, MNBP_HidePreviewFrames)

    -- Mage Cooldowns -----------------------------------------------------
    local cdPanel = MNBP_CreatePanel(
        "MNBPCooldownOptionsPanel", "Mage Cooldowns", "WotLK Mage Cooldown Monitor",
        "Shows up to six currently cooling-down learned WotLK mage abilities. It reads GetSpellCooldown() directly; no Cataclysm/Retail hard-coded timings are used.", 760
    )

    local function addCDCheck(name, label, x, y, getter, setter)
        local c = MNBP_CreateCheckbox(cdPanel, name, label, x, y, getter, setter)
        table.insert(cdPanel.checks, c)
        return c
    end
    addCDCheck("MNBPCDEnableCheck", "Enable Cooldown Monitor", 16, -78,
        function() return MageNugz and MageNugz.bpCooldownEnabled ~= false end,
        function(v) MageNugz.bpCooldownEnabled = v end)
    addCDCheck("MNBPCDCombatCheck", "Only show in combat", 215, -78,
        function() return MageNugz and MageNugz.bpCooldownCombatOnly == true end,
        function(v) MageNugz.bpCooldownCombatOnly = v end)

    cdPanel.spellChecks = {}
    for i, spell in ipairs(COOLDOWN_SPELLS) do
        local col = ((i - 1) % 2)
        local row = math.floor((i - 1) / 2)
        local x = 16 + (col * 190)
        local y = -120 - (row * 30)
        local name = "MNBPCDSpellCheck" .. i
        local spellKey = spell.key
        local spellLabel = spell.label
        local c = MNBP_CreateCheckbox(cdPanel, name, spellLabel, x, y,
            function() return MageNugz and MageNugz.bpCooldownSpells and MageNugz.bpCooldownSpells[spellKey] ~= false end,
            function(v) MageNugz.bpCooldownSpells[spellKey] = v end)
        table.insert(cdPanel.spellChecks, c)
    end

    local cdContent = MNBP_GetContent(cdPanel)

    local presetTitle = cdContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    presetTitle:SetPoint("TOPLEFT", cdContent, "TOPLEFT", 16, -430)
    presetTitle:SetText("Quick presets")
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPresetAll", "All", 62, 16, -452, function() MNBP_SetCooldownPreset("all") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPresetArcane", "Arcane", 68, 84, -452, function() MNBP_SetCooldownPreset("arcane") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPresetFire", "Fire", 62, 158, -452, function() MNBP_SetCooldownPreset("fire") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPresetFrost", "Frost", 62, 226, -452, function() MNBP_SetCooldownPreset("frost") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPresetNone", "None", 62, 294, -452, function() MNBP_SetCooldownPreset("none") end)

    local sortTitle = cdContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    sortTitle:SetPoint("TOPLEFT", cdContent, "TOPLEFT", 16, -492)
    sortTitle:SetText("Sort active cooldowns")
    local sortState = cdContent:CreateFontString("MNBPCDSortModeText", "ARTWORK", "GameFontHighlightSmall")
    sortState:SetPoint("LEFT", sortTitle, "RIGHT", 10, 0)
    sortState:SetText("Current: Soonest first")
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDSortSoonest", "Soonest", 100, 16, -515, function() MNBP_SetCooldownSort("soonest") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDSortLongest", "Longest", 100, 126, -515, function() MNBP_SetCooldownSort("longest") end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDSortName", "A-Z", 100, 236, -515, function() MNBP_SetCooldownSort("name") end)

    local scaleLabel = cdContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    scaleLabel:SetPoint("TOPLEFT", cdContent, "TOPLEFT", 16, -560)
    scaleLabel:SetText("Cooldown Monitor Scale")
    local slider = CreateFrame("Slider", "MNBPCooldownScaleSlider", cdContent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", scaleLabel, "BOTTOMLEFT", 3, -16)
    slider:SetWidth(220)
    slider:SetMinMaxValues(0.7, 1.5)
    slider:SetValueStep(0.1)
    _G[slider:GetName() .. "Low"]:SetText("0.7")
    _G[slider:GetName() .. "High"]:SetText("1.5")
    _G[slider:GetName() .. "Text"]:SetText("")
    slider:SetScript("OnValueChanged", function(self)
        if MageNugz then
            MageNugz.bpCooldownScale = math.floor((self:GetValue() * 10) + 0.5) / 10
            if MNBPCooldownFrame then MNBPCooldownFrame:SetScale(MageNugz.bpCooldownScale) end
        end
    end)

    addCDCheck("MNBPCDResizeCheck", "Enable bottom-right resize handle", 16, -620,
        function() return MageNugz and MageNugz.bpCooldownResizeEnabled == true end,
        function(v) MageNugz.bpCooldownResizeEnabled = v end)

    MNBP_CreatePreviewButton(cdPanel, "MNBPCDTempPreviewButton", "Preview 20s", 105, 16, -672, function() MNBP_ShowCooldownPreview(false) end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDPersistentPreviewButton", "Persistent Preview", 125, 131, -672, function() MNBP_ShowCooldownPreview(true) end)
    MNBP_CreatePreviewButton(cdPanel, "MNBPCDDisablePreviewButton", "Disable Preview", 110, 266, -672, MNBP_HidePreviewFrames)

    -- Priest -------------------------------------------------------------
    local priestPanel = MNBP_CreatePanel(
        "MNBPPriestPanel", "Priest", "Priest - WotLK Utilities",
        "Priest utilities for WotLK: Dispel focus monitoring, Shackle tracking, external-buff notifications, and optional successful-dispel feedback.", 620
    )
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestFocusUtilityCheck", "Focus Dispel monitor", 16, -76, "bpPriestFocusUtilityEnabled", "Shows Magic buffs on your hostile focus that can be removed with Dispel Magic.")
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestShackleCheck", "Shackle Undead CC monitor", 16, -106, "bpPriestShackleEnabled", "Uses the existing CC monitor for WotLK Shackle Undead ranks.")
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestDispelFeedbackCheck", "Successful Dispel feedback", 16, -136, "bpPriestDispelFeedback", "When enabled, successful Dispel Magic removals use the existing Mage Nuggets console/combat-text settings to report the removed buff.")

    local priestContent = MNBP_GetContent(priestPanel)
    local priestTitle = priestContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    priestTitle:SetPoint("TOPLEFT", priestContent, "TOPLEFT", 16, -180)
    priestTitle:SetText("External-buff notify whispers")
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestPICheck", "Power Infusion", 16, -205, "bpPriestNotifyPowerInfusion", nil)
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestPSCheck", "Pain Suppression", 16, -235, "bpPriestNotifyPainSuppression", nil)
    MNBP_AddKeyCheck(priestPanel, "MNBPPriestGSCheck", "Guardian Spirit", 16, -265, "bpPriestNotifyGuardianSpirit", nil)

    priestPanel.edits = {
        MNBP_CreateEditBox(priestPanel, "MNBPPriestPIEdit", "Power Infusion message", 16, -310, 330, "bpPriestPowerInfusionText"),
        MNBP_CreateEditBox(priestPanel, "MNBPPriestPSEdit", "Pain Suppression message", 16, -380, 330, "bpPriestPainSuppressionText"),
        MNBP_CreateEditBox(priestPanel, "MNBPPriestGSEdit", "Guardian Spirit message", 16, -450, 330, "bpPriestGuardianSpiritText"),
    }

    MNBP_CreatePreviewButton(priestPanel, "MNBPPriestTempPreviewButton", "Preview 20s", 105, 16, -545, function() MNBP_ShowPriestPreview(false) end)
    MNBP_CreatePreviewButton(priestPanel, "MNBPPriestPersistentPreviewButton", "Persistent Preview", 125, 131, -545, function() MNBP_ShowPriestPreview(true) end)
    MNBP_CreatePreviewButton(priestPanel, "MNBPPriestDisablePreviewButton", "Disable Preview", 110, 266, -545, MNBP_HidePreviewFrames)

    -- Shaman -------------------------------------------------------------
    local shamanPanel = MNBP_CreatePanel(
        "MNBPShamanPanel", "Shaman", "Shaman - WotLK Utilities",
        "Shaman utilities for WotLK, including focus Purge monitoring, Hex tracking, and optional successful-Purge feedback.", 330
    )
    MNBP_AddKeyCheck(shamanPanel, "MNBPShamanFocusUtilityCheck", "Focus Purge monitor", 16, -76, "bpShamanFocusUtilityEnabled", "Shows Magic buffs on your hostile focus that are candidates for Purge.")
    MNBP_AddKeyCheck(shamanPanel, "MNBPShamanHexCheck", "Hex CC monitor", 16, -106, "bpShamanHexEnabled", "Uses the existing CC monitor for WotLK Hex.")
    MNBP_AddKeyCheck(shamanPanel, "MNBPShamanPurgeFeedbackCheck", "Successful Purge feedback", 16, -136, "bpShamanPurgeFeedback", "When enabled, successful Purge removals use the existing Mage Nuggets console/combat-text settings to report the removed buff.")

    MNBP_CreatePreviewButton(shamanPanel, "MNBPShamanTempPreviewButton", "Preview 20s", 105, 16, -195, function() MNBP_ShowShamanPreview(false) end)
    MNBP_CreatePreviewButton(shamanPanel, "MNBPShamanPersistentPreviewButton", "Persistent Preview", 125, 131, -195, function() MNBP_ShowShamanPreview(true) end)
    MNBP_CreatePreviewButton(shamanPanel, "MNBPShamanDisablePreviewButton", "Disable Preview", 110, 266, -195, MNBP_HidePreviewFrames)

    -- Druid --------------------------------------------------------------
    local druidPanel = MNBP_CreatePanel(
        "MNBPDruidPanel", "Druid", "Druid - WotLK Balance Utilities",
        "WotLK-native Balance tools: your target's Moonfire/Insect Swarm timers, real spell cooldowns, and Hibernate tracking. No Cataclysm Eclipse, Starsurge, Shooting Stars, or other post-WotLK mechanics are imported.", 565
    )
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidBalanceEnableCheck", "Enable Balance helper", 16, -82, "bpDruidBalanceEnabled", "Shows a compact movable frame for WotLK Balance DoTs and cooldowns.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidBalanceCombatCheck", "Only show Balance helper in combat", 40, -112, "bpDruidBalanceCombatOnly", nil)
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidBalanceMoonkinCheck", "Only show Balance helper in Moonkin Form", 40, -142, "bpDruidBalanceMoonkinOnly", "Optional. The helper can also be used while caster-form questing or healing if this is unchecked.")

    local druidContent = MNBP_GetContent(druidPanel)
    local rowsTitle = druidContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    rowsTitle:SetPoint("TOPLEFT", druidContent, "TOPLEFT", 16, -184)
    rowsTitle:SetText("Balance helper rows")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidMoonfireCheck", "Moonfire target timer", 16, -208, "bpDruidMoonfireEnabled", "Reads the live target debuff expiration time, so WotLK talent/glyph duration changes are respected.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidInsectCheck", "Insect Swarm target timer", 16, -238, "bpDruidInsectSwarmEnabled", "Reads the live target debuff expiration time and only tracks your own application.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidStarfallCheck", "Starfall cooldown", 16, -268, "bpDruidStarfallEnabled", "Uses GetSpellCooldown() on the learned WotLK spell instead of donor hard-coded timings.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidTreantsCheck", "Force of Nature cooldown", 16, -298, "bpDruidForceOfNatureEnabled", "Tracks the learned WotLK Force of Nature spell cooldown.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidInnervateCheck", "Innervate cooldown", 16, -328, "bpDruidInnervateEnabled", "Tracks your learned WotLK Innervate cooldown.")
    MNBP_AddKeyCheck(druidPanel, "MNBPDruidHibernateCheck", "Hibernate CC monitor", 16, -368, "bpDruidHibernateEnabled", "Uses the existing CC monitor for all WotLK Hibernate ranks.")

    local druidScaleLabel = druidContent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    druidScaleLabel:SetPoint("TOPLEFT", druidContent, "TOPLEFT", 16, -410)
    druidScaleLabel:SetText("Balance Helper Scale")
    local druidSlider = CreateFrame("Slider", "MNBPDruidBalanceScaleSlider", druidContent, "OptionsSliderTemplate")
    druidSlider:SetPoint("TOPLEFT", druidScaleLabel, "BOTTOMLEFT", 3, -16)
    druidSlider:SetWidth(220)
    druidSlider:SetMinMaxValues(0.7, 1.5)
    druidSlider:SetValueStep(0.1)
    _G[druidSlider:GetName() .. "Low"]:SetText("0.7")
    _G[druidSlider:GetName() .. "High"]:SetText("1.5")
    _G[druidSlider:GetName() .. "Text"]:SetText("")
    druidSlider:SetScript("OnValueChanged", function(self)
        if MageNugz then
            MageNugz.bpDruidBalanceScale = math.floor((self:GetValue() * 10) + 0.5) / 10
            if MNBPDruidBalanceFrame then MNBPDruidBalanceFrame:SetScale(MageNugz.bpDruidBalanceScale) end
        end
    end)

    MNBP_CreatePreviewButton(druidPanel, "MNBPDruidTempPreviewButton", "Preview 20s", 105, 16, -505, function() MNBP_ShowDruidPreview(false) end)
    MNBP_CreatePreviewButton(druidPanel, "MNBPDruidPersistentPreviewButton", "Persistent Preview", 125, 131, -505, function() MNBP_ShowDruidPreview(true) end)
    MNBP_CreatePreviewButton(druidPanel, "MNBPDruidDisablePreviewButton", "Disable Preview", 110, 266, -505, MNBP_HidePreviewFrames)

    MNBP_AttachLegacyPreviewControls()
    MNBP_AddOptionsConvenience()
    MNBP_SetupLegacyScrolling()
    MNBP_PanelsReady = true
end

function MNBP_ApplyProfile()
    if not MageNugz then return end
    MNBP_EnsureDefaults()

    for _, panel in ipairs(MNBP_ClassPanels) do
        if panel.checks then
            for _, check in ipairs(panel.checks) do
                if check.MNBPGetter then check:SetChecked(check.MNBPGetter() and 1 or 0) end
            end
        end
        if panel.edits then
            for _, edit in ipairs(panel.edits) do
                if edit.MNBPSettingKey then edit:SetText(MageNugz[edit.MNBPSettingKey] or "") end
            end
        end
        if panel.spellChecks then
            for _, check in ipairs(panel.spellChecks) do
                if check.MNBPGetter then check:SetChecked(check.MNBPGetter() and 1 or 0) end
            end
        end
    end
    if MNBPCooldownScaleSlider then
        MNBPCooldownScaleSlider:SetValue(tonumber(MageNugz.bpCooldownScale) or 1)
    end
    if MNBPCDSortModeText then
        MNBPCDSortModeText:SetText("Current: " .. MNBP_CooldownSortLabel())
    end
    if MNBPDruidBalanceScaleSlider then
        MNBPDruidBalanceScaleSlider:SetValue(tonumber(MageNugz.bpDruidBalanceScale) or 1)
    end
    if MNBPOptionsClampFramesCheck then
        MNBPOptionsClampFramesCheck:SetChecked(MageNugz.bpClampFramesToScreen == true and 1 or 0)
    end
    if MNBPOptionsSnapGridCheck then
        MNBPOptionsSnapGridCheck:SetChecked(MageNugz.bpSnapFramesToGrid == true and 1 or 0)
    end
    if MNBPOptionsLayoutModeStatus then
        if MNBP_Preview and MNBP_PreviewPersistent and MNBP_PreviewMode == "all" then
            MNBPOptionsLayoutModeStatus:SetText("Layout mode: active")
        elseif MNBP_Preview then
            MNBPOptionsLayoutModeStatus:SetText("Preview: active")
        else
            MNBPOptionsLayoutModeStatus:SetText("Layout mode: inactive")
        end
    end
    if MNProfiles_ApplyFrameManagementSettings then
        MNProfiles_ApplyFrameManagementSettings()
    end
    if MNBPCooldownFrame then
        MNBPCooldownFrame:SetWidth(tonumber(MageNugz.bpCooldownWidth) or 250)
        MNBPCooldownFrame:SetHeight(tonumber(MageNugz.bpCooldownHeight) or 128)
        if MNBPCooldownFrame.resizeHandle then
            if MageNugz.bpCooldownResizeEnabled == true and MageNugz.clickthru ~= true then
                MNBPCooldownFrame.resizeHandle:Show()
            else
                MNBPCooldownFrame.resizeHandle:Hide()
            end
        end
        MNBP_LayoutCooldownFrame()
    end

    local _, classToken = UnitClass("player")
    if MNspellstealFontString then
        if classToken == "SHAMAN" then
            MNspellstealFontString:SetText("Disable Purge Monitor")
        elseif classToken == "PRIEST" then
            MNspellstealFontString:SetText("Disable Dispel Monitor")
        else
            MNspellstealFontString:SetText("Disable Spellsteal Monitor")
        end
    end
    if MN_Slider2FontString then
        if classToken == "SHAMAN" then
            MN_Slider2FontString:SetText("Purge Monitor Size")
        elseif classToken == "PRIEST" then
            MN_Slider2FontString:SetText("Dispel Monitor Size")
        else
            MN_Slider2FontString:SetText("Spellsteal Monitor Size")
        end
    end

    local mouseEnabled = not (MageNugz.clickthru == true)
    if MNProfiles_ApplyFrameInteraction then
        MNProfiles_ApplyFrameInteraction(MNBP_Preview == true)
    end
    if MNBPCooldownFrame then
        MNBPCooldownFrame:EnableMouse(mouseEnabled)
        if MNBPCooldownFrame.resizeHandle then
            if mouseEnabled and MageNugz.bpCooldownResizeEnabled == true then
                MNBPCooldownFrame.resizeHandle:Show()
            else
                MNBPCooldownFrame.resizeHandle:Hide()
            end
        end
    end
    if MNBPManaGemFrame then MNBPManaGemFrame:EnableMouse(mouseEnabled) end
    if MNBPSpellStealFocusFrame then MNBPSpellStealFocusFrame:EnableMouse(mouseEnabled) end
    if MNBPDruidBalanceFrame then MNBPDruidBalanceFrame:EnableMouse(mouseEnabled) end

    MNBP_UpdateStatVisibility()
    MNBP_UpdateCooldownMonitor()
    MNBP_UpdateManaGem()
    MNBP_UpdateUtilityMonitor()
    MNBP_UpdateDruidBalance()
end

local function MNBP_OpenPanel(panel)
    if panel then
        InterfaceOptionsFrame_OpenToCategory(panel)
        InterfaceOptionsFrame_OpenToCategory(panel)
    else
        InterfaceOptionsFrame_OpenToCategory("Mage Nuggets")
    end
end

local function MNBP_OpenMage()
    if mageOptions then
        MNBP_OpenPanel(mageOptions)
    else
        MNBP_OpenPanel(MNBPMagePanel)
    end
end

local function MNBP_OpenMage2()
    MNBP_OpenPanel(MNBPMagePanel)
end

local function MNBP_OpenCooldowns()
    MNBP_OpenPanel(MNBPCooldownOptionsPanel)
end

local function MNBP_OpenPriest()
    MNBP_OpenPanel(MNBPPriestPanel)
end

local function MNBP_OpenShaman()
    MNBP_OpenPanel(MNBPShamanPanel)
end

local function MNBP_OpenDruid()
    MNBP_OpenPanel(MNBPDruidPanel)
end

local function MNBP_WrapSlash()
    if MNBP_SlashWrapped then return end
    local old = SlashCmdList and SlashCmdList["MAGENUGGETS_SLASHCMD"]
    if not old then return end
    SlashCmdList["MAGENUGGETS_SLASHCMD"] = function(message)
        local cmd = string.lower(MNBP_Trim(message))
        if cmd == "config" or cmd == "options" then
            MNBP_OpenPanel(mnOptions); return
        elseif cmd == "mage" or cmd == "mage1" then
            MNBP_OpenMage(); return
        elseif cmd == "mage2" or cmd == "backports" then
            MNBP_OpenMage2(); return
        elseif cmd == "cooldowns" then
            MNBP_OpenCooldowns(); return
        elseif cmd == "priest" then
            MNBP_OpenPriest(); return
        elseif cmd == "shaman" then
            MNBP_OpenShaman(); return
        elseif cmd == "druid" then
            MNBP_OpenDruid(); return
        elseif cmd == "ports" or cmd == "portals" or cmd == "travel" then
            if MNTravel_Toggle then MNTravel_Toggle() else old("ports") end
            return
        elseif cmd == "travelconfig" then
            if MNTravelOptionsPanel then
                InterfaceOptionsFrame_OpenToCategory(MNTravelOptionsPanel)
                InterfaceOptionsFrame_OpenToCategory(MNTravelOptionsPanel)
            end
            return
        elseif cmd == "rescueframes" or cmd == "rescue" then
            if MNProfiles_RescueOffScreenFrames then MNProfiles_RescueOffScreenFrames() end
            return
        elseif cmd == "layout" or cmd == "layoutmode" then
            MNBP_EnableLayoutMode(); return
        elseif cmd == "layoutoff" then
            MNBP_DisableLayoutMode(); return
        elseif cmd == "preview" then
            MNBP_ShowPreviewFrames(false); return
        elseif cmd == "persistentpreview" then
            MNBP_ShowPreviewFrames(true); return
        elseif cmd == "hidepreview" then
            MNBP_HidePreviewFrames(); return
        end
        old(message)
        if cmd == "" then
            MNBP_Print("Fork v1.05.001 - /magenuggets config | mage1 | mage2 | cooldowns | priest | shaman | druid | travel | travelconfig | layout | layoutoff | preview | persistentpreview | hidepreview | rescueframes")
        end
    end
    MNBP_SlashWrapped = true
end

-- Build class pages immediately so the Interface Options child order is deterministic.
MNBP_CreateClassPanels()

local eventFrame = CreateFrame("Frame", "MNBPEventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
eventFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName ~= "MageNuggets" then return end
        MNBP_EnsureDefaults()
        MNBP_CreateCooldownFrame()
        MNBP_CreateManaGemFrame()
        MNBP_CreateDruidBalanceFrame()
        MNBP_CreateFocusUtilityFrame()
        MNBP_CreateClassPanels()
        MNBP_WrapSlash()
        MNBP_Initialized = true
        MNBP_ApplyProfile()
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not MNBP_Initialized then
            MNBP_EnsureDefaults()
            MNBP_CreateCooldownFrame()
            MNBP_CreateManaGemFrame()
            MNBP_CreateDruidBalanceFrame()
            MNBP_CreateFocusUtilityFrame()
            MNBP_CreateClassPanels()
            MNBP_WrapSlash()
            MNBP_Initialized = true
        end
        MNBP_BuildKnownSpellSet()
        MNBP_ApplyProfile()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        MNBP_UpdateStatVisibility()
        MNBP_UpdateCooldownMonitor()
        MNBP_UpdateManaGem()
        MNBP_UpdateDruidBalance()
    elseif event == "SPELLS_CHANGED" then
        MNBP_BuildKnownSpellSet()
    elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        MNBP_UpdateUtilityMonitor()
        if event == "PLAYER_TARGET_CHANGED" then MNBP_UpdateDruidBalance() end
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        MNBP_HandleCombatLog(...)
    end
end)

eventFrame:SetScript("OnUpdate", function(self, elapsed)
    if not MNBP_Initialized then return end
    local now = GetTime()
    if MNBP_Preview and MNBP_PreviewUntil > 0 and now >= MNBP_PreviewUntil then
        MNBP_HidePreviewFrames()
    end
    -- The original 1.86 preview is implemented with live 20-second timer
    -- variables. While persistent preview is enabled, refresh that synthetic state
    -- before those timers expire so the preview genuinely stays on-screen.
    if MNBP_Preview and MNBP_PreviewMode == "all" and MNBP_PreviewPersistent and (now - MNBP_LastHeldPreviewRefresh) >= 10 then
        MNBP_LastHeldPreviewRefresh = now
        if ShowConfigFrames then
            ShowConfigFrames()
        else
            MNBP_ShowAdditionalPreviewFrames()
        end
    end
    if MNBP_Preview and MNBP_PreviewPersistent and (MNBP_PreviewMode == "priest" or MNBP_PreviewMode == "shaman" or MNBP_PreviewMode == "druid") and (now - MNBP_LastHeldPreviewRefresh) >= 10 then
        MNBP_LastHeldPreviewRefresh = now
        MNBP_RefreshClassCCPreview(MNBP_PreviewMode)
    end
    if (now - MNBP_LastCooldownUpdate) >= 0.20 then
        MNBP_LastCooldownUpdate = now
        MNBP_UpdateCooldownMonitor()
    end
    if (now - MNBP_LastManaGemUpdate) >= 0.30 then
        MNBP_LastManaGemUpdate = now
        MNBP_UpdateManaGem()
    end
    if (now - MNBP_LastDruidUpdate) >= 0.20 then
        MNBP_LastDruidUpdate = now
        MNBP_UpdateDruidBalance()
    end
    if (now - MNBP_LastUtilityUpdate) >= 0.50 then
        MNBP_LastUtilityUpdate = now
        MNBP_UpdateUtilityMonitor()
    end
end)

