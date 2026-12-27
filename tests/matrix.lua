-- Independently check the two-way price comparison and hard stops.
local n = 0
for _, bound in ipairs({ true, false }) do
    for _, cut in ipairs({ 5, 15 }) do
        for _, gain in ipairs({ 0, 1, 25 }) do
            for _, quantity in ipairs({ 1, 5, 20 }) do
                for _, price in ipairs({ 0, 100, 999 }) do
                    for _, quote in ipairs({ 0, 100, 105, 106, 120, 1000, 2500 }) do
                        for _, guard in ipairs({ "none", "quest", "set", "refund", "locked", "keep" }) do
                            reset()
                            cfg.trade = true
                            cfg.cut = cut
                            cfg.gain = gain
                            local t = add({
                                class = 7,
                                stackCount = quantity,
                                isBound = bound,
                                price = price,
                                isLocked = guard == "locked",
                                inSet = guard == "set",
                                refund = guard == "refund",
                                quest = { isQuestItem = guard == "quest" },
                            })
                            prices[t.hyperlink] = quote
                            if guard == "keep" then
                                marks[t.itemID] = false
                            end
                            local a, v, _, _, tot = scan()
                            local cash = price * quantity
                            local net = math.floor(quote * quantity * (100 - cut) / 100)
                            local ah = not bound and net > cash and net - cash >= gain * 100
                            local vendor = not ah and cash > 0 and (bound or quote > 0)
                            if guard ~= "none" then
                                assert(#a == 0 and v == 0 and tot.auction == 0)
                            else
                                assert(v == (vendor and cash or 0) and tot.auction == (ah and net or 0))
                                assert(tot.stacks == (vendor and 1 or 0))
                                assert(not bound or queries == 0)
                            end
                            n = n + 1
                        end
                    end
                end
            end
        end
    end
end
print("Matrix combinations passed", n)
