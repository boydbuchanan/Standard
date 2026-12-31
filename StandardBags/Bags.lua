-- Standard Bags: the game's own combined bag window, arranged our way.
--   * Tabs down the side: Bags, Recovery, Buffs, Reagents. The window keeps its size from tab to tab,
--     and all but Bags put their name in the title bar.
--   * Your equipped bags in a row at the bottom right, with the room left in each (arrows in a quiver).
--     A picks one up and puts it down; Y (or a right click) takes it off, emptying it first.
--   * A quiver, a profession bag or the bag in the reagent slot gets a part of its own, under its name.
--   * The locked slots are put away, and the green + sits by your money.
--   * A button by the sort button offers the cheapest junk, stack and reagent, to delete. At a vendor
--     it sells the junk instead.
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
local HEADING, ROW = 16, 52            -- room for a bag's name, and for the equipped bags
local TAB_ROOM = 50                    -- the game puts the window at the screen's edge: tabs need this
local CONTAINER, WEAPON, REAGENT, TRADEGOODS, QUIVER, QUEST = 1, 2, 5, 7, 11, 12 -- the game's item classes

local TABS = {
    { title = "Bags", icon = "INV_Misc_Bag_08" },
    { title = "Recovery", icon = "INV_Misc_Food_15",
      kinds = { food = true, drink = true, health = true, mana = true, bandage = true } },
    { title = "Buffs", icon = "INV_Potion_32", kinds = { potion = true, elixir = true, scroll = true } },
    { title = "Reagents", icon = "INV_Misc_Herb_07", reagents = true },
}

local showing = 1
local tabs, marks, headings, slots = {}, {}, {}, {}
local page, empty, junkButton, confirm, holder
local extra = {}                       -- our slots for the reagent bag
local gone = {}                        -- slots just deleted from, until the game says so too

local function say(text)
    print("|cff33ccffStandard Bags|r " .. text)
end

-- The game's own controller interface lays out and works this window itself.
local function gamepadUI()
    return _G.InputUtil ~= nil and _G.InputUtil.IsGamepadUIEnabled() == true
end

local function ours()
    return not gamepadUI()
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
    if not bags:IsShown() or (InCombatLockdown() and bags:IsProtected()) then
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
    local places, titles, y = {}, {}, ROW -- the equipped bags are under it all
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
        put(button, -(#slots - n) * STEP, 4)
    end

    -- The game's height is for its own rows; ours take their place.
    local rows = bags:GetRows()
    bags:SetHeight(bags:CalculateHeight() - (rows * STEP - (STEP - SIZE)) + height)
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

local function equipped(bag)
    return bag > 0 and GetInventoryItemID("player", inventorySlot(bag)) or nil
end

-- Empty slots that take anything, outside this bag.
local function freeSlots(but)
    local list = {}
    for bag = 0, NUM_BAG_FRAMES or 4 do
        if bag ~= but and not special(bag) then
            for slot = 1, C_Container.GetContainerNumSlots(bag) do
                if not C_Container.GetContainerItemID(bag, slot) then
                    list[#list + 1] = { bag, slot }
                end
            end
        end
    end
    return list
end

local function holds(bag)
    local list = {}
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
        if C_Container.GetContainerItemID(bag, slot) then
            list[#list + 1] = slot
        end
    end
    return list
end

-- A bag can only come off empty, so what is in it goes into the others first. The moves take a moment
-- each to happen, so the bag is looked at again until it is empty.
local leaving -- { bag, to = the slot kept for the bag itself, tries }

local function takeOff()
    if not leaving then
        return
    end
    local bag, to = leaving.bag, leaving.to
    leaving.tries = leaving.tries + 1
    if InCombatLockdown() or CursorHasItem() or leaving.tries > 20 or not equipped(bag) then
        leaving = nil
        say("The bag could not be taken off.")
        return
    end
    local items = holds(bag)
    if not items[1] then
        PickupBagFromSlot(inventorySlot(bag))
        C_Container.PickupContainerItem(to[1], to[2])
        leaving = nil
        return
    end
    local free, at = freeSlots(bag), 1
    for _, slot in ipairs(items) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        while free[at] and free[at][1] == to[1] and free[at][2] == to[2] do
            at = at + 1
        end
        if info and not info.isLocked and free[at] then
            C_Container.PickupContainerItem(bag, slot)
            C_Container.PickupContainerItem(free[at][1], free[at][2])
            at = at + 1
        end
    end
    C_Timer.After(0.3, takeOff)
end

local function unequip(bag)
    if InCombatLockdown() or CursorHasItem() or leaving or not equipped(bag) then
        return
    end
    local need, free = #holds(bag) + 1, freeSlots(bag)
    if #free < need then
        say("Not enough room: " .. (need - #free) .. " more empty slots are needed.")
        return
    end
    leaving = { bag = bag, to = free[#free], tries = 0 }
    takeOff()
end

-- What Y, or a right click, offers on a bag slot: nothing on the backpack or an empty slot.
local function bagMenu(bag)
    if not equipped(bag) or CursorHasItem() or InCombatLockdown() then
        return nil
    end
    return function(root)
        root:CreateTitle(C_Container.GetBagName(bag) or "Bag")
        root:CreateButton("Unequip", function() unequip(bag) end)
        root:CreateButton("Move", function() PickupBagFromSlot(inventorySlot(bag)) end)
        -- A profession bag may belong in the reagent slot; the game says if not.
        local reagent = reagentBag()
        if reagent and bag ~= reagent and special(bag) and not isQuiver(bag) and not equipped(reagent) then
            root:CreateButton("Move to the reagent slot", function()
                PickupBagFromSlot(inventorySlot(bag))
                PutItemInBag(inventorySlot(reagent))
            end)
        end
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
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.standardWord = function() -- what A does, for Standard's button bar
        if CursorHasItem() then
            return "Put down"
        end
        return equipped(bag) and "Pick up" or nil
    end
    button.standardMenu = function() return bagMenu(bag) end
    button:SetScript("OnClick", function(self, mouse)
        local offers = mouse == "RightButton" and bagMenu(bag)
        if offers then
            MenuUtil.CreateContextMenu(self, function(_, root) offers(root) end)
        else
            takeOrPut(bag)
        end
    end)
    button:SetScript("OnReceiveDrag", function() takeOrPut(bag) end)
    button:SetScript("OnDragStart", function()
        if bag > 0 then
            PickupBagFromSlot(inventorySlot(bag))
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if bag == 0 then
            GameTooltip:SetText(BACKPACK_TOOLTIP or "Backpack", 1, 1, 1)
        elseif not GameTooltip:SetInventoryItem("player", inventorySlot(bag)) then
            GameTooltip:SetText("Empty bag slot", 1, 1, 1)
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
        -- In hand: greyed, so that it shows without a mouse pointer.
        button.icon:SetDesaturated(bag > 0 and IsInventoryItemLocked(inventorySlot(bag)) and true or false)
        if isQuiver(bag) then
            button.count:SetText(countIn(bag))
        elseif C_Container.GetContainerNumSlots(bag) > 0 then
            button.count:SetText((C_Container.GetContainerNumFreeSlots(bag)))
        else
            button.count:SetText("")
        end
    end
end

-- Deleting ---------------------------------------------------------------------

-- Three things are offered: the cheapest junk, the cheapest reagent, and the cheapest stack of anything
-- else. Cheapest is by what a full stack of it would sell for, so one leaf is not taken for less than a
-- junk sword. Never offered: quest things, anything rare or better, bags, white weapons (the
-- professions' tools), what is in a quiver, or what no vendor buys unless it is junk.
local function isReagent(stack)
    return stack.class == REAGENT or stack.class == TRADEGOODS
end

local CHOICES = { -- in the order shown
    { name = "Junk", none = "No junk left", takes = function(stack) return stack.quality == 0 end },
    { name = "Stack", none = "Nothing else to spare", takes = function() return true end },
    { name = "Reagent", none = "No reagents to spare", takes = isReagent },
}
local PICK = { 1, 3, 2 } -- "anything else" picks last

-- Every stack carried, but for what is in a quiver. One whose price is not known yet is left out.
local function stacks()
    local list = {}
    for bag = 0, reagentBag() or NUM_BAG_FRAMES or 4 do
        for slot = 1, isQuiver(bag) and 0 or C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                local _, _, _, _, _, _, _, most, _, _, price, class =
                    C_Item.GetItemInfo(info.hyperlink or info.itemID)
                if price then
                    local count = info.stackCount or 1
                    most = math.max(most or 1, count)
                    price = info.hasNoValue and 0 or price
                    list[#list + 1] = { bag = bag, slot = slot, id = info.itemID, count = count,
                        link = info.hyperlink, icon = info.iconFileID, quality = info.quality or 1,
                        locked = info.isLocked, class = class, worth = price * count, full = price * most }
                end
            end
        end
    end
    return list
end

local function spare(stack)
    local class, quality = stack.class, stack.quality
    if stack.locked or gone[stack.bag * 100 + stack.slot] or quality > 2 or class == CONTAINER
        or class == QUIVER or class == QUEST or (class == WEAPON and quality == 1)
        or (stack.full == 0 and quality ~= 0) then
        return false
    end
    local quest = C_Container.GetContainerItemQuestInfo(stack.bag, stack.slot)
    return not (quest and (quest.isQuestItem or quest.questID))
end

-- What each of the three lines offers, no stack on two of them.
local function choices()
    local open = {}
    for order, stack in ipairs(stacks()) do
        if spare(stack) then
            stack.order = order
            open[#open + 1] = stack
        end
    end
    table.sort(open, function(a, b)
        if a.full ~= b.full then
            return a.full < b.full
        elseif a.count ~= b.count then
            return a.count < b.count
        end
        return a.order < b.order
    end)
    local picked, taken = {}, {}
    for _, n in ipairs(PICK) do
        for _, stack in ipairs(open) do
            if not taken[stack] and CHOICES[n].takes(stack) then
                picked[n], taken[stack] = stack, true
                break
            end
        end
    end
    return picked
end

local function coins(value)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(value)
    end
    return value .. " copper"
end

local function showChoices(picked)
    for n, row in ipairs(confirm.rows) do
        local item = picked[n]
        row.item = item
        row.icon:SetShown(item ~= nil)
        row.button:SetShown(item ~= nil)
        if item then
            row.icon:SetTexture(item.icon)
            row.name:SetText((item.link or "Item") .. (item.count > 1 and " x" .. item.count or ""))
            row.worth:SetText(CHOICES[n].name .. ": sells for " .. coins(item.worth))
        else
            row.name:SetText(CHOICES[n].none)
            row.worth:SetText("")
        end
    end
end

-- Only if that slot still holds what was shown.
local function destroy(item)
    local info = item and C_Container.GetContainerItemInfo(item.bag, item.slot)
    if info and info.itemID == item.id and (info.stackCount or 1) == item.count and not info.isLocked
        and not CursorHasItem() then
        C_Container.PickupContainerItem(item.bag, item.slot)
        if CursorHasItem() then
            DeleteCursorItem()
            gone[item.bag * 100 + item.slot] = true
        end
    end
end

local function newChoice(sheet, n)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetSize(310, 38)
    row:SetPoint("TOP", sheet, "TOP", 0, -40 - (n - 1) * 42)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(36, 36)
    row.icon:SetPoint("LEFT")
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 44, -3)
    row.name:SetWidth(180)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.worth = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.worth:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 44, 3)
    row.button = CreateFrame("Button", "StandardBagsConfirmDelete" .. n, row, "UIPanelButtonTemplate")
    row.button:SetSize(76, 22)
    row.button:SetPoint("RIGHT")
    row.button:SetText("Delete")
    row.button.standardStart = n == 1 -- the D-pad starts here, or on Done with no junk to offer
    row.button:SetScript("OnClick", function() -- the window stays: the next one takes its place
        destroy(row.item)
        showChoices(choices())
    end)
    return row
end

local function buildConfirm()
    confirm = CreateFrame("Frame", "StandardBagsConfirm", UIParent)
    confirm:SetSize(360, 212)
    confirm:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    confirm:SetFrameStrata("FULLSCREEN_DIALOG")
    confirm:EnableMouse(true)
    Standard.Window(confirm, "Delete an item", "INV_Misc_Bag_08")
    local sheet = CreateFrame("Frame", nil, confirm) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(confirm:GetFrameLevel() + 5)
    confirm.rows = {}
    for n = 1, #CHOICES do
        confirm.rows[n] = newChoice(sheet, n)
    end
    local done = CreateFrame("Button", "StandardBagsConfirmButton2", sheet, "UIPanelButtonTemplate")
    done:SetSize(110, 24)
    done:SetPoint("BOTTOM", sheet, "BOTTOM", 0, 14)
    done:SetText("Done")
    done.standardStart = true
    done:SetScript("OnClick", function() confirm:Hide() end)
    confirm:Hide()
    tinsert(UISpecialFrames, "StandardBagsConfirm") -- Escape shuts it
    Standard.AddPopup("StandardBagsConfirm")
end

local function askDelete()
    gone = {}
    local picked = choices()
    if not next(picked) then
        say("Nothing to offer for deleting.")
        return
    end
    if not confirm then
        buildConfirm()
    end
    showChoices(picked)
    confirm:Show()
end

-- At a vendor the same coin sells every grey item carried: the vendor can sell them back.
local function shopOpen()
    return MerchantFrame ~= nil and MerchantFrame:IsShown()
end

local function sellJunk()
    local sold = 0
    for bag = 0, reagentBag() or NUM_BAG_FRAMES or 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and not info.hasNoValue and not info.isLocked then
                C_Container.UseContainerItem(bag, slot)
                sold = sold + 1
            end
        end
    end
    say(sold > 0 and "Sold your junk." or "No junk to sell.")
end

local function coinPressed()
    if shopOpen() then
        if not (CursorHasItem() or InCombatLockdown()) then
            sellJunk()
        end
    else
        askDelete()
    end
end

-- The window ------------------------------------------------------------------

local ownTitle -- the game's title, while a tab's name is in its place

local function nameTab()
    local line = bags.TitleContainer and bags.TitleContainer.TitleText
    if not line then
        return
    end
    if showing > 1 then
        ownTitle = ownTitle or line:GetText()
        line:SetText(TABS[showing].title)
    elseif ownTitle then
        line:SetText(ownTitle)
        ownTitle = nil
    end
end

local function turn(n)
    showing = n
    for i, mark in ipairs(marks) do
        mark:SetShown(i == n)
    end
    nameTab()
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
    local box = Standard.InputBorder(page) -- they belong together
    box:SetPoint("TOPLEFT", slots[1], "TOPLEFT", -6, 5)
    box:SetPoint("BOTTOMRIGHT", slots[#slots], "BOTTOMRIGHT", 6, -5)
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
    junkButton:SetScript("OnClick", coinPressed)
    junkButton.standardByTrigger = "Clean up" -- for the D-pad (Standard's Focus.lua)
    junkButton.standardSellsJunk = true
    junkButton.standardWord = function() return shopOpen() and "Sell junk" or "Clean up" end
    junkButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(shopOpen() and "Sell junk" or "Clean up", 1, 1, 1)
        GameTooltip:AddLine(shopOpen() and "Sells every grey item." or "Offers three things to delete.", 1, 0.82, 0, true)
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
    -- The game writes its title again now and then.
    if bags.UpdateName then
        hooksecurefunc(bags, "UpdateName", function()
            if showing > 1 then
                ownTitle = nil
                nameTab()
            end
        end)
    end
    -- The game puts the + back beside the locked slots as it updates.
    for _, method in ipairs({ "UpdateAddSlots", "LayoutAddSlots" }) do
        if bags[method] then
            hooksecurefunc(bags, method, function()
                if gamepadUI() then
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

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
    "INVENTORY_SEARCH_UPDATE" }) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            build()
        end
    elseif not page then
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not GetCVarBool("combinedBags") then
            SetCVar("combinedBags", "1") -- one window for all the bags, which is what we arrange
        end
    elseif not bags:IsShown() or not ours() then
        return
    elseif event == "ITEM_LOCK_CHANGED" or event == "BAG_UPDATE_COOLDOWN" or event == "INVENTORY_SEARCH_UPDATE" then
        fill() -- the game redraws its own slots for these
        if event == "ITEM_LOCK_CHANGED" then
            updateSlots()
        end
    else
        arrange()
        updateSlots()
        if confirm and confirm:IsShown() then
            if event == "BAG_UPDATE_DELAYED" then
                gone = {}
            end
            showChoices(choices())
        end
    end
end)
