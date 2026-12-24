-- Standard: the anchor addon.
-- Owns the two display choices and the saved settings the other addons read:
--   * Compact / Big: the size of the interface.
--   * Action Pads / Action Bars: the four bars drawn as controllers, or as the game's rows.
--   * All / Active: all four of them, or only the one being held.
-- Large is Big with Active; Small is Compact with All.
--
-- Compact and Big are each your own UI scale times a percentage of their own. The whole interface is
-- scaled as one piece through UIParent, only out of combat, with no animation. Nothing is written
-- to the game's settings, so disabling the addon puts everything back.
--
-- Do not resize, move, show or hide the game's individual frames. Calling SetScale on the action
-- bars tainted Forever's Edit Mode, which then blocked the game from placing its own bars in
-- combat, and they disappeared.
--
-- Because every frame on UIParent inherits this scale, other addons must NOT multiply their own
-- sizes by it. Use the mode to choose a layout instead.
--
-- Other safety rules this file follows:
--   * It adds one global (Standard) plus the saved variable and slash commands the game requires.
--   * Other addons' callbacks run inside pcall, so a bug in one cannot break this one.

local ADDON = ...

local Standard = {}
_G.Standard = Standard

Standard.version = "0.33" -- keep in step with Standard.toc
Standard.commands = {}   -- other files in this addon add "/std <word>" commands here

local MODES = { big = "Big", compact = "Compact" }
local DEFAULT_MODE = "compact"      -- changes nothing, so installing the addon is safe
-- Each mode's size: what it starts at and how far it goes. In tenths, shown as percentages.
local SIZES = {
    compact = { key = "compactSize", default = 1, min = 0.8, max = 1.1 },
    big = { key = "bigSize", default = 1.5, min = 1.1, max = 1.5 },
}
local VIEWS = { all = "All", active = "Active" }
local KINDS = { pads = "Action Pads", bars = "Action Bars" } -- what the four bars are drawn as
local PRESETS = { large = { "big", "active" }, small = { "compact", "all" } }
local CLOSE = 0.0005                -- scales closer than this are the same

local db
local callbacks = {}
local baseScale                     -- the interface scale without us
local appliedScale                  -- what we last set

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

-- The nearest tenth, if the mode allows it.
local function validSize(mode, size)
    local range = SIZES[mode]
    if not size or not range then
        return nil
    end
    size = math.floor(size * 10 + 0.5) / 10
    return size >= range.min and size <= range.max and size or nil
end

local function apply()
    if not db or InCombatLockdown() then
        return -- PLAYER_REGEN_ENABLED applies it
    end
    local current = UIParent:GetScale()
    -- If the scale is not what we left, the game (or the player) changed it: that is the new base.
    if not appliedScale or math.abs(current - appliedScale) > CLOSE then
        baseScale = current
    end
    local target = baseScale * db[SIZES[db.mode].key]
    if math.abs(current - target) > CLOSE then
        UIParent:SetScale(target)
    end
    appliedScale = target
end

-- Public API ---------------------------------------------------------------

function Standard.GetMode()
    return db and db.mode or DEFAULT_MODE
end

function Standard.IsBig()
    return Standard.GetMode() == "big"
end

-- mode: "compact" or "big"; the one in use if not said.
function Standard.GetSize(mode)
    local range = SIZES[mode or Standard.GetMode()]
    return db and db[range.key] or range.default
end

function Standard.GetView()
    return db and db.view or "all"
end

function Standard.GetKind()
    return db and db.kind or "pads"
end

-- Returns true if the mode was accepted. In combat the size changes when combat ends.
function Standard.SetMode(mode)
    if not db or not MODES[mode] then
        return false
    end
    if db.mode ~= mode then
        db.mode = mode
        for i = 1, #callbacks do
            local ok, err = pcall(callbacks[i], mode)
            if not ok then
                geterrorhandler()(err)
            end
        end
    end
    apply()
    return true
end

-- Returns true if that mode allows the size (1 is 100%).
function Standard.SetSize(mode, size)
    size = validSize(mode, tonumber(size))
    if not db or not size then
        return false
    end
    db[SIZES[mode].key] = size
    apply()
    return true
end

function Standard.SetView(view)
    if not db or not VIEWS[view] then
        return false
    end
    db.view = view
    if Standard.ViewChanged then
        Standard.ViewChanged() -- Bars.lua
    end
    return true
end

-- "pads" or "bars". In a fight it follows when the fight ends.
function Standard.SetKind(kind)
    if not db or not KINDS[kind] then
        return false
    end
    db.kind = kind
    if Standard.ViewChanged then
        Standard.ViewChanged()
    end
    return true
end

-- "large" or "small": size and view together.
function Standard.SetPreset(name)
    local preset = PRESETS[name]
    if not preset then
        return false
    end
    Standard.SetMode(preset[1])
    return Standard.SetView(preset[2])
end

-- fn(mode) is called whenever Big / Compact changes. That can happen during combat, so it must not
-- do anything that is blocked in combat without checking InCombatLockdown().
function Standard.Register(fn)
    if type(fn) == "function" then
        callbacks[#callbacks + 1] = fn
    end
end

-- Slash command -------------------------------------------------------------

SLASH_STANDARD1 = "/std"
SLASH_STANDARD2 = "/standard"
SlashCmdList["STANDARD"] = function(msg)
    if not db then
        return
    end
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(%S*)")
    local changed = false
    if Standard.commands[cmd] then
        Standard.commands[cmd](arg)
        return
    end
    if MODES[cmd] then
        changed = Standard.SetMode(cmd)
    elseif VIEWS[cmd] then
        Standard.SetView(cmd)
    elseif KINDS[cmd] then -- "bars" is taken by Bars.lua, which also turns our changes on and off
        Standard.SetKind(cmd)
    elseif PRESETS[cmd] then
        changed = Standard.SetPreset(cmd)
    elseif cmd == "size" then -- a percentage, for the mode in use
        changed = Standard.SetSize(db.mode, (tonumber((arg:gsub("%%", ""))) or 0) / 100)
    end
    local range = SIZES[db.mode]
    say(MODES[db.mode] .. " at " .. math.floor(db[range.key] * 100 + 0.5) .. "%, " .. KINDS[db.kind] .. ", "
        .. VIEWS[db.view] .. "   (/std large | small | big | compact | pads | bars | all | active | size "
        .. range.min * 100 .. " to " .. range.max * 100 .. " | layout | keys | actions)")
    if changed and InCombatLockdown() then
        say("The size will change after combat.")
    end
end

-- Load and events ----------------------------------------------------------

local function load()
    StandardDB = StandardDB or {}
    db = StandardDB
    if not MODES[db.mode] then
        db.mode = DEFAULT_MODE
    end
    if not VIEWS[db.view] then
        db.view = "all"
    end
    if not KINDS[db.kind] then
        db.kind = "pads"
    end
    -- Sizes saved before each mode had its own start again from the new defaults.
    local old = db.sizes ~= 2
    db.sizes = 2
    for mode, range in pairs(SIZES) do
        db[range.key] = not old and validSize(mode, tonumber(db[range.key])) or range.default
    end
    -- Settings left over from the versions that resized other things.
    for _, key in ipairs({ "scaling", "barScale", "barCombat", "combatGrow", "combatMode", "barReport" }) do
        db[key] = nil
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("UI_SCALE_CHANGED")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name == ADDON then
            self:UnregisterEvent("ADDON_LOADED")
            load()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        apply()
    else
        -- Wait a frame so the game has finished setting its own scale.
        C_Timer.After(0, apply)
    end
end)
