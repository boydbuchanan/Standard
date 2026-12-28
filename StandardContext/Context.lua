-- The context list: what is worth doing where you are, closest first, in place of the game's tracked
-- list. There is nothing to pick or set: the map has the full list.
--
--   * A quest is in the region if the game has a spot or an area for it on the zone's map (a spot that
--     only points the way out does not count), or it is filed under this zone and the game knows no
--     place for it.
--   * That map takes in some of the neighbors. A quest with nothing inside this zone is listed under the
--     neighbor's own heading, below this zone's quests.
--   * The ones whose area you are standing in are on top, washed in the area's blue, and hold their order
--     while you stay. The rest are closest first, by the nearest edge of any of their areas. A finished
--     quest is one line at the bottom, so those are the first left off when there is no room, and then
--     the farthest. In a fight the order stays as it was.
--   * A quest's item is beside it. LT + right stick click (Shift+G) uses the top one's.
--   * In a dungeon: that dungeon's quests. The game does not say where you are in there.
--   * The game's tracker is made see-through. Nothing is tracked or untracked, so its code is left alone.
--   * The shape of an area is found by asking the game, spot by spot over the zone's map, whether that
--     spot is in it. That is done once for a quest (again when an objective is finished), a little in each
--     frame and never in a fight. Otherwise once a second it looks whether anything changed or you walked.
local Standard = _G.Standard

local WALKED = 20       -- yards before the distances are worked out again
local STEPPED = 5       -- yards before asking again which areas you are in
local GRID = 100        -- an area's shape is found at this many spots across the map, and as many down
local SLICE = 100       -- spots asked between looks at the clock
local BUDGET = 2        -- milliseconds of a frame spent on that
local TRIES = 3         -- times a quest with no area is asked about, in case the game was not ready
local WIDTH = 260       -- the game's list is as wide
local LEFT = 20         -- and keeps this much clear at its left, where the items go
local HEADER, GAP, SPACE = 26, 10, 2
local HEIGHT = 600      -- if the game's list will not say how tall it is
local UNKNOWN = 1e9     -- the distance of a quest with no place
local ITEMS = 5         -- as many quest items can be shown at once
local ZONE = Enum.UIMapType.Zone
local TURN_IN = "|TInterface\\GossipFrame\\ActiveQuestIcon:0|t "
local KEYS = { "SHIFT-PADRSTICK", "SHIFT-G" } -- the left trigger is Shift
local BLUE = { r = 0.25, g = 0.6, b = 1 }     -- the areas on the map are this blue

-- The log files some dungeons' quests under another name than the game gives the dungeon.
local OTHER_NAMES = { ["sunken temple"] = "temple of atal'hakkar", ["stormwind stockade"] = "stockade" }

local dirty, walk, step = true, {}, {}
local list, use
local lines, buttons, washes, headings = {}, {}, {}, {}
local probe                          -- answers whether a spot is in a quest's area; false if it cannot
local shapes, jobs, queued = {}, {}, {} -- the areas' shapes by map and quest, and those still to be found
local tracer = CreateFrame("Frame")
local entered, entries = {}, 0       -- the areas you are in, by quest: in which order you entered them
local places = {}                    -- the order last shown, held through a fight

local function named(text)
    local name = (text or ""):lower():gsub("^the ", "")
    return OTHER_NAMES[name] or name
end

-- The maps you are on: the zone's, and the smaller one inside it if any (a cave, a town).
local function maps()
    local best = C_Map.GetBestMapForUnit("player")
    local map = best
    while map and not IsInInstance() do
        local info = C_Map.GetMapInfo(map)
        if not info then
            break
        end
        if info.mapType == ZONE then
            if map ~= best then
                return { best, map }
            end
            break
        end
        map = info.parentMapID ~= 0 and info.parentMapID or nil
    end
    return { best }
end

local function onMap(map, spot)
    local at = C_Map.GetPlayerMapPosition(map, "player")
    local width, height = C_Map.GetMapWorldSize(map)
    if not (at and width and width > 0) then
        return UNKNOWN
    end
    local x, y = at:GetXY()
    return math.sqrt(((spot.x - x) * width) ^ 2 + ((spot.y - y) * height) ^ 2)
end

-- Yards to the quest by the game's own measure, if it has one.
local function measured(id)
    local squared, reachable = C_QuestLog.GetDistanceSqToQuest(id)
    if squared and reachable then
        return math.sqrt(squared)
    end
end

-- Quest areas -----------------------------------------------------------------

-- The game draws quest areas on the map, and can say which is under a point of it. A drawing of our own,
-- never seen, is asked that about spots of our choosing. This readies it for one quest.
local function ready(map, id)
    if probe == nil then
        local ok, frame = pcall(CreateFrame, "QuestPOIFrame", nil, UIParent)
        probe = ok and frame or false
        if probe then
            probe:SetSize(512, 512)
            probe:SetPoint("CENTER")
            probe:SetAlpha(0)
            probe:EnableMouse(false)
            pcall(probe.SetFillTexture, probe, "Interface\\WorldMap\\UI-QuestBlob-Inside")
            pcall(probe.SetBorderTexture, probe, "Interface\\WorldMap\\UI-QuestBlob-Outside")
        end
    end
    return probe and pcall(function()
        probe:SetMapID(map)
        probe:DrawNone()
        probe:DrawBlob(id, true)
    end) or false
end

local function within(id, x, y)
    return probe:UpdateMouseOverTooltip(x, y) == id
end

local function spotAt(n)
    return (n % GRID + 0.5) / GRID, (math.floor(n / GRID) + 0.5) / GRID
end

-- A zone's map takes in a good part of its neighbors (Durotar's reaches past the Crossroads). The name of
-- the neighbor at a spot on the map, or nothing if the spot is in the zone. A city is a zone of its own.
local function neighbor(map, x, y, zone)
    local info = C_Map.GetMapInfoAtPosition(map, x, y)
    while info and info.mapType ~= ZONE do
        info = info.parentMapID ~= 0 and C_Map.GetMapInfo(info.parentMapID) or nil
    end
    return info and info.mapID ~= zone and info.name or nil
end

-- The spots at the rim of what was hit, as x, y, x, y...: the nearest part of an area is on its rim.
local function rim(hit)
    local out = {}
    for n in pairs(hit) do
        local column = n % GRID
        if column == 0 or column == GRID - 1 or not (hit[n - 1] and hit[n + 1] and hit[n - GRID] and hit[n + GRID]) then
            out[#out + 1], out[#out + 2] = spotAt(n)
        end
    end
    return out
end

local function trace()
    if InCombatLockdown() then
        return
    end
    local started = debugprofilestop()
    while jobs[1] and debugprofilestop() - started < BUDGET do
        local job = jobs[1]
        if ready(job.map, job.id) then
            repeat
                for n = job.next, math.min(job.next + SLICE, GRID * GRID) - 1 do
                    local x, y = spotAt(n)
                    job.hit[n] = within(job.id, x, y) or nil
                    if job.hit[n] and not job.home then
                        job.home = not neighbor(job.map, x, y, job.map)
                    end
                    job.next = n + 1
                end
            until job.next >= GRID * GRID or debugprofilestop() - started >= BUDGET
        else
            job.next = GRID * GRID
        end
        if job.next >= GRID * GRID then
            shapes[job.key] = { progress = job.progress, rim = rim(job.hit), home = job.home, tries = job.tries }
            queued[job.key] = nil
            table.remove(jobs, 1)
            dirty = true
        end
    end
    if not jobs[1] then
        tracer:SetScript("OnUpdate", nil)
    end
end

-- The shape of a quest's area on a map, if it has been found. Asks for it to be found if it has not, or
-- if an objective has been finished since: its area goes with it.
local function shapeOf(map, id)
    local progress = ""
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
        progress = progress .. (objective.finished and "1" or "0")
    end
    local key = map .. ":" .. id
    local shape, job = shapes[key], queued[key]
    if job and job.progress ~= progress then
        job.progress, job.next, job.hit, job.home = progress, 0, {}, nil
    elseif not job and (not shape or shape.progress ~= progress or shape.again) then
        job = { key = key, map = map, id = id, progress = progress, next = 0, hit = {},
            tries = shape and shape.progress == progress and shape.tries + 1 or 1 }
        queued[key] = job
        jobs[#jobs + 1] = job
        tracer:SetScript("OnUpdate", trace)
    end
    if shape then
        shape.again = nil
    end
    return shape
end

-- Yards to the nearest rim of an area, if it has one, and where in the rim that is.
local function toRim(map, shape)
    local at = C_Map.GetPlayerMapPosition(map, "player")
    local width, height = C_Map.GetMapWorldSize(map)
    if not (at and width and width > 0) then
        return
    end
    local x, y = at:GetXY()
    local best, point
    for i = 1, #shape.rim, 2 do
        local squared = ((shape.rim[i] - x) * width) ^ 2 + ((shape.rim[i + 1] - y) * height) ^ 2
        if not best or squared < best then
            best, point = squared, i
        end
    end
    return best and math.sqrt(best), point
end

-- The quests of the log, each with the zone heading it is filed under.
local function logQuests()
    local out, under = {}, nil
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and info.isHeader then
            under = info.title
        elseif info and not (info.isHidden or info.isTask or info.isBounty) then
            out[#out + 1] = { id = info.questID, title = info.title, level = info.level, heading = under,
                index = i }
        end
    end
    return out
end

-- Notes which quests' areas you are in. True if that changed.
local function standing()
    local on, now, changed = maps(), {}, false
    if not IsInInstance() then
        for _, quest in ipairs(logQuests()) do
            if not C_QuestLog.IsComplete(quest.id) then
                for _, map in ipairs(on) do
                    local at = C_Map.GetPlayerMapPosition(map, "player")
                    if at and ready(map, quest.id) and within(quest.id, at:GetXY()) then
                        now[quest.id] = true
                        break
                    end
                end
            end
        end
    end
    for id in pairs(entered) do
        if not now[id] then
            entered[id], changed = nil, true
        end
    end
    for _, quest in ipairs(logQuests()) do
        if now[quest.id] and not entered[quest.id] then
            entries = entries + 1
            entered[quest.id], changed = entries, true
        end
    end
    return changed
end

-- This region's quests in the order they are shown. What was made of every quest is kept with the saved
-- settings (written out on /reload), so that a wrong list can be traced to what the game said.
local function nearby()
    local on, spots, away, home, over = maps(), {}, {}, {}, {} -- home: has a spot in the zone
    local zone, inside = GetRealZoneText(), IsInInstance()
    local whole = on[#on] -- the zone's map
    for _, map in ipairs(on) do
        for _, spot in ipairs(C_QuestLog.GetQuestsOnMap(map) or {}) do
            if spot.isMapIndicatorQuest then
                away[spot.questID] = true
            elseif spot.x and spot.y then
                local yards = onMap(map, spot)
                local beyond = not inside and neighbor(map, spot.x, spot.y, whole)
                if not beyond then
                    home[spot.questID] = true
                end
                if not spots[spot.questID] or yards < spots[spot.questID] then
                    spots[spot.questID], over[spot.questID] = yards, beyond or nil
                end
            end
        end
    end
    local dungeon = inside and named((GetInstanceInfo()))
    local out, seen = {}, {}
    for _, quest in ipairs(logQuests()) do
        local known = measured(quest.id)
        local done = C_QuestLog.IsComplete(quest.id) and true or false
        local shape, edge, point
        if not done and not inside then
            shape = shapeOf(whole, quest.id)
            if shape then
                edge, point = toRim(whole, shape)
            end
        end
        if spots[quest.id] then
            quest.yards = known or spots[quest.id]
        elseif inside then
            local under = named(quest.heading)
            quest.yards = (under == dungeon or under == named(zone)) and UNKNOWN or nil
        elseif quest.heading == zone and not away[quest.id] and not known then
            quest.yards = UNKNOWN
        end
        if edge then -- an area here counts whatever the spot says, and its rim may be nearer
            quest.yards = math.min(edge, quest.yards or UNKNOWN)
        end
        quest.here = not done and entered[quest.id] or nil
        if quest.here then
            quest.yards = 0
        end
        if quest.yards then
            -- Under this zone if anything of it is here, otherwise under the neighbor its nearest part is in.
            if not (inside or quest.here or home[quest.id] or (shape and shape.home)) then
                quest.over = over[quest.id]
                    or point and neighbor(whole, shape.rim[point], shape.rim[point + 1], whole)
            end
            quest.done = done
            out[#out + 1] = quest
        end
        seen[#seen + 1] = { id = quest.id, title = quest.title, heading = quest.heading,
            yards = quest.yards and math.floor(quest.yards) or false, pointsAway = away[quest.id] or false,
            edge = edge and math.floor(edge) or false, here = quest.here ~= nil, over = quest.over or false }
    end
    local closest = {} -- neighbor -> yards to its closest quest: in that order they follow this zone
    for _, quest in ipairs(out) do
        if quest.over then
            closest[quest.over] = math.min(quest.yards, closest[quest.over] or UNKNOWN)
        end
    end
    local held = InCombatLockdown() -- the item buttons cannot move in a fight, so nor do the quests
    table.sort(out, function(a, b)
        if held then
            local first, second = places[a.id] or UNKNOWN, places[b.id] or UNKNOWN
            if first ~= second then
                return first < second
            end
        end
        if a.over ~= b.over then
            if not (a.over and b.over) then
                return not a.over
            end
            if closest[a.over] ~= closest[b.over] then
                return closest[a.over] < closest[b.over]
            end
            return a.over < b.over
        end
        if a.done ~= b.done then
            return b.done
        end
        if a.here ~= b.here then
            if a.here and b.here then
                return a.here < b.here
            end
            return a.here ~= nil
        end
        if a.yards ~= b.yards then
            return a.yards < b.yards
        end
        return a.index < b.index
    end)
    if not held then
        places = {}
        for i, quest in ipairs(out) do
            places[quest.id] = i
        end
    end
    StandardContextDB = StandardContextDB or {}
    StandardContextDB.seen = { zone = zone, maps = on, quests = seen, areas = probe ~= false }
    return out
end

local function itemOf(quest)
    local link, texture, charges, whenDone = GetQuestLogSpecialItemInfo(quest.index)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id and (not quest.done or whenDone) then
        return { id = id, texture = texture, charges = charges, quest = quest.id }
    end
end

-- Quest items -----------------------------------------------------------------

local function cooldown(button)
    local index = button.quest and C_QuestLog.GetLogIndexForQuestID(button.quest)
    if index then
        local start, duration, enable = GetQuestLogSpecialItemCooldown(index)
        if start then
            CooldownFrame_Set(button.cooldown, start, duration, enable)
        end
    end
end

local function makeButton(name)
    local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    button:SetAttribute("type", "item")
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("AnyUp")
    return button
end

local function itemButton(n)
    local button = makeButton("StandardContextItem" .. n)
    button:SetSize(22, 22)
    button:SetFrameStrata("MEDIUM")
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetAllPoints()
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetAtlas("UI-QuestTrackerButton-QuestItem-Frame")
    border:SetSize(36, 36)
    border:SetPoint("CENTER")
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints()
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    button.count:SetPoint("BOTTOMRIGHT", 0, 1)
    if n == 1 then -- the one the key uses says so
        button.key = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        button.key:SetPoint("RIGHT", button, "LEFT", -6, 0)
    end
    button:SetScript("OnEnter", function(self)
        local index = self.quest and C_QuestLog.GetLogIndexForQuestID(self.quest)
        if index then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetQuestLogSpecialItem(index)
        end
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:Hide()
    return button
end

-- Puts a button beside each quest that has an item: { item, middle (of its words, from the list's top) }. Only out of a
-- fight: in one the game lets nothing about them change, so they keep what they had.
local function placeItems(shown)
    if InCombatLockdown() then
        return
    end
    local left, top = list:GetLeft(), list:GetTop()
    for n, button in ipairs(buttons) do
        local entry = left and top and shown[n]
        local item = entry and entry.item
        button.quest = item and item.quest
        button:SetAttribute("item", item and "item:" .. item.id)
        if item then
            button:ClearAllPoints()
            button:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", left + LEFT - 6, top - entry.middle)
            button.icon:SetTexture(item.texture)
            button.count:SetText(item.charges and item.charges > 1 and item.charges or "")
            if button.key then
                button.key:SetText("|A:" .. Standard.PadIcon(13) .. ":18:18|a+|A:" .. Standard.PadIcon(16) .. ":18:18|a")
            end
            cooldown(button)
        end
        button:SetShown(item ~= nil)
    end
    local first = shown[1]
    use:SetAttribute("item", first and "item:" .. first.item.id)
end

-- The list ---------------------------------------------------------------------

local function line(n)
    if not lines[n] then
        local text = list:CreateFontString(nil, "OVERLAY", "ObjectiveTrackerLineFont")
        text:SetJustifyH("LEFT")
        text:SetWidth(WIDTH - LEFT)
        lines[n] = text
    end
    return lines[n]
end

-- Behind a quest whose area you are in, from the given height to the other.
local function wash(n, top, bottom)
    local back = washes[n]
    if not back then
        back = list:CreateTexture(nil, "BACKGROUND")
        back:SetColorTexture(1, 1, 1)
        back:SetGradient("HORIZONTAL", CreateColor(BLUE.r, BLUE.g, BLUE.b, 0.5), CreateColor(BLUE.r, BLUE.g, BLUE.b, 0.05))
        washes[n] = back
    end
    back:ClearAllPoints()
    back:SetPoint("TOPLEFT", list, "TOPLEFT", LEFT - 4, -(top - 3))
    back:SetSize(WIDTH - LEFT + 4, bottom - top + 5)
    back:Show()
end

-- The words for one quest: its title, then what is left to do. The colors are the game's list's.
local function words(quest)
    local title = quest.title
    if SetQuestTitleLevelAndDifficultyColor then -- the level and color as your settings have them
        title = SetQuestTitleLevelAndDifficultyColor(quest.id, title)
    end
    local head = OBJECTIVE_TRACKER_COLOR.Header
    if quest.done then
        return { { TURN_IN .. title, head } }
    end
    local out = { { title, head } }
    for _, objective in ipairs(C_QuestLog.GetQuestObjectives(quest.id) or {}) do
        if not objective.finished then
            out[#out + 1] = { (QUEST_DASH or "- ") .. objective.text, OBJECTIVE_TRACKER_COLOR.Normal }
        end
    end
    return out
end

-- The header the game puts over each part of its list, saying which zone's quests are under it.
local function heading(n)
    local head = headings[n]
    if not head then
        head = CreateFrame("Frame", nil, list)
        head:SetSize(WIDTH, HEADER)
        local art = head:CreateTexture(nil, "BACKGROUND")
        art:SetAtlas("UI-QuestTracker-Secondary-Objective-Header", true)
        art:SetPoint("CENTER")
        head.text = head:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerHeaderFont")
        head.text:SetPoint("LEFT", 7, 0)
        headings[n] = head
    end
    return head
end

-- As many quests as fit in the space the game's list had. The first is shown whatever its length.
local function draw(quests)
    local room = ObjectiveTrackerFrame:GetHeight()
    if not room or room < 100 then
        room = HEIGHT
    end
    local used, down, items, washed = 0, 0, {}, 0
    local here, headed, under = GetRealZoneText(), 0, nil
    for _, quest in ipairs(quests) do
        local zone = quest.over or here
        local top = zone == under and down or down + HEADER + 6 -- the first of a zone has its header over it
        local at, bottom = used, top
        for _, part in ipairs(words(quest)) do
            at = at + 1
            local row, color = line(at), part[2]
            row:SetText(part[1])
            row:SetTextColor(color.r, color.g, color.b)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", list, "TOPLEFT", LEFT, -bottom)
            bottom = bottom + row:GetStringHeight() + SPACE
        end
        if bottom > room and used > 0 then
            break
        end
        if zone ~= under then
            headed, under = headed + 1, zone
            local head = heading(headed)
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -down)
            head.text:SetText(zone)
            head:Show()
        end
        local item = #items < ITEMS and itemOf(quest)
        if item then
            items[#items + 1] = { item = item, middle = (top + bottom - SPACE) / 2 }
        end
        if quest.here then
            washed = washed + 1
            wash(washed, top, bottom - SPACE)
        end
        used, down = at, bottom + GAP
    end
    for i, row in ipairs(lines) do
        row:SetShown(i <= used)
    end
    for i = washed + 1, #washes do
        washes[i]:Hide()
    end
    for i = headed + 1, #headings do
        headings[i]:Hide()
    end
    placeItems(items)
end

-- True once you are some yards from where this last said so.
local function walked(from, yards)
    local y, x, _, world = UnitPosition("player")
    if not x then
        return false
    end
    if from.world == world and (x - from.x) ^ 2 + (y - from.y) ^ 2 < yards * yards then
        return false
    end
    from.x, from.y, from.world = x, y, world
    return true
end

-- The game's list is see-through, except while the screen is being arranged in Edit Mode.
local function look()
    local arranging = EditModeManagerFrame and EditModeManagerFrame:IsShown()
    ObjectiveTrackerFrame:SetAlpha(arranging and 1 or 0)
    list:SetShown(not arranging)
    if arranging then
        dirty = true -- for the items, when it closes
        placeItems({})
        return
    end
    local moved, stepped = walked(walk, WALKED), walked(step, STEPPED)
    if (dirty or stepped) and standing() then
        dirty = true
    end
    if dirty or moved then
        dirty = false
        draw(nearby())
    end
end

list = CreateFrame("Frame", "StandardContextList", UIParent)
list:SetSize(WIDTH, 1)
list:SetPoint("TOPRIGHT", ObjectiveTrackerFrame, "TOPRIGHT", 0, 0) -- where Edit Mode puts the game's

for n = 1, ITEMS do
    buttons[n] = itemButton(n)
end
-- The key has a button of its own, never seen, holding what the first of those holds.
use = makeButton("StandardContextUse")
for _, key in ipairs(KEYS) do
    SetOverrideBindingClick(list, false, key, "StandardContextUse", "LeftButton")
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
    "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE",
    "QUEST_WATCH_UPDATE", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN" }) do
    list:RegisterEvent(event)
end
list:SetScript("OnEvent", function(_, event)
    if event == "BAG_UPDATE_COOLDOWN" then
        for _, button in ipairs(buttons) do
            cooldown(button)
        end
    else
        if event == "QUEST_POI_UPDATE" then -- an area not there before may be now
            for _, shape in pairs(shapes) do
                shape.again = #shape.rim == 0 and shape.tries < TRIES
            end
        end
        dirty = true
    end
end)

C_Timer.NewTicker(1, look)
