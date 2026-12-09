-------------------------------------------------------------------------------
-- TidyBags - The bag slots row
--
-- One button per bag of the view (ns.view.Build): the equipped bags, or the
-- bank and the bags in its bag slots. Hover: the bag's tooltip, and its
-- slots stand out in the grid. Click: shows or hides the bag's slots. Live,
-- the game's own actions too: an item on the cursor goes into the bag, a bag
-- drags out of its slot, right click opens the game's bag options.
-------------------------------------------------------------------------------

local _, ns = ...

local bar = ns.win.bar
local buttons = {}      -- [bagID] = its button
local BACKPACK = Enum.BagIndex.Backpack
local BANK_SLOTS = Enum.BagIndex.Characterbanktab

local EMPTY_BAG = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
local BACKPACK_ICON = "Interface\\Buttons\\Button-Backpack-Up"
local KEY_ICON = "Interface\\Icons\\INV_Misc_Key_03"

local function Live() return ns.current and ns.current.live end

local function InvSlot(bag)
    return C_Container.ContainerIDToInventoryID(bag)
end

local function Enter(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local bag, slot = self.bag, self.bankSlot
    if bag == ns.KEYRING then
        GameTooltip:SetText(KEYRING, 1, 1, 1)
    elseif bag == BACKPACK then
        GameTooltip:SetText(BACKPACK_TOOLTIP, 1, 1, 1)
    elseif slot == 1 then
        GameTooltip:SetText(BANK, 1, 1, 1)
    elseif Live() and slot then
        if not GameTooltip:SetBagItem(BANK_SLOTS, slot) then GameTooltip:SetText(BANK_BAG, 1, 1, 1) end
    elseif Live() then
        if not GameTooltip:SetInventoryItem("player", InvSlot(bag)) then
            GameTooltip:SetText(bag == ns.REAGENT_BAG and EQUIP_CONTAINER_REAGENT or EQUIP_CONTAINER, 1, 1, 1)
        end
    elseif self.link then
        GameTooltip:SetHyperlink(self.link)
    else
        GameTooltip:SetText(slot and BANK_BAG or bag == ns.REAGENT_BAG and EQUIP_CONTAINER_REAGENT
            or EQUIP_CONTAINER, 1, 1, 1)
    end
    GameTooltip:Show()
    ns.FocusBag(bag)
end

-- The focus stays while the cursor crosses the gaps between the slots (the
-- row takes the motion there, clicks pass through) and ends when it leaves
-- the row
local function Leave()
    GameTooltip:Hide()
    if not bar:IsMouseOver() then ns.FocusBag(nil) end
end
bar:EnableMouseMotion(true)
bar:SetScript("OnLeave", function(self)
    if not self:IsMouseOver() then ns.FocusBag(nil) end
end)

-- The bag item in the bag slot to the cursor, or the cursor's item into it
-- (the game's own action for a bag slot)
local function PickupBag(self)
    local bag, slot = self.bag, self.bankSlot
    if slot then
        if slot > 1 then C_Container.PickupContainerItem(BANK_SLOTS, slot) end
    elseif bag ~= BACKPACK and bag ~= ns.KEYRING then
        PickupBagFromSlot(InvSlot(bag))
    end
end

local function Click(self, button)
    local bag, slot = self.bag, self.bankSlot
    if Live() then
        if CursorHasItem() then
            if slot then PickupBag(self)
            elseif bag == ns.KEYRING then PutKeyInKeyRing()
            elseif bag == BACKPACK then PutItemInBackpack()
            else PutItemInBag(InvSlot(bag)) end
            return
        elseif button == "RightButton" then
            -- the game's bag options are for the player's bags
            if not slot and bag ~= ns.KEYRING then
                MenuUtil.CreateContextMenu(self, function(_, root)
                    ContainerFrame_AddButtons_BagFilters(root, bag)
                    ContainerFrame_AddButtons_BagCleanup(root, bag)
                end)
            end
            return
        end
    end
    if button == "LeftButton" then
        ns.P.hiddenBags[bag] = ns.BagShown(bag) or nil
        ns.ApplyAll()
    end
end

local function Drag(self)
    if Live() then PickupBag(self) end
end

local function Button(bag)
    local b = buttons[bag]
    if not b then
        b = CreateFrame("ItemButton", "TidyBagsBagSlot" .. bag, bar)
        b.bag = bag
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnEnter", Enter)
        b:SetScript("OnLeave", Leave)
        b:SetScript("OnClick", Click)
        b:SetScript("OnDragStart", Drag)
        b:SetScript("OnReceiveDrag", Click)
        buttons[bag] = b
    end
    return b
end

-- The style's look on a bag slot button, the size of the item slots. Flaty:
-- the bare icon, no border. Blizzard: shown bags get the highlight its bag
-- bar puts on an open bag. Hidden: the game's search dimming, as its bag bar
-- does with a bag that does not match
local function PaintBag(b, on)
    local isFlat = ns.P.style == "flaty"
    ns.Paint(b, true)
    if isFlat then
        b.tbEdge:Hide()
        b.icon:SetAllPoints()
    end
    if not b.tbChecked then
        b.tbChecked = b:CreateTexture(nil, "OVERLAY", nil, 1)
        b.tbChecked:SetAllPoints()
        b.tbChecked:SetAtlas("ui-hud-actionbar-iconframe-bags")
    end
    b.tbChecked:SetShown(on and not isFlat)
    b:SetMatchesSearch(on)
end

-- The row's buttons in place: the height it takes (0: hidden)
function ns.LayoutRow(d, left, top, step, s)
    local shown = {}
    for i, r in ipairs(d.row) do
        local b = Button(r.bag)
        b.bankSlot = r.bankSlot
        shown[b] = true
        b:SetScale(s)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) * step / s, 0)
    end
    for _, b in pairs(buttons) do b:SetShown(shown[b] == true) end
    if not ns.P.bagBar or #d.row == 0 then
        bar:Hide()
        return 0
    end
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", ns.window, "TOPLEFT", left, -top)
    bar:SetSize(#d.row * step, ns.P.size)
    bar:Show()
    return ns.P.size + 8
end

-- Icons and free slots (live only, as the game's bag bar; the keyring's
-- also saved)
function ns.UpdateRow(d)
    local src = d.src
    for _, r in ipairs(d.row) do
        local bag, slot = r.bag, r.bankSlot
        local b = Button(bag)
        b.link = not d.live and src:BagLink(bag) or nil
        local icon
        if bag == ns.KEYRING then icon = KEY_ICON
        elseif bag == BACKPACK then icon = BACKPACK_ICON
        elseif slot == 1 then icon = ns.BANK_ICON
        else icon = src:BagIcon(bag, slot) end
        local free
        if bag == ns.KEYRING or (d.live and src:Slots(bag) > 0) then free = src:Free(bag) end
        SetItemButtonTexture(b, icon or EMPTY_BAG)
        SetItemButtonCount(b, free)
        if free then b.Count:SetText(free) b.Count:Show() end
        PaintBag(b, ns.BagShown(bag))
    end
end

-- Made at load, so the first opening has none to make
for _, bag in ipairs(ns.AllBags()) do Button(bag) end
Button(ns.KEYRING)
