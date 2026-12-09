-------------------------------------------------------------------------------
-- TidyBags - What the window shows
--
-- The view: whose bags (the character in play, another character, or the
-- Warband bank) and which place (their bags or their bank). ns.view.Build()
-- turns it into a description the window draws from, the same way for every
-- view. Its source answers every question about a bag: live (the game's own
-- bags, or the bank at a banker) or saved (what TidyBags saved last time).
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local V = { viewing = nil, place = "bags" }
ns.view = V

function V.Owner() return V.viewing or ns.charKey end
function V.IsMine() return V.viewing == nil or V.viewing == ns.charKey end
function V.IsWarband() return V.viewing == ns.WARBAND end
-- the game's own items: the bags in play, or their bank at a banker
function V.IsLive() return V.IsMine() and (V.place == "bags" or ns.AtBank()) end

-- Every opening starts at the character in play's bags
function V.Reset()
    V.viewing, V.place = nil, "bags"
end

-------------------------------------------------------------------------------
-- Sources: the same questions, answered live or from what was saved
-------------------------------------------------------------------------------
local BACKPACK = Enum.BagIndex.Backpack

-- Live: the game's own bags
local Live = { live = true }
V.live = Live

-- slots: all of them, and those usable (the backpack's extra slots wait for
-- an authenticator)
function Live:Slots(bag)
    if bag == BACKPACK then return ContainerFrame_GetContainerNumSlots(bag) end
    if bag == ns.KEYRING then
        local n = ns.KeyringOn() and ns.BagSize(bag) or 0
        return n, n
    end
    local n = C_Container.GetContainerNumSlots(bag)
    return n, n
end

function Live:Free(bag)
    if bag == ns.KEYRING then
        if not ns.KeyringOn() then return 0 end
        local n = ns.BagSize(bag)
        for slot = 1, ns.BagSize(bag) do
            if C_Container.GetContainerItemInfo(bag, slot) then n = n - 1 end
        end
        return n
    end
    return C_Container.GetContainerNumFreeSlots(bag)
end

function Live:HasKeyring() return ns.KeyringOn() end

-- the bag item in a bag slot (an equipped bag, or a bank bag slot)
function Live:BagIcon(bag, bankSlot)
    if bankSlot then
        local info = ns.BankBagInfo(bankSlot)
        return info and info.iconFileID
    end
    return GetInventoryItemTexture("player", C_Container.ContainerIDToInventoryID(bag))
end

function Live:BagLink(bag, bankSlot)
    if bankSlot then
        local info = ns.BankBagInfo(bankSlot)
        return info and info.hyperlink
    end
    return GetInventoryItemLink("player", C_Container.ContainerIDToInventoryID(bag))
end

-- Saved: a character's bags or a bank, as Data.lua saved them
local Saved = {}
Saved.__index = Saved

local function SavedSource(data)
    return setmetatable({ data = data, live = false }, Saved)
end

function Saved:Bag(bag)
    return self.data.bags and self.data.bags[bag]
end

function Saved:Slots(bag)
    local saved = self:Bag(bag)
    local n = saved and saved.size or 0
    return n, n
end

function Saved:Free(bag)
    local saved = self:Bag(bag)
    if not saved then return 0 end
    local n = saved.size
    for slot in pairs(saved.items) do
        if slot <= saved.size then n = n - 1 end
    end
    return n
end

function Saved:HasKeyring() return self:Bag(ns.KEYRING) ~= nil end

function Saved:Item(bag, slot)
    local saved = self:Bag(bag)
    return saved and saved.items[slot]
end

function Saved:BagLink(bag)
    local saved = self:Bag(bag)
    return saved and saved.link
end

function Saved:BagIcon(bag)
    local link = self:BagLink(bag)
    return link and C_Item.GetItemIconByID(link)
end

local NOTHING = SavedSource({ bags = {}, order = {} })

-------------------------------------------------------------------------------
-- The description
--
--   live, place, warband
--   src       the source of every bag below
--   seen      false: a bank not saved yet
--   row       the bag slots row, in order: { bag, bankSlot (a bank's) }
--   grid      the bags in the main grid, in order
--   sections  the bags that can sit apart: { bag, mode, title }
--   columns
--   name, class, money, savedTime (a saved bank's)
--   mine      the character in play's own bags: authenticator, currencies
--   sort      "bags" / "bank": what the sort button sorts (live only)
-------------------------------------------------------------------------------
function V.Build()
    local P = ns.P
    local live = V.IsLive()
    local bags = V.place == "bags"
    local warband = V.IsWarband()
    local data
    if not live then
        if bags then data = ns.CharData(V.Owner()) else data = ns.BankData(V.Owner()) end
    end
    local src = live and Live or (data and SavedSource(data)) or NOTHING
    local d = {
        live = live, place = V.place, warband = warband, src = src,
        seen = live or data ~= nil,
        row = {}, grid = {}, sections = {},
        columns = bags and P.columns or 8,
        mine = bags and live,
        sort = live and V.place or nil,
    }

    if bags then
        for _, bag in ipairs(ns.AllBags()) do d.row[#d.row + 1] = { bag = bag } end
        if src:HasKeyring() then d.row[#d.row + 1] = { bag = ns.KEYRING } end
        d.grid = ns.BAGS
        d.sections[1] = { bag = ns.REAGENT_BAG, mode = P.reagents, title = L["Reagents"] }
        if src:HasKeyring() then
            d.sections[2] = { bag = ns.KEYRING, mode = P.keyring, title = L["Keyring"] }
        end
    else
        local order = live and ns.BankBags() or (data and data.order) or {}
        for i, bag in ipairs(order) do d.row[#d.row + 1] = { bag = bag, bankSlot = i } end
        d.grid = order
    end

    -- the owner and its money
    if warband then
        d.name = ns.WarbandName()
        d.money = data and data.money or 0
    else
        local who = not V.IsMine() and ns.CharData(V.Owner())
        d.name = who and who.name or ns.CharName()
        d.class = who and who.class or select(2, UnitClass("player"))
        d.money = who and (who.money or 0) or GetMoney()
    end

    -- a bank is saved after every change while at the banker: its age only
    -- shows away from there
    local current = ns.AtBank() and (V.IsMine() or warband)
    if not bags and data and not current then d.savedTime = data.time end
    return d
end
