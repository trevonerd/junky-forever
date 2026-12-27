local addonName, addon = ...
local bags = C_Container
local getItemInfo = C_Item.GetItemInfo or GetItemInfo
local classes, quality = Enum.ItemClass, Enum.ItemQuality
local consumable, bind = Enum.ItemConsumableSubclass, Enum.ItemBind
local backpack = BACKPACK_CONTAINER or 0
local ammoClasses = {HUNTER = true, ROGUE = true, WARRIOR = true}
local classListPattern = ITEM_CLASSES_ALLOWED and
    "^" .. ITEM_CLASSES_ALLOWED:gsub("(%W)", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
local allowedClassesByItem = {}

local equipmentSlots = {
    INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3},
    INVTYPE_CHEST = {5}, INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7},
    INVTYPE_FEET = {8}, INVTYPE_WRIST = {9}, INVTYPE_HAND = {10},
    INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_CLOAK = {15},
    INVTYPE_WEAPONMAINHAND = {16}, INVTYPE_WEAPONOFFHAND = {17},
    INVTYPE_WEAPON = {16}, INVTYPE_2HWEAPON = {16},
    INVTYPE_SHIELD = {17}, INVTYPE_HOLDABLE = {17}, INVTYPE_RANGED = {18},
    INVTYPE_RANGEDRIGHT = {18}, INVTYPE_RELIC = {18},
}
equipmentSlots.INVTYPE_ROBE = equipmentSlots.INVTYPE_CHEST

addon.defaults = {
    gray = true, unusable = true, food = true, oldGear = true,
    consumables = true, scrap = true, hud = true, merchant = true,
    consumableGap = 15, gearGap = 12, market = "auto", hudMode = "full",
}

local function equipmentType(equipLoc)
    if equipLoc == "INVTYPE_ROBE" then return "INVTYPE_CHEST" end
    return equipLoc
end

local function olderThanEquipped(inventory, equipLoc, level, gap)
    local slots = equipmentSlots[equipLoc]
    if not slots or not level or level == 0 then return false end
    for _, slot in ipairs(slots) do
        local equipped = inventory[slot]
        if not equipped or equipped.type ~= equipmentType(equipLoc) or equipped.level - level < gap then
            return false
        end
    end
    return true
end

local function getAllowedClasses(itemID)
    if not classListPattern or not C_TooltipInfo or not C_TooltipInfo.GetItemByID then return end
    if allowedClassesByItem[itemID] ~= nil then return allowedClassesByItem[itemID] end
    local tooltip = C_TooltipInfo.GetItemByID(itemID)
    if not tooltip or not tooltip.lines or #tooltip.lines == 0 then return end
    for _, line in ipairs(tooltip.lines) do
        local allowed = line.leftText and line.leftText:gsub("|cn[%w_]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", "")
            :gsub("|r", ""):match(classListPattern)
        if allowed then
            allowedClassesByItem[itemID] = allowed:lower()
            return allowedClassesByItem[itemID]
        end
    end
    allowedClassesByItem[itemID] = false
end

local function isClassRestricted(itemID, className, playerClass)
    local allowed = getAllowedClasses(itemID)
    if not allowed then return false end
    local maleName = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[playerClass] or className
    local femaleName = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[playerClass] or className
    return not (allowed:find(maleName:lower(), 1, true) or allowed:find(femaleName:lower(), 1, true))
end

local function classify(item, bag, slot, info, playerLevel, className, playerClass, equipped, settings, marks)
    local marked = marks[item.itemID]
    if type(marked) == "boolean" then return marked and "marked" or nil end
    if info.quality == quality.Poor then return settings.gray and "gray" or nil end
    if settings.unusable and playerClass then
        if info.class == classes.Projectile then
            if not ammoClasses[playerClass] then return "unusable" end
        elseif className and isClassRestricted(item.itemID, className, playerClass) then
            return "unusable"
        end
    end
    if info.minLevel <= playerLevel and (info.class == classes.Weapon or info.class == classes.Armor)
        and info.equipLoc ~= "" then
        if settings.unusable and C_PlayerInfo and C_PlayerInfo.CanUseItem
            and C_PlayerInfo.CanUseItem(item.itemID) == false then
            return "unusable"
        end
        if settings.oldGear and info.quality <= quality.Uncommon
            and olderThanEquipped(equipped, info.equipLoc, info.level, settings.gearGap) then
            return "oldGear"
        end
    end
    if info.class == classes.Consumable and info.quality <= quality.Common then
        local level = info.minLevel > 0 and info.minLevel or info.level
        if level and level > 0 and playerLevel - level >= settings.consumableGap then
            if settings.food and info.subclass == consumable.Fooddrink then return "food" end
            if settings.consumables and (info.subclass == consumable.Potion
                or info.subclass == consumable.Bandage) then
                return "consumables"
            end
        end
    end
    if settings.scrap and Scrap and type(Scrap.IsJunk) == "function" and Scrap:IsJunk(item.itemID, bag, slot) then
        return "scrap"
    end
end

local function getMarketPrice(link, provider)
    local auctioneer = AucAdvanced and AucAdvanced.API and AucAdvanced.API.GetMarketValue
    if (provider == "auto" or provider == "Auctioneer") and type(auctioneer) == "function" then
        local ok, value = pcall(auctioneer, link)
        if ok and type(value) == "number" and value > 0 then return value, "Auctioneer" end
    end
    local auctionator = Auctionator and Auctionator.API and Auctionator.API.v1
    if (provider == "auto" or provider == "Auctionator") and auctionator
        and type(auctionator.GetAuctionPriceByItemLink) == "function" then
        local ok, value = pcall(auctionator.GetAuctionPriceByItemLink, addonName, link)
        if ok and type(value) == "number" and value > 0 then return value, "Auctionator" end
    end
end

local function isQuestItem(bag, slot, class, bindType)
    if class == classes.Questitem or bindType == bind.Quest then return true end
    local quest = bags.GetContainerItemQuestInfo(bag, slot)
    return quest and (quest.isQuestItem or (quest.questID or 0) > 0)
end

function addon.Scan(settings, marks, showAll, showList)
    local entries, pending, breakdown, equipped, marketCache = {}, {}, {}, {}, {}
    local total = 0
    local playerLevel = UnitLevel("player")
    local className, playerClass = UnitClass("player")
    if settings.oldGear then
        for slot = 1, 18 do
            local link = GetInventoryItemLink("player", slot)
            if link then
                local name, _, _, level, _, _, _, _, equipLoc = getItemInfo(link)
                if name then
                    equipped[slot] = {level = level, type = equipmentType(equipLoc)}
                else
                    local id = GetInventoryItemID("player", slot)
                    if id then pending[id] = true end
                end
            end
        end
    end

    for bag = backpack, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS do
        for slot = 1, bags.GetContainerNumSlots(bag) do
            local item = bags.GetContainerItemInfo(bag, slot)
            if item and item.itemID and not item.hasNoValue then
                local name, link, rarity, level, minLevel, _, _, _, equipLoc, icon, price, class, subclass, bindType =
                    getItemInfo(item.hyperlink or item.itemID)
                if not name or price == nil then
                    pending[item.itemID] = true
                elseif price > 0 and not isQuestItem(bag, slot, class, bindType) then
                    local info = {quality = rarity or item.quality or quality.Common, level = level,
                        minLevel = minLevel or 0, equipLoc = equipLoc or "", class = class, subclass = subclass}
                    local reason = classify(item, bag, slot, info, playerLevel, className, playerClass,
                        equipped, settings, marks)
                    local value = price * item.stackCount
                    if reason then
                        total = total + value
                        breakdown[reason] = (breakdown[reason] or 0) + value
                    end
                    if showList and (reason or showAll) then
                        link = item.hyperlink or link
                        local market
                        local bound = item.isBound
                        if bound == nil and C_Item.IsBound and ItemLocation then
                            bound = C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag, slot))
                        end
                        if bound == false and (not bindType or bindType <= bind.OnUse) and link
                            and settings.market ~= "off" then
                            market = marketCache[link]
                            if not market then
                                local unitPrice, source = getMarketPrice(link, settings.market)
                                market = {price = unitPrice, source = source}
                                marketCache[link] = market
                            end
                        end
                        entries[#entries + 1] = {
                            id = item.itemID, name = name, link = link, icon = icon, quality = info.quality,
                            bag = bag, slot = slot, count = item.stackCount, value = value, reason = reason,
                            locked = item.isLocked, bound = bound or (bindType and bindType > bind.OnUse),
                            market = market and market.price and math.floor(market.price * item.stackCount + 0.5),
                            source = market and market.source,
                        }
                    end
                end
            end
        end
    end
    table.sort(entries, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        if a.name ~= b.name then return a.name < b.name end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    return entries, total, pending, breakdown
end

function addon.Sell(entry)
    if not entry or not MerchantFrame or not MerchantFrame:IsVisible() or InCombatLockdown()
        or GetCursorInfo() then return false end
    local item = bags.GetContainerItemInfo(entry.bag, entry.slot)
    if not item or item.isLocked or item.hasNoValue or item.itemID ~= entry.id
        or item.hyperlink ~= entry.link or item.stackCount ~= entry.count then return false end
    local _, _, _, _, _, _, _, _, _, _, price, class, _, bindType = getItemInfo(item.hyperlink)
    if not price or price * item.stackCount ~= entry.value or isQuestItem(entry.bag, entry.slot, class, bindType) then
        return false
    end
    bags.UseContainerItem(entry.bag, entry.slot)
    return true
end
