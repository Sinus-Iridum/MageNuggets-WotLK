-- Mage Nuggets fork Interface Options ordering.
-- Options is registered first by the legacy options builder; Profiles is
-- deferred here so it remains the final Mage Nuggets child page.

local MNTabOrderRegistered = false

local function MNTabOrder_RegisterTail()
    if MNTabOrderRegistered then
        return
    end

    if MNProfiles_RegisterOptionsPanel then
        MNProfiles_RegisterOptionsPanel()
    end

    MNTabOrderRegistered = true
end

local frame = CreateFrame("Frame", "MNTabOrderEventFrame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName ~= "MageNuggets" then
            return
        end
        MNTabOrder_RegisterTail()
    elseif event == "PLAYER_ENTERING_WORLD" then
        MNTabOrder_RegisterTail()
    end
end)

MNTabOrder_RegisterTail()
