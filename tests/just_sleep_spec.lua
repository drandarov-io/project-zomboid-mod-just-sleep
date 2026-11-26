-- Behaviour of the Build 42 code, 42/media/lua/client/Just_Sleep.lua and
-- 42/media/lua/server/Just_Sleep_Server.lua.
-- tests/SPEC.md describes the same rules; keep both in sync.
-- Run with ..\project-zomboid-mod-toolkit\run_tests.ps1 (or .\test.ps1).

local mocks = require("mocks")

local HIGHEST = function(n) return n - 1 end

-- Player states, each failing some vanilla sleep checks. lastHourSleeped 100 is
-- less than an hour before hoursSurvived 100.5.
local STATES = {
    { "tired", {} },
    { "rested", { fatigue = 0.2 } },
    { "near zombies", { zombies = 1 } },
    { "just woke up", { lastHourSleeped = 100 } },
    { "in pain", { pain = 2 } },
    { "in pain and exhausted", { pain = 2, fatigue = 0.9 } },
    { "panicking", { panic = 1 } },
    { "panicking on sleeping pills", { panic = 1, tablet = 2000 } },
    { "smelly", { smell = 1 } },
    { "rested, near zombies and panicking", { fatigue = 0.2, zombies = 1, panic = 1 } },
    { "just woke up and panicking", { lastHourSleeped = 100, panic = 1 } },
}

local MODES = {
    { "single-player", "sp", true },
    { "multiplayer with Sleep Needed", "client", true },
    { "multiplayer without Sleep Needed", "client", false },
}

local w

before_each(function() w = mocks.world() end)

local function setMode(mode, sleepNeeded)
    w.mode, w.options.SleepNeeded = mode, sleepNeeded
end

describe("loading", function()
    it("adds one handler each to OnFillWorldObjectContextMenu and EveryTenMinutes", function()
        expect.eq(#w.handlers.OnFillWorldObjectContextMenu, 1)
        expect.eq(#w.handlers.EveryTenMinutes, 1)
    end)

    it("wraps ISVehicleMenu.showRadialMenu", function()
        expect.truthy(w.env.ISVehicleMenu.showRadialMenu ~= w.vanillaShowRadialMenu)
    end)
end)

---------------------------------------------------------------------------
-- World context menu
---------------------------------------------------------------------------

describe("context menu sleep option", function()
    for _, m in ipairs(MODES) do
        it("matches vanilla in " .. m[1] .. " with every ignore option off", function()
            for _, state in ipairs(STATES) do
                for _, bed in ipairs({ false, true }) do
                    w = mocks.world()
                    setMode(m[2], m[3])
                    w:ignoreAll(false)
                    local p = w:addPlayer(state[2])
                    local option, vanilla = w:rightClick(p, bed and w:bed("goodBed") or nil)
                    expect.eq(mocks.shown(option), vanilla, state[1] .. (bed and " next to a bed" or " on the ground"))
                end
            end
        end)
    end

    it("is available in every state with the default options", function()
        for _, m in ipairs(MODES) do
            for _, state in ipairs(STATES) do
                w = mocks.world()
                setMode(m[2], m[3])
                local option = w:rightClick(w:addPlayer(state[2]), w:bed("goodBed"))
                expect.eq(mocks.shown(option), {
                    notAvailable = false,
                    tooltip = { name = "ContextMenu_Sleeping", description = "Sleeping Comfort: Good" },
                }, m[1] .. ", " .. state[1])
            end
        end
    end)

    it("drops the tooltip of Sleep on Ground when nothing blocks", function()
        local option = w:rightClick(w:addPlayer({ fatigue = 0.2 }))
        expect.eq(mocks.shown(option), { notAvailable = false })
    end)

    it("shows the last failing check that is not ignored, like vanilla", function()
        w.vars.ignoreZombies = false
        local p = w:addPlayer({ fatigue = 0.2, zombies = 1, panic = 1 })
        expect.eq(mocks.shown(w:rightClick(p)).tooltip.description, "IGUI_Sleep_NotSafe")
        w.vars.ignoreFatigue = false
        expect.eq(mocks.shown(w:rightClick(p)).tooltip.description, "IGUI_Sleep_NotSafe")
        w.vars.ignorePanic = false
        expect.eq(mocks.shown(w:rightClick(p)).tooltip.description, "ContextMenu_PanicNoSleep")
    end)

    it("puts the reason before the bed comfort and reuses the vanilla tooltip", function()
        w.vars.ignoreFatigue = false
        local option = w:rightClick(w:addPlayer({ fatigue = 0.2, panic = 1 }), w:bed("goodBed"))
        expect.eq(mocks.shown(option), {
            notAvailable = true,
            tooltip = { name = "ContextMenu_Sleeping", description = "IGUI_Sleep_NotTiredEnough <BR> Sleeping Comfort: Good" },
        })
        expect.eq(w.tooltips, 1)
    end)

    it("fixes the option of a player already lying on the bed", function()
        local p = w:addPlayer({ fatigue = 0.2, onBed = true })
        local option = w:rightClick(p, w:bed())
        expect.eq(option.onSelect, w.env.ISWorldObjectContextMenu.onSleep)
        expect.falsy(mocks.shown(option).notAvailable)
    end)

    it("leaves the other options alone", function()
        local _, _, context = w:rightClick(w:addPlayer({ fatigue = 0.2 }), w:bed())
        local rest = context:getSubMenu(context.options[2].subOption).options[1]
        expect.eq(rest.name, "ContextMenu_Rest")
        expect.eq(mocks.shown(rest), { notAvailable = false })
        expect.eq(mocks.shown(context.options[1]), { notAvailable = false })
    end)

    it("does nothing while the game only tests the menu", function()
        local option, vanilla = w:rightClick(w:addPlayer({ fatigue = 0.2 }), nil, true)
        expect.eq(mocks.shown(option), vanilla)
        expect.truthy(vanilla.notAvailable)
    end)

    it("treats missing Just Sleep options as on", function()
        w.env.SandboxVars.JustSleep = nil
        local option = w:rightClick(w:addPlayer({ fatigue = 0.2, zombies = 1, panic = 1 }))
        expect.falsy(mocks.shown(option).notAvailable)
    end)
end)

---------------------------------------------------------------------------
-- Vehicle radial menu
---------------------------------------------------------------------------

local function shownSlice(slice) return slice and { text = slice.text, command = slice.command[1] } end

describe("vehicle sleep slice", function()
    for _, m in ipairs(MODES) do
        it("matches vanilla in " .. m[1] .. " with every ignore option off", function()
            for _, state in ipairs(STATES) do
                for _, moving in ipairs({ false, true }) do
                    w = mocks.world()
                    setMode(m[2], m[3])
                    w:ignoreAll(false)
                    local p = w:addPlayer(state[2])
                    w:seat(p, moving)
                    local note = state[1] .. (moving and " in a moving car" or "")
                    local vanilla = shownSlice(w:openVehicleMenu(p, true))
                    expect.eq(shownSlice(w:openVehicleMenu(p)), vanilla, note)
                end
            end
        end)
    end

    it("offers Sleep in every state of a stopped car with the default options", function()
        for _, m in ipairs(MODES) do
            for _, state in ipairs(STATES) do
                w = mocks.world()
                setMode(m[2], m[3])
                local p = w:addPlayer(state[2])
                local vehicle = w:seat(p)
                local slice = w:openVehicleMenu(p)
                expect.eq(slice.text, "ContextMenu_Sleep", m[1] .. ", " .. state[1])
                expect.eq(slice.command, { w.env.ISVehicleMenu.onSleep, p, vehicle }, m[1] .. ", " .. state[1])
            end
        end
    end)

    it("always refuses in a moving car", function()
        local p = w:addPlayer({ fatigue = 0.2 })
        w:seat(p, true)
        expect.eq(shownSlice(w:openVehicleMenu(p)), { text = "IGUI_PlayerText_CanNotSleepInMovingCar" })
    end)

    it("shows the first failing check that is not ignored, like vanilla", function()
        local p = w:addPlayer({ fatigue = 0.2, zombies = 1, panic = 1, smell = 1 })
        w:seat(p)
        w.vars.ignoreSmell = false
        expect.eq(w:openVehicleMenu(p).text, "ContextMenu_SmellNoSleep")
        w.vars.ignorePanic = false
        expect.eq(w:openVehicleMenu(p).text, "ContextMenu_PanicNoSleep")
        w.vars.ignoreZombies = false
        expect.eq(w:openVehicleMenu(p).text, "IGUI_Sleep_NotSafe")
    end)

    it("leaves the other slices alone", function()
        local p = w:addPlayer({ fatigue = 0.2 })
        w:seat(p)
        local _, menu = w:openVehicleMenu(p)
        expect.eq(#menu.slices, 3)
        expect.eq(menu.slices[1].text, "ContextMenu_VehicleMechanics")
        expect.eq(menu.slices[3].text, "IGUI_ExitVehicle")
    end)

    it("does nothing when the menu closes, the server disallows sleep or the player is outside", function()
        local p = w:addPlayer({ fatigue = 0.2 })
        w:seat(p)
        local _, menu = w:openVehicleMenu(p)
        w.env.ISVehicleMenu.showRadialMenu(p)
        expect.eq(menu.slices, {}, "second press closes the menu")

        setMode("client", true)
        w.options.SleepAllowed = false
        expect.falsy(w:openVehicleMenu(p), "Sleep Allowed off")

        p.vehicle = nil
        w.env.ISVehicleMenu.showRadialMenu(p)
    end)
end)

---------------------------------------------------------------------------
-- Falling asleep
---------------------------------------------------------------------------

describe("falling asleep", function()
    it("sleeps near zombies, in pain and while panicking with the default options", function()
        local p = w:addPlayer({ zombies = 1, pain = 2, panic = 1 })
        w:confirmSleep(p)
        expect.truthy(p.asleep)
        expect.eq(w:called("addBadText"), {})
    end)

    for _, case in ipairs({
        { "Zombies", { zombies = 1 }, "IGUI_Sleep_NotSafe" },
        { "Pain", { pain = 2 }, "ContextMenu_PainNoSleep" },
        { "Panic", { panic = 1 }, "ContextMenu_PanicNoSleep" },
    }) do
        it("refuses like vanilla with Ignore " .. case[1] .. " off", function()
            w.vars["ignore" .. case[1]] = false
            local p = w:addPlayer(case[2])
            w:confirmSleep(p)
            expect.falsy(p.asleep)
            expect.eq(w:called("addBadText"), { { p, case[3] } })
        end)
    end

    it("checks zombies even in multiplayer without Sleep Needed, like vanilla", function()
        setMode("client", false)
        w.vars.ignoreZombies = false
        local p = w:addPlayer({ zombies = 1 })
        w:confirmSleep(p)
        expect.falsy(p.asleep)
    end)

    it("skips the pain and panic checks on sleeping pills and pain when exhausted", function()
        w.vars.ignorePain, w.vars.ignorePanic = false, false
        local p = w:addPlayer({ pain = 2, panic = 1, tablet = 2000 })
        w:confirmSleep(p)
        expect.truthy(p.asleep)

        local q = w:addPlayer({ pain = 2, fatigue = 0.9 })
        w:confirmSleep(q)
        expect.truthy(q.asleep)
    end)

    it("does nothing after an interrupted exercise", function()
        local p = w:addPlayer()
        p.vars.ExerciseEnded = false
        w:confirmSleep(p)
        expect.falsy(p.asleep)
        expect.eq(w:called("clearActionQueue"), {})
    end)

    it("rolls the sleep length like vanilla", function()
        -- ZombRand(5, 6.5) + 1 = 6 hours, 1 less in a good bed.
        local p = w:addPlayer({ fatigue = 0.5 })
        local bed = w:bed("goodBed")
        w.timeOfDay = 22
        w:confirmSleep(p, bed)
        expect.eq(w:called("setPlayerFallAsleep"), { { p, 5 } })
        expect.eq(p.wakeHour, 3)
        expect.eq({ p.bed, p.bedType, p.asleepTime }, { bed, "goodBed", 0 })

        -- ZombRand(10, 13) + 1 = 13 hours, 1 more in a bad bed, x 1.18, at most 16.
        local q = w:addPlayer({ fatigue = 1 })
        w.rand = HIGHEST
        q.traits[w.env.CharacterTrait.NEEDS_MORE_SLEEP] = true
        w:seat(q)
        w:confirmSleep(q)
        expect.eq(w:called("setPlayerFallAsleep")[2], { q, 16 })
        expect.eq(q.sounds, { "VehicleGoToSleep" })

        -- 6 hours x 0.7 on the floor x 0.5 for Insomniac, at least 3.
        local r = w:addPlayer({ fatigue = 0.5 })
        w.rand = function() return 0 end
        r.traits[w.env.CharacterTrait.INSOMNIAC] = true
        w:confirmSleep(r)
        expect.eq(w:called("setPlayerFallAsleep")[3], { r, 3 })
    end)

    it("wakes up on time in single-player whatever Auto-Wake in Multiplayer says", function()
        local p = w:addPlayer({ fatigue = 0.5 })
        w:confirmSleep(p, w:bed())
        expect.eq(p.wakeHour, 18)
        expect.eq(w:called("FadeOut"), { { 0, 1 } })
        expect.eq(w:called("save"), { { true } })
        expect.eq(w:called("SetCurrentGameSpeed"), { { 3 } })
    end)

    it("sets no wake-up time in multiplayer unless Auto-Wake in Multiplayer is on", function()
        setMode("client", true)
        local p = w:addPlayer({ fatigue = 0.5 })
        w:seat(p)
        w:confirmSleep(p)
        expect.eq(p.wakeHour, -1)
        expect.truthy(p.asleep)
        expect.eq(w:called("setPlayerFallAsleep"), {})
        expect.eq(w:called("sendClientCommand"), { { p, "player", "onVehicleSleep", { id = 0, isAsleep = true } } })

        -- 6 hours, 1 more on a car seat.
        w.vars.serverAutoWake = true
        w:confirmSleep(p)
        expect.eq(p.wakeHour, 19)
    end)

    it("treats a missing Auto-Wake in Multiplayer as off", function()
        setMode("client", true)
        w.env.SandboxVars.JustSleep = nil
        local p = w:addPlayer()
        w:confirmSleep(p)
        expect.eq(p.wakeHour, -1)
    end)
end)

---------------------------------------------------------------------------
-- Extra fatigue reduction
---------------------------------------------------------------------------

describe("extra fatigue reduction", function()
    it("is off by default", function()
        local p = w:addPlayer({ fatigue = 0.8, asleep = true })
        w:tenMinutes(6)
        expect.eq(p.stats.FATIGUE, 0.8)
    end)

    for _, m in ipairs({ { "single-player", "sp" }, { "a dedicated server", "server" } }) do
        it("lowers the fatigue of sleeping players every ten minutes in " .. m[1], function()
            w.mode, w.vars.extraFatigueReduction = m[2], 10
            local sleeping = w:addPlayer({ fatigue = 0.8, asleep = true })
            local awake = w:addPlayer({ fatigue = 0.8 })
            w:tenMinutes()
            expect.near(sleeping.stats.FATIGUE, 0.7)
            expect.eq(awake.stats.FATIGUE, 0.8)
        end)
    end

    it("does nothing on a multiplayer client, which gets its stats from the server", function()
        w.mode, w.vars.extraFatigueReduction = "client", 10
        local p = w:addPlayer({ fatigue = 0.8, asleep = true })
        w:tenMinutes()
        expect.eq(p.stats.FATIGUE, 0.8)
    end)

    it("takes 100% fatigue to 0 within 40 minutes at 25", function()
        w.vars.extraFatigueReduction = 25
        local p = w:addPlayer({ fatigue = 1, asleep = true })
        w:tenMinutes(3)
        expect.near(p.stats.FATIGUE, 0.25, 1e-6)
        w:tenMinutes(2)
        expect.eq(p.stats.FATIGUE, 0)
    end)
end)
