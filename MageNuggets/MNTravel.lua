-- Mage Nuggets WotLK travel-window modernization.
-- Reuses the original 1.86 secure portal/teleport buttons and WotLK spell list.
-- No post-WotLK destinations or modern spell APIs are used here.

local MNTR_Initialized = false
local MNTR_LastStatusUpdate = 0
local MNTR_KnownSpells = {}
local MNTR_PanelReady = false
local MNTR_ApplyingProfile = false

local PORTAL_BUTTONS = {
    Horde = {
        "MageNugHordeFramePortDal", "MageNugHordeFramePortShat", "MageNugHordeFramePortOrg",
        "MageNugHordeFramePortUC", "MageNugHordeFramePortTB", "MageNugHordeFramePortSMC",
        "MageNugHordeFramePortStonard",
    },
    Alliance = {
        "MageNugAlliFramePortDal", "MageNugAlliFramePortShat", "MageNugAlliFramePortIF",
        "MageNugAlliFramePortSW", "MageNugAlliFramePortDarn", "MageNugAlliFramePortExo",
        "MageNugAlliFramePortTheramore",
    },
}

local TELEPORT_BUTTONS = {
    Horde = {
        "MageNugHordeFrameTeleDal", "MageNugHordeFrameTeleShat", "MageNugHordeFrameTeleOrg",
        "MageNugHordeFrameTeleUC", "MageNugHordeFrameTeleTB", "MageNugHordeFrameTeleSMC",
        "MageNugHordeFrameTeleStonard",
    },
    Alliance = {
        "MageNugAlliFrameTeleDal", "MageNugAlliFrameTeleShat", "MageNugAlliFrameTeleIF",
        "MageNugAlliFrameTeleSW", "MageNugAlliFrameTeleDarn", "MageNugAlliFrameTeleExo",
        "MageNugAlliFrameTeleTheramore",
    },
}

local function MNTR_Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00BFFFMage |cff00FF00Nuggets|r: " .. tostring(message))
    end
end

local function MNTR_EnsureDefaults()
    if not MageNugz then return end
    local defaults = {
        bpTravelKnownOnly = true,
        bpTravelShowHearthstone = true,
        bpTravelShowRuneCounts = true,
        bpTravelScale = 1.0,
        bpTravelLayout = "A",
    }
    for key, value in pairs(defaults) do
        if MageNugz[key] == nil then MageNugz[key] = value end
    end
end

local function MNTR_BuildKnownSpells()
    MNTR_KnownSpells = {}
    local index = 1
    while index <= 500 do
        local name = GetSpellName(index, BOOKTYPE_SPELL)
        if not name then break end
        MNTR_KnownSpells[name] = true
        index = index + 1
    end
end

local function MNTR_IsKnownButton(button)
    if not button then return false end
    if MageNugz and MageNugz.bpTravelKnownOnly == false then return true end
    local spellName = button.GetAttribute and button:GetAttribute("spell")
    if not spellName or spellName == "" then return false end
    return MNTR_KnownSpells[spellName] == true
end

local function MNTR_GetFrameInfo(frame)
    if frame == MageNugHordeFrame then
        return "Horde", MageNugHordeFrameText, MageNugHordeFrameText2,
            MageNugHordeFrameHearth, MageNugHordeFrameClose, MageNugHordeFrameShowOptions
    elseif frame == MageNugAlliFrame then
        return "Alliance", MageNugAlliFrameText, MageNugAlliFrameText2,
            MageNugAlliFrameHearth, MageNugAlliFrameClose, MageNugAlliFrameShowOptions
    end
end

local function MNTR_EnsureDecor(frame)
    if not frame or frame.MNTRTitle then return end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -7)
    title:SetText("Mage Travel")
    frame.MNTRTitle = title

    local status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 34)
    status:SetWidth(316)
    status:SetJustifyH("LEFT")
    status:SetText("")
    frame.MNTRStatus = status
end

local function MNTR_GetLayout()
    if not MageNugz then return "A" end
    if MageNugz.bpTravelLayout == "B" then return "B" end
    return "A"
end

local function MNTR_LayoutName()
    if MNTR_GetLayout() == "B" then return "Layout B - Classic" end
    return "Layout A - Modern"
end

local function MNTR_SetLayout(layout)
    if not MageNugz then return end
    MageNugz.bpTravelLayout = (layout == "B") and "B" or "A"
    MNTravel_ApplyProfile()
end

local function MNTR_FormatCooldown(seconds)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then return "READY" end
    if seconds >= 3600 then return string.format("%dh", math.ceil(seconds / 3600)) end
    if seconds >= 60 then return string.format("%dm", math.ceil(seconds / 60)) end
    return string.format("%ds", math.ceil(seconds))
end

local function MNTR_UpdateStatus(frame)
    if not frame or not frame.MNTRStatus or not MageNugz then return end
    local parts = {}

    if MageNugz.bpTravelShowRuneCounts ~= false then
        local portalRunes = GetItemCount(17032) or 0
        local teleportRunes = GetItemCount(17031) or 0
        table.insert(parts, "Runes P:" .. portalRunes .. "  T:" .. teleportRunes)
    end

    if MageNugz.bpTravelShowHearthstone ~= false then
        local start, duration = GetItemCooldown(6948)
        local remain = 0
        if start and duration and start > 0 and duration > 0 then
            remain = (start + duration) - GetTime()
            if remain < 0 then remain = 0 end
        end
        local bind = GetBindLocation and GetBindLocation() or ""
        if bind and string.len(bind) > 18 then bind = string.sub(bind, 1, 18) .. "..." end
        local hearth = "Hearth " .. MNTR_FormatCooldown(remain)
        if bind and bind ~= "" then hearth = hearth .. " (" .. bind .. ")" end
        table.insert(parts, hearth)
    end

    frame.MNTRStatus:SetText(table.concat(parts, "   |   "))
end

local function MNTR_LayoutButtonRow(names, frame, y)
    local visible = {}
    for _, globalName in ipairs(names or {}) do
        local button = _G[globalName]
        if button then
            if MNTR_IsKnownButton(button) then
                table.insert(visible, button)
            elseif not InCombatLockdown or not InCombatLockdown() then
                button:Hide()
            end
        end
    end

    local count = table.getn(visible)
    if count < 1 then return end
    local iconSize = 34
    local gap = 9
    local total = (count * iconSize) + ((count - 1) * gap)
    local startX = math.floor((340 - total) / 2)
    if startX < 8 then startX = 8 end

    for i, button in ipairs(visible) do
        if not InCombatLockdown or not InCombatLockdown() then
            button:ClearAllPoints()
            button:SetWidth(iconSize)
            button:SetHeight(iconSize)
            button:SetPoint("TOPLEFT", frame, "TOPLEFT", startX + ((i - 1) * (iconSize + gap)), y)
            button:Show()
            button:SetAlpha(1)
        end
    end
end

local function MNTR_LayoutButtonRowClassic(names, frame, y)
    for i, globalName in ipairs(names or {}) do
        local button = _G[globalName]
        if button and (not InCombatLockdown or not InCombatLockdown()) then
            button:ClearAllPoints()
            button:SetWidth(25)
            button:SetHeight(25)
            button:SetPoint("TOPLEFT", frame, "TOPLEFT", 10 + ((i - 1) * 30), y)
            if MNTR_IsKnownButton(button) then button:Show() else button:Hide() end
            button:SetAlpha(1)
        end
    end
end

local function MNTR_SetOptionsButtonHandler(frame, optionsButton)
    if not optionsButton or optionsButton.MNTROptionsHooked then return end
    optionsButton:SetScript("OnClick", function()
        frame:Hide()
        if MNTravelOptionsPanel then
            InterfaceOptionsFrame_OpenToCategory(MNTravelOptionsPanel)
            InterfaceOptionsFrame_OpenToCategory(MNTravelOptionsPanel)
        end
    end)
    optionsButton.MNTROptionsHooked = true
end

local function MNTR_RefreshHearthTooltip(frame, hearth)
    if not hearth or hearth.MNTRTooltipHooked then return end
    hearth:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        local bind = GetBindLocation and GetBindLocation() or ""
        GameTooltip:AddLine("Hearthstone")
        if bind and bind ~= "" then GameTooltip:AddLine("Bound to: " .. bind, 1, 1, 1) end
        local start, duration = GetItemCooldown(6948)
        local remain = 0
        if start and duration and start > 0 and duration > 0 then remain = math.max(0, (start + duration) - GetTime()) end
        GameTooltip:AddLine("Cooldown: " .. MNTR_FormatCooldown(remain), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    hearth:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hearth.MNTRTooltipHooked = true
end

function MNTravel_Refresh(frame)
    if not MageNugz then return end
    MNTR_EnsureDefaults()
    if not next(MNTR_KnownSpells) then MNTR_BuildKnownSpells() end

    local faction, portalText, teleportText, hearth, closeButton, optionsButton = MNTR_GetFrameInfo(frame)
    if not faction or not frame then return end

    MNTR_EnsureDecor(frame)

    local layout = MNTR_GetLayout()
    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat then
        frame:SetScale(tonumber(MageNugz.bpTravelScale) or 1)
        MNTR_SetOptionsButtonHandler(frame, optionsButton)

        if layout == "B" then
            -- Layout B intentionally restores the compact 1.86 visual geometry.
            -- It still benefits from learned-spell filtering and profile settings.
            frame:SetWidth(225)
            frame:SetHeight(120)
            if frame.MNTRTitle then frame.MNTRTitle:Hide() end
            if frame.MNTRStatus then frame.MNTRStatus:Hide() end

            if portalText then
                portalText:ClearAllPoints()
                portalText:SetPoint("TOP", frame, "TOP", 0, -5)
                local count = GetItemCount(17032) or 0
                portalText:SetText(MageNugz.bpTravelShowRuneCounts ~= false and ("Portal:" .. count) or "Portals")
            end
            if teleportText then
                teleportText:ClearAllPoints()
                teleportText:SetPoint("TOP", frame, "TOP", 0, -45)
                local count = GetItemCount(17031) or 0
                teleportText:SetText(MageNugz.bpTravelShowRuneCounts ~= false and ("Teleport:" .. count) or "Teleport")
            end

            MNTR_LayoutButtonRowClassic(PORTAL_BUTTONS[faction], frame, -20)
            MNTR_LayoutButtonRowClassic(TELEPORT_BUTTONS[faction], frame, -60)

            if hearth then
                hearth:ClearAllPoints()
                hearth:SetPoint("BOTTOM", frame, "BOTTOM", -70, 10)
                hearth:SetWidth(20)
                hearth:SetHeight(20)
                if hearth.SetAttribute and not hearth:GetAttribute("item") then
                    hearth:SetAttribute("type1", "item")
                    hearth:SetAttribute("item", "item:6948")
                end
                if MageNugz.bpTravelShowHearthstone ~= false then hearth:Show() else hearth:Hide() end
                MNTR_RefreshHearthTooltip(frame, hearth)
            end
            if closeButton then
                closeButton:ClearAllPoints()
                closeButton:SetPoint("BOTTOM", frame, "BOTTOM", -20, 10)
                closeButton:SetWidth(60)
                closeButton:SetHeight(18)
            end
            if optionsButton then
                optionsButton:ClearAllPoints()
                optionsButton:SetPoint("BOTTOM", frame, "BOTTOM", 50, 10)
                optionsButton:SetWidth(60)
                optionsButton:SetHeight(18)
            end
        else
            frame:SetWidth(340)
            frame:SetHeight(180)
            if frame.MNTRTitle then frame.MNTRTitle:Show() end
            if frame.MNTRStatus then frame.MNTRStatus:Show() end

            if portalText then
                portalText:ClearAllPoints()
                portalText:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -30)
                portalText:SetText("Portals")
            end
            if teleportText then
                teleportText:ClearAllPoints()
                teleportText:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -88)
                teleportText:SetText("Teleports")
            end

            MNTR_LayoutButtonRow(PORTAL_BUTTONS[faction], frame, -45)
            MNTR_LayoutButtonRow(TELEPORT_BUTTONS[faction], frame, -103)

            if hearth then
                hearth:ClearAllPoints()
                hearth:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 8)
                hearth:SetWidth(24)
                hearth:SetHeight(24)
                if hearth.SetAttribute and not hearth:GetAttribute("item") then
                    hearth:SetAttribute("type1", "item")
                    hearth:SetAttribute("item", "item:6948")
                end
                if MageNugz.bpTravelShowHearthstone ~= false then hearth:Show() else hearth:Hide() end
                MNTR_RefreshHearthTooltip(frame, hearth)
            end
            if closeButton then
                closeButton:ClearAllPoints()
                closeButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 8)
                closeButton:SetWidth(62)
                closeButton:SetHeight(20)
            end
            if optionsButton then
                optionsButton:ClearAllPoints()
                optionsButton:SetPoint("RIGHT", closeButton, "LEFT", -7, 0)
                optionsButton:SetWidth(62)
                optionsButton:SetHeight(20)
            end
        end
    end

    if layout == "A" then MNTR_UpdateStatus(frame) end
end

local function MNTR_HookFrame(frame)
    if not frame or frame.MNTRHooked then return end
    MNTR_EnsureDecor(frame)
    frame:HookScript("OnShow", function(self) MNTravel_Refresh(self) end)
    frame:HookScript("OnUpdate", function(self, elapsed)
        MNTR_LastStatusUpdate = MNTR_LastStatusUpdate + (elapsed or 0)
        if MNTR_LastStatusUpdate >= 0.5 then
            MNTR_LastStatusUpdate = 0
            MNTR_UpdateStatus(self)
        end
    end)
    frame.MNTRHooked = true
end

function MNTravel_GetActiveFrame()
    local faction = UnitFactionGroup("player")
    if faction == "Horde" then return MageNugHordeFrame end
    if faction == "Alliance" then return MageNugAlliFrame end
end

function MNTravel_Toggle()
    if InCombatLockdown and InCombatLockdown() then
        MNTR_Print("Travel window is unavailable while in combat.")
        return
    end
    local frame = MNTravel_GetActiveFrame()
    if not frame then return end
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
        MNTravel_Refresh(frame)
    end
end

local function MNTR_CreateCheckbox(parent, name, label, x, y, key, tooltip)
    local check = CreateFrame("CheckButton", name, parent, "OptionsCheckButtonTemplate")
    check:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local text = _G[name .. "Text"]
    if text then text:SetText(label) end
    check:SetScript("OnClick", function(self)
        MageNugz[key] = self:GetChecked() == 1
        MNTravel_ApplyProfile()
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
    check.MNTRKey = key
    return check
end

local function MNTR_CreatePanel()
    if MNTR_PanelReady then return end
    local panel = CreateFrame("Frame", "MNTravelOptionsPanel")
    panel.name = "Mage Travel"
    panel.parent = "Mage Nuggets"
    InterfaceOptions_AddCategory(panel)

    local scroll = CreateFrame("ScrollFrame", "MNTravelOptionsScrollFrame", panel, "UIPanelScrollFrameTemplate")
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

    local content = CreateFrame("Frame", "MNTravelOptionsContent", scroll)
    content:SetWidth(420)
    content:SetHeight(440)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, width)
        content:SetWidth(math.max(320, (tonumber(width) or 420) - 4))
        local bar = _G[self:GetName() .. "ScrollBar"]
        if bar then
            if (self:GetVerticalScrollRange() or 0) > 1 then bar:Show() else bar:Hide() end
        end
    end)
    if scroll.HookScript then
        scroll:HookScript("OnScrollRangeChanged", function(self, xRange, yRange)
            local bar = _G[self:GetName() .. "ScrollBar"]
            if bar then
                if (tonumber(yRange) or 0) > 1 then bar:Show() else bar:Hide() end
            end
        end)
    end

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Mage Travel")

    local desc = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(360)
    desc:SetJustifyH("LEFT")
    desc:SetText("Choose between the modernized travel window and the compact original-style 1.86 layout. Both use the same WotLK-only portal and teleport spell buttons.")

    local layoutTitle = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    layoutTitle:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -96)
    layoutTitle:SetText("Travel window layout")

    local layoutA = CreateFrame("Button", "MNTravelLayoutAButton", content, "UIPanelButtonTemplate")
    layoutA:SetWidth(115)
    layoutA:SetHeight(22)
    layoutA:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -120)
    layoutA:SetText("Layout A")
    layoutA:SetScript("OnClick", function() MNTR_SetLayout("A") end)

    local layoutB = CreateFrame("Button", "MNTravelLayoutBButton", content, "UIPanelButtonTemplate")
    layoutB:SetWidth(115)
    layoutB:SetHeight(22)
    layoutB:SetPoint("LEFT", layoutA, "RIGHT", 10, 0)
    layoutB:SetText("Layout B")
    layoutB:SetScript("OnClick", function() MNTR_SetLayout("B") end)

    local currentLayout = content:CreateFontString("MNTravelLayoutCurrentText", "ARTWORK", "GameFontHighlightSmall")
    currentLayout:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -150)
    currentLayout:SetText("Current: Layout A - Modern")

    panel.checks = {
        MNTR_CreateCheckbox(content, "MNTRKnownOnlyCheck", "Only show learned destinations", 16, -184, "bpTravelKnownOnly", "Hides portal and teleport buttons for spells not present in your current spellbook."),
        MNTR_CreateCheckbox(content, "MNTRHearthCheck", "Show Hearthstone", 16, -214, "bpTravelShowHearthstone", "Shows the WotLK Hearthstone button. Layout A also displays its cooldown and bind location."),
        MNTR_CreateCheckbox(content, "MNTRRunesCheck", "Show rune counts", 16, -244, "bpTravelShowRuneCounts", "Layout A shows counts in the status line; Layout B shows them in the classic Portal/Teleport headings."),
    }

    local scaleLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    scaleLabel:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -292)
    scaleLabel:SetText("Travel Window Scale")
    local slider = CreateFrame("Slider", "MNTravelScaleSlider", content, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", scaleLabel, "BOTTOMLEFT", 3, -16)
    slider:SetWidth(220)
    slider:SetMinMaxValues(0.75, 1.35)
    slider:SetValueStep(0.05)
    _G[slider:GetName() .. "Low"]:SetText("0.75")
    _G[slider:GetName() .. "High"]:SetText("1.35")
    _G[slider:GetName() .. "Text"]:SetText("")
    slider:SetScript("OnValueChanged", function(self)
        if MageNugz and not MNTR_ApplyingProfile then
            MageNugz.bpTravelScale = math.floor((self:GetValue() * 20) + 0.5) / 20
            MNTravel_ApplyProfile()
        end
    end)

    local open = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    open:SetWidth(145)
    open:SetHeight(22)
    open:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -375)
    open:SetText("Open Travel Window")
    open:SetScript("OnClick", MNTravel_Toggle)

    local refresh = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    refresh:SetWidth(125)
    refresh:SetHeight(22)
    refresh:SetPoint("LEFT", open, "RIGHT", 10, 0)
    refresh:SetText("Refresh Layout")
    refresh:SetScript("OnClick", function()
        MNTR_BuildKnownSpells()
        MNTravel_ApplyProfile()
    end)

    panel:SetScript("OnShow", function() MNTravel_ApplyProfile() end)
    MNTR_PanelReady = true
end

function MNTravel_ApplyProfile()
    if not MageNugz then return end
    MNTR_EnsureDefaults()

    if MNTravelOptionsPanel and MNTravelOptionsPanel.checks then
        for _, check in ipairs(MNTravelOptionsPanel.checks) do
            if check and check.MNTRKey then check:SetChecked(MageNugz[check.MNTRKey] == true and 1 or 0) end
        end
    end
    if MNTravelLayoutCurrentText then MNTravelLayoutCurrentText:SetText("Current: " .. MNTR_LayoutName()) end
    MNTR_ApplyingProfile = true
    if MNTravelScaleSlider then MNTravelScaleSlider:SetValue(tonumber(MageNugz.bpTravelScale) or 1) end
    MNTR_ApplyingProfile = false

    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat then
        local scale = tonumber(MageNugz.bpTravelScale) or 1
        if MageNugHordeFrame then MageNugHordeFrame:SetScale(scale) end
        if MageNugAlliFrame then MageNugAlliFrame:SetScale(scale) end

        if MageNugHordeFrame and MageNugHordeFrame:IsShown() then MNTravel_Refresh(MageNugHordeFrame) end
        if MageNugAlliFrame and MageNugAlliFrame:IsShown() then MNTravel_Refresh(MageNugAlliFrame) end
    end
end

local eventFrame = CreateFrame("Frame", "MNTravelEventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("SPELLS_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName ~= "MageNuggets" then return end
        MNTR_EnsureDefaults()
        MNTR_BuildKnownSpells()
        MNTR_HookFrame(MageNugHordeFrame)
        MNTR_HookFrame(MageNugAlliFrame)
        MNTravel_ApplyProfile()
        MNTR_Initialized = true
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not MNTR_Initialized then
            MNTR_EnsureDefaults()
            MNTR_BuildKnownSpells()
            MNTR_HookFrame(MageNugHordeFrame)
            MNTR_HookFrame(MageNugAlliFrame)
            MNTR_Initialized = true
        end
        MNTravel_ApplyProfile()
    elseif event == "SPELLS_CHANGED" then
        MNTR_BuildKnownSpells()
        MNTravel_ApplyProfile()
    elseif event == "PLAYER_REGEN_ENABLED" then
        MNTravel_ApplyProfile()
    end
end)

-- Create the child category before MNTabOrder.lua registers Profiles last.
MNTR_CreatePanel()
