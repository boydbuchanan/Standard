-- The Upgrades tab: your gear laid out as on the character window, and beside it what is on sale that
-- beats the slot you are on.
--
--   * One search is made as the tab is first opened, for everything you can use near your level. Moving
--     between slots asks nothing more. It is made again with "Refresh" (X), or at the next visit.
--     It asks twice over: rings and the like, and bags, often ask no level, so a lowest one would leave
--     them out.
--   * Along the bottom is a place for each kind of weapon your class takes, and one for bags. Each is
--     set against what you wear of that kind, or else the best of it in your bags, so that a two-hander
--     is never set against a sword and shield.
--   * An item is shown only if it gains you something: more damage a second, more armor or more of any
--     stat. A higher level alone is not enough. Nothing is weighed or ranked: the choice is yours.
--   * The five boxes under your character each require an attribute: ticked, an item without it is not
--     shown; whatever else it has is fine. Each class starts with one. They are saved, and apply to
--     armor, not to weapons. "Filter"
--     has them too, with the rest (spell damage, armor, resistance...): there they change only the slot
--     you are on, and going to another puts the five back as the boxes say.
--   * The bag place lists bags with more slots than your smallest.
--   * Yours is in a box at the top, what is for sale in a box under it, laid out by the same code: name,
--     what would change in green and red, price, and the level needed. There are no tooltips.
--   * The list is the game's own kind, with its scroll bar: everything found is in it.
--   * Beside the top box: buttons like those over the bags to sort by price or level (again turns it
--     round), "Filter", the small refresh button the Sell tab has, and a box that hides what you cannot
--     pay for. A trigger held puts the D-pad on them.
--   * A on a slot goes to its list, and left comes back. A on an item asks what the cheapest one costs;
--     A again buys it.
--   * A search does not say what "of the Owl" and the like give. It does give each ending a number, and a
--     table here says what that number adds to an item's link, from which the game works the stats out for
--     that very item: nothing more is asked of the auction house. An ending not in the table, or an item
--     listed at another level than the link comes to, is looked up by itself, those in the list first.
--     Nothing of it is saved: the only things kept are your ticks, the sorting and what is hidden.
local _, ns = ...
local Standard = _G.Standard

local BELOW = 10            -- levels under yours still searched
local SIZE, STEP = 37, 44   -- a gear slot, and from one to the next
local ROW = 44              -- an item for sale
local LIST = 440            -- as wide as a line of the list
local YOURS = 290           -- and yours, in the box at the top
local TRIES = 2             -- how often an "of the" item is asked about before it is let be
-- "of the" endings: the number a line of the search gives each, and what it adds to an item's link.
-- Eight caster endings add one thing to armor, another to a one-handed weapon and a third to a two-handed
-- one. Worked out from 2,922 links of a full search; a patch that adds endings would add lines here.
local ENDINGS = {
    [14299] = 12720, [14300] = 12718, [14301] = 12719, [14302] = 12722, [14303] = 12723,
    [14304] = 12724, [14305] = 12725, [14306] = 12726, [14307] = 12727, [14308] = 12728,
    [14309] = 12729, [14310] = 12730, [14311] = 12731, [14312] = 12732, [14313] = 12733,
    [14314] = { 12734, 12917, 12918 }, [14315] = { 12735, 12920, 12919 }, [14316] = 12736,
    [14317] = 12737, [14318] = 12738, [14319] = 12739, [14320] = 12740, [14321] = 12741,
    [14322] = 12742, [14323] = 12743, [14324] = 12744, [14325] = { 12745, 12906, 12905 },
    [14326] = { 12746, 12908, 12907 }, [14327] = { 12747, 12910, 12909 },
    [14328] = { 12748, 12912, 12911 }, [14329] = { 12750, 12916, 12915 }, [14330] = 12751,
    [14331] = 12752, [14332] = 12753, [14333] = 12754, [14334] = 12755, [14335] = 12756,
    [14336] = 12757, [14337] = 12758, [14338] = 12759, [14339] = 12760, [14340] = 12761,
    [14455] = 12721, [14473] = { 12749, 12913, 12914 },
}
local TOP = 26              -- where the gear starts: under the window's round picture
local BAGS = "Bags"         -- the place for bags, which has no number of its own
local DPS, ARMOR = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT", "RESISTANCE0_NAME"
local RED, GREY, GREEN = "|cffff3030", "|cff808080", "|cff40ff40"

-- The armor, where the character window has it: { the game's name for the slot, column, row }.
local SLOTS = {
    { "HeadSlot", 1, 1 }, { "NeckSlot", 1, 2 }, { "ShoulderSlot", 1, 3 }, { "BackSlot", 1, 4 },
    { "ChestSlot", 1, 5 }, { "ShirtSlot", 1, 6 }, { "TabardSlot", 1, 7 }, { "WristSlot", 1, 8 },
    { "HandsSlot", 2, 1 }, { "WaistSlot", 2, 2 }, { "LegsSlot", 2, 3 }, { "FeetSlot", 2, 4 },
    { "Finger0Slot", 2, 5 }, { "Finger1Slot", 2, 6 }, { "Trinket0Slot", 2, 7 }, { "Trinket1Slot", 2, 8 },
}
-- Where each kind of armor is worn.
local WHERE = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 },
    INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_BAG = { BAGS },
}
-- The places for weapons, along the bottom: which of the game's slots one goes in, the kinds that count,
-- its word under the square, what to call having none, and the slot whose empty picture it borrows.
local WEAPONRY = {
    TwoHand = { worn = 16, word = "2H", none = "No two-hander", looks = "MainHandSlot",
        takes = { INVTYPE_2HWEAPON = true } },
    MainHand = { worn = 16, word = "Main", none = "No main hand weapon", looks = "MainHandSlot",
        takes = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true } },
    OffHand = { worn = 17, word = "Off", none = "Nothing for the off hand", looks = "SecondaryHandSlot",
        takes = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true } },
    Shield = { worn = 17, word = "Shield", none = "No shield", looks = "SecondaryHandSlot",
        takes = { INVTYPE_SHIELD = true } },
    Ranged = { worn = 18, word = "Ranged", none = "No ranged weapon", looks = "RangedSlot",
        takes = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
            INVTYPE_RELIC = true } },
}
local ARMS = { "TwoHand", "MainHand", "OffHand", "Shield", "Ranged" }
-- What the list can be in order of, and each button's picture.
local SORTS = {
    { key = "price", name = "Price", says = "Sort by price", picture = "Interface\\MoneyFrame\\UI-GoldIcon" },
    { key = "level", name = "Level", says = "Sort by level needed",
        picture = "Interface\\Icons\\INV_Misc_Key_03" },
}
-- What a list can be asked to have. An item has one if any of its stats' keys reads like one of these.
-- The first five have their boxes under the character.
local ATTRIBUTES = {
    { key = "str", short = "Str", says = "Strength", reads = { "^ITEM_MOD_STRENGTH" } },
    { key = "agi", short = "Agi", says = "Agility", reads = { "^ITEM_MOD_AGILITY" } },
    { key = "sta", short = "Sta", says = "Stamina", reads = { "^ITEM_MOD_STAMINA" } },
    { key = "int", short = "Int", says = "Intellect", reads = { "^ITEM_MOD_INTELLECT" } },
    { key = "spi", short = "Spi", says = "Spirit", reads = { "^ITEM_MOD_SPIRIT" } },
    { key = "spell", says = "Spell damage", reads = { "SPELL_POWER", "SPELL_DAMAGE", "DAMAGE_DONE" } },
    { key = "heal", says = "Healing", reads = { "HEALING", "SPELL_POWER" } },
    { key = "ap", says = "Attack power", reads = { "ATTACK_POWER" } },
    { key = "armor", says = "Armor", reads = { "^RESISTANCE0_NAME$" } },
    { key = "def", says = "Defense", reads = { "DEFENSE" } },
    { key = "res", says = "Resistance (any)", reads = { "^RESISTANCE[1-6]_NAME$", "_RESISTANCE" } },
}
local PRIMARIES = 5
-- The box each class starts with ticked. One, since every tick is required.
local USUAL = { WARRIOR = "str", PALADIN = "str", SHAMAN = "str", DRUID = "str", HUNTER = "agi",
    ROGUE = "agi", PRIEST = "int", MAGE = "int", WARLOCK = "int" }
local SHIELDS = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local RELICS = { PALADIN = "Libram", SHAMAN = "Totem", DRUID = "Idol" }
-- Asked for one by one, as the auction window's own "Weapons" does.
local WEAPONS = { "Axe1H", "Axe2H", "Bows", "Guns", "Mace1H", "Mace2H", "Polearm", "Sword1H", "Sword2H",
    "Staff", "Unarmed", "Dagger", "Thrown", "Crossbow", "Wand", "Generic" }
-- The order stats are written in; the rest follow by name.
local ORDER = { ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_AGILITY_SHORT = 2, ITEM_MOD_STAMINA_SHORT = 3,
    ITEM_MOD_INTELLECT_SHORT = 4, ITEM_MOD_SPIRIT_SHORT = 5 }

local panel, scroll, status, again, hider, worn, filtering
local needBoxes = {}      -- the boxes under the character, by attribute
local primary             -- the five as asked of the slot being looked at; nil until worked out
local extra = {}          -- and the others asked for in "Filter", which stay from slot to slot
local heads = {}          -- the buttons above the list that sort it
local gear = {}           -- the squares by their slot (a number, or a word)
local listed = {}         -- what is in the list now, from the top
local against             -- what yours gives, which each line is set against
local looking             -- the "of the" item being asked about
local found          -- slot -> what the search found that is worn there; nil before a search is in
local searching      -- "queued" (the game is busy), "first" (asked), "more" (further pages); or nil
local asked          -- a further page has been asked for and is not in yet
local queue, step    -- the searches to make, and the one being made
local gathered       -- what those made so far brought back
local selected = 1
local buying         -- the item pressed once: { result, auctionID, price, queued, sent, none }
local refresh

local function note()
    StandardAuctionDB = StandardAuctionDB or {}
    return StandardAuctionDB
end

-- Asking -------------------------------------------------------------------

-- The game takes only so many questions at once, and drops the rest without a word.
local function ready()
    return C_AuctionHouse.IsThrottledMessageSystemReady()
end

-- The kind of armor your class wears at your level.
local function armorFor(class, level)
    local kind = Enum.ItemArmorSubclass
    if class == "WARRIOR" or class == "PALADIN" then
        return level < 40 and kind.Mail or kind.Plate
    elseif class == "HUNTER" or class == "SHAMAN" then
        return level < 40 and kind.Leather or kind.Mail
    elseif class == "ROGUE" or class == "DRUID" then
        return kind.Leather
    end
    return kind.Cloth
end

-- What to search for, as the auction window's own categories put it: each search's kinds of item, and
-- from what level.
local function questions()
    local _, class = UnitClass("player")
    local level = UnitLevel("player")
    local armor, weapon = Enum.ItemClass.Armor, Enum.ItemClass.Weapon
    local kind, place = Enum.ItemArmorSubclass, Enum.InventoryType
    local levelled = {}
    for _, name in ipairs(WEAPONS) do
        levelled[#levelled + 1] = { classID = weapon, subClassID = Enum.ItemWeaponSubclass[name] }
    end
    levelled[#levelled + 1] = { classID = armor, subClassID = armorFor(class, level) }
    levelled[#levelled + 1] = { classID = armor, subClassID = kind.Cloth, inventoryType = place.IndexCloakType }
    if SHIELDS[class] then
        levelled[#levelled + 1] = { classID = armor, subClassID = kind.Shield }
    end
    if RELICS[class] then
        levelled[#levelled + 1] = { classID = armor, subClassID = kind[RELICS[class]] }
    end
    local others = {
        { classID = armor, subClassID = kind.Generic, inventoryType = place.IndexNeckType },
        { classID = armor, subClassID = kind.Generic, inventoryType = place.IndexFingerType },
        { classID = armor, subClassID = kind.Generic, inventoryType = place.IndexTrinketType },
        { classID = armor, subClassID = kind.Generic, inventoryType = place.IndexHoldableType },
        { classID = Enum.ItemClass.Container, subClassID = 0 }, -- ordinary bags
    }
    return { { filters = levelled, from = level > BELOW and level - BELOW or nil }, { filters = others } }
end

local function send()
    local question = queue[step]
    local filter = Enum.AuctionHouseFilter
    searching, asked = "first", false
    ns.browser = "upgrades" -- the game has one such search at a time, which Professions uses too
    C_AuctionHouse.SendBrowseQuery({
        searchString = "",
        sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
        minLevel = question.from,
        maxLevel = UnitLevel("player"),
        filters = { filter.UsableOnly, filter.PoorQuality, filter.CommonQuality, filter.UncommonQuality,
            filter.RareQuality, filter.EpicQuality, filter.LegendaryQuality },
        itemClassFilters = question.filters,
    })
end

local function search()
    found, buying, searching = nil, nil, "queued"
    queue, step, gathered = questions(), 1, {}
    if ready() then
        send()
    end
end

local function more()
    if searching == "more" and not asked and ready() then
        asked = true
        C_AuctionHouse.RequestMoreBrowseResults()
    end
end

-- What is for sale of one item, so that its cheapest can be bought.
local function lookUp()
    buying.queued = not ready()
    if not buying.queued then
        C_AuctionHouse.SendSearchQuery(buying.result.itemKey,
            { { sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false } }, false)
    end
end

-- Comparing ----------------------------------------------------------------

-- The game's word for a stat; for one it has no word for, the key's own ("Fire Resistance").
local function nameFor(key)
    return _G[key] or (key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower()
        :gsub("(%a)(%a*)", function(first, rest) return first:upper() .. rest end))
end

-- The order stats are written in.
local function inOrder(a, b)
    if a.at ~= b.at then
        return a.at < b.at
    end
    return a.name < b.name
end

-- What an item gives, or nothing while the game has not got it yet.
local function statsOf(link, id)
    if not C_Item.IsItemDataCachedByID(id) then
        C_Item.RequestLoadItemDataByID(id)
        return
    end
    local stats = C_Item.GetItemStats(link) or {} -- a shirt, say, gives nothing at all
    local by = {} -- by the word for it: the game can give one resistance under two keys
    local out = { dps = 0, armor = 0, names = {}, by = by, keys = stats,
        level = select(5, C_Item.GetItemInfo(link)) or 0 }
    for key, value in pairs(stats) do
        if key == DPS then
            out.dps = value
        elseif key == ARMOR then
            out.armor = value
        else
            local name = nameFor(key)
            if not by[name] or value > by[name].value then
                by[name] = { name = name, value = value, at = ORDER[key] or 10 }
            end
        end
    end
    local all = {}
    for _, stat in pairs(by) do
        all[#all + 1] = stat
    end
    table.sort(all, inOrder)
    for _, stat in ipairs(all) do
        out.names[#out.names + 1] = "+" .. stat.value .. " " .. stat.name
    end
    return out
end

local function words(stats)
    if stats.bag then
        return stats.bag .. " slots"
    end
    local out = {}
    if stats.dps > 0 then
        out[1] = ("%.1f DPS"):format(stats.dps)
    end
    if stats.armor > 0 then
        out[#out + 1] = stats.armor .. " " .. (_G[ARMOR] or "Armor")
    end
    for _, name in ipairs(stats.names) do
        out[#out + 1] = name
    end
    return table.concat(out, ", ")
end

-- What changes if it takes the place of yours: gains in green, losses in red, what stays is not said.
-- dim is for what cannot be paid for.
local function changes(new, old, dim)
    local out = {}
    local up, down = dim and "|cff2a8a2a" or GREEN, dim and "|cff9a3333" or RED
    local function add(by, number, name)
        if by > 0.05 or by < -0.05 then
            out[#out + 1] = (by > 0 and up .. "+" or down .. "-") .. number:format(math.abs(by)) .. " " .. name
                .. "|r"
        end
    end
    if new.bag then
        add(new.bag - old.bag, "%g", "slots")
    else
        add(new.dps - old.dps, "%.1f", "DPS")
        add(new.armor - old.armor, "%g", _G[ARMOR] or "Armor")
        local all = {}
        for _, stat in pairs(new.by) do
            all[#all + 1] = stat
        end
        for name, stat in pairs(old.by) do
            if not new.by[name] then
                all[#all + 1] = stat
            end
        end
        table.sort(all, inOrder)
        for _, stat in ipairs(all) do
            local mine, its = old.by[stat.name], new.by[stat.name]
            add((its and its.value or 0) - (mine and mine.value or 0), "%g", stat.name)
        end
    end
    return table.concat(out, ", ")
end

local function better(new, old)
    if new.bag then
        return new.bag > old.bag
    end
    if new.dps > old.dps + 0.05 or new.armor > old.armor then
        return true
    end
    for name, stat in pairs(new.by) do
        if stat.value > (old.by[name] and old.by[name].value or 0) then
            return true
        end
    end
    return false
end

-- Which of two of your own a weapon place is set against: damage, then armor, then level.
local function ahead(a, b)
    if a.dps ~= b.dps then
        return a.dps > b.dps
    elseif a.armor ~= b.armor then
        return a.armor > b.armor
    end
    return a.level > b.level
end

local function suffixOf(result)
    return result.itemKey.itemSuffix or 0
end

local function sameKey(a, b)
    return a.itemID == b.itemID and a.itemLevel == b.itemLevel and a.itemSuffix == b.itemSuffix
end

-- The link a line of the search can give: for "of the Owl" that is only the plain item.
local function plainLink(key)
    local data = C_TooltipInfo.GetItemKey(key.itemID, key.itemLevel, key.itemSuffix)
    return data and data.hyperlink or ("item:%d::::::%d"):format(key.itemID, key.itemSuffix or 0)
end

-- How many slots a bag for sale has: only its tooltip says ("10 Slot Bag").
local function slotsOf(key)
    local says = (CONTAINER_SLOTS or "%d Slot %s"):gsub("%%[%d$]*d", "\1"):gsub("%%[%d$]*s", "\2")
    local pattern = "^" .. says:gsub("%p", "%%%0"):gsub("\1", "(%%d+)"):gsub("\2", ".+") .. "$"
    local data = C_TooltipInfo.GetItemKey(key.itemID, key.itemLevel, key.itemSuffix)
    for _, line in ipairs(data and data.lines or {}) do
        local count = line.leftText and line.leftText:match(pattern)
        if count then
            return tonumber(count)
        end
    end
end

-- The link of an "of the" item, made from the table; nothing where only the auction house can say.
local function builtLink(key)
    local id = key.itemID
    local bonus = ENDINGS[key.itemSuffix or 0]
    if type(bonus) == "table" then
        local _, _, _, place, _, class = C_Item.GetItemInfoInstant(id)
        if class ~= Enum.ItemClass.Weapon then
            bonus = bonus[1]
        elseif place == "INVTYPE_2HWEAPON" then
            bonus = bonus[3]
        elseif place == "INVTYPE_WEAPON" or place == "INVTYPE_WEAPONMAINHAND"
            or place == "INVTYPE_WEAPONOFFHAND" then
            bonus = bonus[2]
        else
            bonus = nil
        end
    end
    if not bonus then
        return
    end
    local link = ("item:%d::::::::::::1:%d"):format(id, bonus)
    local level = C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(link)
    if level and (key.itemLevel or 0) > 0 and level ~= key.itemLevel then
        return -- listed at a level the plain link does not come to
    end
    return link
end

-- What something for sale gives. The second answer is whether the game has yet to send the item. An
-- "of the" item the table cannot make is worked out again once a search of its own has given its link.
local function read(result)
    if result.standardStats then
        return result.standardStats
    end
    local key = result.itemKey
    local id = key.itemID
    if not C_Item.IsItemDataCachedByID(id) then
        C_Item.RequestLoadItemDataByID(id)
        return nil, true
    end
    result.standardReal = result.standardReal or suffixOf(result) ~= 0 and builtLink(key) or nil
    local link = result.standardReal or plainLink(key)
    result.standardLink, result.standardSure = link, result.standardReal ~= nil or suffixOf(result) == 0
    if select(4, C_Item.GetItemInfoInstant(id)) == "INVTYPE_BAG" then
        local slots = slotsOf(key)
        result.standardStats = slots and { bag = slots }
    else
        result.standardStats = statsOf(link, id)
    end
    return result.standardStats
end

-- The link a search of one item gave: its stats are worked out from it.
local function learn(result, link)
    result.standardReal, result.standardStats = link, nil
end

-- Your smallest ordinary bag and its size, or an empty place for one: what a bag has to beat. A quiver
-- or a profession's bag is not counted.
local function smallestBag()
    local least, at
    for bag = 1, NUM_BAG_FRAMES or 4 do
        local size = C_Container.GetContainerNumSlots(bag)
        if size == 0 then
            return 0
        end
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        if family == 0 and (not least or size < least) then
            least, at = size, bag
        end
    end
    return least or 0, at
end

-- Whether that kind of item goes in that place. A one-hander is for the off hand only if you can
-- use two.
local function fits(place, kind)
    return WEAPONRY[place].takes[kind] == true
        and not (place == "OffHand" and kind == "INVTYPE_WEAPON" and not CanDualWield())
end

local function nothing()
    return { dps = 0, armor = 0, level = 0, names = {}, by = {} }
end

-- The best of a weapon place's kind in your bags that you could use: its link and what it gives.
local function inBags(place)
    local link, best
    for bag = 0, NUM_BAG_FRAMES or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and fits(place, select(4, C_Item.GetItemInfoInstant(id))) and C_PlayerInfo.CanUseItem(id) then
                local its = C_Container.GetContainerItemLink(bag, slot)
                local stats = its and statsOf(its, id)
                if not stats then
                    return its, nil -- not sent yet: nothing can be said
                end
                local needs = select(5, C_Item.GetItemInfo(its)) or 0
                if needs <= UnitLevel("player") and (not best or ahead(stats, best)) then
                    link, best = its, stats
                end
            end
        end
    end
    return link, best or nothing(), link ~= nil
end

-- What is set against what is for sale there: its link, what it gives, and whether it is from your
-- bags. Nothing of your own gives nothing.
local function wearing(slot)
    if slot == BAGS then
        local size, bag = smallestBag()
        local link = bag and GetInventoryItemLink("player", C_Container.ContainerIDToInventoryID(bag))
        return link, { bag = size }
    end
    local arms = WEAPONRY[slot]
    local at = arms and arms.worn or slot
    local link = GetInventoryItemLink("player", at)
    if link and (not arms or fits(slot, select(4, C_Item.GetItemInfoInstant(link)))) then
        return link, statsOf(link, GetInventoryItemID("player", at))
    end
    if arms then
        return inBags(slot)
    end
    return nil, nothing()
end

-- The level needed to wear it: what the item says, or failing that what the line of the search does.
local function needed(result)
    local level = result.standardStats and result.standardStats.level
    if not level or level == 0 then
        level = C_AuctionHouse.GetItemKeyRequiredLevel(result.itemKey)
    end
    return level or 0
end

local function poor(result)
    return result.minPrice > GetMoney()
end

-- What the list is sorted by, and whether from high to low.
local function sorting()
    local saved = note()
    for _, sort in ipairs(SORTS) do
        if sort.key == saved.sortBy then
            return sort.key, saved.sortDown
        end
    end
    return "price", false
end

-- What is ticked under the character: your class's usual one until you have ticked or unticked one.
local function boxes()
    local saved = note().need
    if saved then
        return saved
    end
    local _, class = UnitClass("player")
    local out = {}
    if USUAL[class] then
        out[USUAL[class]] = true
    end
    return out
end

-- The five as the boxes under the character ask them of a slot: of armor, not of weapons.
local function asBoxed(slot)
    local out = {}
    if slot == BAGS or (WEAPONRY[slot] and slot ~= "Shield") then
        return out
    end
    for key, on in pairs(boxes()) do
        out[key] = on
    end
    return out
end

-- Where an attribute's tick is kept: the five for this slot alone, the others for all.
local function ticks(at)
    if at <= PRIMARIES then
        primary = primary or asBoxed(selected)
        return primary
    end
    return extra
end

local function has(stats, attribute)
    for key, value in pairs(stats.keys or {}) do
        for _, like in ipairs(attribute.reads) do
            if value > 0 and key:find(like) then
                return true
            end
        end
    end
    return false
end

-- Whether it has everything asked for. A bag gives nothing, and is not asked.
local function suits(stats)
    if stats.bag then
        return true
    end
    for at, attribute in ipairs(ATTRIBUTES) do
        if ticks(at)[attribute.key] and not has(stats, attribute) then
            return false
        end
    end
    return true
end

local function asking()
    for at, attribute in ipairs(ATTRIBUTES) do
        if selected ~= BAGS and ticks(at)[attribute.key] then
            return true
        end
    end
    return false
end

-- Nothing ticked in "Filter" but what the boxes say.
local function asUsual()
    local boxed = asBoxed(selected)
    for at, attribute in ipairs(ATTRIBUTES) do
        local usual = at <= PRIMARIES and boxed[attribute.key] or false
        if (ticks(at)[attribute.key] or false) ~= usual then
            return false
        end
    end
    return true
end

-- What is for sale that beats what is in the slot, in the order asked for; and whether some of it is
-- still to come from the game.
local function upgrades(slot)
    local out, waiting = {}, false
    local _, mine = wearing(slot)
    if not mine then
        return out, true
    end
    for _, result in ipairs(found and found[slot] or {}) do
        local stats, coming = read(result)
        waiting = waiting or coming == true
        if stats and better(stats, mine) and suits(stats) and not (note().hide and poor(result)) then
            out[#out + 1] = result
        end
    end
    local by, down = sorting()
    local function value(result)
        if by == "level" then
            return needed(result)
        end
        return result.minPrice
    end
    table.sort(out, function(a, b)
        local x, y = value(a), value(b)
        if x == y then
            return a.minPrice < b.minPrice
        elseif down then
            return x > y
        end
        return x < y
    end)
    return out, waiting
end

local function sortIntoSlots(results)
    found = {}
    local function put(place, result)
        found[place] = found[place] or {}
        table.insert(found[place], result)
    end
    for _, result in ipairs(results) do
        local id = result.itemKey.itemID
        local kind = select(4, C_Item.GetItemInfoInstant(id))
        for _, slot in ipairs(WHERE[kind] or {}) do
            put(slot, result)
        end
        for _, place in ipairs(ARMS) do
            if fits(place, kind) then
                put(place, result)
            end
        end
        C_Item.RequestLoadItemDataByID(id)
    end
end

-- "of the" items ------------------------------------------------------------

local function unread(result)
    return suffixOf(result) ~= 0 and not result.standardReal and (result.standardTries or 0) < TRIES
        and C_Item.IsItemDataCachedByID(result.itemKey.itemID) and not builtLink(result.itemKey)
        and not (note().hide and poor(result))
end

-- How many of the slot you are on are still to be heard about.
local function toCheck()
    local count = 0
    for _, result in ipairs(found and found[selected] or {}) do
        if unread(result) or (result == looking and not result.standardReal) then
            count = count + 1
        end
    end
    return count
end

-- Asks about the next one: those in the list first, from the top, then the rest of the slot, the cheapest
-- first. One at a time, and not while a purchase is being looked at.
local function lookAhead()
    if looking or buying or not (found and panel:IsShown() and ready()) then
        return
    end
    local next
    for _, list in ipairs({ listed, found[selected] or {} }) do
        for _, result in ipairs(list) do
            if unread(result) then
                next = result
                break
            end
        end
        if next then
            break
        end
    end
    if not next then
        return
    end
    looking, next.standardTries = next, (next.standardTries or 0) + 1
    C_AuctionHouse.SendSearchQuery(next.itemKey,
        { { sortOrder = Enum.AuctionHouseSortOrder.Buyout, reverseSort = false } }, false)
    C_Timer.After(5, function()
        if looking == next then -- no answer
            looking = nil
            refresh()
        end
    end)
end

-- The answer to it.
local function lookedAhead(key)
    if not (looking and sameKey(key, looking.itemKey)) then
        return
    end
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if info and info.itemLink then
            learn(looking, info.itemLink)
            break
        end
    end
    looking = nil
    refresh()
end

-- Buying -------------------------------------------------------------------

-- What the price says: the price, or where a purchase has got to.
local function priceOf(result)
    local price = GetMoneyString(result.minPrice)
    if poor(result) then
        return RED .. price .. "|r"
    end
    if not (buying and buying.result == result) then
        return price
    elseif buying.sent then
        return "Buying..."
    elseif buying.none then
        return GREY .. "Bids only: see the Buy tab|r"
    elseif not buying.auctionID then
        return "Looking..."
    elseif buying.price > GetMoney() then
        return RED .. GetMoneyString(buying.price) .. "|r"
    end
    return GREEN .. "Again to buy:|r " .. GetMoneyString(buying.price)
end

local function press(result)
    if poor(result) then
        return
    end
    if buying and buying.result == result then
        if buying.auctionID and not buying.sent and buying.price <= GetMoney() then
            buying.sent = true
            C_AuctionHouse.PlaceBid(buying.auctionID, buying.price)
        end
    else
        buying = { result = result }
        lookUp()
    end
    refresh()
end

-- The cheapest of what was pressed that can be bought outright and is not yours.
local function lookedUp()
    local key = buying.result.itemKey
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(key) do
        local info = C_AuctionHouse.GetItemSearchResultInfo(key, i)
        if info and info.buyoutAmount and not (info.containsOwnerItem or info.containsAccountItem) then
            buying.auctionID, buying.price = info.auctionID, info.buyoutAmount
            if suffixOf(buying.result) ~= 0 and info.itemLink then -- the very one to be bought
                learn(buying.result, info.itemLink)
            end
            return
        end
    end
    buying.none = true
end

local function bought(auctionID)
    if not (buying and buying.auctionID == auctionID) then
        return
    end
    for _, items in pairs(found or {}) do
        for i = #items, 1, -1 do
            if items[i] == buying.result then
                table.remove(items, i)
            end
        end
    end
    buying = nil
    refresh()
end

-- Showing ------------------------------------------------------------------

-- The game gives a color and then the same as text, which a color setter takes for how solid, and fails.
local function colorOf(quality)
    local r, g, b = C_Item.GetItemQualityColor(quality)
    return r, g, b
end

local function nameOf(result)
    local info = C_AuctionHouse.GetItemKeyInfo(result.itemKey)
    local name, quality = info and info.itemName, info and info.quality
    if not name then
        name, _, quality = C_Item.GetItemInfo(result.standardLink)
    end
    return name or "...", quality or 1
end

local function searchAgain() -- what X presses from the gear and the list
    return again, "Refresh"
end


-- One item on its line, yours at the top and each for sale below it alike: picture and name, under the
-- name what it gives or changes, at the top right its price (or where yours is), and under that its levels.
local function layOut(button, wide)
    button:SetSize(wide, ROW - 2)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(SIZE, SIZE)
    button.icon:SetPoint("LEFT", 2, 0)
    button.price = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    button.price:SetPoint("TOPRIGHT", -4, -5)
    button.name = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.name:SetPoint("TOPLEFT", button.icon, "TOPRIGHT", 8, -3)
    button.name:SetPoint("RIGHT", button.price, "LEFT", -8, 0)
    button.name:SetJustifyH("LEFT")
    button.name:SetWordWrap(false)
    button.level = button:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    button.level:SetPoint("BOTTOMRIGHT", -4, 5)
    button.stats = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.stats:SetPoint("BOTTOMLEFT", button.icon, "BOTTOMRIGHT", 8, 3)
    button.stats:SetPoint("RIGHT", button.level, "LEFT", -8, 0)
    button.stats:SetJustifyH("LEFT")
    button.stats:SetWordWrap(false)
    return button
end

local function levels(level) -- much needs none
    return level > 1 and "level " .. level or ""
end

local function drawGear()
    for slot, button in pairs(gear) do
        local link = slot ~= BAGS and wearing(slot) or nil
        button.icon:SetTexture(link and select(5, C_Item.GetItemInfoInstant(link)) or button.empty)
        local quality = link and select(3, C_Item.GetItemInfo(link))
        button.border:SetShown(quality ~= nil and quality > 1)
        if quality then
            button.border:SetVertexColor(colorOf(quality))
        end
        button.picked:SetShown(slot == selected)
    end
end

local function drawWorn()
    local link, stats, bagged = wearing(selected)
    worn.icon:SetTexture(link and select(5, C_Item.GetItemInfoInstant(link)) or gear[selected].empty)
    worn.price:SetText(bagged and "In your bags" or "")
    if link then
        local name, _, quality, _, level = C_Item.GetItemInfo(link)
        worn.name:SetText(name or "...")
        worn.name:SetTextColor(colorOf(quality or 1))
        worn.stats:SetText(stats and words(stats) or "...")
        worn.level:SetText(levels(level or 0))
    else
        local arms = WEAPONRY[selected]
        worn.name:SetText(selected == BAGS and "Empty bag slot" or arms and arms.none or "Nothing worn")
        worn.name:SetTextColor(0.5, 0.5, 0.5)
        worn.stats:SetText("")
        worn.level:SetText("")
    end
end

local function drawRow(button, result)
    local name, quality = nameOf(result)
    local short = poor(result)
    button.result = result
    button.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(result.itemKey.itemID)))
    button.icon:SetDesaturated(short)
    button.name:SetText(name)
    if short then
        button.name:SetTextColor(0.5, 0.5, 0.5)
    else
        button.name:SetTextColor(colorOf(quality))
    end
    local says = changes(result.standardStats, against, short)
    if suffixOf(result) ~= 0 and not result.standardSure then
        says = says .. (says ~= "" and ", " or "") .. GREY .. "stats not in yet|r"
    end
    button.stats:SetText(says)
    button.price:SetText(priceOf(result))
    button.level:SetText(levels(needed(result)))
end

-- A line of the list: made once, then used for whatever the list scrolls to.
local function fitOut(button)
    if button.icon then
        return
    end
    layOut(button, LIST)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button.standardX, button.standardTrigger = searchAgain, "Sort and filter"
    button.standardGo = function(self, dx, dy) -- Focus.lua: where the D-pad goes from here
        if dx < 0 then
            return gear[selected]
        elseif dy > 0 and self.first then
            return false
        end
    end
    button.standardWord = function()
        if poor(button.result) then
            return nil
        elseif buying and buying.result == button.result then
            return buying.auctionID and not buying.sent and "Buy" or nil
        end
        return "Check price"
    end
    button:SetScript("OnClick", function(self) press(self.result) end)
    button:SetScript("OnEnter", function(self)
        if buying and not buying.sent and buying.result ~= self.result then
            buying = nil -- gone on to another: the next press does not buy
            refresh()
        end
    end)
end

local function statusLine(count, togo, waiting)
    if searching then
        local so = #gathered + (searching == "more" and #C_AuctionHouse.GetBrowseResults() or 0)
        return "Searching the auction house..." .. (so > 0 and " " .. so .. " items so far" or "")
    elseif not found then
        return "The search did not come back."
    end
    local check = togo > 0 and togo .. " \"of the\" item" .. (togo > 1 and "s" or "") .. " still to check..."
    if count == 0 then
        if waiting then
            return "Reading the items..."
        elseif check then
            return "Nothing better yet, " .. check
        end
        return (asking() and "Nothing better has what you ask for"
            or note().hide and "Nothing better that you can pay for" or "Nothing better is on sale") .. "."
    end
    return count .. " to choose from" .. (waiting and ", still reading..." or "") .. (check and ", " .. check or "")
end

-- The words above the list: the one it is sorted by has the auction window's arrow.
local function drawHeads()
    local by, down = sorting()
    for _, head in ipairs(heads) do
        head.arrow:SetShown(head.key == by)
        head.arrow:SetTexCoord(0, 1, down and 0 or 1, down and 1 or 0) -- it points down as drawn
    end
end

-- Puts the items in the list. Where they are the same as are there, the lines are only written again, so
-- that nothing moves under the D-pad. Where they are not, the glow goes with the item it was on.
local function fill(shown)
    local same = #shown == #listed
    for i = 1, #shown do
        same = same and shown[i] == listed[i]
    end
    listed = shown
    if same then
        scroll:ForEachFrame(function(button) drawRow(button, button.result) end)
        return
    end
    local held
    for _, button in ipairs(scroll:GetFrames()) do
        if Standard.IsFocused(button) then
            held = button.result
        end
    end
    local lines = {}
    for i, result in ipairs(shown) do
        lines[i] = { result = result, first = i == 1 }
    end
    scroll:SetDataProvider(CreateDataProvider(lines), ScrollBoxConstants.RetainScrollPosition)
    if held then -- it may have been pushed out of sight
        scroll:ScrollToElementDataByPredicate(function(line) return line.result == held end,
            ScrollBoxConstants.AlignNearest)
    end
    for _, button in ipairs(held and scroll:GetFrames() or {}) do
        if button.result == held and not Standard.IsFocused(button) then
            Standard.FocusOn(button)
        end
    end
end

function refresh()
    if not (panel and panel:IsShown()) then
        return
    end
    drawGear()
    drawWorn()
    drawHeads()
    hider:SetChecked(note().hide or false)
    for key, box in pairs(needBoxes) do
        box:SetChecked(boxes()[key] or false)
    end
    filtering:ValidateResetState() -- the red X that puts "Filter" back
    local shown, waiting = {}, false
    if found then
        shown, waiting = upgrades(selected)
    end
    local _, mine = wearing(selected)
    against = mine
    fill(shown)
    lookAhead()
    status:SetText(statusLine(#shown, toCheck(), waiting))
end

local function pick(slot)
    local moved = slot ~= selected
    if moved then
        selected, primary = slot, nil
        if buying and not buying.sent then
            buying = nil
        end
    end
    refresh()
    if moved and scroll then
        scroll:ScrollToBegin()
    end
end

-- To the top of the list, from a square.
local function intoList()
    scroll:ScrollToBegin()
    for _, button in ipairs(scroll:GetFrames()) do
        if button.first then
            Standard.FocusOn(button)
        end
    end
end

-- A page of the search is in: ask for the next, or sort what there is.
local function answered()
    if searching ~= "first" and searching ~= "more" then
        return
    end
    searching, asked = "more", false
    if not C_AuctionHouse.HasFullBrowseResults() then
        more()
    else
        for _, result in ipairs(C_AuctionHouse.GetBrowseResults()) do
            gathered[#gathered + 1] = result
        end
        if step < #queue then
            step, searching = step + 1, "queued"
            if ready() then
                send()
            end
        else
            searching = nil
            table.sort(gathered, function(a, b) return a.minPrice < b.minPrice end)
            sortIntoSlots(gathered)
        end
    end
    refresh()
end

-- Building -----------------------------------------------------------------

local function inset(parent, left, width)
    local frame = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", left, 0)
    frame:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", left, 0)
    frame:SetWidth(width)
    return frame
end

-- A square for a slot: empty is its picture when you have nothing for it.
local function square(parent, name, slot, empty)
    local button = CreateFrame("Button", "StandardAuction" .. name, parent)
    button:SetSize(SIZE, SIZE)
    button.slot, button.empty = slot, empty
    button.standardCell = true -- the D-pad goes a slot at a time, as in the bags
    button.standardWord = function() return "See the list" end
    button.standardX, button.standardTrigger = searchAgain, "Sort and filter"
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.border = button:CreateTexture(nil, "OVERLAY")
    button.border:SetTexture("Interface\\Common\\WhiteIconFrame")
    button.border:SetAllPoints()
    button.picked = Standard.Glow(button)
    button.picked:SetAlpha(0.5) -- fainter than the D-pad's: which slot the list is of
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnEnter", function(self, motion)
        if not motion then -- the D-pad came to it; a mouse passing over changes nothing
            pick(self.slot)
        end
    end)
    button:SetScript("OnClick", function(self)
        if not Standard.IsFocused(self) then -- clicked with the mouse: the D-pad's glow comes along
            pick(self.slot)
            Standard.FocusOn(self)
        elseif #listed > 0 then
            intoList()
        end
    end)
    gear[slot] = button
    return button
end

local function armorSlot(parent, info)
    local name, column, at = info[1], info[2], info[3]
    local slot, empty = GetInventorySlotInfo(name)
    square(parent, name, slot, empty):SetPoint("TOPLEFT", parent, "TOPLEFT", column == 1 and 14 or 239,
        -TOP - (at - 1) * STEP)
end

-- Along the bottom: the kinds of weapon your class takes, and bags, in the middle, each with its word.
local function bottomRow(parent)
    local _, class = UnitClass("player")
    local places = {}
    for _, place in ipairs(ARMS) do
        if not (place == "TwoHand" and class == "ROGUE") and not (place == "Shield" and not SHIELDS[class]) then
            places[#places + 1] = place
        end
    end
    places[#places + 1] = BAGS
    local left = (parent:GetWidth() - ((#places - 1) * STEP + SIZE)) / 2
    for i, place in ipairs(places) do
        local arms, empty, word = WEAPONRY[place], "Interface\\Icons\\INV_Misc_Bag_08", "Bags"
        if arms then
            empty, word = select(2, GetInventorySlotInfo(arms.looks)), arms.word
            if place == "Ranged" and RELICS[class] then
                word = "Relic"
            end
        end
        local button = square(parent, place, place, empty)
        button:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", left + (i - 1) * STEP, 50)
        local says = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        says:SetPoint("TOP", button, "BOTTOM", 0, -3)
        says:SetText(word)
    end
end

-- Under the weapons: a box for each of the five.
local function needRow(parent)
    for i = 1, PRIMARIES do
        local attribute = ATTRIBUTES[i]
        local box = CreateFrame("CheckButton", "StandardAuctionNeed" .. attribute.short, parent,
            "UICheckButtonTemplate")
        box:SetSize(22, 22)
        box:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 10 + (i - 1) * 56, 6)
        local says = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        says:SetPoint("LEFT", box, "RIGHT", 0, 0)
        says:SetText(attribute.short)
        box.standardWord = function()
            return boxes()[attribute.key] and "Any item" or "Require " .. attribute.says
        end
        box.standardX, box.standardTrigger = searchAgain, "Sort and filter"
        box:SetScript("OnClick", function(self)
            local need = boxes()
            need[attribute.key] = self:GetChecked() and true or nil
            note().need, primary = need, nil
            refresh()
            scroll:ScrollToBegin()
        end)
        needBoxes[attribute.key] = box
    end
end

-- "Filter", made as the Buy tab's is, with a tick for each attribute.
local function filterButton(parent)
    filtering = CreateFrame("DropdownButton", "StandardAuctionFilter", parent, "WowStyle1FilterDropdownTemplate")
    filtering.resizeToText = false
    filtering:SetSize(88, 22)
    filtering:SetupMenu(function(_, menu)
        for at, attribute in ipairs(ATTRIBUTES) do
            if at == PRIMARIES + 1 then
                menu:CreateDivider()
            end
            menu:CreateCheckbox(attribute.says, function()
                return ticks(at)[attribute.key] == true
            end, function()
                ticks(at)[attribute.key] = not ticks(at)[attribute.key] or nil
                refresh()
                scroll:ScrollToBegin()
            end)
        end
    end)
    filtering:SetIsDefaultCallback(asUsual)
    filtering:SetDefaultCallback(function()
        primary, extra = nil, {}
        refresh()
        scroll:ScrollToBegin()
    end)
    -- The game's opens as the mouse comes down on it. A press of the controller only clicks.
    local mouse
    filtering:HookScript("OnMouseDown", function() mouse = true end)
    filtering:HookScript("OnMouseUp", function(self)
        if not self:IsMouseOver() then
            mouse = nil -- let go elsewhere: no click follows
        end
    end)
    filtering:HookScript("OnClick", function(self)
        if not mouse then
            self:SetMenuOpen(not self:IsMenuOpen())
        end
        mouse = nil
    end)
    filtering.standardWord = function() return "Filter" end
    return filtering
end

-- The smooth dark backing the Buy tab's list has, over a box's own.
local function smooth(box, picture)
    local back = box:CreateTexture(nil, "BACKGROUND", nil, 1)
    back:SetAtlas(picture or "auctionhouse-background-index")
    back:SetPoint("TOPLEFT", 3, -3)
    back:SetPoint("BOTTOMRIGHT", -3, 3)
end

-- For the Professions tab.
ns.Note, ns.Smooth = note, smooth
ns.Searching = function() return searching ~= nil end
ns.Describe = function(link, id)
    local stats = statsOf(link, id)
    return stats and words(stats)
end

local function build()
    local saved = note()
    saved.links, saved.listed, saved.test, saved.blocked = nil, nil, nil, nil -- saved by earlier versions
    saved.endings, saved.sort, saved.log = nil, nil, nil
    local window = AuctionHouseFrame
    panel = CreateFrame("Frame", "StandardAuctionUpgrades", window)
    panel:Hide() -- before anything can fail, so that it never lies over the window
    panel:SetPoint("TOPLEFT", window, "TOPLEFT", 6, -30)
    panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -6, 28)
    panel:SetFrameLevel(window:GetFrameLevel() + 10)

    local doll = inset(panel, 0, 292)
    local model = CreateFrame("PlayerModel", nil, doll)
    model:SetPoint("TOPLEFT", 58, -TOP)
    model:SetPoint("BOTTOMRIGHT", -60, 88)
    for _, info in ipairs(SLOTS) do
        armorSlot(doll, info)
    end
    bottomRow(doll)
    needRow(doll)

    -- Yours in a box of its own at the top, the tools beside it, and the list in a box under them.
    local top = CreateFrame("Frame", nil, panel, "InsetFrameTemplate")
    top:SetPoint("TOPLEFT", panel, "TOPLEFT", 298, 0)
    top:SetSize(YOURS + 12, ROW + 8)
    smooth(top)
    worn = layOut(CreateFrame("Frame", nil, top), YOURS)
    worn:SetPoint("TOPLEFT", 6, -5) -- as far in as the list, so that the two line up

    local box = CreateFrame("Frame", nil, panel)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 298, -ROW - 14)
    box:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 298, 0)
    box:SetWidth(490)
    ns.Box(box, nil, 0, -22)

    local tools = 298 + YOURS + 18 -- sorting, "Filter" and refresh in a row, hiding under them
    -- Made as the two over the bags are.
    for i, sort in ipairs(SORTS) do
        local head = CreateFrame("Button", "StandardAuctionSort" .. sort.name, panel)
        head:SetSize(26, 24)
        head:SetPoint("TOPLEFT", panel, "TOPLEFT", tools + (i - 1) * 30, -2)
        head.key = sort.key
        head.standardWord = function() return sort.says end
        local picture = head:CreateTexture(nil, "ARTWORK")
        picture:SetTexture(sort.picture)
        picture:SetSize(20, 18)
        picture:SetPoint("CENTER")
        head.arrow = head:CreateTexture(nil, "OVERLAY")
        head.arrow:SetAtlas("auctionhouse-ui-sortarrow", true)
        head.arrow:SetPoint("BOTTOMRIGHT", 2, -1)
        head:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        head:SetScript("OnEnter", function(self) -- named, as the bags' buttons are
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(sort.says, 1, 1, 1)
            GameTooltip:Show()
        end)
        head:SetScript("OnLeave", function() GameTooltip:Hide() end)
        head:SetScript("OnClick", function(self)
            local by, down = sorting()
            if by == self.key then
                down = not down
            else
                down = self.key ~= "price" -- the cheapest first, but the highest level
            end
            note().sortBy, note().sortDown = self.key, down
            refresh()
            scroll:ScrollToBegin()
        end)
        heads[#heads + 1] = head
    end

    hider = CreateFrame("CheckButton", "StandardAuctionHide", panel, "UICheckButtonTemplate")
    hider:SetSize(24, 24)
    hider:SetPoint("TOPLEFT", panel, "TOPLEFT", tools - 3, -28)
    local says = hider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    says:SetPoint("LEFT", hider, "RIGHT", 2, 0)
    says:SetText("Hide unaffordable")
    hider.standardWord = function() return note().hide and "Show all" or "Hide" end
    hider:SetScript("OnClick", function(self)
        note().hide = self:GetChecked() and true or false
        refresh()
        scroll:ScrollToBegin()
    end)

    filterButton(panel):SetPoint("TOPLEFT", panel, "TOPLEFT", tools + 62, -3)

    again = CreateFrame("Button", "StandardAuctionRefresh", panel, "RefreshButtonTemplate") -- the Sell tab's
    again:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 2) -- its art is smaller than it
    again.standardWord = function() return "Refresh" end
    again:SetScript("OnClick", function()
        search()
        refresh()
    end)

    -- The game's own list and scroll bar, as on the Buy tab.
    scroll = CreateFrame("Frame", nil, box, "WowScrollBoxList")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -24, 24)
    local bar = ns.ScrollBar(box, scroll, 7, -17)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(ROW)
    view:SetElementInitializer("Button", function(button, line)
        fitOut(button)
        button.first = line.first
        drawRow(button, line.result)
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(scroll, bar, view)

    status = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    status:SetPoint("BOTTOMLEFT", 10, 8)

    panel:SetScript("OnShow", function()
        model:SetUnit("player")
        if not found and not searching then
            search()
        end
        refresh()
        Standard.FocusOn(gear[selected])
    end)
    ns.AddTab("Upgrades", panel)
end

-- What the game says -------------------------------------------------------

local pending = false
local function soon() -- items, money and gear change in bursts: draw once, shortly
    if pending or not (panel and panel:IsShown()) then
        return
    end
    pending = true
    C_Timer.After(0.2, function()
        pending = false
        refresh()
    end)
end

local function open()
    C_Timer.After(0, function() -- the window is the game's to make first
        if not panel and AuctionHouseFrame then
            build()
        end
    end)
end

local ON = {
    AUCTION_HOUSE_SHOW = open,
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = open,
    AUCTION_HOUSE_CLOSED = function() -- prices have moved by the next visit
        found, searching, buying, looking = nil, nil, nil, nil
    end,
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = answered,
    AUCTION_HOUSE_BROWSE_RESULTS_ADDED = answered,
    AUCTION_HOUSE_BROWSE_FAILURE = function()
        if searching then
            searching = nil
            refresh()
        end
    end,
    AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED = function() -- the game had too many: ask again when ready
        if searching and ns.browser == "upgrades" then
            if searching == "more" then
                asked = false
            else
                searching = "queued"
            end
        end
    end,
    AUCTION_HOUSE_THROTTLED_SYSTEM_READY = function()
        if searching == "queued" then
            send()
        else
            more()
        end
        if buying and buying.queued then
            lookUp()
        elseif found and not looking then
            refresh() -- on to the next "of the" item
        end
    end,
    ITEM_SEARCH_RESULTS_UPDATED = function(key)
        if buying and not buying.auctionID and sameKey(key, buying.result.itemKey) then
            lookedUp()
            refresh()
        end
        lookedAhead(key)
    end,
    AUCTION_HOUSE_PURCHASE_COMPLETED = bought,
    AUCTION_HOUSE_SHOW_ERROR = function() -- sold meanwhile, or the like: the game says which
        if buying then
            buying = nil
            refresh()
        end
    end,
    ITEM_DATA_LOAD_RESULT = soon,
    ITEM_KEY_ITEM_INFO_RECEIVED = soon,
    PLAYER_MONEY = soon,
    PLAYER_EQUIPMENT_CHANGED = soon,
    BAG_UPDATE_DELAYED = soon,
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) ON[event](...) end)
for event in pairs(ON) do
    pcall(events.RegisterEvent, events, event) -- a name the client does not know must not stop the rest
end
