local addonName, addon = ...
local coin = GetCoinTextureString or C_CurrencyInfo.GetCoinTextureString
local iconPath = "Interface\\AddOns\\ValoreScarti\\Icon"
local ink = { 0.037, 0.052, 0.077, 0.98 }
local raised = { 0.072, 0.093, 0.126, 1 }
local border = { 0.26, 0.29, 0.32, 1 }
local ivory = { 0.93, 0.92, 0.88 }
local muted = { 0.66, 0.71, 0.76 }
local brass = { 0.95, 0.78, 0.47 }
local green = { 0.56, 0.87, 0.67 }
local rowHeight = 42
local marks, settings, pending, hudBreakdown
local merchantOpen, openedByMerchant, optionsOpen
local queued, seller, totals, preview, lastMessage
local view = "plan"
local function invalidate()
    preview, lastMessage = nil, nil
end
local rows = {}

local reasons = {
    gray = "Poor quality",
    unusable = "Cannot use",
    food = "Food or drink",
    oldGear = "Below equipped gear",
    consumables = "Low-level potion or bandage",
    offspec = "Other spec",
    trade = "Trade goods",
    scrap = "Scrap",
    marked = "Marked as junk",
}
local reasonOrder =
    { "gray", "unusable", "oldGear", "food", "consumables", "offspec", "trade", "scrap", "marked" }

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
    if detail then
        GameTooltip:AddLine(detail, unpack(muted))
    end
    GameTooltip:Show()
end

local function leave(owner)
    if GameTooltip:IsOwned(owner) then
        GameTooltip:Hide()
    end
end

local function control(parent, width, height, value)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, height)
    local background = surface(button, raised)
    local highlight = fill(button, "HIGHLIGHT", { 0.95, 0.78, 0.47, 0.12 })
    highlight:SetBlendMode("ADD")
    button.caption = label(button, "GameFontHighlightSmall", ivory, value)
    button.caption:SetPoint("CENTER")
    button:SetScript("OnMouseDown", function(self)
        if self:IsEnabled() then
            background:SetColorTexture(0.13, 0.15, 0.18, 1)
        end
    end)
    button:SetScript("OnMouseUp", function()
        background:SetColorTexture(unpack(raised))
    end)
    button:SetScript("OnEnable", function(self)
        self.caption:SetTextColor(unpack(ivory))
    end)
    button:SetScript("OnDisable", function(self)
        self.caption:SetTextColor(0.48, 0.53, 0.59)
    end)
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
fill(hud, "HIGHLIGHT", { 0.95, 0.78, 0.47, 0.09 })

local hudIcon = hud:CreateTexture(nil, "ARTWORK")
hudIcon:SetSize(hudIconSize, hudIconSize)
hudIcon:SetPoint("LEFT", hudPadding, 0)
hudIcon:SetTexture(iconPath)
local hudTitle = label(hud, "GameFontHighlightSmall", ivory, "Junky Forever")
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
    if showIcon then
        width = width + hudIconSize + hudGap
    end
    if showTitle then
        width = width + hudTitle:GetUnboundedStringWidth() + hudGap
    end
    local previous = showTitle and hudTitle or showIcon and hudIcon
    if previous then
        hudValue:SetPoint("LEFT", previous, "RIGHT", hudGap, 0)
    else
        hudValue:SetPoint("LEFT", hudPadding, 0)
    end
    hud:SetSize(math.ceil(width), showIcon and hudIconSize + 4 or 22)
end

local panel = CreateFrame("Frame", "ValoreScartiPanel", UIParent)
panel:SetSize(660, 486)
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
header:SetScript("OnDragStart", function()
    panel:StartMoving()
end)
header:SetScript("OnDragStop", function()
    panel:StopMovingOrSizing()
end)
fill(header, "BACKGROUND", raised)

local titleIcon = header:CreateTexture(nil, "ARTWORK")
titleIcon:SetSize(36, 36)
titleIcon:SetPoint("LEFT", 15, 0)
titleIcon:SetTexture(iconPath)
local heading = label(header, "GameFontNormalLarge", ivory, "Junky Forever")
heading:SetPoint("TOPLEFT", titleIcon, "TOPRIGHT", 11, -1)
local summary = label(header, "GameFontHighlight", brass)
summary:SetPoint("BOTTOMLEFT", titleIcon, "BOTTOMRIGHT", 11, 0)
local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -3, -3)
close:SetScript("OnClick", function()
    panel:Hide()
end)
local optionsButton = control(header, 85, 25, "Options")
optionsButton:SetPoint("RIGHT", -40, 0)

local list = CreateFrame("Frame", nil, panel)
list:SetPoint("TOPLEFT", 14, -77)
list:SetPoint("BOTTOMRIGHT", -14, 14)

local itemHead = label(list, "GameFontHighlightSmall", muted, "Item / stack")
itemHead:SetPoint("TOPLEFT", 8, -8)
local vendorHead = label(list, "GameFontHighlightSmall", muted, "Vendor")
vendorHead:SetPoint("TOPRIGHT", list, "TOPLEFT", 397, -8)
local auctionHead = label(list, "GameFontHighlightSmall", muted, "Net AH est.")
auctionHead:SetPoint("TOPRIGHT", list, "TOPLEFT", 510, -8)
local rule = list:CreateTexture(nil, "ARTWORK")
rule:SetPoint("TOPLEFT", 0, -35)
rule:SetPoint("TOPRIGHT", 0, -35)
rule:SetHeight(1)
rule:SetColorTexture(unpack(border))

local scroll = CreateFrame("ScrollFrame", nil, list, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 0, -38)
scroll:SetPoint("BOTTOMRIGHT", -25, 65)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(603, 1)
scroll:SetScrollChild(content)

local empty = label(list, "GameFontHighlight", muted)
empty:SetPoint("CENTER", 0, 0)
local status = label(list, "GameFontHighlightSmall", muted)
status:SetPoint("BOTTOMLEFT", 8, 37)
status:SetWidth(612)
status:SetJustifyH("LEFT")
status:SetMaxLines(1)
local filter = control(list, 106, 26, "View")
filter:SetPoint("BOTTOMLEFT", 0, 0)

local options = CreateFrame("Frame", nil, panel)
options:SetAllPoints(list)
options:Hide()

-- Let Forever own focus, input bindings and scrolling. Only this window
-- participates in navigation, never the always-visible floating tracker.
local pad = { enabled = false, steps = {}, linked = 0 }
local function gamepadManager()
    if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
        local manager = GamepadMode and GamepadMode.FrameControlsManager
        if manager and manager.FrameShown and manager.FrameHidden then
            return manager
        end
    end
end

local function restricted()
    return InCombatLockdown()
        or (
            C_RestrictedActions
            and C_RestrictedActions.IsAddOnRestrictionActive
            and Enum.AddOnRestrictionType
            and Enum.AddOnRestrictionType.Combat
            and C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)
        )
end

local accent = panel:CreateTexture(nil, "OVERLAY")
accent:SetPoint("TOPLEFT", 0, 0)
accent:SetPoint("TOPRIGHT", 0, 0)
accent:SetHeight(2)
accent:SetColorTexture(unpack(brass))
accent:Hide()
function panel:FocusGamepad()
    accent:Show()
end
function panel:UnfocusGamepad()
    accent:Hide()
end

local refresh
local function scheduleRefresh()
    if queued then
        return
    end
    queued = true
    C_Timer.After(0, function()
        queued = false
        refresh()
    end)
end

local function clampOption(option, value)
    local minimum = (option == "gain" or option == "reserve") and 0 or 1
    return math.max(minimum, math.min(99, value))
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
    box:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        local value = tonumber(self:GetText())
        invalidate()
        if value then
            settings[option] = clampOption(option, value)
        end
        self:SetNumber(settings[option])
        scheduleRefresh()
    end)
    box:SetScript("OnEnterPressed", box.ClearFocus)
    box:SetScript("OnEscapePressed", function(self)
        self:SetNumber(settings[option])
        self:ClearFocus()
    end)
    -- Pad users can change thresholds without opening the virtual keyboard.
    local function step(delta, offset)
        local b = control(options, 30, 26, delta < 0 and "-" or "+")
        b:SetPoint("LEFT", box, "RIGHT", offset, 0)
        b:Hide()
        b:SetScript("OnClick", function()
            box:ClearFocus()
            settings[option] = clampOption(option, settings[option] + delta)
            box:SetNumber(settings[option])
            invalidate()
            refresh()
        end)
        pad.steps[b] = box
    end
    step(-1, 10)
    step(1, 46)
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
        invalidate()
        settings[key] = self:GetChecked() == true
        refresh()
    end)
    checkboxes[key] = check
    return check
end

local cycles, fields = {}, {}
local function cycle(key, title, x, y, values, names, help)
    local caption = label(options, "GameFontHighlightSmall", muted, title)
    caption:SetPoint("TOPLEFT", x, y)
    local b = control(options, 182, 25, "")
    b:SetPoint("TOPLEFT", x, y - 16)
    local function sync(step)
        local pos = 1
        for i, v in ipairs(values) do
            if v == settings[key] then
                pos = i
            end
        end
        if step then
            pos = pos % #values + 1
        end
        settings[key] = values[pos]
        b.caption:SetText(names[pos])
    end
    b:SetScript("OnClick", function()
        invalidate()
        sync(true)
        refresh()
    end)
    b:SetScript("OnEnter", function(self)
        tooltipText(self, title, help)
    end)
    b:SetScript("OnLeave", leave)
    cycles[key] = sync
end
local function field(key, title, x, y)
    fields[key] = numberField(title, key, x, y)
end
local function toggle(key, title, x, y, help)
    local box = optionCheck(key, title, x, y)
    box:SetScript("OnEnter", function(self)
        tooltipText(self, title, help)
    end)
    box:SetScript("OnLeave", leave)
end
local function section(text, x)
    local h = label(options, "GameFontNormal", brass, text)
    h:SetPoint("TOPLEFT", x, -5)
end
section("Loot rules", 6)
toggle("gray", "Poor quality", 3, -28, "Gray items use the vendor when no quote exists.")
toggle("unusable", "Cannot use", 3, -55, "Class limits, ammo and gear you cannot currently use.")
toggle("oldGear", "Outgrown gear", 3, -82, "Compare with equipped gear of the same type.")
toggle("rare", "Include rare / epic", 3, -109, "Allow old or off-spec rare and epic gear in the sell plan.")
toggle(
    "trade",
    "Materials & recipes",
    3,
    -136,
    "Include trade goods, reagents and recipes. Check your professions first."
)
toggle("consumables", "Old potions & bandages", 3, -163, "Use the shared level gap for common consumables.")
toggle("scrap", "Use Scrap", 3, -190, "Use Scrap when installed. Keep overrides still win.")
field("gearGap", "Gear level gap", 7, -223)
field("consumableGap", "Consumable level gap", 7, -276)
cycle(
    "offspec",
    "Other specializations",
    7,
    -329,
    { "review", "keep", "sell" },
    { "Review", "Keep", "Sell" },
    "Only when the client reports an explicit spec mismatch."
)
section("Food & auction", 223)
cycle(
    "food",
    "Food and drink",
    223,
    -30,
    { "keep", "old", "all" },
    { "Keep all", "Old only", "All common" },
    "Keep all blocks Scrap and manual sales. Special food gets reviewed."
)
field("reserve", "Keep per food ID", 223, -82)
cycle(
    "market",
    "Auction prices",
    223,
    -136,
    { "auto", "Auctionator", "Auctioneer", "off" },
    { "Auto", "Auctionator", "Auctioneer", "Vendor only" },
    "Auto checks Auctioneer then Auctionator. Vendor only ignores the AH."
)
cycle(
    "cut",
    "AH cut",
    223,
    -188,
    { 5, 15 },
    { "Faction 5%", "Neutral 15%" },
    "Choose the house. Returned deposits are excluded."
)
field("gain", "Min. extra silver per stack", 223, -240)
cycle(
    "unknown",
    "No quote (non-gray)",
    223,
    -296,
    { "review", "vendor" },
    { "Review", "Vendor" },
    "Vendor can sell valuable items if a price is missing."
)
section("Display", 436)
toggle("hud", "Floating tracker", 433, -28, "Click the tracker to review your bags.")
toggle("merchant", "Open at merchant", 433, -55, "Open the list without selling anything.")
cycle(
    "hudMode",
    "Widget style",
    436,
    -93,
    { "full", "icon", "money" },
    { "Title, icon & money", "Icon & money", "Money only" },
    "Cycle the widget layout."
)
cycle(
    "hudTotal",
    "Widget value",
    436,
    -147,
    { "split", "vendor", "combined" },
    { "Vendor + AH split", "Vendor only", "Combined estimate" },
    "AH proceeds assume a successful sale."
)
local reset = control(options, 182, 26, "Reset options")
reset:SetPoint("TOPLEFT", 436, -221)
local help = label(
    options,
    "GameFontHighlightSmall",
    muted,
    "Reset keeps item overrides.\n\nFood reserves keep whole stacks. Split a stack in your bags for an exact quantity."
)
help:SetPoint("TOPLEFT", 436, -265)
help:SetWidth(182)
help:SetJustifyH("LEFT")
local function syncOptions()
    for key, fn in pairs(cycles) do
        fn(false)
    end
    for key, box in pairs(checkboxes) do
        box:SetChecked(settings[key])
    end
    for key, box in pairs(fields) do
        box:SetNumber(settings[key])
    end
end
local function blur()
    for _, box in pairs(fields) do
        box:ClearFocus()
    end
end
reset:SetScript("OnClick", function()
    blur()
    for key, v in pairs(addon.defaults) do
        settings[key] = v
    end
    syncOptions()
    refresh()
end)
local function showOptions(value)
    invalidate()
    optionsOpen = value
    optionsButton.caption:SetText(value and "Back to list" or "Options")
    if value then
        syncOptions()
    else
        blur()
    end
    list:SetShown(not value)
    options:SetShown(value)
end
local function atMerchant()
    return merchantOpen and MerchantFrame and MerchantFrame:IsVisible()
end

local function positionPanel()
    panel:ClearAllPoints()
    if
        atMerchant()
        and MerchantFrame:GetRight()
        and UIParent:GetWidth() - MerchantFrame:GetRight() >= panel:GetWidth() + 16
    then
        panel:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 12, 0)
    else
        panel:SetPoint("CENTER")
    end
end

local function atAH()
    return AuctionHouseFrame and AuctionHouseFrame:IsShown() or false
end
local function ready()
    return atMerchant() and panel:IsShown() and not optionsOpen
end
seller = addon.NewSeller(ready, function(message, n, money)
    preview = nil
    lastMessage = message .. "  •  " .. n .. " stacks  " .. coin(money, 11)
    scheduleRefresh()
end)
local bulk = control(list, 240, 26, "Sell vendor items")
bulk:SetPoint("BOTTOMRIGHT", 0, 0)
local cancel = control(list, 76, 26, "Cancel")
cancel:SetPoint("RIGHT", bulk, "LEFT", -8, 0)
-- FrameShown discovers existing children. Rebuild only if new rows have
-- been allocated. Hidden controls are filtered by SmartNavigation itself.
local function syncPad()
    local manager = gamepadManager()
    local enabled = manager ~= nil
    if enabled ~= pad.enabled then
        pad.enabled = enabled
        -- Align the filter with the item column for vertical D-pad travel.
        filter:SetWidth(enabled and 270 or 106)
        for b in pairs(pad.steps) do
            b:SetShown(enabled)
        end
    end
    if not manager then
        pad.manager, pad.selected = nil, nil
        accent:Hide()
        return
    end
    if optionsOpen then
        for b, box in pairs(pad.steps) do
            b:SetEnabled(box:IsEnabled())
        end
    end
    if restricted() then
        return
    end
    if not panel:IsVisible() then
        if pad.manager then
            pad.manager:FrameHidden(panel)
            pad.manager = nil
        end
        return
    end
    -- Nearest-neighbor navigation can otherwise jump diagonally to the
    -- bulk sale button instead of the selected stack's action.
    if SmartNavigation_AddBidirectionalJumpNavigationOverride and SMART_NAV_INPUT_DIRECTION then
        for i = pad.linked + 1, #rows do
            SmartNavigation_AddBidirectionalJumpNavigationOverride(
                rows[i].item,
                SMART_NAV_INPUT_DIRECTION.RIGHT,
                rows[i].sell
            )
        end
        pad.linked = #rows
    end
    local nav = SmartNavigation
    local busy = seller.busy()
    local target = (preview or busy) and cancel or optionsOpen and checkboxes.gray or filter
    local opening = pad.manager ~= manager
    if opening then
        manager:FrameShown(panel)
        pad.manager = manager
    elseif pad.rows ~= #rows and nav and nav.RefreshButtonGroups then
        nav:RefreshButtonGroups(panel)
    end
    local resetFocus = opening or pad.target ~= target or pad.lostRow or (busy and not pad.busy)
    if nav and nav.SetTargetButtonForFrame and resetFocus then
        nav:SetTargetButtonForFrame(panel, target)
    end
    pad.rows, pad.target, pad.busy, pad.lostRow = #rows, target, busy, nil
end

local plans = { vendor = "Vendor", auction = "Auction", keep = "Keep", review = "Review" }
local function snapshot(entries)
    local q, total = {}, 0
    for _, e in ipairs(entries) do
        if e.plan == "vendor" and e.guid then
            q[#q + 1] = e
            total = total + e.value
        end
    end
    return q, total
end
local function previewSale(queue, amount, single)
    preview = { queue = queue, amount = amount, single = single }
    lastMessage = nil
    refresh()
end
local function cancelSale()
    invalidate()
    seller.cancel()
    refresh()
end
cancel:SetScript("OnClick", cancelSale)

function panel:SmartNavigationCloseHandler()
    if preview or seller.busy() then
        cancelSale()
    elseif optionsOpen then
        showOptions(false)
        refresh()
    else
        self:Hide()
    end
    return true
end
bulk:SetScript("OnClick", function()
    if
        not ready()
        or seller.busy()
        or not bulk:IsVisible()
        or not bulk:IsEnabled()
        or (gamepadManager() and restricted())
    then
        return
    end
    if preview then
        local p = preview
        invalidate()
        seller.start(p.queue, settings, marks, p.single)
        refresh()
    else
        local entries = addon.Scan(settings, marks, false, true)
        local queue, value = snapshot(entries)
        if #queue > 0 then
            view = "vendor"
            scroll:SetVerticalScroll(0)
            previewSale(queue, value, false)
        end
    end
end)

local function handleRow(row, button)
    local e = row.entry
    local pressed = button.pressedEntry
    button.pressedEntry = nil
    if
        seller.busy()
        or preview
        or not button:IsVisible()
        or not button:IsEnabled()
        or (gamepadManager() and restricted())
    then
        return
    end
    if pressed and not addon.Same(pressed, e) then
        status:SetText("List changed. Check the stack again.")
        return
    end
    if atAH() then
        if addon.Stage(e, settings, marks) then
            panel:Hide()
        else
            status:SetText("Select this stack in the auction window.")
        end
    elseif ready() and not e.protection and e.value > 0 then
        if e.plan == "vendor" and e.quality < 3 and not gamepadManager() then
            lastMessage = nil
            seller.start({ e }, settings, marks, true)
            refresh()
        else
            previewSale({ e }, e.value, true)
        end
    end
end

local function createRow(index)
    local row = CreateFrame("Frame", nil, content)
    row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
    row:SetSize(603, rowHeight)
    if index % 2 == 1 then
        fill(row, "BACKGROUND", { 0.059, 0.077, 0.107, 1 })
    end
    local item = CreateFrame("Button", nil, row)
    row.item = item
    item:SetPoint("LEFT", 7, 0)
    item:SetSize(275, rowHeight)
    item:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    function item:CopyAction()
        local e = row.entry
        if preview or seller.busy() then
            return "Finish or cancel the sale first."
        elseif not e.guid then
            return "No copy ID."
        elseif marks.copies[e.guid] ~= nil then
            return "Select to restore automatic rules.", nil, true
        elseif e.protection and e.protection ~= "Kept by you" then
            return "Protected."
        elseif e.reason then
            return "Select to keep this copy.", false, true
        end
        return "Select to mark this copy as junk.", true, true
    end
    function item:OnSmartNavClick()
        if not gamepadManager() or restricted() or not self:IsVisible() or GetCursorInfo() then
            return
        end
        local e = row.entry
        local _, value, allowed = self:CopyAction()
        if allowed then
            invalidate()
            marks.copies[e.guid] = value
            marks.ids[e.guid] = value ~= nil and e.id or nil
            leave(self)
            pad.lostRow = true
            refresh()
        end
    end
    item:SetScript("OnEnter", function(self)
        local entry = row.entry
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if entry.link then
            GameTooltip:SetHyperlink(entry.link)
        else
            GameTooltip:SetText(entry.name)
        end

        if gamepadManager() then
            GameTooltip:AddLine(self:CopyAction(), unpack(brass))
        else
            GameTooltip:AddLine("Right-click to mark or keep this copy.", unpack(muted))
            GameTooltip:AddLine(
                "Shift-right-click resets. Ctrl-right-click applies to all copies.",
                unpack(muted)
            )
        end
        if entry.source then
            GameTooltip:AddLine(
                entry.source .. " cached, age unknown. Gross " .. coin(entry.market, 11),
                unpack(muted)
            )
            GameTooltip:AddLine(
                "Net after " .. settings.cut .. "% cut. Check demand and deposit before posting.",
                unpack(muted)
            )
            if entry.net > entry.value then
                local extra = entry.net - entry.value
                GameTooltip:AddDoubleLine("Extra if sold", coin(extra, 11))
                local deposit = addon.Deposit(entry)
                if deposit and deposit > 0 then
                    GameTooltip:AddDoubleLine("Shortest listing deposit", coin(deposit, 11))
                    GameTooltip:AddLine(
                        "Break-even sale chance: "
                            .. math.ceil(100 * deposit / (deposit + extra))
                            .. "% if vendored after expiry.",
                        unpack(muted)
                    )
                end
            end
        elseif entry.bound then
            GameTooltip:AddLine("Bound. No auction.", unpack(muted))
        elseif settings.market ~= "off" then
            GameTooltip:AddLine("No cached quote.", unpack(muted))
        end
        GameTooltip:Show()
    end)
    item:SetScript("OnLeave", leave)
    item:SetScript("OnHide", leave)
    item:HookScript("OnMouseDown", function(self)
        self.pressedEntry = row.entry
    end)
    item:SetScript("OnClick", function(self, button)
        local e = row.entry
        local pressed = self.pressedEntry
        self.pressedEntry = nil
        if pressed and not addon.Same(pressed, e) then
            return
        end
        if button == "RightButton" and not seller.busy() then
            invalidate()
            local value = not e.reason
            if e.protection and e.protection ~= "Kept by you" then
                value = false
            end
            if IsShiftKeyDown() then
                value = nil
            end
            if IsControlKeyDown() then
                marks[e.id] = value
                for guid, id in pairs(marks.ids) do
                    if id == e.id then
                        marks.copies[guid], marks.ids[guid] = nil, nil
                    end
                end
            elseif e.guid then
                marks.copies[e.guid] = value
                marks.ids[e.guid] = value ~= nil and e.id or nil
            else
                lastMessage = "No copy ID. Ctrl-right-click to mark all copies."
            end
            GameTooltip:Hide()
            refresh()
        elseif IsModifiedClick("CHATLINK") and e.link then
            ChatEdit_InsertLink(e.link)
        end
    end)
    row.icon = item:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT")
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = label(item, "GameFontHighlight", ivory)
    row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
    row.name:SetWidth(238)
    row.name:SetJustifyH("LEFT")
    row.name:SetMaxLines(1)
    row.reason = label(item, "GameFontHighlightSmall", muted)
    row.reason:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
    row.price = label(row, "GameFontHighlight", ivory)
    row.price:SetPoint("RIGHT", row, "LEFT", 397, 0)
    row.auction = label(row, "GameFontHighlight", muted)
    row.auction:SetPoint("RIGHT", row, "LEFT", 510, 0)
    for _, amount in ipairs({ row.price, row.auction }) do
        amount:SetWidth(108)
        amount:SetJustifyH("RIGHT")
        amount:SetMaxLines(1)
    end
    row.sell = control(row, 80, 24, "Sell")
    row.sell:SetPoint("RIGHT", -1, 0)
    row.sell:HookScript("OnMouseDown", function(self)
        self.pressedEntry = row.entry
    end)

    row.reason:SetWidth(241)
    row.reason:SetJustifyH("LEFT")
    row.reason:SetMaxLines(1)
    row.sell:SetScript("OnClick", function(self)
        handleRow(row, self)
    end)
    return row
end

function panel:SmartNavigationOnSelect(button)
    pad.selected = button
end

local function drawRow(index, e, canClick)
    local row = rows[index] or createRow(index)
    rows[index] = row
    if
        pad.manager
        and (pad.selected == row.item or pad.selected == row.sell)
        and not addon.Same(row.entry, e)
    then
        pad.lostRow = true
    end
    row.entry = e
    row.icon:SetTexture(e.icon)
    row.name:SetText((e.count > 1 and e.count .. " × " or "") .. e.name)
    local c = ITEM_QUALITY_COLORS[e.quality]
    if c and e.quality > 1 then
        row.name:SetTextColor(c.r, c.g, c.b)
    else
        row.name:SetTextColor(unpack(ivory))
    end
    row.reason:SetText(plans[e.plan] .. "  •  " .. (e.detail or reasons[e.reason] or "Outside rules"))
    row.reason:SetTextColor(unpack(e.plan == "auction" and green or e.plan == "vendor" and brass or muted))
    row.price:SetText(e.value > 0 and coin(e.value, 11) or "No offer")
    row.auction:SetText(
        settings.market == "off" and "" or e.net and coin(e.net, 11) or e.bound and "Bound" or "N/A"
    )
    row.auction:SetTextColor(unpack(e.plan == "auction" and green or muted))
    local ah = atAH()
    row.sell:SetShown(ah or atMerchant() or false)
    row.sell.caption:SetText(ah and "List" or e.plan == "vendor" and "Sell" or "Vendor?")
    row.sell:SetEnabled(
        canClick
            and not e.protection
            and ((ah and not e.bound and not e.invalidAuction) or (not ah and e.value > 0))
    )
    row:Show()
end

local views = { plan = "Plan", vendor = "Vendor", auction = "Auction", review = "Review", all = "All items" }
local nextView = { plan = "vendor", vendor = "auction", auction = "review", review = "all", all = "plan" }
refresh = function()
    if not settings then
        return
    end
    hud:SetShown(settings.hud)
    if not settings.hud and not panel:IsShown() then
        return
    end
    local showList = panel:IsShown() and not optionsOpen
    if optionsOpen then
        checkboxes.scrap:SetEnabled(Scrap and type(Scrap.IsJunk) == "function" or false)
        fields.gearGap:SetEnabled(settings.oldGear)
        fields.consumableGap:SetEnabled(settings.consumables or settings.food == "old")
        fields.reserve:SetEnabled(settings.food ~= "keep")
        fields.gain:SetEnabled(settings.market ~= "off")
    end
    local entries, _, waiting, breakdown, t = addon.Scan(settings, marks, view == "all", showList)
    pending, hudBreakdown, totals = waiting, breakdown, t
    local suffix = next(waiting) and " +" or ""
    local split = "V " .. coin(t.vendor, 11) .. "   AH " .. coin(t.auction, 11)
    if settings.hud then
        updateHud(
            (
                settings.hudTotal == "split" and split
                or settings.hudTotal == "vendor" and coin(t.vendor, 12)
                or coin(t.vendor + t.auction, 12)
            ) .. suffix
        )
    end
    summary:SetText(split .. "   Review " .. t.review .. suffix)
    if not showList then
        if panel:IsShown() then
            syncPad()
        end
        return
    end
    local busy = seller.busy()
    local allowed = not InCombatLockdown() and not GetCursorInfo()
    local n = 0
    auctionHead:SetShown(settings.market ~= "off")
    for _, e in ipairs(entries) do
        if view == "all" or view == "plan" or view == e.plan then
            n = n + 1
            drawRow(n, e, allowed and not busy and not preview)
        end
    end
    for i = n + 1, #rows do
        if pad.selected == rows[i].item or pad.selected == rows[i].sell then
            pad.lostRow = true
        end
        rows[i]:Hide()
    end
    content:SetHeight(math.max(1, n * rowHeight))
    scroll:UpdateScrollChildRect()
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()))
    empty:SetShown(n == 0)
    empty:SetText(next(waiting) and "Loading item data..." or "No stacks in this view.")
    filter.caption:SetText(views[view] .. "  >")
    filter:SetEnabled(not busy and not preview)
    optionsButton:SetEnabled(not busy and not preview)
    cancel:SetShown(busy or preview ~= nil)
    local batchView = view == "plan" or view == "vendor" or view == "all"
    local queue = snapshot(entries)
    bulk:SetShown(ready() and (batchView or preview ~= nil or busy) or false)
    bulk:SetEnabled(allowed and not busy and (preview ~= nil or #queue > 0))
    bulk.caption:SetText(
        busy and "Selling..."
            or preview and ("Confirm " .. #preview.queue .. "  " .. coin(preview.amount, 11))
            or ("Sell vendor items (" .. #queue .. ")")
    )
    if busy then
        status:SetText("Waiting for merchant confirmation...")
    elseif preview then
        local e = preview.queue[1]
        status:SetText(
            preview.single
                    and ("Vendor " .. e.name .. " × " .. e.count .. "? Current plan: " .. plans[e.plan])
                or "Check the Vendor rows before confirming. Locked and unidentified stacks are skipped."
        )
    elseif lastMessage then
        status:SetText(lastMessage)
    elseif next(waiting) then
        status:SetText("Some item data is still loading.")
    elseif atAH() then
        status:SetText("List opens Blizzard's sell panel. Check quantity and price before posting.")
    elseif gamepadManager() then
        status:SetText(
            "D-pad to move   •   Select an item to mark or keep it   •   Triggers to switch windows"
        )
    elseif atMerchant() then
        status:SetText("Vendor? overrides the plan for one stack after confirmation.")
    else
        status:SetText("AH estimates assume a sale. Right-click a stack to mark or keep it.")
    end
    syncPad()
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
    invalidate()
    view = nextView[view]
    scroll:SetVerticalScroll(0)
    refresh()
end)
-- UIParent can hide and restore the window independently of /junky.
panel:SetScript("OnShow", function()
    if settings and gamepadManager() then
        C_Timer.After(0, function()
            if panel:IsVisible() and not pad.manager then
                syncPad()
            end
        end)
    end
end)
panel:SetScript("OnHide", function(self)
    self:StopMovingOrSizing()
    pad.selected = nil
    syncPad()
    blur()
    invalidate()
    seller.cancel()
    openedByMerchant = nil
end)
local dragging
hud:SetScript("OnMouseDown", function()
    dragging = false
end)
hud:SetScript("OnDragStart", function(self)
    dragging = true
    GameTooltip:Hide()
    self:StartMoving()
end)
hud:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    marks.position = { point, relativePoint, x, y }
end)
hud:SetScript("OnClick", function()
    if not dragging then
        togglePanel()
    end
end)
hud:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Junky Forever", unpack(ivory))

    if totals then
        GameTooltip:AddDoubleLine("Vendor now", coin(totals.vendor, 12))
        GameTooltip:AddDoubleLine("Estimated AH net", coin(totals.auction, 12))
        GameTooltip:AddDoubleLine("Combined if sold", coin(totals.vendor + totals.auction, 12))
        GameTooltip:AddDoubleLine("Extra over vendor", coin(totals.gain, 12))
        GameTooltip:AddLine("Vendor breakdown", unpack(brass))
    end
    for _, reason in ipairs(reasonOrder) do
        local value = hudBreakdown and hudBreakdown[reason]
        if value then
            GameTooltip:AddDoubleLine(reasons[reason], coin(value, 12))
        end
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
pcall(events.RegisterEvent, events, "PLAYER_SPECIALIZATION_CHANGED")
pcall(events.RegisterEvent, events, "PLAYER_TALENT_UPDATE")
pcall(events.RegisterEvent, events, "INPUT_DEVICE_INTERFACE_TRANSITION")
pcall(events.RegisterEvent, events, "GAME_PAD_ACTIVE_CHANGED")
for _, event in ipairs({
    "ADDON_LOADED",
    "PLAYER_ENTERING_WORLD",
    "BAG_UPDATE_DELAYED",
    "ITEM_LOCK_CHANGED",
    "GET_ITEM_INFO_RECEIVED",
    "PLAYER_LEVEL_UP",
    "PLAYER_EQUIPMENT_CHANGED",
    "SKILL_LINES_CHANGED",
    "MERCHANT_SHOW",
    "MERCHANT_CLOSED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
    "CURSOR_CHANGED",
    "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_SHOW",
    "PLAYER_MONEY",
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

            if type(settings.food) == "boolean" then
                settings.food = settings.food and "old" or "keep"
            end
            marks.copies = type(marks.copies) == "table" and marks.copies or {}
            marks.ids = type(marks.ids) == "table" and marks.ids or {}
            for key, value in pairs(addon.defaults) do
                if type(settings[key]) ~= type(value) then
                    settings[key] = value
                end
            end
            settings.gearGap = math.max(1, math.min(99, math.floor(settings.gearGap)))
            settings.consumableGap = math.max(1, math.min(99, math.floor(settings.consumableGap)))

            for _, key in ipairs({ "gain", "reserve" }) do
                settings[key] = math.max(0, math.min(99, math.floor(settings[key])))
            end
            syncOptions()
            do
                for guid in pairs(marks.copies) do
                    if type(guid) ~= "string" or type(marks.copies[guid]) ~= "boolean" then
                        marks.copies[guid], marks.ids[guid] = nil, nil
                    end
                end
            end
            local points = {
                CENTER = true,
                TOP = true,
                BOTTOM = true,
                LEFT = true,
                RIGHT = true,
                TOPLEFT = true,
                TOPRIGHT = true,
                BOTTOMLEFT = true,
                BOTTOMRIGHT = true,
            }
            local p = marks.position
            if
                type(p) == "table"
                and points[p[1]]
                and points[p[2]]
                and type(p[3]) == "number"
                and type(p[4]) == "number"
            then
                hud:ClearAllPoints()
                hud:SetPoint(
                    marks.position[1],
                    UIParent,
                    marks.position[2],
                    marks.position[3],
                    marks.position[4]
                )
            end
            if Scrap and type(Scrap.SendSignal) == "function" then
                hooksecurefunc(Scrap, "SendSignal", function(_, signal)
                    if signal == "LIST_CHANGED" then
                        scheduleRefresh()
                    end
                end)
            end
        elseif item == "Auctionator" or item == "Auc-Advanced" then
            scheduleRefresh()
        end
    elseif event == "INPUT_DEVICE_INTERFACE_TRANSITION" or event == "GAME_PAD_ACTIVE_CHANGED" then
        -- The native manager resets during a style switch. Wait for its
        -- initialization before handing it the visible frame again.
        if event == "INPUT_DEVICE_INTERFACE_TRANSITION" then
            pad.manager = nil
        end
        if
            panel:IsShown()
            and (event == "INPUT_DEVICE_INTERFACE_TRANSITION" or pad.manager or gamepadManager())
        then
            invalidate()
            seller.cancel()
            scheduleRefresh()
        end
    elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY" then
        if preview and event == "BAG_UPDATE_DELAYED" then
            invalidate()
        end
        if seller.busy() then
            seller.changed()
        end
        if event == "BAG_UPDATE_DELAYED" then
            scheduleRefresh()
        end
    elseif event == "AUCTION_HOUSE_SHOW" then
        view = "auction"
        invalidate()
        scheduleRefresh()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        view = "plan"
        scheduleRefresh()
    elseif event == "MERCHANT_SHOW" then
        merchantOpen = true

        view = "plan"
        invalidate()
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

        invalidate()
        seller.cancel()
        view = "plan"
        if openedByMerchant then
            panel:Hide()
        end
        scheduleRefresh()
    elseif
        event == "CURSOR_CHANGED"
        or event == "ITEM_LOCK_CHANGED"
        or event == "PLAYER_REGEN_DISABLED"
        or event == "PLAYER_REGEN_ENABLED"
    then
        if event == "PLAYER_REGEN_DISABLED" or GetCursorInfo() then
            invalidate()
            seller.cancel()
        end
        if event == "PLAYER_REGEN_ENABLED" then
            if panel:IsShown() then
                scheduleRefresh()
            else
                syncPad()
            end
        elseif panel:IsShown() and atMerchant() then
            scheduleRefresh()
        end
    elseif event ~= "GET_ITEM_INFO_RECEIVED" or (success and pending and pending[item]) then
        scheduleRefresh()
    end
end)

SLASH_VALORESCARTI1 = "/junkvalue"
SLASH_VALORESCARTI2 = "/scarti"

SLASH_VALORESCARTI3 = "/junky"
SlashCmdList.VALORESCARTI = togglePanel
