-- Standard: the anchor addon.
-- Owns the display choices and the saved settings the other addons read:
--   * Size: how big the interface is.
--   * Action Pads / Action Bars: the four bars drawn as controllers, or as the game's rows.
--   * All / Active: all four of them, or only the one being held.
--
-- The size is your own UI scale times a percentage. The whole interface is scaled as one piece
-- through UIParent, only out of combat, with no animation. Nothing is written to the game's
-- settings, so disabling the addon puts everything back.
--
-- Do not resize, move, show or hide the game's individual frames. Calling SetScale on the action
-- bars tainted Forever's Edit Mode, which then blocked the game from placing its own bars in
-- combat, and they disappeared.
--
-- Because every frame on UIParent inherits this scale, other addons must NOT multiply their own
-- sizes by it.
--
-- Other safety rules this file follows:
--   * It adds one global (Standard) plus the saved variable and slash commands the game requires.
--   * Other addons' callbacks run inside pcall, so a bug in one cannot break this one.

local ADDON = ...

local Standard = {}
_G.Standard = Standard

Standard.version = "0.47" -- keep in step with Standard.toc
Standard.commands = {}   -- other files in this addon add "/std <word>" commands here

local SIZE = { default = 1, min = 0.8, max = 1.5 } -- in tenths, shown as percentages
local VIEWS = { all = "All", active = "Active" }
local KINDS = { pads = "Action Pads", bars = "Action Bars" } -- what the four bars are drawn as
local CLOSE = 0.0005                -- scales closer than this are the same

local db
local baseScale                     -- the interface scale without us
local appliedScale                  -- what we last set

local function say(text)
    print("|cff33ccffStandard|r " .. text)
end

-- The nearest tenth, if it is within range.
local function validSize(size)
    if not size then
        return nil
    end
    size = math.floor(size * 10 + 0.5) / 10
    return size >= SIZE.min and size <= SIZE.max and size or nil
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
    local target = baseScale * db.size
    if math.abs(current - target) > CLOSE then
        UIParent:SetScale(target)
    end
    appliedScale = target
end

-- Public API ---------------------------------------------------------------

function Standard.GetSize()
    return db and db.size or SIZE.default
end

function Standard.GetView()
    return db and db.view or "all"
end

function Standard.GetKind()
    return db and db.kind or "pads"
end

-- Returns true if the size is allowed (1 is 100%). In combat it changes when combat ends.
function Standard.SetSize(size)
    size = validSize(tonumber(size))
    if not db or not size then
        return false
    end
    db.size = size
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
    if VIEWS[cmd] then
        Standard.SetView(cmd)
    elseif KINDS[cmd] then -- "bars" is taken by Bars.lua, which also turns our changes on and off
        Standard.SetKind(cmd)
    elseif cmd == "size" then -- a percentage
        changed = Standard.SetSize((tonumber((arg:gsub("%%", ""))) or 0) / 100)
    end
    say(math.floor(db.size * 100 + 0.5) .. "%, " .. KINDS[db.kind] .. ", " .. VIEWS[db.view]
        .. "   (/std size " .. SIZE.min * 100 .. " to " .. SIZE.max * 100
        .. " | pads | bars | all | active | layout | keys | actions | move)")
    if changed and InCombatLockdown() then
        say("The size will change after combat.")
    end
end

-- Load and events ----------------------------------------------------------

local function load()
    StandardDB = StandardDB or {}
    db = StandardDB
    -- There were two sizes, Compact and Big: the one in use carries over.
    if not db.size then
        db.size = db.mode == "big" and db.bigSize or db.compactSize
    end
    db.size = validSize(tonumber(db.size)) or SIZE.default
    db.mode, db.compactSize, db.bigSize, db.sizes = nil, nil, nil, nil
    if not VIEWS[db.view] then
        db.view = "all"
    end
    if not KINDS[db.kind] then
        db.kind = "pads"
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
