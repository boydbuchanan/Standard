"""Runs Standard/Window.lua, Grid.lua and Actions.lua in Lua 5.1 and presses their keys the way the game would.

Run from the project folder:  python tools/test_grid.py
The secure snippets are run against handles that only offer what the game's restricted handles offer
here. It cannot detect taint or a blocked action; only the game can.
"""
import sys
from pathlib import Path

from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parent.parent
source = (root / "Standard" / "Grid.lua").read_text(encoding="utf-8")
actions = (root / "Standard" / "Actions.lua").read_text(encoding="utf-8")
window_lua = (root / "Standard" / "Window.lua").read_text(encoding="utf-8")

STUBS = r"""
_G.Standard = { commands = {} }
inCombat, level = false, 10
function InCombatLockdown() return inCombat end
function UnitLevel() return level end

local function nothing() end
local function widget()
    local w = {}
    w.SetAllPoints, w.SetHeight, w.SetWidth, w.SetSize = nothing, nothing, nothing, nothing
    function w:SetPoint(...) self.point = { ... } end
    w.SetVertexColor = nothing
    function w:SetRotation(angle) self.turned = angle end
    w.SetColorTexture, w.SetTextColor, w.ClearAllPoints = nothing, nothing, nothing
    function w:SetBlendMode(m) self.blend = m end
    w.SetTexCoord, w.AddMaskTexture = nothing, nothing
    function w:SetShown(v) self.hidden = not v end
    function w:Show() self.hidden = false end
    function w:Hide() self.hidden = true end
    function w:SetAtlas(a) self.atlas = a end
    function w:SetTexture(t) self.texture = t end
    function w:SetDesaturated(v) self.grey = v end
    function w:SetAlpha(v) self.alpha = v end
    w.SetWordWrap = nothing
    function w:SetText(t) self.value = t end
    w.SetFontObject = nothing
    function w:GetStringWidth() return 60 end
    function w:GetStringHeight() return 30 end
    return w
end

frames, named, overrides, used, did = {}, {}, {}, {}, {}
function CreateFrame(kind, name, parent, template)
    local f = { name = name, template = template, events = {}, scripts = {}, attributes = {}, refs = {},
                wraps = {}, clicks = { AnyUp = true }, shown = true, strings = {}, hooks = {},
                textures = {}, parent = parent }
    f.SetPushedAtlas, f.SetHighlightAtlas, f.SetHighlightTexture = nothing, nothing, nothing
    function f:SetNormalAtlas(a) self.normal = a end
    function f:SetFrameLevel(l) self.level = l end
    function f:SetScale(s) self.scale = s end
    function f:CreateMaskTexture() return widget() end
    function f:EnableKeyboard(v) self.keyboard = v end
    function f:SetClampedToScreen() end
    function f:EnableGamePadButton(v) self.pad = v end
    function f:SetPropagateKeyboardInput(v) self.propagate = v end
    function f:HookScript(n, fn)
        local first = self.hooks[n]
        self.hooks[n] = first and function(...) first(...) fn(...) end or fn
    end
    function f:SetText(t) self.label = t end
    function f:SetEnabled(v) self.enabled = v end
    if template == "UIPanelButtonTemplate" then
        f.Left, f.Middle, f.Right = widget(), widget(), widget()
        function f:SetNormalFontObject(o) self.font = o end
    end
    function f:SetChecked(v) self.checked = v and true or false end
    function f:GetChecked() return self.checked end
    function f:GetWidth() return 140 end
    function f:Fire(n) if self.hooks[n] then self.hooks[n](self) end end
    if template == "PortraitFrameFlatBaseTemplate" then
        function f:SetTitle(t) self.title = t end
        f.TitleContainer = {}
        function f:SetPortraitToAsset(t) self.portrait = t end
        function f:SetBorder(layout) self.border = layout end
        f.SetPortraitTextureSizeAndOffset, f.SetTitleOffsets = nothing, nothing
        f.PortraitContainer = { portrait = widget(), CircleMask = widget() }
        f.PortraitContainer.CircleMask.ClearAllPoints = nothing
    end
    f.SetFrameStrata, f.ClearAllPoints = nothing, nothing
    function f:SetSize(w, h) self.width, self.height = w, h end
    function f:SetHeight(h) self.height = h end
    function f:GetHeight() return self.height end
    function f:SetPoint(...) self.point = { ... } end
    f.SetAllPoints, f.EnableMouse, f.RegisterForDrag = nothing, nothing, nothing
    function f:IsVisible() return self.shown end
    function f:IsShown() return self.shown end
    function f:RegisterForClicks(...) self.clicks = {} for _, c in ipairs({ ... }) do self.clicks[c] = true end end
    function f:GetFrameLevel() return 1 end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetAttribute(k, v) self.attributes[k] = v end
    function f:GetAttribute(k) return self.attributes[k] end
    function f:Show()
        local was = self.shown
        self.shown = true
        if not was then self:Fire("OnShow") end
    end
    function f:Hide()
        local was = self.shown
        self.shown = false
        if was then
            if self.scripts.OnHide then self.scripts.OnHide(self) end
            self:Fire("OnHide")
        end
    end
    function f:SetShown(v) if v then self:Show() else self:Hide() end end
    function f:CreateTexture() local t = widget() self.textures[#self.textures + 1] = t return t end
    function f:CreateFontString() local t = widget() self.strings[#self.strings + 1] = t return t end
    frames[#frames + 1] = f
    if name then named[name], _G[name] = f, f end -- as the game does
    return f
end
UIParent = CreateFrame("Frame", "UIParent")
GameMenuFrame = CreateFrame("Frame", "GameMenuFrame")
local function menuButton(y)
    local b = { points = { "TOPLEFT", GameMenuFrame, "TOPLEFT", 28, y } }
    function b:GetPoint() return unpack(self.points) end
    function b:ClearAllPoints() self.points = {} end
    function b:SetPoint(...) self.points = { ... } end
    return b
end
GameMenuFrame.buttons = { menuButton(-48), menuButton(-84) }
-- As the game's does: every button is put back in its place, each time.
function GameMenuFrame:Layout()
    self.height = 400
    for i, b in ipairs(self.buttons) do b:SetPoint("TOPLEFT", self, "TOPLEFT", 28, -48 - (i - 1) * 36) end
end
function HideUIPanel(frame) frame.shown = false end
Minimap = CreateFrame("Frame", "Minimap")
ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags")
ContainerFrameCombinedBags.shown = false
opened = {}
function ShowUIPanel(name) opened[#opened + 1] = name end
function hooksecurefunc(a, b, c)
    local target, name, fn = _G, a, b
    if c then target, name, fn = a, b, c end
    local first = target[name]
    target[name] = function(...) first(...) fn(...) end
end
asked = {}
size, view, kind = 1, "all", "pads"
function Standard.GetKind() return kind end
function Standard.SetKind(k) kind = k end
function Standard.GetSize() return size end
function Standard.SetSize(v) size = v end
function Standard.GetView() return view end
Standard.commands.layout = function() asked[#asked + 1] = "layout" end
function Standard.SetView(v) view = v end
Standard.commands.bars = function(a) asked[#asked + 1] = "bars " .. a StandardDB.bars = a == "on" end
Standard.commands.keys = function(a) asked[#asked + 1] = "keys " .. a end
C_Texture = { GetAtlasInfo = function() return { width = 55, height = 60 } end }
placed = {}
function Standard.PlaceGameMenuButton(slot) placed[#placed + 1] = slot end
function Standard.WindowKey(command) return command == "TOGGLECHARACTER0" and "C" or nil end
function Standard.PadIcon(n) return "pad-" .. n end
-- Bars.lua's, on the four bars below.
function Standard.TriggersFor(has)
    local held = { {}, { 13 }, { 14 }, { 13, 14 } }
    local bars = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton" }
    for n, name in ipairs(bars) do
        for i = 1, 12 do
            if has(_G[name .. i].action) then
                return held[n]
            end
        end
    end
    return {}
end
bound9 = "" -- what key 9 does
boundSpellbook = "" -- what Alt+= does
function GetBindingAction(key) return key == "9" and bound9 or key == "ALT-=" and boundSpellbook or "" end
Standard.playButtons = {
    { id = "play-Attack", title = "Attack", macro = "Attack", body = "/startattack", icon = "INV_Sword_04", where = "5 / X" },
    { id = "play-Jump", title = "Jump", macro = "Jump", body = "/click J LeftButton 1\n/click J LeftButton 0",
      icon = "Ability_Rogue_Sprint", where = "8 / A" },
}
GameTooltip = { SetOwner = nothing, SetHyperlink = nothing, SetSpellByID = nothing, SetPetAction = nothing,
                SetText = nothing, Show = nothing, Hide = nothing, lines = {} }
shift, alt = false, false
function IsShiftKeyDown() return shift end
function IsAltKeyDown() return alt end
UIErrorsFrame = { AddMessage = function(self, text) self.last = text end }
-- As Bars.lua has it: bar 2 is the left trigger's, and A on its own is Jump.
Standard.FRIEND = "CLICK StandardFriendButton:LeftButton"
Standard.FRIEND_CLICK = "/click StandardFriendButton LeftButton"
function Standard.BarsOn() return true end
placed = {}
function Standard.SetPlacing(on) placed[#placed + 1] = on end
function Standard.BindTarget(layer, key)
    if key == "PAD1" and layer == 1 then return nil, "A is Jump. Pick another." end
    local n = ({ PADDUP = 2, ["2"] = 2, PAD1 = 8 })[key]
    if not n then return end
    local bar = ({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
        "MultiBarRightButton" })[layer]
    return _G[bar .. n], ({ "", "LT + ", "RT + ", "LT + RT + " })[layer] .. ({ [2] = "D-pad up", [8] = "A" })[n]
end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
class = "NONE" -- a class with nothing of its own, for what everyone gets
function UnitClass() return "name", class end
function UnitName() return "Curses" end
UISpecialFrames, tinsert = {}, table.insert
printed = {}
function print(text) printed[#printed + 1] = text end
C_Timer = { After = function(_, fn) fn() end }

-- Pet bar: slot = { name, texture, isToken, spellID }
_G.PET_ATTACK_TEXTURE, _G.PET_MODE_TEXTURE = "attack", "mode"
function voidwalker()
    petBar = { { "PET_ACTION_ATTACK", "PET_ATTACK_TEXTURE", true }, { "PET_ACTION_FOLLOW", "PET_ATTACK_TEXTURE", true },
        { "PET_ACTION_MOVE_TO", "PET_ATTACK_TEXTURE", true }, { "Torment", "torment", false, 3716 },
        { "Sacrifice", "sacrifice", false, 7812 }, nil, nil, { "PET_MODE_ASSIST", "PET_MODE_TEXTURE", true },
        { "PET_MODE_DEFENSIVEASSIST", "PET_MODE_TEXTURE", true }, { "PET_MODE_PASSIVE", "PET_MODE_TEXTURE", true } }
end
petBar = {}
function UnitExists(unit) return unit == "pet" and next(petBar) ~= nil end
function GetPetActionInfo(i)
    local a = petBar[i]
    if a then return a[1], a[2], a[3], false, false, false, a[4] end
end
-- The shaman's totems by element: 1 fire, 2 earth, 3 water, 4 air.
totems = { { 3599 }, { 8071, 2484 }, { 5394 }, {} }
function GetMultiCastTotemSpells(slot) return unpack(totems[slot]) end

-- The warrior's stance list: { spell, override, known }
stances = { { 2457, 0, true }, { 71, 0, true }, { 2458, 0, false } }
-- The hunter's Pet Utilities and the warlock's demons.
flyouts = { [269] = stances,
            [250] = { { 3561, 0, true } }, [251] = { { 3567, 0, false } }, -- teleports, each faction
            [248] = { { 10059, 0, true } }, [249] = {},                   -- portals
            [262] = { { 5487, 0, true }, { 768, 0, false } },             -- forms
            [264] = { { 19740, 0, true } }, [273] = { { 1022, 0, true } }, [272] = { { 25782, 0, true } },
            [267] = { { 883, 0, true }, { 982, 0, true }, { 6991, 0, true }, { 2641, 0, false } },
            [259] = { { 688, 0, true }, { 697, 0, true }, { 712, 0, false } },
            [253] = { { 13163, 0, true }, { 13165, 0, true }, { 14318, 0, true }, { 5118, 0, false } },
            -- The game lists a higher rank first here.
            [270] = { { 10301, 0, true }, { 7294, 0, true }, { 465, 0, true } } }
function GetFlyoutInfo(id) return "list", "", #(flyouts[id] or {}) end
function GetFlyoutSlotInfo(id, i) return unpack(flyouts[id][i]) end

-- Macros, the cursor and the action bars.
macros, cursor, bar = {}, nil, {}
function GetMacroInfo(i) local m = macros[i] if m then return m.name, m.icon, m.body end end
function GetMacroSpell() end
function GetMacroItem() end
function GetNumMacros() return #macros, 0 end
function CreateMacro(name, icon, body) macros[#macros + 1] = { name = name, icon = icon, body = body } end
function EditMacro(i, name, icon, body)
    assert(not inCombat, "EditMacro in combat")
    macros[i] = { name = name, icon = icon, body = body }
end
function Standard.DrawArt(texture, art) texture.art = art end
function PickupMacro(i) cursor = { "macro", i } end
function PlaceAction(slot) cursor, bar[slot] = bar[slot], cursor end
function GetCursorInfo() if cursor then return unpack(cursor) end end
function ClearCursor() cursor = nil end
function PickupAction(slot) cursor, bar[slot] = bar[slot], nil end
C_ActionBar = {
    HasAction = function(slot) return bar[slot] ~= nil end,
    GetActionText = function(slot) local a = bar[slot] return a and a[1] == "macro" and macros[a[2]].name or nil end,
}
for n, name in ipairs({ "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton" }) do
    for i = 1, 12 do _G[name .. i] = { action = (n - 1) * 12 + i } end
end

function SecureHandlerSetFrameRef(frame, label, to) frame.refs[label] = to end
function RegisterStateDriver(f, state, cond) f.driver = state end
function SecureHandlerWrapScript(frame, script, header, pre, post)
    frame.wraps[#frame.wraps + 1] = { header = header, pre = pre, post = post }
end

local handle
local function run(body, signature, frame, control, ...)
    local env = setmetatable({ PlayerInCombat = function() return inCombat end, control = control },
        { __index = _G })
    local chunk = assert(loadstring("local " .. signature .. " = ...\n" .. body))
    setfenv(chunk, env)
    return chunk(handle(frame), ...)
end

-- What restricted code can do with a frame.
function handle(f)
    local h = { frame = f }
    function h:GetFrameRef(label) return f.refs[label] and handle(f.refs[label]) end
    function h:GetAttribute(k) return f.attributes[k] end
    function h:SetAttribute(k, v) f.attributes[k] = v end
    function h:RunAttribute(k) run(f.attributes[k], "self", f) end
    function h:IsShown() return f.shown end
    function h:Show()
        local was = f.shown
        f.shown = true
        if not was and f.hooks.OnShow then f.hooks.OnShow(f) end
    end
    function h:Hide()
        local was = f.shown
        f.shown = false
        if was and f.hooks.OnHide then f.hooks.OnHide(f) end
    end
    function h:ClearAllPoints() f.on = nil end
    function h:SetPoint(_, to) f.on = to.frame end
    function h:ClearBindings() overrides[f] = nil end
    function h:SetBindingClick(_, key, name, button)
        overrides[f] = overrides[f] or {}
        overrides[f][key] = { name, button }
    end
    function h:SetBinding(_, key, command)
        overrides[f] = overrides[f] or {}
        overrides[f][key] = { command = command }
    end
    return h
end

function SetOverrideBinding(owner, _, key, command)
    overrides[owner] = overrides[owner] or {}
    overrides[owner][key] = { command = command }
end
function ClearOverrideBindings(owner) overrides[owner] = nil end

function SecureHandlerExecute(f, body)
    assert(not inCombat, "SecureHandlerExecute in combat")
    run(body, "self", f)
end

-- A click as the game delivers it: the wrappers (latest first), then what the button itself does.
function click(name, button, down)
    local f = named[name]
    if not f.clicks[down and "AnyDown" or "AnyUp"] then return end
    local after = {}
    for i = #f.wraps, 1, -1 do
        local wrap = f.wraps[i]
        local new, message = run(wrap.pre, "self, button, down", f, handle(wrap.header), button, down)
        if new == false then return end
        if wrap.post and message then after[#after + 1] = wrap end
    end
    if f.template == "SecureActionButtonTemplate" then
        if not down then -- useOnKeyDown is false
            if f.attributes.type == "item" then used[#used + 1] = f.attributes.item
            elseif f.attributes.type == "macro" then did[#did + 1] = f.attributes.macrotext
            elseif f.attributes.type == "spell" then used[#used + 1] = "spell " .. f.attributes.spell
            elseif f.attributes.type == "pet" then used[#used + 1] = "pet " .. f.attributes.action end
        end
    elseif f.attributes._onclick then
        run(f.attributes._onclick, "self, button", f, nil, button)
    end
    for _, wrap in ipairs(after) do
        run(wrap.post, "self", f, handle(wrap.header))
    end
end

-- Keys: whatever the open menu has bound them to. False if it has not bound them.
local function bound(key)
    for _, keys in pairs(overrides) do
        if keys[key] then return keys[key] end
    end
end
commands = {} -- game bindings an open menu has put on a key, as they are pressed
function down(key)
    local b = bound(key)
    if not b then return false end
    if b.command then commands[#commands + 1] = b.command else click(b[1], b[2], true) end
    return true
end
function up(key)
    local b = bound(key)
    if not b then return false end
    if not b.command then click(b[1], b[2], false) end
    return true
end

-- Bags. item = { spell, class, subclass, minLevel, itemLevel }
items = {
    [1] = { "Food", 0, 5, 1, 5 },      -- bread
    [2] = { "Food", 0, 5, 5, 15 },     -- better bread
    [3] = { "Drink", 0, 5, 5, 15 },    -- water
    [4] = { "Food", 0, 5, 25, 35 },    -- too high level
    [5] = { nil, 2, 7, 1, 10 },        -- a sword
    [6] = { "Food", 0, 5, 1, 10 },     -- a buff food
    [7] = { "Food", 0, 5, 1, 4 }, [8] = { "Food", 0, 5, 1, 3 }, [9] = { "Food", 0, 5, 1, 2 },
    [10] = { "Food", 0, 5, 1, 1 }, [11] = { "Food", 0, 5, 1, 1 }, [12] = { "Food", 0, 5, 1, 1 },
    [13] = { "Healing Potion", 0, 1, 1, 5 },
    [14] = { "Healing Potion", 0, 1, 3, 13 },
    [15] = { "Restore Mana", 0, 1, 5, 15 },
    [16] = { "Speed", 0, 1, 5, 15 },     -- swiftness potion
    [17] = { "Intellect", 0, 4, 5, 15 }, -- a scroll
    [18] = { "Rumsey Rum", 0, 5, 0, 1 },
    [19] = { "First Aid", 0, 7, 1, 10 }, -- a bandage
    [20] = { "First Aid", 0, 7, 1, 20 }, -- a better one
    [21] = { "Soulstone Resurrection", 0, 8, 1, 18 },
    [22] = { "Nutritious Food", 0, 5, 5, 25 }, -- well fed
    [23] = { "Nutritious Drink", 0, 5, 5, 25 },
    [4360] = { "Rough Copper Bomb", 0, 0, 0, 14 },
    [4365] = { "Coarse Dynamite", 0, 0, 0, 20 },
    [4367] = { "Small Seaforium Charge", 0, 0, 0, 25 }, -- opens locks: not a bomb
    [30] = { "Elixir", 0, 2, 1, 20 }, [31] = { "Flask", 0, 3, 1, 10 },
    -- Bandages as the game has them: one item level, told apart only by the First Aid they need.
    [1251] = { "First Aid", 0, 7, 0, 1 }, [2581] = { "First Aid", 0, 7, 0, 1 },
    [3530] = { "First Aid", 0, 7, 0, 1 }, [8544] = { "First Aid", 0, 7, 0, 1 },
    [14529] = { "First Aid", 0, 7, 0, 52 },
    [19066] = { "First Aid", 0, 7, 10, 55 }, -- a battleground one, not usable elsewhere
    [6947] = { "Instant Poison", 0, 8, 20, 20 }, [6949] = { "Instant Poison II", 0, 8, 28, 28 },
    [2892] = { "Deadly Poison", 0, 8, 30, 30 },
}
counts = {}
bags = { [0] = { 1, 5, 3, 2 }, [1] = { 4, 6, 1, 13, 14, 15, 16, 17, 18 } }
C_Container = { GetContainerNumSlots = function(b) return bags[b] and #bags[b] or 0 end,
                GetContainerItemID = function(b, s) return bags[b][s] end }
local SPELLS = { [1249506] = "Nutritious Food", [1249906] = "Nutritious Drink", [20707] = "Soulstone Resurrection",
    [433] = "Food", [430] = "Drink", [439] = "Healing Potion", [437] = "Restore Mana", [2457] = "Battle Stance", [71] = "Defensive Stance",
    [136] = "Mend Pet", [755] = "Health Funnel", [6991] = "Feed Pet", [883] = "Call Pet", [982] = "Revive Pet",
    [688] = "Summon Imp", [697] = "Summon Voidwalker",
    [13163] = "Aspect of the Monkey", [13165] = "Aspect of the Hawk", [14318] = "Aspect of the Hawk",
    [10301] = "Retribution Aura", [7294] = "Retribution Aura", [465] = "Devotion Aura",
    [3599] = "Searing Totem", [8071] = "Stoneskin Totem", [2484] = "Earthbind Totem",
    [5394] = "Healing Stream Totem", [20154] = "Seal of Righteousness", [20162] = "Seal of the Crusader",
    [20375] = "Seal of Command", [980] = "Bane of Agony", [702] = "Curse of Weakness",
    [8017] = "Rockbiter Weapon", [324] = "Lightning Shield",
    [2458] = "Berserker Stance", [6673] = "Battle Shout", [403215] = "Commanding Shout",
    [19746] = "Concentration Aura", [19891] = "Fire Resistance Aura", [19888] = "Frost Resistance Aura",
    [19876] = "Shadow Resistance Aura", [19740] = "Blessing of Might", [25782] = "Greater Blessing of Might",
    [1022] = "Blessing of Protection", [1978] = "Serpent Sting", [1499] = "Freezing Trap", [1494] = "Track Beasts", [1243] = "Power Word: Fortitude",
    [21562] = "Prayer of Fortitude", [1459] = "Arcane Intellect", [23028] = "Arcane Brilliance",
    [168] = "Frost Armor", [5504] = "Conjure Water", [759] = "Conjure Mana Agate",
    [3561] = "Teleport: Stormwind", [3567] = "Teleport: Orgrimmar", [10059] = "Portal: Stormwind",
    [6201] = "Create Healthstone", [5697] = "Unending Breath", [131] = "Water Breathing",
    [5487] = "Bear Form", [9634] = "Dire Bear Form", [768] = "Cat Form", [783] = "Travel Form",
    [24858] = "Moonkin Form", [1126] = "Mark of the Wild", [21849] = "Gift of the Wild" }
learnt = { ["Health Funnel"] = 755 } -- what this character can cast
C_Spell = { GetSpellName = function(id) return SPELLS[id] end,
            PickupSpell = function(id) cursor = { "spell", id, "spell", id } end, -- the fourth: its ID
            GetSpellTexture = function(id) return 1000 + id end,
            GetSpellInfo = function(name)
                local id = learnt[name]
                if id then return { spellID = id, iconID = 1000 + id } end
            end }
-- Items the game would show a requirement in red for.
unusable = {}
C_TooltipInfo = { GetItemByID = function(id)
    return { lines = { { leftColor = { r = 1, g = 1, b = 1 } },
                       unusable[id] and { leftColor = { r = 1, g = 0.125, b = 0.125 } } or nil } }
end }
C_Item = {
    GetItemSpell = function(id) return items[id][1] end,
    GetItemInfo = function(id)
        local i = items[id]
        return "item " .. id, "link", 1, i[5], i[4], "type", "sub", 20, "", 100 + id, 0, i[2], i[3]
    end,
    GetItemCount = function(id) return counts[id] or id end,
}
function C_Spell.GetSpellDescription(id) return "what " .. id .. " does" end
"""

failures = []


def check(label, condition):
    print(("pass  " if condition else "FAIL  ") + label)
    if not condition:
        failures.append(label)


lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute(STUBS)
g = lua.globals()
g.loadstring(window_lua, "Window.lua")("Standard")
g.loadstring(source, "Grid.lua")("Standard")


def class_squares():
    """The squares of the Class tab, as the spellbook (StandardTrainer) lays them out."""
    lua.execute('classSheet = CreateFrame("Frame", nil, UIParent) '
                'Standard.Squares.layout(classSheet, Standard.ClassRows(), 6)')
    return [f for f in g.classSheet.squares.values() if f.shown]


def fire(event):
    for frame in list(g.frames.values()):
        if frame.events[event]:
            frame.scripts.OnEvent(frame, event)


def cancel_icon(name):
    lua.execute(f'local b = CreateFrame("Button", "{name}", UIParent, "SecureActionButtonTemplate") '
                f'b.attributes.type, b.attributes.macrotext = "macro", "{name}" Standard.CloseMenusWith(b)')


cancel_icon("Early")  # asked before the menu exists
fire("PLAYER_ENTERING_WORLD")
check("everyone gets the menus on Start, consumables, emotes and tracking",
      [m.name for m in g.Standard.menus.values()]
      == ["StandardStartButton", "StandardFoodButton", "StandardMarkerButton", "StandardEmoteButton",
          "StandardTrackButton"])
cancel_icon("Late")
menu = g.named["StandardFoodButtonMenu"]
cells = {i: g.named[f"StandardFoodButtonCell{i}"] for i in range(1, 28)}


def page(p):
    """What the squares of one page hold: 1 Best, 2 Recovery, 3 Buffs."""
    return {i: int(cells[(p - 1) * 9 + i].attributes["item"][5:]) for i in range(1, 10)
            if cells[(p - 1) * 9 + i].attributes["item"]}


def showing():
    return [p for p in range(1, 4) if menu.refs[f"page{p}"].shown]


def cursor():
    return menu.attributes["cursor"]


def button():
    g.click("StandardFoodButton", "LeftButton", False)


def reopen():
    if menu.shown:
        tap("ESCAPE")
    button()


def tap(key):
    hit = g.down(key)
    g.up(key)
    return hit


def used():
    return list(g.used.values())


def new_uses(action):
    before = len(used())
    action()
    return used()[before:]


def tab_of(sheet, g_=None):
    """What a page's title tab says."""
    world_ = g_ or g
    return [f for f in world_.frames.values() if world_.rawequal(f.parent, sheet) and len(f.strings) == 1][0].strings[1].value


def headings():
    """What each page's title says it has none of."""
    notes = [tab_of(menu.refs[f"page{p}"]).partition(": ")[2] for p in range(1, 4)]
    return [n[:1].upper() + n[1:] for n in notes]


def page_titles():
    """The title on each page's tab."""
    return [tab_of(menu.refs[f"page{p}"]).partition(": ")[0] for p in range(1, 4)]


def selected():
    """The pages that carry the gold edge of a tab."""
    return [p for p in range(1, 4)
            if any(t.atlas == "common-sidetab-selected" for t in menu.refs[f"page{p}"].textures.values())]


def holding(*ids):
    lua.execute("bags = { [0] = { %s } }" % ", ".join(map(str, ids)))
    fire("BAG_UPDATE_DELAYED")


check("three tabs: Best, Recovery and Buffs",
      all(g.named[f"StandardFoodButtonTab{p}"] for p in range(1, 4))
      and g.named["StandardFoodButtonTab4"] is None and selected() == [1, 2, 3]
      and headings() == ["", "", ""] and page_titles() == ["Best", "Recovery", "Buffs"])
check("Best: food up, water down, health left, mana right", page(1) == {2: 2, 4: 14, 6: 15, 8: 3})
check("Recovery: a row of food, a row of water, best in the middle column", page(2) == {2: 2, 1: 6, 3: 1, 8: 3})
check("Buffs: potions on top, scrolls below, and rum nowhere", page(3) == {2: 16, 8: 17})
def arrow(i, menu_name="StandardFoodButton"):
    """How bright the arrow pointing to a square is, or None where it has none."""
    picture = g.named[f"{menu_name}Cell{i}"].arrow
    return picture.alpha if picture else None


def said(menu_name):
    """What the bar under a menu says, as "keys word" for each prompt."""
    bar = g.named[f"{menu_name}Menu"].bar
    return ["+".join(p[i] for i in range(1, len(p) + 1)) + " " + p["word"] for p in bar.prompts.values()]


check("a bar under the menu says what the buttons do",
      said("StandardFoodButton") == ["dpad Use", "a Middle", "b Close"]
      and said("StandardStartButton") == ["dpad Open", "a Game menu", "b Close"])
check("the shoulders are pictured by the tabs instead",
      sorted(t.atlas for f in g.frames.values() if g.rawequal(f.parent, g.named["StandardStartButtonMenu"])
             for t in f.textures.values() if t.atlas in ("pad-9", "pad-10")) == ["pad-10", "pad-9"])
check("each arm of the D-pad has an arrow at its end, and nothing else has",
      all(arrow(i) is not None for i in (2, 4, 6, 8)) and all(arrow(i) is None for i in (1, 3, 5, 7, 9, 14)))
def place(i):
    """Where an arrow is, from the menu's top left: across, and down."""
    point = g.named[f"StandardFoodButtonCell{i}"].arrow.point
    return point[4], -point[5]


check("and every arm is as long as the others",
      place(2)[0] - place(4)[0] == place(4)[1] - place(2)[1] == place(6)[0] - place(2)[0]
      == place(8)[1] - place(4)[1])
def top(i):
    return -g.named[f"StandardFoodButtonCell{i}"].point[5]


check("an icon and its name are centred together: as far from the arrow above as from the one below",
      top(2) - place(2)[1] == place(8)[1] - (top(8) + 48 + 14))
check("bright where that way does something, faint where it does not",
      [arrow(i) for i in (2, 4, 6, 8)] == [1, 1, 1, 1])
check("every square has its name", cells[2].name.value == "Food" and cells[4].name.value == "Health"
      and cells[10].name.value == "item 6")
check("closed to start with, and nothing bound", menu.shown is False and not g.down("UP"))
button()
check("the keys you move with are never taken, or you would run on",
      not any(g.down(prefix + key) for key in "WASDQE" for prefix in ("", "SHIFT-", "ALT-")) and menu.shown)
button()
button()
check("opens on Best with the middle aimed", menu.shown and showing() == [1] and cursor() == 5 and used() == []
      and g.rawequal(menu.refs["mark"].on, cells[5]))
def glow_of(frame):
    """The glows on a frame: our frames of added light, one picture cut in nine."""
    return [f for f in g.frames.values() if f.parent is not None and g.rawequal(f.parent, frame)
            and len(f.textures) > 0 and all(t.blend == "ADD" for t in f.textures.values())]


check("the glow round the aimed square, on all four sides",
      len(glow_of(menu.refs["mark"])) == 1 and len(glow_of(menu.refs["mark"])[0].textures) == 9)
check("with no bandage the middle is a cancel",
      new_uses(button) == [] and menu.shown is False and cells[5].icon.texture.endswith("Pass-Up")
      and cells[5].attributes["type"] is None and cells[5].name.value == "Cancel")

for key in ("UP", "2", "PADDUP", "CTRL-UP", "ALT-CTRL-PADDUP"):
    button()
    check(f"{key} uses the top square, when let go",
          g.down(key) and cursor() == 2 and new_uses(lambda: None) == []
          and g.rawequal(menu.refs["mark"].on, cells[2])
          and new_uses(lambda: g.up(key)) == ["item:2"] and menu.shown is False)
for key, item in (("DOWN", "item:3"), ("4", "item:3"), ("PADDDOWN", "item:3"),
                  ("LEFT", "item:14"), ("RIGHT", "item:15"), ("PADDRIGHT", "item:15")):
    button()
    check(f"{key} uses {item}", new_uses(lambda: tap(key)) == [item] and menu.shown is False)

holding(1, 3)
button()
check("an empty direction uses nothing and stays open",
      new_uses(lambda: tap("LEFT")) == [] and menu.shown and cursor() == 5 and new_uses(lambda: tap("RIGHT")) == [])
check("and the button still cancels", new_uses(button) == [] and menu.shown is False)

# Turning pages.
for after, before in (("PADRSHOULDER", "PADLSHOULDER"), ("0", "9"), ("SHIFT-PADRSHOULDER", "SHIFT-9"),
                      ("BUTTON5", "BUTTON4")):
    reopen()
    seen = []
    for key in (after, after, after, before):
        tap(key)
        seen.append(showing())
    check(f"{after} and {before} go round the three pages", seen == [[2], [3], [1], [3]])

# The tabs down the side, and the close button.
reopen()
for p in (3, 2, 1):
    g.click(f"StandardFoodButtonTab{p}", "LeftButton", False)
    check(f"clicking tab {p} shows its page", showing() == [p] and menu.shown)
g.click("StandardFoodButtonClose", "LeftButton", False)
check("the corner button closes it", menu.shown is False and not g.down("UP"))

# Bandage in the middle, soulstone in a corner, and food that leaves a buff.
holding(1, 19, 20, 21, 22, 23)
check("Best: the better bandage in the middle, and no soulstone",
      page(1) == {2: 1, 5: 20, 8: 23})
check("Recovery: rows of food, bandages and water", page(2) == {2: 22, 1: 1, 5: 20, 4: 19, 8: 23})
button()
check("the same button uses the bandage", new_uses(button) == ["item:20"] and menu.shown is False)
reopen()
tap("0")
check("a direction uses the page showing", new_uses(lambda: tap("UP")) == ["item:22"])
reopen()
check("it opens on Best again", showing() == [1])
holding(22)
check("with only buff food, Best offers it", page(1) == {2: 22})

# Bandages, which the game does not rank by item level.
for bag, best in (((1251, 2581), 2581), ((2581, 1251), 2581), ((1251, 3530, 2581), 3530),
                  ((8544, 14529, 1251), 14529), ((8544, 3530), 8544), ((19066, 1251), 1251), ((19066,), 19066)):
    holding(*bag)
    check(f"of bandages {bag} the best is {best}", page(1) == {5: best})

# What the character cannot use is not offered: heavy linen with no First Aid for it.
lua.execute("unusable = { [2581] = true }")
holding(1251, 2581)
check("a bandage it cannot use is passed over", page(1) == {5: 1251} and page(2) == {5: 1251})
holding(2581)
check("and with only that one there is none", page(1) == {})
lua.execute("unusable = {}")
fire("SKILL_LINES_CHANGED")
check("learning the skill brings it back", page(1) == {5: 2581})

# Buffs.
holding(14, 16, 17, 31, 30)
check("elixirs and flasks left and right, a cancel in the middle",
      page(3) == {2: 16, 4: 30, 6: 31, 8: 17} and cells[23].icon.texture.endswith("Pass-Up"))

# Nine foods, for the corners.
holding(2, 6, 1, 7, 8, 9, 10, 11, 12)
check("what does not fit its row fills the rest, never the middle", sorted(page(2)) == [1, 2, 3, 4, 6, 7, 8, 9])
reopen()
tap("0")
g.down("UP")
g.down("LEFT")
check("two directions aim at a corner", cursor() == 1 and g.rawequal(menu.refs["mark"].on, cells[10]))
first = new_uses(lambda: g.up("LEFT"))
check("letting go uses it", first == [cells[10].attributes["item"]] and menu.shown is False)
check("and the second key let go does nothing", new_uses(lambda: g.up("UP")) == [] and not g.down("UP"))
button()
tap("0")
g.down("4")
g.down("3")
check("down and right is the bottom right", cursor() == 9
      and new_uses(lambda: g.up("4")) == [cells[18].attributes["item"]])

holding(2, 3, 14, 15, 16)
button()
check("a key already down when it opened is not a choice",
      new_uses(lambda: g.up("UP")) == [] and menu.shown)
for key in ("ESCAPE", "PAD2", "7"):
    if not menu.shown:
        button()
    check(f"{key} closes without using", new_uses(lambda: tap(key)) == [] and menu.shown is False
          and not g.down("UP") and not g.down("0"))

button()
for name in ("Early", "Late"):
    if not menu.shown:
        button()
    g.click(name, "LeftButton", False)
    check(f"clicking a Cancel icon closes the menu, and only that ({name})",
          menu.shown is False and len(dict(g.did)) == 0)
g.click("Early", "LeftButton", False)
check("with the menu closed the icon does its own job", list(g.did.values()) == ["Early"])

button()
check("a mouse click on a square uses it and closes",
      new_uses(lambda: g.click("StandardFoodButtonCell2", "LeftButton", False)) == ["item:2"]
      and menu.shown is False and not g.down("UP"))

# In a fight: the same Best page, with food and water greyed out and doing nothing.
holding(1, 3, 14, 15, 19, 16)
fire("PLAYER_REGEN_DISABLED")
g.inCombat = True
check("food and water grey out as the fight starts",
      cells[2].icon.grey is True and cells[8].icon.grey is True and cells[2].icon.alpha < 1
      and cells[4].icon.grey is False and cells[5].icon.grey is False)
button()
check("in combat it opens on Best", menu.shown and showing() == [1])
check("food and water do nothing", new_uses(lambda: tap("UP")) == [] and new_uses(lambda: tap("DOWN")) == []
      and menu.shown)
check("nor by the mouse", new_uses(lambda: g.click("StandardFoodButtonCell2", "LeftButton", False)) == []
      and menu.shown)
check("health is left", new_uses(lambda: tap("LEFT")) == ["item:14"])
button()
check("mana is right", new_uses(lambda: tap("RIGHT")) == ["item:15"])
button()
check("and the same button bandages", new_uses(button) == ["item:19"])
button()
tap("0")
check("the other tabs still turn, food still off", showing() == [2] and new_uses(lambda: tap("UP")) == [])
g.click("StandardFoodButtonTab3", "LeftButton", False)
check("and a buff potion can be had", new_uses(lambda: tap("UP")) == ["item:16"])
lua.execute("counts[14] = 0 bags = { [0] = { 15 } }")
fire("BAG_UPDATE_DELAYED")
check("the last one drunk: greyed, and the squares not touched in combat",
      cells[4].icon.grey is True and page(1) == {2: 1, 4: 14, 5: 19, 6: 15, 8: 3})
g.inCombat = False
fire("PLAYER_REGEN_ENABLED")
check("brought up to date after", page(1) == {6: 15})
holding(1)
check("and food is itself again", cells[2].icon.grey is False and cells[2].icon.alpha == 1)
holding()
check("each page says when it has nothing", headings() ==
      ["Nothing in your bags", "No food, water or bandages", "None in your bags"])
check("closes itself when a fight starts", menu.driver == "fight" and menu.attributes["_onstate-fight"] is not None
      and menu.template == "SecureHandlerStateTemplate")
lua.execute("counts = {}")


# The menus on Start.
start_menu = g.named["StandardStartButtonMenu"]


def press_start():
    g.click("StandardStartButton", "LeftButton", False)


def reopen_start():
    if start_menu.shown:
        tap("ESCAPE")
    press_start()


def did():
    return list(g.did.values())


def chosen(*keys):
    reopen_start()
    before = len(did())
    for key in keys:
        g.down(key)
    for key in keys:
        g.up(key)
    return [d.replace("/click ", "").replace("MicroButton", "").replace("StandardSpellbookButton", "Spellbook")
            for d in did()[before:]]


tap("ESCAPE")
press_start()
check("Start opens it, and the game's button is asked over the middle",
      start_menu.shown and g.rawequal(g.placed[len(g.placed)], g.named["StandardStartButtonCell5"]))
check("Start again is the game's own Game Menu key, with a trigger held too",
      [g.down(k) for k in ("=", "PADFORWARD", "ALT-CTRL-PADFORWARD")] == [True, True, True]
      and list(g.commands.values()) == ["TOGGLEGAMEMENU"] * 3)
g.GameMenuFrame.hooks.OnShow(g.GameMenuFrame)
check("the Game Menu coming up closes it and gives the direction keys back",
      start_menu.shown is False and not g.down("UP"))
lua.execute("commands = {}")
check("and Start still works the Game Menu, to close it",
      g.down("=") and g.down("PADFORWARD") and list(g.commands.values()) == ["TOGGLEGAMEMENU"] * 2)
g.GameMenuFrame.hooks.OnHide(g.GameMenuFrame)
check("once it is gone Start is ours again", not g.down("=") and not g.down("PADFORWARD"))
g.GameMenuFrame.hooks.OnShow(g.GameMenuFrame)
fire("PLAYER_REGEN_DISABLED")
check("a fight starting hands the keys back too", not g.down("="))
check("character, talents, spellbook and quest log are the four directions",
      chosen("UP") == ["Character"] and chosen("RIGHT") == ["Talent"] and chosen("LEFT") == ["Spellbook"]
      and chosen("DOWN") == ["QuestLog"])
check("professions, social, guild and group finder are the corners",
      chosen("UP", "LEFT") == ["Profession"] and chosen("UP", "RIGHT") == ["QuickJoinToastButton"]
      and chosen("DOWN", "LEFT") == ["Guild"] and chosen("DOWN", "RIGHT") == ["LFD"])
reopen_start()
tap("0")
second = {i: g.named[f"StandardStartButtonCell{9 + i}"].attributes["macrotext"] for i in range(1, 10)
          if g.named[f"StandardStartButtonCell{9 + i}"].attributes["macrotext"]}
check("party, legacy, editing actions, collections and shop are on the second tab, and nothing else",
      second == {1: "/click StandardSelfButton", 2: "/click LegacyMicroButton", 3: "/click StandardEditBarsButton",
                 4: "/click CollectionsMicroButton", 6: "/click StoreMicroButton"}
      and start_menu.attributes["page"] == 2)
markers = {i: g.named[f"StandardMarkerButtonCell{i}"].attributes["macrotext"] for i in range(1, 10)}
check("target icons: skull up, cross left, square right, moon down, and none in the middle",
      markers == {1: "/tm 4", 2: "/tm 8", 3: "/tm 3", 4: "/tm 7", 5: "/tm 0", 6: "/tm 6", 7: "/tm 2", 8: "/tm 5",
                  9: "/tm 1"})
before = len(did())
tap("LEFT")
check("and work by direction", did()[before:] == ["/click CollectionsMicroButton"])
reopen_start()
g.click("StandardStartButtonTab2", "LeftButton", False)
check("the tab turns to it", start_menu.attributes["page"] == 2 and start_menu.refs["page2"].shown
      and not start_menu.refs["page1"].shown)
reopen_start()
before = len(did())
press_start()
check("its own button clicked again only closes it", start_menu.shown is False and len(did()) == before)
cell = g.named["StandardStartButtonCell2"]
check("squares have their names, and the game's key where there is one",
      cell.name.value == "Character" and cell.key.value == "C"
      and g.named["StandardStartButtonCell5"].name.value == "Game menu"
      and g.named["StandardStartButtonCell5"].attributes["type"] is None)
g.inCombat = True
check("it opens and works in a fight", chosen("UP") == ["Character"])
reopen_start()
g.GameMenuFrame.hooks.OnShow(g.GameMenuFrame)
check("in a fight the Game Menu leaves it, and B closes it", start_menu.shown and tap("PAD2")
      and start_menu.shown is False)
g.inCombat = False
check("closes itself when a fight starts too", start_menu.driver == "fight")


def world(cls, pet=False):
    """A fresh character: Grid.lua and Actions.lua logged in, menus made and put on the bars."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUBS)
    lua.execute(f'class = "{cls}" StandardDB = {{}} bags = {{ [0] = {{ 2 }} }}')
    if pet:
        lua.execute("voidwalker()")
    g = lua.globals()
    return lua, g


def login(g):
    g.loadstring(window_lua, "Window.lua")("Standard")
    g.loadstring(source, "Grid.lua")("Standard")
    g.loadstring(actions, "Actions.lua")("Standard")
    for frame in list(g.frames.values()):
        if frame.events["PLAYER_ENTERING_WORLD"]:
            frame.scripts.OnEvent(frame, "PLAYER_ENTERING_WORLD")


def event(g, name, *args):
    for frame in list(g.frames.values()):
        if frame.events[name]:
            frame.scripts.OnEvent(frame, name, *args)


def taps(g, opener, *keys):
    g.click(opener, "LeftButton", False)
    before = len(list(g.used.values()))
    for key in keys:
        g.down(key)
    for key in keys:
        g.up(key)
    return list(g.used.values())[before:]


def pictures(g, opener):
    return {i: g.named[f"{opener}Cell{i}"].icon.texture for i in range(1, 10)
            if g.named[f"{opener}Cell{i}"].icon.texture}


def title(g, start):
    return [s.value for f in g.frames.values() for s in f.strings.values() if s.value and s.value.startswith(start)]


def note(g, opener):
    """What a menu's first page says it has none of."""
    said_ = tab_of(g.named[f"{opener}Menu"].refs["page1"], g).partition(": ")[2]
    return said_[:1].upper() + said_[1:]


def on_bar(g, button):
    action = g.bar[g[button].action]
    if action is None:
        return None
    return g.macros[action[2]].body if action[1] == "macro" else action[2]


SHOULDERS = ("MultiBarBottomLeftButton9", "MultiBarBottomLeftButton10", "MultiBarBottomRightButton9",
             "MultiBarBottomRightButton10", "MultiBarRightButton9", "MultiBarRightButton10")


def shoulders(g):
    """What is on LT + LS, LT + RS, RT + LS, RT + RS, both + LS and both + RS: a menu or a spell."""
    out = []
    for button in SHOULDERS:
        body = on_bar(g, button)
        if isinstance(body, str):
            body = body.replace("#showtooltip\n", "").replace("/click Standard", "").replace("Button", "")
        out.append(body)
    return out


# A warlock: pet skills, pet orders and food.
lua, g = world("WARLOCK", pet=True)
# Abilities already on two of the starting slots.
lua.execute('bar[MultiBarBottomLeftButton9.action] = { "spell", 686 } '
            'bar[MultiBarBottomRightButton10.action] = { "spell", 172 }')
login(g)
check("a warlock gets pet skills, orders, banes, curses, demons, stones, and buffs with no spot",
      [m.name for m in g.Standard.menus.values()]
      == ["StandardStartButton", "StandardFoodButton", "StandardMarkerButton", "StandardEmoteButton", "StandardTrackButton", "StandardPetButton", "StandardOrdersButton",
          "StandardBaneButton", "StandardCurseButton", "StandardDemonButton", "StandardStoneButton",
          "StandardClassBuffButton"])
check("skills, orders, banes, curses, demons and stones on the six shoulder spots",
      shoulders(g) == ["Pet", "Orders", "Bane", "Curse", "Demon", "Stone"])
check("the game's menus are on no shoulder",
      "/click CharacterMicroButton" not in [on_bar(g, n + str(i)) for n in (
          "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton")
          for i in range(1, 13)])
check("what was on a slot used moved to a free one", on_bar(g, "MultiBarBottomLeftButton1") == 686
      and on_bar(g, "MultiBarBottomLeftButton2") == 172 and g.cursor is None)
check("it says so", len([t for t in g.printed.values() if "What was there is now on Shift+1" in t]) == 1)


def acts(g, opener, *keys):
    """What the keys did: items, spells and pet slots used, then macros run."""
    before = len(list(g.did.values()))
    used_now = taps(g, opener, *keys)
    return used_now + list(g.did.values())[before:]


def squares(g, opener, first=1):
    """What each square of a page does."""
    out = {}
    for i in range(1, 10):
        a = g.named[f"{opener}Cell{first + i - 1}"].attributes
        if a["type"]:
            out[i] = a["macrotext"] or a["spell"] or a["action"] or a["item"]
    return out


check("orders: four commands on the cross, four stances on the corners, stop left and go right",
      squares(g, "StandardOrdersButton") == {
          1: "/petpassive", 2: "/petmoveto", 3: "/petdefensive", 4: "/petfollow", 6: "/petattack",
          7: "/petassist", 8: "/petstay", 9: "/petaggressive"})
check("with a cancel in the middle", pictures(g, "StandardOrdersButton")[5].endswith("Pass-Up"))
check("orders are worked by direction",
      acts(g, "StandardOrdersButton", "UP") == ["/petmoveto"] and acts(g, "StandardOrdersButton", "DOWN") == ["/petstay"]
      and acts(g, "StandardOrdersButton", "LEFT") == ["/petfollow"]
      and acts(g, "StandardOrdersButton", "RIGHT") == ["/petattack"]
      and acts(g, "StandardOrdersButton", "DOWN", "RIGHT") == ["/petaggressive"])
check("skills: heal up, main ability down, stop left, go right, other abilities in the corners",
      squares(g, "StandardPetButton") == {
          1: 5, 2: "Health Funnel", 3: 6, 4: "/petpassive\n/petfollow", 6: "/petassist\n/petattack",
          7: 7, 8: 4})
check("by direction", acts(g, "StandardPetButton", "UP") == ["spell Health Funnel"]
      and acts(g, "StandardPetButton", "DOWN") == ["pet 4"]
      and acts(g, "StandardPetButton", "LEFT") == ["/petpassive\n/petfollow"]
      and acts(g, "StandardPetButton", "RIGHT") == ["/petassist\n/petattack"])
check("pet skills have their names too",
      [g.named[f"StandardPetButtonCell{i}"].name.value for i in (2, 4, 6, 8)]
      == ["Health Funnel", "Stop", "Go", "Torment"])
check("demons are a menu of their own, not a page of pet skills",
      squares(g, "StandardDemonButton") == {2: "Summon Imp", 6: "Summon Voidwalker"}
      and g.named["StandardPetButtonTab2"] is None)
check("named without the Summon", [g.named[f"StandardDemonButtonCell{i}"].name.value for i in (2, 6)]
      == ["Imp", "Voidwalker"])
pet_menu = g.named["StandardPetButtonMenu"]
g.click("StandardPetButton", "LeftButton", False)
before = len(list(g.used.values())) + len(list(g.did.values()))
g.click("StandardPetButton", "LeftButton", False)
check("pressing again only closes it",
      len(list(g.used.values())) + len(list(g.did.values())) == before and not g.down("UP")
      and pet_menu.shown is False)

g.click("StandardFoodButton", "LeftButton", False)
g.click("StandardPetButton", "LeftButton", False)
check("opening one menu closes the other", g.named["StandardFoodButtonMenu"].shown is False
      and g.named["StandardPetButtonMenu"].shown is True)
g.down("ESCAPE")

g.inCombat = True
check("pet menus work in a fight", acts(g, "StandardPetButton", "DOWN") == ["pet 4"]
      and acts(g, "StandardOrdersButton", "DOWN") == ["/petstay"])
g.click("StandardFoodButton", "LeftButton", False)
check("consumables open in a fight too", g.named["StandardFoodButtonMenu"].shown is True)
lua.execute('petBar[4] = { "Firebolt", "firebolt", false, 3110 } petBar[5] = nil')
event(g, "PET_BAR_UPDATE")
check("a new demon in a fight gets its own pictures", pictures(g, "StandardPetButton")[8] == "firebolt"
      and 1 not in pictures(g, "StandardPetButton") and acts(g, "StandardPetButton", "DOWN") == ["pet 4"])
g.inCombat = False

lua.execute("bar[MultiBarBottomLeftButton9.action] = nil")
event(g, "PLAYER_ENTERING_WORLD")
check("a menu you have moved off its slot is not put back", on_bar(g, "MultiBarBottomLeftButton9") is None)
names = [m.name for m in g.macros.values()]
check("no second macro is made", len(names) == len(set(names)))

# No pet out at login.
lua, g = world("WARLOCK")
login(g)
check("says when there is no pet", note(g, "StandardPetButton") == note(g, "StandardOrdersButton") == "No pet out")
g.inCombat = True
lua.execute("voidwalker()")
event(g, "UNIT_PET", "player")
check("a first pet summoned in a fight can be used",
      list(taps(g, "StandardPetButton", "DOWN")) == ["pet 4"] and pictures(g, "StandardPetButton")[8] == "torment")

# A hunter: the second page is Pet Utilities.
lua, g = world("HUNTER", pet=True)
lua.execute('learnt = { ["Mend Pet"] = 136, ["Feed Pet"] = 6991, ["Track Beasts"] = 1494 }')
login(g)
check("a hunter mends, and can feed",
      g.named["StandardPetButtonCell2"].attributes["spell"] == "Mend Pet"
      and g.named["StandardPetButtonCell9"].attributes["spell"] == "Feed Pet")
check("pet care lists what has been learnt, up right down first",
      [g.named[f"StandardPetButtonCell{9 + i}"].attributes["spell"] for i in (2, 6, 8, 4)]
      == ["Call Pet", "Revive Pet", "Feed Pet", None] and title(g, "Pet care") == ["Pet care"])

lua.execute('learnt["Serpent Sting"], learnt["Freezing Trap"] = 1978, 1499')
event(g, "SPELLS_CHANGED")
check("stings and traps are menus of their own, with no shoulder taken",
      squares(g, "StandardStingButton") == {2: "Serpent Sting"} and squares(g, "StandardTrapButton") == {2: "Freezing Trap"}
      and g.named["StandardStingButtonCell2"].name.value == "Serpent"
      and g.named["StandardTrapButtonCell2"].name.value == "Freezing")
check("the class's groups are above the pet's menus",
      [f.item.title for f in class_squares() if f.item.title in ("Aspects", "Stings", "Traps", "Pet skills", "Pet orders")]
      == ["Aspects", "Stings", "Traps", "Pet skills", "Pet orders"])

check("aspects are a menu of their own on RT + LB, not a page of pet skills",
      g.named["StandardPetButtonTab3"] is None
      and squares(g, "StandardAspectButton") == {2: "Aspect of the Monkey", 6: "Aspect of the Hawk"}
      and on_bar(g, "MultiBarBottomRightButton9") == "/click StandardAspectButton"
      and g.named["StandardAspectButtonCell2"].name.value == "Monkey")
check("tracking is on LT + RT + LB, without the Track",
      shoulders(g) == ["Pet", "Orders", "Aspect", None, "Track", None]
      and g.named["StandardTrackButtonCell2"].name.value == "Beasts")
lua.execute("""
tracked = {}
for _, menu in ipairs(Standard.menus) do
    if menu.name == "StandardTrackButton" then
        for _, item in ipairs(menu.rows()[1].items) do tracked[#tracked + 1] = item.title end
    end
end
""")
check("and has its own row in the Standard window", list(g.tracked.values()) == ["Beasts"])
pet_menu = g.named["StandardPetButtonMenu"]
g.click("StandardPetButton", "LeftButton", False)
check("with the trigger held the shoulders are not the menu's, so the same button still closes it",
      not g.down("CTRL-PADRSHOULDER") and not g.down("CTRL-PADLSHOULDER") and not g.down("CTRL-9"))
g.down("PADRSHOULDER")
g.up("PADRSHOULDER")
check("trigger off, the shoulders turn the page", pet_menu.attributes["page"] == 2)
g.down("ESCAPE")

# The pet bar rearranged: an order where an ability was, and an ability where an order was.
lua.execute('petBar[5] = { "PET_MODE_PASSIVE", "PET_MODE_TEXTURE", true } petBar[2] = { "Growl", "growl", false, 2649 }')
event(g, "PET_BAR_UPDATE")
check("pet skills shows the abilities wherever they are, and never an order or stance",
      {i: a for i, a in squares(g, "StandardPetButton").items() if isinstance(a, int)} == {8: 2, 1: 4, 3: 6, 7: 7})

# A paladin: the game lists the highest rank first, so casting by number would cast the lowest.
lua, g = world("PALADIN")
lua.execute('learnt = { ["Retribution Aura"] = 10301 }')
login(g)
check("auras are cast by name, so the best rank is used",
      squares(g, "StandardAuraButton") == {2: "Retribution Aura", 6: "Devotion Aura"}
      and g.named["StandardAuraButtonCell2"].entry.id == 10301)
check("retribution, learned, is on its own shoulder as a cast by name",
      shoulders(g) == [None, "/cast Retribution Aura", None, "Seal", "Resist", "ClassBuff"])

lua.execute('learnt["Seal of Righteousness"] = 20154 learnt["Seal of the Crusader"] = 20162 '
            'learnt["Devotion Aura"] = 465 learnt["Concentration Aura"] = 19746 '
            'learnt["Frost Resistance Aura"] = 19888')
event(g, "SPELLS_CHANGED")
check("devotion and concentration take their shoulders as they are learned",
      shoulders(g) == ["/cast Devotion Aura", "/cast Retribution Aura", "/cast Concentration Aura",
                       "Seal", "Resist", "ClassBuff"])
check("seals are a menu of the ones learned",
      squares(g, "StandardSealButton") == {2: "Seal of Righteousness", 6: "Seal of the Crusader"}
      and acts(g, "StandardSealButton", "UP") == ["spell Seal of Righteousness"])
check("the resistances learned are a menu, named by the school",
      squares(g, "StandardResistButton") == {2: "Frost Resistance Aura"}
      and g.named["StandardResistButtonCell2"].name.value == "Frost")
check("blessings on one tab, greater blessings on the other",
      squares(g, "StandardClassBuffButton") == {2: "Blessing of Might", 6: "Blessing of Protection"}
      and squares(g, "StandardClassBuffButton", 10) == {2: "Greater Blessing of Might"}
      and g.named["StandardClassBuffButtonCell2"].name.value == "Might"
      and g.named["StandardClassBuffButtonCell11"].name.value == "Might"
      and g.named["StandardClassBuffButtonTab2"] is not None)

# Warlock curses.
lua, g = world("WARLOCK", pet=True)
lua.execute('learnt = { ["Bane of Agony"] = 980, ["Curse of Weakness"] = 702 }')
login(g)
check("banes and curses are a menu each",
      squares(g, "StandardBaneButton") == {2: "Bane of Agony"}
      and squares(g, "StandardCurseButton") == {2: "Curse of Weakness"})
check("named without Bane of and Curse of",
      g.named["StandardBaneButtonCell2"].name.value == "Agony"
      and g.named["StandardCurseButtonCell2"].name.value == "Weakness")

# A rogue.
lua, g = world("ROGUE")
lua.execute("level = 60 bags = { [0] = { 6947, 6949, 2892 } }")
login(g)
check("a rogue gets main hand poisons on LT + LB and off hand on LT + RB",
      shoulders(g) == ["MHPoison", "OHPoison", None, None, None, None])
check("the best rank of each kind, for the main hand and the off hand",
      squares(g, "StandardMHPoisonButton") == {2: "/use item:6949\n/use 16", 6: "/use item:2892\n/use 16"}
      and squares(g, "StandardOHPoisonButton") == {2: "/use item:6949\n/use 17", 6: "/use item:2892\n/use 17"})
check("with how many are left", g.named["StandardMHPoisonButtonCell2"].count.value == "6949")
check("and works by direction", acts(g, "StandardMHPoisonButton", "UP") == ["/use item:6949\n/use 16"])
g.Standard.commands.actions()
poison = {f.item.title: f for f in class_squares()}
poison["Instant MH"].scripts.OnDragStart(poison["Instant MH"])
check("a single poison button names its hand",
      g.macros[g.cursor[2]].body == "#showtooltip item:6949\n/use item:6949\n/use 16")
poison["Deadly OH"].scripts.OnDragStart(poison["Deadly OH"])
check("and the other hand", g.macros[g.cursor[2]].body == "#showtooltip item:2892\n/use item:2892\n/use 17")
lua.execute("cursor = nil bags = { [0] = { 6947, 2892 } }")
event(g, "BAG_UPDATE_DELAYED")
check("it follows the rank carried",
      [m.body for m in g.macros.values() if m.name == "Instant MH"]
      == ["#showtooltip item:6947\n/use item:6947\n/use 16"])

# A shaman, who had the one Totems button before.
lua, g = world("SHAMAN")
login(g)
check("a shaman gets a menu for each element, weapon buffs and buffs", [m.name for m in g.Standard.menus.values()]
      == ["StandardStartButton", "StandardFoodButton", "StandardMarkerButton", "StandardEmoteButton", "StandardTrackButton", "StandardEarthButton", "StandardFireButton",
          "StandardWaterButton", "StandardAirButton", "StandardBuffButton", "StandardClassBuffButton"])
check("earth, fire, water, air, weapon buffs and buffs on their shoulders",
      shoulders(g) == ["Earth", "Fire", "Water", "Air", "Buff", "ClassBuff"])
check("each element's menu has its totems",
      squares(g, "StandardEarthButton") == {2: "Stoneskin Totem", 6: "Earthbind Totem"}
      and squares(g, "StandardFireButton") == {2: "Searing Totem"}
      and squares(g, "StandardWaterButton") == {2: "Healing Stream Totem"}
      and note(g, "StandardAirButton") == "None learned")
check("named without the Totem", g.named["StandardEarthButtonCell2"].name.value == "Stoneskin")
check("a totem by direction", acts(g, "StandardEarthButton", "RIGHT") == ["spell Earthbind Totem"]
      and acts(g, "StandardFireButton", "UP") == ["spell Searing Totem"])
lua.execute("totems[4] = { 3599 }")
event(g, "SPELLS_CHANGED")
check("a new totem shows up", squares(g, "StandardAirButton") == {2: "Searing Totem"})

# Logging in during a fight.
lua, g = world("WARLOCK", pet=True)
g.inCombat = True
login(g)
check("login in combat makes nothing", g.named["StandardPetButton"] is None and len(g.macros) == 0)
g.inCombat = False
event(g, "PLAYER_REGEN_ENABLED")
check("then does it all afterwards", on_bar(g, "MultiBarBottomLeftButton9") == "/click StandardPetButton")

# A warrior.
lua, g = world("WARRIOR")
lua.execute('learnt = { ["Battle Stance"] = 2457, ["Defensive Stance"] = 71, ["Track Beasts"] = 1494 }')
login(g)
check("a warrior gets buffs, and the stances menu with no spot", [m.name for m in g.Standard.menus.values()]
      == ["StandardStartButton", "StandardFoodButton", "StandardMarkerButton", "StandardEmoteButton", "StandardTrackButton", "StandardClassBuffButton",
          "StandardStanceButton"])
check("each stance learned has its own shoulder, and buffs RT + RB",
      shoulders(g) == ["/cast Battle Stance", "/cast Defensive Stance", None, "ClassBuff", None, None])
check("only the stances learned, up then right",
      {i: p for i, p in pictures(g, "StandardStanceButton").items() if i != 5} == {2: 3457, 6: 1071}
      and pictures(g, "StandardStanceButton")[5].endswith("Pass-Up")
      and taps(g, "StandardStanceButton", "RIGHT") == ["spell Defensive Stance"])
g.inCombat = True
lua.execute('learnt["Berserker Stance"] = 2458')
event(g, "SPELLS_CHANGED")
check("nothing is put on a bar in a fight", shoulders(g)[2] is None)
g.inCombat = False
lua.execute("stances[3][3] = true")
event(g, "SPELLS_CHANGED")
check("a new stance takes its shoulder", shoulders(g)[2] == "/cast Berserker Stance")
check("and shows in the menu", sorted(pictures(g, "StandardStanceButton")) == [2, 5, 6, 8])

# The window.
g.Standard.commands.actions()
window = g.named["StandardActionsWindow"]
rows = [f for f in g.frames.values() if f.scripts["OnDragStart"]]
titles = []
for row in rows:
    lua.execute("GameTooltip.lines = {}")
    g.GameTooltip.SetText = lua.eval("function(self, t) self.title = t end")
    row.scripts.OnEnter(row)
    titles.append(row.item.title)
check("the window lists every button of ours, the D-pad menus on the first tab", window.shown is True and titles ==
      ["Consumables", "Food", "Water", "Bandage", "Health pot", "Mana pot",
       "Tracking", "Beasts", "Target icons", "Emotes", "Attack", "Jump", "Bomb",
       "Menus", "Character", "Spellbook", "Talents", "Professions", "Legacy", "Quest log", "Guild",
       "Group finder", "Collections", "Shop", "Bags", "Social", "Party", "Edit actions"])
# The class's own, as the spellbook's first tab has them.
for row in class_squares():
    rows.append(row)
    titles.append(row.item.title)
check("and this class's menus are for the spellbook, with tracking after them", titles[-7:]
      == ["Buffs", "Stances", "Battle", "Defensive", "Berserker", "Tracking", "Beasts"])


def place_of(name):
    """(column, row) of a square in the window, from where it was put."""
    point = rows[titles.index(name)].point
    return ((point[4] - 30) / 76, (-point[5] - 50) / 76)


closes = [f for f in g.frames.values() if f.normal == "RedButton-Exit"]
check("the window and the menus with names have an X, the icon-only menus none",
      len(closes) == 4 and all(f.level > 510 for f in closes))

# Icons only: the other menus have no names and no bar, but a bar while a square is being chosen.
food, stances = g.named["StandardFoodButtonMenu"], g.named["StandardStanceButtonMenu"]
check("the menus with names show them, with a bar saying what the buttons do",
      g.named["StandardFoodButtonCell2"].name.hidden is False and food.bar.shown is True
      and food.width == 252)
check("the rest are smaller, icons only, with no bar",
      g.named["StandardStanceButtonCell2"].name.hidden is True and stances.bar.shown is False
      and stances.width == 164)


check("the consumables are one row of the same grid, above the rest",
      [place_of(n) for n in ("Consumables", "Food", "Mana pot", "Tracking", "Target icons", "Emotes", "Attack", "Bomb")]
      == [(0, 0), (1, 0), (5, 0), (0, 1), (0, 2), (1, 2), (0, 3), (2, 3)])
check("a class menu is a row like it, with its spells",
      [place_of(n) for n in ("Buffs", "Stances", "Battle", "Defensive")] == [(0, 0), (0, 1), (1, 1), (2, 1)])
lua.execute("cursor = nil")
rows[titles.index("Defensive")].scripts.OnDragStart(rows[titles.index("Defensive")])
check("a spell on the Class tab is picked up as the spell", g.cursor[1] == "spell" and g.cursor[2] == 71)
lua.execute("cursor = nil")
rows[titles.index("Food")].scripts.OnEnter(rows[titles.index("Food")])
glows = glow_of(rows[titles.index("Food")])
check("a square under the mouse glows", len(glows) == 1 and glows[0].shown is True)
rows[titles.index("Food")].scripts.OnLeave(rows[titles.index("Food")])
check("and stops when the mouse leaves", glows[0].shown is False)


def drag(name):
    lua.execute("cursor = nil")
    row = rows[titles.index(name)]
    row.scripts.OnDragStart(row)
    return g.macros[g.cursor[2]].body


check("dragging picks up the macro",
      drag("Stances") == "/click StandardStanceButton" and drag("Menus") == "/click StandardStartButton"
      and drag("Bags") == "/click MainMenuBarBackpackButton" and drag("Shop") == "/click StoreMicroButton"
      and drag("Jump") == "/click J LeftButton 1\n/click J LeftButton 0")
count = len(g.macros)
drag("Jump")
drag("Bags")
check("the same macro is used again", len(g.macros) == count)
lua.execute("cursor = nil macros = {}")
check("a deleted macro is made again", drag("Consumables") == "/click StandardFoodButton")

# Putting one on a button without dragging: press it, then press the button.
lua.execute("cursor = nil saved = {} for k, v in pairs(bar) do saved[k] = v end "
            "bar[MultiBarBottomLeftButton2.action] = nil")
food = rows[titles.index("Food")]
food.scripts.OnClick(food)
prompt = g.named["StandardBindPrompt"]


def down(key):
    prompt.scripts.OnGamePadButtonDown(prompt, key)


def up(key):
    prompt.scripts.OnGamePadButtonUp(prompt, key)


def tap_key(key):
    down(key)
    up(key)


def held_name():
    return prompt.square.name.value


def said(part):
    return any(t.value and part in t.value for f in g.frames.values() for t in f.strings.values())


check("a press on a square puts it in the window's hand, and shows it",
      prompt.shown is True and g.cursor[1] == "macro" and held_name() == "Food")
check("while it is up, the presses are its own",
      prompt.keyboard is True and prompt.pad is True and prompt.propagate is False)
tap_key("PAD1")
check("a button that is taken says so and waits for another", prompt.shown is True and said("Pick another"))
down("PADLTRIGGER")
down("PADDUP")
check("nothing happens until the button is let go",
      prompt.shown is True and g.bar[g.MultiBarBottomLeftButton2.action] is None)
up("PADDUP")
up("PADLTRIGGER")
check("LT and D-pad up puts it on the left trigger's bar, and on an empty one that is that",
      prompt.shown is False and on_bar(g, "MultiBarBottomLeftButton2").startswith("#showtooltip"))
check("and says so on screen", "LT + D-pad up" in g.UIErrorsFrame.last and g.cursor is None)
food.scripts.OnClick(food)
tap_key("PAD2")
check("B cancels", prompt.shown is False and g.cursor is None)
lua.execute("shift = true")
stances = rows[titles.index("Stances")]
stances.scripts.OnClick(stances)
prompt.scripts.OnKeyDown(prompt, "2")
prompt.scripts.OnKeyUp(prompt, "2")
check("the keyboard does the same, and what was there comes into the hand",
      prompt.shown is True and on_bar(g, "MultiBarBottomLeftButton2") == "/click StandardStanceButton"
      and held_name() == "Food" and g.cursor[1] == "macro")
lua.execute("shift = false")
tap_key("PAD2")
check("B then puts it back where it was",
      prompt.shown is True and on_bar(g, "MultiBarBottomLeftButton2").startswith("#showtooltip")
      and g.cursor is None)
tap_key("PAD2")
check("and B again closes", prompt.shown is False)
stances.scripts.OnClick(stances)
lua.execute("shift = true")
tap_key("PADDUP")
lua.execute("shift = false")
tap_key("PAD3")
check("X throws away what is in hand, which ends it",
      prompt.shown is False and g.cursor is None
      and on_bar(g, "MultiBarBottomLeftButton2") == "/click StandardStanceButton")
food.scripts.OnClick(food)
event(g, "PLAYER_REGEN_DISABLED")
check("a fight shuts it, so the buttons are yours", prompt.shown is False and g.cursor is None)
g.Standard.commands.actions()
food.scripts.OnClick(food)
g.Standard.commands.actions()
window.Fire(window, "OnHide")
check("as does shutting the window", prompt.shown is False)

# Moving what is already there: the same window, with an empty hand.
g.Standard.commands.move()
check("moving actions starts with an empty hand", prompt.shown is True and held_name() == "" and g.cursor is None)
lua.execute("shift = true")
tap_key("PADDUP")
check("a button's press picks up what is on it",
      held_name() == "Stances" and g.bar[g.MultiBarBottomLeftButton2.action] is None)
tap_key("PADDUP")
check("and puts it down again", held_name() == "" and on_bar(g, "MultiBarBottomLeftButton2")
      == "/click StandardStanceButton" and prompt.shown is True)
tap_key("PADDUP")
prompt.Hide(prompt)
check("closing it with something in hand puts that back",
      on_bar(g, "MultiBarBottomLeftButton2") == "/click StandardStanceButton" and g.cursor is None)
lua.execute("shift = false")
g.Standard.commands.actions()
lua.execute("bar, macros, cursor = saved, {}, nil") # leave the bars as they were
sheets = [f for f in g.frames.values()
          if f.parent and g.rawequal(f.parent, window) and f.template is None and not f.scripts["OnClick"]]
check("three tabs, settings showing first", [sheet.shown for sheet in sheets] == [True, False, False])
check("the window says which tab is showing, so the shoulders can turn them",
      (window.numTabs, window.selectedTab, len(window.Tabs)) == (3, 1, 3)
      and g.rawequal(window.Tabs[3], g.named["StandardActionsTab3"]))
g.named["StandardActionsTab2"].scripts.OnClick(g.named["StandardActionsTab2"])
check("then our own buttons", [sheet.shown for sheet in sheets] == [False, True, False])
g.named["StandardActionsTab3"].scripts.OnClick(g.named["StandardActionsTab3"])
check("then the game's menus", [sheet.shown for sheet in sheets] == [False, False, True])
g.named["StandardActionsTab1"].scripts.OnClick(g.named["StandardActionsTab1"])

# One consumable to a button: a macro naming the best one, rewritten as the bags change.
lua.execute("bags = { [0] = { 13, 19, 4360, 4367 } } cursor = nil")
check("the single buttons name the best in the bags",
      drag("Health pot") == "#showtooltip item:13\n/use item:13"
      and drag("Bandage") == "#showtooltip item:19\n/use [@target,help,nodead][@player] item:19"
      and drag("Bomb") == "#showtooltip item:4360\n/use item:4360")
check("and one with none yet has its own picture until there is", drag("Mana pot") == "#showtooltip"
      and g.macros[g.cursor[2]].icon == "INV_Potion_76")
check("the Consumables button itself picks up the menu", drag("Consumables") == "/click StandardFoodButton")
lua.execute("bags = { [0] = { 13, 19, 4360, 4367, 1, 22, 3 } }")
check("food and water have single buttons too, plain before buff",
      drag("Food") == "#showtooltip item:1\n/use item:1" and drag("Water") == "#showtooltip item:3\n/use item:3")


def macro(name):
    return [m.body for m in g.macros.values() if m.name == name]


count = len(g.macros)
lua.execute("bags = { [0] = { 13, 14, 15, 19, 20 } }")
event(g, "BAG_UPDATE_DELAYED")
check("a better one takes over", macro("Health pot") == ["#showtooltip item:14\n/use item:14"]
      and macro("Bandage")[0].endswith("item:20") and macro("Mana pot") == ["#showtooltip item:15\n/use item:15"]
      and len(g.macros) == count)
check("with none left the last one stays named", macro("Bomb") == ["#showtooltip item:4360\n/use item:4360"])
g.inCombat = True
lua.execute("bags = { [0] = { 13 } }")
event(g, "BAG_UPDATE_DELAYED")
check("nothing is rewritten in a fight", macro("Health pot")[0].endswith("item:14"))
g.inCombat = False
event(g, "PLAYER_REGEN_ENABLED")
check("it catches up after", macro("Health pot")[0].endswith("item:13"))
drag("Health pot")
check("dragging it again makes no second one", len(g.macros) == count)

# Settings.
buttons = {f.label: f for f in g.frames.values() if f.template == "UIPanelButtonTemplate"}


def press(label):
    buttons[label].scripts.OnClick(buttons[label])


press("-")
press("-")
press("+")
check("the size goes up and down a tenth at a time", abs(g.size - 0.9) < 1e-9)


def shown_text():
    return [t.value for f in g.frames.values() for t in f.strings.values() if t.value and t.value.endswith("%")]


check("and reads as one percentage", shown_text() == ["90%"])
press("Active")
def red(name):
    """Whether this one is drawn as the chosen: the red button, not the smooth one."""
    button = buttons[name]
    smooth = [t for t in button.textures.values() if t.atlas == "auctionhouse-nav-button"][0]
    look = (button.Left.alpha, smooth.hidden, button.font)
    assert look in ((1, True, "GameFontNormal"), (0, False, "GameFontHighlight")), (name, look)
    return look[0] == 1


check("the chosen of a pair is red and the other smooth, and neither is greyed",
      all(buttons[name].enabled is not False for name in ("All", "Active", "Bars", "Pads", "Flat")))
check("All and Active", g.view == "active" and red("Active") and not red("All"))
check("drawn as Pads to start with", red("Pads") and not red("Bars"))
press("Bars")
check("and as Bars when chosen", g.kind == "bars" and red("Bars") and not red("Pads"))
press("Flat")
check("or Flat", g.kind == "flat" and red("Flat") and not red("Bars"))
press("Bars")
box = [f for f in g.frames.values() if f.template == "UICheckButtonTemplate"][0]
check("the bars box is ticked", box.checked is True)
box.checked = False
box.scripts.OnClick(box)
press("Set up our keys")
press("Put mine back")
press("Our screen layout")
check("bars off, the key and layout buttons run the same as the /std commands",
      list(g.asked.values()) == ["bars off", "keys ", "keys undo", "layout"] and box.checked is False)
box.checked = True
box.scripts.OnClick(box)

g.Standard.commands.actions()
check("the command closes it too", window.shown is False)

# The way in from the Game Menu.
menu_button = g.named["StandardGameMenuButton"]
g.GameMenuFrame.Layout(g.GameMenuFrame)
g.GameMenuFrame.Layout(g.GameMenuFrame)
check("the Game Menu makes room for our button, however often it lays itself out",
      g.GameMenuFrame.height == 446 and menu_button.label == "Standard" and menu_button.ignoreInLayout is True)
check("at the top, with the game's buttons moved down",
      (menu_button.point[1], menu_button.point[5]) == ("TOP", -48)
      and [b.points[5] for b in g.GameMenuFrame.buttons.values()] == [-94, -130])
g.GameMenuFrame.shown = True
g.named["StandardActionsTab3"].scripts.OnClick(g.named["StandardActionsTab3"])
menu_button.scripts.OnClick(menu_button)
check("it closes the Game Menu and opens the settings",
      g.GameMenuFrame.shown is False and window.shown is True
      and [sheet.shown for sheet in sheets] == [True, False, False])
menu_button.scripts.OnClick(menu_button)
check("and leaves them open if they already are", window.shown is True)
g.Standard.commands.actions()

# One window of ours at a time.
mini = g.named["StandardMinimapButton"]
mini.scripts.OnClick(mini)
check("the minimap button opens it", window.shown is True)
food = g.named["StandardFoodButtonMenu"]
g.click("StandardFoodButton", "LeftButton", False)
check("opening a grid menu closes it", food.shown is True and window.shown is False)
mini.scripts.OnClick(mini)
check("and opening it closes the grid menu", window.shown is True and food.shown is False and not g.down("UP"))
lua.execute('ShowUIPanel("CharacterFrame")')
check("a game window coming up closes it", window.shown is False and list(g.opened.values()) == ["CharacterFrame"])
g.click("StandardFoodButton", "LeftButton", False)
lua.execute('ShowUIPanel("CharacterFrame")')
check("and closes a grid menu", food.shown is False and not g.down("UP"))
g.click("StandardFoodButton", "LeftButton", False)
g.ContainerFrameCombinedBags.Show(g.ContainerFrameCombinedBags)
check("so do the bags", food.shown is False)
mini.scripts.OnClick(mini)
g.inCombat = True
event(g, "PLAYER_REGEN_DISABLED")
check("a fight closes the window", window.shown is False)
mini.scripts.OnClick(mini)
check("and it stays shut until the fight ends", window.shown is False)
g.click("StandardFoodButton", "LeftButton", False)
lua.execute('ShowUIPanel("CharacterFrame")')
check("in a fight a game window leaves the grid to B", food.shown is True)
g.inCombat = False

# Bar 1's 9 and 0 target now: what was on them moves, but not while your own keys are in place.
lua, g = world("WARRIOR")
lua.execute('bar[ActionButton9.action] = { "spell", 78 }')
login(g)
check("with 9 not targeting, bar 1 is left alone", g.bar[g.ActionButton9.action] is not None)
g.bound9 = "CLICK StandardFriendButton:LeftButton"
event(g, "PLAYER_ENTERING_WORLD")
check("once it targets, what was there moves to a free slot",
      g.bar[g.ActionButton9.action] is None and on_bar(g, "MultiBarBottomLeftButton1") == 78 and g.cursor is None
      and any("targets now" in t and "Shift+1" in t for t in g.printed.values()))

# Bars 3 and 4's Select and Start open windows: what was on them moves too.
lua.execute('bar[MultiBarBottomRightButton11.action] = { "spell", 100 } '
            'bar[MultiBarRightButton12.action] = { "spell", 101 }')
g.boundSpellbook = "TOGGLESPELLBOOK"
g.printed = lua.table_from({})
event(g, "PLAYER_ENTERING_WORLD")
moved = [t for t in g.printed.values() if "opens a window now" in t]
check("what was under the window buttons moves to free slots",
      g.bar[g.MultiBarBottomRightButton11.action] is None and g.bar[g.MultiBarRightButton12.action] is None
      and len(moved) == 2 and g.cursor is None
      and {"Alt+-", "Shift+Alt+="} == {t.split()[1] for t in moved})

# One grid: change a number in Window.lua and the menus and the window both move.
lua, g = world("WARRIOR")
g.loadstring(window_lua, "Window.lua")("Standard")
lua.execute("Standard.GRID.pitchX = 100")
g.loadstring(source, "Grid.lua")("Standard")
g.loadstring(actions, "Actions.lua")("Standard")
event(g, "PLAYER_ENTERING_WORLD")
g.Standard.commands.actions()
xs = sorted({f.point[4] for f in g.frames.values() if f.scripts["OnDragStart"]})
def columns(cells):
    return sorted({g.named[f"{m}Cell{i}"].point[4] for m in ("StandardFoodButton",
                                                            "StandardStartButton") for i in cells})
def apart(cells):
    """The gaps between the columns those squares stand in, on the menus with names."""
    at = columns(cells)
    return [round(b - a, 3) for a, b in zip(at, at[1:])]


check("the window and the menus with names share one spacing",
      xs == [30 + 100 * c for c in range(6)] and apart((2, 4, 5, 6, 8)) == [100, 100])
check("the corner squares are smaller, and stand out further to clear the cross", apart((1, 3, 7, 9)) == [208])

# A paladin: a row for each menu on the Class tab, as wide as the longest.
lua, g = world("PALADIN")
lua.execute('learnt = {} for _, id in ipairs({ 20154, 20162, 20375 }) do learnt[C_Spell.GetSpellName(id)] = id end')
login(g)
shown = class_squares()
at = {f.item.title: ((f.point[4] - 30) / 76, (-f.point[5] - 50) / 76) for f in shown}
check("seals, res auras, buffs and auras are rows of their own", at["Seals"] == (0, 0) and at["Command"] == (3, 0)
      and at["Res Auras"] == (0, 1) and at["Buffs"] == (0, 2) and at["Protection"] == (2, 2)
      and at["Auras"] == (0, 4) and at["Retribution"] == (1, 4))
check("the widest row sets the columns", g.Standard.Squares.columns(g.Standard.ClassRows()) == 6)
g.Standard.commands.actions()
window = g.named["StandardActionsWindow"]
shown = [f for f in g.frames.values() if f.scripts["OnDragStart"] and f.shown
         and not g.rawequal(f.parent, g.classSheet)]
g.named["StandardActionsTab2"].scripts.OnClick(g.named["StandardActionsTab2"])
art = [f for f in g.frames.values() if f.template == "PortraitFrameFlatBaseTemplate" and g.rawequal(f.parent, window)]
check("the tab in use names the window", art[0].title == "Standard")
def size_on(t):
    g.named[f"StandardActionsTab{t}"].scripts.OnClick(g.named[f"StandardActionsTab{t}"])
    return window.width, window.height


sizes = {size_on(t) for t in range(1, 4)}
check("the window is one size on every tab", len(sizes) == 1)
check("and tall enough for the tabs down its side", window.height >= 36 + 3 * 55 + 8)
narrow = window.width
lua.execute('for _, id in ipairs({ 980, 702, 8017, 324 }) do learnt[C_Spell.GetSpellName(id)] = id end')
g.Standard.commands.actions()
g.Standard.commands.actions()
check("opening it again makes no new squares",
      len([f for f in g.frames.values() if f.scripts["OnDragStart"] and f.shown
           and not g.rawequal(f.parent, g.classSheet)]) == len(shown))
check("six columns until a row needs more", narrow == 2 * 30 + 5 * 76 + 48 and window.width == narrow
      and {size_on(t)[0] for t in range(1, 4)} == {narrow})

# A mage.
lua, g = world("MAGE")
lua.execute('for _, id in ipairs({ 1459, 23028, 168, 5504, 759, 3561, 10059 }) do '
            'learnt[C_Spell.GetSpellName(id)] = id end')
login(g)
check("a mage gets buffs, armors, conjures, teleports and portals",
      shoulders(g) == ["ClassBuff", None, "Armor", "Conjure", "Teleport", "Portal"])
check("with what is learned, the other faction's cities left out",
      squares(g, "StandardTeleportButton") == {2: "Teleport: Stormwind"}
      and squares(g, "StandardPortalButton") == {2: "Portal: Stormwind"}
      and squares(g, "StandardArmorButton") == {2: "Frost Armor"}
      and squares(g, "StandardConjureButton") == {2: "Conjure Water", 6: "Conjure Mana Agate"})
check("named without what the menu says",
      [g.named[n].name.value for n in ("StandardTeleportButtonCell2", "StandardPortalButtonCell2",
                                       "StandardArmorButtonCell2", "StandardConjureButtonCell6")]
      == ["Stormwind", "Stormwind", "Frost", "Agate"])

# A priest: one menu, two tabs.
lua, g = world("PRIEST")
lua.execute('for _, id in ipairs({ 1243, 21562 }) do learnt[C_Spell.GetSpellName(id)] = id end')
login(g)
check("a priest has buffs on LT + RT + RB only", shoulders(g) == [None, None, None, None, None, "ClassBuff"])
buffs = g.named["StandardClassBuffButtonMenu"]
g.click("StandardClassBuffButton", "LeftButton", False)
check("opened with triggers held, the shoulders do not turn the page", not g.down("ALT-CTRL-PADRSHOULDER"))
g.down("PADRSHOULDER")
g.up("PADRSHOULDER")
check("triggers off, they do", buffs.attributes["page"] == 2)
g.down("ESCAPE")
check("it opens on the single buffs", acts(g, "StandardClassBuffButton", "UP") == ["spell Power Word: Fortitude"])

# A druid: forms of their own, and out of them.
lua, g = world("DRUID")
login(g)
check("no form learned, no form buttons", shoulders(g) == [None, None, None, None, None, "ClassBuff"])
lua.execute('learnt["Bear Form"] = 5487')
event(g, "SPELLS_CHANGED")
check("bear takes its shoulder, and caster with it",
      shoulders(g) == ["/cast [known:9634] Dire Bear Form; Bear Form", None, "/cancelform", None, None, "ClassBuff"])
check("the forms menu has the way out too",
      squares(g, "StandardFormButton") == {2: "Bear Form", 6: "/cancelform"}
      and g.named["StandardFormButtonCell6"].name.value == "Caster")
g.Standard.commands.actions()
caster = [f for f in class_squares() if f.item.title == "Caster"][0]
count = len(g.macros)
caster.scripts.OnDragStart(caster)
check("caster drags from the Class tab as the same macro",
      g.macros[g.cursor[2]].body == "/cancelform" and len(g.macros) == count)

# Tracking is for whoever can track: a miner and herbalist who is no hunter, a paladin.
lua, g = world("PALADIN")
lua.execute('local names, of = { [2383] = "Find Herbs", [2580] = "Find Minerals", [5502] = "Sense Undead" }, '
            'C_Spell.GetSpellName '
            'function C_Spell.GetSpellName(id) return names[id] or of(id) end '
            'learnt = { ["Find Herbs"] = 2383, ["Sense Undead"] = 5502 }')
login(g)
check("every class gets tracking, with what it has learnt",
      squares(g, "StandardTrackButton") == {2: "Sense Undead", 6: "Find Herbs"}
      and g.named["StandardTrackButtonCell6"].name.value == "Herbs")
track, pages_of = g.named["StandardTrackButtonMenu"], g.named["StandardTrackButtonTab1"]
second = track.refs["page2"]
g.click("StandardTrackButton", "LeftButton", False)
edges = [t for p in (1, 2) for t in track.refs[f"page{p}"].textures.values() if t.atlas == "common-sidetab-selected"]
check("the second page stays hidden, and no tab's edge shows", second.shown is False and len(edges) == 2
      and all(t.hidden for t in edges))
g.down("ESCAPE")
check("up to eight is one page, with no tabs",
      track.attributes["pages"] == 1 and pages_of.shown is False and g.named["StandardTrackButtonTab2"].shown is False)

# The second page is for whoever has more than eight, asked of no class.
lua, g = world("PALADIN")
lua.execute('local of = C_Spell.GetSpellName '
            'function C_Spell.GetSpellName(id) return "Find " .. id == of(id) and of(id) or "Find " .. id end '
            'learnt = {} for _, id in ipairs({ 1494, 19883, 19884, 19885, 19880, 19878, 19882, 19879 }) do '
            'learnt["Find " .. id] = id end')
login(g)
track = g.named["StandardTrackButtonMenu"]
check("eight fill the first", track.attributes["pages"] == 1 and len(squares(g, "StandardTrackButton")) == 8)
lua.execute('learnt["Find 2383"] = 2383')
event(g, "SPELLS_CHANGED")
check("a ninth starts a second, with its tabs",
      track.attributes["pages"] == 2 and g.named["StandardTrackButtonTab1"].shown is True
      and g.named["StandardTrackButtonTab2"].shown is True
      and g.named["StandardTrackButtonCell11"].attributes["spell"] == "Find 2383")

# Target icons and emotes are one square each: X, or a right click, opens the menu to choose one.
lua, g = world("WARRIOR")
login(g)
g.Standard.commands.actions()
window = g.named["StandardActionsWindow"]
square = {f.item.title: f for f in g.frames.values() if f.scripts["OnDragStart"] and f.shown}
icons = square["Target icons"]
check("they say what X does, and are marked as D-pad menus, as every menu is",
      icons.toChooser()[1] == "Choose" and icons.standardX is not None and square["Emotes"].standardX is not None
      and square["Food"].standardX is None and square["Consumables"].standardX is None
      and any(t.atlas == "pad-15" for t in icons.textures.values())
      and not any(t.atlas == "pad-15" for t in square["Food"].textures.values()))


def press_x(button):
    chooser = button.standardX()[0]
    chooser.scripts.OnClick(chooser)


def direction(*keys):
    for key in keys:
        g.down(key)
    for key in keys:
        g.up(key)


markers = g.named["StandardMarkerButtonMenu"]
press_x(icons)
prompt = g.named["StandardBindPrompt"]
check("X opens the menu itself", markers.shown is True and window.shown is False and prompt is None)
direction("PADDUP")
prompt = g.named["StandardBindPrompt"]
check("a direction chooses that square to put on a button, and does not use it",
      markers.shown is False and prompt.shown is True and prompt.square.name.value == "Skull"
      and len(list(g.did.values())) == 0 and window.shown is True)
skull = g.macros[g.cursor[2]]
check("its macro puts the icon on, with the icon for a picture", skull.body == "/tm 8" and skull.icon == 137008)
prompt.Hide(prompt)
lua.execute("cursor = nil")
press_x(icons)
direction("PADDUP", "PADDLEFT")
check("a corner is two directions, as ever", prompt.square.name.value == "Triangle")
prompt.Hide(prompt)
lua.execute("cursor = nil")
press_x(icons)
g.down("PAD1")
g.up("PAD1")
check("and A is the middle", prompt.square.name.value == "No icon" and markers.shown is False)
check("No icon has the game's Pass picture on its macro", g.macros[g.cursor[2]].icon == 130775)
prompt.Hide(prompt)
lua.execute("cursor = nil")
press_x(icons)
g.down("PAD2")
check("B goes back to the window with nothing chosen",
      markers.shown is False and window.shown is True and prompt.shown is False and g.cursor is None)
icons.scripts.OnClick(icons, "RightButton")
check("a right click does what X does", markers.shown is True)
g.click("StandardMarkerButtonCell2", "LeftButton", False)
check("and a click on a square chooses it", prompt.square.name.value == "Skull" and len(list(g.did.values())) == 0)
prompt.Hide(prompt)
lua.execute("cursor = nil")
g.Standard.commands.actions()
g.click("StandardMarkerButton", "LeftButton", False)
direction("PADDUP")
check("opened as a menu again, it does its action", list(g.did.values()) == ["/tm 8"] and markers.shown is False)
check("and the middle's extra key is not left behind", not g.down("PAD1"))
g.Standard.commands.actions()
press_x(square["Emotes"])
direction("PADDRIGHT")
check("an emote too, with its own picture on the macro",
      prompt.square.name.value == "Cheer" and g.macros[g.cursor[2]].body == "/cheer"
      and g.macros[g.cursor[2]].icon == "Ability_Warrior_BattleShout")
prompt.Hide(prompt)
lua.execute("cursor = nil")

# The spellbook (StandardTrainer).
trainer = {n: (root / "StandardTrainer" / f"{n}.lua").read_text(encoding="utf-8") for n in ("Spellbook", "Ranks")}
BOOK = r"""
Enum = { SpellBookSpellBank = { Player = 0, Pet = 1 }, SpellBookItemType = { Spell = 1, FutureSpell = 2, Flyout = 4 } }
local function spell(name, id, rank, more)
    local info = { itemType = 1, name = name, spellID = id, iconID = 500 + id, subName = rank and "Rank " .. rank or "" }
    for k, v in pairs(more or {}) do info[k] = v end
    return info
end
newSpell = spell
book = { spell("Attack", 6603), spell("Heroic Strike", 78, 1, { low = true }), spell("Heroic Strike", 284, 2),
         spell("Toughness", 12299, 1, { isPassive = true }), spell("Cleave", 845, 1, { itemType = 2 }),
         spell("Rend", 772, 1) }
lines = { { name = "General", iconID = 136000, itemIndexOffset = 0, numSpellBookItems = 1 },
          { name = "Arms", iconID = 132000, itemIndexOffset = 1, numSpellBookItems = 5 } }
picked = {}
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return #lines end,
    GetSpellBookSkillLineInfo = function(i) return lines[i] end,
    GetSpellBookItemInfo = function(slot, bank) if bank == 0 then return book[slot] end end,
    IsSpellBookItemLowRank = function(slot) return book[slot].low == true end,
    PickupSpellBookItem = function(slot) picked[#picked + 1] = slot cursor = { "spell", slot, "spell", book[slot].spellID } end,
    HasPetSpells = function() end,
}
function GetActionInfo(slot) local a = bar[slot] if a then return a[1], a[2] end end
local nameOf = C_Spell.GetSpellName
function C_Spell.GetSpellName(id)
    for _, info in ipairs(book) do if info.spellID == id then return info.name end end
    return nameOf(id)
end
function C_Spell.GetSpellSubtext(id)
    for _, info in ipairs(book) do if info.spellID == id then return info.subName end end
end
function GetBindingKey(command) if command == "TOGGLESPELLBOOK" then return "P", "ALT-=" end end
taken = {}
function SetOverrideBindingClick(_, _, key, name) taken[key] = name end
-- Standard's own button for the spellbook (Bars.lua), as it comes.
StandardSpellbookButton = CreateFrame("Button", "StandardSpellbookButton")
StandardSpellbookButton:SetAttribute("type", "click")
function GameTooltip:SetSpellBookItem(slot) self.slot = slot end
local plain = CreateFrame
function CreateFrame(kind, ...)
    local f = plain(kind, ...)
    if kind == "ScrollFrame" then
        f.at = 0
        function f:SetScrollChild(child) self.child = child end
        function f:GetVerticalScroll() return self.at end
        function f:SetVerticalScroll(v) self.at = v end
        function f:GetVerticalScrollRange() return 100 end
    end
    return f
end
"""


def trained(cls, pet=False, learnt='{ ["Battle Stance"] = 2457 }'):
    lua, g = world(cls, pet=pet)
    lua.execute(f'learnt = {learnt}')
    login(g)
    lua.execute(BOOK)
    # Focus.lua's, which is not loaded here.
    lua.execute("popups, litNext = {}, nil "
                "function Standard.AddPopup(name) popups[#popups + 1] = name end "
                "function Standard.Light(button) litNext = button end")
    for name, text in trainer.items():
        g.loadstring(text, name + ".lua")("StandardTrainer")
    return lua, g


lua, g = trained("WARRIOR")
check("our spellbook button no longer presses the game's",
      g.named["StandardSpellbookButton"].attributes["type"] is None)
event(g, "PLAYER_ENTERING_WORLD")
check("its keys too", dict(g.taken) == {"P": "StandardSpellbookButton", "ALT-=": "StandardSpellbookButton"})
opener = g.named["StandardSpellbookButton"]
opener.scripts.PostClick(opener)
book = g.named["StandardSpellbook"]
check("a tab for the class's menus, then one for each part of the book",
      book.shown is True and list(book.titles.values()) == ["Class", "General", "Arms"] and book.numTabs == 3)


def on_tab(n):
    """The squares on a tab, in order."""
    page = [f for f in g.frames.values() if f.name is None and f.top == 16][n - 1]
    return [f for f in page.squares.values() if f.shown]


check("the class's menus first, with their spells",
      [f.item.title for f in on_tab(1)][:3] == ["Buffs", "Stances", "Battle"])
arms = {f.item.title: f for f in on_tab(3)}
check("only the highest rank of each, and nothing not yet learned",
      [f.item.title for f in on_tab(3)] == ["Heroic Strike", "Toughness", "Rend"])
lit = lambda square: [n for n in (13, 14) if not square.triggers[n].hidden]
check("on no bar there is no mark, and no number", lit(arms["Rend"]) == [] and arms["Rend"].rank is None)
lua.execute('bar[13] = { "spell", 284 } bar[37] = { "spell", 772 }')
event(g, "ACTIONBAR_SLOT_CHANGED", 13)
check("LT marks what is on the left trigger's bar, LT and RT what is on the one with both",
      lit(arms["Heroic Strike"]) == [13] and lit(arms["Rend"]) == [13, 14])
lua.execute("bar[13], bar[37] = nil, nil")
event(g, "ACTIONBAR_SLOT_CHANGED", 13)
check("a passive is greyed", arms["Toughness"].icon.grey is True and not arms["Rend"].icon.grey)
arms["Toughness"].scripts.PostClick(arms["Toughness"])
check("and has nothing to cast or put on a button",
      arms["Toughness"].attributes["type"] is None and arms["Toughness"].standardX is None
      and (g.named["StandardBindPrompt"] is None or not g.named["StandardBindPrompt"].shown))
strike = arms["Heroic Strike"]
strike.scripts.PostClick(strike)
check("A or a click on a spell casts it",
      strike.template == "SecureActionButtonTemplate"
      and (strike.attributes["type"], strike.attributes["spell"]) == ("spell", "Heroic Strike")
      and strike.standardWord() == "Cast" and strike.scripts.OnClick is None
      and (g.named["StandardBindPrompt"] is None or not g.named["StandardBindPrompt"].shown))
menus = {f.item.title: f for f in on_tab(1)}
stances = menus["Stances"]
check("a menu's square casts nothing: it says Open, and X puts the whole menu on a button",
      stances.attributes["type"] is None and stances.standardWord() == "Open" and stances.standardX()[1] == "Bind"
      and (menus["Battle"].attributes["type"], menus["Battle"].attributes["spell"]) == ("spell", 2457))
stances.scripts.PostClick(stances, "LeftButton")
pad = g.named["StandardSpellPad"]
casting = sorted((s.attributes["type"], s.attributes["spell"]) for s in pad.squares.values() if s.shown)
check("A on it opens its D-pad over the book, the squares casting",
      pad.shown is True and book.shown is True and casting and all(kind == "spell" for kind, _ in casting)
      and all(s.template == "SecureActionButtonTemplate" for s in pad.squares.values()))
pad.Hide(pad)
check("the right button casts nothing", strike.attributes["*type2"] == ""
      and strike.clicks["RightButtonUp"] is True)
strike.scripts.PostClick(strike, "RightButton")
prompt = g.named["StandardBindPrompt"]
check("a right click puts it in hand, to put on a button", prompt.shown is True and g.cursor[4] == 284)
prompt.Hide(prompt)
lua.execute("cursor, picked = nil, {}")
chooser = strike.standardX()[0]  # what X presses (Focus.lua)
chooser.scripts.OnClick(chooser)
check("X on a spell puts it in hand to put on a button",
      prompt.shown is True and g.cursor[1] == "spell" and g.cursor[4] == 284 and list(g.picked.values()) == [3])
arms["Rend"].scripts.OnEnter(arms["Rend"])
check("the tooltip is the book's own", g.GameTooltip.slot == 6)
opener.scripts.PostClick(opener)
check("closing the book puts the spell down", book.shown is False and prompt.shown is False and g.cursor is None)
g.inCombat = True
opener.scripts.PostClick(opener)
check("it does not open in a fight", book.shown is False)
g.inCombat = False

# A new rank takes the old one's place on the bars.
event(g, "SPELLS_CHANGED")
lua.execute('bar = { [1] = { "spell", 284 }, [2] = { "spell", 78 }, [30] = { "spell", 284 }, [40] = { "spell", 772 } } '
            'book[3].low = true book[#book + 1] = newSpell("Heroic Strike", 285, 3) lines[2].numSpellBookItems = 6')
g.inCombat = True
event(g, "SPELLS_CHANGED")
check("not in a fight", g.bar[1][2] == 284)
g.inCombat = False
event(g, "PLAYER_REGEN_ENABLED")
check("then every button with the rank that was highest has the new one",
      (g.bar[1][2], g.bar[30][2], g.bar[40][2]) == (285, 285, 772) and g.cursor is None)
check("a lower rank you put there stays", g.bar[2][2] == 78)
g.Standard.UpgradeBars()
check("until you ask for the newest everywhere", g.bar[2][2] == 285 and g.bar[40][2] == 772)
g.Standard.SetAutoRanks(False)
lua.execute('book[#book].low = true book[#book + 1] = newSpell("Heroic Strike", 1608, 4) lines[2].numSpellBookItems = 7')
event(g, "SPELLS_CHANGED")
check("with the setting off, the bars are left alone", g.bar[1][2] == 285)

# A spell new to you comes up in the window that puts it on a button.
prompt = g.named["StandardBindPrompt"]
about = lambda: [s.value for c in g.frames.values() if g.rawequal(c.parent, prompt)
                 for s in c.strings.values() if s.value and " does" in s.value]
check("new ranks do not come up", prompt.shown is False)


def learn(name, spell):
    lua.execute(f'book[#book + 1] = newSpell("{name}", {spell}, 1) lines[2].numSpellBookItems = lines[2].numSpellBookItems + 1')
    event(g, "SPELLS_CHANGED")


lua.execute('ClassTrainerFrame = { shown = true, IsShown = function(self) return self.shown end }')
learn("Hamstring", 1715)
check("not while the trainer is open", prompt.shown is False)
g.ClassTrainerFrame.shown = False
event(g, "TRAINER_CLOSED")
check("then it is in hand, to put on a button",
      prompt.shown is True and g.cursor[1] == "spell" and g.cursor[2] == 1715)
check("and the window says what it does", about() == ["what 1715 does"])
learn("Overpower", 7384)
prompt.Hide(prompt)
check("the next one follows as that is closed", prompt.shown is True and g.cursor[2] == 7384)
prompt.Hide(prompt)
check("and then no more", prompt.shown is False and g.cursor is None)
g.inCombat = True
learn("Charge", 100)
check("nothing comes up in a fight", prompt.shown is False)
g.inCombat = False
event(g, "PLAYER_REGEN_ENABLED")
check("it waits for the end of it", prompt.shown is True and g.cursor[2] == 100)

# The pet's menus open as a D-pad over the book, to use a square of one or put it on a button.
lua, g = trained("HUNTER", pet=True, learnt='{ ["Mend Pet"] = 136, ["Feed Pet"] = 6991 }')
opener = g.named["StandardSpellbookButton"]
opener.scripts.PostClick(opener)
book = g.named["StandardSpellbook"]
page = [f for f in g.frames.values() if f.name is None and f.top == 16][0]
menus = {f.item.title: f for f in page.squares.values() if f.shown}
skills, orders = menus["Pet skills"], menus["Pet orders"]
check("a pet menu's square opens here, not the big menu",
      skills.attributes["type"] is None and skills.standardWord() == "Open"
      and skills.standardX()[1] == "Bind" and list(g.popups.values()) == ["StandardSpellPad"])
skills.scripts.PostClick(skills)
pad = g.named["StandardSpellPad"]


def on_pad():
    return {i: s.item.title for i, s in pad.squares.items() if s.shown}


def bind(square):
    """What X does there (Focus.lua)."""
    chooser_ = square.standardX()[0]
    chooser_.scripts.OnClick(chooser_)


check("its squares, as the menu has them, the glow starting on the top one",
      pad.shown is True and book.shown is True and pad.title.text.value == "Pet skills"
      and on_pad() == {1: "Sacrifice", 2: "Mend Pet", 4: "Stop", 6: "Go", 8: "Torment", 9: "Feed Pet"}
      and pad.squares[2].standardStart is True and pad.squares[5].shown is False)
check("A uses a square and X puts it on a button",
      pad.squares[8].attributes["type"] == "macro"
      and pad.squares[8].attributes["macrotext"] == "#showtooltip\n/cast Torment"
      and pad.squares[8].standardWord() == "Cast" and pad.squares[8].standardX()[1] == "Bind")
check("B closes the D-pad alone", g.taken["PAD2"] == g.taken["ESCAPE"] == "StandardSpellPadClose")
bind(pad.squares[8])
prompt = g.named["StandardBindPrompt"]
check("a pet ability goes on a button as a macro that casts it",
      prompt.shown is True and g.macros[g.cursor[2]].body == "#showtooltip\n/cast Torment"
      and g.macros[g.cursor[2]].icon == "torment" and pad.shown is True)
prompt.Hide(prompt)
lua.execute("cursor = nil")
bind(skills)
check("X on the menu's own square puts the whole menu on one",
      prompt.shown is True and g.macros[g.cursor[2]].body == "/click StandardPetButton")
prompt.Hide(prompt)
lua.execute("cursor = nil")
check("two pages for a hunter, on small tabs down the right with each page's name",
      pad.numTabs == 2 and pad.Tabs[1].shown is True and pad.Tabs[2].shown is True
      and [t.label for t in pad.Tabs.values()] == ["Pet skills", "Pet care"]
      and not pad.Tabs[1].selected.hidden and pad.Tabs[2].selected.hidden is True)
check("its squares are the size with names, the corner ones smaller, and each is named",
      (pad.squares[1].width, pad.squares[2].width) == (40, 48) and pad.width == 252
      and pad.squares[2].name.value == "Mend Pet")
pad.Tabs[2].scripts.OnClick(pad.Tabs[2])
check("the second is pet care", pad.title.text.value == "Pet care" and on_pad()[2] == "Call Pet" and pad.selectedTab == 2)
g.named["StandardSpellPadClose"].scripts.OnClick(g.named["StandardSpellPadClose"])
check("closed, the book stays and the glow goes back to its square",
      pad.shown is False and book.shown is True and g.rawequal(g.litNext, skills))
orders.scripts.PostClick(orders)
check("pet orders the same, on one page",
      pad.shown is True and pad.title.text.value == "Pet orders" and len(on_pad()) == 8 and pad.Tabs[1].shown is False)
pad.squares[6].scripts.PostClick(pad.squares[6], "RightButton")
check("an order goes on a button with its own picture",
      g.macros[g.cursor[2]].body == "/petattack" and g.macros[g.cursor[2]].icon == "Ability_GhoulFrenzy"
      and g.macros[g.cursor[2]].name == "Pet attack")
made = g.cursor[2]
prompt.Hide(prompt)
# Your own Attack on the left trigger's bar.
lua.execute('CreateMacro("Attack", "INV_Sword_04", "/startattack") bar[13] = { "macro", #macros }')
pad.Hide(pad)
orders.scripts.PostClick(orders)
check("your own Attack does not mark the pet's", pad.squares[6].triggers[13].hidden is True)
lua.execute(f'bar[13] = {{ "macro", {made} }}')
pad.Hide(pad)
orders.scripts.PostClick(orders)
check("its own does", pad.squares[6].triggers[13].hidden is False)
lua.execute("bar[13] = nil")
prompt.Hide(prompt)
lua.execute("cursor = nil")
orders.scripts.PostClick(orders)
check("the menu's square again closes it", pad.shown is False)
skills.scripts.PostClick(skills)
opener.scripts.PostClick(opener)
check("and closing the book takes it too", pad.shown is False and book.shown is False)

# Tracking is on the Class tab of any class that can track.
lua, g = trained("PALADIN", learnt='{}')
lua.execute('local names, of = { [2383] = "Find Herbs", [5502] = "Sense Undead" }, C_Spell.GetSpellName '
            'function C_Spell.GetSpellName(id) return names[id] or of(id) end')


def class_page():
    opener = g.named["StandardSpellbookButton"]
    opener.scripts.PostClick(opener)
    page = [f for f in g.frames.values() if f.name is None and f.top == 16]
    found = [f.item.title for f in page[0].squares.values() if f.shown] if page else []
    opener.scripts.PostClick(opener)
    return found


check("with nothing to track with there is no row for it", "Tracking" not in class_page())
lua.execute('learnt["Find Herbs"], learnt["Sense Undead"] = 2383, 5502')
shown = class_page()
check("a paladin who picks herbs has both beside Tracking",
      shown[shown.index("Tracking"):][:3] == ["Tracking", "Sense Undead", "Herbs"])

print()
if failures:
    print(f"{len(failures)} FAILED")
    sys.exit(1)
print("all passed")
