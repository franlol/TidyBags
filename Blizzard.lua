-------------------------------------------------------------------------------
-- TidyBags - Blizzard's bags
--
-- While TidyBags is on, the game's functions that open the player's bags
-- (bag key, bag buttons, vendor, mailbox, bank, ...) open TidyBags' window
-- instead, so Blizzard's bag frames are never built. Closing stays Blizzard's:
-- its CloseAllBags is only hooked, and Escape closes the window as a special
-- frame. The bank's bags and everything with TidyBags off go to the game's
-- own functions.
-------------------------------------------------------------------------------

local _, ns = ...

local W = ns.window
tinsert(UISpecialFrames, W:GetName())

-- The bags TidyBags shows: backpack, bags 1-4, reagent bag, keyring
local function Mine(id)
    return id ~= nil and ((id >= Enum.BagIndex.Backpack and id <= NUM_BAG_SLOTS)
        or id == ns.REAGENT_BAG or id == ns.KEYRING)
end

local function On() return ns.P and ns.P.enabled end

-- The frame that opened the bags (vendor, mailbox, ...): only it closes them
-- when it closes, as in the game
local opener
-- the game closed the bags this frame (CloseAllBags); an opening in the same
-- frame keeps them open
local closing = false

local function Open()
    closing = false
    if not ContainerFrame_AllowedToOpenBags() then return end
    ns.SetOpen(true)
end

local function Close()
    closing = false
    opener = nil
    ns.SetOpen(false)
end
ns.CloseBags = Close

local function Toggle()
    if W:IsShown() then Close() else Open() end
end

local orig = {}
local mine = {
    OpenAllBags = function(frame, forceUpdate)
        if W:IsShown() then
            closing = false
            if forceUpdate then ns.Refresh() end
            return
        end
        if frame and not opener then opener = frame:GetName() end
        Open()
    end,
    ToggleAllBags = Toggle,
    OpenBackpack = Open,
    ToggleBackpack = Toggle,
    OpenBag = function(id, force)
        if not Mine(id) then return orig.OpenBag(id, force) end
        Open()
    end,
    ToggleBag = function(id)
        if not Mine(id) then return orig.ToggleBag(id) end
        if id == ns.KEYRING and not GetCVarBool("showKeyring") then return end
        Toggle()
    end,
}

-- Put in place the first time TidyBags is on (a global set by an addon
-- stays set until a reload); off, each one calls the game's own
local installed = false
local function Install()
    if installed then return end
    installed = true
    for name, f in pairs(mine) do
        orig[name] = _G[name]
        _G[name] = function(...)
            if On() then return f(...) end
            return orig[name](...)
        end
    end
end

W:HookScript("OnHide", function() opener = nil end)

local wasEnabled
ns.Module(function()
    -- the game closing the bags: a frame that did not open them leaves them
    -- open. A frame later, so Escape finds the window open and closes it
    -- itself (it then knows something closed)
    hooksecurefunc("CloseAllBags", function(frame)
        if not On() or (frame and frame:GetName() ~= opener) or closing then return end
        closing = true
        RunNextFrame(function()
            if closing then Close() end
        end)
    end)
end, function()
    if On() then Install() end
    -- turned on or off: open bags open again in the other look
    local switched = wasEnabled ~= nil and wasEnabled ~= ns.P.enabled
    wasEnabled = ns.P.enabled
    if not switched then return end
    if ns.P.enabled then
        if IsAnyBagOpen() then
            CloseAllBags()
            Open()
        end
    elseif W:IsShown() then
        Close()
        OpenAllBags()
    end
end)
