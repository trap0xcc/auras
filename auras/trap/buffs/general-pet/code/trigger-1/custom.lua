return function()
    -- A familiar (the pet of a Rat, Frog or Cat scroll, which gives a stat bonus) is already out.
    local cat = C_UnitAuras.GetPlayerAuraBySpellID(1302303) ~= nil
    local frog = C_UnitAuras.GetPlayerAuraBySpellID(1302285) ~= nil
    local rat = C_UnitAuras.GetPlayerAuraBySpellID(1296202) ~= nil

    if cat or frog or rat then
        return false
    end

    -- Out of town a familiar scroll in the bags is always worth a reminder, even with another pet out.
    -- In town a scroll is not spent: only a pet with no bonus is offered there.
    local resting = IsResting()
    local hasScroll =
    C_Item.GetItemCount(277493) > 0 or
    C_Item.GetItemCount(277483) > 0 or
    C_Item.GetItemCount(275069) > 0

    if hasScroll and not resting then
        return true
    end

    -- A pet from the journal gives no bonus, so with "Summon pets with no bonus" off there is nothing
    -- to remind about. (The setting sits inside option groups, so look through them.)
    local plain

    local function find(config)
        for key, value in pairs(config or {}) do
            if type(value) == "table" then
                find(value)
            elseif key == "plain" then
                plain = value
            end
        end
    end

    find(aura_env.config)

    if plain == false then
        return false
    end

    -- Otherwise, only show when no journal pet is summoned
    -- (A client without the pet journal has no such pet to summon.)
    if not (C_PetJournal and C_PetJournal.GetSummonedPetGUID) then
        return false
    end

    local petGUID = C_PetJournal.GetSummonedPetGUID()
    return petGUID == nil or petGUID == ""
end
