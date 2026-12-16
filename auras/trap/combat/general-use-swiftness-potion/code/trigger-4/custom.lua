-- Whether you are moving, for the condition that lights the icon fully (a Swiftness Potion is for
-- running): the game's PLAYER_STARTED_MOVING and PLAYER_STOPPED_MOVING, and on any other event
-- IsPlayerMoving() where the game has it (an answer it keeps secret counts as standing). Always
-- shown: it only gives the condition its variable.
return function(allstates, event)
    local moving = event == "PLAYER_STARTED_MOVING"

    if event ~= "PLAYER_STARTED_MOVING" and event ~= "PLAYER_STOPPED_MOVING" and IsPlayerMoving then
        local now = IsPlayerMoving()

        moving = not (issecretvalue and issecretvalue(now)) and now == true
    end

    return require("single-state").show(allstates, { moving = moving, progressType = "static", autoHide = false })
end
