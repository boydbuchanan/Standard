-- Standard: the two looks of the four action bars, and All / Active.
--   * Action Pads: each bar drawn as a controller: a D-pad cross, the four face buttons, the shoulders
--     above and Select and Start below. Each pad sits on the middle of its bar.
--   * Action Bars: the game's own rows and square buttons.
--   * All: the four at once. Active: only the one being held, pads in bar 4's spot and bars in the
--     middle, between bars 1 and 4.
--   * They are still the game's own buttons, so casting, cooldowns and keys work as ever, and moving a
--     bar in Edit Mode moves what is drawn on it.
--   * Triggers change in a fight, when addons may not move buttons, so a secure snippet does it.

local Standard = _G.Standard
local Clusters = {}
Standard.Clusters = Clusters

local BARS, SIZE = 4, 12
local SHRUNK = 0.8 -- the pads not being held, in All
local HIGH, LOW = 70, 60 -- frame levels: the held pad lies over its neighbours
local CLICK = 606 -- our click catchers lie over the covers on the buttons (see Bars.lua)
-- The game's bar 1 takes the mouse at level 50, so every button we move has to lie above that.

-- Where each button sits from the middle of its pad: 1-4 the cross, 5-8 the faces, 9 and 10 the
-- shoulders, 11 and 12 Select and Start.
local X = { -131, -82, -33, -82, 33, 82, 131, 82, -140, 140, -23, 23 }
local Y = { 0, 26, 0, -26, 0, 26, 0, -26, 66, 66, -48, -48 }
local ROW = {} -- where each sits from the middle of a row: a 45 button and the 2 between them
for n = 1, SIZE do
    ROW[n] = (n - (SIZE + 1) / 2) * 47
end

-- The game's own controller art.
local ART = {
    square = {
        mask = "SquareMask",
        normal = "gamepad-actionbar-squareslot-border-normal",
        pushed = "gamepad-actionbar-squareslot-border-pressed",
        shadow = "gamepad-actionbar-focus-bg-square",
    },
    round = {
        mask = "CircleMask",
        normal = "gamepad-actionbar-circleslot-border-normal",
        pushed = "gamepad-actionbar-circleslot-border-pressed",
        hover = "gamepad-actionbar-circleslot-border-hover",
        checked = "gamepad-actionbar-circleslot-border-selected",
        shadow = "gamepad-actionbar-focus-bg-circ",
    },
}
-- What an action button wears without us.
local GAME = { normal = "UI-HUD-ActionBar-IconFrame", pushed = "UI-HUD-ActionBar-IconFrame-Down",
    hover = "UI-HUD-ActionBar-IconFrame-Mouseover", checked = "UI-HUD-ActionBar-IconFrame-Mouseover" }

local function artOf(n)
    return (n >= 5 and n <= 8) and ART.round or ART.square
end

-- The size of one bar next to its full size.
function Clusters.Scale(layer, held, view, kind)
    return (kind == "bars" or view == "active" or layer == held) and 1 or SHRUNK
end

local function mask(frame, over, atlas)
    local made = frame:CreateMaskTexture()
    made:SetAtlas(atlas)
    made:SetPoint("TOPLEFT", over, "TOPLEFT", 3, -3)
    made:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", -3, 3)
    return made
end

-- Our pictures on buttons ----------------------------------------------------

local framed = {} -- each picture of ours that wears a border like its button's

-- Shaped like the button under it: cut to shape on a pad, the game's plain square on a bar.
local function shape(picture, pad)
    if pad ~= picture.cut then
        picture.cut = pad
        for _, texture in ipairs(picture.textures) do
            if pad then
                texture:AddMaskTexture(picture.mask)
            else
                texture:RemoveMaskTexture(picture.mask)
            end
        end
    end
    local edge = picture.edge
    edge:SetAtlas(pad and artOf(picture.n).normal or GAME.normal)
    edge:ClearAllPoints()
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMRIGHT", pad and 0 or 1, 0) -- the game's square border is a pixel wider
end

-- For a picture of ours lying over button n: cuts the textures given and frames them like the button.
-- Returns the border. Apply gives both their shape.
function Clusters.Frame(frame, n, layer, ...)
    local picture = { n = n, textures = { ... }, cut = false, mask = mask(frame, frame, artOf(n).mask),
        edge = frame:CreateTexture(nil, layer) }
    framed[#framed + 1] = picture
    return picture.edge
end

-- The buttons' own look ------------------------------------------------------

local worn = {} -- what we added to each button, kept here rather than on the game's frame
local dressed = false -- the buttons are wearing the pads' art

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

local function dress(button, n)
    local art, ours = artOf(n), worn[button]
    if not ours then
        ours = { mask = mask(button, button, art.mask), back = button:CreateTexture(nil, "BACKGROUND", nil, -8) }
        ours.back:SetAllPoints()
        ours.back:SetColorTexture(0, 0, 0, 0.6) -- an empty slot
        ours.back:AddMaskTexture(ours.mask)
        worn[button] = ours
    end
    if not ours.on then
        ours.on = true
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

local function undress(button, n)
    local ours = worn[button]
    if not ours or not ours.on then
        return
    end
    ours.on = false
    ours.back:Hide()
    button.icon:RemoveMaskTexture(ours.mask)
    setArt(button, GAME)
    if artOf(n) == ART.round and button.cooldown then -- the game's plain square sweep again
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
    local pads = self:GetAttribute("kind") ~= "bars"
    local xs = newtable(%s)
    local ys = newtable(%s)
    local row = newtable(%s)
    for layer = 1, %d do
        local front = layer == held
        local shown = front or not active
        local scale = (pads and not active and not front) and %s or 1
        local spot -- none: the game's own place for the button
        if pads then
            spot = self:GetFrameRef("spot" .. (active and %d or layer))
        elseif active then
            spot = self:GetFrameRef("middle")
        end
        for n = 1, %d do
            local button = self:GetFrameRef("b" .. layer .. "-" .. n)
            if button then
                button:ClearAllPoints()
                button:SetScale(on and scale or 1)
                button:SetAlpha((shown or not on) and 1 or 0)
                if on and spot then
                    button:SetPoint("CENTER", spot, "CENTER", pads and xs[n] or row[n], pads and ys[n] or 0)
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
                        if dressed then
                            dress(self, n)
                        end
                    end)
                end
            end
        end
    end
    -- Halfway between the left end of bar 1 and the right end of bar 4: where the Active bar goes.
    local middle = newSpot("StandardClusterMiddle")
    middle:SetPoint("LEFT", _G[layers[1].bar], "LEFT")
    middle:SetPoint("RIGHT", _G[layers[BARS].bar], "RIGHT")
    SecureHandlerSetFrameRef(handler, "middle", middle)

    handler:SetAttribute("arrange", ARRANGE:format(table.concat(X, ","), table.concat(Y, ","),
        table.concat(ROW, ","), BARS, tostring(SHRUNK), BARS, SIZE, HIGH, LOW, CLICK))
    handler:SetAttribute("_onstate-layer", "self:RunAttribute('arrange')")
    RegisterStateDriver(handler, "layer", "[mod:shift,mod:alt] 4; [mod:alt] 3; [mod:shift] 2; 1")
end

-- Our click catcher on a button: it has to stay over the bar being shown.
function Clusters.SetClick(layer, n, click)
    SecureHandlerSetFrameRef(handler, "c" .. layer .. "-" .. n, click)
end

-- Out of combat only. on: draw our way (false puts the game's rows back). view: "all" or "active".
-- kind: "pads" or "bars".
function Clusters.Apply(on, view, kind)
    if not handler or (not on and not moved) then
        return -- never touched, so nothing to put back
    end
    handler:SetAttribute("on", on)
    handler:SetAttribute("view", view)
    handler:SetAttribute("kind", kind)
    SecureHandlerExecute(handler, "self:RunAttribute('arrange')")
    moved = on
    dressed = on and kind ~= "bars"
    for _, bar in ipairs(buttons) do
        for n, button in pairs(bar) do
            if dressed then
                dress(button, n)
            else
                undress(button, n)
            end
        end
    end
    for _, picture in ipairs(framed) do
        shape(picture, kind ~= "bars")
    end
end

-- The dark backdrop behind the held pad.
function Clusters.Backdrop(layer)
    local own = buttons[layer]
    local back = CreateFrame("Frame", nil, UIParent)
    back:SetFrameStrata("LOW")
    back:SetAllPoints(UIParent)
    local section = back:CreateTexture(nil, "BACKGROUND", nil, -8)
    section:SetAtlas("gamepad-actionbar-focus-bg-section")
    section:SetAlpha(0.6)
    section:SetPoint("LEFT", own[1], "LEFT", -24, 0)
    section:SetPoint("RIGHT", own[7], "RIGHT", 24, 0)
    section:SetPoint("TOP", own[9], "TOP", 0, 10)
    section:SetPoint("BOTTOM", own[11], "BOTTOM", 0, -26)
    for n, button in pairs(own) do
        local shadow = back:CreateTexture(nil, "BACKGROUND", nil, -7)
        shadow:SetAtlas(artOf(n).shadow)
        shadow:SetPoint("TOPLEFT", button, "TOPLEFT", -13, 13)
        shadow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 13, -13)
    end
    back:Hide()
    return back
end
