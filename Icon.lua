-------------------------------------------------------------------------------
-- TidyBags - Minimap button (LibFlatyUI's, on LibDBIcon): click opens the
-- options. The addon menu entry follows LibDBIcon's own saved
-- showInCompartment.
-------------------------------------------------------------------------------

local ADDON, ns = ...
local L = ns.L

local function Start()
    ns.minimapButton = ns.UI.MinimapButton({
        name = ADDON, version = ns.version,
        icon = "Interface\\Icons\\INV_Misc_Bag_08",
        color = ns.ACCENT,
        db = ns.db.icon,
        onClick = ns.ToggleOptions,
        info = function() return { { L["Profile"], ns.profileName } } end,
    })
end

ns.Module(Start)
