-- Mage Nuggets fork profile/position support
-- Public fork maintainer: Sinus_Iridum

local MN_ProfileDB
local MN_ProfilesInitialized = false
local MN_ProfileUIReady = false
local MN_ProfilePanelRegistered = false
local MN_SlashWrapped = false

local MN_MOVABLE_FRAMES = {
    "MageNugSP_Frame",
    "MageNugClearcast_Frame",
    "MageNugSmallLB_Frame",
    "MageNugScorch_Frame",
    "MageNugAB_Frame",
    "MageNugProcFrame",
    "MageNugPolyFrame",
    "MageNugImpactProcFrame",
    "MageNugBFProcFrame",
    "MageNugMBProcFrame",
    "MageNugFoFProcFrame",
    "MNSpellSteal_Frame",
    "MageNugMI_Frame",
    "MageNugWE_Frame",
    "MageNugHordeFrame",
    "MageNugAlliFrame",
    "MageNugLBTemplate_Anchor",
}

-- XML factory positions. These are used only when a profile has never saved a
-- position for a frame. They intentionally mirror the original 1.86 XML.

local MN_NON_MONITOR_MOVABLE_FRAMES = {
    MageNugHordeFrame = true,
    MageNugAlliFrame = true,
}

local MN_DEFAULT_FRAME_POSITIONS = {
    MageNugSP_Frame          = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugClearcast_Frame   = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugSmallLB_Frame     = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugScorch_Frame      = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugAB_Frame          = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugProcFrame         = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugPolyFrame         = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugImpactProcFrame   = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugBFProcFrame       = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugMBProcFrame       = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugFoFProcFrame      = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MNSpellSteal_Frame       = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugMI_Frame          = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugWE_Frame          = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 0,    y = 0 },
    MageNugHordeFrame        = { point = "TOPRIGHT", relativeTo = "UIParent", relativePoint = "TOPRIGHT", x = -200, y = -70 },
    MageNugAlliFrame         = { point = "TOPRIGHT", relativeTo = "UIParent", relativePoint = "TOPRIGHT", x = -200, y = -70 },
    MageNugLBTemplate_Anchor = { point = "CENTER",   relativeTo = "UIParent", relativePoint = "CENTER",   x = 150,  y = 0 },
}

local function MN_Trim(text)
    text = tostring(text or "")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

local function MN_CopyTable(source, destination)
    if type(source) ~= "table" then
        return source
    end
    destination = destination or {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            destination[key] = MN_CopyTable(value, {})
        else
            destination[key] = value
        end
    end
    return destination
end

local function MN_ClearTable(target)
    if type(target) ~= "table" then
        return
    end
    for key in pairs(target) do
        target[key] = nil
    end
end

local function MN_Print(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00BFFFMage |cff00FF00Nuggets|r: " .. tostring(message))
    end
end

local function MN_ProfileExists(name)
    if not MN_ProfileDB or not name or name == "" then
        return false
    end
    local profiles = MN_ProfileDB:GetProfiles()
    for _, profileName in ipairs(profiles) do
        if profileName == name then
            return true
        end
    end
    return false
end

local function MN_GetFramePosition(frame)
    if not frame or not frame.GetPoint then
        return nil
    end
    local point, relativeTo, relativePoint, x, y = frame:GetPoint(1)
    if not point then
        return nil
    end
    local relativeName = "UIParent"
    if relativeTo and relativeTo.GetName and relativeTo:GetName() then
        relativeName = relativeTo:GetName()
    end
    return {
        point = point,
        relativeTo = relativeName,
        relativePoint = relativePoint or point,
        x = tonumber(x) or 0,
        y = tonumber(y) or 0,
    }
end

function MNProfiles_SaveFramePosition(frame)
    if not MN_ProfilesInitialized or not MageNugz or not frame or not frame.GetName then
        return
    end
    local frameName = frame:GetName()
    if not frameName then
        return
    end
    local position = MN_GetFramePosition(frame)
    if not position then
        return
    end

    -- Optional profile-aware snap-to-grid. This is deliberately disabled by
    -- default so existing users keep their exact coordinates until they opt in.
    if MageNugz.bpSnapFramesToGrid == true then
        local grid = 10
        position.x = math.floor(((tonumber(position.x) or 0) / grid) + 0.5) * grid
        position.y = math.floor(((tonumber(position.y) or 0) / grid) + 0.5) * grid
        local relativeFrame = _G[position.relativeTo or "UIParent"] or UIParent
        frame:ClearAllPoints()
        frame:SetPoint(
            position.point or "CENTER",
            relativeFrame,
            position.relativePoint or position.point or "CENTER",
            position.x,
            position.y
        )
    end

    MageNugz.framePositions = MageNugz.framePositions or {}
    MageNugz.framePositions[frameName] = position

    -- StartMoving marks named frames as user placed. Clear that flag after we
    -- have captured the position so Mage Nuggets no longer depends on the
    -- disposable Blizzard layout cache to remember its coordinates.
    if frame.SetUserPlaced then
        frame:SetUserPlaced(false)
    end
end

function MNProfiles_SaveLivingBombAnchor()
    if MageNugLBTemplate_Anchor then
        MNProfiles_SaveFramePosition(MageNugLBTemplate_Anchor)
    end
end

local function MN_ApplyFramePosition(frameName, position)
    local frame = _G[frameName]
    if not frame or not position then
        return
    end
    local relativeFrame = _G[position.relativeTo or "UIParent"] or UIParent
    frame:ClearAllPoints()
    frame:SetPoint(
        position.point or "CENTER",
        relativeFrame,
        position.relativePoint or position.point or "CENTER",
        tonumber(position.x) or 0,
        tonumber(position.y) or 0
    )
    if frame.SetUserPlaced then
        frame:SetUserPlaced(false)
    end
end

function MNProfiles_RegisterMovableFrame(frameName, defaultPosition)
    if not frameName or frameName == "" then
        return
    end

    local found = false
    for _, existingName in ipairs(MN_MOVABLE_FRAMES) do
        if existingName == frameName then
            found = true
            break
        end
    end
    if not found then
        table.insert(MN_MOVABLE_FRAMES, frameName)
    end

    if defaultPosition then
        MN_DEFAULT_FRAME_POSITIONS[frameName] = defaultPosition
    elseif not MN_DEFAULT_FRAME_POSITIONS[frameName] then
        MN_DEFAULT_FRAME_POSITIONS[frameName] = { point = "CENTER", relativeTo = "UIParent", relativePoint = "CENTER", x = 0, y = 0 }
    end

    local frame = _G[frameName]
    if frame and frame.SetClampedToScreen and MageNugz then
        frame:SetClampedToScreen(MageNugz.bpClampFramesToScreen == true)
    end
    if frame and frame.HookScript and not frame.MNProfilePositionHooked then
        frame:HookScript("OnDragStop", function(self)
            MNProfiles_SaveFramePosition(self)
        end)
        frame.MNProfilePositionHooked = true
    end

    if MN_ProfilesInitialized and MageNugz then
        MageNugz.framePositions = MageNugz.framePositions or {}
        local position = MageNugz.framePositions[frameName] or MN_DEFAULT_FRAME_POSITIONS[frameName]
        MN_ApplyFramePosition(frameName, position)
    end
end

function MNProfiles_GetCurrentProfileName()
    if MN_ProfileDB then
        return MN_ProfileDB:GetCurrentProfile()
    end
    return "Default"
end

function MNProfiles_RestoreFramePositions()
    if not MageNugz then
        return
    end
    MageNugz.framePositions = MageNugz.framePositions or {}
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        local position = MageNugz.framePositions[frameName] or MN_DEFAULT_FRAME_POSITIONS[frameName]
        MN_ApplyFramePosition(frameName, position)
    end
end


function MNProfiles_ApplyFrameInteraction(previewOverride)
    if not MageNugz then return end
    local interactive = (previewOverride == true) or (MageNugz.clickthru ~= true)
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        if not MN_NON_MONITOR_MOVABLE_FRAMES[frameName] then
            local frame = _G[frameName]
            if frame then
                if frame.EnableMouse then frame:EnableMouse(interactive) end
                if frame.RegisterForDrag then
                    if interactive then
                        frame:RegisterForDrag("LeftButton")
                    else
                        frame:RegisterForDrag()
                    end
                end
            end
        end
    end
end

function MNProfiles_ApplyFrameManagementSettings()
    if not MageNugz then
        return
    end
    local clamp = MageNugz.bpClampFramesToScreen == true
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        local frame = _G[frameName]
        if frame and frame.SetClampedToScreen then
            frame:SetClampedToScreen(clamp)
        end
    end
end

function MNProfiles_RescueOffScreenFrames()
    if not UIParent then
        return 0
    end

    local uiWidth = tonumber(UIParent:GetWidth()) or 0
    local uiHeight = tonumber(UIParent:GetHeight()) or 0
    if uiWidth <= 0 or uiHeight <= 0 then
        return 0
    end

    local margin = 12
    local moved = 0
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        local frame = _G[frameName]
        if frame and frame.GetCenter and frame.GetWidth and frame.GetHeight then
            local cx, cy = frame:GetCenter()
            if cx and cy then
                local uiScale = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
                local frameScale = (frame.GetEffectiveScale and frame:GetEffectiveScale()) or uiScale
                local ratio = uiScale ~= 0 and (frameScale / uiScale) or 1
                local halfW = ((tonumber(frame:GetWidth()) or 0) * ratio) / 2
                local halfH = ((tonumber(frame:GetHeight()) or 0) * ratio) / 2

                local minX = margin + halfW
                local maxX = uiWidth - margin - halfW
                local minY = margin + halfH
                local maxY = uiHeight - margin - halfH
                if minX > maxX then minX, maxX = uiWidth / 2, uiWidth / 2 end
                if minY > maxY then minY, maxY = uiHeight / 2, uiHeight / 2 end

                local newX = math.max(minX, math.min(maxX, cx))
                local newY = math.max(minY, math.min(maxY, cy))
                if math.abs(newX - cx) > 0.5 or math.abs(newY - cy) > 0.5 then
                    frame:ClearAllPoints()
                    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", newX, newY)
                    MNProfiles_SaveFramePosition(frame)
                    moved = moved + 1
                end
            elseif MN_DEFAULT_FRAME_POSITIONS[frameName] then
                MN_ApplyFramePosition(frameName, MN_DEFAULT_FRAME_POSITIONS[frameName])
                MNProfiles_SaveFramePosition(frame)
                moved = moved + 1
            end
        end
    end

    MNProfiles_ApplyFrameManagementSettings()
    MN_Print("Rescued |cffffffff" .. moved .. "|r off-screen frame" .. (moved == 1 and "" or "s") .. ".")
    return moved
end

local function MN_CaptureCurrentFramePositionsIfMissing()
    MageNugz.framePositions = MageNugz.framePositions or {}
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        if not MageNugz.framePositions[frameName] then
            local frame = _G[frameName]
            local position = MN_GetFramePosition(frame)
            if position then
                MageNugz.framePositions[frameName] = position
            end
        end
    end
end

local function MN_HookMovableFrames()
    for _, frameName in ipairs(MN_MOVABLE_FRAMES) do
        local frame = _G[frameName]
        if frame and frame.HookScript and not frame.MNProfilePositionHooked then
            frame:HookScript("OnDragStop", function(self)
                MNProfiles_SaveFramePosition(self)
            end)
            frame.MNProfilePositionHooked = true
        end
    end
end

local function MN_RefreshProfileUI()
    if not MN_ProfileUIReady or not MN_ProfileDB then
        return
    end
    if MNProfilesCurrentText then
        MNProfilesCurrentText:SetText("Current profile: |cffffffff" .. MN_ProfileDB:GetCurrentProfile() .. "|r")
    end
    if MNProfilesDropdown then
        UIDropDownMenu_SetText(MNProfilesDropdown, MN_ProfileDB:GetCurrentProfile())
        UIDropDownMenu_SetSelectedName(MNProfilesDropdown, MN_ProfileDB:GetCurrentProfile())
    end
    if MNProfilesRenameButton then
        if MN_ProfileDB:GetCurrentProfile() == "Default" then
            MNProfilesRenameButton:Disable()
        else
            MNProfilesRenameButton:Enable()
        end
    end
end

local function MN_ApplyCurrentProfile(showMessage)
    if not MN_ProfileDB then
        return
    end
    MageNugz = MN_ProfileDB.profile
    MageNugz.framePositions = MageNugz.framePositions or {}
    MNProfiles_RestoreFramePositions()
    MNProfiles_ApplyFrameManagementSettings()
    if MNVariablesLoaded_OnEvent then
        MNVariablesLoaded_OnEvent()
    end
    if MNBP_ApplyProfile then
        MNBP_ApplyProfile()
    end
    if MNTravel_ApplyProfile then
        MNTravel_ApplyProfile()
    end
    MN_RefreshProfileUI()
    if showMessage then
        MN_Print("Loaded profile |cffffffff" .. MN_ProfileDB:GetCurrentProfile() .. "|r.")
    end
end

function MNProfiles_SetProfile(name, showMessage)
    name = MN_Trim(name)
    if name == "" then
        return false
    end
    if not MN_ProfileExists(name) then
        MN_Print("Profile |cffffffff" .. name .. "|r does not exist.")
        return false
    end
    MN_ProfileDB:SetProfile(name)
    MN_ApplyCurrentProfile(showMessage ~= false)
    return true
end

function MNProfiles_CreateProfile(name)
    name = MN_Trim(name)
    if name == "" then
        MN_Print("Enter a profile name first.")
        return false
    end
    if MN_ProfileExists(name) then
        MN_Print("A profile named |cffffffff" .. name .. "|r already exists.")
        return false
    end

    -- New profiles are useful immediately: duplicate the current profile,
    -- including frame positions, then switch to the new copy.
    local snapshot = MN_CopyTable(MageNugz or {}, {})
    MN_ProfileDB:SetProfile(name)
    MageNugz = MN_ProfileDB.profile
    MN_ClearTable(MageNugz)
    MN_CopyTable(snapshot, MageNugz)
    MageNugz.framePositions = MageNugz.framePositions or {}
    MN_ApplyCurrentProfile(false)
    MN_Print("Created and loaded profile |cffffffff" .. name .. "|r from the previous profile.")
    return true
end

function MNProfiles_RenameProfile(newName)
    newName = MN_Trim(newName)
    if newName == "" then
        MN_Print("Enter a new profile name first.")
        return false
    end
    if not MN_ProfileDB then return false end

    local oldName = MN_ProfileDB:GetCurrentProfile()
    if oldName == "Default" then
        MN_Print("The main |cffffffffDefault|r profile cannot be renamed.")
        return false
    end
    if newName == oldName then
        MN_Print("That is already the current profile name.")
        return false
    end
    if MN_ProfileExists(newName) then
        MN_Print("A profile named |cffffffff" .. newName .. "|r already exists.")
        return false
    end

    -- Recreate the current profile under the requested name. Frame positions
    -- are already saved on drag-stop, so renaming does not move or snap frames.
    -- This also avoids depending on a newer AceDB rename API that may not exist
    -- in WotLK-era AceDB builds.
    MNProfiles_SaveLivingBombAnchor()
    local snapshot = MN_CopyTable(MageNugz or {}, {})

    MN_ProfileDB:SetProfile(newName)
    MageNugz = MN_ProfileDB.profile
    MN_ClearTable(MageNugz)
    MN_CopyTable(snapshot, MageNugz)
    MageNugz.framePositions = MageNugz.framePositions or {}
    MN_ProfileDB:DeleteProfile(oldName, true)
    MN_ApplyCurrentProfile(false)
    MN_Print("Renamed profile |cffffffff" .. oldName .. "|r to |cffffffff" .. newName .. "|r.")
    return true
end

function MNProfiles_DeleteProfile(name)
    name = MN_Trim(name)
    if name == "" then
        MN_Print("Enter a profile name first.")
        return false
    end
    if name == "Default" then
        MN_Print("The main |cffffffffDefault|r profile cannot be deleted.")
        return false
    end
    if not MN_ProfileExists(name) then
        MN_Print("Profile |cffffffff" .. name .. "|r does not exist.")
        return false
    end
    if MN_ProfileDB:GetCurrentProfile() == name then
        MN_ProfileDB:SetProfile("Default")
        MageNugz = MN_ProfileDB.profile
    end
    MN_ProfileDB:DeleteProfile(name, true)
    MN_ApplyCurrentProfile(false)
    MN_Print("Deleted profile |cffffffff" .. name .. "|r.")
    return true
end

function MNProfiles_ResetPositions()
    if not MageNugz then
        return
    end
    MageNugz.framePositions = {}
    MNProfiles_RestoreFramePositions()
    MNProfiles_ApplyFrameManagementSettings()
    MN_Print("Reset frame positions for profile |cffffffff" .. MN_ProfileDB:GetCurrentProfile() .. "|r.")
end

local function MN_ListProfiles()
    local profiles = MN_ProfileDB:GetProfiles()
    table.sort(profiles)
    MN_Print("Profiles:")
    for _, profileName in ipairs(profiles) do
        local marker = profileName == MN_ProfileDB:GetCurrentProfile() and " |cff00ff00(active)|r" or ""
        MN_Print("  |cffffffff" .. profileName .. "|r" .. marker)
    end
end

local function MN_OpenProfilesPanel()
    if MNProfilesPanel then
        InterfaceOptionsFrame_OpenToCategory(MNProfilesPanel)
        -- WotLK sometimes needs the category opened twice when nested.
        InterfaceOptionsFrame_OpenToCategory(MNProfilesPanel)
    else
        InterfaceOptionsFrame_OpenToCategory("Mage Nuggets")
    end
end

function MNProfiles_HandleSlash(message)
    local msg = MN_Trim(message)
    local lower = string.lower(msg)

    if lower == "profiles" then
        MN_OpenProfilesPanel()
        return true
    end

    if string.sub(lower, 1, 7) ~= "profile" then
        return false
    end

    local rest = MN_Trim(string.sub(msg, 8))
    local command, argument = string.match(rest, "^(%S+)%s*(.-)$")
    command = string.lower(command or "")
    argument = MN_Trim(argument)

    if command == "" or command == "help" then
        MN_Print("Profile commands:")
        MN_Print("  /magenuggets profiles - open profile options")
        MN_Print("  /magenuggets profile list")
        MN_Print("  /magenuggets profile set <name>")
        MN_Print("  /magenuggets profile new <name> - copy current profile")
        MN_Print("  /magenuggets profile rename <name>")
        MN_Print("  /magenuggets profile delete <name>")
        MN_Print("  /magenuggets profile default")
        MN_Print("  /magenuggets profile resetpositions")
        MN_Print("  /magenuggets profile rescueframes")
    elseif command == "list" then
        MN_ListProfiles()
    elseif command == "set" or command == "load" then
        MNProfiles_SetProfile(argument, true)
    elseif command == "new" or command == "create" then
        MNProfiles_CreateProfile(argument)
    elseif command == "rename" then
        MNProfiles_RenameProfile(argument)
    elseif command == "delete" or command == "remove" then
        MNProfiles_DeleteProfile(argument)
    elseif command == "default" then
        MNProfiles_SetProfile("Default", true)
    elseif command == "resetpositions" then
        MNProfiles_ResetPositions()
    elseif command == "rescueframes" or command == "rescue" then
        MNProfiles_RescueOffScreenFrames()
    else
        MN_Print("Unknown profile command. Use |cffffffff/magenuggets profile help|r.")
    end
    return true
end

local function MN_CreateProfilesPanel()
    if MN_ProfileUIReady then
        return
    end

    local panel = CreateFrame("Frame", "MNProfilesPanel")
    panel.name = "Profiles"
    panel.parent = "Mage Nuggets"
    -- Registration is deferred so Profiles is always the final Mage Nuggets tab.
    -- MNTabOrder.lua registers it after all legacy and class pages.

    local scroll = CreateFrame("ScrollFrame", "MNProfilesScrollFrame", panel, "UIPanelScrollFrameTemplate")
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

    local content = CreateFrame("Frame", "MNProfilesContent", scroll)
    content:SetWidth(420)
    content:SetHeight(535)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, width, height)
        content:SetWidth(math.max(320, (tonumber(width) or 420) - 4))
        local bar = _G[self:GetName() .. "ScrollBar"]
        if bar then
            local range = self:GetVerticalScrollRange() or 0
            if range > 1 then bar:Show() else bar:Hide() end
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
    title:SetText("Mage Nuggets Profiles")

    local description = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    description:SetWidth(360)
    description:SetJustifyH("LEFT")
    description:SetText("Profiles store Mage Nuggets settings and movable-frame positions. The main profile is Default. New profiles are created as copies of the current profile.")

    local current = content:CreateFontString("MNProfilesCurrentText", "ARTWORK", "GameFontNormal")
    current:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -18)

    local dropdownLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    dropdownLabel:SetPoint("TOPLEFT", current, "BOTTOMLEFT", 0, -22)
    dropdownLabel:SetText("Select profile")

    local dropdown = CreateFrame("Frame", "MNProfilesDropdown", content, "UIDropDownMenuTemplate")
    dropdown:SetPoint("TOPLEFT", dropdownLabel, "BOTTOMLEFT", -16, -4)
    UIDropDownMenu_SetWidth(dropdown, 220)

    UIDropDownMenu_Initialize(dropdown, function()
        local profiles = MN_ProfileDB and MN_ProfileDB:GetProfiles() or { "Default" }
        table.sort(profiles)
        for _, profileName in ipairs(profiles) do
            local selectedProfile = profileName
            local info = UIDropDownMenu_CreateInfo()
            info.text = selectedProfile
            info.value = selectedProfile
            info.checked = MN_ProfileDB and selectedProfile == MN_ProfileDB:GetCurrentProfile()
            info.func = function()
                MNProfiles_SetProfile(selectedProfile, true)
            end
            UIDropDownMenu_AddButton(info)
        end
    end)

    local nameLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    nameLabel:SetPoint("TOPLEFT", dropdown, "BOTTOMLEFT", 16, -18)
    nameLabel:SetText("Copy current profile as")

    local editBox = CreateFrame("EditBox", "MNProfilesNameEditBox", content, "InputBoxTemplate")
    editBox:SetAutoFocus(false)
    editBox:SetWidth(220)
    editBox:SetHeight(20)
    editBox:SetPoint("TOPLEFT", nameLabel, "BOTTOMLEFT", 4, -8)
    editBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    editBox:SetScript("OnEnterPressed", function(self)
        MNProfiles_CreateProfile(self:GetText())
        self:SetText("")
        self:ClearFocus()
        MN_RefreshProfileUI()
    end)

    local createButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    createButton:SetWidth(125)
    createButton:SetHeight(22)
    createButton:SetPoint("LEFT", editBox, "RIGHT", 10, 0)
    createButton:SetText("Create Copy")
    createButton:SetScript("OnClick", function()
        MNProfiles_CreateProfile(editBox:GetText())
        editBox:SetText("")
        editBox:ClearFocus()
        MN_RefreshProfileUI()
    end)

    local renameLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    renameLabel:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", -4, -22)
    renameLabel:SetText("Rename current profile")

    local renameBox = CreateFrame("EditBox", "MNProfilesRenameEditBox", content, "InputBoxTemplate")
    renameBox:SetAutoFocus(false)
    renameBox:SetWidth(220)
    renameBox:SetHeight(20)
    renameBox:SetPoint("TOPLEFT", renameLabel, "BOTTOMLEFT", 4, -8)
    renameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    renameBox:SetScript("OnEnterPressed", function(self)
        if MNProfiles_RenameProfile(self:GetText()) then self:SetText("") end
        self:ClearFocus()
        MN_RefreshProfileUI()
    end)

    local renameButton = CreateFrame("Button", "MNProfilesRenameButton", content, "UIPanelButtonTemplate")
    renameButton:SetWidth(125)
    renameButton:SetHeight(22)
    renameButton:SetPoint("LEFT", renameBox, "RIGHT", 10, 0)
    renameButton:SetText("Rename Current")
    renameButton:SetScript("OnClick", function()
        if MNProfiles_RenameProfile(renameBox:GetText()) then renameBox:SetText("") end
        renameBox:ClearFocus()
        MN_RefreshProfileUI()
    end)

    local defaultButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    defaultButton:SetWidth(125)
    defaultButton:SetHeight(22)
    defaultButton:SetPoint("TOPLEFT", renameBox, "BOTTOMLEFT", -4, -20)
    defaultButton:SetText("Load Default")
    defaultButton:SetScript("OnClick", function()
        MNProfiles_SetProfile("Default", true)
    end)

    local deleteButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    deleteButton:SetWidth(125)
    deleteButton:SetHeight(22)
    deleteButton:SetPoint("LEFT", defaultButton, "RIGHT", 10, 0)
    deleteButton:SetText("Delete Current")
    deleteButton:SetScript("OnClick", function()
        if MN_ProfileDB then
            MNProfiles_DeleteProfile(MN_ProfileDB:GetCurrentProfile())
            MN_RefreshProfileUI()
        end
    end)

    local resetButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    resetButton:SetWidth(160)
    resetButton:SetHeight(22)
    resetButton:SetPoint("TOPLEFT", defaultButton, "BOTTOMLEFT", 0, -14)
    resetButton:SetText("Reset Frame Positions")
    resetButton:SetScript("OnClick", function()
        MNProfiles_ResetPositions()
    end)

    local rescueButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    rescueButton:SetWidth(160)
    rescueButton:SetHeight(22)
    rescueButton:SetPoint("LEFT", resetButton, "RIGHT", 10, 0)
    rescueButton:SetText("Rescue Off-Screen")
    rescueButton:SetScript("OnClick", function()
        MNProfiles_RescueOffScreenFrames()
    end)

    local note = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", 0, -18)
    note:SetWidth(360)
    note:SetJustifyH("LEFT")
    note:SetText("Frame coordinates are stored inside the active Mage Nuggets profile instead of relying on Blizzard's layout cache. The main Default profile cannot be renamed or deleted; copied profiles can be renamed freely.")

    panel:SetScript("OnShow", function()
        MN_RefreshProfileUI()
    end)

    MN_ProfileUIReady = true
    MN_RefreshProfileUI()
end

local function MN_WrapSlashHandler()
    if MN_SlashWrapped then
        return
    end
    local oldHandler = SlashCmdList and SlashCmdList["MAGENUGGETS_SLASHCMD"]
    if not oldHandler then
        return
    end
    SlashCmdList["MAGENUGGETS_SLASHCMD"] = function(message)
        if MNProfiles_HandleSlash(message) then
            return
        end
        oldHandler(message)
        if MN_Trim(message) == "" then
            MN_Print("/magenuggets profiles (Profile options)")
        end
    end
    MN_SlashWrapped = true
end


function MNProfiles_RegisterOptionsPanel()
    if MN_ProfilePanelRegistered then
        return
    end
    if not MNProfilesPanel then
        MN_CreateProfilesPanel()
    end
    if MNProfilesPanel then
        InterfaceOptions_AddCategory(MNProfilesPanel)
        MN_ProfilePanelRegistered = true
    end
end

function MNProfiles_Initialize()
    if MN_ProfilesInitialized then
        return
    end

    local legacySettings = MN_CopyTable(MageNugz or {}, {})
    local existingDatabase = type(MageNuggetsDB) == "table"
    local alreadyMigrated = existingDatabase and MageNuggetsDB.MNForkMigrationVersion

    MN_ProfileDB = LibStub("AceDB-3.0"):New("MageNuggetsDB", nil, "Default")

    -- The first fork startup imports the user's pre-fork per-character settings
    -- into the main Default profile instead of discarding their setup.
    if not alreadyMigrated then
        MN_ProfileDB:SetProfile("Default")
        MageNugz = MN_ProfileDB.profile
        MN_ClearTable(MageNugz)
        MN_CopyTable(legacySettings, MageNugz)
        MageNuggetsDB.MNForkMigrationVersion = 1
    else
        MageNugz = MN_ProfileDB.profile
    end

    MageNugz.framePositions = MageNugz.framePositions or {}

    MN_ProfilesInitialized = true
    MN_HookMovableFrames()
    MN_CreateProfilesPanel()
    MN_WrapSlashHandler()
end

function MNProfiles_OnPlayerEnteringWorld()
    if not MN_ProfilesInitialized then
        MNProfiles_Initialize()
    end

    -- Delay the one-time position migration until PLAYER_ENTERING_WORLD. By
    -- this point the client has had the opportunity to apply any surviving
    -- layout-cache coordinates from the original addon. Capture those before
    -- taking ownership of positioning ourselves.
    if not MageNuggetsDB.MNPositionMigrationVersion then
        MN_CaptureCurrentFramePositionsIfMissing()
        MageNuggetsDB.MNPositionMigrationVersion = 1
    end

    MNProfiles_RestoreFramePositions()
    MNProfiles_ApplyFrameManagementSettings()
end
