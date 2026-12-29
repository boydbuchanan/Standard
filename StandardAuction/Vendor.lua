-- Standard Auction: the materials a vendor always has, and what one of each costs in copper. The game
-- does not tell an addon what vendors sell, so they are listed here. Prices are this build's own
-- (ItemSparse, 1.60.1), a stack's price shared out, and before any reputation discount.
local _, ns = ...

ns.VENDOR = {
    [2880] = 100,      -- Weak Flux
    [3466] = 2000,     -- Strong Flux
    [18567] = 150000,  -- Elemental Flux
    [3857] = 500,      -- Coal
    [2320] = 10,       -- Coarse Thread
    [2321] = 100,      -- Fine Thread
    [4291] = 500,      -- Silken Thread
    [8343] = 2000,     -- Heavy Silken Thread
    [14341] = 5000,    -- Rune Thread
    [4289] = 50,       -- Salt
    [2324] = 25,       -- Bleach
    [4340] = 350,      -- Gray Dye
    [2604] = 50,       -- Red Dye
    [6260] = 50,       -- Blue Dye
    [2605] = 100,      -- Green Dye
    [4341] = 500,      -- Yellow Dye
    [2325] = 1000,     -- Black Dye
    [3371] = 4,        -- Empty Vial
    [3372] = 40,       -- Leaded Vial
    [8925] = 500,      -- Crystal Vial
    [18256] = 6000,    -- Imbued Vial
    [2678] = 2,        -- Mild Spices
    [2692] = 40,       -- Hot Spices
    [3713] = 160,      -- Soothing Spices
    [159] = 5,         -- Refreshing Spring Water
    [1179] = 25,       -- Ice Cold Milk
    [2894] = 50,       -- Rhapsody Malt
    [2596] = 120,      -- Skin of Dwarven Stout
    [4470] = 38,       -- Simple Wood
    [4399] = 200,      -- Wooden Stock
    [4400] = 2000,     -- Heavy Stock
    [6217] = 124,      -- Copper Rod
}
