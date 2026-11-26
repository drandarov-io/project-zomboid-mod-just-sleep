-- Extra fatigue reduction while asleep. Multiplayer clients skip IsoPlayer.calculateStats and
-- receive their stats from the server, so this runs on the server and in single-player only.
Events.EveryTenMinutes.Add(function()
    local reduction = (SandboxVars.JustSleep or {}).extraFatigueReduction or 0
    if isClient() or reduction <= 0 then return end

    -- Same player loop as vanilla XpUpdate.everyTenMinutes.
    local players = getOnlinePlayers()
    for i = 0, (isServer() and players:size() or getNumActivePlayers()) - 1 do
        local playerObj = isServer() and players:get(i) or getSpecificPlayer(i)
        if playerObj and playerObj:isAsleep() then
            playerObj:getStats():remove(CharacterStat.FATIGUE, reduction / 100)
        end
    end
end)
