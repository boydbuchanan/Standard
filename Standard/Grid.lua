-- Standard: a 3 by 3 pick menu worked with the D-pad, and the menus that use it. It is drawn as the
-- D-pad (Window.lua): raised behind the middle and the four squares one press reaches, with an arrow on
-- each arm, and smaller squares in the corners, each with the two directions that reach it. There are
-- two sizes: the Game Menu's and consumables' have a name under each square and a bar that says what
-- the buttons do; the rest are icons only.
--   * The button that opened a menu, pressed again, uses the middle square, or just closes it.
--   * Standard.PickFrom opens a menu to choose a square without using it, to put it on a button. The
--     D-pad chooses as ever, and A the middle.
--   * A direction uses the square that way, as you let go: D-pad, arrows or 1-4. For a corner,
--     hold two directions and let go. A trigger still held changes nothing.
--   * B, Escape or the Cancel key closes it.
--   * Menus: the game's menus on Start (Start again is the Game Menu); consumables and emotes for
--     everyone; and each class's own. A menu with nothing in the middle has a cancel there.
--   * The shoulders with a trigger are for class actions only (see classLayout): a menu, or a single
--     spell that is used often enough to have a shoulder to itself (a stance, a form, an aura).
--   * A spell group is a menu of spells that share a cooldown or a mechanic (banes, curses, demons,
--     a kind of totem); an item group is the same for items (consumables, poisons). Each of its
--     things can also be bound on its own, from the Standard window. Buffs is what a class gives
--     out, with a second page for the whole group.
--   * A menu may have several pages: tabs down its right side, or the shoulders (9 and 0).
--     Consumables has Best, Recovery and Buffs. In a fight food and water are greyed out and do
--     nothing.
--   * All of them are the same grid (Window.lua), and only differ in what they collect.
--
-- Using an item or ability is protected, so the squares are secure buttons and the choosing is done
-- in secure snippets. What a square holds can only be changed out of combat. The pictures can change
-- at any time, and a pet square points at a pet bar slot, so a new demon works in a fight too.

local Standard = _G.Standard

local COLUMNS = 3
-- Squares are numbered 1-9 in reading order, 5 being the middle. A list leaves the middle empty:
local AROUND = { 2, 6, 8, 4, 1, 3, 9, 7 }
-- Keys while a menu is open. 1-4 are the keyboard's D-pad; 7 and B are Cancel; the mouse's back and
-- forward are the shoulders. Never WASD, Q or E: a key taken while you are running with it is never
-- let go of, and you run on until it is pressed again.
local DIRECTIONS = {
    up = { "PADDUP", "UP", "2" },
    down = { "PADDDOWN", "DOWN", "4" },
    left = { "PADDLEFT", "LEFT", "1" },
    right = { "PADDRIGHT", "RIGHT", "3" },
}
local CANCEL = { "ESCAPE", "PAD2", "7" }
local CONFIRM = { "PAD1", "8" } -- A: what the middle square does
local PREVIOUS = { "PADLSHOULDER", "9", "BUTTON4" } -- turns to the page before
local NEXT = { "PADRSHOULDER", "0", "BUTTON5" }
-- The trigger that opened the menu may still be held.
local HELD = { "", "SHIFT-", "CTRL-", "ALT-", "ALT-CTRL-", "CTRL-SHIFT-", "ALT-SHIFT-" }
local PLAIN = { "" }
-- A middle square with nothing of its own: it only closes, so pressing twice does nothing.
local CANCELS = { icon = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", label = "Cancel" }

-- Secure snippets ------------------------------------------------------------

local MARK = [[
    local cell = self:GetFrameRef("cell" .. ((self:GetAttribute("page") - 1) * 9 + self:GetAttribute("cursor")))
    local mark = self:GetFrameRef("mark")
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", cell, "TOPLEFT", 0, 0)
    mark:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", 0, 0)
]]

-- The square aimed at by the directions held. 1-9 in reading order, 5 the middle.
local AIM = [[
    local at = 5
    if self:GetAttribute("held-up") then at = at - 3 end
    if self:GetAttribute("held-down") then at = at + 3 end
    if self:GetAttribute("held-left") then at = at - 1 end
    if self:GetAttribute("held-right") then at = at + 1 end
    self:SetAttribute("cursor", at)
    self:RunAttribute("mark")
]]

local RESET = [[
    self:SetAttribute("held-up", nil)
    self:SetAttribute("held-down", nil)
    self:SetAttribute("held-left", nil)
    self:SetAttribute("held-right", nil)
    self:SetAttribute("held-a", nil)
    self:RunAttribute("aim")
]]

local CLOSE = [[
    self:ClearBindings()
    self:Hide()
    self:SetAttribute("pick", nil)
]]

-- Makes the pressed button do what the square "cell" does.
local TAKE = [[
    self:SetAttribute("type", cell:GetAttribute("type"))
    self:SetAttribute("item", cell:GetAttribute("item"))
    self:SetAttribute("spell", cell:GetAttribute("spell"))
    self:SetAttribute("action", cell:GetAttribute("action"))
    self:SetAttribute("macrotext", cell:GetAttribute("macrotext"))
]]

-- Runs before the opening button does anything: open the menu, or use the middle square.
local PRESS = [[
    local grid = self:GetFrameRef("grid")
    self:SetAttribute("type", nil)
    if not grid:IsShown() then
        if grid:GetAttribute("fights") or not PlayerInCombat() then
            grid:RunAttribute("open")
        end
        return
    end
    if grid:GetAttribute("pick") then
        grid:RunAttribute("close")
        return
    end
    local cell = grid:GetFrameRef("cell" .. ((grid:GetAttribute("page") - 1) * 9 + 5))
]] .. TAKE .. [[
    grid:RunAttribute("close")
]]

-- Runs as a direction goes down (aim) and as it is let go (use what is aimed at).
local DIRECT = [[
    local grid = self:GetFrameRef("grid")
    local held = "held-" .. self:GetAttribute("direction")
    self:SetAttribute("type", nil)
    if down then
        grid:SetAttribute(held, true)
        grid:RunAttribute("aim")
        return
    end
    -- A key already down when the menu opened (walking, say) is not a choice.
    if not grid:GetAttribute(held) then
        return
    end
    local cell = grid:GetFrameRef("cell" .. ((grid:GetAttribute("page") - 1) * 9 + grid:GetAttribute("cursor")))
    -- "calm": not to be had in a fight (food and water).
    if not cell:GetAttribute("type") or (cell:GetAttribute("calm") and PlayerInCombat()) then
        grid:RunAttribute("reset")
        return
    end
    if grid:GetAttribute("pick") then
        grid:SetAttribute("picked", cell:GetAttribute("number"))
        grid:RunAttribute("close")
        return
    end
]] .. TAKE .. [[
    grid:RunAttribute("close")
]]

-- A, as it is let go: the middle square. Like a direction, it has to have gone down with the menu up.
local MIDDLE = [[
    local grid = self:GetFrameRef("grid")
    self:SetAttribute("type", nil)
    if down then
        grid:SetAttribute("held-a", true)
        return
    end
    if not grid:GetAttribute("held-a") then
        return
    end
    local cell = grid:GetFrameRef("cell" .. ((grid:GetAttribute("page") - 1) * 9 + 5))
    if cell:GetAttribute("calm") and PlayerInCombat() then
        return
    end
]] .. TAKE .. [[
    grid:RunAttribute("close")
]]

-- Shows the page the menu is on, and only that one.
local TURN = [[
    local page = self:GetAttribute("page")
    for i = 1, self:GetAttribute("sheets") do -- the ones it has no use for just now stay hidden
        local sheet = self:GetFrameRef("page" .. i)
        if i == page then
            sheet:Show()
        else
            sheet:Hide()
        end
    end
    self:RunAttribute("reset")
]]

-- A shoulder pressed while the menu is open.
local PAGE = [[
    local grid = self:GetFrameRef("grid")
    local page, pages = grid:GetAttribute("page") + self:GetAttribute("step"), grid:GetAttribute("pages")
    if page < 1 then
        page = pages
    elseif page > pages then
        page = 1
    end
    grid:SetAttribute("page", page)
    grid:RunAttribute("turn")
]]

-- A tab clicked with the mouse.
local TAB = [[
    local grid = self:GetFrameRef("grid")
    grid:SetAttribute("page", self:GetAttribute("to"))
    grid:RunAttribute("turn")
]]

-- The menu ------------------------------------------------------------------

local function secureButton(name, parent)
    local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("AnyUp")
    return button
end

-- Buttons that close an open menu instead of doing their own thing (the Cancel icon on the bar).
local grids, closers = {}, {}

local function closesMenu(button, grid)
    SecureHandlerWrapScript(button, "OnClick", grid, [[
        if control:IsShown() then
            control:RunAttribute("close")
            return false
        end
    ]])
end

function Standard.CloseMenusWith(button)
    closers[#closers + 1] = button
    for _, grid in ipairs(grids) do
        closesMenu(button, grid)
    end
end

-- Only one menu at a time: each knows the others, and closes them as it opens.
local function introduce(grid)
    for _, other in ipairs(grids) do
        for _, pair in ipairs({ { grid, other }, { other, grid } }) do
            local from, to = pair[1], pair[2]
            local n = (from:GetAttribute("others") or 0) + 1
            from:SetAttribute("others", n)
            SecureHandlerSetFrameRef(from, "other" .. n, to)
        end
    end
    grids[#grids + 1] = grid
end

-- The picture and name of what is in a place on the pet bar.
local function petLook(slot)
    local name, texture, isToken = GetPetActionInfo(slot)
    if isToken then
        return _G[texture], _G[name]
    end
    return texture, name
end

-- A menu is a table:
--   name     the button that opens it, for "/click name" in a macro
--   title    what it is called; titles names each page if there are several
--   empty    added to the heading when a page has nothing; empties, one per page
--   icon     the picture in the window's corner; tabs, one picture per page
--   collect  returns the pages: pages[p][1..9] = { type = "item" | "spell" | "pet" | "macro", value,
--            icon, id, label, command, calm }. No type is a square that only shows. label is written
--            under the square; calm is greyed out and does nothing in a fight. titles names as many
--            pages as there can be; the menu has as many as this returns, and no tabs for just one.
--   again    a binding the opening keys (againKeys) get while the menu is open: the Game Menu
--   fights         true if it opens in combat
--   needsPet       true if the first page is no use without a pet
--   plainTurns     true if pages turn only with no trigger held, for a menu opened by trigger and
--                  shoulder: with the trigger held that shoulder is still "the same button again"
--   closesOnFight  true if it closes when a fight starts
-- Returns what refreshes and repaints it. Call only out of combat.
function Standard.CreateGrid(menu)
    local name = menu.name
    local titles = menu.titles or { menu.title }
    local empties = menu.empties or { menu.empty }
    local grid = CreateFrame("Frame", name .. "Menu", UIParent, "SecureHandlerStateTemplate")
    grid:SetFrameStrata("DIALOG")
    local about = Standard.DPad(not menu.large)
    local TITLE = Standard.TITLE_TAB
    local middleX, middleY = about.plate / 2, TITLE + about.plate / 2 -- of the D-pad, from the top left
    grid:SetSize(about.plate, about.plate + TITLE)
    grid:SetPoint("CENTER", UIParent, "CENTER", 0, -40)
    grid:EnableMouse(true)
    grid:Hide()
    local under = CreateFrame("Frame", nil, grid)
    under:SetAllPoints()
    under:SetFrameLevel(grid:GetFrameLevel() + 4) -- under the squares, over the titles' tabs
    Standard.DPadPlate(under, about):SetPoint("CENTER", under, "TOPLEFT", middleX, -middleY)

    -- Short: the shoulders' pictures are by the tabs, not here.
    local prompts = { { "dpad", word = menu.again and "Open" or "Use" } }
    if menu.again then
        prompts[#prompts + 1] = { "a", word = "Game menu" }
    elseif menu.middle then
        prompts[#prompts + 1] = { "a", word = "Middle" }
    end
    prompts[#prompts + 1] = { "b", word = "Close" }
    local bar = Standard.PromptBar(grid)
    bar:SetPoint("TOP", grid, "BOTTOM", 0, -4)
    bar:Set(prompts, 380)
    bar:SetShown(not about.small) -- icons only: no bar, but while a square is being chosen
    grid.bar = bar

    local binds = {}
    local function bind(keys, target, mods)
        for _, mod in ipairs(mods or HELD) do
            for _, key in ipairs(keys) do
                binds[#binds + 1] = ('self:SetBindingClick(true, "%s", "%s", "LeftButton")'):format(mod .. key, target)
            end
        end
    end

    for direction, keys in pairs(DIRECTIONS) do
        local aim = secureButton(name .. direction, UIParent)
        aim:RegisterForClicks("AnyDown", "AnyUp")
        aim:SetAttribute("direction", direction)
        SecureHandlerSetFrameRef(aim, "grid", grid)
        SecureHandlerWrapScript(aim, "OnClick", grid, DIRECT)
        bind(keys, name .. direction)
    end

    local function handler(suffix, keys, body, mods)
        local button = CreateFrame("Button", name .. suffix, UIParent, "SecureHandlerClickTemplate")
        button:RegisterForClicks("AnyDown")
        button:SetAttribute("_onclick", body)
        SecureHandlerSetFrameRef(button, "grid", grid)
        bind(keys, name .. suffix, mods)
        return button
    end
    local SHUT = [[
        local grid = self:GetFrameRef("grid")
        if grid:GetAttribute("pick") then
            grid:SetAttribute("back", true)
        end
        grid:RunAttribute("close")
    ]]
    handler("Cancel", CANCEL, SHUT)
    -- While picking, the middle has a button of its own: no direction points at it.
    handler("Middle", {}, [[
        local grid = self:GetFrameRef("grid")
        local n = (grid:GetAttribute("page") - 1) * 9 + 5
        if grid:GetAttribute("pick") and grid:GetFrameRef("cell" .. n):GetAttribute("type") then
            grid:SetAttribute("picked", n)
            grid:RunAttribute("close")
        end
    ]])
    local middleKeys = {}
    for _, mod in ipairs(HELD) do
        for _, key in ipairs(CONFIRM) do
            middleKeys[#middleKeys + 1] = ('self:SetBindingClick(true, "%s", "%sMiddle", "LeftButton")')
                :format(mod .. key, name)
        end
    end
    if menu.again then
        for _, mod in ipairs(HELD) do
            for _, key in ipairs(menu.againKeys) do
                binds[#binds + 1] = ('self:SetBinding(true, "%s", "%s")'):format(mod .. key, menu.again)
            end
        end
    end
    if menu.again then
        for _, mod in ipairs(HELD) do
            for _, key in ipairs(CONFIRM) do
                binds[#binds + 1] = ('self:SetBinding(true, "%s", "%s")'):format(mod .. key, menu.again)
            end
        end
    else
        local middle = secureButton(name .. "A", UIParent)
        middle:RegisterForClicks("AnyDown", "AnyUp")
        SecureHandlerSetFrameRef(middle, "grid", grid)
        SecureHandlerWrapScript(middle, "OnClick", grid, MIDDLE)
        bind(CONFIRM, name .. "A")
    end
    if not about.small then -- for the mouse; the small ones close as they open, or with Escape
        local close = CreateFrame("Button", name .. "Close", grid, "SecureHandlerClickTemplate")
        close:RegisterForClicks("AnyUp")
        close:SetAttribute("_onclick", SHUT)
        SecureHandlerSetFrameRef(close, "grid", grid)
        Standard.CloseButton(close, grid)
        close:SetPoint("TOPRIGHT", grid, "TOPRIGHT", -2, -TITLE - 2) -- the corner of the plate
    end
    if #titles > 1 then
        local mods = menu.plainTurns and PLAIN or nil
        handler("Previous", PREVIOUS, PAGE, mods):SetAttribute("step", -1)
        handler("Next", NEXT, PAGE, mods):SetAttribute("step", 1)
    end

    local mark = CreateFrame("Frame", nil, grid, "SecureFrameTemplate")
    mark:SetFrameLevel(grid:GetFrameLevel() + 8) -- over the squares' edges, so it glows all round one
    Standard.Glow(mark)
    SecureHandlerSetFrameRef(grid, "mark", mark)

    local cells, headings, tabs, edges = {}, {}, {}, {}
    local pageCount = #titles -- how many it has just now
    local shoulders = #titles > 1 and Standard.ShoulderMarks(grid) or nil
    for p, title in ipairs(titles) do
        local sheet = CreateFrame("Frame", nil, grid, "SecureFrameTemplate")
        sheet:SetAllPoints()
        sheet:SetFrameLevel(grid:GetFrameLevel() + 5)
        SecureHandlerSetFrameRef(grid, "page" .. p, sheet)
        headings[p] = Standard.TitleTab(sheet, grid:GetFrameLevel() + 3, grid, TITLE)
        headings[p]:SetTitle(title)
        local arrows = Standard.DPadArrows(sheet, about, middleX, middleY)
        if #titles > 1 then
            local tab = CreateFrame("Button", name .. "Tab" .. p, grid, "SecureHandlerClickTemplate")
            tab:SetFrameLevel(grid:GetFrameLevel() + 3)
            tab:RegisterForClicks("AnyUp")
            tab:SetAttribute("_onclick", TAB)
            tab:SetAttribute("to", p)
            SecureHandlerSetFrameRef(tab, "grid", grid)
            Standard.MiniTab(tab, grid, TITLE, p, menu.tabs[p], title)
            edges[p] = Standard.MiniSelected(sheet, tab)
            tabs[p] = tab
        end
        for i = 1, 9 do
            local n = (p - 1) * 9 + i
            local cell = secureButton(name .. "Cell" .. n, sheet)
            cell.arrow = arrows[i] -- the four on the cross
            local corner = i % 2 == 1 and i ~= 5
            local size = corner and about.corner or about.cell
            Standard.GridSquare(cell, size)
            cell.name:SetShown(not about.small)
            -- Placed by the middle of its icon and name together.
            local dx, dy = (i - 1) % COLUMNS - 1, math.floor((i - 1) / COLUMNS) - 1
            local step = about.pitch + (corner and about.out or 0)
            cell:SetPoint("TOPLEFT", grid, "TOPLEFT", middleX + dx * step - size / 2,
                -(middleY + dy * step - (size + about.name) / 2))
            cell.count = cell:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            cell.count:SetPoint("BOTTOMRIGHT", -3, 3)
            cell.key = cell:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            cell.key:SetPoint("TOPRIGHT", -3, -4)
            cell.key:SetTextColor(1, 0.82, 0)
            cell:SetScript("OnEnter", function(self)
                local entry = self.entry
                if entry then
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    if entry.type == "item" or entry.counted then
                        GameTooltip:SetHyperlink("item:" .. entry.id)
                    elseif entry.type == "spell" then
                        GameTooltip:SetSpellByID(entry.id or entry.value)
                    elseif entry.type == "pet" then
                        GameTooltip:SetPetAction(entry.value)
                    else
                        GameTooltip:SetText(entry.label, 1, 1, 1)
                    end
                    GameTooltip:Show()
                end
            end)
            cell:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)
            cell:SetAttribute("number", n)
            -- A mouse click on a square uses it and closes the menu.
            SecureHandlerWrapScript(cell, "OnClick", grid, [[
                if control:GetAttribute("pick") then
                    if self:GetAttribute("type") then
                        control:SetAttribute("picked", self:GetAttribute("number"))
                        control:RunAttribute("close")
                    end
                    return false
                end
                if self:GetAttribute("calm") and PlayerInCombat() then
                    return false
                end
                return nil, "used"
            ]], [[ control:RunAttribute("close") ]])
            SecureHandlerSetFrameRef(grid, "cell" .. n, cell)
            cells[n] = cell
        end
    end

    grid:SetAttribute("page", 1)
    grid:SetAttribute("pages", #titles)
    grid:SetAttribute("sheets", #titles)
    grid:SetAttribute("mark", MARK)
    grid:SetAttribute("aim", AIM)
    grid:SetAttribute("reset", RESET)
    grid:SetAttribute("turn", TURN)
    grid:SetAttribute("close", CLOSE)
    grid:SetAttribute("fights", menu.fights or nil)
    grid:SetAttribute("open", [[
        for i = 1, self:GetAttribute("others") or 0 do
            local other = self:GetFrameRef("other" .. i)
            if other:IsShown() then
                other:RunAttribute("close")
            end
        end
        self:SetAttribute("page", 1)
        self:RunAttribute("turn")
        self:Show()
    ]] .. table.concat(binds, "\n") .. '\nif self:GetAttribute("pick") then\n'
        .. table.concat(middleKeys, "\n") .. "\nend")
    if menu.closesOnFight then
        -- Close if a fight starts, so 1-4 go straight back to the action bar.
        grid:SetAttribute("_onstate-fight", [[ if newstate == "yes" then self:RunAttribute("close") end ]])
        RegisterStateDriver(grid, "fight", "[combat] yes; no")
    end

    -- Never seen: a macro or an icon on an action bar clicks it.
    local opener = secureButton(name, UIParent)
    SecureHandlerSetFrameRef(opener, "grid", grid)
    SecureHandlerWrapScript(opener, "OnClick", grid, PRESS)

    introduce(grid)
    Standard.OneAtATime(grid, function()
        if not InCombatLockdown() then
            SecureHandlerExecute(grid, [[ self:RunAttribute("close") ]])
        end
    end)
    for _, button in ipairs(closers) do
        closesMenu(button, grid)
    end

    -- Pictures and numbers only, so this is allowed in combat.
    local function paint(fighting)
        if shoulders then
            if pageCount > 1 then
                shoulders:Place(tabs[1], tabs[pageCount]) -- the pictures follow whichever controller is in use
            else
                shoulders:Hide()
            end
        end
        for p in ipairs(titles) do
            if edges[p] then -- no tabs for one page, so no edge round one either
                edges[p]:SetShown(pageCount > 1)
            end
            local any = false
            for i = 1, 9 do
                local cell = cells[(p - 1) * 9 + i]
                local entry = cell.entry
                local icon, label, count
                if entry then
                    icon, label = entry.icon, entry.label
                    if entry.type == "pet" then
                        icon, label = petLook(entry.value)
                    end
                    count = (entry.type == "item" or entry.counted) and C_Item.GetItemCount(entry.id) or nil
                end
                local resting = entry and entry.calm and fighting
                any = any or (icon ~= nil and entry.type ~= nil)
                cell.icon:SetTexture(icon)
                cell.icon:SetDesaturated(count == 0 or resting or false) -- none left, or not in a fight
                cell.icon:SetAlpha(resting and 0.4 or 1)
                cell.name:SetText(icon and label or "")
                cell.key:SetText(entry and entry.command and Standard.WindowKey(entry.command) or "")
                cell.count:SetText(count and count > 1 and tostring(count) or "")
                -- An arrow is bright where that way does something.
                if cell.arrow then
                    cell.arrow:SetAlpha(icon ~= nil and entry.type ~= nil and 1 or 0.25)
                end
            end
            if p == 1 and menu.needsPet and not UnitExists("pet") then
                any = false
            end
            headings[p]:SetTitle(any and titles[p] or titles[p] .. ": " .. empties[p])
        end
    end

    local picking -- who is waiting for a square, and the prompts meanwhile
    local choose = { { "dpad", word = "Bind" }, menu.middle and { "a", word = "Middle" } }
    choose[#choose + 1] = { "b", word = "Back" }

    local function refresh(fighting)
        if not InCombatLockdown() then
            bar:Set(picking and choose or prompts, 380) -- the pictures follow whichever controller is in use
            bar:SetShown(not about.small or picking ~= nil)
            local pages = menu.collect()
            pageCount = #pages
            grid:SetAttribute("pages", pageCount)
            for p, tab in pairs(tabs) do
                tab:SetShown(p <= pageCount and pageCount > 1)
            end
            for n, cell in ipairs(cells) do
                local page = pages[math.floor((n - 1) / 9) + 1] or {}
                local entry = page[(n - 1) % 9 + 1] or (n % 9 == 5 and CANCELS or nil)
                local kind = entry and entry.type
                cell.entry = entry
                cell:SetAttribute("type", kind)
                cell:SetAttribute("item", kind == "item" and entry.value or nil)
                cell:SetAttribute("spell", kind == "spell" and entry.value or nil)
                cell:SetAttribute("action", kind == "pet" and entry.value or nil)
                cell:SetAttribute("macrotext", kind == "macro" and entry.value or nil)
                cell:SetAttribute("calm", entry and entry.calm or nil)
            end
        end
        paint(fighting)
    end

    -- Opens the menu to choose a square without using it. done(entry): the square chosen, or nil if the
    -- menu was backed out of; not called if it was closed some other way.
    local function pick(done)
        if InCombatLockdown() then
            return
        end
        picking = done
        bar:Set(choose, 380)
        bar:SetShown(true)
        SecureHandlerExecute(grid, [[
            self:SetAttribute("picked", nil)
            self:SetAttribute("back", nil)
            self:SetAttribute("pick", true)
            self:RunAttribute("open")
        ]])
    end
    grid:HookScript("OnHide", function()
        local done = picking
        if not done then
            return
        end
        picking = nil
        local n, back = grid:GetAttribute("picked"), grid:GetAttribute("back")
        local entry = n and cells[n].entry
        if not InCombatLockdown() then
            bar:Set(prompts, 380)
            bar:SetShown(not about.small)
        end
        if entry or back then
            C_Timer.After(0, function() done(entry) end) -- once the menu has finished closing
        end
    end)

    return { refresh = refresh, paint = paint, frame = grid, middleCell = cells[5], pick = pick }
end

local function spread(list, order)
    local squares = {}
    for i, square in ipairs(order) do
        squares[square] = list[i]
    end
    return squares
end

-- The game's menus ----------------------------------------------------------

-- One of the game's menus, or one of ours, as something to put on a square or a bar. click: the
-- game's own button for it. command: its key binding, whose key is shown beside it.
-- What a command of ours does, for the window that puts it on a button (Actions.lua).
Standard.ABOUT = {}

local function shortcut(title, click, icon, command)
    Standard.ABOUT["/click " .. click] = "Opens " .. title .. "."
    return { id = "menu-" .. title, title = title, macro = title, body = "/click " .. click,
        icon = icon, command = command }
end

local CHARACTER = shortcut("Character", "CharacterMicroButton", "INV_Chest_Chain", "TOGGLECHARACTER0")
local TALENTS = shortcut("Talents", "TalentMicroButton", "Ability_Marksmanship", "TOGGLETALENTS")
local SPELLBOOK = shortcut("Spellbook", "StandardSpellbookButton", "INV_Misc_Book_09", "TOGGLESPELLBOOK")
local PROFESSIONS = shortcut("Professions", "ProfessionMicroButton", "INV_SideTab_Professions_c60",
    "TOGGLEPROFESSIONBOOK")
local LEGACY = shortcut("Legacy", "LegacyMicroButton", "INV_Shield_06")
local QUESTS = shortcut("Quest log", "QuestLogMicroButton", "INV_Misc_Map_01", "TOGGLEQUESTLOG")
local GUILD = shortcut("Guild", "GuildMicroButton", "INV_Shirt_GuildTabard_01", "TOGGLEGUILDTAB")
local FINDER = shortcut("Group finder", "LFDMicroButton", "INV_Misc_GroupNeedMore", "TOGGLEGROUPFINDER")
local COLLECTIONS = shortcut("Collections", "CollectionsMicroButton", "Ability_Mount_RidingHorse",
    "TOGGLECOLLECTIONS")
local SHOP = shortcut("Shop", "StoreMicroButton", "INV_Misc_Coin_01")
local BAGS = shortcut("Bags", "MainMenuBarBackpackButton", "INV_Misc_Bag_08", "OPENALLBAGS")
-- The game's social button by the chat: friends, who and ignore.
local SOCIAL = shortcut("Social", "QuickJoinToastButton", "INV_Letter_15", "TOGGLEFRIENDSTAB")
-- Your own menu: loot method and threshold as party leader, and leaving the group.
local GROUP = shortcut("Party", "StandardSelfButton", "INV_Misc_Coin_02")
local MOVE = shortcut("Edit actions", "StandardEditBarsButton", "Trade_Engineering")
Standard.ABOUT[GROUP.body] = "Your own menu: loot method, loot threshold and leaving the group."
Standard.ABOUT[MOVE.body] = "Moves what is on your action bars, with no dragging."

-- Everything here can be dragged from the Standard actions window.
Standard.shortcuts = { CHARACTER, SPELLBOOK, TALENTS, PROFESSIONS, LEGACY, QUESTS, GUILD, FINDER,
    COLLECTIONS, SHOP, BAGS, SOCIAL, GROUP, MOVE }

local function menuSquare(item)
    return { type = "macro", value = item.body, icon = "Interface\\Icons\\" .. item.icon,
        label = item.title, command = item.command }
end

local function menuPages()
    -- The middle only shows: the game's Game Menu cannot be pressed for you. Start again is the
    -- game's own key for it, and for the mouse the game's own button lies over this square.
    local game = { icon = "Interface\\Icons\\INV_Misc_Gear_01", label = "Game menu" }
    return {
        { [1] = menuSquare(PROFESSIONS), [2] = menuSquare(CHARACTER), [3] = menuSquare(SOCIAL),
          [4] = menuSquare(SPELLBOOK), [5] = game, [6] = menuSquare(TALENTS),
          [7] = menuSquare(GUILD), [8] = menuSquare(QUESTS), [9] = menuSquare(FINDER) },
        { [1] = menuSquare(GROUP), [2] = menuSquare(LEGACY), [3] = menuSquare(MOVE),
          [4] = menuSquare(COLLECTIONS), [5] = game, [6] = menuSquare(SHOP) },
    }
end

-- Target icons -----------------------------------------------------------------

-- The icon a party leader puts on the target: skull and cross up and left, as they are used most, and
-- the middle takes it off.
local ICON_NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local ICON_AT = { [2] = 8, [4] = 7, [6] = 6, [8] = 5, [1] = 4, [3] = 3, [7] = 2, [9] = 1 }
Standard.ABOUT["/tm 0"] = "Takes the icon off your target."
for n, name in ipairs(ICON_NAMES) do
    Standard.ABOUT["/tm " .. n] = "Puts the " .. name:lower() .. " icon on your target."
end

local function markerPages()
    local none = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
    -- file: the game's number for that picture, which a macro can carry
    local page = { [5] = { type = "macro", value = "/tm 0", label = "No icon", icon = none, file = 130775 } }
    for square, n in pairs(ICON_AT) do
        page[square] = { type = "macro", value = "/tm " .. n, label = ICON_NAMES[n],
            icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n, file = 137000 + n }
    end
    return { page }
end

-- Emotes ------------------------------------------------------------------------

-- Sitting is down: the triggers and down open the menu, and down again sits you.
local EMOTE_LIST = {
    [1] = { "Thank", "/thank", "Spell_Holy_PrayerOfHealing" },
    [2] = { "Wave", "/wave", "Spell_Holy_LayOnHands" },
    [3] = { "Laugh", "/laugh", "Spell_Shadow_Charm" },
    [4] = { "Dance", "/dance", "INV_Misc_Drum_01" },
    [6] = { "Cheer", "/cheer", "Ability_Warrior_BattleShout" },
    [7] = { "Bow", "/bow", "INV_Crown_01" },
    [8] = { "Sit", "/sit", "INV_Misc_Pelt_Wolf_01" },
    [9] = { "Sleep", "/sleep", "Spell_Nature_Sleep" },
}

for _, emote in pairs(EMOTE_LIST) do
    Standard.ABOUT[emote[2]] = "An emote: " .. emote[1]:lower() .. "."
end

local function emotePages()
    local page = {}
    for square, emote in pairs(EMOTE_LIST) do
        page[square] = { type = "macro", value = emote[2], label = emote[1],
            icon = "Interface\\Icons\\" .. emote[3], file = emote[3] }
    end
    return { page }
end

-- Consumables ------------------------------------------------------------------

-- Spells that items cast, to get their names in any language. Food and drink that leave a buff
-- ("well fed") have spells of their own.
local EATING, DRINKING, HEALING, MANA = 433, 430, 439, 437
local BUFF_EATING, BUFF_DRINKING = 1249506, 1249906
-- The game's item class, and the kinds of it.
local CONSUMABLE, EXPLOSIVE, POTION, ELIXIR, FLASK, SCROLL, BANDAGE = 0, 0, 1, 2, 3, 4, 7
-- Filed as explosives but not a bomb to throw at an enemy: lock charges, a sapper charge (it hurts
-- you too), a land mine, a flash bomb (only frightens beasts), a candle, a teleporter, an outfit.
local NOT_BOMBS = { [4367] = true, [4398] = true, [18594] = true, [10646] = true, [4395] = true,
    [4852] = true, [21713] = true, [260830] = true, [244231] = true }
-- Bandages mostly share one item level and need no character level, so these are ranked by the First
-- Aid skill each needs. Ones not listed (battleground bandages) come after all of these.
local BANDAGE_SKILL = { [1251] = 1, [2581] = 20, [3530] = 50, [3531] = 75, [6450] = 100, [6451] = 125,
    [8544] = 150, [8545] = 175, [14529] = 200, [14530] = 225, [23684] = 226 }

local function strongest(a, b)
    if a.level ~= b.level then
        return a.level > b.level
    end
    return a.id < b.id
end

local function bestFirst(a, b)
    if a.needed ~= b.needed then
        return a.needed > b.needed
    end
    return strongest(a, b)
end

local function bestBandage(a, b)
    local first, second = BANDAGE_SKILL[a.id] or 0, BANDAGE_SKILL[b.id] or 0
    if first ~= second then
        return first > second
    end
    return bestFirst(a, b)
end

-- Rogue poisons, the ranks of each from worst to best.
local POISONS = {
    { name = "Instant", short = "Instant", ids = { 6947, 6949, 6950, 8926, 8927, 8928 } },
    { name = "Deadly", short = "Deadly", ids = { 2892, 2893, 8984, 8985, 20844 } },
    { name = "Crippling", short = "Crippling", ids = { 3775, 3776 } },
    { name = "Mind-numbing", short = "Mind", ids = { 5237, 6951, 9186 } },
    { name = "Wound", short = "Wound", ids = { 10918, 10920, 10921, 10922 } },
}
local HANDS = { { slot = 16, short = "MH", title = "Main hand" }, { slot = 17, short = "OH", title = "Off hand" } }

-- Whether this character can use it. The game's tooltip writes what is missing in red: a level, a
-- class, or a profession's skill (a bandage needs First Aid, a bomb Engineering).
local function usable(id)
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID(id)
    for _, line in ipairs(data and data.lines or {}) do
        local colour = line.leftColor
        if colour and colour.r > 0.9 and colour.g < 0.2 and colour.b < 0.2 then
            return false
        end
    end
    return true
end

-- What a consumable is for: "food", "drink", "health", "mana", "bandage", "potion", "elixir",
-- "scroll" or "bomb", and nothing for anything else. The second answer is true for food and drink
-- that leave no buff.
local function kindOf(id, spell, class, subclass)
    if spell == C_Spell.GetSpellName(EATING) then
        return "food", true
    elseif spell == C_Spell.GetSpellName(BUFF_EATING) then
        return "food"
    elseif spell == C_Spell.GetSpellName(DRINKING) then
        return "drink", true
    elseif spell == C_Spell.GetSpellName(BUFF_DRINKING) then
        return "drink"
    elseif class ~= CONSUMABLE then
        return nil
    elseif subclass == POTION then
        return spell == C_Spell.GetSpellName(HEALING) and "health"
            or spell == C_Spell.GetSpellName(MANA) and "mana" or "potion"
    elseif subclass == ELIXIR or subclass == FLASK then
        return "elixir"
    elseif subclass == SCROLL then
        return "scroll"
    elseif subclass == BANDAGE then
        return "bandage"
    elseif subclass == EXPLOSIVE and not NOT_BOMBS[id] then
        return "bomb"
    end
end

-- The same for any item, usable or not. Healthstones count as healing.
local HEALTHSTONE = 6262
function Standard.ItemKind(id)
    local spell = C_Item.GetItemSpell(id)
    if not spell then
        return nil
    elseif spell == C_Spell.GetSpellName(HEALTHSTONE) then
        return "health"
    end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    return (kindOf(id, spell, class, subclass))
end

-- What is in the bags that this character can use, sorted into lists, best first. Also returns
-- every such item by its id.
local function inBags()
    local level = UnitLevel("player")
    local seen, carried = {}, {}
    local have = { food = {}, water = {}, health = {}, mana = {}, bandages = {}, potions = {},
        elixirs = {}, scrolls = {}, plainFood = {}, plainWater = {}, bombs = {} }
    local lists = { food = "food", drink = "water", health = "health", mana = "mana", bandage = "bandages",
        potion = "potions", elixir = "elixirs", scroll = "scrolls", bomb = "bombs" }
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and not seen[id] then
                seen[id] = true
                local spell = C_Item.GetItemSpell(id)
                local title, _, _, itemLevel, needed, _, _, _, _, icon, _, class, subclass = C_Item.GetItemInfo(id)
                if spell and icon and (needed or 0) <= level and usable(id) then
                    local entry = { type = "item", value = "item:" .. id, icon = icon, id = id, label = title,
                        needed = needed or 0, level = itemLevel or 0 }
                    carried[id] = entry
                    local function into(list)
                        list[#list + 1] = entry
                    end
                    local kind, plain = kindOf(id, spell, class, subclass)
                    if kind == "food" or kind == "drink" then
                        entry.calm = true
                        if plain then into(kind == "food" and have.plainFood or have.plainWater) end
                    end
                    if kind then
                        into(have[lists[kind]])
                    end
                end
            end
        end
    end
    for name, list in pairs(have) do
        -- Bombs are limited by Engineering, not level, so only their item level tells them apart.
        table.sort(list, name == "bombs" and strongest or name == "bandages" and bestBandage or bestFirst)
    end
    return have, carried
end

-- The best rank of a kind of poison in the bags.
local function bestPoison(carried, kind)
    for i = #kind.ids, 1, -1 do
        if carried[kind.ids[i]] then
            return carried[kind.ids[i]]
        end
    end
end

-- The one of each kind to use. Food and drink that leave a buff are kept for when there is nothing
-- plainer. The Best page and the single buttons both go by this.
local function picks(have)
    return { food = have.plainFood[1] or have.food[1], water = have.plainWater[1] or have.water[1],
        health = have.health[1], mana = have.mana[1], bandages = have.bandages[1], bombs = have.bombs[1] }
end

-- The ones that can each be a single button (see Actions.lua).
Standard.consumables = {
    { use = "food", id = "use-food", title = "Food", macro = "Food", icon = "INV_Misc_Food_15" },
    { use = "water", id = "use-water", title = "Water", macro = "Water", icon = "INV_Drink_07" },
    { use = "bandages", id = "use-bandage", title = "Bandage", macro = "Bandage",
      icon = "INV_Misc_Bandage_12" },
    { use = "health", id = "use-health", title = "Health pot", macro = "Health pot", icon = "INV_Potion_54" },
    { use = "mana", id = "use-mana", title = "Mana pot", macro = "Mana pot", icon = "INV_Potion_76" },
}
-- A bomb is thrown rather than consumed, so it stands apart and is in no menu.
Standard.bomb = { use = "bombs", id = "use-bomb", title = "Bomb", macro = "Bomb", icon = "INV_Misc_Bomb_05" }

-- A rogue's poisons as single buttons, one for each kind on each hand.
Standard.poisons = {}
for _, hand in ipairs(HANDS) do
    for i, kind in ipairs(POISONS) do
        local label = kind.short .. " " .. hand.short
        Standard.poisons[#Standard.poisons + 1] = { use = "poison" .. i, hand = hand.slot, kind = i,
            id = "use-poison" .. i .. "-" .. hand.slot, title = label, macro = label, icon = "Ability_Poisons" }
    end
end

-- The best item of each of those kinds in the bags: use -> item id.
function Standard.BestItems()
    local have, carried = inBags()
    local best = {}
    for use, entry in pairs(picks(have)) do
        best[use] = entry.id
    end
    for i, kind in ipairs(POISONS) do
        local entry = bestPoison(carried, kind)
        best["poison" .. i] = entry and entry.id
    end
    return best
end

-- The same item with a name under it.
local function named(entry, label)
    if not entry then
        return nil
    end
    local copy = {}
    for key, value in pairs(entry) do
        copy[key] = value
    end
    copy.label = label
    return copy
end

-- Each row is { list, squares it fills, best first }. What does not fit its row goes in any square
-- left over, but never the middle.
local function rows(...)
    local squares, spare = {}, {}
    for r = 1, select("#", ...) do
        local row = select(r, ...)
        local list, order = row[1], row[2]
        for i, entry in ipairs(list) do
            if order[i] then
                squares[order[i]] = entry
            else
                spare[#spare + 1] = entry
            end
        end
    end
    for _, square in ipairs(AROUND) do
        if not squares[square] and spare[1] then
            squares[square] = table.remove(spare, 1)
        end
    end
    return squares
end

-- Best: food up, water down, health left, mana right, bandage in the middle.
-- Recovery: a row each of food, bandages and water, the best of each in the middle column.
-- Buffs: potions on top, elixirs left and right, scrolls below, and a cancel in the middle.
local function consumablePages()
    local have = inBags()
    local pick = picks(have)
    return {
        { [2] = named(pick.food, "Food"), [4] = named(pick.health, "Health"),
          [5] = named(pick.bandages, "Bandage"),
          [6] = named(pick.mana, "Mana"), [8] = named(pick.water, "Water") },
        rows({ have.food, { 2, 1, 3 } }, { have.bandages, { 5, 4, 6 } }, { have.water, { 8, 7, 9 } }),
        rows({ have.potions, { 2, 1, 3 } }, { have.elixirs, { 4, 6 } }, { have.scrolls, { 8, 7, 9 } }),
    }
end

-- Poisons ---------------------------------------------------------------------

-- A square for each kind of poison carried, which puts it on that hand's weapon.
local function poisonPage(hand)
    return function()
        local _, carried = inBags()
        local list = {}
        for _, kind in ipairs(POISONS) do
            local entry = bestPoison(carried, kind)
            if entry then
                local single
                for _, item in ipairs(Standard.poisons) do
                    if item.hand == hand.slot and item.title == kind.short .. " " .. hand.short then
                        single = item
                    end
                end
                list[#list + 1] = { type = "macro", value = "/use " .. entry.value .. "\n/use " .. hand.slot,
                    icon = entry.icon, id = entry.id, counted = true, label = kind.name, single = single }
            end
        end
        return spread(list, AROUND)
    end
end

-- Pets ----------------------------------------------------------------------

-- A pet order by the game's own slash command, which works whether or not it is on the pet bar.
local function slash(command)
    return _G["SLASH_" .. command .. "1"] or "/" .. command:lower():gsub("_", "")
end

local function order(label, icon, ...)
    local lines = {}
    for i = 1, select("#", ...) do
        lines[i] = slash((select(i, ...)))
    end
    local value = table.concat(lines, "\n")
    Standard.ABOUT[value] = "An order to your pet: " .. label:lower() .. "."
    -- Named for the pet on the bar and among the macros: you have a Follow, an Attack and an Assist of
    -- your own.
    return { type = "macro", value = value, label = label, macro = "Pet " .. label:lower(),
        icon = "Interface\\Icons\\" .. icon, file = icon }
end

-- The four commands on the cross, the four stances on the corners; stopping on the left, going on
-- the right.
local function petOrders()
    return { {
        [1] = order("Passive", "Ability_Seal", "PET_PASSIVE"),
        [2] = order("Move to", "Ability_Hunter_Pet_Goto", "PET_MOVE_TO"),
        [3] = order("Defensive", "Ability_Defend", "PET_DEFENSIVE"),
        [4] = order("Follow", "Ability_Tracking", "PET_FOLLOW"),
        [6] = order("Attack", "Ability_GhoulFrenzy", "PET_ATTACK"),
        [7] = order("Assist", "Ability_Hunter_Pet_Assist", "PET_ASSIST"),
        [8] = order("Stay", "Spell_Nature_TimeStop", "PET_STAY"),
        [9] = order("Aggressive", "Ability_Racial_BloodRage", "PET_AGGRESSIVE"),
    } }
end

-- By their first ranks.
local MEND_PET, HEALTH_FUNNEL, FEED_PET = 136, 755, 6991

-- A square for a spell, if this character has learned it. Cast by name, so the best rank is used.
local function learned(spellID)
    local name = spellID and C_Spell.GetSpellName(spellID)
    local info = name and C_Spell.GetSpellInfo(name)
    if info then
        return { type = "spell", value = name, id = info.spellID, icon = info.iconID, label = name }
    end
end

-- The places on the pet bar that hold abilities, never an order or a stance: its four usual ones,
-- unless an order has been dragged there, and any other that has an ability dragged to it.
local function abilityPlaces()
    local places = {}
    for slot = 1, 10 do
        local name, _, isOrder = GetPetActionInfo(slot)
        if not isOrder and (name or (slot >= 4 and slot <= 7)) then
            places[#places + 1] = slot
        end
    end
    return places
end

-- Up: heal the pet. Down: the pet's first ability (the first on its bar). Left: stop, passive and
-- follow. Right: go, assist and attack. Corners: its other abilities, and Feed Pet. A pet square
-- points at a place on the pet bar, so it follows whatever pet is out, even one summoned in a fight.
local function petSkills()
    local places = abilityPlaces()
    local function ability(n)
        return places[n] and { type = "pet", value = places[n] }
    end
    return {
        [1] = ability(2),
        [2] = learned(MEND_PET) or learned(HEALTH_FUNNEL),
        [3] = ability(3),
        [4] = order("Stop", "Ability_Seal", "PET_PASSIVE", "PET_FOLLOW"),
        [6] = order("Go", "Ability_GhoulFrenzy", "PET_ASSIST", "PET_ATTACK"),
        [7] = ability(4),
        [8] = ability(1),
        [9] = learned(FEED_PET),
    }
end

-- Stances, forms, auras, aspects and totems --------------------------------------

-- One page of spells already known, a square each however many ranks there are. The game's lists
-- are not in rank order, so each is cast by name, which takes the best rank.
local function spellPage(ids)
    local list, seen = {}, {}
    for _, spellID in ipairs(ids) do
        local name = C_Spell.GetSpellName(spellID)
        if name and not seen[name] then
            seen[name] = true
            list[#list + 1] = learned(spellID)
                or { type = "spell", value = name, id = spellID, icon = C_Spell.GetSpellTexture(spellID), label = name }
        end
    end
    return spread(list, AROUND)
end

-- The lists the game's own dropdowns use for them: one or more on a page.
local function flyoutPage(...)
    local ids = {}
    for f = 1, select("#", ...) do
        local id = select(f, ...)
        local _, _, slots = GetFlyoutInfo(id)
        for i = 1, slots or 0 do
            local spellID, override, known = GetFlyoutSlotInfo(id, i)
            if known then
                ids[#ids + 1] = (override and override ~= 0) and override or spellID
            end
        end
    end
    return spellPage(ids)
end

-- Spells the game has no dropdown for, by one rank of each. A warlock can have one bane and one
-- curse on a target at once, so they are two groups.
local SEALS = { 20154, 20162, 20375, 20164, 20165, 20166, 20163, 407798 }
local BANES = { 980, 603, 1225228 }
local CURSES = { 702, 704, 1714, 18223, 440892 }
local WEAPON_BUFFS = { 8017, 8024, 8033, 8232 }
local RESISTANCES = { 19891, 19888, 19876 } -- fire, frost, shadow
local ARMORS = { 168, 7302, 6117 } -- frost, ice, mage
local CONJURES = { 5504, 587, 759, 3552, 10053, 10054 } -- water, food, the four mana gems
local STONES = { 6201, 693, 2362, 6366 } -- healthstone, soulstone, spellstone, firestone
local STINGS = { 1978, 3034, 3043, 19386 } -- serpent, viper, scorpid, wyvern
local TRAPS = { 13795, 1499, 13809, 13813 } -- immolation, freezing, frost, explosive

local function spellList(ids)
    return function()
        local list = {}
        for _, spellID in ipairs(ids) do
            list[#list + 1] = learned(spellID) -- nothing if not learned
        end
        return spread(list, AROUND)
    end
end

-- The totems of one element, as the game's totem bar lists them: 1 fire, 2 earth, 3 water, 4 air.
local function totemPage(element)
    return spellPage(GetMultiCastTotemSpells and { GetMultiCastTotemSpells(element) } or {})
end

-- A menu's collect, from functions that each make one page.
local function pagesOf(...)
    local makers = { ... }
    return function()
        local pages = {}
        for i, make in ipairs(makers) do
            pages[i] = make()
        end
        return pages
    end
end

local function flyout(...)
    local ids = { ... }
    return function() return flyoutPage(unpack(ids)) end
end

local function totem(element)
    return function() return totemPage(element) end
end

-- Tracking, from class, race or profession: the hunter's, Sense Undead and Demons, and Find Herbs,
-- Minerals, Treasure and Fish. These are every one a character can learn in the game's data for
-- 1.60.1.71619. Each is looked up by name, so Track Humanoids is the hunter's or a cat's.
local TRACKING = { 1494, 19883, 19884, 19885, 19880, 19878, 19882, 19879, 5502, 5500,
    2383, 2580, 2481, 43308 }

local function trackingList()
    local list = {}
    for _, spellID in ipairs(TRACKING) do
        local entry = learned(spellID)
        if entry then
            entry.label = entry.label:gsub("^Track ", ""):gsub("^Find ", "")
            list[#list + 1] = entry
        end
    end
    return list
end

-- Eight to a page, and as many pages as that takes.
local function trackingPages()
    local list, pages = trackingList(), {}
    repeat
        local part = {}
        for i = 1, #AROUND do
            part[i] = table.remove(list, 1)
        end
        pages[#pages + 1] = spread(part, AROUND)
    until not list[1]
    return pages
end

-- Which menus ----------------------------------------------------------------

-- macro, icon: the macro Actions.lua makes for it. slot: the action button the macro starts on.
-- where: how the menu is first reached. Bars.lua puts the menus on Start and consumables on LT + Start.
local START = { name = "StandardStartButton", title = "Menus", titles = { "Menus", "Group and shop" },
    empties = { "none", "none" }, collect = menuPages, fights = true, closesOnFight = true,
    tabs = { "INV_Misc_Book_09", "INV_Misc_Coin_01" }, again = "TOGGLEGAMEMENU", large = true,
    againKeys = { "=", "PADFORWARD" },
    macro = "Menus", icon = "INV_Misc_Gear_01", where = "Start  (=)", group = "menus" }
-- The name is what Bars.lua and Bindings.xml open.
local CONSUMABLES = { name = "StandardFoodButton", title = "Consumables",
    titles = { "Best", "Recovery", "Buffs" },
    empties = { "nothing in your bags", "no food, water or bandages", "none in your bags" },
    tabs = { "INV_Misc_Food_15", "INV_Misc_Bandage_12", "INV_Scroll_03" }, collect = consumablePages,
    fights = true, closesOnFight = true, middle = true, macro = "Consumables", icon = "INV_Misc_Food_15", large = true,
    where = "LT + Start  (Shift+=)", group = "row" }
local MARKERS = { name = "StandardMarkerButton", title = "Target icons", empty = "none", collect = markerPages,
    fights = true, closesOnFight = true, middle = true, macro = "Target icons",
    icon = "INV_Misc_Bone_HumanSkull_01", group = "dpad" }

local EMOTES = { name = "StandardEmoteButton", title = "Emotes", empty = "none", collect = emotePages,
    fights = true, closesOnFight = true, macro = "Emotes", icon = "INV_Misc_Drum_01", group = "dpad",
    slot = "MultiBarRightButton4", where = "LT + RT + D-pad down  (Shift+Alt+4)" }

-- The six shoulder spots, in the order classLayout gives them out.
local SPOTS = {
    { "MultiBarBottomLeftButton9", "LT + LB  (Shift+9)" },
    { "MultiBarBottomLeftButton10", "LT + RB  (Shift+0)" },
    { "MultiBarBottomRightButton9", "RT + LB  (Alt+9)" },
    { "MultiBarBottomRightButton10", "RT + RB  (Alt+0)" },
    { "MultiBarRightButton9", "LT + RT + LB  (Shift+Alt+9)" },
    { "MultiBarRightButton10", "LT + RT + RB  (Shift+Alt+0)" },
}
Standard.SPOTS = SPOTS

-- What a square of a menu is as a button of its own.
local function singleOf(entry)
    if entry.single then -- it says for itself (a poison)
        return entry.single
    end
    if entry.type == "pet" then -- a button of its own casts it by name, whatever place it has on the pet bar
        local texture, name = petLook(entry.value)
        if not name then
            return nil
        end
        return { id = "pet-" .. name, title = name, macro = name, body = "#showtooltip\n/cast " .. name,
            texture = texture, icon = texture }
    end
    if entry.type == "spell" then
        return { id = "spell-" .. entry.id, title = entry.label, spell = entry.id, texture = entry.icon }
    end
    return { id = "macro-" .. entry.label, title = entry.label, macro = entry.macro or entry.label,
        body = entry.value,
        texture = entry.icon, icon = entry.file or "INV_Misc_QuestionMark" }
end
Standard.SingleOf = singleOf

-- A row of a window: a menu, then each thing in it as a button of its own.
local function singles(page)
    local list = {}
    for _, square in ipairs(AROUND) do
        local entry = page[square]
        if entry then
            list[#list + 1] = singleOf(entry)
        end
    end
    return list
end

-- Everyone's, to put on a button. A class may also give it a shoulder (see classLayout).
local TRACKER = { name = "StandardTrackButton", title = "Tracking", titles = { "Tracking", "More tracking" },
    empties = { "nothing to track with", "no more" }, tabs = { "Ability_Tracking", "INV_Misc_Spyglass_03" },
    collect = trackingPages, fights = true, plainTurns = true, macro = "Tracking", icon = "Ability_Tracking",
    group = "dpad", large = true }
TRACKER.rows = function()
    local out = {}
    for p, page in ipairs(trackingPages()) do
        out[p] = { lead = p == 1 and TRACKER or nil, items = singles(page), tray = p > 1 or nil }
    end
    return out
end

-- A page with words its title already says taken off the name under each square ("Curse of
-- Weakness" is "Weakness" among the curses). The tooltip still has it in full.
local function shortened(make, drop)
    return function()
        local page = make()
        for _, entry in pairs(page) do
            for _, words in ipairs(drop) do
                entry.label = entry.label:gsub(words, "")
            end
        end
        return page
    end
end

-- A menu of one page of spells. After make: the words to take off the names.
local function spellGroup(name, title, icon, make, ...)
    local short = shortened(make, { ... })
    local menu = { name = name, title = title, macro = title, icon = icon, empty = "none learned",
        collect = pagesOf(short), fights = true, group = "class" }
    menu.rows = function()
        return { { lead = menu, items = singles(short()) } }
    end
    return menu
end

-- What a class gives out: a page for one player and, where the class has them, one for the group.
local function buffMenu(icon, one, many, groupIcon, ...)
    local first = shortened(one, { ... })
    local menu = { name = "StandardClassBuffButton", title = "Buffs", empty = "none learned",
        collect = pagesOf(first), fights = true, macro = "Buffs", icon = icon, group = "class" }
    local second = many and shortened(many, { ... })
    if second then
        menu.titles, menu.empties = { "Buffs", "Group buffs" }, { "none learned", "none learned" }
        menu.tabs, menu.plainTurns = { icon, groupIcon }, true
        menu.collect = pagesOf(first, second)
    end
    menu.rows = function()
        local out = { { lead = menu, items = singles(first()) } }
        if second then
            out[2] = { items = singles(second()), tray = true }
        end
        return out
    end
    return menu
end

-- Pet skills and pet orders. more: a second page for pet skills, { title, tab picture, maker }.
local function petMenus(more)
    local skills = { name = "StandardPetButton", title = "Pet skills", empty = "no pet out", collect = pagesOf(petSkills),
        needsPet = true, macro = "Pet skills", icon = "Ability_Hunter_BeastTaming", fights = true, group = "class" }
    if more then
        skills.titles, skills.empties = { "Pet skills", more[1] }, { "no pet out", "none learned" }
        skills.tabs = { "Ability_Hunter_BeastTaming", more[2] }
        skills.collect, skills.plainTurns = pagesOf(petSkills, more[3]), true
    end
    return skills, { name = "StandardOrdersButton", title = "Pet orders", empty = "no pet out", collect = petOrders,
        macro = "Pet orders", icon = "Ability_GhoulFrenzy", fights = true, needsPet = true, group = "class" }
end

-- A rogue's poisons for one hand, and a single button for each kind.
local function poisonMenu(hand)
    local title = hand.short .. " Poisons"
    local menu = { name = "Standard" .. hand.short .. "PoisonButton", title = title,
        empty = "no poisons in your bags", collect = pagesOf(poisonPage(hand)), fights = true, macro = title,
        icon = "Ability_Poisons", group = "class" }
    menu.rows = function()
        local row = { lead = menu, items = {} }
        for _, item in ipairs(Standard.poisons) do
            if item.hand == hand.slot then
                row.items[#row.items + 1] = item
            end
        end
        return { row }
    end
    return menu
end

-- A square for any form known: out of it again.
local CASTER = { type = "macro", value = "/cancelform", label = "Caster", file = "INV_Staff_13",
    icon = "Interface\\Icons\\INV_Staff_13" }

local function formPage()
    local page = flyoutPage(262)
    if next(page) then
        for _, square in ipairs(AROUND) do
            if not page[square] then
                local copy = {}
                for key, value in pairs(CASTER) do
                    copy[key] = value
                end
                page[square] = copy
                break
            end
        end
    end
    return page
end

-- One spell with a shoulder to itself: a macro casting it by name, so the best rank is used. It goes
-- on the bar once the spell is learned. better: the spell that takes its place later (Dire Bear).
local function single(title, spellID, better)
    local name = C_Spell.GetSpellName(spellID)
    if not name then
        return nil
    end
    local cast = name
    local improved = better and C_Spell.GetSpellName(better)
    if improved then
        cast = ("[known:%d] %s; %s"):format(better, improved, name)
    end
    return { id = "single-" .. title, title = title, macro = title, body = "#showtooltip\n/cast " .. cast,
        icon = "INV_Misc_QuestionMark", needs = { spellID, better } }
end

local function casterSingle()
    return { id = "single-Caster", title = "Caster", macro = "Caster", body = CASTER.value, icon = CASTER.file,
        needs = { 5487, 9634 } }
end

-- What each class has on the six spots (see SPOTS; a number left out is free), then its menus that
-- have no spot and are only on the Class tab.
local function classLayout(class)
    if class == "WARRIOR" then
        return { single("Battle", 2457), single("Defensive", 71), single("Berserker", 2458),
            buffMenu("Ability_Warrior_BattleShout", spellList({ 6673, 403215 }), nil, nil, " Shout$") },
            { spellGroup("StandardStanceButton", "Stances", "Ability_Warrior_OffensiveStance", flyout(269),
                " Stance$") }
    elseif class == "PALADIN" then
        return { single("Devotion", 465), single("Retribution", 7294), single("Concentration", 19746),
            spellGroup("StandardSealButton", "Seals", "Ability_ThunderBolt", spellList(SEALS),
                "^Seal of the ", "^Seal of "),
            spellGroup("StandardResistButton", "Res Auras", "Spell_Fire_SealOfFire", spellList(RESISTANCES),
                " Resistance Aura$"),
            buffMenu("Spell_Holy_FistOfJustice", flyout(264, 273), flyout(272),
                "Spell_Magic_GreaterBlessingofKings", "^Greater Blessing of ", "^Blessing of ") },
            { spellGroup("StandardAuraButton", "Auras", "Spell_Holy_DevotionAura", flyout(270), " Aura$") }
    elseif class == "HUNTER" then
        local skills, orders = petMenus({ "Pet care", "INV_Misc_Food_14", flyout(267) })
        return { skills, orders,
            spellGroup("StandardAspectButton", "Aspects", "Spell_Nature_RavenForm", flyout(253),
                "^Aspect of the "),
            [5] = TRACKER },
            { spellGroup("StandardStingButton", "Stings", "Ability_Hunter_Quickshot", spellList(STINGS),
                " Sting$"),
            spellGroup("StandardTrapButton", "Traps", "Spell_Frost_ChainsOfIce", spellList(TRAPS), " Trap$") }
    elseif class == "ROGUE" then
        return { poisonMenu(HANDS[1]), poisonMenu(HANDS[2]) }
    elseif class == "PRIEST" then
        return { [6] = buffMenu("Spell_Holy_WordFortitude", spellList({ 1243, 14752, 976, 6346 }),
            spellList({ 21562, 27681, 27683 }), "Spell_Holy_PrayerOfFortitude",
            "^Power Word: ", "^Prayer of ") }
    elseif class == "SHAMAN" then
        return {
            spellGroup("StandardEarthButton", "Earth totems", "Spell_Nature_StoneSkinTotem", totem(2), " Totem$"),
            spellGroup("StandardFireButton", "Fire totems", "Spell_Fire_SearingTotem", totem(1), " Totem$"),
            spellGroup("StandardWaterButton", "Water totems", "INV_Spear_04", totem(3), " Totem$"),
            spellGroup("StandardAirButton", "Air totems", "Spell_Nature_Windfury", totem(4), " Totem$"),
            spellGroup("StandardBuffButton", "Weapon buffs", "Spell_Nature_RockBiter", spellList(WEAPON_BUFFS),
                " Weapon$"),
            buffMenu("Spell_Shadow_DemonBreath", spellList({ 131, 546 })),
        }
    elseif class == "MAGE" then
        return {
            buffMenu("Spell_Holy_MagicalSentry", spellList({ 1459, 1008, 604 }), spellList({ 23028 }),
                "Spell_Holy_ArcaneIntellect"),
            [3] = spellGroup("StandardArmorButton", "Armors", "Spell_Frost_FrostArmor02", spellList(ARMORS),
                " Armor$"),
            [4] = spellGroup("StandardConjureButton", "Conjures", "INV_Misc_Food_11", spellList(CONJURES),
                "^Conjure Mana ", "^Conjure "),
            [5] = spellGroup("StandardTeleportButton", "Teleports", "Spell_Arcane_TeleportStormWind",
                flyout(250, 251), "^Teleport: "),
            [6] = spellGroup("StandardPortalButton", "Portals", "Spell_Arcane_PortalStormWind",
                flyout(248, 249), "^Portal: "),
        }
    elseif class == "WARLOCK" then
        local skills, orders = petMenus()
        return { skills, orders,
            spellGroup("StandardBaneButton", "Banes", "Spell_Shadow_CurseOfSargeras", spellList(BANES), "^Bane of "),
            spellGroup("StandardCurseButton", "Curses", "Spell_Shadow_CurseOfMannoroth", spellList(CURSES),
                "^Curse of the ", "^Curse of "),
            spellGroup("StandardDemonButton", "Demons", "Spell_Shadow_SummonVoidWalker", flyout(259), "^Summon "),
            spellGroup("StandardStoneButton", "Stones", "INV_Stone_04", spellList(STONES), "^Create ") },
            { buffMenu("Spell_Shadow_DemonBreath", spellList({ 5697, 132 })) }
    elseif class == "DRUID" then
        return { single("Bear", 5487, 9634), single("Cat", 768), casterSingle(), single("Moonkin", 24858),
            single("Travel", 783),
            buffMenu("Spell_Nature_Regeneration", spellList({ 1126, 467 }), spellList({ 21849 }),
                "Spell_Nature_GiftoftheWild") },
            { spellGroup("StandardFormButton", "Forms", "Ability_Druid_CatForm", formPage, " Form$") }
    end
    return {}
end

-- This class's menus, and its single spells that start on a shoulder.
local function classButtons(class)
    local spots, others = classLayout(class)
    local menus, alone = {}, {}
    for i, spot in ipairs(SPOTS) do
        local item = spots[i]
        if item then
            item.slot, item.where = spot[1], spot[2]
            local list = item.name and menus or alone
            list[#list + 1] = item
        end
    end
    for _, menu in ipairs(others or {}) do
        menus[#menus + 1] = menu
    end
    return menus, alone
end

-- The rows of the spellbook's Class tab (StandardTrainer), for this character only: the groups of
-- spells first, then tracking, which any class can have, then, sharing a row, the menus with no single
-- buttons (the pet's).
function Standard.ClassRows()
    local out, plain = {}, {}
    for _, menu in ipairs(Standard.menus) do
        if menu.group == "class" then
            if menu.rows then
                for _, row in ipairs(menu.rows()) do
                    out[#out + 1] = row
                end
            else
                plain[#plain + 1] = menu
            end
        end
    end
    local tracking = TRACKER.rows()
    if tracking[1].items[1] then -- nothing to track with, no row
        for _, row in ipairs(tracking) do
            out[#out + 1] = row
        end
    end
    if #plain > 0 then
        out[#out + 1] = { items = plain }
    end
    return out
end

-- So they can also be put on a key in the game's Key Bindings (see Bindings.xml).
_G["BINDING_NAME_CLICK StandardFoodButton:LeftButton"] = "Standard: consumables"

Standard.menus = {} -- this character's menus, once made
Standard.singles = {} -- and its single spells that start on a shoulder

-- Whether any of these has been learned. Nothing to learn is learned.
function Standard.Knows(spells)
    if not spells then
        return true
    end
    for _, spellID in pairs(spells) do
        if learned(spellID) then
            return true
        end
    end
    return false
end
local made = {}

-- Opens one of the menus to choose a square of it, without using it (see pick).
function Standard.PickFrom(menu, done)
    for i, other in ipairs(Standard.menus) do
        if other == menu and made[i] then
            made[i].pick(done)
        end
    end
end

local function build()
    local _, class = UnitClass("player")
    local wanted = { START, CONSUMABLES, MARKERS, EMOTES }
    local menus, alone = classButtons(class)
    if not TRACKER.slot then
        wanted[#wanted + 1] = TRACKER -- no shoulder for it, so it is not among the class's
    end
    for _, menu in ipairs(menus) do
        wanted[#wanted + 1] = menu
    end
    for i, item in ipairs(alone) do
        Standard.singles[i] = item
    end
    for i, menu in ipairs(wanted) do
        made[i] = Standard.CreateGrid(menu)
        Standard.menus[i] = menu
    end

    -- The menus on Start: the game's own Game Menu button goes over the middle for the mouse.
    local start = made[1]
    start.frame:HookScript("OnShow", function()
        Standard.PlaceGameMenuButton(start.middleCell)
    end)

    -- While the Game Menu is up the menus get out of its way, and Start closes it. Keys cannot be
    -- changed in a fight, so there they stay as they are.
    local held = CreateFrame("Frame") -- owns the Start keys meanwhile
    local function release()
        if not InCombatLockdown() then
            ClearOverrideBindings(held)
        end
    end
    GameMenuFrame:HookScript("OnShow", function()
        if InCombatLockdown() then
            return
        end
        for _, mod in ipairs(HELD) do
            for _, key in ipairs(START.againKeys) do
                SetOverrideBinding(held, true, mod .. key, START.again)
            end
        end
        if start.frame:IsShown() then
            SecureHandlerExecute(start.frame, [[ self:RunAttribute("close") ]])
        end
    end)
    GameMenuFrame:HookScript("OnHide", release)
    held:RegisterEvent("PLAYER_REGEN_DISABLED") -- the last moment keys can still be handed back
    held:SetScript("OnEvent", release)
end

local fighting = false
local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED",
    "SPELLS_CHANGED", "PET_BAR_UPDATE", "UNIT_PET", "UPDATE_BINDINGS" }) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_PET" and unit ~= "player" then
        return
    end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        fighting = event == "PLAYER_REGEN_DISABLED"
    end
    if not made[1] then
        if InCombatLockdown() then
            return -- PLAYER_REGEN_ENABLED does it
        end
        build()
    end
    for _, menu in ipairs(made) do
        -- As a fight starts there is nothing to change but the pictures.
        local update = event == "PLAYER_REGEN_DISABLED" and menu.paint or menu.refresh
        update(fighting)
    end
end)
