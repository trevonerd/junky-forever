-- Lua 5.1. All game state, clicks and sale calls here are synthetic.
Enum = {
    ItemClass = { Consumable = 0, Weapon = 2, Armor = 4, Tradegoods = 7, Reagent = 5, Recipe = 9, Projectile = 6, Questitem = 12 },
    ItemQuality = { Poor = 0, Common = 1, Uncommon = 2 },
    ItemConsumableSubclass = { Fooddrink = 5, Potion = 1, Bandage = 7 },
    ItemBind = { Quest = 4, OnUse = 3, OnAcquire = 1 },
}
ITEM_CLASSES_ALLOWED = "Classes: %s"
NUM_BAG_SLOTS = 0
local bag, items, gear, marks, cfg, prices, uses, combat, cursor, visible, queries
local function reset()
    bag, items, gear, marks, prices = {}, {}, {}, {}, {}
    uses, combat, cursor, visible, queries = 0, false, nil, true, 0
    Scrap = nil
    cfg = {}
    for k, v in pairs(addon.defaults) do
        cfg[k] = v
    end
end
function UnitLevel()
    return 40
end
function UnitClass()
    return "Mage", "MAGE"
end
function GetInventoryItemLink(_, s)
    return gear[s]
end
function GetInventoryItemID(_, s)
    return gear[s]
end
function InCombatLockdown()
    return combat
end
function GetCursorInfo()
    return cursor
end
MerchantFrame = {
    IsVisible = function()
        return visible
    end,
    GetRight = function()
        return 100
    end,
}
C_Container = {
    GetContainerNumSlots = function()
        return #bag
    end,
    GetContainerItemInfo = function(_, s)
        return bag[s]
    end,
    GetContainerItemQuestInfo = function(_, s)
        return bag[s].quest or {}
    end,
    UseContainerItem = function()
        uses = uses + 1
    end,
    GetContainerItemEquipmentSetInfo = function(_, s)
        return bag[s].inSet or false
    end,
}
C_Item = {
    GetItemInfo = function(link)
        local t = items[link]
        if not t or t.cold then
            return
        end
        return "Item" .. t.itemID,
            t.hyperlink,
            t.quality,
            t.level,
            t.min,
            nil,
            nil,
            20,
            t.loc,
            11,
            t.price,
            t.class,
            t.sub,
            t.bind,
            nil,
            t.setID
    end,
    GetItemSpecInfo = function(link)
        return items[link].specs
    end,
    CanBeRefunded = function(loc)
        return bag[loc.slot].refund or false
    end,
    GetItemGUID = function(loc)
        return bag[loc.slot].guid
    end,
}
C_PlayerInfo = {
    CanUseItem = function(id)
        return not items[id].unusable
    end,
}
C_TooltipInfo = {
    GetItemByID = function(id)
        return { lines = { { leftText = items[id].tooltip or "Name" } } }
    end,
}
Auctionator =
    { API = { v1 = {
        GetAuctionPriceByItemLink = function(_, link)
            queries = queries + 1
            return prices[link]
        end,
    } } }
local serial = 0
local function add(t, slot)
    serial = serial + 1
    t = t or {}
    t.guid = "guid" .. serial
    t.itemID = t.itemID or serial
    t.hyperlink = t.hyperlink or "item:" .. t.itemID
    t.quality = t.quality or 1
    t.level = t.level or 20
    t.min = t.min or 10
    t.price = t.price or 100
    t.loc = t.loc or ""
    t.class = t.class or 15
    t.sub = t.sub or 0
    t.bind = t.bind or 0
    t.stackCount = t.stackCount or 1
    t.isBound = t.isBound or false
    items[t.hyperlink] = t
    items[t.itemID] = t
    if slot then
        gear[slot] = t.hyperlink
    else
        bag[#bag + 1] = t
    end
    return t
end
ItemLocation = {
    CreateFromBagAndSlot = function(_, b, i)
        return {
            slot = i,
            IsValid = function()
                return bag[i] ~= nil
            end,
        }
    end,
}
C_SpecializationInfo = {
    GetSpecialization = function()
        return 1
    end,
    GetSpecializationInfo = function()
        return 64
    end,
}
local balance = 0
function GetMoney()
    return balance
end
addon = {}
inv("ValoreScarti", addon)
merchant("ValoreScarti", addon)
local count = 0
local function test(label, fn)
    reset()
    local ok, e = pcall(fn)
    if not ok then
        error(label .. " " .. tostring(e))
    end
    count = count + 1
    print(count, label)
end
local function scan(all, hide)
    return addon.Scan(cfg, marks, all, not hide)
end
local function reason()
    local a = scan()
    return a[1] and a[1].reason
end
test("Gray stack multiplies vendor unit price", function()
    add({ quality = 0, stackCount = 7 })
    local a, v, _, b = scan()
    assert(v == 700 and b.gray == 700)
end)
test("Gray disabled", function()
    cfg.gray = false
    add({ quality = 0 })
    assert(not reason())
end)
test("Quest class, binding, quest ID and flag excluded despite marks", function()
    for _, t in ipairs({ { class = 12 }, { bind = 4 }, { quest = { questID = 7 } }, { quest = {
        isQuestItem = true,
    } } }) do
        marks[add(t).itemID] = true
    end
    assert(#scan(true) == 0)
end)
test("Class-restricted bound armor", function()
    add({ class = 4, tooltip = "Classes: Warrior, Rogue", isBound = true })
    assert(reason() == "unusable")
end)
test("Class list contains Mage", function()
    add({ class = 4, tooltip = "Classes: Warrior, Mage" })
    assert(not reason())
end)
test("Unusable bound weapon at level", function()
    add({ class = 2, loc = "INVTYPE_WEAPON", unusable = true, isBound = true })
    assert(reason() == "unusable")
end)
test("CanUseItem false above level bypassed without class line", function()
    add({ class = 4, loc = "INVTYPE_HEAD", unusable = true, min = 41, isBound = true })
    assert(not reason())
end)
test("Old green reaches configured gap, robe vs chest", function()
    add({ level = 32, loc = "INVTYPE_ROBE" }, 5)
    add({ class = 4, loc = "INVTYPE_CHEST", quality = 2 })
    assert(reason() == "oldGear")
    cfg.gearGap = 13
    assert(not reason())
end)
test("Empty second ring slot protects ring", function()
    add({ level = 50, loc = "INVTYPE_FINGER" }, 11)
    add({ class = 4, loc = "INVTYPE_FINGER" })
    assert(not reason())
end)
test("Food exactly 15 levels below", function()
    add({ class = 0, sub = 5, min = 25 })
    assert(reason() == "food")
    cfg.food = "keep"
    assert(not reason())
end)
test("Food with 14-level gap kept", function()
    add({ class = 0, sub = 5, min = 26 })
    assert(not reason())
end)
test("Potion and bandage use same threshold", function()
    add({ class = 0, sub = 1 })
    add({ class = 0, sub = 7 })
    assert(#scan() == 2)
    cfg.consumableGap = 31
    assert(#scan() == 0)
end)
test("Unpriced cold item pending then resolves", function()
    local t = add({ cold = true, quality = 0 })
    local a, v, p = scan()
    assert(p[t.itemID] and v == 0)
    t.cold = false
    assert(reason() == "gray")
end)
test("Bound item never requests market price", function()
    add({ isBound = true, quality = 0 })
    assert(not scan()[1].market and queries == 0)
end)
test("Market off suppresses queries", function()
    cfg.market = "off"
    add({ quality = 0 })
    assert(not scan()[1].market and queries == 0)
end)
test("Auctioneer error falls back to Auctionator", function()
    AucAdvanced = { API = {
        GetMarketValue = function()
            error("mock")
        end,
    } }
    prices[add({ quality = 0 }).hyperlink] = 300
    assert(scan()[1].source == "Auctionator")
    AucAdvanced = nil
end)
-- Load the shipped UI with minimal frame and timer stand-ins.
reset()
local frames, timers, events = {}, {}, nil
local F = {}
function F:SetScript(k, v)
    self.scripts[k] = v
end
function F:HookScript(k, v)
    local old = self.scripts[k]
    self.scripts[k] = function(...)
        if old then
            old(...)
        end
        v(...)
    end
end
function F:fire(k, ...)
    if self.scripts[k] then
        return self.scripts[k](self, ...)
    end
end
function F:Show()
    self.shown = true
end
function F:Hide()
    self.shown = false
    self:fire("OnHide")
end
function F:IsVisible()
    return self.shown and (not self.parent or self.parent:IsVisible())
end
function F:IsShown()
    return self.shown
end
function F:SetShown(b)
    self.shown = b
end
function F:GetName()
    return self.name
end
function F:SetText(t)
    self.text = t
end
function F:GetText()
    return self.text
end
function F:SetNumber(t)
    self.text = tostring(t)
end
function F:SetSize(w, h)
    self.w = w
    self.h = h
end
function F:GetWidth()
    return self.w or 0
end
function F:GetStringWidth()
    return 55
end
F.GetUnboundedStringWidth = F.GetStringWidth
function F:SetChecked(v)
    self.checked = v
end
function F:GetChecked()
    return self.checked
end
function F:SetEnabled(v)
    self.enabled = v
end
function F:IsEnabled()
    return self.enabled
end
function F:Disable()
    self.enabled = false
end
function F:RegisterEvent(e)
    events = self
end
function F:GetVerticalScroll()
    return 0
end
F.GetVerticalScrollRange = F.GetVerticalScroll
function F:SetPoint(anchor, b, c, d, e)
    self.anchor = b
end
function CreateFrame(kind, name, parent)
    local o = setmetatable(
        { kind = kind, name = name, parent = parent, scripts = {}, shown = true, enabled = true },
        { __index = F }
    )
    frames[#frames + 1] = o
    if name then
        _G[name] = o
    end
    return o
end
function F:CreateTexture()
    return CreateFrame("Texture", nil, self)
end
function F:CreateFontString()
    return CreateFrame("Label", nil, self)
end
for k in
    ("SetAllPoints SetColorTexture ClearAllPoints SetTextColor SetBlendMode SetMovable SetClampedToScreen RegisterForDrag SetTexture SetMaxLines SetFrameStrata SetToplevel EnableMouse SetHeight SetScrollChild SetAutoFocus SetNumeric SetMaxLetters SetJustifyH ClearFocus SetHitRectInsets RegisterForClicks SetTexCoord SetWidth UpdateScrollChildRect SetVerticalScroll StopMovingOrSizing"):gmatch(
        "%S+"
    )
do
    F[k] = function() end
end
C_Timer = {
    After = function(delay, fn)
        timers[#timers + 1] = { delay, fn }
    end,
}
function GetCoinTextureString(v)
    return tostring(v)
end
function IsShiftKeyDown()
    return false
end
GameTooltip = {
    Hide = function() end,
    IsOwned = function()
        return false
    end,
}
UIParent = CreateFrame("root")
UIParent.w = 1200
UISpecialFrames = {}
SlashCmdList = {}
ITEM_QUALITY_COLORS = {}
local function button(name)
    for _, f in ipairs(frames) do
        if f.caption and f.caption.text == name then
            return f
        end
    end
    error("button missing: " .. name)
end
local function flush()
    local todo = timers
    timers = {}
    for _, v in ipairs(todo) do
        v[2]()
    end
end
local function fire(e, ...)
    events:fire("OnEvent", e, ...)
end
local function check(label, ok)
    assert(ok, label)
    count = count + 1
    print(count, label)
end
local function plan()
    return scan(true)[1].plan
end
test("Old blue bound gear requires opt-in", function()
    add({ level = 60, loc = "INVTYPE_HEAD" }, 1)
    add({ quality = 3, class = 4, loc = "INVTYPE_HEAD", isBound = true })
    assert(plan() == "review")
    cfg.rare = true
    assert(plan() == "vendor")
end)
test("Generic weapon checks off hand", function()
    add({ level = 45, loc = "INVTYPE_WEAPON" }, 16)
    add({ level = 10, loc = "INVTYPE_WEAPON" }, 17)
    add({ class = 2, loc = "INVTYPE_WEAPON" })
    assert(not reason())
end)
test("Unknown specialization remains unclassified", function()
    add({ class = 4, loc = "INVTYPE_HEAD", specs = {} })
    assert(plan() == "keep")
end)
test("Current spec supported", function()
    add({ class = 4, loc = "INVTYPE_HEAD", specs = { 250, 64 } })
    assert(plan() == "keep")
end)
test("Other spec review keep sell", function()
    add({ class = 4, loc = "INVTYPE_HEAD", specs = { 250 }, isBound = true })
    assert(plan() == "review")
    cfg.offspec = "keep"
    assert(plan() == "keep")
    cfg.offspec = "sell"
    assert(plan() == "vendor")
end)
test("Other spec auction", function()
    cfg.offspec = "sell"
    prices[add({ class = 4, loc = "INVTYPE_HEAD", specs = { 250 } }).hyperlink] = 700
    assert(plan() == "auction")
end)
test("Set piece review", function()
    add({ class = 4, loc = "INVTYPE_HEAD", setID = 1 })
    assert(plan() == "review")
end)
test("Can use false for bound item", function()
    add({ class = 4, loc = "INVTYPE_HEAD", unusable = true, isBound = true })
    assert(plan() == "vendor")
end)
test("Food off blocks Scrap and positive marks", function()
    cfg.food = "keep"
    Scrap = {
        IsJunk = function()
            return true
        end,
    }
    local t = add({ class = 0, sub = 5 })
    assert(scan(true)[1].protection)
    marks[t.itemID] = true
    assert(scan(true)[1].protection)
end)
test("All food includes current common food", function()
    cfg.food = "all"
    add({ class = 0, sub = 5, min = 39, isBound = true })
    assert(plan() == "vendor")
end)
test("Special food remains in review", function()
    cfg.food = "all"
    add({ class = 0, sub = 5, quality = 2 })
    assert(plan() == "review")
end)
test("Whole stack reserve per item", function()
    cfg.reserve = 5
    local t = add({ class = 0, sub = 5, stackCount = 5, isBound = true })
    add({ class = 0, sub = 5, itemID = t.itemID, stackCount = 20, isBound = true })
    add({ class = 0, sub = 5, stackCount = 3, isBound = true })
    local a, v = scan()
    assert(#a == 1 and v == 2000)
end)
test("Scrap failure isolated", function()
    Scrap = {
        IsJunk = function()
            error("mock")
        end,
    }
    add()
    add({ quality = 0 })
    assert(#scan() == 1)
end)
test("Copy exclusion hard stop", function()
    local t = add({ quality = 0 })
    add({ quality = 0, itemID = t.itemID })
    marks.copies = { [t.guid] = false }
    assert(#scan() == 1 and scan(true)[2].protection)
end)
test("Legacy exclusion protected", function()
    local t = add({ quality = 0 })
    marks[t.itemID] = false
    assert(scan(true)[1].protection)
end)
test("Zero vendor and no value still priced", function()
    cfg.trade = true
    for _, t in ipairs({ { price = 0, class = 7 }, { hasNoValue = true, class = 7 } }) do
        prices[add(t).hyperlink] = 500
    end
    local a, v, _, _, tot = scan()
    assert(#a == 2 and v == 0 and tot.auction == 950)
end)
test("Locked stack out of HUD", function()
    add({ quality = 0, isLocked = true })
    local a, v = scan()
    assert(#a == 0 and v == 0)
end)
test("No price review and explicit vendor mode", function()
    cfg.trade = true
    add({ class = 7 })
    assert(plan() == "review")
    cfg.unknown = "vendor"
    assert(plan() == "vendor")
end)
test("Missing fallback on a zero vendor offer", function()
    cfg.trade = true
    cfg.market = "off"
    add({ class = 7, price = 0 })
    assert(plan() == "review")
end)
test("Fee flips winner", function()
    cfg.gain = 0
    prices[add({ quality = 0 }).hyperlink] = 104
    assert(plan() == "vendor")
end)
test("Neutral cut flips winner", function()
    cfg.gain = 0
    prices[add({ quality = 0 }).hyperlink] = 110
    assert(plan() == "auction")
    cfg.cut = 15
    assert(plan() == "vendor")
end)
test("Threshold per stack and HUD without list", function()
    local t = add({ quality = 0, stackCount = 3 })
    prices[t.hyperlink] = 150
    local a, v, _, _, tot = scan(false, true)
    assert(#a == 0 and tot.auction == 427 and v == 0 and tot.gain == 127)
    cfg.gain = 2
    assert(plan() == "vendor")
end)
test("Separate cash and estimates", function()
    prices[add({ quality = 0 }).hyperlink] = 600
    add({ quality = 0, isBound = true })
    local _, v, _, _, tot = scan()
    assert(v == 100 and tot.vendor == 100 and tot.auction == 570)
end)
for _, flags in ipairs({ { inSet = true }, { refund = true }, { isLocked = true }, { hasLoot = true }, {
    quality = 5,
}, {
    bind = 7,
} }) do
    test("Protect " .. next(flags), function()
        local t = add(flags)
        marks[t.itemID] = true
        assert(#scan() == 0 and scan(true)[1].protection)
    end)
end
local function newSale()
    local result = {}
    local seller = addon.NewSeller(function()
        return visible
    end, function(msg, n, money)
        result.msg, result.n, result.money = msg, n, money
    end)
    timers = {}
    balance = 0
    return seller, result
end
for _, key in ipairs({
    "itemID",
    "stackCount",
    "hyperlink",
    "price",
    "quest",
    "hasNoValue",
    "isLocked",
    "combat",
    "cursor",
    "merchant",
    "guid",
    "refund",
    "inSet",
    "isBound",
    "market",
}) do
    test("Recheck " .. key, function()
        local seller = newSale()
        local t = add({ quality = 0 })
        local a = scan()
        if key == "combat" then
            combat = true
        elseif key == "cursor" then
            cursor = "item"
        elseif key == "merchant" then
            visible = false
        elseif key == "quest" then
            t.quest = { isQuestItem = true }
        elseif key == "hyperlink" then
            t.hyperlink = "other"
        elseif key == "market" then
            prices[t.hyperlink] = 10000
        else
            t[key] = 900
        end
        seller.start(a, cfg, marks)
        assert(uses == 0 and not seller.busy())
    end)
end
test("No batch sale of auction winner", function()
    local seller = newSale()
    prices[add({ quality = 0 }).hyperlink] = 500
    seller.start(scan(), cfg, marks)
    assert(uses == 0)
end)
test("Only explicit single override for auction winner", function()
    local seller = newSale()
    prices[add({ quality = 0 }).hyperlink] = 500
    seller.start(scan(), cfg, marks, true)
    assert(uses == 1)
end)
test("No blind retry", function()
    local seller, r = newSale()
    add({ quality = 0 })
    seller.start(scan(), cfg, marks)
    seller.start(scan(), cfg, marks)
    assert(uses == 1)
    flush()
    assert(not seller.busy() and r.n == 0 and uses == 1)
end)
test("Batch needs both bag and money events in either order", function()
    local seller, r = newSale()
    local a = add({ quality = 0, price = 120 })
    add({ quality = 0 })
    seller.start(scan(), cfg, marks)
    assert(uses == 1)
    balance = 120
    seller.changed()
    assert(uses == 1)
    bag[1] = false
    seller.changed()
    flush()
    assert(uses == 2)
    bag[2] = false
    seller.changed()
    assert(seller.busy())
    balance = 220
    seller.changed()
    assert(r.n == 2 and r.money == 220 and not seller.busy())
end)
test("Stop after unrelated income", function()
    local seller, r = newSale()
    add({ quality = 0 })
    add({ quality = 0 })
    seller.start(scan(), cfg, marks)
    bag[1] = false
    balance = 123
    seller.changed()
    flush()
    assert(uses == 1 and r.n == 0)
end)
test("Cancel before next stack", function()
    local seller = newSale()
    add({ quality = 0 })
    add({ quality = 0 })
    seller.start(scan(), cfg, marks)
    bag[1] = false
    balance = 100
    seller.changed()
    seller.cancel()
    flush()
    assert(uses == 1)
end)
test("AH selection only after validation", function()
    local calls = 0
    AuctionHouseFrame = {
        IsShown = function()
            return true
        end,
        SetPostItem = function()
            calls = calls + 1
        end,
    }
    C_AuctionHouse = {
        IsSellItemValid = function()
            return false
        end,
    }
    local t = add({ quality = 0 })
    prices[t.hyperlink] = 500
    local a = scan()[1]
    assert(not addon.Stage(a, cfg, marks))
    C_AuctionHouse.IsSellItemValid = function()
        return true
    end
    assert(not addon.Stage(a, cfg, marks))
    a = scan()[1]
    assert(addon.Stage(a, cfg, marks))
    combat = true
    assert(not addon.Stage(a, cfg, marks))
    combat = false
    t.isBound = true
    assert(not addon.Stage(a, cfg, marks))
    assert(calls == 1)
    AuctionHouseFrame = nil
end)
test("Shortest deposit by item or commodity", function()
    local t = add({ quality = 0 })
    local e = scan()[1]
    AuctionHouseFrame = {
        IsShown = function()
            return true
        end,
    }
    Enum.ItemCommodityStatus = { Item = 1, Commodity = 2 }
    C_AuctionHouse = {
        GetItemCommodityStatus = function()
            return 1
        end,
        CalculateItemDeposit = function(loc, d, n)
            assert(d == 1 and n == 1)
            return 20
        end,
        CalculateCommodityDeposit = function(id, d, n)
            assert(id == t.itemID and d == 1)
            return 30
        end,
    }
    assert(addon.Deposit(e) == 20)
    C_AuctionHouse.GetItemCommodityStatus = function()
        return 2
    end
    assert(addon.Deposit(e) == 30)
    t.guid = "new"
    assert(not addon.Deposit(e))
    AuctionHouseFrame = nil
    C_AuctionHouse = nil
end)
test("Trade timer blocks even marked gear", function()
    BIND_TRADE_TIME_REMAINING = "Trade for %s"
    C_TooltipInfo.GetBagItem = function()
        return { lines = { { leftText = "Trade for 1 hour" } } }
    end
    marks[add({ class = 4, loc = "INVTYPE_HEAD", isBound = true }).itemID] = true
    assert(scan(true)[1].protection == "Trade window")
    BIND_TRADE_TIME_REMAINING = nil
    C_TooltipInfo.GetBagItem = nil
end)
test("Item-wide rare mark requires review", function()
    marks[add({ class = 4, quality = 3, isBound = true }).itemID] = true
    assert(plan() == "review")
end)
test("Offspec keep beats old gear", function()
    cfg.offspec = "keep"
    add({ level = 60, loc = "INVTYPE_HEAD" }, 1)
    add({ class = 4, loc = "INVTYPE_HEAD", specs = { 250 }, isBound = true })
    assert(scan(true)[1].protection)
end)
test("Absent provider and bad quotes", function()
    cfg.trade = true
    local t = add({ class = 7 })
    prices[t.hyperlink] = math.huge
    assert(plan() == "review")
    prices[t.hyperlink] = 0
    assert(plan() == "review")
end)
test("Changed GUID before next batch call", function()
    local seller, r = newSale()
    add({ quality = 0 })
    local t = add({ quality = 0 })
    seller.start(scan(), cfg, marks)
    bag[1] = false
    balance = 100
    seller.changed()
    t.guid = "other"
    flush()
    assert(r.n == 1 and uses == 1)
end)
test("Duplicate link single price lookup", function()
    local t = add({ quality = 0 })
    add({ itemID = t.itemID, quality = 0 })
    prices[t.hyperlink] = 900
    local a = scan()
    assert(#a == 2 and queries == 1)
end)
reset()
timers = {}
ui("ValoreScarti", addon)
ValoreScartiDB = {
    position = { "bad", "invalid", 1, 2 },
    settings = { food = false, market = "bad", hudMode = "bad", gearGap = 200, consumableGap = 0 },
}
fire("ADDON_LOADED", "ValoreScarti")
local s = ValoreScartiDB.settings
check(
    "Migration",
    s.food == "keep" and s.market == "auto" and s.hudMode == "full" and s.gearGap == 99 and s.consumableGap == 1
)
add({ quality = 0 })
add({ quality = 0, price = 60 })
fire("MERCHANT_SHOW")
flush()
check("Opens at merchant without selling", ValoreScartiPanel.shown and uses == 0)
button("Options"):fire("OnClick")
local ci, ni = 0, 0
for _, f in ipairs(frames) do
    if f.kind == "CheckButton" then
        ci = ci + 1
        local key = (
            { "gray", "unusable", "oldGear", "rare", "trade", "consumables", "scrap", "hud", "merchant" }
        )[ci]
        local prev = s[key]
        f:SetChecked(not prev)
        f:fire("OnClick")
        check("Checkbox " .. key, s[key] == not prev)
        f:SetChecked(prev)
        f:fire("OnClick")
    elseif f.kind == "EditBox" then
        ni = ni + 1
        f:SetText("17")
        f:fire("OnEditFocusLost")
        local key = ({ "gearGap", "consumableGap", "reserve", "gain" })[ni]
        check("Threshold " .. key, s[key] == 17)
    end
end
for _, pair in ipairs({
    { "Review", "offspec" },
    { "Keep all", "food" },
    { "Auto", "market" },
    { "Faction 5%", "cut" },
    { "Review", "unknown" },
    { "Title, icon & money", "hudMode" },
    { "Vendor + AH split", "hudTotal" },
}) do
    local old = s[pair[2]]
    button(pair[1]):fire("OnClick")
    check("Cycle " .. pair[2], s[pair[2]] ~= old)
end
button("Reset options"):fire("OnClick")
for k, v in pairs(addon.defaults) do
    assert(s[k] == v, k)
end
button("Back to list"):fire("OnClick")
flush()
local bulk = button("Sell vendor items (2)")
bulk:fire("OnClick")
check("Preview only", uses == 0)
button("Cancel"):fire("OnClick")
check("Cancelled preview", uses == 0)
bulk:fire("OnClick")
bulk:fire("OnClick")
check("Explicit batch confirmation", uses == 1)
fire("MERCHANT_CLOSED")
flush()
check("Closed merchant stops queue", not ValoreScartiPanel.shown and uses == 1)
s.merchant = false
fire("MERCHANT_SHOW")
flush()
check("Auto open disabled", not ValoreScartiPanel.shown)
SlashCmdList.VALORESCARTI()
check("Slash toggle works", ValoreScartiPanel.shown)
local function hasLabel(parent, text)
    for _, frame in ipairs(frames) do
        if frame.kind == "Label" and frame.parent == parent and frame.text == text then
            return true
        end
    end
    return false
end

prices[bag[1].hyperlink] = 1000
for _, pair in ipairs({ { "split", "V 60   AH 950" }, { "combined", "1010" }, { "vendor", "60" } }) do
    s.hudTotal = pair[1]
    fire("BAG_UPDATE_DELAYED")
    flush()
    check("Plain tracker total in " .. pair[1] .. " mode", hasLabel(ValoreScartiHUD, pair[2]))
end
local header
for _, frame in ipairs(frames) do
    if frame.parent == ValoreScartiPanel and hasLabel(frame, "Junky Forever") then
        header = frame
        break
    end
end
check("Plain panel auction total", header and hasLabel(header, "V 60   AH 950   Review 0"))
print("Passed", count)
