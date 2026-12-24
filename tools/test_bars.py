"""Runs Standard/Core.lua and Bars.lua in Lua 5.1 against a small stand-in for the game.

Run from the project folder:  python tools/test_bars.py
The stand-in for the game's own frames has no SetScale, SetPoint, Show or Hide, so using one of
those on them fails here. It cannot detect taint; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
sources = [(name, (root / "Standard" / name).read_text(encoding="utf-8")) for name in ("Core.lua", "Bars.lua")]

STUBS = r"""
printed = {}
function print(...) printed[#printed + 1] = table.concat({...}, " ") end
function geterrorhandler() return error end
inCombat, ctrl, alt, shift = false, false, false, false
function InCombatLockdown() return inCombat end
function IsControlKeyDown() return ctrl end
function IsAltKeyDown() return alt end
function IsShiftKeyDown() return shift end
C_Timer = { After = function(_, fn) fn() end }
SlashCmdList = {}

local function nothing() end
local function widget()
    local w = { shown = true }
    w.SetDesaturated = nothing
    w.SetPoint, w.SetAllPoints, w.SetHeight, w.SetWidth, w.SetSize = nothing, nothing, nothing, nothing, nothing
    w.SetColorTexture = nothing
    function w:SetTexture(t) self.texture = t end
    function w:SetAtlas(a) self.atlas = a end
    function w:SetText(t) self.value = t end
    function w:SetTextColor(r, g, b) self.colour = { r, g, b } end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetShown(s) self.shown = s and true or false end
    return w
end

frames = {}
function CreateFrame(kind, name, parent, template)
    local f = { kind = kind, name = name, template = template, events = {}, scripts = {}, attributes = {},
                shown = true, strings = {} }
    function f:SetAllPoints(to) self.covered = to end
    f.EnableMouse = nothing
    function f:RegisterEvent(e) self.events[e] = true end
    function f:UnregisterEvent(e) self.events[e] = nil end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:SetPoint(p, to) if type(to) == "table" then self.anchor, self.corner = to, p end end
    function f:SetShown(s) self.shown = s and true or false end
    function f:IsShown() return self.shown end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:CreateTexture()
        local t = widget()
        self.textures = self.textures or {}
        self.textures[#self.textures + 1] = t
        return t
    end
    function f:CreateFontString() local t = widget() self.strings[#self.strings + 1] = t return t end
    f.SetFrameStrata, f.SetFrameLevel, f.SetSize, f.RegisterForClicks = nothing, nothing, nothing, nothing
    frames[#frames + 1] = f
    return f
end

UIParent = { scale = 0.64 }
function UIParent:GetScale() return self.scale end
function UIParent:GetEffectiveScale() return self.scale end
function UIParent:GetWidth() return 2000 end
function UIParent:SetScale(s) self.scale = s end
GameTooltip = { SetOwner = nothing, SetText = nothing, Show = nothing, Hide = nothing }

-- A frame belonging to the game. Positions are only needed by the bar 4 step.
local function gameFrame(mouse, children, left, bottom, extra)
    local f = extra or {}
    f.alpha, f.mouse, f.visible = 1, mouse, true
    function f:IsForbidden() return false end
    function f:IsProtected() return false end
    function f:GetChildren() return unpack(children or {}) end
    function f:SetAlpha(a) self.alpha = a end
    function f:IsMouseEnabled() return self.mouse end
    function f:EnableMouse(m) self.mouse = m end
    function f:IsVisible() return self.visible end
    function f:GetLeft() return left or 0 end
    function f:GetRight() return (left or 0) + 40 end
    function f:GetBottom() return bottom or 0 end
    function f:GetTop() return (bottom or 0) + 40 end
    function f:GetEffectiveScale() return 0.5 end
    function f:GetWidth() return self.width or 400 end
    function f:GetHeight() return self.height or 20 end
    return f
end

local function hotKey()
    local k = { alpha = 1, red = 0.6, green = 0.6 }
    function k:SetAlpha(a) self.alpha = a end
    function k:GetVertexColor() return self.red, self.green, 0.6 end
    return k
end

microButton, bagSlot = gameFrame(true), gameFrame(true)
MainMenuMicroButton = gameFrame(true)
MicroMenu = gameFrame(false)
function MicroMenu:GetChildren()
    if MainMenuMicroButton.parent == self then return microButton, MainMenuMicroButton end
    return microButton
end
do -- the game's own Game Menu button, with what moving it needs
    local b = MainMenuMicroButton
    b.parent, b.points = MicroMenu, { { "LEFT", microButton, "RIGHT", 1, 0 } }
    b.strata, b.level = "LOW", 3
    function b:GetParent() return self.parent end
    function b:SetParent(p) self.parent = p end
    function b:GetNumPoints() return #self.points end
    function b:GetPoint(i) if self.points[i] then return unpack(self.points[i]) end end
    function b:ClearAllPoints() self.points = {} end
    function b:SetPoint(...) self.points[#self.points + 1] = { ... } end
    function b:SetAllPoints(to) self.points = { { "TOPLEFT", to }, { "BOTTOMRIGHT", to } } end
    function b:GetFrameStrata() return self.strata end
    function b:SetFrameStrata(v) self.strata = v end
    function b:GetFrameLevel() return self.level end
    function b:SetFrameLevel(v) self.level = v end
end
BagsBar = gameFrame(false, { bagSlot })
MainMenuBarBackpackButton = gameFrame(true)
MainActionBar = gameFrame(true, nil, 190, 10, { system = 0, systemIndex = 1 })
MultiBarBottomLeft = gameFrame(true, nil, 200, 70, { system = 0, systemIndex = 2 })
MultiBarBottomRight = gameFrame(true, nil, 800, 70, { system = 0, systemIndex = 3 })
MultiBarRight = gameFrame(true, nil, 1500, 400, { system = 0, systemIndex = 4 })
StanceBar = gameFrame(true, nil, 0, 0, { system = 0, systemIndex = 11 })
PetActionBar = gameFrame(true, nil, 0, 0, { system = 0, systemIndex = 12 })
MainStatusTrackingBarContainer = gameFrame(true, nil, 0, 0, { system = 1, systemIndex = 1 })
SwingTimerMainHandFrame = gameFrame(true, nil, 0, 0, { system = 2, systemIndex = 1 })
SwingTimerOffHandFrame = gameFrame(true, nil, 0, 0, { system = 2, systemIndex = 2 })
SwingTimerRangedFrame = gameFrame(true, nil, 0, 0, { system = 2, systemIndex = 3 })
PlayerCastingBarFrame = gameFrame(true, nil, 0, 0, { system = 3 })
MainActionBar.BorderArt = gameFrame(false)
dividers = { gameFrame(false), gameFrame(false) }
MainActionBar.HorizontalDividersPool = { EnumerateActive = function()
    local i = 0
    return function() i = i + 1 return dividers[i] end
end }
for _, prefix in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton" }) do
    for n = 1, 12 do _G[prefix .. n] = gameFrame(true, nil, 0, 0, { HotKey = hotKey() }) end
end
ActionButton1 = gameFrame(true, nil, 200, 12, { HotKey = hotKey() })
ActionButton12 = gameFrame(true, nil, 700, 12, { HotKey = hotKey() })
MultiBarBottomRightButton1 = gameFrame(true, nil, 800, 72, { HotKey = hotKey() })
MultiBarBottomLeftButton1 = gameFrame(true, nil, 222, 72, { HotKey = hotKey() })

binds = { ["1"] = "ACTIONBUTTON1", ["ALT-1"] = "MULTIACTIONBAR1BUTTON1", ["BUTTON4"] = "ACTIONBUTTON12",
          ["CTRL-1"] = "BONUSACTIONBUTTON1", ["SHIFT-BUTTON3"] = "PINGATTACK",
          ["SPACE"] = "JUMP", ["ESCAPE"] = "TOGGLEGAMEMENU", ["F"] = "INTERACTTARGET", ["5"] = "ACTIONBUTTON5",
          ["C"] = "TOGGLECHARACTER0", ["L"] = "TOGGLEQUESTLOG", ["N"] = "TOGGLETALENTS" }
original = {}
for k, v in pairs(binds) do original[k] = v end
selfCast, saves, reloads = "ALT", 0, 0
function ReloadUI() reloads = reloads + 1 end
function GetBindingKey(command)
    local keys = {}
    for k, c in pairs(binds) do if c == command then keys[#keys + 1] = k end end
    table.sort(keys)
    return unpack(keys)
end
function SetBinding(key, command) binds[key] = command return true end
function SaveBindings() saves = saves + 1 end
function GetCurrentBindingSet() return 1 end
function GetModifiedClick() return selfCast end
function SetModifiedClick(_, key) selfCast = key end
function UnitName() return "Tester" end

drivers, overrides = {}, {} -- overrides[owner][key]
function SecureHandlerSetFrameRef(f, label, to) f.refs = f.refs or {} f.refs[label] = to end
function RegisterStateDriver(f, state, cond) drivers[f] = cond f.driven = state end
function UnregisterStateDriver(f, state) f.driven = nil end
function SetOverrideBinding(owner, _, key, command) overrides[owner] = overrides[owner] or {} overrides[owner][key] = command end
function ClearOverrideBindings(owner) overrides[owner] = nil end
function GetBindingAction(key, checkOverride)
    if checkOverride then
        for _, keys in pairs(overrides) do if keys[key] then return keys[key] end end
    end
    return binds[key] or ""
end
-- Runs a secure state snippet the way the game would.
function runState(f, value)
    local handle = {}
    function handle:ClearBindings() ClearOverrideBindings(f) end
    function handle:GetAttribute(k) return f.attributes[k] end
    function handle:GetFrameRef(label)
        local to = f.refs and f.refs[label]
        return to and { SetAttribute = function(_, k, v) to.attributes[k] = v end }
    end
    function handle:SetBinding(priority, key, command) SetOverrideBinding(f, priority, key, command) end
    assert(loadstring("local self, stateid, newstate = ...\n" .. f.attributes["_onstate-use"]))(handle, "use", value)
end
-- Units in front of the player: nil, or { guid = , hostile = , dead = }. An object has no unit (exists = false).
units = {}
function UnitExists(u) return units[u] ~= nil and units[u].exists ~= false end
function UnitGUID(u) return units[u] and units[u].guid end
function UnitCanAttack(_, u) return units[u] ~= nil and units[u].hostile == true end
function UnitIsDead(u) return units[u] ~= nil and units[u].dead == true end
pad = nil
C_GamePad = { GetActiveDeviceID = function() return pad and 1 end,
              GetDeviceMappedState = function() return pad and { labelStyle = pad } end }
cvars = { softTargetInteract = "1", softTargetEnemy = "1", autoRangedCombat = "0", InputDeviceInterfaceStyle = "0",
          GamePadEnable = "0", GamePadEmulateShift = "PADLTRIGGER", GamePadEmulateCtrl = "none",
          GamePadEmulateAlt = "none", GamePadCursorAutoEnable = "1", GamePadCursorLeftClick = "PADRTRIGGER",
          GamePadCursorRightClick = "PADRSHOULDER" }
function GetCVar(name) return cvars[name] end
function SetCVar(name, value) cvars[name] = tostring(value) end
loaded = {}
C_AddOns = { LoadAddOn = function(name) loaded[name] = true end }
UISpecialFrames, panels, bagsOpen, openMenu = { "SomeWindow" }, {}, false, nil
function GetUIPanel(area) return panels[area] end
function IsAnyBagOpen() return bagsOpen end
Menu = { GetManager = function() return { GetOpenMenu = function() return openMenu end } end }
toggles = { true, true, true, false, false, false, false }
function GetActionBarToggles() return unpack(toggles) end
function SetActionBarToggles(...) toggles = { ... } end

Enum = { SoftTargetEnableFlags = { Gamepad = 1, Any = 3 }, InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 },
         EditModeSystem = { ActionBar = 0, StatusTrackingBar = 1, SwingTimer = 2, CastBar = 3, MainActionBarEndCap = 4 },
         EditModeMainActionBarEndCapSystemIndices = { EndCapLeft = 1, EndCapRight = 2 }, EditModeLayoutType = { Preset = 0, Account = 1 },
         EditModeActionBarSetting = { Orientation = 0, NumRows = 1, IconSize = 3, IconPadding = 4 },
         ActionBarOrientation = { Horizontal = 0, Vertical = 1 } }
style = 0
EditModeManagerFrame = { layoutInfo = {}, IsShown = function() return false end }
C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }

-- Edit Mode: two built-in layouts, then the saved ones. The player starts on a built-in one.
local function other(kind, index)
    local names = { status = "StatusTrackingBar", swing = "SwingTimer", cast = "CastBar", cap = "MainActionBarEndCap" }
    return { system = Enum.EditModeSystem[names[kind]],
        systemIndex = index, settings = {}, anchorInfo = {}, isInDefaultPosition = true }
end
local function actionBar(index, settings)
    return { system = 0, systemIndex = index, settings = settings or {}, anchorInfo = {}, isInDefaultPosition = true }
end
local function layout(name, kind)
    return { layoutName = name, layoutType = kind, systems = {
        actionBar(1, { { setting = 3, value = 7 } }), actionBar(2), actionBar(11), actionBar(12),
        other("status", 1), other("status", 2), other("swing", 1), other("swing", 2), other("swing", 3),
        other("cast"), other("cap", 1), other("cap", 2),
        actionBar(3, { { setting = 3, value = 7 } }),
        actionBar(4, { { setting = 0, value = 1 }, { setting = 3, value = 5 } }),
    } }
end
stored = { layout("Default", 1) }
activeLayout, wrote, added, activated = 1, nil, nil, nil
C_EditMode = { GetLayouts = function() return { activeLayout = activeLayout, layouts = { unpack(stored) } } end,
               SaveLayouts = function(info) wrote = info end,
               OnLayoutAdded = function(i) added = i end,
               SetActiveLayout = function(i) activated = i end }
EditModePresetLayoutManager = { GetCopyOfPresetLayouts = function() return { layout("Modern", 0), layout("Classic", 0) } end }
"""

failures = []


def check(label, condition):
    print(("pass  " if condition else "FAIL  ") + label)
    if not condition:
        failures.append(label)


def load_addon(in_combat=False, before=""):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS + before)
    g = lua.globals()
    g.inCombat = in_combat
    for name, source in sources:
        g.loadstring(source, name)("Standard")
        if name == "Core.lua":  # Grid.lua has its own checks; here just note who asks it
            lua.execute("closers = {} Standard.CloseMenusWith = function(b) closers[#closers + 1] = b end")
            lua.execute("glowing = {} Standard.Glow = function(f) glowing[f] = true end")  # Window.lua's
            lua.execute("Standard.DPadPicture = function(f) local t = f:CreateTexture() t.back = f:CreateTexture() "
                        "return t end")

    def fire(event, arg=None):
        for frame in list(g.frames.values()):
            if frame.events[event]:
                frame.scripts.OnEvent(frame, event, arg)

    fire("ADDON_LOADED", "Standard")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD")
    return lua, g, fire


PREFIXES = ("ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton")


def ours(g, **match):
    return [f for f in g.frames.values() if all(getattr(f, k) == v for k, v in match.items())]


def button_of(g, target):
    """The name of the game button that one of our frames sits on."""
    for prefix in PREFIXES:
        for n in range(1, 13):
            if g.rawequal(target, g[prefix + str(n)]):
                return prefix + str(n)


def outlined(g):
    return sorted(button_of(g, f.anchor) for f in g.frames.values()
                  if f.anchor is not None and f.shown and f.text is None and f.icons is None
                  and button_of(g, f.anchor))


def covered(g):
    return sorted(button_of(g, f.covered) for f in g.frames.values()
                  if f.covered is not None and f.shown and f.template is None)


def click_buttons(g):
    """Our secure buttons on top of the icons, by the game button they sit on."""
    return {button_of(g, f.covered): f for f in g.frames.values()
            if f.covered is not None and f.template == "SecureActionButtonTemplate"}


def clickable(g):
    return sorted(name for name, f in click_buttons(g).items() if f.shown)


def labels(g):
    return {button_of(g, f.anchor): f for f in g.frames.values() if f.text is not None}


def tags(g):
    return [f for f in g.frames.values() if f.icons is not None]


def icons(g):
    """Atlas names of the controller pictures on the outlines that are showing."""
    return sorted(f.icon.atlas for f in g.frames.values()
                  if f.anchor is not None and f.shown and f.icon is not None)


def bar(prefix):
    return sorted(prefix + str(n) for n in range(1, 13))


COVERS = sorted(["ActionButton5", "ActionButton6", "ActionButton7", "ActionButton8", "ActionButton9",
                 "ActionButton10",
                 "ActionButton11", "ActionButton12", "MultiBarBottomLeftButton11", "MultiBarBottomLeftButton12",
                 "MultiBarBottomRightButton11", "MultiBarBottomRightButton12", "MultiBarRightButton11",
                 "MultiBarRightButton12"])

lua, g, fire = load_addon()
slash = g.SlashCmdList["STANDARD"]
ticker = [f for f in g.frames.values() if f.scripts.OnUpdate is not None][0]
binds = g.binds

check("menu and bags bars are see-through", g.MicroMenu.alpha == 0 and g.BagsBar.alpha == 0)
check("and cannot be clicked", g.microButton.mouse is False and g.bagSlot.mouse is False)
check("no buttons of ours are left in the corner",
      not [f for f in ours(g, kind="Button") if f.template is None and f.anchor is not None
           and g.rawequal(f.anchor, g.UIParent)]
      and not [f for f in ours(g, template="SecureActionButtonTemplate") if f.attributes.type == "click"])


def in_menu_bar():
    b = g.MainMenuMicroButton
    return (g.rawequal(b.parent, g.MicroMenu) and len(b.points) == 1 and b.points[1][1] == "LEFT"
            and b.alpha == 1 and (b.strata, b.level) == ("LOW", 3))


lua.execute("middle = { GetFrameLevel = function() return 7 end }")


def over_the_middle():
    b = g.MainMenuMicroButton
    return (g.rawequal(b.parent, g.middle) and g.rawequal(b.points[1][2], g.middle)
            and b.alpha == 0 and b.mouse is True and b.level == 12)


check("the game's Game Menu button stays put until the menus on Start open",
      g.rawequal(g.MainMenuMicroButton.parent, g.MicroMenu))
g.Standard.PlaceGameMenuButton(g.middle)
check("then it sits unseen over their middle square, as its child", over_the_middle())
g.Standard.PlaceGameMenuButton(g.middle)
check("asked again, it stays", over_the_middle())
# Set up at login, without a command.
check("number keys per bar", binds["1"] == "ACTIONBUTTON1" and binds["SHIFT-1"] == "MULTIACTIONBAR1BUTTON1"
      and binds["ALT-1"] == "MULTIACTIONBAR2BUTTON1" and binds["ALT-SHIFT-1"] == "MULTIACTIONBAR3BUTTON1")
check("the controller's actions on 5-8", binds["5"] == "INTERACTTARGET"
      and binds["6"] == "CLICK StandardInspectButton:LeftButton" and binds["8"] == "JUMP"
      and binds["7"] == "CLICK GamepadMainActionBarFramePageUnitTopCenteredAnchorTopBarActionButton7:LeftButton")
FOOD = "CLICK StandardFoodButton:LeftButton"
START = "CLICK StandardStartButton:LeftButton"
windows = {"": ("OPENALLBAGS", START), "SHIFT-": ("TOGGLEQUESTLOG", FOOD),
           "ALT-": ("TOGGLEPROFESSIONBOOK", "TOGGLESPELLBOOK"),
           "ALT-SHIFT-": ("TOGGLETALENTS", "TOGGLECHARACTER0")}
check("Select is - and Start is =, with each trigger",
      all(binds[mod + "-"] == select and binds[mod + "="] == start
          and binds[mod + "PADBACK"] == select and binds[mod + "PADFORWARD"] == start
          for mod, (select, start) in windows.items()))
check("Ctrl+1 to 0 are the pet bar's, and Ctrl does nothing else of ours",
      [binds["CTRL-1"], binds["CTRL-0"]] == ["BONUSACTIONBUTTON1", "BONUSACTIONBUTTON10"]
      and binds["CTRL--"] is None and binds["CTRL-BUTTON4"] is None)
check("the group finder is loaded so its key works", g.loaded["Blizzard_GroupFinder_VanillaStyle"])
check("Space, Escape, F and C keep working",
      (binds["SPACE"], binds["ESCAPE"], binds["F"], binds["C"])
      == ("JUMP", "TOGGLEGAMEMENU", "INTERACTTARGET", "TOGGLECHARACTER0"))
check("controller 1-8 with nothing held are the same as keys 1-8",
      all(binds[pad] == binds[str(n)] for n, pad in enumerate(
          ("PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1"), 1)))
check("triggers: the pad does what Shift and Alt do",
      binds["SHIFT-PAD1"] == binds["SHIFT-8"] and binds["ALT-PADDLEFT"] == binds["ALT-1"]
      and binds["ALT-SHIFT-PAD4"] == binds["ALT-SHIFT-6"] and binds["SHIFT-PADLSHOULDER"] == binds["SHIFT-9"]
      and binds["ALT-PADRSHOULDER"] == binds["ALT-0"])
check("shoulders alone target: pad, 9 / 0 and the mouse's back and forward",
      [binds[k] for k in ("PADLSHOULDER", "9", "BUTTON4")] == ["TARGETNEARESTFRIEND"] * 3
      and [binds[k] for k in ("PADRSHOULDER", "0", "BUTTON5")] == ["TARGETNEARESTENEMY"] * 3)
check("with a trigger the mouse buttons are that bar's shoulders",
      [binds[k] for k in ("SHIFT-BUTTON4", "ALT-BUTTON5", "ALT-SHIFT-BUTTON4")]
      == ["MULTIACTIONBAR1BUTTON9", "MULTIACTIONBAR2BUTTON10", "MULTIACTIONBAR3BUTTON9"])
check("the right stick click pings, and G is left alone",
      binds["PADRSTICK"] == "TOGGLEPINGLISTENER" and binds["G"] is None)
check("game settings set, no reload needed",
      (g.cvars.softTargetInteract, g.cvars.softTargetEnemy, g.cvars.autoRangedCombat) == ("3", "3", "1")
      and (g.cvars.GamePadEnable, g.cvars.GamePadEmulateShift, g.cvars.GamePadEmulateAlt,
           g.cvars.GamePadEmulateCtrl) == ("1", "PADLTRIGGER", "PADRTRIGGER", "none") and g.reloads == 0)
check("the game's stick cursor is off, so it cannot take the right trigger",
      (g.cvars.GamePadCursorAutoEnable, g.cvars.GamePadCursorLeftClick, g.cvars.GamePadCursorRightClick)
      == ("0", "none", "none"))
check("self-cast key off and keys saved", g.selfCast == "NONE" and g.saves == 1)
fire("PLAYER_ENTERING_WORLD")
check("and not set again on the next loading screen", g.saves == 1)

# What is drawn.
check("nothing held outlines bar 1", outlined(g) == bar("ActionButton"))
for keys, prefix, label in (
        ((False, False, True), "MultiBarBottomLeftButton", "Shift outlines bar 2"),
        ((False, True, False), "MultiBarBottomRightButton", "Alt outlines bar 3"),
        ((False, True, True), "MultiBarRightButton", "Shift+Alt outlines bar 4"),
        ((True, False, False), "ActionButton", "Ctrl leaves bar 1 lit")):
    g.ctrl, g.alt, g.shift = keys
    fire("MODIFIER_STATE_CHANGED")
    check(label, outlined(g) == bar(prefix))
g.ctrl, g.alt, g.shift = False, False, False
fire("MODIFIER_STATE_CHANGED")

by_button = labels(g)
keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
check("every button has a short label", len(by_button) == 48 and all(
    by_button[p + str(n)].text.value == keys[n - 1] and by_button[p + str(n)].shown
    for p in PREFIXES for n in range(1, 13)))
check("the game's labels are hidden", g.ActionButton3.HotKey.alpha == 0 and g.MultiBarRightButton9.HotKey.alpha == 0)
g.ActionButton3.HotKey.red, g.ActionButton3.HotKey.green = 0.9, 0.1
ticker.scripts.OnUpdate(ticker, 0.25)
check("ours turns red out of range too", by_button["ActionButton3"].text.colour[2] < 0.5
      and by_button["ActionButton4"].text.colour[2] == 1)
pictures = {name: f.mouse.texture.rsplit("-", 1)[1] for name, f in by_button.items() if f.mouse.shown}
check("mouse pictures: back on 9, forward on 10, on every bar",
      pictures == {**{p + "9": "back" for p in PREFIXES}, **{p + "10": "forward" for p in PREFIXES}})
check("trigger tags beside bars 2-4", sorted(t.strings[1].value for t in tags(g)) == ["Alt", "Shift", "Shift+Alt"]
      and sorted(i.atlas for t in tags(g) for i in t.icons.values())
      == sorted(["gamepad-xbox1-trigger-lt-normal", "gamepad-xbox1-trigger-rt-normal"] * 2))
check("fixed buttons are covered", covered(g) == COVERS)
check("main bar pictures: D-pad, face, shoulders, Start and Select",
      len(icons(g)) == 12 and "gamepad-xbox1-trigger-lb-normal" in icons(g))
g.pad = "Shapes"
ticker.scripts.OnUpdate(ticker, 0.25)
check("a PlayStation pad gets its own pictures", "gamepad-ps-buttonsquare-normal" in icons(g))
g.pad = None

inspect = ours(g, name="StandardInspectButton")[0]
check("inspect button opens the target's menu",
      inspect.attributes.type == "togglemenu" and inspect.attributes.unit == "target")

# Clicking the icons.
GAMEBAR = "GamepadMainActionBarFramePageUnitTopCenteredAnchorTopBarActionButton"
by_click = click_buttons(g)
text = {name: f.attributes.macrotext for name, f in by_click.items()}
check("every icon can be clicked", clickable(g) == COVERS)
check("9 and 0 on bar 1 target, with the controller screen's reticles",
      (text["ActionButton9"], text["ActionButton10"]) == ("/targetfriend", "/targetenemy")
      and sorted(t.atlas for f in g.frames.values() if f.covered is not None and f.textures
                 for t in f.textures.values() if t.atlas and "targeting" in t.atlas)
      == ["gamepad-targeting-friendly", "gamepad-targeting-hostile"])
check("cancel and jump press the game's buttons down and up",
      text["ActionButton7"] == f"/click {GAMEBAR}7 LeftButton 1\n/click {GAMEBAR}7 LeftButton 0"
      and text["ActionButton8"] == f"/click {GAMEBAR}8 LeftButton 1\n/click {GAMEBAR}8 LeftButton 0")
check("the map icon presses the game's own quest log button",
      text["MultiBarBottomLeftButton11"] == "/click QuestLogMicroButton LeftButton")
check("the Bags icon presses the backpack", text["ActionButton11"] == "/click MainMenuBarBackpackButton LeftButton")
check("the Food icon opens the food menu",
      text["MultiBarBottomLeftButton12"] == "/click StandardFoodButton LeftButton")
check("the Start icon opens the menus", text["ActionButton12"] == "/click StandardStartButton LeftButton")
check("Cancel closes an open food menu first",
      len(g.closers) == 1 and g.rawequal(g.closers[1], by_click["ActionButton7"]))
window_keys = {name: f.window.value for name, f in by_button.items() if f.window.value}
check("window keys on the icons", window_keys == {"MultiBarBottomLeftButton11": "L",
                                                  "MultiBarRightButton11": "N",
                                                  "MultiBarRightButton12": "C"})
check("with the right trigger, professions and the spellbook; with both, talents and the character",
      [text[name] for name in ("MultiBarBottomRightButton11", "MultiBarBottomRightButton12",
                               "MultiBarRightButton11", "MultiBarRightButton12")]
      == ["/click %s LeftButton" % name for name in ("ProfessionMicroButton", "SpellbookMicroButton", "TalentMicroButton",
                                        "CharacterMicroButton")])

# A slot holding one of our menu macros shows the game's key for that window, not the macro's name.
lua.execute("""
    Standard.shortcuts = { { macro = "Character", command = "TOGGLECHARACTER0" }, { macro = "Shop" } }
    texts = {}
    C_ActionBar = { GetActionText = function(slot) return texts[slot] end }
    nameAlpha = 1
    MultiBarRightButton9.action = 57
    MultiBarRightButton9.Name = { SetAlpha = function(_, a) nameAlpha = a end }
    texts[57] = "Character"
""")
ticker.scripts.OnUpdate(ticker, 0.25)
check("a Character macro shows C", by_button["MultiBarRightButton9"].window.value == "C" and g.nameAlpha == 0)
g.texts[57] = "Shop"
ticker.scripts.OnUpdate(ticker, 0.25)
check("one with no key keeps its name", by_button["MultiBarRightButton9"].window.value == "" and g.nameAlpha == 1)
g.texts[57] = None
ticker.scripts.OnUpdate(ticker, 0.25)

# A slot holding Interact, Inspect, Cancel or Jump is drawn with the game's controller picture.
lua.execute("""
    macroBodies = {}
    function GetMacroIndexByName(name) return macroBodies[name] and name or 0 end
    function GetMacroInfo(i) return i, 0, macroBodies[i] end
    for _, item in ipairs(Standard.playButtons) do
        if item.title == "Jump" then macroBodies.Jump = item.body end
    end
    texts[57] = "Jump"
""")
ticker.scripts.OnUpdate(ticker, 0.25)
art = [t for t in by_button["MultiBarRightButton9"].textures.values()][0]
check("a Jump macro wears the controller's jump picture",
      art.shown is True and art.atlas == "gamepad-ability-icon-jump")
lua.execute('macroBodies.Jump = "/dance"')
ticker.scripts.OnUpdate(ticker, 0.25)
check("your own macro of that name does not", art.shown is False)
g.texts[57] = None
ticker.scripts.OnUpdate(ticker, 0.25)

check("our own buttons are offered for dragging",
      [b.title for b in g.Standard.playButtons.values()]
      == ["Attack", "Interact", "Inspect", "Cancel", "Jump", "Target friend", "Target enemy"]
      and all(len(b.body) <= 255 for b in g.Standard.playButtons.values()))
side = {t.strings[1].value: (t.anchor, t.corner) for t in tags(g)}
check("tags on the outer sides: left of the left bar, right of the right bars",
      [(button_of(g, side[n][0]), side[n][1]) for n in ("Shift", "Alt", "Shift+Alt")]
      == [("MultiBarBottomLeftButton1", "RIGHT"), ("MultiBarBottomRightButton12", "LEFT"),
          ("MultiBarRightButton12", "LEFT")])
check("each lit button wears the same glow as the grid menus",
      all(g.glowing[f] for f in g.frames.values() if f.anchor is not None and f.shown and f.icon is not None))

lua.execute("Standard.focused = true")
ticker.scripts.OnUpdate(ticker, 0.25)
check("with the D-pad in a window, no bar is lit", outlined(g) == [])
g.shift = True
fire("MODIFIER_STATE_CHANGED")
check("but a held trigger still lights its bar", outlined(g) == bar("MultiBarBottomLeftButton"))
g.shift = False
lua.execute("Standard.focused = nil")
ticker.scripts.OnUpdate(ticker, 0.25)
check("Focus.lua is told what Cancel is", g.Standard.cancel.command == f"CLICK {GAMEBAR}7:LeftButton"
      and g.rawequal(g.Standard.cancel.click, click_buttons(g)["ActionButton7"]))

# Keys 5 and 6 (and X, Y).
drivers = [(f, c) for f, c in g.drivers.items()]
check("two secure switches", len(drivers) == 2 and all(f.driven == "use" for f, _ in drivers))
five = [f for f, c in drivers if "@softenemy" in c][0]
six = [f for f, c in drivers if "@softinteract" in c][0]
ATTACK, INTERACT = "CLICK StandardAttackButton:LeftButton", "INTERACTTARGET"
INSPECT = "CLICK StandardInspectButton:LeftButton"


def command(key):
    return g.GetBindingAction(key, True)


def see(**units):
    g.units = lua.eval("{}")
    for unit, fields in units.items():
        g.units[unit] = lua.table_from(fields)
    ticker.scripts.OnUpdate(ticker, 0.25)


boar = {"guid": "boar", "hostile": True}
crate = {"guid": "crate", "exists": False}  # an object: has a GUID but is no unit
corpse = {"guid": "dead boar", "hostile": True, "dead": True}
see()
check("nothing there: 5 is interact, 6 is inspect", command("5") == INTERACT and command("6") == INSPECT)
see(target=boar)
check("live enemy: 5 and X attack, 6 and Y inspect",
      command("5") == command("PAD3") == ATTACK and command("6") == command("PAD4") == INSPECT)
see(softenemy=boar)
check("action-targeted enemy: 5 attacks", command("5") == ATTACK)
see(target=boar, softinteract=crate)
check("out of combat interact comes first", command("5") == command("PAD3") == INTERACT
      and command("6") == command("PAD4") == INTERACT)
see(softinteract=corpse)
check("a corpse is something to interact with", command("6") == INTERACT)
see(target=boar, softinteract=boar)
check("a live enemy is not", command("5") == ATTACK and command("6") == INSPECT)
check("F is never touched", command("F") == INTERACT)
five_click, six_click = by_click["ActionButton5"], by_click["ActionButton6"]
see(target=boar)
check("clicking 5 attacks like the key", five_click.attributes.macrotext.startswith("/cast [worn:Wands]")
      and six_click.attributes.macrotext == "/click StandardInspectButton LeftButton")
see(softinteract=crate)
check("and interacts when the key does",
      five_click.attributes.macrotext == six_click.attributes.macrotext
      == f"/click {GAMEBAR}5 LeftButton 1\n/click {GAMEBAR}5 LeftButton 0")
see(softinteract=crate)
g.inCombat = True
g.runState(five, "other")
g.runState(six, "base")
check("in combat: the secure snippet sets the keys", command("5") == command("PAD3") == ATTACK
      and command("6") == INSPECT)
check("and what a click does", five_click.attributes.macrotext.startswith("/cast [worn:Wands]")
      and six_click.attributes.macrotext == "/click StandardInspectButton LeftButton")
g.runState(five, "base")
g.runState(six, "other")
check("in combat interact when there is no enemy", command("5") == INTERACT and command("6") == INTERACT)
g.runState(five, "calm")
g.runState(six, "calm")
g.inCombat = False
see()
check("after combat we decide again", command("5") == INTERACT and command("6") == INSPECT)
macro = ours(g, name="StandardAttackButton")[0].attributes.macrotext
check("wand shoots and never stabs",
      macro.startswith("/cast [worn:Wands] !Shoot;") and macro.endswith("\n/startattack [noworn:Wands]"))

# Undo, and doing it again.
slash("keys")
slash("keys undo")
check("undo restores the original keys, even after running twice",
      dict(g.binds) == dict(g.original) and g.selfCast == "ALT")
check("and the game settings",
      (g.cvars.softTargetInteract, g.cvars.softTargetEnemy, g.cvars.autoRangedCombat,
       g.cvars.GamePadEmulateShift) == ("1", "1", "0", "PADLTRIGGER"))
check("covers go with the keys; labels stay", covered(g) == [] and len(labels(g)) == 48)
saves = g.saves
fire("PLAYER_ENTERING_WORLD")
check("and login does not set them again", g.saves == saves)
see(target=boar)
check("keys 5 and 6 are left alone", five.driven is None and six.driven is None and len(dict(g.overrides)) == 0)
g.cvars.InputDeviceInterfaceStyle = "1"
slash("keys")
check("leaving the controller screen by command reloads", g.reloads == 1 and g.cvars.InputDeviceInterfaceStyle == "0")

slash("bars off")
check("bars off puts the game's bars and labels back",
      g.MicroMenu.alpha == 1 and g.BagsBar.alpha == 1 and g.bagSlot.mouse is True
      and outlined(g) == [] and covered(g) == [] and g.ActionButton3.HotKey.alpha == 1
      and not any(f.shown for f in labels(g).values()) and not any(t.shown for t in tags(g))
      and clickable(g) == [] and in_menu_bar())
slash("bars on")
check("bars on again", g.BagsBar.alpha == 0 and covered(g) == COVERS)
slash("big")
check("Big / Compact still works", abs(g.UIParent.scale - 0.8) < 1e-6)
g.MainActionBar.visible = False
ticker.scripts.OnUpdate(ticker, 0.25)
check("covers go with their bar", "ActionButton5" not in covered(g) and "MultiBarBottomLeftButton11" in covered(g))
g.MainActionBar.visible = True
ticker.scripts.OnUpdate(ticker, 0.25)
g.inCombat = True
g.MainActionBar.visible = False
ticker.scripts.OnUpdate(ticker, 0.25)
check("in combat the secure buttons are left as they are", "ActionButton5" in clickable(g))
g.inCombat = False
g.MainActionBar.visible = True

g.style = 1
ticker.scripts.OnUpdate(ticker, 0.25)
check("on the game's controller screen we stay out",
      g.MicroMenu.alpha == 1 and outlined(g) == [] and covered(g) == [])
g.style = 0
ticker.scripts.OnUpdate(ticker, 0.25)
check("and come back after", g.BagsBar.alpha == 0 and covered(g) == COVERS)

g.inCombat = True
saves = g.saves
slash("keys")
slash("bars off")
check("in combat: no key or button changes", g.saves == saves and g.BagsBar.alpha == 0)
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("applied when combat ends", g.BagsBar.alpha == 1)

# The bars: arranged at login, once, with nothing to press.
def anchors(made):
    return {(e.system, e.systemIndex): (e.anchorInfo.point, e.anchorInfo.relativeTo, e.anchorInfo.relativePoint,
                                         e.anchorInfo.offsetX, e.anchorInfo.offsetY)
            for e in made.systems.values() if not e.isInDefaultPosition}


lua, g, fire = load_addon()
made = g.wrote.layouts[4]
check("on a built-in layout: our own copy is made and chosen, with no button and no reload",
      len(g.wrote.layouts) == 4 and made.layoutName == "Standard" and made.layoutType == 1
      and g.wrote.activeLayout == 4 and g.added == 4 and g.reloads == 0
      and not [f for f in ours(g, kind="Button") if any(s.value and "line up" in s.value for s in f.strings.values())])
at = anchors(made)
xp = "MainStatusTrackingBarContainer"
check("the XP bar is in the middle", at[(1, 1)] == ("BOTTOM", "UIParent", "BOTTOM", 0, 50.4))
check("bars 2 and 3 sit on its two ends, and 1 and 4 hang under them",
      [at[(0, i)] for i in (2, 3, 1, 4)] == [("BOTTOMLEFT", xp, "TOPLEFT", 0, 4),
                                             ("BOTTOMRIGHT", xp, "TOPRIGHT", 0, 4),
                                             ("TOPLEFT", xp, "BOTTOMLEFT", 0, -4),
                                             ("TOPRIGHT", xp, "BOTTOMRIGHT", 0, -4)])
check("with the pet and stance bars, swing timers, cast bar and gryphons round them",
      all(k in at for k in ((0, 11), (0, 12), (2, 1), (2, 2), (2, 3), (3, None), (4, 1), (4, 2))))
four = [e for e in made.systems.values() if e.system == 0 and e.systemIndex == 4][0]
values = {e.setting: e.value for e in four.settings.values()}
check("bar 4 is one row", values[0] == 0 and values[1] == 1)
g.wrote, g.added, g.activated = None, None, None
g.activeLayout = 1
fire("PLAYER_ENTERING_WORLD")
check("once only: going back to a built-in layout is left alone", g.wrote is None and g.activated is None)

lua, g, fire = load_addon(before='EditModeManagerFrame.layoutInfo = nil')
check("before the game has read your layouts, nothing is saved", g.wrote is None and g.activated is None)
g.EditModeManagerFrame.layoutInfo = lua.table_from({})
fire("EDIT_MODE_LAYOUTS_UPDATED")
check("and it happens once they are read", g.wrote is not None and g.added == 4)

# Another character: the layout already arranged is chosen, not made again.
lua, g, fire = load_addon(before='do local mine = stored[1] mine.layoutName = "Mine" '
                                 'for _, e in ipairs(mine.systems) do e.isInDefaultPosition = false end end')
check("a layout you arranged is chosen as it is", g.activated == 3 and g.wrote is None and g.added is None)
lua, g, fire = load_addon(before='activeLayout = 3')
check("and one of your own in use is never touched", g.wrote is None and g.activated is None and g.added is None)
lua, g, fire = load_addon(before='stored[1].layoutName = "Standard"')
check("an older Standard layout is brought up to the arrangement, not doubled",
      len(g.wrote.layouts) == 3 and g.wrote.activeLayout == 3 and g.activated == 3 and g.added is None
      and (1, 1) in anchors(g.wrote.layouts[3]))

lua, g, fire = load_addon(before='toggles = { true, false, false, true, false, false, false }')
check("bars 2-4 switched off are turned on, others left alone, and a reload suggested",
      list(g.toggles.values()) == [True, True, True, True, False, False, False] and g.reloads == 0
      and any("/reload" in line for line in g.printed.values()))

lua, g, fire = load_addon()
g.MainActionBar.BorderArt.alpha, g.dividers[2].alpha = 1, 1
ticker = [f for f in g.frames.values() if f.scripts.OnUpdate is not None][0]
ticker.scripts.OnUpdate(ticker, 0.25)
check("bar 1's own frame and dividers are seen through, as they come",
      (g.MainActionBar.BorderArt.alpha, g.dividers[1].alpha, g.dividers[2].alpha) == (0, 0, 0))
g.SlashCmdList["STANDARD"]("bars off")
check("bars off puts them back", (g.MainActionBar.BorderArt.alpha, g.dividers[1].alpha) == (1, 1))

# Set up by an older version: the saved backup does not list the newer keys yet.
lua, g, fire = load_addon(before='StandardDB = { keyBackup = { account = { keys = { ["1"] = "ACTIONBUTTON1" }, '
                                 'selfCast = "ALT" } } }')
g.SlashCmdList["STANDARD"]("keys undo")
check("undo also removes keys a newer version added",
      g.binds["PADRSTICK"] is None and g.binds["SHIFT-PADFORWARD"] is None
      and g.binds["C"] == "TOGGLECHARACTER0")

# Set up by the version before: Start was the Game Menu and the right trigger had Talents.
lua, g, fire = load_addon(before='StandardDB = { keysVersion = { account = 3 }, arranged = { Tester = true } } '
                                 'binds["="] = "TOGGLEGAMEMENU" binds["ALT--"] = "TOGGLETALENTS" binds["N"] = "TOGGLETALENTS"')
check("the new Start and Select keys are set at login",
      g.binds["="] == "CLICK StandardStartButton:LeftButton" and g.binds["ALT--"] == "TOGGLEPROFESSIONBOOK"
      and g.binds["N"] == "TOGGLETALENTS" and g.binds["ESCAPE"] == "TOGGLEGAMEMENU" and g.saves == 1)

# An earlier version put the food menu on the right stick.
lua, g, fire = load_addon(before='StandardDB = { keysVersion = { account = 2 }, arranged = { Tester = true } } '
                                 'binds["PADRSTICK"] = "CLICK StandardFoodButton:LeftButton"')
check("the right stick is given back to ping", g.binds["PADRSTICK"] == "TOGGLEPINGLISTENER" and g.saves == 1)

# A character set up by the version before, when Ctrl was the left trigger.
lua, g, fire = load_addon(before='StandardDB = { keysVersion = { account = 4 }, arranged = { Tester = true }, '
    'keyBackup = { account = { keys = { ["CTRL-1"] = "BONUSACTIONBUTTON1", ["ALT-CTRL-1"] = "", '
    '["SHIFT-1"] = "ACTIONPAGE1", ["CTRL-PADFORWARD"] = "" }, selfCast = "ALT" } } } '
    'binds["CTRL-1"] = "MULTIACTIONBAR1BUTTON1" binds["ALT-CTRL-1"] = "MULTIACTIONBAR3BUTTON1" '
    'binds["CTRL-PADFORWARD"] = "CLICK StandardFoodButton:LeftButton"')
check("the new keys are set at login, and the ones no longer used are given back",
      [g.binds["SHIFT-1"], g.binds["CTRL-1"], g.binds["ALT-CTRL-1"], g.binds["CTRL-PADFORWARD"]]
      == ["MULTIACTIONBAR1BUTTON1", "BONUSACTIONBUTTON1", None, None])

lua, g, fire = load_addon(before='cvars.InputDeviceInterfaceStyle = "1"')
check("at login a needed reload is only suggested",
      g.reloads == 0 and any("/reload" in line for line in g.printed.values()))

lua, g, fire = load_addon(in_combat=True)
check("login in combat touches nothing", g.BagsBar.alpha == 1 and g.saves == 0
      and not ours(g, template="SecureActionButtonTemplate"))
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
fire("PLAYER_ENTERING_WORLD")
check("builds and sets up after combat", g.BagsBar.alpha == 0 and g.saves == 1)

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
