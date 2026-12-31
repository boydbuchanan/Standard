-- Standard Trainer: a new rank of a spell takes the old one's place on your action bars.
--   * The game leaves the old rank there, for anything that costs mana.
--   * Only the buttons holding what was your highest rank until now change. A lower rank you put on a
--     button yourself stays.
--   * Out of combat only, as the game allows. "Update bars now" in the spellbook brings every spell on
--     the bars to its highest rank, lower ones you chose among them.
--   * A spell new to you comes up in the window that puts it on a button, once you are out of the fight
--     and away from the trainer. B leaves it off the bars.

local Standard = _G.Standard

local SLOTS = 180 -- every place the game has for an action

local function say(text)
    Standard.Squares.say(text)
    UIErrorsFrame:AddMessage(text, 0.3, 1, 0.3) -- chat is small on a TV
end

-- The highest rank of each spell learned, by the spell's name. Those inside the game's pop-outs
-- (aspects and such) are not listed by themselves, so each pop-out is looked into.
local function highest()
    local list = {}
    local bank = Enum.SpellBookSpellBank.Player
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local spell = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            if spell and spell.itemType == Enum.SpellBookItemType.Flyout then
                local _, _, inside = GetFlyoutInfo(spell.actionID)
                for i = 1, inside or 0 do -- the ranks in order, so the last known is the highest
                    local id, _, learnt = GetFlyoutSlotInfo(spell.actionID, i)
                    local name = learnt and C_Spell.GetSpellName(id)
                    if name then
                        list[name] = id
                    end
                end
            elseif spell and spell.itemType == Enum.SpellBookItemType.Spell and not spell.isPassive
                and spell.spellID and not C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
                list[spell.name] = spell.spellID
            end
        end
    end
    return list
end

local function put(spell, slot)
    C_Spell.PickupSpell(spell)
    if not GetCursorInfo() then
        return false
    end
    PlaceAction(slot) -- the old rank comes off onto the cursor
    ClearCursor()
    return true
end

-- Every slot with a spell that wanted(spell) gives another for. Returns the names of those changed.
local function swap(wanted)
    local changed, seen = {}, {}
    for slot = 1, SLOTS do
        local kind, spell = GetActionInfo(slot)
        local better = kind == "spell" and wanted(spell)
        if better and put(better, slot) then
            local name = C_Spell.GetSpellName(better)
            if not seen[name] then
                seen[name] = true
                changed[#changed + 1] = name
            end
        end
    end
    return changed
end

-- What this character's highest ranks were when last seen.
local function known()
    local db = _G.StandardDB
    local who = UnitName("player")
    db.ranks = db.ranks or {}
    db.ranks[who] = db.ranks[who] or {}
    return db.ranks[who]
end

-- New spells still to be shown in the window that puts one on a button, and the one in it now.
local waiting, offered = {}, nil

local function offer()
    local trainer = _G.ClassTrainerFrame
    if offered or not waiting[1] or InCombatLockdown() or GetCursorInfo() or Standard.Squares.binding()
        or (trainer and trainer:IsShown()) then
        return
    end
    offered = table.remove(waiting, 1)
    Standard.Bind({ title = "New spell", heading = "New spell", spell = offered })
    if not Standard.Squares.binding() then
        offered = nil -- it could not be opened
    end
end

local function update()
    if not _G.StandardDB or InCombatLockdown() or GetCursorInfo() then
        return -- tried again after the fight, or the next time the spells change
    end
    local before, now = known(), highest()
    if not next(now) then
        return -- the spellbook is not filled in yet
    end
    -- The first look for a character only notes what there is.
    local who, db = UnitName("player"), _G.StandardDB
    db.offers = db.offers or {}
    local first = not db.offers[who]
    db.offers[who] = true
    local newer = {} -- by the old rank, the one that takes its place
    for name, spell in pairs(now) do
        if before[name] and before[name] ~= spell then
            newer[before[name]] = spell
        elseif not (before[name] or first) and Standard.BarsOn() then
            waiting[#waiting + 1] = spell
        end
        before[name] = spell
    end
    if next(newer) and Standard.AutoRanks() then
        for _, name in ipairs(swap(function(spell) return newer[spell] end)) do
            say("The new rank of " .. name .. " is on your bars.")
        end
    end
end

function Standard.AutoRanks()
    return _G.StandardDB.autoRanks ~= false
end

function Standard.SetAutoRanks(on)
    _G.StandardDB.autoRanks = on
end

function Standard.UpgradeBars()
    if InCombatLockdown() or GetCursorInfo() then
        say("Leave combat, and empty your hand, first.")
        return
    end
    local best = highest()
    local changed = swap(function(spell)
        local name = C_Spell.GetSpellName(spell)
        local top = name and best[name]
        -- Only between ranks: two spells of one name without ranks are left alone.
        local rank = C_Spell.GetSpellSubtext(spell)
        return top ~= spell and rank and rank:match("%d") and top or nil
    end)
    if changed[1] then
        say("Now the highest rank on your bars: " .. table.concat(changed, ", ") .. ".")
    else
        say("Your bars already have the highest ranks.")
    end
end

function Standard.BinderClosed()
    if offered and InCombatLockdown() then
        table.insert(waiting, 1, offered) -- a fight closed it: again after
    end
    offered = nil
    update() -- what was learned while something was in hand
    offer()
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("SPELLS_CHANGED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("TRAINER_CLOSED")
frame:SetScript("OnEvent", function(_, event)
    if event == "TRAINER_CLOSED" then
        C_Timer.After(0, offer) -- once its window has gone
        return
    end
    update()
    offer()
end)
