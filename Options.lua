-------------------------------------------------------------------------------
-- TidyBags - Options window (LibFlatyUI-1.0)
--
--   Look       : style, columns, item size, spacing, scale, window
--   Items      : item level, quality border, junk, the reagent bag, sorting
--   Characters : tooltip counts, saved characters
--   General    : minimap button, language
--   Profiles   : profiles, export / import
-- "Bags" (header) opens the bags, to see every change at once.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.L

local UI = LibStub("LibFlatyUI-1.0"):New({ accent = ns.ACCENT })
ns.UI = UI
UI.OnChange = function() UI.RefreshAll() end
UI.Translate(L)

local win
local Build   -- builds the window (below)

-- getter / setter of a profile setting; every change is applied
local function Bind(key)
    return function() return ns.P[key] end,
        function(v)
            ns.P[key] = v
            ns.ApplyAll()
        end
end
local function Count(v) return ("%d"):format(v) end
local function Pct(v) return ("%d%%"):format(v) end

-- Off: everything is the game's, and these options are greyed out.
-- O(opts) adds that to a control's options (a new table for each control)
local function On() return ns.P.enabled end
local function O(opts)
    opts = opts or {}
    local extra = opts.enableIf
    opts.enableIf = extra and function() return On() and extra() end or On
    return opts
end

-------------------------------------------------------------------------------
-- Look
-------------------------------------------------------------------------------
local function BuildLook(container)
    local page = UI.Page(container, 2)

    local card = page:Add(1, UI.Card(page.content, "TidyBags", L["Off: the game's own bags."]))
    card:Add(UI.Switch(card, L["Enabled"], function() return ns.P.enabled end, function(v)
        ns.P.enabled = v
        ns.ApplyAll()
    end))

    card = page:Add(1, UI.Card(page.content, L["Style"]))
    local g, s = Bind("style")
    card:Add(UI.Segmented(card, nil, { { "flaty", "Flaty" }, { "blizzard", "Blizzard" } }, g, s, O()))

    card = page:Add(1, UI.Card(page.content, L["Size"]))
    g, s = Bind("columns")
    card:Add(UI.Slider(card, L["Columns"], 6, 36, 1, g, s, O({ format = Count })))
    g, s = Bind("size")
    card:Add(UI.Slider(card, L["Item size"], 24, 56, 1, g, s, O({ format = UI.px })))
    g, s = Bind("spacing")
    card:Add(UI.Slider(card, L["Spacing"], 0, 12, 1, g, s, O({ format = UI.px })))
    g, s = Bind("scale")
    card:Add(UI.Slider(card, L["Scale"], 50, 150, 5, g, s, O({ format = Pct })))

    card = page:Add(2, UI.Card(page.content, L["Window"]))
    g, s = Bind("bagBar")
    card:Add(UI.Check(card, L["Bag slots"], g, s, O()))
    g, s = Bind("locked")
    card:Add(UI.Check(card, L["Lock position"], g, s, O()))
    card:Add(UI.Buttons(card, {
        { L["Reset position"], function()
            ns.P.pos = ns.Copy(ns.defaults.pos)
            ns.ApplyAll()
        end, "danger", confirm = true },
    }, O()))

    page:Layout()
end

-------------------------------------------------------------------------------
-- Items
-------------------------------------------------------------------------------
-- getter / setter of a game setting saved by the server: the new value
-- reads back a moment later, so the check shows the clicked value until it
-- does (or for 2 s at most), then the window is refreshed
local pending = {}
local function GameSetting(get, set)
    return function()
        if pending[get] ~= nil then return pending[get] end
        return C_Container[get]()
    end, function(v)
        pending[get] = v
        C_Container[set](v)
        local tries = 20
        C_Timer.NewTicker(0.1, function(ticker)
            tries = tries - 1
            if C_Container[get]() == v or tries == 0 then
                pending[get] = nil
                ticker:Cancel()
                UI.RefreshAll()
            end
        end, 20)
    end
end
local function BuildItems(container)
    local page = UI.Page(container, 2)

    local card = page:Add(1, UI.Card(page.content, L["Items"]))
    local g, s = Bind("ilvl")
    card:Add(UI.Check(card, L["Item level"], g, s, O()))
    g, s = Bind("quality")
    card:Add(UI.Check(card, L["Quality border"], g, s, O()))
    g, s = Bind("junk")
    card:Add(UI.Check(card, L["Grey out junk"], g, s, O()))

    card = page:Add(1, UI.Card(page.content, L["Reagent bag"]))
    g, s = Bind("reagents")
    card:Add(UI.Segmented(card, nil, {
        { "separate", L["Separate"] }, { "together", L["With the rest"] },
    }, g, s, O()))

    card = page:Add(1, UI.Card(page.content, L["Keyring"]))
    g, s = Bind("keyring")
    card:Add(UI.Segmented(card, nil, {
        { "separate", L["Separate"] }, { "together", L["With the rest"] },
    }, g, s, O({ enableIf = ns.KeyringOn })))

    -- the game's own settings (every character)
    card = page:Add(2, UI.Card(page.content, L["Sorting"], L["Game settings, for every character."]))
    card:Add(UI.Check(card, L["Sort from right to left"], GameSetting("GetSortBagsRightToLeft", "SetSortBagsRightToLeft")))
    card:Add(UI.Check(card, L["Loot into the leftmost bag"], GameSetting("GetInsertItemsLeftToRight", "SetInsertItemsLeftToRight")))

    page:Layout()
end

-------------------------------------------------------------------------------
-- Texts: the same card for each text on the items
-------------------------------------------------------------------------------
local POINTS = function()
    return {
        { "TOPLEFT", L["Top left"] }, { "TOP", L["Top"] }, { "TOPRIGHT", L["Top right"] },
        { "LEFT", L["Left"] }, { "CENTER", L["Center"] }, { "RIGHT", L["Right"] },
        { "BOTTOMLEFT", L["Bottom left"] }, { "BOTTOM", L["Bottom"] }, { "BOTTOMRIGHT", L["Bottom right"] },
    }
end
local OUTLINES = function()
    return { { "", L["None"] }, { "OUTLINE", L["Thin"] }, { "THICKOUTLINE", L["Thick"] } }
end

local function TextCard(page, col, key, title, extra)
    local enableIf = O({ enableIf = extra }).enableIf
    local card = page:Add(col, UI.Card(page.content, title))
    local function Get(k) return function() return ns.P.texts[key][k] end end
    local function Set(k) return function(v) ns.P.texts[key][k] = v ns.ApplyAll() end end
    card:Add(UI.Dropdown(card, L["Font"], function() return UI.MediaList("font") end,
        function() return UI.ResolveMedia(ns.P.texts[key].font) end, Set("font"), { enableIf = enableIf }))
    card:Add(UI.Slider(card, L["Size"], 6, 32, 1, Get("size"), Set("size"), { format = UI.px, enableIf = enableIf }))
    card:Add(UI.Segmented(card, L["Outline"], OUTLINES(), Get("outline"), Set("outline"), { enableIf = enableIf }))
    card:Add(UI.Dropdown(card, L["Position"], POINTS, Get("point"), Set("point"), { enableIf = enableIf }))
    card:Add(UI.Slider(card, L["X offset"], -20, 20, 1, Get("x"), Set("x"), { format = UI.px, enableIf = enableIf }))
    card:Add(UI.Slider(card, L["Y offset"], -20, 20, 1, Get("y"), Set("y"), { format = UI.px, enableIf = enableIf }))
    card:Add(UI.Buttons(card, {
        { L["Reset"], function()
            ns.P.texts[key] = ns.Copy(ns.defaults.texts[key])
            ns.ApplyAll()
        end, "danger", confirm = true },
    }, { enableIf = enableIf }))
end

local function BuildTexts(container)
    local page = UI.Page(container, 2)
    TextCard(page, 1, "count", L["Stack count"])
    TextCard(page, 2, "ilvl", L["Item level"], function() return ns.P.ilvl end)
    page:Layout()
end

-------------------------------------------------------------------------------
-- Characters
-------------------------------------------------------------------------------
local function BuildCharacters(container)
    local page = UI.Page(container, 2)

    local card = page:Add(1, UI.Card(page.content, L["Tooltips"]))
    local g, s = Bind("tooltip")
    card:Add(UI.Check(card, L["Item counts of every character"], g, s, O()))

    card = page:Add(2, UI.Card(page.content, L["Characters"], L["Saved when they log in."]))
    card:Add(UI.List(card, {
        rows = 10,
        items = ns.Characters,
        label = function(key)
            local data = ns.CharData(key)
            return data and data.name or key
        end,
        lead = "dot",
        color = function(key)
            local data = ns.CharData(key)
            local c = data and RAID_CLASS_COLORS[data.class]
            return c and { c.r, c.g, c.b } or { 1, 1, 1 }
        end,
        secondary = function(key)
            local data = ns.CharData(key)
            return data and data.money and GetMoneyString(data.money, true) or ""
        end,
        canRemove = function(key) return key ~= ns.charKey end,
        onRemove = function(_, key)
            ns.ForgetCharacter(key)
            UI.RefreshAll()
        end,
    }))

    page:Layout()
end

-------------------------------------------------------------------------------
-- Profiles
-------------------------------------------------------------------------------
local function BuildGeneral(container)
    local page = UI.Page(container, 2)
    UI.AddonCard(page, 1, { minimap = ns.minimapButton, language = {
        get = function() return ns.db.language or "enUS" end,
        set = function(v)
            if v == (ns.db.language or "enUS") then return end
            ns.SetLanguagePref(v)
            ns.ApplyAll()
            UI.Rebuild(win, Build)
        end,
    } })
    page:Layout()
end

local function BuildProfiles(container)
    local page = UI.Page(container, 2)
    UI.ProfileCards(page, {
        names = ns.ProfileNames,
        current = function() return ns.profileName end,
        use = ns.UseProfile,
        copy = ns.CopyProfile,
        reset = ns.ResetProfile,
        delete = ns.DeleteProfile,
        share = { tag = "TIDYBAGS1", name = "TidyBags", get = function() return ns.P end, set = ns.ReplaceProfile },
    })
    page:Layout()
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
function Build()
    win = UI.Window({ name = "TidyBagsOptions", title = "TidyBags", version = ns.version,
        logo = "Interface\\Icons\\INV_Misc_Bag_08", width = 600, height = 440, navWidth = 110 })
    win:AddSection(L["BAGS"])
    win:AddNav("look", L["Look"], BuildLook)
    win:AddNav("items", L["Items"], BuildItems)
    win:AddNav("texts", L["Texts"], BuildTexts)
    win:AddNav("characters", L["Characters"], BuildCharacters)
    win:AddSection(L["SETTINGS"])
    win:AddNav("general", L["General"], BuildGeneral)
    win:AddNav("profiles", L["Profiles"], BuildProfiles)
    UI.OnRefresh = function()
        win:SetSubtitle(L["Profile: %s"]:format(ns.profileName or ""))
    end
    win:AddHeaderButton(L["Bags"], function() ToggleAllBags() end,
        function() return ns.window:IsShown() end)
    win:Select("look")
    return win
end

-- the bags opening or closing light the header button
local function BagsToggled()
    if win and win:IsShown() then UI.RefreshAll() end
end
ns.window:HookScript("OnShow", BagsToggled)
ns.window:HookScript("OnHide", BagsToggled)

function ns.ToggleOptions()
    if not win then
        Build()
        win:Show()
        return
    end
    win:Toggle()
end
