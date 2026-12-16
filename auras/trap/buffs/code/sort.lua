-- Blink on the far left, the rest after it (in the group's own order). Each aura joins the row
-- at its end as it appears.
return function(a, b)
    local x, y = a.id == "Mage - Use Blink" and 1 or 2, b.id == "Mage - Use Blink" and 1 or 2

    if x ~= y then
        return x < y
    end

    return a.dataIndex < b.dataIndex
end
