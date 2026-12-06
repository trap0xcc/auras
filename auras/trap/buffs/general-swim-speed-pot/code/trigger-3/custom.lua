return function(event, swimming)
    if event == "FA_SWIMMING_CHANGED" then
        return swimming
    end
    
    return IsSwimming()
end
