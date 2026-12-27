-- Continue from the main UI fixture, first without any gamepad APIs.
local panel = ValoreScartiPanel
local enabled, restricted, registered, target = false, false, nil, nil
local opens, closes, rebuilds = 0, 0, 0
local function press(b)
    assert(b and b:IsShown() and b:IsEnabled(), "control unavailable")
    if b.OnSmartNavClick then
        b:OnSmartNavClick()
    else
        b:fire("OnMouseDown", "LeftButton")
        b:fire("OnMouseUp", "LeftButton")
        b:fire("OnClick", "LeftButton")
    end
end
local function switch(value)
    enabled = value
    if not value then
        registered, target = nil, nil -- native manager resets on style exit
    end
    fire("INPUT_DEVICE_INTERFACE_TRANSITION")
    flush()
end
InputUtil = {
    IsGamepadUIEnabled = function()
        return enabled
    end,
}
Enum.AddOnRestrictionType = { Combat = 7 }
C_RestrictedActions = {
    IsAddOnRestrictionActive = function(kind)
        assert(kind == 7)
        return restricted
    end,
}
local links = {}
SMART_NAV_INPUT_DIRECTION = { RIGHT = {} }
function SmartNavigation_AddBidirectionalJumpNavigationOverride(item, direction, action)
    assert(not restricted and not combat and direction == SMART_NAV_INPUT_DIRECTION.RIGHT)
    assert(item.parent == action.parent and not links[item])
    links[item] = action
end
local function permitted(p)
    assert(p == panel and enabled and not combat and not restricted)
end
GamepadMode = {
    FrameControlsManager = {
        FrameShown = function(_, p)
            permitted(p)
            assert(not registered and p:IsShown())
            registered, opens = p, opens + 1
            p:FocusGamepad()
            return true
        end,
        FrameHidden = function(_, p)
            permitted(p)
            assert(registered == p)
            registered, target, closes = nil, nil, closes + 1
            p:UnfocusGamepad()
        end,
    },
}
SmartNavigation = {
    SetTargetButtonForFrame = function(_, p, b)
        permitted(p)
        assert(p == registered and b:IsShown() and b:IsEnabled())
        target = b
        p:SmartNavigationOnSelect(b)
    end,
    RefreshButtonGroups = function(_, p)
        permitted(p)
        assert(p == registered)
        rebuilds = rebuilds + 1
    end,
}
switch(false)
check("No registration in mouse mode", opens == 0)
switch(true)
check("Live switch registers the open window once", registered == panel and opens == 1)
check("Safe initial view focus", target == button("Plan  >"))
local function back()
    assert(panel:SmartNavigationCloseHandler() == true)
end
local before = uses
press(button("Options"))
check("Pad enters settings", target.kind == "CheckButton")
local plus, minus = button("+"), button("-")
local original = s.gearGap
press(plus)
check("Gamepad numeric increase", s.gearGap == original + 1)
press(minus)
check("Gamepad numeric decrease", s.gearGap == original)
back()
check("Back from settings keeps the panel open", panel:IsShown() and target == button("Plan  >"))
press(button("Sell vendor items (1)"))
check("Preview focuses cancel", target == button("Cancel") and uses == before)
press(target)
check("Double tap cannot sell", uses == before and not button("Cancel"):IsShown())
press(button("Sell"))
check("Single vendor stack also requires confirmation", target == button("Cancel") and uses == before)
back()
check(
    "Back cancels a sale without closing",
    uses == before and panel:IsShown() and not button("Cancel"):IsShown()
)
press(button("Sell"))
fire("BAG_UPDATE_DELAYED")
flush()
check(
    "Stale confirmation loses focus",
    uses == before and not button("Cancel"):IsShown() and target:IsEnabled()
)
local previous = rebuilds
for i = 1, 15 do
    add({ quality = 0 })
end
fire("BAG_UPDATE_DELAYED")
flush()
check("Controller learns newly created rows", rebuilds > previous and opens == 1)
previous = rebuilds
fire("PLAYER_MONEY")
fire("BAG_UPDATE_DELAYED")
flush()
check("Stable bag refresh keeps focus", rebuilds == previous and opens == 1)
back()
check("Back closes and releases focus", not registered and closes == 1 and not panel:IsShown())
fire("MERCHANT_CLOSED")
flush()
s.merchant = true
fire("MERCHANT_SHOW")
flush()
check("Automatic merchant open registers once", registered == panel and opens == 2 and uses == before)
press(button("Sell vendor items (16)"))
press(button("Confirm 16  1560"))
check("Explicit pad confirmation starts one sale", uses == before + 1 and target == button("Cancel"))
back()
check("Back stops a running batch", not button("Cancel"):IsShown() and panel:IsShown())
combat = true
fire("PLAYER_REGEN_DISABLED")
fire("MERCHANT_CLOSED")
flush()
check("Combat defers focus removal", not panel:IsShown() and closes == 1)
combat = false
fire("PLAYER_REGEN_ENABLED")
flush()
check("Hidden panel releases after combat", closes == 2 and not registered)
restricted = true
SlashCmdList.VALORESCARTI()
check("Secure combat restriction defers registration", not registered)
restricted = false
fire("PLAYER_REGEN_ENABLED")
flush()
check("Visible panel recovers after combat", registered == panel and opens == 3)
switch(false)
check("Mouse mode restores original options", not registered and not plus:IsShown())
switch(true)
check("Controller reconnects without reopening", registered == panel and opens == 4)
back()
check("No extra sales during input changes", uses == before + 1)
-- Exercise row actions through the native select/click callbacks.
local function visibleItem(guid)
    for item, action in pairs(links) do
        if item:IsVisible() and item.parent.entry.guid == guid then
            return item, action
        end
    end
    error("No visible stack " .. guid)
end
local function choose(item)
    SmartNavigation:SetTargetButtonForFrame(panel, item)
    press(item)
end
local function changeView(name)
    for i = 1, 5 do
        for _, b in ipairs(frames) do
            if b.caption and b.caption.text:sub(-3) == "  >" and b:IsVisible() then
                if b.caption.text == name .. "  >" then
                    return
                end
                press(b)
                break
            end
        end
    end
    error("View not reached: " .. name)
end
local function bagUpdate()
    fire("BAG_UPDATE_DELAYED")
    flush()
end
fire("MERCHANT_SHOW")
flush()
local first, action = visibleItem(bag[2].guid)
check(
    "Item and action share the correct row",
    action.caption.text == "Sell" and action.parent == first.parent
)
choose(first)
check(
    "Keep affects only the selected copy",
    ValoreScartiDB.copies[bag[2].guid] == false and target == button("Plan  >")
)
changeView("All items")
first, action = visibleItem(bag[2].guid)
check("Kept stack blocks controller sale", not action:IsEnabled())
choose(first)
check("Restore automatic rules", ValoreScartiDB.copies[bag[2].guid] == nil)
local extra = add({ price = 301, isBound = true })
local protected = add({ price = 302, quality = 0, refund = true })
bagUpdate()
choose(visibleItem(extra.guid))
check("Mark copy without selling", ValoreScartiDB.copies[extra.guid] and uses == before + 1)
choose(visibleItem(extra.guid))
check("Reset copy clears its ID", not ValoreScartiDB.ids[extra.guid])
first, action = visibleItem(protected.guid)
choose(first)
check(
    "Refundable stack stays protected",
    not action:IsEnabled() and ValoreScartiDB.copies[protected.guid] == nil
)
first, action = visibleItem(bag[2].guid)
SmartNavigation:SetTargetButtonForFrame(panel, action)
bag[2].price = 5000
bagUpdate()
check("Resorted row loses action focus", target == button("All items  >"))
first, action = visibleItem(bag[2].guid)
choose(action)
fire("GAME_PAD_ACTIVE_CHANGED", false)
flush()
check("Disconnect invalidates pending sale", not button("Cancel"):IsShown() and uses == before + 1)
choose(action)
combat = true
fire("PLAYER_REGEN_DISABLED")
flush()
combat = false
fire("PLAYER_REGEN_ENABLED")
flush()
check("Combat clears pending sale", target == button("All items  >") and uses == before + 1)
press(button("Options"))
s.gearGap = 99
press(plus)
check("Numeric maximum", s.gearGap == 99)
s.gearGap = 1
press(minus)
check("Gear gap minimum", s.gearGap == 1)
target:SetChecked(false)
press(target)
local reservePlus
local n = 0
for _, b in ipairs(frames) do
    if b.caption and b.caption.text == "+" then
        n = n + 1
        if n == 3 then
            reservePlus = b
        end
    end
end
press(button("Old only"))
press(button("All common"))
check("Disabled food reserve disables its stepper", not reservePlus:IsEnabled())
press(button("Reset options"))
back()
fire("MERCHANT_CLOSED")
flush()
local staged = 0
AuctionHouseFrame = {
    IsShown = function()
        return true
    end,
    SetPostItem = function()
        staged = staged + 1
    end,
}
C_AuctionHouse = {
    IsSellItemValid = function()
        return true
    end,
}
fire("AUCTION_HOUSE_SHOW")
flush()
SlashCmdList.VALORESCARTI()
first, action = visibleItem(bag[1].guid)
check("Auction view exposes List", action.caption.text == "List" and action:IsEnabled())
choose(action)
check(
    "List stages without selling and releases focus",
    staged == 1 and not registered and not panel:IsShown() and uses == before + 1
)
AuctionHouseFrame, C_AuctionHouse = nil, nil
fire("AUCTION_HOUSE_CLOSED")
flush()
switch(false)
fire("MERCHANT_SHOW")
flush()
first, action = visibleItem(bag[2].guid)
press(action)
check("Mouse retains single-click vendor behavior", uses == before + 2 and not registered)
fire("MERCHANT_CLOSED")
flush()
print("Passed including controller", count)
