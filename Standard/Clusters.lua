-- Standard: each action bar drawn as a controller: a D-pad cross, the four face buttons, the
-- shoulders above and Select and Start below.
--   * They are still the game's own buttons, so casting, cooldowns and keys work as ever. Each bar's
--     cluster sits on the middle of that bar, so moving the bar in Edit Mode moves the cluster.
--   * All: the four at once, the one being held full size with a dark backdrop, the others smaller.
--     Active: one cluster, in bar 4's spot, showing whichever is held.
--   * Triggers change in a fight, when addons may not move buttons, so a secure snippet does it.

local Standard = _G.Standard
local Clusters = {}
Standard.Clusters = Clusters

local BARS, SIZE = 4, 12
local SHRUNK = 0.8 -- the clusters not being held, in All
local HIGH, LOW = 70, 60 -- frame levels: the held cluster lies over its neighbours
local CLICK = 606 -- our click catchers lie over the covers on the buttons (see Bars.lua)
-- The game's bar 1 takes the mouse at level 50, so every button has to lie above that.

-- Where each button sits from the middle of its cluster: 1-4 the cross, 5-8 the faces, 9 and 10 the
-- shoulders, 11 and 12 Select and Start.
local X = { -131, -82, -33, -82, 33, 82, 131, 82, -140, 140, -23, 23 }
local Y = { 0, 26, 0, -26, 0, 26, 0, -26, 66, 66, -48, -48 }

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

-- The size of one cluster next to its full size.
function Clusters.Scale(layer, held, view)
    return (view == "active" or layer == held) and 1 or SHRUNK
end

local function mask(frame, over, atlas)
    local made = frame:CreateMaskTexture()
    made:SetAtlas(atlas)
    made:SetPoint("TOPLEFT", over, "TOPLEFT", 3, -3)
    made:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", -3, 3)
    return made
end

-- For a picture of ours lying over button n: cuts the textures given and frames them like the button.
function Clusters.Frame(frame, n, layer, ...)
    local art = artOf(n)
    local cut = mask(frame, frame, art.mask)
    for _, texture in ipairs({ ... }) do
        texture:AddMaskTexture(cut)
    end
    local edge = frame:CreateTexture(nil, layer)
    edge:SetAtlas(art.normal)
    edge:SetAllPoints()
    return edge
end

-- The buttons' own look ------------------------------------------------------

local worn = {} -- what we added to each button, kept here rather than on the game's frame
local dressed = false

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

local function undress(button)
    local ours = worn[button]
    if not ours or not ours.on then
        return
    end
    ours.on = false
    ours.back:Hide()
    button.icon:RemoveMaskTexture(ours.mask)
    setArt(button, GAME)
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

-- Runs in the game's secure environment, in or out of a fight. There a button can only be anchored
-- to a frame made protected (our "spot" on each bar) or to its own parent, never to the bar itself.
local ARRANGE = [[
    local on = self:GetAttribute("on")
    if on == nil then
        return
    end
    local held = tonumber(self:GetAttribute("state-layer")) or 1
    local active = self:GetAttribute("view") == "active"
    local xs = newtable(%s)
    local ys = newtable(%s)
    for layer = 1, %d do
        local front = layer == held
        local shown = front or not active
        local scale = (active or front) and 1 or %s
        local anchor = self:GetFrameRef("spot" .. (active and %d or layer))
        for n = 1, %d do
            local button = self:GetFrameRef("b" .. layer .. "-" .. n)
            if button then
                button:ClearAllPoints()
                if on then
                    button:SetScale(scale)
                    button:SetPoint("CENTER", anchor, "CENTER", xs[n], ys[n])
                    button:SetFrameLevel(front and %d or %d)
                    button:SetAlpha(shown and 1 or 0)
                else
                    button:SetScale(1)
                    button:SetPoint("CENTER", "$parent", "CENTER", 0, 0)
                    button:SetFrameLevel(self:GetAttribute("level" .. layer .. "-" .. n))
                    button:SetAlpha(1)
                end
            end
            local click = self:GetFrameRef("c" .. layer .. "-" .. n)
            if click then
                click:SetFrameLevel((shown or not on) and %d or 1)
            end
        end
    end
]]

-- layers: the bars, as Bars.lua lists them.
function Clusters.Build(layers)
    handler = CreateFrame("Frame", "StandardClusters", UIParent, "SecureHandlerStateTemplate")
    for layer, info in ipairs(layers) do
        buttons[layer] = {}
        local spot = CreateFrame("Frame", "StandardClusterSpot" .. layer, UIParent, "SecureHandlerBaseTemplate")
        spot:SetSize(2, 2)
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
    handler:SetAttribute("arrange", ARRANGE:format(table.concat(X, ","), table.concat(Y, ","), BARS,
        tostring(SHRUNK), BARS, SIZE, HIGH, LOW, CLICK))
    handler:SetAttribute("_onstate-layer", "self:RunAttribute('arrange')")
    RegisterStateDriver(handler, "layer", "[mod:shift,mod:alt] 4; [mod:alt] 3; [mod:shift] 2; 1")
end

-- Our click catcher on a button: it has to stay over the cluster being shown.
function Clusters.SetClick(layer, n, click)
    SecureHandlerSetFrameRef(handler, "c" .. layer .. "-" .. n, click)
end

-- Out of combat only. on: draw clusters (false puts the game's rows back). view: "all" or "active".
function Clusters.Apply(on, view)
    if not handler or (not on and not dressed) then
        return -- never touched, so nothing to put back
    end
    handler:SetAttribute("on", on)
    handler:SetAttribute("view", view)
    SecureHandlerExecute(handler, "self:RunAttribute('arrange')")
    dressed = on
    for _, bar in ipairs(buttons) do
        for n, button in pairs(bar) do
            if on then
                dress(button, n)
            else
                undress(button)
            end
        end
    end
end

-- The dark backdrop behind the held cluster.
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
