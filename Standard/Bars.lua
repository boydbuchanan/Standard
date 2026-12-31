-- Standard: the action bars, the same for keyboard and controller.
--   * Sets itself up: key bindings, controller bindings, game settings and the screen layout.
--   * Each bar is drawn as a controller, in two lines or flat (Clusters.lua); the screen layouts are in
--     Layout.lua.
--   * The game's menu bar and bag bar are put away: Start opens the menus and Select the bags. The
--     Bags button shows the room left in them, in place of the game's own window key.
--   * Our own short key labels, mouse and controller pictures, and a tag saying which keys a bar needs.
--   * Fixed buttons: the controller's four actions and the two targets on the main bar; bags, menus,
--     the map, consumables and the game's windows on Select and Start.
--   * The left trigger is Shift and the right trigger Alt. Ctrl is the pet bar's, as the game has it.
--   * What an open window does with the keys is in Focus.lua.
--
-- The four bars and their buttons are the game's own. The bars are never touched from here: Edit Mode
-- replaces SetScale, SetPoint and Hide on them, and calling those from an addon taints it. The menu and bag
-- bars are only made see-through (SetAlpha, which it leaves alone) and unclickable.

local Standard = _G.Standard

-- Buttons 1-4 stand for the D-pad, 5-8 for A/B/X/Y, 9 and 10 for the shoulders, 11 and 12 for
-- Select and Start, left and right as they sit on the controller. KEYS[n] is the keyboard key for
-- button n.
local KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local BAR_SIZE = #KEYS

-- Order: nothing held, left trigger (Shift), right trigger (Alt), both (Shift+Alt).
-- triggers: the controller pictures shown by the bar (numbers in ICONS), with the key's name.
-- left: as a row, the bar is on the left of the screen, so those go on its left. Never between two bars.
local LAYERS = {
    { bar = "MainActionBar", button = "ActionButton", command = "ACTIONBUTTON", mods = { "" } },
    { bar = "MultiBarBottomLeft", button = "MultiBarBottomLeftButton", command = "MULTIACTIONBAR1BUTTON",
      mods = { "SHIFT-" }, triggers = { 13 }, tag = "Shift", left = true },
    { bar = "MultiBarBottomRight", button = "MultiBarBottomRightButton", command = "MULTIACTIONBAR2BUTTON",
      mods = { "ALT-" }, triggers = { 14 }, tag = "Alt" },
    { bar = "MultiBarRight", button = "MultiBarRightButton", command = "MULTIACTIONBAR3BUTTON",
      mods = { "ALT-SHIFT-" }, triggers = { 13, 14 }, tag = "Shift+Alt" },
}
local MOUSE = { [9] = "BUTTON4", [10] = "BUTTON5" } -- back and forward are the shoulders

-- The controller button for each bar button. The triggers act as Shift and Alt, so a pad press is
-- the same key binding as the keyboard's.
local PAD = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1",
    "PADLSHOULDER", "PADRSHOULDER", "PADBACK", "PADFORWARD" }
local PAD_MODS = { "", "SHIFT-", "ALT-", "ALT-SHIFT-" } -- by layer

-- The game's own B button on the controller bars. It exists in keyboard mode too, and pressing it
-- runs the game's code: stop casting, else stop targeting, else clear target. It opens no menu.
local GAME_BAR = "GamepadMainActionBarFramePageUnitTopCenteredAnchorTopBarActionButton"
local BACK_BUTTON = GAME_BAR .. "7"

-- Clicking one of our icons does the same as its key. Keys can use any binding but a click cannot,
-- so a click presses the game's own button for that action, as a macro "/click".
local function click(name)
    return "/click " .. name .. " LeftButton"
end
local function press(name) -- for buttons that act as they go down, then let go
    return "/click " .. name .. " LeftButton 1\n/click " .. name .. " LeftButton 0"
end
local INTERACT_CLICK = press(GAME_BAR .. "5")
local INSPECT_CLICK = click("StandardInspectButton")

-- The left shoulder. The game's "target a friend" takes anyone near and never you, which is no use for
-- healing a group. In a group StandardFriendButton steps through you and your party instead; alone it
-- is the game's own. A click cannot press that button when it is running a macro, so the macro here
-- does the lone case itself.
local FRIEND = "CLICK StandardFriendButton:LeftButton"
local FRIEND_CLICK = "/targetfriend [nogroup]\n/click [group] StandardFriendButton LeftButton"
Standard.FRIEND, Standard.FRIEND_CLICK = FRIEND, FRIEND_CLICK
local GROUP_UNITS = { "player", "party1", "party2", "party3", "party4" } -- in a raid, your own group
-- Run by the game before each press, in a fight too. "at" is who was picked last.
local FRIEND_PRESS = [[
    if not PlayerInGroup() then
        self:SetAttribute("type", "macro")
        return
    end
    self:SetAttribute("type", "target")
    local at = self:GetAttribute("at") or 0
    -- From the top, which is you, if the target was dropped or is not one of the group.
    if not UnitExists("target") or SecureCmdOptionParse("[@target,harm] y")
        or (at ~= 1 and not UnitPlayerOrPetInParty("target")) then
        at = 0
    end
    for step = 1, 5 do
        local i = (at + step - 1) % 5 + 1
        local unit = i == 1 and "player" or "party" .. (i - 1)
        if UnitExists(unit) then
            self:SetAttribute("at", i)
            self:SetAttribute("unit", unit)
            return
        end
    end
]]
local friend -- the button

-- The controller button drawn on each bar button: {atlas pattern, names for buttons 1-12, then the
-- two triggers}. The game's own controller pictures, matching the controller that is plugged in.
local XBOX = { "gamepad-xbox1-%s-normal", { "dpadleft", "dpadup", "dpadright", "dpaddown",
    "buttonx", "buttony", "buttonb", "buttona", "trigger-lb", "trigger-rb", "view", "menu",
    "trigger-lt", "trigger-rt", "dpadall", "stick-r3" } }
local ICONS = {
    Shapes = { "gamepad-ps-%s-normal", { "dpadleft", "dpadup", "dpadright", "dpaddown",
        "buttonsquare", "buttontriangle", "buttoncircle", "buttoncrox", "triggerl1", "triggerr1", "touchpad", "menu",
        "triggerl2", "triggerr2", "dpadall", "stickr3" } },
    Reverse = { "gamepad-switch-128x-%s-normal", { "dpad-left", "dpad-up", "dpad-right", "dpad-down",
        "face-y", "face-x", "face-a", "face-b", "shoulder-l", "shoulder-r", "minus", "plus", "zl", "zr",
        "dpad-all", "stick-r3" } },
}
local MOUSE_ICONS = { BUTTON1 = "left", BUTTON2 = "right", BUTTON4 = "back", BUTTON5 = "forward" }
local MEDIA = "Interface\\AddOns\\Standard\\Media\\mouse-"
-- Raise this when the preset keys change, and they are set again at the next login.
local PRESET = 8
local PING = "TOGGLEPINGLISTENER"                  -- the game's ping, on the right stick's click

-- Key 5 on a live enemy: shoot if there is something to shoot with, otherwise melee. "!" stops a
-- second press from switching the wand off. A hunter has no "Shoot" spell, so /startattack is what
-- runs and the game chooses bow or melee.
local ATTACK_MACRO = "/cast [worn:Wands] !Shoot; [worn:Bows] Shoot Bow; [worn:Crossbows] Shoot Crossbow; "
    .. "[worn:Guns] Shoot Gun; [worn:Thrown] Throw\n/startattack [noworn:Wands]"

-- The spellbook: a button of ours that the bars, menus and macros click. As it comes it presses the
-- game's; StandardTrainer gives it a window of its own instead.
local SPELLBOOK_CLICK = click("StandardSpellbookButton")
local spellbook = CreateFrame("Button", "StandardSpellbookButton", UIParent, "SecureActionButtonTemplate")
spellbook:SetAttribute("type", "click")
spellbook:SetAttribute("clickbutton", SpellbookMicroButton)
spellbook:SetAttribute("useOnKeyDown", false)
spellbook:RegisterForClicks("AnyUp")

-- Buttons that always do the same thing, per bar: the controller's four actions on the main bar
-- (X, Y, B, A), the two targets on the shoulders, and what Select and Start do on their own and with
-- the left trigger.
local function action(command, label, macro, icon, atlas)
    return { command = command, label = label, macro = macro,
        icon = icon and ("Interface\\Icons\\" .. icon), atlas = atlas }
end
local FIXED = {
    {
        [5] = action("INTERACTTARGET", "Attack / Interact", INTERACT_CLICK, "INV_Sword_04"),
        [6] = action("CLICK StandardInspectButton:LeftButton", "Interact, otherwise inspect", INSPECT_CLICK,
            nil, "crosshair_inspect_32"),
        [7] = action("CLICK " .. BACK_BUTTON .. ":LeftButton", "Cancel", press(BACK_BUTTON), nil, "128-redbutton-exit"),
        [8] = action("JUMP", "Jump", press(GAME_BAR .. "8"), nil, "gamepad-ability-icon-jump"),
        -- A shoulder on its own targets, like Tab. The pictures are the controller screen's own.
        [9] = action(FRIEND, "Target a friend (in a group: you, then your party)", FRIEND_CLICK, nil,
            "gamepad-targeting-friendly"),
        [10] = action("TARGETNEARESTENEMY", "Target an enemy", "/targetenemy", nil, "gamepad-targeting-hostile"),
        [11] = action("OPENALLBAGS", "Bags", click("MainMenuBarBackpackButton"), "INV_Misc_Bag_08"),
        [12] = action("CLICK StandardStartButton:LeftButton", "Menus (Start again: Game Menu)",
            click("StandardStartButton"), "INV_Misc_Gear_01"),
    },
    {
        [11] = action("TOGGLEQUESTLOG", "Map and quest log", click("QuestLogMicroButton"), "INV_Misc_Map_01"),
        [12] = action("CLICK StandardFoodButton:LeftButton", "Consumables", click("StandardFoodButton"),
            "INV_Misc_Food_15"),
    },
    {
        [11] = action("TOGGLEPROFESSIONBOOK", "Professions", click("ProfessionMicroButton"),
            "INV_SideTab_Professions_c60"),
        [12] = action("TOGGLESPELLBOOK", "Spellbook", SPELLBOOK_CLICK, "INV_Misc_Book_09"),
    },
    {
        [11] = action("TOGGLETALENTS", "Talents", click("TalentMicroButton"), "Ability_Marksmanship"),
        [12] = action("TOGGLECHARACTER0", "Character", click("CharacterMicroButton"), "INV_Chest_Chain"),
    },
}

FIXED[1][11].counts = true -- it carries a number (see updateCount), which is all that is read on it

-- The buttons of ours that are not menus, for the Standard window (see Actions.lua).
-- art: the picture the game's own controller display uses for that action. A macro cannot carry it
-- (only a file from the icon folder), so the window and our bars draw it over the macro's icon.
local function draggable(title, body, icon, where, about, art)
    return { id = "play-" .. title, title = title, macro = title, body = body, icon = icon, where = where,
        about = about, art = art } -- about: what it does, for the window that puts it on a button
end
Standard.playButtons = {
    draggable("Attack", ATTACK_MACRO, "INV_Sword_04", "5 / X",
        "Attacks your target, shooting if you have a ranged weapon."),
    draggable("Interact", INTERACT_CLICK, "INV_Misc_Gear_02", "5 / X and 6 / Y",
        "Talks to, loots or uses what is in front of you.", { texture = "Interface\\Cursor\\Interact", grey = true }),
    draggable("Inspect", INSPECT_CLICK, "INV_Misc_Spyglass_03", "6 / Y", "Opens your target's menu.",
        { atlas = "crosshair_inspect_32", grey = true }),
    draggable("Cancel", press(BACK_BUTTON), "Spell_ChargeNegative", "7 / B",
        "Closes what is open, stops a cast or drops your target.", { atlas = "128-redbutton-exit" }),
    draggable("Jump", press(GAME_BAR .. "8"), "Ability_Rogue_Sprint", "8 / A", "Jumps.",
        { atlas = "gamepad-ability-icon-jump" }),
    draggable("Target friend", FRIEND_CLICK, "Spell_Holy_Heal", "9 / LB",
        "Targets a friend. In a group: you and your party in turn.", { atlas = "gamepad-targeting-friendly" }),
    draggable("Target enemy", "/targetenemy", "Ability_Hunter_SniperShot", "0 / RB",
        "Targets the next enemy.", { atlas = "gamepad-targeting-hostile" }),
    -- With a tank or friend targeted: takes their target and, with Attack on Assist on, starts on it.
    draggable("Assist", "/assist", "Ability_Warrior_Challange", nil, "Takes your target's target."),
    draggable("Follow", "/follow", 237554, nil, "Follows your target."),
}
-- A picture known by its number rather than its name.
for _, item in ipairs(Standard.playButtons) do
    item.texture = type(item.icon) == "number" and item.icon or nil
end

-- Draws such a picture on texture.
function Standard.DrawArt(texture, art)
    if art.atlas then
        texture:SetAtlas(art.atlas)
    else
        texture:SetTexture(art.texture)
    end
    texture:SetDesaturated(art.grey or false)
end

local function trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The picture for a macro of this name, if it is one of ours above.
local function artFor(name)
    for _, item in ipairs(Standard.playButtons) do
        if item.art and item.macro == name then
            local index = GetMacroIndexByName(name)
            local _, _, body = GetMacroInfo(index)
            return body and trim(body) == trim(item.body) and item.art or nil
        end
    end
end

-- The key or command a bar button works through.
local function commandFor(layer, n)
    local fixed = FIXED[layer][n]
    return fixed and fixed.command or LAYERS[layer].command .. n
end

local db
local built = false
local outlines = {}     -- outlines[layer][n] = our glow around that action button
local covers = {}       -- covers[layer][n] = our picture of a fixed action, over that button
local clicks = {}       -- clicks[layer][n] = the secure button on top of it that takes the mouse
local labels = {}       -- labels[layer][n] = our key label on that button
local tags = {}         -- tags[layer] = the trigger pictures and key name by that bar
local shapes = {}       -- shapes[layer] = what Action Pads draws under that bar's buttons
local mouseWas = {}     -- what the game's frames had before we made them unclickable
local hidden = {}       -- the game bars we are currently hiding
local lastController    -- controller mode as of the last apply()
local gameMenuHome      -- where the game's own Game Menu button was before we moved it
local gameMenuSlot      -- and where we put it
local windowCommands    -- the key binding behind each of our menu macros, by its name

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

-- In controller mode the game shows its own interface, so we stay out of it.
local function controllerInUse()
    return C_InputInterfaceStyle ~= nil
        and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
end

local function barsOn()
    return db ~= nil and db.bars ~= false and not controllerInUse()
end

-- Highlight ----------------------------------------------------------------

local function activeLayer()
    local shift, alt = IsShiftKeyDown(), IsAltKeyDown()
    if shift and alt then
        return 4
    elseif shift then
        return 2
    elseif alt then
        return 3
    end
    return 1
end

local function controllerIcons()
    local device = C_GamePad and C_GamePad.GetActiveDeviceID()
    local state = device and C_GamePad.GetDeviceMappedState(device)
    return ICONS[state and state.labelStyle] or XBOX
end

-- The controller's picture for a button: 1-4 the D-pad, 5-8 the faces, 9 and 10 the shoulders, 11 and 12
-- Select and Start, 13 and 14 the triggers, 15 the whole D-pad, 16 the right stick's click.
function Standard.PadIcon(n)
    local icons = controllerIcons()
    return icons[1]:format(icons[2][n])
end

-- Mouse buttons that press the same thing get a small picture beside the key.
local function updateMouseIcons()
    for layer, list in ipairs(labels) do
        for n, label in pairs(list) do
            local command, found = commandFor(layer, n), nil
            for button, name in pairs(MOUSE_ICONS) do
                for _, mod in ipairs(LAYERS[layer].mods) do
                    if GetBindingAction(mod .. button) == command then
                        found = name
                    end
                end
            end
            label.mouse:SetShown(found ~= nil)
            if found then
                label.mouse:SetTexture(MEDIA .. found)
            end
        end
    end
end

-- The game's own key for a window (C, P, N, L and so on), not counting the keys we bound.
local function windowKey(command)
    for _, key in ipairs({ GetBindingKey(command) }) do
        local ours = key:find("PAD", 1, true)
        for _, info in ipairs(LAYERS) do
            for _, mod in ipairs(info.mods) do
                ours = ours or key == mod .. KEYS[BAR_SIZE - 1] or key == mod .. KEYS[BAR_SIZE]
            end
        end
        if not ours then
            return (key:gsub("ESCAPE", "Esc"):gsub("SHIFT%-", "s-"):gsub("CTRL%-", "c-"):gsub("ALT%-", "a-"))
        end
    end
end
Standard.WindowKey = windowKey

-- Shown in gold on the Start and Select icons.
local function updateWindowKeys()
    for layer, list in ipairs(labels) do
        for n = BAR_SIZE - 1, BAR_SIZE do
            local label, fixed = list[n], FIXED[layer][n]
            if label and fixed then
                label.window:SetText(not fixed.counts and windowKey(fixed.command) or "")
            end
        end
    end
end

-- The same on a slot holding one of our menu macros, in place of the macro's name.
local function showWindowKey(button, label, on)
    if not windowCommands then
        if not Standard.shortcuts then
            return
        end
        windowCommands = {}
        for _, item in ipairs(Standard.shortcuts) do
            windowCommands[item.macro] = item.command
        end
    end
    local text = on and button.action and C_ActionBar.GetActionText(button.action)
    local art = text and artFor(text)
    if art then
        Standard.DrawArt(label.art, art)
    end
    label.art:SetShown(art ~= nil)
    label.edge:SetShown(art ~= nil)
    local command = text and windowCommands[text]
    local key = command and windowKey(command)
    if key or label.keyed then
        label.window:SetText(key or "")
        if button.Name then
            button.Name:SetAlpha(key and 0 or 1)
        end
        label.keyed = key ~= nil
    end
end

-- The game's Game Menu button only answers a mouse that is on it, so a button of ours cannot press it.
-- Instead it sits unseen over the middle of the menus on Start, and the click lands on the real thing.
-- It is made that square's child, so it goes away with the menu.
local function placeGameMenuButton(slot)
    local button = MainMenuMicroButton
    if not button or InCombatLockdown() then
        return
    end
    if not slot then
        if not gameMenuHome then
            return
        end
        local home, was = gameMenuHome, gameMenuSlot
        gameMenuHome, gameMenuSlot = nil, nil
        if button:GetParent() == was then -- not if the game has moved it itself since
            button:SetParent(home.parent)
        end
        if select(2, button:GetPoint(1)) == was then
            button:ClearAllPoints()
            for _, point in ipairs(home.points) do
                button:SetPoint(unpack(point, 1, 5))
            end
        end
        button:SetFrameStrata(home.strata)
        button:SetFrameLevel(home.level)
        button:SetAlpha(1)
        button:EnableMouse(not hidden[MicroMenu])
        return
    end
    if not gameMenuHome then
        gameMenuHome = { parent = button:GetParent(), strata = button:GetFrameStrata(),
            level = button:GetFrameLevel(), points = {} }
        for i = 1, button:GetNumPoints() do
            gameMenuHome.points[i] = { button:GetPoint(i) }
        end
    elseif button:GetParent() == slot then
        return
    end
    gameMenuSlot = slot
    button:SetParent(slot)
    button:ClearAllPoints()
    button:SetAllPoints(slot)
    button:SetFrameStrata("DIALOG")
    button:SetFrameLevel(slot:GetFrameLevel() + 5)
    button:SetAlpha(0)
    button:EnableMouse(true)
end

-- Grid.lua asks for this as the menus on Start open.
function Standard.PlaceGameMenuButton(slot)
    if barsOn() then
        placeGameMenuButton(slot)
    end
end

-- While Edit Mode is open the buttons are back in the game's own places: moving a bar with them
-- rearranged gets errors from the game.
local function editing()
    return EditModeManagerFrame and EditModeManagerFrame:IsShown()
end

local function viewShown()
    return editing() and "all" or Standard.GetView()
end

-- Flat in Active has a screen layout of its own: one row, over the XP bar.
local function layoutKey()
    local kind = Standard.GetKind()
    return kind == "flat" and Standard.GetView() == "active" and "active" or kind
end

-- On the Bags button: the room left in your bags, and nothing else, so that it can be read.
local bagCount

local function updateCount()
    if bagCount then
        bagCount:SetText(C_Container.CalculateTotalNumberOfFreeBagSlots())
    end
end

local function updateOverlay()
    if not built then
        return
    end
    updateCount()
    local on = barsOn()
    local held, view, kind = activeLayer(), viewShown(), Standard.GetKind()
    local active = on and held
    if (active == 1 and Standard.focused) or Standard.swapped then
        active = nil -- the D-pad is in a window, not on a bar
    end
    local icons = controllerIcons()
    for layer, info in ipairs(LAYERS) do
        local bar = _G[info.bar]
        local barShown = bar and bar:IsVisible()
        local here = barShown and (view ~= "active" or layer == held) or false
        local scale = Standard.Clusters.Scale(layer, held, view, kind)
        for n = 1, BAR_SIZE do
            local button = _G[info.button .. n]
            local outline, label, cover = outlines[layer][n], labels[layer][n], covers[layer][n]
            local visible = here and button and button:IsVisible()
            if button and button.Name then -- Action Pads is pictures only
                button.Name:SetAlpha((on and kind == "pads") and 0 or 1)
            end
            if outline then
                outline:SetShown(layer == active and visible or false)
                -- With all four rows up, which is held. A held pad is shown by its size and its trigger.
                outline.glow:SetShown(kind ~= "pads" and view == "all")
                outline.icon:SetAtlas(icons[1]:format(icons[2][n]))
            end
            if label then
                label:SetShown(on and visible or false)
                label:SetScale(scale)
                -- The key and the mouse picture only on the bar in use. The yellow text stays.
                local lit = layer == held and 1 or 0
                label.text:SetAlpha(lit)
                label.mouse:SetAlpha(lit)
                if not FIXED[layer][n] then
                    showWindowKey(button, label, on)
                end
                -- The game's own label is hidden. It still turns red out of range, so ours copies that.
                local hotKey = button.HotKey
                if hotKey then
                    hotKey:SetAlpha(on and 0 or 1)
                    local r, g = hotKey:GetVertexColor()
                    if r > 0.7 and g < 0.3 then
                        label.text:SetTextColor(1, 0.15, 0.15)
                    else
                        label.text:SetTextColor(1, 1, 1)
                    end
                end
            end
            -- A cover is only shown while its key really does that action.
            if cover then
                local usable = on and barShown
                    and GetBindingAction(info.mods[1] .. KEYS[n]) == FIXED[layer][n].command or false
                cover:SetShown(usable and here)
                cover:SetScale(scale)
                if clicks[layer][n] and not InCombatLockdown() then
                    clicks[layer][n]:SetShown(usable) -- protected, so only out of combat
                end
            end
        end
        local shape = shapes[layer]
        if shape then
            shape:SetShown(kind == "pads" and on and here and not editing())
            shape:SetScale(scale)
            local down = { IsShiftKeyDown(), IsAltKeyDown() }
            for i, mark in ipairs(shape.triggers) do
                local mine = layer == 4 or layer == i + 1 -- this cluster is held with that trigger
                mark.icon:SetAtlas(Standard.PadIcon(12 + i))
                mark.icon:SetAlpha(mine and 1 or 0.35)
                mark.glow:SetShown(mine and down[i] and true or false)
            end
        end
        local tag = tags[layer]
        if tag then
            tag:SetShown(on and here and kind ~= "pads" or false) -- a pad has its triggers on it
            tag:SetScale(scale)
            for i, texture in ipairs(tag.icons) do
                texture:SetAtlas(icons[1]:format(icons[2][info.triggers[i]]))
            end
        end
    end
end

-- The controller's picture for a button and, on a row, the glow of the held bar: a frame of our own on
-- top of it. It is not a child of the button, so the bar's layout ignores it. The glow is the one the
-- grid menus use.
local function makeOutline(button, n)
    local outline = CreateFrame("Frame", nil, UIParent)
    outline:SetFrameStrata("MEDIUM")
    outline:SetFrameLevel(610)
    outline:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    outline:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    outline.glow = Standard.Glow(outline)
    if n <= 4 then
        outline.icon = Standard.DPadPicture(outline, 22)
    else
        outline.icon = outline:CreateTexture(nil, "OVERLAY")
        outline.icon:SetSize(18, 18)
    end
    outline:Hide()
    return outline
end

-- Larger on a row than on a pad, where the pad's own shape already says which button is which.
local function sizeBadge(icon, n, kind)
    local row = kind ~= "pads"
    local size = (n <= 4 and (row and 28 or 22)) or (row and 20 or 18)
    icon:SetSize(size, size)
    if icon.back then
        icon.back:SetSize(size * 0.75, size * 0.75) -- the dark disc under a D-pad picture
    end
end

-- Where the controller's picture sits on a button, and the mouse's. Round the shoulders, and between
-- Select and Start, there is room: theirs go outside, leaving the button's own picture clear. A flat
-- row has no room anywhere. On a pad the D-pad has arrows, so 1-4 need no picture.
local function placeBadges(outline, label, n, kind)
    local icon, apart = outline.icon, kind ~= "flat"
    icon:ClearAllPoints()
    if n <= 4 then
        icon:SetShown(kind ~= "pads")
        icon.back:SetShown(kind ~= "pads")
    end
    if apart and (n == 9 or n == 10 or (kind == "pads" and n >= 11)) then
        icon:SetPoint("BOTTOM", outline, "TOP", 0, 1)
    elseif kind == "bars" and n == 11 then
        icon:SetPoint("LEFT", outline, "RIGHT", 2, 0)
    elseif kind == "bars" and n == 12 then
        icon:SetPoint("RIGHT", outline, "LEFT", -2, 0)
    elseif n <= 4 then
        icon:SetPoint("TOPLEFT", outline, "TOPLEFT", -4, 4)
    else
        icon:SetPoint("TOPLEFT", outline, "TOPLEFT", 1, -1)
    end
    if not label then
        return
    end
    label.mouse:ClearAllPoints()
    if apart and n == 9 then
        label.mouse:SetPoint("RIGHT", label, "LEFT", -1, 0)
    elseif apart and n == 10 then
        label.mouse:SetPoint("LEFT", label, "RIGHT", 1, 0)
    else
        label.mouse:SetPoint("TOPRIGHT", label, "TOPRIGHT", -12, -1)
    end
end

-- Default actions -----------------------------------------------------------

local function tooltip(frame, label)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Our own frame on top of the button. It takes the mouse, so a click cannot cast what is under it.
local function makeCover(button, fixed, n)
    local cover = CreateFrame("Frame", nil, UIParent)
    cover:SetFrameStrata("MEDIUM")
    cover:SetFrameLevel(600)
    cover:SetAllPoints(button)
    cover:EnableMouse(true)
    local back = cover:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 1)
    local icon = cover:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    if fixed.atlas then
        icon:SetAtlas(fixed.atlas)
    else
        icon:SetTexture(fixed.icon)
    end
    Standard.Clusters.Frame(cover, n, "OVERLAY", icon, back)
    cover:Hide()
    return cover
end

local function makeClick(button, fixed)
    local secure = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    secure:SetFrameStrata("MEDIUM")
    secure:SetFrameLevel(606)
    secure:SetAllPoints(button)
    secure:SetAttribute("type", "macro")
    secure:SetAttribute("macrotext", fixed.macro)
    secure:SetAttribute("useOnKeyDown", false)
    secure:RegisterForClicks("AnyUp")
    tooltip(secure, fixed.label)
    secure:Hide()
    return secure
end

-- The key alone ("1" to "="): the tag beside the bar says what to hold with it.
local function makeLabel(button, n)
    local label = CreateFrame("Frame", nil, UIParent)
    label:SetFrameStrata("MEDIUM")
    label:SetFrameLevel(605)
    label:SetPoint("TOPLEFT", button, "TOPLEFT")
    label:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT")
    label.art = label:CreateTexture(nil, "BACKGROUND") -- see artFor
    label.art:SetAllPoints()
    label.art:Hide()
    label.edge = Standard.Clusters.Frame(label, n, "BORDER", label.art)
    label.edge:Hide()
    label.text = label:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    label.text:SetPoint("TOPRIGHT", -3, -4)
    label.text:SetText(KEYS[n])
    label.mouse = label:CreateTexture(nil, "OVERLAY")
    label.mouse:SetSize(19, 19)
    label.mouse:Hide()
    label.window = label:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    label.window:SetPoint("BOTTOM", 0, 3)
    label.window:SetTextColor(1, 0.82, 0)
    label:Hide()
    return label
end

-- The trigger pictures and the key's name, on a row. anchors: the bar's first button, its eighth and
-- its last.
local function makeTag(info, anchors)
    local tag = CreateFrame("Frame", nil, UIParent)
    tag:SetFrameStrata("MEDIUM")
    tag:SetFrameLevel(605)
    tag.first, tag.eighth, tag.last = unpack(anchors)
    tag.word = tag:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tag.word:SetText(info.tag)
    tag.icons = {}
    for i = 1, #info.triggers do
        tag.icons[i] = tag:CreateTexture(nil, "ARTWORK")
    end
    tag:Hide()
    return tag
end

-- On a row, at its outer end, the word on top: the end of an Action Bar is its eighth button, of a flat
-- one its twelfth.
local function placeTag(tag, info, kind)
    local count = #info.triggers
    local size = (count == 1 and 24) or 15
    tag:ClearAllPoints()
    tag.word:ClearAllPoints()
    tag:SetSize(26, 44)
    if info.left then
        tag:SetPoint("RIGHT", tag.first, "LEFT", -2, 0)
        tag.word:SetPoint("TOPRIGHT", 0, 0)
    else
        tag:SetPoint("LEFT", kind == "bars" and tag.eighth or tag.last, "RIGHT", 2, 0)
        tag.word:SetPoint("TOPLEFT", 0, 0) -- a long word grows away from the bar
    end
    for i, icon in ipairs(tag.icons) do
        icon:ClearAllPoints()
        icon:SetSize(size, size)
        icon:SetPoint("BOTTOM", 0, (count - i) * size)
    end
end

-- Keys 5 and 6 --------------------------------------------------------------

-- What they do depends on what is in front of you:
--   5: out of combat interact first and attack second; in combat attack first, interact otherwise.
--   6: interact if there is something to interact with, otherwise inspect.
-- Addons cannot change keys in combat, but a secure snippet can. It only sees units, so out of
-- combat we look ourselves, which also finds objects.
local function liveEnemy(unit)
    return UnitExists(unit) and UnitCanAttack("player", unit) and not UnitIsDead(unit)
end

local function somethingToUse()
    return UnitGUID("softinteract") ~= nil and not liveEnemy("softinteract")
end

-- base: the key's normal binding. other: what it becomes when wanted() or the combat condition says.
local SWITCHES = {
    { keys = { "5", PAD[5] }, base = FIXED[1][5].command, other = "CLICK StandardAttackButton:LeftButton",
      button = 5, baseMacro = INTERACT_CLICK, otherMacro = ATTACK_MACRO,
      combat = "[combat,harm,nodead][combat,@softenemy,harm,nodead] other; [combat] base; calm",
      wanted = function()
          return not somethingToUse() and (liveEnemy("target") or liveEnemy("softenemy"))
      end },
    { keys = { "6", PAD[6] }, base = FIXED[1][6].command, other = "INTERACTTARGET",
      button = 6, baseMacro = INSPECT_CLICK, otherMacro = INTERACT_CLICK,
      combat = "[combat,@softinteract,exists,noharm][combat,@softinteract,dead] other; [combat] base; calm",
      wanted = somethingToUse },
}

local function buildSwitches()
    local attack = CreateFrame("Button", "StandardAttackButton", UIParent, "SecureActionButtonTemplate")
    attack:SetAttribute("type", "macro")
    attack:SetAttribute("macrotext", ATTACK_MACRO)
    attack:SetAttribute("useOnKeyDown", false)
    attack:RegisterForClicks("AnyUp")

    for _, switch in ipairs(SWITCHES) do
        switch.frame = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        -- "calm" (out of combat) does nothing here: refreshSwitches decides then.
        local set = {}
        for _, key in ipairs(switch.keys) do
            set[#set + 1] = ('self:SetBinding(true, "%s", "%s")'):format(key, switch.other)
        end
        switch.click = clicks[1][switch.button]
        if switch.click then
            SecureHandlerSetFrameRef(switch.frame, "click", switch.click)
        end
        switch.frame:SetAttribute("text-base", switch.baseMacro)
        switch.frame:SetAttribute("text-other", switch.otherMacro)
        switch.frame:SetAttribute("_onstate-use", ([[
            if newstate == "other" then
                self:ClearBindings()
                %s
            elseif newstate == "base" then
                self:ClearBindings()
            else
                return
            end
            local click = self:GetFrameRef("click")
            if click then
                click:SetAttribute("macrotext", self:GetAttribute("text-" .. newstate))
            end
        ]]):format(table.concat(set, "\n")))
    end
end

local function refreshSwitches()
    if not built or InCombatLockdown() then
        return
    end
    for _, switch in ipairs(SWITCHES) do
        -- Only while the key is still what the preset made it.
        local key = switch.keys[1]
        local on = GetBindingAction(key) == switch.base
        if on ~= (switch.on or false) then
            switch.on = on
            UnregisterStateDriver(switch.frame, "use")
            ClearOverrideBindings(switch.frame)
            if on then
                switch.frame:SetAttribute("state-use", nil)
                RegisterStateDriver(switch.frame, "use", switch.combat)
            end
        end
        if on then
            local taken = Standard.taken and Standard.taken[key] -- a window has the key just now
            if taken then
                ClearOverrideBindings(switch.frame)
            end
            local want = not taken and switch.wanted() and true or false
            if want ~= (GetBindingAction(key, true) == switch.other) then
                if want then
                    for _, each in ipairs(switch.keys) do
                        SetOverrideBinding(switch.frame, true, each, switch.other)
                    end
                else
                    ClearOverrideBindings(switch.frame)
                end
            end
            if switch.click then
                switch.click:SetAttribute("macrotext", want and switch.otherMacro or switch.baseMacro)
            end
        end
    end
end

Standard.RefreshSwitches = refreshSwitches

-- Menu bar ------------------------------------------------------------------

local function eachFrame(frame, fn)
    if frame:IsForbidden() then
        return
    end
    fn(frame)
    for _, child in ipairs({ frame:GetChildren() }) do
        eachFrame(child, fn)
    end
end

local function setGameBar(bar, visible)
    -- Only ever restore what we hid ourselves; the game may be hiding a bar for its own reasons.
    if not bar or (visible and not hidden[bar]) then
        return
    end
    hidden[bar] = not visible or nil
    bar:SetAlpha(visible and 1 or 0)
    eachFrame(bar, function(frame)
        if InCombatLockdown() and frame:IsProtected() then
            return
        end
        if not visible then
            if mouseWas[frame] == nil then
                mouseWas[frame] = frame:IsMouseEnabled()
            end
            frame:EnableMouse(false)
        elseif mouseWas[frame] ~= nil then
            frame:EnableMouse(mouseWas[frame])
            mouseWas[frame] = nil
        end
    end)
end

-- Bar 1 has a frame and dividers of its own behind it, which the others have not. Made see-through, so
-- that all four look alike. The game makes new dividers as buttons come and go, so this is repeated.
local function barArt(shown)
    local alpha = shown and 1 or 0
    if MainActionBar.BorderArt then
        MainActionBar.BorderArt:SetAlpha(alpha)
    end
    if MainActionBar.ActionBarPageNumber then
        MainActionBar.ActionBarPageNumber:SetAlpha(alpha)
    end
    for _, name in ipairs({ "HorizontalDividersPool", "VerticalDividersPool" }) do
        local pool = MainActionBar[name]
        if pool then
            for divider in pool:EnumerateActive() do
                divider:SetAlpha(alpha)
            end
        end
    end
end

local function buildFriend()
    friend = CreateFrame("Button", "StandardFriendButton", UIParent, "SecureActionButtonTemplate")
    friend:SetAttribute("type", "macro")
    friend:SetAttribute("macrotext", "/targetfriend")
    friend:SetAttribute("useOnKeyDown", false)
    friend:RegisterForClicks("AnyUp")
    local header = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    SecureHandlerWrapScript(friend, "OnClick", header, FRIEND_PRESS)
end

-- Out of a fight the next press goes on from whoever is targeted, however they were picked.
local function followTarget()
    if friend and not InCombatLockdown() then
        local at = 0
        for i, unit in ipairs(GROUP_UNITS) do
            if UnitIsUnit("target", unit) then
                at = i
            end
        end
        friend:SetAttribute("at", at)
    end
end

-- Picking up a spell makes the game raise that bar over everything, so that it can be dropped on. What
-- we draw on its buttons goes up and down with it, or the fixed actions would vanish meanwhile.
local function raiseWith(bar, layer)
    if bar and bar.UpdateFrameStrata then
        hooksecurefunc(bar, "UpdateFrameStrata", function(self)
            local strata = self:GetFrameStrata()
            for _, ours in ipairs({ covers[layer], labels[layer], outlines[layer] }) do
                for _, frame in pairs(ours) do
                    frame:SetFrameStrata(strata)
                end
            end
        end)
    end
end

local function build()
    for layer, info in ipairs(LAYERS) do
        outlines[layer], labels[layer], covers[layer], clicks[layer] = {}, {}, {}, {}
        for n = 1, BAR_SIZE do
            local button = _G[info.button .. n]
            if button then
                outlines[layer][n] = makeOutline(button, n)
                labels[layer][n] = makeLabel(button, n)
                if FIXED[layer][n] then
                    covers[layer][n] = makeCover(button, FIXED[layer][n], n)
                    if FIXED[layer][n].counts then
                        bagCount = covers[layer][n]:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                        bagCount:SetPoint("BOTTOMRIGHT", -4, 4)
                    end
                    if FIXED[layer][n].macro then
                        clicks[layer][n] = makeClick(button, FIXED[layer][n])
                    end
                end
            end
        end
        raiseWith(_G[info.bar], layer)
        if info.triggers then
            tags[layer] = makeTag(info, { _G[info.button .. 1], _G[info.button .. 8],
                _G[info.button .. BAR_SIZE] })
        end
    end
    -- Inspect: opens the target's menu. Only a secure button may do that without tainting the menu.
    local inspect = CreateFrame("Button", "StandardInspectButton", UIParent, "SecureActionButtonTemplate")
    inspect:SetAttribute("type", "togglemenu")
    inspect:SetAttribute("unit", "target")
    inspect:SetAttribute("useOnKeyDown", false)
    inspect:RegisterForClicks("AnyUp")

    -- Your own menu: loot method and threshold as party leader, and target icons.
    local own = CreateFrame("Button", "StandardSelfButton", UIParent, "SecureActionButtonTemplate")
    own:SetAttribute("type", "togglemenu")
    own:SetAttribute("unit", "player")
    own:SetAttribute("useOnKeyDown", false)
    own:RegisterForClicks("AnyUp")
    -- Never seen, but the game places a button's menu by where the button is, so it has to be somewhere.
    for _, button in ipairs({ inspect, own }) do
        button:SetSize(1, 1)
        button:SetPoint("CENTER", UIParent, "CENTER")
        button:EnableMouse(false)
    end

    buildFriend()
    buildSwitches()
    Standard.Clusters.Build(LAYERS)
    for layer in ipairs(LAYERS) do
        for n, catcher in pairs(clicks[layer]) do
            Standard.Clusters.SetClick(layer, n, catcher)
        end
        shapes[layer] = Standard.Clusters.Shapes(layer)
    end
    -- With a menu open, clicking Cancel closes it.
    if clicks[1][7] then
        Standard.CloseMenusWith(clicks[1][7])
    end
    Standard.cancel = { command = FIXED[1][7].command, click = clicks[1][7] } -- for Focus.lua
    built = true
    -- The group finder is loaded by the game only when first opened; its key needs it loaded.
    C_AddOns.LoadAddOn("Blizzard_GroupFinder_VanillaStyle")
end

local function apply()
    if not db or InCombatLockdown() then
        return -- PLAYER_REGEN_ENABLED applies it
    end
    if not built then
        build()
    end
    lastController = controllerInUse()
    local on = barsOn()
    placeGameMenuButton(nil)
    setGameBar(MicroMenu, not on)
    setGameBar(BagsBar, not on) -- the bags are on Select, with their counts
    barArt(not on)
    local kind = Standard.GetKind()
    Standard.Clusters.Apply(on and not editing(), viewShown(), kind)
    for layer in ipairs(LAYERS) do
        for n, outline in pairs(outlines[layer]) do
            sizeBadge(outline.icon, n, kind)
            placeBadges(outline, labels[layer][n], n, kind)
        end
    end
    for layer, tag in pairs(tags) do
        placeTag(tag, LAYERS[layer], kind)
    end
    updateMouseIcons()
    updateWindowKeys()
    refreshSwitches()
    updateOverlay()
end

Standard.RefreshBars = updateOverlay

-- For Actions.lua: putting an action on a button ---------------------------------

-- The bar button a press is for, to put an action on (Actions.lua). layer: 1 nothing held, 2 the
-- left trigger, 3 the right, 4 both. key: what was pressed, a controller button or a keyboard key.
-- Gives the button and its name, or nil and why not. Nothing at all for a key that is not a button's.
function Standard.BindTarget(layer, key)
    local n
    for i = 1, BAR_SIZE do
        if PAD[i] == key or KEYS[i] == key or MOUSE[i] == key then
            n = i
        end
    end
    if not n then
        return
    end
    local info = LAYERS[layer]
    local label = Standard.BindName(layer, n)
    local fixed = FIXED[layer][n]
    if fixed and GetBindingAction(info.mods[1] .. KEYS[n]) == fixed.command then
        return nil, label .. " is " .. fixed.label .. ". Pick another."
    end
    return _G[info.button .. n], label
end

local HELD_NAMES = { "", "LT + ", "RT + ", "LT + RT + " }
local BUTTON_NAMES = { "D-pad left", "D-pad up", "D-pad right", "D-pad down", "X", "Y", "B", "A",
    "LB", "RB", "Select", "Start" }
function Standard.BindName(layer, n)
    return HELD_NAMES[layer] .. BUTTON_NAMES[n]
end

-- The trigger pictures (numbers for PadIcon) of the first bar with a slot that has(slot) accepts: none
-- for the bar with nothing held, and none if it is on no bar.
function Standard.TriggersFor(has)
    for _, info in ipairs(LAYERS) do
        for n = 1, BAR_SIZE do
            local button = _G[info.button .. n]
            if button and button.action and has(button.action) then
                return info.triggers or {}
            end
        end
    end
    return {}
end

-- The buttons that take an action: the four bars', less those we have put a fixed action over.
function Standard.SlotButtons()
    local list = {}
    for layer, info in ipairs(LAYERS) do
        for n = 1, BAR_SIZE do
            local button = _G[info.button .. n]
            local cover = covers[layer] and covers[layer][n]
            if button and button:IsVisible() and button:GetAlpha() > 0 and not (cover and cover:IsShown()) then
                list[#list + 1] = button
            end
        end
    end
    return list
end

-- Key bindings --------------------------------------------------------------

local function presetKeys()
    local list = {}
    for layer, info in ipairs(LAYERS) do
        for n = 1, BAR_SIZE do
            local command = commandFor(layer, n)
            for _, mod in ipairs(info.mods) do
                list[#list + 1] = { mod .. KEYS[n], command }
                if MOUSE[n] then
                    list[#list + 1] = { mod .. MOUSE[n], command }
                end
            end
            list[#list + 1] = { PAD_MODS[layer] .. PAD[n], command }
        end
    end
    list[#list + 1] = { "PADRSTICK", PING }
    for _, mod in ipairs(PAD_MODS) do -- pressing the left stick in runs on, trigger held or not
        list[#list + 1] = { mod .. "PADLSTICK", "TOGGLEAUTORUN" }
    end
    return list
end

Standard.BarsOn = barsOn

-- The action bar buttons themselves. Only these have their old keys cleared: jump, cancel and
-- interact and the windows keep theirs (Space, Escape, F, C, M and so on).
local function barCommands()
    local list = {}
    for _, info in ipairs(LAYERS) do
        for n = 1, BAR_SIZE do
            list[#list + 1] = info.command .. n
        end
    end
    return list
end

local function bindingOwner()
    if GetCurrentBindingSet() == 2 then
        return (UnitName("player"))
    end
    return "account"
end

-- Game settings the keys rely on: the interact key, action targeting (picks a nearby enemy for you)
-- and auto attack / auto shot (swaps between melee and ranged). The rest make the controller a
-- second keyboard: the game's separate controller screen off, left trigger Shift, right trigger Alt.
local function gameSettings()
    return {
        { save = "interact", cvar = "softTargetInteract", value = Enum.SoftTargetEnableFlags.Any, keep = true },
        { save = "actionTargeting", cvar = "softTargetEnemy", value = Enum.SoftTargetEnableFlags.Any },
        { save = "autoRanged", cvar = "autoRangedCombat", value = 1, keep = true },
        { save = "targetOfTarget", cvar = "showTargetOfTarget", value = 1, keep = true },
        { save = "assist", cvar = "assistAttack", value = 1, keep = true },
        { save = "padScreen", cvar = "InputDeviceInterfaceStyle", value = Enum.InputDeviceInterfaceType.Mkb },
        { save = "padOn", cvar = "GamePadEnable", value = 1 },
        { save = "padShift", cvar = "GamePadEmulateShift", value = "PADLTRIGGER" },
        { save = "padCtrl", cvar = "GamePadEmulateCtrl", value = "none" },
        { save = "padAlt", cvar = "GamePadEmulateAlt", value = "PADRTRIGGER" },
        { save = "padEsc", cvar = "GamePadEmulateEsc", value = "none" },
        -- The game's right-stick cursor takes the right trigger as its left click, so the trigger
        -- stops being Alt whenever a window brings the cursor up. The D-pad works windows instead.
        { save = "padCursor", cvar = "GamePadCursorAutoEnable", value = 0 },
        { save = "padLeftClick", cvar = "GamePadCursorLeftClick", value = "none" },
        { save = "padRightClick", cvar = "GamePadCursorRightClick", value = "none" },
    }
end

-- Keys the preset used before and does not now go back to what they were.
local function release(list, backup)
    local claimed, ours, bar = {}, {}, {}
    for _, command in ipairs(barCommands()) do
        ours[command], bar[command] = true, true
    end
    for _, bind in ipairs(list) do
        claimed[bind[1]], ours[bind[2]] = true, true
    end
    for key, command in pairs(backup.keys) do
        local now = GetBindingAction(key)
        if not claimed[key] and (now == "" or ours[now]) and not bar[command] then
            if command ~= "" then
                SetBinding(key, command)
            else
                SetBinding(key)
            end
        end
    end
    -- The pet bar has its usual keys.
    for n = 1, 10 do
        local key = "CTRL-" .. KEYS[n]
        local now = GetBindingAction(key)
        if now == "" or ours[now] then
            if backup.keys[key] == nil then
                backup.keys[key] = now -- so undoing takes it off again
            end
            SetBinding(key, "BONUSACTIONBUTTON" .. n)
        end
    end
end

-- automatic: at login, without being asked. A reload is then only suggested, never forced.
local function setKeys(automatic)
    local list = presetKeys()
    local owner = bindingOwner()
    db.keyBackup = db.keyBackup or {}
    -- A key is recorded the first time only, so running this twice does not lose your own keys.
    -- Keys the preset did not cover last time are still added.
    local backup = db.keyBackup[owner]
    if not backup then
        backup = { keys = {}, selfCast = GetModifiedClick("SELFCAST") }
        db.keyBackup[owner] = backup
    end
    local function remember(key, command)
        if backup.keys[key] == nil then
            backup.keys[key] = command
        end
    end
    for _, bind in ipairs(list) do
        remember(bind[1], GetBindingAction(bind[1]) or "")
    end
    local commands = barCommands()
    for _, command in ipairs(commands) do
        for _, old in ipairs({ GetBindingKey(command) }) do
            remember(old, command)
        end
    end
    -- Clear what these buttons were on, so their labels show the new keys.
    for _, command in ipairs(commands) do
        for _, old in ipairs({ GetBindingKey(command) }) do
            SetBinding(old)
        end
    end
    for _, bind in ipairs(list) do
        SetBinding(bind[1], bind[2])
    end
    release(list, backup)
    local reload = false
    for _, setting in ipairs(gameSettings()) do
        local old = GetCVar(setting.cvar)
        if old ~= nil then
            if backup[setting.save] == nil then
                backup[setting.save] = old
            end
            SetCVar(setting.cvar, setting.value)
            -- Leaving the controller screen rebuilds the interface; reload so it starts clean.
            if setting.save == "padScreen" and old ~= tostring(setting.value) then
                reload = true
            end
        end
    end
    -- With Alt as the self-cast key, every Alt ability would be cast on yourself.
    SetModifiedClick("SELFCAST", "NONE")
    SaveBindings(GetCurrentBindingSet())
    db.keysVersion = db.keysVersion or {}
    db.keysVersion[owner] = PRESET
    if db.keysOff then
        db.keysOff[owner] = nil
    end
    say("Keys and controller set up. /std keys undo puts your old ones back.")
    if reload then
        if automatic then
            say("Type /reload once to finish.")
        else
            ReloadUI()
        end
    end
end

local function undoKeys()
    local owner = bindingOwner()
    local backup = db.keyBackup and db.keyBackup[owner]
    if not backup then
        say("No saved keys to put back.")
        return
    end
    for key, command in pairs(backup.keys) do
        if command ~= "" then
            SetBinding(key, command)
        else
            SetBinding(key)
        end
    end
    SetModifiedClick("SELFCAST", backup.selfCast or "ALT")
    for _, setting in ipairs(gameSettings()) do
        if backup[setting.save] then
            SetCVar(setting.cvar, backup[setting.save])
        end
    end
    SaveBindings(GetCurrentBindingSet())
    db.keyBackup[owner] = nil
    db.keysOff = db.keysOff or {}
    db.keysOff[owner] = true -- so the next login does not set them again
    say("Your old keys and settings are back.")
end

-- The screen layout ---------------------------------------------------------

-- Bars 2 to 4 are off for a new character. The game shows them after the next reload.
local function turnBarsOn()
    local toggles = { GetActionBarToggles() }
    if toggles[1] and toggles[2] and toggles[3] then
        return
    end
    toggles[1], toggles[2], toggles[3] = true, true, true
    SetActionBarToggles(unpack(toggles, 1, 7))
    say("Bars 2 to 4 are turned on. Type /reload once to see them.")
end

-- Setup ---------------------------------------------------------------------

-- The settings marked keep are looked at each time and set if they are off, since a new computer or
-- the server's copy of your settings can undo them. Not once your own have been put back, nor while
-- Standard has stood aside for the game's controller interface, which has settings of its own.
local function keepSettings()
    if not barsOn() or InCombatLockdown() then
        return
    end
    local owner = bindingOwner()
    if db.keysOff and db.keysOff[owner] then
        return
    end
    local backup = db.keyBackup and db.keyBackup[owner]
    for _, setting in ipairs(gameSettings()) do
        local old = setting.keep and GetCVar(setting.cvar)
        if old and old ~= tostring(setting.value) then
            if backup and backup[setting.save] == nil then
                backup[setting.save] = old
            end
            SetCVar(setting.cvar, setting.value)
        end
    end
end

-- Keys, controller, settings and where the bars go are all set without asking.
local function setup()
    if not built or InCombatLockdown() or not barsOn() then
        return
    end
    local owner = bindingOwner()
    local done = db.keysVersion and db.keysVersion[owner] == PRESET
    if not done and not (db.keysOff and db.keysOff[owner]) then
        setKeys(true)
        updateMouseIcons()
        updateWindowKeys()
    end
    -- Once per character for each version of the layout. Never before the game has read your layouts:
    -- saving writes all of them, so saving too early would lose yours.
    -- Also when another of our layouts is wanted: Pads, Bars, Flat or Flat in Active.
    local who, kind = UnitName("player"), layoutKey()
    db.arranged = db.arranged or {}
    local editor = EditModeManagerFrame
    local wanted = Standard.LAYOUT_VERSIONS[kind] .. " " .. Standard.LAYOUT_NAMES[kind]
    if db.arranged[who] ~= wanted and editor and editor.layoutInfo and not editor:IsShown() then
        db.arranged[who] = wanted -- before: changing the layout brings us back here
        turnBarsOn()
        Standard.UseLayout(kind)
    end
end

-- Commands ------------------------------------------------------------------

Standard.commands.keys = function(arg)
    if not db then
        return
    end
    if InCombatLockdown() then
        say("Leave combat first.")
    elseif arg == "undo" then
        undoKeys()
    elseif arg == "" then
        setKeys()
    else
        say("/std keys  or  /std keys undo")
    end
    updateMouseIcons()
    updateWindowKeys()
    refreshSwitches()
    updateOverlay() -- the covers on buttons 5-8 follow the keys
end

Standard.commands.bars = function(arg)
    if not db then
        return
    end
    if arg == "on" or arg == "off" then
        db.bars = arg == "on"
        apply()
        say("Bar changes " .. arg .. (InCombatLockdown() and ", after combat." or "."))
    elseif arg == "" then
        Standard.SetKind("bars")
        say("Action Bars" .. (InCombatLockdown() and ", after combat." or "."))
    else
        say("/std bars  (Action Bars)  or  /std bars on | off")
    end
end

Standard.commands.layout = function()
    if InCombatLockdown() then
        say("Leave combat first.")
    elseif db then
        turnBarsOn()
        Standard.UseLayout(layoutKey(), true) -- asked for: ours, as it was first
    end
end

-- All or Active, Pads or Bars was chosen. In a fight it follows when the fight ends.
function Standard.ViewChanged()
    apply()
    setup() -- the screen layout that goes with it
end

-- Events --------------------------------------------------------------------

local elapsedSince = 0
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("MODIFIER_STATE_CHANGED")
frame:RegisterEvent("UPDATE_BINDINGS")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
frame:SetScript("OnEvent", function(_, event)
    if event == "MODIFIER_STATE_CHANGED" then
        updateOverlay()
        return
    elseif event == "UPDATE_BINDINGS" then
        updateMouseIcons()
        updateWindowKeys()
        refreshSwitches()
        return
    elseif event == "PLAYER_TARGET_CHANGED" then
        followTarget()
        refreshSwitches()
        return
    end
    if event == "PLAYER_LOGIN" then
        if EditModeManagerFrame and EditModeManagerFrame.HookScript then
            EditModeManagerFrame:HookScript("OnShow", apply)
            EditModeManagerFrame:HookScript("OnHide", apply)
        end
        db = StandardDB -- Core.lua has set it up by now
    end
    apply()
    if event ~= "PLAYER_LOGIN" then
        setup()
    end
    if event == "PLAYER_ENTERING_WORLD" then
        keepSettings()
    end
end)
-- Bars can be shown or hidden without any key being pressed, so look again a few times a second.
frame:SetScript("OnUpdate", function(_, elapsed)
    elapsedSince = elapsedSince + elapsed
    if elapsedSince >= 0.2 then
        elapsedSince = 0
        if built and controllerInUse() ~= lastController then
            apply() -- does nothing in combat, and is tried again on the next tick
        end
        refreshSwitches()
        updateOverlay()
        if built and barsOn() then
            barArt(false)
        end
    end
end)
