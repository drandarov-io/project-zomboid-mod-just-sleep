# Manual tests on Build 42

[just_sleep_spec.lua](just_sleep_spec.lua) checks the rules in [SPEC.md](SPEC.md) against a faked game. These tests check what only the running game shows: the real menus and tooltips, the vehicle radial menu, falling asleep and waking up, the moodles, split-screen and multiplayer. Build 41 (`media/`) is not covered.

Run [Setup](#setup) once, then the tests in order. Test 1 creates the save the others use.

## Setup

### Game

1. Add `-debug` to the game's Steam launch options (Properties, General, Launch Options).
2. Run `.\deploy_local.ps1` in the repository root.
3. Start the game and open Mods on the main menu.

   Expect: Just Sleep is listed with the Workshop preview image as its icon.

4. Enable Just Sleep.

### Test save

[1. Sandbox options](#1-sandbox-options) creates a sandbox save with every Just Sleep option at its default: every vanilla check is ignored, Extra Fatigue Reduction is 0 and Auto-Wake in Multiplayer is off. The tests turn single options off in the console, and [Before each test](#before-each-test) undoes that.

The save needs:

- A character without Insomniac, Needs Less Sleep and Needs More Sleep, so the sleep lengths below hold.
- A bed whose Sleep tooltip shows "Sleeping Comfort: Average". The character carries no pillow. Sleep is only offered while the character stands in the bed's room.
- A drivable car outside, with room to drive.

### Debug tools

The debug menu is the bug icon in the in-game sidebar. The Lua console opens with the `` ` `` key. The moodle levels and limits the checks use are in [SPEC.md](SPEC.md#engine-values).

| Tool | Where | Use for this mod |
|------|-------|------------------|
| Fatigue slider | General debuggers, Body tab | 0 to 1. 0.3 or less gives "Not tired enough to sleep." Sleep on Ground is only offered above 0.9 |
| Panic slider | General debuggers, Body tab | 0 to 100. Above 6 shows the panic moodle, which blocks sleep. Panic wears off, so set 50 |
| Game Speed slider | General debuggers, Game tab | Speeds up waiting while awake. While every player is asleep, single-player runs at its own sleep speed |
| Invisible | Cheats | Zombies don't come for the character, but still count as visible. Leave God Mode off: it resets fatigue |
| Fractures | Health panel (`H`), right-click a body part, Cheat, Part change, Toggle Fracture | Fractures on Left Thigh and Right Thigh give the Pain moodle within about 20 seconds, which blocks sleep. One thigh only gives Minor Pain, which doesn't. Cheat, Health Full (Body) heals them |
| Horde Manager | Right-click the ground, Debug, Main, Horde Manager | Spawn puts Number Of Zombies (default 1) at the Spawn At square, the square you right-clicked. Change Spawn Location picks another square, also from inside a car. Holding Shift turns Remove Zombies into Remove All Zombies. Remove Bodies removes the corpses around the Spawn At square |
| Spawn Vehicle | Right-click the ground, Debug, Main, Spawn Vehicle | Spawn puts the selected vehicle at the character. Get Key and Repair act on the nearest vehicle |
| Corpses | Lua console | `for i = 1, 6 do createRandomDeadBody(getPlayer():getSquare(), 0) end` puts 6 corpses on the character's square. With Decaying Corpse Health Impact above None (default Normal), the Bad Smell moodle follows |
| Too early | Lua console | `getPlayer():setLastHourSleeped(math.ceil(getPlayer():getHoursSurvived()))` makes the game treat the character as just woken up |
| Sandbox Settings | Debug menu | Changes the Just Sleep options of the running game. In single-player run `getSandboxOptions():toLua()` after Apply Changes, otherwise the mod still reads the old values. In multiplayer Apply Changes sends them to the server and every client. For a quick test, `SandboxVars.JustSleep.<key> = <value>` takes effect on the next menu, sleep or ten-minute tick but isn't saved. The keys are in [SPEC.md](SPEC.md#sandbox-options) |
| Sleep state | Lua console | `local p = getPlayer() print("asleep " .. tostring(p:isAsleep()) .. ", wake-up " .. p:getForceWakeUpTime() .. ", time " .. getGameTime():getTimeOfDay())`. The wake-up time and the time are hours of the day, -1 means no wake-up time |

Two engine behaviours can disturb a test:

- A nightmare wakes a sleeping character early in about 1 in 20 single-player sleeps, more often with the stress moodle. The character wakes up panicked. Repeat the step.
- A zombie within 3 tiles blocks sleep in any room and can wake a sleeping character. Tests that sleep near a zombie keep it 4 to 6 tiles away. Invisible keeps zombies from coming for the character, but they can wander.

### After a code change

Run `.\deploy_local.ps1`, quit to the main menu and load the save again. Do not use the per-file reload of the debug Lua file browser: it runs `Just_Sleep.lua` again on top of the loaded copy, which adds its context menu handler twice and wraps the vehicle menu twice.

### Before each test

1. If the character is asleep, wait until they wake. In multiplayer with Auto-Wake in Multiplayer off, press a movement key.
2. Set Fatigue to 0.5 and Panic to 0.
3. If a thigh is fractured, click Cheat, Health Full (Body) in the Health panel.
4. In the Horde Manager, hold Shift and click Remove All Zombies. If you created corpses, click Change Spawn Location, click their square and click Remove Bodies.
5. Run `getPlayer():setLastHourSleeped(math.floor(getPlayer():getHoursSurvived()) - 2)`. Waking up counts as having just slept, so without this the next sleep is too early.
6. Run `getSandboxOptions():toLua()` to undo option changes made in the console.
7. Set Game Speed to 1.
8. Print the sleep state.

   Expect: asleep false, wake-up -1.

## Tests

### 1. Sandbox options

1. Start a new sandbox game and open the Just Sleep page.

   Expect: these options, with these defaults:

   | Option | Default |
   |--------|---------|
   | Ignore Last Slept | On |
   | Ignore Pain | On |
   | Ignore Panic | On |
   | Ignore Fatigue | On |
   | Ignore Zombies Nearby | On |
   | Ignore Smell | On |
   | Extra Fatigue Reduction | 0, from 0 to 25 |
   | Auto-Wake in Multiplayer | Off |

2. Hover each option.

   Expect: the tooltip of each Ignore option quotes the refusal it skips. Extra Fatigue Reduction says that 25 takes 100% fatigue to 0% within 40 in-game minutes. Auto-Wake in Multiplayer starts with "Multiplayer only."

3. Start the game with the defaults and a character as described in [Test save](#test-save). Turn on Invisible.
4. Find a bed as described in [Test save](#test-save). Right-click it, open its submenu and hover Sleep.

   Expect: Sleep is available, and the tooltip shows only "Sleeping Comfort: Average".

5. Go outside and spawn a car with Spawn Vehicle. Click Get Key and Repair, and save the game.

### 2. Bed with every check failing

With the defaults, every check is ignored. Do [Before each test](#before-each-test) and stand in the bed's room.

1. Fracture both thighs and wait for the Pain moodle.
2. Run the too-early command. Set Fatigue to 0.1 and Panic to 50.
3. Open the Horde Manager on a square in the bed's room, in view and within 7 tiles of the character, and click Spawn.
4. Right-click the bed, open its submenu and hover Sleep.

   Expect: Sleep is available, and the tooltip shows only "Sleeping Comfort: Average".

5. Hold Shift and click Remove All Zombies. Click Sleep, then Yes.

   Expect: the character walks to the bed and lies down, the screen fades out and time speeds up.

6. Print the sleep state.

   Expect: asleep true, and a wake-up time 3 hours after the time printed. Fatigue 0.1 rolls 2 hours, which is raised to the minimum of 3.

7. Wait until the character wakes.

   Expect: they wake at the wake-up time.

8. Right-click the bed again and hover Sleep.

   Expect: Sleep is available, although the character just woke up.

### 3. Bed checks with their option off

Do one run per row. Each run turns one option off in the console and creates the condition it checks.

| Run | Console | Condition | Tooltip reason |
|-----|---------|-----------|----------------|
| a | `SandboxVars.JustSleep.ignoreFatigue = false` | Fatigue 0.1 | Not tired enough to sleep. |
| b | `SandboxVars.JustSleep.ignoreZombies = false` | One zombie spawned in the bed's room, in view | Not safe to sleep here. |
| c | `SandboxVars.JustSleep.ignoreLastSlept = false` | The too-early command | Can't get back to sleep. Try again later. |
| d | `SandboxVars.JustSleep.ignorePain = false` | Both thighs fractured, Pain moodle | Experiencing too much pain to sleep. |
| e | `SandboxVars.JustSleep.ignorePanic = false` | Panic 50 | Too panicked to sleep. |

1. Do [Before each test](#before-each-test) and stand in the bed's room.
2. Run the console command and create the condition.
3. Right-click the bed, open its submenu and hover Sleep.

   Expect: Sleep is greyed out. The tooltip shows the reason and below it "Sleeping Comfort: Average".

4. Run `getSandboxOptions():toLua()`, right-click the bed again and hover Sleep.

   Expect: Sleep is available, and the tooltip shows only the comfort.

Then check the cases vanilla lets through:

5. Do [Before each test](#before-each-test). Run `SandboxVars.JustSleep.ignorePain = false`, fracture only Left Thigh and wait about 20 seconds. Hover the bed's Sleep.

   Expect: Minor Pain shows, and Sleep stays available.

6. Fracture Right Thigh too and wait for the Pain moodle. Set Fatigue to 0.9 and hover Sleep.

   Expect: Sleep is available. Pain doesn't block above 0.85 fatigue.

7. Do [Before each test](#before-each-test). Run `SandboxVars.JustSleep.ignoreSmell = false` and the corpses command, wait for the Bad Smell moodle and hover Sleep.

   Expect: Sleep stays available. Only the vehicle menu checks smell.

### 4. Refused after confirming

After Yes the character walks to the bed. On arrival the mod checks zombies, pain and panic again, as vanilla does. The confirmation doesn't stop the game or other windows, so the condition can be created while it shows. Do one run per row:

| Run | Console | Condition, while the confirmation shows | Halo text |
|-----|---------|------------------------------------------|-----------|
| a | `SandboxVars.JustSleep.ignoreZombies = false` | Spawn one zombie in the bed's room, in view | Not safe to sleep here. |
| b | `SandboxVars.JustSleep.ignorePain = false` | Fracture both thighs and wait for the Pain moodle | Experiencing too much pain to sleep. |
| c | `SandboxVars.JustSleep.ignorePanic = false` | Set Panic to 50 | Too panicked to sleep. |

1. Do [Before each test](#before-each-test). For run a, open the Horde Manager on a square in the bed's room. For run b, open the Health panel.
2. Run the console command.
3. Right-click the bed and click Sleep. While "Are you sure you want to sleep?" shows, create the condition.
4. Click Yes.

   Expect: the character walks to the bed, the halo text shows in red above them, and they stay awake.

### 5. Sleep on Ground

Do [Before each test](#before-each-test) and go outside, away from beds.

1. Set Fatigue to 0.85 and right-click the ground.

   Expect: no Sleep on Ground. Vanilla only offers it above 0.9 fatigue.

2. Set Fatigue to 0.95 and right-click the ground.

   Expect: Sleep on Ground is available, without a tooltip.

3. Run `SandboxVars.JustSleep.ignoreZombies = false`. Open the Horde Manager on a square 4 to 6 tiles away, in view, and click Spawn. Right-click the ground.

   Expect: Sleep on Ground is greyed out with the tooltip "Not safe to sleep here.", without a comfort line.

4. Run `getSandboxOptions():toLua()`. Right-click the ground, click Sleep on Ground, then Yes.

   Expect: the character lies down where they stand and falls asleep, with the zombie still there.

5. Print the sleep state.

   Expect: a wake-up time 7 to 8.4 hours after the time printed. Fatigue 0.95 rolls 10 to 12 hours, and the ground scales that by 0.7.

### 6. Vehicle

Do [Before each test](#before-each-test).

1. Stand next to the car. Run the corpses command, fracture both thighs and open the Horde Manager.
2. Get into any seat. Click Change Spawn Location, click a square 4 to 6 tiles from the car, in view, and click Spawn.
3. Run the too-early command. Set Fatigue to 0.1 and Panic to 50. Wait for the Pain and Bad Smell moodles.
4. Press `V`.

   Expect: the radial menu has a Sleep slice.

5. For each row, run the console command and press `V`:

   | Console | Slice text |
   |---------|------------|
   | `SandboxVars.JustSleep.ignoreSmell = false` | It smells too bad to sleep. |
   | `SandboxVars.JustSleep.ignorePanic = false` | Too panicked to sleep. |
   | `SandboxVars.JustSleep.ignorePain = false` | Experiencing too much pain to sleep. |
   | `SandboxVars.JustSleep.ignoreLastSlept = false` | Can't get back to sleep. Try again later. |
   | `SandboxVars.JustSleep.ignoreZombies = false` | Not safe to sleep here. |
   | `SandboxVars.JustSleep.ignoreFatigue = false` | Not tired enough to sleep. |

   Expect: the slice shows the text and does nothing when selected. The options stay off, so each row adds a check that comes earlier in vanilla order and replaces the text.

6. Do [Before each test](#before-each-test) and sit in the driver seat. Start the engine, drive, and press `V` while the car moves.

   Expect: the slice shows "Stop the car first." and does nothing when selected.

7. Stop the car and turn the engine off. Spawn one zombie 4 to 6 tiles away, in view. Press `V`, select Sleep and click Yes.

   Expect: the go-to-sleep sound plays and the character falls asleep in the seat.

8. Print the sleep state.

   Expect: a wake-up time 7 hours after the time printed. A car seat counts as a bad bed, which adds 1 hour to the 6 of fatigue 0.5.

### 7. Extra Fatigue Reduction

Do [Before each test](#before-each-test).

1. Run `JSLog = function() local p = getPlayer() print("JS asleep " .. tostring(p:isAsleep()) .. ", fatigue " .. p:getStats():get(CharacterStat.FATIGUE)) end Events.EveryTenMinutes.Add(JSLog)`.

   Expect: a `JS` line every 10 in-game minutes in `%UserProfile%\Zomboid\console.txt`.

2. Set Fatigue to 1 and sleep in the bed.

   Expect: while asleep, fatigue drops by about 0.02 per line, the game's own recovery. For up to the first 2 in-game hours it may not drop at all.

3. Wait until the character wakes, then do [Before each test](#before-each-test).
4. Run `SandboxVars.JustSleep.extraFatigueReduction = 25`, set Fatigue to 1 and sleep in the bed.

   Expect: while asleep, fatigue drops by about 0.25 per line and is 0 after about 4 lines.

5. Wait until the character wakes. Run `Events.EveryTenMinutes.Remove(JSLog)`.

### 8. Split-screen

1. Connect a second controller and press A on it. Choose Add new player and create a character.
2. Run `ISWorldObjectContextMenu.onSleepWalkToComplete(1, nil)`.

   Expect: the second player falls asleep where they stand. Time doesn't speed up.

3. Run `ISWorldObjectContextMenu.onSleepWalkToComplete(0, nil)`.

   Expect: both players are asleep and time speeds up.

4. Run `print(getSpecificPlayer(0):getForceWakeUpTime() .. " " .. getSpecificPlayer(1):getForceWakeUpTime())`.

   Expect: two hours of the day, not -1. Split-screen keeps the timed wake-up.

5. Press a movement key for the first player.

   Expect: the first player wakes up. In split-screen, as in multiplayer, movement wakes a player.

6. Move the left stick of the second controller.

   Expect: the second player wakes up.

### 9. Multiplayer

1. Host from a `-debug` game. In the server settings, add the mod on the Mods page and turn on `SleepAllowed` and `SleepNeeded` on the Players page.
2. Join, create a character as described in [Test save](#test-save), find a bed as described there and turn on Invisible. Use the Fatigue and Panic sliders, not the console: only the sliders send the change to the server.
3. Set Fatigue to 0.1, right-click the bed, open its submenu and hover Sleep.

   Expect: Sleep is available, and the tooltip shows only the comfort.

4. Set Fatigue to 0.5. Right-click the bed, click Sleep, then Yes. Once asleep, print the sleep state.

   Expect: asleep true, wake-up -1. The screen fades out, and the clock speeds up while you are the only player online.

5. Wait more than 6 in-game hours.

   Expect: the character stays asleep.

6. Press a movement key.

   Expect: the character wakes up.

7. Do [Before each test](#before-each-test). Run `SandboxVars.JustSleep.serverAutoWake = true`, sleep in the bed and print the sleep state.

   Expect: a wake-up time 6 hours after the time printed. The character wakes at that hour without input.

8. Do [Before each test](#before-each-test). In Sandbox Settings, set Extra Fatigue Reduction to 25 and click Apply Changes. The reduction runs on the server, which a console change on the client doesn't reach.
9. Run the log command of [7. Extra Fatigue Reduction](#7-extra-fatigue-reduction), set Fatigue to 1 and sleep in the bed.

   Expect: while asleep, fatigue drops by about 0.25 per line.

10. Wake up and run `Events.EveryTenMinutes.Remove(JSLog)`. Set Extra Fatigue Reduction back to 0 with Apply Changes.
11. Quit, turn `SleepNeeded` off in the server settings and host again. Do [Before each test](#before-each-test) and run `SandboxVars.JustSleep.ignoreFatigue = false`, `SandboxVars.JustSleep.ignoreZombies = false` and `SandboxVars.JustSleep.ignoreLastSlept = false`. Set Fatigue to 0.1, run the too-early command and spawn one zombie in the bed's room, in view.
12. Right-click the bed, open its submenu and hover Sleep.

    Expect: Sleep is available. Without SleepNeeded vanilla skips the fatigue, zombie and too-early checks of the menus, and so does the mod.

13. Click Sleep, then Yes.

    Expect: "Not safe to sleep here." shows as halo text and the character stays awake. The check after confirming doesn't depend on SleepNeeded.

14. Quit, turn `SleepAllowed` off and host again. Set Fatigue to 0.95.

    Expect: the bed submenu has no Sleep and the vehicle radial menu has no sleep slice. Outside, Sleep on Ground is still offered.
