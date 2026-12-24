-- Standard: while a window of the game's is open, the window has the controller.
--   * The D-pad (or the arrows, or 1-4) moves a glow over its buttons, and A (or 8) presses the lit one.
--   * The shoulders (or 9 and 0) turn the window's tabs, if it has any.
--   * B (or 7) is Escape and closes it. Clicking the Cancel icon closes it too.
--   * Our own window is one of them. Pick something up in it and the glow can reach the action bars:
--     A puts it on the lit slot.
--   * With nothing open, the keys are the action bar's again.
-- None of this happens in a fight: the game lets no key change then.
--
-- A press goes through a secure button of ours that clicks the game's own, so buying, selling,
-- accepting and logging out run as they do from a mouse.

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
-- Where the glow starts, if the window has one of these: goods, or the button that says yes.
local STARTS = { "^MerchantItem%d+ItemButton$", "AcceptButton$", "CompleteButton$", "CompleteQuestButton$" }

local focusKeys = CreateFrame("Frame")  -- owns the D-pad and A while a window has them
local escapeKeys = CreateFrame("Frame") -- owns B while it is Escape
local tabKeys = CreateFrame("Frame")    -- owns the shoulders while there are tabs to turn
local turners, turning = {}, false      -- the secure buttons the shoulders click
local placing = false                   -- something is picked up, to go on an action bar
local slots, home = {}, nil             -- the bar buttons the glow can reach, and where it came from
local cursor, press                     -- the glow, and the secure button A clicks
local current, buttons = nil, {}        -- the lit button, and all the window's
local pressing                          -- the mouse button A is bound to press with
local escaping = false
local closing                           -- the close button the Cancel icon clicks
local windowCount, elapsedSince = 0, 0

local function up(frame)
    return frame ~= nil and frame:IsShown()
end

-- The game's windows that are up. A popup is answered first, so it is then the only one.
local function openWindows()
    local list, seen = {}, {}
    local function add(frame)
        if up(frame) and not seen[frame] then
            seen[frame] = true
            list[#list + 1] = frame
        end
    end
    for i = 1, 4 do
        add(_G["StaticPopup" .. i])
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
    return list
end

local function closeButtonOf(window)
    local name = window:GetName()
    return window.CloseButton or window.ClosePanelButton or (name and _G[name .. "CloseButton"])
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

local function collect(frame, found, close)
    if frame:IsForbidden() or not frame:IsShown() then
        return
    end
    if frame ~= close and frame:IsObjectType("Button") and frame:IsVisible()
        and (frame:IsEnabled() or frame.standardChoice) -- ours: greyed there says "chosen", not "no"
        and frame:IsMouseEnabled() and frame:GetScript("OnClick") and frame:GetCenter() then
        found[#found + 1] = frame
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        collect(child, found, close)
    end
end

-- The highest, and of those on a line the one furthest left.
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
    return topmost(list)
end

-- The nearest button that way, favouring the ones straight ahead.
local function nearest(dx, dy)
    local fromX, fromY = spot(current)
    local best, score
    for _, button in ipairs(buttons) do
        if button ~= current then
            local x, y = spot(button)
            local along = (x - fromX) * dx + (y - fromY) * dy
            local across = math.abs((x - fromX) * dy) + math.abs((y - fromY) * dx)
            if along > 1 and (not score or along + 2 * across < score) then
                best, score = button, along + 2 * across
            end
        end
    end
    return best
end

local function merchantGoods(button)
    return (button:GetName() or ""):find("^MerchantItem%d+ItemButton$") ~= nil
end

-- Only a slot of the bags. Every item button in the game answers "which bag?" (the buy-back button,
-- your equipment, loot), so it is the bags' own answer that is looked for.
local function bagGoods(button)
    local slot = _G.ContainerFrameItemButtonMixin
    return slot ~= nil and button.GetBagID == slot.GetBagID and type(button:GetBagID()) == "number"
        and button:GetID() > 0
end

-- Goods in a shop or a bag are bought, sold and used with the right button.
local function mouseFor(button)
    if merchantGoods(button) or bagGoods(button) or button.GetBankTabID then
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

local function focus(button)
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
            press:SetAttribute("clickbutton", button)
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

-- The tab that many along from the one showing, in the first window that has tabs.
local function tabAlong(windows, step)
    for _, window in ipairs(windows) do
        local count, name, at = window.numTabs, window:GetName(), window.selectedTab
        if count and count > 1 and type(at) == "number" then
            for i = 1, count - 1 do
                local index = (at - 1 + step * i) % count + 1
                local tab = window.Tabs and window.Tabs[index] or name and _G[name .. "Tab" .. index]
                if tab and tab:IsVisible() and tab:IsEnabled() then
                    return tab
                end
            end
        end
    end
end

local function setTurns(windows)
    local any = false
    for i, way in ipairs(TURNS) do
        local tab = tabAlong(windows, way.step)
        turners[i]:SetAttribute("clickbutton", tab)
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
    Standard.focused = nil
    cursor:Hide()
    ClearOverrideBindings(focusKeys)
    ClearOverrideBindings(tabKeys)
    turning = false
end

local function move(dx, dy)
    if current and not InCombatLockdown() then
        local button = nearest(dx, dy)
        if button then
            focus(button)
        end
    end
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
    for i, way in ipairs(TURNS) do
        local turner = CreateFrame("Button", "StandardTab" .. way.name, UIParent, "SecureActionButtonTemplate")
        turner:SetAttribute("type", "click")
        turner:SetAttribute("useOnKeyDown", false)
        turner:RegisterForClicks("AnyUp")
        turners[i] = turner
    end
    local place = CreateFrame("Button", "StandardPlaceButton", UIParent)
    place:RegisterForClicks("AnyUp")
    place:SetScript("OnClick", function()
        if current and slots[current] and not InCombatLockdown() then
            PlaceAction(current.action) -- what was there, if anything, is now picked up
        end
    end)
    for _, way in ipairs(MOVES) do
        local button = CreateFrame("Button", "StandardFocus" .. way.name, UIParent)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", function() move(way.x, way.y) end)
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

local function closestTo(list, from)
    local fromX, fromY = spot(from)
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

-- Looks at what the open windows hold now. The lit button stays lit while it is there.
local function scan(windows)
    local found, tabs = {}, {}
    for _, window in ipairs(windows) do
        collect(window, found, closeButtonOf(window))
        for _, tab in pairs(window.Tabs or {}) do
            tabs[tab] = true
        end
    end
    if not found[1] then
        release()
        return
    end
    build()
    local content = {} -- where the glow may start: not on a tab
    for _, button in ipairs(found) do
        if not tabs[button] then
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
    buttons = found
    setTurns(windows)
    local lit = current and isIn(found, current) and current
    if not lit and wasSlot then
        lit = home and isIn(found, home) and home -- put down: back to where it was picked up
    elseif not lit and current and current:IsVisible() and not current:IsEnabled() then
        lit = closestTo(content, current) -- greyed out by being pressed: stay where it was
    end
    if not current then
        for _, way in ipairs(MOVES) do
            for _, key in ipairs(way.keys) do
                SetOverrideBindingClick(focusKeys, false, key, "StandardFocus" .. way.name)
            end
        end
    end
    Standard.focused = true
    focus(lit or startingAt(content) or found[1])
end

local function letGo()
    release()
    if Standard.cancel then
        setEscape(false)
        setCancelIcon(nil)
    end
    windowCount = 0
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:SetScript("OnEvent", letGo) -- as a fight starts: the last moment keys can be changed
-- Every frame, so a second press of B cannot reach a window that has just closed.
frame:SetScript("OnUpdate", function(_, elapsed)
    if InCombatLockdown() or not Standard.cancel then
        return
    end
    if not Standard.BarsOn() then
        letGo()
        return
    end
    local windows = openWindows()
    setEscape(somethingToClose(windows))
    setCancelIcon(closeTarget(windows))
    elapsedSince = elapsedSince + elapsed
    if #windows ~= windowCount or elapsedSince >= RESCAN then
        windowCount, elapsedSince = #windows, 0
        scan(windows)
    end
end)
