local addonName, addon = ...
local bags = C_Container
local getItemInfo = C_Item.GetItemInfo or GetItemInfo
local classes, quality = Enum.ItemClass, Enum.ItemQuality
local consumable, bind = Enum.ItemConsumableSubclass, Enum.ItemBind
local backpack = BACKPACK_CONTAINER or 0
local ammoClasses = { HUNTER = true, ROGUE = true, WARRIOR = true }
local classListPattern = ITEM_CLASSES_ALLOWED
    and "^" .. ITEM_CLASSES_ALLOWED:gsub("(%W)", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
local allowedClassesByItem = {}

local equipmentSlots = {
    INVTYPE_HEAD = { 1 },
    INVTYPE_NECK = { 2 },
    INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 },
    INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_WEAPON = { 16 },
    INVTYPE_2HWEAPON = { 16 },
    INVTYPE_SHIELD = { 17 },
    INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_RELIC = { 18 },
}
equipmentSlots.INVTYPE_ROBE = equipmentSlots.INVTYPE_CHEST

addon.defaults = {
    gray = true,
    unusable = true,
    food = "old",
    oldGear = true,
    consumables = true,
    scrap = true,
    hud = true,
    merchant = true,
    consumableGap = 15,
    gearGap = 12,
    market = "auto",
    hudMode = "full",
    offspec = "review",
    rare = false,
    trade = false,
    gain = 1,
    cut = 5,
    reserve = 0,
    unknown = "review",
    hudTotal = "split",
}

local function equipmentType(equipLoc)
    if equipLoc == "INVTYPE_ROBE" then
        return "INVTYPE_CHEST"
    end
    return equipLoc
end

local function olderThanEquipped(inventory, equipLoc, level, gap)
    local slots = equipmentSlots[equipLoc]
    if equipLoc == "INVTYPE_WEAPON" and inventory[17] and inventory[17].type == "INVTYPE_WEAPON" then
        slots = { 16, 17 }
    end
    if not slots or not level or level == 0 then
        return false
    end
    for _, slot in ipairs(slots) do
        local equipped = inventory[slot]
        if
            not equipped
            or not equipped.level
            or equipped.type ~= equipmentType(equipLoc)
            or equipped.level - level < gap
        then
            return false
        end
    end
    return true
end

local function getAllowedClasses(itemID)
    if not classListPattern or not C_TooltipInfo or not C_TooltipInfo.GetItemByID then
        return
    end
    if allowedClassesByItem[itemID] ~= nil then
        return allowedClassesByItem[itemID]
    end
    local tooltip = C_TooltipInfo.GetItemByID(itemID)
    if not tooltip or not tooltip.lines or #tooltip.lines == 0 then
        return
    end
    for _, line in ipairs(tooltip.lines) do
        local allowed = line.leftText
            and line.leftText
                :gsub("|cn[%w_]+:", "")
                :gsub("|c%x%x%x%x%x%x%x%x", "")
                :gsub("|r", "")
                :match(classListPattern)
        if allowed then
            allowedClassesByItem[itemID] = allowed:lower()
            return allowedClassesByItem[itemID]
        end
    end
end

local function isClassRestricted(itemID, className, playerClass)
    local allowed = getAllowedClasses(itemID)
    if not allowed then
        return false
    end
    local maleName = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[playerClass] or className
    local femaleName = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[playerClass] or className
    return not (allowed:find(maleName:lower(), 1, true) or allowed:find(femaleName:lower(), 1, true))
end

local function safe(fn, ...)
    if type(fn) ~= "function" then
        return
    end
    local ok, value = pcall(fn, ...)
    if ok then
        return value
    end
end

function addon.Location(bag, slot)
    if ItemLocation then
        return ItemLocation:CreateFromBagAndSlot(bag, slot)
    end
end

local function activeSpec()
    local api = C_SpecializationInfo or {}
    local index = safe(api.GetSpecialization or GetSpecialization)
    if index and index > 0 then
        local id = safe(api.GetSpecializationInfo or GetSpecializationInfo, index)
        if id and id > 0 then
            return id
        end
    end
end

local function offSpec(link, spec)
    if not spec then
        return false
    end
    local ids = safe(C_Item.GetItemSpecInfo or GetItemSpecInfo, link)
    if type(ids) ~= "table" or #ids == 0 then
        return false
    end
    for _, id in ipairs(ids) do
        if id == spec or type(id) ~= "number" or id <= 0 then
            return false
        end
    end
    return true
end

local function protected(e, item, loc)
    if item.isLocked then
        return "Locked"
    end
    if item.hasLoot then
        return "Contains loot"
    end
    if e.quality >= 5 or e.class == classes.WoWToken then
        return "Protected quality"
    end
    if e.bind and e.bind > bind.Quest then
        return "Account or special bind"
    end
    if bags.GetContainerItemEquipmentSetInfo and bags.GetContainerItemEquipmentSetInfo(e.bag, e.slot) then
        return "Equipment set"
    end
    if loc and C_Item.CanBeRefunded and C_Item.CanBeRefunded(loc) then
        return "Refundable"
    end
    if e.bound and C_TooltipInfo and C_TooltipInfo.GetBagItem and BIND_TRADE_TIME_REMAINING then
        local tip = safe(C_TooltipInfo.GetBagItem, e.bag, e.slot)
        local prefix = BIND_TRADE_TIME_REMAINING:match("^([^%%]+)")
        if not tip or not tip.lines or #tip.lines == 0 then
            return "Checking trade timer"
        end
        for _, line in ipairs(tip.lines) do
            if line.leftText and prefix and line.leftText:find(prefix, 1, true) then
                return "Trade window"
            end
        end
    end
end

-- Check explicit class restrictions even when the character is below the item's level.
local function classify(e, ctx, s, marks)
    local mark = e.guid and marks.copies and marks.copies[e.guid]
    if mark == nil then
        mark = marks[e.id]
    end
    if mark == false then
        e.protection = "Kept by you"
        return
    end
    if e.food and s.food == "keep" then
        e.protection = "Food protected"
        return
    end
    if mark == true then
        if not (e.guid and marks.copies and marks.copies[e.guid]) and e.quality >= 3 then
            return "check", "Review item-wide mark"
        end
        return "marked"
    end
    if e.quality == quality.Poor then
        if s.gray then
            return "gray"
        end
        return nil, "Poor quality off"
    end
    if e.food then
        if e.quality > quality.Common then
            return "check", "Special food"
        end
        if s.food == "all" or e.oldConsumable then
            return "food"
        end
        return nil, "Current food"
    end
    if
        s.unusable
        and ctx.class
        and (
            e.class == classes.Projectile and not ammoClasses[ctx.class]
            or ctx.name and isClassRestricted(e.id, ctx.name, ctx.class)
        )
    then
        return "unusable"
    end
    if e.gear then
        if e.minLevel > ctx.level then
            return nil, "Future gear"
        end
        if s.unusable and C_PlayerInfo and safe(C_PlayerInfo.CanUseItem, e.id) == false then
            if not e.bound and e.quality >= 3 and not s.rare then
                return "check", "Check proficiency"
            end
            return "unusable"
        end
        if e.setID and e.setID > 0 then
            return "check", "Set piece"
        end
        local mismatch = offSpec(e.link, ctx.spec)
        if mismatch and s.offspec == "keep" then
            e.protection = "Other spec"
            return
        end
        local old = s.oldGear and olderThanEquipped(ctx.gear, e.equipLoc, e.level, s.gearGap)
        if (old or mismatch) and e.quality > quality.Uncommon and not s.rare then
            return "check", "Rare or epic gear"
        end
        if mismatch then
            if s.offspec == "sell" then
                return "offspec"
            end
            return "check", "Other spec"
        end
        if old then
            return "oldGear"
        end
    end
    if
        s.consumables
        and e.class == classes.Consumable
        and e.quality <= quality.Common
        and e.oldConsumable
        and (e.subclass == consumable.Potion or e.subclass == consumable.Bandage)
    then
        return "consumables"
    end
    if
        s.trade and (e.class == classes.Tradegoods or e.class == classes.Reagent or e.class == classes.Recipe)
    then
        return "trade"
    end
    if s.scrap and Scrap and safe(Scrap.IsJunk, Scrap, e.id, e.bag, e.slot) then
        if e.gear and e.quality > quality.Uncommon then
            return "check", "Scrap flagged gear"
        end
        return "scrap"
    end
    return nil, "Outside rules"
end

local function getMarketPrice(link, provider)
    local auctioneer = AucAdvanced and AucAdvanced.API and AucAdvanced.API.GetMarketValue
    if (provider == "auto" or provider == "Auctioneer") and type(auctioneer) == "function" then
        local ok, value = pcall(auctioneer, link)
        if ok and type(value) == "number" and value > 0 then
            return value, "Auctioneer"
        end
    end
    local auctionator = Auctionator and Auctionator.API and Auctionator.API.v1
    if
        (provider == "auto" or provider == "Auctionator")
        and auctionator
        and type(auctionator.GetAuctionPriceByItemLink) == "function"
    then
        local ok, value = pcall(auctionator.GetAuctionPriceByItemLink, addonName, link)
        if ok and type(value) == "number" and value > 0 then
            return value, "Auctionator"
        end
    end
end

local function isQuestItem(bag, slot, class, bindType)
    if class == classes.Questitem or bindType == bind.Quest then
        return true
    end
    local quest = bags.GetContainerItemQuestInfo(bag, slot)
    return quest and (quest.isQuestItem or (quest.questID or 0) > 0)
end

-- Retain whole stacks per food ID. Never sell through the reserve.
local function reserveFood(entries, limit)
    if limit <= 0 then
        return
    end
    local saved = {}
    for _, e in ipairs(entries) do
        if e.food and not e.reason and not e.locked then
            saved[e.id] = (saved[e.id] or 0) + e.count
        end
    end
    table.sort(entries, function(a, b)
        if a.count ~= b.count then
            return a.count < b.count
        end
        if a.bag ~= b.bag then
            return a.bag < b.bag
        end
        return a.slot < b.slot
    end)
    for _, e in ipairs(entries) do
        if e.food and e.reason and (saved[e.id] or 0) < limit then
            saved[e.id] = (saved[e.id] or 0) + e.count
            e.reason, e.protection = nil, "Food reserve"
        end
    end
end

function addon.Deposit(e)
    local ah = C_AuctionHouse
    if not ah or not AuctionHouseFrame or not AuctionHouseFrame:IsShown() or not Enum.ItemCommodityStatus then
        return
    end
    local loc = addon.Location(e.bag, e.slot)
    if not loc or not loc:IsValid() or safe(C_Item.GetItemGUID, loc) ~= e.guid then
        return
    end
    local status = safe(ah.GetItemCommodityStatus, loc)
    if status == Enum.ItemCommodityStatus.Commodity then
        return safe(ah.CalculateCommodityDeposit, e.id, 1, e.count)
    elseif status == Enum.ItemCommodityStatus.Item then
        return safe(ah.CalculateItemDeposit, loc, 1, e.count)
    end
end

local function route(e, s, cache)
    if e.protection then
        return "keep", e.protection
    end
    if not e.bound and AuctionHouseFrame and AuctionHouseFrame:IsShown() and C_AuctionHouse then
        local loc = addon.Location(e.bag, e.slot)
        if loc and safe(C_AuctionHouse.IsSellItemValid, loc, false) == false then
            e.invalidAuction = true
            if e.reason then
                return "review", "AH unavailable"
            end
        end
    end
    if not e.invalidAuction and not e.bound and e.link and s.market ~= "off" and e.bind ~= bind.OnAcquire then
        local m = cache[e.link]
        if not m then
            local unit, source = getMarketPrice(e.link, s.market)
            m = { unit = unit, source = source }
            cache[e.link] = m
        end
        if m.unit and m.unit < 1e12 then
            e.market = math.floor(m.unit * e.count + 0.5)
            e.net = math.floor(e.market * (100 - s.cut) / 100)
            e.source = m.source
        end
    end
    if e.reason == "check" then
        return "review", e.note
    end
    if not e.reason then
        return "keep", e.note
    end
    if e.net and e.net > e.value and e.net - e.value >= s.gain * 100 then
        return "auction"
    end
    if e.value == 0 then
        return "review", "No vendor offer"
    end
    if
        not e.bound
        and not e.net
        and s.market ~= "off"
        and e.quality > quality.Poor
        and s.unknown == "review"
    then
        return "review", "No AH quote"
    end
    return "vendor"
end

local function inspect(bag, slot, item, ctx, s, marks, pending)
    local id = item.itemID
    local name, link, rarity, level, minLevel, _, _, _, equipLoc, icon, price, class, subclass, bindType, _, setID =
        getItemInfo(item.hyperlink or id)
    if
        not name
        or not price
        or not class
        or not level
        or not minLevel
        or not item.hyperlink
        or not item.stackCount
        or not (rarity or item.quality)
    then
        pending[id] = true
        return
    end
    if isQuestItem(bag, slot, class, bindType) then
        return
    end
    local loc = addon.Location(bag, slot)
    local bound = item.isBound
    if bound == nil and loc then
        bound = safe(C_Item.IsBound, loc)
    end
    if item.hasNoValue then
        price = 0
    end
    if price == 0 and bound then
        return
    end
    local target = minLevel and minLevel > 0 and minLevel or level
    local e = {
        bag = bag,
        slot = slot,
        id = id,
        name = name,
        link = item.hyperlink,
        icon = icon,
        quality = rarity or item.quality,
        count = item.stackCount,
        value = price * item.stackCount,
        class = class,
        subclass = subclass,
        bind = bindType,
        level = level,
        minLevel = minLevel or 0,
        equipLoc = equipLoc or "",
        setID = setID,
        gear = (class == classes.Weapon or class == classes.Armor) and equipLoc and equipLoc ~= "",
        food = class == classes.Consumable and subclass == consumable.Fooddrink,
        oldConsumable = target > 0 and ctx.level - target >= s.consumableGap,
        bound = bound or bindType == bind.OnAcquire,
        locked = item.isLocked,
        guid = loc and safe(C_Item.GetItemGUID, loc),
    }
    e.protection = protected(e, item, loc)
    if bound == nil or not bindType then
        e.protection = "Unknown binding"
    end
    if not e.protection then
        e.reason, e.note = classify(e, ctx, s, marks)
    end
    return e
end

function addon.Scan(settings, marks, showAll, showList)
    local entries, pending, breakdown, equipped, marketCache = {}, {}, {}, {}, {}
    local totals = { vendor = 0, auction = 0, gain = 0, stacks = 0, review = 0 }
    local playerLevel = UnitLevel("player")
    local className, playerClass = UnitClass("player")
    if settings.oldGear then
        for slot = 1, 18 do
            local link = GetInventoryItemLink("player", slot)
            if link then
                local name, _, _, level, _, _, _, _, equipLoc = getItemInfo(link)
                if name then
                    equipped[slot] = { level = level, type = equipmentType(equipLoc) }
                else
                    local id = GetInventoryItemID("player", slot)
                    if id then
                        pending[id] = true
                    end
                end
            end
        end
    end
    local ctx =
        { level = playerLevel, name = className, class = playerClass, gear = equipped, spec = activeSpec() }
    for bag = backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local item = bags.GetContainerItemInfo(bag, slot)
            if item and item.itemID then
                local e = inspect(bag, slot, item, ctx, settings, marks, pending)
                if e then
                    entries[#entries + 1] = e
                end
            end
        end
    end
    reserveFood(entries, settings.reserve)
    local list = {}
    for _, e in ipairs(entries) do
        if e.reason or showAll then
            e.plan, e.detail = route(e, settings, marketCache)
            if e.plan == "vendor" then
                totals.vendor = totals.vendor + e.value
                totals.stacks = totals.stacks + 1
                breakdown[e.reason] = (breakdown[e.reason] or 0) + e.value
            elseif e.plan == "auction" then
                totals.auction = totals.auction + e.net
                totals.gain = totals.gain + e.net - e.value
            elseif e.plan == "review" then
                totals.review = totals.review + 1
            end
            if showList then
                list[#list + 1] = e
            end
        end
    end
    local order = { vendor = 1, auction = 2, review = 3, keep = 4 }
    table.sort(list, function(a, b)
        if a.plan ~= b.plan then
            return order[a.plan] < order[b.plan]
        end
        if a.plan == "auction" and a.net - a.value ~= b.net - b.value then
            return a.net - a.value > b.net - b.value
        end
        if a.value ~= b.value then
            return a.value > b.value
        end
        if a.bag ~= b.bag then
            return a.bag < b.bag
        end
        return a.slot < b.slot
    end)
    return list, totals.vendor, pending, breakdown, totals
end
