-- Standard: getting our buttons onto the action bars.
--   * Each one is a macro, so it goes on any action bar slot like a spell, and the keyboard and the
--     controller work it the same way.
--   * A window (the button on the minimap, or /std actions): the settings, then the consumables, the
--     controller's actions and Bomb, then the game's menus and bags, then this class's menus. Its
--     squares are the same grid as the menus (Window.lua). A menu with single buttons of its own is a
--     row: the menu, then the buttons on a tray.
--   * Once per character each one with a starting slot is put there (class actions, on the shoulders
--     with a trigger; a single spell once it is learned). After that it is yours to move.
--   * The consumables also come one to a button: a macro naming the best in the bags, so the bar
--     shows that item's picture, cooldown and count. It is rewritten when the best one changes.

local Standard = _G.Standard

local ACCOUNT_MACROS = 120
local ALL_MACROS = 138 -- the account's 120, then the character's 18
-- Where something pushed off a slot may go, and what to call the place.
local ROOM = {
    { button = "MultiBarBottomLeftButton", last = 8, held = "Shift+" }, -- 9 and 10 are the shoulders'
    { button = "MultiBarBottomRightButton", last = 8, held = "Alt+" },
    { button = "MultiBarRightButton", last = 8, held = "Shift+Alt+" },
    { button = "ActionButton", last = 4, held = "" },
}
local TABS = {
    { title = "Settings", icon = "INV_Misc_Gear_01" },
    { title = "Standard", icon = "INV_Sword_04" },
    { title = "Menu", icon = "INV_Misc_Book_09" },
    { title = "Class", icon = "INV_Misc_Book_11" }, -- only if this class has any
}
local SIZE_STEP = 0.1
-- Tabs other addons of ours add to the window: title, icon, build(sheet) once, lines of room.
local added = {}
function Standard.AddTab(about)
    added[#added + 1] = about
end
local COLUMNS = 6 -- at least: the Consumables menu and its five single buttons make one row
local MENU_CLICK = "/click StandardFoodButton"
local QUESTION = "INV_Misc_QuestionMark" -- the game then shows the picture of what the macro names
local LAYOUT = 2 -- raised when what starts on the shoulders changes

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

local function trim(text)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- A menu of ours is clicked by name.
local function ourMenus()
    for _, menu in ipairs(Standard.menus) do
        menu.id, menu.body = menu.name, "/click " .. menu.name
    end
    return Standard.menus
end

local function macroFor(item)
    local body = trim(item.body)
    for i = 1, ALL_MACROS do
        local _, _, found = GetMacroInfo(i)
        if found and trim(found) == body then
            return i
        end
    end
end

-- A single consumable's macro, whichever item it names now.
local function useMacro(item)
    for i = 1, ALL_MACROS do
        local name, _, body = GetMacroInfo(i)
        if name == item.macro and body and body:find("^#showtooltip") then
            return i
        end
    end
end

-- What that macro says for the best item, and its picture. A bandage goes on a friendly target,
-- else on you.
local function useBody(item, id)
    if not id then
        return "#showtooltip", item.icon
    end
    local on = item.use == "bandages" and "[@target,help,nodead][@player] " or ""
    local weapon = item.hand and "\n/use " .. item.hand or "" -- a poison goes on a weapon
    return ("#showtooltip item:%d\n/use %sitem:%d%s"):format(id, on, id, weapon), QUESTION
end

-- What a macro made by an earlier version should be now: its name and body, or nothing.
local function successor(name, body)
    if body == "/click StandardUseButton" or (body == MENU_CLICK and name == "Food") then
        return "Consumables", MENU_CLICK -- the food and consumables menus became one
    elseif body == "/click StandardTotemButton" then
        return "Earth totems", "/click StandardEarthButton" -- each element has its own shoulder now
    elseif body == "/click StandardBuffButton" and name == "Shaman buffs" then
        return "Weapon buffs", body
    elseif body == "/click StandardPoisonButton" then
        return "MH Poisons", "/click StandardMHPoisonButton" -- each hand has its own shoulder now
    end
end

local function retire()
    for i = 1, ALL_MACROS do
        local name, _, body = GetMacroInfo(i)
        local newName, newBody = successor(name, body and trim(body))
        if newName then
            EditMacro(i, newName, nil, newBody)
            return retire() -- macros are kept in name order, so look again
        end
    end
end

-- With none of a kind left, the macro keeps naming the last one, which the bar greys out.
local function updateUses()
    if InCombatLockdown() then
        return -- macros cannot change in a fight
    end
    retire()
    local best = Standard.BestItems()
    local items = { Standard.bomb }
    for _, list in ipairs({ Standard.consumables, Standard.poisons }) do
        for _, item in ipairs(list) do
            items[#items + 1] = item
        end
    end
    for _, item in ipairs(items) do
        local index, id = useMacro(item), best[item.use]
        if index and id then
            local body, icon = useBody(item, id)
            local _, _, old = GetMacroInfo(index)
            if trim(old) ~= body then
                EditMacro(index, item.macro, icon, body)
            end
        end
    end
end

-- The item's macro, made if it is not there. Nil in combat or with no room for one.
local function ensureMacro(item)
    local find = item.use and useMacro or macroFor
    local index = find(item)
    if index or InCombatLockdown() or GetNumMacros() >= ACCOUNT_MACROS then
        return index
    end
    local body, icon = item.body, item.icon
    if item.use then
        body, icon = useBody(item, Standard.BestItems()[item.use])
    end
    CreateMacro(item.macro, icon, body, false)
    return find(item)
end

local function actionSlot(name)
    local button = _G[name]
    return button and button.action
end

local function freeSlot()
    for _, bar in ipairs(ROOM) do
        for n = 1, bar.last do
            local slot = actionSlot(bar.button .. n)
            if slot and not C_ActionBar.HasAction(slot) then
                return slot, bar.held .. n
            end
        end
    end
end

-- The one of our buttons for a game menu that this macro is, if any. Those are on Start as well, so
-- one in the way can come off the bar instead of crowding another.
local function shortcutIn(index)
    local _, _, body = GetMacroInfo(index)
    for _, item in ipairs(Standard.shortcuts) do
        if body and trim(body) == item.body then
            return item
        end
    end
end

-- Whether a macro is one an earlier layout put on a shoulder: a class menu, or one of the game's
-- menus that had a starting slot.
local function startedThere(body)
    local name = body:match("^/click (Standard%a+)$")
    if name then
        return name ~= "StandardFoodButton" and name ~= "StandardStartButton"
    end
    for _, item in ipairs(Standard.shortcuts) do
        if item.wasOnShoulder and body == item.body then
            return true
        end
    end
    return false
end

-- Takes those off the shoulders, so that today's layout can go on. Anything else stays. True if
-- something came off.
local function clearShoulders()
    local cleared = false
    for _, spot in ipairs(Standard.SPOTS) do
        local slot = actionSlot(spot[1])
        if slot and C_ActionBar.HasAction(slot) then
            PickupAction(slot)
            local kind, id = GetCursorInfo()
            local body = kind == "macro" and select(3, GetMacroInfo(id))
            if body and startedThere(trim(body)) then
                ClearCursor()
                cleared = true
            else
                PlaceAction(slot)
            end
        end
    end
    return cleared
end

-- What the cursor holds, told apart: a spell by its ID, anything else by its number.
local function carried()
    local kind, a, _, spell = GetCursorInfo()
    spell = kind == "spell" and spell or nil
    return kind and kind .. ":" .. tostring(spell or a)
end

-- Puts the item on a slot, and finds room for what was there. where: the slot's name. Gives what
-- to say about it, or nothing if it could not be done now.
local function putOn(item, slot, where)
    if item.pickup then
        item.pickup() -- something of the game's: a spell from the book, an item, a macro
    elseif item.spell then
        C_Spell.PickupSpell(item.spell)
    else
        local index = ensureMacro(item)
        if not index then
            return
        end
        if C_ActionBar.GetActionText(slot) == item.macro then
            return item.title .. " is on " .. where .. "."
        end
        PickupMacro(index)
    end
    local held = carried()
    PlaceAction(slot) -- what was there, if anything, is now on the cursor
    local now = carried()
    if now and now == held and not C_ActionBar.HasAction(slot) then
        ClearCursor() -- it did not go on
        return
    end
    local note = ""
    if now and now ~= held then
        local kind, id = GetCursorInfo()
        local shortcut = kind == "macro" and shortcutIn(id)
        local free, other
        if not shortcut then
            free, other = freeSlot()
        end
        if shortcut then
            note = " " .. shortcut.title .. " came off it, and is still on Start."
        elseif free then
            PlaceAction(free)
            note = " What was there is now on " .. other .. "."
        else
            note = " What was there is off the bar; it is still in your spellbook or bags."
        end
    end
    ClearCursor()
    return item.title .. " is on " .. where .. "." .. note
end

-- Puts the item on its own starting slot. False if it could not be done now.
local function place(item)
    local slot = actionSlot(item.slot)
    local done = slot and putOn(item, slot, item.where)
    if done then
        say(done)
    end
    return done and true or false
end

-- Bar 1's 9 and 10 target now, and what was on them would be hidden underneath: moved, once.
local function clearTargets()
    for n = 9, 10 do
        local slot = actionSlot("ActionButton" .. n)
        if slot and C_ActionBar.HasAction(slot) then
            local free, where = freeSlot()
            if free then
                PickupAction(slot)
                PlaceAction(free)
                ClearCursor()
                say((n == 9 and "9" or "0") .. " targets now. What was there is on " .. where .. ".")
            end
        end
    end
end

-- Buttons 11 and 12 of bars 3 and 4 open windows, and what was on them would be hidden underneath:
-- moved, once.
local function clearWindowButtons()
    for _, bar in ipairs({ { "MultiBarBottomRightButton", "Alt+" }, { "MultiBarRightButton", "Shift+Alt+" } }) do
        for n, key in pairs({ [11] = "-", [12] = "=" }) do
            local slot = actionSlot(bar[1] .. n)
            if slot and C_ActionBar.HasAction(slot) then
                local free, where = freeSlot()
                if free then
                    PickupAction(slot)
                    PlaceAction(free)
                    ClearCursor()
                    say(bar[2] .. key .. " opens a window now. What was there is on " .. where .. ".")
                end
            end
        end
    end
end

local function placeDefaults()
    local db = StandardDB
    if not db or db.bars == false or not Standard.menus[1] or InCombatLockdown() or GetCursorInfo() then
        return -- tried again after the next fight or loading screen
    end
    local who = UnitName("player")
    db.shortcuts = db.shortcuts or {}
    db.shortcuts[who] = db.shortcuts[who] or {}
    local done = db.shortcuts[who]
    local items = {}
    for _, list in ipairs({ ourMenus(), Standard.singles }) do
        for _, item in ipairs(list) do
            if item.slot then
                items[#items + 1] = item
            end
        end
    end
    db.layout = db.layout or {}
    if db.layout[who] ~= LAYOUT then
        if clearShoulders() then
            say("The shoulder buttons are for class actions now. The game's menus are on Start.")
        end
        for _, item in ipairs(items) do
            done[item.id] = nil
        end
        db.layout[who] = LAYOUT
    end
    db.targets = db.targets or {}
    -- Only once the keys do target: with your own keys back, nothing is hidden.
    if not db.targets[who] and GetBindingAction("9") == "TARGETNEARESTFRIEND" then
        clearTargets()
        db.targets[who] = true
    end
    db.windowButtons = db.windowButtons or {}
    if not db.windowButtons[who] and GetBindingAction("ALT-=") == "TOGGLESPELLBOOK" then
        clearWindowButtons()
        db.windowButtons[who] = true
    end
    for _, item in ipairs(items) do
        if not done[item.id] and Standard.Knows(item.needs) and place(item) then
            done[item.id] = true
        end
    end
end

-- The window ----------------------------------------------------------------

local window

local function pickUp(item)
    if InCombatLockdown() then
        say("Leave combat first.")
        return
    end
    if item.spell then
        C_Spell.PickupSpell(item.spell) -- a spell goes on a bar as it is
        return
    end
    local index = ensureMacro(item)
    if index then
        PickupMacro(index)
    else
        say("No room for another macro. Delete one in the game's macro window.")
    end
end

local function tooltipFor(button)
    local item = button.item
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if item.spell then
        GameTooltip:SetSpellByID(item.spell)
    else
        GameTooltip:SetText(item.title, 1, 1, 1)
        if item.where then
            GameTooltip:AddLine((item.slot and "Starts on " or "Already on ") .. item.where, 1, 0.82, 0)
        end
        if item.use then
            GameTooltip:AddLine("Uses the best one in your bags", 1, 0.82, 0)
        end
    end
    GameTooltip:Show()
end

-- Putting one on a button: pick it, then press the button. No dragging, so a controller can.
local binder
local TRIGGERS = { PADLTRIGGER = "left", PADRTRIGGER = "right" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LALT = true, RALT = true, LCTRL = true, RCTRL = true }

local function tell(text, good)
    binder.note:SetText(text)
    binder.note:SetTextColor(1, good and 0.82 or 0.3, good and 0 or 0.3)
end

-- A button went down. The action goes on when it comes up, so that both halves of the press are ours
-- and neither reaches the bar.
local function pressed(key)
    if TRIGGERS[key] then
        binder.held[TRIGGERS[key]] = true
        return
    end
    if MODIFIERS[key] then
        return
    end
    local left = binder.held.left or IsShiftKeyDown()
    local right = binder.held.right or IsAltKeyDown()
    local layer = 1 + (left and 1 or 0) + (right and 2 or 0)
    if key == "ESCAPE" or (layer == 1 and (key == "PAD2" or key == "7")) then
        binder.pending = { key = key }
        return
    end
    local button, label = Standard.BindTarget(layer, key)
    if button then
        binder.pending = { key = key, slot = button.action, where = label }
    elseif label then
        tell(label)
    end
end

local function released(key)
    if TRIGGERS[key] then
        binder.held[TRIGGERS[key]] = nil
        return
    end
    local pending = binder.pending
    if not pending or pending.key ~= key then
        return
    end
    binder.pending = nil
    binder:Hide()
    if pending.slot and not InCombatLockdown() then
        local done = putOn(binder.item, pending.slot, pending.where)
        if done then
            say(done)
            UIErrorsFrame:AddMessage(done, 0.3, 1, 0.3) -- chat is small on a TV
        else
            say("It could not go on " .. pending.where .. ".")
        end
    end
end

local function buildBinder()
    binder = CreateFrame("Frame", "StandardBindPrompt", UIParent)
    binder:SetSize(330, 150)
    binder:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    binder:SetFrameStrata("FULLSCREEN_DIALOG")
    binder:EnableMouse(true)
    local art = Standard.Window(binder, "Put it on a button", "INV_Banner_02")
    local sheet = CreateFrame("Frame", nil, binder) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(art:GetFrameLevel() + 5)
    binder.icon = sheet:CreateTexture(nil, "ARTWORK")
    binder.icon:SetSize(36, 36)
    binder.icon:SetPoint("TOPLEFT", 20, -40)
    binder.name = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    binder.name:SetPoint("LEFT", binder.icon, "RIGHT", 10, 0)
    local how = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    how:SetPoint("TOP", 0, -84)
    how:SetWidth(300)
    how:SetText("Press the button to put it on.")
    local prompts = Standard.PromptBar(binder)
    prompts:SetPoint("TOP", binder, "BOTTOM", 0, -4)
    prompts:Set({ { "lt", "rt", word = "Other bars" }, { "b", word = "Cancel" } })
    binder.note = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    binder.note:SetPoint("BOTTOM", 0, 14)
    binder.note:SetWidth(300)
    binder.held = {}
    -- While it is up, every press is its own.
    binder:EnableKeyboard(true)
    binder:EnableGamePadButton(true)
    binder:SetPropagateKeyboardInput(false)
    binder:SetScript("OnKeyDown", function(_, key) pressed(key) end)
    binder:SetScript("OnKeyUp", function(_, key) released(key) end)
    binder:SetScript("OnGamePadButtonDown", function(_, key) pressed(key) end)
    binder:SetScript("OnGamePadButtonUp", function(_, key) released(key) end)
    -- A mouse's side buttons are the shoulders, when the pointer is on this.
    binder:SetScript("OnMouseDown", function(_, button) pressed(button:upper()) end)
    binder:SetScript("OnMouseUp", function(_, button) released(button:upper()) end)
    binder:Hide()
end

local function bind(item)
    if InCombatLockdown() then
        say("Leave combat first.")
        return
    end
    if not Standard.BarsOn() then
        say("Standard's bars are off, so there is nothing to put it on.")
        return
    end
    if not binder then
        buildBinder()
    end
    binder.item, binder.pending, binder.held = item, nil, {}
    binder.icon:SetTexture(item.spell and C_Spell.GetSpellTexture(item.spell)
        or item.texture or "Interface\\Icons\\" .. (item.icon or QUESTION))
    binder.name:SetText(item.title)
    tell("")
    GameTooltip:Hide()
    binder:Show()
end

Standard.Bind = bind -- for Focus.lua: Y on a spell, a macro or an item

-- One action: press it to put it on a button, or drag it. What it holds is button.item, set by dress.
local function newSquare(sheet)
    local button = CreateFrame("Button", nil, sheet)
    Standard.GridSquare(button)
    local glow = Standard.Glow(button)
    glow:Hide()
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self) pickUp(self.item) end)
    button:SetScript("OnClick", function(self) bind(self.item) end)
    button:SetScript("OnEnter", function(self)
        tooltipFor(self)
        glow:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
        glow:Hide()
    end)
    return button
end

local function dress(button, item)
    button.item = item
    if item.art then
        Standard.DrawArt(button.icon, item.art)
    else
        button.icon:SetTexture(item.texture or "Interface\\Icons\\" .. item.icon)
    end
    button.name:SetText(item.title)
end

-- The sunken box round the single buttons of a row, and the arrow from their menu.
local function newTray(sheet)
    local tray = { back = Standard.InputBorder(sheet),
        arrow = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge") }
    tray.arrow:SetText(">")
    return tray
end

local function placeTray(sheet, tray, line, count, led)
    local GRID = Standard.GRID
    local x, y = GRID.side + GRID.pitchX, GRID.top + line * GRID.pitchY
    tray.back:ClearAllPoints()
    -- Inside its own line, with a gap before the next.
    tray.back:SetPoint("TOPLEFT", sheet, "TOPLEFT", x - 8, -(y - 4))
    tray.back:SetSize(math.max(0, count - 1) * GRID.pitchX + GRID.cell + 16, GRID.pitchY - 4)
    tray.back:SetShown(count > 0)
    tray.arrow:ClearAllPoints()
    tray.arrow:SetPoint("CENTER", sheet, "TOPLEFT", GRID.side + (GRID.cell + GRID.pitchX) / 2 - 4,
        -(y + GRID.cell / 2))
    tray.arrow:SetShown(led and count > 0)
end

-- How wide a set of rows has to be.
local function columnsFor(rows)
    local columns = COLUMNS
    for _, row in ipairs(rows) do
        if row.lead or row.tray then
            columns = math.max(columns, #row.items + 1)
        end
    end
    return columns
end

-- Puts rows on a sheet and returns how many lines they took. A row with a lead (or marked tray) is
-- that menu and its single buttons; any other wraps. Squares are used again the next time.
local function layout(sheet, rows, columns)
    sheet.squares, sheet.trays = sheet.squares or {}, sheet.trays or {}
    local used, trayed, line = 0, 0, 0
    local function put(item, column, at)
        used = used + 1
        local button = sheet.squares[used] or newSquare(sheet)
        sheet.squares[used] = button
        dress(button, item)
        Standard.GridPlace(button, sheet, column, at)
        button:Show()
    end
    for _, row in ipairs(rows) do
        if row.lead or row.tray then
            trayed = trayed + 1
            sheet.trays[trayed] = sheet.trays[trayed] or newTray(sheet)
            placeTray(sheet, sheet.trays[trayed], line, #row.items, row.lead ~= nil)
            if row.lead then
                put(row.lead, 0, line)
            end
            for i, item in ipairs(row.items) do
                put(item, i, line)
            end
            line = line + 1
        else
            for n, item in ipairs(row.items) do
                put(item, (n - 1) % columns, line + math.floor((n - 1) / columns))
            end
            line = line + math.ceil(#row.items / columns)
        end
    end
    for i = used + 1, #sheet.squares do
        sheet.squares[i]:Hide()
    end
    for i = trayed + 1, #sheet.trays do
        sheet.trays[i].back:Hide()
        sheet.trays[i].arrow:Hide()
    end
    return line
end

-- The settings tab: what /std does, as buttons.
local function settings(sheet)
    local function label(text, x, y, font)
        local line = sheet:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
        line:SetPoint("TOPLEFT", sheet, "TOPLEFT", x, -y)
        line:SetText(text)
        return line
    end
    local TOP = Standard.GRID.top
    local refresh
    local function button(text, x, y, width, onClick)
        local made = CreateFrame("Button", nil, sheet, "UIPanelButtonTemplate")
        made:SetSize(width, 24)
        made:SetPoint("TOPLEFT", sheet, "TOPLEFT", x, -y)
        made:SetText(text)
        made:SetScript("OnClick", function()
            onClick()
            refresh()
        end)
        return made
    end
    local RIGHT = 262
    -- Left: what is on screen. Right: how big it is.
    label("Actions Layout", 20, TOP)
    local rows = button("Bars", 20, TOP + 18, 90, function() Standard.SetKind("bars") end)
    local pads = button("Pads", 114, TOP + 18, 90, function() Standard.SetKind("pads") end)
    label("Actions Shown", 20, TOP + 56)
    local all = button("All", 20, TOP + 74, 90, function() Standard.SetView("all") end)
    local active = button("Active", 114, TOP + 74, 90, function() Standard.SetView("active") end)
    label("Interface size", RIGHT, TOP)
    local function resize(step)
        Standard.SetSize(Standard.GetSize() + step) -- refused outside the range Core.lua allows
    end
    button("-", RIGHT, TOP + 18, 28, function() resize(-SIZE_STEP) end)
    local size = label("", RIGHT + 36, TOP + 24, "GameFontHighlight")
    button("+", RIGHT + 82, TOP + 18, 28, function() resize(SIZE_STEP) end)

    local bars = CreateFrame("CheckButton", nil, sheet, "UICheckButtonTemplate")
    bars:SetPoint("TOPLEFT", sheet, "TOPLEFT", 16, -(TOP + 168))
    bars:SetScript("OnClick", function(self)
        Standard.commands.bars(self:GetChecked() and "on" or "off")
        refresh()
    end)
    label("Use Standard's bars and buttons", 52, TOP + 178, "GameFontHighlight")

    label("Keys and controller", 20, TOP + 210)
    button("Set up our keys", 20, TOP + 228, 140, function() Standard.commands.keys("") end)
    button("Put mine back", 168, TOP + 228, 140, function() Standard.commands.keys("undo") end)
    button("Our screen layout", 316, TOP + 228, 140, function() Standard.commands.layout() end)
    button("Move actions", 20, TOP + 258, 140, function() Standard.ToggleEditBars() end)

    -- The one chosen of each pair is greyed, and the controller's glow can still go onto it.
    for _, choice in ipairs({ rows, pads, all, active }) do
        choice.standardChoice = true
    end

    function refresh()
        rows:SetEnabled(Standard.GetKind() ~= "bars")
        pads:SetEnabled(Standard.GetKind() ~= "pads")
        all:SetEnabled(Standard.GetView() ~= "all")
        active:SetEnabled(Standard.GetView() ~= "active")
        size:SetText(math.floor(Standard.GetSize() * 100 + 0.5) .. "%")
        bars:SetChecked(StandardDB.bars ~= false)
    end
    sheet:SetScript("OnShow", refresh)
    refresh()
end

-- What is on each tab that has squares.
local function contents()
    local ours = ourMenus()
    local row, menus, actions = { items = {} }, {}, {}
    for _, menu in ipairs(ours) do
        if menu.group == "row" then
            row.lead = menu
        elseif menu.group == "menus" then
            menus[#menus + 1] = menu
        end
    end
    for _, item in ipairs(Standard.consumables) do
        row.items[#row.items + 1] = item
    end
    for _, item in ipairs(Standard.playButtons) do
        actions[#actions + 1] = item
    end
    actions[#actions + 1] = Standard.bomb
    for _, item in ipairs(Standard.shortcuts) do
        menus[#menus + 1] = item
    end
    return { false, { row, { items = actions } }, { { items = menus } }, Standard.ClassRows() }
end

local function buildWindow()
    window = CreateFrame("Frame", "StandardActionsWindow", UIParent)
    window:SetFrameStrata("DIALOG")
    -- Held by the corner the tabs are on, so they stay put as the width changes from tab to tab.
    window:SetPoint("TOPRIGHT", UIParent, "CENTER", 250, 290)
    window:EnableMouse(true)
    window:SetClampedToScreen(true) -- at the bigger sizes the widest tab only just fits
    local art = Standard.Window(window, "Standard", "INV_Banner_02")
    local close = CreateFrame("Button", nil, window)
    Standard.CloseButton(close, window)
    window.CloseButton = close -- the Cancel icon presses it (Focus.lua)
    close:SetScript("OnClick", function() window:Hide() end)

    local sheets, titles, showing = {}, {}, 1
    window.Tabs = {} -- with numTabs and selectedTab, as the game's windows have: the shoulders turn them
    local function turn(n)
        showing, window.selectedTab = n, n
        for i, sheet in ipairs(sheets) do
            sheet:SetShown(i == n)
        end
        art:SetTitle(titles[n]) -- the tab in use names the window, as in the bags
    end
    local ours = Standard.ClassRows()[1] and #TABS or #TABS - 1
    local count = ours + #added
    window.numTabs = count
    for t = 1, count do
        local about = t <= ours and TABS[t] or added[t - ours]
        local sheet = CreateFrame("Frame", nil, window)
        sheet:SetAllPoints()
        sheet:SetFrameLevel(window:GetFrameLevel() + 5)
        sheets[t] = sheet
        titles[t] = about.title
        if t == 1 then
            settings(sheet)
        elseif t > ours then
            about.build(sheet)
        else
            Standard.Hint(sheet, window, "Press A on one to put it on a button.")
        end
        local tab = CreateFrame("Button", "StandardActionsTab" .. t, window)
        tab:SetFrameLevel(window:GetFrameLevel() + 3)
        Standard.SideTab(tab, window, t, about.icon, about.title)
        tab:SetScript("OnClick", function() turn(t) end)
        window.Tabs[t] = tab
        Standard.TabSelected(sheet, tab)
    end

    -- Each time it opens: a spell learned since the last time gets its square. The window is one size on
    -- every tab: what the largest needs, and at least what the tabs down its side do.
    local function refresh()
        local rows = contents()
        local width, height = 0, Standard.TabsHeight(count)
        for t = 1, count do
            local columns, lines = COLUMNS, t == 1 and 4 or 3 -- the settings need four lines
            if t > ours then
                lines = added[t - ours].lines or lines
            elseif t > 1 then
                columns = columnsFor(rows[t])
                lines = math.max(lines, layout(sheets[t], rows[t], columns))
            end
            local across, down = Standard.GridSize(columns, lines, 1)
            width, height = math.max(width, across), math.max(height, down)
        end
        window:SetSize(width, height)
        turn(showing)
    end

    window.turn = turn
    window:Hide()
    window:HookScript("OnShow", refresh)
    window:HookScript("OnHide", function()
        if binder then
            binder:Hide()
        end
    end)
    Standard.OneAtATime(window, function() window:Hide() end)
    tinsert(UISpecialFrames, "StandardActionsWindow") -- Escape closes it
end

function Standard.ToggleActions()
    if not Standard.menus[1] then
        return
    end
    -- Nothing in it can be done in a fight, and our grids could not be closed to make way.
    if InCombatLockdown() and not (window and window:IsShown()) then
        say("Leave combat first.")
        return
    end
    if not window then
        buildWindow()
    end
    window:SetShown(not window:IsShown())
end

Standard.commands.actions = Standard.ToggleActions

-- The window, on its settings.
function Standard.OpenSettings()
    if not (window and window:IsShown()) then
        Standard.ToggleActions()
    end
    if window and window:IsShown() then
        window.turn(1)
    end
end

-- Moving actions about ------------------------------------------------------

-- A small window that, while it is up, lets the D-pad go over the action bars: A picks an action up and
-- puts it down, X takes it off, B is done. Focus.lua does the work; this is the window.
local editor

local function buildEditor()
    editor = CreateFrame("Frame", "StandardEditBars", UIParent)
    editor:SetSize(380, 130)
    editor:SetPoint("TOP", UIParent, "TOP", 0, -120)
    editor:SetFrameStrata("DIALOG")
    editor:EnableMouse(true)
    local art = Standard.Window(editor, "Move actions", "Trade_Engineering")
    local sheet = CreateFrame("Frame", nil, editor) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(art:GetFrameLevel() + 5)
    local how = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    how:SetPoint("TOP", 0, -52)
    how:SetWidth(330)
    how:SetText("Pick an action up, then put it on another button. What was there is picked up in turn.")
    local done = CreateFrame("Button", "StandardEditBarsDone", sheet, "UIPanelButtonTemplate")
    done:SetSize(100, 24)
    done:SetPoint("BOTTOM", 0, 14)
    done:SetText("Done")
    done:SetScript("OnClick", function() editor:Hide() end)
    local close = CreateFrame("Button", nil, editor)
    Standard.CloseButton(close, editor)
    editor.CloseButton = close
    close:SetScript("OnClick", function() editor:Hide() end)
    editor:Hide()
    -- Closed with something in hand: it goes back where it came from, if that is still empty.
    editor:SetScript("OnHide", function()
        local from = Standard.editFrom
        Standard.editFrom = nil
        if from and not InCombatLockdown() and GetCursorInfo() and not C_ActionBar.HasAction(from) then
            PlaceAction(from)
        end
        if not InCombatLockdown() then
            ClearCursor()
        end
    end)
    Standard.OneAtATime(editor, function() editor:Hide() end)
    tinsert(UISpecialFrames, "StandardEditBars") -- Escape closes it
end

function Standard.ToggleEditBars()
    if InCombatLockdown() then
        say("Leave combat first.")
        return
    end
    if not Standard.BarsOn() then
        say("Standard's bars are off.")
        return
    end
    if not editor then
        buildEditor()
    end
    editor:SetShown(not editor:IsShown())
end

Standard.commands.move = Standard.ToggleEditBars

local moveButton = CreateFrame("Button", "StandardEditBarsButton", UIParent)
moveButton:RegisterForClicks("AnyUp")
moveButton:SetScript("OnClick", Standard.ToggleEditBars)

-- New spells and ranks ------------------------------------------------------

-- A new rank takes the older ones' places on the bars, and a spell learned for the first time goes on a
-- free button. Macros name their spell, so they take the best rank by themselves.
local ALL_SLOTS = 180
local learnt = {} -- spells waiting to be dealt with

local function rankOf(spellID)
    local subtext = C_Spell.GetSpellSubtext(spellID)
    return subtext and tonumber(subtext:match("%d+"))
end

-- Whether a menu or a shoulder of this class's already has it.
local function inMenus(name)
    for _, row in ipairs(Standard.ClassRows()) do
        for _, item in ipairs(row.items) do
            if item.spell and C_Spell.GetSpellName(item.spell) == name then
                return true
            end
        end
    end
    for _, single in ipairs(Standard.singles) do
        for _, spellID in pairs(single.needs or {}) do
            if C_Spell.GetSpellName(spellID) == name then
                return true
            end
        end
    end
    return false
end

local function putSpell(spellID, slot)
    C_Spell.PickupSpell(spellID)
    PlaceAction(slot)
    ClearCursor()
end

local function newSpell(spellID)
    local name = C_Spell.GetSpellName(spellID)
    if not name or C_Spell.IsSpellPassive(spellID) then
        return
    end
    local rank, there, changed = rankOf(spellID), false, 0
    for slot = 1, ALL_SLOTS do
        local kind, id = GetActionInfo(slot)
        if kind == "spell" and id and C_Spell.GetSpellName(id) == name then
            there = true
            local old = rankOf(id)
            if id ~= spellID and old and rank and old < rank then
                putSpell(spellID, slot)
                changed = changed + 1
            end
        end
    end
    if changed > 0 then
        say(name .. " is now rank " .. rank .. " on your bars.")
    elseif not there and (rank or 1) == 1 and not inMenus(name) then
        local slot, where = freeSlot()
        if slot then
            putSpell(spellID, slot)
            say(name .. " is on " .. where .. ".")
        end
    end
end

local function dealWithLearnt()
    local db = StandardDB
    if not db or not Standard.BarsOn() then
        learnt = {}
        return
    end
    if InCombatLockdown() or GetCursorInfo() then
        return -- after the fight
    end
    local list = learnt
    learnt = {}
    for _, spellID in ipairs(list) do
        newSpell(spellID)
    end
end

local learning = CreateFrame("Frame")
learning:RegisterEvent("LEARNED_SPELL_IN_SKILL_LINE")
learning:RegisterEvent("PLAYER_REGEN_ENABLED")
learning:SetScript("OnEvent", function(_, event, spellID)
    if event == "LEARNED_SPELL_IN_SKILL_LINE" then
        learnt[#learnt + 1] = spellID
    end
    if learnt[1] then
        C_Timer.After(1, dealWithLearnt) -- once the game has its name and rank, and has done its own
    end
end)

-- A button of our own at the top of the Game Menu. It is not one of the menu's: adding to those from
-- an addon can get its other buttons, Logout among them, blocked.
local MENU_ROOM = 46 -- the button and the gap under it
local function gameMenuButton()
    if not (GameMenuFrame and GameMenuFrame.Layout) then
        return
    end
    local button = CreateFrame("Button", "StandardGameMenuButton", GameMenuFrame, "MainMenuFrameButtonTemplate")
    button.ignoreInLayout = true
    button:SetText("Standard")
    button:SetPoint("TOP", GameMenuFrame, "TOP", 0, -(GameMenuFrame.topPadding or 48))
    button:SetScript("OnClick", function()
        if InCombatLockdown() then
            say("Leave combat first.")
            return
        end
        HideUIPanel(GameMenuFrame)
        Standard.OpenSettings()
    end)
    -- The menu lays its own buttons out each time: then they move down to make room above them.
    hooksecurefunc(GameMenuFrame, "Layout", function(self)
        for _, other in ipairs(self.buttons or {}) do
            local point, to, relative, x, y = other:GetPoint(1)
            if point then
                other:ClearAllPoints()
                other:SetPoint(point, to or self, relative, x, y - MENU_ROOM)
            end
        end
        self:SetHeight(self:GetHeight() + MENU_ROOM)
    end)
end
gameMenuButton()

-- The way in: a button on the edge of the minimap.
local function minimapButton()
    local button = CreateFrame("Button", "StandardMinimapButton", Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
    local angle, radius = math.rad(225), Minimap:GetWidth() / 2 + 8 -- bottom left
    button:SetPoint("CENTER", Minimap, "CENTER", radius * math.cos(angle), radius * math.sin(angle))
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Banner_02")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    button:SetScript("OnClick", Standard.ToggleActions)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Standard: settings and actions", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end
minimapButton()

-- Events --------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("SPELLS_CHANGED") -- a stance or form just learned goes on its shoulder
local BAGS_CHANGED = { BAG_UPDATE_DELAYED = true, GET_ITEM_INFO_RECEIVED = true, PLAYER_LEVEL_UP = true,
    SKILL_LINES_CHANGED = true }
for event in pairs(BAGS_CHANGED) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if binder then
            binder:Hide() -- it must not hold the buttons in a fight
        end
        if editor then
            editor:Hide()
        end
        if window then
            window:Hide()
        end
        return
    end
    if event ~= "SPELLS_CHANGED" then
        updateUses()
    end
    if not BAGS_CHANGED[event] then
        -- A moment later, so the menus exist and the action bars are filled in.
        C_Timer.After(1, placeDefaults)
    end
end)
