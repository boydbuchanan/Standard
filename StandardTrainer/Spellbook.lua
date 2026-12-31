-- Standard Trainer: the spellbook.
--   * The first tab is your class's D-pad menus (seals, buffs, auras), each with its spells beside it.
--     Then a tab for each part of the game's spellbook, and one for your pet's.
--   * A or a click on a square casts it. X, a right click or dragging puts it on a button. One of the game's
--     pop-outs cannot be cast from here: it can only be put on a button.
--   * A square that is on a trigger's bar shows that trigger's picture, or both.
--   * "Edit actions" moves what is already on the buttons.
--   * A menu opens as a D-pad over the book, whose squares work the same way. X on the menu's own
--     square puts the whole menu on a button.
--   * Only the highest rank of each spell is shown. Passives are greyed: there is nothing to press.
--   * It opens in place of the game's spellbook: from the menus on Start, the window buttons and the
--     spellbook's keys. The game's own is still a tab of its talents window.

local Standard = _G.Standard
local Squares = Standard.Squares
local BUTTON = "StandardSpellbookButton"
local LINES = 5    -- rows of squares in sight; the rest scrolls
local HEAD = 34    -- the window's title bar, above the squares
local FOOT = 60    -- below them: the setting and the hint
local ROOM = 16    -- above the first row, for a square's glow
local BAR = 26     -- the scroll bar
local CLASS = "INV_Misc_Book_11"

local window
local tabs, sheets = {}, {}
local showing = 1

-- One place in the game's spellbook as a square. Nothing for what is not learned or is a lower rank.
local function entry(slot, bank)
    local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
    local kinds = Enum.SpellBookItemType
    if not info or info.itemType == kinds.FutureSpell or info.isOffSpec
        or C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
        return nil
    end
    return { id = "book-" .. slot, title = info.name, texture = info.iconID, book = { slot, bank },
        spell = info.itemType == kinds.Spell and info.spellID or nil,
        passive = info.isPassive or nil,
        flyout = info.itemType == kinds.Flyout or nil,
        pickup = function() C_SpellBook.PickupSpellBookItem(slot, bank) end }
end

local function entries(first, count, bank)
    local list = {}
    for slot = first, first + count - 1 do
        list[#list + 1] = entry(slot, bank)
    end
    return list
end

-- What each tab holds: { title, icon, rows }.
local function pages()
    local list = {}
    local class = Standard.ClassRows()
    if class[1] then
        list[1] = { title = "Class", icon = CLASS, rows = class }
    end
    local function add(title, icon, items)
        if items[1] then
            list[#list + 1] = { title = title, icon = icon, rows = { { items = items } } }
        end
    end
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if info and not info.shouldHide and not info.offSpecID then
            add(info.name, info.iconID,
                entries(info.itemIndexOffset + 1, info.numSpellBookItems, Enum.SpellBookSpellBank.Player))
        end
    end
    local pet = C_SpellBook.HasPetSpells()
    if pet then
        add("Pet", "Ability_Hunter_BeastTaming", entries(1, pet, Enum.SpellBookSpellBank.Pet))
    end
    return list
end

-- A menu's own D-pad over the spellbook. Its squares are the book's: A uses one, X puts it on a button.
local CLOSE_KEYS = { "PAD2", "7", "ESCAPE" }
local pad

-- The i-th square, numbered as the menus are: 1-9 in reading order.
local function newSlot(i)
    local about = pad.about
    local corner = i % 2 == 1 and i ~= 5
    local step = about.pitch + (corner and about.out or 0)
    -- Placed by the middle of its icon and name together, as in the grid menus.
    local x, y = ((i - 1) % 3 - 1) * step, (1 - math.floor((i - 1) / 3)) * step + about.name / 2
    local size = corner and about.corner or about.cell
    local under = pad:CreateTexture(nil, "ARTWORK") -- shows where there is none
    under:SetAtlas("bags-item-slot64")
    under:SetSize(size, size)
    under:SetPoint("CENTER", pad, "CENTER", x, y)
    under:SetAlpha(0.4)
    local button = Squares.new(pad, size)
    button:SetPoint("CENTER", pad, "CENTER", x, y)
    return button
end

-- Where the glow starts: the middle, or the first square there is going round from the top.
local START_AT = { 5, 2, 6, 8, 4, 1, 3, 9, 7 }

local function fillPad()
    local menu, page = pad.lead.item, pad.selectedTab
    local found = menu.collect()[page] or {}
    local any = false
    for i, button in ipairs(pad.squares) do
        local one = found[i]
        local item = one and one.type and Standard.SingleOf(one)
        button:SetShown(item ~= nil)
        if item then
            Squares.dress(button, item, true)
            any = true
        end
        button.standardStart = false
        if pad.arrows[i] then -- bright where that way has something
            pad.arrows[i]:SetAlpha(item and 1 or 0.25)
        end
    end
    for _, i in ipairs(START_AT) do
        if pad.squares[i]:IsShown() then
            pad.squares[i].standardStart = true
            break
        end
    end
    local title = (menu.titles or { menu.title })[page]
    pad.title:SetTitle(any and title or title .. ": " .. (menu.empties or { menu.empty })[page])
end

local function turnPad(page)
    pad.selectedTab = page
    for p, tab in ipairs(pad.Tabs) do
        tab.selected:SetShown(p == page)
    end
    fillPad()
end

local function buildPad()
    pad = CreateFrame("Frame", "StandardSpellPad", window)
    local about = Standard.DPad() -- the size with names: there is time to read in the book
    pad.about, pad.casts, pad.beside = about, true, pad -- tooltips beside it all, over none
    pad:SetSize(about.plate, about.plate) -- without its shadow
    pad:SetFrameLevel(window:GetFrameLevel() + 700) -- over the window's close button
    pad:SetClampedToScreen(true)
    pad:EnableMouse(true)
    Standard.DPadPlate(pad, about):SetPoint("CENTER")
    pad.arrows = Standard.DPadArrows(pad, about, about.plate / 2, about.plate / 2)
    pad.squares = {}
    for i = 1, 9 do
        pad.squares[i] = newSlot(i)
    end
    pad.title = Standard.TitleTab(pad, window:GetFrameLevel() + 699, pad, 0)
    -- A menu of two pages has its tabs down the right, as the windows do, which the shoulders turn
    -- (Focus.lua).
    pad.Tabs = {}
    for p = 1, 2 do
        local tab = CreateFrame("Button", nil, pad)
        Standard.MiniTab(tab, pad, 0, p, "INV_Misc_QuestionMark", "")
        tab.selected = Standard.TabSelected(tab, tab)
        tab:SetScript("OnClick", function() turnPad(p) end)
        pad.Tabs[p] = tab
    end
    pad.shoulders = Standard.ShoulderMarks(pad)
    local close = CreateFrame("Button", "StandardSpellPadClose", pad) -- never seen: B clicks it
    close:SetScript("OnClick", function() pad:Hide() end)
    pad.CloseButton = close
    -- While it is up, B closes it alone and leaves the book.
    pad:HookScript("OnShow", function()
        for _, key in ipairs(CLOSE_KEYS) do
            SetOverrideBindingClick(pad, true, key, "StandardSpellPadClose")
        end
    end)
    pad:SetScript("OnHide", function()
        if not InCombatLockdown() then
            ClearOverrideBindings(pad)
        end
        Standard.Light(pad.lead)
    end)
    pad:Hide()
end

local function closePad()
    if pad then
        pad:Hide()
    end
end

-- lead: the menu's square in the book. Pressing it again closes the D-pad.
local function openPad(lead)
    if pad and pad:IsShown() and pad.lead == lead then
        pad:Hide()
        return
    end
    if not pad then
        buildPad()
    end
    pad:Hide()
    local count = #lead.item.collect()
    pad.lead, pad.numTabs = lead, count
    for p, tab in ipairs(pad.Tabs) do
        tab:SetShown(count > 1)
        if count > 1 then
            Standard.TabPicture(tab, lead.item.tabs[p], lead.item.titles[p])
        end
    end
    pad:ClearAllPoints()
    pad:SetPoint("CENTER", lead, "CENTER")
    if count > 1 then
        pad.shoulders:Place(pad.Tabs[1], pad.Tabs[2])
    else
        pad.shoulders:Hide()
    end
    turnPad(1)
    pad:Show()
end

local function turn(n)
    showing = math.min(math.max(n, 1), math.max(window.numTabs, 1))
    window.selectedTab = showing
    for i, sheet in ipairs(sheets) do
        sheet:SetShown(i == showing)
    end
    window.art:SetTitle(window.titles[showing] or "Spellbook")
end

-- The page a tab shows: squares on a frame that scrolls.
local function newSheet(t)
    local sheet = CreateFrame("Frame", nil, window)
    sheet:SetAllPoints()
    sheet:SetFrameLevel(window:GetFrameLevel() + 5)
    local scroll = CreateFrame("ScrollFrame", nil, sheet, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 0, -HEAD)
    scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -BAR, FOOT)
    -- Half a row to a notch: the D-pad at the edge brings the next row into sight.
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local to = self:GetVerticalScroll() - delta * Standard.GRID.pitchY / 2
        self:SetVerticalScroll(math.max(0, math.min(to, self:GetVerticalScrollRange())))
    end)
    local page = CreateFrame("Frame", nil, scroll)
    page.top = ROOM
    page.casts = true -- its squares are secure: a press casts
    page.overlay = openPad -- except a pet menu's, which opens its D-pad
    scroll:SetScrollChild(page)
    sheet.page = page

    local tab = CreateFrame("Button", "StandardSpellbookTab" .. t, window)
    tab:SetFrameLevel(window:GetFrameLevel() + 3)
    Standard.SideTab(tab, window, t, CLASS, "")
    tab:SetScript("OnClick", function()
        closePad()
        turn(t)
    end)
    Standard.TabSelected(sheet, tab)
    sheets[t], tabs[t] = sheet, tab
    return sheet
end

local function refresh()
    if InCombatLockdown() then
        return
    end
    local list = pages()
    local columns = 6
    if list[1] and list[1].title == "Class" then
        columns = Squares.columns(list[1].rows)
    end
    local width = Standard.GridSize(columns, LINES, 1)
    local height = math.max(HEAD + ROOM + LINES * Standard.GRID.pitchY + FOOT, Standard.TabsHeight(#list))
    window:SetSize(width + BAR, height)
    window.titles = {}
    for t, about in ipairs(list) do
        local sheet = sheets[t] or newSheet(t)
        local lines = Squares.layout(sheet.page, about.rows, columns)
        sheet.page:SetSize(width, ROOM + lines * Standard.GRID.pitchY)
        window.titles[t] = about.title
        Standard.TabPicture(tabs[t], about.icon, about.title)
        tabs[t]:Show()
    end
    for t = #list + 1, #tabs do
        tabs[t]:Hide()
        sheets[t]:Hide()
    end
    window.numTabs = #list
    window.ranks:SetChecked(Standard.AutoRanks())
    turn(showing)
    if pad and pad:IsShown() then
        fillPad() -- the pet may have changed
    end
end

local function build()
    window = CreateFrame("Frame", "StandardSpellbook", UIParent)
    window:SetFrameStrata("DIALOG")
    -- Held by the corner the tabs are on, as the Standard window is.
    window:SetPoint("TOPRIGHT", UIParent, "CENTER", 250, 290)
    window:EnableMouse(true)
    window:SetClampedToScreen(true)
    window.art = Standard.Window(window, "Spellbook", "INV_Misc_Book_09")
    local close = CreateFrame("Button", nil, window)
    Standard.CloseButton(close, window)
    close:SetScript("OnClick", function() window:Hide() end)
    window.CloseButton = close -- the Cancel icon presses it (Focus.lua)
    window.Tabs, window.numTabs, window.titles = tabs, 0, {}

    local over = CreateFrame("Frame", nil, window) -- over the window's own art
    over:SetAllPoints()
    over:SetFrameLevel(window:GetFrameLevel() + 5)
    local ranks = CreateFrame("CheckButton", nil, over, "UICheckButtonTemplate")
    ranks:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 16, 24)
    ranks:SetScript("OnClick", function(self)
        Standard.SetAutoRanks(self:GetChecked() and true or false)
    end)
    window.ranks = ranks
    local label = over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", ranks, "RIGHT", 2, 0)
    label:SetText("Put new ranks on my bars")
    local now = CreateFrame("Button", nil, over, "UIPanelButtonTemplate")
    now:SetSize(120, 22)
    now:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -20, 29)
    now:SetText("Update bars now")
    now:SetScript("OnClick", function() Standard.UpgradeBars() end)
    local edit = CreateFrame("Button", nil, over, "UIPanelButtonTemplate")
    edit:SetSize(100, 22)
    edit:SetPoint("RIGHT", now, "LEFT", -4, 0)
    edit:SetText("Edit actions")
    edit:SetScript("OnClick", function()
        window:Hide() -- it would be in the way
        Standard.ToggleEditBars()
    end)
    Standard.Hint(over, window, "Click casts. Right click or drag binds.")

    window:Hide()
    window:HookScript("OnShow", refresh)
    window:HookScript("OnHide", function()
        closePad()
        Squares.closeBinder()
    end)
    Standard.OneAtATime(window, function() window:Hide() end)
    tinsert(UISpecialFrames, "StandardSpellbook") -- Escape closes it
end

function Standard.ToggleSpellbook()
    if InCombatLockdown() and not (window and window:IsShown()) then
        Squares.say("Leave combat first.")
        return
    end
    if not window then
        build()
    end
    window:SetShown(not window:IsShown())
end

Standard.AddPopup("StandardSpellPad") -- the D-pad is its own while it is up (Focus.lua)

-- In place of the game's. Standard's spellbook button, which the bars and menus click, opens this
-- one instead, and so do the keys bound to the game's spellbook.
local button = _G[BUTTON]
button:SetAttribute("type", nil)
button:SetScript("PostClick", Standard.ToggleSpellbook)

local keys = CreateFrame("Frame") -- owns those keys
local held -- which they are, so that putting them on does not start this again
local function takeKeys()
    if InCombatLockdown() then
        return
    end
    local bound = Standard.BarsOn() and { GetBindingKey("TOGGLESPELLBOOK") } or {}
    local now = table.concat(bound, " ")
    if now == held then
        return
    end
    held = now
    ClearOverrideBindings(keys)
    for _, key in ipairs(bound) do
        SetOverrideBindingClick(keys, false, key, BUTTON)
    end
end

keys:RegisterEvent("PLAYER_ENTERING_WORLD")
keys:RegisterEvent("PLAYER_REGEN_ENABLED")
keys:RegisterEvent("PLAYER_REGEN_DISABLED")
keys:RegisterEvent("UPDATE_BINDINGS")
keys:RegisterEvent("SPELLS_CHANGED")
keys:RegisterEvent("PET_BAR_UPDATE")
-- The bars changing, which changes where the squares say they are.
keys:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
keys:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
keys:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
keys:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if window then
            window:Hide()
        end
        return
    end
    takeKeys()
    if event ~= "PLAYER_ENTERING_WORLD" and event ~= "UPDATE_BINDINGS" and event ~= "PLAYER_REGEN_ENABLED"
        and window and window:IsShown() then
        refresh()
    end
end)
