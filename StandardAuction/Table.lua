-- Standard Auction: a table as the Buy tab has: headings that sort, and a line for each thing with its
-- price, its picture and name, and more columns, in the game's own list, boxed as the Buy tab's is.
local _, ns = ...
local Standard = _G.Standard

local LINE = 20

-- A box as the Buy tab's are: the game's border without the dark fill that comes with it, and the dark
-- picture inside, so that a scroll bar beside it is backed by the window itself.
--   top, right   how far the border is in from the frame's top, and (negative) from its right
--   sized        the picture at its own size, as the Buy tab's categories have it
function ns.Box(frame, picture, top, right, sized)
    top, right = top or 0, right or 0
    local edge = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    edge:SetPoint("TOPLEFT", 0, -top)
    edge:SetPoint("BOTTOMRIGHT", right, 0)
    edge.Bg:Hide()
    local back = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    back:SetAtlas(picture or "auctionhouse-background-index", sized)
    back:SetPoint("TOPLEFT", 3, -3 - top)
    if not sized then
        back:SetPoint("BOTTOMRIGHT", right - 3, 3)
    end
end

-- The thin scroll bar beside a list: how far right of it, and how far its end is above the list's.
function ns.ScrollBar(parent, list, gap, bottom)
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:SetPoint("TOPLEFT", list, "TOPRIGHT", gap, 0)
    bar:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", gap, bottom)
    return bar
end

-- What the auction house leaves you of a sale: it keeps 5 in the hundred, and the goblins' 15.
function ns.Cut()
    return UnitFactionGroup("npc") == UnitFactionGroup("player") and 5 or 15
end

function ns.Proceeds(price)
    return price - math.floor(price * ns.Cut() / 100)
end

local function column(row, from, width, side)
    local out = row:CreateFontString(nil, "OVERLAY", "Number14FontWhite")
    out:SetPoint("LEFT", row, "LEFT", from, 0)
    out:SetSize(width, LINE)
    out:SetJustifyH(side)
    out:SetWordWrap(false)
    return out
end

-- spec:
--   columns  { { key, heading, width, button's name, "RIGHT" for money }, ... }: the first is what it is
--            sorted by to begin with, and "name" is the one with the picture
--   values   key -> what a line is sorted by under that heading
--   saved    what the sorting is remembered as
--   x, trigger  what X does from a line or heading, and what a trigger held is for
--   word(line), click(line), enter(line), tip(row)  the A button's word, a press, coming onto a line,
--            and showing its tooltip
--   left()   where the D-pad goes leftwards from a line, if anywhere
--   changed() the sorting was changed: draw again
-- A line: { key = what it is (the glow follows it), name, says = column's key -> its words (the name's is
--   "name" itself), icon, color = { r, g, b } }.
function ns.Table(parent, spec)
    local columns = spec.columns
    local width = 0
    for _, col in ipairs(columns) do
        width = width + col[3]
    end

    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    ns.Box(frame, nil, 19, -22) -- under the headings, and short of the scroll bar
    local heads, listed = {}, {}
    local list, tally

    local function sorting()
        local saved = ns.Note()
        local by = saved[spec.saved .. "By"]
        by = spec.values[by] and by or columns[1][1]
        return by, saved[spec.saved .. "Down"] or false
    end

    local from = 4
    for _, col in ipairs(columns) do
        local head = CreateFrame("Button", col[4], frame, "ColumnDisplayButtonShortTemplate")
        head:SetPoint("TOPLEFT", frame, "TOPLEFT", from, -3)
        head:SetSize(col[3], 19)
        head:SetText(col[2])
        head.key = col[1]
        head.arrow = head:CreateTexture(nil, "OVERLAY")
        head.arrow:SetAtlas("auctionhouse-ui-sortarrow", true)
        head.arrow:SetPoint("LEFT", head:GetFontString(), "RIGHT", 3, 0)
        head.standardWord = function() return "Sort" end
        head.standardX, head.standardTrigger = spec.x, spec.trigger
        head.standardByTrigger = true
        head:SetScript("OnClick", function(self)
            local by, down = sorting()
            local saved = ns.Note()
            saved[spec.saved .. "By"], saved[spec.saved .. "Down"] = self.key, by == self.key and not down
            spec.changed()
            list:ScrollToBegin()
        end)
        heads[#heads + 1] = head
        from = from + col[3]
    end

    local function draw(row, line)
        row.line, row.first = line, line.first
        row.icon:SetTexture(line.icon)
        row.name:SetText(line.name)
        local color = line.color
        row.name:SetTextColor(color[1], color[2], color[3])
        for _, col in ipairs(columns) do
            if col[1] ~= "name" then
                row[col[1]]:SetText(line.says[col[1]])
            end
        end
        if GameTooltip:IsOwned(row) then
            spec.tip(row) -- the line under the mouse or the glow is now another thing's
        end
    end

    local function fit(row)
        if row.icon then
            return
        end
        row:SetSize(width, LINE)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local at = 0
        for _, col in ipairs(columns) do
            local key, wide = col[1], col[3]
            if key == "name" then
                row.icon = row:CreateTexture(nil, "ARTWORK")
                row.icon:SetSize(14, 14)
                row.icon:SetPoint("LEFT", at + 6, 0)
                row.name = column(row, at + 26, wide - 30, "LEFT")
            elseif col[5] == "RIGHT" then
                row[key] = column(row, at, wide - 12, "RIGHT")
            else
                row[key] = column(row, at + 8, wide - 8, "LEFT")
            end
            at = at + wide
        end
        row.standardX, row.standardTrigger = spec.x, spec.trigger
        row.standardGo = function(self, dx, dy) -- Focus.lua: where the D-pad goes from here
            if dx < 0 and spec.left then
                return spec.left()
            elseif dy > 0 and self.first then
                return false
            end
        end
        row.standardWord = function() return spec.word(row.line) end
        row:SetScript("OnClick", function(self) spec.click(self.line) end)
        row:SetScript("OnEnter", function(self)
            if spec.enter then
                spec.enter(self.line)
            end
            spec.tip(self)
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    list = CreateFrame("Frame", nil, frame, "WowScrollBoxList")
    list:SetPoint("TOPLEFT", 4, -26)
    list:SetPoint("BOTTOMRIGHT", -26, 24)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(LINE)
    view:SetElementInitializer("Button", function(row, line)
        fit(row)
        draw(row, line)
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(list, ns.ScrollBar(frame, list, 9, -17), view)
    tally = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    tally:SetPoint("BOTTOMLEFT", 10, 8)

    local sheet = { frame = frame }

    -- Sorts the lines and puts them in, with what to say under them. Where they are the same things in the
    -- same order, the rows are only written again, so that nothing moves under the D-pad. Where they are
    -- not, the glow goes with the thing it was on.
    function sheet.show(lines, says)
        local by, down = sorting()
        local value = spec.values[by]
        table.sort(lines, function(a, b)
            local x, y = value(a), value(b)
            if x ~= y then
                if down then
                    return x > y
                end
                return x < y
            end
            return a.name < b.name
        end)
        for _, head in ipairs(heads) do
            head.arrow:SetShown(head.key == by)
            head.arrow:SetTexCoord(0, 1, down and 0 or 1, down and 1 or 0) -- it points down as drawn
        end
        tally:SetText(says)

        local same, byKey = #lines == #listed, {}
        for i, line in ipairs(lines) do
            line.first = i == 1
            same = same and line.key == listed[i]
            byKey[line.key] = line
        end
        if same then
            list:ForEachFrame(function(row) draw(row, byKey[row.line.key]) end)
            return
        end
        local held
        for _, row in ipairs(list:GetFrames()) do
            if Standard.IsFocused(row) then
                held = row.line.key
            end
        end
        listed = {}
        for i, line in ipairs(lines) do
            listed[i] = line.key
        end
        list:SetDataProvider(CreateDataProvider(lines), ScrollBoxConstants.RetainScrollPosition)
        if held then
            list:ScrollToElementDataByPredicate(function(line) return line.key == held end,
                ScrollBoxConstants.AlignNearest)
            for _, row in ipairs(list:GetFrames()) do
                if row.line.key == held and not Standard.IsFocused(row) then
                    Standard.FocusOn(row)
                end
            end
        end
    end

    function sheet.top()
        list:ScrollToBegin()
    end

    -- The glow back to a thing's line.
    function sheet.focus(key)
        for _, row in ipairs(list:GetFrames()) do
            if row.line.key == key then
                Standard.FocusOn(row)
            end
        end
    end

    -- The glow to the first line.
    function sheet.enter()
        list:ScrollToBegin()
        for _, row in ipairs(list:GetFrames()) do
            if row.first then
                Standard.FocusOn(row)
            end
        end
    end

    return sheet
end
