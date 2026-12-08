-------------------------------------------------------------------------------
-- TidyBags - Item filter
--
-- Picked in the window's filter menu: rarity, binds when equipped, item type
-- and sell value. Items that don't match get the game's search dimming, as
-- with the search box. Several choices in one group: any of them; several
-- groups: all of them. Empty slots are never dimmed (as the game's search).
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local F = {
    quality = {},   -- [Enum.ItemQuality] = true
    type = {},      -- [Enum.ItemClass] = true
    value = {},     -- junk / sell / none = true
    boe = false,    -- binds when equipped, not bound yet
}
ns.filter = F

-- Enum.ItemBind.OnEquip
local BIND_ON_EQUIP = Enum.ItemBind and Enum.ItemBind.OnEquip or 2
local POOR = Enum.ItemQuality.Poor

function ns.FilterActive()
    return F.boe or next(F.quality) ~= nil or next(F.type) ~= nil or next(F.value) ~= nil
end

function ns.ClearFilter()
    wipe(F.quality)
    wipe(F.type)
    wipe(F.value)
    F.boe = false
end

-- An item against the filter. bound: nil when unknown (counts as bound);
-- noValue: nil when unknown (read from the item's sell price)
function ns.FilterMatch(id, link, quality, bound, noValue)
    if not id or not ns.FilterActive() then return true end
    if next(F.quality) and not F.quality[quality] then return false end
    if next(F.type) and not F.type[select(6, C_Item.GetItemInfoInstant(id))] then return false end
    if not F.boe and not next(F.value) then return true end

    local _, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = C_Item.GetItemInfo(link or id)
    if F.boe and (bound ~= false or bindType ~= BIND_ON_EQUIP) then return false end
    if next(F.value) then
        if noValue == nil then
            if sellPrice == nil then return false end
            noValue = sellPrice == 0
        end
        local junk = quality == POOR and not noValue
        if not ((F.value.junk and junk) or (F.value.sell and not noValue) or (F.value.none and noValue)) then
            return false
        end
    end
    return true
end

-------------------------------------------------------------------------------
-- The menu: the game's own (check boxes keep it open). Rarities and types
-- list only what the bags shown hold, plus any already checked.
-- present = { quality = { [q] = true }, type = { [classID] = true } }
-------------------------------------------------------------------------------
local function Toggle(set, key)
    set[key] = not set[key] or nil
    ns.FilterChanged()
end

local function QualityName(q)
    local name = _G["ITEM_QUALITY" .. q .. "_DESC"]
    local c = ITEM_QUALITY_COLORS[q]
    if name and c then return c.hex .. name .. "|r" end
    return name
end

-- The menu opens beside the window, level with its top, so it never covers
-- the bags: to its right when the screen has room, else to its left
local ROOM = 200    -- px (UIParent) the right side needs

local function Beside()
    local W = ns.window
    local toRight = UIParent:GetRight() - W:GetRight() * W:GetEffectiveScale() / UIParent:GetEffectiveScale() >= ROOM
    if toRight then return CreateAnchor("TOPLEFT", W, "TOPRIGHT", 4, 0) end
    return CreateAnchor("TOPRIGHT", W, "TOPLEFT", -4, 0)
end

-- The button toggles the menu: open again closes it
local lastRoot

local function Open(owner, generator)
    local manager = Menu.GetManager()
    if lastRoot and manager:IsMenuDescriptionOpen(lastRoot) then
        manager:CloseMenus()
        return
    end
    local root = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    Menu.PopulateDescription(generator, owner, root)
    lastRoot = root
    if manager:OpenMenu(owner, root, Beside()) then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
end

function ns.FilterMenu(owner, present)
    Open(owner, function(_, root)
        root:CreateTitle(L["Rarity"])
        -- Poor (0) to Legendary (5): Forever has no artifacts or heirlooms
        for q = 0, 5 do
            local name = QualityName(q)
            if name and (present.quality[q] or F.quality[q]) then
                root:CreateCheckbox(name, function() return F.quality[q] == true end,
                    function() Toggle(F.quality, q) end)
            end
        end

        root:CreateDivider()
        root:CreateTitle(L["Binding"])
        root:CreateCheckbox(L["Binds when equipped"], function() return F.boe end, function()
            F.boe = not F.boe
            ns.FilterChanged()
        end)

        root:CreateDivider()
        root:CreateTitle(L["Type"])
        local types = {}
        for classID in pairs(present.type) do types[#types + 1] = classID end
        for classID in pairs(F.type) do
            if not present.type[classID] then types[#types + 1] = classID end
        end
        local names = {}
        for _, classID in ipairs(types) do names[classID] = C_Item.GetItemClassInfo(classID) or tostring(classID) end
        table.sort(types, function(a, b) return names[a] < names[b] end)
        for _, classID in ipairs(types) do
            root:CreateCheckbox(names[classID], function() return F.type[classID] == true end,
                function() Toggle(F.type, classID) end)
        end

        root:CreateDivider()
        root:CreateTitle(L["Sell value"])
        for _, v in ipairs({ { "junk", L["Junk"] }, { "sell", L["Sellable"] }, { "none", L["Not sellable"] } }) do
            local key = v[1]
            root:CreateCheckbox(v[2], function() return F.value[key] == true end,
                function() Toggle(F.value, key) end)
        end

        root:CreateDivider()
        root:CreateButton(L["Clear filters"], function()
            ns.ClearFilter()
            ns.FilterChanged()
        end)
    end)
end
