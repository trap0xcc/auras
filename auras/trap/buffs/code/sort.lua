-- Blink on the far left, the swiftness and swim speed potion buffs on the far right, the rest in
-- between (in the group's own order). Each aura joins the row at its end as it appears.
return function(a, b)
    local ends = { ["Mage - Use Blink"] = 1, ["General - Swiftness Pot"] = 3, ["General - Swim Speed Pot"] = 4 }
    local x, y = ends[a.id] or 2, ends[b.id] or 2

    if x ~= y then
        return x < y
    end

    return a.dataIndex < b.dataIndex
end
