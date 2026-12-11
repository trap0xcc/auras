-- The trinket in slot 1, if it has something to use; else greyed, as the trinket worn there, or an
-- empty trinket slot. `always`: one of the "Always lit trinkets" (lit whenever ready, not only on
-- low health).
return function(allstates)
    local id = GetInventoryItemID("player", 13)
    local name, always = id and require("item-info").name(id), false

    for _, lit in ipairs(require("settings").get("trinkets.alwaysLit") or {}) do
        always = always or lit == name
    end

    return require("action-icon").item(allstates, aura_env.button, require("player-state").onUse(13), nil, id,
        "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket", { always = always })
end
