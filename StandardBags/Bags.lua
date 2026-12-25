-- Standard Bags: the game's own combined bag window, arranged our way.
--   * Tabs down the side: Bags, Recovery, Buffs, Reagents. The window keeps its size from tab to tab.
--   * Your equipped bags in a row under the search box, with the room left in each (arrows in a quiver).
--   * A quiver, a profession bag or the bag in the reagent slot gets a part of its own, under its name.
--   * The locked slots are put away, and the green + sits by your money.
--   * A button by the sort button deletes your cheapest junk, after asking.
-- The slots are the game's own buttons, only moved or hidden, so using, selling and dragging work as
-- they always did. The game keeps the reagent bag in a window of its own, so its slots here are ones
-- we make from the game's own pattern. Nothing is written into the game's frames.
-- With the game's controller interface on, its layout is left as it is: it already holds every bag,
-- moves a square at a time and has its own item menu. Only the locked slots and the + are put away.

local ADDON = ...
local Standard = _G.Standard
local bags = ContainerFrameCombinedBags
if not (Standard and bags) then
    return
end

local SIZE, STEP, COLUMNS = 37, 42, 10 -- the game's slots: how big, how far apart, how many across
local HEADING, ROW = 16, 44            -- room for a bag's name, and for the equipped bags
local TAB_ROOM = 50                    -- the game puts the window at the screen's edge: tabs need this
local QUIVER, REAGENT, TRADEGOODS = 11, 5, 7 -- the game's item classes

local TABS = {
    { title = "Bags", icon = "INV_Misc_Bag_08" },
    { title = "Recovery", icon = "INV_Misc_Food_15",
      kinds = { food = true, drink = true, health = true, mana = true, bandage = true } },
    { title = "Buffs", icon = "INV_Potion_32", kinds = { potion = true, elixir = true, scroll = true } },
    { title = "Reagents", icon = "INV_Misc_Herb_07", reagents = true },
}

local db
local showing = 1
local tabs, marks, headings, slots = {}, {}, {}, {}
local page, empty, junkButton, confirm, holder
local extra = {}                       -- our slots for the reagent bag

local function say(text)
    print("|cff33ccffStandard Bags|r " .. text)
end

local function on()
    return db ~= nil and db.on ~= false
end

-- The game's own controller interface lays out and works this window itself.
local function gamepadUI()
    return _G.InputUtil ~= nil and _G.InputUtil.IsGamepadUIEnabled() == true
end

local function ours()
    return on() and not gamepadUI()
end

local function reagentBag()
    return (NUM_REAGENTBAG_FRAMES or 0) > 0 and (NUM_BAG_FRAMES or 4) + 1 or nil
end

local function classOf(id)
    return (select(6, C_Item.GetItemInfoInstant(id)))
end

-- A bag that takes only some things.
local function special(bag)
    if bag < 1 then
        return false
    end
    if bag > (NUM_BAG_FRAMES or 4) then
        return true
    end
    local _, family = C_Container.GetContainerNumFreeSlots(bag)
    return (family or 0) ~= 0
end

local function inventorySlot(bag)
    return C_Container.ContainerIDToInventoryID(bag)
end

local function isQuiver(bag)
    local id = bag > 0 and GetInventoryItemID("player", inventorySlot(bag))
    return id and classOf(id) == QUIVER or false
end

local function countIn(bag)
    local count = 0
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        count = count + (info and info.stackCount or 0)
    end
    return count
end

-- The slots -----------------------------------------------------------------

local function wanted(tab, bag, slot)
    local id = C_Container.GetContainerItemID(bag, slot)
    if not id then
        return false
    end
    if tab.reagents then
        local class = classOf(id)
        return class == REAGENT or class == TRADEGOODS
    end
    return tab.kinds[Standard.ItemKind(id) or ""] == true
end

-- x is from the right of the money line, y up from it.
local function put(button, x, y)
    button:ClearAllPoints()
    button:SetPoint("BOTTOMRIGHT", bags.MoneyFrame, "TOPRIGHT", x, 4 + y)
    button:Show()
end

-- The game's own order, from the bottom right.
local function gameOrder(a, b)
    local first, second = a:GetBagID(), b:GetBagID()
    if first ~= second then
        return first > second
    end
    return a:GetID() > b:GetID()
end

local function heading(n)
    if not headings[n] then
        headings[n] = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    end
    return headings[n]
end

-- The game's code for filling a slot, run over our own.
local function fill()
    local shown = {}
    for _, button in ipairs(extra) do
        if button:IsShown() then
            shown[#shown + 1] = button
        end
    end
    if shown[1] and ContainerFrameMixin then
        local ok, problem = pcall(ContainerFrameMixin.UpdateItems,
            { EnumerateValidItems = function() return ipairs(shown) end })
        if not ok then
            say("could not fill the reagent bag's slots: " .. tostring(problem))
        end
    end
end

-- Our slots for the reagent bag: as many as it has, none if the game's window already holds it.
local function reagentSlots(held)
    local bag = reagentBag()
    local size = bag and not held and C_Container.GetContainerNumSlots(bag) or 0
    if size > 0 and not holder then
        holder = CreateFrame("Frame", nil, page)
        holder:SetAllPoints()
        holder:SetID(bag) -- a slot asks its parent which bag it is in, if it cannot say
    end
    for slot = 1, size do
        if not extra[slot] then
            extra[slot] = CreateFrame("ItemButton", "StandardBagsReagent" .. slot, holder,
                "ContainerFrameItemButtonTemplate")
            extra[slot]:SetBagID(bag)
            extra[slot]:SetID(slot)
            extra[slot].containerFrame = bags -- so an empty one is drawn as the others are
        end
    end
    for slot, button in ipairs(extra) do
        button:SetShown(slot <= size)
    end
    fill()
    return size
end

-- With the game's controller interface, only what gets in the way of its D-pad is put away.
local function tidy()
    for _, button in bags:EnumerateValidItems() do
        if button:IsExtended() then
            button:Hide()
        end
    end
    if bags.AddSlotsButton then
        bags.AddSlotsButton:Hide()
    end
end

local function moveAdd()
    if bags.AddSlotsButton then
        bags.AddSlotsButton:ClearAllPoints()
        bags.AddSlotsButton:SetPoint("LEFT", bags.MoneyFrame, "LEFT", 4, 0)
    end
end

local function arrange()
    if not on() or not bags:IsShown() or (InCombatLockdown() and bags:IsProtected()) then
        return
    end
    if gamepadUI() then
        tidy()
        return
    end
    local every, main, apart, order = {}, {}, {}, {}
    local held = false -- the reagent bag is already among the game's slots
    local function take(button)
        every[#every + 1] = button
        local bag = button:GetBagID()
        if special(bag) then
            if not apart[bag] then
                apart[bag], order[#order + 1] = {}, bag
            end
            table.insert(apart[bag], button)
        else
            main[#main + 1] = button
        end
    end
    for _, button in bags:EnumerateValidItems() do
        if button:IsExtended() then -- a locked slot
            button:Hide()
        else
            held = held or button:GetBagID() == reagentBag()
            take(button)
        end
    end
    for slot = 1, reagentSlots(held) do
        take(extra[slot])
    end

    -- Where everything goes on the Bags tab, from the bottom up: the special bags, then the rest.
    local places, titles, y = {}, {}, 0
    local function block(list)
        table.sort(list, gameOrder)
        for i, button in ipairs(list) do
            places[button] = { -((i - 1) % COLUMNS) * STEP, y + math.floor((i - 1) / COLUMNS) * STEP }
        end
        y = y + math.ceil(#list / COLUMNS) * STEP
    end
    table.sort(order, function(a, b) return a > b end)
    for _, bag in ipairs(order) do
        block(apart[bag])
        titles[#titles + 1] = { bag = bag, y = y }
        y = y + HEADING
    end
    block(main)
    local height = y - (STEP - SIZE)

    local tab, found = TABS[showing], 0
    if showing == 1 then
        for button, at in pairs(places) do
            put(button, at[1], at[2])
        end
    else -- what matches, from the top left, in bag order
        table.sort(every, function(a, b) return gameOrder(b, a) end)
        for _, button in ipairs(every) do
            if wanted(tab, button:GetBagID(), button:GetID()) then
                local column, row = found % COLUMNS, math.floor(found / COLUMNS)
                put(button, -(COLUMNS - 1 - column) * STEP, height - SIZE - row * STEP)
                found = found + 1
            else
                button:Hide()
            end
        end
    end

    for i = 1, math.max(#titles, #headings) do
        local title = showing == 1 and titles[i]
        local line = heading(i)
        line:SetShown(title and true or false)
        if title then
            local text = C_Container.GetBagName(title.bag) or "Bag"
            if isQuiver(title.bag) then
                text = text .. " - " .. countIn(title.bag)
            end
            line:SetText(text)
            line:ClearAllPoints()
            line:SetPoint("BOTTOMLEFT", bags.MoneyFrame, "TOPRIGHT", -(COLUMNS - 1) * STEP - SIZE, 6 + title.y)
        end
    end
    empty:SetShown(showing > 1 and found == 0)

    for n, button in ipairs(slots) do
        put(button, -(COLUMNS - n) * STEP, height + 5)
    end

    -- The game's height is for its own rows; ours take their place.
    local rows = bags:GetRows()
    bags:SetHeight(bags:CalculateHeight() - (rows * STEP - (STEP - SIZE)) + height + ROW)
    moveAdd()
end

-- The equipped bags ----------------------------------------------------------

local function takeOrPut(bag)
    if CursorHasItem() then
        if bag == 0 then
            PutItemInBackpack()
        else
            PutItemInBag(inventorySlot(bag))
        end
    elseif bag > 0 and GetInventoryItemID("player", inventorySlot(bag)) then
        PickupBagFromSlot(inventorySlot(bag))
    end
end

local function newSlot(bag)
    local button = CreateFrame("Button", "StandardBagsSlot" .. bag, page)
    button:SetSize(SIZE, SIZE)
    button.standardCell = true -- a square of the grid, to Standard's D-pad
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetAtlas("bags-item-slot64")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    button.count:SetPoint("BOTTOMRIGHT", -1, 2)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", function() takeOrPut(bag) end)
    button:SetScript("OnReceiveDrag", function() takeOrPut(bag) end)
    button:SetScript("OnDragStart", function()
        if bag > 0 then
            PickupBagFromSlot(inventorySlot(bag))
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if bag == 0 then
            GameTooltip:SetText(BACKPACK_TOOLTIP or "Backpack")
        elseif not GameTooltip:SetInventoryItem("player", inventorySlot(bag)) then
            GameTooltip:SetText("Empty bag slot")
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button.bag = bag
    return button
end

local function updateSlots()
    for _, button in ipairs(slots) do
        local bag = button.bag
        if bag == 0 then
            button.icon:SetTexture("Interface\\Buttons\\Button-Backpack-Up")
        else
            button.icon:SetTexture(GetInventoryItemTexture("player", inventorySlot(bag))
                or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
        end
        if isQuiver(bag) then
            button.count:SetText(countIn(bag))
        elseif C_Container.GetContainerNumSlots(bag) > 0 then
            button.count:SetText((C_Container.GetContainerNumFreeSlots(bag)))
        else
            button.count:SetText("")
        end
    end
end

-- Junk ------------------------------------------------------------------------

-- The grey stack that would fetch the least. One whose price is not known yet is left alone.
local function cheapestJunk()
    local best
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and not info.isLocked then
                local price = info.hasNoValue and 0 or select(11, C_Item.GetItemInfo(info.hyperlink or info.itemID))
                local value = price and price * (info.stackCount or 1)
                if value and (not best or value < best.value) then
                    best = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1,
                        link = info.hyperlink, value = value }
                end
            end
        end
    end
    return best
end

local function coins(value)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(value)
    end
    return value .. " copper"
end

local function buildConfirm()
    confirm = CreateFrame("Frame", "StandardBagsConfirm", UIParent)
    confirm:SetSize(320, 130)
    confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    confirm:SetFrameStrata("FULLSCREEN_DIALOG")
    confirm:EnableMouse(true)
    Standard.Window(confirm, "Delete junk", "INV_Misc_Bag_08")
    local sheet = CreateFrame("Frame", nil, confirm) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(confirm:GetFrameLevel() + 5)
    confirm.text = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    confirm.text:SetPoint("TOP", sheet, "TOP", 0, -42)
    confirm.text:SetWidth(290)
    local function button(name, text, x)
        local made = CreateFrame("Button", name, sheet, "UIPanelButtonTemplate")
        made:SetSize(110, 24)
        made:SetPoint("BOTTOM", sheet, "BOTTOM", x, 14)
        made:SetText(text)
        return made
    end
    button("StandardBagsConfirmAcceptButton", "Delete", -62):SetScript("OnClick", function()
        local junk = confirm.junk
        local info = junk and C_Container.GetContainerItemInfo(junk.bag, junk.slot)
        -- Only if that slot still holds what was asked about.
        if info and info.itemID == junk.id and (info.stackCount or 1) == junk.count and not info.isLocked
            and not CursorHasItem() then
            C_Container.PickupContainerItem(junk.bag, junk.slot)
            if CursorHasItem() then
                DeleteCursorItem()
            end
        end
        confirm:Hide()
    end)
    button("StandardBagsConfirmButton2", "Keep", 62):SetScript("OnClick", function() confirm:Hide() end)
    confirm:Hide()
    tinsert(UISpecialFrames, "StandardBagsConfirm") -- Escape keeps it
    Standard.AddPopup("StandardBagsConfirm")
end

local function askJunk()
    local junk = cheapestJunk()
    if not junk then
        say("No junk to delete.")
        return
    end
    if not confirm then
        buildConfirm()
    end
    confirm.junk = junk
    confirm.text:SetText("Delete " .. (junk.link or "this") .. (junk.count > 1 and " x" .. junk.count or "")
        .. "?\nA vendor would pay " .. coins(junk.value) .. ".")
    confirm:Show()
end

-- The window ------------------------------------------------------------------

local function turn(n)
    showing = n
    for i, mark in ipairs(marks) do
        mark:SetShown(i == n)
    end
    arrange()
end

local function build()
    page = CreateFrame("Frame", nil, bags)
    page:SetAllPoints()
    page:SetFrameLevel(bags:GetFrameLevel() + 20)
    for i, about in ipairs(TABS) do
        local tab = CreateFrame("Button", "StandardBagsTab" .. i, page)
        Standard.SideTab(tab, bags, i, about.icon, about.title)
        marks[i] = Standard.TabSelected(tab, tab)
        marks[i]:SetShown(i == 1)
        tab:SetScript("OnClick", function() turn(i) end)
        tabs[i] = tab
    end
    Standard.SetTabs(bags, tabs, function() return showing end)
    local numbers = { 0, 1, 2, 3, 4 }
    for reagent = 1, NUM_REAGENTBAG_FRAMES or 0 do
        numbers[#numbers + 1] = (NUM_BAG_FRAMES or 4) + reagent
    end
    for n, bag in ipairs(numbers) do
        slots[n] = newSlot(bag)
    end
    empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    empty:SetPoint("CENTER", bags, "CENTER")
    empty:SetText("Nothing here.")
    empty:Hide()
    junkButton = CreateFrame("Button", "StandardBagsJunkButton", page)
    junkButton:SetSize(26, 24)
    junkButton:SetPoint("TOPRIGHT", bags, "TOPRIGHT", -42, -35)
    local coin = junkButton:CreateTexture(nil, "ARTWORK")
    coin:SetAtlas("bags-junkcoin")
    coin:SetSize(20, 18)
    coin:SetPoint("CENTER")
    junkButton:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    junkButton:SetScript("OnClick", askJunk)
    junkButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Delete junk")
        GameTooltip:AddLine("Your cheapest grey item, after asking.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    junkButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    hooksecurefunc(bags, "UpdateItemLayout", arrange)
    hooksecurefunc(bags, "UpdateSearchBox", function()
        if ours() and BagItemSearchBox:GetParent() == bags then
            BagItemSearchBox:SetWidth(294) -- room for the junk button
        end
    end)
    -- The game places the bag windows afresh each time; ours then moves over for its tabs.
    hooksecurefunc("UpdateContainerFrameAnchors", function()
        if ours() and bags:IsShown() then
            local point, to, relative, x, y = bags:GetPoint(1)
            if point then
                bags:ClearAllPoints()
                bags:SetPoint(point, to, relative, x - TAB_ROOM, y)
            end
        end
    end)
    -- The game puts the + back beside the locked slots as it updates.
    for _, method in ipairs({ "UpdateAddSlots", "LayoutAddSlots" }) do
        if bags[method] then
            hooksecurefunc(bags, method, function()
                if not on() then
                    return
                elseif gamepadUI() then
                    tidy()
                else
                    moveAdd()
                end
            end)
        end
    end
    -- A keyboard's "open all bags" also opens the reagent bag's own window: out of sight with it.
    hooksecurefunc("UpdateContainerFrameAnchors", function()
        local bag = reagentBag()
        for i = 1, bag and 13 or 0 do
            local window = _G["ContainerFrame" .. i]
            if window and window:IsShown() then
                local away = ours() and window:GetID() == bag
                window:SetAlpha(away and 0 or 1)
                if away then
                    window:ClearAllPoints()
                    window:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
                end
            end
        end
    end)
    bags:HookScript("OnShow", function()
        page:SetShown(ours())
        updateSlots()
    end)
    bags:HookScript("OnHide", function()
        turn(1)
        if confirm then
            confirm:Hide()
        end
    end)
    page:SetShown(ours())
end

-- Turned off, the window is the game's again the next time it opens.
local function setOn(value)
    db.on = value and true or false
    page:SetShown(ours())
    if db.on then
        SetCVar("combinedBags", "1")
        arrange()
    else
        turn(1)
        for _, button in bags:EnumerateValidItems() do
            button:Show()
        end
    end
end

-- Our tab in Standard's window.
Standard.AddTab({
    title = "Bags",
    icon = "INV_Misc_Bag_08",
    lines = 2,
    build = function(sheet)
        local check = CreateFrame("CheckButton", nil, sheet, "UICheckButtonTemplate")
        check:SetPoint("TOPLEFT", sheet, "TOPLEFT", 16, -(Standard.GRID.top + 4))
        check:SetScript("OnClick", function(self) setOn(self:GetChecked()) end)
        local label = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("LEFT", check, "RIGHT", 4, 0)
        label:SetText("Use Standard's bag window")
        local function refresh()
            check:SetChecked(on())
        end
        sheet:SetScript("OnShow", refresh)
        refresh()
    end,
})

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
    "INVENTORY_SEARCH_UPDATE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            StandardBagsDB = StandardBagsDB or {}
            db = StandardBagsDB
            build()
        end
    elseif not db then
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        if on() and not GetCVarBool("combinedBags") then
            SetCVar("combinedBags", "1") -- one window for all the bags, which is what we arrange
        end
    elseif not bags:IsShown() or not ours() then
        return
    elseif event == "ITEM_LOCK_CHANGED" or event == "BAG_UPDATE_COOLDOWN" or event == "INVENTORY_SEARCH_UPDATE" then
        fill() -- the game redraws its own slots for these
    else
        arrange()
        updateSlots()
    end
end)
