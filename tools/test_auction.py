"""StandardAuction: the Upgrades tab's search, what it counts as better, and buying.

Run from the project folder:  python tools/test_auction.py
"""
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent

STUBS = r'''
local function noop() end
strings = {}
function says(line)
    for _, text in ipairs(strings) do
        if text.text == line then return true end
    end
    return false
end
-- A frame, texture or piece of text: what matters is kept, every other method does nothing.
function widget()
    local w = { shown = true, scripts = {}, events = {} }
    function w:SetText(v) self.text = v end
    local function colored(_, _, _, _, alpha) assert(alpha == nil or type(alpha) == "number", "bad color") end
    w.SetTextColor, w.SetVertexColor = colored, colored
    function w:SetPoint(_, to) assert(to ~= self, "Cannot anchor to itself") end
    function w:SetShown(v) if v then self:Show() else self:Hide() end end
    function w:Show()
        local was = self.shown
        self.shown = true
        if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function w:Hide() self.shown = false end
    function w:IsShown() return self.shown end
    function w:IsVisible() return self.shown end
    function w:SetScript(n, fn) self.scripts[n] = fn end
    function w:GetScript(n) return self.scripts[n] end
    function w:SetChecked(v) self.checked = v end
    function w:GetChecked() return self.checked end
    function w:RegisterEvent(e) self.events[e] = true end
    function w:CreateTexture() return widget() end
    function w:CreateFontString()
        local text = widget()
        strings[#strings + 1] = text
        return text
    end
    function w:GetFrameLevel() return 1 end
    function w:GetWidth() return 292 end
    function w:GetVerticalScroll() return 0 end
    function w:GetVerticalScrollRange() return 0 end
    return setmetatable(w, { __index = function(_, k)
        if type(k) == "string" and k:match("^%u") then return noop end
    end })
end
frames, named, later, slow = {}, {}, {}, {}
-- As the game's tab template does (parentArray="Tabs"): each new tab adds itself to its parent's list.
function CreateFrame(kind, name, parent, template)
    local f = widget()
    f.name = name
    if template == "AuctionHouseFrameDisplayModeTabTemplate" then
        local tabs = rawget(parent, "Tabs") or {}
        parent.Tabs = tabs
        tabs[#tabs + 1] = f
    end
    frames[#frames + 1] = f
    if name then named[name] = f end
    if template == "InsetFrameTemplate" then f.Bg = widget() end
    if template == "WowScrollBoxList" then listBox(f) end
    if template == "WowStyle1FilterDropdownTemplate" then dropDown(f) end
    return f
end
function dropDown(box)
    box.open, box.hooks = false, {}
    function box:SetupMenu(generator) self.generator = generator end
    function box:SetIsDefaultCallback(fn) self.isDefault = fn end
    function box:SetDefaultCallback(fn) self.reset = fn end
    function box:ValidateResetState() self.changed = not self.isDefault() end
    function box:HookScript(name, fn) self.hooks[name] = fn end
    function box:SetMenuOpen(open) self.open = open end
    function box:IsMenuOpen() return self.open end
    function box:IsMouseOver() return true end
end
-- What the menu offers: each tick's word, whether it is ticked, and ticking it.
function menu(box)
    local ticks = {}
    box.generator(box, {
        CreateDivider = function() end,
        CreateCheckbox = function(_, text, isSelected, setSelected)
            ticks[text] = { on = isSelected, press = setSelected }
        end,
    })
    return ticks
end
-- The game's scrolling list: a button for each thing in it, used again as the list changes.
function listBox(box)
    box.pool, box.data = {}, {}
    function box:SetDataProvider(data)
        self.data = data
        for i, element in ipairs(data) do
            self.pool[i] = self.pool[i] or CreateFrame("Button")
            self.view.init(self.pool[i], element)
            self.pool[i]:Show()
        end
        for i = #data + 1, #self.pool do self.pool[i]:Hide() end
    end
    function box:GetFrames()
        local out = {}
        for i = 1, #self.data do out[i] = self.pool[i] end
        return out
    end
    function box:ForEachFrame(fn) for _, button in ipairs(self:GetFrames()) do fn(button) end end
    function box:ScrollToBegin() end
    function box:ScrollToElementDataByPredicate() end
    scrollbox = box
end
function CreateScrollBoxListLinearView()
    local view = {}
    function view:SetElementExtent() end
    function view:SetPadding() end
    function view:SetElementInitializer(_, init) self.init = init end
    return view
end
ScrollUtil = { InitScrollBoxListWithScrollBar = function(box, _, view) box.view = view end }
ScrollBoxConstants = { RetainScrollPosition = true }
function CreateDataProvider(list) return list end
function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
end
function run() local now = later later = {} for _, fn in ipairs(now) do fn() end end
function expire() local now = slow slow = {} for _, fn in ipairs(now) do fn() end end -- the long waits
C_Timer = { After = function(wait, fn)
    local to = wait < 1 and later or slow
    to[#to + 1] = fn
end }
function hooksecurefunc(object, name, fn)
    local was = object[name]
    object[name] = function(...) was(...) fn(...) end
end
GameTooltip = widget()
function GameTooltip:SetOwner() tooltips = (tooltips or 0) + 1 end

Standard = {
    Glow = function() return widget() end,
    SetTabs = function(window, list, selected) turned = { window = window, list = list, selected = selected } end,
    FocusOn = function(button) focused = button end,
    IsFocused = function(button) return focused == button end,
}
function GameTooltip_ShowCompareItem() compared = (compared or 0) + 1 end
function PanelTemplates_TabResize() end
function PanelTemplates_DeselectTab() end
function PanelTemplates_SelectTab() end
function PanelTemplates_GetSelectedTab() return 1 end
AuctionHouseFrame = widget()
AuctionHouseFrame.Tabs = { widget(), widget(), widget() }
function AuctionHouseFrame:SetDisplayMode(mode) self.displayMode = mode end

Enum = {
    ItemClass = { Container = 1, Weapon = 2, Armor = 4 },
    ItemWeaponSubclass = { Axe1H = 0, Axe2H = 1, Bows = 2, Guns = 3, Mace1H = 4, Mace2H = 5, Polearm = 6,
        Sword1H = 7, Sword2H = 8, Staff = 10, Unarmed = 13, Generic = 14, Dagger = 15, Thrown = 16,
        Crossbow = 18, Wand = 19 },
    ItemArmorSubclass = { Generic = 0, Cloth = 1, Leather = 2, Mail = 3, Plate = 4, Shield = 6,
        Libram = 7, Idol = 8, Totem = 9 },
    InventoryType = { IndexNeckType = 2, IndexFingerType = 11, IndexTrinketType = 12,
        IndexCloakType = 16, IndexHoldableType = 23 },
    AuctionHouseFilter = { UsableOnly = 2, PoorQuality = 6, CommonQuality = 7, UncommonQuality = 8,
        RareQuality = 9, EpicQuality = 10, LegendaryQuality = 11 },
    AuctionHouseSortOrder = { Price = 0, Buyout = 4 },
}
ITEM_MOD_STAMINA_SHORT, RESISTANCE0_NAME, HEADSLOT = "Stamina", "Armor", "Head"
ITEM_MOD_SPIRIT_SHORT = "Spirit"
ITEM_MOD_STRENGTH_SHORT, RESISTANCE2_NAME, CONTAINER_SLOTS = "Strength", "Fire Resistance", "%d Slot %s"
bags = { [0] = { 16, 0 }, { 8, 0 }, { 6, 0 }, { 14, 1 }, { 10, 0 } } -- size and family; the third is a quiver
bagged, unusable, levels = {}, {}, {} -- what is in the backpack by slot; ids you cannot use; needed levels
C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag][1] end,
    GetContainerItemID = function(bag, slot) return bag == 0 and bagged[slot] or nil end,
    GetContainerItemLink = function(bag, slot) return "item:" .. bagged[slot] end,
    GetContainerNumFreeSlots = function(bag) return 0, bags[bag][2] end,
    ContainerIDToInventoryID = function(bag) return 30 + bag end,
}
level, class = 20, "HUNTER"
function UnitLevel() return level end
function UnitClass() return class, class end
function CanDualWield() return true end
money = 1000
function GetMoney() return money end
function GetMoneyString(n) return n .. "c" end

local IDS = { HeadSlot = 1, NeckSlot = 2, ShoulderSlot = 3, ShirtSlot = 4, ChestSlot = 5, WaistSlot = 6,
    LegsSlot = 7, FeetSlot = 8, WristSlot = 9, HandsSlot = 10, Finger0Slot = 11, Finger1Slot = 12,
    Trinket0Slot = 13, Trinket1Slot = 14, BackSlot = 15, MainHandSlot = 16, SecondaryHandSlot = 17,
    RangedSlot = 18, TabardSlot = 19 }
function GetInventorySlotInfo(name) return IDS[name], "empty" .. name end

items, wornIds = {}, {} -- id -> { kind, stats }; slot -> id
local function idOf(link) return type(link) == "number" and link or tonumber(link:match("item:(%d+)")) end
function GetInventoryItemID(_, slot) return wornIds[slot] end
function GetInventoryItemLink(_, slot) return wornIds[slot] and "item:" .. wornIds[slot] or nil end
function GetInventoryItemTexture(_, slot) return wornIds[slot] and "icon" .. wornIds[slot] or nil end
function GetInventoryItemQuality(_, slot) return wornIds[slot] and 2 or nil end
C_Item = {
    IsItemDataCachedByID = function(id) return not items[id].unknown end,
    RequestLoadItemDataByID = function() end,
    GetItemStats = function(link)
        local out = {}
        for key, value in pairs(items[idOf(link)].stats or {}) do out[key] = value end
        -- the ending "of Spirit": the game reads it from the link's bonus
        if type(link) == "string" and link:find(":1:12730", 1, true) then out.ITEM_MOD_SPIRIT_SHORT = 4 end
        return out
    end,
    GetItemInfoInstant = function(link)
        local id = idOf(link)
        return id, "", "", items[id].kind, "icon" .. id, items[id].class
    end,
    GetItemInfo = function(link)
        local id = idOf(link)
        return "Item " .. id, link, 2, items[id].level or 10, items[id].needs or 0
    end,
    GetItemQualityColor = function() return 0, 1, 0, "ff00ff00" end, -- a fourth: the color as text
    GetDetailedItemLevelInfo = function(link) return items[idOf(link)].ilvl end,
}
C_TooltipInfo = { GetItemKey = function(id, _, suffix)
    local lines = { { leftText = "Item " .. id } }
    if items[id].size then
        lines[2] = { leftText = items[id].size .. " Slot Bag" }
    end
    return { hyperlink = "item:" .. id .. "::::::" .. suffix, lines = lines }
end }

ready, full = true, true
queries, pages, looked, bids = {}, 0, {}, {}
results, others, forSale = {}, {}, {}
C_PlayerInfo = { CanUseItem = function(id) return not unusable[id] end }
C_AuctionHouse = {
    GetItemKeyRequiredLevel = function(key) return levels[key.itemID] or 0 end,
    IsThrottledMessageSystemReady = function() return ready end,
    SendBrowseQuery = function(q) queries[#queries + 1] = q end,
    RequestMoreBrowseResults = function() pages = pages + 1 end,
    HasFullBrowseResults = function() return full end,
    GetBrowseResults = function()
        local out = {}
        local from = queries[#queries].itemClassFilters[1].classID == 2 and results or others
        for i, r in ipairs(from) do
            out[i] = { itemKey = r.itemKey, minPrice = r.minPrice }
        end
        return out
    end,
    GetItemKeyInfo = function(key)
        local ending = (key.itemSuffix or 0) ~= 0 and " of Spirit" or ""
        return { itemName = "Item " .. key.itemID .. ending, quality = 2 }
    end,
    SendSearchQuery = function(key) looked[#looked + 1] = key.itemID end,
    GetNumItemSearchResults = function() return #forSale end,
    GetItemSearchResultInfo = function(_, i) return forSale[i] end,
    PlaceBid = function(id, amount) bids[#bids + 1] = { id, amount } end,
}
'''

lua = lua51.LuaRuntime(unpack_returned_tuples=True)
g = lua.globals()
lua.execute(STUBS)
load = lua.eval("function(src, name, ns) assert(loadstring(src, name))('StandardAuction', ns) end")
ns = lua.table()
for name in ("Tab.lua", "Table.lua", "Upgrades.lua"):
    load((ROOT / "StandardAuction" / name).read_text(encoding="utf-8"), "@" + name, ns)

failed = []


def check(label, condition):
    print(("ok   " if condition else "FAIL ") + label)
    if not condition:
        failed.append(label)


def click(button):
    button.scripts.OnClick(button)


def row(n):
    return g.scrollbox.pool[n]


def shown():
    """The item numbers in the list, from the top."""
    out, n = [], 1
    while row(n) is not None and row(n).shown:
        out.append(row(n).result.itemKey.itemID)
        n += 1
    return out


lua.execute("""
local function item(id, kind, stats) items[id] = { kind = kind, stats = stats } end
item(1, "INVTYPE_HEAD", { ITEM_MOD_STAMINA_SHORT = 1, RESISTANCE0_NAME = 30 })
item(2, "INVTYPE_WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 10 })
item(100, "INVTYPE_HEAD", { ITEM_MOD_STAMINA_SHORT = 2, RESISTANCE0_NAME = 40 })
item(101, "INVTYPE_HEAD", { RESISTANCE0_NAME = 99 })
item(102, "INVTYPE_HEAD", { ITEM_MOD_STAMINA_SHORT = 5 })
item(103, "INVTYPE_HEAD", { ITEM_MOD_STAMINA_SHORT = 1, RESISTANCE0_NAME = 31 })
item(200, "INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 15 })
item(201, "INVTYPE_WEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 12 })
item(300, "INVTYPE_2HWEAPON", { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 14 })
wornIds[1], wornIds[16] = 1, 2
local function sale(id, price) return { itemKey = { itemID = id, itemLevel = 20, itemSuffix = 0 }, minPrice = price } end
results = { sale(101, 100), sale(103, 200), sale(100, 500), sale(200, 600), sale(201, 700), sale(102, 100000) }
item(500, "INVTYPE_BAG") items[500].size = 10
item(501, "INVTYPE_BAG") items[501].size = 6
others = { sale(500, 50), sale(501, 60) }
item(502, "INVTYPE_BAG") wornIds[32] = 502 -- your six-slot bag, in the second place
""")

g.fire("AUCTION_HOUSE_SHOW")
g.run()
lua.execute("StandardAuctionDB = { need = {} }")  # no box ticked, until the checks of the boxes
tab, panel = g.named["StandardAuctionTab"], g.named["StandardAuctionUpgrades"]
check("the tab is made as the auction window opens, and its panel waits hidden",
      tab is not None and panel is not None and not panel.shown and len(g.queries) == 0)
check("our tab stays out of the game's own list, which would taint the bags", len(g.AuctionHouseFrame.Tabs) == 3)
check("the shoulders know of four tabs", len(g.turned.list) == 4 and g.turned.selected() == 1)

click(tab)
query = g.queries[1]
kinds = [(f.classID, f.subClassID) for f in query.itemClassFilters.values()]
check("opening the tab searches once", len(g.queries) == 1 and panel.shown and g.turned.selected() == 4)
check("for every kind of weapon by name, bows and guns among them",
      (2, 2) in kinds and (2, 3) in kinds and (2, None) not in kinds)
check("and a low hunter's leather, not mail or cloth armor",
      (4, 2) in kinds and (4, 3) not in kinds and kinds.count((4, 1)) == 1)
check("from ten levels under to yours, cheapest first",
      (query.minLevel, query.maxLevel, query.sorts[1].sortOrder) == (10, 20, 0))
check("the D-pad is put on the gear", g.focused is not None and g.focused.slot == 1)

g.full = False
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
check("a further page is asked for once", g.pages == 1 and shown() == [])
g.full = True
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", lua.table())
second = g.queries[2]
kinds = [(f.classID, f.subClassID, f.inventoryType) for f in second.itemClassFilters.values()]
check("then for rings and bags, which ask no level", len(g.queries) == 2 and second.minLevel is None
      and second.maxLevel == 20 and (4, 0, 11) in kinds and (1, 0, None) in kinds and shown() == [])
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")

# 101: more armor but fewer stats; 103: as many stats and more armor.
check("anything that gains something is listed, cheapest first", shown() == [101, 103, 100, 102])
check("with what would change, in green, armor first",
      row(3).stats.text == "|cff40ff40+10 Armor|r, |cff40ff40+1 Stamina|r")
check("and losses in red, both dimmer on what cannot be paid for",
      row(4).stats.text == "|cff9a3333-30 Armor|r, |cff2a8a2a+4 Stamina|r")
check("what you cannot pay for is red and offers nothing",
      row(4).price.text.startswith("|cffff3030") and row(4).standardWord() is None)
click(row(4))
check("and pressing it asks nothing", len(g.looked) == 0)

click(row(3))
check("the first press only asks the price", list(g.looked.values()) == [100] and len(g.bids) == 0
      and row(3).price.text == "Looking...")
lua.execute("""forSale = { { auctionID = 7 }, { auctionID = 8, buyoutAmount = 1, containsOwnerItem = true },
    { auctionID = 9, buyoutAmount = 520 } }""")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", row(3).result.itemKey)
check("bids and your own are passed over", "Again to buy:|r 520c" in row(3).price.text
      and row(3).standardWord() == "Buy")
click(row(3))
click(row(3))
check("the second press buys it, once", len(g.bids) == 1 and (g.bids[1][1], g.bids[1][2]) == (9, 520))
g.fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 9)
check("and it leaves the list", shown() == [101, 103, 102])

click(row(2))
row(3).scripts.OnEnter(row(3))
g.fire("ITEM_SEARCH_RESULTS_UPDATED", row(2).result.itemKey)
click(row(2))
check("going on to another row forgets the first press", len(g.bids) == 1 and list(g.looked.values())[-1] == 103)

check("left of the list goes back to the slot", row(1).standardGo(row(1), -1, 0).slot == 1)
check("up from the top row stays", row(1).standardGo(row(1), 0, 1) is False
      and row(2).standardGo(row(2), 0, 1) is None)

def place(name):
    button = g.named["StandardAuction" + name]
    button.scripts.OnEnter(button, False)
    return button


def redraw():
    g.fire("BAG_UPDATE_DELAYED")
    g.run()


check("a hunter gets the weapons a hunter takes, and no shield",
      all(g.named["StandardAuction" + n] is not None for n in ("TwoHand", "MainHand", "OffHand", "Ranged", "Bags"))
      and g.named["StandardAuctionShield"] is None)
main = g.named["StandardAuctionMainHand"]
main.scripts.OnEnter(main, True)
check("a mouse passing over a slot changes nothing", shown() == [101, 103, 102])
main.scripts.OnEnter(main, False)
check("the main hand lists one-handers only, with no new search", shown() == [201] and len(g.queries) == 2)
row(1).scripts.OnEnter(row(1))
check("and neither a square nor a line raises a tooltip", not g.tooltips)
g.focused = head = g.named["StandardAuctionHeadSlot"]
click(main)
check("a mouse click on a slot brings the D-pad's glow to it", g.rawequal(g.focused, main))
click(main)
check("A on the slot with the glow goes to its list", g.focused.result.itemKey.itemID == 201)
again_button, word = main.standardX()
check("X on the gear or the list searches again", word == "Refresh"
      and g.rawequal(again_button, g.named["StandardAuctionRefresh"])
      and g.rawequal(row(1).standardX()[0], again_button))
check("a trigger is for sorting and hiding, from the gear and the list alike",
      (main.standardTrigger, row(1).standardTrigger) == ("Sort and filter", "Sort and filter"))

place("TwoHand")
check("two-handers have their own place, everything in it when you own none",
      shown() == [200] and g.says("No two-hander"))
lua.execute("bagged[1] = 300")
redraw()
check("a two-hander in your bags is what they are set against",
      shown() == [200] and row(1).stats.text == "|cff40ff40+1.0 DPS|r" and g.says("In your bags") and g.says("14.0 DPS"))
lua.execute("unusable[300] = true")
redraw()
check("one you cannot use does not count", row(1).stats.text == "|cff40ff40+15.0 DPS|r")
lua.execute("unusable[300] = nil items[300].needs = 30")
redraw()
check("nor one above your level", row(1).stats.text == "|cff40ff40+15.0 DPS|r")
lua.execute("items[300].needs = 0 wornIds[16] = 300 bagged[1] = 2")
redraw()
place("MainHand")
check("holding a two-hander, the main hand is set against the one-hander you carry",
      shown() == [201] and row(1).stats.text == "|cff40ff40+2.0 DPS|r" and g.says("In your bags") and g.says("10.0 DPS"))
place("OffHand")
check("and a one-hander is offered for the off hand too", shown() == [201])
lua.execute("wornIds[16] = 2 bagged[1] = nil")

head = g.named["StandardAuctionHeadSlot"]
head.scripts.OnEnter(head, False)
g.money = 50
g.fire("PLAYER_MONEY")
g.run()
check("with less money the rows grey", row(1).price.text.startswith("|cffff3030"))

g.ready = False
again = g.named["StandardAuctionRefresh"]
click(again)
check("a search the game is too busy for is held", len(g.queries) == 2 and shown() == [])
g.ready = True
g.fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
check("and sent when it is not", len(g.queries) == 3)

lua.execute("AuctionHouseFrame:SetDisplayMode({ 'BrowseResultsFrame' })")
check("a tab of the game's takes ours away", not panel.shown)

g.fire("AUCTION_HOUSE_CLOSED")
click(tab)
check("the next visit searches again", len(g.queries) == 4)

lua.execute("items[400] = { kind = 'INVTYPE_BODY' } wornIds[4] = 400")
shirt = g.named["StandardAuctionShirtSlot"]
shirt.scripts.OnEnter(shirt, False)
g.full = True
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("a slot worn with something that gives nothing is not left reading",
      g.says("Nothing better is on sale.") and not g.says("Reading the items..."))

g.money = 100000
g.fire("PLAYER_MONEY")
g.run()

bag_slot = g.named["StandardAuctionBags"]
bag_slot.scripts.OnEnter(bag_slot, False)
check("the bag place lists bags bigger than your smallest, the quiver not counted",
      shown() == [500] and row(1).stats.text == "|cff40ff40+4 slots|r" and g.says("6 slots"))
lua.execute("bags[4] = { 0, 0 }")
g.fire("PLAYER_MONEY")
g.run()
check("any bag beats an empty place", shown() == [500, 501] and g.says("Empty bag slot"))
lua.execute("bags[4] = { 10, 0 }")

lua.execute("""
items[600] = { kind = "INVTYPE_HEAD", stats = { RESISTANCE2_NAME = 5, ITEM_MOD_FIRE_RESISTANCE_SHORT = 5,
    ITEM_MOD_STAMINA_SHORT = 3, ITEM_MOD_STRENGTH_SHORT = 1, RESISTANCE0_NAME = 19 } }
results = { { itemKey = { itemID = 600, itemLevel = 20, itemSuffix = 0 }, minPrice = 5 } }
""")
click(again)
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
head.scripts.OnEnter(head, False)
check("one resistance is written once, after armor, stats in the game's order",
      row(1).stats.text == "|cffff3030-11 Armor|r, |cff40ff40+1 Strength|r, |cff40ff40+2 Stamina|r, "
      "|cff40ff40+5 Fire Resistance|r")
# Only what gains something is listed, however high its level; and the buttons sort.
lua.execute("""
results = {}
local function sale(id, price) results[#results + 1] =
    { itemKey = { itemID = id, itemLevel = 20, itemSuffix = 0 }, minPrice = price } end
items[104] = { kind = "INVTYPE_HEAD", stats = { RESISTANCE0_NAME = 1 }, needs = 30 }
items[105] = { kind = "INVTYPE_HEAD", stats = { ITEM_MOD_SPIRIT_SHORT = 2 }, needs = 15 }
items[1].needs, items[103].needs, items[100].needs = 7, 12, 18
sale(105, 100) sale(103, 200) sale(100, 500) sale(104, 900) sale(201, 1000)
""")


def search():
    click(again)
    g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    g.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")


search()
head.scripts.OnEnter(head, False)
price, needs = (g.named["StandardAuctionSort" + n] for n in ("Price", "Level"))
check("a higher level with nothing gained is not an upgrade", shown() == [105, 103, 100])
check("each says the level it needs and nothing of item level",
      (row(1).level.text, row(2).level.text) == ("level 15", "level 12") and g.says("3 to choose from")
      and not any("ilvl" in (text.text or "") for text in g.strings.values()))
check("yours at the top says it in the same place", g.says("level 7") and g.says("30 Armor, +1 Stamina"))
click(needs)
check("the level needed sorts from the highest", shown() == [100, 105, 103])
click(needs)
check("and again turns it round", shown() == [103, 105, 100] and g.StandardAuctionDB.sortDown is False)
click(price)
check("price from the cheapest", shown() == [105, 103, 100])
click(price)
check("or the dearest", shown() == [100, 103, 105] and g.StandardAuctionDB.sortBy == "price")
click(price)

drop_box = g.named["StandardAuctionFilter"]
lua.execute("StandardAuctionDB.need = nil")
other = g.named["StandardAuctionNeckSlot"]  # the ticks are read as a slot is come to
other.scripts.OnEnter(other, False)
head.scripts.OnEnter(head, False)
check("a class starts with its own box ticked: a hunter's is Agility",
      g.named["StandardAuctionNeedAgi"].checked is True and g.named["StandardAuctionNeedSta"].checked is False
      and shown() == [])
agility = g.named["StandardAuctionNeedAgi"]
agility.checked = False
click(agility)
check("once unticked it stays unticked", g.StandardAuctionDB.need.agi is None and shown() == [105, 103, 100])

# The boxes under the character require an attribute, of armor; "Filter" has them all.
stamina, spirit = g.named["StandardAuctionNeedSta"], g.named["StandardAuctionNeedSpi"]
drop = g.named["StandardAuctionFilter"]


def tick(box, on):
    box.checked = on  # the game ticks the box before it says it was pressed
    click(box)


tick(stamina, True)
check("a ticked box under the character requires it, whatever else there is",
      shown() == [103, 100] and g.StandardAuctionDB.need.sta is True)
check("and Filter has it ticked too", g.menu(drop)["Stamina"].on() is True and not drop.changed)
tick(spirit, True)
check("two ticks require both", shown() == [] and g.says("Nothing better has what you ask for."))
tick(spirit, False)
g.menu(drop)["Stamina"].press()
g.menu(drop)["Spirit"].press()
check("Filter changes it for this slot only, the boxes left alone",
      shown() == [105] and g.StandardAuctionDB.need.sta is True and not g.StandardAuctionDB.need.spi
      and stamina.checked is True and drop.changed)
neck = g.named["StandardAuctionNeckSlot"]
neck.scripts.OnEnter(neck, False)
head.scripts.OnEnter(head, False)
check("and going to another slot puts the five back", shown() == [103, 100] and not drop.changed)
g.menu(drop)["Armor"].press()
neck.scripts.OnEnter(neck, False)
head.scripts.OnEnter(head, False)
check("the others stay from slot to slot", g.menu(drop)["Armor"].on() is True)
drop.reset()
check("the red X puts it all back", g.menu(drop)["Armor"].on() is False and shown() == [103, 100])
one = g.named["StandardAuctionMainHand"]
one.scripts.OnEnter(one, False)
check("weapons take no notice of the boxes", stamina.checked is True and shown() == [201]
      and g.menu(drop)["Stamina"].on() is False)
g.menu(drop)["Stamina"].press()
check("unless ticked in Filter", shown() == [] and g.menu(drop)["Stamina"].on() is True)
head.scripts.OnEnter(head, False)
tick(stamina, False)
check("unticked, everything is back", shown() == [105, 103, 100])
drop.hooks.OnClick(drop)
check("a press of the controller opens Filter", drop.open is True)
drop.hooks.OnClick(drop)
drop.open = True  # the mouse coming down opens it, the game's own doing
drop.hooks.OnMouseDown(drop)
drop.hooks.OnMouseUp(drop)
drop.hooks.OnClick(drop)
check("and a click of the mouse does not shut it again", drop.open is True)
drop.open = False

hide = g.named["StandardAuctionHide"]


def toggle(on):
    hide.checked = on  # the game ticks the box before it says it was pressed
    click(hide)


g.money = 500
g.fire("PLAYER_MONEY")
g.run()
g.money = 300
g.fire("PLAYER_MONEY")
g.run()
toggle(True)
check("what cannot be paid for can be hidden, and that is remembered",
      shown() == [105, 103] and g.StandardAuctionDB.hide is True and g.says("2 to choose from"))
toggle(False)
check("and brought back", shown() == [105, 103, 100])
g.money = 100000
g.fire("PLAYER_MONEY")
g.run()

# "of Spirit": a line of the search does not say what it gives. A search of that one item does, which is
# what happens for an ending the table lacks (99999 here).
lua.execute("""
items[600].stats = { RESISTANCE0_NAME = 39 }
items[600].needs = 0
items[601] = { kind = "INVTYPE_HEAD", stats = { RESISTANCE0_NAME = 19 } }
function odd(id, price)
    return { itemKey = { itemID = id, itemLevel = 20, itemSuffix = 99999 }, minPrice = price }
end
results = { odd(600, 5), odd(601, 9) }
looked = {}
forSale = { { auctionID = 3, buyoutAmount = 5,
    itemLink = "|cff1eff00|Hitem:600::::::::20::::1:12730|h[Item 600 of Spirit]|h|r" } }
""")
search()
check("an of-the item in the list is looked up by itself, unpressed, one at a time",
      list(g.looked.values()) == [600] and shown() == [600] and "stats not in yet" in row(1).stats.text
      and g.says('1 to choose from, 2 "of the" items still to check...'))
first = row(1).result
g.fire("ITEM_SEARCH_RESULTS_UPDATED", first.itemKey)
check("its stats come onto the line, and the next is asked for",
      "+4 Spirit" in row(1).stats.text and "not in yet" not in row(1).stats.text
      and list(g.looked.values()) == [600, 601]
      and g.says('1 to choose from, 1 "of the" item still to check...'))
g.focused = row(1)
lua.execute("""forSale = { { auctionID = 4, buyoutAmount = 9,
    itemLink = "|cff1eff00|Hitem:601::::::::20::::1:12730|h[Item 601 of Spirit]|h|r" } }""")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=601, itemLevel=20, itemSuffix=99999))
check("one better for its ending alone then joins the list, and nothing more is asked",
      shown() == [600, 601] and len(g.looked) == 2 and g.says("2 to choose from"))
check("nothing of it is saved", sorted(g.StandardAuctionDB.keys()) == ["hide", "need", "sortBy", "sortDown"])

# A line that comes in above the one the glow is on takes the glow's item down with it.
lua.execute("""results = { odd(601, 5), odd(600, 9) } looked = {}
items[601].stats = { RESISTANCE0_NAME = 19 }""")
search()
check("the first of them is asked for", list(g.looked.values()) == [600])
lua.execute("""forSale = { { auctionID = 3, buyoutAmount = 9,
    itemLink = "|cff1eff00|Hitem:600::::::::20::::1:12730|h[Item 600 of Spirit]|h|r" } }""")
g.focused = row(1)
g.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=600, itemLevel=20, itemSuffix=99999))
lua.execute("""forSale = { { auctionID = 4, buyoutAmount = 5,
    itemLink = "|cff1eff00|Hitem:601::::::::20::::1:12730|h[Item 601 of Spirit]|h|r" } }""")
g.fire("ITEM_SEARCH_RESULTS_UPDATED", lua.table(itemID=601, itemLevel=20, itemSuffix=99999))
check("the glow goes with its item", shown() == [601, 600] and g.focused.result.itemKey.itemID == 600)

# No answer is waited for only so long, and only tried twice.
lua.execute("results = { odd(601, 5) } looked = {}")
search()
g.expire()
g.expire()
check("an item with no answer is asked twice, then let be",
      list(g.looked.values()) == [601, 601] and "still to check" not in " ".join(
          text.text or "" for text in g.strings.values()))

# An ending in the table: the link is made here, and the auction house is asked nothing.
lua.execute("""
function ending(id, price, suffix)
    return { itemKey = { itemID = id, itemLevel = 20, itemSuffix = suffix }, minPrice = price }
end
results = { ending(600, 5, 14310), ending(601, 9, 14310) } looked = {}""")
search()
check("an ending in the table gives its stats at once, with nothing asked",
      shown() == [600, 601] and "+4 Spirit" in row(1).stats.text and "not in yet" not in row(1).stats.text
      and len(g.looked) == 0 and row(1).result.standardReal == "item:600::::::::::::1:12730")
lua.execute("items[601].ilvl = 25 results = { ending(601, 9, 14310) } looked = {}")
search()
check("one listed at another level than the link comes to is looked up instead",
      list(g.looked.values()) == [601])
lua.execute("""items[601].ilvl = 20
items[602] = { kind = "INVTYPE_2HWEAPON", class = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 } }
items[603] = { kind = "INVTYPE_WEAPON", class = 2, stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 40 } }
results = { ending(600, 5, 14315), ending(601, 9, 14310), ending(602, 11, 14315), ending(603, 12, 14315) }""")
search()
made = {}
for slot in ("HeadSlot", "TwoHand", "MainHand"):
    place(slot)
    for n in range(1, len(shown()) + 1):
        made[shown()[n - 1]] = row(n).result.standardReal
check("a caster ending adds its own number to armor, a two-hander and a one-hander",
      made.get(602) == "item:602::::::::::::1:12919" and made.get(603) == "item:603::::::::::::1:12920")

print("\n%d failed" % len(failed) if failed else "\nok")
sys.exit(1 if failed else 0)
