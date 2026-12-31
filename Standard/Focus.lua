-- Standard: while a window of the game's is open, the window has the controller. That is any window,
-- popup or drop-down list.
--   * The D-pad (or the arrows, or 1-4) moves a glow over its buttons, and A (or 8) presses the lit one.
--     Past the end of a long list it scrolls, and the right stick scrolls it from anywhere in it.
--   * The shoulders (or 9 and 0) turn the window's tabs, if it has any: along the bottom, down the
--     side or along the top.
--   * B (or 7) is Escape and closes it. Clicking the Cancel icon closes it too.
--   * Our own window is one of them. Drag something out of it and the glow can reach the action bars:
--     A puts it on the lit slot.
--   * In the bags, a trigger held (Shift or Alt) puts the glow on the junk and sort buttons; let go, and
--     it is back where it was.
--   * With two windows open the D-pad stays in the one it is in: left and right cross over only from its
--     edge, up and down never do. A trigger and a shoulder go straight to the next window.
--   * A bar under the window, like the game's own, says what A, X, Y and B do to what is lit.
--   * On a spell or a macro, Y puts it on a button. At a trainer, A on a skill goes to Train, and on
--     the chosen skill X trains it. At a vendor the glow starts on selling the junk.
--   * A tip or tutorial that comes up on its own leaves the D-pad alone; B closes it.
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
local PUSH = 0.35   -- how far the right stick is off centre before it scrolls
local NOTCHES = 12  -- of the mouse wheel a second, with the stick all the way over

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
local X_KEYS, Y_KEYS = { "PAD3", "5" }, { "PAD4", "6" }
local CANCEL_KEYS = { "PAD2", "7" }
local HELD = { "SHIFT-", "ALT-", "ALT-SHIFT-" } -- how the keys come through with a trigger down
-- Where the glow starts, if the window has one of these: goods, or the button that says yes. A button
-- of ours marks itself standardStart instead.
local STARTS = { "^MerchantItem%d+ItemButton$", "AcceptButton$", "CompleteButton$", "CompleteQuestButton$",
    "^CharacterHeadSlot$" }
-- Answered before anything behind them. An open drop-down list comes before these.
local POPUPS = { "StackSplitFrame", "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4",
    "DropDownList1", "DropDownList2" }
-- Another addon's nudge that comes up by itself. Taking the D-pad for it would take it mid-stride;
-- B still closes it.
local NUDGES = { ForeverDungeonJournalRPGDone = true }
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
local itemKeys = keyOwner()             -- owns X and Y where they do something to what is lit
local tipKeys = keyOwner()              -- owns B while a tip is up and no window is
local windowKeys = keyOwner()           -- owns a trigger with a shoulder while two windows are up
local fighting = false                  -- from the first word of a fight: the game may not be locked yet
local turners, turning = {}, false      -- the secure buttons the shoulders click
local placing = false                   -- something is picked up, to go on an action bar
local slots, home = {}, nil             -- the bar buttons the glow can reach, and where it came from
local cursor, press                     -- the glow, and the secure button A clicks
local current, buttons = nil, {}        -- the lit button, and all the window's
local stick, hearing                    -- our frame that the right stick talks to, while the glow is up
local pushed, owed = 0, 0               -- how far it is pushed, and how much of a notch is due
local pressing                          -- the mouse button A is bound to press with
local keysFor = ""                      -- what X and Y are bound to
local dismissing                        -- the button B clicks to close a tip
local ownerOf = {}                      -- the window each button is in
local order, memory = {}, {}            -- the windows with buttons, and what was last lit in each
local switched = false                  -- a trigger and a shoulder moved the glow: leave it there
local shopping = false                  -- a vendor was up at the last look
local menus = {}                        -- every drop-down and submenu that is up, the newest last
local newMenu                           -- one that has just opened, for the glow to go into
local act                               -- the secure button X presses Train with
local hints                             -- the bar that says what the buttons do
local shoulders                         -- LB and RB by the tabs they turn
local wanted                            -- what a window of ours asks to have lit next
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

-- A submenu is a frame of its own that the menu's manager does not hand out, so each one is noted as
-- it opens.
if EventRegistry and EventRegistry.RegisterCallback then
    local function forget(menu)
        for i = #menus, 1, -1 do
            if menus[i] == menu then
                table.remove(menus, i)
            end
        end
    end
    EventRegistry:RegisterCallback("MenuProxy.OnShow", function(_, menu)
        forget(menu)
        menus[#menus + 1], newMenu = menu, menu
    end, {})
    EventRegistry:RegisterCallback("MenuProxy.OnHide", function(_, menu)
        forget(menu)
        newMenu = newMenu ~= menu and newMenu or nil
    end, {})
end

-- Tips and tutorials that come up by themselves, each with the button that closes it.
local function tips()
    local list = {}
    local function add(frame, okay, close)
        if usable(frame) and frame:IsVisible() then
            local button = okay and okay:IsVisible() and okay or close and close:IsVisible() and close
            if button then
                list[#list + 1] = { frame = frame, button = button }
            end
        end
    end
    local pool = _G.HelpTip and _G.HelpTip.framePool
    if pool then
        for frame in pool:EnumerateActive() do
            add(frame, frame.OkayButton, frame.CloseButton)
        end
    end
    add(_G.TutorialFrame, _G.TutorialFrameOkayButton, _G.TutorialFrameCloseButton)
    return list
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
    local root = _G.Menu.GetManager():GetOpenMenu() -- a drop-down or right-click list
    if root then
        for i = #menus, 1, -1 do
            add(menus[i]) -- its submenus, the newest first
        end
        add(root)
    end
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
    if list[1] then -- with a window up, a tip's button can be reached like any other
        for _, tip in ipairs(tips()) do
            add(tip.frame)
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
        return frame:IsEnabled() or frame.standardChoice -- ours: greyed, but the glow stays on it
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

local function merchantGoods(button)
    return (button:GetName() or ""):find("^MerchantItem%d+ItemButton$") ~= nil
end

local function isSquare(button)
    return bagGoods(button) or merchantGoods(button) or button.standardCell == true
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

-- Those of list that carry a mark of ours.
local function marked(list, mark)
    local out = {}
    for _, button in ipairs(list) do
        if button[mark] then
            out[#out + 1] = button
        end
    end
    return out
end

-- What a trigger goes to. A button of ours marks itself standardByTrigger, with a word for the bar if it
-- wants one; the game's button that sorts the bags is the one other.
local function byTrigger(button)
    return button.standardByTrigger or button == _G.BagItemAutoSortButton
end

-- The one furthest left, and of those above one another the higher.
local function leftmost(list)
    local best, bestX, bestY
    for _, button in ipairs(list) do
        local x, y = spot(button)
        if not best or x < bestX - 8 or (x < bestX + 8 and y > bestY) then
            best, bestX, bestY = button, x, y
        end
    end
    return best
end

local function hasJunk()
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and not info.hasNoValue then
                return true
            end
        end
    end
    return false
end

local function shopOpen()
    return usable(_G.MerchantFrame)
end

local function startingAt(list)
    if shopOpen() then -- on selling the junk: the game's button, else the coin in the bags
        local button = topmost(list, "^MerchantSellAllJunkButton$")
            -- Only as the vendor comes up: going over to the bags later starts on the items.
            or topmost(list, "^MerchantItem%d+ItemButton$") and hasJunk() and topmost(marked(list, "standardSellsJunk"))
        if button then
            return button
        end
    end
    for _, pattern in ipairs(STARTS) do
        local button = topmost(list, pattern)
        if button then
            return button
        end
    end
    local ours = topmost(marked(list, "standardStart"))
    if ours then
        return ours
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
local function nearestOf(list, dx, dy)
    local fromX, fromY = spot(current)
    local best, score, square, first, second
    local inGrid = isSquare(current)
    local half = math.max(18 * current:GetEffectiveScale(), 1)
    for _, button in ipairs(list) do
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

-- Up and down stay in the window the glow is in. Left and right leave it only when there is nothing
-- further that way, and then to what is most nearly in line. The bar buttons are no window's, and are
-- reached from any side.
local function nearest(dx, dy)
    local here, elsewhere = {}, {}
    for _, button in ipairs(buttons) do
        local list = ownerOf[button] == ownerOf[current] and here or elsewhere
        list[#list + 1] = button
    end
    local found = nearestOf(here, dx, dy)
    if found then
        return found
    end
    if dy ~= 0 and ownerOf[current] then
        local bars = {}
        for _, button in ipairs(elsewhere) do
            bars[#bars + 1] = not ownerOf[button] and button or nil
        end
        elsewhere = bars
    end
    local fromX, fromY = spot(current)
    local best, score
    for _, button in ipairs(elsewhere) do
        local x, y = spot(button)
        local along = (x - fromX) * dx + (y - fromY) * dy
        local across = math.abs((x - fromX) * dy) + math.abs((y - fromY) * dx)
        if along > 1 and (not score or along + 8 * across < score) then
            best, score = button, along + 8 * across
        end
    end
    return best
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
    elseif not button:IsProtected() or button.standardWord then -- ours, secure or not
        local script = button:GetScript("OnEnter")
        if script then
            pcall(script, button, false) -- the game's own code: a fault in it must not stop ours
        end
    end
end

local function unhover(button)
    if button and not (merchantGoods(button) or bagGoods(button))
        and (button.standardWord or not button:IsProtected()) then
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

-- A line of a list that has a list of its own: it opens as the mouse comes down on it, not on a click.
local function hasSubmenu(frame)
    if not frame.GetElementDescription then
        return false
    end
    local ok, can = pcall(function() return frame:GetElementDescription():CanOpenSubmenu() end)
    return ok and can == true
end

-- Points one of our secure buttons at what it presses. A side tab cannot be clicked, only tapped.
local function aim(ours, target)
    local click = target and clickable(target) and not hasSubmenu(target)
    ours.tap = not click and target or nil
    ours:SetAttribute("clickbutton", click and target or nil)
end

-- What X and Y click while the glow is where they do something.
local function setContextKeys(x, y)
    local want = (x or "") .. "/" .. (y or "")
    if want == keysFor or (keysFor == "" and want == "/") then
        return
    end
    keysFor = want
    ClearOverrideBindings(itemKeys)
    -- X and Y are also attack and interact (Bars.lua), which have to stand aside for as long as a
    -- window holds them: they would take the key back.
    local taken = {}
    for name, keys in pairs({ [x or false] = X_KEYS, [y or false] = Y_KEYS }) do
        for _, key in ipairs(name and keys or {}) do
            taken[key] = true
        end
    end
    Standard.taken = taken
    if Standard.RefreshSwitches then
        Standard.RefreshSwitches()
    end
    for name, keys in pairs({ [x or false] = X_KEYS, [y or false] = Y_KEYS }) do
        if name then
            for _, key in ipairs(keys) do
                SetOverrideBindingClick(itemKeys, true, key, name)
            end
        end
    end
end

-- Where a button's spell is in the book: a row of the spellbook, or a spell on the professions page.
local function bookSlot(button)
    local parent = button:GetParent()
    if not (parent and C_SpellBook) then
        return nil
    end
    if parent.slotIndex and parent.spellBank then
        return parent.slotIndex, parent.spellBank
    end
    if button.UpdateDragSpell and parent.spellOffset then
        return button:GetID() + parent.spellOffset, Enum.SpellBookSpellBank.Player
    end
end

-- A spell of your own in the book: where it is, and what it is (one that is only ever on among them).
local function spellOf(button)
    local slot, bank = bookSlot(button)
    if not slot or (Enum.SpellBookSpellBank and bank == Enum.SpellBookSpellBank.Pet) then
        return nil -- the pet's go on its own bar
    end
    local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
    if not info or info.isOffSpec
        or (Enum.SpellBookItemType and info.itemType ~= Enum.SpellBookItemType.Spell) then
        return nil
    end
    return { slotIndex = slot, spellBank = bank }, info
end

-- A macro in the game's macro window: its number.
local function macroOf(button)
    local frame = _G.MacroFrame
    if not (frame and frame.macroBase and button.GetElementData and button:IsEnabled()) then
        return nil
    end
    local parent = button
    while parent and parent ~= frame do
        parent = parent:GetParent()
    end
    local index = parent and button:GetElementData()
    return type(index) == "number" and frame:GetMacroDataIndex(index) or nil
end

-- What the game's cursor can hold that an action button takes.
local BARABLE = { spell = true, item = true, macro = true, mount = true, companion = true,
    equipmentset = true, flyout = true, battlepet = true }

-- The game's own drag, run for the mouse. What it picks up that no action button takes is put back.
local function drag(button)
    pcall(button:GetScript("OnDragStart"), button, "LeftButton")
    local kind = GetCursorInfo()
    if not kind then
        local stop = button:GetScript("OnDragStop")
        if stop then
            pcall(stop, button) -- it was something being moved about, not picked up
        end
    elseif not BARABLE[kind] then
        ClearCursor()
    end
end

-- What Y puts on an action button from here, for anything but the bags' goods, or nothing: whatever
-- the mouse could drag there.
local function bindable(button)
    if slots[button] or merchantGoods(button) -- goods dragged off a vendor are being bought
        or (type(button.item) == "table" and button.item.title) then -- A does it on our own squares
        return nil
    end
    local slot, bank = bookSlot(button)
    if slot then
        local row, spell = spellOf(button)
        if row and not spell.isPassive then
            return { title = spell.name, texture = spell.iconID, pickup = function()
                C_SpellBook.PickupSpellBookItem(slot, bank)
            end }
        end
        local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
        local flyout = Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout
        if not (flyout and info and info.itemType == flyout) then
            return nil
        end
    end
    local index = macroOf(button)
    if index then
        local name, icon = GetMacroInfo(index)
        return { title = name, texture = icon, pickup = function() PickupMacro(index) end }
    end
    if button:GetScript("OnDragStart") then
        return { pickup = function() drag(button) end }
    end
end

local function putOnButton(item)
    if Standard.Bind then
        Standard.Bind(item) -- Actions.lua
    end
end

-- X: the item is picked up or put down.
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
    if not button or InCombatLockdown() or GetCursorInfo() then
        return
    end
    local fill = button.standardMenu and button.standardMenu() -- a square of ours with a list of its own
    if fill then
        listBeside(button, fill)
        return
    end
    if not bagGoods(button) then
        local item = bindable(button)
        if item then
            putOnButton(item)
        end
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
        root:CreateButton("Bind", function()
            C_Timer.After(0, function() -- after this list shuts
                local name = C_Item.GetItemInfo(info.itemID)
                putOnButton({ title = name or "Item", texture = info.iconFileID,
                    pickup = function() C_Item.PickupItem(info.itemID) end })
            end)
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

local function inTrainer(button)
    local frame = _G.ClassTrainerFrame
    local parent = button
    while parent and parent ~= frame do
        parent = parent:GetParent()
    end
    return frame ~= nil and parent == frame
end

local function trainButton()
    local button = _G.ClassTrainerTrainButton
    return usable(button) and button:IsVisible() and button or nil
end

-- Train, where X would press it: only on the skill it teaches, which the game marks. On any other it
-- would spend money on something that is not lit.
local function trainsAt(button)
    local train = trainButton()
    if train and inTrainer(button) and button.selectedTex and button.selectedTex:IsShown() then
        return train
    end
end

-- What A does to what is lit, in a word, or nothing.
local function wordFor(button)
    if slots[button] then
        return "Place"
    end
    if button.standardWord then -- a square of ours that says for itself
        return button.standardWord()
    end
    if bagGoods(button) then
        if GetCursorInfo() then
            return "Put down"
        end
        local info = C_Container.GetContainerItemInfo(button:GetBagID(), button:GetID())
        if not info then
            return nil
        elseif shopOpen() then
            return "Sell"
        elseif usable(_G.BankFrame) then
            return "Deposit"
        elseif usable(_G.SendMailFrame) then
            return "Attach"
        elseif usable(_G.TradeFrame) then
            return "Trade"
        elseif C_Item.IsEquippableItem and C_Item.IsEquippableItem(info.itemID) then
            return "Equip"
        elseif C_Item.GetItemSpell(info.itemID) then
            return "Use"
        elseif info.hasLoot then
            return "Open"
        end
        return nil
    end
    if merchantGoods(button) then
        return _G.MerchantFrame.selectedTab == 2 and "Buy back" or "Buy"
    end
    local name = button:GetName()
    if name == "MerchantSellAllJunkButton" then
        return "Sell junk"
    elseif name == "ClassTrainerTrainButton" then
        return "Train"
    elseif name == "BagItemAutoSortButton" then
        return "Sort bags"
    end
    local row, spell = spellOf(button)
    if row then
        return not spell.isPassive and "Cast" or nil
    end
    if type(button.item) == "table" and button.item.title then -- a square of the Standard window
        return "Bind"
    end
    return "Select"
end

-- What the bar says while button is lit.
local function hintFor(button)
    local prompts = {}
    local function add(word, ...)
        if word then
            prompts[#prompts + 1] = { word = word, ... }
        end
    end
    add(wordFor(button), "a")
    if bagGoods(button) and not slots[button] then
        add(GetCursorInfo() and "Put down" or "Move", "x")
        add("More", "y")
    elseif button.standardMenu and button.standardMenu() then
        add("More", "y")
    elseif bindable(button) then
        add("Bind", "y")
    end
    local train = trainsAt(button)
    if train then
        add("Train", "x")
        prompts[#prompts].off = not train:IsEnabled()
    elseif button.standardX then
        add(select(2, button.standardX()), "x")
    end
    if #order > 1 then
        add("Next window", "lt", "lb")
    end
    if button.standardTrigger then -- a button of ours says what a trigger does from it
        add(button.standardTrigger, "lt")
    end
    if bagGoods(button) then
        local word
        for _, other in ipairs(order.all) do
            if byTrigger(other) then
                word = type(other.standardByTrigger) == "string" and other.standardByTrigger or word or "Sort"
            end
        end
        add(word, "lt")
    end
    add("Close", "b")
    return prompts
end

local function hideHints()
    if hints then
        hints:Hide()
    end
end

-- A grid menu or the button chooser has taken the buttons: what a window's bar says is then untrue.
local function takenOver()
    if up(_G.StandardBindPrompt) then
        return true
    end
    for _, menu in ipairs(Standard.menus or {}) do
        if up(_G[menu.name .. "Menu"]) then
            return true
        end
    end
    return false
end

-- Tabs an addon of ours has put on a window, kept here so that nothing is written into the game's frame.
local added = {}

-- Where a frame is on the screen, in the screen's own pixels: left, bottom, width, height.
local function onScreen(frame)
    if not (frame and frame.GetRect) then
        return
    end
    local left, bottom, width, height = frame:GetRect()
    if left then
        local scale = frame:GetEffectiveScale()
        return left * scale, bottom * scale, width * scale, height * scale
    end
end

-- How much a bar put here would lie over the other open windows. One that frame is wholly inside, as a
-- dropped list is in its window, does not count.
local function covering(x, y, width, height, frame)
    local sum = 0
    local fx, fy, fw, fh = onScreen(frame)
    for _, window in ipairs(order) do
        local left, bottom, w, h = onScreen(window)
        if window ~= frame and left
            and not (fx >= left and fy >= bottom and fx + fw <= left + w and fy + fh <= bottom + h) then
            local across = math.min(x + width, left + w) - math.max(x, left)
            local tall = math.min(y + height, bottom + h) - math.max(y, bottom)
            sum = sum + math.max(across, 0) * math.max(tall, 0)
        end
    end
    return sum
end

-- The lowest a window reaches: its foot, or that of the tabs it has hanging under it.
local function footOf(window, bottom)
    local own, name = added[window], window.GetName and window:GetName()
    local tabs = {}
    for _, tab in ipairs(own and own.list or window.Tabs or {}) do
        tabs[#tabs + 1] = tab
    end
    for i = 1, name and window.numTabs or 0 do
        tabs[#tabs + 1] = _G[name .. "Tab" .. i]
    end
    for _, tab in pairs(tabs) do
        local left, low = onScreen(tab)
        if left and tab:IsVisible() then
            bottom = math.min(bottom, low)
        end
    end
    return bottom
end

-- The bar goes under frame and its tabs, or over it, or else beside it: the first of those that is on the
-- screen and lies over no other window, and failing that the one that lies over them least.
local function beside(frame)
    local left, bottom, width, height = onScreen(frame)
    local _, _, across, upward = onScreen(UIParent)
    if not (left and across) then
        hints:SetPoint("TOP", frame, "BOTTOM", 0, -4)
        return
    end
    local scale = hints:GetEffectiveScale()
    local w, h, gap = hints:GetWidth() * scale, hints:GetHeight() * scale, 4 * scale
    local middle = math.max(0, math.min(left + width / 2 - w / 2, across - w))
    local foot = footOf(frame, bottom)
    local places = {
        { "TOP", "BOTTOM", 0, -4 - (bottom - foot) / scale, x = middle, y = foot - gap - h },
        { "BOTTOM", "TOP", 0, 4, x = middle, y = bottom + height + gap },
        { "BOTTOMRIGHT", "BOTTOMLEFT", -4, 0, x = left - gap - w, y = bottom },
        { "BOTTOMLEFT", "BOTTOMRIGHT", 4, 0, x = left + width + gap, y = bottom },
    }
    local best, least = places[1], nil
    for _, place in ipairs(places) do
        if place.x >= 0 and place.x + w <= across and place.y >= 0 and place.y + h <= upward then
            local over = covering(place.x, place.y, w, h, frame)
            if not least or over < least then
                best, least = place, over
            end
        end
    end
    hints:SetPoint(best[1], frame, best[2], best[3], best[4])
end

local function showHints(prompts, frame)
    if takenOver() then
        hideHints()
        return
    end
    if not hints then
        hints = Standard.PromptBar(UIParent, "StandardHints")
        hints:SetFrameStrata("TOOLTIP")
        hints:SetClampedToScreen(true)
    end
    hints:Set(prompts, 560)
    hints:ClearAllPoints()
    if frame then
        beside(frame)
    else
        hints:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 190)
    end
    hints:Show()
end

local function keysAt(button)
    local x, y
    if bagGoods(button) and not slots[button] then
        x, y = "StandardItemMove", "StandardItemMore"
    elseif button.standardMenu and button.standardMenu() then
        y = "StandardItemMore"
    elseif bindable(button) then
        y = "StandardItemMore"
    end
    local train = trainsAt(button)
    if train then
        x = "StandardActButton"
        act:SetAttribute("clickbutton", train)
    elseif button.standardX then -- a button of ours says what X presses from it, and in what word
        x = "StandardActButton"
        act:SetAttribute("clickbutton", (button.standardX()))
    end
    setContextKeys(x, y)
end

-- Listens to the right stick, or stops.
local function hear(on)
    if stick and on ~= hearing then
        hearing, pushed, owed = on, 0, 0
        stick:EnableGamePadStick(on)
    end
end

local function focus(button)
    hear(true)
    keysAt(button)
    if ownerOf[button] then
        memory[ownerOf[button]] = button
    end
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
    showHints(hintFor(button), ownerOf[button])
end

-- A trigger and a shoulder: the next window, on what was last lit in it.
local function switchWindow(step)
    if not current or #order < 2 or fighting or InCombatLockdown() then
        return
    end
    local at = 1
    for i, window in ipairs(order) do
        at = window == ownerOf[current] and i or at
    end
    local window = order[(at - 1 + step) % #order + 1]
    local there = {}
    for _, button in ipairs(order.all) do
        if ownerOf[button] == window then
            there[#there + 1] = button
        end
    end
    local lit = memory[window]
    local found = false
    for _, button in ipairs(there) do
        found = found or button == lit
    end
    if swapped then -- the trigger was showing the bags' buttons: not while changing window
        switched = true
        setSwapped(false)
    end
    switched = switched or IsShiftKeyDown() or IsAltKeyDown()
    buttons = order.all
    lit = found and lit or startingAt(there)
    if lit then
        focus(lit)
    end
end

local switching = false
local function setSwitching(want)
    if want == switching then
        return
    end
    switching = want
    ClearOverrideBindings(windowKeys)
    for _, mods in ipairs(want and HELD or {}) do
        for _, way in ipairs(TURNS) do
            for _, key in ipairs(way.keys) do
                SetOverrideBindingClick(windowKeys, true, mods .. key, "StandardWindow" .. way.name)
            end
        end
    end
end

-- While something is picked up the glow can reach the action bars on show (in Active, hold a trigger
-- for its bar, as ever). If our window goes while it is, it is put down, so nothing is left on a cursor the controller cannot see.
local function setPlacing(on)
    if on == placing then
        return
    end
    placing = on
    -- The window for moving actions puts back what is held as it closes, so that is left to it.
    if not on and not up(_G.StandardActionsWindow) and not up(_G.StandardSpellbook)
        and not up(_G.StandardBindPrompt) then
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

function Standard.SetTabs(window, list, selected)
    added[window] = { list = list, selected = selected }
end

-- A window of ours that closes says where the glow was before it opened.
function Standard.Light(button)
    wanted = button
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

-- LB and RB at the ends of the tabs they turn, or neither.
local function markTabs(list)
    local first, last
    for _, tab in ipairs(list or {}) do
        if tab and tab:IsVisible() then
            first, last = first or tab, tab
        end
    end
    if not first then
        if shoulders then
            shoulders:Hide()
        end
        return
    end
    if not shoulders then
        shoulders = Standard.ShoulderMarks(UIParent)
        shoulders:SetFrameStrata("TOOLTIP")
    end
    local x, y = spot(first)
    local toX, toY = spot(last)
    shoulders:Place(first, last, math.abs(toX - x) > math.abs(toY - y))
end

-- The shoulders turn the tabs of the first window that has any.
local function setTurns(list, at)
    local any = false
    for i, way in ipairs(TURNS) do
        local tab = list and tabAlong(list, at, way.step)
        aim(turners[i], tab)
        any = any or tab ~= nil
    end
    markTabs(any and list or nil)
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
    wanted = nil
    setPlacing(false)
    hear(false)
    if not current then
        return
    end
    unhover(current)
    current, buttons, pressing, home, slots = nil, {}, nil, nil, {}
    lastSquare = nil -- the bags open again on their first item
    resume = nil
    ownerOf, order, memory = {}, {}, {}
    switched = false
    setSwitching(false)
    setSwapped(false)
    Standard.focused = nil
    cursor:Hide()
    setContextKeys()
    hideHints()
    ClearOverrideBindings(focusKeys)
    ClearOverrideBindings(tabKeys)
    turning = false
    markTabs()
end

local function build()
    if cursor then
        return
    end
    stick = CreateFrame("Frame", "StandardStick", UIParent)
    stick:SetScript("OnGamePadStick", function(_, which, _, y)
        if which == "Camera" then -- the right one, as the game names it
            local now = math.abs(y) >= PUSH and y or 0
            if now ~= 0 and pushed == 0 then
                owed = 1 -- the first notch at once
            end
            pushed = now
        end
        return true -- the camera has it too
    end)
    stick:EnableGamePadStick(false)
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
    press:SetScript("PostClick", function(self)
        tapped(self)
        -- A skill picked at a trainer: on to Train.
        local train = trainButton()
        if train and current and current ~= train and current.money and inTrainer(current)
            and train:IsEnabled() then
            focus(train)
        end
    end)
    local dismiss = CreateFrame("Button", "StandardDismissButton", UIParent, "SecureActionButtonTemplate")
    dismiss:SetAttribute("type", "click")
    dismiss:SetAttribute("useOnKeyDown", false)
    dismiss:RegisterForClicks("AnyUp")
    act = CreateFrame("Button", "StandardActButton", UIParent, "SecureActionButtonTemplate")
    act:SetAttribute("type", "click")
    act:SetAttribute("useOnKeyDown", false)
    act:RegisterForClicks("AnyUp")
    for _, way in ipairs(TURNS) do
        local button = CreateFrame("Button", "StandardWindow" .. way.name, UIParent)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", function() switchWindow(way.step) end)
    end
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
        if not (current and slots[current]) or InCombatLockdown() then
            return
        end
        if GetCursorInfo() then
            PlaceAction(current.action) -- what was there, if anything, is now picked up
        end
        focus(current) -- the bar says what a press does now
    end)
    for name, what in pairs({ StandardItemMove = moveItem, StandardItemMore = itemMenu }) do
        local button = CreateFrame("Button", name, UIParent)
        button:RegisterForClicks("AnyDown")
        button:SetScript("OnClick", what)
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
    ownerOf, order = {}, {}
    local shop = shopOpen()
    local fresh = shop and not shopping -- a vendor just come up: start on selling the junk
    shopping = shop
    local tipFrames = {}
    for _, tip in ipairs(tips()) do
        tipFrames[tip.frame] = true
    end
    for _, window in ipairs(windows) do
        local seen = { side = {} }
        local theirs, any = {}, false
        -- A tip's X is all there is of it, so that one is not left to B as a window's is.
        collect(window, theirs, seen, not tipFrames[window] and closeButtonOf(window) or nil, nil, 0)
        for _, button in ipairs(theirs) do
            if not ownerOf[button] then -- a tip inside a window is among its buttons already
                found[#found + 1], ownerOf[button], any = button, window, true
            end
        end
        if any then
            order[#order + 1] = window
        end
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
    setPlacing((up(_G.StandardActionsWindow) or up(_G.StandardSpellbook)) and GetCursorInfo() ~= nil)
    local wasSlot = slots[current]
    slots = {}
    if placing then
        for _, button in ipairs(Standard.SlotButtons()) do
            slots[button] = true
            found[#found + 1] = button
        end
    end
    order.all = found
    setSwitching(#order > 1)
    local actions = {}
    for _, button in ipairs(content) do
        if byTrigger(button) then
            actions[#actions + 1] = button
        end
    end
    switched = switched and triggerDown()
    local holding = triggerDown() and actions[1] ~= nil and not placing and not switched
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
    if fresh then
        lit, lastSquare = nil, nil
    end
    if wanted and isIn(found, wanted) then
        lit = wanted
    end
    wanted = nil
    if back then
        lit = resume and isIn(found, resume) and resume or nil -- the trigger is let go
    elseif holding then
        lit = lit or leftmost(actions)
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
    if newMenu then -- a list, or a list's own list, has just opened: into it
        local within = {}
        for _, button in ipairs(content) do
            if ownerOf[button] == newMenu then
                within[#within + 1] = button
            end
        end
        if within[1] then
            lit, newMenu = startingAt(within), nil
        end
    end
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

-- The first list in a window that can go that way.
local function listWithin(frame, upwards, depth)
    if depth > 8 or (frame.IsForbidden and frame:IsForbidden()) or not frame:IsVisible() then
        return nil
    end
    if frame:GetScript("OnMouseWheel") and (frame.GetScrollPercentage or frame:IsObjectType("ScrollFrame"))
        and canScroll(frame, upwards) then
        return frame
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        local list = listWithin(child, upwards, depth + 1)
        if list then
            return list
        end
    end
end

-- Turns the mouse wheel on a list. With the glow in it, gives the button that is now where the glow was.
local function wheel(list, dy)
    local x, y = spot(current)
    local within = isWithin(current, list)
    list:GetScript("OnMouseWheel")(list, dy)
    scan(openWindows()) -- what has come into view
    if not within then
        return nil
    end
    local there = {}
    for _, other in ipairs(buttons) do
        if isWithin(other, list) then
            there[#there + 1] = other
        end
    end
    return closestTo(there, x, y)
end

-- The right stick: the list the glow is in, or else one in its window (a quest's text has no buttons).
local function scrollByStick(elapsed)
    if pushed == 0 or not current then
        return
    end
    owed = owed + elapsed * NOTCHES * math.abs(pushed)
    if owed < 1 then
        return
    end
    owed = math.min(owed - 1, 1)
    local upwards = pushed > 0
    local list = listOf(current)
    if not (list and canScroll(list, upwards)) then
        list = ownerOf[current] and listWithin(ownerOf[current], upwards, 0)
    end
    local button = list and wheel(list, upwards and 1 or -1)
    if button then
        focus(button)
    end
end

-- One press of the D-pad. At the edge of a list that has more, the list moves instead of the glow
-- leaving it.
function Standard.MoveFocus(dx, dy)
    if not current or fighting or InCombatLockdown() then
        return
    end
    -- A button of ours may say where the D-pad goes from it: another button, or false for none (at the edge
    -- of a list that has more, the list still scrolls).
    local button
    if current.standardGo then
        button = current:standardGo(dx, dy)
    end
    if button == nil then
        button = nearest(dx, dy)
    end
    local list = dy ~= 0 and listOf(current)
    if list and not (button and isWithin(button, list)) and canScroll(list, dy > 0) then
        button = wheel(list, dy)
    end
    if button then
        focus(button)
    end
end

-- For a window of ours: puts the glow on one of its buttons, as soon as the press that asked is done.
function Standard.FocusOn(button)
    C_Timer.After(0, function()
        if current and not fighting and not InCombatLockdown() then
            scan(openWindows()) -- it may only just have come up
            if isIn(buttons, button) then
                focus(button)
            end
        end
    end)
end

-- Is the glow on this button?
function Standard.IsFocused(button)
    return current == button
end

-- A window that cannot be read is said once, and stops nothing else.
local told = false
local function look(windows)
    local ok, problem = pcall(scan, windows)
    if not ok and not told then
        told = true
        print("|cff33ccffStandard|r could not read a window: " .. tostring(problem))
    end
end

-- With a tip up and nothing else, B closes it: the D-pad and A stay the action bar's.
local function setDismiss(tip)
    local button = tip and tip.button
    if button == dismissing then
        return
    end
    dismissing = button
    ClearOverrideBindings(tipKeys)
    if not button then
        if not current then
            hideHints()
        end
        return
    end
    build()
    local close = _G.StandardDismissButton
    close:SetAttribute("clickbutton", button)
    for _, key in ipairs(CANCEL_KEYS) do
        if GetBindingAction(key) == Standard.cancel.command then
            SetOverrideBindingClick(tipKeys, true, key, "StandardDismissButton")
        end
    end
end

local function letGo()
    setDismiss(nil)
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
        ClearOverrideBindings(tipKeys)
        ClearOverrideBindings(windowKeys)
        keysFor, dismissing, switching = "", nil, false
        Standard.taken = nil
        turning = false
        markTabs()
        if Standard.cancel and Standard.BarsOn() and not gamepadUI() then
            setEscape(true)
        end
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
    scrollByStick(elapsed)
    local down = triggerDown()
    if down ~= wasDown then
        wasDown, windowCount = down, -1 -- look at once
    end
    elapsedSince = elapsedSince + elapsed
    if #windows ~= windowCount or elapsedSince >= RESCAN then
        windowCount, elapsedSince = #windows, 0
        look(windows)
        local tip = not windows[1] and not gamepadUI() and tips()[1] or nil
        setDismiss(tip)
        if tip then
            showHints({ { "b", word = "Close" } }, tip.frame)
        end
    end
end)
