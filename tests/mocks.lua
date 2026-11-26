-- Fake Build 42 game for the Just Sleep code.
--
-- mocks.world() builds fresh game globals in a harness sandbox, runs the mod's
-- real 42/media/lua/client/Just_Sleep.lua and 42/media/lua/server/Just_Sleep_Server.lua
-- in it and returns a world to set up players and menus and to inspect what the
-- mod did. The vanilla sleep option and the vanilla vehicle sleep slice are
-- rebuilt here from the game code cited next to them, so specs can compare the
-- mod with vanilla.

local M = {}

-- Kahlua strings have contains(); vanilla and the mod call it on bed types.
string.contains = string.contains or function(s, part) return s:find(part, 1, true) ~= nil end

local SLEEP_TEXTURE = "media/ui/vehicles/vehicle_sleep.png"
M.SLEEP_TEXTURE = SLEEP_TEXTURE

-- The EN texts the specs read back; every other key translates to itself.
local TEXTS = {
    Tooltip_BedType = "Sleeping Comfort: %1",
    Tooltip_BedType_badBed = "Poor",
    Tooltip_BedType_averageBed = "Average",
    Tooltip_BedType_goodBed = "Good",
}

local function getText(key, ...)
    local args = { ... }
    return ((TEXTS[key] or key):gsub("%%(%d)", function(i) return tostring(args[tonumber(i)]) end))
end

local function getTextOrNull(key, ...) return TEXTS[key] and getText(key, ...) end

-- SandboxVars.JustSleep as the game builds it from the defaults in sandbox-options.txt.
local function sandboxDefaults()
    local file = assert(io.open(harness.root .. "/42/media/sandbox-options.txt", "rb"))
    local src = file:read("*a")
    file:close()
    local vars = {}
    for name, body in src:gmatch("option JustSleep%.(%w+)%s*(%b{})") do
        local default = body:match("default%s*=%s*([^,%s]+)")
        if body:match("type%s*=%s*boolean") then
            vars[name] = default == "true"
        else
            vars[name] = tonumber(default)
        end
    end
    return vars
end

local function javaList(items)
    return { size = function() return #items end, get = function(_, i) return items[i + 1] end }
end

---------------------------------------------------------------------------
-- Players and vehicles
---------------------------------------------------------------------------

local Player = {}
Player.__index = Player

function Player:getPlayerNum() return self.num end
function Player:getOnlineID() return self.num end
function Player:isAsleep() return self.asleep end
function Player:setAsleep(on) self.asleep = on end
function Player:hasTrait(trait) return self.traits[trait] == true end
function Player:getVehicle() return self.vehicle end
function Player:getHoursSurvived() return self.hoursSurvived end
function Player:getLastHourSleeped() return self.lastHourSleeped end
function Player:getSleepingTabletEffect() return self.tablet end
function Player:getVariableBoolean(name) return self.vars[name] end
function Player:setBed(bed) self.bed = bed end
function Player:setBedType(bedType) self.bedType = bedType end
function Player:setForceWakeUpTime(hour) self.wakeHour = hour end
function Player:setAsleepTime(t) self.asleepTime = t end
function Player:playSound(name) self.sounds[#self.sounds + 1] = name end

-- Stats.set clamps to the stat's range, 0 to 1 for fatigue (Stats.java:78-83).
function Player:getStats()
    local p = self
    return {
        get = function(_, stat) return p.stats[stat] or 0 end,
        remove = function(_, stat, amount) p.stats[stat] = math.max(0, math.min(1, (p.stats[stat] or 0) - amount)) end,
        getNumVisibleZombies = function() return p.zombies.visible end,
        getNumChasingZombies = function() return p.zombies.chasing end,
        getNumVeryCloseZombies = function() return p.zombies.veryClose end,
    }
end

function Player:getMoodles()
    local p = self
    return { getMoodleLevel = function(_, moodle) return p.moodles[moodle] or 0 end }
end

local function newPlayer(num, opts)
    return setmetatable({
        num = num,
        stats = { FATIGUE = opts.fatigue or 0.5 },
        moodles = { PAIN = opts.pain or 0, PANIC = opts.panic or 0, NOXIOUS_SMELL = opts.smell or 0 },
        zombies = { visible = opts.zombies or 0, chasing = 0, veryClose = 0 },
        -- getLastHourSleeped() is an int: (int)hoursSurvived when the player last woke up.
        hoursSurvived = 100.5, lastHourSleeped = opts.lastHourSleeped or 90,
        tablet = opts.tablet or 0,
        vars = { ExerciseEnded = true },
        asleep = opts.asleep or false, onBed = opts.onBed or false,
        traits = {}, sounds = {},
    }, Player)
end

---------------------------------------------------------------------------
-- Context and radial menus
---------------------------------------------------------------------------

-- ISContextMenu: options are 1-based and submenus are looked up through the
-- root menu (ISContextMenu.lua L849-886, L1038-1046, L1075-1077, L1226-1232).
local Menu = {}
Menu.__index = Menu

local function newMenu(root)
    local menu = setmetatable({ options = {}, numOptions = 1 }, Menu)
    menu.root = root or menu
    if not root then menu.instanceMap, menu.subOptionNums = {}, 0 end
    return menu
end

function Menu:addOption(name, target, onSelect, ...)
    local option = { id = self.numOptions, name = name, target = target, onSelect = onSelect }
    for i = 1, select("#", ...) do option["param" .. i] = (select(i, ...)) end
    self.options[self.numOptions] = option
    self.numOptions = self.numOptions + 1
    return option
end

function Menu:addGetUpOption(name, target, onSelect, ...)
    return self:addOption(name, self, self.onGetUpAndThen, onSelect, target, ...)
end

function Menu.onGetUpAndThen() end

function Menu:getNew()
    local root = self.root
    root.subOptionNums = root.subOptionNums + 1
    local sub = newMenu(root)
    sub.subOptionNums = root.subOptionNums
    root.instanceMap[root.subOptionNums] = sub
    return sub
end

function Menu:addSubMenu(option, menu) option.subOption = menu.subOptionNums end
function Menu:getSubMenu(num) return self.root.instanceMap[num] end

-- ISRadialMenu slices (ISRadialMenu.lua L37-58).
local Radial = {}
Radial.__index = Radial

function Radial:clear() self.slices = {} end
function Radial:isReallyVisible() return self.visible end

function Radial:addSlice(text, texture, command, ...)
    self.slices[#self.slices + 1] = { text = text, texture = texture, command = { command, ... } }
end

function Radial:setSliceText(i, text)
    if i < 1 or i > #self.slices then return end
    self.slices[i].text = text
end

---------------------------------------------------------------------------
-- Vanilla sleep checks
---------------------------------------------------------------------------

local function zombiesNear(p)
    return p.zombies.visible > 0 or p.zombies.chasing > 0 or p.zombies.veryClose > 0
end

-- ISWorldObjectContextMenuLogic.doSleepOption (L4055-4120) for a player outside a
-- vehicle and in the bed's room: each failing check overwrites the tooltip text.
local function javaSleepOption(w, context, bed, p)
    local env = w.env
    local text = getText(bed and "ContextMenu_Sleep" or "ContextMenu_SleepOnGround")
    local bedType = env.ISWorldObjectContextMenu.getBedQuality(p, bed)
    local onSleep = env.ISWorldObjectContextMenu.onSleep
    local option = p.onBed and context:addOption(text, bed, onSleep, p.num) or context:addGetUpOption(text, bed, onSleep, p.num)

    local tooltipText
    local function block(key) option.notAvailable, tooltipText = true, getText(key) end
    local fatigue = p.stats.FATIGUE
    local sleepNeeded = w.mode ~= "client" or w.options.SleepNeeded
    if sleepNeeded and fatigue <= 0.3 then block("IGUI_Sleep_NotTiredEnough") end
    if sleepNeeded and zombiesNear(p) then block("IGUI_Sleep_NotSafe") end
    if sleepNeeded and p.hoursSurvived - p.lastHourSleeped <= 1 then
        block("ContextMenu_NoSleepTooEarly")
    elseif p.tablet < 2000 then
        if p.moodles.PAIN >= 2 and fatigue <= 0.85 then
            block("ContextMenu_PainNoSleep")
        elseif p.moodles.PANIC >= 1 then
            block("ContextMenu_PanicNoSleep")
        end
    end

    local bedTypeXln = bed and getTextOrNull("Tooltip_BedType_" .. bedType)
    if bedTypeXln then
        tooltipText = tooltipText and tooltipText .. " <BR> " .. getText("Tooltip_BedType", bedTypeXln)
            or getText("Tooltip_BedType", bedTypeXln)
    end
    if tooltipText then
        local tooltip = env.ISWorldObjectContextMenu.addToolTip()
        tooltip:setName(getText("ContextMenu_Sleeping"))
        tooltip.description = tooltipText
        option.toolTip = tooltip
    end
    return option
end

-- ISVehicleMenu.showRadialMenu (L57-229) for a player in a vehicle: the sleep
-- slice shows the first failing check of an if/elseif chain.
local function vanillaShowRadialMenu(w, p)
    local env = w.env
    local vehicle = p:getVehicle()
    if not vehicle then return end
    local menu = env.getPlayerRadialMenu(p.num)
    menu:clear()
    if menu:isReallyVisible() then
        menu.visible = false
        return
    end

    local sleepTexture = env.getTexture(SLEEP_TEXTURE)
    menu:addSlice(getText("ContextMenu_VehicleMechanics"), env.getTexture("media/ui/vehicles/vehicle_repair.png"), env.ISVehicleMenu.onMechanic, p, vehicle)
    if w.mode ~= "client" or w.options.SleepAllowed then
        local function block(key) menu:addSlice(getText(key), sleepTexture, nil, p, vehicle) end
        local fatigue = p.stats.FATIGUE
        local sleepNeeded = w.mode ~= "client" or w.options.SleepNeeded
        if sleepNeeded and fatigue <= 0.3 then
            block("IGUI_Sleep_NotTiredEnough")
        elseif not vehicle:isStopped() then
            block("IGUI_PlayerText_CanNotSleepInMovingCar")
        elseif sleepNeeded and zombiesNear(p) then
            block("IGUI_Sleep_NotSafe")
        elseif sleepNeeded and p.hoursSurvived - p.lastHourSleeped <= 1 then
            block("ContextMenu_NoSleepTooEarly")
        elseif p.tablet < 2000 and p.moodles.PAIN >= 2 and fatigue <= 0.85 then
            block("ContextMenu_PainNoSleep")
        elseif p.tablet < 2000 and p.moodles.PANIC >= 1 then
            block("ContextMenu_PanicNoSleep")
        elseif p.tablet < 2000 and p.moodles.NOXIOUS_SMELL >= 1 then
            block("ContextMenu_SmellNoSleep")
        else
            menu:addSlice(getText("ContextMenu_Sleep"), sleepTexture, env.ISVehicleMenu.onSleep, p, vehicle)
        end
    end
    menu:addSlice(getText("IGUI_ExitVehicle"), env.getTexture("media/ui/vehicles/vehicle_exit.png"), env.ISVehicleMenu.onExit, p)
    menu.visible = true
end

---------------------------------------------------------------------------
-- World
---------------------------------------------------------------------------

local World = {}
World.__index = World

function M.world()
    local w = setmetatable({
        mode = "sp",           -- "sp", "client" (multiplayer client) or "server" (dedicated server)
        options = { SleepAllowed = true, SleepNeeded = true }, -- server options
        timeOfDay = 12,        -- GameTime:getTimeOfDay(): hours
        rand = function() return 0 end, -- ZombRand's pick from its n results: 0 = lowest, n - 1 = highest
        players = {},          -- local players, or the connected players on a server
        radials = {},          -- radial menu per player number
        tooltips = 0,          -- tooltips taken from ISWorldObjectContextMenu.addToolTip
        log = {},              -- calls into game APIs as { name, args... }
        vars = sandboxDefaults(),
    }, World)

    local function record(name, ...) w.log[#w.log + 1] = { name, ... } end

    local textures = {}
    local events, fire, handlers = harness.events()
    w.fire, w.handlers = fire, handlers

    local function trait(id) return { id = id } end
    local ISVehicleMenu = {
        onMechanic = function() end,
        onExit = function() end,
        onSleep = function() end,
    }
    ISVehicleMenu.showRadialMenu = function(p) vanillaShowRadialMenu(w, p) end
    w.vanillaShowRadialMenu = ISVehicleMenu.showRadialMenu

    w.env = harness.sandbox({
        Events = events,
        SandboxVars = { JustSleep = w.vars },
        isClient = function() return w.mode == "client" end,
        isServer = function() return w.mode == "server" end,
        getServerOptions = function() return { getBoolean = function(_, name) return w.options[name] end } end,
        getNumActivePlayers = function() return w.mode == "server" and 0 or #w.players end,
        getSpecificPlayer = function(i) return w.mode ~= "server" and w.players[i + 1] or nil end,
        -- Empty in single-player (LuaManager.java:3985-3991).
        getOnlinePlayers = function() return javaList(w.mode == "sp" and {} or w.players) end,
        GameTime = { getInstance = function() return { getTimeOfDay = function() return w.timeOfDay end } end },
        -- (int) casts truncate toward zero, then Next(min, max) is in [min, max)
        -- (LuaManager.java:6091, RandAbstract.java:33-50).
        ZombRand = function(min, max)
            local function int(x) return x < 0 and math.ceil(x) or math.floor(x) end
            min, max = int(min), int(max)
            if min == max then return min end
            if min > max then min, max = max, min end
            return min + w.rand(max - min)
        end,
        getText = getText,
        getTextOrNull = getTextOrNull,
        -- Texture.getSharedTexture caches by name (Texture.java:486-488).
        getTexture = function(path)
            textures[path] = textures[path] or { path = path }
            return textures[path]
        end,
        getPlayerRadialMenu = function(pnum)
            w.radials[pnum] = w.radials[pnum] or setmetatable({ slices = {}, visible = false }, Radial)
            return w.radials[pnum]
        end,
        MoodleType = { PAIN = "PAIN", PANIC = "PANIC", NOXIOUS_SMELL = "NOXIOUS_SMELL" },
        CharacterStat = { FATIGUE = "FATIGUE" },
        CharacterTrait = {
            INSOMNIAC = trait("base:insomniac"),
            NEEDS_LESS_SLEEP = trait("base:needslesssleep"),
            NEEDS_MORE_SLEEP = trait("base:needsmoresleep"),
        },
        HaloTextHelper = { addBadText = function(p, text) record("addBadText", p, text) end },
        ISTimedActionQueue = { clear = function(p) record("clearActionQueue", p) end },
        ISWorldObjectContextMenu = {
            onSleep = function() end,
            onRest = function() end,
            -- Vehicle seats are bad beds; beds carry their quality (ISWorldObjectContextMenu.lua L2951).
            getBedQuality = function(p, bed) return p:getVehicle() and "badBed" or bed and bed.quality or "floor" end,
            addToolTip = function()
                w.tooltips = w.tooltips + 1
                return { setName = function(self, name) self.name = name end }
            end,
        },
        ISVehicleMenu = ISVehicleMenu,
        getSleepingEvent = function()
            return { setPlayerFallAsleep = function(_, p, hours) record("setPlayerFallAsleep", p, hours) end }
        end,
        UIManager = {
            setFadeBeforeUI = function(pnum, on) record("setFadeBeforeUI", pnum, on) end,
            FadeOut = function(pnum, seconds) record("FadeOut", pnum, seconds) end,
            getSpeedControls = function()
                return { SetCurrentGameSpeed = function(_, speed) record("SetCurrentGameSpeed", speed) end }
            end,
        },
        IsoPlayer = {
            allPlayersAsleep = function()
                for _, p in ipairs(w.players) do if not p.asleep then return false end end
                return true
            end,
        },
        save = function(...) record("save", ...) end,
        sendClientCommand = function(p, module, command, args) record("sendClientCommand", p, module, command, args) end,
    })

    harness.load(w.env, "42/media/lua/client/Just_Sleep.lua")
    harness.load(w.env, "42/media/lua/server/Just_Sleep_Server.lua")
    return w
end

-- A local player, or a connected player when mode is "server"; the first one added is player 0.
function World:addPlayer(opts)
    local p = newPlayer(#self.players, opts or {})
    self.players[#self.players + 1] = p
    return p
end

-- Seats p in a new vehicle that is stopped unless moving is set.
function World:seat(p, moving)
    p.vehicle = { isStopped = function() return not moving end }
    return p.vehicle
end

function World:bed(quality) return { quality = quality or "averageBed" } end

-- Sets every ignore option to on.
function World:ignoreAll(on)
    for _, check in ipairs({ "LastSlept", "Pain", "Panic", "Fatigue", "Zombies", "Smell" }) do
        self.vars["ignore" .. check] = on
    end
end

-- Right-clicks with p next to bed, or on the ground without one, the way vanilla builds
-- the menu: Java adds the sleep option to a bed submenu or the top level, then
-- createMenu fires OnFillWorldObjectContextMenu (ISWorldObjectContextMenu.lua L209-214).
-- Returns the sleep option, a copy of it before the event, and the root menu.
function World:rightClick(p, bed, test)
    local context = newMenu()
    context:addOption("Walk to", nil, function() end)
    local menu = context
    if bed then
        local bedOption = context:addOption("Bed", nil, nil)
        menu = context:getNew()
        context:addSubMenu(bedOption, menu)
        menu:addGetUpOption("ContextMenu_Rest", bed, self.env.ISWorldObjectContextMenu.onRest, p.num)
    end
    local option = javaSleepOption(self, menu, bed, p)
    local vanilla = M.shown(option)
    self.fire("OnFillWorldObjectContextMenu", p.num, context, {}, test)
    return option, vanilla, context
end

-- What the player sees of a context menu option.
function M.shown(option)
    return {
        notAvailable = option.notAvailable == true,
        tooltip = option.toolTip and { name = option.toolTip.name, description = option.toolTip.description },
    }
end

-- Opens p's vehicle radial menu through the current ISVehicleMenu.showRadialMenu, or
-- through vanilla's with vanilla set, after closing it. Returns the sleep slice and the menu.
function World:openVehicleMenu(p, vanilla)
    local menu = self.env.getPlayerRadialMenu(p.num)
    menu.visible = false
    ;(vanilla and self.vanillaShowRadialMenu or self.env.ISVehicleMenu.showRadialMenu)(p)
    return M.sleepSlice(menu), menu
end

function M.sleepSlice(menu)
    for _, slice in ipairs(menu.slices) do
        if slice.texture and slice.texture.path == SLEEP_TEXTURE then return slice end
    end
end

-- Confirms the sleep dialog for p, which ends in onSleepWalkToComplete next to bed.
function World:confirmSleep(p, bed)
    self.env.ISWorldObjectContextMenu.onSleepWalkToComplete(p.num, bed)
end

-- n EveryTenMinutes calls (default 1).
function World:tenMinutes(n)
    for _ = 1, n or 1 do self.fire("EveryTenMinutes") end
end

-- The argument lists of every logged call to name, in order.
function World:called(name)
    local calls = {}
    for _, entry in ipairs(self.log) do
        if entry[1] == name then calls[#calls + 1] = { unpack(entry, 2, table.maxn(entry)) } end
    end
    return calls
end

return M
