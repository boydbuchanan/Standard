-- Standard: the anchor addon.
-- Owns the Big / Compact interface size and the saved settings the other addons read.
--
-- Compact is your own UI scale, unchanged. Big is that times a size factor. The whole interface is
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

Standard.version = "0.26" -- keep in step with Standard.toc
Standard.commands = {}   -- other files in this addon add "/std <word>" commands here

local MODES = { big = "Big", compact = "Compact" }
local DEFAULT_MODE = "compact"      -- changes nothing, so installing the addon is safe
local DEFAULT_BIG_SIZE = 1.25
local MIN_SIZE, MAX_SIZE = 0.8, 1.5
local CLOSE = 0.0005                -- scales closer than this are the same

local db
local callbacks = {}
local baseScale                     -- the interface scale without us
local appliedScale                  -- what we last set

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

local function validSize(size)
    return size ~= nil and size >= MIN_SIZE and size <= MAX_SIZE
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
    local target = baseScale
    if db.mode == "big" then
        target = baseScale * db.bigSize
    end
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

function Standard.GetBigSize()
    return db and db.bigSize or DEFAULT_BIG_SIZE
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

function Standard.SetBigSize(size)
    size = tonumber(size)
    if not db or not validSize(size) then
        return false
    end
    db.bigSize = size
    apply()
    return true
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
    elseif cmd == "size" then
        changed = Standard.SetBigSize(arg)
    end
    say("Mode: " .. MODES[db.mode] .. ", Big size: " .. db.bigSize
        .. "   (/std big | compact | size " .. MIN_SIZE .. " to " .. MAX_SIZE .. " | keys | bars | actions)")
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
    if not validSize(tonumber(db.bigSize)) then
        db.bigSize = DEFAULT_BIG_SIZE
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
