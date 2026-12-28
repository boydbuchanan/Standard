"""Runs StandardBags/Bags.lua in Lua 5.1 against a made-up bag window.

Run from the project folder:  python tools/test_bags.py
It cannot detect taint; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
source = (root / "StandardBags" / "Bags.lua").read_text(encoding="utf-8")

STUBS = r"""
named, hooks, printed, cvars = {}, {}, {}, { combinedBags = false }
function print(text) printed[#printed + 1] = text end
local nothing = function() end
function frame(name)
    local f = { name = name, shown = true, scripts = {}, alpha = 1, mouse = true, points = {}, width = 0, height = 0 }
    setmetatable(f, { __index = function(_, key)
        if type(key) == "string" and key:find("^%u") then return nothing end
    end })
    function f:SetScript(what, fn) self.scripts[what] = fn end
    function f:HookScript(what, fn)
        local old = self.scripts[what]
        self.scripts[what] = function(...) if old then old(...) end fn(...) end
    end
    function f:SetShown(on) on = on and true or false
        if self.shown ~= on then
            self.shown = on
            local fn = self.scripts[on and "OnShow" or "OnHide"]
            if fn then fn(self) end
        end
    end
    function f:Show() self:SetShown(true) end
    function f:Hide() self:SetShown(false) end
    function f:IsShown() return self.shown end
    function f:SetAlpha(a) self.alpha = a end
    function f:EnableMouse(on) self.mouse = on and true or false end
    function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function f:ClearAllPoints() self.points = {} end
    function f:GetPoint() return unpack(self.points[1] or {}) end
    function f:SetWidth(w) self.width = w end
    function f:SetHeight(h) self.height = h end
    function f:SetText(t) self.text = t end
    function f:SetTexture(t) self.texture = t end
    function f:SetChecked(on) self.checked = on end
    function f:GetChecked() return self.checked end
    function f:GetFrameLevel() return 1 end
    function f:GetParent() return nil end
    function f:CreateTexture() return frame() end
    function f:CreateFontString() local s = frame() fonts[#fonts + 1] = s return s end
    return f
end
fonts = {}
function CreateFrame(_, name, _, template)
    local f = frame(name)
    if name then named[name] = f _G[name] = f end
    if template == "ContainerFrameItemButtonTemplate" then
        function f:SetBagID(id) self.bag = id end
        function f:SetID(id) self.slot = id end
        function f:GetBagID() return self.bag end
        function f:GetID() return self.slot end
    end
    return f
end
gamepad = false
InputUtil = { IsGamepadUIEnabled = function() return gamepad end }
filled = {}
ContainerFrameMixin = { UpdateItems = function(self)
    filled = {}
    for _, button in self:EnumerateValidItems() do filled[#filled + 1] = button.bag .. ":" .. button.slot end
end }
function hooksecurefunc(a, b, c)
    local owner, key, fn = a, b, c
    if type(a) == "string" then owner, key, fn = _G, a, b end
    local old = owner[key]
    owner[key] = function(...) old(...) fn(...) end
end
function tinsert(t, v) t[#t + 1] = v end
UISpecialFrames = {}
GameTooltip = frame()
function InCombatLockdown() return false end
function SetCVar(k, v) cvars[k] = v == "1" end
function GetCVarBool(k) return cvars[k] end
NUM_BAG_FRAMES, NUM_REAGENTBAG_FRAMES = 4, 1

-- What is carried. items[bag][slot] = { id, count, quality }
size = { [0] = 16, [1] = 8, [2] = 6, [3] = 0, [4] = 0, [5] = 0 }
family = { [2] = 1 } -- bag 2 is a quiver
items = {}
info = { -- id = { class, kind, price, name }
    [1] = { 0, "food", 5, "Bread" }, [2] = { 0, "health", 25, "Potion" }, [3] = { 0, "elixir", 50, "Elixir" },
    [4] = { 7, nil, 10, "Linen" }, [5] = { 15, nil, 3, "Fang" }, [6] = { 15, nil, 1, "Pebble" },
    [7] = { 6, nil, 1, "Arrow" }, [100] = { 11, nil, 40, "Quiver" },
    [8] = { 15, nil, 0, "Hearthstone" }, [9] = { 12, nil, 2, "Quest thing" }, [10] = { 2, nil, 4, "Mining Pick" },
}
local function at(bag, slot) return items[bag] and items[bag][slot] end
C_Container = {
    GetContainerNumSlots = function(bag) return size[bag] or 0 end,
    GetContainerNumFreeSlots = function(bag)
        local free = 0
        for slot = 1, size[bag] or 0 do if not at(bag, slot) then free = free + 1 end end
        return free, family[bag] or 0
    end,
    GetContainerItemID = function(bag, slot) local i = at(bag, slot) return i and i[1] end,
    GetContainerItemInfo = function(bag, slot)
        local i = at(bag, slot)
        return i and { itemID = i[1], stackCount = i[2], quality = i[3] or 1, hyperlink = "item:" .. i[1],
            iconFileID = 500 + i[1], hasNoValue = i[1] == 8 }
    end,
    ContainerIDToInventoryID = function(bag) return 30 + bag end,
    GetContainerItemQuestInfo = function() return { isQuestItem = false } end,
    GetBagName = function(bag) return bag == 2 and "Light Quiver" or "Small Pouch" end,
    PickupContainerItem = function(bag, slot) cursor = { bag = bag, slot = slot } end,
}
C_Item = {
    GetItemInfoInstant = function(id) return id, "", "", "", 0, info[id][1], 0 end,
    GetItemInfo = function(link)
        local id = tonumber(tostring(link):match("%d+"))
        local i = info[id]
        return i[4], link, 1, i.level or 1, i.need or 1, "", "", i.stack or 1, "", 0, i[3], i[1]
    end,
}
C_CurrencyInfo = { GetCoinTextureString = function(v) return v .. "c" end }
function UnitLevel() return 19 end
cursor, deleted, equipped = nil, {}, { [31] = 101, [32] = 100 }
info[101] = { 1, nil, 1, "Pouch" }
function CursorHasItem() return cursor ~= nil end
function DeleteCursorItem()
    deleted[#deleted + 1] = items[cursor.bag][cursor.slot][1]
    items[cursor.bag][cursor.slot] = nil
    cursor = nil
end
moved = {}
function PutItemInBag(inv) moved[#moved + 1] = "put " .. inv cursor = nil end
function PutItemInBackpack() moved[#moved + 1] = "backpack" cursor = nil end
function PickupBagFromSlot(inv) moved[#moved + 1] = "pick " .. inv end
function GetInventoryItemID(_, inv) return equipped[inv] end
locked = {}
function IsInventoryItemLocked(inv) return locked[inv] end
function GetInventoryItemTexture(_, inv) return equipped[inv] and "bagicon" or nil end

popups, tabsSet, addedTab = {}, nil, nil
Standard = {
    GRID = { top = 66 },
    Window = function(parent) return frame() end,
    SideTab = nothing,
    TabSelected = function() return frame() end,
    SetTabs = function(window, list, selected) tabsSet = { window = window, list = list, selected = selected } end,
    AddPopup = function(name) popups[#popups + 1] = name end,
    AddTab = function(about) addedTab = about end,
    ItemKind = function(id) return info[id][2] end,
    InputBorder = function(parent) box = frame() return box end,
}

-- The game's combined bag window.
local bags = frame("ContainerFrameCombinedBags")
ContainerFrameCombinedBags = bags
bags.shown = false
bags.MoneyFrame = frame("money")
titleText = frame()
titleText.text = "Combined Backpack"
function titleText:GetText() return self.text end
bags.TitleContainer = { TitleText = titleText }
function bags:UpdateName() titleText:SetText("Combined Backpack") end
bags.AddSlotsButton = frame("plus")
BagItemSearchBox = frame("search")
function BagItemSearchBox:GetParent() return bags end
buttons = {}
function slotButton(bag, slot, extended)
    local b = frame()
    b.bag, b.slot = bag, slot
    function b:GetBagID() return self.bag end
    function b:GetID() return self.slot end
    function b:IsExtended() return extended or false end
    buttons[#buttons + 1] = b
    return b
end
function make()
    buttons = {}
    for bag = 0, 4 do for slot = 1, size[bag] do slotButton(bag, slot) end end
    for slot = 17, 20 do slotButton(0, slot, true) end
end
function bags:EnumerateValidItems()
    local i = 0
    return function() i = i + 1 if buttons[i] then return i, buttons[i] end end
end
function bags:GetRows() return math.ceil(#buttons / 10) end
function bags:CalculateHeight() return self:GetRows() * 42 - 5 + 100 end
function bags:UpdateItemLayout() end
function bags:UpdateSearchBox() BagItemSearchBox:SetWidth(330) end
function bags:UpdateAddSlots() self.AddSlotsButton:Show() end
function UpdateContainerFrameAnchors()
    bags:ClearAllPoints()
    bags:SetPoint("BOTTOMRIGHT", nil, "BOTTOMRIGHT", -10, 85)
end
function open()
    make()
    bags.shown = true
    bags:UpdateItemLayout()
    bags.scripts.OnShow(bags)
    bags:UpdateSearchBox()
    UpdateContainerFrameAnchors()
end
"""

passed, failed = 0, 0


def check(name, ok):
    global passed, failed
    if ok:
        passed += 1
        print("pass ", name)
    else:
        failed += 1
        print("FAIL ", name)


toc = (root / "StandardBags" / "StandardBags.toc").read_text(encoding="utf-8")
check("it needs Standard", "## Dependencies: Standard" in toc and "Bags.lua" in toc)


def load():
    lua2 = LuaRuntime(unpack_returned_tuples=True)
    lua2.execute(STUBS)
    lua2.execute("""
    made = {}
    local make_frame = CreateFrame
    function CreateFrame(kind, name, ...) local f = make_frame(kind, name, ...) made[#made + 1] = f return f end
    items[0] = { [1] = { 1, 5 }, [2] = { 4, 20 }, [3] = { 5, 3, 0 }, [4] = { 6, 2, 0 } }
    items[1] = { [1] = { 2, 1 }, [2] = { 3, 1 } }
    items[2] = { [1] = { 7, 200 }, [2] = { 7, 55 } }
    """)
    lua2.globals().loadstring(source, "Bags")("StandardBags")
    lua2.execute("""
    for _, f in ipairs(made) do events = f.scripts.OnEvent and f or events end
    function fire(event, arg) events.scripts.OnEvent(events, event, arg) end
    fire("ADDON_LOADED", "StandardBags")
    fire("PLAYER_ENTERING_WORLD")
    function button(bag, slot) for _, b in ipairs(buttons) do if b.bag == bag and b.slot == slot then return b end end end
    function place(bag, slot) local p = button(bag, slot).points[1] return p[4], p[5] end
    function seen(bag, slot) return button(bag, slot).shown end
    function headingText()
        for _, f in ipairs(fonts) do
            if f.shown and type(f.text) == "string" and f.text:find("Quiver") then return f.text end
        end
    end
    function tab(n) named["StandardBagsTab" .. n].scripts.OnClick() end
    """)
    return lua2, lua2.globals()


lua, g = load()
check("one bag window is asked for", g.cvars.combinedBags is True)
lua.execute("open()")
check("four tabs, known to the controller", len(g.tabsSet.list) == 4 and g.tabsSet.selected() == 1)
check("with no tab of its own in Standard's window: the AddOns list turns it on and off", g.addedTab is None)
check("the locked slots are put away", not g.seen(0, 17) and not g.seen(0, 20))
check("the green + moves to the money line", g.ContainerFrameCombinedBags.AddSlotsButton.points[1][1] == "LEFT")
# The quiver's six slots are a row of their own at the bottom, its name over it.
low = 4 + 52  # over the equipped bags
check("the quiver is apart, under its name",
      tuple(g.place(2, 6)) == (0, low) and tuple(g.place(2, 1)) == (-5 * 42, low)
      and g.headingText() == "Light Quiver - 255")
# The rest above it in the game's order: bag 1's last slot at the bottom right.
check("the rest above, in the game's order",
      tuple(g.place(1, 8)) == (0, low + 42 + 16) and tuple(g.place(1, 1)) == (-7 * 42, low + 42 + 16))
check("the backpack's first slot is top left of them",
      g.place(0, 1)[1] == low + 42 + 16 + 2 * 42)
tall = g.ContainerFrameCombinedBags.height
# rows: 1 quiver + heading + 3 for 24 slots
check("the window is as tall as what is in it, and the equipped bags",
      tall == (g.ContainerFrameCombinedBags.CalculateHeight(g.ContainerFrameCombinedBags)
               - (4 * 42 - 5) + (52 + 42 + 16 + 3 * 42 - 5)))
check("room is made for the tabs", g.ContainerFrameCombinedBags.points[1][4] == -60)
check("and the search box for the junk button", g.BagItemSearchBox.width == 294)

lua.execute("tab(2)")
top = low + (42 + 16 + 3 * 42 - 5) - 37
check("Recovery: the food and the potion, from the top left",
      g.seen(0, 1) and g.seen(1, 1) and not g.seen(1, 2) and not g.seen(0, 2) and not g.seen(2, 1)
      and tuple(g.place(0, 1)) == (-9 * 42, top) and tuple(g.place(1, 1)) == (-8 * 42, top))
check("the window keeps its size", g.ContainerFrameCombinedBags.height == tall)
check("the tab's name is the title", g.titleText.text == "Recovery")
lua.execute("ContainerFrameCombinedBags:UpdateName()")
check("and stays when the game writes its own", g.titleText.text == "Recovery")
check("no bag names on a tab", g.headingText() is None)
lua.execute("tab(3)")
check("Buffs: the elixir", g.seen(1, 2) and not g.seen(1, 1) and not g.seen(0, 1))
lua.execute("tab(4)")
check("Reagents: the cloth", g.seen(0, 2) and not g.seen(1, 2))
lua.execute("items[0][2] = nil fire('BAG_UPDATE_DELAYED')")
check("an emptied tab says so", not g.seen(0, 2) and any(f.text == "Nothing here." and f.shown
                                                          for f in g.fonts.values()))
lua.execute("tab(1)")
check("Bags keeps the game's title", g.titleText.text == "Combined Backpack")
check("back on Bags every open slot shows", g.seen(0, 2) and g.seen(2, 1) and g.seen(0, 16) and not g.seen(0, 17))

# The equipped bags.
check("a row of the equipped bags, the reagent slot too",
      all(g.named["StandardBagsSlot%d" % i] is not None for i in range(6)))
def corner(n):
    p = g.named["StandardBagsSlot%d" % n].points[1]
    return (p[4], p[5])


check("on the items' columns, under them, against the right side",
      [corner(n)[0] for n in range(6)] == [-(5 - n) * 42 for n in range(6)]
      and corner(0)[1] == 8)
check("in a box of their own", len(g.box.points) == 2 and g.box.points[1][2].bag == 0
      and g.box.points[2][2].bag == 5)
check("with the room left, and the arrows in the quiver",
      g.named["StandardBagsSlot1"].count.text == 6 and g.named["StandardBagsSlot2"].count.text == 255)
lua.execute("named.StandardBagsSlot1.scripts.OnClick()")
lua.execute("cursor = { bag = 0, slot = 1 } named.StandardBagsSlot3.scripts.OnClick()")
lua.execute("cursor = { bag = 0, slot = 1 } named.StandardBagsSlot0.scripts.OnClick()")
check("a click takes a bag out, or puts in what is held", list(g.moved.values()) == ["pick 31", "put 33", "backpack"])

# Taking a bag off: Y or a right click on its slot. What is in it is moved out first.
lua.execute("""
C_Timer = { After = function(_, fn) fn() end }
MenuUtil = { CreateContextMenu = function(owner, fill) menu = {} fill(owner,
    { CreateTitle = function() end, CreateButton = function(_, text, fn) menu[text] = fn menu[#menu + 1] = text end })
end }
local pickup = C_Container.PickupContainerItem
function C_Container.PickupContainerItem(bag, slot)
    if cursor and cursor.bag then -- put down: it moves there
        items[bag] = items[bag] or {}
        items[bag][slot], items[cursor.bag][cursor.slot] = items[cursor.bag][cursor.slot], nil
        cursor = nil
    elseif cursor then
        moved[#moved + 1] = cursor.name .. " to " .. bag .. " " .. slot
        cursor = nil
    else
        pickup(bag, slot)
    end
end
local pickBag = PickupBagFromSlot
function PickupBagFromSlot(inv) pickBag(inv) cursor = { name = "bag " .. inv } end
moved, kept = {}, items
items = { [1] = { { 4, 3 }, { 5, 1 } } }
button = named.StandardBagsSlot1
button.scripts.OnClick(button, "RightButton")
""")
check("a bag slot offers to take the bag off or move it",
      [g.menu[i] for i in range(1, len(g.menu) + 1)] == ["Unequip", "Move"]
      and g.button.standardWord() == "Pick up" and g.button.standardMenu() is not None)
check("the backpack offers nothing", g.named["StandardBagsSlot0"].standardMenu() is None)
lua.execute('menu.Unequip()')
check("unequip moves its contents out and then the bag into the others",
      list(g.moved.values())[0] == "pick 31" and list(g.moved.values())[1].startswith("bag 31 to 0 ")
      and lua.eval("not items[1][1] and not items[1][2] and cursor == nil"))
lua.execute("""
locked[31] = true
cursor = { name = "held" }
""")
check("with something in hand the slot says so", g.button.standardWord() == "Put down"
      and g.button.standardMenu() is None)
lua.execute("cursor = nil locked = {} items = kept")

# Deleting: the cheapest junk, the cheapest stack of anything else, the cheapest reagent.
lua.execute("""
info[5].stack, info[6].stack, info[6][3] = 5, 20, 1
info[11] = { 7, nil, 2, "Silverleaf", stack = 20 }
info[12] = { 0, "food", 1, "Mushroom", stack = 20 }
info[13] = { 0, "food", 4, "Good food", stack = 20 }
info[14] = { 4, nil, 30, "Green cloak" }
info[15] = { 2, nil, 30, "Bent sword" }
info[16] = { 15, nil, 2, "Fine sand", stack = 20 }
info[8], info[9], info[10] = { 15, nil, 0, "Hearthstone" }, { 12, nil, 2, "Quest thing" }, { 2, nil, 4, "Mining Pick" }
items = { [0] = { { 6, 1, 0 }, { 5, 4, 0 }, { 11, 1 }, { 4, 3 }, { 12, 1 }, { 13, 4 }, { 14, 1, 2 },
    { 8, 1 }, { 9, 1 }, { 10, 1 } }, [2] = { { 7, 200 } } }
info[4].stack = 20
""")
lua.execute("named.StandardBagsJunkButton.scripts.OnClick()")
confirm = g.named["StandardBagsConfirm"]


def offered():
    return [confirm.rows[n].item.id if confirm.rows[n].item else None for n in range(1, 4)]


def delete(n):
    lua.execute("named.StandardBagsConfirmDelete%d.scripts.OnClick()" % n)


# Full stacks: fangs 15, pebbles 20, mushrooms 20, cloak 30, silverleaf 40, good food 80, cloth 200.
check("junk, a stack and a reagent, by what a full stack sells for", confirm.shown and offered() == [5, 6, 11])
check("each with its picture, count and what it sells for now",
      confirm.rows[1].icon.texture == 505 and confirm.rows[1].name.text == "item:5 x4"
      and confirm.rows[1].worth.text == "Junk: sells for 12c" and confirm.rows[3].worth.text == "Reagent: sells for 2c")
check("answered before the bags, and Escape shuts it",
      "StandardBagsConfirm" in list(g.popups.values()) and "StandardBagsConfirm" in list(g.UISpecialFrames.values()))
lua.execute("named.StandardBagsConfirmButton2.scripts.OnClick()")
check("Done deletes nothing", not confirm.shown and len(list(g.deleted.values())) == 0)
lua.execute("named.StandardBagsJunkButton.scripts.OnClick()")
delete(1)
check("Delete deletes that stack, and the next junk takes its place",
      list(g.deleted.values()) == [5] and confirm.shown and offered() == [6, 12, 11])
delete(3)
check("the next reagent is the cloth", list(g.deleted.values()) == [5, 11] and offered() == [6, 12, 4])
delete(1)
check("no junk left: it says so, with no button",
      confirm.rows[1].item is None and not confirm.rows[1].button.shown and confirm.rows[1].name.text == "No junk left")
delete(2)
check("a stack is anything else, food and green things too", offered() == [None, 14, 4])
lua.execute("items = { [0] = { { 8, 1 }, { 9, 1 }, { 10, 1 } }, [2] = { { 7, 200 } } } fire('BAG_UPDATE_DELAYED')")
check("never the hearthstone, quest things, tools or the quiver's arrows", offered() == [None, None, None])
lua.execute("items = { [0] = { { 16, 1, 0 }, { 15, 1, 0 } } } fire('BAG_UPDATE_DELAYED')")
check("one grain of sand is worth more than a junk sword: its stack could be", offered() == [15, 16, None])
lua.execute("items = { [0] = { { 12, 1 }, { 11, 1 } } } fire('BAG_UPDATE_DELAYED') items[0][1] = { 12, 2 }")
delete(2)
check("nothing is deleted if the slot changed meanwhile", list(g.deleted.values()) == [5, 11, 6, 12])
lua.execute("items = { [0] = { { 8, 1 } } } named.StandardBagsConfirmButton2.scripts.OnClick()"
            " named.StandardBagsJunkButton.scripts.OnClick()")
check("nothing to offer: it says so", "Nothing to offer" in list(g.printed.values())[-1] and not confirm.shown)

lua.execute("tab(2) ContainerFrameCombinedBags:Hide()")
check("closing goes back to the Bags tab", g.tabsSet.selected() == 1)

# The reagent slot: the game keeps that bag in a window of its own, so we make its slots.
lua, g = load()
lua.execute("""
size[5] = 4
items[5] = { [1] = { 4, 7 } }
ContainerFrame2 = frame("ContainerFrame2")
function ContainerFrame2:GetID() return 5 end
function GetBagNameFor() end
open()
""")


def ours(slot):
    return g.named["StandardBagsReagent%d" % slot]


check("the reagent bag's slots are made, and filled by the game's own code",
      all(ours(i) is not None and ours(i).shown for i in range(1, 5))
      and sorted(g.filled.values()) == ["5:1", "5:2", "5:3", "5:4"])
check("in a part of their own at the bottom",
      ours(4).points[1][5] == 56 and ours(1).points[1][4] == -3 * 42 and g.button(2, 6).points[1][5] > 56)
check("and the game's window for that bag is out of sight",
      g.ContainerFrame2.alpha == 0 and g.ContainerFrame2.points[1][3] == "BOTTOMLEFT")
lua.execute("tab(4)")
check("its reagents are under Reagents too", ours(1).shown and not ours(2).shown)
lua.execute("tab(1) size[5] = 0 fire('BAG_UPDATE_DELAYED')")
check("the bag taken out: its slots go", not ours(1).shown and not ours(4).shown)

# The game's own controller interface: its layout is left as it is.
lua, g = load()
lua.execute("gamepad = true size[5] = 4 open() bags = ContainerFrameCombinedBags bags:UpdateAddSlots()")
check("gamepad interface: nothing is moved",
      len(g.button(0, 1).points) == 0 and len(g.button(2, 6).points) == 0 and g.named["StandardBagsReagent1"] is None
      and g.ContainerFrameCombinedBags.points[1][4] == -10 and g.BagItemSearchBox.width == 330)
check("only the locked slots and the + are put away",
      not g.seen(0, 17) and not g.seen(0, 20) and g.seen(0, 1)
      and not g.ContainerFrameCombinedBags.AddSlotsButton.shown)

print()
print("all passed" if not failed else "%d FAILED" % failed)
sys.exit(1 if failed else 0)
