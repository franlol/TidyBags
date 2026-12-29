-------------------------------------------------------------------------------
-- TidyBags - Saved bags of every character
--
-- TidyBagsDB.chars[character] = {
--     name, realm, class, money,
--     bags = { [bagID] = { size, link (the bag item),
--              items = { [slot] = { id, link, count, icon, quality, bound } } } },
--     bank = { time, order = { bagID, ... }, bags = { [bagID] = as above } },
-- }
-- The bank is saved as bags: its first bag is the bank itself, the others
-- the bags in its bag slots.
-- The bags of the character in play are saved after every change, so the
-- other characters can see them, and the tooltips can count them. The bank
-- can only be read at a banker: it is saved there, after every change.
-------------------------------------------------------------------------------

local _, ns = ...

-- Per character: [itemID] = count in its bags (built when needed)
local counts = {}

local function AllBags()
    local list = {}
    for _, bag in ipairs(ns.BAGS) do list[#list + 1] = bag end
    list[#list + 1] = ns.REAGENT_BAG
    return list
end
ns.AllBags = AllBags

-- The keyring shows only the rows of 4 its keys need (the game's size)
function ns.BagSize(bag)
    if bag == ns.KEYRING then return GetKeyRingSize() end
    return C_Container.GetContainerNumSlots(bag)
end

local function ReadItems(saved, bag)
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then
            saved.items[slot] = { id = info.itemID, link = info.hyperlink, count = info.stackCount,
                icon = info.iconFileID, quality = info.quality, bound = info.isBound }
        end
    end
end

-- link: the bag item (default: the one equipped in the bag's slot)
local function SaveBag(bags, bag, link)
    local saved = { size = ns.BagSize(bag), items = {} }
    if link == nil and bag ~= 0 and bag ~= ns.KEYRING then
        link = GetInventoryItemLink("player", C_Container.ContainerIDToInventoryID(bag))
    end
    saved.link = link or nil
    ReadItems(saved, bag)
    bags[bag] = saved
end

local charList

local function Save()
    local me = ns.db.chars[ns.charKey]
    if not me then
        me = {}
        ns.db.chars[ns.charKey] = me
        charList = nil
    end
    me.name = ns.CharName()
    me.realm = GetRealmName()
    me.class = select(2, UnitClass("player"))
    me.money = GetMoney()
    me.bags = {}
    for _, bag in ipairs(AllBags()) do SaveBag(me.bags, bag) end
    if ns.KeyringOn() then SaveBag(me.bags, ns.KEYRING) end
    counts[ns.charKey] = nil
end

-- The bags changed since the last save: saved when the data is read (the
-- tooltips) or at logout, so play does no work for it
local dirty = {}

local function Flush()
    if not next(dirty) then return end
    local me = ns.db.chars[ns.charKey]
    for bag in pairs(dirty) do
        if bag == ns.KEYRING and not ns.KeyringOn() then
            me.bags[bag] = nil
        elseif bag == ns.KEYRING or bag == ns.REAGENT_BAG or (bag >= 0 and bag <= 4) then
            SaveBag(me.bags, bag)
        end
    end
    wipe(dirty)
    counts[ns.charKey] = nil
end

local function MarkAll()
    for _, bag in ipairs(AllBags()) do dirty[bag] = true end
    dirty[ns.KEYRING] = true
end

local function SaveMoney()
    local me = ns.db.chars[ns.charKey]
    if me then me.money = GetMoney() end
end

-- Characters in name order, the one in play first (kept until the list
-- changes; read only)
function ns.Characters()
    if charList then return charList end
    local list = {}
    for key in pairs(ns.db.chars) do
        if key ~= ns.charKey then list[#list + 1] = key end
    end
    table.sort(list)
    table.insert(list, 1, ns.charKey)
    charList = list
    return list
end

function ns.CharData(key)
    if key == ns.charKey then Flush() end
    return ns.db.chars[key]
end

function ns.ForgetCharacter(key)
    if key == ns.charKey then return end
    ns.db.chars[key] = nil
    counts[key] = nil
    charList = nil
    ns.CharacterForgotten(key)
end

-- The saved bank of a character; nil until seen at a banker
function ns.BankData(key)
    local data = ns.db.chars[key]
    return data and data.bank
end

local function Count(c, bags)
    for _, bag in pairs(bags or {}) do
        for _, item in pairs(bag.items) do
            if item.id then c[item.id] = (c[item.id] or 0) + (item.count or 1) end
        end
    end
end

-- How many of an item a character has: in its bags, in its bank
function ns.CountOf(key, itemID)
    if key == ns.charKey then Flush() end
    local c = counts[key]
    if not c then
        c = { bags = {}, bank = {} }
        local data = ns.db.chars[key]
        Count(c.bags, data and data.bags)
        local bank = ns.BankData(key)
        Count(c.bank, bank and bank.bags)
        counts[key] = c
    end
    return c.bags[itemID] or 0, c.bank[itemID] or 0
end

-------------------------------------------------------------------------------
-- The bank: read while a banker's window is open, saved again after every
-- change there. Closed, the game can't read it: what was saved stays.
-------------------------------------------------------------------------------
local atBank = false
function ns.AtBank() return atBank end

-- The bag IDs of the bank (at a banker): the bank itself, then its bags
function ns.BankBags()
    local list = {}
    for _, tab in ipairs(C_Bank.FetchPurchasedBankTabData(Enum.BankType.Character) or {}) do
        list[#list + 1] = tab.ID
    end
    return list
end

-- The bag item in the bank's bag slot i (the first slot is the bank itself)
function ns.BankBagInfo(i)
    if i < 2 then return end
    return C_Container.GetContainerItemInfo(Enum.BagIndex.Characterbanktab, i)
end

local function SaveBank()
    if not atBank then return end
    local me = ns.db.chars[ns.charKey]
    if me and C_Bank.CanViewBank(Enum.BankType.Character) then
        local bank = { time = time(), order = ns.BankBags(), bags = {} }
        for i, bag in ipairs(bank.order) do
            local info = ns.BankBagInfo(i)
            SaveBag(bank.bags, bag, info and info.hyperlink or false)
        end
        me.bank = bank
        counts[ns.charKey] = nil
    end
    ns.BankChanged()
end

-- the changes of one frame, saved together once it ends (or at once when
-- the bank closes in that frame)
local queued = false
local function QueueBank()
    if queued or not atBank then return end
    queued = true
    RunNextFrame(function()
        if not queued then return end
        queued = false
        SaveBank()
    end)
end

local BANKERS = { [Enum.PlayerInteractionType.Banker] = true }
if Enum.PlayerInteractionType.CharacterBanker then
    BANKERS[Enum.PlayerInteractionType.CharacterBanker] = true
end

local BANK_EVENTS = {
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
    "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE",
    "BANK_TABS_CHANGED", "BANK_TAB_SETTINGS_UPDATED", "PLAYERBANKSLOTS_CHANGED",
}

local function OnBankEvent(_, event, kind)
    if event == "BANKFRAME_OPENED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" and BANKERS[kind]) then
        atBank = true
        QueueBank()
    elseif event == "BANKFRAME_CLOSED" or (event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" and BANKERS[kind]) then
        if atBank then
            if queued then
                queued = false
                SaveBank()
            end
            atBank = false
            ns.BankChanged()
        end
    else
        QueueBank()
    end
end

-- How long ago a bank was saved, in the game's words ("2 Days"). With one
-- unit the game needs 1.5 of it, so under 90 seconds reads as a minute.
function ns.SavedAgo(t)
    return SecondsToTime(math.max(90, time() - t), true, false, 1)
end

ns.Module(function()
    Save()
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("BAG_UPDATE")
    ev:RegisterEvent("BAG_CONTAINER_UPDATE")
    ev:RegisterEvent("PLAYER_MONEY")
    ev:RegisterEvent("PLAYER_LOGOUT")
    local bank = CreateFrame("Frame")
    for _, event in ipairs(BANK_EVENTS) do
        if C_EventUtils.IsEventValid(event) then bank:RegisterEvent(event) end
    end
    bank:SetScript("OnEvent", OnBankEvent)
    ev:SetScript("OnEvent", function(_, event, bag)
        if event == "BAG_UPDATE" then
            if bag then dirty[bag] = true end
        elseif event == "BAG_CONTAINER_UPDATE" then
            MarkAll()
        elseif event == "PLAYER_MONEY" then
            SaveMoney()
        else
            Flush()
        end
    end)
end)
