local RingMenu_AddonName, RingMenu = ...
local Masque, MasqueVersion = LibStub("Masque", true)

local RingMenu_globalConfigDefault = {
    numRings = 1,
    allowMultipleOpenRings = false,
}

local RingMenu_ringConfigDefault = {
    name = nil,
    keyBind = nil,
    closeOnClick = true,
    radius = 100,
    angle = 0,
    firstSlot = 13,
    numSlots = 12,
    backdropScale = 1.5,
    backdropColor = {
        r = 0.0,
        g = 0.0,
        b = 0.0,
        a = 0.5,
    },
}

local RingMenu_globalStateDefault = {
}

local RingMenu_ringStateDefault = {
}

-- Global variables for settings and ring state.
-- These will be updated with actual values in ADDON_LOADED.
RingMenu_globalConfig = {}
RingMenu_ringConfig = {}
RingMenu.globalState = {}
RingMenu.ringState = {}

function RingMenu_AddRing()
    RingMenu_globalConfig.numRings = RingMenu_globalConfig.numRings + 1
    local ringID = RingMenu_globalConfig.numRings
    RingMenu_ringConfig[ringID] = RingMenu.deep_copy(RingMenu_ringConfigDefault)
    RingMenu.ringState = RingMenu.deep_copy(RingMenu_ringStateDefault)
    RingMenu_UpdateAllRings()
    return ringID
end

function RingMenu_RemoveRing(ringID)
    table.remove(RingMenu_ringConfig, ringID)
    table.remove(RingMenu.ringState, ringID)
    RingMenu_globalConfig.numRings = RingMenu_globalConfig.numRings - 1
    RingMenu_UpdateAllRings()
end

function RingMenu_UpdateRing(ringID)
    -- Lazy-init of the ringFrame array
    RingMenu.ringFrame = RingMenu.ringFrame or {}

    local config = RingMenu_ringConfig[ringID] -- required for further setup

    if not RingMenu.ringFrame[ringID] then
        -- Lazy-init of the ringFrame itself
        RingMenu.ringFrame[ringID] = CreateFrame("Frame", "RingMenuRingFrame" .. ringID, UIParent, "SecureHandlerShowHideTemplate")
        local rf = RingMenu.ringFrame[ringID]
        rf.ringID = ringID

        -- Backdrop texture
        rf.backdrop = rf:CreateTexture(rf:GetName() .. "Backdrop", "BACKGROUND")
        rf.backdrop:SetPoint("BOTTOMLEFT", rf, "BOTTOMLEFT")
        rf.backdrop:SetPoint("TOPRIGHT", rf, "TOPRIGHT")
        rf.backdrop:SetTexture("Interface\\AddOns\\RingMenu\\RingMenuBackdrop.tga")

        -- An invisible button used as a secure handler for
        -- (a) responding to CLICK RingMenuToggleRing*:LeftButton binding events on a secure path
        -- (b) running secure event responses for the ring button OnClick event
        rf.toggleButton = CreateFrame("Button", "RingMenuToggleRing" .. ringID, rf, "SecureHandlerMouseUpDownTemplate")
        rf.toggleButton:SetAttribute("downbutton", "")
        rf.toggleButton:SetFrameRef("UIParent", UIParent)
        rf.toggleButton:SetAttribute("_onmousedown", [[ -- (self, button)
            local rf = self:GetParent()
            local numRings = self:GetAttribute("numRings")
            local allowMultipleOpenRings = self:GetAttribute("allowMultipleOpenRings")
            local UIParent = self:GetFrameRef("UIParent")

            if rf:IsShown() then
                rf:Hide()
            else
                 if not allowMultipleOpenRings then
                    for ringID = 1, numRings do
                        local rfOther = self:GetFrameRef("ringFrame" .. ringID)
                        if rfOther then
                            rfOther:Hide()
                        end
                    end
                end
                local relx, rely = UIParent:GetMousePosition()
                local x = relx * UIParent:GetWidth()
                local y = rely * UIParent:GetHeight()
                rf:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
                rf:Show()
            end
        ]])

        rf:Hide()
    end
    local rf = RingMenu.ringFrame[ringID]

    local frameSize = 2 * config.radius * config.backdropScale
    rf:SetSize(frameSize, frameSize)
    rf.backdrop:SetVertexColor(config.backdropColor.r, config.backdropColor.g, config.backdropColor.b, config.backdropColor.a)
    rf.toggleButton:SetAttribute("allowMultipleOpenRings", RingMenu_globalConfig.allowMultipleOpenRings)
    rf:SetAttribute("closeOnClick", config.closeOnClick)

    -- Lazy-init this ringFrame's buttons
    rf.button = rf.button or {}
    for buttonID = 1, (config.numSlots or 1) do
        if not rf.button[buttonID] then
            rf.button[buttonID] = CreateFrame("CheckButton", "RingMenuRingFrame" .. ringID .. "Button" .. buttonID, rf, "ActionBarButtonTemplate")
            if Masque then
                local masqueRing = Masque:Group("RingMenu")
                masqueRing:AddButton(rf.button[buttonID])
            end
            local button = rf.button[buttonID]
            button.ringID = ringID
            button.buttonID = buttonID

            button:HookScript("OnClick", function(self)
                local rf = self:GetParent()
                local closeOnClick = rf:GetAttribute("closeOnClick")
                if closeOnClick then
                    -- Defer hide to let the action execute first
                    C_Timer.After(.1, function()
                        rf:Hide()
                    end)
                end
            end)
        end
        local button = rf.button[buttonID]

        local angle = 2 * math.pi * (0.25 - (buttonID - 1) / config.numSlots - config.angle / 360.0)
        local posX = config.radius * math.cos(angle)
        local posY = config.radius * math.sin(angle)
        button:SetPoint("CENTER", rf, "CENTER", posX, posY)
        button:SetAttribute("type", "action")
        local firstSlot = config.firstSlot or 1
        local buttonSlot = firstSlot + buttonID - 1
        button:SetAttribute("action", buttonSlot)
    end
    -- Hide unused buttons
    for id, button in ipairs(rf.button) do
        if id > config.numSlots then
            button:Hide()
        end
    end
end

function RingMenu_UpdateRingCrossReferences()
    for ringID = 1, RingMenu_globalConfig.numRings do
        local rf = RingMenu.ringFrame[ringID]
        for ringIDOther = 1, RingMenu_globalConfig.numRings do
            local rfOther = RingMenu.ringFrame[ringIDOther]
            if rfOther then
                rf.toggleButton:SetFrameRef("RingFrame" .. ringIDOther, rfOther)
            end
        end
        rf.toggleButton:SetAttribute("numRings", RingMenu_globalConfig.numRings)
    end
end

function RingMenu_UpdateAllRings()
    for ringID = 1, RingMenu_globalConfig.numRings do
        RingMenu_UpdateRing(ringID)
    end
    RingMenu_UpdateRingCrossReferences()
end

-- The main frame is used only to respond to global events
RingMenu.mainFrame = CreateFrame("Frame")
RingMenu.mainFrame.OnEvent = function (self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == RingMenu_AddonName then
        -- Update empty fields in settings with default values
        RingMenu_globalConfig = RingMenu_globalConfig or {}
        RingMenu.update_with_defaults(RingMenu_globalConfig, RingMenu_globalConfigDefault)
        for ringID = 1, RingMenu_globalConfig.numRings do
            RingMenu_ringConfig[ringID] = RingMenu_ringConfig[ringID] or {}
            RingMenu.update_with_defaults(RingMenu_ringConfig[ringID], RingMenu_ringConfigDefault)
        end

        -- Init state
        RingMenu.globalState = RingMenu.deep_copy(RingMenu_globalStateDefault)
        for ringID = 1, RingMenu_globalConfig.numRings do
            RingMenu.ringState[ringID] = RingMenu.deep_copy(RingMenu_ringStateDefault)
        end

        RingMenu_UpdateAllRings()

        -- Restore saved keybindings to WoW's binding system
        if RingMenu.restoreAllSavedKeyBinds then
            RingMenu.restoreAllSavedKeyBinds()
        end

        -- Init options panel
        if RingMenuOptions_SetupPanel then
            local success, err = pcall(RingMenuOptions_SetupPanel)
            if not success then
                print("RingMenu: Error setting up options panel: " .. tostring(err))
                -- Also output to error frame if available
                if geterrorhandler then
                    local oldHandler = geterrorhandler()
                    oldHandler("RingMenu panel setup error: " .. tostring(err))
                end
            else
                print("RingMenu: Options panel initialized successfully")
            end
        else
            print("RingMenu: RingMenuOptions_SetupPanel function not found")
        end
    end
end
RingMenu.mainFrame:RegisterEvent("ADDON_LOADED")
RingMenu.mainFrame:SetScript("OnEvent", RingMenu.mainFrame.OnEvent)

SLASH_RINGMENU1 = '/ringmenu'
function SlashCmdList.RINGMENU(msg, editBox)
    msg = msg:trim()

    -- Try to open the options panel if available
    if _G["RingMenuOptionsPanel"] then
        local panel = _G["RingMenuOptionsPanel"]
        if panel:IsShown() then
            panel:Hide()
        else
            panel:Show()
        end
        return
    end

    -- Fallback to command-line interface
    if msg == "" or msg == "help" then
        print("|cFF00FF00RingMenu|r - Configuration Help")
        print("  |cFFFFFF00/ringmenu|r - Toggle options panel")
        print("  |cFFFFFF00/ringmenu help|r - Show this help")
        print("  |cFFFFFF00/ringmenu radius <num>|r - Set ring radius (default: 100)")
        print("  |cFFFFFF00/ringmenu slots <num>|r - Set number of buttons (1-24)")
        print("  |cFFFFFF00/ringmenu angle <num>|r - Set ring angle in degrees (0-360)")
        print("  |cFFFFFF00/ringmenu firstslot <num>|r - Set first action slot (1-120)")
        print("  |cFFFFFF00/ringmenu closeonclick|r - Toggle close on click")
        print("  |cFFFFFF00/ringmenu multiopen|r - Toggle allow multiple rings open")
        return
    end

    local command, arg = msg:match("^(%S+)%s*(.*)$")
    command = (command or ""):lower()

    if command == "" then
        -- Show current settings
        print("|cFF00FF00RingMenu v" .. (GetAddOnMetadata("RingMenu", "Version") or "?") .. "|r - Current Settings")
        print("  Radius: " .. RingMenu_ringConfig[1].radius .. " px")
        print("  Buttons: " .. RingMenu_ringConfig[1].numSlots)
        print("  Angle: " .. RingMenu_ringConfig[1].angle .. "°")
        print("  First Slot: " .. RingMenu_ringConfig[1].firstSlot)
        print("  Close on Click: " .. tostring(RingMenu_ringConfig[1].closeOnClick))
        print("  Multi-Open: " .. tostring(RingMenu_globalConfig.allowMultipleOpenRings))
        print("Type |cFFFFFF00/ringmenu help|r for more options")
        return
    end

    if command == "radius" then
        local val = tonumber(arg)
        if val then
            RingMenu_ringConfig[1].radius = val
            RingMenu_UpdateRing(1)
            print("Ring radius set to " .. val .. " px")
        else
            print("Usage: /ringmenu radius <number>")
        end
    elseif command == "slots" then
        local val = tonumber(arg)
        if val and val >= 1 and val <= 24 then
            RingMenu_ringConfig[1].numSlots = val
            RingMenu_UpdateRing(1)
            print("Number of buttons set to " .. val)
        else
            print("Usage: /ringmenu slots <1-24>")
        end
    elseif command == "angle" then
        local val = tonumber(arg)
        if val then
            RingMenu_ringConfig[1].angle = val % 360
            RingMenu_UpdateRing(1)
            print("Ring angle set to " .. RingMenu_ringConfig[1].angle .. "°")
        else
            print("Usage: /ringmenu angle <0-360>")
        end
    elseif command == "firstslot" then
        local val = tonumber(arg)
        if val and val >= 1 and val <= 120 then
            RingMenu_ringConfig[1].firstSlot = val
            RingMenu_UpdateRing(1)
            print("First slot set to " .. val)
        else
            print("Usage: /ringmenu firstslot <1-120>")
        end
    elseif command == "closeonclick" then
        RingMenu_ringConfig[1].closeOnClick = not RingMenu_ringConfig[1].closeOnClick
        RingMenu_UpdateRing(1)
        print("Close on click: " .. tostring(RingMenu_ringConfig[1].closeOnClick))
    elseif command == "multiopen" then
        RingMenu_globalConfig.allowMultipleOpenRings = not RingMenu_globalConfig.allowMultipleOpenRings
        print("Allow multiple open rings: " .. tostring(RingMenu_globalConfig.allowMultipleOpenRings))
    else
        print("Unknown command: " .. command)
        print("Type |cFFFFFF00/ringmenu help|r for available commands")
    end
end
