-------------------------------------------------------------------------------
-- TidyBags - Item tooltips: how many each character has in its bags and
-- bank, and the Warband bank
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS[class]
    return c and c.r or 1, c and c.g or 1, c and c.b or 1
end

-- One owner's count: the bags' alone, the bank's named ("3 · Bank 20")
local function Where(bags, bank)
    if bank == 0 then return tostring(bags) end
    if bags == 0 then return L["Bank %d"]:format(bank) end
    return L["%d · Bank %d"]:format(bags, bank)
end

local function AddCounts(tooltip, data)
    if not ns.P or not ns.P.enabled or not ns.P.tooltip then return end
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local id = data and data.id
    if type(id) ~= "number" then return end

    local lines, total = {}, 0
    local function Add(key)
        local bags, bank = ns.CountOf(key, id)
        if bags + bank > 0 then
            lines[#lines + 1] = { key, Where(bags, bank) }
            total = total + bags + bank
        end
    end
    for _, key in ipairs(ns.Characters()) do Add(key) end
    Add(ns.WARBAND)
    if #lines == 0 then return end

    tooltip:AddLine(" ")
    for _, line in ipairs(lines) do
        if line[1] == ns.WARBAND then
            tooltip:AddDoubleLine(ns.WarbandName(), line[2], 1, 0.82, 0, 1, 1, 1)
        else
            local char = ns.CharData(line[1])
            local r, g, b = ClassColor(char.class)
            tooltip:AddDoubleLine(char.name, line[2], r, g, b, 1, 1, 1)
        end
    end
    if #lines > 1 then
        tooltip:AddDoubleLine(L["Total"], total, 1, 0.82, 0, 1, 1, 1)
    end
end

ns.Module(function()
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddCounts)
end)
