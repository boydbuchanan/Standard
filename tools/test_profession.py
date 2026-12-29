"""StandardAuction: the Professions tab. Its list, what it writes down, buying materials, and the table of
recipes on sale.

Run from the project folder:  python tools/test_profession.py
"""
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent

# The auction window's stand-ins are the Upgrades tab's test's.
STUBS = (ROOT / "tools" / "test_auction.py").read_text(encoding="utf-8").split("STUBS = r'''")[1].split("'''")[0]
MORE = r'''
function AuctionHouseFilterButton_SetUp(button, info)
    button.kind, button.says, button.selected = info.type, info.name, info.selected
end
opened = {}
ready_skill = false
-- id -> { name, category, learned, skillUp, difficulty, takes = { { item, number } } }
recipes = {
    [10] = { name = "Sharpening Wheel", category = 1, learned = true, takes = { { 700, 1 }, { 701, 1 } } },
    [11] = { name = "Rough Grinding Stone", category = 2, learned = true, takes = { { 700, 2 } } },
    [12] = { name = "Coarse Grinding Stone", category = 2, learned = true, skillUp = true, difficulty = 0,
        takes = { { 702, 2 } } },
    [13] = { name = "Unlearned Thing", category = 2, learned = false, takes = {} },
}
categories = { [1] = { name = "Camping", uiOrder = 1 }, [2] = { name = "Reagents", uiOrder = 2 } }
C_TradeSkillUI = {
    IsTradeSkillReady = function() return ready_skill end,
    IsTradeSkillLinked = function() return false end,
    IsTradeSkillGuild = function() return false end,
    IsNPCCrafting = function() return false end,
    GetBaseProfessionInfo = function() return { professionName = "Blacksmithing" } end,
    GetAllRecipeIDs = function() return { 10, 11, 12, 13 } end,
    GetRecipeInfo = function(id)
        local r = recipes[id]
        return { name = r.name, categoryID = r.category, learned = r.learned, canSkillUp = r.skillUp,
            relativeDifficulty = r.difficulty }
    end,
    GetRecipeSchematic = function(id)
        local slots = {}
        for i, take in ipairs(recipes[id].takes) do
            slots[i] = { required = true, quantityRequired = take[2], reagents = { { itemID = take[1] } } }
        end
        return { icon = id, quantityMin = 1, outputItemID = 900 + id, reagentSlotSchematics = slots }
    end,
    GetCategoryInfo = function(id) return categories[id] end,
    GetRecipeDescription = function(id) return "Craft a " .. recipes[id].name .. "." end,
    OpenTradeSkill = function(line) opened[#opened + 1] = line end,
}
function GetProfessions() return 1, 2, nil, 3, nil end
function GetProfessionInfo(index)
    local all = { { "Blacksmithing", 88, 164 }, { "Herbalism", 40, 182 }, { "Fishing", 5, 356 } }
    local one = all[index]
    return one[1], "icon", one[2], 150, 0, 0, one[3]
end

names = { [700] = "Rough Stone", [701] = "Copper Bar", [702] = "Coarse Stone", [910] = "Iron Sword",
    [2880] = "Weak Flux" }
count = {}
C_Item.GetItemNameByID = function(id) return names[id] end
C_Item.GetItemIconByID = function(id) return id end
C_Item.GetItemCount = function(id) return count[id] or 0 end

sales = {} -- item -> { { quantity, unitPrice, yours } }
started, confirmed, cancelled = {}, {}, 0
local house = C_AuctionHouse
house.MakeItemKey = function(id) return { itemID = id, itemLevel = id == 910 and 20 or 0, itemSuffix = 0 } end
binds = {}
side = "Horde" -- the auctioneer's; the goblins have none
function UnitFactionGroup(unit)
    if unit == "npc" then
        return side
    end
    return "Horde"
end
house.GetNumCommoditySearchResults = function(id) return #(sales[id] or {}) end
house.GetCommoditySearchResultInfo = function(id, i)
    local one = sales[id][i]
    return { quantity = one[1], unitPrice = one[2], numOwnerItems = one[3] or 0 }
end
house.HasFullCommoditySearchResults = function() return true end
house.RequestMoreCommoditySearchResults = function() end
house.StartCommoditiesPurchase = function(id, n) started[#started + 1] = { id, n } end
house.ConfirmCommoditiesPurchase = function(id, n) confirmed[#confirmed + 1] = { id, n } end
house.CancelCommoditiesPurchase = function() cancelled = cancelled + 1 end
sold = {}
house.SendSellSearchQuery = function(key) sold[#sold + 1] = key.itemID end
Enum.ItemClass.Recipe, Enum.ItemRecipeSubclass = 9, { Blacksmithing = 4 }
ITEM_SPELL_KNOWN = "Already known"
C_TradeSkillUI.GetRecipeOutputItemData = function(id) return { itemID = 900 + id } end
ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS"
items[910] = { kind = "INVTYPE_WEAPON", stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 9, ITEM_MOD_STAMINA_SHORT = 2 } }
items[911] = { kind = "" }
items[912] = { kind = "" }
C_Item.GetItemInfo = function(link)
    local id = type(link) == "number" and link or tonumber(link:match("item:(%d+)"))
    return "Item " .. id, link, 2, 20, id == 910 and 15 or 0, "", "", id == 910 and 1 or 20, "", 0, 0, 0, 0,
        binds[id] or 0
end
-- the recipes on sale: one to learn, one known by its tooltip, one by its name
onSale = { { itemKey = { itemID = 801, itemLevel = 0, itemSuffix = 0 }, minPrice = 60, totalQuantity = 3 },
    { itemKey = { itemID = 802, itemLevel = 0, itemSuffix = 0 }, minPrice = 20, totalQuantity = 7 },
    { itemKey = { itemID = 803, itemLevel = 0, itemSuffix = 0 }, minPrice = 10, totalQuantity = 1 } }
skills = { [801] = 125, [802] = 150, [803] = 100 }
house.GetExtraBrowseInfo = function(key) return skills[key.itemID] end
-- every list made, in turn: the last two are this tab's, the categories and then the table
boxes = {}
local made = listBox
function listBox(box) made(box) boxes[#boxes + 1] = box end
-- the tooltip remembers whose it is and what it shows
function GameTooltip:SetOwner(owner) self.owner = owner end
function GameTooltip:IsOwned(owner) return self.owner == owner end
function GameTooltip:Hide() self.owner, self.item = nil, nil end
function GameTooltip:SetItemByID(id) self.item = id end
function GameTooltip:SetItemKey(id) self.item = id end
local plans = { [801] = "Plans: Silvered Boots", [802] = "Plans: Iron Buckle", [803] = "Plans: Sharpening Wheel" }
byKey = {} -- what a search by item keys brings back
house.GetBrowseResults = function()
    return C_AuctionHouse.asked().keys and byKey or onSale
end
house.asked = function() return queries[#queries] end
house.SearchForItemKeys = function(keys) queries[#queries + 1] = { keys = keys } end
house.GetItemKeyInfo = function(key) return { itemName = plans[key.itemID], quality = 2 } end
C_TooltipInfo.GetItemKey = function(id)
    return { lines = { { leftText = plans[id] }, { leftText = "Requires Blacksmithing (125)",
        leftColor = { r = 1, g = 0, b = 0 } }, id == 802 and { leftText = "Already known" } or nil } }
end
'''

lua = lua51.LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
lua.execute(STUBS)
lua.execute(MORE)
load = lua.eval("function(src, name, ns) assert(loadstring(src, name))('StandardAuction', ns) end")
ns = lua.table()
for name in ("Tab.lua", "Table.lua", "Vendor.lua", "Upgrades.lua", "Profession.lua"):
    load((ROOT / "StandardAuction" / name).read_text(encoding="utf-8"), "@" + name, ns)

failed = []


def check(label, condition):
    print(("ok   " if condition else "FAIL ") + label)
    if not condition:
        failed.append(label)


def click(button):
    button.scripts.OnClick(button)


def frames(at):
    """The buttons showing in one of this tab's lists, from the top: 1 the categories, 2 the table."""
    box = g.boxes[len(g.boxes) - 2 + at]
    out, n = [], 1
    while box.pool[n] is not None and box.pool[n].shown and n <= len(box.data):
        out.append(box.pool[n])
        n += 1
    return out


def lines():
    """The list on the left, from the top: (kind, words)."""
    return [(one.kind, one.says) for one in frames(1)]


def line(words):
    for one in frames(1):
        if one.says == words:
            return one


def table():
    """The table of recipes on sale: (price, name, skill, available) a line."""
    return [(one.price.text, one.name.text, one.skill.text, one.count.text) for one in frames(2)]


def material(n):
    return g.named["StandardAuctionMaterial%d" % n]


def reads(n):
    row = material(n)
    return (row.name.text, row.price.text, row.under.text)


def later():
    g.run()


g.fire("AUCTION_HOUSE_SHOW")
g.run()
tab, panel = g.named["StandardAuctionTab2"], g.named["StandardAuctionProfessions"]
check("a tab of its own beside the Upgrades one", tab is not None and panel is not None and not panel.shown)
check("the shoulders know of five tabs", len(g.turned.list) == 5 and g.turned.selected() == 1)
click(g.named["StandardAuctionTab"])
lua.execute("kept, onSale = onSale, {}")  # its two searches find nothing, and are over
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
lua.execute("onSale = kept")
click(tab)
check("only one of our panels is up at a time",
      panel.shown and not g.named["StandardAuctionUpgrades"].shown and g.turned.selected() == 5)
check("your professions that make things, the first opened out",
      lines() == [("category", "Blacksmithing"), ("subCategory", "Recipes"), ("subCategory", "Open it to list")])
click(line("Open it to list"))
check("a press opens its window", list(g.opened.values()) == [164])

g.ready_skill = True
g.fire("TRADE_SKILL_SHOW")
g.fire("TRADE_SKILL_LIST_UPDATE")
g.run()
check("what it lists is written down once: Recipes on top, has skill up, then the game's categories",
      lines() == [("category", "Blacksmithing"), ("subCategory", "Recipes"), ("subCategory", "Has skill up"),
                  ("subSubCategory", "Coarse Grinding Stone"), ("subCategory", "Camping"),
                  ("subCategory", "Reagents")])
saved = g.StandardAuctionDB.professions.Blacksmithing.recipes
check("only what you have learned", len(saved) == 3)
click(line("Reagents"))
check("one group is open at a time, what gives a skill up first in it",
      [says for _, says in lines()] == ["Blacksmithing", "Recipes", "Has skill up", "Camping", "Reagents",
                                        "Coarse Grinding Stone", "Rough Grinding Stone"])
click(line("Reagents"))
check("and closes", len(lines()) == 5)
lua.execute("recipes[11].skillUp, recipes[11].difficulty = true, 3")
g.fire("TRADE_SKILL_LIST_UPDATE")
g.run()
click(line("Has skill up"))
check("what is trivial gives no skill, whatever the game calls it",
      [says for _, says in lines()][2:5] == ["Has skill up", "Coarse Grinding Stone", "Camping"])
click(line("Camping"))

g.money = 1000
lua.execute("""
sales[910] = {}
sales[700] = { { 1, 3 }, { 5, 5 }, { 100, 50, 100 } }
sales[701] = { { 10, 40 } }
looked = {}
""")
click(line("Sharpening Wheel"))
check("a recipe shows what it takes and what it makes, and asks prices one at a time",
      reads(1) == ("0/1 Rough Stone", "", "|cff808080Asking the price...|r") and list(g.looked.values()) == [700]
      and material(2).shown and not material(3).shown and g.says("Craft a Sharpening Wheel.")
      and g.says("9.0 DPS, +2 Stamina   |cff808080Requires level 15|r"))
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 700)
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 701)
check("each with what it costs, and all of it", reads(1)[1:] == ("3c", "Buy 1") and reads(2)[1:] == ("40c", "Buy 1")
      and g.says("To buy: 43c") and g.says("Materials: 43c") and list(g.looked.values()) == [700, 701])
def keyed():
    """The keys of the last search, as (item, level)."""
    keys = g.queries[len(g.queries)]['keys']
    return keys and [(key.itemID, key.itemLevel) for key in keys.values()]


check("then what is made is searched for by its key, it not stacking",
      keyed() == [(910, 20)] and g.says("Asking the price..."))
lua.execute("""byKey = { { itemKey = { itemID = 910, itemLevel = 15, itemSuffix = 0 }, minPrice = 200, totalQuantity = 1 },
    { itemKey = { itemID = 910, itemLevel = 16, itemSuffix = 0 }, minPrice = 150, totalQuantity = 2 },
    { itemKey = { itemID = 999, itemLevel = 15, itemSuffix = 0 }, minPrice = 1, totalQuantity = 9 } }""")
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("what it sells for is the cheapest of that very item, and the gain over the materials",
      g.says("Sells for 150c: 143c after the 5% cut") and g.says("|cff40ff40Profit: 100c|r"))

made = g.named["StandardAuctionMade"]
made.scripts.OnEnter(made, False)
check("what is made has the game's tooltip, and can be gone to", g.GameTooltip.item == 910 and made.shown
      and made.scripts.OnClick is not None)
material(1).scripts.OnEnter(material(1), False)
check("so has each material", g.GameTooltip.item == 700)
material(1).scripts.OnLeave(material(1))
check("and it goes with the glow", g.GameTooltip.item is None)

before = len(g.queries)
click(g.named["StandardAuctionPrices"])
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 700)
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 701)
g.expire()
check("a price that never comes is said, not left as being asked",
      len(g.queries) == before + 1 and g.says("No answer to its price: refresh to ask again"))
g.looked = lua.table()
click(line("Sharpening Wheel"))
check("choosing a recipe again asks again for what had no answer", keyed() == [(910, 20)]
      and len(g.queries) == before + 2)
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("and takes it", g.says("Sells for 150c: 143c after the 5% cut"))

click(g.named["StandardAuctionPrices"])
g.looked = lua.table()
g.fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
g.fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
check("one the game drops, having had too many, is asked again", list(g.looked.values()) == [700])
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 700)
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 701)
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

# What a vendor always has is priced as the vendor sells it, and the auction house is not asked.
lua.execute("recipes[10].takes = { { 700, 1 }, { 701, 1 }, { 2880, 2 } }")
g.fire("TRADE_SKILL_LIST_UPDATE")
g.run()
g.looked = lua.table()
click(line("Sharpening Wheel"))
check("a vendor's material shows the vendor's price and is not searched for",
      reads(3) == ("0/2 Weak Flux", "200c", "From a vendor") and 2880 not in list(g.looked.values())
      and material(3).standardWord() is None)
check("and counts in the total and the profit", g.says("To buy: 243c") and g.says("|cffff3030Loss: 100c|r"))

# What binds when picked up is never on the auction house: it is not searched for.
g.binds[910], g.binds[700] = 1, 1
before = len(g.queries)
g.looked = lua.table()
click(g.named["StandardAuctionPrices"])
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 701)
check("what is made and binds says so, and no search is made for it",
      g.says("Binds when picked up: it can't be sold") and len(g.queries) == before)
check("nor for a material that binds", reads(1)[2] == "|cff808080Binds when picked up|r"
      and 700 not in list(g.looked.values()))
g.binds[910], g.binds[700] = None, None
click(g.named["StandardAuctionPrices"])
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 700)
g.fire("COMMODITY_SEARCH_RESULTS_UPDATED", 701)
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
lua.execute("recipes[10].takes = { { 700, 1 }, { 701, 1 } }")
g.fire("TRADE_SKILL_LIST_UPDATE")
g.run()

more, fewer = g.named["StandardAuctionMore"], g.named["StandardAuctionFewer"]
for _ in range(3):
    click(more)
check("more of them scales it: the cheapest first, your own not counted",
      reads(1) == ("0/4 Rough Stone", "18c", "Buy 4") and reads(2)[1:] == ("160c", "Buy 4")
      and g.says("To buy: 178c"))
for _ in range(3):
    click(more)
check("and what is not all on sale is said so", reads(1)[2] == "|cffff3030Only 6 on sale|r"
      and g.says("To buy: 308c (not all of it is on sale)"))
for _ in range(3):
    click(fewer)
lua.execute("count[700] = 1")
g.fire("BAG_UPDATE_DELAYED")
g.run()
check("what you have comes off what there is to buy, the line still worth all four",
      reads(1) == ("1/4 Rough Stone", "18c", "Buy 3 for 13c") and g.says("To buy: 173c")
      and g.says("Materials: 178c"))

click(material(1))
check("a press asks the price of what you are short",
      (g.started[1][1], g.started[1][2]) == (700, 3) and reads(1)[2] == "Getting the price..." and len(g.confirmed) == 0)
click(material(1))
check("and nothing is bought before it is in", len(g.confirmed) == 0)
g.fire("COMMODITY_PRICE_UPDATED", 4, 13)
check("then the line says the next press buys",
      reads(1)[1:] == ("18c", "|cff40ff40Again to buy 3 for 13c|r") and material(1).standardWord() == "Buy")
click(more)
check("a change of amount drops it", g.cancelled == 1 and reads(1)[2].startswith("Buy 4"))
click(material(1))
material(2).scripts.OnEnter(material(2))
check("so does going on to another", g.cancelled == 2 and reads(1)[2].startswith("Buy 4"))
click(fewer)

click(material(1))
g.fire("COMMODITY_PRICE_UPDATED", 4, 13)
click(material(1))
click(material(1))
check("the second press buys it, once", len(g.confirmed) == 1 and (g.confirmed[1][1], g.confirmed[1][2]) == (700, 3))
g.fire("COMMODITY_PURCHASE_SUCCEEDED")
check("what is bought counts as yours, and is said to be in the mail",
      reads(1) == ("4/4 Rough Stone", "", "|cff808080Enough|r") and g.says("What you bought is in your mail."))
lua.execute("count[700] = 4")
g.fire("BAG_UPDATE_DELAYED")
g.run()
check("once out of the mail it is counted once", reads(1)[0] == "4/4 Rough Stone"
      and not g.says("What you bought is in your mail."))

g.money = 10
g.fire("PLAYER_MONEY")
g.run()
click(material(2))
g.fire("COMMODITY_PRICE_UPDATED", 40, 160)
click(material(2))
check("what you cannot pay for is red and is not bought",
      reads(2)[1] == "|cffff3030160c|r" and len(g.confirmed) == 1 and material(2).standardWord() is None)

g.fire("AUCTION_HOUSE_CLOSED")
g.fire("ITEM_DATA_LOAD_RESULT")
g.run()
check("shutting the auction house drops the prices and keeps the recipes",
      len(g.StandardAuctionDB.professions.Blacksmithing.recipes) == 3)

# Recipes: a table of what is on sale to learn.
g.money = 1000
queries = len(g.queries)
click(line("Recipes"))
kind = g.queries[queries + 1].itemClassFilters[1]
check("opening Recipes searches the auction house for your profession's, and lists nothing under it",
      len(g.queries) == queries + 1 and (kind.classID, kind.subClassID) == (9, 4)
      and lines()[-1] == ("subCategory", "Reagents") and g.says("Searching the auction house..."))
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.run()
check("a table of all of them, the cheapest first: price, name, the skill it takes, how many",
      table() == [("10c", "Plans: Sharpening Wheel (learned)", 100, 1), ("20c", "Plans: Iron Buckle (learned)", 150, 7),
                  ("60c", "Plans: Silvered Boots", 125, 3)] and g.says("3 on sale"))
skill = g.named["StandardAuctionColumnSkill"]
click(skill)
check("a press on a heading sorts by it", [row[2] for row in table()] == [100, 125, 150])
click(skill)
check("and again turns it round", [row[2] for row in table()] == [150, 125, 100])
click(g.named["StandardAuctionColumnPrice"])
hide = g.named["StandardAuctionHideKnown"]
hide.checked = True
click(hide)
check("the box hides what you know, by the tooltip or the name of what is written down, and is remembered",
      table() == [("60c", "Plans: Silvered Boots", 125, 3)] and g.StandardAuctionDB.hideKnown is True)

row = frames(2)[0]
row.scripts.OnEnter(row, False)
check("a line shows its tooltip", g.GameTooltip.item == 801)
check("left of the table is back to Recipes, and up from the top stays",
      row.standardGo(row, -1, 0).says == "Recipes" and row.standardGo(row, 0, 1) is False)
g.focused = None
click(line("Recipes"))
check("A on Recipes, already open, goes into the table", g.rawequal(g.focused, row))
g.looked = lua.table()
click(row)
check("a press asks the price", list(g.looked.values()) == [801] and len(g.bids) == 0
      and row.price.text == "Looking..." and row.standardWord() is None)
lua.execute("forSale = { { auctionID = 31, buyoutAmount = 60 } }")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=801, itemLevel=0, itemSuffix=0))
check("the next buys it", row.price.text == "|cff40ff40Again to buy:|r 60c" and row.standardWord() == "Buy")
click(row)
click(row)
check("once", len(g.bids) == 1 and (g.bids[1][1], g.bids[1][2]) == (31, 60))
g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 31)
check("and it leaves the table", table() == [] and g.says("The recipe is in your mail."))
click(line("Camping"))
check("another group puts the table away", not hide.shown)

print("\n%d failed" % len(failed) if failed else "\nok")
sys.exit(1 if failed else 0)
