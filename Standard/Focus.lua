-- Standard: while a window of the game's is open, the window has the controller. That is any window,
-- popup or drop-down list.
--   * The D-pad (or the arrows, or 1-4) moves a glow over its buttons, and A (or 8) presses the lit one.
--     Past the end of a long list it scrolls.
--   * The shoulders (or 9 and 0) turn the window's tabs, if it has any: along the bottom, down the
--     side or along the top.
--   * B (or 7) is Escape and closes it. Clicking the Cancel icon closes it too.
--   * Our own window is one of them. Pick something up in it and the glow can reach the action bars:
--     A puts it on the lit slot.
--   * In the bags, a trigger held (Shift or Alt) puts the glow on the junk and sort buttons; let go, and
--     it is back where it was.
--   * With nothing open, the keys are the action bar's again.
--
-- In a fight the game lets no key change, so as one starts the D-pad and the shoulders go back to the
-- action bar and targeting. B (and 7) is left as Escape for the whole of it, so that any window can
-- still be closed, opened before the fight or during it. Escape is the game's own: it stops a cast,
-- else closes what is up, else clears the target. With nothing left to do it would open the Game Menu,
-- which is shut again at once if it was B that opened it.
--
-- A press goes through a secure button of ours that clicks the game's own, so buying, selling,
-- accepting and logging out run as they do from a mouse. Side tabs are not buttons, so those alone are
-- pressed by running what the mouse would.

local Standard = _G.Standard

local PANELS = { "left", "center", "right", "doublewide", "fullscreen" }
local BAGS = 13     -- ContainerFrame1 and so on
local RESCAN = 0.1  -- how often the open window is looked at again, in seconds

local MOVES = {
    { name = "Up", keys = { "PADDUP", "UP", "2" }, x = 0, y = 1 },
    { name = "Down", keys = { "PADDDOWN", "DOWN", "4" }, x = 0, y = -1 },
    { name = "Left", keys = { "PADDLEFT", "LEFT", "1" }, x = -1, y = 0 },
    { name = "Right", keys = { "PADDRIGHT", "RIGHT", "3" }, x = 1, y = 0 },
}
local TURNS = { -- the same keys that turn the pages of a grid menu
    { name = "Previous", keys = { "PADLSHOULDER", "9", "BUTTON4" }, step = -1 },
    { name = "Next", keys = { "PADRSHOULDER", "0", "BUTTON5" }, step = 1 },
}
local SELECT_KEYS = { "PAD1", "8" }
local CANCEL_KEYS = { "PAD2", "7" }
local ACTIONS = { "StandardBagsJunkButton", "BagItemAutoSortButton" } -- what a trigger goes to
local HELD = { "SHIFT-", "ALT-", "ALT-SHIFT-" } -- how the keys come through with a trigger down
-- Where the glow starts, if the window has one of these: goods, or the button that says yes.
local STARTS = { "^MerchantItem%d+ItemButton$", "AcceptButton$", "CompleteButton$", "CompleteQuestButton$",
    "^CharacterHeadSlot$", "^StandardBagsConfirmDelete1$",
    "^StandardBagsConfirmButton2$" }
-- Answered before anything behind them. An open drop-down list comes before these.
local POPUPS = { "StackSplitFrame", "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4",
    "DropDownList1", "DropDownList2" }
-- Other addons' nudges that come up by themselves. Taking the D-pad for them would take it mid-stride;
-- B still closes them.
local NUDGES = { ForeverQuestPinsBreadcrumb = true, ForeverDungeonJournalRPGDone = true }
-- Tabs that are neither numbered nor down the side, by the window's name.
local NAMED_TABS = {
    SettingsPanel = { "GameTab", "AddOnsTab" },
    CommunitiesFrame = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab" },
}

-- The owners of the keys a window takes. The first two are secure, so the game's own code can give
-- those keys back as a fight starts, whatever has become of ours.
local function keyOwner()
    local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-fight", [[ if newstate == "yes" then self:ClearBindings() end ]])
    RegisterStateDriver(owner, "fight", "[combat] yes; no")
    return owner
end

local focusKeys = keyOwner()            -- owns the D-pad and A while a window has them
local escapeKeys = CreateFrame("Frame") -- owns B while it is Escape, in a fight too
local tabKeys = keyOwner()              -- owns the shoulders while there are tabs to turn
local itemKeys = keyOwner()             -- owns X and Y while the glow is on a bag slot
local fighting = false                  -- from the first word of a fight: the game may not be locked yet
local turners, turning = {}, false      -- the secure buttons the shoulders click
local placing = false                   -- something is picked up, to go on an action bar
local slots, home = {}, nil             -- the bar buttons the glow can reach, and where it came from
local cursor, press                     -- the glow, and the secure button A clicks
local current, buttons = nil, {}        -- the lit button, and all the window's
local pressing                          -- the mouse button A is bound to press with
local onSlot = false                    -- X and Y are the item's
local lastSquare                        -- the bag square last lit: where to go back to after a list
local resume                            -- what was lit as a trigger went down
local swapKeys = keyOwner()             -- owns the keys with a trigger held, while it has the glow
local swapped, wasDown = false, false   -- the glow is on the bags' buttons; a trigger was down
local escaping = false
local closing                           -- the close button the Cancel icon clicks
local windowCount, elapsedSince = 0, 0

local function up(frame)
    return frame ~= nil and frame:IsShown()
end

local function usable(frame)
    return type(frame) == "table" and frame.IsShown ~= nil
        and not (frame.IsForbidden and frame:IsForbidden()) and frame:IsShown()
end

-- The game's own controller interface works the game's windows itself. Two sets of hands on the D-pad
-- send the highlight all over, so then only our own windows are ours to move in.
local function gamepadUI()
    return _G.InputUtil ~= nil and _G.InputUtil.IsGamepadUIEnabled() == true
end

-- The windows that are up. A list or a popup is answered first, so it is then the only one.
local function allWindows()
    local list, seen = {}, {}
    local function add(frame)
        if usable(frame) and not seen[frame] then
            seen[frame] = true
            list[#list + 1] = frame
        end
    end
    add(_G.Menu.GetManager():GetOpenMenu()) -- a drop-down or right-click list
    if not list[1] then
        for _, name in ipairs(POPUPS) do
            add(_G[name])
        end
    end
    if list[1] then
        return list
    end
    for _, area in ipairs(PANELS) do
        add(GetUIPanel(area))
    end
    add(GameMenuFrame)
    add(SettingsPanel)
    add(_G.StandardActionsWindow)
    add(LootFrame)
    add(ContainerFrameCombinedBags)
    for i = 1, BAGS do
        add(_G["ContainerFrame" .. i])
    end
    add(_G.WorldMapFrame)
    -- Every other window the game knows of, however it was opened.
    for name in pairs(_G.UIPanelWindows or {}) do
        add(_G[name])
    end
    for _, name in ipairs(UISpecialFrames) do
        if not NUDGES[name] then
            add(_G[name])
        end
    end
    return list
end

local function closeButtonOf(window)
    local name = window:GetName()
    return window.CloseButton or window.ClosePanelButton or (name and _G[name .. "CloseButton"])
end

local function openWindows()
    local list = allWindows()
    if not gamepadUI() then
        return list
    end
    local ours = {}
    for _, window in ipairs(list) do
        if (window:GetName() or ""):find("^Standard") then
            ours[#ours + 1] = window
        end
    end
    return ours
end

-- What clicking the Cancel icon should press: the first window's close button, or a popup's "no".
local function closeTarget(windows)
    for _, window in ipairs(windows) do
        local name = window:GetName()
        for _, button in pairs({ closeButtonOf(window), name and _G[name .. "Button2"] }) do
            if button:IsVisible() then
                return button
            end
        end
    end
end

-- B and 7 ----------------------------------------------------------------

-- The controller's own Cancel stops a cast or drops the target, but closes nothing. So while anything
-- is up they are Escape itself; otherwise they are Cancel, which never opens the Game Menu.
local function somethingToClose(windows)
    if gamepadUI() then -- the game's own B does the rest
        return windows[1] ~= nil
    end
    if windows[1] or up(WorldMapFrame) or IsAnyBagOpen() then
        return true
    end
    for _, name in ipairs(UISpecialFrames) do
        if up(_G[name]) then
            return true
        end
    end
    return _G.Menu.GetManager():GetOpenMenu() ~= nil -- a right-click menu
end

local function setEscape(on)
    if on == escaping then
        return
    end
    escaping = on
    if not on then
        ClearOverrideBindings(escapeKeys)
        return
    end
    for _, key in ipairs(CANCEL_KEYS) do
        if GetBindingAction(key) == Standard.cancel.command then
            SetOverrideBinding(escapeKeys, false, key, "TOGGLEGAMEMENU")
        end
    end
end

-- A mouse click cannot press a key binding, so the Cancel icon cannot be Escape. It presses the open
-- window's own close button instead.
local function setCancelIcon(target)
    local icon = Standard.cancel.click
    if not icon or target == closing then
        return
    end
    closing = target
    icon:SetAttribute("type", target and "click" or "macro")
    icon:SetAttribute("clickbutton", target)
end

-- The D-pad in a window ---------------------------------------------------

local function spot(button)
    local x, y = button:GetCenter()
    local scale = button:GetEffectiveScale()
    return x * scale, y * scale
end

-- A side tab (down the edge of the character window and others) is not a button: the game acts as the
-- mouse comes up on it.
local function sideTab(frame)
    return frame.GetFinalIconAnchorOffsets ~= nil and frame:GetScript("OnMouseUp") ~= nil
end

local function clickable(frame)
    return frame:IsObjectType("Button") and frame:GetScript("OnClick") ~= nil
end

local function pressable(frame)
    if clickable(frame) then
        return frame:IsEnabled() or frame.standardChoice -- ours: greyed there says "chosen", not "no"
    end
    return sideTab(frame)
end

-- The part of the screen a list shows, inside what its own parent shows.
local function narrow(clip, frame)
    local left, bottom, width, height = nil, nil, nil, nil
    if frame.GetRect then
        left, bottom, width, height = frame:GetRect()
    end
    if not left then
        return clip
    end
    local scale = frame:GetEffectiveScale()
    local box = { left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale }
    if clip then
        box = { math.max(box[1], clip[1]), math.max(box[2], clip[2]),
            math.min(box[3], clip[3]), math.min(box[4], clip[4]) }
    end
    return box
end

local function inside(button, clip)
    if not clip then
        return true
    end
    local x, y = spot(button)
    return x >= clip[1] and y >= clip[2] and x <= clip[3] and y <= clip[4]
end

-- Everything in a window that can be pressed, and what tabs it has. What has scrolled out of a list,
-- or cannot be seen, is left out.
local function collect(frame, found, tabs, close, clip, depth)
    if frame:IsForbidden() or not frame:IsShown() then
        return
    end
    if frame ~= close and pressable(frame) and frame:IsVisible() and frame:IsMouseEnabled() and frame:GetCenter()
        and not (frame.GetEffectiveAlpha and frame:GetEffectiveAlpha() < 0.05) and inside(frame, clip) then
        found[#found + 1] = frame
        if sideTab(frame) then
            tabs.side[#tabs.side + 1] = frame
        end
    end
    -- Tabs of the newer kind; the outermost of them are the window's own.
    if frame.SetTabSelectedCallback and frame.tabs and (not tabs.depth or depth < tabs.depth) then
        tabs.system, tabs.depth = frame, depth
    end
    if frame.DoesClipChildren and frame:DoesClipChildren() then
        clip = narrow(clip, frame)
    end
    local scrolled = frame:IsObjectType("ScrollFrame") and frame:GetScrollChild()
    for _, child in ipairs({ frame:GetChildren() }) do
        collect(child, found, tabs, close, child == scrolled and narrow(clip, frame) or clip, depth + 1)
    end
end

-- The highest, and of those on a line the one furthest left.
-- Only a slot of the bags. Every item button in the game answers "which bag?" (the buy-back button,
-- your equipment, loot), so it is the bags' own answer that is looked for.
local function bagGoods(button)
    local slot = _G.ContainerFrameItemButtonMixin
    return slot ~= nil and button.GetBagID == slot.GetBagID and type(button:GetBagID()) == "number"
        and button:GetID() > 0
end

local function isSquare(button)
    return bagGoods(button) or button.standardCell == true
end

local function topmost(list, pattern)
    local best, bestX, bestY
    for _, button in ipairs(list) do
        if not pattern or (button:GetName() or ""):find(pattern) then
            local x, y = spot(button)
            if not best or y > bestY + 8 or (y > bestY - 8 and x < bestX) then
                best, bestX, bestY = button, x, y
            end
        end
    end
    return best
end

local function startingAt(list)
    for _, pattern in ipairs(STARTS) do
        local button = topmost(list, pattern)
        if button then
            return button
        end
    end
    local items = {} -- in a window with bag slots, on the first of them
    for _, button in ipairs(list) do
        if bagGoods(button) then
            items[#items + 1] = button
        end
    end
    return topmost(items) or topmost(list)
end

local function closestTo(list, fromX, fromY)
    local best, score
    for _, button in ipairs(list) do
        local x, y = spot(button)
        local away = (x - fromX) ^ 2 + (y - fromY) ^ 2
        if not score or away < score then
            best, score = button, away
        end
    end
    return best
end

-- The nearest button that way, favouring the ones straight ahead. Between squares of the bags it is
-- stricter: sideways never leaves the row, and up or down goes one row at a time.
local function nearest(dx, dy)
    local fromX, fromY = spot(current)
    local best, score, square, first, second
    local inGrid = isSquare(current)
    local half = math.max(18 * current:GetEffectiveScale(), 1)
    for _, button in ipairs(buttons) do
        if button ~= current then
            local x, y = spot(button)
            local along = (x - fromX) * dx + (y - fromY) * dy
            local across = math.abs((x - fromX) * dy) + math.abs((y - fromY) * dx)
            if along > 1 then
                if inGrid and isSquare(button) then
                    local a, b = along, across
                    if dx ~= 0 then
                        a, b = across < half and along or nil, 0
                    elseif along <= half then
                        a = nil -- the same row, a touch higher or lower
                    end
                    if a and (not first or a < first - 1 or (a < first + 1 and b < second)) then
                        square, first, second = button, a, b
                    end
                elseif not score or along + 2 * across < score then
                    best, score = button, along + 2 * across
                end
            end
        end
    end
    return square or best
end

local function merchantGoods(button)
    return (button:GetName() or ""):find("^MerchantItem%d+ItemButton$") ~= nil
end

-- Goods in a shop or a bag are bought, sold and used with the right button.
local function mouseFor(button)
    local slot = bagGoods(button)
    if slot and GetCursorInfo() then
        return "LeftButton"
    end
    if slot or merchantGoods(button) or button.GetBankTabID then
        return "RightButton"
    end
    return "LeftButton"
end

-- Shows what the mouse would show over the button. For goods the tooltip is asked for directly: the
-- game's own code for them notes things down that a later click reads, and run by an addon that would
-- get the buying or using refused.
local function hover(button)
    if merchantGoods(button) then
        GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
        if MerchantFrame.selectedTab == 2 then
            GameTooltip:SetBuybackItem(button:GetID())
        else
            GameTooltip:SetMerchantItem(button:GetID())
        end
        GameTooltip:Show()
    elseif bagGoods(button) then
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        GameTooltip:SetBagItem(button:GetBagID(), button:GetID())
        GameTooltip:Show()
    elseif not button:IsProtected() then
        local script = button:GetScript("OnEnter")
        if script then
            pcall(script, button, false) -- the game's own code: a fault in it must not stop ours
        end
    end
end

local function unhover(button)
    if button and not (merchantGoods(button) or bagGoods(button) or button:IsProtected()) then
        local script = button:GetScript("OnLeave")
        if script then
            pcall(script, button, false)
        end
    end
    GameTooltip:Hide()
end

-- As a mouse coming down and up on it.
local function tap(frame)
    if frame and frame:IsVisible() then
        for _, event in ipairs({ "OnMouseDown", "OnMouseUp" }) do
            local script = frame:GetScript(event)
            if script then
                script(frame, "LeftButton", true)
            end
        end
    end
end

-- Points one of our secure buttons at what it presses. A side tab cannot be clicked, only tapped.
local function aim(ours, target)
    local click = target and clickable(target)
    ours.tap = not click and target or nil
    ours:SetAttribute("clickbutton", click and target or nil)
end

-- X picks up the item, or puts down what is held; Y offers what else can be done with it.
local ITEM_KEYS = { StandardItemMove = { "PAD3", "5" }, StandardItemMore = { "PAD4", "6" } }

local function setItemKeys(want)
    if want == onSlot then
        return
    end
    onSlot = want
    ClearOverrideBindings(itemKeys)
    if want then
        for name, keys in pairs(ITEM_KEYS) do
            for _, key in ipairs(keys) do
                SetOverrideBindingClick(itemKeys, true, key, name)
            end
        end
    end
end

local function moveItem()
    if current and bagGoods(current) and not InCombatLockdown() then
        C_Container.PickupContainerItem(current:GetBagID(), current:GetID())
    end
end

-- A menu of the game's kind, beside the slot. The D-pad and A work it like any other list.
local function listBeside(button, fill)
    local menu = MenuUtil.CreateContextMenu(cursor, function(_, root) fill(root) end)
    if menu and menu.SetPoint then
        menu:ClearAllPoints()
        menu:SetPoint("BOTTOMRIGHT", button, "TOPLEFT", 0, 0)
    end
end

local function sameItem(bag, slot, was)
    local info = C_Container.GetContainerItemInfo(bag, slot)
    return info ~= nil and info.itemID == was.itemID and info.stackCount == was.stackCount
        and not info.isLocked and not GetCursorInfo()
end

local function askDelete(button, bag, slot, info)
    listBeside(button, function(root)
        local count = (info.stackCount or 1) > 1 and " x" .. info.stackCount or ""
        root:CreateTitle("Delete " .. (info.hyperlink or "this") .. count .. "?")
        root:CreateButton("Keep", function() end)
        root:CreateButton("Delete", function()
            if sameItem(bag, slot, info) then -- only what was asked about
                C_Container.PickupContainerItem(bag, slot)
                if CursorHasItem() then
                    DeleteCursorItem()
                end
            end
        end)
    end)
end

local function itemMenu()
    local button = current
    if not button or not bagGoods(button) or InCombatLockdown() or GetCursorInfo() then
        return
    end
    local bag, slot = button:GetBagID(), button:GetID()
    local info = C_Container.GetContainerItemInfo(bag, slot)
    if not info then
        return
    end
    listBeside(button, function(root)
        root:CreateTitle(info.hyperlink or "Item")
        root:CreateButton("Move", function()
            if sameItem(bag, slot, info) then
                C_Container.PickupContainerItem(bag, slot)
            end
        end)
        if (info.stackCount or 1) > 1 then
            root:CreateButton("Split in half", function()
                if sameItem(bag, slot, info) then
                    C_Container.SplitContainerItem(bag, slot, math.floor(info.stackCount / 2))
                end
            end)
        end
        -- Rare things and better the game makes you type a word to destroy: not two presses here.
        if (info.quality or 0) < 3 then
            root:CreateButton("Delete...", function()
                C_Timer.After(0, function() askDelete(button, bag, slot, info) end) -- after this list shuts
            end)
        end
    end)
end

local function setSwapped(on)
    if on == swapped then
        return
    end
    swapped = on
    Standard.swapped = on or nil -- the action bars then light nothing
    ClearOverrideBindings(swapKeys)
    for _, mods in ipairs(on and HELD or {}) do
        for _, way in ipairs(MOVES) do
            for _, key in ipairs(way.keys) do
                SetOverrideBindingClick(swapKeys, false, mods .. key, "StandardFocus" .. way.name)
            end
        end
        for _, key in ipairs(SELECT_KEYS) do
            SetOverrideBindingClick(swapKeys, false, mods .. key, "StandardSelectButton", "LeftButton")
        end
    end
    if Standard.RefreshBars then
        Standard.RefreshBars()
    end
end

local function triggerDown()
    return (IsShiftKeyDown() or IsAltKeyDown()) and true or false
end

local function focus(button)
    setItemKeys(bagGoods(button) and not slots[button] or false)
    if isSquare(button) then
        lastSquare = button
    end
    local slot = slots[button]
    local target = slot and "StandardPlaceButton" or "StandardSelectButton"
    local mouse = slot and "LeftButton" or mouseFor(button)
    cursor:ClearAllPoints()
    cursor:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    cursor:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
    cursor:Show()
    if button ~= current then
        if current then
            unhover(current)
        end
        current = button
        if not slot then
            home = button
            aim(press, button)
            hover(button)
        end
    end
    -- Only on a change: every new binding makes the game redraw its action bars.
    if target .. mouse ~= pressing then
        pressing = target .. mouse
        for _, key in ipairs(SELECT_KEYS) do
            SetOverrideBindingClick(focusKeys, false, key, target, mouse)
        end
    end
end

-- While something is picked up every bar has to be there, in All or Active. If our window goes while
-- it is, it is put down, so nothing is left on a cursor the controller cannot see.
local function setPlacing(on)
    if on == placing then
        return
    end
    placing = on
    Standard.SetPlacing(on) -- Bars.lua
    if not on and not up(_G.StandardActionsWindow) then
        ClearCursor()
    end
end

local function showing(tab)
    if tab.IsSelected then
        return tab:IsSelected()
    end
    if tab.GetChecked then
        return tab:GetChecked()
    end
    return tab.SelectedTexture ~= nil and tab.SelectedTexture:IsShown()
end

-- Tabs an addon of ours has put on a window, kept here so that nothing is written into the game's frame.
local added = {}
function Standard.SetTabs(window, list, selected)
    added[window] = { list = list, selected = selected }
end

-- A window of ours that is answered before anything behind it.
function Standard.AddPopup(name)
    POPUPS[#POPUPS + 1] = name
end

-- A window's tabs in order, and which one is showing.
local function tabsOf(window, seen)
    local list, at = {}, nil
    local own = added[window]
    if own and own.list[1]:IsVisible() then
        return own.list, own.selected()
    end
    local count, name = window.numTabs, window:GetName()
    if count and count > 1 and type(window.selectedTab) == "number" then
        for i = 1, count do
            list[i] = window.Tabs and window.Tabs[i] or name and _G[name .. "Tab" .. i] or false
        end
        return list, window.selectedTab
    end
    for _, key in ipairs(NAMED_TABS[name or ""] or {}) do
        local tab = window[key]
        if tab then
            list[#list + 1] = tab
            at = showing(tab) and #list or at
        end
    end
    if at then
        return list, at
    end
    if #seen.side > 1 then
        table.sort(seen.side, function(a, b) -- from the top down
            return select(2, spot(a)) > select(2, spot(b))
        end)
        for i, tab in ipairs(seen.side) do
            at = showing(tab) and i or at
        end
        return seen.side, at or 1
    end
    if seen.system then
        for i, tab in ipairs(seen.system.tabs) do
            list[i] = tab
            at = tab.tabID == seen.system.selectedTabID and i or at
        end
        if at then
            return list, at
        end
    end
end

-- The tab that many along from the one showing.
local function tabAlong(list, at, step)
    for i = 1, #list - 1 do
        local tab = list[(at - 1 + step * i) % #list + 1]
        if tab and tab:IsVisible() and (not tab.IsEnabled or tab:IsEnabled()) then
            return tab
        end
    end
end

-- The shoulders turn the tabs of the first window that has any.
local function setTurns(list, at)
    local any = false
    for i, way in ipairs(TURNS) do
        local tab = list and tabAlong(list, at, way.step)
        aim(turners[i], tab)
        any = any or tab ~= nil
    end
    if any == turning then
        return
    end
    turning = any
    if not any then
        ClearOverrideBindings(tabKeys)
        return
    end
    for _, way in ipairs(TURNS) do
        for _, key in ipairs(way.keys) do
            SetOverrideBindingClick(tabKeys, false, key, "StandardTab" .. way.name)
        end
    end
end

local function release()
    setPlacing(false)
    if not current then
        return
    end
    unhover(current)
    current, buttons, pressing, home, slots = nil, {}, nil, nil, {}
    lastSquare = nil -- the bags open again on their first item
    resume = nil
    setSwapped(false)
    Standard.focused = nil
    cursor:Hide()
    setItemKeys(false)
    ClearOverrideBindings(focusKeys)
    ClearOverrideBindings(tabKeys)
    turning = false
end

local function build()
    if cursor then
        return
    end
    cursor = CreateFrame("Frame", nil, UIParent)
    cursor:SetFrameStrata("TOOLTIP")
    Standard.Glow(cursor)
    cursor:Hide()
    press = CreateFrame("Button", "StandardSelectButton", UIParent, "SecureActionButtonTemplate")
    press:SetAttribute("type", "click")
    press:SetAttribute("useOnKeyDown", false)
    press:RegisterForClicks("AnyUp")
    local function tapped(self)
        if self.tap then
            tap(self.tap)
        end
    end
    press:SetScript("PostClick", tapped)
    for i, way in ipairs(TURNS) do
        local turner = CreateFrame("Button", "StandardTab" .. way.name, UIParent, "SecureActionButtonTemplate")
        turner:SetAttribute("type", "click")
        turner:SetAttribute("useOnKeyDown", false)
        turner:RegisterForClicks("AnyUp")
        turner:SetScript("PostClick", tapped)
        turners[i] = turner
    end
    local place = CreateFrame("Button", "StandardPlaceButton", UIParent)
    place:RegisterForClicks("AnyUp")
    place:SetScript("OnClick", function()
        if current and slots[current] and not InCombatLockdown() then
            PlaceAction(current.action) -- what was there, if anything, is now picked up
        end
    end)
    for name, act in pairs({ StandardItemMove = moveItem, StandardItemMore = itemMenu }) do
        local button = CreateFrame("Button", name, UIParent)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", act)
    end
    for _, way in ipairs(MOVES) do
        local button = CreateFrame("Button", "StandardFocus" .. way.name, UIParent)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", function() Standard.MoveFocus(way.x, way.y) end)
    end
end

local function isIn(list, button)
    for _, other in ipairs(list) do
        if other == button then
            return true
        end
    end
    return false
end

-- Looks at what the open windows hold now. The lit button stays lit while it is there.
local function scan(windows)
    local found, isTab = {}, {}
    local turns, at
    for _, window in ipairs(windows) do
        local seen = { side = {} }
        collect(window, found, seen, closeButtonOf(window), nil, 0)
        local list, shown = tabsOf(window, seen)
        for _, tab in pairs(list or {}) do
            if tab then
                isTab[tab] = true
            end
        end
        for _, tab in pairs(window.Tabs or {}) do
            isTab[tab] = true
        end
        if list and not turns then
            turns, at = list, shown
        end
    end
    if not found[1] then
        release()
        return
    end
    build()
    local content = {} -- where the glow may start: not on a tab
    for _, button in ipairs(found) do
        if not isTab[button] then
            content[#content + 1] = button
        end
    end
    setPlacing(up(_G.StandardActionsWindow) and GetCursorInfo() ~= nil)
    local wasSlot = slots[current]
    slots = {}
    if placing then
        for _, button in ipairs(Standard.SlotButtons()) do
            slots[button] = true
            found[#found + 1] = button
        end
    end
    local actions = {}
    for _, name in ipairs(ACTIONS) do
        if _G[name] and isIn(content, _G[name]) then
            actions[#actions + 1] = _G[name]
        end
    end
    local holding = triggerDown() and actions[1] ~= nil and not placing
    local back = swapped and not holding
    if holding then
        if not swapped then
            resume = current and isIn(found, current) and current or lastSquare
        end
        found, content = actions, actions
    end
    buttons = found
    setTurns(turns, at)
    local lit = current and isIn(found, current) and current
    if back then
        lit = resume and isIn(found, resume) and resume or nil -- the trigger is let go
    elseif holding then
        lit = lit or actions[1]
    elseif not lit and wasSlot then
        lit = home and isIn(found, home) and home -- put down: back to where it was picked up
    elseif not lit and current and current:IsVisible() and current.IsEnabled and not current:IsEnabled() then
        lit = closestTo(content, spot(current)) -- greyed out by being pressed: stay where it was
    end
    if not current then
        for _, way in ipairs(MOVES) do
            for _, key in ipairs(way.keys) do
                SetOverrideBindingClick(focusKeys, false, key, "StandardFocus" .. way.name)
            end
        end
    end
    Standard.focused = true
    setSwapped(holding)
    if not lit and lastSquare and isIn(found, lastSquare) then
        lit = lastSquare -- its own list has shut: stay on the item
    end
    focus(lit or startingAt(content) or found[1])
end

-- Scrolling ----------------------------------------------------------------

local function isWithin(frame, list)
    while frame do
        if frame == list then
            return true
        end
        frame = frame:GetParent()
    end
    return false
end

-- The list a button is in, if the mouse wheel scrolls it.
local function listOf(button)
    local frame = button:GetParent()
    while frame do
        if frame:GetScript("OnMouseWheel") and (frame.GetScrollPercentage or frame:IsObjectType("ScrollFrame")) then
            return frame
        end
        frame = frame:GetParent()
    end
end

local function canScroll(list, upwards)
    if list.GetScrollPercentage then
        if list.HasScrollableExtent and not list:HasScrollableExtent() then
            return false
        end
        local at = list:GetScrollPercentage()
        if upwards then
            return at > 0.001
        end
        return at < 0.999
    end
    local at = list:GetVerticalScroll()
    if upwards then
        return at > 0.5
    end
    return at < list:GetVerticalScrollRange() - 0.5
end

-- One press of the D-pad. At the edge of a list that has more, the list moves instead of the glow
-- leaving it.
function Standard.MoveFocus(dx, dy)
    if not current or fighting or InCombatLockdown() then
        return
    end
    local button = nearest(dx, dy)
    local list = dy ~= 0 and listOf(current)
    if list and not (button and isWithin(button, list)) and canScroll(list, dy > 0) then
        local x, y = spot(current)
        list:GetScript("OnMouseWheel")(list, dy)
        scan(openWindows()) -- what has come into view
        local there = {}
        for _, other in ipairs(buttons) do
            if isWithin(other, list) then
                there[#there + 1] = other
            end
        end
        button = closestTo(there, x, y)
    end
    if button then
        focus(button)
    end
end

-- What a window offered, kept with the saved settings, so that one that misbehaves can be looked into.
local told = false
local function look(windows)
    local ok, problem = pcall(scan, windows)
    local db = _G.StandardDB
    if not db then
        return
    end
    db.windows = db.windows or {}
    local first = windows[1]
    local name = first and first.GetName and first:GetName()
    if not ok then
        db.windows.problem = (name or "?") .. ": " .. tostring(problem)
        if not told then
            told = true
            print("|cff33ccffStandard|r could not read a window: " .. tostring(problem))
        end
    elseif name then
        db.windows[name] = #buttons .. " buttons, tabs " .. (turning and "yes" or "no")
    end
end

local function letGo()
    release()
    if Standard.cancel then
        setEscape(false)
        setCancelIcon(nil)
    end
    windowCount = 0
end

-- Is B, or 7, down at this moment?
local function cancelHeld()
    if IsKeyDown("7") and GetBindingAction("7") == Standard.cancel.command then
        return true
    end
    local device = C_GamePad.GetActiveDeviceID()
    local state = device and C_GamePad.GetDeviceMappedState(device)
    local index = C_GamePad.ButtonBindingToIndex("PAD2")
    return state ~= nil and index ~= nil and state.buttons[index + 1] == true
end

-- Hide, not HideUIPanel: the game refuses that one from an addon in a fight, and repairs after this.
GameMenuFrame:HookScript("OnShow", function(menu)
    if escaping and InCombatLockdown() and cancelHeld() then
        menu:Hide()
    end
end)

-- Which keys were still ours a moment into the last fight, saved for looking into a complaint: it is
-- written to disk at the next /reload.
local function record()
    local db = _G.StandardDB
    if db then
        local held = {}
        for _, key in ipairs({ "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD1", "PAD2",
            "PADLSHOULDER", "PADRSHOULDER", "1", "7" }) do
            held[key] = GetBindingAction(key, true)
        end
        db.fight = { version = Standard.version, locked = InCombatLockdown(), keys = held }
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event)
    fighting = event == "PLAYER_REGEN_DISABLED"
    letGo()
    if fighting then -- the last moment keys can be changed: give them all back, whatever we think we hold
        ClearOverrideBindings(focusKeys)
        ClearOverrideBindings(tabKeys)
        ClearOverrideBindings(itemKeys)
        onSlot = false
        turning = false
        if Standard.cancel and Standard.BarsOn() and not gamepadUI() then
            setEscape(true)
        end
        C_Timer.After(1, record)
    end
end)
-- Every frame, so a second press of B cannot reach a window that has just closed.
frame:SetScript("OnUpdate", function(_, elapsed)
    if fighting or InCombatLockdown() or not Standard.cancel then
        return
    end
    if not Standard.BarsOn() then
        letGo()
        return
    end
    local windows = openWindows()
    setEscape(somethingToClose(windows))
    setCancelIcon(closeTarget(windows))
    local down = triggerDown()
    if down ~= wasDown then
        wasDown, windowCount = down, -1 -- look at once
    end
    elapsedSince = elapsedSince + elapsed
    if #windows ~= windowCount or elapsedSince >= RESCAN then
        windowCount, elapsedSince = #windows, 0
        look(windows)
    end
end)
