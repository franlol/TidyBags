-------------------------------------------------------------------------------
-- TidyBags - The items
--
-- The grid of the view (ns.view.Build): its bags' slots in order, then the
-- bags that can sit apart (reagent bag, keyring) as their own section, in
-- the grid, or not at all. Live buttons wait for their item data, as
-- Blizzard's bags do. A bag hovered in the row: its slots get an outline and
-- the rest the game's search dimming.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local grid, content = ns.win.grid, ns.win.content
local UI, T = ns.win.UI, ns.win.T
local V = ns.view

local shown = {}        -- the buttons in the grid, in order
local focusBag

-- the sections apart from the grid: their name and free slots
local sectionTexts = {}
local function SectionTexts(i)
    local t = sectionTexts[i]
    if not t then
        t = {
            title = UI.Text(content, "", "GameFontNormalSmall"),
            free = UI.Text(content, "", "GameFontHighlightSmall"),
        }
        sectionTexts[i] = t
    end
    return t
end

-- a bank not seen yet
local emptyText = UI.Text(content, "", "GameFontDisableSmall")

-------------------------------------------------------------------------------
-- Outline and focus
-------------------------------------------------------------------------------
-- A line on every side of the hovered bag's slots where the next cell
-- belongs to another bag (or none), drawn in the middle of the gap, so the
-- lines join around the group's real shape
local cell = { step = 37, gap = 4 }    -- the last layout's cell size and gap (px)
local outline = CreateFrame("Frame", nil, grid)
outline:SetAllPoints()
outline:SetFrameLevel(grid:GetFrameLevel() + 50)
local lines = {}

local function Line(i)
    local t = lines[i]
    if not t then
        t = outline:CreateTexture(nil, "OVERLAY")
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        lines[i] = t
    end
    return t
end

local function DrawOutline(bag)
    local n = 0
    if bag then
        local step, half = cell.step, cell.gap / 2
        local mine = {}
        for _, b in ipairs(shown) do
            if ns.BagOf(b) == bag then mine[b.tbX .. ":" .. b.tbY] = b end
        end
        local r, g, bl = 1, 0.82, 0
        if ns.P.style == "flaty" then r, g, bl = unpack(T.accent) end
        -- left, top: the cell's corner minus half the gap; each side spans
        -- a whole step so neighbouring lines meet
        local function Side(x, y, w, h)
            n = n + 1
            local t = Line(n)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", grid, "TOPLEFT", x, -y)
            t:SetSize(w, h)
            t:SetVertexColor(r, g, bl, 1)
            t:Show()
        end
        for _, b in pairs(mine) do
            local x, y = b.tbX - half, b.tbY - half
            if not mine[b.tbX .. ":" .. (b.tbY - step)] then Side(x, y, step, 1) end
            if not mine[b.tbX .. ":" .. (b.tbY + step)] then Side(x, y + step - 1, step, 1) end
            if not mine[(b.tbX - step) .. ":" .. b.tbY] then Side(x, y, 1, step) end
            if not mine[(b.tbX + step) .. ":" .. b.tbY] then Side(x + step - 1, y, 1, step) end
        end
    end
    for i = n + 1, #lines do lines[i]:Hide() end
end

-- The other bags' items get the game's search dimming (it covers their
-- marks too); the bag's own keep their search state
local function ShowMatches(b)
    ns.SetMatches(b, b.tbMatches ~= false and (focusBag == nil or ns.BagOf(b) == focusBag))
end

function ns.FocusBag(bag)
    focusBag = bag
    for _, b in ipairs(shown) do ShowMatches(b) end
    DrawOutline(bag)
end

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------
-- The slots each live bag had at the last layout: a bag that changed size
-- needs a new layout, the others only an update of their items
local laidOut = {}

function ns.LaidOut(bag)
    return laidOut[bag] ~= nil
end

-- whether any of these bags ({ [bagID] = true }) has another size now
function ns.SizesChanged(bags)
    for bag in pairs(bags) do
        if laidOut[bag] ~= (V.live:Slots(bag)) then return true end
    end
    return false
end

function ns.LaidOutBags()
    return laidOut
end

-- Places a button in the grid: index i of a block starting at y (px)
local function Place(b, i, y, cols, step, s)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    -- its cell in the grid (px), for the outline of a hovered bag
    b.tbX, b.tbY = col * step, y + row * step
    b:SetScale(s)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", grid, "TOPLEFT", b.tbX / s, -b.tbY / s)
    b:Show()
end

local function Rows(n, cols) return math.ceil(n / cols) end

-- The grid's buttons in place: its height (px)
function ns.LayoutGrid(d, cols, step, s, gap)
    cell.step, cell.gap = step, gap
    local src = d.src
    wipe(laidOut)
    if d.live then
        ns.ShowLive()
        ns.HideSaved()
    else
        ns.HideLive()
    end

    local saved = 0
    local function Slots(bag, list)
        if not ns.BagShown(bag) then return end
        local all, usable = src:Slots(bag)
        if d.live then laidOut[bag] = all end
        for slot = 1, all do
            saved = saved + (d.live and 0 or 1)
            local b = ns.SlotButton(d, bag, slot, saved, grid)
            -- the backpack's locked slots go last
            list[#list + 1] = { b = b, extra = slot > usable }
        end
    end

    local main, extra = {}, {}
    for _, bag in ipairs(d.grid) do
        local list = {}
        Slots(bag, list)
        for _, x in ipairs(list) do
            if x.extra then extra[#extra + 1] = x.b else main[#main + 1] = x.b end
        end
    end
    for _, b in ipairs(extra) do main[#main + 1] = b end

    local apart = {}
    for i, sec in ipairs(d.sections) do
        local list = {}
        Slots(sec.bag, list)
        if sec.mode == "together" then
            for _, x in ipairs(list) do main[#main + 1] = x.b end
        elseif sec.mode == "separate" and #list > 0 then
            apart[#apart + 1] = { sec = sec, i = i, list = list }
        end
    end

    wipe(shown)
    for i, b in ipairs(main) do
        Place(b, i, 0, cols, step, s)
        shown[#shown + 1] = b
    end
    local height = Rows(#main, cols) * step - gap

    emptyText:SetShown(not d.seen)
    if not d.seen then
        emptyText:SetText(L["Visit a banker to see this bank."])
        emptyText:ClearAllPoints()
        emptyText:SetPoint("TOP", grid, "TOP", 0, -12)
        height = 40
    end

    -- the sections apart: a title and free slots above their own rows
    local isFlat = ns.P.style == "flaty"
    for _, t in ipairs(sectionTexts) do
        t.title:Hide()
        t.free:Hide()
        t.bag = nil
    end
    for _, a in ipairs(apart) do
        local t = SectionTexts(a.i)
        t.bag = a.sec.bag
        local y = height + 12
        t.title:SetFontObject(isFlat and "GameFontNormalSmall" or "GameFontNormal")
        if isFlat then t.title:SetTextColor(unpack(T.accent)) else t.title:SetTextColor(1, 0.82, 0) end
        t.title:SetText(a.sec.title)
        t.title:ClearAllPoints()
        t.title:SetPoint("TOPLEFT", grid, "TOPLEFT", 0, -y)
        t.free:ClearAllPoints()
        t.free:SetPoint("TOPRIGHT", grid, "TOPRIGHT", 0, -y)
        t.title:Show()
        t.free:Show()
        y = y + 16
        for k, x in ipairs(a.list) do
            Place(x.b, k, y, cols, step, s)
            shown[#shown + 1] = x.b
        end
        height = y + Rows(#a.list, cols) * step - gap
    end

    if d.live then
        -- hide only the buttons that left (a hidden button loses its tooltip)
        local used = {}
        for _, b in ipairs(shown) do used[b] = true end
        for _, slots in pairs(ns.LiveButtons()) do
            for _, b in pairs(slots) do
                if not used[b] then b:Hide() end
            end
        end
    else
        ns.HideSaved(saved + 1)
    end

    grid:SetSize(cols * step - gap, math.max(height, 1))
    return height
end

-- The free slots of the sections apart (the footer counts the rest)
function ns.UpdateSectionFree(d)
    for _, t in ipairs(sectionTexts) do
        if t.bag then t.free:SetFormattedText(L["%d free"], d.src:Free(t.bag)) end
    end
end

-------------------------------------------------------------------------------
-- Items
-------------------------------------------------------------------------------
local function Draw(bags)
    local owner = GameTooltip:GetOwner()
    for _, b in ipairs(shown) do
        if not bags or bags[ns.BagOf(b)] then ns.UpdateItem(b, V.search, owner) end
    end
    if focusBag then ns.FocusBag(focusBag) end
end

-- bags: only the items of these bags ({ [bagID] = true }), nil: all of them.
-- Drawn at once, so no button ever shows without its style; live items the
-- game has no data for yet (a bank's, the first time) are drawn again when
-- it arrives.
local waiting
function ns.UpdateItems(bags)
    if waiting then
        waiting:Cancel()
        waiting = nil
        -- the one cancelled was waiting for other bags: all of them now
        bags = nil
    end
    Draw(bags)
    local wait
    for _, b in ipairs(shown) do
        if not b.tbSaved then
            local bag, slot = b:GetBagID(), b:GetID()
            if not bags or bags[bag] then
                local id = C_Container.GetContainerItemID(bag, slot)
                if id and not C_Item.IsItemDataCachedByID(id) then
                    wait = wait or ContinuableContainer:Create()
                    wait:AddContinuable(Item:CreateFromBagAndSlot(bag, slot))
                end
            end
        end
    end
    if not wait then return end
    waiting = wait
    wait:ContinueOnLoad(function()
        waiting = nil
        Draw(bags)
    end)
end

-- The search or the filter changed: only whether each item matches
function ns.UpdateMatches()
    for _, b in ipairs(shown) do
        ns.UpdateMatch(b, V.search)
        ShowMatches(b)
    end
end

function ns.UpdateCooldowns()
    for _, b in ipairs(shown) do
        if not b.tbSaved then b:UpdateCooldown(b:HasItem()) end
    end
end

-- The rarities and types of the items shown (the filter menu)
function ns.ShownItems()
    local present = { quality = {}, type = {} }
    for _, b in ipairs(shown) do
        local id, quality = ns.ItemOf(b)
        if id then
            if quality then present.quality[quality] = true end
            local classID = select(6, C_Item.GetItemInfoInstant(id))
            if classID then present.type[classID] = true end
        end
    end
    return present
end
