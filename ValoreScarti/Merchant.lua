local _, addon = ...
local bags = C_Container

function addon.Same(a, b)
    return a
        and b
        and a.bag == b.bag
        and a.slot == b.slot
        and a.id == b.id
        and a.guid == b.guid
        and a.link == b.link
        and a.count == b.count
        and a.value == b.value
        and a.bound == b.bound
        and a.plan == b.plan
        and a.reason == b.reason
        and a.detail == b.detail
        and a.net == b.net
end

function addon.Recheck(entry, settings, marks)
    if not entry or InCombatLockdown() or GetCursorInfo() then
        return
    end
    local list = addon.Scan(settings, marks, true, true)
    for _, e in ipairs(list) do
        if addon.Same(e, entry) and not e.protection and not e.locked then
            return e
        end
    end
end

function addon.Stage(entry, settings, marks)
    local e = addon.Recheck(entry, settings, marks)
    if
        not e
        or e.bound
        or not AuctionHouseFrame
        or not AuctionHouseFrame:IsShown()
        or not AuctionHouseFrame.SetPostItem
        or not C_AuctionHouse
    then
        return false
    end
    local loc = addon.Location(e.bag, e.slot)
    if not loc or not loc:IsValid() or not C_AuctionHouse.IsSellItemValid(loc, false) then
        return false
    end
    if AuctionHouseMultisellProgressFrame and AuctionHouseMultisellProgressFrame:IsShown() then
        return false
    end
    if
        C_AuctionHouse.GetItemCommodityStatus
        and Enum.ItemCommodityStatus
        and C_AuctionHouse.GetItemCommodityStatus(loc) == Enum.ItemCommodityStatus.Unknown
    then
        return false
    end
    return pcall(AuctionHouseFrame.SetPostItem, AuctionHouseFrame, loc)
end

-- One outstanding request. No blind retries or sales outside the confirmed snapshot.
function addon.NewSeller(ready, notify)
    local job
    local seller = {}
    local function finish(message)
        local old = job
        job = nil
        if old then
            notify(message, old.done, old.money)
        end
    end
    function seller.busy()
        return job ~= nil
    end
    function seller.cancel()
        finish("Stopped")
    end
    local function advance()
        local j = job
        if not j or j.current then
            return
        end
        local wanted = j.queue[j.done + 1]
        if not wanted then
            return finish("Sold")
        end
        if not ready() or not MerchantFrame or not MerchantFrame:IsVisible() then
            return finish("Merchant closed")
        end
        local e = addon.Recheck(wanted, j.settings, j.marks)
        if not e or e.value <= 0 or (not j.single and (e.plan ~= "vendor" or not e.guid)) then
            return finish("Stack or rules changed")
        end
        j.current = e
        j.before = GetMoney()
        local success = pcall(bags.UseContainerItem, e.bag, e.slot)
        if not success then
            return finish("Sale blocked")
        end
        C_Timer.After(3, function()
            if job == j and j.current == e then
                finish("Sale unconfirmed. Check bags")
            end
        end)
    end
    function seller.start(queue, settings, marks, single)
        if job or #queue == 0 or (single and #queue ~= 1) then
            return false
        end
        job = { queue = queue, done = 0, money = 0, settings = settings, marks = marks, single = single }
        advance()
        return true
    end
    function seller.changed()
        local j = job
        if not j or not j.current then
            return
        end
        local e = j.current
        if not ready() or InCombatLockdown() or GetCursorInfo() then
            return finish("Stopped")
        end
        local item = bags.GetContainerItemInfo(e.bag, e.slot)
        if item then
            if item.itemID ~= e.id or item.stackCount ~= e.count then
                finish("Bags changed")
            end
            return
        end
        local delta = GetMoney() - j.before
        if delta == 0 then
            return
        end
        if delta ~= e.value then
            return finish("Income changed. Check bags")
        end
        j.done, j.money, j.current = j.done + 1, j.money + delta, nil
        if j.done == #j.queue then
            return finish("Sold")
        end
        C_Timer.After(0.12, function()
            if job == j then
                advance()
            end
        end)
    end
    return seller
end
