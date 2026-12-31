--[[
Standard Auction: the Professions tab. What you can make, buying what it takes, and recipes to learn.

  * Laid out as the Buy tab: a strip at the top (the profession's skill, and refresh), the list on the
    left, one group open at a time, and what is chosen on the right.
  * The list: your professions; in each, "Recipes", "Has skill up" and the profession window's own
    categories, with the recipes you have learned under them.
  * "Recipes" puts a table on the right of what the auction house has to teach that profession: price,
    name, the skill it takes and how many, sorted by a press on a heading, with a box to hide the ones
    you know. A press asks a price, the next buys it.
  * The made item, each material and each recipe on sale show the game's own tooltip under the mouse or
    the D-pad.
  * A recipe of yours shows what it makes, what that gives, what it sells for and what it would gain you,
    and for each thing it takes how much you have of how much is needed, what that much is worth at
    today's prices, and a press to buy what you are short. Under them, how many to make, what is left to
    buy, what all the materials are worth, and the profit or loss: what the made items would fetch at the
    cheapest price on sale after the auction house's cut, less all the materials, those you have too.
    Every figure in that sum is on the screen.
  * The game tells an addon what you can make only while that profession's window is open, so it is
    written down each time one opens, and shown from that. What gives a skill up is as of then.
  * A press on a material asks the game for the price of what you are short; the next press buys it. Each
    material is bought by itself: the game takes one purchase for each press. One a vendor always has is
    priced as the vendor sells it, and is not bought here.
  * What is bought comes by mail, so it is counted as yours until it is in the bags.
]]
local _, ns = ...
local Standard = _G.Standard

local LINE = 21             -- a line of the list on the left, as on the Buy tab
local ROW = 34              -- a material
local MOST = 8              -- materials in one recipe
-- The table's headings, as the Buy tab has them: { key, heading, width, button's name }.
local COLUMNS = { { "price", "Price", 166, "StandardAuctionColumnPrice", "RIGHT" },
    { "name", "Name", 279, "StandardAuctionColumnName" },
    { "skill", "Skill", 55, "StandardAuctionColumnSkill" },
    { "count", "Available", 90, "StandardAuctionColumnAvailable" } }
local WIDE = 586            -- a material's line
local RED, GREY, GREEN = "|cffff3030", "|cff808080", "|cff40ff40"
local RECIPES = "/#recipes" -- the key of a profession's "Recipes"
local NOTHING_MADE = { [182] = true, [393] = true } -- herbalism and skinning have no recipes
-- What the auction house files each profession's recipes under, by the profession's skill line.
local KINDS = { [129] = "FirstAid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy",
    [185] = "Cooking", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting" }
-- The arrows the profession window puts by what gives a skill up, by the game's word for how likely.
-- The game has a fourth, "trivial", with no arrow: that gives none.
local ARROWS = { [0] = "Professions-Icon-Skill-High", [1] = "Professions-Icon-Skill-Medium",
    [2] = "Professions-Icon-Skill-Low" }

local panel, list, bar, picture, title, gives, sale, about, heading, amount, total, worth, profit, status, again
local detail, made          -- the right side for a recipe of yours, and the square of what it makes
local sheet, hider          -- and for those on sale: the table, and its box
local rows = {}             -- the lines for materials
local openTop, openSub      -- the one profession opened out, and the one group in it
local chosen                -- the recipe of yours on the right
local crafts = 1            -- how many to make
local listing = {}          -- item -> what is on sale of it { tiers, full, single }; false while asked for
local alone = {}            -- those that do not stack: asked for by their keys, as the Bags tab asks
local queue, asking = {}, nil
local buying                -- a material: { id, quantity, total, sent }
local deal                  -- a recipe on sale: { result, auctionID, price, queued, sent, none }
local mailed, had = {}, {}  -- bought and not yet in the bags; what the bags held last
local trouble               -- what went wrong last
local turn = 0              -- which asking the wait for an answer is for
local offers = {}           -- profession's skill line -> its recipes on sale, as the search brought them
local hunting               -- the search for them now running: { line, more }
local refresh
local CHEAPEST              -- the order prices are asked in: the game's own for one item

local function note()
    return ns.Note()
end

local function ready()
    return C_AuctionHouse.IsThrottledMessageSystemReady()
end

local function shown()
    return panel and panel:IsShown()
end

local function coins(number)
    return GetMoneyString(number)
end

-- A price, in red where you cannot pay it.
local function priced(number)
    return number > GetMoney() and RED .. coins(number) .. "|r" or coins(number)
end

-- Writing down what you can make --------------------------------------------

local function record()
    local game = C_TradeSkillUI
    if not game.IsTradeSkillReady() or game.IsTradeSkillLinked() or game.IsTradeSkillGuild()
        or game.IsNPCCrafting() then
        return
    end
    local profession = game.GetBaseProfessionInfo()
    local name = profession and profession.professionName
    if not name or name == "" then
        return
    end
    local recipes = {}
    for _, id in ipairs(game.GetAllRecipeIDs()) do
        local info = game.GetRecipeInfo(id)
        if info and info.learned then
            local plan = game.GetRecipeSchematic(id, false)
            local category = game.GetCategoryInfo(info.categoryID)
            local result = game.GetRecipeOutputItemData(id)
            local takes = {}
            for _, slot in ipairs(plan.reagentSlotSchematics) do
                local first = slot.reagents[1]
                if slot.required and first and first.itemID and slot.quantityRequired > 0 then
                    takes[#takes + 1] = { id = first.itemID, count = slot.quantityRequired }
                end
            end
            recipes[#recipes + 1] = { id = id, name = info.name, icon = plan.icon or info.icon,
                category = category and category.name or "Other", at = category and category.uiOrder or 1000,
                difficulty = info.relativeDifficulty, skillUp = info.canSkillUp or false,
                output = plan.outputItemID or result and result.itemID, makes = plan.quantityMin,
                says = game.GetRecipeDescription(id, {}), takes = takes }
        end
    end
    local saved = note()
    saved.professions = saved.professions or {}
    if #recipes > 0 or not saved.professions[name] then -- the list can be empty for a moment
        saved.professions[name] = { recipes = recipes }
    end
end

-- Your professions that make things, in the game's order: { name, skill, most, line }.
local function learned()
    local out = {}
    local first, second, aid, _, cooking = GetProfessions() -- the fourth is fishing
    for i = 1, 4 do
        local index = select(i, first, second, cooking, aid)
        if index then
            local name, _, skill, most, _, _, line = GetProfessionInfo(index)
            if not NOTHING_MADE[line] then
                out[#out + 1] = { name = name, skill = skill, most = most, line = line }
            end
        end
    end
    return out
end

local function recipesOf(name)
    local saved = note().professions
    return saved and saved[name] and saved[name].recipes
end

-- The chosen recipe as last written down, and its profession.
local function recipe()
    if not chosen then
        return
    end
    for _, profession in ipairs(learned()) do
        for _, one in ipairs(recipesOf(profession.name) or {}) do
            if one.id == chosen then
                return one, profession
            end
        end
    end
end

local function givesSkill(one)
    return one.skillUp and ARROWS[one.difficulty] ~= nil
end

-- Recipes on sale -----------------------------------------------------------

local function keyInfo(result)
    local info = C_AuctionHouse.GetItemKeyInfo(result.itemKey)
    return info and info.itemName, info and info.quality
end

local function tooltip(result)
    local key = result.itemKey
    local data = C_TooltipInfo.GetItemKey(key.itemID, key.itemLevel, key.itemSuffix)
    return data and data.lines or {}
end

-- A profession's recipes on sale: { result, name, skill, known }. "Plans: Copper Mace" teaches what is
-- written down as "Copper Mace", and the game marks the tooltip of one you know.
local function onSale(profession)
    local mine, out = {}, {}
    for _, one in ipairs(recipesOf(profession.name) or {}) do
        mine[one.name] = true
    end
    for _, result in ipairs(offers[profession.line] or {}) do
        local name, quality = keyInfo(result)
        if name then -- the game sends the rest after
            local known = mine[name:match(": (.+)$") or name]
            if not known and result.standardKnown == nil then
                local lines = tooltip(result)
                for _, line in ipairs(lines) do
                    known = known or line.leftText == ITEM_SPELL_KNOWN
                end
                if #lines > 1 then
                    result.standardKnown = known or false
                end
            end
            out[#out + 1] = { result = result, name = name, quality = quality,
                skill = C_AuctionHouse.GetExtraBrowseInfo(result.itemKey),
                known = known or result.standardKnown or false }
        end
    end
    return out
end

-- The profession whose "Recipes" is opened out.
local function looksFor()
    for _, profession in ipairs(openSub and learned() or {}) do
        if openSub == profession.name .. RECIPES then
            return profession
        end
    end
end

-- A search of the auction house, as the Buy tab's: the game has one at a time, and who asked is kept.
local function browse(who, words, kinds)
    local filter = Enum.AuctionHouseFilter
    ns.browser = who
    C_AuctionHouse.SendBrowseQuery({
        searchString = words,
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
        filters = { filter.PoorQuality, filter.CommonQuality, filter.UncommonQuality, filter.RareQuality,
            filter.EpicQuality, filter.LegendaryQuality },
        itemClassFilters = kinds,
    })
end

-- A further page of the search, when the game will take the asking.
local function pull()
    if hunting and hunting.more and ns.browser == "recipes" and ready() then
        hunting.more = false
        C_AuctionHouse.RequestMoreBrowseResults()
    end
end

-- Searches for the opened profession's recipes, if that has not been done. The game has one such search
-- at a time, which the Upgrades tab uses too: its own goes first.
local function hunt()
    if not shown() or (asking and alone[asking]) then -- the made item's price is being searched for
        return
    end
    if hunting and ns.browser ~= "recipes" then
        hunting = nil -- another search took its place
    end
    local profession = looksFor()
    if not profession or offers[profession.line] or (hunting and hunting.line == profession.line)
        or ns.Searching() or not ready() then
        return
    end
    hunting = { line = profession.line }
    browse("recipes", "", { { classID = Enum.ItemClass.Recipe,
        subClassID = Enum.ItemRecipeSubclass[KINDS[profession.line]] } })
end

-- The list on the left ------------------------------------------------------

-- Skill ups first, the likeliest first, then by name: as the profession window has them.
local function inTurn(a, b)
    local x, y = givesSkill(a) and a.difficulty or 9, givesSkill(b) and b.difficulty or 9
    if x ~= y then
        return x < y
    end
    return a.name < b.name
end

-- A profession's groups of learned recipes: "Has skill up", then the game's categories in its order.
local function groupsOf(recipes)
    local groups, byName = { { name = "Has skill up", at = -1, recipes = {} } }, {}
    for _, one in ipairs(recipes) do
        if givesSkill(one) then
            table.insert(groups[1].recipes, one)
        end
        local group = byName[one.category]
        if not group then
            group = { name = one.category, at = one.at, recipes = {} }
            byName[one.category], groups[#groups + 1] = group, group
        end
        table.insert(group.recipes, one)
    end
    table.sort(groups, function(a, b)
        if a.at ~= b.at then
            return a.at < b.at
        end
        return a.name < b.name
    end)
    return groups
end

local function lines()
    local out = {}
    local function add(kind, key, name, more)
        local line = { kind = kind, key = key, name = name }
        for k, v in pairs(more or {}) do
            line[k] = v
        end
        out[#out + 1] = line
    end
    local function leaf(key, name, more)
        add("subSubCategory", key, name, more)
    end
    for _, profession in ipairs(learned()) do
        local name = profession.name
        add("category", name, name)
        if openTop == name then
            if KINDS[profession.line] then
                add("subCategory", name .. RECIPES, "Recipes", { sheet = true })
            end
            local recipes = recipesOf(name)
            if not recipes then
                add("subCategory", name .. "/read", "Open it to list", { read = profession.line })
            end
            for _, group in ipairs(recipes and groupsOf(recipes) or {}) do
                local key = name .. "/" .. group.name
                add("subCategory", key, group.name)
                if openSub == key then
                    table.sort(group.recipes, inTurn)
                    for _, one in ipairs(group.recipes) do
                        leaf(key .. "/" .. one.id, one.name, { recipe = one })
                    end
                end
            end
        end
    end
    return out
end

local function lineOf(key)
    for _, button in ipairs(list:GetFrames()) do
        if button.line.key == key then
            return button
        end
    end
end

-- Puts the lines in the list. The glow stays with its line when others come or go above it.
local function fill()
    local held
    for _, button in ipairs(list:GetFrames()) do
        if Standard.IsFocused(button) then
            held = button.line.key
        end
    end
    list:SetDataProvider(CreateDataProvider(lines()), ScrollBoxConstants.RetainScrollPosition)
    if held then
        list:ScrollToElementDataByPredicate(function(line) return line.key == held end,
            ScrollBoxConstants.AlignNearest)
        local button = lineOf(held)
        if button then
            Standard.FocusOn(button)
        end
    end
end

-- Asking what things sell for -----------------------------------------------

local function ask()
    if asking or not shown() or not ready() then
        return
    end
    local id = queue[1]
    if not id or (alone[id] and (hunting or ns.Searching())) then
        return -- a search by name waits for the one that is running
    end
    table.remove(queue, 1)
    asking, turn = id, turn + 1
    local mine = turn
    if alone[id] then
        -- by its key (the game fills in its level): a search by its name found none of one that was on sale
        local keys = { C_AuctionHouse.MakeItemKey(id) }
        ns.browser = "made"
        C_AuctionHouse.SearchForItemKeys(keys,
            { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
    else
        C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(id), CHEAPEST, false)
    end
    C_Timer.After(10, function()
        if asking == id and turn == mine then -- say so, rather than sit on "asking"
            asking, listing[id] = nil, { tiers = {}, silent = true, single = alone[id] }
            hunt()
            ask()
            refresh()
        end
    end)
end

local function want(id, single)
    if listing[id] == nil then
        listing[id], alone[id] = false, single or nil
        queue[#queue + 1] = id
        ask()
    end
end

local function heard(id, tiers, full, single)
    listing[id] = { tiers = tiers, full = full, single = single }
    trouble = nil
    if asking == id then
        asking = nil
    end
    hunt()
    ask()
    refresh()
end

-- What is on sale of something that stacks, the cheapest first, your own left out.
local function stackAnswered(id)
    if listing[id] == nil then
        return
    end
    local tiers = {}
    for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(id) do
        local result = C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
        local others = result and result.quantity - (result.numOwnerItems or 0) or 0
        if others > 0 then
            tiers[#tiers + 1] = { others, result.unitPrice }
        end
    end
    heard(id, tiers, C_AuctionHouse.HasFullCommoditySearchResults(id))
end

-- And of something that does not, from the search by its keys: the cheapest, and how many there are.
local function madeAnswered()
    local id = asking
    if not (id and alone[id]) then
        return
    end
    if not C_AuctionHouse.HasFullBrowseResults() then
        if ready() then
            C_AuctionHouse.RequestMoreBrowseResults()
        end
        return
    end
    local price, count = nil, 0
    for _, result in ipairs(C_AuctionHouse.GetBrowseResults()) do
        if result.itemKey.itemID == id and (result.totalQuantity or 0) > 0 then
            price, count = math.min(price or result.minPrice, result.minPrice), count + result.totalQuantity
        end
    end
    heard(id, price and { { count, price } } or {}, true, true)
end

-- What a number of a material costs, the cheapest first, and how many of that number there are.
local function cost(id, number)
    local sum, got = 0, 0
    for _, tier in ipairs(listing[id].tiers) do
        local take = math.min(tier[1], number - got)
        sum, got = sum + take * tier[2], got + take
        if got >= number then
            break
        end
    end
    return sum, got
end

-- Buying --------------------------------------------------------------------

local function held(id)
    return C_Item.GetItemCount(id) + (mailed[id] or 0)
end

-- Forgets a first press, so that the next does not buy.
local function cancel()
    if buying and not buying.sent then
        C_AuctionHouse.CancelCommoditiesPurchase()
        buying = nil
    end
    if deal and not deal.sent then
        deal = nil
    end
end

local function press(row)
    local id = row.id
    if not id or (buying and buying.sent) then
        return
    end
    if buying and buying.id == id then
        if buying.total and buying.total <= GetMoney() then
            buying.sent = true
            C_AuctionHouse.ConfirmCommoditiesPurchase(id, buying.quantity)
        end
    elseif row.quantity and row.quantity > 0 then
        cancel()
        trouble = nil
        buying = { id = id, quantity = row.quantity }
        C_AuctionHouse.StartCommoditiesPurchase(id, row.quantity)
    end
    refresh()
end

local function settle(worked)
    if not buying then
        return
    end
    local id = buying.id
    if worked then
        mailed[id], had[id] = (mailed[id] or 0) + buying.quantity, C_Item.GetItemCount(id)
    else
        trouble = "That purchase did not go through."
    end
    buying, listing[id] = nil, nil -- what is on sale has changed: ask again
    refresh()
end

local function lookUp()
    deal.queued = not ready()
    if not deal.queued then
        C_AuctionHouse.SendSearchQuery(deal.result.itemKey,
            { { sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false } }, false)
    end
end

local function sameKey(a, b)
    return a.itemID == b.itemID and a.itemLevel == b.itemLevel and a.itemSuffix == b.itemSuffix
end

-- A recipe on sale: a press asks what the cheapest costs, the next buys it.
local function buyRecipe(result)
    if deal and deal.sent then
        return
    end
    if deal and deal.result == result then
        if deal.auctionID and deal.price <= GetMoney() then
            deal.sent = true
            C_AuctionHouse.PlaceBid(deal.auctionID, deal.price)
        end
    elseif result.minPrice <= GetMoney() then
        trouble = nil
        deal = { result = result }
        lookUp()
    end
    refresh()
end

local function lookedUp(key)
    if not (deal and not deal.auctionID and sameKey(key, deal.result.itemKey)) then
        return
    end
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if info and info.buyoutAmount and not (info.containsOwnerItem or info.containsAccountItem) then
            deal.auctionID, deal.price = info.auctionID, info.buyoutAmount
            refresh()
            return
        end
    end
    deal.none = true
    refresh()
end

local function bought(auctionID)
    if not (deal and deal.auctionID == auctionID) then
        return
    end
    for _, found in pairs(offers) do
        for i = #found, 1, -1 do
            if found[i] == deal.result then
                table.remove(found, i)
            end
        end
    end
    deal, trouble = nil, "The recipe is in your mail."
    if shown() then
        fill()
        refresh()
    end
end

-- Showing -------------------------------------------------------------------

-- The game's own tooltip for an item.
local function tipItem(owner, id)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(id)
    GameTooltip:Show()
end

-- And for what a recipe makes: an enchant makes no item, and shows as itself.
local function tipMade(owner)
    local one = recipe()
    if not one then
        return
    elseif one.output then
        tipItem(owner, one.output)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetSpellByID(one.id)
        GameTooltip:Show()
    end
end

-- Whether a thing is yours for good once picked up, and so never on the auction house.
local function bound(id)
    local bind = select(14, C_Item.GetItemInfo(id))
    return bind == 1 or bind == 4 -- on pickup, or a quest's
end

local function drawMaterial(row, take)
    local id = take.id
    local need, have = take.count * crafts, held(id)
    local missing = math.max(0, need - have)
    row.id, row.quantity = id, 0
    local name = C_Item.GetItemNameByID(id)
    if not name then
        C_Item.RequestLoadItemDataByID(id)
    end
    row.icon:SetTexture(C_Item.GetItemIconByID(id))
    row.name:SetText(have .. "/" .. need .. " " .. (name or "..."))
    local vendor = ns.VENDOR[id]
    local kept = bound(id)
    if not (vendor or kept) then
        want(id) -- what you have too: the profit counts it
    end
    local found = listing[id]
    local asked = not (vendor or kept) and found and not found.silent and not found.single
    -- What all that is needed is worth at today's prices, what you have too: the profit counts it.
    local value
    if vendor then
        value = vendor * need
    elseif asked then
        local sum, got = cost(id, need)
        value = got >= need and sum or nil
    end
    local price = value and coins(value) or ""
    local under, pay
    local short = have > 0 and missing > 0 -- what is to pay is then not what the line is worth
    if missing == 0 then
        under = GREY .. "Enough|r"
    elseif vendor then
        pay = vendor * missing
        under = "From a vendor" .. (short and ": " .. priced(pay) or "")
    elseif kept then
        under = GREY .. "Binds when picked up|r"
    elseif not found then
        under = GREY .. "Asking the price...|r"
    elseif found.silent then
        under = RED .. "No answer: refresh|r"
    elseif found.single then
        under = GREY .. "Sold one by one: see the Buy tab|r"
    else
        local sum, got = cost(id, missing)
        row.quantity = got
        if got == 0 then
            under = RED .. "None on sale|r"
        elseif got < missing then
            price, under = priced(sum), RED .. "Only " .. got .. " on sale|r"
        else
            pay = sum
            under = "Buy " .. got .. (short and " for " .. priced(pay) or "")
        end
        if got < missing and not found.full and ready() then
            found.full = true -- once
            C_AuctionHouse.RequestMoreCommoditySearchResults(id)
        end
    end
    if buying and buying.id == id then
        if buying.sent then
            under = "Buying..."
        elseif not buying.total then
            under = "Getting the price..."
        else
            pay = buying.total
            under = GREEN .. "Again to buy " .. buying.quantity .. (short and " for " .. priced(pay) or "") .. "|r"
        end
    end
    if pay and not short then
        price = priced(pay) -- nothing of yours in it: the line's figure is what there is to pay
    end
    row.price:SetText(price)
    row.under:SetText(under)
    row:Show()
    if GameTooltip:IsOwned(row) then
        tipItem(row, id) -- another recipe's material is on this line now
    end
end

-- The made item's line under its name: what it gives, and the level it takes.
local function describe(id)
    local says = ns.Describe("item:" .. id, id) or ""
    local level = select(5, C_Item.GetItemInfo(id)) or 0
    if level > 1 then
        says = says .. (says ~= "" and "   " or "") .. GREY .. "Requires level " .. level .. "|r"
    end
    return says
end

-- What the made item sells for, or nil with the words for why not.
local function sells(id)
    local stack = select(8, C_Item.GetItemInfo(id))
    if not stack then
        C_Item.RequestLoadItemDataByID(id)
        return nil, "Asking the price..."
    end
    if bound(id) then
        return nil, "Binds when picked up: it can't be sold"
    end
    want(id, stack == 1)
    if not listing[id] then
        return nil, "Asking the price..."
    elseif listing[id].silent then
        return nil, "No answer to its price: refresh to ask again"
    end
    local cheapest = listing[id].tiers[1]
    if not cheapest then
        return nil, "None on sale"
    end
    return cheapest[2]
end

-- Every material of the recipe at today's prices, or nil if not all of it is on sale or known yet.
local function allMaterials(one)
    local sum = 0
    for _, take in ipairs(one.takes) do
        local need, vendor = take.count * crafts, ns.VENDOR[take.id]
        if vendor then
            sum = sum + vendor * need
        else
            if not listing[take.id] or listing[take.id].single or listing[take.id].silent then
                return
            end
            local its, got = cost(take.id, need)
            if got < need then
                return
            end
            sum = sum + its
        end
    end
    return sum
end

local function drawRecipe(one)
    picture:SetTexture(one.output and C_Item.GetItemIconByID(one.output) or one.icon)
    if GameTooltip:IsOwned(made) then
        tipMade(made)
    end
    local quality = one.output and select(3, C_Item.GetItemInfo(one.output))
    local r, g, b = C_Item.GetItemQualityColor(quality or 1)
    title:SetText(one.name .. (one.makes > 1 and " x" .. one.makes or ""))
    title:SetTextColor(r, g, b)
    gives:SetText(one.output and describe(one.output) or "")
    about:SetHeight(28)
    about:SetText(one.says)
    heading:Show()
    amount.box:Show()
    amount:SetText(crafts)
    local sum, unknown, short = 0, false, false
    for i, take in ipairs(one.takes) do
        local row = rows[i]
        if row then
            drawMaterial(row, take)
            local missing = take.count * crafts - held(take.id)
            if missing > 0 then
                if ns.VENDOR[take.id] then
                    sum = sum + ns.VENDOR[take.id] * missing
                elseif listing[take.id] and not (listing[take.id].single or listing[take.id].silent) then
                    local its, got = cost(take.id, missing)
                    sum, short = sum + its, short or got < missing
                else
                    unknown = true
                end
            end
        end
    end
    total:SetText(unknown and "To buy: ..." or "To buy: " .. (sum > 0 and coins(sum) or "nothing")
        .. (short and " (not all of it is on sale)" or ""))
    local materials = allMaterials(one)
    worth:SetText(materials and "Materials: " .. coins(materials) or "")
    if not one.output then
        return
    end
    local each, why = sells(one.output)
    local number = one.makes * crafts
    local after = each and ns.Proceeds(each * number)
    sale:SetText(each and "Sells for " .. coins(each) .. (number > 1 and " each: " or ": ") .. coins(after)
        .. (number > 1 and " in all" or "") .. " after the " .. ns.Cut() .. "% cut" or why)
    if each and materials then
        local gain = after - materials
        profit:SetText(gain >= 0 and GREEN .. "Profit: " .. coins(gain) .. "|r"
            or RED .. "Loss: " .. coins(-gain) .. "|r")
    end
end

-- The table of recipes on sale ----------------------------------------------

local function searchAgain() -- what X presses
    return again, "Refresh prices"
end

local function colorOf(quality)
    local r, g, b = C_Item.GetItemQualityColor(quality or 1)
    return r, g, b
end

local function priceOf(result)
    if result.minPrice > GetMoney() then
        return RED .. coins(result.minPrice) .. "|r"
    elseif not (deal and deal.result == result) then
        return coins(result.minPrice)
    elseif deal.sent then
        return "Buying..."
    elseif deal.none then
        return GREY .. "Bids only|r"
    elseif not deal.auctionID then
        return "Looking..."
    end
    return deal.price > GetMoney() and RED .. coins(deal.price) .. "|r"
        or GREEN .. "Again to buy:|r " .. coins(deal.price)
end

local function tip(row)
    local key = row.line.result.itemKey
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if GameTooltip.SetItemKey then
        GameTooltip:SetItemKey(key.itemID, key.itemLevel, key.itemSuffix)
    else
        GameTooltip:SetHyperlink("item:" .. key.itemID)
    end
    GameTooltip:Show()
end

local function drawSheet(profession)
    local found = {}
    for _, one in ipairs(onSale(profession)) do
        if not (one.known and note().hideKnown) then
            local result = one.result
            local color = one.known and { 0.5, 0.5, 0.5 } or { colorOf(one.quality) }
            found[#found + 1] = { key = result, result = result, color = color,
                icon = C_Item.GetItemIconByID(result.itemKey.itemID),
                name = one.name .. (one.known and " (learned)" or ""), skill = one.skill,
                says = { price = priceOf(result), skill = one.skill or "", count = result.totalQuantity or "" } }
        end
    end
    hider:SetChecked(note().hideKnown or false)
    sheet.show(found, trouble or not offers[profession.line] and "Searching the auction house..."
        or #found == 0 and (note().hideKnown and "None to learn is on sale." or "None is on sale.")
        or #found .. " on sale")
end

local function draw()
    local looking = looksFor()
    local one, profession
    if not looking then
        one, profession = recipe()
    end
    profession = looking or profession
    if not profession then
        for _, other in ipairs(learned()) do
            profession = profession or (openTop == other.name and other) or nil
        end
    end
    bar:SetShown(profession ~= nil)
    if profession then
        bar:SetMinMaxValues(0, profession.most)
        bar:SetValue(profession.skill)
        bar.text:SetText(profession.name .. " " .. profession.skill .. "/" .. profession.most)
    end
    sheet.frame:SetShown(looking ~= nil)
    hider:SetShown(looking ~= nil)
    detail:SetShown(looking == nil)
    if looking then
        drawSheet(looking)
        return
    end
    for _, row in ipairs(rows) do
        row.id, row.quantity = nil, nil
        row:Hide()
    end
    made:SetShown(one ~= nil)
    amount.box:Hide()
    heading:Hide()
    for _, line in ipairs({ title, gives, sale, total, worth, profit }) do
        line:SetText("")
    end
    about:SetHeight(28)
    about:SetText("Pick a recipe on the left.")
    if one then
        drawRecipe(one)
    end
    local coming = 0
    for _, number in pairs(mailed) do
        coming = coming + number
    end
    status:SetText(trouble or (coming > 0 and "What you bought is in your mail.") or "")
end

function refresh()
    if shown() then
        draw()
    end
end

local function choose(button)
    local line = button.line
    if line.read then
        C_TradeSkillUI.OpenTradeSkill(line.read)
        return
    end
    if line.recipe then
        cancel()
        chosen, crafts, trouble = line.recipe.id, 1, nil
        for id, found in pairs(listing) do
            if found and found.silent then
                listing[id] = nil -- ask again for what had no answer
            end
        end
    elseif line.sheet and openSub == line.key then
        sheet.enter() -- open already: on into it
        return
    elseif line.kind == "category" then -- one group open at a time, as on the Buy tab
        openTop, openSub = openTop ~= line.key and line.key or nil, nil
    else
        cancel()
        openSub, trouble = openSub ~= line.key and line.key or nil, nil
    end
    fill()
    hunt()
    refresh()
end

local ACTIONS = "Actions" -- what a trigger held is for

local function isLit(line)
    if line.recipe then
        return line.recipe.id == chosen
    end
    return openTop == line.key or openSub == line.key
end

local function drawLine(button, line)
    button.line = line
    AuctionHouseFilterButton_SetUp(button, { type = line.kind, name = line.name, selected = isLit(line) })
    if not button.arrow then
        button.arrow = button:CreateTexture(nil, "OVERLAY")
        button.arrow:SetSize(12, 12)
        button.arrow:SetPoint("LEFT", 12, 0)
        button.standardX, button.standardTrigger = searchAgain, ACTIONS
        button.standardWord = function()
            local at = button.line
            if at.recipe then
                return "See it"
            elseif at.sheet then
                return isLit(at) and "To the list" or "Open"
            end
            return at.read and "Open the window" or isLit(at) and "Close" or "Open"
        end
        button:SetScript("OnClick", choose)
    end
    local one = line.recipe
    local arrow = one and givesSkill(one) and ARROWS[one.difficulty]
    button.arrow:SetShown(arrow and true or false)
    if arrow then
        button.arrow:SetAtlas(arrow)
    end
end

-- Building ------------------------------------------------------------------

local function change(by)
    local new = math.max(1, math.min(999, crafts + by))
    if new ~= crafts then
        cancel()
        crafts = new
        refresh()
    end
end

local function material(parent, i)
    local row = CreateFrame("Button", "StandardAuctionMaterial" .. i, parent)
    row:SetSize(WIDE, ROW - 2)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -128 - (i - 1) * ROW)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT", 2, 0)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", 10, 0)
    row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.price:SetPoint("TOPRIGHT", -6, -2)
    row.under = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.under:SetPoint("BOTTOMRIGHT", -6, 2)
    row.standardX, row.standardTrigger = searchAgain, ACTIONS
    row.standardWord = function()
        if buying and buying.id == row.id then
            return buying.total and buying.total <= GetMoney() and not buying.sent and "Buy" or nil
        end
        return row.quantity and row.quantity > 0 and "Price of " .. row.quantity or nil
    end
    row:SetScript("OnClick", press)
    row:SetScript("OnEnter", function(self)
        if buying and buying.id ~= self.id then
            cancel() -- gone on to another: the next press does not buy
            refresh()
        end
        if self.id then
            tipItem(self, self.id)
        end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:Hide()
    return row
end

local function arrowButton(parent, name, way, word, by)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(28, 28)
    button:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-Up")
    button:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. way .. "Page-Down")
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    button.standardWord = function() return word end
    button.standardX, button.standardTrigger = searchAgain, ACTIONS
    button.standardByTrigger = true
    button:SetScript("OnClick", function() change(by) end)
    return button
end

local function text(parent, font, x, y, width, height)
    local out = parent:CreateFontString(nil, "OVERLAY", font)
    out:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    out:SetSize(width, height)
    out:SetJustifyH("LEFT")
    out:SetJustifyV("TOP")
    return out
end

-- The list on the left, placed and made as the Buy tab's categories are.
local function categories(window)
    local left = CreateFrame("Frame", nil, panel)
    left:SetPoint("TOPLEFT", window, "TOPLEFT", 4, -73)
    left:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 4, 27)
    left:SetWidth(168)
    ns.Box(left, "auctionhouse-background-categories", 0, 0, true)
    list = CreateFrame("Frame", nil, left, "WowScrollBoxList")
    list:SetPoint("TOPLEFT", 3, -6)
    list:SetPoint("BOTTOMRIGHT", -25, 2)
    local scrollBar = ns.ScrollBar(left, list, 6, 4)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(LINE)
    view:SetElementInitializer("AuctionCategoryButtonTemplate", drawLine)
    view:SetPadding(0, 0, 3, 0, 0)
    ScrollUtil.InitScrollBoxListWithScrollBar(list, scrollBar, view)
    return left
end

local function makeSheet(right)
    sheet = ns.Table(right, {
        columns = COLUMNS,
        values = {
            price = function(line) return line.result.minPrice end,
            name = function(line) return line.name end,
            skill = function(line) return line.skill or 0 end,
            count = function(line) return line.result.totalQuantity or 0 end,
        },
        saved = "recipe", x = searchAgain, trigger = "Sort and filter",
        left = function() return lineOf(openSub) end,
        word = function(line)
            local result = line.result
            if result.minPrice > GetMoney() then
                return nil
            elseif deal and deal.result == result then
                return deal.auctionID and not deal.sent and deal.price <= GetMoney() and "Buy" or nil
            end
            return "Check price"
        end,
        click = function(line) buyRecipe(line.result) end,
        enter = function(line)
            if deal and not deal.sent and deal.result ~= line.result then
                deal = nil -- gone on to another: the next press does not buy
                refresh()
            end
        end,
        tip = tip,
        changed = function() refresh() end,
    })

    hider = CreateFrame("CheckButton", "StandardAuctionHideKnown", panel, "UICheckButtonTemplate")
    hider:SetSize(24, 24)
    hider:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 612, -37)
    local says = hider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    says:SetPoint("LEFT", hider, "RIGHT", 2, 0)
    says:SetText("Hide learned")
    hider.standardByTrigger = true -- a trigger goes to it (Standard's Focus.lua)
    hider.standardWord = function() return note().hideKnown and "Show all" or "Hide" end
    hider.standardX, hider.standardTrigger = searchAgain, "Filters"
    hider:SetScript("OnClick", function(self)
        note().hideKnown = self:GetChecked() and true or false
        refresh()
        sheet.top()
    end)
end

local function build()
    local window = AuctionHouseFrame
    local filter = Enum.AuctionHouseSortOrder
    CHEAPEST = { { sortOrder = filter.Buyout, reverseSort = false }, { sortOrder = filter.Bid, reverseSort = false } }
    panel = CreateFrame("Frame", "StandardAuctionProfessions", window)
    panel:Hide() -- before anything can fail, so that it never lies over the window
    panel:SetPoint("TOPLEFT", window, "TOPLEFT", 6, -30)
    panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -6, 28)
    panel:SetFrameLevel(window:GetFrameLevel() + 10)

    local left = categories(window)
    local right = CreateFrame("Frame", nil, panel) -- the table and the recipe each draw their own box
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
    right:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -4, 27)

    -- The strip at the top, where the Buy tab has its search: the skill, and refresh.
    bar = CreateFrame("StatusBar", nil, panel)
    bar:SetSize(380, 14)
    bar:SetPoint("TOP", window, "TOP", 10, -42)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.8, 0.35, 0.05)
    local under = bar:CreateTexture(nil, "BACKGROUND")
    under:SetAllPoints()
    under:SetColorTexture(0, 0, 0, 0.6)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")

    detail = CreateFrame("Frame", nil, right, "InsetFrameTemplate")
    detail:SetAllPoints()
    ns.Smooth(detail)
    makeSheet(right)

    -- The made item: a button, so that the D-pad can go to it and see its tooltip.
    made = CreateFrame("Button", "StandardAuctionMade", detail)
    made:SetSize(40, 40)
    made:SetPoint("TOPLEFT", 16, -12)
    made:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    made:SetScript("OnEnter", tipMade)
    made:SetScript("OnLeave", function() GameTooltip:Hide() end)
    made:SetScript("OnClick", function() end) -- the D-pad goes only to what can be pressed
    made.standardWord = function() return nil end
    made.standardX, made.standardTrigger = searchAgain, ACTIONS
    picture = made:CreateTexture(nil, "ARTWORK")
    picture:SetAllPoints()
    title = text(detail, "GameFontNormalLarge", 68, -14, 530, 18)
    gives = text(detail, "GameFontHighlightSmall", 68, -36, 530, 14)
    sale = text(detail, "GameFontHighlight", 16, -62, WIDE, 14)
    about = text(detail, "GameFontHighlight", 16, -82, WIDE, 28)
    heading = text(detail, "GameFontNormal", 16, -112, 200, 14)
    heading:SetText("Reagents:")

    for i = 1, MOST do
        rows[i] = material(detail, i)
    end

    local box = CreateFrame("Frame", nil, detail)
    box:SetSize(130, 28)
    box:SetPoint("BOTTOMLEFT", 16, 6)
    box:EnableMouseWheel(true)
    box:SetScript("OnMouseWheel", function(_, delta) change(delta) end)
    arrowButton(box, "StandardAuctionFewer", "Prev", "Fewer", -1):SetPoint("LEFT")
    arrowButton(box, "StandardAuctionMore", "Next", "More", 1):SetPoint("RIGHT")
    amount = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    amount:SetPoint("CENTER")
    amount.box = box

    total = detail:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    total:SetPoint("BOTTOMRIGHT", -16, 38)
    worth = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    worth:SetPoint("BOTTOMRIGHT", -16, 22)
    profit = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    profit:SetPoint("BOTTOMRIGHT", -16, 6)
    status = detail:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    status:SetPoint("BOTTOMLEFT", 216, 14)

    again = CreateFrame("Button", "StandardAuctionPrices", panel, "RefreshButtonTemplate")
    again:SetPoint("TOPRIGHT", window, "TOPRIGHT", -10, -33)
    again.standardWord = function() return "Refresh" end
    again.standardByTrigger = true
    again:SetScript("OnClick", function()
        cancel()
        listing, queue, asking, offers, hunting, trouble = {}, {}, nil, {}, nil, nil
        fill()
        hunt()
        refresh()
    end)

    panel:SetScript("OnShow", function()
        local first = learned()[1]
        if first and not openTop then
            openTop, openSub = first.name, first.name .. "/Has skill up"
        end
        fill()
        hunt()
        refresh()
        local line = list:GetFrames()[1]
        if line then
            Standard.FocusOn(line)
        end
    end)
    panel:SetScript("OnHide", function()
        cancel()
        hunting = nil
        if asking and alone[asking] then -- another tab's search takes its place: ask again on return
            listing[asking], asking = nil, nil
        end
        GameTooltip:Hide()
    end)
    ns.AddTab("Professions", panel)
end

-- What the game says --------------------------------------------------------

local pending = {}
local function soon(what, fn) -- the game says these in bursts: act once, shortly
    if pending[what] then
        return
    end
    pending[what] = true
    C_Timer.After(0.3, function()
        pending[what] = false
        fn()
    end)
end

local function redraw()
    soon("draw", refresh)
end

-- What the list shows can have changed too.
local function update()
    if shown() then
        fill()
        hunt()
        refresh()
    end
end

local function relist()
    soon("list", update)
end

local function written()
    soon("record", function()
        record()
        update()
    end)
end

-- A search's answer. For recipes on sale: ask for the next page, or take what there is.
local function hunted()
    if ns.browser == "made" then
        madeAnswered()
        return
    end
    if not hunting or ns.browser ~= "recipes" then
        relist() -- the other tab's search may have been what this one waited for
        return
    end
    if not C_AuctionHouse.HasFullBrowseResults() then
        hunting.more = true
        pull()
        return
    end
    local found = {}
    for i, result in ipairs(C_AuctionHouse.GetBrowseResults()) do
        found[i] = result
        C_Item.RequestLoadItemDataByID(result.itemKey.itemID)
    end
    offers[hunting.line], hunting = found, nil
    if shown() then
        fill()
        refresh()
    end
end

local ON = {
    AUCTION_HOUSE_SHOW = function()
        C_Timer.After(0, function() -- after the Upgrades tab, so that this one stands beside it
            if not panel and AuctionHouseFrame then
                build()
            end
        end)
    end,
    AUCTION_HOUSE_CLOSED = function()
        cancel()
        listing, queue, asking, buying, deal, trouble = {}, {}, nil, nil, nil, nil
        offers, hunting = {}, nil
    end,
    TRADE_SKILL_SHOW = written,
    TRADE_SKILL_LIST_UPDATE = written,
    TRADE_SKILL_DATA_SOURCE_CHANGED = written,
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = hunted,
    AUCTION_HOUSE_BROWSE_RESULTS_ADDED = hunted,
    AUCTION_HOUSE_BROWSE_FAILURE = function()
        if hunting and ns.browser == "recipes" then
            hunting, openSub, trouble = nil, nil, "The search did not come back."
            relist()
        end
    end,
    COMMODITY_SEARCH_RESULTS_UPDATED = stackAnswered,
    COMMODITY_SEARCH_RESULTS_ADDED = stackAnswered,
    ITEM_SEARCH_RESULTS_UPDATED = function(key)
        if key then
            lookedUp(key)
        end
    end,
    AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED = function() -- the game had too many: ask again when ready
        if asking then
            listing[asking] = false
            table.insert(queue, 1, asking)
            asking = nil
        end
        if hunting and ns.browser == "recipes" then
            hunting = nil
        end
        if deal and not deal.auctionID then
            deal.queued = true
        end
    end,
    AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function()
        ask()
        pull()
        hunt()
        if deal and deal.queued then
            lookUp()
        end
    end,
    COMMODITY_PRICE_UPDATED = function(_, price)
        if buying and not buying.sent then
            buying.total = price
            refresh()
        end
    end,
    COMMODITY_PRICE_UNAVAILABLE = function()
        if buying then
            settle(false)
        end
    end,
    COMMODITY_PURCHASE_SUCCEEDED = function()
        if buying and buying.sent then
            settle(true)
        end
    end,
    COMMODITY_PURCHASE_FAILED = function()
        if buying then
            settle(false)
        end
    end,
    AUCTION_HOUSE_PURCHASE_COMPLETED = bought,
    AUCTION_HOUSE_SHOW_ERROR = function() -- sold meanwhile, or the like: the game says which
        if deal then
            deal = nil
            refresh()
        end
    end,
    BAG_UPDATE_DELAYED = function()
        for id, number in pairs(mailed) do -- what has come out of the mail is no longer on its way
            local now = C_Item.GetItemCount(id)
            local came = now - (had[id] or now)
            mailed[id] = came < number and number - math.max(came, 0) or nil
            had[id] = now
        end
        redraw()
    end,
    ITEM_DATA_LOAD_RESULT = function()
        if looksFor() then
            relist()
        else
            redraw()
        end
    end,
    EXTRA_BROWSE_INFO_RECEIVED = function() -- the skill a recipe takes
        if looksFor() then
            relist()
        end
    end,
    ITEM_KEY_ITEM_INFO_RECEIVED = function()
        if looksFor() then
            relist()
        end
    end,
    PLAYER_MONEY = redraw,
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) ON[event](...) end)
for event in pairs(ON) do
    pcall(events.RegisterEvent, events, event) -- a name the client does not know must not stop the rest
end
