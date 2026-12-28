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
    { 35, 18904 }, { 40, 4945, 8348 },
}
-- What each class attacks with at what distance. It is the same for every character of the class: nothing
-- is looked up in the spellbook or the talents. Each row, nearest first: the yards an attack reaches, the
-- color of its yards, and the spell whose picture stands for it (another can be picked, on the Context tab
-- of Standard's window). Melee is a picture alone, and where nothing of the row is sure to reach the yards
-- are red.
local ICONS = "Interface\\Icons\\"
local MEDIA = "Interface\\AddOns\\StandardContext\\Media\\range-"
local WHITE, YELLOW, ORANGE, RED = "ffffffff", "ffffd100", "ffff8000", "ffff3030"
local function attack(name, title, to, color, spell, past)
    return { name = name, title = title, to = to, past = past, color = color, spell = spell }
end
local MELEE = { name = "melee", title = "Melee", to = 5, icon = ICONS .. "Ability_MeleeDamage" }
-- Charging, throwing and shooting cannot be done from closer than 8 yards, so they are told of only past 10:
-- between 5 and 10 it would be true of part of the way only.
local CLOSEST = 10
local THROW = attack("throw", "Throw", 30, YELLOW, 2764, CLOSEST)
local SNIPE = attack("snipe", "Snipe", 45, ORANGE, nil, CLOSEST)
SNIPE.icon = ICONS .. "Ability_Hunter_SniperShot"
local function caster(instant, bolt, ...) -- a bolt or a wand
    return { MELEE, attack("instant", "Instant", 20, WHITE, instant), attack("bolt", "Bolt", 30, YELLOW, bolt), ... }
end
local ROWS = {
    WARRIOR = { MELEE, attack("charge", "Charge", 25, WHITE, 100, CLOSEST), THROW },
    ROGUE = { MELEE, THROW },
    PALADIN = { MELEE, attack("judgement", "Judgement", 10, WHITE, 20271) },
    HUNTER = { MELEE, attack("shoot", "Shoot", 35, YELLOW, 75, CLOSEST), SNIPE },
    MAGE = caster(2136, 133, attack("nuke", "Nuke", 35, ORANGE, 11366)),
    SHAMAN = caster(8042, 403),
    WARLOCK = caster(980, 686),
    PRIEST = caster(589, 585),
    DRUID = caster(8921, 5176),
}
-- The pictures to pick from: Attack, these spells' (shooting, throwing and a wand, then each class's), the
-- sniper's, and the ones we drew.
local SPELLS = { 75, 2764, 5019, 100, 20271, 8042, 403, 2136, 133, 11366, 589, 585, 980, 686, 8921, 5176 }
local DRAWN = { "charge", "throw", "judgement", "instant", "bolt", "shoot", "nuke", "snipe" }
-- The hunter alone reaches past 40, so only a hunter is told of 45.
local FARTHER = { 45, 221316 }
local LINE = Enum.TooltipDataLineType or {}
local OBJECTIVE, TITLE, PLAYER = LINE.QuestObjective or 8, LINE.QuestTitle or 17, LINE.QuestPlayer or 18

local marks = {} -- nameplate -> our frame on it; nothing is written on the game's own frames
local shown = {} -- unit -> nameplate
local enemies = {} -- the units told the distance of
local stale = false
local row = ROWS.SHAMAN -- your class's, from login

-- Forever Quest Pins marks them too; one mark is enough.
local function othersDoIt()
    return C_AddOns.IsAddOnLoaded("ForeverQuestPins")
        and not (ForeverQuestPinsDB and ForeverQuestPinsDB.showNameplateIcons == false)
end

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

-- The first of the ranges it is within; "40+" past them all; nothing if the game would not say.
local function yardsTo(unit)
    if InCombatLockdown() and not UnitCanAttack("player", unit) then
        return -- the game blocks the question then
    end
    local under
    for _, step in ipairs(RANGES) do
        local answer
        for i = 2, #step do
            answer = C_Item.IsItemInRange(step[i], unit)
            if readable(answer) then
                break
            end
            answer = nil
        end
        if answer then
            return step[1]
        elseif answer == false then
            under = step[1]
        end
    end
    if under then
        return under, "+"
    end
end

-- The game's picture for an attack, and the one you picked in its place, if you did.
local function usual(each)
    return each.icon or C_Spell.GetSpellTexture(each.spell) or ICONS .. "INV_Misc_QuestionMark"
end

local function chosen(each)
    local picks = StandardContextDB and StandardContextDB.icons
    return picks and picks[each.name] or usual(each)
end

local function picture(icon)
    return "|T" .. icon .. ":18:18|t"
end

-- What is said of the distance: the picture of your class's attack that fits, and the yards.
local function range(unit)
    local yards, past = yardsTo(unit)
    if not yards then
        return ""
    end
    local number = yards .. (past or "") .. "|r"
    if not past then
        for _, each in ipairs(row) do
            if yards <= each.to and yards > (each.past or 0) then
                local shows = picture(chosen(each))
                return each.color and shows .. " |c" .. each.color .. number or shows
            end
        end
    end
    return "|c" .. RED .. number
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
        frame.icon:SetShown(needed and not othersDoIt())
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
        local _, class = UnitClass("player")
        row = ROWS[class] or ROWS.SHAMAN
        if class == "HUNTER" then
            table.insert(RANGES, FARTHER)
        end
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

-- The Context tab of Standard's window: your class's attacks on top, the pictures below. Press an attack,
-- then the picture it is to show.
local SMALL, STEP, ACROSS = 32, 40, 10

local function choices()
    local list, had = { { title = "Attack", icon = MELEE.icon } }, {}
    local function add(title, icon)
        if icon and not had[icon] then -- some attacks share a picture: shown once
            had[icon] = true
            list[#list + 1] = { title = title, icon = icon }
        end
    end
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
    local attacks, pictures, picked = {}, {}, 1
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

    for i, each in ipairs(row) do
        local yards = (each.past and each.past .. "-" or "to ") .. each.to
        local button = square(nil, each.title .. ", " .. yards .. " yards", function() picked = i end)
        Standard.GridPlace(button, sheet, i - 1, 0)
        button.name:SetText(each.title)
        local under = button:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        under:SetPoint("TOP", button.name, "BOTTOM", 0, -1)
        under:SetText(yards)
        attacks[i] = button
    end

    for n, choice in ipairs(choices()) do
        local button = square(SMALL, choice.title, function()
            local each = row[picked]
            StandardContextDB = StandardContextDB or {}
            StandardContextDB.icons = StandardContextDB.icons or {}
            -- The game's own is not kept, so that it stays the game's.
            StandardContextDB.icons[each.name] = choice.icon ~= usual(each) and choice.icon or nil
        end)
        button:SetPoint("TOPLEFT", sheet, "TOPLEFT", GRID.side + (n - 1) % ACROSS * STEP,
            -(GRID.top + GRID.pitchY + 16 + math.floor((n - 1) / ACROSS) * STEP))
        button.icon:SetTexture(choice.icon)
        button.choice = choice
        pictures[n] = button
    end

    function refresh()
        for i, button in ipairs(attacks) do
            button.icon:SetTexture(chosen(row[i]))
            button.mark:SetShown(i == picked)
        end
        local now = chosen(row[picked])
        for _, button in ipairs(pictures) do
            button.mark:SetShown(button.choice.icon == now)
        end
    end

    Standard.Hint(sheet, sheet:GetParent(), "Press A on an attack, then on the picture it is to show.")
    sheet:SetScript("OnShow", refresh)
    refresh()
end

Standard.AddTab({ title = "Context", icon = "INV_Misc_Spyglass_03", lines = 4, build = buildTab })
