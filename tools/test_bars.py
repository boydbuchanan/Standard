"""Runs Standard/Core.lua, Layout.lua, Clusters.lua and Bars.lua in Lua 5.1 against a small stand-in for the game.

Run from the project folder:  python tools/test_bars.py
The stand-in for the game's own frames has no SetScale, SetPoint, Show or Hide, so using one of
those on them fails here. It cannot detect taint; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
sources = [(name, (root / "Standard" / name).read_text(encoding="utf-8")) for name in ("Core.lua", "Layout.lua", "Clusters.lua", "Bars.lua")]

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
    w.SetAllPoints, w.SetHeight, w.SetWidth, w.SetSize = nothing, nothing, nothing, nothing
    function w:SetPoint(point, _, relative) self.point, self.relative = point, relative end
    w.alpha = 1
    w.SetColorTexture, w.ClearAllPoints, w.SetSwipeTexture = nothing, nothing, nothing
    w.masks = {}
    function w:AddMaskTexture(m) self.masks[m] = true end
    function w:RemoveMaskTexture(m) self.masks[m] = nil end
    function w:SetAlpha(a) self.alpha = a end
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
    function f:ClearAllPoints() self.anchor, self.corner = nil, nil end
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
    f.SetSize, f.RegisterForClicks = nothing, nothing
    function f:SetFrameStrata(s) self.strata = s end
    function f:SetFrameLevel(l) self.level = l end
    function f:SetScale(s) self.scale = s end
    function f:CreateMaskTexture() return widget() end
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

local function actionButton(left, bottom)
    local b = gameFrame(true, nil, left, bottom, { HotKey = hotKey() })
    b.icon, b.cooldown, b.SlotArt, b.SlotBackground = widget(), widget(), widget(), widget()
    b.container, b.level, b.alpha, b.scale = {}, 3, 1, 1
    local normal, pushed = widget(), widget()
    function b:GetParent() return self.container end
    function b:GetFrameLevel() return self.level end
    function b:SetNormalAtlas(a) self.normal = a end
    function b:SetPushedAtlas(a) self.pushed = a end
    function b:GetNormalTexture() return normal end
    function b:GetPushedTexture() return pushed end
    function b:CreateTexture() return widget() end
    function b:CreateMaskTexture() return widget() end
    function b:UpdateButtonArt() self.normal = "UI-HUD-ActionBar-IconFrame" end
    return b
end
function hooksecurefunc(target, name, fn)
    local old = target[name]
    target[name] = function(...) old(...) fn(...) end
end
function CopyTable(t)
    local copy = {}
    for k, v in pairs(t) do copy[k] = type(v) == "table" and CopyTable(v) or v end
    return copy
end
function newtable(...) return { ... } end
-- Runs a secure snippet that moves frames, as the game would.
function runSnippet(f, code)
    local function handleOf(frame)
        local h = { frame = frame }
        function h:ClearAllPoints() frame.placed = nil end
        -- As the game has it: only our protected frames, or the parent, can be anchored to.
        function h:SetPoint(_, to, _, x, y)
            if to == "$parent" then
                frame.placed = { frame:GetParent(), x, y }
            else
                assert(to.frame.template and to.frame.template:find("^Secure"), "Invalid relative frame handle")
                frame.placed = { to.frame, x, y }
            end
        end
        function h:SetScale(s) frame.scale = s end
        function h:SetFrameLevel(l) frame.level = l end
        function h:SetAlpha(a) frame.alpha = a end
        return h
    end
    local me = {}
    function me:GetAttribute(k) return f.attributes[k] end
    function me:GetFrameRef(label) local to = f.refs[label] return to and handleOf(to) end
    function me:RunAttribute(name) runSnippet(f, f.attributes[name]) end
    assert(loadstring("local self = ...\n" .. code))(me)
end
SecureHandlerExecute = runSnippet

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
-- As the game has it: the bar goes over everything while a spell is held.
function MainActionBar:GetFrameStrata() return self.strata or "MEDIUM" end
function MainActionBar:UpdateFrameStrata() self.strata = self.holding and "TOOLTIP" or "MEDIUM" end
dividers = { gameFrame(false), gameFrame(false) }
MainActionBar.HorizontalDividersPool = { EnumerateActive = function()
    local i = 0
    return function() i = i + 1 return dividers[i] end
end }
for _, prefix in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton" }) do
    for n = 1, 12 do _G[prefix .. n] = actionButton() end
end

binds = { ["1"] = "ACTIONBUTTON1", ["ALT-1"] = "MULTIACTIONBAR1BUTTON1", ["BUTTON4"] = "ACTIONBUTTON12",
          ["CTRL-1"] = "BONUSACTIONBUTTON1", ["SHIFT-BUTTON3"] = "PINGATTACK",
          ["SPACE"] = "JUMP", ["ESCAPE"] = "TOGGLEGAMEMENU", ["F"] = "INTERACTTARGET", ["5"] = "ACTIONBUTTON5",
          ["C"] = "TOGGLECHARACTER0", ["L"] = "TOGGLEQUESTLOG", ["N"] = "TOGGLETALENTS",
          ["SHIFT-B"] = "OPENALLBAGS" }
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
function UnitIsUnit(a, b) return units[a] ~= nil and units[b] ~= nil and units[a].guid == units[b].guid end
-- A group, and what a secure snippet run before a click may ask about it.
group, wraps = false, {}
function PlayerInGroup() return group and "party" or false end
function UnitPlayerOrPetInParty(u)
    for i = 1, 4 do if UnitIsUnit(u, "party" .. i) then return true end end
    return false
end
function SecureCmdOptionParse(text)
    assert(text == "[@target,harm] y")
    return UnitCanAttack("player", "target") and "y" or nil
end
function SecureHandlerWrapScript(f, script, header, pre) wraps[f] = pre end
function pressWrapped(f)
    local me = { GetAttribute = function(_, k) return f.attributes[k] end,
                 SetAttribute = function(_, k, v) f.attributes[k] = v end }
    assert(loadstring("local self = ...\n" .. wraps[f]))(me)
end
pad = nil
C_GamePad = { GetActiveDeviceID = function() return pad and 1 end,
              GetDeviceMappedState = function() return pad and { labelStyle = pad } end }
freeSlots, ammo, usesAmmo = 17, 200, false
C_Container = { CalculateTotalNumberOfFreeBagSlots = function() return freeSlots end }
function UnitUsesAmmo() return usesAmmo end
function GetInventoryItemID(unit, slot) assert(slot == 0) if ammo > 0 then return 2512 end end
function GetInventoryItemCount(unit, slot) assert(slot == 0) return ammo end
cvars = { showTargetOfTarget = "0", assistAttack = "0",
          softTargetInteract = "1", softTargetEnemy = "1", autoRangedCombat = "0", InputDeviceInterfaceStyle = "0",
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
         EditModeLayoutType = { Preset = 0, Account = 1 },
         EditModeActionBarSetting = { Orientation = 0, NumRows = 1, IconSize = 3, IconPadding = 4 },
         ActionBarOrientation = { Horizontal = 0, Vertical = 1 } }
style = 0
editorOpen, editorHooks = false, {}
EditModeManagerFrame = { layoutInfo = {}, IsShown = function() return editorOpen end,
                         HookScript = function(_, name, fn) editorHooks[name] = fn end }
C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }

-- Edit Mode: two built-in layouts, then the saved ones. The player starts on a built-in one.
local function other(system, index)
    return { system = system, systemIndex = index, settings = {}, anchorInfo = {}, isInDefaultPosition = true }
end
local function actionBar(index, settings)
    return { system = 0, systemIndex = index, settings = settings or {}, anchorInfo = {}, isInDefaultPosition = true }
end
local function layout(name, kind)
    return { layoutName = name, layoutType = kind, systems = {
        actionBar(1, { { setting = 3, value = 7 } }), actionBar(2), actionBar(11), actionBar(12),
        other(15, 1), other(29, 1), other(29, 2), other(29, 3), other(1), other(25),
        other(26, 1), other(26, 2), other(3, 1), other(3, 2), other(3, 3), other(3, 8), other(6, 1),
        actionBar(3, { { setting = 3, value = 7 } }),
        actionBar(4, { { setting = 0, value = 1 }, { setting = 3, value = 5 } }),
    } }
end
stored = { layout("Default", 1) }
activeLayout, wrote, added, activated = 1, nil, nil, nil
-- As the game does, what is saved is what is read back: all but the two built-in layouts.
C_EditMode = { GetLayouts = function() return { activeLayout = activeLayout, layouts = { unpack(stored) } } end,
               SaveLayouts = function(info) wrote = info stored = { select(3, unpack(info.layouts)) } end,
               OnLayoutAdded = function(i) added, activeLayout = i, i end,
               SetActiveLayout = function(i) activated, activeLayout = i, i end }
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
            lua.execute("glowing = {} Standard.Glow = function(f) local glow = { shown = true } "  # Window.lua's
                        "function glow:SetShown(s) self.shown = s and true or false end "
                        "glowing[f] = glow return glow end")
            lua.execute("Standard.DPadPicture = function(f) local t = f:CreateTexture() t.back = f:CreateTexture() "
                        "return t end")
            lua.execute("Standard.DPad = function() return { file = 'dpad', picture = 180 } end "
                        "Standard.DPadArrows = function(f) f.arrows = true end "
                        "Standard.DPadPlate = function(f, about) local t = f:CreateTexture() "
                        "t:SetTexture(about.file) return t end")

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
                  and f.triggers is None and button_of(g, f.anchor))


def covered(g):
    return sorted(button_of(g, f.covered) for f in g.frames.values()
                  if f.covered is not None and f.shown and f.template is None and button_of(g, f.covered))


def click_buttons(g):
    """Our secure buttons on top of the icons, by the game button they sit on."""
    return {button_of(g, f.covered): f for f in g.frames.values()
            if f.covered is not None and f.template == "SecureActionButtonTemplate"}


def shapes(g):
    """The clusters whose pads are showing."""
    return [f for f in g.frames.values() if f.triggers is not None and f.shown]


def triggers(g):
    """For each cluster's pads: which triggers are its own, and which are lit."""
    every = [f for _, f in sorted(g.frames.items()) if f.triggers is not None]
    return [("".join(n for n, m in zip("LR", f.triggers.values()) if m.icon.alpha == 1),
             "".join(n for n, m in zip("LR", f.triggers.values()) if m.glow.shown)) for f in every]


def clickable(g):
    return sorted(name for name, f in click_buttons(g).items() if f.shown)


def labels(g):
    return {button_of(g, f.anchor): f for f in g.frames.values() if f.text is not None}


def tags(g):
    return [f for f in g.frames.values() if f.icons is not None]


def icons(g):
    """Atlas names of the controller pictures on the outlines that are showing."""
    return sorted(f.icon.atlas for f in g.frames.values()
                  if f.anchor is not None and f.shown and f.icon is not None and button_of(g, f.anchor))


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

check("the menu bar and bag bar are see-through",
      g.MicroMenu.alpha == 0 and g.BagsBar.alpha == 0 and g.bagSlot.mouse is False)
check("and its buttons cannot be clicked", g.microButton.mouse is False)
check("no buttons of ours are left in the corner",
      not [f for f in ours(g, kind="Button") if f.template is None and f.anchor is not None
           and g.rawequal(f.anchor, g.UIParent)]
      and not [f for f in ours(g, template="SecureActionButtonTemplate")
               if f.attributes.type == "click" and f.name != "StandardSpellbookButton"])  # never seen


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
      [binds[k] for k in ("PADLSHOULDER", "9", "BUTTON4")] == ["CLICK StandardFriendButton:LeftButton"] * 3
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
check("target of target, attack on assist and auto shot are on",
      (g.cvars.showTargetOfTarget, g.cvars.assistAttack, g.cvars.autoRangedCombat) == ("1", "1", "1"))
g.cvars.showTargetOfTarget, g.cvars.softTargetInteract, g.cvars.GamePadCursorAutoEnable = "0", "1", "1"
fire("PLAYER_ENTERING_WORLD")
check("and are put back on if something turns them off; the rest is left as you have it",
      (g.cvars.showTargetOfTarget, g.cvars.softTargetInteract, g.cvars.GamePadCursorAutoEnable) == ("1", "3", "1"))
g.cvars.GamePadCursorAutoEnable = "0"
lua.execute('style, cvars.softTargetInteract = 1, "1"')  # the game's controller interface comes on
fire("PLAYER_ENTERING_WORLD")
check("with the game's controller interface on, its settings are left alone", g.cvars.softTargetInteract == "1")
lua.execute('style, cvars.softTargetInteract = 0, "3"')
fire("PLAYER_ENTERING_WORLD")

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
      (text["ActionButton9"], text["ActionButton10"])
      == ("/targetfriend [nogroup]\n/click [group] StandardFriendButton LeftButton", "/targetenemy")
      and sorted(t.atlas for f in g.frames.values() if f.covered is not None and f.textures
                 for t in f.textures.values() if t.atlas and "targeting" in t.atlas)
      == ["gamepad-targeting-friendly", "gamepad-targeting-hostile"])

# The left shoulder in a group: you, then each of the party.
friend = ours(g, name="StandardFriendButton")[0]
g.theFriend = friend


def press():
    lua.execute("pressWrapped(theFriend)")
    if friend.attributes.type != "target":
        return None
    picked = friend.attributes.unit
    lua.execute('units.target = units["%s"]' % picked)  # the click targets it, and the game says so
    fire("PLAYER_TARGET_CHANGED")
    return picked


check("alone, the left shoulder is the game's own target a friend",
      press() is None and (friend.attributes.type, friend.attributes.macrotext) == ("macro", "/targetfriend"))
lua.execute('group, units = true, { player = { guid = "me" }, party1 = { guid = "a" }, party2 = { guid = "b" } }')
check("in a group: you, each of the party, then you again",
      [press() for _ in range(4)] == ["player", "party1", "party2", "player"])
press()
lua.execute("units.target = nil")
fire("PLAYER_TARGET_CHANGED")
check("with the target dropped it starts at you", press() == "player")
press()
lua.execute('units.target = { guid = "wolf", hostile = true }')
fire("PLAYER_TARGET_CHANGED")
check("and with an enemy targeted", press() == "player")
lua.execute('units.target = units.party1')
fire("PLAYER_TARGET_CHANGED")
check("it goes on from whoever you picked another way", press() == "party2")
lua.execute('units.target = { guid = "stranger" }')
fire("PLAYER_TARGET_CHANGED")
check("someone outside the group counts as nobody", press() == "player")
lua.execute("inCombat = true")
order = []
for _ in range(3):  # in a fight nothing may be written from outside the game's own press
    lua.execute("pressWrapped(theFriend) units.target = units[theFriend.attributes.unit]")
    order.append(friend.attributes.unit)
lua.execute('units.target = nil pressWrapped(theFriend) inCombat, group, units = false, false, {}')
check("in a fight it steps the same way", order == ["party1", "party2", "player"]
      and friend.attributes.unit == "player")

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
check("window keys on the icons, but none on the Bags button, which has its number there", window_keys == {"MultiBarBottomLeftButton11": "L",
                                                  "MultiBarRightButton11": "N",
                                                  "MultiBarRightButton12": "C"})
check("with the right trigger, professions and the spellbook; with both, talents and the character",
      [text[name] for name in ("MultiBarBottomRightButton11", "MultiBarBottomRightButton12",
                               "MultiBarRightButton11", "MultiBarRightButton12")]
      == ["/click %s LeftButton" % name for name in ("ProfessionMicroButton", "StandardSpellbookButton", "TalentMicroButton",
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

# The Bags button shows the room left, and nothing else.
def shows(value):
    return any(t.value == value for f in g.frames.values() for t in f.strings.values())


check("free bag spaces are on the Bags button", shows(17))
g.usesAmmo, g.freeSlots = True, 3
ticker.scripts.OnUpdate(ticker, 0.25)
check("without the ammunition, even with a bow or gun", shows(3) and not shows(200))
g.usesAmmo = False

# Which button a press is for, when putting an action on one.
lua.execute("""
    function target(layer, key)
        local button, label = Standard.BindTarget(layer, key)
        for _, bar in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
                "MultiBarRightButton" }) do
            for n = 1, 12 do
                if button and _G[bar .. n] == button then return bar .. n .. " " .. label end
            end
        end
        return label or "nothing"
    end
""")
check("a press names a bar button, by controller, keyboard or mouse",
      g.target(2, "PADDUP") == g.target(2, "2") == "MultiBarBottomLeftButton2 LT + D-pad up"
      and g.target(3, "BUTTON4") == "MultiBarBottomRightButton9 RT + LB")
check("the fixed ones are refused", g.target(1, "PAD1") == "A is Jump. Pick another."
      and "Pick another" in g.target(1, "PADBACK"))
check("X, Y and B are taken too, on either kind of key",
      all("Pick another" in g.target(1, k) for k in ("PAD3", "PAD4", "PAD2", "5", "6", "7")))
check("a trigger frees the face buttons", g.target(4, "PAD1") == "MultiBarRightButton8 LT + RT + A")
check("other keys are no button", g.target(1, "Q") == "nothing" and g.target(1, "ESCAPE") == "nothing")

lua.execute("""
    MultiBarBottomLeftButton3.action, MultiBarRightButton5.action = 27, 41
    function triggers(slot)
        return table.concat(Standard.TriggersFor(function(s) return s == slot end), "+")
    end
""")
check("which triggers reach a slot: LT's, both, and none for what is on no bar",
      (g.triggers(27), g.triggers(41), g.triggers(99)) == ("13", "13+14", ""))
lua.execute("MultiBarBottomLeftButton3.action, MultiBarRightButton5.action = nil, nil")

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
      == ["Attack", "Interact", "Inspect", "Cancel", "Jump", "Target friend", "Target enemy", "Assist", "Follow"]
      and all(len(b.body) <= 255 for b in g.Standard.playButtons.values()))
check("on Pads each pad says which trigger, so there are no tags",
      not any(t.shown for t in tags(g)) and len(shapes(g)) == 4)
check("each cluster's own triggers are solid, the others faint, none lit",
      triggers(g) == [("", ""), ("L", ""), ("R", ""), ("LR", "")])
g.shift = True
fire("MODIFIER_STATE_CHANGED")
check("holding the left trigger lights it on the clusters that use it",
      triggers(g) == [("", ""), ("L", "L"), ("R", ""), ("LR", "L")])
g.shift = False
fire("MODIFIER_STATE_CHANGED")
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
drivers = [(f, c) for f, c in g.drivers.items() if f.name != "StandardClusters"]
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

# A window that holds Y (the spellbook, with someone to talk to nearby) keeps it.
see(softinteract=corpse)
lua.execute("""
windowKeys = {}
Standard.taken = { ["6"] = true, PAD4 = true }
Standard.RefreshSwitches()
SetOverrideBinding(windowKeys, true, "PAD4", "CLICK StandardItemMore:LeftButton")
SetOverrideBinding(windowKeys, true, "6", "CLICK StandardItemMore:LeftButton")
""")
see(softinteract=corpse)
see(softinteract=corpse)
check("a window that holds Y keeps it, with something to interact with right there",
      command("PAD4") == command("6") == "CLICK StandardItemMore:LeftButton" and command("5") == INTERACT)
lua.execute("ClearOverrideBindings(windowKeys) Standard.taken = {}")
see(softinteract=corpse)
check("and interact has it back once the window lets go", command("PAD4") == command("6") == INTERACT)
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
       g.cvars.GamePadEmulateShift) == ("1", "1", "0", "PADLTRIGGER")
      and (g.cvars.showTargetOfTarget, g.cvars.assistAttack) == ("0", "0"))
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
check("bars on again", g.MicroMenu.alpha == 0 and covered(g) == COVERS)
slash("size 150")
check("the size still works", abs(g.UIParent.scale - 0.96) < 1e-6)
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
check("and come back after", g.MicroMenu.alpha == 0 and covered(g) == COVERS)

g.inCombat = True
saves = g.saves
slash("keys")
slash("bars off")
check("in combat: no key or button changes", g.saves == saves and g.MicroMenu.alpha == 0)
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("applied when combat ends", g.MicroMenu.alpha == 1)

# The screen layout: given at login, once, with nothing to press.
def anchors(made):
    return {(e.system, e.systemIndex): (e.anchorInfo.point, e.anchorInfo.relativeTo, e.anchorInfo.relativePoint,
                                         e.anchorInfo.offsetX, e.anchorInfo.offsetY)
            for e in made.systems.values() if not e.isInDefaultPosition}


def settings_of(made, system, index):
    entry = [e for e in made.systems.values() if e.system == system and e.systemIndex == index][0]
    return {e.setting: e.value for e in entry.settings.values()}


lua, g, fire = load_addon()
made = g.wrote.layouts[4]
check("on a built-in layout: our own copy is made and chosen, with no reload",
      len(g.wrote.layouts) == 4 and made.layoutName == "Standard Pads" and made.layoutType == 1
      and g.wrote.activeLayout == 4 and g.added == 4 and g.reloads == 0)
at = anchors(made)
check("the four bars are where the clusters go: two at the sides, one over the other in the middle",
      [at[(0, i)][3:] for i in (1, 2, 3, 4)] == [(0, 256), (-335, 104), (335, 104), (0, 104)])
check("you are at the top, and the target level with you", at[(3, 1)][4] == at[(3, 2)][4] == 17.6
      and (at[(3, 1)][0], at[(3, 2)][0]) == ("TOPLEFT", "TOP"))
def on_you(at, made):
    """Your buffs under you, growing down. The pet frame and cast bar sit where they were put."""
    return (at[(3, 8)][1] == "UIParent" and at[(1, None)][1] == "UIParent"
            and at[(6, 1)][:3] == ("TOPLEFT", "UIParent", "TOPLEFT") and at[(6, 1)][4] < at[(3, 1)][4]
            and settings_of(made, 6, 1)[1] == 0)


check("the pet frame, cast bar and buffs are where they were put", on_you(at, made))
check("stance, pet and totem bars share one spot", at[(0, 11)] == at[(0, 12)] == at[(25, None)])
check("the gryphons are in the bottom corners",
      (at[(26, 1)][0], at[(26, 2)][0]) == ("BOTTOMLEFT", "BOTTOMRIGHT") and at[(26, 1)][3:] == (0, 0))
check("each bar is two rows", all(settings_of(made, 0, i)[1] == 2 and settings_of(made, 0, i)[0] == 0
                                  for i in (1, 2, 3, 4)))
g.wrote, g.added, g.activated = None, None, None
g.activeLayout = 1
fire("PLAYER_ENTERING_WORLD")
check("once only: going back to a built-in layout is left alone", g.wrote is None and g.activated is None)

lua, g, fire = load_addon(before='EditModeManagerFrame.layoutInfo = nil')
check("before the game has read your layouts, nothing is saved", g.wrote is None and g.activated is None)
g.EditModeManagerFrame.layoutInfo = lua.table_from({})
fire("EDIT_MODE_LAYOUTS_UPDATED")
check("and it happens once they are read", g.wrote is not None and g.added == 4)

lua, g, fire = load_addon(before='activeLayout = 3')
check("a layout of your own is never changed unasked",
      g.wrote is None and g.activated is None and g.added is None)
g.SlashCmdList["STANDARD"]("layout")
check("asked for, ours is made beside it", g.added == 4 and g.wrote.activeLayout == 4
      and len(anchors(g.wrote.layouts[3])) == 0)

# Pads and Bars each have a layout, so what is moved in one stays put.
lua, g, fire = load_addon(before='stored[1].layoutName = "Standard" activeLayout = 3 '
                                 'StandardDB = { arranged = { Tester = 2 } }')
slash = g.SlashCmdList["STANDARD"]
check("from the last version: Pads get a layout of their own, and Standard is not yet touched",
      g.added == 4 and g.wrote.layouts[4].layoutName == "Standard Pads" and len(anchors(g.wrote.layouts[3])) == 0)
g.wrote = None
slash("flat")
rows = anchors(g.wrote.layouts[3])
check("Flat goes back to Standard, written as the rows were arranged",
      g.wrote.activeLayout == 3 and g.activated == 3 and len(g.wrote.layouts) == 4
      and rows[(0, 1)][:3] == ("TOPLEFT", "MainStatusTrackingBarContainer", "BOTTOMLEFT")
      and settings_of(g.wrote.layouts[3], 0, 1)[1] == 1)
check("with the same things around you, and the target level with you",
      on_you(rows, g.wrote.layouts[3]) and rows[(3, 1)][4] == rows[(3, 2)][4] == 17.6 and rows[(26, 1)] == at[(26, 1)])
lua.execute("stored[1].systems[1].anchorInfo.offsetX = 33")  # moved by hand in Edit Mode
g.wrote, g.activated = None, None
slash("pads")
check("choosing Pads again only chooses their layout", g.wrote is None and g.activated == 4)
slash("flat")
check("and what you moved is still there", g.wrote is None and g.activated == 3
      and lua.eval("stored[1].systems[1].anchorInfo.offsetX") == 33)
slash("layout")
check("/std layout puts ours back as it was", lua.eval("stored[1].systems[1].anchorInfo.offsetX") == 0)
g.inCombat = True
g.activated = None
slash("pads")
check("chosen in a fight, it waits", g.activated is None)
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("and follows when it ends", g.activated == 4)

lua, g, fire = load_addon(before='toggles = { true, false, false, true, false, false, false }')
check("bars 2-4 switched off are turned on, others left alone, and a reload suggested",
      list(g.toggles.values()) == [True, True, True, True, False, False, False] and g.reloads == 0
      and any("/reload" in line for line in g.printed.values()))

# The clusters.
lua, g, fire = load_addon()
ticker = [f for f in g.frames.values() if f.scripts.OnUpdate is not None][0]
slash = g.SlashCmdList["STANDARD"]
handler = ours(g, name="StandardClusters")[0]


def placed(name):
    spot = g[name].placed
    return (spot[1], spot[2], spot[3]) if spot is not None else None


def is_on(name, bar_name, x, y):
    spot = placed(name)
    if spot is None or spot[1:] != (x, y):
        return False
    anchored = ours(g, name=spot[0].name)
    return len(anchored) == 1 and g.rawequal(anchored[0].anchor, g[bar_name])


def hold(layer, shift=False, alt=False):
    g.shift, g.alt = shift, alt
    handler.attributes["state-layer"] = str(layer)
    g.runSnippet(handler, handler.attributes["_onstate-layer"])
    fire("MODIFIER_STATE_CHANGED")


check("the buttons are clear of bar 1, which takes the mouse",
      min(g.ActionButton1.level, g.MultiBarBottomLeftButton1.level) > 50)
check("each cluster sits on its own bar: cross, faces, shoulders, Select and Start",
      all(is_on(p + str(n), b, x, y) for p, b in zip(PREFIXES, ("MainActionBar", "MultiBarBottomLeft",
                                                             "MultiBarBottomRight", "MultiBarRight"))
          for n, x, y in ((1, -145, 0), (2, -95, 50), (4, -95, -50), (6, 95, 50), (10, 193.75, 62.5),
                          (12, 30, 62.5))))
check("the trigger snippet follows both triggers", "[mod:shift,mod:alt] 4" in g.drivers[handler])
check("the one not needing a trigger is full size, the others smaller",
      (g.ActionButton1.scale, g.MultiBarBottomLeftButton1.scale) == (1, 0.8) and g.ActionButton1.alpha == 1)
check("the buttons in the corners are smaller", (g.ActionButton9.scale, g.ActionButton12.scale,
      g.MultiBarBottomLeftButton9.scale) == (0.8, 0.8, 0.8 * 0.8) and g.ActionButton8.scale == 1)
check("face buttons are round, the D-pad's square",
      "circleslot" in g.ActionButton5.normal and "squareslot" in g.ActionButton1.normal
      and "squareslot" in g.ActionButton9.normal and len(dict(g.ActionButton5.icon.masks)) == 1)


def badges(n):
    """Where the controller's picture and the mouse's sit on button n of the main bar."""
    button = g["ActionButton" + str(n)]
    outline = [f for f in g.frames.values() if f.anchor is not None and f.icon is not None
               and g.rawequal(f.anchor, button)][0]
    mouse = [f for f in g.frames.values() if f.mouse is not None and f.anchor is not None
             and g.rawequal(f.anchor, button)][0].mouse
    return (outline.icon.point, outline.icon.relative), (mouse.point, mouse.relative)


def badge_shown(n):
    button = g["ActionButton" + str(n)]
    return [f for f in g.frames.values() if f.anchor is not None and f.icon is not None
            and g.rawequal(f.anchor, button)][0].icon.shown


check("in the corners, Select is round; the shoulders and Start are square",
      all("squareslot" in g["ActionButton" + str(n)].normal for n in (9, 10, 12))
      and "circleslot" in g.ActionButton11.normal)
check("the D-pad's buttons have no picture of their own: the D-pad has arrows",
      badge_shown(1) is False and badge_shown(5) is not False)
check("the corner buttons' pictures are over them",
      all(badges(n)[0] == ("BOTTOM", "TOP") for n in (9, 10, 11, 12)))
g.ActionButton5.UpdateButtonArt(g.ActionButton5)
check("and stay so when the game redraws them", "circleslot" in g.ActionButton5.normal)
hold(2, shift=True)
check("holding the left trigger grows its cluster, in front",
      (g.ActionButton1.scale, g.MultiBarBottomLeftButton1.scale) == (0.8, 1)
      and g.MultiBarBottomLeftButton1.level > g.ActionButton1.level)
hold(1)

slash("active")
fire("MODIFIER_STATE_CHANGED")
check("Active: every cluster is in bar 4's spot, only one to be seen",
      is_on("ActionButton1", "MultiBarRight", -145, 0) and is_on("MultiBarBottomLeftButton1", "MultiBarRight", -145, 0)
      and (g.ActionButton1.alpha, g.MultiBarBottomLeftButton1.alpha, g.ActionButton1.scale) == (1, 0, 1))
check("with only its covers and labels", covered(g) == sorted(n for n in COVERS if n.startswith("ActionButton"))
      and sorted(n for n, f in labels(g).items() if f.shown) == bar("ActionButton") and len(shapes(g)) == 1)
clicks = click_buttons(g)
check("the hidden clusters' click catchers lie underneath",
      clicks["ActionButton12"].level > g.ActionButton12.level > clicks["MultiBarBottomLeftButton12"].level)
hold(2, shift=True)
check("a trigger swaps which is seen",
      (g.ActionButton1.alpha, g.MultiBarBottomLeftButton1.alpha) == (0, 1)
      and sorted(n for n, f in labels(g).items() if f.shown) == bar("MultiBarBottomLeftButton")
      and clicks["MultiBarBottomLeftButton12"].level > g.MultiBarBottomLeftButton12.level)
hold(1)

slash("all")
check("All: all four", g.StandardDB.view == "all"
      and g.MultiBarBottomLeftButton1.alpha == 1 and is_on("MultiBarBottomLeftButton1", "MultiBarBottomLeft", -145, 0))
slash("active")
slash("size 150")
check("Active at a bigger size: the one in use", g.StandardDB.view == "active"
      and abs(g.UIParent.scale - 0.96) < 1e-6 and g.MultiBarBottomLeftButton1.alpha == 0)
g.inCombat = True
slash("all")
check("in a fight the clusters are not moved", is_on("ActionButton1", "MultiBarRight", -145, 0))
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("and follow when it ends", is_on("ActionButton1", "MainActionBar", -145, 0))

slash("bars")
ticker.scripts.OnUpdate(ticker, 0.25)
BOTH_WAYS = tuple(zip(PREFIXES, ("MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight")))
SHAPE = ((1, -188, -23), (4, -47, -23), (5, 47, -23), (8, 188, -23), (9, -188, 24), (10, 188, 24), (11, -47, 24),
         (12, 47, 24))


def shaped(bar_name=None):
    return all(is_on(p + str(n), bar_name or b, x, y) for p, b in BOTH_WAYS for n, x, y in SHAPE)


check("Action Bars: two lines on each bar, the shoulders over the ends, Select and Start over the middle",
      g.StandardDB.kind == "bars" and shaped()
      and all(g[p + str(n)].alpha == 1 for p in PREFIXES for n in range(1, 13)))
check("the one held full size, the others smaller", all(g[p + "1"].scale == (1 if p == "ActionButton" else 0.8)
                                                       for p in PREFIXES))
hold(2, shift=True)
check("and a trigger changes which", (g.ActionButton1.scale, g.MultiBarBottomLeftButton1.scale) == (0.8, 1))
hold(1)
check("square, with round ones for Select and Start",
      all(("circleslot" in g[p + str(n)].normal) == (n >= 11) and ("gamepad" in g[p + str(n)].normal) == (n >= 11)
          for p in PREFIXES for n in range(1, 13)))


check("the shoulders' pictures are over them, and their mouse outside, left and right",
      badges(9) == (("BOTTOM", "TOP"), ("RIGHT", "LEFT")) and badges(10) == (("BOTTOM", "TOP"), ("LEFT", "RIGHT")))
check("Select's and Start's are outside, toward each other",
      badges(11)[0] == ("LEFT", "RIGHT") and badges(12)[0] == ("RIGHT", "LEFT"))
check("the others stay on their button", badges(1)[0] == badges(5)[0] == ("TOPLEFT", "TOPLEFT"))
side = {t.strings[1].value: (button_of(g, t.anchor), t.corner) for t in tags(g)}
check("its tags outside the eight", [side[n] for n in ("Shift", "Alt", "Shift+Alt")]
      == [("MultiBarBottomLeftButton1", "RIGHT"), ("MultiBarBottomRightButton8", "LEFT"),
          ("MultiBarRightButton8", "LEFT")])
own = [s for s in g.stored.values() if s.layoutName == "Standard Bars"]
moved = anchors(own[0]) if own else {}
check("with a layout of its own: two bars each side, the class bars between the lower and upper ones",
      [moved.get((0, i), (None,) * 5)[3:] for i in (1, 2, 3, 4)] == [(-240, 30), (-240, 180), (240, 180), (240, 30)]
      and moved[(0, 11)][3:] == moved[(0, 12)][3:] == (0, 128))
slash("active")
fire("MODIFIER_STATE_CHANGED")
middle = ours(g, name="StandardClusterSpotMiddle")[0]
check("Active: the held one is in the middle, between bars 1 and 4",
      shaped("StandardClusterSpotMiddle") is False and placed("ActionButton1")[0].name == "StandardClusterSpotMiddle"
      and placed("MultiBarRightButton1")[0].name == "StandardClusterSpotMiddle"
      and g.rawequal(middle.anchor, g.MainActionBar) and (g.ActionButton1.alpha, g.MultiBarBottomLeftButton1.alpha) == (1, 0))
slash("all")
slash("flat")
ticker.scripts.OnUpdate(ticker, 0.25)


def in_place(name):
    spot = placed(name)
    return spot is not None and g.rawequal(spot[0], g[name].container) and spot[1:] == (0, 0)


def glows():
    return sorted(button_of(g, f.anchor) for f, glow in g.glowing.items()
                  if f.shown and glow.shown and button_of(g, f.anchor))  # the pads' triggers glow too


def wears_art(name):
    return "gamepad" in (g[name].normal or "")


check("Flat: every button in the game's own place, at full size",
      all(in_place(p + str(n)) and g[p + str(n)].scale == 1 and g[p + str(n)].alpha == 1
          for p in PREFIXES for n in range(1, 13)))
check("and every picture back on its button", all(badges(n)[0] == ("TOPLEFT", "TOPLEFT") for n in (9, 10, 11, 12))
      and badges(9)[1] == ("TOPRIGHT", "TOPRIGHT"))
check("in the game's own square art, but Select and Start round as ever",
      not any(wears_art(p + str(n)) for p in PREFIXES for n in range(1, 11))
      and all("circleslot" in g[p + str(n)].normal for p in PREFIXES for n in (11, 12))
      and len(dict(g.ActionButton5.icon.masks)) == 0)
check("the held bar glows, with no pads", glows() == bar("ActionButton") and shapes(g) == [])
hold(2, shift=True)
check("and the glow follows the trigger", glows() == bar("MultiBarBottomLeftButton"))
hold(1)
side = {t.strings[1].value: (button_of(g, t.anchor), t.corner) for t in tags(g)}
check("tags on the outer sides: left of the left bar, right of the right bars",
      [side[n] for n in ("Shift", "Alt", "Shift+Alt")]
      == [("MultiBarBottomLeftButton1", "RIGHT"), ("MultiBarBottomRightButton12", "LEFT"),
          ("MultiBarRightButton12", "LEFT")])
slash("active")
fire("MODIFIER_STATE_CHANGED")


def on_bar_1(name, n):
    spot = placed(name)
    return (spot is not None and spot[0].name == "StandardClusterSpot1" and spot[1:] == ((n - 6.5) * 47, 0))


check("Active bars: one row on bar 1, whichever is held",
      all(on_bar_1(p + str(n), n) for p in PREFIXES for n in range(1, 13))
      and (g.ActionButton1.alpha, g.MultiBarBottomLeftButton1.alpha) == (1, 0)
      and g.ActionButton1.level > 50
      and sorted(n for n, f in labels(g).items() if f.shown) == bar("ActionButton"))
active = [s for s in g.stored.values() if s.layoutName == "Standard Active"]
moved = anchors(active[0]) if active else {}
check("with a layout of its own, chosen: the XP bar at the very bottom and bar 1 over it",
      len(active) == 1 and g.stored[g.activeLayout - 2].layoutName == "Standard Active"
      and moved[(0, 1)] == ("BOTTOM", "UIParent", "BOTTOM", 0, 22)
      and moved[(15, 1)] == ("BOTTOM", "UIParent", "BOTTOM", 0, 0))
check("with the class bars in one spot above it",
      moved[(0, 11)] == moved[(0, 12)] == moved[(25, None)] == ("BOTTOM", "UIParent", "BOTTOM", 0, 71))

g.editorOpen = True
g.editorHooks["OnShow"](g.EditModeManagerFrame)
check("in Edit Mode the buttons are back in the game's places, all four bars there to move",
      all(in_place(p + str(n)) and g[p + str(n)].alpha == 1 for p in PREFIXES for n in range(1, 13)))
g.editorOpen = False
g.editorHooks["OnHide"](g.EditModeManagerFrame)
check("and rearranged again when it closes",
      all(on_bar_1(p + str(n), n) for p in PREFIXES for n in range(1, 13)) and g.ActionButton1.alpha == 1
      and g.MultiBarBottomLeftButton1.alpha == 0)

hold(2, shift=True)
check("a trigger swaps which row is seen",
      (g.ActionButton1.alpha, g.MultiBarBottomLeftButton1.alpha) == (0, 1)
      and glows() == [])  # one row is all there is to see: nothing to pick out
hold(1)
slash("all")
fire("MODIFIER_STATE_CHANGED")


def numbered():
    """The buttons whose key number and mouse picture can be seen."""
    return sorted(n for n, f in labels(g).items() if f.shown and f.text.alpha == 1 and f.mouse.alpha == 1)


check("key numbers and mouse pictures only on the bar in use", numbered() == bar("ActionButton"))
hold(2, shift=True)
check("following the trigger", numbered() == bar("MultiBarBottomLeftButton"))
hold(1)


def slot_names():
    return sorted(button_of(g, b) for b in g.Standard.SlotButtons().values())


g.ActionButton1.GetAlpha = lua.eval("function(self) return self.alpha end")
for p in PREFIXES:
    for n in range(1, 13):
        g[p + str(n)].GetAlpha = g.ActionButton1.GetAlpha
        g[p + str(n)].IsVisible = lua.eval("function() return true end")
free = sorted(n for p in PREFIXES for n in (p + str(i) for i in range(1, 13)) if n not in COVERS)
check("what can be put on a slot can go on any without a fixed action", slot_names() == free)
slash("active")
check("in Active only the bar in use", slot_names() == sorted(n for n in free if n.startswith("ActionButton")))
slash("all")

slash("pads")
ticker.scripts.OnUpdate(ticker, 0.25)
check("and back to Pads", wears_art("ActionButton5") and is_on("ActionButton1", "MainActionBar", -145, 0)
      and glows() == [] and len(shapes(g)) == 4 and g.MultiBarBottomLeftButton1.scale == 0.8)

g.MainActionBar.BorderArt.alpha, g.dividers[2].alpha = 1, 1
ticker.scripts.OnUpdate(ticker, 0.25)
check("bar 1's own frame and dividers are seen through, as they come",
      (g.MainActionBar.BorderArt.alpha, g.dividers[1].alpha, g.dividers[2].alpha) == (0, 0, 0))
slash("bars off")
check("bars off puts the frame back", (g.MainActionBar.BorderArt.alpha, g.dividers[1].alpha) == (1, 1))
check("and the buttons in the game's own places and looks",
      g.ActionButton5.placed[1] is not None and g.rawequal(g.ActionButton5.placed[1], g.ActionButton5.container)
      and (g.ActionButton5.scale, g.ActionButton5.alpha, g.ActionButton5.level) == (1, 1, 3)
      and g.ActionButton5.normal == "UI-HUD-ActionBar-IconFrame" and len(dict(g.ActionButton5.icon.masks)) == 0)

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
check("login in combat touches nothing", g.MicroMenu.alpha == 1 and g.saves == 0
      and [f.name for f in ours(g, template="SecureActionButtonTemplate")]
      == ["StandardSpellbookButton"])  # made as the addon loads, before the fight counts
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
fire("PLAYER_ENTERING_WORLD")
check("builds and sets up after combat", g.MicroMenu.alpha == 0 and g.saves == 1)

# Dragging a spell: the game raises the bar, and what is drawn on its buttons goes with it.
lua, g, fire = load_addon()


def drawn_on(name):
    return sorted({f.strata for f in g.frames.values()
                   if f.kind == "Frame" and (g.rawequal(f.covered, g[name]) or g.rawequal(f.anchor, g[name]))})


lua.execute("MainActionBar.holding = true MainActionBar:UpdateFrameStrata()")
check("while a spell is held, the fixed actions are raised with their bar",
      drawn_on("ActionButton5") == ["TOOLTIP"] and drawn_on("MultiBarBottomLeftButton11") == ["MEDIUM"])
lua.execute("MainActionBar.holding = false MainActionBar:UpdateFrameStrata()")
check("and come back down after", drawn_on("ActionButton5") == ["MEDIUM"])

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
