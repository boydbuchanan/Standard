--[[
Standard Auction: the price box, from a line of the Bags tab. It creates the auction itself, without the
game's Sell tab, which fills in the cheapest price of any random ending.

  * Laid out and dressed as the game's Sell tab. The price starts at the one in the table, in the game's
    own coin boxes: arrows step by one, the buttons beside them by ten, and each can be typed in. A button
    whose whole step cannot be taken is greyed.
  * How long is three buttons, the chosen one red; it is remembered as the Sell tab's is.
  * "Create Auction" posts it. Where the game wants the price confirmed, the same button says "Confirm" and
    the next press does it: the game's own question only confirms what its Sell tab posted, so it is put
    away.
  * The game takes a post only from a real press, which the controller's A is (Focus.lua passes it on).
  * "Sell tab" hands the item to the game's own Sell tab, as before.
]]
local _, ns = ...
local Standard = _G.Standard

local WIDE, TALL = 340, 404
local AT = 112 -- where the controls start, right of their names
local RED, GREEN, GREY = "|cffff3030", "|cff40ff40", "|cff808080"
local DURATION = "auctionHouseDurationDropdown" -- the game's own memory of how long

local box                   -- the window, made as it is first wanted
local item                  -- what is being sold: the line's own { bag, slot, link, icon, key, quality }
local price, quantity, most -- copper for one, how many, and how many there are to sell
local vendor, note          -- what a vendor pays for one, and a word about where the price came from
local pending               -- posted and to be confirmed: what with
local sent, trouble         -- posted and not heard of; and what went wrong
local turn = 0
local closed                -- told when the box is put away
local draw

local function location()
    return ItemLocation:CreateFromBagAndSlot(item.bag, item.slot)
end

-- Is it still where it was?
local function there()
    local info = C_Container.GetContainerItemInfo(item.bag, item.slot)
    return info ~= nil and info.hyperlink == item.link
end

local function commodity()
    return C_AuctionHouse.GetItemCommodityStatus(location()) == Enum.ItemCommodityStatus.Commodity
end

local function duration()
    local at = tonumber(GetCVar(DURATION))
    return (at == 2 or at == 3) and at or 1
end

local function deposit()
    if not there() then
        return 0 -- gone from its place: the game has nothing to work a deposit out for
    end
    if commodity() then
        return C_AuctionHouse.CalculateCommodityDeposit(item.key.itemID, duration(), quantity) or 0
    end
    return C_AuctionHouse.CalculateItemDeposit(location(), duration(), quantity) or 0
end

local function money(copper)
    return (copper < 0 and "-" or "") .. GetMoneyString(math.abs(copper))
end

-- Changes what is offered: a post waiting to be confirmed is no longer this one.
local function set(newPrice, newQuantity)
    local step = C_AuctionHouse.SupportsCopperValues() and 1 or 100
    price = math.max(0, newPrice - newPrice % step)
    quantity = math.max(1, math.min(most, newQuantity))
    pending, trouble = nil, nil
    draw()
end

local function create()
    if sent or not item then
        return
    end
    if not there() then
        box:Hide()
        return
    end
    if pending then
        local args = pending
        pending = nil
        if args.commodity then
            C_AuctionHouse.ConfirmPostCommodity(args.at, args.duration, args.quantity, args.price)
        else
            C_AuctionHouse.ConfirmPostItem(args.at, args.duration, args.quantity, nil, args.price)
        end
    else
        if price <= 0 or deposit() > GetMoney() then
            return -- the box says which
        end
        if not C_AuctionHouse.IsThrottledMessageSystemReady() then
            trouble = "The game is busy: press again."
            draw()
            return
        end
        local args = { commodity = commodity(), at = location(), duration = duration(), quantity = quantity,
            price = price }
        local asks
        if args.commodity then
            asks = C_AuctionHouse.PostCommodity(args.at, args.duration, args.quantity, args.price)
        else
            asks = C_AuctionHouse.PostItem(args.at, args.duration, args.quantity, nil, args.price)
        end
        if asks then
            pending, trouble = args, nil
            draw()
            return
        end
    end
    sent, trouble, turn = true, nil, turn + 1
    local mine = turn
    draw()
    C_Timer.After(10, function()
        if sent and turn == mine then
            sent, trouble = false, "No word from the auction house: look at your Auctions before trying again."
            draw()
        end
    end)
end

-- The game's own Sell tab, with this item in it and the D-pad on its button.
local function sellTab()
    local window, at = AuctionHouseFrame, location()
    closed = nil -- the glow is wanted over there, not back on the line
    box:Hide()
    window:SetPostItem(at)
    for _, frame in ipairs({ window.CommoditiesSellFrame, window.ItemSellFrame }) do
        if frame and frame:IsShown() and frame.PostButton then
            Standard.FocusOn(frame.PostButton)
        end
    end
end

-- Which of them can do anything. A greyed one still takes the glow, which would otherwise leap elsewhere
-- as it greyed under a press; with only one to sell there is nothing to step, so the glow passes by.
local function allow()
    for i = 1, 3 do
        local row = box.rows[i]
        row.less:SetEnabled(price >= row.unit)
        row.less10:SetEnabled(price >= 10 * row.unit)
    end
    local row = box.rows[4]
    row.less:SetEnabled(quantity > 1)
    row.less10:SetEnabled(quantity - 10 >= 1)
    row.more:SetEnabled(quantity < most)
    row.more10:SetEnabled(quantity + 10 <= most)
    for _, step in ipairs({ row.less, row.less10, row.more, row.more10 }) do
        step.standardChoice = most > 1
    end
    row.field:SetEnabled(most > 1)
    local shade = most > 1 and 1 or 0.5
    row.field:SetTextColor(shade, shade, shade)
end

function draw()
    if not (box and box:IsShown() and item) then
        return
    end
    local parts = { math.floor(price / 10000), math.floor(price / 100) % 100, price % 100, quantity }
    for i, row in ipairs(box.rows) do
        if not row.field:HasFocus() then -- not while it is being typed in
            row.field:SetText(tostring(parts[i]))
        end
    end
    allow()
    box.rows[3]:SetShown(C_AuctionHouse.SupportsCopperValues())
    for i, choice in ipairs(box.durations) do
        choice:SetChosen(i == duration())
    end
    local fee = deposit()
    local gain = ns.Proceeds(price * quantity) - vendor * quantity
    box.fee:SetText(fee > GetMoney() and RED .. money(fee) .. "|r" or money(fee))
    box.all:SetText(money(price * quantity))
    box.gain:SetText(price > 0 and (gain > 0 and GREEN or RED) .. money(gain) .. "|r" or "")
    box.says:SetText(sent and "Posting..." or trouble and RED .. trouble .. "|r"
        or pending and CONFIRM_AUCTION_POSTING_TEXT
        or price <= 0 and RED .. "Set a price.|r"
        or fee > GetMoney() and RED .. "You can't afford the deposit.|r"
        or GREY .. note .. "|r")
    box.create:SetText(pending and "Confirm" or "Create Auction")
end

-- Building -----------------------------------------------------------------

local function button(parent, name, width, words, word, press)
    local out = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    out:SetSize(width, 22)
    out:SetText(words)
    out.standardWord = function() return word end
    out:SetScript("OnClick", press)
    return out
end

-- One of the scroll bar's arrows as a button, turned on its side: "bottom" points left, "top" right.
local function arrow(row, name, x, which, word, press)
    local out = CreateFrame("Button", name, row)
    out:SetSize(22, 22)
    out:SetPoint("LEFT", row, "LEFT", x, 0)
    local atlas = "minimal-scrollbar-arrow-" .. which
    for state, ending in pairs({ Normal = "", Pushed = "-down", Highlight = "-over", Disabled = "" }) do
        local art = C_Texture.GetAtlasInfo(atlas .. ending)
        out["Set" .. state .. "Texture"](out, art.file or art.filename)
        local picture = out["Get" .. state .. "Texture"](out)
        local left, right, top, bottom = art.leftTexCoord, art.rightTexCoord, art.topTexCoord, art.bottomTexCoord
        -- A quarter turn clockwise, by which corner of the art goes to which corner of the picture.
        picture:SetTexCoord(left, bottom, right, bottom, left, top, right, top)
        picture:ClearAllPoints()
        picture:SetSize(11, 17) -- the scroll bar's 17 by 11, on its side, in a button large enough to hit
        picture:SetPoint("CENTER")
    end
    out:GetDisabledTexture():SetDesaturated(true)
    out:GetDisabledTexture():SetAlpha(0.35)
    out.standardWord = function() return out:IsEnabled() and word or nil end
    out:SetScript("OnClick", press)
    return out
end

-- A line with a number: ten and one less, the number (which can be typed), one and ten more. coin: the
-- game's picture of which coin, in the box, with letters as many as its own takes.
local function numberRow(sheet, y, name, what, value, put, coin, letters)
    local row = CreateFrame("Frame", nil, sheet)
    row:SetSize(204, 33)
    row:SetPoint("TOPLEFT", sheet, "TOPLEFT", AT, y)
    row.OnAmountChanged = function() end -- the game's coin box tells its parent; we listen for ourselves
    local function ten(suffix, x, by)
        local word = (by > 0 and "Raise " or "Lower ") .. what .. " by 10"
        local out = button(row, "StandardAuctionPost" .. name .. suffix, 34, by > 0 and "+10" or "-10", word,
            function() put(value() + by) end)
        out.standardWord = function() return out:IsEnabled() and word or nil end
        out:SetPoint("LEFT", row, "LEFT", x, 0)
        out.standardChoice = true
        return out
    end
    local function one(suffix, x, which, by)
        local out = arrow(row, "StandardAuctionPost" .. name .. suffix, x, which,
            (by > 0 and "Raise " or "Lower ") .. what, function() put(value() + by) end)
        out.standardChoice = true
        return out
    end
    row.less10 = ten("Less10", 0, -10)
    row.less = one("Less", 36, "bottom", -1)
    local field = CreateFrame("EditBox", "StandardAuctionPost" .. name, row,
        coin and "LargeMoneyInputBoxTemplate" or "LargeInputBoxTemplate")
    field:SetSize(80, 33)
    field:SetPoint("LEFT", row, "LEFT", 62, 0)
    if coin then
        field.Icon:SetAtlas(coin)
    end
    if letters then
        field:SetMaxLetters(letters)
    end
    field:SetNumeric(true)
    field:SetAutoFocus(false)
    field:SetScript("OnTextChanged", function(self, typed)
        if typed then
            put(tonumber(self:GetText()) or 0)
        end
    end)
    field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    field:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    field:HookScript("OnEditFocusLost", function() draw() end)
    row.field = field
    row.more = one("More", 146, "top", 1)
    row.more10 = ten("More10", 170, 10)
    return row
end

-- One coin of the price, as its own number.
local function coinRow(sheet, y, name, unit, above, letters)
    local function value()
        local whole = math.floor(price / unit)
        return above and whole % above or whole
    end
    local row = numberRow(sheet, y, name, name:lower(), value, function(number)
        set(price + (number - value()) * unit, quantity)
    end, "coin-" .. name:lower(), letters)
    row.unit = unit
    return row
end

local function text(sheet, font, x, y, width, side)
    local out = sheet:CreateFontString(nil, "OVERLAY", font)
    out:SetPoint("TOPLEFT", sheet, "TOPLEFT", x, y)
    out:SetSize(width, 14)
    out:SetJustifyH(side or "LEFT")
    return out
end

-- A name at the left, as the Sell tab's are, and what goes beside it.
local function named(sheet, y, words)
    text(sheet, "GameFontNormal", 12, y, AT - 24, "RIGHT"):SetText(words)
    return text(sheet, "GameFontHighlight", AT, y, WIDE - AT - 20)
end

local function build(parent)
    box = CreateFrame("Frame", "StandardAuctionPostBox", parent)
    box:SetSize(WIDE, TALL)
    box:SetPoint("CENTER", AuctionHouseFrame, "CENTER", 0, 0)
    box:SetFrameStrata("DIALOG")
    box:EnableMouse(true)
    Standard.Window(box, "Create Auction", "INV_Misc_Coin_01")
    -- The window's own back is see-through, and the table behind it would be read through the figures.
    local back = box:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", 4, -22)
    back:SetPoint("BOTTOMRIGHT", -3, 3)
    back:SetColorTexture(0.08, 0.08, 0.08, 1)
    local sheet = CreateFrame("Frame", nil, box) -- over the window's own art
    sheet:SetAllPoints()
    sheet:SetFrameLevel(box:GetFrameLevel() + 5)

    -- The item: a button, so that the D-pad can go to it and see its tooltip.
    local what = CreateFrame("Button", "StandardAuctionPostItem", sheet)
    what:SetSize(36, 36)
    what:SetPoint("TOPLEFT", sheet, "TOPLEFT", 20, -40)
    what:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    what:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetBagItem(item.bag, item.slot)
        GameTooltip:Show()
    end)
    what:SetScript("OnLeave", function() GameTooltip:Hide() end)
    what:SetScript("OnClick", function() end) -- the D-pad goes only to what can be pressed
    what.standardWord = function() return nil end
    box.picture = what:CreateTexture(nil, "ARTWORK")
    box.picture:SetAllPoints()
    box.name = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.name:SetPoint("LEFT", what, "RIGHT", 10, 0)
    box.name:SetSize(WIDE - 90, 32)
    box.name:SetJustifyH("LEFT")

    named(sheet, -90, "Buyout Price")
    text(sheet, "GameFontDisableSmall", 12, -105, AT - 24, "RIGHT"):SetText("per item")
    box.rows = {
        coinRow(sheet, -82, "Gold", 10000, nil, 7),
        coinRow(sheet, -115, "Silver", 100, 100, 2),
        coinRow(sheet, -148, "Copper", 1, 100, 2),
        numberRow(sheet, -187, "Count", "quantity", function() return quantity end,
            function(number) set(price, number) end),
    }
    named(sheet, -197, "Quantity")

    named(sheet, -232, "Duration")
    box.durations = {}
    for i, words in ipairs({ AUCTION_DURATION_ONE, AUCTION_DURATION_TWO, AUCTION_DURATION_THREE }) do
        local choice = button(sheet, "StandardAuctionPostDuration" .. i, 68, words, nil, function()
            SetCVar(DURATION, i)
            set(price, quantity)
        end)
        Standard.Radio(choice)
        choice.standardWord = function() return i ~= duration() and "Choose" or nil end
        choice:SetPoint("TOPLEFT", sheet, "TOPLEFT", AT + (i - 1) * 70, -228)
        box.durations[i] = choice
    end

    box.fee = named(sheet, -262, "Deposit")
    box.all = named(sheet, -280, "Total Price")
    box.gain = named(sheet, -298, "Profit")
    box.says = text(sheet, "GameFontNormalSmall", 20, -320, WIDE - 40)
    box.says:SetHeight(42)
    box.says:SetJustifyV("TOP")

    box.create = button(sheet, "StandardAuctionPostCreate", 120, "Create Auction", "Create", create)
    box.create:SetPoint("BOTTOMLEFT", sheet, "BOTTOMLEFT", 18, 16)
    local over = button(sheet, "StandardAuctionPostSellTab", 86, "Sell tab", "Open Sell tab", sellTab)
    over:SetPoint("LEFT", box.create, "RIGHT", 8, 0)
    -- Named so that B, and the cancel icon, press it (Focus.lua).
    local shut = button(sheet, "StandardAuctionPostBoxButton2", 86, "Cancel", "Cancel", function() box:Hide() end)
    shut:SetPoint("LEFT", over, "RIGHT", 8, 0)

    box:Hide()
    box:SetScript("OnHide", function(self)
        self:Hide() -- hidden with its tab, it stays hidden
        local told = closed
        item, pending, sent, trouble, closed = nil, nil, false, nil, nil
        GameTooltip:Hide()
        if told then
            told()
        end
    end)
    tinsert(UISpecialFrames, "StandardAuctionPostBox") -- Escape shuts it
    Standard.AddPopup("StandardAuctionPostBox")
end

-- Opens the box over parent. line: the Bags tab's { one, name, color, each (0 for no price), vendor,
-- similar }. after is called when it is put away.
function ns.PostBox(parent, line, after)
    if not box then
        build(parent)
    end
    box:Hide()
    item, closed = line.one, after
    vendor = line.vendor
    most = math.max(1, C_AuctionHouse.GetAvailablePostCount(location()) or 1)
    price = line.each
    quantity = commodity() and most or 1 -- goods all together, gear one at a time
    pending, sent, trouble = nil, false, nil
    note = line.similar and "Starts at the cheapest of any ending: none has yours."
        or price > 0 and "Starts at the cheapest on sale." or "Nothing on sale to go by."
    box.picture:SetTexture(item.icon)
    box.name:SetText(line.name)
    box.name:SetTextColor(line.color[1], line.color[2], line.color[3])
    box:Show()
    set(price, quantity)
    local silver = box.rows[2]
    Standard.FocusOn(silver.less:IsEnabled() and silver.less or silver.more) -- never on what posts it
end

function ns.PostBoxShut()
    if box then
        closed = nil
        box:Hide()
    end
end

-- What the game says --------------------------------------------------------

local function failed()
    if sent or pending then
        sent, pending, trouble = false, nil, "The auction house would not take it."
        draw()
    end
end

local ON = {
    AUCTION_HOUSE_AUCTION_CREATED = function()
        if sent then
            box:Hide() -- the game says the rest
        end
    end,
    AUCTION_HOUSE_POST_ERROR = failed,
    AUCTION_HOUSE_SHOW_ERROR = failed,
    AUCTION_HOUSE_POST_WARNING = function()
        if box and box:IsShown() then
            -- The game's question confirms nothing for a post that was not the Sell tab's.
            C_Timer.After(0, function() StaticPopup_Hide("AUCTION_HOUSE_POST_WARNING") end)
        end
    end,
    AUCTION_HOUSE_CLOSED = function()
        ns.PostBoxShut()
    end,
    BAG_UPDATE_DELAYED = function()
        if box and box:IsShown() and item and not sent and not there() then
            box:Hide()
        end
    end,
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) ON[event](...) end)
for event in pairs(ON) do
    pcall(events.RegisterEvent, events, event) -- a name the client does not know must not stop the rest
end
