"""StandardContext: the list of what is near, the quest items, and the nameplate marks.

Run from the project folder:  python tools/test_context.py
"""
import sys
from pathlib import Path

from lupa import lua51

ROOT = Path(__file__).resolve().parent.parent

STUBS = r'''
Enum = { UIMapType = { Zone = 3 },
    TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17, QuestPlayer = 18 } }
Standard = { PadIcon = function(n) return "pad" .. n end,
    GRID = { side = 30, top = 50, pitchX = 76, pitchY = 76 },
    AddTab = function(about) addedTab = about end,
    GridSquare = function(b, size) b.icon, b.name, b.size = b:CreateTexture(), b:CreateFontString(), size end,
    GridPlace = function(b, _, column, line) b.column, b.line = column, line end,
    Glow = function() return { Show = function() end, Hide = function() end } end,
    Hint = function() end }
C_Spell = { GetSpellTexture = function(id) return "spell" .. id end,
    GetSpellName = function(id) return "Spell " .. id end }
GameTooltip = setmetatable({}, { __index = function() return function() end end })
frames, tickers, named = {}, {}, {}
combat = false
local function widget()
    local w = { shown = true }
    function w:SetText(v) self.text = v end
    function w:SetTexture(v) self.texture = v end
    function w:SetShown(v) self.shown = v end
    function w:Show() self.shown = true end
    function w:Hide() self.shown = false end
    function w:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
    return setmetatable(w, { __index = function() return function() end end })
end
rows, washes = {}, {}
asks, clock, tick = 0, 0, 0 -- spots asked about; the clock tracing is timed by, and how fast it runs
function debugprofilestop() clock = clock + tick return clock end
function CreateColor() return {} end
function CreateFrame(kind, name, parent, template)
    local f = { kind = kind, name = name, template = template, events = {}, scripts = {}, attributes = {},
                shown = true, parent = parent }
    local secure = template == "SecureActionButtonTemplate"
    local function allowed() assert(not (secure and combat), "a protected button was changed in a fight") end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(n, fn) self.scripts[n] = fn end
    function f:SetAttribute(k, v) allowed() self.attributes[k] = v end
    function f:Show() allowed() self.shown = true end
    function f:Hide() allowed() self.shown = false end
    function f:SetShown(v) allowed() self.shown = v end
    function f:SetPoint(_, to, _, x, y)
        allowed()
        -- A frame a secure button hangs from would be locked in a fight as well.
        assert(not secure or to == UIParent or type(to) ~= "table", "anchored to one of our frames")
        self.x, self.y = x, y
    end
    function f:ClearAllPoints() allowed() end
    function f:SetSize() end
    function f:SetFrameStrata() end
    function f:RegisterForClicks() end
    function f:GetLeft() return 700 end
    function f:GetTop() return 900 end
    function f:SetAllPoints() end
    function f:CreateTexture(_, layer)
        local texture = widget()
        if name == "StandardContextList" then
            function texture:SetSize(_, h) self.height = h end
            washes[#washes + 1] = texture
        end
        return texture
    end
    function f:CreateFontString(_, _, font)
        local t = widget()
        function t:GetStringHeight() return 14 end
        function t:SetPoint(_, to, _, x, y) self.x, self.y, self.to = x, y, to end
        f.strings = f.strings or {}
        f.strings[#f.strings + 1] = t
        if font == "ObjectiveTrackerLineFont" then rows[#rows + 1] = t end
        if font == "ObjectiveTrackerHeaderFont" then
            zoneTitle = zoneTitle or t
            titles[#titles + 1] = { text = t, frame = f }
        end
        return t
    end
    if kind == "QuestPOIFrame" then -- answers for the quests that have areas: { x1, x2 [, y1, y2] }
        assert(not noProbe, "no such frame")
        function f:SetAlpha() end
        function f:EnableMouse() end
        function f:SetMapID(map) self.map = map end
        function f:DrawNone() self.quest = nil end
        function f:DrawBlob(id) self.quest = id end
        function f:UpdateMouseOverTooltip(x, y)
            asks = asks + 1
            for _, q in ipairs(quests) do
                if q.id == self.quest and q.map == self.map then
                    for _, a in ipairs(q.areas or {}) do
                        if x >= a[1] and x <= a[2] and y >= (a[3] or 0.45) and y <= (a[4] or 0.55) then
                            return q.id
                        end
                    end
                end
            end
        end
    end
    frames[#frames + 1] = f
    if name then named[name] = f end
    return f
end
UIParent = {}
function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] then f.scripts.OnEvent(f, event, ...) end
    end
end
function frame()
    for _, f in ipairs(frames) do
        if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.02) end
    end
end
keys = {}
function SetOverrideBindingClick(_, _, key, name) keys[key] = name end

titles = {}   -- the headers
quests = {}   -- in the log, in order: { id, zone, map, x, y, away, far, done, objectives, item }
asked = 0
local function quest(id) for _, q in ipairs(quests) do if q.id == id then return q end end end
local function entries()
    local list, zone = {}, nil
    for _, q in ipairs(quests) do
        if q.zone ~= zone then zone = q.zone list[#list + 1] = { isHeader = true, title = zone } end
        list[#list + 1] = { questID = q.id, title = "Quest " .. q.id, level = 10 }
    end
    return list
end
-- No way to track or untrack here: the addon must not.
C_QuestLog = {
    GetNumQuestLogEntries = function() return #entries() end,
    GetInfo = function(i) return entries()[i] end,
    GetLogIndexForQuestID = function(id)
        for i, e in ipairs(entries()) do if e.questID == id then return i end end
    end,
    GetQuestsOnMap = function(map)
        asked = asked + 1
        local out = {}
        for _, q in ipairs(quests) do
            if q.map == map then
                out[#out + 1] = { questID = q.id, x = q.x, y = q.y or 0.5, isMapIndicatorQuest = q.away }
            end
        end
        return out
    end,
    -- The game's own measure, squared: only where a test gives one.
    GetDistanceSqToQuest = function(id)
        local far = quest(id).far
        if far then return far * far, true end
    end,
    IsComplete = function(id) return quest(id).done or false end,
    GetQuestObjectives = function(id) return quest(id).objectives end,
    UnitIsRelatedToActiveQuest = function(unit) return unit == "nameplate1" or unit == "nameplate2" or unit == also end,
}
function GetQuestLogSpecialItemInfo(index)
    local e = entries()[index]
    local q = e and e.questID and quest(e.questID)
    if q and q.item then
        return "|Hitem:" .. q.item .. ":0|h[x]|h", "tex" .. q.item, q.charges, q.keeps
    end
end
function GetQuestLogSpecialItemCooldown() return 0, 0, 1 end
function CooldownFrame_Set() end
playerMap, px = 10, 0.5
neighbors = {}
C_Map = {
    GetBestMapForUnit = function() return playerMap end,
    GetMapInfo = function(map)
        if map == 11 then return { mapType = 5, parentMapID = 10 } end -- a cave
        return { mapType = 3, parentMapID = 0 }
    end,
    -- Which zone is at a spot: the neighbors' parts of a map are bands of it, { zone, name, x1, x2 }.
    GetMapInfoAtPosition = function(map, x)
        for _, part in ipairs(neighbors) do
            if x >= part[3] and x <= part[4] then
                return { mapID = part[1], name = part[2], mapType = 3, parentMapID = 0 }
            end
        end
        return { mapID = map, mapType = 3, parentMapID = 0 }
    end,
    GetPlayerMapPosition = function() if not instance then return { GetXY = function() return px, 0.5 end } end end,
    GetMapWorldSize = function() return 1000, 1000 end,
}
instance = false
function IsInInstance() return instance end
zoneName = "The Barrens"
function GetRealZoneText() return zoneName end
function GetInstanceInfo() return zoneName end
function SetQuestTitleLevelAndDifficultyColor(_, title) return "[10] " .. title end
OBJECTIVE_TRACKER_COLOR = { Header = { r = 1, g = 1, b = 0 }, Normal = { r = 1, g = 1, b = 1 } }
QUEST_DASH = "- "
function UnitPosition() if not instance then return 0, px * 1000, 0, 0 end end
function InCombatLockdown() return combat end
tall = 600
ObjectiveTrackerFrame = { alpha = 1, SetAlpha = function(self, a) self.alpha = a end,
    GetHeight = function() return tall end }
EditModeManagerFrame = { shown = false, IsShown = function(self) return self.shown end }
C_Timer = { NewTicker = function(every, fn) tickers[#tickers + 1] = { every = every, fn = fn } end }
C_CVar = { SetCVar = function(name, value) cvar = name .. "=" .. value end }
function UnitCanAttack(_, unit) return unit ~= "nameplate2" and unit ~= friendly end
plates = { nameplate1 = {}, nameplate2 = {}, nameplate3 = {} }
C_NamePlate = { GetNamePlateForUnit = function(unit) return plates[unit] end }
away = {}   -- yards to each unit
tips = {}   -- what the game's tooltip says of each
local RANGE = { [8149] = 5, [9618] = 10, [4559] = 15, [10645] = 20, [13289] = 25, [835] = 30, [18904] = 35, [4945] = 40,
    [221316] = 45 }
function UnitClass() return "Class", class or "SHAMAN" end
loaded = 0
C_Item = {
    RequestLoadItemDataByID = function() loaded = loaded + 1 end,
    IsItemInRange = function(item, unit)
        if RANGE[item] and away[unit] then return away[unit] <= RANGE[item] end
    end,
}
C_TooltipInfo = { GetUnit = function(unit) return tips[unit] and { lines = tips[unit] } end }
function UnitName() return "Me" end
'''

failed = 0


def check(name, ok):
    global failed
    print("pass " if ok else "FAIL ", name)
    failed += 0 if ok else 1


def load(setup):
    lua = lua51.LuaRuntime()
    lua.execute(STUBS)
    lua.execute(setup)
    for name in ("Context.lua", "Nameplates.lua"):
        lua.execute((ROOT / "StandardContext" / name).read_text(encoding="utf-8"))
    lua.execute('fire("PLAYER_LOGIN") fire("PLAYER_ENTERING_WORLD")')
    return lua


def seconds(lua, n):
    lua.execute("for _ = 1, %d do for _, t in ipairs(tickers) do "
                "for _ = 1, t.every < 1 and 3 or 1 do t.fn() end end frame() end" % n)


def shown(lua):
    # The lines on screen, the turn-in picture as a "?".
    return lua.eval('''(function()
        local out = {}
        for _, row in ipairs(rows) do
            if row.shown then out[#out + 1] = (row.text:gsub("|T.-|t ", "? ")) end
        end
        return table.concat(out, "; ")
    end)()''')


def items(lua):
    # The item buttons on screen, as "item@height", and what the key holds.
    return lua.eval('''(function()
        local out = {}
        for n = 1, 5 do
            local b = named["StandardContextItem" .. n]
            if b.shown then out[#out + 1] = b.attributes.item .. "@" .. b.y end
        end
        return table.concat(out, " ") .. " key=" .. tostring(named.StandardContextUse.attributes.item)
    end)()''')


BARRENS = '''
quests = {
    { id = 1, zone = "The Barrens", map = 10, x = 0.9, objectives = { { text = "0/1 Cats Eye Emerald" } } },
    { id = 2, zone = "The Barrens", map = 10, x = 0.6,
      objectives = { { text = "8/8 Talon", finished = true }, { text = "0/6 Seeker" } } },
    { id = 3, zone = "Stonetalon Mountains", map = 20, x = 0.5 },
    { id = 4, zone = "Stonetalon Mountains", map = 10, x = 0.5, away = true },
    { id = 5, zone = "Stonetalon Mountains", map = 10, x = 0.55, done = true,
      objectives = { { text = "1/1 Letter", finished = true } } },
}
'''

lua = load(BARRENS)
seconds(lua, 2)
check("only this region's quests, closest first; finished ones are one line, at the bottom",
      shown(lua) == "[10] Quest 2; - 0/6 Seeker; [10] Quest 1; - 0/1 Cats Eye Emerald; ? [10] Quest 5")
check("headed by where you are", lua.eval("zoneTitle.text") == "The Barrens")
check("the game's list is see-through", lua.eval("ObjectiveTrackerFrame.alpha") == 0)
asked = lua.globals().asked
seconds(lua, 30)
check("standing still, nothing is worked out again", lua.globals().asked == asked)
lua.execute("px = 0.9")
seconds(lua, 1)
check("walk, and the closest is on top", shown(lua).startswith("[10] Quest 1;"))
lua.execute('quests[1].done = true fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("a quest that is finished drops to the bottom",
      shown(lua) == "[10] Quest 2; - 0/6 Seeker; ? [10] Quest 1; ? [10] Quest 5")
lua.execute('quests[1].done = false quests[1].far = 900 quests[2].far = 30 fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("the game's own distance counts where it has one", shown(lua).startswith("[10] Quest 2;"))
lua.execute('quests[#quests + 1] = { id = 6, zone = "The Barrens", objectives = {} } fire("QUEST_ACCEPTED")')
seconds(lua, 1)
check("a quest of this zone with no place at all is listed, after those with one",
      shown(lua).index("Quest 6") > shown(lua).index("Quest 1") and shown(lua).index("Quest 6") < shown(lua).index("?"))

lua.execute("EditModeManagerFrame.shown = true")
seconds(lua, 1)
check("in Edit Mode the game's list is back, to be moved", lua.eval("ObjectiveTrackerFrame.alpha") == 1)
lua.execute("EditModeManagerFrame.shown = false")

# Away from the Barrens the game still knows how far those quests are, so they are not listed.
lua.execute('quests[4].far, quests[5].far = 2000, 2000')
lua.execute('playerMap, zoneName = 20, "Stonetalon Mountains" fire("ZONE_CHANGED_NEW_AREA")')
seconds(lua, 1)
check("the next region lists its own", shown(lua) == "[10] Quest 3")
lua.execute('playerMap, zoneName, px = 11, "The Barrens", 0.5 fire("ZONE_CHANGED_NEW_AREA")')
seconds(lua, 1)
check("in a cave the zone's quests still show", shown(lua).startswith("[10] Quest 2;"))

lua = load(BARRENS + "ObjectiveTrackerFrame.GetHeight = function() return 200 end "
           "for i = 6, 20 do quests[#quests + 1] = { id = i, zone = 'The Barrens', map = 10, x = 0.99 } end")
seconds(lua, 1)
check("no more than fits where the game's list was, finished ones gone first",
      3 <= shown(lua).count("Quest") < 8 and "?" not in shown(lua))

def order(lua):
    return [int(part.split()[-1]) for part in shown(lua).split("; ") if "Quest" in part]


# A zone's map takes in some of its neighbors: what is over there is listed under their names.
def headings(lua):
    return lua.eval("""(function()
        local out = {}
        for _, t in ipairs(titles) do
            if t.frame.shown then out[#out + 1] = t.text.text .. "@" .. -t.frame.y end
        end
        return table.concat(out, ", ")
    end)()""")


OVER = BARRENS + 'neighbors = { { 14, "Durotar", 0.8, 1 }, { 15, "Mulgore", 0, 0.2 } } ' \
    'quests[#quests + 1] = { id = 6, zone = "Durotar", map = 10, x = 0.15 } ' \
    'quests[#quests + 1] = { id = 7, zone = "Durotar", map = 10, x = 0.95, done = true } '
lua = load(OVER)
seconds(lua, 3)
check("this zone's first, then each neighbor's, the closest of those first, each finished last",
      shown(lua) == "[10] Quest 2; - 0/6 Seeker; ? [10] Quest 5; [10] Quest 6; "
                    "[10] Quest 1; - 0/1 Cats Eye Emerald; ? [10] Quest 7")
check("each under its zone's name",
      [h.split("@")[0] for h in headings(lua).split(", ")] == ["The Barrens", "Mulgore", "Durotar"])
check("a header over the first of each, none over another", headings(lua).startswith("The Barrens@0, "))
lua.execute("quests[1].areas = { { 0.6, 0.9 } } fire('QUEST_POI_UPDATE')")
lua.execute("quests[1].objectives = { { text = '1/1 A', finished = true }, { text = '0/1 B' } } fire('QUEST_LOG_UPDATE')")
seconds(lua, 3)
check("an area that reaches into this zone puts the quest under it",
      shown(lua).index("Quest 1") < shown(lua).index("Quest 6"))
lua = load(OVER + "quests[1].areas = { { 0.85, 0.99 } }")
seconds(lua, 3)
check("one wholly over there stays under the neighbor",
      "Durotar" in headings(lua) and order(lua)[:2] == [2, 5])
lua.execute('quests = { quests[1] } fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("nothing here, only the neighbor is named", headings(lua) == "Durotar@0")
lua.execute('quests = {} fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("nothing at all, no header", headings(lua) == "" and shown(lua) == "")

# Quest items.
ITEMS = BARRENS + "quests[1].item = 111 quests[2].item = 222 quests[5].item = 555 "
lua = load(ITEMS)
seconds(lua, 1)
check("each quest with an item has it beside it, and the key holds the closest one's",
      items(lua) == "item:222@853 item:111@811 key=item:222")
check("on the left trigger and right stick click, and on Shift+G",
      lua.eval('keys["SHIFT-PADRSTICK"]') == "StandardContextUse" and lua.eval('keys["SHIFT-G"]') == "StandardContextUse")
lua.execute('quests[5].keeps = true fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("a finished quest keeps its item only where the game says so", "item:555" in items(lua))
lua.execute('combat = true px = 0.9 fire("QUEST_LOG_UPDATE") fire("BAG_UPDATE_COOLDOWN")')
seconds(lua, 1)
check("in a fight the order holds and the buttons are left alone, each still by its quest",
      shown(lua).startswith("[10] Quest 2;") and items(lua).endswith("key=item:222"))
lua.execute('combat = false fire("PLAYER_REGEN_ENABLED")')
seconds(lua, 1)
check("and after it they catch up", items(lua).endswith("key=item:111"))
lua.execute('for _, q in ipairs(quests) do q.item = nil end fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("with no item, the key does nothing", items(lua) == " key=nil")

# Areas. The player is at 0.5 on a map 1000 yards across, and the quests' areas are bands of it.
def washed(lua):
    return lua.eval("""(function()
        local n = 0
        for _, w in ipairs(washes) do if w.shown then n = n + 1 end end
        return n
    end)()""")


lua = load(BARRENS + "quests[1].areas = { { 0.4, 0.56 } } quests[2].areas = { { 0.53, 0.7 } }")
seconds(lua, 3)
check("the quest whose area you are in is on top, however far its spot", order(lua)[0] == 1)
check("and washed in blue", washed(lua) == 1)
check("its wash lies behind its words", lua.eval("washes[1].y") == -29 and lua.eval("washes[1].height") == 35)
lua.execute("px = 0.545")
seconds(lua, 2)
check("in two areas at once, the one entered first stays first", order(lua)[:2] == [1, 2] and washed(lua) == 2)
lua.execute("px = 0.65")
seconds(lua, 2)
check("out of the first, the other is on top", order(lua)[0] == 2 and washed(lua) == 1)
lua.execute("px = 0.3")
seconds(lua, 2)
check("out of both, nothing is washed", washed(lua) == 0)

lua = load(BARRENS + "quests[1].areas = { { 0.55, 0.95 } }")
seconds(lua, 3)
check("outside, the nearest edge of an area counts, not the spot in the middle of it", order(lua)[0] == 1)

lua = load(BARRENS + "quests[1].areas = { { 0.85, 0.95 }, { 0.43, 0.45 } }")
seconds(lua, 3)
check("of several areas, the nearest counts", order(lua)[0] == 1)
lua.execute('quests[1].objectives = { { text = "1/1 A", finished = true }, { text = "0/1 B" } } '
            'quests[1].areas = { { 0.85, 0.95 } } fire("QUEST_LOG_UPDATE")')
seconds(lua, 3)
check("an objective finished, the areas are found again", order(lua)[0] == 2)

asked_before = lua.globals().asks
lua.execute('fire("QUEST_LOG_UPDATE")')
seconds(lua, 3)
check("nothing new, no shape is found twice", lua.globals().asks - asked_before < 20)

lua = load(BARRENS + "quests[1].areas = { { 0.55, 0.95 } } tick = 0.5")
seconds(lua, 2)
check("the shapes are found over many frames, the spots ordering the list meanwhile",
      order(lua)[0] == 2 and lua.globals().asks < 3000)
lua.execute("for _ = 1, 400 do frame() end")
seconds(lua, 2)
check("and then the list follows", order(lua)[0] == 1)

lua = load(BARRENS + "quests[1].areas = { { 0.55, 0.95 } }")
lua.execute("combat = true")
seconds(lua, 3)
check("no shape is looked for in a fight", lua.globals().asks < 20)
lua.execute('combat = false fire("PLAYER_REGEN_ENABLED")')
seconds(lua, 3)
check("but after it", order(lua)[0] == 1)

lua = load(BARRENS + "noProbe = true quests[1].areas = { { 0.4, 0.6 } }")
seconds(lua, 3)
check("if the game will not answer about areas, the spots still order the list",
      order(lua) == [2, 1, 5])

lua = load(BARRENS + "quests[1].item = 111 ")
seconds(lua, 2)
check("the key's picture shows both buttons",
      lua.eval("named.StandardContextItem1.key.text") == "|A:pad13:18:18|a+|A:pad16:18:18|a")

# Dungeons: no position, so the log's order.
lua = load('quests = { { id = 8, zone = "The Deadmines" }, { id = 9, zone = "The Barrens" }, '
           '{ id = 10, zone = "The Deadmines", done = true }, { id = 11, zone = "The Deadmines" } } '
           'instance, playerMap, zoneName = true, 30, "Deadmines"')
seconds(lua, 1)
check("in a dungeon, the dungeon's quests, finished last",
      shown(lua) == "[10] Quest 8; [10] Quest 11; ? [10] Quest 10")
lua = load('quests = { { id = 8, zone = "Sunken Temple" } } '
           'instance, playerMap, zoneName = true, 30, "The Temple of Atal\'Hakkar"')
seconds(lua, 1)
check("also where the log calls the dungeon something else", shown(lua) == "[10] Quest 8")

# Nameplates.
lua = load(BARRENS)
check("enemy nameplates are turned on, once", lua.globals().cvar == "nameplateShowEnemies=1"
      and lua.eval("StandardContextDB.plates") is True)


def marks(lua):
    # Each plate we show something on: its count, whether the mark is on it, and what is said of distance
    # (pictures by their file name, colored numbers with the color).
    return lua.eval("""(function()
        local n = {}
        for _, name in ipairs({ "nameplate1", "nameplate2", "nameplate3" }) do
            for _, f in ipairs(frames) do
                if f.parent == plates[name] and f.shown then
                    local words = f.strings[2].text:gsub("|T([^:]+):18:18|t", function(path)
                        return "<" .. path:match("[^\\\\]+$") .. ">"
                    end):gsub("|cff(%x%x%x%x%x%x)(.-)|r", "%2/%1")
                    n[#n + 1] = name .. " " .. f.strings[1].text .. (f.icon.shown and " !" or "") .. " [" .. words .. "]"
                end
            end
        end
        return table.concat(n, ", ")
    end)()""")


check("the range items are asked for", lua.globals().loaded >= 8)
lua.execute("""
    tips.nameplate1 = {
        { type = 0, leftText = "Harpy" },
        { type = 17, leftText = "Harpy Hunting" },
        { type = 18, leftText = "Friend" }, { type = 8, leftText = "- 7/8 Harpy Talon" },
        { type = 18, leftText = "Me" }, { type = 8, leftText = "- 8/8 Harpy slain" },
        { type = 8, leftText = "- 3/8 Harpy Talon" },
    }
    away.nameplate1, away.nameplate2, away.nameplate3 = 23, 23, 33
    tips.nameplate3 = { { type = 8, leftText = "- 1/5 Boar" } }
""")
lua.execute('for i = 1, 3 do fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end')
RANGED = "<spell403> 25/ffd100"
OTHER = ", nameplate3  [35/ff3030]"  # an enemy no quest needs: the distance alone
check("an enemy a quest needs: your own unfinished count by the mark, and the distance apart",
      marks(lua).startswith("nameplate1 3/8 ! [%s]" % RANGED))
check("every other enemy is told the distance of, with no mark or count, and a friend nothing",
      marks(lua) == "nameplate1 3/8 ! [%s]%s" % (RANGED, OTHER))
lua.execute('also = "nameplate3" fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("a quest taken that needs it, it is marked too", marks(lua).endswith("nameplate3 1/5 ! [35/ff3030]"))
lua.execute('also = nil fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("and no longer needed, only the distance stays", marks(lua).endswith(OTHER))
lua.execute('friendly = "nameplate3" fire("UNIT_FACTION", "nameplate3")')
seconds(lua, 1)
check("one that stops being an enemy loses it", "nameplate3" not in marks(lua))
lua.execute('friendly = nil fire("UNIT_FACTION", "nameplate3")')
seconds(lua, 1)
check("and has it again as an enemy", marks(lua).endswith(OTHER))


def at(yards):
    lua.execute("away.nameplate1 = %s" % yards)
    seconds(lua, 1)
    first = marks(lua).split(", ")[0]  # the first plate's
    return first.split("[")[1].rstrip("]") if first.startswith("nameplate1") else ""


check("in melee, the melee picture alone", at(3) == "<Ability_MeleeDamage>")
check("when the game will not say, nothing", at("nil") == "")


# Every class's row, at the distances: picture and yards, white close in, yellow ranged, orange farthest.
def seen(class_name, distances):
    global lua
    keep, lua = lua, load(BARRENS + "class = '%s'" % class_name)
    lua.execute('fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
    said = " | ".join(at(d) for d in distances)
    lua = keep
    return said.replace("range-", "").replace("/ffffff", " white").replace("/ffd100", " yellow") \
        .replace("/ff8000", " orange").replace("/ff3030", " red")


FAR = [8, 12, 18, 23, 29, 33, 38, 44]
check("a warrior: charge, then a throw, neither up close", seen("WARRIOR", FAR) ==
      "10 red | <spell100> 15 white | <spell100> 20 white | <spell100> 25 white | <spell2764> 30 yellow | 35 red | 40 red"
      " | 45 red")
check("a rogue: a throw, not up close", seen("ROGUE", FAR) ==
      "10 red | <spell2764> 15 yellow | <spell2764> 20 yellow | <spell2764> 25 yellow | <spell2764> 30 yellow | 35 red | 40 red"
      " | 45 red")
check("a paladin: judgement close in", seen("PALADIN", FAR) ==
      "<spell20271> 10 white | 15 red | 20 red | 25 red | 30 red | 35 red | 40 red | 45 red")
check("a hunter: shooting past 10, then a snipe to 45", seen("HUNTER", FAR + [50]) ==
      "10 red | <spell75> 15 yellow | <spell75> 20 yellow | <spell75> 25 yellow | <spell75> 30 yellow | <spell75> 35 yellow"
      " | <Ability_Hunter_SniperShot> 40 orange | <Ability_Hunter_SniperShot> 45 orange | 45+ red")
check("a mage: instant, bolt, nuke", seen("MAGE", FAR) ==
      "<spell2136> 10 white | <spell2136> 15 white | <spell2136> 20 white | <spell133> 25 yellow"
      " | <spell133> 30 yellow | <spell11366> 35 orange | 40 red | 45 red")
for caster, instant, bolt in (("SHAMAN", 8042, 403), ("WARLOCK", 980, 686), ("PRIEST", 589, 585),
                              ("DRUID", 8921, 5176)):
    check("a %s: instant, then a bolt or wand" % caster.lower(), seen(caster, FAR) ==
          ("<spell{0}> 10 white | <spell{0}> 15 white | <spell{0}> 20 white | <spell{1}> 25 yellow"
           " | <spell{1}> 30 yellow | 35 red | 40 red | 45 red").format(instant, bolt))
check("every drawn picture offered is there", all(
    (ROOT / "StandardContext" / "Media" / ("range-%s.tga" % n)).exists()
    for n in "charge throw judgement instant bolt shoot nuke snipe".split()))

# The Context tab: every range, and the pictures to pick from.
keep, lua = lua, load(BARRENS + "class = 'HUNTER'")
lua.execute('fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
lua.execute("""
    local before = #frames
    sheet = CreateFrame("Frame")
    function sheet:GetParent() return {} end
    addedTab.build(sheet)
    ranges, pictures = {}, {}
    for i = before + 2, #frames do
        local b = frames[i]
        if b.choice then pictures[#pictures + 1] = b else ranges[#ranges + 1] = b end
    end
    function press(b) b.scripts.OnEnter(b) b.scripts.OnClick(b) b.scripts.OnLeave(b) end
    function pick(title)
        for _, b in ipairs(pictures) do if b.choice.title == title then press(b) return end end
        error(title)
    end
    function marked(list)
        local out = {}
        for i, b in ipairs(list) do if b.mark.shown then out[#out + 1] = i end end
        return table.concat(out, ",")
    end
    function on(n)
        local t = ranges[n].icon.texture -- the stand-in answers with a function where none is set
        return type(t) == "string" and t:match("[^\\\\]+$") or "-"
    end
""")
check("the tab is Standard's to show", lua.eval("addedTab.title") == "Context")


def pictured():
    return [lua.eval("on(%d)" % n) for n in range(1, int(lua.eval("#ranges")) + 1)]


check("every range has a square, with the same picture as often as it reaches",
      pictured() == ["Ability_MeleeDamage", "-"] + ["spell75"] * 5 + ["Ability_Hunter_SniperShot"] * 2)
check("the first is picked, its picture marked",
      lua.eval("marked(ranges)") == "1" and lua.eval("marked(pictures)") == "2")
check("all the pictures, and none, three lines of them", lua.eval("#pictures") == 27)
lua.execute('press(ranges[4]) pick("Spell 2764")')
check("another picture on one range is shown and kept",
      lua.eval("on(4)") == "spell2764" and lua.eval("StandardContextDB.pictures[20]") == "spell2764"
      and lua.eval("marked(ranges)") == "4")
check("on that range's nameplates alone", at(18) == "<spell2764> 20/ffd100" and at(23) == "<spell75> 25/ffd100")
lua.execute('pick("Drawn: shoot")')
check("one of ours too", at(18) == "<range-shoot> 20/ffd100")
lua.execute('pick("Spell 75")')
check("back to the one it came with, nothing is kept", lua.eval("StandardContextDB.pictures[20]") is None
      and at(18) == "<spell75> 20/ffd100")
lua.execute('pick("No picture")')
check("a range can have no picture, the yards alone",
      lua.eval("on(4)") == "-" and at(18) == "20/ffd100" and lua.eval("marked(pictures)") == "1")
lua.execute('press(ranges[2])')
check("one with none shows that", lua.eval("marked(pictures)") == "1")
lua.execute('pick("Spell 75")')
check("and can be given one", at(8) == "<spell75> 10/ff3030")
lua = keep
lua.execute("away.nameplate1 = 23")

# A class that reaches little still has every range.
keep, lua = lua, load(BARRENS + "class = 'PALADIN'")
lua.execute("""
    local before = #frames
    sheet = CreateFrame("Frame")
    function sheet:GetParent() return {} end
    addedTab.build(sheet)
    squares = 0
    for i = before + 2, #frames do if not frames[i].choice then squares = squares + 1 end end
""")
check("a paladin's window has all nine ranges", lua.eval("squares") == 9)
lua = keep
lua.execute("away.nameplate1 = 23")

lua.execute('away.nameplate1 = 23 tips.nameplate1[7].leftText = "- 4/8 Harpy Talon" fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("the count follows the log", marks(lua) == "nameplate1 4/8 ! [%s]%s" % (RANGED, OTHER))
lua.execute('tips.nameplate1 = { { type = 8, leftText = "Nests burned (40%)" } } fire("QUEST_LOG_UPDATE")')
seconds(lua, 1)
check("a count kept as a percentage", marks(lua) == "nameplate1 40%% ! [%s]%s" % (RANGED, OTHER))
lua.execute('fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")')
check("it all goes with the nameplate", marks(lua) == OTHER[2:])
print()
print("all passed" if not failed else "%d FAILED" % failed)
sys.exit(1 if failed else 0)
