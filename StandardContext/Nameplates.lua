-- On every enemy's nameplate: how far off it is. On one a quest of yours needs there is also, on the other
-- side, a mark with how many you have so far beside it. The count is what the game's tooltip for it says,
-- without a mouse to bring that up.
local Standard = _G.Standard
local ICON = "QuestNormal"
local EVERY = 0.3 -- seconds between looks at the range
-- The game only says whether something is within an item's range, so the distance told is the first of
-- these it is within. { yards, items with that range: the first the game knows of answers }. (The items
-- are those LibRangeCheck uses.)
local RANGES = {
    { 5, 8149, 16308 }, { 10, 9618, 9606 }, { 15, 4559 }, { 20, 10645, 17757 }, { 25, 13289 }, { 30, 835, 9328 },
    { 35, 18904 }, { 40, 4945, 8348 }, { 45, 221316 },
}
-- Each class has a picture and a color of the yards for each of those ranges, the same one as often as it
-- reaches. It is the same for every character of the class: nothing is looked up in the spellbook or the
-- talents. The picture is a spell's, and another can be picked on the Context tab of Standard's window.
-- Melee is a picture alone, and where nothing is sure to reach there is none and the yards are red.
local ICONS = "Interface\\Icons\\"
local MEDIA = "Interface\\AddOns\\StandardContext\\Media\\range-"
local WHITE, YELLOW, ORANGE, RED = "ffffffff", "ffffd100", "ffff8000", "ffff3030"
local MELEE = { icon = ICONS .. "Ability_MeleeDamage" }
local NONE = { color = RED }
local CHARGE, THROW = { spell = 100, color = WHITE }, { spell = 2764, color = YELLOW }
local JUDGE, SHOOT = { spell = 20271, color = WHITE }, { spell = 75, color = YELLOW }
local SNIPE = { icon = ICONS .. "Ability_Hunter_SniperShot", color = ORANGE }
local function caster(instant, bolt, far) -- a bolt or a wand
    local near, mid = { spell = instant, color = WHITE }, { spell = bolt, color = YELLOW }
    return { MELEE, near, near, near, mid, mid, far or NONE, NONE, NONE }
end
-- Charging, throwing and shooting cannot be done from closer than 8 yards, so they start past 10.
local ROWS = {
    --          5      10     15      20      25      30      35     40     45
    WARRIOR = { MELEE, NONE,  CHARGE, CHARGE, CHARGE, THROW,  NONE,  NONE,  NONE },
    ROGUE   = { MELEE, NONE,  THROW,  THROW,  THROW,  THROW,  NONE,  NONE,  NONE },
    PALADIN = { MELEE, JUDGE, NONE,   NONE,   NONE,   NONE,   NONE,  NONE,  NONE },
    HUNTER  = { MELEE, NONE,  SHOOT,  SHOOT,  SHOOT,  SHOOT,  SHOOT, SNIPE, SNIPE },
    MAGE    = caster(2136, 133, { spell = 11366, color = ORANGE }),
    SHAMAN  = caster(8042, 403),
    WARLOCK = caster(980, 686),
    PRIEST  = caster(589, 585),
    DRUID   = caster(8921, 5176),
}
-- The pictures to pick from: none, Attack, these spells' (shooting, throwing and a wand, then each class's),
-- the sniper's, and the ones we drew.
local NO_PICTURE = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"
local SPELLS = { 75, 2764, 5019, 100, 20271, 8042, 403, 2136, 133, 11366, 589, 585, 980, 686, 8921, 5176 }
local DRAWN = { "charge", "throw", "judgement", "instant", "bolt", "shoot", "nuke", "snipe" }
local LINE = Enum.TooltipDataLineType or {}
local OBJECTIVE, TITLE, PLAYER = LINE.QuestObjective or 8, LINE.QuestTitle or 17, LINE.QuestPlayer or 18

local marks = {} -- nameplate -> our frame on it; nothing is written on the game's own frames
local shown = {} -- unit -> nameplate
local enemies = {} -- the units told the distance of
local stale = false
local class = "SHAMAN" -- yours, from login

local function readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end

-- "3/8": the first thing still to be done that this enemy counts toward, of your own quests (a party
-- member's are in the tooltip too, under their name).
local function count(unit)
    local data = C_TooltipInfo and C_TooltipInfo.GetUnit(unit)
    local mine = true
    for _, line in ipairs(data and data.lines or {}) do
        local text = line.leftText
        if readable(line.type) and readable(text) then
            if line.type == TITLE then
                mine = true
            elseif line.type == PLAYER then
                mine = text == UnitName("player")
            elseif line.type == OBJECTIVE and mine then
                local have, need = text:match("(%d+)%s*/%s*(%d+)")
                if have then
                    if tonumber(have) < tonumber(need) then
                        return have .. "/" .. need
                    end
                else
                    local percent = text:match("%d+%%")
                    if percent and percent ~= "100%" then
                        return percent
                    end
                end
            end
        end
    end
end

-- Which is the first of the ranges it is within, or the last it is past and "+"; nothing if the game would
-- not say.
local function yardsTo(unit)
    if InCombatLockdown() and not UnitCanAttack("player", unit) then
        return -- the game blocks the question then
    end
    local under
    for n, step in ipairs(RANGES) do
        local answer
        for i = 2, #step do
            answer = C_Item.IsItemInRange(step[i], unit)
            if readable(answer) then
                break
            end
            answer = nil
        end
        if answer then
            return n
        elseif answer == false then
            under = n
        end
    end
    if under then
        return under, "+"
    end
end

-- A range's picture as it comes, and the one you picked in its place, if you did. Either may be none.
local function usual(look)
    return look.icon or look.spell and (C_Spell.GetSpellTexture(look.spell) or ICONS .. "INV_Misc_QuestionMark")
end

local function row()
    return ROWS[class] or ROWS.SHAMAN
end

local function chosen(n)
    local picks = StandardContextDB and StandardContextDB.pictures
    local pick = picks and picks[RANGES[n][1]]
    if pick == nil then
        return usual(row()[n])
    end
    return pick or nil -- false: you picked none
end

local function picture(icon)
    return "|T" .. icon .. ":18:18|t"
end

-- What is said of the distance: the range's picture, and the yards.
local function range(unit)
    local n, past = yardsTo(unit)
    if not n then
        return ""
    end
    local yards = RANGES[n][1]
    if past then
        return "|c" .. RED .. yards .. past .. "|r"
    end
    local look, icon = row()[n], chosen(n)
    if icon and not look.color then
        return picture(icon)
    end
    local number = "|c" .. (look.color or WHITE) .. yards .. "|r"
    return icon and picture(icon) .. " " .. number or number
end

local function mark(plate)
    local frame = marks[plate]
    if not frame then
        frame = CreateFrame("Frame", nil, plate)
        frame:SetAllPoints()
        frame.bar = plate.UnitFrame and plate.UnitFrame.healthBar or plate
        frame.icon = frame:CreateTexture(nil, "OVERLAY")
        frame.icon:SetSize(20, 20)
        frame.icon:SetPoint("RIGHT", frame.bar, "LEFT", -4, 0)
        frame.icon:SetAtlas(ICON)
        frame.count = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.count:SetPoint("RIGHT", frame.icon, "LEFT", -2, 0)
        frame.range = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        marks[plate] = frame
    end
    return frame
end

-- The distance goes to the right of the health bar, past the game's level number where that hangs there.
local function write(unit)
    local plate = shown[unit]
    local frame = marks[plate]
    local level = plate.UnitFrame and plate.UnitFrame.PlayerLevelDiffFrame
    local beside = level and level:IsShown() and level or frame.bar.bgTexture or frame.bar
    frame.range:ClearAllPoints()
    frame.range:SetPoint("LEFT", beside, "RIGHT", 6, 0)
    frame.range:SetText(range(unit))
end

local function update(unit)
    local plate = shown[unit]
    if not plate then
        return
    end
    if UnitCanAttack("player", unit) then
        local frame = mark(plate)
        local needed = C_QuestLog.UnitIsRelatedToActiveQuest(unit)
        enemies[unit] = true
        frame.icon:SetShown(needed)
        frame.count:SetText(needed and count(unit) or "")
        frame:Show()
        write(unit)
    else
        enemies[unit] = nil
        if marks[plate] then
            marks[plate]:Hide()
        end
    end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "QUEST_LOG_UPDATE",
    "UNIT_FACTION" }) do
    frame:RegisterEvent(event)
end
frame:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then
        class = select(2, UnitClass("player"))
        for _, step in ipairs(RANGES) do -- the game answers only for items it has looked up
            for i = 2, #step do
                C_Item.RequestLoadItemDataByID(step[i])
            end
        end
        -- Once for each character: the marks need enemy nameplates, so turn those on.
        StandardContextDB = StandardContextDB or {}
        if not StandardContextDB.plates and not InCombatLockdown() then
            StandardContextDB.plates = true
            C_CVar.SetCVar("nameplateShowEnemies", "1")
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        shown[unit] = C_NamePlate.GetNamePlateForUnit(unit)
        update(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local plate = shown[unit]
        if plate and marks[plate] then
            marks[plate]:Hide()
        end
        shown[unit], enemies[unit] = nil, nil
    else
        stale = true -- the log, or who can be attacked: these come in bursts, so look once, shortly
    end
end)

C_Timer.NewTicker(EVERY, function()
    if stale then
        stale = false
        for unit in pairs(shown) do
            update(unit)
        end
    else
        for unit in pairs(enemies) do
            write(unit)
        end
    end
end)

-- The Context tab of Standard's window: every range on top, the pictures below. Press a range, then the
-- picture it is to show.
local SMALL, STEP, ACROSS, PER_LINE = 32, 40, 10, 6

local function choices()
    local list, had = { { title = "No picture", icon = NO_PICTURE, none = true } }, {}
    local function add(title, icon)
        if icon and not had[icon] then -- some attacks share a picture: shown once
            had[icon] = true
            list[#list + 1] = { title = title, icon = icon }
        end
    end
    add("Attack", MELEE.icon)
    for _, spell in ipairs(SPELLS) do
        add(C_Spell.GetSpellName(spell) or "Spell", C_Spell.GetSpellTexture(spell))
    end
    add("Sniper Shot", SNIPE.icon)
    for _, name in ipairs(DRAWN) do
        add("Drawn: " .. name, MEDIA .. name)
    end
    return list
end

local function buildTab(sheet)
    local GRID = Standard.GRID
    local ranges, pictures, picked = {}, {}, 1
    local refresh

    local function square(size, title, onClick)
        local button = CreateFrame("Button", nil, sheet)
        Standard.GridSquare(button, size)
        button.mark = button:CreateTexture(nil, "OVERLAY") -- the one picked
        button.mark:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        button.mark:SetBlendMode("ADD")
        button.mark:SetAllPoints()
        local glow = Standard.Glow(button)
        glow:Hide()
        button:SetScript("OnClick", function()
            onClick()
            refresh()
        end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:Show()
            glow:Show()
        end)
        button:SetScript("OnLeave", function()
            GameTooltip:Hide()
            glow:Hide()
        end)
        return button
    end

    for n, step in ipairs(RANGES) do
        local button = square(nil, "Up to " .. step[1] .. " yards", function() picked = n end)
        Standard.GridPlace(button, sheet, (n - 1) % PER_LINE, math.floor((n - 1) / PER_LINE))
        button.name:SetText(step[1] .. " yards")
        ranges[n] = button
    end

    local below = GRID.top + math.ceil(#RANGES / PER_LINE) * GRID.pitchY + 16
    for at, choice in ipairs(choices()) do
        local button = square(SMALL, choice.title, function()
            StandardContextDB = StandardContextDB or {}
            StandardContextDB.pictures = StandardContextDB.pictures or {}
            local new = not choice.none and choice.icon
            -- The one it comes with is not kept, so that it stays the game's.
            if new == (usual(row()[picked]) or false) then
                new = nil
            end
            StandardContextDB.pictures[RANGES[picked][1]] = new
        end)
        button:SetPoint("TOPLEFT", sheet, "TOPLEFT", GRID.side + (at - 1) % ACROSS * STEP,
            -(below + math.floor((at - 1) / ACROSS) * STEP))
        button.icon:SetTexture(choice.icon)
        button.choice = choice
        pictures[at] = button
    end

    function refresh()
        for n, button in ipairs(ranges) do
            button.icon:SetTexture(chosen(n))
            button.mark:SetShown(n == picked)
        end
        local now = chosen(picked)
        for _, button in ipairs(pictures) do
            button.mark:SetShown((not button.choice.none and button.choice.icon or nil) == now)
        end
    end

    Standard.Hint(sheet, sheet:GetParent(), "Press A on a range, then on the picture it is to show.")
    sheet:SetScript("OnShow", refresh)
    refresh()
end

Standard.AddTab({ title = "Context", icon = "INV_Misc_Spyglass_03", lines = 4, build = buildTab })
