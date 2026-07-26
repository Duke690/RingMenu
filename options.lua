local RingMenu_AddonName, RingMenu = ...

local function getRingBindingCommand(ringID)
    local ringFrame = RingMenu.ringFrame[ringID]
    local toggleButton = ringFrame.toggleButton
    return "CLICK " .. toggleButton:GetName() .. ":LeftButton"
end

local function getRingBindingKeyBinds(ringID)
    local command = getRingBindingCommand(ringID)
    return { GetBindingKey(command) }
end

local function unbindAllRingBindingKeyBinds(ringID)
    local keyBinds = getRingBindingKeyBinds(ringID)
    for _, keyBind in ipairs(keyBinds) do
        SetBinding(keyBind)
    end
end

local function getRingBindingKeyBindsText(ringID)
    local keyBinds = getRingBindingKeyBinds(ringID)
    if #keyBinds > 0 then
        return GetBindingText(keyBinds[1])
    else
        return "(not bound)"
    end
end

local function getRingDropdownText(ringID)
    local ringName = RingMenu_ringConfig[ringID].name
    local bindingText = getRingBindingKeyBindsText(ringID)
    if ringName and strlen(ringName) > 0 then
        return bindingText .. ": " .. ringName
    else
        return bindingText
    end
end

local function restoreAllSavedKeyBinds()
    for ringID = 1, RingMenu_globalConfig.numRings do
        local ringConfig = RingMenu_ringConfig[ringID]
        if ringConfig.keyBind then
            SetBinding(ringConfig.keyBind, getRingBindingCommand(ringID))
        end
    end
    -- Attempt to save bindings if the functions exist (Retail only)
    if AttemptToSaveBindings and GetCurrentBindingSet then
        AttemptToSaveBindings(GetCurrentBindingSet())
    end
end

-- Expose for external use (e.g., from main.lua on ADDON_LOADED)
RingMenu.restoreAllSavedKeyBinds = restoreAllSavedKeyBinds

function RingMenuOptionsPanel_AddRing()
    PlaySound(624) -- GAMEGENERICBUTTONPRESS
    local ringPanel = _G["RingMenuOptionsPanelRingConfig"]
    local ringID = RingMenu_AddRing()
    RingMenuOptionsPanel.currentRingID = ringID
    RingMenu_UpdateAllRings()
    ringPanel.refresh()
end

function RingMenuOptionsPanel_RemoveRing()
    PlaySound(624) -- GAMEGENERICBUTTONPRESS
    if RingMenu_globalConfig.numRings <= 1 then
        PlaySound(847) -- igQuestFailed
        return
    end

    local ringPanel = _G["RingMenuOptionsPanelRingConfig"]

    unbindAllRingBindingKeyBinds(RingMenuOptionsPanel.currentRingID)
    RingMenu_RemoveRing(RingMenuOptionsPanel.currentRingID)
    if RingMenuOptionsPanel.currentRingID > RingMenu_globalConfig.numRings then
        RingMenuOptionsPanel.currentRingID = RingMenu_globalConfig.numRings
    end

    restoreAllSavedKeyBinds()
    RingMenu_UpdateAllRings()
    ringPanel.refresh()
end

RingMenu.ringConfigWidgets = {
    {
        name = "keyBind",
        label = "Key Binding",
        widgetType = "keyBind",
    },
    {
        name = "name",
        label = "Name",
        widgetType = "text",
    },
    {
        name = "firstSlot",
        label = "First Button Slot",
        widgetType = "number",
        tooltip = "The action button slot that is used for the first button in the RingMenu.",
    },
    {
        name = "numSlots",
        label = "Number of Buttons",
        widgetType = "slider",
        min = 1, max = 24, labelSuffix = "", valueStep = 1,
    },
    {
        name = "closeOnClick",
        label = "Close on Click",
        widgetType = "checkbox",
    },
    {
        name = "backdropColor",
        label = "Backdrop Color",
        widgetType = "color",
    },
    {
        name = "radius",
        label = "Radius",
        widgetType = "slider",
        min = 0, max = 300, labelSuffix = " px", valueStep = 1,
    },
    {
        name = "angle",
        label = "Angle",
        widgetType = "slider",
        min = 0, max = 360, labelSuffix = " °", valueStep = 1,
    },
}

function RingMenuOptions_SetupPanel()
    local panel = _G["RingMenuOptionsPanel"]
    local ringPanel = _G["RingMenuOptionsPanelRingConfig"]
    local ringDropdown = _G["RingMenuOptionsPanelRingDropDown"]

    if not panel or not ringPanel or not ringDropdown then
        return
    end

    -- Initialize current ring ID
    RingMenuOptionsPanel.currentRingID = 1

    -- Backup table to store original config before editing (for Cancel functionality)
    local backupConfig = {}

    -- Setup the drop down menu (retail only)
    if UIDropDownMenu_Initialize then
        function ringDropdown.Clicked(self, ringID, arg2, checked)
            if RingMenuOptionsPanel.currentRingID ~= ringID then
                -- Save backup when switching rings
                if not backupConfig[ringID] then
                    backupConfig[ringID] = RingMenu.deep_copy(RingMenu_ringConfig[ringID])
                end
            end
            RingMenuOptionsPanel.currentRingID = ringID
            ringPanel.refresh()
        end

        function ringDropdown.Menu()
            for ringID = 1, RingMenu_globalConfig.numRings do
                local info = UIDropDownMenu_CreateInfo()
                info.text = getRingDropdownText(ringID)
                info.value = ringID
                info.checked = (ringID == RingMenuOptionsPanel.currentRingID)
                info.func = ringDropdown.Clicked
                info.arg1 = ringID
                UIDropDownMenu_AddButton(info)
            end
        end
        UIDropDownMenu_Initialize(ringDropdown, ringDropdown.Menu)
        UIDropDownMenu_SetWidth(ringDropdown, 200)
        UIDropDownMenu_JustifyText(ringDropdown, "LEFT")
        UIDropDownMenu_SetText(ringDropdown, getRingDropdownText(RingMenuOptionsPanel.currentRingID))
    end

    -- Setup the per-ring configuration panel

    local function appendWidget(parent, child, rowPadding)
        child:SetParent(parent)
        if parent.lastWidget then
            child:SetPoint("TOPLEFT", parent.lastWidget, "BOTTOMLEFT", 0, -rowPadding)
        else
            child:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -16)
        end
        parent.lastWidget = child
    end

    local labelWidth = 160
    local widgetWidth = 180
    local columnPadding = 0
    local rowPadding = 24

    local function refreshWidget(widget)
        local widgetFrame = widget.widgetFrame
        if widgetFrame then
            local ringID = RingMenuOptionsPanel.currentRingID
            -- Use actual config (changes are applied immediately now)
            local settingsTable = RingMenu_ringConfig[ringID]
            local settingsField = widget.name
            local value = settingsTable[settingsField]
            if widget.widgetType == "slider" then
                widgetFrame:SetValue(value)
            elseif widget.widgetType == "checkbox" then
                widgetFrame:SetChecked(value)
            elseif widget.widgetType == "text" then
                widgetFrame:SetText(value or "")
                widgetFrame:SetCursorPosition(0) -- Fix to scroll the text field to the left
                widgetFrame:ClearFocus()
            elseif widget.widgetType == "number" then
                widgetFrame:SetText(value or 0)
                widgetFrame:SetCursorPosition(0) -- Fix to scroll the text field to the left
                widgetFrame:ClearFocus()
            elseif widget.widgetType == "keyBind" then
                -- Show the keybind value from config with proper formatting
                local displayText = "(not bound)"
                if value and value ~= "" then
                    if GetBindingText then
                        displayText = GetBindingText(value) or value
                    else
                        -- Fallback: format it ourselves if GetBindingText doesn't exist
                        -- Convert "SHIFT-SPACE" to "Shift-Space"
                        local function capitalizeEach(str)
                            return str:gsub("(%w)(%w*)", function(first, rest)
                                return first:upper() .. rest:lower()
                            end)
                        end
                        displayText = capitalizeEach(value)
                    end
                end
                widgetFrame:SetText(displayText)
            else
                print("Unexpected widget type " .. widget.widgetType)
            end
        end
    end

    -- This updates the actual config immediately and applies the change
    local function widgetChanged(widget, value)
        local ringID = RingMenuOptionsPanel.currentRingID

        -- Save backup on first change for this ring
        if not backupConfig[ringID] then
            backupConfig[ringID] = RingMenu.deep_copy(RingMenu_ringConfig[ringID])
        end

        -- Apply change immediately to actual config
        RingMenu_ringConfig[ringID][widget.name] = value
        RingMenu_UpdateRing(ringID)

        -- Refresh the widget display to show the new value
        refreshWidget(widget)

        -- Update dropdown text to reflect changes
        if UIDropDownMenu_SetText then
            UIDropDownMenu_SetText(ringDropdown, getRingDropdownText(ringID))
        end
    end

    -- Save changes (all changes already applied immediately, just clear backup)
    local function saveChanges()
        -- Everything was applied immediately, so just clear the backup
        backupConfig = {}
    end

    -- Discard changes and restore original config
    local function cancelChanges()
        local ringID = RingMenuOptionsPanel.currentRingID
        if backupConfig[ringID] then
            local oldKeyBind = backupConfig[ringID].keyBind
            local currentKeyBind = RingMenu_ringConfig[ringID].keyBind

            -- Restore from backup
            RingMenu_ringConfig[ringID] = backupConfig[ringID]
            RingMenu_UpdateRing(ringID)
            ringPanel.refresh()

            -- Restore old keybinding to WoW if it changed
            if currentKeyBind ~= oldKeyBind then
                unbindAllRingBindingKeyBinds(ringID)
                if oldKeyBind then
                    SetBinding(oldKeyBind, getRingBindingCommand(ringID))
                end
                if AttemptToSaveBindings and GetCurrentBindingSet then
                    AttemptToSaveBindings(GetCurrentBindingSet())
                end
            end
        end
        backupConfig = {}
    end

    local function sliderOnValueChanged(self, value, isUserInput)
        local widget = self.widget
        local label = _G[self:GetName() .. "Text"]
        local suffix = widget.labelSuffix or ""
        label:SetText(value .. suffix)

        if isUserInput then
            widgetChanged(widget, value)
        end
    end

    local function checkboxOnClick(self)
        local widget = self.widget
        local value = (not not self:GetChecked())
        widgetChanged(widget, value)
    end

    local function textOnValueChanged(self, isUserInput)
        if not isUserInput then
            return
        end
        local widget = self.widget
        local value = self:GetText()
        widgetChanged(widget, value)
    end

    local function numberOnValueChanged(self, isUserInput)
        if not isUserInput then
            return
        end
        local widget = self.widget
        local value = tonumber(self:GetText())
        widgetChanged(widget, value)
    end

    local keyBindHandler
    if CustomBindingHandler then
        keyBindHandler = CustomBindingHandler:CreateHandler("RingMenuToggle")
    end

    local function keyBindOnBindingCompleted(self, completedSuccessfully, keys)
        if completedSuccessfully then
            if keys then
                local ringID = RingMenuOptionsPanel.currentRingID
                if ringID then
                    -- Workaround: Sanitize modifier key names
                    local metaKeyMap = {
                        ['LALT'] = 'ALT',
                        ['RALT'] = 'ALT',
                        ['LCTRL'] = 'CTRL',
                        ['RCTRL'] = 'CTRL',
                        ['LSHIFT'] = 'SHIFT',
                        ['RSHIFT'] = 'SHIFT',
                    }
                    for i, k in pairs(keys) do
                        keys[i] = metaKeyMap[k] or k
                    end

                    -- Build keyBind string manually since CreateKeyChordStringFromTable doesn't exist in Classic
                    local keyBind
                    if CreateKeyChordStringFromTable then
                        keyBind = CreateKeyChordStringFromTable(keys)
                    else
                        -- Manual construction: join keys with dashes
                        keyBind = table.concat(keys, "-")
                    end

                    -- Store the old binding before updating
                    local oldKeyBind = RingMenu_ringConfig[ringID].keyBind

                    -- Update config immediately
                    if self.widget and widgetChanged then
                        widgetChanged(self.widget, keyBind)
                    end

                    -- Apply to WoW's binding system immediately
                    unbindAllRingBindingKeyBinds(ringID)
                    if keyBind then
                        SetBinding(keyBind, getRingBindingCommand(ringID))
                    end
                    if AttemptToSaveBindings and GetCurrentBindingSet then
                        AttemptToSaveBindings(GetCurrentBindingSet())
                    end

                    -- Update button text with the new keybinding
                    if self and self.SetText then
                        local displayText = GetBindingText(keyBind) or keyBind
                        self:SetText(displayText)
                    end
                    return
                end
            end
        end
        -- Only show from WoW bindings if not in the middle of binding
        local keyBindText = getRingBindingKeyBindsText(RingMenuOptionsPanel.currentRingID)
        if self and self.SetText and keyBindText then
            self:SetText(keyBindText)
        end
    end

    for _, widget in ipairs(RingMenu.ringConfigWidgets) do
        -- Skip color widgets in Classic Era
        if widget.widgetType ~= "color" then

        local label = ringPanel:CreateFontString(ringPanel:GetName() .. "Label" .. widget.name, "ARTWORK", "GameFontNormal")
        label:SetText(widget.label)
        label:SetWidth(labelWidth)
        label:SetJustifyH("LEFT")
        appendWidget(ringPanel, label, rowPadding)

        local widgetFrame = nil

        if widget.widgetType == "slider" then
            -- Create basic slider (templates may not exist in Classic)
            widgetFrame = CreateFrame("Slider", ringPanel:GetName() .. "Widget" .. widget.name, ringPanel)
            widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding, 0)
            widgetFrame:SetWidth(widgetWidth)
            widgetFrame:SetHeight(17)
            widgetFrame:SetOrientation("HORIZONTAL")
            widgetFrame:SetMinMaxValues(widget.min, widget.max)
            if widget.valueStep then
                widgetFrame:SetValueStep(widget.valueStep)
                widgetFrame:SetObeyStepOnDrag(true)
            end
            widgetFrame:SetValue(widget.min)

            -- Create background texture for the slider track
            local bgTexture = widgetFrame:CreateTexture(nil, "BACKGROUND")
            bgTexture:SetTexture("Interface/Tooltips/UI-Tooltip-Background")
            bgTexture:SetAllPoints()
            bgTexture:SetVertexColor(0.2, 0.2, 0.2, 0.8)

            -- Set slider thumb texture
            local thumbTexture = widgetFrame:CreateTexture(nil, "ARTWORK")
            thumbTexture:SetTexture("Interface/Buttons/UI-SliderBar-Button-Horizontal")
            thumbTexture:SetSize(32, 32)
            widgetFrame:SetThumbTexture(thumbTexture)

            -- Create text, low/high labels if they don't exist from template
            if not _G[widgetFrame:GetName().."Text"] then
                local textLabel = widgetFrame:CreateFontString(widgetFrame:GetName() .. "Text", "ARTWORK", "GameFontNormal")
                textLabel:SetPoint("TOP", widgetFrame, "BOTTOM", 0, -5)
                textLabel:SetFontObject(GameFontNormalSmall)
            end
            if not _G[widgetFrame:GetName().."Low"] then
                local lowLabel = widgetFrame:CreateFontString(widgetFrame:GetName() .. "Low", "ARTWORK", "GameFontNormal")
                lowLabel:SetPoint("BOTTOMLEFT", widgetFrame, "TOPLEFT", 0, 5)
                lowLabel:SetFontObject(GameFontNormalSmall)
            end
            if not _G[widgetFrame:GetName().."High"] then
                local highLabel = widgetFrame:CreateFontString(widgetFrame:GetName() .. "High", "ARTWORK", "GameFontNormal")
                highLabel:SetPoint("BOTTOMRIGHT", widgetFrame, "TOPRIGHT", 0, 5)
                highLabel:SetFontObject(GameFontNormalSmall)
            end

            local lowLabel = widget.min
            local highLabel = widget.max
            if widget.labelSuffix then
                lowLabel = lowLabel .. widget.labelSuffix
                highLabel = highLabel .. widget.labelSuffix
            end
            if _G[widgetFrame:GetName().."Low"] then
                _G[widgetFrame:GetName().."Low"]:SetText(lowLabel)
            end
            if _G[widgetFrame:GetName().."High"] then
                _G[widgetFrame:GetName().."High"]:SetText(highLabel)
            end

            widgetFrame:SetScript("OnValueChanged", sliderOnValueChanged)
        elseif widget.widgetType == "checkbox" then
            widgetFrame = CreateFrame("CheckButton", ringPanel:GetName() .. "Widget" .. widget.name, ringPanel)
            widgetFrame:SetWidth(26)
            widgetFrame:SetHeight(26)
            widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding - 2, 0)

            -- Create a background for better visibility
            local bgTexture = widgetFrame:CreateTexture(nil, "BACKGROUND")
            bgTexture:SetTexture("Interface/Buttons/UI-CheckBox-Up")
            bgTexture:SetAllPoints()
            widgetFrame:SetNormalTexture(bgTexture)

            -- Create a simple checkbox appearance
            local checkedTexture = widgetFrame:CreateTexture(nil, "ARTWORK")
            checkedTexture:SetTexture("Interface/Buttons/UI-CheckBox-Check")
            checkedTexture:SetAllPoints()
            widgetFrame:SetCheckedTexture(checkedTexture)

            local highlightTexture = widgetFrame:CreateTexture(nil, "HIGHLIGHT")
            highlightTexture:SetTexture("Interface/Buttons/UI-CheckBox-Highlight")
            highlightTexture:SetAllPoints()
            widgetFrame:SetHighlightTexture(highlightTexture)

            widgetFrame:SetScript("OnClick", checkboxOnClick)
        elseif widget.widgetType == "text" then
            widgetFrame = CreateFrame("EditBox", ringPanel:GetName() .. "Widget" .. widget.name, ringPanel, "InputBoxTemplate")
            widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding + 6, 0)
            widgetFrame:SetWidth(widgetWidth - 6)
            widgetFrame:SetHeight(20)
            widgetFrame:SetAutoFocus(false)

            widgetFrame:SetScript("OnTextChanged", textOnValueChanged)

            -- Block keyboard propagation when mouse is over the field, allow when not
            widgetFrame:SetScript("OnEnter", function(self)
                if panel.SetPropagateKeyboardInput then
                    panel:SetPropagateKeyboardInput(false)
                end
            end)
            widgetFrame:SetScript("OnLeave", function(self)
                if panel.SetPropagateKeyboardInput then
                    panel:SetPropagateKeyboardInput(true)
                end
            end)
        elseif widget.widgetType == "number" then
            widgetFrame = CreateFrame("EditBox", ringPanel:GetName() .. "Widget" .. widget.name, ringPanel, "InputBoxTemplate")
            widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding + 6, 0)
            widgetFrame:SetWidth(40)
            widgetFrame:SetHeight(20)
            widgetFrame:SetAutoFocus(false)
            widgetFrame:SetNumeric(true)
            widgetFrame:SetMaxLetters(3)

            widgetFrame:SetScript("OnTextChanged", numberOnValueChanged)

            -- Block keyboard propagation when mouse is over the field, allow when not
            widgetFrame:SetScript("OnEnter", function(self)
                if panel.SetPropagateKeyboardInput then
                    panel:SetPropagateKeyboardInput(false)
                end
            end)
            widgetFrame:SetScript("OnLeave", function(self)
                if panel.SetPropagateKeyboardInput then
                    panel:SetPropagateKeyboardInput(true)
                end
            end)
        elseif widget.widgetType == "keyBind" then
            if CustomBindingManager and keyBindHandler then
                widgetFrame = CustomBindingManager:RegisterHandlerAndCreateButton(keyBindHandler, "CustomBindingButtonTemplateWithLabel", ringPanel)
                widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding - 1, 0)
                widgetFrame:SetWidth(widgetWidth + 2)

                -- Clear focus from text input fields when keybinding starts
                widgetFrame:SetScript("OnMouseDown", function(self)
                    for _, w in ipairs(RingMenu.ringConfigWidgets) do
                        if w.widgetType == "text" or w.widgetType == "number" then
                            if w.widgetFrame then
                                w.widgetFrame:ClearFocus()
                            end
                        end
                    end
                end)

                keyBindHandler:SetOnBindingCompletedCallback(function (completedSuccessfully, keys)
                    keyBindOnBindingCompleted(widgetFrame, completedSuccessfully, keys)
                end)
            else
                -- Fallback for Classic: simple button that shows current binding
                widgetFrame = CreateFrame("Button", ringPanel:GetName() .. "Widget" .. widget.name, ringPanel, "UIPanelButtonTemplate")
                widgetFrame:SetPoint("LEFT", label, "RIGHT", columnPadding - 1, 0)
                widgetFrame:SetWidth(widgetWidth + 2)
                widgetFrame:SetHeight(22)
                widgetFrame:SetText("(not bound)")

                widgetFrame:SetScript("OnClick", function(self)
                    -- Clear focus from text input fields
                    for _, w in ipairs(RingMenu.ringConfigWidgets) do
                        if w.widgetType == "text" or w.widgetType == "number" then
                            if w.widgetFrame then
                                w.widgetFrame:ClearFocus()
                            end
                        end
                    end
                    print("RingMenu: Keybindings not supported in Classic. Use /ringmenu to access settings.")
                end)
            end
        else
            print("RingMenu: Unrecognized widget type: " .. widget.widgetType)
        end
        if widgetFrame then
            if widget.tooltip then
                widgetFrame.tooltipText = widget.tooltip
            end
            -- Establish cross-references
            widgetFrame.widget = widget
            widget.widgetFrame = widgetFrame
        end
        end -- End of skip color widgets check
    end

    function ringPanel.refresh()
        if UIDropDownMenu_SetText then
            UIDropDownMenu_SetText(ringDropdown, getRingDropdownText(RingMenuOptionsPanel.currentRingID))
        end
        for _, widget in ipairs(RingMenu.ringConfigWidgets) do
            refreshWidget(widget)
        end
    end

    -- Display the current version in the title
    local version = "?"
    if GetAddOnMetadata then
        version = GetAddOnMetadata("RingMenu", "Version") or "?"
    end
    local titleLabel = _G["RingMenuOptionsPanelTitle"]
    if titleLabel then
        titleLabel:SetText("RingMenu |cFF888888v" .. version)
    end

    panel.name = "RingMenu"
    panel.refresh = function (self)
        ringPanel.refresh()
    end
    -- panel.okay
    -- panel.cancel
    -- panel.default

    -- Make the panel movable and closable as a standalone window
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

    -- Allow closing with ESC
    panel:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then
            cancelChanges()
            self:Hide()
        else
            -- Propagate other keys to the game
            if panel.SetPropagateKeyboardInput then
                panel:SetPropagateKeyboardInput(true)
            end
        end
    end)

    -- Close button behavior
    panel:SetScript("OnHide", function(self)
        if backupConfig[RingMenuOptionsPanel.currentRingID] then
            cancelChanges()
        end
    end)

    -- Allow keyboard input to pass through to the game by default
    if panel.SetPropagateKeyboardInput then
        panel:SetPropagateKeyboardInput(true)
    end

    -- Create Save button
    local saveButton = CreateFrame("Button", "RingMenuOptionsPanelSaveButton", panel, "GameMenuButtonTemplate")
    saveButton:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, 16)
    saveButton:SetWidth(100)
    saveButton:SetHeight(22)
    saveButton:SetText("Save")
    saveButton:SetScript("OnClick", function(self)
        saveChanges()
        panel:Hide()
    end)

    -- Create Cancel button
    local cancelButton = CreateFrame("Button", "RingMenuOptionsPanelCancelButton", panel, "GameMenuButtonTemplate")
    cancelButton:SetPoint("RIGHT", saveButton, "LEFT", -8, 0)
    cancelButton:SetWidth(100)
    cancelButton:SetHeight(22)
    cancelButton:SetText("Cancel")
    cancelButton:SetScript("OnClick", function(self)
        cancelChanges()
        panel:Hide()
    end)

    -- Register with InterfaceOptions if available (Retail)
    if InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end

    -- Populate the panel with the first ring's data on initial load
    ringPanel.refresh()
end
