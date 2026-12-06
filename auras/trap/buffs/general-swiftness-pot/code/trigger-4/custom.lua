return function(event, swimming)
    if event == "FA_SWIMMING_CHANGED" then
        return not swimming
    end
    
    return not IsSwimming()
end
