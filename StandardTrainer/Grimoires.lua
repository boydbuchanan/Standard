-- Standard: a warlock's grimoires, marked with whether your demon already has what they teach.
--   * At a vendor, on the grimoire's icon: a "!" if it is one to buy, a green tick if the demon knows
--     it, a bag if you have bought it and not used it, a "?" if that demon has not been summoned yet.
--   * The same in words on any grimoire's tooltip.
--   * One you cannot use yet (red at the vendor) gets neither: it is left as the game shows it.
-- The game only says what the demon that is out knows, so each demon's spells are noted while it is
-- out, for each character. Summon each one once.

local Standard = _G.Standard

-- What each demon can learn: one list for each ability, its spell at rank 1, 2 and so on. These and
-- the grimoires below are from the game's data for 1.60.1.71619; a new rank or grimoire is added here.
local DEMONS = {
    Imp = {
        { 3110, 7799, 7800, 7801, 7802, 11762, 11763 }, -- Firebolt
        { 6307, 7804, 7805, 11766, 11767 }, -- Blood Pact
        { 2947, 8316, 8317, 11770, 11771 }, -- Fire Shield
        { 4511 }, -- Phase Shift
    },
    Voidwalker = {
        { 7812, 19438, 19440, 19441, 19442, 19443 }, -- Sacrifice
        { 3716, 7809, 7810, 7811, 11774, 11775 }, -- Torment
        { 17735, 17750, 17751, 17752 }, -- Suffering
        { 17767, 17850, 17851, 17852, 17853, 17854 }, -- Consume Shadows
    },
    Succubus = { -- and the Incubus
        { 6360, 7813, 11784, 11785 }, -- Soothing Kiss
        { 7814, 7815, 7816, 11778, 11779, 11780 }, -- Lash of Pain
        { 6358 }, -- Seduction
        { 7870 }, -- Lesser Invisibility
    },
    Felhunter = {
        { 19478, 19655, 19656, 19660 }, -- Tainted Blood
        { 19244, 19647 }, -- Spell Lock
        { 19480 }, -- Paranoia
        { 19505, 19731, 19734, 19736 }, -- Devour Magic
    },
}
-- Each grimoire, by its item, and the demon's spell it teaches.
local GRIMOIRES = {
    [16302] = 7799, [16316] = 7800, [16317] = 7801, [16318] = 7802, [16319] = 11762, [16320] = 11763,
    [16321] = 6307, [16322] = 7804, [16323] = 7805, [16324] = 11766, [16325] = 11767, [16326] = 2947,
    [16327] = 8316, [16328] = 8317, [16329] = 11770, [16330] = 11771, [16331] = 4511, [16346] = 7809,
    [16347] = 7810, [16348] = 7811, [16349] = 11774, [16350] = 11775, [16351] = 7812, [16352] = 19438,
    [16353] = 19440, [16354] = 19441, [16355] = 19442, [16356] = 19443, [16357] = 17767, [16358] = 17850,
    [16359] = 17851, [16360] = 17852, [16361] = 17853, [16362] = 17854, [16363] = 17735, [16364] = 17750,
    [16365] = 17751, [16366] = 17752, [16368] = 7815, [16371] = 7816, [16372] = 11778, [16373] = 11779,
    [16374] = 11780, [16375] = 6360, [16376] = 7813, [16377] = 11784, [16378] = 11785, [16379] = 6358,
    [16380] = 7870, [16381] = 19731, [16382] = 19734, [16383] = 19736, [16384] = 19478, [16385] = 19655,
    [16386] = 19656, [16387] = 19660, [16388] = 19244, [16389] = 19647, [16390] = 19480,
}
local MARKS = {
    new = "Interface\\GossipFrame\\AvailableQuestIcon",
    known = "Interface\\RaidFrame\\ReadyCheck-Ready",
    bought = "Interface\\Buttons\\Button-Backpack-Up",
    unseen = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local MARK_SIZE = 22

local spots = {} -- by spell: which demon, which ability (its rank 1), and what rank
for demon, abilities in pairs(DEMONS) do
    for _, ranks in ipairs(abilities) do
        for rank, spell in ipairs(ranks) do
            spots[spell] = { demon = demon, ability = ranks[1], rank = rank }
        end
    end
end

local marks = {} -- on the vendor's buttons

-- This character's demons: demons[demon][ability] is the highest rank it was seen with.
local function demons()
    local db = _G.StandardDB
    local who = UnitName("player")
    db.grimoires = db.grimoires or {}
    db.grimoires[who] = db.grimoires[who] or {}
    return db.grimoires[who]
end

-- Notes what the demon that is out knows. Which demon it is shows from the spells themselves, each
-- belonging to one, and every demon comes with one of its own.
local function note()
    local count = C_SpellBook.HasPetSpells()
    if not count then
        return
    end
    local demon, ranks = nil, {}
    for slot = 1, count do
        local info = C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Pet)
        -- A pet's action also carries flags above its spell's number.
        local spell = info and (info.spellID or info.actionID and info.actionID % 0x1000000)
        local at = spell and spots[spell]
        if at then
            demon = at.demon
            ranks[at.ability] = math.max(ranks[at.ability] or 0, at.rank)
        end
    end
    if demon then
        demons()[demon] = ranks
    end
end

-- For a grimoire: the demon it is for, and "known", "bought", "unseen" or "new". Nothing otherwise.
function Standard.Grimoire(item)
    local at = item and spots[GRIMOIRES[item] or false]
    if not at then
        return
    end
    local needed = select(5, C_Item.GetItemInfo(item)) -- the level it asks for, once the game knows
    if needed and UnitLevel("player") < needed then
        return
    end
    local seen = demons()[at.demon]
    if seen and (seen[at.ability] or 0) >= at.rank then
        return at.demon, "known"
    end
    if C_Item.GetItemCount(item) > 0 then
        return at.demon, "bought"
    end
    return at.demon, seen and "new" or "unseen"
end

-- At the vendor -------------------------------------------------------------

local function setMark(button, texture)
    local mark = marks[button]
    if not mark then
        if not texture then
            return
        end
        mark = CreateFrame("Frame", nil, button)
        mark:SetSize(MARK_SIZE, MARK_SIZE)
        mark:SetPoint("TOPRIGHT", button, "TOPRIGHT", 3, 3)
        mark:SetFrameLevel(button:GetFrameLevel() + 2)
        mark.picture = mark:CreateTexture(nil, "OVERLAY")
        mark.picture:SetAllPoints(mark)
        marks[button] = mark
    end
    if texture then
        mark.picture:SetTexture(texture)
    end
    mark:SetShown(texture ~= nil)
end

local function markVendor()
    if not MerchantFrame:IsShown() then
        return
    end
    local goods = MerchantFrame.selectedTab == 1 -- the other tab is buying things back
    for i = 1, MERCHANT_ITEMS_PER_PAGE do
        local button = _G["MerchantItem" .. i .. "ItemButton"]
        if button then
            local index = (MerchantFrame.page - 1) * MERCHANT_ITEMS_PER_PAGE + i
            local item = goods and index <= GetMerchantNumItems() and GetMerchantItemID(index)
            local info = item and C_MerchantFrame.GetItemInfo(index)
            if info and not (info.isPurchasable and info.isUsable) then
                item = nil -- the game shows it red
            end
            local _, state = Standard.Grimoire(item or nil)
            setMark(button, MARKS[state])
        end
    end
end

-- In the tooltip -------------------------------------------------------------

local function tooltipLine(tooltip, data)
    local demon, state = Standard.Grimoire(data and data.id)
    if not demon then
        return
    end
    local name = demon == "Succubus" and "Succubus or Incubus" or demon
    if state == "known" then
        tooltip:AddLine("Your " .. name .. " knows this", 0.2, 1, 0.2)
    elseif state == "bought" then
        tooltip:AddLine("Bought: in your bags, not used yet", 1, 0.82, 0)
    elseif state == "new" then
        tooltip:AddLine("Your " .. name .. " has not learned this", 1, 0.5, 0.25)
    else
        tooltip:AddLine("Summon your " .. name .. " once to check this", 0.6, 0.6, 0.6)
    end
end

-- Set up, for a warlock only -------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, unit)
    if event == "PLAYER_LOGIN" then
        if select(2, UnitClass("player")) ~= "WARLOCK" then
            return
        end
        for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PET_BAR_UPDATE", "UNIT_PET",
            "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP" }) do
            self:RegisterEvent(name)
        end
        hooksecurefunc("MerchantFrame_UpdateMerchantInfo", markVendor)
        hooksecurefunc("MerchantFrame_UpdateBuybackInfo", markVendor)
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, tooltipLine)
        return
    end
    if event == "UNIT_PET" and unit ~= "player" then
        return
    end
    if event ~= "BAG_UPDATE_DELAYED" and event ~= "PLAYER_LEVEL_UP" then
        note()
    end
    markVendor()
end)
