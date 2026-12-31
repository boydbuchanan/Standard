-- Standard: one look for our windows, the game's own.
--   * The frame the bags use: picture in the corner, title bar, close button.
--   * Tabs down the right side, like the character and profession windows.
--   * One of our windows at a time, and none once the game opens one of its own.
--   * One grid of squares, for every window that has one: change GRID and they all change.
-- The art is the game's, by name, so it follows whatever the game draws.

local Standard = _G.Standard

local ICONS = "Interface\\Icons\\"

local mine = {} -- our windows, and how each is closed

local function closeAll(keep)
    for _, window in ipairs(mine) do
        if window.frame ~= keep and window.frame:IsShown() then
            window.close()
        end
    end
end

-- frame shows one of our windows; close puts it away.
function Standard.OneAtATime(frame, close)
    mine[#mine + 1] = { frame = frame, close = close }
    frame:HookScript("OnShow", function() closeAll(frame) end)
end

-- The game's windows are its own business. Ours get out of their way, which is safe; closing the
-- game's from an addon can get later clicks in them blocked.
hooksecurefunc("ShowUIPanel", function() closeAll() end)
if ContainerFrameCombinedBags then
    ContainerFrameCombinedBags:HookScript("OnShow", function() closeAll() end)
end

-- The bags' frame, filling parent. parent does the showing and hiding.
function Standard.Window(parent, title, icon)
    local window = CreateFrame("Frame", nil, parent, "PortraitFrameFlatBaseTemplate")
    window:SetAllPoints()
    -- As the game sets up its bag window: the bag border, and a small round picture.
    window:SetBorder("HeldBagLayout")
    window:SetPortraitTextureSizeAndOffset(36, -4, 1)
    window:SetTitleOffsets(35)
    local picture = window.PortraitContainer.portrait
    local mask = window.PortraitContainer.CircleMask
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", picture, "TOPLEFT", 0, 0)
    mask:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", 0, 0)
    window:SetTitle(title)
    window:SetPortraitToAsset(ICONS .. icon)
    return window
end

-- The grid ----------------------------------------------------------------

local GRID = {
    cell = 48,   -- a square
    pitchX = 76, -- from one square to the next, across
    pitchY = 76, -- and down: the same, so a grid menu's cross is as tall as it is wide
    side = 30,   -- left and right of the squares
    top = 50,    -- above them: the title bar and the corner picture
    name = 16,   -- the line under a square
    line = 12,   -- each line of the hint at the bottom
    bottom = 18, -- around the hint
}
Standard.GRID = GRID

-- The size of a window holding columns by rows squares over lines of hint.
function Standard.GridSize(columns, rows, lines)
    return 2 * GRID.side + (columns - 1) * GRID.pitchX + GRID.cell,
        GRID.top + (rows - 1) * GRID.pitchY + GRID.cell + GRID.name + lines * GRID.line + GRID.bottom
end

local MEDIA = "Interface\\AddOns\\Standard\\Media\\" -- tools/make_icons.py draws these

-- Fills frame with one of our pictures cut in nine, so it can be any size. edge: of its size (32), the
-- corner that keeps its shape; spill: the margin of shadow or glow, which reaches past the frame.
local function cutInNine(frame, file, edge, spill, size, layer, blend)
    local cut = edge / (size or 32)
    local columns = { { 0, cut, "LEFT", -spill, "LEFT", edge - spill },
        { cut, 1 - cut, "LEFT", edge - spill, "RIGHT", spill - edge },
        { 1 - cut, 1, "RIGHT", spill - edge, "RIGHT", spill } }
    local rows = { { 0, cut, "TOP", spill, "TOP", spill - edge },
        { cut, 1 - cut, "TOP", spill - edge, "BOTTOM", edge - spill },
        { 1 - cut, 1, "BOTTOM", edge - spill, "BOTTOM", -spill } }
    for _, y in ipairs(rows) do
        for _, x in ipairs(columns) do
            local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
            texture:SetTexture(MEDIA .. file)
            if blend then
                texture:SetBlendMode(blend)
            end
            texture:SetTexCoord(x[1], x[2], y[1], y[2])
            texture:SetPoint("TOPLEFT", frame, y[3] .. x[3], x[4], y[4])
            texture:SetPoint("BOTTOMRIGHT", frame, y[5] .. x[5], x[6], y[6])
        end
    end
end

--- The gold glow round the square or action button in use, the same on every side, with rounded
--- corners. It is our own picture because the game's glow is bright on two sides only. It lies outside
--- frame, and comes back as a frame of its own to show and hide.
function Standard.Glow(frame)
    local glow = CreateFrame("Frame", nil, frame)
    glow:SetAllPoints(frame)
    cutInNine(glow, "glow", 13, 7, 40, "OVERLAY", "ADD")
    return glow
end

-- A D-pad picture that can be seen: larger than the game draws it, on a dark disc. Returns the
-- picture, to be given its atlas and place; picture.back is the disc, to show and hide with it.
function Standard.DPadPicture(frame, size)
    local back = frame:CreateTexture(nil, "OVERLAY", nil, 1)
    back:SetSize(size * 0.75, size * 0.75)
    back:SetColorTexture(0, 0, 0, 0.8)
    local round = frame:CreateMaskTexture()
    round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE",
        "CLAMPTOBLACKADDITIVE")
    round:SetAllPoints(back)
    back:AddMaskTexture(round)
    local picture = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    picture:SetSize(size, size)
    back:SetPoint("CENTER", picture, "CENTER")
    picture.back = back
    return picture
end

-- Dresses button as a square: button.icon is its picture and button.name the line under it. size: for
-- one smaller than the rest.
function Standard.GridSquare(button, size)
    size = size or GRID.cell
    button:SetSize(size, size)
    local slot = button:CreateTexture(nil, "BACKGROUND")
    slot:SetAllPoints()
    slot:SetAtlas("bags-item-slot64")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    local edge = button:CreateTexture(nil, "OVERLAY")
    edge:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    edge:SetSize(size * 1.7, size * 1.7)
    edge:SetPoint("CENTER")
    button.name = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.name:SetPoint("TOP", button, "BOTTOM", 0, -3)
    button.name:SetWidth(GRID.pitchX)
    button.name:SetWordWrap(false) -- a long name is cut short, never run into the next one
end

-- column and row count from 0, from the top left of window. top: how far down the first row is, where
-- there is no title bar above it.
function Standard.GridPlace(button, window, column, row, top)
    button:SetPoint("TOPLEFT", window, "TOPLEFT", GRID.side + column * GRID.pitchX,
        -((top or GRID.top) + row * GRID.pitchY))
end

-- One button of a set of which one is chosen: the game's red button for that one, and for the rest the
-- smooth grey one of the auction house's list, so that they do not look like what cannot be pressed.
-- button is a UIPanelButtonTemplate; it gets SetChosen.
function Standard.Radio(button)
    local smooth = button:CreateTexture(nil, "BACKGROUND")
    smooth:SetAtlas("auctionhouse-nav-button")
    smooth:SetPoint("TOPLEFT", -2, 0)
    smooth:SetPoint("BOTTOMRIGHT", 2, -11) -- the picture has room under its face
    function button:SetChosen(chosen)
        smooth:SetShown(not chosen)
        for _, piece in ipairs({ self.Left, self.Middle, self.Right }) do
            piece:SetAlpha(chosen and 1 or 0)
        end
        self:SetNormalFontObject(chosen and "GameFontNormal" or "GameFontHighlight")
    end
    return button
end

-- The sunken border of the game's text boxes, behind whatever belongs together. Returns a frame to
-- place and size; its pieces follow.
function Standard.InputBorder(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetFrameLevel(parent:GetFrameLevel()) -- behind the squares on it
    local function piece(name)
        local texture = frame:CreateTexture(nil, "BACKGROUND")
        texture:SetTexture("Interface\\Common\\Common-Input-Border-" .. name)
        if #name == 2 then
            texture:SetSize(8, 8)
        end
        return texture
    end
    local tl, tr, bl, br = piece("TL"), piece("TR"), piece("BL"), piece("BR")
    tl:SetPoint("TOPLEFT")
    tr:SetPoint("TOPRIGHT")
    bl:SetPoint("BOTTOMLEFT")
    br:SetPoint("BOTTOMRIGHT")
    local function fill(name, from, fromPoint, to, toPoint)
        local texture = piece(name)
        texture:SetPoint("TOPLEFT", from, fromPoint)
        texture:SetPoint("BOTTOMRIGHT", to, toPoint)
    end
    fill("T", tl, "TOPRIGHT", tr, "BOTTOMLEFT")
    fill("B", bl, "TOPRIGHT", br, "BOTTOMLEFT")
    fill("L", tl, "BOTTOMLEFT", bl, "TOPRIGHT")
    fill("R", tr, "BOTTOMLEFT", br, "TOPRIGHT")
    fill("M", tl, "BOTTOMRIGHT", br, "TOPLEFT")
    return frame
end

--- A raised slab behind whatever belongs together, in the look of the D-pad's cross. Returns a frame to
--- place and size; its pieces follow.
function Standard.Raised(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetFrameLevel(parent:GetFrameLevel()) -- behind the squares on it
    cutInNine(frame, "raised", 14, 3)
    return frame
end

-- The D-pad -----------------------------------------------------------------

--- The measures of the D-pad under a menu's squares, from its middle. small: icons only; otherwise
--- there is room for a name under each square, at the grid's own spacing.
function Standard.DPad(small)
    if small then
        return { small = true, file = "dpad", picture = 180, plate = 164, pitch = 50, cell = 40, corner = 34,
            out = 0, name = 0, arrow = 11, at = 76 }
    end
    local scale = GRID.pitchX / 76
    return { file = "dpad-large", picture = 270 * scale, plate = 252 * scale, pitch = GRID.pitchX, cell = GRID.cell,
        corner = 40, out = 4, name = 14, arrow = 14, at = 117 * scale }
end

--- The plate with the D-pad on it. about: from Standard.DPad. The caller places its middle.
function Standard.DPadPlate(parent, about)
    local plate = parent:CreateTexture(nil, "BACKGROUND")
    plate:SetTexture(MEDIA .. about.file)
    plate:SetSize(about.picture, about.picture)
    return plate
end

-- The squares an arrow points to, numbered 1-9 in reading order, and which way each is.
local ARROWS = { [2] = { 0, 1 }, [4] = { -1, 0 }, [6] = { 1, 0 }, [8] = { 0, -1 } }

--- The arrows on the ends of the D-pad's arms, by the square each points to. x, y: from frame's top
--- left to the middle of the D-pad.
function Standard.DPadArrows(frame, about, x, y)
    local list = {}
    for square, way in pairs(ARROWS) do
        local picture = frame:CreateTexture(nil, "ARTWORK")
        picture:SetTexture(MEDIA .. "arrow") -- points up
        picture:SetSize(about.arrow, about.arrow)
        picture:SetVertexColor(0.95, 0.83, 0.55)
        picture:SetPoint("CENTER", frame, "TOPLEFT", x + way[1] * about.at, -y + way[2] * about.at)
        picture:SetRotation(math.atan2(-way[1], way[2]))
        list[square] = picture
    end
    return list
end

local TAB_UP, TAB_UNDER = 22, 8 -- a title's tab: what shows of it, and what the D-pad hides

--- The height a title's tab takes above its D-pad.
Standard.TITLE_TAB = TAB_UP

--- A title on a small tab standing on the D-pad. level: under the plate's, which hides the tab's foot.
--- top: the D-pad's top edge is this far below the top of anchor. Returns a frame: SetTitle(text).
function Standard.TitleTab(parent, level, anchor, top)
    local tab = CreateFrame("Frame", nil, parent)
    tab:SetFrameLevel(level)
    cutInNine(tab, "tab", 12, 0)
    tab:SetPoint("BOTTOM", anchor, "TOP", 0, -top - TAB_UNDER)
    tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.text:SetPoint("TOP", tab, "TOP", 0, -6)
    function tab:SetTitle(text)
        self.text:SetText(text)
        self:SetSize(self.text:GetStringWidth() + 24, TAB_UP + TAB_UNDER)
    end
    return tab
end

local MINI, ROUND = 0.6, 18 -- a D-pad's side tabs, small; and its round corner, which they start below

--- A small tab on the D-pad's right edge, for a menu of two pages or more. top: as for TitleTab.
function Standard.MiniTab(button, anchor, top, index, icon, label)
    Standard.SideTab(button, anchor, index, icon, label)
    button:SetScale(MINI)
    button:ClearAllPoints() -- on the straight of the D-pad's edge, not where a window's start
    button:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, -(top + ROUND) / MINI - (index - 1) * button:GetHeight())
end

--- Standard.TabSelected for one of those.
function Standard.MiniSelected(sheet, button)
    local texture = Standard.TabSelected(sheet, button)
    local art = C_Texture.GetAtlasInfo("common-sidetab-selected")
    if art then
        texture:SetSize(art.width * MINI, art.height * MINI)
    end
    return texture
end

-- A title that belongs to one page of a window: it is where the window's own title is, and shows with
-- the page. (A grid menu turns its pages in a fight, when the title itself cannot be rewritten.)
function Standard.PageTitle(sheet, window, text)
    local over = CreateFrame("Frame", nil, sheet)
    over:SetAllPoints()
    over:SetFrameLevel(window:GetFrameLevel() + 600) -- over the title bar, as the close button is
    local line = over:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    line:SetPoint("TOP", window.TitleContainer, "TOP", 0, -5)
    line:SetText(text)
    return line
end

-- The bar that says what the buttons do, drawn as the game's controller interface draws its own: the
-- same two pictures behind, then each button's picture and a gold word.
local BAR = { pad = 10, gap = 15, icon = 24, row = 30 }
-- Each button's number for Standard.PadIcon.
local PAD = { x = 5, y = 6, b = 7, a = 8, lb = 9, rb = 10, start = 12, lt = 13, rt = 14, dpad = 15 }

function Standard.PromptBar(parent, name)
    local bar = CreateFrame("Frame", name, parent)
    for _, art in ipairs({ { "BACKGROUND", "gamepad-footer-slot-bg" },
        { "BORDER", "gamepad-footer-slot-frameneutral" } }) do
        local texture = bar:CreateTexture(nil, art[1])
        texture:SetAllPoints()
        texture:SetAtlas(art[2])
    end
    local parts = {}

    -- prompts: a list such as { "lt", "lb", word = "Next window" }; off = true greys the word, for
    -- what cannot be done just now. limit: rather than grow wider than this, start another row.
    function bar:Set(prompts, limit)
        self.prompts = prompts
        local x, y, widest = BAR.pad, BAR.pad, 0
        for i = 1, math.max(#prompts, #parts) do
            local prompt = prompts[i]
            local part = parts[i]
            if not part then
                part = { icons = {}, word = self:CreateFontString(nil, "OVERLAY", "GameFontNormal") }
                parts[i] = part
            end
            local count = prompt and #prompt or 0
            local pictures = count * (BAR.icon + 2)
            part.word:SetShown(prompt ~= nil)
            local width = 0
            if prompt then
                part.word:SetFontObject(prompt.off and "GameFontDisable" or "GameFontNormal")
                part.word:SetText(prompt.word)
                width = pictures + (count > 0 and 4 or 0) + part.word:GetStringWidth()
                if limit and x > BAR.pad and x + width + BAR.pad > limit then
                    x, y = BAR.pad, y + BAR.row
                end
                part.word:ClearAllPoints()
                part.word:SetPoint("LEFT", self, "TOPLEFT", x + pictures + (count > 0 and 4 or 0),
                    -(y + BAR.icon / 2))
            end
            for n = 1, math.max(count, #part.icons) do
                local icon = part.icons[n] or self:CreateTexture(nil, "ARTWORK")
                part.icons[n] = icon
                icon:SetShown(n <= count)
                if n <= count then
                    icon:SetSize(BAR.icon, BAR.icon)
                    icon:SetAtlas(Standard.PadIcon(PAD[prompt[n]]))
                    icon:ClearAllPoints()
                    icon:SetPoint("TOPLEFT", self, "TOPLEFT", x + (n - 1) * (BAR.icon + 2), -y)
                end
            end
            if prompt then
                widest = math.max(widest, x + width + BAR.pad)
                x = x + width + BAR.gap
            end
        end
        self:SetSize(math.max(1, widest), y + BAR.icon + BAR.pad)
    end
    return bar
end

function Standard.Hint(sheet, window, text)
    local line = sheet:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line:SetPoint("BOTTOM", window, "BOTTOM", 0, 10)
    line:SetText(text)
    return line
end

-- The corner close button. The caller says what a click does (in a fight it has to be secure).
function Standard.CloseButton(button, window)
    button:SetSize(24, 24)
    button:SetPoint("TOPRIGHT", window, "TOPRIGHT", 1, 0)
    button:SetFrameLevel(window:GetFrameLevel() + 600) -- the game draws the border at 500 and 510
    button:SetNormalAtlas("RedButton-Exit")
    button:SetPushedAtlas("RedButton-exit-pressed")
    button:SetHighlightAtlas("RedButton-Highlight", "ADD")
end

-- The shoulders' pictures at the two ends of a window's tabs, as the game's controller screens have
-- them, so the bar of prompts need not say what they do. Returns a frame: Place(first, last, across)
-- puts them by the end tabs (across: a row of tabs, not a column).
function Standard.ShoulderMarks(parent)
    local marks = CreateFrame("Frame", nil, parent)
    marks:SetAllPoints()
    local before, after = marks:CreateTexture(nil, "OVERLAY"), marks:CreateTexture(nil, "OVERLAY")
    before:SetSize(24, 24)
    after:SetSize(24, 24)
    function marks:Place(first, last, across)
        before:SetAtlas(Standard.PadIcon(9))
        after:SetAtlas(Standard.PadIcon(10))
        before:ClearAllPoints()
        after:ClearAllPoints()
        if across then
            before:SetPoint("RIGHT", first, "LEFT", -2, 0)
            after:SetPoint("LEFT", last, "RIGHT", 2, 0)
        else
            before:SetPoint("BOTTOM", first, "TOP", -3, 2)
            after:SetPoint("TOP", last, "BOTTOM", -3, -2)
        end
        self:Show()
    end
    return marks
end

local function tabArt(tab, layer, atlas)
    local texture = tab:CreateTexture(nil, layer)
    texture:SetAtlas(atlas, true)
    texture:SetPoint("CENTER")
    return texture
end

-- A picture by its name in the game's icon folder, or by the game's number for it.
local function picturePath(icon)
    return type(icon) == "number" and icon or ICONS .. icon
end

local TABS_FROM = 36 -- the first side tab, below the top of its window

local function tabSize()
    local art = C_Texture.GetAtlasInfo("common-sidetab")
    return art and art.width or 55, art and art.height - 5 or 55
end

-- How tall a window has to be for this many tabs down its side.
function Standard.TabsHeight(count)
    local _, height = tabSize()
    return TABS_FROM + count * height + 8
end

-- Dresses button as the index-th tab down the right side of window.
function Standard.SideTab(button, window, index, icon, label)
    local width, height = tabSize()
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, -TABS_FROM - (index - 1) * height)
    tabArt(button, "BACKGROUND", "common-sidetab")
    local picture = button:CreateTexture(nil, "ARTWORK")
    button.picture, button.label = picture, label
    picture:SetTexture(picturePath(icon))
    picture:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
    picture:SetSize(50, 50)
    picture:SetPoint("CENTER", -3, 0)
    local mask = button:CreateMaskTexture()
    mask:SetAtlas("common-sidetab-mask", true)
    mask:SetPoint("CENTER")
    picture:AddMaskTexture(mask)
    tabArt(button, "HIGHLIGHT", "common-sidetab-hover")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.label, 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- Another picture and name for a tab, where which tabs there are changes.
function Standard.TabPicture(button, icon, label)
    button.label = label
    button.picture:SetTexture(picturePath(icon))
end

-- The gold edge of the tab in use. It belongs to sheet (that tab's page), so it shows with it.
function Standard.TabSelected(sheet, button)
    local texture = sheet:CreateTexture(nil, "OVERLAY")
    texture:SetAtlas("common-sidetab-selected", true)
    texture:SetPoint("CENTER", button, "CENTER")
    return texture
end
