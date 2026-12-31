"""Runs StandardTrainer/Grimoires.lua in Lua 5.1: a warlock sees which grimoires the demon already has.

Run from the project folder:  python tools/test_grimoires.py
It cannot tell what the game's spellbook really holds; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
source = (root / "StandardTrainer" / "Grimoires.lua").read_text(encoding="utf-8")

STUBS = r"""
Standard, StandardDB = {}, {}
class, who = "WARLOCK", "Dang"
function UnitClass() return "Class", class end
function UnitName() return who end
Enum = { SpellBookSpellBank = { Pet = 1 }, TooltipDataType = { Item = 0 } }
petSpells = nil -- what the demon that is out has
C_SpellBook = {
    HasPetSpells = function() return petSpells and #petSpells or nil end,
    GetSpellBookItemInfo = function(slot, bank) assert(bank == 1) return petSpells[slot] end,
}
bags = {}
level, needs, red = 45, {}, {}
function UnitLevel() return level end
C_Item = {
    GetItemCount = function(item) return bags[item] or 0 end,
    GetItemInfo = function(item) return "name", "link", 1, 1, needs[item] end,
}
C_MerchantFrame = { GetItemInfo = function(i) return { isPurchasable = true, isUsable = not red[goods[i]] } end }

frames = {}
function CreateFrame(_, _, parent)
    local f = { parent = parent, shown = true, events = {}, scripts = {} }
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetSize() end
    function f:SetPoint() end
    function f:SetFrameLevel() end
    function f:GetFrameLevel() return 5 end
    function f:SetShown(on) self.shown = on end
    function f:CreateTexture()
        local t = {}
        function t:SetAllPoints() end
        function t:SetTexture(path) self.path = path end
        return t
    end
    frames[#frames + 1] = f
    return f
end

hooks = {}
function hooksecurefunc(name, fn) hooks[name] = fn end
tooltipCall = nil
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) tooltipCall = fn end }

MerchantFrame = { shown = true, page = 1, selectedTab = 1, IsShown = function(self) return self.shown end }
MERCHANT_ITEMS_PER_PAGE = 10
goods = {}
function GetMerchantNumItems() return #goods end
function GetMerchantItemID(i) return goods[i] end
for i = 1, 10 do _G["MerchantItem" .. i .. "ItemButton"] = CreateFrame("Button") end

lines = {}
tooltip = { AddLine = function(_, text) lines[#lines + 1] = text end }
"""

failures = []


def check(label, condition):
    print(("pass  " if condition else "FAIL  ") + label)
    if not condition:
        failures.append(label)


def load(class_name="WARLOCK"):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    g = lua.globals()
    g["class"] = class_name
    g.loadstring(source, "Grimoires.lua")("Standard")
    ours = [f for f in g.frames.values() if f.scripts.OnEvent is not None][0]

    def fire(event, unit=None):
        ours.scripts.OnEvent(ours, event, unit)

    fire("PLAYER_LOGIN")
    return lua, g, ours, fire


lua, g, ours, fire = load("MAGE")
check("not a warlock: nothing is hooked or watched",
      g.tooltipCall is None and len(g.hooks) == 0 and ours.events.SPELLS_CHANGED is None)

lua, g, ours, fire = load()


def mark(i):
    """The picture on the vendor's i-th button, or None."""
    button = g["MerchantItem%dItemButton" % i]
    for f in g.frames.values():
        if f.parent is not None and lua.eval("rawequal")(f.parent, button) and f.shown:
            for name in ("Quest", "Ready", "Waiting", "Backpack"):
                if f.picture.path.endswith({"Quest": "AvailableQuestIcon", "Ready": "-Ready", "Waiting": "-Waiting", "Backpack": "Backpack-Up"}[name]):
                    return name
    return None


def update():
    g.hooks["MerchantFrame_UpdateMerchantInfo"]()


def said(item):
    lua.execute("lines = {}")
    g.tooltipCall(g.tooltip, lua.table(id=item))
    return list(g.lines.values())


# Firebolt 2 and 3, Blood Pact 1, Torment 2, and something that is not a grimoire.
lua.execute("goods = { 16302, 16316, 16321, 16346, 117 }")
update()
check("before any demon is seen, each grimoire asks for it",
      [mark(i) for i in range(1, 6)] == ["Waiting"] * 4 + [None])
check("and says which to summon", said(16302) == ["Summon your Imp once to check this"])

# An Imp with Firebolt rank 2 and Blood Pact rank 1; pet actions come with flags, and without a spell.
lua.execute("petSpells = { { actionID = 0x07000002 }, { spellID = 7799 }, { actionID = 0xC1000000 + 6307 } }")
fire("PET_BAR_UPDATE")
check("what the Imp knows is ticked, a rank beyond it gets a !, and the Voidwalker is still unseen",
      [mark(i) for i in range(1, 6)] == ["Ready", "Quest", "Ready", "Waiting", None])
check("in words too", said(16302) == ["Your Imp knows this"] and said(16316) == ["Your Imp has not learned this"])
check("nothing on other items", said(117) == [])

lua.execute("bags[16316] = 1")
fire("BAG_UPDATE_DELAYED")
check("bought and not used shows as a bag", mark(2) == "Backpack" and "in your bags" in said(16316)[0])
lua.execute("bags[16316] = nil petSpells[2].spellID = 7800")
fire("SPELLS_CHANGED")
check("used: the Imp now has it, and every rank under it", mark(2) == "Ready" and mark(1) == "Ready")

# The Voidwalker comes out: the Imp is remembered.
lua.execute("petSpells = { { spellID = 3716 } }")
fire("UNIT_PET", "player")
check("another demon is noted beside the first", [mark(i) for i in (1, 2, 4)] == ["Ready", "Ready", "Quest"])
lua.execute("petSpells = { { spellID = 7799 } }")
fire("UNIT_PET", "party1")
check("someone else's pet is not looked at", g.StandardDB.grimoires.Dang.Imp[3110] == 3)
lua.execute("petSpells = nil")
fire("SPELLS_CHANGED")
check("with no demon out, what was noted stays", [mark(i) for i in (1, 2, 4)] == ["Ready", "Ready", "Quest"])

g.MerchantFrame.selectedTab = 2
g.hooks["MerchantFrame_UpdateBuybackInfo"]()
check("no marks on the buy-back page", [mark(i) for i in range(1, 6)] == [None] * 5)
g.MerchantFrame.selectedTab, g.MerchantFrame.page = 1, 2
update()
check("nor on an empty page", [mark(i) for i in range(1, 6)] == [None] * 5)

g.who = "Curses"
g.MerchantFrame.page = 1
update()
check("each character's demons are its own", mark(1) == "Waiting")

lua.execute("level = 10 needs = { [16302] = 8, [16316] = 16, [16321] = 4 }")
update()
check("one above your level gets no mark at all, not even a bag",
      mark(1) is not None and mark(2) is None and mark(3) is not None)
lua.execute("bags[16316] = 1")
update()
check("nor a line in its tooltip", mark(2) is None and said(16316) == [])
lua.execute("level, needs, bags = 45, {}, {} red = { [16321] = true }")
update()
check("whatever the game shows red is left alone", mark(1) is not None and mark(3) is None)
lua.execute("red = {}")

check("every grimoire listed teaches a spell some demon has",
      all(g.Standard.Grimoire(item) is not None for item in range(16302, 16303))
      and len([i for i in range(16000, 17000) if g.Standard.Grimoire(i) is not None]) == 59)

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
