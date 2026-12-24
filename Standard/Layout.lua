-- Standard: the screen layout everyone gets.
-- Arranged by hand in Edit Mode, then tidied: player and target level, the class bars in one spot, the
-- gryphons in the corners, and the four bars where their clusters go (see Clusters.lua). Only the saved
-- Edit Mode layout is written; the game does all the moving.

local Standard = _G.Standard

local NAME = "Standard"
local VERSION = 2 -- raise this when the layout changes, and it is given out again

-- system, index (nil where there is only one), point, the point it hangs from, x, y
-- to: what it hangs from (the screen if nothing). default: left where the game puts it. set: settings.
local LAYOUT = {
    { 0, 1, "BOTTOM", "BOTTOM", 0, 194, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [6] = 0, [8] = 1, [9] = 1 } },
    { 0, 2, "BOTTOM", "BOTTOM", -300, 104, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 3, "BOTTOM", "BOTTOM", 300, 104, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 4, "BOTTOM", "BOTTOM", 0, 64, set = { [0] = 0, [1] = 2, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 5, "RIGHT", "RIGHT", -5, -77, default = true, set = { [0] = 1, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 6, "TOP", "CENTER", 0, 0, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 7, "TOP", "CENTER", 0, -50, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 8, "TOP", "CENTER", 0, -100, default = true, set = { [0] = 0, [1] = 1, [2] = 12, [3] = 5, [4] = 2, [5] = 0, [9] = 1 } },
    { 0, 11, "BOTTOM", "BOTTOM", 0, 336, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 0, 12, "BOTTOM", "BOTTOM", 0, 336, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2, [9] = 0 } },
    { 0, 13, "BOTTOM", "BOTTOM", 0, 336, set = { [0] = 0, [1] = 1, [3] = 5, [4] = 2 } },
    { 1, nil, "TOPRIGHT", "BOTTOMRIGHT", -24, 11, to = "PlayerFrame", set = { [0] = 0, [1] = 1, [2] = 1 } },
    { 2, nil, "TOPRIGHT", "TOPRIGHT", 0, 0, default = true, set = { [0] = 0, [1] = 0, [2] = 5, [3] = 5 } },
    { 3, 1, "TOPLEFT", "TOPLEFT", 128, -174, set = { [1] = 1, [16] = 0 } },
    { 3, 2, "TOPRIGHT", "TOPRIGHT", -258, -174, set = { [2] = 0, [16] = 0 } },
    { 3, 3, "TOPRIGHT", "TOPRIGHT", -308, -106, set = { [2] = 0, [3] = 0, [16] = 0 } },
    { 3, 4, "TOPLEFT", "TOPLEFT", 0, -184, set = { [4] = 0, [5] = 0, [6] = 0, [10] = 26, [11] = 8, [12] = 0, [14] = 1, [16] = 0, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 5, "TOPLEFT", "TOPRIGHT", 0, -5, to = "CompactRaidFrameManager", default = true, set = { [9] = 0, [10] = 26, [11] = 8, [12] = 0, [13] = 0, [14] = 0, [15] = 5, [16] = 0, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 6, "RIGHT", "RIGHT", 0, 0, default = true, set = { [3] = 0, [7] = 1, [16] = 0 } },
    { 3, 7, "RIGHT", "RIGHT", 0, 0, default = true, set = { [10] = 26, [11] = 8, [12] = 0, [17] = 1, [18] = 0, [19] = 5, [20] = 1, [21] = 5, [22] = 5 } },
    { 3, 8, "TOPLEFT", "BOTTOMLEFT", 20, -30, to = "PlayerFrame", set = { [16] = 0 } },
    { 4, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 5, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 6, 1, "TOPLEFT", "TOPLEFT", 0, 0, set = { [0] = 0, [1] = 0, [2] = 1, [3] = 8, [5] = 5, [6] = 5 } },
    { 6, 2, "TOPRIGHT", "TOPRIGHT", -276, 0, set = { [0] = 0, [1] = 0, [2] = 0, [4] = 8, [5] = 5, [6] = 5, [10] = 1 } },
    { 6, 3, "TOP", "TOP", 0, -25, default = true, set = { [0] = 0, [1] = 0, [2] = 1, [3] = 11, [5] = 5, [6] = 5, [8] = 0, [9] = 1 } },
    { 7, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 8, nil, "BOTTOMLEFT", "BOTTOMLEFT", 32, 150, set = { [0] = 4, [1] = 33, [2] = 1, [3] = 20 } },
    { 9, nil, "BOTTOM", "BOTTOM", 0, -4, default = true },
    { 10, nil, "TOPLEFT", "TOPLEFT", 16, -116, default = true },
    { 11, nil, "TOP", "TOP", 0, 0 },
    { 12, nil, "TOPRIGHT", "TOPRIGHT", -110, -275, default = true, set = { [0] = 40, [1] = 0, [2] = 0 } },
    { 13, nil, "LEFT", "LEFT", 154, -38, set = { [0] = 0, [1] = 0, [2] = 6 } },
    { 14, nil, "BOTTOMLEFT", "BOTTOMRIGHT", 7, -4, to = "MicroMenuContainer", default = true, set = { [0] = 0, [1] = 0, [2] = 5 } },
    { 15, 1, "BOTTOM", "BOTTOM", 0, 8, set = { [3] = 10 } },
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
    { 25, nil, "BOTTOM", "BOTTOM", 0, 336 },
    { 26, 1, "BOTTOMLEFT", "BOTTOMLEFT", 0, 0, set = { [0] = 0 } },
    { 26, 2, "BOTTOMRIGHT", "BOTTOMRIGHT", 0, 0, set = { [0] = 0 } },
    { 27, nil, "CENTER", "CENTER", -68, -68, to = "Minimap", default = true, set = { [0] = 10 } },
    { 28, nil, "CENTER", "CENTER", 0, 0, default = true, set = { [0] = 5 } },
    { 29, 1, "BOTTOM", "BOTTOM", -108, 372, set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
    { 29, 2, "BOTTOM", "BOTTOM", 108, 372, set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
    { 29, 3, "BOTTOM", "BOTTOM", 0, 390, set = { [0] = 5, [1] = 50, [2] = 1, [3] = 0, [4] = 0, [5] = 1, [6] = 1 } },
}
Standard.LAYOUT, Standard.LAYOUT_VERSION = LAYOUT, VERSION

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

local function write(layout)
    local ours = {}
    for _, row in ipairs(LAYOUT) do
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

-- Puts this character on the layout: a saved one called Standard, made if there is none. A layout of
-- your own under another name is left alone, unless asked for (force). True if it was done.
function Standard.UseLayout(force)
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
    local builtIn = active.layoutType == Enum.EditModeLayoutType.Preset
    if not (force or builtIn or active.layoutName == NAME) then
        return false
    end
    local index, accounts = nil, 0
    for i = presets + 1, #layouts do
        if layouts[i].layoutType == Enum.EditModeLayoutType.Account then
            accounts = accounts + 1
        end
        if layouts[i].layoutName == NAME and index ~= info.activeLayout then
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
        copy.layoutName, copy.layoutType = NAME, Enum.EditModeLayoutType.Account
        index = presets + accounts + 1
        table.insert(layouts, index, copy)
    end
    write(layouts[index])
    info.layouts, info.activeLayout = layouts, index
    C_EditMode.SaveLayouts(info)
    if made then
        C_EditMode.OnLayoutAdded(index, true, false)
    else
        C_EditMode.SetActiveLayout(index)
    end
    say("Screen layout set. Type /reload once if it has not all moved.")
    return true
end
