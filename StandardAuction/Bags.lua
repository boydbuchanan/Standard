--[[
Standard Auction: the Bags tab. All you carry that can be auctioned, what each is on sale for, what a
vendor pays for it, and what you gain by auctioning it instead.

  * One question to the auction house prices the lot, each thing as it is. What comes into your bags after
    is asked about then, and "Refresh" (X) asks about everything again.
  * A table as the Buy tab's: the cheapest on sale, what a vendor pays, the profit, the name and how many
    you carry, and how many are on sale. The three prices are for one.
  * The profit is the price, less what the auction house keeps, less what a vendor pays: green where
    auctioning is better, red where the vendor is. The deposit is not counted: a sale gives it back.
  * Gear with a random ending of which none is on sale is then asked about as the game's Sell tab asks,
    by the item with no level and no ending, which is all its endings. Its count says "similar".
  * A press opens the price box (Post.lua), which creates the auction from here or hands the item to the
    game's own Sell tab.
]]
local _, ns = ...

local MOST = 100            -- as many as the game takes in one question
local RED, GREEN, GREY = "|cffff3030", "|cff40ff40", "|cff808080"
local COLUMNS = { { "price", "Price", 130, "StandardAuctionBagPrice", "RIGHT" },
    { "vendor", "Vendor", 120, "StandardAuctionBagVendor", "RIGHT" },
    { "profit", "Profit", 130, "StandardAuctionBagProfit", "RIGHT" },
    { "name", "Name", 302, "StandardAuctionBagName" },
    { "count", "Available", 80, "StandardAuctionBagCount" } }

local panel, sheet, again
local prices = {}           -- what is on sale of each thing: { price (nil for none), count, similar }
local asked                 -- what has been asked about and not answered
local silent                -- the last question had no answer
local turn = 0
local others = {}           -- gear to ask about with any ending: what you carry, in turn
local other                 -- the one being asked about: { one = what you carry, key }
local tries = 0
local refresh, ask, askOther

local function shown()
    return panel and panel:IsShown()
end

local function ready()
    return C_AuctionHouse.IsThrottledMessageSystemReady()
end

local function nameOf(key)
    return key.itemID .. ":" .. (key.itemLevel or 0) .. ":" .. (key.itemSuffix or 0)
end

-- What you carry that can be auctioned, the same things together.
local function carried()
    local out, by = {}, {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_FRAMES or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local at = info and ItemLocation:CreateFromBagAndSlot(bag, slot)
            if at and C_AuctionHouse.IsSellItemValid(at, false) then
                local key = C_AuctionHouse.GetItemKeyFromItem(at)
                local id = nameOf(key)
                if not by[id] then
                    by[id] = { id = id, key = key, bag = bag, slot = slot, link = info.hyperlink,
                        icon = info.iconFileID, quality = info.quality, count = 0 }
                    out[#out + 1] = by[id]
                end
                by[id].count = by[id].count + info.stackCount
            end
        end
    end
    return out
end

-- Asks what is on sale of everything not yet asked about, all at once. The game has one such search at a
-- time, which the Upgrades tab uses too: its own goes first.
function ask()
    if not shown() or asked or silent or not ready() or ns.Searching() then
        return
    end
    local keys, waiting = {}, {}
    for _, one in ipairs(carried()) do
        if not prices[one.id] and #keys < MOST then
            keys[#keys + 1], waiting[one.id] = one.key, one
        end
    end
    if #keys == 0 then
        return
    end
    asked, turn, ns.browser = waiting, turn + 1, "bags"
    local mine = turn
    C_AuctionHouse.SearchForItemKeys(keys, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
    C_Timer.After(10, function()
        if asked and turn == mine then
            asked, silent = nil, true
            refresh()
        end
    end)
end

-- Asks about one piece of gear with any ending, as the Sell tab does: the key with no level and no ending
-- (the game's MakeItemKey fills the level in, and so asks about a thing that does not exist).
function askOther()
    local one = others[1]
    if not (one and shown()) or other or not ready() then
        return
    end
    table.remove(others, 1)
    tries = tries + 1
    local mine = tries
    local key = { itemID = one.key.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
    other = { one = one, key = key }
    local order = Enum.AuctionHouseSortOrder
    C_AuctionHouse.SendSellSearchQuery(key,
        { { sortOrder = order.Buyout, reverseSort = false }, { sortOrder = order.Bid, reverseSort = false } }, false)
    C_Timer.After(10, function()
        if other and tries == mine then
            prices[one.id], other = { count = 0 }, nil
            refresh()
            askOther()
        end
    end)
end

-- And its answer: the cheapest to buy outright, of your ending if one is there after all.
local function otherAnswered(itemKey)
    if not (other and itemKey and itemKey.itemID == other.key.itemID) then
        return
    end
    local one, key = other.one, other.key
    local any, same, count = nil, nil, 0
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if info then
            if info.buyoutAmount then
                any = math.min(any or info.buyoutAmount, info.buyoutAmount)
                if info.itemKey.itemSuffix == one.key.itemSuffix then
                    same = math.min(same or info.buyoutAmount, info.buyoutAmount)
                    count = count + info.quantity
                end
            end
        end
    end
    prices[one.id] = same and { price = same, count = count }
        or { price = any, count = any and C_AuctionHouse.GetItemSearchResultsQuantity(key) or 0, similar = any ~= nil }
    other = nil
    refresh()
    askOther()
end

-- The cheapest of one thing among what came back, and how many: that very kind of it, or failing that any
-- with the same ending.
local function among(results, key)
    local function tally(alike)
        local price, count
        for _, result in ipairs(results) do
            local theirs = result.itemKey
            if theirs.itemID == key.itemID and alike(theirs) and (result.totalQuantity or 0) > 0 then
                price = math.min(price or result.minPrice, result.minPrice)
                count = (count or 0) + result.totalQuantity
            end
        end
        return price, count
    end
    local price, count = tally(function(theirs) return nameOf(theirs) == nameOf(key) end)
    if not price then
        price, count = tally(function(theirs) return (theirs.itemSuffix or 0) == (key.itemSuffix or 0) end)
    end
    return { price = price, count = count or 0 }
end

local function answered()
    if not asked or ns.browser ~= "bags" then
        return
    end
    if not C_AuctionHouse.HasFullBrowseResults() then
        if ready() then
            C_AuctionHouse.RequestMoreBrowseResults()
        end
        return
    end
    local results = C_AuctionHouse.GetBrowseResults()
    for id, one in pairs(asked) do
        prices[id] = among(results, one.key)
        if not prices[id].price and (one.key.itemSuffix or 0) ~= 0 then
            prices[id].waiting = true
            others[#others + 1] = one
        end
    end
    asked = nil
    refresh()
    askOther()
    ask() -- anything that came into the bags meanwhile
end

-- Showing -------------------------------------------------------------------

local function money(copper)
    return (copper < 0 and "-" or "") .. GetMoneyString(math.abs(copper))
end

local function lineFor(one)
    local name = C_Item.GetItemInfo(one.link)
    local vendor = select(11, C_Item.GetItemInfo(one.link)) or 0
    local found = prices[one.id]
    local price, gain
    local profit = ""
    if not found or found.waiting then
        price = GREY .. (silent and "No answer" or "...") .. "|r"
    elseif not found.price then
        price = GREY .. "None on sale|r"
    else
        price = money(found.price)
        gain = ns.Proceeds(found.price) - vendor
        profit = (gain > 0 and GREEN or RED) .. money(gain) .. "|r"
    end
    local r, g, b = C_Item.GetItemQualityColor(one.quality or 1)
    name = name or "..."
    return { key = one.id, one = one, icon = one.icon, color = { r, g, b },
        name = name .. (one.count > 1 and " x" .. one.count or ""),
        says = { price = price, vendor = vendor > 0 and money(vendor) or GREY .. "Nothing|r", profit = profit,
            count = found and not found.waiting and (found.similar and found.count .. " similar" or found.count)
                or "" },
        each = found and found.price or 0, vendor = vendor, gain = gain or -math.huge,
        similar = found and found.similar,
        on = found and found.count or 0 }
end

function refresh()
    if not shown() then
        return
    end
    local lines = {}
    for i, one in ipairs(carried()) do
        lines[i] = lineFor(one)
    end
    sheet.show(lines, silent and "No answer from the auction house: refresh to ask again."
        or (asked or other or others[1]) and "Asking the auction house..."
        or #lines == 0 and "Nothing in your bags can be auctioned."
        or #lines .. " to sell. Profit is after the " .. ns.Cut() .. "% cut.")
end

local function searchAgain() -- what X presses
    return again, "Refresh prices"
end

-- The price box, and the glow back on the line when it is put away.
local function sell(line)
    local key = line.key
    ns.PostBox(panel, line, function()
        if shown() then
            sheet.focus(key)
        end
    end)
end

local function tip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetBagItem(row.line.one.bag, row.line.one.slot)
    GameTooltip:Show()
end

local function build()
    local window = AuctionHouseFrame
    panel = CreateFrame("Frame", "StandardAuctionBagsPanel", window)
    panel:Hide() -- before anything can fail, so that it never lies over the window
    panel:SetPoint("TOPLEFT", window, "TOPLEFT", 6, -30)
    panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -6, 28)
    panel:SetFrameLevel(window:GetFrameLevel() + 10)

    local box = CreateFrame("Frame", nil, panel) -- the table draws its own
    box:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -73)
    box:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 27)

    sheet = ns.Table(box, {
        columns = COLUMNS,
        values = {
            price = function(line) return line.each end,
            name = function(line) return line.name end,
            vendor = function(line) return line.vendor end,
            profit = function(line) return line.gain end,
            count = function(line) return line.on end,
        },
        saved = "bag", x = searchAgain, trigger = "Sort and refresh",
        word = function() return "Sell" end,
        click = sell, tip = tip,
        changed = function() refresh() end,
    })

    again = CreateFrame("Button", "StandardAuctionBagRefresh", panel, "RefreshButtonTemplate")
    again:SetPoint("TOPRIGHT", window, "TOPRIGHT", -10, -33)
    again.standardWord = function() return "Refresh" end
    again.standardByTrigger = true -- a trigger goes to it (Standard's Focus.lua)
    again:SetScript("OnClick", function()
        prices, asked, silent, others, other = {}, nil, nil, {}, nil
        ask()
        refresh()
    end)

    panel:SetScript("OnShow", function()
        silent = nil
        ask()
        askOther()
        refresh()
        sheet.enter()
    end)
    panel:SetScript("OnHide", function()
        asked = nil -- another tab's search takes its place: ask again on return
        if other then
            table.insert(others, 1, other.one)
            other = nil
        end
        ns.PostBoxShut()
        GameTooltip:Hide()
    end)
    ns.AddTab("Bags", panel)
end

-- What the game says --------------------------------------------------------

local pending = false
local function soon() -- items change in bursts: act once, shortly
    if pending or not shown() then
        return
    end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        ask()
        askOther()
        refresh()
    end)
end

local ON = {
    AUCTION_HOUSE_SHOW = function()
        C_Timer.After(0, function() -- after the other tabs, so that this one stands beside them
            if not panel and AuctionHouseFrame then
                build()
            end
        end)
    end,
    AUCTION_HOUSE_CLOSED = function()
        prices, asked, silent, others, other = {}, nil, nil, {}, nil
    end,
    ITEM_SEARCH_RESULTS_UPDATED = otherAnswered,
    ITEM_SEARCH_RESULTS_ADDED = otherAnswered,
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = answered,
    AUCTION_HOUSE_BROWSE_RESULTS_ADDED = answered,
    AUCTION_HOUSE_BROWSE_FAILURE = function()
        if asked and ns.browser == "bags" then
            asked, silent = nil, true
            refresh()
        end
    end,
    AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED = function()
        if asked and ns.browser == "bags" then
            asked = nil -- asked again once the game is ready
        end
        if other then
            table.insert(others, 1, other.one)
            other = nil
        end
    end,
    AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function()
        ask()
        askOther()
    end,
    BAG_UPDATE_DELAYED = soon,
    ITEM_DATA_LOAD_RESULT = soon,
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) ON[event](...) end)
for event in pairs(ON) do
    pcall(events.RegisterEvent, events, event) -- a name the client does not know must not stop the rest
end
