-- Just Sleep for Build 42.
--
-- Build 42 builds the sleep option of the world context menu in Java
-- (ISWorldObjectContextMenuLogic.doSleepOption), so the mod re-evaluates it in
-- OnFillWorldObjectContextMenu. The vehicle radial menu and the checks after
-- confirming are still Lua and are wrapped or replaced here.

local function option(name) return (SandboxVars.JustSleep or {})[name] end

-- A missing toggle counts as on, its default.
local function ignores(check) return option("ignore" .. check) ~= false end

local function zombiesNear(playerObj)
    local stats = playerObj:getStats()
    return stats:getNumVisibleZombies() > 0 or stats:getNumChasingZombies() > 0 or stats:getNumVeryCloseZombies() > 0
end

-- Translated texts of the vanilla sleep checks that fail and are not ignored, in
-- vanilla order. With a vehicle it includes the vehicle menu's own checks.
local function blockReasons(playerObj, vehicle)
    local fatigue, moodles = playerObj:getStats():get(CharacterStat.FATIGUE), playerObj:getMoodles()
    local sleepNeeded = not isClient() or getServerOptions():getBoolean("SleepNeeded")
    local reasons = {}
    local function block(key) reasons[#reasons + 1] = getText(key) end

    if sleepNeeded and fatigue <= 0.3 and not ignores("Fatigue") then block("IGUI_Sleep_NotTiredEnough") end
    if vehicle and not vehicle:isStopped() then block("IGUI_PlayerText_CanNotSleepInMovingCar") end
    if sleepNeeded and zombiesNear(playerObj) and not ignores("Zombies") then block("IGUI_Sleep_NotSafe") end
    if sleepNeeded and playerObj:getHoursSurvived() - playerObj:getLastHourSleeped() <= 1 and not ignores("LastSlept") then
        block("ContextMenu_NoSleepTooEarly")
    elseif playerObj:getSleepingTabletEffect() < 2000 then
        if moodles:getMoodleLevel(MoodleType.PAIN) >= 2 and fatigue <= 0.85 and not ignores("Pain") then
            block("ContextMenu_PainNoSleep")
        elseif moodles:getMoodleLevel(MoodleType.PANIC) >= 1 and not ignores("Panic") then
            block("ContextMenu_PanicNoSleep")
        elseif vehicle and moodles:getMoodleLevel(MoodleType.NOXIOUS_SMELL) >= 1 and not ignores("Smell") then
            block("ContextMenu_SmellNoSleep")
        end
    end
    return reasons
end

---------------------------------------------------------------------------
-- World context menu
---------------------------------------------------------------------------

-- Rebuilds availability and tooltip like doSleepOption, where a later failing check overwrites the reason.
local function fixSleepOption(sleepOption, bed, playerObj)
    local reasons = blockReasons(playerObj)
    local reason = reasons[#reasons]
    local bedType = bed and getTextOrNull("Tooltip_BedType_" .. ISWorldObjectContextMenu.getBedQuality(playerObj, bed))
    local bedText = bedType and getText("Tooltip_BedType", bedType)
    local text = reason and bedText and reason .. " <BR> " .. bedText or reason or bedText

    sleepOption.notAvailable = reason ~= nil
    if text then
        sleepOption.toolTip = sleepOption.toolTip or ISWorldObjectContextMenu.addToolTip()
        sleepOption.toolTip:setName(getText("ContextMenu_Sleeping"))
        sleepOption.toolTip.description = text
    else
        sleepOption.toolTip = nil
    end
end

-- Sleep options sit at the top level (Sleep on Ground) or in a bed's submenu.
local function fixSleepOptions(context, playerObj)
    local onSleep = ISWorldObjectContextMenu.onSleep
    for _, opt in ipairs(context.options) do
        if opt.onSelect == onSleep then
            fixSleepOption(opt, opt.target, playerObj)
        elseif opt.param1 == onSleep then
            -- ISContextMenu:addGetUpOption moves onSelect and target into param1 and param2.
            fixSleepOption(opt, opt.param2, playerObj)
        elseif opt.subOption then
            local submenu = context:getSubMenu(opt.subOption)
            if submenu then fixSleepOptions(submenu, playerObj) end
        end
    end
end

Events.OnFillWorldObjectContextMenu.Add(function(player, context, _, test)
    if not test then fixSleepOptions(context, getSpecificPlayer(player)) end
end)

---------------------------------------------------------------------------
-- Vehicle radial menu
---------------------------------------------------------------------------

-- Vanilla adds one sleep slice, either Sleep or the first failing check, all with this texture.
local showRadialMenu = ISVehicleMenu.showRadialMenu
function ISVehicleMenu.showRadialMenu(playerObj)
    showRadialMenu(playerObj)
    local vehicle = playerObj:getVehicle()
    if not vehicle then return end

    -- Vanilla has already cleared this menu, so it exists.
    local menu, texture = getPlayerRadialMenu(playerObj:getPlayerNum()), getTexture("media/ui/vehicles/vehicle_sleep.png")
    ---@cast menu -?
    for i, slice in ipairs(menu.slices) do
        if slice.texture == texture then
            local reason = blockReasons(playerObj, vehicle)[1]
            menu:setSliceText(i, reason or getText("ContextMenu_Sleep"))
            slice.command = { not reason and ISVehicleMenu.onSleep or nil, playerObj, vehicle }
            return
        end
    end
end

---------------------------------------------------------------------------
-- Falling asleep
---------------------------------------------------------------------------

-- Vanilla ISWorldObjectContextMenu.onSleepWalkToComplete with the zombie, pain and
-- panic checks behind their toggles and the multiplayer wake-up time.
function ISWorldObjectContextMenu.onSleepWalkToComplete(player, bed)
    local playerObj = getSpecificPlayer(player)
    if zombiesNear(playerObj) and not ignores("Zombies") then
        HaloTextHelper.addBadText(playerObj, getText("IGUI_Sleep_NotSafe"))
        return
    end
    if playerObj:getSleepingTabletEffect() < 2000 then
        if playerObj:getMoodles():getMoodleLevel(MoodleType.PAIN) >= 2 and playerObj:getStats():get(CharacterStat.FATIGUE) <= 0.85 and not ignores("Pain") then
            HaloTextHelper.addBadText(playerObj, getText("ContextMenu_PainNoSleep"))
            return
        end
        if playerObj:getMoodles():getMoodleLevel(MoodleType.PANIC) >= 1 and not ignores("Panic") then
            HaloTextHelper.addBadText(playerObj, getText("ContextMenu_PanicNoSleep"))
            return
        end
    end

    if playerObj:getVariableBoolean("ExerciseEnded") == false then return end

    ISTimedActionQueue.clear(playerObj)
    local fatigue = playerObj:getStats():get(CharacterStat.FATIGUE)
    local sleepFor = ZombRand(fatigue * 10, fatigue * 13) + 1
    local bedType = ISWorldObjectContextMenu.getBedQuality(playerObj, bed) ---@diagnostic disable-line: param-type-mismatch
    if bedType == "goodBed" or bedType:contains("goodBedPillow") then sleepFor = sleepFor - 1 end
    if bedType == "badBed" or bedType:contains("badBedPillow") then sleepFor = sleepFor + 1 end
    if bedType == "floor" or bedType:contains("floorPillow") then sleepFor = sleepFor * 0.7 end
    if playerObj:hasTrait(CharacterTrait.INSOMNIAC) then sleepFor = sleepFor * 0.5 end
    if playerObj:hasTrait(CharacterTrait.NEEDS_LESS_SLEEP) then sleepFor = sleepFor * 0.75 end
    if playerObj:hasTrait(CharacterTrait.NEEDS_MORE_SLEEP) then sleepFor = sleepFor * 1.18 end
    sleepFor = math.max(3, math.min(16, sleepFor))
    local sleepHours = (sleepFor + GameTime.getInstance():getTimeOfDay()) % 24

    playerObj:setBed(bed) ---@diagnostic disable-line: param-type-mismatch
    playerObj:setBedType(bedType)
    -- -1 is never crossed, so IsoPlayer.processWakingUp only wakes on input, other wake-ups or after 16 hours.
    playerObj:setForceWakeUpTime(isClient() and not option("serverAutoWake") and -1 or sleepHours)
    playerObj:setAsleepTime(0.0)
    playerObj:setAsleep(true)

    if playerObj:getVehicle() then
        playerObj:playSound("VehicleGoToSleep")
    end

    if isClient() and getServerOptions():getBoolean("SleepAllowed") then
        UIManager.setFadeBeforeUI(player, true)
        UIManager.FadeOut(player, 1)
        if playerObj:getVehicle() then
            sendClientCommand(playerObj, "player", "onVehicleSleep", { id = playerObj:getOnlineID(), isAsleep = true })
        end
        return
    end

    getSleepingEvent():setPlayerFallAsleep(playerObj, sleepFor) ---@diagnostic disable-line: param-type-mismatch
    UIManager.setFadeBeforeUI(playerObj:getPlayerNum(), true)
    UIManager.FadeOut(playerObj:getPlayerNum(), 1)

    if IsoPlayer.allPlayersAsleep() then
        UIManager.getSpeedControls():SetCurrentGameSpeed(3)
        save(true)
    end
end
