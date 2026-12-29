-------------------------------------------------------------------------------
-- TidyBags - Blizzard's bags
--
-- Blizzard keeps deciding when the bags are open: the bag key, the bag
-- buttons, Escape, and opening at a vendor, mailbox or bank all go through
-- its own functions, which TidyBags only hooks (replacing them would taint
-- the game's code that calls them, and item use with it). While TidyBags is
-- on, the frames of the player's bags live under a hidden parent (they still
-- open and close, unseen), and TidyBags' window shows while any of the
-- player's bags is open. Closing the window closes Blizzard's bags.
-- Other bags (the bank's) and everything with TidyBags off stay Blizzard's.
-------------------------------------------------------------------------------

local _, ns = ...

local hidden = CreateFrame("Frame")
hidden:Hide()

-- The bags TidyBags shows: backpack, bags 1-4, reagent bag, keyring
local MINE = { ns.REAGENT_BAG, ns.KEYRING }
for id = Enum.BagIndex.Backpack, NUM_BAG_SLOTS do MINE[#MINE + 1] = id end
local function Mine(id)
    return id ~= nil and tContains(MINE, id)
end

local function On() return ns.P and ns.P.enabled end

local frames
local function BagFrames()
    if not frames then
        frames = { ContainerFrameCombinedBags }
        for i = 1, NUM_CONTAINER_FRAMES do
            frames[#frames + 1] = _G["ContainerFrame" .. i]
        end
    end
    return frames
end

-- Each frame's own parent (ContainerFrameContainer, UIParent or a full
-- screen panel), taken before TidyBags moves it
local original = {}
local function Place(f)
    local current = f:GetParent()
    if current ~= hidden then original[f] = current or UIParent end
    local parent = original[f]
    if On() and (f == ContainerFrameCombinedBags or Mine(f:GetBagID())) then parent = hidden end
    if current ~= parent then FrameUtil.SetParentMaintainRenderLayering(f, parent) end
end

local function PlaceAll()
    for _, f in ipairs(BagFrames()) do Place(f) end
end

-- Read from the frames themselves, never through IsBagOpen: that builds
-- Blizzard's cached list of bag frames when it is empty (after login), and
-- built by TidyBags the list would taint the bank's OnShow (tab purchase)
-- and item use for the whole session.
local function AnyMineOpen()
    for _, f in ipairs(BagFrames()) do
        if f:IsShown() and (f == ContainerFrameCombinedBags or Mine(f:GetBagID())) then return true end
    end
    return false
end

-- One check per frame, after Blizzard has finished opening or closing.
-- Opening shows the window at once, in the same frame as Blizzard's bags.
local pending = false
local function Sync()
    pending = false
    ns.SetOpen(On() and AnyMineOpen())
end
local function Queue()
    if On() and not ns.window:IsShown() and AnyMineOpen() then ns.SetOpen(true) end
    if pending then return end
    pending = true
    RunNextFrame(Sync)
end

-- Whether the window was open before the current click or key: one opened
-- in this same frame was opened by it
local function WasOpen()
    return ns.window:IsShown() and ns.window.openedAt ~= GetTime()
end

-- Closes the bags as the bags key does (ToggleAllBags), one by one: never
-- through CloseAllBags, which clears the game's record of the panel that
-- opened them (bank, mailbox, vendor). Cleared by TidyBags, that record
-- would taint the next panel that opens the bags, and item use with it.
local function CloseBags()
    CloseBackpack()
    for i = 1, NUM_TOTAL_BAG_FRAMES do CloseBag(i) end
end
ns.CloseBags = CloseBags

local wasEnabled
ns.Module(function()
    -- a full screen panel moves Blizzard's bag frames under it
    hooksecurefunc("ContainerFrame_SetFullScreenFrame", PlaceAll)
    hooksecurefunc("ContainerFrame_ClearFullScreenFrame", PlaceAll)

    for _, name in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack",
        "ToggleBackpack", "OpenBag", "CloseBag", "ToggleBag" }) do
        hooksecurefunc(name, Queue)
    end
    -- One window holds every bag, so a bag button (or key) used while the
    -- window is open closes them all. Opening is left to Blizzard: one open
    -- bag already shows the whole window, and bags opened from addon code
    -- would taint the panel that opened them (the bank's OnShow opens the
    -- backpack through ToggleBag, then sets its bank type for item use).
    hooksecurefunc("ToggleBag", function(id)
        if On() and Mine(id) and WasOpen() then CloseBags() end
    end)
    -- The bags key with only some bags open opens the rest: the window was
    -- open, so it closes instead
    hooksecurefunc("ToggleAllBags", function()
        if On() and WasOpen() and AnyMineOpen() then CloseBags() end
    end)
    -- The backpack key with combined bags hides only the combined frame, so
    -- a bag open on its own (the reagent bag, after a vendor opened them all)
    -- would keep the window up: an open window closes every bag
    hooksecurefunc("ToggleBackpack", function()
        if On() and WasOpen() then CloseBags() end
    end)
    -- a frame takes its bag when it opens: placed then
    for _, f in ipairs(BagFrames()) do
        hooksecurefunc(f, "Show", function() Place(f); Queue() end)
        hooksecurefunc(f, "Hide", Queue)
        hooksecurefunc(f, "SetShown", function() Place(f); Queue() end)
    end
end, function()
    -- turned on or off: open bags close and open again in the other look
    -- (Blizzard's frames run their show and hide code while seen)
    local switched = wasEnabled ~= nil and wasEnabled ~= ns.P.enabled
    local wasOpen = switched and AnyMineOpen()
    if switched then CloseBags() end
    wasEnabled = ns.P.enabled
    PlaceAll()
    if wasOpen then OpenAllBags() end
    Queue()
end)
