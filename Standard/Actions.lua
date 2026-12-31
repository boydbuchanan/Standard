-- Standard: getting our buttons onto the action bars.
--   * Each one is a macro, so it goes on any action bar slot like a spell, and the keyboard and the
--     controller work it the same way.
--   * A window (the button on the minimap, or /std actions): the settings, then our D-pad menus and the
--     controller's actions and Bomb, then the game's menus and bags. Its squares are the same grid as
--     the menus (Window.lua). A menu with single buttons of its own is a row: the menu, then the buttons
--     on a tray. Target icons and emotes are one square each: X (or a right click) opens the menu to
--     choose one. This class's menus are in the spellbook (StandardTrainer).
--   * Putting one on a button leaves the bars as you have them: in Active, hold the trigger for its bar.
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
}
local SIZE_STEP = 0.1
-- Tabs other addons of ours add to the window: title, icon, build(sheet) once, lines of room.
local added = {}
function Standard.AddTab(about)
    added[#added + 1] = about
end
local COLUMNS = 6 -- at least: the Consumables menu and its five single buttons make one row
local QUESTION = "INV_Misc_QuestionMark" -- the game then shows the picture of what the macro names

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

-- With none of a kind left, the macro keeps naming the last one, which the bar greys out.
local function updateUses()
    if InCombatLockdown() then
        return -- macros cannot change in a fight
    end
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

-- What the cursor holds, told apart: a spell by its ID, anything else by its number.
local function carried()
    local kind, a, _, spell = GetCursorInfo()
    spell = kind == "spell" and spell or nil
    return kind and kind .. ":" .. tostring(spell or a)
end

-- Picks the item up onto the game's cursor. False if it could not be.
local function toHand(item)
    if item.pickup then
        item.pickup() -- something of the game's: a spell from the book, an item, a macro
    elseif item.spell then
        C_Spell.PickupSpell(item.spell)
    else
        local index = ensureMacro(item)
        if not index then
            return false
        end
        PickupMacro(index)
    end
    return GetCursorInfo() ~= nil
end

-- Puts the item on a slot, and finds room for what was there. where: the slot's name. Gives what
-- to say about it, or nothing if it could not be done now.
local function putOn(item, slot, where)
    if not (item.pickup or item.spell) then
        if not ensureMacro(item) then
            return
        end
        if C_ActionBar.GetActionText(slot) == item.macro then
            return item.title .. " is on " .. where .. "."
        end
    end
    if not toHand(item) then
        return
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
    db.targets = db.targets or {}
    -- Only once the keys do target: with your own keys back, nothing is hidden.
    if not db.targets[who] and GetBindingAction("9") == Standard.FRIEND then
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
    if item.pickup then
        item.pickup()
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

-- beside: something else to show it next to, where next to the square would cover its neighbours.
local function tooltipFor(button, beside)
    local item = button.item
    GameTooltip:SetOwner(beside or button, "ANCHOR_RIGHT")
    if item.book then
        GameTooltip:SetSpellBookItem(item.book[1], item.book[2])
    elseif item.spell then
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
    if button.pickable then
        GameTooltip:AddLine("X or right click: choose one of them", 1, 0.82, 0)
    end
    GameTooltip:Show()
end

-- Moving what is on the buttons, as the game's controller screen does it. The window's square shows what
-- is in hand; the hand is the game's own cursor. Press a button, with a trigger for its bar, and what is
-- in hand goes on it: what was there comes into the square in turn. With an empty hand, the press picks
-- up what is on that button. No dragging, so a controller can.
local binder
local TRIGGERS = { PADLTRIGGER = "left", PADRTRIGGER = "right" }
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LALT = true, RALT = true, LCTRL = true, RCTRL = true }
local BACK = { PAD2 = true, ["7"] = true }   -- with no trigger held
local REMOVE = { PAD3 = true, ["5"] = true } -- likewise

local function tell(text, good)
    binder.note:SetText(text)
    binder.note:SetTextColor(1, good and 0.82 or 0.3, good and 0 or 0.3)
end

-- The name and picture of what is on the cursor, or nothing.
local function inHand()
    local kind, a, _, spell = GetCursorInfo()
    if kind == "spell" then
        return C_Spell.GetSpellName(spell) or "Spell", C_Spell.GetSpellTexture(spell)
    elseif kind == "item" then
        return C_Item.GetItemNameByID(a) or "Item", C_Item.GetItemIconByID(a)
    elseif kind == "macro" then
        local name, icon = GetMacroInfo(a)
        return name, icon
    elseif kind then
        return "Action", "Interface\\Icons\\" .. QUESTION
    end
end

local function aboutSpell(spell)
    local text = spell and C_Spell.GetSpellDescription(spell)
    return text ~= "" and text or nil -- not read from the game's files yet: SPELL_TEXT_UPDATE follows
end

local function aboutItem(item)
    if item then
        local _, spell = C_Item.GetItemSpell(item)
        return aboutSpell(spell)
    end
end

-- What the thing in hand does: the game's words for a spell or an item, ours for a button of ours.
local function aboutHand()
    local kind, a, _, spell = GetCursorInfo()
    if kind == "spell" then
        return aboutSpell(spell)
    elseif kind == "item" then
        return aboutItem(a)
    elseif kind ~= "macro" then
        return nil
    end
    local name, _, body = GetMacroInfo(a)
    body = trim(body or "")
    if Standard.ABOUT[body] then
        return Standard.ABOUT[body]
    end
    for _, menu in ipairs(Standard.menus) do
        if body == "/click " .. menu.name then
            return "Opens the " .. menu.title .. " menu."
        end
    end
    for _, item in ipairs(Standard.playButtons) do
        if body == trim(item.body) then
            return item.about
        end
    end
    local ours
    for _, list in ipairs({ Standard.consumables, Standard.poisons, { Standard.bomb } }) do
        for _, item in ipairs(list) do
            if name == item.macro and body:find("^#showtooltip") then
                ours = "Uses the best one in your bags."
            end
        end
    end
    local _, link = GetMacroItem(a)
    local text = aboutSpell(GetMacroSpell(a)) or aboutItem(link)
    return ours and text and ours .. "\n" .. text or ours or text
end

local function showHand()
    local name, texture = inHand()
    local about = name and aboutHand() or ""
    binder.about:SetText(about)
    local extra = about ~= "" and binder.about:GetStringHeight() + 4 or 0
    binder.how:SetPoint("TOP", 0, -122 - extra)
    binder:SetHeight(190 + extra)
    binder.square.icon:SetTexture(texture)
    binder.square.name:SetText(name or "")
    binder.how:SetText(name and "Press the button to put it on." or "Press a button to pick up what is on it.")
    local prompts = { { "lt", "rt", word = "Other bars" } }
    if name then
        prompts[#prompts + 1] = { "x", word = "Remove" }
        prompts[#prompts + 1] = { "b", word = binder.from and "Put back" or "Cancel" }
    else
        prompts[#prompts + 1] = { "b", word = "Done" }
    end
    binder.prompts:Set(prompts)
end

-- What is in hand goes back to the button it came from, and what took its place back to its own.
local function putBack()
    local from, came = binder.from, binder.came
    binder.from, binder.came = nil, nil
    if from and GetCursorInfo() then
        PlaceAction(from)
        if came and GetCursorInfo() and not C_ActionBar.HasAction(came) then
            PlaceAction(came)
        end
    end
    ClearCursor()
end

-- Nothing left in hand. Opened to put one thing on a button, that is the job done.
local function emptied()
    binder.from, binder.came = nil, nil
    ClearCursor()
    if binder.once then
        binder:Hide()
    end
end

-- A button of the bars was pressed.
local function use(slot, where)
    if not GetCursorInfo() then
        if C_ActionBar.HasAction(slot) then
            PickupAction(slot)
            binder.from, binder.came = slot, nil
            tell("")
        else
            tell(where .. " is empty.")
        end
        return
    end
    local name, from = inHand(), binder.from
    local filled, held = C_ActionBar.HasAction(slot), carried()
    PlaceAction(slot) -- what was there, if anything, is now in hand
    if carried() == held and not C_ActionBar.HasAction(slot) then
        tell("It could not go on " .. where .. ".")
        return
    end
    local done = name .. " is on " .. where .. "."
    say(done)
    UIErrorsFrame:AddMessage(done, 0.3, 1, 0.3) -- chat is small on a TV
    tell(done, true)
    if filled and GetCursorInfo() and carried() ~= held then
        binder.from, binder.came = slot, from
    else
        emptied()
    end
end

-- A button went down. It acts as it comes up, so that both halves of the press are ours and neither
-- reaches the bar.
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
    if key == "ESCAPE" or (layer == 1 and BACK[key]) then
        binder.pending = { key = key, what = "back" }
    elseif layer == 1 and REMOVE[key] then
        binder.pending = { key = key, what = "remove" }
    else
        local button, label = Standard.BindTarget(layer, key)
        if button then
            binder.pending = { key = key, slot = button.action, where = label }
        elseif label then
            tell(label)
        end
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
    if InCombatLockdown() then
        return
    end
    if pending.what == "back" then
        if GetCursorInfo() and binder.from then
            putBack()
        else
            binder:Hide()
        end
    elseif pending.what == "remove" then
        if GetCursorInfo() then
            emptied()
        end
    else
        use(pending.slot, pending.where)
    end
    if binder:IsShown() then
        showHand()
    end
end

local function buildBinder()
    binder = CreateFrame("Frame", "StandardBindPrompt", UIParent)
    binder:SetSize(330, 190)
    binder:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
    binder:SetFrameStrata("FULLSCREEN_DIALOG")
    binder:EnableMouse(true)
    binder.art = Standard.Window(binder, "Edit actions", "INV_Banner_02")
    local sheet = CreateFrame("Frame", nil, binder) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(binder.art:GetFrameLevel() + 5)
    binder.square = CreateFrame("Button", nil, sheet) -- the hand
    Standard.GridSquare(binder.square)
    binder.square:SetPoint("TOP", sheet, "TOP", 0, -40)
    binder.about = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- what it does
    binder.about:SetPoint("TOP", 0, -112)
    binder.about:SetWidth(300)
    binder.how = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    binder.how:SetPoint("TOP", 0, -122)
    binder.how:SetWidth(300)
    binder.prompts = Standard.PromptBar(binder)
    binder.prompts:SetPoint("TOP", binder, "BOTTOM", 0, -4)
    binder.note = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    binder.note:SetPoint("BOTTOM", 0, 14)
    binder.note:SetWidth(300)
    binder.held = {}
    local close = CreateFrame("Button", nil, binder)
    Standard.CloseButton(close, binder)
    close:SetScript("OnClick", function() binder:Hide() end)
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
    -- The mouse can still drag on the bars, and the square follows.
    binder:RegisterEvent("CURSOR_CHANGED")
    binder:RegisterEvent("SPELL_TEXT_UPDATE")
    binder:SetScript("OnEvent", function()
        if binder:IsShown() then
            showHand()
        end
    end)
    binder:SetScript("OnHide", function()
        if not InCombatLockdown() then
            putBack()
        end
        if Standard.BinderClosed then
            C_Timer.After(0, Standard.BinderClosed) -- once it has finished closing (StandardTrainer)
        end
    end)
    binder:Hide()
end

-- item: one to put on a button. Nothing: for moving what is there.
local function openBinder(item)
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
    if item then
        putBack() -- anything already in hand
        if not toHand(item) then
            say("It could not be picked up.")
            return
        end
    end
    binder.once, binder.pending, binder.held = item ~= nil, nil, {}
    binder.from, binder.came = nil, nil
    binder.art:SetTitle(item and (item.heading or "Bind") or "Edit actions")
    tell("")
    GameTooltip:Hide()
    binder:Show()
    showHand()
end

Standard.Bind = openBinder -- for Focus.lua: Y on a spell, a macro or an item

-- Opens a menu to choose one square of it, which then goes on a button.
local function choose(menu)
    if InCombatLockdown() then
        say("Leave combat first.")
        return
    end
    Standard.PickFrom(menu, function(entry)
        if InCombatLockdown() then
            return
        end
        if not (window and window:IsShown()) then
            Standard.ToggleActions() -- the menu closed it: back to where this started
        end
        if entry then
            openBinder(Standard.SingleOf(entry))
        end
    end)
end

-- What a click does on a square that casts (the spellbook's): the type of secure action, and what it
-- takes. Nothing for what there is nothing to cast: a passive, or one of the game's own pop-outs.
local function castOf(item)
    if item.passive or item.flyout or item.group then
        return nil -- a menu of ours opens over the window instead
    elseif item.book then
        return "spell", item.title
    elseif item.spell then
        return "spell", item.spell
    elseif item.use then
        return "macro", (useBody(item, Standard.BestItems()[item.use]))
    end
    return "macro", item.body
end

-- One action. Press it to put it on a button, or drag it. On a sheet that casts (the spellbook and its
-- D-pads), A or a click casts it or opens it, and X, a right click or dragging puts it on a button.
-- What it holds is button.item, set by dress.
local function newSquare(sheet, size)
    local button = CreateFrame("Button", nil, sheet, sheet.casts and "SecureActionButtonTemplate" or nil)
    Standard.GridSquare(button, size)
    local glow = Standard.Glow(button)
    glow:Hide()
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function(self)
        if not self.item.passive then
            pickUp(self.item)
        end
    end)
    if sheet.casts then
        button:SetAttribute("useOnKeyDown", false)
        button:SetAttribute("*type2", "") -- the right button casts nothing
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        -- Casting is the secure template's own doing.
        button:SetScript("PostClick", function(self, mouse)
            if mouse == "RightButton" then
                if not self.item.passive then
                    openBinder(self.item)
                end
            elseif self.item.group then
                sheet.overlay(self) -- the menu's own D-pad, over this window
            end
        end)
    else
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then
                if self.pickable then
                    choose(self.item)
                end
            elseif not self.item.passive then
                openBinder(self.item)
            end
        end)
    end
    local chooser = CreateFrame("Button", nil, button) -- what X presses (Focus.lua)
    chooser:Hide()
    chooser:SetScript("OnClick", function()
        if sheet.casts then
            openBinder(button.item)
        else
            choose(button.item)
        end
    end)
    function button.toChooser()
        return chooser, sheet.casts and "Bind" or "Choose"
    end
    button:SetScript("OnEnter", function(self)
        tooltipFor(self, sheet.beside)
        glow:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
        glow:Hide()
    end)
    return button
end

-- Where on the bars it already is, by the triggers that are held for it: LT at the bottom left of the
-- square, RT at the bottom right. Only a spell is looked for by name; the rest by their macro.
local function mark(button, item)
    local spell = (item.spell or item.book) and (item.spell and C_Spell.GetSpellName(item.spell) or item.title)
    local held = {}
    if not item.passive then
        for _, trigger in ipairs(Standard.TriggersFor(function(slot)
            local kind, id = GetActionInfo(slot)
            if spell and kind == "spell" then
                return C_Spell.GetSpellName(id) == spell
            end
            return item.macro ~= nil and C_ActionBar.GetActionText(slot) == item.macro
        end)) do
            held[trigger] = true
        end
    end
    button.triggers = button.triggers or {}
    for trigger, side in pairs({ [13] = -1, [14] = 1 }) do
        local picture = button.triggers[trigger]
        if not picture then
            picture = button:CreateTexture(nil, "OVERLAY", nil, 2)
            picture:SetSize(20, 20)
            picture:SetPoint(side < 0 and "BOTTOMLEFT" or "BOTTOMRIGHT", side * 5, -5)
            button.triggers[trigger] = picture
        end
        picture:SetAtlas(Standard.PadIcon(trigger))
        picture:SetShown(held[trigger] or false)
    end
end

local function dress(button, item, casts)
    button.item = item
    if casts then
        local kind, what = castOf(item)
        button.casts = kind
        button:SetAttribute("type", kind)
        button:SetAttribute("spell", kind == "spell" and what or nil)
        button:SetAttribute("macrotext", kind == "macro" and what or nil)
        -- What the bar of prompts says for A (Focus.lua).
        button.standardWord = function()
            if item.passive then
                return nil
            end
            return item.group and "Open" or kind and (item.use and "Use" or "Cast") or nil
        end
        mark(button, item)
    end
    if item.art then
        Standard.DrawArt(button.icon, item.art)
    else
        button.icon:SetTexture(item.texture or "Interface\\Icons\\" .. item.icon)
        button.icon:SetDesaturated(item.passive or false) -- nothing to press
    end
    button.name:SetText(item.title)
    -- A D-pad menu says so; one whose squares are not beside it opens to choose one.
    local menu = item.group ~= nil
    if menu and not button.badge then
        button.badge = Standard.DPadPicture(button, 20)
        button.badge:SetPoint("TOPLEFT", button, "TOPLEFT", -6, 6)
    end
    if button.badge then
        button.badge:SetAtlas(Standard.PadIcon(15))
        button.badge:SetShown(menu)
        button.badge.back:SetShown(menu)
    end
    button.pickable = item.group == "dpad" and not item.rows
    if casts then
        button.standardX = not item.passive and button.toChooser or nil
    else
        button.standardX = button.pickable and button.toChooser or nil
    end
end

-- The raised slab under the single buttons of a row, and the arrow from their menu.
local function newTray(sheet)
    local tray = { back = Standard.Raised(sheet),
        arrow = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge") }
    tray.arrow:SetText(">")
    return tray
end

local function placeTray(sheet, tray, line, count, led)
    local GRID = Standard.GRID
    local x, y = GRID.side + GRID.pitchX, (sheet.top or GRID.top) + line * GRID.pitchY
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
        dress(button, item, sheet.casts)
        Standard.GridPlace(button, sheet, column, at, sheet.top)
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

-- The same squares for another window of ours (StandardTrainer).
Standard.Squares = {
    layout = layout,
    new = newSquare, -- for a D-pad over one: the same squares
    dress = dress,
    columns = columnsFor,
    say = say,
    pickUp = pickUp,
    tooltip = tooltipFor,
    mark = mark,
    binding = function()
        return binder ~= nil and binder:IsShown()
    end,
    closeBinder = function()
        if binder then
            binder:Hide()
        end
    end,
}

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
    local rows = button("Bars", 20, TOP + 18, 76, function() Standard.SetKind("bars") end)
    local pads = button("Pads", 99, TOP + 18, 76, function() Standard.SetKind("pads") end)
    local flat = button("Flat", 178, TOP + 18, 76, function() Standard.SetKind("flat") end)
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
    button("Edit actions", 20, TOP + 258, 140, function() Standard.ToggleEditBars() end)

    -- The one chosen of each pair is red, the other smooth.
    for _, choice in ipairs({ rows, pads, flat, all, active }) do
        Standard.Radio(choice)
    end

    function refresh()
        rows:SetChosen(Standard.GetKind() == "bars")
        pads:SetChosen(Standard.GetKind() == "pads")
        flat:SetChosen(Standard.GetKind() == "flat")
        all:SetChosen(Standard.GetView() == "all")
        active:SetChosen(Standard.GetView() == "active")
        size:SetText(math.floor(Standard.GetSize() * 100 + 0.5) .. "%")
        bars:SetChecked(StandardDB.bars ~= false)
    end
    sheet:SetScript("OnShow", refresh)
    refresh()
end

-- What is on each tab that has squares.
local function contents()
    local ours = ourMenus()
    local row, menus, actions, dpad, choices = { items = {} }, {}, {}, {}, {}
    for _, menu in ipairs(ours) do
        if menu.group == "row" then
            row.lead = menu
        elseif menu.group == "menus" then
            menus[#menus + 1] = menu
        elseif menu.group == "dpad" and menu.rows then
            for _, line in ipairs(menu.rows()) do
                dpad[#dpad + 1] = line
            end
        elseif menu.group == "dpad" then
            choices[#choices + 1] = menu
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
    local standard = { row }
    for _, line in ipairs(dpad) do
        standard[#standard + 1] = line
    end
    standard[#standard + 1] = { items = choices }
    standard[#standard + 1] = { items = actions }
    return { false, standard, { { items = menus } } }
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
    local ours = #TABS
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

-- Moving actions: the same window, with nothing in hand.
function Standard.ToggleEditBars()
    if binder and binder:IsShown() then
        binder:Hide()
        return
    end
    if window then
        window:Hide() -- it would be in the way
    end
    openBinder()
end

Standard.commands.move = Standard.ToggleEditBars

local moveButton = CreateFrame("Button", "StandardEditBarsButton", UIParent)
moveButton:RegisterForClicks("AnyUp")
moveButton:SetScript("OnClick", Standard.ToggleEditBars)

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
