"""Runs Standard/Focus.lua in Lua 5.1: an open window has the D-pad, A and B.

Run from the project folder:  python tools/test_focus.py
It cannot detect taint; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
source = (root / "Standard" / "Focus.lua").read_text(encoding="utf-8")

STUBS = r"""
inCombat, barsOn = false, true
function InCombatLockdown() return inCombat end
shift, alt = false, false
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return alt end
Standard = { Glow = function() end, BarsOn = function() return barsOn end }
barButtons = {}
function Standard.SlotButtons() return barButtons end
held, put = nil, {} -- what is on the cursor, and where things were put
function GetCursorInfo() if held then return "macro", held end end
function ClearCursor() held = nil end
function PlaceAction(slot) put[#put + 1] = slot held = nil end
UISpecialFrames, panels, bagsOpen, openMenu = { "SomeWindow" }, {}, false, nil
function GetUIPanel(area) return panels[area] end
function IsAnyBagOpen() return bagsOpen end
Menu = { GetManager = function() return { GetOpenMenu = function() return openMenu end } end }
tip = {}
GameTooltip = {
    SetOwner = function() tip = {} end, Show = function() end, Hide = function() tip = {} end,
    SetMerchantItem = function(_, id) tip.merchant = id end,
    SetBuybackItem = function(_, id) tip.buyback = id end,
    SetBagItem = function(_, bag, slot) tip.bag, tip.slot = bag, slot end,
}
binding = 0

binds = { ["7"] = "CANCEL", PAD2 = "CANCEL" }
overrides = {} -- overrides[owner][key]
function SetOverrideBinding(owner, _, key, command)
    binding = binding + 1
    overrides[owner] = overrides[owner] or {}
    overrides[owner][key] = command
end
function SetOverrideBindingClick(owner, _, key, button, mouse)
    SetOverrideBinding(owner, false, key, button .. (mouse and ":" .. mouse or ""))
end
function ClearOverrideBindings(owner) overrides[owner] = nil end
function GetBindingAction(key, withOurs) if withOurs and bound(key) then return bound(key) end return binds[key] or "" end
drivers, later = {}, {}
function RegisterStateDriver(owner, state, rule) drivers[#drivers + 1] = { owner = owner, state = state, rule = rule } end
C_Timer = { After = function(_, fn) later[#later + 1] = fn end }
function bound(key)
    for _, keys in pairs(overrides) do if keys[key] then return keys[key] end end
end

frames, named = {}, {}
local function frame(kind, name)
    local f = { kind = kind, name = name, shown = true, scripts = {}, attributes = {}, children = {}, events = {},
                points = {} }
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsForbidden() return false end
    function f:GetParent() return self.parent end
    function f:GetEffectiveAlpha() return self.alpha or 1 end
    function f:IsProtected() return false end
    function f:GetID() return self.id or 0 end
    function f:IsObjectType(t) return t == self.kind end
    function f:IsEnabled() return not self.disabled end
    function f:IsMouseEnabled() return true end
    function f:GetName() return self.name end
    function f:GetScript(n) return self.scripts[n] end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:GetChildren() return unpack(self.children) end
    function f:GetCenter() return self.x, self.y end
    function f:GetEffectiveScale() return 1 end
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:RegisterForClicks() end
    function f:EnableGamePadStick(on) self.stick = on end
    function f:GetAttribute(k) return self.attributes[k] end
    function f:SetFrameStrata() end
    function f:ClearAllPoints() self.points = {} end
    function f:SetPoint(point, to, _, _, down) self.points[point], self.down = to, down end
    function f:GetRect() if self.rect then return unpack(self.rect) end end
    function f:GetWidth() return 300 end
    function f:SetSize(_, height) self.height = height end
    function f:GetHeight() return self.height or 0 end
    function f:SetAllPoints() end
    function f:SetClampedToScreen() end

    function f:CreateTexture()
        local t = {}
        for _, n in ipairs({ "SetAllPoints", "SetColorTexture", "SetAtlas", "SetShown", "SetSize", "SetPoint",
            "ClearAllPoints" }) do
            t[n] = function() end
        end
        function t:SetAtlas(a) self.atlas = a end
        self.textures = self.textures or {}
        self.textures[#self.textures + 1] = t
        return t
    end
    function f:CreateFontString()
        local s = { GetStringWidth = function() return 100 end }
        for _, n in ipairs({ "SetPoint", "ClearAllPoints", "SetShown", "SetFontObject" }) do
            s[n] = function() end
        end
        function s:SetText(t) self.text = t end
        f.string = s
        return s
    end
    frames[#frames + 1] = f
    if name then named[name] = f _G[name] = f end
    return f
end
function CreateFrame(kind, name) return frame(kind, name) end
GameMenuFrame = frame("Frame", "GameMenuFrame")
function GameMenuFrame:HookScript(n, fn) self.scripts[n] = fn end
GameMenuFrame.shown = false
keysDown, padButtons = {}, {}
function IsKeyDown(key) return keysDown[key] == true end
C_GamePad = {
    GetActiveDeviceID = function() return 1 end,
    GetDeviceMappedState = function() return { buttons = padButtons } end,
    ButtonBindingToIndex = function(key) if key == "PAD2" then return 1 end end,
}
UIParent = frame("Frame")
StandardDB = {}
NO_BAGS = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() end }
C_Container = NO_BAGS
C_Item = { GetItemSpell = function() end }
function Standard.PadIcon(n) return "icon" .. n end

entered = {}
callbacks = {} -- the game tells of each drop-down and submenu as it opens and shuts
EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end }
-- A window of the game's, and a button in it at (x, y).
function window(name) local w = frame("Frame", name) w.shown = false return w end
function button(parent, name, x, y)
    local b = frame("Button", name)
    b.parent, b.x, b.y = parent, x, y
    b.scripts.OnClick = function() end
    b.scripts.OnEnter = function(self) entered[#entered + 1] = self end
    parent.children[#parent.children + 1] = b
    return b
end

-- A shop: two rows of goods, its pages under them, its close button in the corner.
MerchantFrame = window("MerchantFrame")
MerchantFrame.CloseButton = button(MerchantFrame, nil, 300, 400)
for i, at in ipairs({ { 50, 300 }, { 150, 300 }, { 50, 250 }, { 150, 250 } }) do
    button(MerchantFrame, "MerchantItem" .. i .. "ItemButton", at[1], at[2]).id = i
end
button(MerchantFrame, "MerchantNextPageButton", 150, 100)
-- The bags beside it.
ContainerFrame1 = window("ContainerFrame1")
ContainerFrameItemButtonMixin = { GetBagID = function() return 0 end }
bagSlot = button(ContainerFrame1, nil, 500, 280)
bagSlot.GetBagID, bagSlot.id = ContainerFrameItemButtonMixin.GetBagID, 3
-- Other item buttons answer "which bag?" too: with nothing, or with a number that is not a slot's.
buyback = button(MerchantFrame, "MerchantBuyBackItemItemButton", -100, 100)
buyback.GetBagID = function() end
equipment = button(MerchantFrame, "SomeEquipmentSlot", -200, 100)
equipment.GetBagID, equipment.id = function() return 0 end, 16
-- A talk window, and a popup.
GossipFrame = window("GossipFrame")
option = button(GossipFrame, "Option1", 100, 300)
second = button(GossipFrame, "Option2", 100, 280)
StaticPopup1 = window("StaticPopup1")
yes = button(StaticPopup1, "StaticPopup1Button1", 90, 90)
no = button(StaticPopup1, "StaticPopup1Button2", 190, 90)
"""

failures = []


def check(label, condition):
    print(("pass  " if condition else "FAIL  ") + label)
    if not condition:
        failures.append(label)


lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(STUBS)
g = lua.globals()
# The real bar, on its own: the rest of Window.lua needs the game's windows.
window_lua = (root / "Standard" / "Window.lua").read_text(encoding="utf-8")
bar_lua = window_lua[window_lua.index("local BAR = {"):window_lua.index("function Standard.Hint")]
g.loadstring("local Standard = _G.Standard\n" + bar_lua, "Window.lua")()
marks_lua = window_lua[window_lua.index("function Standard.ShoulderMarks"):window_lua.index("local function tabArt")]
g.loadstring("local Standard = _G.Standard\n" + marks_lua, "Window.lua")()
lua.execute("said = {} print = function(line) said[#said + 1] = tostring(line) end")  # what Lua prints
g.loadstring(source, "Focus.lua")("Standard")
ticker = [f for f in g.frames.values() if f.scripts.OnUpdate is not None][0]


def tick(seconds=0.2):
    ticker.scripts.OnUpdate(ticker, seconds)


def press(key):
    """What a D-pad press does: clicks our movement button bound to it."""
    name = g.bound(key)
    g.named[name].scripts.OnClick(g.named[name])


def lit():
    return g.named["StandardSelectButton"].attributes.clickbutton


def name():
    return lit().name


tick()
check("before the bars are built, nothing is touched", g.bound("PADDUP") is None and g.bound("7") is None)
lua.execute('cancelIcon = CreateFrame("Button") cancelIcon.attributes.type = "macro" '
            'Standard.cancel = { command = "CANCEL", click = cancelIcon }')
tick()
check("with nothing open the keys are left alone",
      all(g.bound(k) is None for k in ("PADDUP", "1", "PAD1", "8", "7", "PAD2")))

lua.execute("panels.left = MerchantFrame MerchantFrame.shown = true ContainerFrame1.shown = true")
tick()
check("a shop takes the D-pad, A and B",
      [g.bound(k) for k in ("PADDUP", "UP", "2", "PADDLEFT", "LEFT", "1")]
      == ["StandardFocusUp"] * 3 + ["StandardFocusLeft"] * 3 and g.bound("W") is None
      and g.bound("PAD2") == g.bound("7") == "TOGGLEGAMEMENU" and g.Standard.focused is True)
check("it starts on the first of the goods, and shows what it is without running the game's own code",
      name() == "MerchantItem1ItemButton" and g.tip.merchant == 1 and len(g.entered) == 0)
check("A and 8 buy it: the right button", g.bound("PAD1") == g.bound("8") == "StandardSelectButton:RightButton")
press("PADDRIGHT")
check("right", name() == "MerchantItem2ItemButton")
press("PADDDOWN")
check("down", name() == "MerchantItem4ItemButton")
press("PADDLEFT")
check("left", name() == "MerchantItem3ItemButton")
press("PADDDOWN")
check("down again reaches the page button, pressed with the left button",
      name() == "MerchantNextPageButton" and g.bound("PAD1") == "StandardSelectButton:LeftButton")
press("PADDDOWN")
check("nothing further down: it stays", name() == "MerchantNextPageButton")
press("PADDLEFT")
check("the buy-back button is pressed with the left button, and shows its own tooltip",
      name() == "MerchantBuyBackItemItemButton" and g.bound("PAD1") == "StandardSelectButton:LeftButton"
      and g.entered[len(g.entered)].name == name() and g.tip.bag is None)
press("PADDLEFT")
check("an equipment slot is not taken for a bag slot",
      name() == "SomeEquipmentSlot" and g.bound("PAD1") == "StandardSelectButton:LeftButton" and g.tip.bag is None)
press("PADDRIGHT")
press("PADDRIGHT")
press("PADDUP")
press("PADDUP")
press("PADDRIGHT")
press("PADDRIGHT")
check("and across into the bags", g.rawequal(lit(), g.bagSlot) and g.bound("PAD1").endswith("RightButton"))
tick()
check("a bag slot shows its item", (g.tip.bag, g.tip.slot) == (0, 3))
before = g.binding
tick()
tick()
check("looking again keeps the place, and binds nothing anew", g.rawequal(lit(), g.bagSlot) and g.binding == before)
check("the close button is never lit, and the Cancel icon presses it",
      g.cancelIcon.attributes.type == "click"
      and g.rawequal(g.cancelIcon.attributes.clickbutton, g.MerchantFrame.CloseButton))

lua.execute("StaticPopup1.shown = true")
tick(0.01)
check("a popup is answered first", g.rawequal(lit(), g.yes))
press("PADDRIGHT")
check("its two answers", g.rawequal(lit(), g.no))
press("PADDUP")
check("and nothing behind it", g.rawequal(lit(), g.no))
check("the Cancel icon answers no", g.rawequal(g.cancelIcon.attributes.clickbutton, g.no))
lua.execute("StaticPopup1.shown = false MerchantFrame.shown = false panels.left = nil ContainerFrame1.shown = false")
tick(0.01)
check("shut: the keys are the action bar's again",
      all(g.bound(k) is None for k in ("PADDUP", "1", "PAD1", "8", "7", "PAD2")) and g.Standard.focused is None
      and g.cancelIcon.attributes.type == "macro" and g.cancelIcon.attributes.clickbutton is None)

lua.execute("panels.left = GossipFrame GossipFrame.shown = true")
tick()
check("a talk window starts at the top", name() == "Option1" and g.bound("PAD1") == "StandardSelectButton:LeftButton")
check("other buttons show their own tooltip", g.entered[len(g.entered)].name == "Option1")
g.option.shown = False
tick()
check("when the lit button goes, another is lit", name() == "Option2")
g.option.shown = True
g.inCombat = True
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
check("a fight gives the D-pad back, and B stays Escape",
      g.bound("PADDUP") is None and g.bound("PAD1") is None and g.bound("PAD2") == g.bound("7") == "TOGGLEGAMEMENU")
tick()
check("for the whole of it", g.bound("PAD2") == "TOGGLEGAMEMENU" and g.bound("PADDUP") is None)


def game_menu():
    """The game opens its menu; true if it is still up afterwards."""
    g.GameMenuFrame.shown = True
    g.GameMenuFrame.scripts.OnShow(g.GameMenuFrame)
    return g.GameMenuFrame.shown


lua.execute("padButtons = { false, true }")
check("B with nothing left to do does not leave the Game Menu up", game_menu() is False)
lua.execute("padButtons = {} keysDown['7'] = true")
check("nor does 7", game_menu() is False)
lua.execute("keysDown = { ESCAPE = true }")
check("Escape on the keyboard, or the menu's own shortcut, still opens it", game_menu() is True)
lua.execute("padButtons = { false, true }")
g.inCombat = False
check("and out of a fight it is left alone", game_menu() is True)
g.inCombat = True
lua.execute("padButtons = {}")
g.GameMenuFrame.shown = False
g.inCombat = False
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")
tick()
check("and they return after it", g.bound("PADDUP") == "StandardFocusUp")

# The game may draw a frame after saying a fight has started and before it is locked.
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
tick()
check("a frame drawn before the game is locked does not take the keys back",
      g.bound("PADDUP") is None and g.bound("PAD1") is None and g.bound("PAD2") == "TOGGLEGAMEMENU")
g.inCombat = True
tick()
g.inCombat = False
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")
tick()
check("and the window has them again after it", g.bound("PADDUP") == "StandardFocusUp")

# The backstop: run what the game would run for each secure owner as a fight starts.
owners = [d.owner for d in g.drivers.values() if d.rule == "[combat] yes; no"]
run = lua.eval("function(owner) local body = owner.attributes['_onstate-fight']"
               " owner.ClearBindings = ClearOverrideBindings"
               " assert(loadstring('local self, newstate = ...\\n' .. body))(owner, 'yes') end")
for owner in owners:
    run(owner)
check("the game's own code can give the D-pad, A and the shoulders back",
      len(owners) == 6 and g.bound("PADDUP") is None and g.bound("PAD1") is None
      and g.bound("PADRSHOULDER") is None)
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")
tick()
g.barsOn = False
tick()
check("bars off: nothing of this", g.bound("PADDUP") is None and g.bound("PAD2") is None)
g.barsOn = True
lua.execute("GossipFrame.shown = false panels.left = nil")
tick()

# Our own window: the D-pad, the shoulders for its tabs, and putting things on the bars.
lua.execute("""
StandardActionsWindow = CreateFrame("Frame", "StandardActionsWindow")
local w = StandardActionsWindow
w.CloseButton = button(w, nil, 400, 500)
large = button(w, "Large", 100, 450)
small = button(w, "Small", 200, 450)
square = button(w, "Square", 100, 350)
w.Tabs = { button(w, "Tab1", 450, 480), button(w, "Tab2", 450, 420), button(w, "Tab3", 450, 360) }
w.numTabs, w.selectedTab = 3, 1
bars = window() bars.shown = true
slotOne = button(bars, "Slot1", 100, 50)
slotOne.action = 61
barButtons = { slotOne }
""")
tick()
check("our window takes the D-pad and B",
      g.bound("PADDUP") == "StandardFocusUp" and g.bound("PAD2") == "TOGGLEGAMEMENU"
      and g.rawequal(g.cancelIcon.attributes.clickbutton, g.StandardActionsWindow.CloseButton))
check("the glow starts on its contents, not on a tab", name() == "Large")
turner = lambda way: g.named["StandardTab" + way].attributes.clickbutton
check("the shoulders, and 9 and 0, turn its tabs",
      [g.bound(k) for k in ("PADLSHOULDER", "9", "PADRSHOULDER", "0")]
      == ["StandardTabPrevious"] * 2 + ["StandardTabNext"] * 2
      and turner("Next").name == "Tab2" and turner("Previous").name == "Tab3")
g.StandardActionsWindow.selectedTab = 2
tick()
check("from tab to tab", turner("Next").name == "Tab3" and turner("Previous").name == "Tab1")
g.StandardActionsWindow.selectedTab = 1
tick()
# The bar of prompts has pictures of its own: the marks are a frame holding just the two.
marks = [[t.atlas for t in f.textures.values()] for f in g.frames.values() if f.textures]
check("LB and RB are pictured by the tabs, and not in the bar",
      ["icon9", "icon10"] in marks
      and not any(p.word == "Tabs" for p in g.named["StandardHints"].prompts.values()))
g.large.disabled = True
tick()
check("a button greyed out by being pressed: the glow stays by it", name() == "Small")
g.large.disabled = False
tick()
g.small.standardChoice, g.small.disabled = True, True
tick()
press("PADDLEFT")
press("PADDRIGHT")
check("our chosen option is greyed, and the glow still goes onto it", name() == "Small")
g.small.standardChoice, g.small.disabled = None, False
tick()
press("PADDDOWN")
check("down to a square", name() == "Square")
check("the bars cannot be reached with nothing picked up", len(g.barButtons) == 1)
g.held = 5
tick()
press("PADDDOWN")
check("and the glow can go down to them, A now putting it there",
      g.bound("PAD1") == "StandardPlaceButton:LeftButton" and g.bound("8") == "StandardPlaceButton:LeftButton")
g.named["StandardPlaceButton"].scripts.OnClick(g.named["StandardPlaceButton"])
check("on that slot", list(g.put.values()) == [61])
tick()
check("then back to the square it came from",
      name() == "Square" and g.bound("PAD1") == "StandardSelectButton:LeftButton")
g.held = 6
tick()
g.StandardActionsWindow.shown = False
tick()
check("closing the window puts down what was picked up",
      g.held is None)
check("and the shoulders target again", all(g.bound(k) is None for k in ("PADLSHOULDER", "9", "PADRSHOULDER", "0")))

# A window like the character window: tabs down its side that are not buttons, told apart by their
# picture, and known to the game only by its list of windows.
lua.execute("""
tabbed = {}
CharacterFrame = window("CharacterFrame") CharacterFrame.shown = true
UIPanelWindows = { CharacterFrame = {} }
head = button(CharacterFrame, "CharacterHeadSlot", 100, 300)
higher = button(CharacterFrame, "SomethingAbove", 200, 390)
hidden = button(CharacterFrame, "Faded", 100, 320) hidden.alpha = 0
local function sideTab(y, on)
    local t = CreateFrame("Frame")
    t.parent, t.x, t.y = CharacterFrame, 400, y
    t.GetFinalIconAnchorOffsets = function() end
    t.SelectedTexture = { IsShown = function() return t.selected end }
    t.selected = on
    t.scripts.OnMouseUp = function(self, mouse, upInside)
        tabbed[#tabbed + 1] = self
        for _, other in ipairs(sideTabs) do other.selected = other == self end
    end
    CharacterFrame.children[#CharacterFrame.children + 1] = t
    return t
end
sideTabs = {}
sideTabs[1], sideTabs[2], sideTabs[3] = sideTab(360, true), sideTab(300, false), sideTab(240, false)
""")
tick()


def shoulder(way):
    """What a shoulder press does: our secure button's click, then what follows it."""
    b = g.named["StandardTab" + way]
    b.scripts.PostClick(b)


check("a window the game only lists takes the D-pad, starting on the head slot",
      g.bound("PADDUP") == "StandardFocusUp" and name() == "CharacterHeadSlot")
press("PADDUP")
press("PADDUP")
check("a button that cannot be seen is passed over", name() != "Faded")
check("side tabs are turned by the shoulders", g.bound("PADRSHOULDER") == "StandardTabNext"
      and g.named["StandardTabNext"].attributes.clickbutton is None)
shoulder("Next")
check("down the side, by what the mouse would run", g.rawequal(g.tabbed[1], g.sideTabs[2]))
tick()
shoulder("Previous")
check("and back", g.rawequal(g.tabbed[2], g.sideTabs[1]))
tick()
for way in ("PADDRIGHT", "PADDRIGHT", "PADDRIGHT"):
    press(way)
check("the glow reaches a side tab", g.named["StandardSelectButton"].tap is not None)
press("PADDDOWN")
a = g.named["StandardSelectButton"]
a.scripts.PostClick(a)
check("and A presses it", g.rawequal(g.tabbed[len(g.tabbed)], a.tap))
lua.execute("CharacterFrame.shown = false UIPanelWindows = nil")
tick()

# The newer kind of tabs, along the edge of the spellbook and talents.
lua.execute("""
PlayerSpellsFrame = window("PlayerSpellsFrame") PlayerSpellsFrame.shown = true
panels.center = PlayerSpellsFrame
spell = button(PlayerSpellsFrame, "Spell", 100, 300)
local system = CreateFrame("Frame")
system.parent = PlayerSpellsFrame
PlayerSpellsFrame.children[#PlayerSpellsFrame.children + 1] = system
system.SetTabSelectedCallback = function() end
system.tabs = { button(system, "Talents", 100, 20), button(system, "Spellbook", 200, 20) }
system.tabs[1].tabID, system.tabs[2].tabID, system.selectedTabID = 1, 2, 1
""")
tick()
check("the newer tabs are turned too",
      g.named["StandardTabNext"].attributes.clickbutton.name == "Spellbook" and name() == "Spell")
lua.execute("PlayerSpellsFrame.shown = false panels.center = nil")
tick()

# A long list, scrolled by the D-pad at its edge.
lua.execute("""
QuestFrame = window("QuestFrame") QuestFrame.shown = true panels.left = QuestFrame
list = CreateFrame("Frame") list.parent = QuestFrame
QuestFrame.children[#QuestFrame.children + 1] = list
list.at, wheeled = 0, {}
list.GetScrollPercentage = function() return list.at end
list.scripts.OnMouseWheel = function(_, delta) wheeled[#wheeled + 1] = delta list.at = list.at - delta end
row1 = button(list, "Row1", 100, 300)
row2 = button(list, "Row2", 100, 280)
accept = button(QuestFrame, "Below", 100, 100)
row2.standardX = function() return accept, "Search again" end
""")
tick()
lua.execute("row1.standardGo = function(_, _, dy) if dy < 0 then return false end end list.at = 1")
press("PADDDOWN")
check("a button of ours may hold the D-pad", name() == "Row1" and len(g.wheeled) == 0)
lua.execute("row1.standardGo, list.at = nil, 0")
press("PADDDOWN")
check("within a list the glow just moves", name() == "Row2" and len(g.wheeled) == 0)
check("X presses what a button of ours says it does", g.bound("PAD3") == "StandardActButton"
      and g.named["StandardActButton"].attributes.clickbutton.name == "Below")
press("PADDDOWN")
check("at its edge the list scrolls", list(g.wheeled.values()) == [-1] and name() == "Row2")
press("PADDDOWN")
check("and at its end the glow leaves it", name() == "Below")

# The right stick scrolls the list too.
pad = g.named["StandardStick"]


def stick(which, y):
    return pad.scripts.OnGamePadStick(pad, which, 0, y)


lua.execute("""list.at, wheeled = 0, {}
list.scripts.OnMouseWheel = function(_, delta) wheeled[#wheeled + 1] = delta list.at = list.at - delta / 4 end""")
check("the right stick is heard while the glow is up, and the camera has it too",
      pad.stick is True and stick("Camera", -1.0) is True)
tick(0.01)
check("pushed down, the window's list scrolls at once, the glow staying on a button outside it",
      list(g.wheeled.values()) == [-1] and name() == "Below")
tick(0.01)
tick(0.1)
check("and goes on at a steady rate", list(g.wheeled.values()) == [-1, -1])
stick("Camera", 0)
tick(0.5)
check("let go, it stops", len(g.wheeled) == 2)
stick("Camera", 0.2)
stick("Movement", 1.0)
tick(0.5)
check("a nudge, or the other stick, does nothing", len(g.wheeled) == 2)
stick("Camera", 1.0)
tick(0.01)
check("pushed up it goes back", list(g.wheeled.values()) == [-1, -1, 1])
stick("Camera", 0)
lua.execute("QuestFrame.shown = false panels.left = nil")
tick()
check("with no window the stick is not listened to", pad.stick is False)

# A drop-down list comes before the window it dropped from.
lua.execute("""
panels.left = GossipFrame GossipFrame.shown = true
openMenu = CreateFrame("Frame")
choice = button(openMenu, "Choice", 10, 10)
""")
tick()
check("a drop-down list is used first", name() == "Choice")
lua.execute("openMenu = nil")
tick()
check("then the window again", name() == "Option1")
lua.execute("GossipFrame.shown = false panels.left = nil")
tick()
check("nothing went wrong while looking at windows",
      not any("could not read a window" in line for line in g.said.values()))

lua.execute("GossipFrame.shown = false panels.left = nil bagsOpen = false")
tick()
g.inCombat = True
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
check("a fight that starts with nothing open has B as Escape too, for a window opened during it",
      g.bound("PAD2") == g.bound("7") == "TOGGLEGAMEMENU")
g.inCombat = False
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")
tick()
check("and after it, with nothing open, B is Cancel again", g.bound("PAD2") is None and g.bound("7") is None)
g.barsOn = False
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_DISABLED")
check("bars off: a fight takes no key", g.bound("PAD2") is None and g.bound("7") is None)
g.barsOn = True
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")

for opened, closed in (("SomeWindow = window() SomeWindow.shown = true", "SomeWindow = nil"),
                       ("bagsOpen = true", "bagsOpen = false"),
                       ("openMenu = {}", "openMenu = nil")):
    lua.execute(opened)
    tick()
    escape = (g.bound("7"), g.bound("PAD2"), g.bound("PADDUP"))
    lua.execute(closed)
    tick()
    check(f"{opened.split()[0]}: B is Escape, with no buttons to move among",
          escape == ("TOGGLEGAMEMENU", "TOGGLEGAMEMENU", None) and g.bound("7") is None)
g.binds["7"] = "SOMETHINGELSE"
lua.execute("bagsOpen = true")
tick()
check("a key of your own on 7 is not taken", g.bound("7") is None and g.bound("PAD2") == "TOGGLEGAMEMENU")

# A grid of bag slots: a square at a time, by row and column.
lua.execute("""
barsOn, inCombat, openMenu, bagsOpen = true, false, nil, false
for _, frame in ipairs(frames) do if frame.name and _G[frame.name] == frame then frame.shown = false end end
panels = {}
ContainerFrameCombinedBags = window("ContainerFrameCombinedBags")
ContainerFrameCombinedBags.shown = true
grid = {}
local function slot(row, column)
    local b = button(ContainerFrameCombinedBags, nil, column * 42, 500 - row * 42)
    b.GetBagID, b.id = ContainerFrameItemButtonMixin.GetBagID, row * 10 + column
    grid[row * 10 + column] = b
    return b
end
slot(1, 3) slot(1, 4)                           -- a part row, on the right
slot(2, 1) slot(2, 2) slot(2, 3) slot(2, 4)
sidetab = button(ContainerFrameCombinedBags, "SomeSideTab", 230, 470)
used, moved, split, menus, later = {}, nil, nil, {}, {}
C_Container = {
    PickupContainerItem = function(bag, s) moved = s held = "item" end,
    SplitContainerItem = function(bag, s, n) split = n end,
    GetContainerItemInfo = function(bag, s)
        if s == 24 then return { itemID = 9, stackCount = 6, quality = 1, hyperlink = "Cloth" } end
        if s == 23 then return { itemID = 8, stackCount = 1, quality = 4, hyperlink = "Ring" } end
    end,
}
MenuUtil = { CreateContextMenu = function(owner, fill)
    local entries = {}
    fill(owner, { CreateTitle = function(_, t) entries.title = t end,
        CreateButton = function(_, text, fn) entries[#entries + 1] = { text = text, fn = fn } entries[text] = fn end })
    menus[#menus + 1] = entries
    return {}
end }
function CursorHasItem() return held ~= nil end
deleted = 0
function DeleteCursorItem() deleted = deleted + 1 held = nil end
""")
ticker.scripts.OnEvent(ticker, "PLAYER_REGEN_ENABLED")
tick()


def on(n):
    return g.rawequal(lit(), g.grid[n])


def move(way):
    named = g.named["StandardFocus" + way]
    named.scripts.OnClick(named)


def go(n):
    for _ in range(3):
        move("Up")
    for _ in range(5):
        move("Left")
    if n // 10 == 2:
        move("Down")
        for _ in range(3):
            move("Left")
    for _ in range(4):
        if not on(n):
            move("Right")


go(21)
move("Right")
check("right goes one square along the row", on(22))
move("Up")
check("up goes one row, to the nearest square of it", on(13))
move("Left")
check("left at the end of a part row stays put", on(13))
move("Down")
check("and down is the row below", on(23))
move("Right")
move("Right")
check("right at the end of a row reaches the side tab", g.rawequal(lit(), g.sidetab))
check("X and Y are only the items' on a slot", g.bound("PAD3") is None and g.bound("PAD4") is None)
go(24)
check("on a slot, X and Y are the item's", g.bound("PAD3") == "StandardItemMove" and g.bound("PAD4") == "StandardItemMore"
      and g.bound("5") == "StandardItemMove" and g.bound("6") == "StandardItemMore")


def hit(name):
    named = g.named[name]
    named.scripts.OnClick(named)


hit("StandardItemMore")
menu = g.menus[1]
check("Y offers move, a button, split and delete",
      [menu[i].text for i in range(1, 5)] == ["Move", "Bind", "Split in half", "Delete..."])
menu["Split in half"]()
check("split takes half", g.split == 3)
menu["Delete..."]()
lua.execute("for _, fn in ipairs(later) do fn() end later = {}")
ask = g.menus[2]
check("delete asks first, keep on top", "Cloth x6" in ask.title and ask[1].text == "Keep" and g.deleted == 0)
ask["Delete"]()
check("and then deletes that stack", g.deleted == 1 and g.moved == 24)
go(23)
hit("StandardItemMore")
check("a rare item is not deleted from here", g.menus[3]["Delete..."] is None and g.menus[3]["Move"] is not None)
hit("StandardItemMove")
tick()
check("X picks it up, and A then puts down", g.moved == 23 and g.bound("PAD1").endswith("LeftButton"))
lua.execute("held = nil")
tick()
lua.execute("""
list = window("SomeList") list.shown = true
button(list, "ListEntry", 400, 100)
openMenu = list
""")
tick()
lua.execute("openMenu, list.shown = nil, false")
tick()
check("when a list shuts, the glow is back on the item", on(23))

# Opening the bags: on the first item, not on the button above them.
lua.execute("ContainerFrameCombinedBags.shown = false")
tick()
lua.execute("topbutton = button(ContainerFrameCombinedBags, 'SomeJunkButton', 200, 600) ContainerFrameCombinedBags.shown = true")
tick()
check("the bags open on their first item", on(13))

# A trigger held in the bags: the glow goes to the buttons over them, and back when it is let go.
lua.execute("junk = button(ContainerFrameCombinedBags, 'StandardBagsJunkButton', 84, 560)"
            " junk.standardByTrigger = 'Clean up'"
            " sorter = button(ContainerFrameCombinedBags, 'BagItemAutoSortButton', 126, 560)")
tick()
go(23)
for held, mods in (("shift", "SHIFT-"), ("alt", "ALT-")):
    lua.execute(held + " = true")
    tick()
    check(held + " held: the glow is on the junk button", g.rawequal(lit(), g.junk) and g.Standard.swapped)
    check(held + " held: the D-pad and A are the glow's, trigger and all",
          g.bound(mods + "PADDRIGHT") == "StandardFocusRight" and g.bound(mods + "PADDUP") == "StandardFocusUp"
          and g.bound(mods + "PAD1") == "StandardSelectButton:LeftButton"
          and g.bound(mods + "8") == "StandardSelectButton:LeftButton" and g.bound("PAD3") is None)
    move("Right")
    check(held + " held: right is the sort button", g.rawequal(lit(), g.sorter))
    move("Down")
    check(held + " held: down does not leave the buttons", g.rawequal(lit(), g.sorter))
    tick()
    check(held + " still held: the glow stays where it was put", g.rawequal(lit(), g.sorter))
    lua.execute(held + " = false")
    tick()
    check(held + " let go: the glow is back on the same square", on(23) and g.bound(mods + "PADDUP") is None
          and g.bound("PAD3") == "StandardItemMove" and not g.Standard.swapped)
lua.execute("junk.shown, sorter.shown = false, false shift = true")
tick()
check("a window without those buttons is left as it is", on(23) and g.bound("SHIFT-PADDUP") is None)
lua.execute("shift = false")
tick()
lua.execute("price = button(ContainerFrameCombinedBags, 'StandardAuctionSortPrice', 84, 560)"
            " price.standardByTrigger = true alt = true")
tick()
check("a trigger goes to what a list of ours is sorted by", g.rawequal(lit(), g.price))
lua.execute("alt = false")
tick()
lua.execute("price.shown = false")
tick()

# Two windows: a shop and the bags.
lua.execute("""
for _, frame in ipairs(frames) do if frame.name and _G[frame.name] == frame then frame.shown = false end end
panels, bagsOpen, openMenu = {}, false, nil
C_Item.GetItemSpell, C_Item.IsEquippableItem = function() end, function(id) return id == 8 end
junkHeld = false
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end
C_Container.GetContainerItemInfo = function(bag, s)
    if s == 24 then return { itemID = 9, stackCount = 6, quality = 1 } end
    if s == 23 then return { itemID = 8, stackCount = 1, quality = 2 } end
    if s == 1 and junkHeld then return { itemID = 7, stackCount = 1, quality = 0 } end
end
MerchantFrame.shown = false
panels.left = MerchantFrame
""")
tick()


def hints():
    """What the bar says, as "key+key word" for each prompt; greyed ones are marked."""
    bar = g.named["StandardHints"]
    if bar is None or not bar.shown:
        return []
    return ["+".join(p[i] for i in range(1, len(p) + 1)) + " " + p["word"] + (" (grey)" if p["off"] else "")
            for p in bar.prompts.values()]


def says(word, key):
    return f"{key} {word}" in hints()


lua.execute("ContainerFrameCombinedBags.shown = true junk = nil"
            " for _, b in ipairs(ContainerFrameCombinedBags.children) do b.shown = true end"
            " for _, b in ipairs(MerchantFrame.children) do b.shown = true end"
            " for _, b in ipairs(ContainerFrameCombinedBags.children) do b.x = b.x + 600 end"  # beside the shop
            " sellall = button(MerchantFrame, 'MerchantSellAllJunkButton', 250, 100)"
            " MerchantFrame.shown = true")
tick()
check("a vendor starts on selling the junk", name() == "MerchantSellAllJunkButton" and says("Sell junk", "a"))
check("the strip says what else can be done: close, and the next window",
      says("Close", "b") and says("Next window", "lt+lb"))
check("a trigger and a shoulder are ours with two windows up",
      g.bound("SHIFT-PADRSHOULDER") == "StandardWindowNext" and g.bound("ALT-9") == "StandardWindowPrevious")
press("PADDLEFT")
check("the D-pad goes on among the goods, not across to the bags", name().startswith("Merchant"))
for _ in range(4):
    press("PADDLEFT")
for _ in range(4):
    press("PADDUP")
check("the goods say Buy", name() == "MerchantItem1ItemButton" and says("Buy", "a"))
hit("StandardWindowNext")
check("a trigger and a shoulder go to the bags", g.rawequal(lit().parent, g.ContainerFrameCombinedBags))
press("PADDDOWN")
check("an item says what A does here, and X and Y", says("Sell", "a") and says("Move", "x") and says("More", "y"))
hit("StandardWindowNext")
check("and back to the shop, where the glow was", name() == "MerchantItem1ItemButton")
hit("StandardWindowNext")
check("and to the bags again, on the same item", on(23))

# The tip bar goes where it covers no other window: bags at the foot of the screen, a tall window behind them.
lua.execute("UIParent.rect = { 0, 0, 2560, 1440 } ContainerFrameCombinedBags.rect = { 1855, 20, 645, 660 }")
tick()
check("with no room under its window the bar goes over it", "BOTTOM" in list(g.named["StandardHints"].points.keys()))
lua.execute("MerchantFrame.rect = { 1300, 420, 965, 855 }")
tick()
check("and beside it where over it lies another window",
      "BOTTOMRIGHT" in list(g.named["StandardHints"].points.keys()))
lua.execute("""MerchantFrame.rect = nil ContainerFrameCombinedBags.rect = { 800, 600, 645, 660 }
hanging = CreateFrame("Button") hanging.rect = { 820, 570, 90, 30 }
ContainerFrameCombinedBags.Tabs = { hanging }""")
tick()
bar = g.named["StandardHints"]
check("under a window with tabs hanging from it, the bar goes under the tabs",
      "TOP" in list(bar.points.keys()) and bar.down == -34)
lua.execute("UIParent.rect, ContainerFrameCombinedBags.rect, ContainerFrameCombinedBags.Tabs = nil, nil, nil")
tick()
lua.execute("MerchantFrame.shown = false panels.left = nil")
tick()
check("with the shop shut, gear says Equip", says("Equip", "a"))
press("PADDRIGHT")
check("and what nothing can be done with says only what X and Y do", not any(h.startswith("a ") for h in hints()) and says("Move", "x"))
check("one window: a trigger and a shoulder are nothing of ours", g.bound("SHIFT-PADRSHOULDER") is None)
lua.execute("ContainerFrameCombinedBags.shown = false")
tick()
check("no window, no strip", hints() == [])

# A trainer: the list, and Train under it.
lua.execute("""
ClassTrainerFrame = window("ClassTrainerFrame") ClassTrainerFrame.shown = true panels.left = ClassTrainerFrame
services = CreateFrame("Frame") services.parent = ClassTrainerFrame
ClassTrainerFrame.children[#ClassTrainerFrame.children + 1] = services
skills = {}
for i = 1, 3 do skills[i] = button(services, "Skill" .. i, 100, 400 - i * 20) skills[i].money = {} end
-- The game marks the skill that Train teaches.
function choose(n)
    for i, skill in ipairs(skills) do
        skill.selectedTex = { IsShown = function() return i == n end }
    end
end
choose(1)
ClassTrainerTrainButton = button(ClassTrainerFrame, "ClassTrainerTrainButton", 100, 100)
""")
tick()
check("at a trainer, X trains the chosen skill", name() == "Skill1" and g.bound("PAD3") == "StandardActButton"
      and g.rawequal(g.named["StandardActButton"].attributes.clickbutton, g.ClassTrainerTrainButton)
      and says("Train", "x"))
press("PADDDOWN")
check("on any other skill X does nothing and says nothing, so the wrong one is never bought",
      name() == "Skill2" and g.bound("PAD3") is None and not any(h.startswith("x ") for h in hints()))
lua.execute("choose(2)")
tick()
check("until that one is chosen", g.bound("PAD3") == "StandardActButton" and says("Train", "x"))
select = g.named["StandardSelectButton"]
select.scripts.PostClick(select)
check("and picking a skill goes on to Train", name() == "ClassTrainerTrainButton" and says("Train", "a"))
lua.execute("ClassTrainerFrame.shown = false panels.left = nil")
tick()

# A spell in the spellbook, and Y.
lua.execute("""
bound_items, pickedUp = {}, {}
Standard.Bind = function(item) bound_items[#bound_items + 1] = item end
Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 }, SpellBookItemType = { Spell = 1 } }
C_SpellBook = {
    GetSpellBookItemInfo = function(slot)
        return { name = "Frostbolt", iconID = 5, itemType = 1, isPassive = slot == 2 }
    end,
    PickupSpellBookItem = function(slot, bank) pickedUp[#pickedUp + 1] = slot end,
}
GetMacroInfo = function() end
PlayerSpellsFrame.children = {}
PlayerSpellsFrame.shown = true panels.center = PlayerSpellsFrame
for i = 1, 2 do
    local row = CreateFrame("Frame") row.parent = PlayerSpellsFrame row.slotIndex, row.spellBank = i, 0
    PlayerSpellsFrame.children[i] = row
    button(row, "Book" .. i, 100 * i, 300)
end
""")
tick()
check("on a spell Y puts it on a button", name() == "Book1" and g.bound("PAD4") == "StandardItemMore"
      and g.bound("PAD3") is None and says("Cast", "a") and says("Bind", "y"))
check("and says it holds Y, so that interact leaves it alone",
      g.Standard.taken["PAD4"] and g.Standard.taken["6"] and not g.Standard.taken["PAD3"])
hit("StandardItemMore")
g.bound_items[1].pickup()
check("by name, picked up from the book", g.bound_items[1].title == "Frostbolt" and list(g.pickedUp.values()) == [1])
press("PADDRIGHT")
check("a spell that is only ever on has neither", name() == "Book2" and g.bound("PAD4") is None
      and not any("Cast" in h for h in hints()))
lua.execute("PlayerSpellsFrame.shown = false panels.center = nil")
tick()

# A spell on the professions page, and anything else the mouse can drag.
lua.execute("""
pickedUp, bound_items, held = {}, {}, nil
GetCursorInfo = function() return held end
ClearCursor = function() held = nil end
book = window("ProfBook") UISpecialFrames[#UISpecialFrames + 1] = "ProfBook"
page = CreateFrame("Frame") page.parent = book page.spellOffset = 10
book.children[#book.children + 1] = page
prof = button(page, "ProfSpell", 100, 300) prof.id = 1
prof.UpdateDragSpell = function() end
prof.GetID = function(self) return self.id end
thing = button(book, "Thing", 200, 300)
thing:SetScript("OnDragStart", function() held = "item" end)
coin = button(book, "Coin", 300, 300)
coin:SetScript("OnDragStart", function() held = "money" end)
book.shown = true
""")
tick()
print("DEBUG", name(), g.bound("PAD4"), hints())
check("a spell on the professions page takes Y", name() == "ProfSpell" and g.bound("PAD4") == "StandardItemMore"
      and says("Bind", "y"))
hit("StandardItemMore")
g.bound_items[1].pickup()
check("picked up from its place in the book", list(g.pickedUp.values()) == [11])
press("PADDRIGHT")
check("so does anything the mouse can drag", name() == "Thing" and says("Bind", "y"))
hit("StandardItemMore")
g.bound_items[2].pickup()
check("by the game's own drag", g.held == "item")
lua.execute("held = nil")
press("PADDRIGHT")
hit("StandardItemMore")
g.bound_items[3].pickup()
check("and what no button takes is put back", name() == "Coin" and g.held is None)
lua.execute("book.shown = false GetCursorInfo = function() end")
tick()

# A submenu.
lua.execute("""
openMenu = CreateFrame("Frame") lootLine = button(openMenu, "Loot method", 10, 40)
""")
g.callbacks["MenuProxy.OnShow"](None, g.openMenu)
tick()
lua.execute("""
under = CreateFrame("Frame") button(under, "Free for all", 200, 40) button(under, "Group loot", 200, 20)
""")
g.callbacks["MenuProxy.OnShow"](None, g.under)
tick(1)
check("a submenu that opens takes the glow", name() == "Free for all")
press("PADDLEFT")
check("and the list it came from can be gone back to", name() == "Loot method")
g.callbacks["MenuProxy.OnHide"](None, g.under)
g.callbacks["MenuProxy.OnHide"](None, g.openMenu)
lua.execute("openMenu = nil")
tick()

# A tip that comes up on its own.
lua.execute("""
tipFrame = CreateFrame("Frame") tipFrame.OkayButton = button(tipFrame, "TipOkay", 10, 10)
HelpTip = { framePool = { EnumerateActive = function()
    local done = false
    return function() if done or not tipFrame.shown then return nil end done = true return tipFrame end
end } }
""")
tick(1)
check("with a tip up B closes it, and the D-pad and A stay the bars'",
      g.bound("PAD2") == g.bound("7") or g.bound("PAD2") == "StandardDismissButton")
check("by the tip's own button", g.bound("PAD2") == "StandardDismissButton" and g.bound("PADDUP") is None
      and g.bound("PAD1") is None
      and g.rawequal(g.named["StandardDismissButton"].attributes.clickbutton, g.tipFrame.OkayButton)
      and says("Close", "b"))
lua.execute("tipFrame.shown = false")
tick(1)
check("and B is Cancel again once it has gone", g.bound("PAD2") is None and hints() == [])

# A square of ours with its own word for A, and a list of its own on Y.
lua.execute("""
HelpTip = nil
slotWindow = window("SlotWindow") UISpecialFrames[#UISpecialFrames + 1] = "SlotWindow"
asked_menu = 0
slotButton = button(slotWindow, "SlotButton", 100, 100)
slotButton.standardWord = function() return "Pick up" end
slotButton.standardMenu = function() return function() asked_menu = asked_menu + 1 end end
slotWindow.shown = true
""")
tick()
check("such a square says what A does, and offers More",
      says("Pick up", "a") and says("More", "y") and g.bound("PAD4") == "StandardItemMore")
lua.execute("slotWindow.shown = false")
tick()

# A popup of ours over a window: the glow is its alone, and goes back where it was afterwards.
lua.execute("""
bookWindow = window("BookWindow") UISpecialFrames[#UISpecialFrames + 1] = "BookWindow"
firstSquare = button(bookWindow, "FirstSquare", 100, 200)
petSquare = button(bookWindow, "PetSquare", 100, 100)
padWindow = window("PadWindow")
round = button(padWindow, "RoundSquare", 120, 120)
round.standardStart = true
Standard.AddPopup("PadWindow")
bookWindow.shown = true
""")
tick()
lua.execute("Standard.MoveFocus(0, -1)")
tick()
lua.execute("padWindow.shown = true")
tick()
lit = [f for f in g.frames.values()
       if f.shown is not False and f.points and g.rawequal(f.points["TOPLEFT"], g.round)]
check("a popup of ours takes the glow", len(lit) == 1)
lua.execute("padWindow.shown = false Standard.Light(petSquare)")
tick()
check("and it goes back to the square that opened it",
      g.rawequal(lit[0].points["TOPLEFT"], g.petSquare))
lua.execute("bookWindow.shown = false")
tick()

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
