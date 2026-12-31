-- Standard: the screen layouts everyone gets: Action Pads, Action Bars, Flat, and Flat in Active.
-- Arranged by hand in Edit Mode, then tidied: things a hair off centre or level are put there, the
-- class bars share one spot, and you (at the top, buffs under you) and your target are level and the
-- same size in all of them. Only the saved Edit Mode layouts are written; the game does all the moving.

local Standard = _G.Standard

-- What each is called in Edit Mode. Each has its own, so what you move in one stays put.
local NAMES = { bars = "Standard Bars", flat = "Standard", active = "Standard Active", pads = "Standard Pads" }
-- Raise a layout's number when it changes, and it is written again; the others are left as they are.
local VERSIONS = { bars = 8, flat = 8, active = 8, pads = 10 }

-- system, index (nil where there is only one), point, the point it hangs from, x, y
-- to: what it hangs from (the screen if nothing). default: left where the game puts it. set: settings.
local COMMON = { -- the same in all of them, unless one says otherwise below
    { 0, 5, "RIGHT", "RIGHT", -5, -77, default = true, set = { [0] = 1, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 6, "TOP", "CENTER", 0, 0, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 7, "TOP", "CENTER", 0, -50, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 8, "TOP", "CENTER", 0, -100, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 1, nil, "LEFT", "LEFT", 126.2, 97.3, set = { [0] = 0, [1] = 0, [2] = 1 } }, -- cast bar
    { 2, nil, "TOPRIGHT", "TOPRIGHT", 0, 0, default = true, set = { [0] = 0, [1] = 0, [2] = 5, [3] = 5 } },
    { 3, 1, "TOPLEFT", "TOPLEFT", 99.7, 17.6, set = { [1] = 0, [16] = 2 } }, -- you, at the top
    { 3, 2, "TOP", "TOP", 220.4, 17.6, set = { [2] = 0, [16] = 2 } }, -- the target, level with you
    { 3, 3, "TOP", "TOP", 43.5, 11, set = { [2] = 0, [3] = 0, [16] = 0 } },
    { 3, 4, "TOPLEFT", "TOPLEFT", 0, -184, set = { [4] = 0, [5] = 0, [6] = 0, [10] = 26, [11] = 8, [12] = 0, [14] = 1, [16] = 0, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 5, "TOPLEFT", "TOPRIGHT", 0, -5, to = "CompactRaidFrameManager", default = true, set = { [9] = 0, [10] = 26, [11] = 8, [12] = 0, [13] = 0, [14] = 0, [15] = 5, [16] = 0, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 6, "RIGHT", "RIGHT", 0, 0, default = true, set = { [3] = 0, [7] = 1, [16] = 0 } },
    { 3, 7, "RIGHT", "RIGHT", 0, 0, default = true, set = { [10] = 26, [11] = 8, [12] = 0, [17] = 1, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 8, "BOTTOMLEFT", "BOTTOMRIGHT", 0, -6, to = "PetActionBar", set = { [16] = 0 } }, -- beside its bar
    { 4, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 5, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 6, 1, "TOPLEFT", "TOPLEFT", 141.5, -72.1, set = { [0] = 0, [1] = 0, [2] = 1, [3] = 8, [5] = 5, [6] = 5 } }, -- buffs, under you
    { 6, 2, "TOP", "TOP", 183.2, -144.2, set = { [0] = 0, [1] = 0, [2] = 0, [4] = 8, [5] = 5, [6] = 5, [10] = 1 } },
    { 6, 3, "TOP", "TOP", 0, -25, default = true, set = { [0] = 0, [1] = 0, [2] = 1, [3] = 11, [5] = 5, [6] = 5, [8] = 0, [9] = 1 } },
    { 7, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 8, nil, "BOTTOMLEFT", "BOTTOMLEFT", 34, 153.8, set = { [0] = 5, [1] = 0, [2] = 3, [3] = 0 } },
    { 9, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 10, nil, "TOPLEFT", "TOPLEFT", 16, -116, default = true },
    { 11, nil, "CENTER", "CENTER", 175.8, 89.2 }, -- tooltips
    { 12, nil, "TOPRIGHT", "TOPRIGHT", -110, -275, default = true, set = { [0] = 40, [1] = 0, [2] = 0 } },
    { 13, nil, "LEFT", "LEFT", 154, -38, set = { [0] = 0, [1] = 0, [2] = 6 } },
    { 14, nil, "BOTTOMLEFT", "BOTTOMRIGHT", 7, -4, to = "MicroMenuContainer", default = true, set = { [0] = 0, [1] = 0, [2] = 5 } },
    { 15, 2, "BOTTOM", "BOTTOM", 0, 17, default = true, set = { [3] = 10 } },
    { 16, nil, "RIGHT", "RIGHT", 0, 0, default = true, set = { [0] = 5 } },
    { 17, nil, "TOP", "TOP", 0, -100, default = true, set = { [0] = 0 } },
    { 18, nil, "RIGHT", "RIGHT", 0, 0, default = true, set = { [0] = 10 } },
    { 19, nil, "BOTTOM", "BOTTOM", 0, 0, default = true, set = { [0] = 0 } },
    { 20, 1, "BOTTOM", "BOTTOM", 0, 310, default = true, set = { [0] = 0, [1] = 12, [2] = 1, [3] = 5, [4] = 2, [5] = 1, [6] = 0, [8] = 1, [9] = 1, [10] = 1 } },
    { 20, 2, "BOTTOM", "BOTTOM", 0, 240, default = true, set = { [0] = 0, [1] = 7, [2] = 1, [3] = 5, [4] = 2, [5] = 1, [6] = 0, [8] = 1, [9] = 1, [10] = 1 } },
    { 20, 3, "BOTTOM", "BOTTOM", 0, 370, default = true, set = { [0] = 0, [1] = 1, [2] = 1, [3] = 5, [4] = 5, [5] = 1, [6] = 0, [8] = 1, [9] = 1, [10] = 1 } },
    { 20, 4, "BOTTOM", "BOTTOM", 420, 430, default = true, set = { [0] = 1, [1] = 1, [2] = 0, [3] = 5, [4] = 5, [5] = 1, [6] = 0, [7] = 0, [8] = 1, [9] = 1, [10] = 1, [11] = 1 } },
    { 21, nil, "BOTTOM", "BOTTOM", -410, 380, default = true, set = { [0] = 0, [2] = 0, [3] = 0, [4] = 5, [5] = 5, [6] = 0, [7] = 1, [8] = 0, [9] = 3, [10] = 0, [11] = 0, [12] = 5, [13] = 0, [14] = 0 } },
    { 22, 1, "BOTTOMRIGHT", "BOTTOM", -457, 336, default = true, set = { [0] = 1, [1] = 1, [2] = 0, [3] = 5, [4] = 5, [5] = 0, [6] = 50, [7] = 1, [8] = 2, [9] = 1, [10] = 0, [11] = 0, [12] = 50, [13] = 2 } },
    { 22, 2, "TOP", "TOP", 0, -40, default = true, set = { [3] = 5, [4] = 5, [6] = 50, [7] = 0, [8] = 2 } },
    { 22, 3, "TOP", "TOP", 0, -90, default = true, set = { [3] = 5, [4] = 5, [6] = 50, [7] = 0, [8] = 2 } },
    { 22, 4, "TOP", "TOP", 0, -130, default = true, set = { [3] = 5, [4] = 5, [6] = 50, [7] = 0, [8] = 2 } },
    { 23, nil, "TOP", "TOP", 0, 0, set = { [0] = 3, [1] = 2, [2] = 2, [3] = 0, [4] = 20, [5] = 0, [6] = 50, [8] = 0, [9] = 1, [10] = 0, [11] = 5, [12] = 0 } },
    { 24, nil, "TOP", "TOP", 0, -182, default = true },
    { 26, 1, "BOTTOMLEFT", "BOTTOMLEFT", 0, 0, set = { [0] = 0 } },
    { 26, 2, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0, set = { [0] = 0 } },
    { 27, nil, "CENTER", "CENTER", -68, -68, to = "Minimap", default = true, set = { [0] = 10 } },
    { 28, nil, "CENTER", "CENTER", 0, 0, default = true, set = { [0] = 5 } },
}
local XP = "MainStatusTrackingBarContainer"
local ASIDE = 240 -- Action Bars: how far bars 1 and 2 are left of the middle, and 4 and 3 right of it
Standard.BARS_ASIDE = ASIDE -- Clusters.lua puts the held one between them
local KINDS = {
    -- The rows as arranged by hand: the XP bar in the middle, bars 2 and 3 on its two ends and bars
    -- 1 and 4 hanging under them.
    flat = {
        { 0, 1, "TOPLEFT", "BOTTOMLEFT", 0, -4, to = XP, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [6] = 0, [8] = 0, [9] = 1 } },
        { 0, 2, "BOTTOMLEFT", "TOPLEFT", 0, 4, to = XP, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 3, "BOTTOMRIGHT", "TOPRIGHT", 0, 4, to = XP, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 4, "TOPRIGHT", "BOTTOMRIGHT", 0, -4, to = XP, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 11, "BOTTOM", "BOTTOM", 0, 121, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
        { 0, 12, "BOTTOM", "BOTTOM", 0, 121, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2, [9] = 0 } },
        { 0, 13, "BOTTOM", "BOTTOM", 0, 121, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
        { 25, nil, "BOTTOM", "BOTTOM", 0, 121 },
        { 15, 1, "BOTTOM", "BOTTOM", 0, 50, set = { [3] = 10 } },
        { 29, 1, "TOP", "TOP", -831.5, -282, set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 29, 2, "TOPLEFT", "BOTTOMLEFT", 0, -4, to = "SwingTimerMainHandFrame", set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 29, 3, "TOPRIGHT", "BOTTOMRIGHT", 0, -4, to = "SwingTimerOffHandFrame", set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 3, 8, "BOTTOM", "BOTTOM", -262, 116, set = { [16] = 0 } }, -- the pet frame
        { 14, nil, "BOTTOMRIGHT", "TOPRIGHT", 0.3, 3.7, to = "MultiBarBottomRight", set = { [0] = 0, [1] = 0, [2] = 2 } }, -- bag bar
    },
    -- Each bar is the middle of its pad (Clusters.lua draws them).
    pads = {
        { 0, 1, "BOTTOM", "BOTTOM", 0, 256, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [6] = 0, [8] = 1, [9] = 1 } },
        { 0, 2, "BOTTOM", "BOTTOM", -335, 104, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 3, "BOTTOM", "BOTTOM", 335, 104, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 4, "BOTTOM", "BOTTOM", 0, 104, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
        { 0, 11, "BOTTOM", "BOTTOM", 0, 30, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
        { 0, 12, "BOTTOM", "BOTTOM", 0, 30, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2, [9] = 0 } },
        { 0, 13, "BOTTOM", "BOTTOM", 0, 30, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
        { 15, 1, "BOTTOM", "BOTTOM", 0, 8, set = { [3] = 10 } },
        { 25, nil, "BOTTOM", "BOTTOM", 0, 30 },
        { 29, 1, "BOTTOMRIGHT", "TOPRIGHT", 0, 4, to = "SwingTimerOffHandFrame", set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 29, 2, "TOPLEFT", "TOPLEFT", 149.3, -308.4, set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 29, 3, "TOPLEFT", "BOTTOMLEFT", 0, -4, to = "SwingTimerOffHandFrame", set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
        { 3, 4, "TOPLEFT", "TOPLEFT", 25.3, -151.7, set = { [4] = 0, [5] = 0, [6] = 0, [10] = 26, [11] = 8, [12] = 0, [14] = 1, [16] = 0, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
        { 13, nil, "BOTTOMLEFT", "BOTTOMLEFT", 125.1, 31.4, set = { [0] = 0, [1] = 0, [2] = 6 } },
        { 3, 8, "RIGHT", "RIGHT", -1264.7, -552.3, set = { [16] = 0 } },
        { 8, nil, "BOTTOMLEFT", "BOTTOMLEFT", 32, 150, set = { [0] = 5, [1] = 0, [2] = 3, [3] = 0 } },
        { 14, nil, "RIGHT", "RIGHT", -628.4, -551, set = { [0] = 0, [1] = 0, [2] = 2 } },
    },
}
-- Action Bars, where they differ from the Pads. Each bar is the middle of its two lines of buttons
-- (Clusters.lua). Bars 1 and 4 are at the bottom, the class bars over them, then bars 2 and 3.
local TWO_LINES = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 }
KINDS.bars = {
    { 0, 1, "BOTTOM", "BOTTOM", -ASIDE, 30, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [6] = 0, [8] = 1, [9] = 1 } },
    { 0, 2, "BOTTOM", "BOTTOM", -ASIDE, 180, set = TWO_LINES },
    { 0, 3, "BOTTOM", "BOTTOM", ASIDE, 180, set = TWO_LINES },
    { 0, 4, "BOTTOM", "BOTTOM", ASIDE, 30, set = TWO_LINES },
    { 0, 11, "BOTTOM", "BOTTOM", 0, 128, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 0, 12, "BOTTOM", "BOTTOM", 0, 128, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2, [9] = 0 } },
    { 0, 13, "BOTTOM", "BOTTOM", 0, 128, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 25, nil, "BOTTOM", "BOTTOM", 0, 128 },
    { 3, 8, "BOTTOM", "BOTTOM", -262, 128, set = { [16] = 0 } }, -- the pet frame, left of its bar
    { 8, nil, "BOTTOMLEFT", "BOTTOMLEFT", 32, 290, set = { [0] = 5, [1] = 0, [2] = 2, [3] = 0 } }, -- chat
}
-- Flat in Active, where it differs: one row, drawn on bar 1, over the XP bar at the very
-- bottom. The other bars are up the middle, out of the way, where Edit Mode can still get at them.
local BAR = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } -- one row
local SWING = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 }
local ACTIVE = {
    { 0, 1, "BOTTOM", "BOTTOM", 0, 22, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [6] = 0, [8] = 0, [9] = 1 } },
    { 0, 2, "BOTTOM", "BOTTOM", 0, 200, set = BAR },
    { 0, 3, "BOTTOM", "BOTTOM", 0, 247, set = BAR },
    { 0, 4, "BOTTOM", "BOTTOM", 0, 294, set = BAR },
    { 0, 11, "BOTTOM", "BOTTOM", 0, 71, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 0, 12, "BOTTOM", "BOTTOM", 0, 71, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2, [9] = 0 } },
    { 0, 13, "BOTTOM", "BOTTOM", 0, 71, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 25, nil, "BOTTOM", "BOTTOM", 0, 71 },
    { 15, 1, "BOTTOM", "BOTTOM", 0, 0, set = { [3] = 10 } },
    { 29, 1, "BOTTOMRIGHT", "TOPRIGHT", 0, 4, to = "SwingTimerRangedFrame", set = SWING },
    { 29, 2, "TOPLEFT", "BOTTOMLEFT", 0, -4, to = "SwingTimerRangedFrame", set = SWING },
    { 29, 3, "TOPLEFT", "TOPLEFT", 124, -308.6, set = SWING },
    { 3, 8, "BOTTOMRIGHT", "TOPRIGHT", 4, -2, to = "MainActionBar", set = { [16] = 0 } },
    { 8, nil, "BOTTOMLEFT", "BOTTOMLEFT", 33.4, 125.9, set = { [0] = 4, [1] = 33, [2] = 1, [3] = 20 } },
    { 14, nil, "BOTTOMRIGHT", "TOPRIGHT", 0.2, 3.8, to = "MainStatusTrackingBarContainer", set = { [0] = 0, [1] = 0, [2] = 3 } },
    { 13, nil, "BOTTOMRIGHT", "TOPRIGHT", 0, 4, to = XP, set = { [0] = 0, [1] = 0, [2] = 6 } },
}

-- The rows of each list, a later one taking the place of an earlier one for the same thing.
local function merge(...)
    local rows, at = {}, {}
    for _, list in ipairs({ ... }) do
        for _, row in ipairs(list) do
            local key = row[1] .. ":" .. (row[2] or "")
            at[key] = at[key] or #rows + 1
            rows[at[key]] = row
        end
    end
    return rows
end
local LAYOUTS = {
    bars = merge(COMMON, KINDS.pads, KINDS.bars),
    flat = merge(COMMON, KINDS.flat),
    active = merge(COMMON, KINDS.flat, ACTIVE),
    pads = merge(COMMON, KINDS.pads),
}
Standard.LAYOUTS, Standard.LAYOUT_NAMES, Standard.LAYOUT_VERSIONS = LAYOUTS, NAMES, VERSIONS

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

local function write(layout, rows)
    local ours = {}
    for _, row in ipairs(rows) do
        ours[row[1] .. ":" .. (row[2] or "")] = row
    end
    for _, entry in ipairs(layout.systems) do
        local row = ours[entry.system .. ":" .. (entry.systemIndex or "")]
        if row then
            entry.anchorInfo = { point = row[3], relativePoint = row[4], offsetX = row[5], offsetY = row[6],
                relativeTo = row.to or "UIParent" }
            entry.isInDefaultPosition = row.default or false
            for setting, value in pairs(row.set or {}) do
                local found
                for _, old in ipairs(entry.settings) do
                    if old.setting == setting then
                        old.value, found = value, true
                    end
                end
                if not found then
                    entry.settings[#entry.settings + 1] = { setting = setting, value = value }
                end
            end
        end
    end
end

-- Puts this character on the layout for "pads", "bars", "flat" or "active": the saved one of that name, made if there
-- is none. It is written the first time (for each version of it) and after that only chosen, so what you move
-- stays. A layout of your own under another name is left alone. reset: asked for by name, so ours is
-- chosen whatever is in use, and written again. True if it is in use.
function Standard.UseLayout(kind, reset)
    local name = NAMES[kind]
    local info = C_EditMode.GetLayouts()
    local layouts = EditModePresetLayoutManager:GetCopyOfPresetLayouts()
    local presets = #layouts
    for _, saved in ipairs(info.layouts) do
        layouts[#layouts + 1] = saved
    end
    local active = layouts[info.activeLayout]
    if not active then
        return false
    end
    local ours = false
    for _, own in pairs(NAMES) do
        ours = ours or active.layoutName == own
    end
    if not (reset or ours or active.layoutType == Enum.EditModeLayoutType.Preset) then
        say("Your own screen layout is kept. /std layout changes to ours.")
        return false
    end
    local index, accounts = nil, 0
    for i = presets + 1, #layouts do
        if layouts[i].layoutType == Enum.EditModeLayoutType.Account then
            accounts = accounts + 1
        end
        if layouts[i].layoutName == name and index ~= info.activeLayout then
            index = i -- the one in use, if it is one of them
        end
    end
    local made = index == nil
    if made then
        if accounts >= 5 then
            say("No room for another layout: delete one in Edit Mode, then /std layout.")
            return false
        end
        local copy = CopyTable(active) -- so the one in use stays as it was
        copy.layoutName, copy.layoutType = name, Enum.EditModeLayoutType.Account
        index = presets + accounts + 1
        table.insert(layouts, index, copy)
    end
    StandardDB.written = StandardDB.written or {}
    local fresh = made or reset or StandardDB.written[name] ~= VERSIONS[kind]
    if not fresh and index == info.activeLayout then
        return true -- there already
    end
    info.activeLayout = index
    if fresh then
        StandardDB.written[name] = VERSIONS[kind]
        write(layouts[index], LAYOUTS[kind])
        info.layouts = layouts
        C_EditMode.SaveLayouts(info)
    end
    if made then
        C_EditMode.OnLayoutAdded(index, true, false)
    else
        C_EditMode.SetActiveLayout(index)
    end
    say("Screen layout set. Type /reload once if it has not all moved.")
    return true
end
