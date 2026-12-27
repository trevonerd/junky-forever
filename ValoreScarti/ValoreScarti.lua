local addonName, addon = ...
local coin = GetCoinTextureString or C_CurrencyInfo.GetCoinTextureString
local iconPath = "Interface\\AddOns\\ValoreScarti\\Icon"
local ink = {0.037, 0.052, 0.077, 0.98}
local raised = {0.072, 0.093, 0.126, 1}
local border = {0.26, 0.29, 0.32, 1}
local ivory = {0.93, 0.92, 0.88}
local muted = {0.66, 0.71, 0.76}
local brass = {0.95, 0.78, 0.47}
local green = {0.56, 0.87, 0.67}
local rowHeight = 42
local marks, settings, pending, hudBreakdown
local merchantOpen, openedByMerchant, showAll, optionsOpen
local queued, saleInProgress
local rows = {}

local reasons = {
    gray = "Poor quality", unusable = "Cannot use", food = "Low-level food or drink",
    oldGear = "Below equipped gear", consumables = "Low-level potion or bandage",
    scrap = "Marked by Scrap", marked = "Marked as junk",
}
local reasonOrder = {"gray", "unusable", "oldGear", "food", "consumables", "scrap", "marked"}

local function fill(parent, layer, color)
    local texture = parent:CreateTexture(nil, layer)
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(color))
    return texture
end

local function surface(frame, color)
    fill(frame, "BACKGROUND", border)
    local inner = fill(frame, "BORDER", color)
    inner:ClearAllPoints()
    inner:SetPoint("TOPLEFT", 1, -1)
    inner:SetPoint("BOTTOMRIGHT", -1, 1)
    return inner
end

local function label(parent, font, color, value)
    local line = parent:CreateFontString(nil, "OVERLAY", font)
    line:SetTextColor(unpack(color))
    line:SetText(value or "")
    return line
end

local function tooltipText(owner, title, detail, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:SetText(title, unpack(ivory))
    if detail then GameTooltip:AddLine(detail, unpack(muted)) end
    GameTooltip:Show()
end

local function leave(owner)
    if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function control(parent, width, height, value)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    local background = surface(button, raised)
    local highlight = fill(button, "HIGHLIGHT", {0.95, 0.78, 0.47, 0.12})
    highlight:SetBlendMode("ADD")
    button.caption = label(button, "GameFontHighlightSmall", ivory, value)
    button.caption:SetPoint("CENTER")
    button:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then background:SetColorTexture(0.13, 0.15, 0.18, 1) end
    end)
    button:SetScript("OnMouseUp", function() background:SetColorTexture(unpack(raised)) end)
    button:SetScript("OnEnable", function(self) self.caption:SetTextColor(unpack(ivory)) end)
    button:SetScript("OnDisable", function(self) self.caption:SetTextColor(0.48, 0.53, 0.59) end)
    return button
end

local hudPadding, hudGap, hudIconSize = 4, 4, 24
local hud = CreateFrame("Button", "ValoreScartiHUD", UIParent)
hud:SetPoint("TOP", UIParent, "TOP", 0, -26)
hud:SetMovable(true)
hud:SetClampedToScreen(true)
hud:RegisterForDrag("LeftButton")
hud:Hide()
surface(hud, ink)
fill(hud, "HIGHLIGHT", {0.95, 0.78, 0.47, 0.09})

local hudIcon = hud:CreateTexture(nil, "ARTWORK")
hudIcon:SetSize(hudIconSize, hudIconSize)
hudIcon:SetPoint("LEFT", hudPadding, 0)
hudIcon:SetTexture(iconPath)
local hudTitle = label(hud, "GameFontHighlightSmall", ivory, "Junk Value")
hudTitle:SetPoint("LEFT", hudIcon, "RIGHT", hudGap, 0)
local hudValue = label(hud, "GameFontHighlight", brass)
hudValue:SetMaxLines(1)

local function updateHud(value)
    local showTitle = settings.hudMode == "full"
    local showIcon = settings.hudMode ~= "money"
    hudTitle:SetShown(showTitle)
    hudIcon:SetShown(showIcon)
    hudValue:SetText(value)
    hudValue:ClearAllPoints()

    local width = 2 * hudPadding + hudValue:GetUnboundedStringWidth()
    if showIcon then width = width + hudIconSize + hudGap end
    if showTitle then width = width + hudTitle:GetUnboundedStringWidth() + hudGap end
    local previous = showTitle and hudTitle or showIcon and hudIcon
    if previous then
        hudValue:SetPoint("LEFT", previous, "RIGHT", hudGap, 0)
    else
        hudValue:SetPoint("LEFT", hudPadding, 0)
    end
    hud:SetSize(math.ceil(width), showIcon and hudIconSize + 4 or 22)
end

local panel = CreateFrame("Frame", "ValoreScartiPanel", UIParent)
panel:SetSize(542, 388)
panel:SetPoint("CENTER")
panel:SetFrameStrata("DIALOG")
panel:SetToplevel(true)
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:Hide()
surface(panel, ink)
table.insert(UISpecialFrames, panel:GetName())

local header = CreateFrame("Frame", nil, panel)
header:SetPoint("TOPLEFT", 1, -1)
header:SetPoint("TOPRIGHT", -1, -1)
header:SetHeight(66)
header:EnableMouse(true)
header:RegisterForDrag("LeftButton")
header:SetScript("OnDragStart", function() panel:StartMoving() end)
header:SetScript("OnDragStop", function() panel:StopMovingOrSizing() end)
fill(header, "BACKGROUND", raised)

local titleIcon = header:CreateTexture(nil, "ARTWORK")
titleIcon:SetSize(36, 36)
titleIcon:SetPoint("LEFT", 15, 0)
titleIcon:SetTexture(iconPath)
local heading = label(header, "GameFontNormalLarge", ivory, "Junk Value")
heading:SetPoint("TOPLEFT", titleIcon, "TOPRIGHT", 11, -1)
local summary = label(header, "GameFontHighlight", brass)
summary:SetPoint("BOTTOMLEFT", titleIcon, "BOTTOMRIGHT", 11, 0)
local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -3, -3)
close:SetScript("OnClick", function() panel:Hide() end)
local optionsButton = control(header, 85, 25, "Options")
optionsButton:SetPoint("RIGHT", -40, 0)

local list = CreateFrame("Frame", nil, panel)
list:SetPoint("TOPLEFT", 14, -77)
list:SetPoint("BOTTOMRIGHT", -14, 14)

local itemHead = label(list, "GameFontHighlightSmall", muted, "Item / stack")
itemHead:SetPoint("TOPLEFT", 8, -8)
local vendorHead = label(list, "GameFontHighlightSmall", muted, "Vendor")
vendorHead:SetPoint("TOPRIGHT", list, "TOPLEFT", 319, -8)
local auctionHead = label(list, "GameFontHighlightSmall", muted, "Auction estimate")
auctionHead:SetPoint("TOPRIGHT", list, "TOPLEFT", 420, -8)
local rule = list:CreateTexture(nil, "ARTWORK")
rule:SetPoint("TOPLEFT", 0, -35)
rule:SetPoint("TOPRIGHT", 0, -35)
rule:SetHeight(1)
rule:SetColorTexture(unpack(border))

local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -38)
scroll:SetPoint("BOTTOMRIGHT", -25, 30)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(485, 1)
scroll:SetScrollChild(content)

local empty = label(list, "GameFontHighlight", muted)
empty:SetPoint("CENTER", 0, 0)
local status = label(list, "GameFontHighlightSmall", muted)
status:SetPoint("BOTTOMLEFT", 8, 6)
local filter = control(list, 101, 24, "All sellable")
filter:SetPoint("BOTTOMRIGHT", 0, 0)

local options = CreateFrame("Frame", nil, panel)
options:SetAllPoints(list)
options:Hide()

local refresh
local function scheduleRefresh()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        refresh()
    end)
end

local function numberField(text, option, x, y)
    local caption = label(options, "GameFontHighlightSmall", muted, text)
    caption:SetPoint("TOPLEFT", x, y)
    local box = CreateFrame("EditBox", nil, options, "InputBoxTemplate")
    box:SetSize(49, 26)
    box:SetPoint("TOPLEFT", x + 5, y - 18)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(2)
    box:SetJustifyH("CENTER")
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEditFocusLost", function(self)
        local value = tonumber(self:GetText())
        if value then settings[option] = math.max(1, value) end
        self:SetNumber(settings[option])
        scheduleRefresh()
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", function(self)
        self:SetNumber(settings[option])
        self:ClearFocus()
    end)
    return box
end

local checkboxes = {}
local function optionCheck(key, text, x, y)
    local check = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
    check:SetSize(24, 24)
    check:SetPoint("TOPLEFT", x, y)
    local caption = label(options, "GameFontHighlight", ivory, text)
    caption:SetPoint("LEFT", check, "RIGHT", 3, 0)
    check:SetHitRectInsets(0, -caption:GetStringWidth() - 3, 0, 0)
    check:SetScript("OnClick", function(self)
        settings[key] = self:GetChecked() == true
        refresh()
    end)
    checkboxes[key] = check
    return check
end

local rulesTitle = label(options, "GameFontNormal", brass, "Junk rules")
rulesTitle:SetPoint("TOPLEFT", 10, -5)
optionCheck("gray", "Poor-quality items", 7, -29)
optionCheck("unusable", "Items you cannot use", 7, -56)
optionCheck("oldGear", "Gear below equipped item level", 7, -83)
optionCheck("food", "Low-level food and drink", 7, -110)
optionCheck("consumables", "Low-level potions and bandages", 7, -137)
optionCheck("scrap", "Items marked by Scrap", 7, -164)
local scrapCheck = checkboxes.scrap
scrapCheck:SetScript("OnEnter", function(self)
    tooltipText(self, "Scrap integration", "Also include items the Scrap addon considers junk.")
end)
scrapCheck:SetScript("OnLeave", leave)
local gearGap = numberField("Gear item levels below equipped", "gearGap", 10, -200)
local consumableGap = numberField("Consumable levels below player", "consumableGap", 10, -247)

local displayTitle = label(options, "GameFontNormal", brass, "Display and prices")
displayTitle:SetPoint("TOPLEFT", 287, -5)
optionCheck("hud", "Show floating total", 284, -29)
optionCheck("merchant", "Open automatically at merchants", 284, -56)
local hudModeTitle = label(options, "GameFontHighlightSmall", muted, "Widget display")
hudModeTitle:SetPoint("TOPLEFT", 287, -102)
local hudModes = {full = "Icon, title & money", icon = "Icon & money", money = "Money only"}
local nextHudMode = {full = "icon", icon = "money", money = "full"}
local hudModeButton = control(options, 149, 27, hudModes[addon.defaults.hudMode])
hudModeButton:SetPoint("TOPLEFT", 287, -121)
hudModeButton:SetScript("OnClick", function()
    settings.hudMode = nextHudMode[settings.hudMode]
    hudModeButton.caption:SetText(hudModes[settings.hudMode])
    refresh()
end)
hudModeButton:SetScript("OnEnter", function(self)
    tooltipText(self, "Widget display", "Click to switch how the floating total is displayed.")
end)
hudModeButton:SetScript("OnLeave", leave)

local sourceTitle = label(options, "GameFontHighlightSmall", muted, "Auction price source")
sourceTitle:SetPoint("TOPLEFT", 287, -165)
local sourceButton = control(options, 149, 27, "Automatic")
sourceButton:SetPoint("TOPLEFT", 287, -184)
local sources = {auto = "Automatic", Auctioneer = "Auctioneer", Auctionator = "Auctionator", off = "Off"}
local nextSource = {auto = "Auctioneer", Auctioneer = "Auctionator", Auctionator = "off", off = "auto"}
sourceButton:SetScript("OnClick", function()
    settings.market = nextSource[settings.market]
    sourceButton.caption:SetText(sources[settings.market])
    refresh()
end)
sourceButton:SetScript("OnEnter", function(self)
    tooltipText(self, "Auction price source", "Click to switch. Automatic uses Auctioneer first, then Auctionator.")
end)
sourceButton:SetScript("OnLeave", leave)

local function showOptions(value)
    optionsOpen = value
    optionsButton.caption:SetText(value and "Back to list" or "Options")
    if value then
        for key, check in pairs(checkboxes) do check:SetChecked(settings[key]) end
        gearGap:SetNumber(settings.gearGap)
        consumableGap:SetNumber(settings.consumableGap)
        hudModeButton.caption:SetText(hudModes[settings.hudMode])
        sourceButton.caption:SetText(sources[settings.market])
    else
        gearGap:ClearFocus()
        consumableGap:ClearFocus()
    end
    list:SetShown(not value)
    options:SetShown(value)
end

local function atMerchant()
    return merchantOpen and MerchantFrame and MerchantFrame:IsVisible()
end

local function positionPanel()
    panel:ClearAllPoints()
    if atMerchant() and MerchantFrame:GetRight()
        and UIParent:GetWidth() - MerchantFrame:GetRight() >= panel:GetWidth() + 16 then
        panel:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 12, 0)
    else
        panel:SetPoint("CENTER")
    end
end

local function createRow(index)
    local row = CreateFrame("Frame", nil, content)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
    row:SetSize(485, rowHeight)
    if index % 2 == 1 then fill(row, "BACKGROUND", {0.059, 0.077, 0.107, 1}) end
    local item = CreateFrame("Button", nil, row)
    item:SetPoint("LEFT", 7, 0)
    item:SetSize(221, rowHeight)
    item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    item:SetScript("OnEnter", function(self)
        local entry = row.entry
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry.link then GameTooltip:SetHyperlink(entry.link) else GameTooltip:SetText(entry.name) end
        GameTooltip:AddLine("Right-click to mark or exclude junk.", unpack(muted))
        GameTooltip:AddLine("Shift-right-click to restore the automatic rule.", unpack(muted))
        if entry.source then
            GameTooltip:AddLine("Auction estimate: " .. entry.source .. " (before fees).", unpack(muted))
        elseif settings.market ~= "off" and not entry.bound then
            GameTooltip:AddLine("No cached auction price.", unpack(muted))
        end
        GameTooltip:Show()
    end)
    item:SetScript("OnLeave", leave)
    item:SetScript("OnHide", leave)
    item:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if IsShiftKeyDown() then
                marks[row.entry.id] = nil
            else
                marks[row.entry.id] = not row.entry.reason
            end
            GameTooltip:Hide()
            refresh()
        elseif IsModifiedClick("CHATLINK") and row.entry.link then
            ChatEdit_InsertLink(row.entry.link)
        end
    end)
    row.icon = item:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT")
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = label(item, "GameFontHighlight", ivory)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.name:SetWidth(183)
    row.name:SetJustifyH("LEFT")
    row.name:SetMaxLines(1)
    row.reason = label(item, "GameFontHighlightSmall", muted)
    row.reason:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.price = label(row, "GameFontHighlight", ivory)
    row.price:SetPoint("RIGHT", row, "LEFT", 319, 0)
    row.auction = label(row, "GameFontHighlight", muted)
    row.auction:SetPoint("RIGHT", row, "LEFT", 420, 0)
    for _, amount in ipairs({row.price, row.auction}) do
        amount:SetWidth(96)
        amount:SetJustifyH("RIGHT")
        amount:SetMaxLines(1)
    end
    row.sell = control(row, 49, 24, "Sell")
    row.sell:SetPoint("RIGHT", -1, 0)
    row.sell:HookScript("OnMouseDown", function(self) self.pressedEntry = row.entry end)
    row.sell:SetScript("OnClick", function(self)
        local pressed = self.pressedEntry
        self.pressedEntry = nil
        if saleInProgress then return end
        if pressed and (pressed.bag ~= row.entry.bag or pressed.slot ~= row.entry.slot
            or pressed.link ~= row.entry.link or pressed.count ~= row.entry.count) then
            status:SetText("The list changed. Check the stack and click Sell again.")
            return
        end
        if addon.Sell(row.entry) then
            saleInProgress = row.entry
            row.sell:Disable()
            C_Timer.After(0.6, function()
                saleInProgress = nil
                refresh()
            end)
        else
            refresh()
            status:SetText("Could not sell that stack. Check your bags and try again.")
        end
    end)
    return row
end

refresh = function()
    if not settings then return end
    hud:SetShown(settings.hud)
    if not settings.hud and not panel:IsShown() then return end
    local showList = panel:IsShown() and not optionsOpen
    local entries, total, waiting, breakdown = addon.Scan(settings, marks, showAll, showList)
    pending = waiting
    hudBreakdown = breakdown
    local loading = next(pending) ~= nil
    if settings.hud then updateHud(coin(total, 12) .. (loading and " +" or "")) end
    summary:SetText("Junk vendor value   " .. coin(total, 13) .. (loading and " +" or ""))
    if not showList then return end

    local selling = atMerchant()
    local sellEnabled = selling and not saleInProgress and not InCombatLockdown() and not GetCursorInfo()
    auctionHead:SetShown(settings.market ~= "off")
    for index, entry in ipairs(entries) do
        local row = rows[index] or createRow(index)
        rows[index] = row
        row.entry = entry
        row.icon:SetTexture(entry.icon)
        row.name:SetText((entry.count > 1 and (entry.count .. " × ") or "") .. entry.name)
        local color = ITEM_QUALITY_COLORS[entry.quality]
        if color and entry.quality > Enum.ItemQuality.Common then
            row.name:SetTextColor(color.r, color.g, color.b)
        else
            row.name:SetTextColor(unpack(ivory))
        end
        row.reason:SetText(reasons[entry.reason] or "Outside junk rules")
        row.price:SetText(coin(entry.value, 11))
        if settings.market == "off" then
            row.auction:SetText("")
        elseif entry.market then
            row.auction:SetText(coin(entry.market, 11))
            row.auction:SetTextColor(unpack(entry.market > entry.value and green or muted))
        else
            row.auction:SetText(entry.bound and "Bound" or "—")
            row.auction:SetTextColor(unpack(muted))
        end
        row.sell:SetShown(selling)
        row.sell:SetEnabled(sellEnabled and not entry.locked)
        row:Show()
    end
    for index = #entries + 1, #rows do rows[index]:Hide() end
    content:SetHeight(math.max(1, #entries * rowHeight))
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()))
    empty:SetShown(#entries == 0)
    empty:SetText(loading and "Loading item data…" or (showAll and "No sellable items in your bags." or "No junk matches your rules."))
    if loading then
        status:SetText("Some item data is still loading.")
    elseif not selling and #entries > 0 then
        status:SetText("Visit a merchant to sell.")
    elseif settings.market ~= "off" and #entries > 0 then
        status:SetText("Auction estimates are cached and shown before fees.")
    else
        status:SetText("")
    end
    filter.caption:SetText(showAll and "Junk only" or "All sellable")
end

local function togglePanel()
    if panel:IsShown() then
        panel:Hide()
    else
        positionPanel()
        showOptions(false)
        panel:Show()
        refresh()
    end
end

optionsButton:SetScript("OnClick", function()
    showOptions(not optionsOpen)
    refresh()
end)
filter:SetScript("OnClick", function()
    showAll = not showAll
    scroll:SetVerticalScroll(0)
    refresh()
end)
panel:SetScript("OnHide", function(self)
    self:StopMovingOrSizing()
    gearGap:ClearFocus()
    consumableGap:ClearFocus()
    openedByMerchant = nil
end)

local dragging
hud:SetScript("OnMouseDown", function() dragging = false end)
hud:SetScript("OnDragStart", function(self)
    dragging = true
    GameTooltip:Hide()
    self:StartMoving()
end)
hud:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    marks.position = {point, relativePoint, x, y}
end)
hud:SetScript("OnClick", function()
    if not dragging then togglePanel() end
end)
hud:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Junk vendor value", unpack(ivory))
    for _, reason in ipairs(reasonOrder) do
        local value = hudBreakdown and hudBreakdown[reason]
        if value then GameTooltip:AddDoubleLine(reasons[reason], coin(value, 12)) end
    end
    if pending and next(pending) then
        GameTooltip:AddLine("Some item data is still loading.", unpack(muted))
    end
    GameTooltip:AddLine("Click to review your bags. Drag to move.", unpack(muted))
    GameTooltip:Show()
end)
hud:SetScript("OnLeave", leave)
hud:SetScript("OnHide", leave)

local events = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "CURSOR_CHANGED",
    "AUCTION_HOUSE_CLOSED",
}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, item, success)
    if event == "ADDON_LOADED" then
        if item == addonName then
            ValoreScartiDB = type(ValoreScartiDB) == "table" and ValoreScartiDB or {}
            marks = ValoreScartiDB
            settings = type(marks.settings) == "table" and marks.settings or {}
            marks.settings = settings
            for key, value in pairs(addon.defaults) do
                if type(settings[key]) ~= type(value) then settings[key] = value end
            end
            settings.gearGap = math.max(1, math.min(99, math.floor(settings.gearGap)))
            settings.consumableGap = math.max(1, math.min(99, math.floor(settings.consumableGap)))
            if not sources[settings.market] then settings.market = addon.defaults.market end
            if not hudModes[settings.hudMode] then settings.hudMode = addon.defaults.hudMode end
            if type(marks.position) == "table" and #marks.position == 4 then
                hud:ClearAllPoints()
                hud:SetPoint(marks.position[1], UIParent, marks.position[2], marks.position[3], marks.position[4])
            end
            if Scrap and type(Scrap.SendSignal) == "function" then
                hooksecurefunc(Scrap, "SendSignal", function(_, signal)
                    if signal == "LIST_CHANGED" then scheduleRefresh() end
                end)
            end
        elseif item == "Auctionator" or item == "Auc-Advanced" then
            scheduleRefresh()
        end
    elseif event == "MERCHANT_SHOW" then
        merchantOpen = true
        C_Timer.After(0, function()
            if settings and settings.merchant and atMerchant() and not panel:IsShown() then
                openedByMerchant = true
                showOptions(false)
                positionPanel()
                scroll:SetVerticalScroll(0)
                panel:Show()
            end
            refresh()
        end)
    elseif event == "MERCHANT_CLOSED" then
        merchantOpen = false
        if openedByMerchant then panel:Hide() end
        scheduleRefresh()
    elseif event == "CURSOR_CHANGED" or event == "ITEM_LOCK_CHANGED"
        or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        if panel:IsShown() and atMerchant() then scheduleRefresh() end
    elseif event ~= "GET_ITEM_INFO_RECEIVED" or (success and pending and pending[item]) then
        scheduleRefresh()
    end
end)

SLASH_VALORESCARTI1 = "/junkvalue"
SLASH_VALORESCARTI2 = "/scarti"
SlashCmdList.VALORESCARTI = togglePanel
