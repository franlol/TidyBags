-------------------------------------------------------------------------------
-- TidyBags - The bags window
--
--   header : title (whose bags), search, characters, bank, bag slots, sort,
--            filter, close
--   row    : the bag slots row (Row.lua)
--   items  : the grid and its sections (Grid.lua)
--   footer : free slots, authenticator button, tracked currencies, money;
--            a saved bank's age
-- Every layout draws from one description of the view (View.lua): the
-- character in play's bags, another character's, a bank (live at a banker,
-- saved anywhere else) or the Warband bank all go through the same code.
-- Two looks: Flaty (flat, LibFlatyUI theme) and Blizzard (the game's frame
-- and buttons).
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L
local V = ns.view

local UI = LibStub("LibFlatyUI-1.0"):New({ accent = ns.ACCENT })
local T = UI.theme
local BUTTON = ns.BUTTON

ns.BANK_ICON = "Interface\\Icons\\INV_SideTab_Bank_c60"
local WARBAND_ICON = "Interface\\Icons\\UI_Warbands"

local W = CreateFrame("Frame", "TidyBagsFrame", UIParent)
W:Hide()
W:SetFrameStrata("MEDIUM")
W:SetToplevel(true)
W:SetMovable(true)
W:SetClampedToScreen(true)
ns.window = W

local function Close() ns.CloseBags() end

-------------------------------------------------------------------------------
-- Dragging (from the frame's background)
-------------------------------------------------------------------------------
local function DragStart()
    if not ns.P.locked then W:StartMoving() end
end
-- The window is held by its top right corner, so it grows and shrinks
-- downwards (and to the left) without its top moving
local function Anchor()
    local pos = ns.P.pos
    W:ClearAllPoints()
    W:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x, pos.y)
end

local function SaveCorner()
    local right, top = W:GetRight(), W:GetTop()
    if not right or not top then return end
    ns.P.pos = { point = "TOPRIGHT", rel = "BOTTOMLEFT", x = right, y = top }
end

local function DragStop()
    W:StopMovingOrSizing()
    SaveCorner()
    Anchor()
end
local function Draggable(f)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", DragStart)
    f:SetScript("OnDragStop", DragStop)
end

-------------------------------------------------------------------------------
-- Frame: the two looks
-------------------------------------------------------------------------------
local flat = CreateFrame("Frame", nil, W, "BackdropTemplate")
flat:SetAllPoints()
Draggable(flat)
flat.title = UI.Text(flat, "", T.titleFont)
flat.title:SetPoint("TOPLEFT", 10, -12)
flat.close = UI.IconButton(flat, "close", 20, Close)
flat.close:SetPoint("TOPRIGHT", -8, -8)

local blizz = CreateFrame("Frame", nil, W, "PortraitFrameFlatTemplate")
blizz:SetAllPoints()
Draggable(blizz)
blizz:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Bag_08")
blizz.CloseButton:SetScript("OnClick", Close)

local content = CreateFrame("Frame", nil, W)
content:SetAllPoints()
content:SetFrameLevel(blizz:GetFrameLevel() + 5)

-- what Row.lua and Grid.lua draw in
ns.win = {
    UI = UI, T = T, content = content,
    bar = CreateFrame("Frame", nil, content),
    grid = CreateFrame("Frame", nil, content),
}

-- the description of the last layout (View.lua)
ns.current = nil

-------------------------------------------------------------------------------
-- Header tools: one button per action, drawn flat or bare (Blizzard)
-------------------------------------------------------------------------------
local tools = {}
local function Tool(icon, tip, onClick)
    local b = CreateFrame("Button", nil, content, "BackdropTemplate")
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.SetIcon = function(self, tex)
        if C_Texture.GetAtlasInfo(tex) then self.icon:SetAtlas(tex) else self.icon:SetTexture(tex) end
    end
    b:SetIcon(icon)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(b.icon)
    b.hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        if self.flat then self:SetBackdropBorderColor(unpack(T.accent)) end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(type(tip) == "function" and tip() or tip, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        if self.flat then self:SetBackdropBorderColor(unpack(self.active and T.accent or T.border)) end
        GameTooltip:Hide()
    end)
    tools[#tools + 1] = b
    return b
end

local function StyleTool(b, isFlat)
    b.flat = isFlat
    b.icon:ClearAllPoints()
    if isFlat then
        b:SetSize(20, 20)
        UI.Backdrop(b, T.button)
        b.icon:SetPoint("TOPLEFT", 3, -3)
        b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    else
        b:SetSize(24, 24)
        b:ClearBackdrop()
        b.icon:SetAllPoints()
    end
end

-- Sort: Blizzard's sorting of what is shown (live only); right click on the
-- bags: the backpack's cleanup options
local sortTool = Tool("bags-button-autosort-up", function()
    return V.place == "bank" and BAG_CLEANUP_BANK or BAG_CLEANUP_BAGS
end, function(self, button)
    local sort = ns.current and ns.current.sort
    if not sort then return end
    if button == "RightButton" then
        if sort == "bags" then
            MenuUtil.CreateContextMenu(self, function(_, root)
                ContainerFrame_AddButtons_BagCleanup(root, Enum.BagIndex.Backpack)
            end)
        end
        return
    end
    PlaySound(SOUNDKIT.UI_BAG_SORTING_01)
    if sort == "bank" then C_Container.SortBank(Enum.BankType.Character) else C_Container.SortBags() end
end)

local bagsTool = Tool("Interface\\Icons\\INV_Misc_Bag_08", function() return L["Bag slots"] end, function()
    ns.P.bagBar = not ns.P.bagBar
    ns.ApplyAll()
end)

-- The view changes: the game's search only covers the live items
local function ShowView()
    C_Container.SetItemSearch(V.IsLive() and V.search or "")
    ns.Refresh()
end

-- Bank: the bank of the character shown, pressed while shown. The Warband
-- bank has no bags: there it stays pressed.
local bankTool = Tool(ns.BANK_ICON, BANK, function()
    if V.IsWarband() then return end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    V.place = V.place == "bank" and "bags" or "bank"
    ShowView()
end)
-- pressed in the Blizzard look: the game's checked highlight on a button
bankTool.checked = bankTool:CreateTexture(nil, "OVERLAY")
bankTool.checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
bankTool.checked:SetBlendMode("ADD")
bankTool.checked:SetAllPoints(bankTool.icon)
-- the matches of the search and filter on the other side (bank or bags)
bankTool.badge = bankTool:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
bankTool.badge:SetPoint("BOTTOMRIGHT", bankTool, "BOTTOMRIGHT", 4, -3)

local function PaintBankTool()
    local on = V.place == "bank"
    bankTool.active = on
    bankTool.checked:SetShown(on and not bankTool.flat)
    if bankTool.flat then
        bankTool:SetBackdropBorderColor(unpack(on and T.accent or T.border))
        bankTool.badge:SetTextColor(unpack(T.accent))
    else
        bankTool.badge:SetTextColor(1, 0.82, 0)
    end
end

-- Characters: whose bags to see; the Warband bank last, once seen
local function ShowCharacter(key)
    V.viewing = key
    if key == ns.WARBAND then V.place = "bank" end
    ShowView()
end
local function CharLabel(key)
    if key == ns.WARBAND then return NORMAL_FONT_COLOR:WrapTextInColorCode(ns.WarbandName()) end
    local data = ns.CharData(key)
    local c = data and RAID_CLASS_COLORS[data.class]
    local name = data and data.name or key
    return c and c:WrapTextInColorCode(name) or name
end
local function PickList()
    local list = {}
    for _, key in ipairs(ns.Characters()) do list[#list + 1] = key end
    if ns.BankData(ns.WARBAND) then list[#list + 1] = ns.WARBAND end
    return list
end
local charTool = Tool("classicon-warrior", function() return L["Characters"] end, function(self)
    local current = V.Owner()
    if ns.P.style == "flaty" then
        local items = {}
        for _, key in ipairs(PickList()) do items[#items + 1] = { key, CharLabel(key) } end
        UI.Menu(self, items, ShowCharacter)
    else
        MenuUtil.CreateContextMenu(self, function(_, root)
            for _, key in ipairs(PickList()) do
                root:CreateRadio(CharLabel(key), function() return key == current end, ShowCharacter, key)
            end
        end)
    end
end)

-- Filter: the game's menu with the item filter (Filter.lua); while one is
-- on, the button looks pressed (Blizzard) or has the accent border (Flaty)
local filterTool = Tool("Map-Filter-Button", function() return L["Filter"] end, function(self, button)
    if button == "LeftButton" then ns.FilterMenu(self, ns.ShownItems()) end
end)
-- a left press on it is not a click outside the menu (the game's rule for
-- dropdown buttons), so its click can close the menu
function filterTool:HandlesGlobalMouseEvent(button, event)
    return event == "GLOBAL_MOUSE_DOWN" and button == "LeftButton"
end

local function PaintFilterTool()
    local on = ns.FilterActive()
    filterTool.active = on
    filterTool:SetIcon(on and "Map-Filter-Button-down" or "Map-Filter-Button")
    if filterTool.flat then filterTool:SetBackdropBorderColor(unpack(on and T.accent or T.border)) end
end

-------------------------------------------------------------------------------
-- Search: the game's item search on live items (it also greys items in
-- Blizzard's frames), the item names on saved ones
-------------------------------------------------------------------------------
V.search = ""

-- The bank button's count: while searching or filtering, the saved items
-- that match on the side not shown (the bank from the bags, the bags from
-- the bank)
local function UpdateBadge()
    local n = 0
    if (V.search ~= "" or ns.FilterActive()) and not V.IsWarband() then
        local other
        if V.place == "bags" then other = ns.BankData(V.Owner()) else other = ns.CharData(V.Owner()) end
        for _, bag in pairs(other and other.bags or {}) do
            for _, item in pairs(bag.items) do
                if ns.SavedMatches(item, V.search) then n = n + 1 end
            end
        end
    end
    bankTool.badge:SetText(n > 0 and n or "")
end

local function OnSearch(text)
    V.search = text or ""
    if V.IsLive() then
        C_Container.SetItemSearch(V.search)
    else
        ns.UpdateMatches()
    end
    UpdateBadge()
end

local flatSearch = UI.SearchBox(content, SEARCH, OnSearch)
local blizzSearch = CreateFrame("EditBox", "TidyBagsSearchBox", content, "BagSearchBoxTemplate")
blizzSearch:SetHeight(20)
blizzSearch:HookScript("OnTextChanged", function(self) OnSearch(self:GetText()) end)

-------------------------------------------------------------------------------
-- Footer
-------------------------------------------------------------------------------
local freeText = UI.Text(content, "", "GameFontHighlightSmall")
-- a saved bank: how old it is
local savedText = UI.Text(content, "", "GameFontDisableSmall")

local money = CreateFrame("Frame", nil, content)
money:SetSize(120, 16)
money.text = UI.Text(money, "", "GameFontHighlightSmall")
money.text:SetPoint("RIGHT")
money.text:SetJustifyH("RIGHT")
money:EnableMouse(true)
money:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(MONEY, 1, 1, 1)
    local total = 0
    for _, key in ipairs(ns.Characters()) do
        local data = ns.CharData(key)
        if data and data.money then
            local c = RAID_CLASS_COLORS[data.class]
            GameTooltip:AddDoubleLine(data.name, GetMoneyString(data.money, true),
                c and c.r or 1, c and c.g or 1, c and c.b or 1, 1, 1, 1)
            total = total + data.money
        end
    end
    local warband = ns.BankData(ns.WARBAND)
    if warband and warband.money and warband.money > 0 then
        GameTooltip:AddDoubleLine(ns.WarbandName(), GetMoneyString(warband.money, true), 1, 0.82, 0, 1, 1, 1)
        total = total + warband.money
    end
    GameTooltip:AddDoubleLine(L["Total"], GetMoneyString(total, true), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:Show()
end)
money:SetScript("OnLeave", GameTooltip_Hide)

-- the backpack's extra slots, unlocked with an authenticator
local auth = CreateFrame("Button", nil, content)
auth:SetSize(18, 18)
auth.icon = auth:CreateTexture(nil, "ARTWORK")
auth.icon:SetAllPoints()
auth.icon:SetAtlas("bags-icon-addauthenticator")
auth:SetHighlightAtlas("bags-icon-addauthenticator", "ADD")
auth:SetScript("OnClick", function() StaticPopup_Show("BACKPACK_INCREASE_SIZE") end)
auth:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(BACKPACK_AUTHENTICATOR_INCREASE_SIZE, 1, 1, 1)
    GameTooltip:Show()
end)
auth:SetScript("OnLeave", GameTooltip_Hide)

-- the currencies tracked in the backpack
local currencies = {}
local function Currency(i)
    local c = currencies[i]
    if not c then
        c = CreateFrame("Frame", nil, content)
        c:SetSize(40, 16)
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(14, 14)
        c.icon:SetPoint("RIGHT")
        c.text = UI.Text(c, "", "GameFontHighlightSmall")
        c.text:SetPoint("RIGHT", c.icon, "LEFT", -2, 0)
        c:EnableMouse(true)
        c:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetCurrencyByID(self.id)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        currencies[i] = c
    end
    return c
end

-- Free slots of the grid's bags (a section apart shows its own, one in the
-- grid counts here), money; the character in play's bags also show the
-- authenticator and currencies
local function UpdateFooter(d)
    local free = 0
    for _, bag in ipairs(d.grid) do
        if ns.BagShown(bag) then free = free + d.src:Free(bag) end
    end
    for _, sec in ipairs(d.sections) do
        if sec.mode == "together" and ns.BagShown(sec.bag) then free = free + d.src:Free(sec.bag) end
    end
    ns.UpdateSectionFree(d)
    freeText:SetFormattedText(L["%d free"], free)
    freeText:SetShown(d.seen)
    savedText:SetText(d.savedTime and L["Saved %s ago"]:format(ns.SavedAgo(d.savedTime)) or "")
    money.text:SetText(GetMoneyString(d.money, true))
    auth:SetShown(d.mine and not IsAccountSecured())

    -- currencies, right to left before the money
    local anchor, n = money, 0
    if d.mine then
        for i = 1, 10 do
            local info = C_CurrencyInfo.GetBackpackCurrencyInfo(i)
            if not info then break end
            n = i
            local c = Currency(i)
            c.id = info.currencyTypesID
            c.icon:SetTexture(info.iconFileID)
            c.text:SetText(BreakUpLargeNumbers(info.quantity))
            c:SetWidth(c.text:GetStringWidth() + 18)
            c:ClearAllPoints()
            c:SetPoint("RIGHT", anchor, anchor == money and "RIGHT" or "LEFT", anchor == money and -money.text:GetStringWidth() - 10 or -8, 0)
            c:Show()
            anchor = c
        end
    end
    for i = n + 1, #currencies do currencies[i]:Hide() end
end

-------------------------------------------------------------------------------
-- Layout
-------------------------------------------------------------------------------
local PAD = 10
-- the style the header tools and frame were last drawn in
local styled
-- the place of the last live layout ("bags", "bank"), false: saved
local laidOutLive = false

-- The view described again (the row and footer read it)
local function Describe()
    ns.current = V.Build()
    return ns.current
end

local function Header(d, isFlat)
    flat:SetShown(isFlat)
    blizz:SetShown(not isFlat)
    flatSearch:SetShown(isFlat)
    blizzSearch:SetShown(not isFlat)
    if styled ~= ns.P.style then
        styled = ns.P.style
        for _, b in ipairs(tools) do StyleTool(b, isFlat) end
        if isFlat then UI.Backdrop(flat, T.window, T.windowBorder) end
    end

    local name = d.name
    if d.warband then
        charTool:SetIcon(WARBAND_ICON)
    else
        charTool:SetIcon("classicon-" .. (d.class or "warrior"):lower())
        if d.place == "bank" then name = name .. " · " .. BANK end
    end
    PaintFilterTool()
    PaintBankTool()
    UpdateBadge()
    sortTool:SetEnabled(d.sort ~= nil)
    sortTool:SetAlpha(d.sort and 1 or 0.4)

    local list = { charTool, bankTool, bagsTool, sortTool, filterTool }
    local box = isFlat and flatSearch or blizzSearch
    if isFlat then
        flat.title:SetText(name)
        local c = d.class and RAID_CLASS_COLORS[d.class] or NORMAL_FONT_COLOR
        flat.title:SetTextColor(c.r, c.g, c.b)
        local x = -32
        for _, b in ipairs(list) do
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", W, "TOPRIGHT", x, -8)
            x = x - 24
        end
        box:ClearAllPoints()
        box:SetPoint("TOPRIGHT", W, "TOPRIGHT", x - 4, -8)
        box:SetSize(120, 20)
    else
        blizz:SetTitle(name)
        local x = -10
        for _, b in ipairs(list) do
            b:ClearAllPoints()
            b:SetPoint("TOPRIGHT", W, "TOPRIGHT", x, -30)
            x = x - 28
        end
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", W, "TOPLEFT", 64, -32)
        box:SetPoint("RIGHT", list[#list], "LEFT", -8, 0)
    end
end

function ns.Layout()
    local P = ns.P
    local d = Describe()
    local isFlat = P.style == "flaty"
    local size, gap = P.size, P.spacing
    local step, s = size + gap, size / BUTTON
    laidOutLive = d.live and d.place

    local top = isFlat and 36 or 62
    top = top + ns.LayoutRow(d, PAD, top, step, s)
    local height = ns.LayoutGrid(d, d.columns, step, s, gap)
    local grid = ns.win.grid
    grid:ClearAllPoints()
    grid:SetPoint("TOPLEFT", W, "TOPLEFT", PAD, -top)

    -- the window keeps at least the bags' width (a bank has its own columns)
    local width = math.max(d.columns * step - gap, P.columns * step - gap, isFlat and 348 or 372) + 2 * PAD
    local bottom = top + height + 10
    freeText:ClearAllPoints()
    freeText:SetPoint("TOPLEFT", W, "TOPLEFT", PAD, -bottom - 2)
    auth:ClearAllPoints()
    auth:SetPoint("LEFT", freeText, "RIGHT", 6, 0)
    savedText:ClearAllPoints()
    savedText:SetPoint("LEFT", freeText, "RIGHT", 8, 0)
    money:ClearAllPoints()
    money:SetPoint("TOPRIGHT", W, "TOPRIGHT", -PAD, -bottom)

    W:SetSize(width, bottom + 16 + PAD)
    if W:GetScale() ~= P.scale / 100 then W:SetScale(P.scale / 100) end
    Anchor()
    -- a place saved by another corner (the default, older settings): the
    -- same place, held by the top right corner from now on
    if P.pos.point ~= "TOPRIGHT" or P.pos.rel ~= "BOTTOMLEFT" then
        SaveCorner()
        Anchor()
    end

    Header(d, isFlat)
    ns.UpdateRow(d)
    UpdateFooter(d)
end

-- The row and the footer again (items moved, money changed)
local function UpdateEdges()
    local d = Describe()
    ns.UpdateRow(d)
    UpdateFooter(d)
end

-------------------------------------------------------------------------------
-- Updates. Closed, only what changed is noted, so opening again updates
-- only that. all: everything (settings, bags swapped, quests, vendor, ...)
-------------------------------------------------------------------------------
local stale = { all = true, bags = {}, search = false, cooldown = false }
-- the bags changed since the last update (BAG_UPDATE), handled together
-- once the game has sent them all (BAG_UPDATE_DELAYED)
local dirty = {}

function ns.Stale()
    stale.all = true
end

local function Fresh()
    stale.all, stale.search, stale.cooldown = false, false, false
    wipe(stale.bags)
end

function ns.Refresh()
    if not W:IsShown() then return ns.Stale() end
    wipe(dirty)
    Fresh()
    ns.Layout()
    ns.UpdateItems()
end

-- An opening shows the character in play's bags: drawn again only when the
-- last layout was something else, or what it holds changed
local function Reopen()
    if stale.all or laidOutLive ~= "bags" or ns.SizesChanged(ns.LaidOutBags()) then return ns.Refresh() end
    if next(stale.bags) then ns.UpdateItems(CopyTable(stale.bags)) end
    if stale.search then ns.UpdateMatches() end
    if stale.cooldown then ns.UpdateCooldowns() end
    Fresh()
    UpdateEdges()
end

local function UpdateDirty()
    if not next(dirty) then return end
    if ns.SizesChanged(dirty) then return ns.Refresh() end
    local bags = CopyTable(dirty)
    wipe(dirty)
    ns.UpdateItems(bags)
    UpdateEdges()
end

-- The filter changed (Filter.lua): the items' matches again
function ns.FilterChanged()
    PaintFilterTool()
    UpdateBadge()
    if W:IsShown() then ns.UpdateMatches() end
end

-- A bank was saved (at a banker) or the banker closed: a bank shown follows
-- (the live one updates its own items: only its row and footer then; all of
-- it going live or back to saved), else the bank button's count
function ns.BankChanged()
    if not W:IsShown() then return end
    if V.place ~= "bank" or not (V.IsMine() or V.IsWarband()) then return UpdateBadge() end
    if V.IsLive() and laidOutLive == "bank" then
        UpdateEdges()
    else
        ns.Refresh()
    end
end

-------------------------------------------------------------------------------
-- Opening and closing follow Blizzard's bags (Blizzard.lua)
-------------------------------------------------------------------------------
function ns.SetOpen(open)
    if open == W:IsShown() then return end
    if open then
        V.Reset()
        W.openedAt = GetTime()
        W:Show()
    else
        W:Hide()
    end
end

W:SetScript("OnShow", function()
    PlaySound(SOUNDKIT.IG_BACKPACK_OPEN)
    Reopen()
end)
W:SetScript("OnHide", function()
    PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE)
    flatSearch.edit:SetText("")
    flatSearch.edit:ClearFocus()
    -- the filter goes with the search
    if ns.FilterActive() then
        ns.ClearFilter()
        PaintFilterTool()
        stale.search = true
    end
    ns.FocusBag(nil)
    V.Reset()
end)

local events = {
    BAG_UPDATE = "bag", BAG_UPDATE_DELAYED = "dirty",
    BAG_CONTAINER_UPDATE = "all", PLAYER_ACCOUNT_SECURED = "all",
    INVENTORY_SEARCH_UPDATE = "search", QUEST_ACCEPTED = "items", UNIT_QUEST_LOG_CHANGED = "items",
    BAG_NEW_ITEMS_UPDATED = "items", MERCHANT_SHOW = "items", MERCHANT_CLOSED = "items",
    ITEM_LOCK_CHANGED = "lock", BAG_UPDATE_COOLDOWN = "cooldown",
    PLAYER_MONEY = "footer", CURRENCY_DISPLAY_UPDATE = "footer",
}

local function Note(event, what, a, b)
    if what == "bag" then
        if a and ns.LaidOut(a) then stale.bags[a] = true end
    elseif what == "all" then
        stale.all = true
    elseif what == "items" then
        if event ~= "UNIT_QUEST_LOG_CHANGED" or a == "player" then stale.all = true end
    elseif what == "search" then
        stale.search = true
    elseif what == "lock" then
        if b and ns.LaidOut(a) then stale.bags[a] = true end
    elseif what == "cooldown" then
        stale.cooldown = true
    end
end

local function OnEvent(_, event, a, b)
    local what = events[event]
    if not W:IsShown() then return Note(event, what, a, b) end
    -- saved items don't change; the money of the character in play shows
    -- on its saved bank too
    if not V.IsLive() then
        if what == "footer" then UpdateEdges() end
        return
    end
    if what == "bag" then
        if a and ns.LaidOut(a) then dirty[a] = true end
    elseif what == "dirty" then
        UpdateDirty()
    elseif what == "all" then
        ns.Refresh()
    elseif what == "search" then
        ns.UpdateMatches()
    elseif what == "items" then
        if event ~= "UNIT_QUEST_LOG_CHANGED" or a == "player" then ns.UpdateItems() end
    elseif what == "lock" then
        if b then
            local slots = ns.LiveButtons()[a]
            local button = slots and slots[b]
            if button and button:IsShown() then ns.UpdateLock(button) end
        else
            -- a bag slot (an inventory slot)
            UpdateEdges()
        end
    elseif what == "cooldown" then
        ns.UpdateCooldowns()
    else
        UpdateEdges()
    end
end

-- Every bag's buttons, made at login so the first opening has none to make
local function Prebuild()
    local bags = ns.AllBags()
    bags[#bags + 1] = ns.KEYRING
    for _, bag in ipairs(bags) do
        for slot = 1, (V.live:Slots(bag)) do ns.LiveButton(bag, slot, ns.win.grid) end
    end
end

ns.Module(function()
    Prebuild()
    for event in pairs(events) do
        if C_EventUtils.IsEventValid(event) then W:RegisterEvent(event) end
    end
    W:SetScript("OnEvent", OnEvent)
end, function()
    ns.Refresh()
end)
