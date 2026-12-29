-- Tabs of our own on the game's auction window, after its own three.
--
-- They are not put among the game's tabs: adding one that way taints the bags, and using an item from
-- them can then be refused. How to do it instead is LibAHTab's (github.com/TheMouseNest/LibAHTab, MIT
-- license, Copyright (c) 2022 plusmouse): a tab beside theirs that empties the window of what the game's
-- tabs show and lays our own panel over it.
local _, ns = ...
local Standard = _G.Standard

local ours = {} -- our tabs in order, each { tab, panel }

local function away()
    for _, one in ipairs(ours) do
        one.panel:Hide()
        PanelTemplates_DeselectTab(one.tab)
    end
end

function ns.AddTab(title, panel)
    local window = AuctionHouseFrame
    local before = ours[#ours] and ours[#ours].tab or window.Tabs[#window.Tabs]
    -- The tab's template adds it to its parent's list of tabs, so its parent is a small frame of our own
    -- and not the window: the window's list stays the game's own.
    local beside = CreateFrame("Frame", nil, window)
    beside:SetSize(10, 10)
    beside:SetPoint("TOPLEFT", before, "TOPRIGHT")
    local tab = CreateFrame("Button", "StandardAuctionTab" .. (#ours > 0 and #ours + 1 or ""), beside,
        "AuctionHouseFrameDisplayModeTabTemplate")
    tab:SetText(title)
    PanelTemplates_TabResize(tab, 20, nil, 70)
    tab:SetPoint("TOPLEFT", beside, "TOPLEFT", 3, 0)
    PanelTemplates_DeselectTab(tab)
    panel:Hide()

    tab:SetScript("OnClick", function()
        window:SetDisplayMode({}) -- nothing of the game's tabs
        window.displayMode = nil -- luacheck: ignore 122 (written into the game's frame, as LibAHTab does)
        for _, other in ipairs(window.Tabs) do
            PanelTemplates_DeselectTab(other)
        end
        away()
        PanelTemplates_SelectTab(tab)
        window:SetTitle(title)
        panel:Show()
    end)
    if #ours == 0 then
        -- One of the game's tabs, or the game itself, puts something up: ours goes.
        hooksecurefunc(window, "SetDisplayMode", function(_, mode)
            if mode and #mode > 0 then
                away()
            end
        end)
    end
    ours[#ours + 1] = { tab = tab, panel = panel }

    -- So that the shoulders turn to them as to any other.
    local tabs = {}
    for i, other in ipairs(window.Tabs) do
        tabs[i] = other
    end
    for _, one in ipairs(ours) do
        tabs[#tabs + 1] = one.tab
    end
    Standard.SetTabs(window, tabs, function()
        for i, one in ipairs(ours) do
            if one.panel:IsShown() then
                return #window.Tabs + i
            end
        end
        return PanelTemplates_GetSelectedTab(window) or 1
    end)
end
