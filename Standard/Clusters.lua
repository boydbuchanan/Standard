-- Standard: the three looks of the four action bars, and All / Active.
--   * Action Pads: each bar drawn as a controller: a raised D-pad and a raised round pad for the face
--     buttons, with no background. A shoulder and Select or Start are in two corners of each, and its
--     trigger's picture in a third. Each pad sits on the middle of its bar.
--   * Action Bars: 1-4 and 5-8 in one row, the shoulders over its two ends and Select and Start over
--     its two middle buttons, as they are found on a controller. Also on the middle of its bar. The
--     game's square buttons for the rest.
--   * Flat: the game's own rows of twelve.
--   * All: the four at once, those not held smaller (not flat rows). Active: only the one being held:
--     pads in bar 4's spot, bars between bars 1 and 4, flat rows in bar 1's.
--   * They are still the game's own buttons, so casting, cooldowns and keys work as ever, and moving a
--     bar in Edit Mode moves what is drawn on it.
--   * Triggers change in a fight, when addons may not move buttons, so a secure snippet does it.

local Standard = _G.Standard
local Clusters = {}
Standard.Clusters = Clusters

local BARS, SIZE = 4, 12
local SHRUNK = 0.8 -- the bars not being held, in All
local HIGH, LOW = 70, 60 -- frame levels: the held pad lies over its neighbours
local TRIGGER = 28 -- the size of a trigger's picture on a pad
local CLICK = 606 -- our click catchers lie over the covers on the buttons (see Bars.lua)
-- The game's bar 1 takes the mouse at level 50, so every button we move has to lie above that.

-- Action Pads: how far a pad's middle is from the cluster's, how far a button is from its pad's
-- middle, and the size of the buttons in the corners.
local APART, REACH, CORNER = 95, 50, 0.8
-- The shoulders (and the triggers under them) are this far out from their pad's middle, and Select and
-- Start this far from the cluster's.
local OUT, MIDDLE = 60, 24
-- 1-4 the D-pad, 5-8 the faces, 9 and 10 the shoulders above the outer corners, 11 and 12 Select and
-- Start between the two pads.
local X = { -APART - REACH, -APART, -APART + REACH, -APART, APART - REACH, APART, APART + REACH, APART,
    -APART - OUT, APART + OUT, -MIDDLE, MIDDLE }
local Y = { 0, REACH, 0, -REACH, 0, REACH, 0, -REACH, REACH, REACH, REACH, REACH }
for n = 9, SIZE do -- a smaller button counts its offsets in its own size
    X[n], Y[n] = X[n] / CORNER, Y[n] / CORNER
end
local PITCH = 47 -- a 45 button and the 2 between them
local ROW, FLAT = {}, {} -- where each sits from the middle of a flat row
for n = 1, SIZE do
    ROW[n], FLAT[n] = (n - (SIZE + 1) / 2) * PITCH, 0
end
-- Action Bars: the places along a row of nine, the middle one empty, and on which of its two lines.
local COLUMN = { 0, 1, 2, 3, 5, 6, 7, 8, 0, 8, 3, 5 }
local BAR_X, BAR_Y = {}, {}
for n = 1, SIZE do
    BAR_X[n] = (COLUMN[n] - 4) * PITCH
    BAR_Y[n] = n <= 8 and -23 or 24 -- shoulders, Select and Start above the eight
end

-- The game's own controller art.
local ART = {
    square = {
        file = "Interface\\AddOns\\Standard\\Media\\square-mask", -- the game's SquareMask clips nothing
        normal = "gamepad-actionbar-squareslot-border-normal",
        pushed = "gamepad-actionbar-squareslot-border-pressed",
    },
    round = {
        mask = "CircleMask",
        normal = "gamepad-actionbar-circleslot-border-normal",
        pushed = "gamepad-actionbar-circleslot-border-pressed",
        hover = "gamepad-actionbar-circleslot-border-hover",
        checked = "gamepad-actionbar-circleslot-border-selected",
    },
}
-- What an action button wears without us, and the shape the game cuts its icon to.
local GAME = { mask = "UI-HUD-ActionBar-IconFrame-Mask", normal = "UI-HUD-ActionBar-IconFrame",
    pushed = "UI-HUD-ActionBar-IconFrame-Down", hover = "UI-HUD-ActionBar-IconFrame-Mouseover",
    checked = "UI-HUD-ActionBar-IconFrame-Mouseover" }

-- The art button n wears in a look, or nothing where the game's button is left as it is. Select and
-- Start are round in every look.
local function artOf(n, kind)
    if not kind then
        return nil -- our bar changes are off
    elseif kind == "pads" then
        -- The face buttons are round, and Select; the D-pad, the shoulders and Start are square.
        return ((n >= 5 and n <= 8) or n == 11) and ART.round or ART.square
    elseif n >= 11 then
        return ART.round
    end
end

-- The size of one bar next to its full size.
function Clusters.Scale(layer, held, view, kind)
    return (kind == "flat" or view == "active" or layer == held) and 1 or SHRUNK
end

-- Sets a mask to the shape of art over a button, or to the game's own.
local function cut(mask, over, art)
    mask:ClearAllPoints()
    if art and art.file then -- ours, the size of the whole button
        mask:SetTexture(art.file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(over)
    elseif art then
        mask:SetAtlas(art.mask)
        mask:SetPoint("TOPLEFT", over, "TOPLEFT", 3, -3)
        mask:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", -3, 3)
    else
        mask:SetAtlas(GAME.mask, true) -- at its own size, as the game has it
        mask:SetPoint("CENTER", over, "CENTER")
    end
end

-- Our pictures on buttons ----------------------------------------------------

local framed = {} -- each picture of ours that wears a border like its button's

-- Shaped like the button under it, so that no corner of it shows past the border.
local function shape(picture, kind)
    local art = artOf(picture.n, kind)
    cut(picture.mask, picture.frame, art)
    local edge = picture.edge
    edge:SetAtlas(art and art.normal or GAME.normal)
    edge:ClearAllPoints()
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMRIGHT", art and 0 or 1, 0) -- the game's square border is a pixel wider
end

-- For a picture of ours lying over button n: cuts the textures given and frames them like the button.
-- Returns the border. Apply gives both their shape.
function Clusters.Frame(frame, n, layer, ...)
    local picture = { n = n, frame = frame, mask = frame:CreateMaskTexture(),
        edge = frame:CreateTexture(nil, layer) }
    for _, texture in ipairs({ ... }) do
        texture:AddMaskTexture(picture.mask)
    end
    shape(picture)
    framed[#framed + 1] = picture
    return picture.edge
end

-- The buttons' own look ------------------------------------------------------

local worn = {} -- what we added to each button, kept here rather than on the game's frame
local look -- the look whose art the buttons are wearing

local function setArt(button, atlases)
    button:SetNormalAtlas(atlases.normal)
    button:SetPushedAtlas(atlases.pushed)
    local hover = button.GetHighlightTexture and button:GetHighlightTexture()
    if hover and atlases.hover then
        hover:SetAtlas(atlases.hover)
    end
    local checked = button.GetCheckedTexture and button:GetCheckedTexture()
    if checked and atlases.checked then
        checked:SetAtlas(atlases.checked)
    end
end

local function undress(button)
    local ours = worn[button]
    if not ours or not ours.on then
        return
    end
    local art = ours.on
    ours.on = nil
    ours.back:Hide()
    button.icon:RemoveMaskTexture(ours.mask)
    setArt(button, GAME)
    if art == ART.round and button.cooldown then -- the game's plain square sweep again
        button.cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8", 0, 0, 0, 0.64)
    end
    for _, texture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
        texture:ClearAllPoints()
        texture:SetPoint("TOPLEFT", button, "TOPLEFT")
        texture:SetSize(46, 45)
    end
    for _, key in ipairs({ "SlotArt", "SlotBackground" }) do
        if button[key] then
            button[key]:SetAlpha(1)
        end
    end
end

local function dress(button, art)
    local ours = worn[button]
    if not ours then
        ours = { mask = button:CreateMaskTexture(), back = button:CreateTexture(nil, "BACKGROUND", nil, -8) }
        ours.back:SetAllPoints()
        ours.back:SetColorTexture(0, 0, 0, 0.6) -- an empty slot
        ours.back:AddMaskTexture(ours.mask)
        worn[button] = ours
    end
    if ours.on ~= art then
        undress(button) -- whatever the other art changed
        cut(ours.mask, button, art)
        ours.on = art
        button.icon:AddMaskTexture(ours.mask)
    end
    ours.back:Show()
    setArt(button, art)
    for _, texture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
        texture:ClearAllPoints()
        texture:SetAllPoints(button)
    end
    if art == ART.round and button.cooldown then
        button.cooldown:SetSwipeTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    for _, key in ipairs({ "SlotArt", "SlotBackground" }) do
        if button[key] then
            button[key]:SetAlpha(0)
        end
    end
end

-- Puts on button n what it wears in the look in use.
local function wear(button, n)
    local art = artOf(n, look)
    if art then
        dress(button, art)
    else
        undress(button)
    end
end

-- Placing them ----------------------------------------------------------------

local handler
local buttons = {} -- buttons[layer][n]
local moved = false -- the snippet has placed the buttons our way

-- Runs in the game's secure environment, in or out of a fight. There a button can only be anchored
-- to a frame made protected (our "spot" on each bar) or to its own parent, never to the bar itself.
local ARRANGE = [[
    local on = self:GetAttribute("on")
    if on == nil then
        return
    end
    local held = tonumber(self:GetAttribute("state-layer")) or 1
    local active = self:GetAttribute("view") == "active"
    local kind = self:GetAttribute("kind")
    local pads = kind == "pads"
    local xs, ys
    if pads then
        xs, ys = newtable(%s), newtable(%s)
    elseif kind == "bars" then
        xs, ys = newtable(%s), newtable(%s)
    else
        xs, ys = newtable(%s), newtable(%s)
    end
    for layer = 1, %d do
        local front = layer == held
        local shown = front or not active
        local scale = (kind ~= "flat" and not active and not front) and %s or 1
        local spot -- none: the game's own place for the button
        if kind == "flat" then
            spot = active and self:GetFrameRef("spot1") or nil
        elseif not active then
            spot = self:GetFrameRef("spot" .. layer)
        else
            spot = self:GetFrameRef(pads and "spot%d" or "middle")
        end
        for n = 1, %d do
            local button = self:GetFrameRef("b" .. layer .. "-" .. n)
            if button then
                button:ClearAllPoints()
                button:SetScale(on and scale * ((pads and n > 8) and %s or 1) or 1)
                button:SetAlpha((shown or not on) and 1 or 0)
                if on and spot then
                    button:SetPoint("CENTER", spot, "CENTER", xs[n], ys[n])
                    button:SetFrameLevel(front and %d or %d)
                else
                    button:SetPoint("CENTER", "$parent", "CENTER", 0, 0)
                    button:SetFrameLevel(self:GetAttribute("level" .. layer .. "-" .. n))
                end
            end
            local click = self:GetFrameRef("c" .. layer .. "-" .. n)
            if click then
                click:SetFrameLevel((shown or not on) and %d or 1)
            end
        end
    end
]]

-- A protected frame of ours for the snippet to anchor buttons to.
local function newSpot(name)
    local spot = CreateFrame("Frame", name, UIParent, "SecureHandlerBaseTemplate")
    spot:SetSize(2, 2)
    return spot
end

-- layers: the bars, as Bars.lua lists them.
function Clusters.Build(layers)
    handler = CreateFrame("Frame", "StandardClusters", UIParent, "SecureHandlerStateTemplate")
    for layer, info in ipairs(layers) do
        buttons[layer] = {}
        local spot = newSpot("StandardClusterSpot" .. layer)
        spot:SetPoint("CENTER", _G[info.bar], "CENTER")
        SecureHandlerSetFrameRef(handler, "spot" .. layer, spot)
        for n = 1, SIZE do
            local button = _G[info.button .. n]
            if button then
                buttons[layer][n] = button
                SecureHandlerSetFrameRef(handler, "b" .. layer .. "-" .. n, button)
                handler:SetAttribute("level" .. layer .. "-" .. n, button:GetFrameLevel())
                if button.UpdateButtonArt then -- the game redraws its own border now and then
                    hooksecurefunc(button, "UpdateButtonArt", function(self)
                        wear(self, n)
                    end)
                end
            end
        end
    end
    -- Action Bars in Active: between bar 1 and bar 4, as the screen layout has them.
    local middle = newSpot("StandardClusterSpotMiddle")
    middle:SetPoint("CENTER", _G[layers[1].bar], "CENTER", Standard.BARS_ASIDE, 0)
    SecureHandlerSetFrameRef(handler, "middle", middle)
    local places = {}
    for i, list in ipairs({ X, Y, BAR_X, BAR_Y, ROW, FLAT }) do
        places[i] = table.concat(list, ",")
    end
    handler:SetAttribute("arrange", ARRANGE:format(places[1], places[2], places[3], places[4], places[5],
        places[6], BARS, tostring(SHRUNK), BARS, SIZE, tostring(CORNER), HIGH, LOW, CLICK))
    handler:SetAttribute("_onstate-layer", "self:RunAttribute('arrange')")
    RegisterStateDriver(handler, "layer", "[mod:shift,mod:alt] 4; [mod:alt] 3; [mod:shift] 2; 1")
end

-- Our click catcher on a button: it has to stay over the bar being shown.
function Clusters.SetClick(layer, n, click)
    SecureHandlerSetFrameRef(handler, "c" .. layer .. "-" .. n, click)
end

-- Out of combat only. on: draw our way (false puts the game's rows back). view: "all" or "active".
-- kind: "pads", "bars" or "flat".
function Clusters.Apply(on, view, kind)
    if not handler or (not on and not moved) then
        return -- never touched, so nothing to put back
    end
    handler:SetAttribute("on", on)
    handler:SetAttribute("view", view)
    handler:SetAttribute("kind", kind)
    SecureHandlerExecute(handler, "self:RunAttribute('arrange')")
    moved = on
    look = on and kind or nil
    for _, bar in ipairs(buttons) do
        for n, button in pairs(bar) do
            wear(button, n)
        end
    end
    for _, picture in ipairs(framed) do
        shape(picture, look)
    end
end

-- The raised shapes under a cluster of Action Pads: the D-pad, with arrows on its arms, and the round one,
-- each with its trigger's picture in the bottom corner on the outside. Returns a frame, hidden, whose
-- triggers[1] is the left one and triggers[2] the right, each with .icon and .glow.
function Clusters.Shapes(layer)
    local dpad, wheel = Standard.DPad(true), Standard.DPad(true)
    dpad.file, wheel.file = "cross", "wheel" -- the menus' D-pad is on a plate; these are not
    local shapes = CreateFrame("Frame", nil, UIParent)
    shapes:SetFrameStrata("LOW") -- under the buttons
    shapes:SetSize(2 * APART + dpad.picture, dpad.picture)
    shapes:SetPoint("CENTER", buttons[layer][2], "CENTER", APART, -REACH) -- so it follows the buttons
    shapes.triggers = {}
    for i, side in ipairs({ -1, 1 }) do
        local about = side < 0 and dpad or wheel
        local pad = CreateFrame("Frame", nil, shapes)
        pad:SetSize(about.picture, about.picture)
        pad:SetPoint("CENTER", shapes, "CENTER", side * APART, 0)
        Standard.DPadPlate(pad, about):SetPoint("CENTER")
        if about == dpad then
            Standard.DPadArrows(pad, about, about.picture / 2, about.picture / 2)
        end
        local mark = CreateFrame("Frame", nil, pad)
        mark:SetSize(TRIGGER, TRIGGER)
        mark:SetPoint("CENTER", pad, "CENTER", side * OUT, -REACH)
        mark.icon = mark:CreateTexture(nil, "ARTWORK")
        mark.icon:SetAllPoints()
        mark.glow = Standard.Glow(mark)
        shapes.triggers[i] = mark
    end
    shapes:Hide()
    return shapes
end
