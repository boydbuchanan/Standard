"""StandardAuction: the Bags tab. What you carry, what it is on sale for, and what a vendor pays.

Run from the project folder:  python tools/test_sell.py
"""
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent

# The auction window's stand-ins are the Upgrades tab's test's.
STUBS = (ROOT / "tools" / "test_auction.py").read_text(encoding="utf-8").split("STUBS = r'''")[1].split("'''")[0]
MORE = r'''
Enum.AuctionHouseSortOrder.Bid = 3
-- bag -> slot -> { item, how many, level, ending }
bags = { [0] = { { 700, 5 }, { 800, 1, 20 }, { 701, 3 }, { 900, 1 } },
    [1] = { { 700, 2 }, { 800, 1, 25 }, { 802, 1, 15, 84 } } }
-- item -> { name, quality, what a vendor pays }; 900 is bound to you
goods = { [700] = { "Rough Stone", 1, 2 }, [701] = { "Linen Cloth", 1, 13 }, [800] = { "War Axe", 2, 500 },
    [900] = { "Hearthstone", 1, 0 }, [802] = { "Vest of Fire", 2, 579 } }
side = "Horde" -- the auctioneer's; the goblins have none
function UnitFactionGroup(unit)
    if unit == "npc" then
        return side
    end
    return "Horde"
end
sellSearches = {}
C_AuctionHouse.SendSellSearchQuery = function(key) sellSearches[#sellSearches + 1] = key end
listings = {} -- of the last of them: { suffix, buyout (nil for bids only), quantity }
C_AuctionHouse.GetNumItemSearchResults = function() return #listings end
C_AuctionHouse.GetItemSearchResultInfo = function(key, i)
    local one = listings[i]
    return { itemKey = { itemID = key.itemID, itemLevel = 15, itemSuffix = one[1] }, buyoutAmount = one[2],
        quantity = one[3] }
end
C_AuctionHouse.GetItemSearchResultsQuantity = function()
    local all = 0
    for _, one in ipairs(listings) do all = all + one[3] end
    return all
end
C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local one = bags[bag][slot]
        return one and { hyperlink = "item:" .. one[1], iconFileID = one[1], quality = goods[one[1]][2],
            stackCount = one[2] }
    end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
C_Item.GetItemInfo = function(link)
    local one = goods[tonumber(link:match("item:(%d+)"))]
    return one[1], link, one[2], 1, 0, "", "", 20, "", 0, one[3]
end
C_AuctionHouse.IsSellItemValid = function(at) return bags[at.bag][at.slot][1] ~= 900 end
C_AuctionHouse.GetItemKeyFromItem = function(at)
    local one = bags[at.bag][at.slot]
    return { itemID = one[1], itemLevel = one[3] or 0, itemSuffix = one[4] or 0 }
end
searches = {}
C_AuctionHouse.SearchForItemKeys = function(keys) searches[#searches + 1] = keys end
answer = {}
C_AuctionHouse.GetBrowseResults = function() return answer end
function lot(id, level, price, count)
    return { itemKey = { itemID = id, itemLevel = level, itemSuffix = 0 }, minPrice = price, totalQuantity = count }
end
posted = {}
AuctionHouseFrame.ItemSellFrame = widget()
AuctionHouseFrame.ItemSellFrame.shown = false
AuctionHouseFrame.CommoditiesSellFrame = widget()
AuctionHouseFrame.CommoditiesSellFrame.PostButton = widget()
AuctionHouseFrame.CommoditiesSellFrame.shown = false
function AuctionHouseFrame:SetPostItem(at)
    posted[#posted + 1] = at
    self.CommoditiesSellFrame.shown = true
end
function GameTooltip:SetOwner(owner) self.owner = owner end
function GameTooltip:IsOwned(owner) return self.owner == owner end
function GameTooltip:Hide() self.owner, self.item = nil, nil end
function GameTooltip:SetBagItem(bag, slot) self.item = bags[bag][slot][1] end
-- hiding a frame tells it so, as the game does
local plain = widget
function widget()
    local w = plain()
    function w:Hide()
        local was = self.shown
        self.shown = false
        if was and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function w:HasFocus() return self.typing end
    function w:GetText() return self.text end
    w.enabled, w.alpha, w.grey = true, 1, false
    function w:SetEnabled(on) self.enabled = on and true or false end
    function w:IsEnabled() return self.enabled end
    function w:SetDesaturated(on) self.grey = on and true or false end
    function w:SetAlpha(value) self.alpha = value end
    function w:SetNormalFontObject(font) self.font = font end
    function w:SetAtlas(atlas) self.atlas = atlas end
    function w:SetTexCoord(...) self.coords = { ... } end
    for _, kind in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
        w["Set" .. kind .. "Texture"] = function(self, file)
            self[kind] = widget()
            self[kind].atlas = file
        end
        w["Get" .. kind .. "Texture"] = function(self) return self[kind] end
    end
    return w
end
-- the pieces of the game's templates that the box touches
local made = CreateFrame
function CreateFrame(kind, name, parent, template)
    local f = made(kind, name, parent, template)
    if template == "UIPanelButtonTemplate" then f.Left, f.Middle, f.Right = widget(), widget(), widget() end
    if template == "LargeMoneyInputBoxTemplate" then f.Icon = widget() end
    f.template = template
    return f
end
popups, UISpecialFrames, tinsert = {}, {}, table.insert
Standard.Radio = function(button) function button:SetChosen(on) self.chosen = on end return button end
C_Texture = { GetAtlasInfo = function(atlas)
    return { file = atlas, leftTexCoord = 0.1, rightTexCoord = 0.2, topTexCoord = 0.3, bottomTexCoord = 0.4 }
end }
Standard.Window = function() return widget() end
Standard.AddPopup = function(name) popups[#popups + 1] = name end
cvars = {}
function GetCVar(name) return cvars[name] end
function SetCVar(name, value) cvars[name] = tostring(value) end
AUCTION_DURATION_ONE, AUCTION_DURATION_TWO, AUCTION_DURATION_THREE = "2 Hours", "8 Hours", "24 Hours"
CONFIRM_AUCTION_POSTING_TEXT = "Post it at that?"
hidden = {}
function StaticPopup_Hide(which) hidden[#hidden + 1] = which end
Enum.ItemCommodityStatus = { Unknown = 0, Item = 1, Commodity = 2 }
C_AuctionHouse.GetItemCommodityStatus = function(at)
    local id = bags[at.bag][at.slot][1]
    return (id == 700 or id == 701) and 2 or 1
end
C_AuctionHouse.GetAvailablePostCount = function(at)
    local id, all = bags[at.bag][at.slot][1], 0
    for _, bag in pairs(bags) do
        for _, one in pairs(bag) do
            if one[1] == id then all = all + one[2] end
        end
    end
    return all
end
C_AuctionHouse.SupportsCopperValues = function() return true end
C_AuctionHouse.CalculateCommodityDeposit = function(_, duration, quantity) return duration * quantity end
C_AuctionHouse.CalculateItemDeposit = function(_, duration, quantity) return 72 * duration * quantity end
posts, asks = {}, false
C_AuctionHouse.PostCommodity = function(at, duration, quantity, price)
    posts[#posts + 1] = { "goods", at.bag, at.slot, duration, quantity, price }
    return asks
end
C_AuctionHouse.PostItem = function(at, duration, quantity, bid, price)
    posts[#posts + 1] = { "item", at.bag, at.slot, duration, quantity, price, bid }
    return asks
end
C_AuctionHouse.ConfirmPostItem = function(at, duration, quantity, _, price)
    posts[#posts + 1] = { "confirm", at.bag, at.slot, duration, quantity, price }
end
'''

lua = lua51.LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
lua.execute(STUBS)
lua.execute(MORE)
load = lua.eval("function(src, name, ns) assert(loadstring(src, name))('StandardAuction', ns) end")
ns = lua.table()
for name in ("Tab.lua", "Table.lua", "Vendor.lua", "Upgrades.lua", "Post.lua", "Bags.lua"):
    load((ROOT / "StandardAuction" / name).read_text(encoding="utf-8"), "@" + name, ns)

failed = []


def check(label, condition):
    print(("ok   " if condition else "FAIL ") + label)
    if not condition:
        failed.append(label)


def click(button):
    if button.enabled is not False:  # a greyed button takes no press
        button.scripts.OnClick(button)


def rows():
    box = g.scrollbox
    return [box.pool[n] for n in range(1, len(box.data) + 1)]


def table():
    """(price, what a vendor pays, profit, name, how many on sale) a line."""
    return [(row.price.text, row.vendor.text, row.profit.text, row.name.text, row.count.text) for row in rows()]


def names():
    return [row.name.text for row in rows()]


def says(words):
    return any(words in str(text.text or "") for text in g.strings.values())


g.fire("AUCTION_HOUSE_SHOW")
g.run()
tab, panel = g.named["StandardAuctionTab2"], g.named["StandardAuctionBagsPanel"]
check("a tab of its own beside the Upgrades one", tab is not None and panel is not None and not panel.shown)
click(tab)
check("one question prices all that can be auctioned, the same things once",
      len(g.searches) == 1 and sorted((key.itemID, key.itemLevel, key.itemSuffix) for key in g.searches[1].values())
      == [(700, 0, 0), (701, 0, 0), (800, 20, 0), (800, 25, 0), (802, 15, 84)]
      and says("Asking the auction house..."))
check("listed at once, with what a vendor pays; what is bound to you is not",
      sorted((row[3], row[1]) for row in table()) == [("Linen Cloth x3", "13c"), ("Rough Stone x7", "2c"),
                                                      ("Vest of Fire", "579c"), ("War Axe", "500c"),
                                                      ("War Axe", "500c")])

lua.execute("answer = { lot(700, 0, 8, 40), lot(701, 0, 13, 9), lot(800, 20, 900, 2) }")
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
asking = g.sellSearches[1]
check("gear with none of its ending is then asked about as the Sell tab asks: no level, no ending",
      len(g.sellSearches) == 1 and (asking.itemID, asking.itemLevel, asking.itemSuffix) == (802, 0, 0)
      and "|cff808080...|r" in [row[0] for row in table()] and says("Asking the auction house..."))
lua.execute("listings = { { 12, nil, 1 }, { 12, 600, 40 }, { 7, 900, 7 } }")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", asking)
red, green = "|cffff3030", "|cff40ff40"
check("price, vendor and profit after the cut: green to auction, red to vendor; any ending says similar",
      sorted(table(), key=str) == sorted([
          ("8c", "2c", green + "6c|r", "Rough Stone x7", 40), ("13c", "13c", red + "0c|r", "Linen Cloth x3", 9),
          ("900c", "500c", green + "355c|r", "War Axe", 2), ("900c", "500c", green + "355c|r", "War Axe", 2),
          ("600c", "579c", red + "-9c|r", "Vest of Fire", "48 similar")], key=str)
      and says("5 to sell. Profit is after the 5% cut."))
click(g.named["StandardAuctionBagProfit"])
check("sorted by profit, the loss first",
      names() == ["Vest of Fire", "Linen Cloth x3", "Rough Stone x7", "War Axe", "War Axe"])
g.side = None
g.fire("BAG_UPDATE_DELAYED")
g.run()
check("the goblins keep more", green + "265c|r" in [row[2] for row in table()] and says("after the 15% cut"))
g.side = "Horde"
click(g.named["StandardAuctionBagName"])
check("a press on a heading sorts by it",
      names() == ["Linen Cloth x3", "Rough Stone x7", "Vest of Fire", "War Axe", "War Axe"])

lua.execute("bags[0][3] = nil bags[0][4] = nil bags[1][3] = nil")
g.fire("BAG_UPDATE_DELAYED")
g.run()
check("what leaves the bags leaves the list, and nothing is asked",
      names() == ["Rough Stone x7", "War Axe", "War Axe"] and len(g.searches) == 1)

row = rows()[0]
row.scripts.OnEnter(row, False)
check("a line shows the game's own tooltip for the item in your bag", g.GameTooltip.item == 700)
check("up from the top stays", row.standardGo(row, 0, 1) is False and row.standardWord() == "Sell it")
def part(name):
    return g.named["StandardAuctionPost" + name]


def typed(name, words):
    field = part(name)
    field.text = words
    field.scripts.OnTextChanged(field, True)


def amounts():
    return tuple(part(name).text for name in ("Gold", "Silver", "Copper", "Count"))


def greyed(*names):
    return [name for name in names if not part(name).enabled]


def figures():
    """(deposit, total, profit)"""
    box = part("Box")
    return box.fee.text, box.all.text, box.gain.text


def hours():
    """Which of the three durations is drawn as chosen."""
    return [n for n in (1, 2, 3) if part(f"Duration{n}").chosen]


def last():
    return list(g.posts[len(g.posts)].values())


click(row)
box = part("Box")
check("a press opens the price box, at the price in the table, goods all together",
      box.shown and amounts() == ("0", "0", "8", "7") and says("Starts at the cheapest on sale.")
      and list(g.popups.values()) == ["StandardAuctionPostBox"])
check("the D-pad is on the price, and nothing is posted", g.rawequal(g.focused, part("SilverMore"))
      and len(g.posts) == 0)
check("the price is in the game's own coin boxes, stepped by the scroll bar's arrows",
      [part(name).template for name in ("Gold", "Silver", "Copper")] == ["LargeMoneyInputBoxTemplate"] * 3
      and [part(name).Icon.atlas for name in ("Gold", "Silver", "Copper")] == ["coin-gold", "coin-silver", "coin-copper"]
      and (part("SilverLess").Normal.atlas, part("SilverMore").Normal.atlas)
      == ("minimal-scrollbar-arrow-bottom", "minimal-scrollbar-arrow-top"))
check("the arrows on their side: a quarter turn clockwise, so they point left and right",
      list(part("SilverLess").Normal.coords.values()) == [0.1, 0.4, 0.2, 0.4, 0.1, 0.3, 0.2, 0.3])
STEPS = [coin + way for coin in ("Gold", "Silver", "Copper") for way in ("Less10", "Less", "More", "More10")]
check("what would go below nothing is greyed: with 8c, all but taking a copper",
      greyed(*STEPS) == ["GoldLess10", "GoldLess", "SilverLess10", "SilverLess", "CopperLess10"]
      and part("GoldLess").standardChoice and part("GoldLess").standardWord() is None)
check("with all seven to sell, how many goes no higher, and there is no ten to take off",
      greyed("CountLess10", "CountLess", "CountMore", "CountMore10") == ["CountLess10", "CountMore", "CountMore10"])
click(part("SilverMore"))
check("each coin has its own buttons; the deposit, the whole and the profit follow",
      amounts()[:3] == ("0", "1", "8") and figures() == ("7c", "756c", "|cff40ff40705c|r")
      and part("SilverLess").enabled and part("SilverLess10").enabled is False)
click(part("CopperLess10"))
check("less than none borrows from the next coin", amounts()[:3] == ("0", "0", "98")
      and greyed("SilverLess") == ["SilverLess"])
click(part("CountLess"))
typed("Gold", "1")
check("how many can be changed, and a coin can be typed", amounts() == ("1", "0", "98", "6")
      and greyed("GoldLess", "GoldLess10", "SilverLess") == ["GoldLess10"])
typed("Count", "400")
check("never more than you have", part("Count").text == "7")
click(part("CountLess"))
check("three durations, one of them chosen", hours() == [1]
      and part("Duration1").standardWord() is None and part("Duration2").standardWord() == "Choose")
click(part("Duration3"))
check("another chooses itself", g.cvars["auctionHouseDurationDropdown"] == "3" and hours() == [3]
      and figures()[0] == "18c")
click(part("Duration2"))
check("and is remembered as the Sell tab's is", g.cvars["auctionHouseDurationDropdown"] == "2"
      and part("Duration2").text == "8 Hours" and figures()[0] == "12c")
click(part("Create"))
check("Create posts goods as goods, with what the box shows", last() == ["goods", 0, 1, 2, 6, 10098]
      and says("Posting..."))
click(part("Create"))
check("and a second press posts nothing", len(g.posts) == 1)
g.fire("AUCTION_HOUSE_AUCTION_CREATED")
check("made, the box goes and the glow is back on the line", not box.shown and g.rawequal(g.focused, row))

click(rows()[1])
check("gear goes one at a time", amounts() == ("0", "9", "0", "1") and says("Starts at the cheapest on sale."))
COUNT = ("CountLess10", "CountLess", "CountMore", "CountMore10")
check("with more of it to sell, how many can go up by one, there not being ten more",
      greyed(*COUNT) == ["CountLess10", "CountLess", "CountMore10"]
      and part("Count").enabled and part("CountLess").standardChoice)
g.asks = True
click(part("Create"))
check("where the game wants the price confirmed, the button says so",
      last()[0] == "item" and last()[5] == 900 and part("Create").text == "Confirm" and says("Post it at that?"))
g.fire("AUCTION_HOUSE_POST_WARNING")
g.run()
check("the game's own question, which would confirm nothing, is put away",
      list(g.hidden.values()) == ["AUCTION_HOUSE_POST_WARNING"])
click(part("SilverMore"))
check("a changed price is asked about afresh", part("Create").text == "Create Auction")
click(part("Create"))
click(part("Create"))
check("the second press confirms it", last() == ["confirm", 0, 2, 2, 1, 1000] and says("Posting..."))
g.fire("AUCTION_HOUSE_SHOW_ERROR")
check("a refusal is said, and the box stays", box.shown and says("The auction house would not take it."))
typed("Silver", "0")
posts = len(g.posts)
click(part("Create"))
check("no price, no post", len(g.posts) == posts and says("Set a price."))
click(part("BoxButton2"))
check("Cancel puts it away", not box.shown)

lua.execute("spare, bags[1][2] = bags[1][2], nil")
click(rows()[1])
check("with only one, how many shows but nothing of it can be changed, and the glow passes by",
      part("Count").text == "1" and part("Count").enabled is False and greyed(*COUNT) == list(COUNT)
      and not part("CountLess").standardChoice and part("Count").shown)
click(part("BoxButton2"))
lua.execute("bags[1][2] = spare")

click(row)
click(part("SellTab"))
check("Sell tab hands it to the game's own, the D-pad on its button",
      not box.shown and (g.posted[1].bag, g.posted[1].slot) == (0, 1)
      and g.rawequal(g.focused, g.AuctionHouseFrame.CommoditiesSellFrame.PostButton))
click(row)
lua.execute("kept, bags[0][1] = bags[0][1], { 701, 1 }")
g.fire("BAG_UPDATE_DELAYED")
check("an item that has moved from its place closes the box", not box.shown)
lua.execute("bags[0][1] = kept")
g.run()
click(row)
panel.Hide(panel)
check("leaving the tab closes it", not box.shown)
panel.Show(panel)
g.run()

lua.execute("answer = {}")
click(g.named["StandardAuctionBagRefresh"])
g.expire()
check("a question with no answer is said so", says("No answer from the auction house: refresh to ask again."))
click(g.named["StandardAuctionBagRefresh"])
g.fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
g.fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
check("one the game drops is asked again", len(g.searches) == 4)
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("and what nobody sells says so", all(row[0] == "|cff808080None on sale|r" for row in table()))

lua.execute("bags[1][3] = { 802, 1, 15, 84 } answer = {} listings = { { 84, 700, 2 }, { 12, 600, 5 } }")
g.fire("BAG_UPDATE_DELAYED")
g.run()
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", g.sellSearches[len(g.sellSearches)])
vest = [row for row in table() if row[3] == "Vest of Fire"][0]
check("your own ending, found among them, is the price", (vest[0], vest[4]) == ("700c", 2))

print("\n%d failed" % len(failed) if failed else "\nok")
sys.exit(1 if failed else 0)
