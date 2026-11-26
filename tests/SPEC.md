# Just Sleep behaviour on Build 42

This is the behaviour of [Just_Sleep.lua](../42/media/lua/client/Just_Sleep.lua), the Build 42 client code, and [Just_Sleep_Server.lua](../42/media/lua/server/Just_Sleep_Server.lua). [just_sleep_spec.lua](just_sleep_spec.lua) tests each rule against the real files with [mocks.lua](mocks.lua) standing in for the game. The mocks also rebuild vanilla's sleep option and vehicle menu, so the tests can check that the mod matches vanilla when every Ignore option is off. Vanilla refuses sleep when the character isn't tired, zombies are near, they woke up less than an hour ago, or they are in pain, panicking or, in a vehicle, smelly. The mod lets each of these checks be ignored with a sandbox option, can lower fatigue faster during sleep, and leaves out the timed wake-up in multiplayer. Line links point into `Just_Sleep.lua` unless they name another file. Build 41 (`media/`) is not covered.

The client reads `SandboxVars.JustSleep` on each use ([L8](../42/media/lua/client/Just_Sleep.lua#L8)), the server file on each tick ([Just_Sleep_Server.lua L4](../42/media/lua/server/Just_Sleep_Server.lua#L4)). Changing an option in the debug console therefore applies from the next menu, confirmed sleep or ten-minute tick.

## Legend

Diagram nodes are colored by where a value comes from. A condition that compares player state with an option is colored as the option. Uncolored nodes are the mod's own steps and state.

```mermaid
flowchart LR
    optionNode[Sandbox option]:::option
    traitNode[Trait modifier]:::trait
    constantNode[Hard-coded constant]:::constant
    engineNode[Engine or player state]:::engine

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

## Inputs

### Sandbox options

Defined in [sandbox-options.txt](../42/media/sandbox-options.txt) on the page Just Sleep. The fallback applies when the key is missing from `SandboxVars.JustSleep`. Only `false` turns an Ignore option off ([L11](../42/media/lua/client/Just_Sleep.lua#L11)).

| Option | Key | Type and range | Default | Fallback when missing | Used in |
|--------|-----|----------------|---------|-----------------------|---------|
| Ignore Last Slept | `ignoreLastSlept` | boolean | true | true | Menus |
| Ignore Pain | `ignorePain` | boolean | true | true | Menus, falling asleep |
| Ignore Panic | `ignorePanic` | boolean | true | true | Menus, falling asleep |
| Ignore Fatigue | `ignoreFatigue` | boolean | true | true | Menus |
| Ignore Zombies Nearby | `ignoreZombies` | boolean | true | true | Menus, falling asleep |
| Ignore Smell | `ignoreSmell` | boolean | true | true | Vehicle menu |
| Extra Fatigue Reduction | `extraFatigueReduction` | integer 0 to 25 | 0 | 0 ([Just_Sleep_Server.lua L4](../42/media/lua/server/Just_Sleep_Server.lua#L4)) | Extra fatigue reduction |
| Auto-Wake in Multiplayer | `serverAutoWake` | boolean | false | false ([L150](../42/media/lua/client/Just_Sleep.lua#L150)) | Wake-up |

### Server options

Vanilla reads these on a multiplayer client only. The mod reads `SleepNeeded` with the same rule ([L22](../42/media/lua/client/Just_Sleep.lua#L22)).

| Option | Single-player and split-screen | Multiplayer client |
|--------|--------------------------------|--------------------|
| SleepAllowed | Not read | Off: vanilla adds no Sleep to bed submenus and no vehicle sleep slice, so the mod has nothing to change. Sleep on Ground is still offered. On: a confirmed sleep takes the multiplayer branch ([L158](../42/media/lua/client/Just_Sleep.lua#L158)) |
| SleepNeeded | Counts as on | Off: both menus skip the fatigue, zombie and too-early checks, as in vanilla. The zombie check after confirming still runs ([L117](../42/media/lua/client/Just_Sleep.lua#L117)) |

### Sleep checks

The vanilla checks, the option that ignores each and where each applies. The thresholds are vanilla's, repeated in the mod because it re-evaluates the checks. "Without sleeping pills" means a sleeping tablet effect below 2000.

| Check | Fails when | Text key | Ignored by | Context menu | Vehicle menu | After confirming |
|-------|------------|----------|------------|--------------|--------------|------------------|
| Fatigue | Fatigue is 0.3 or less | `IGUI_Sleep_NotTiredEnough` | Ignore Fatigue | With SleepNeeded | With SleepNeeded | No |
| Moving car | The car isn't stopped | `IGUI_PlayerText_CanNotSleepInMovingCar` | Nothing | Not offered in a vehicle | Always | No |
| Zombies | A zombie is visible, chasing or very close | `IGUI_Sleep_NotSafe` | Ignore Zombies Nearby | With SleepNeeded | With SleepNeeded | Always |
| Too early | Hours survived minus the last hour slept is 1 or less | `ContextMenu_NoSleepTooEarly` | Ignore Last Slept | With SleepNeeded | With SleepNeeded | No |
| Pain | PAIN moodle 2 or more and fatigue 0.85 or less, without sleeping pills | `ContextMenu_PainNoSleep` | Ignore Pain | Yes | Yes | Yes |
| Panic | PANIC moodle 1 or more, without sleeping pills | `ContextMenu_PanicNoSleep` | Ignore Panic | Yes | Yes | Yes |
| Smell | NOXIOUS_SMELL moodle 1 or more, without sleeping pills | `ContextMenu_SmellNoSleep` | Ignore Smell | No | Yes | No |

[blockReasons](../42/media/lua/client/Just_Sleep.lua#L20) collects the reasons for both menus in vanilla order. The moving-car and smell checks only run with a vehicle.

```mermaid
flowchart TD
    start([Menu opened]) --> fatigue{"Fatigue check fails<br>and Ignore Fatigue off"}:::option
    fatigue -- "yes: IGUI_Sleep_NotTiredEnough" --> moving
    fatigue -- no --> moving{"In a moving car"}:::engine
    moving -- "yes: IGUI_PlayerText_CanNotSleepInMovingCar" --> zombies
    moving -- no --> zombies{"Zombie check fails<br>and Ignore Zombies Nearby off"}:::option
    zombies -- "yes: IGUI_Sleep_NotSafe" --> early
    zombies -- no --> early{"Too-early check fails<br>and Ignore Last Slept off"}:::option
    early -- "yes: ContextMenu_NoSleepTooEarly" --> done([Reasons])
    early -- no --> pills{"Sleeping tablet effect below 2000"}:::engine
    pills -- no --> done
    pills -- yes --> pain{"Pain check fails<br>and Ignore Pain off"}:::option
    pain -- "yes: ContextMenu_PainNoSleep" --> done
    pain -- no --> panic{"Panic check fails<br>and Ignore Panic off"}:::option
    panic -- "yes: ContextMenu_PanicNoSleep" --> done
    panic -- no --> smell{"In a car, smell check fails<br>and Ignore Smell off"}:::option
    smell -- "yes: ContextMenu_SmellNoSleep" --> done
    smell -- no --> done

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

- The fatigue, moving-car and zombie checks each add their reason independently ([L26](../42/media/lua/client/Just_Sleep.lua#L26)).
- From the too-early check on, the checks form vanilla's else-if chain ([L29](../42/media/lua/client/Just_Sleep.lua#L29)), so at most one of too early, pain, panic and smell is reported. An ignored check counts as passed and the chain goes on to the next. Example: a player who just woke up and is panicking is refused for the too-early check with every option off, and for panic with only Ignore Last Slept on.
- With every option on, the list is empty except for a moving car.

### Traits

The vanilla sleep traits only change the sleep length, as in vanilla.

| Trait | ID | Sleep hours |
|-------|----|-------------|
| Insomniac | `CharacterTrait.INSOMNIAC` | x 0.5 ([L141](../42/media/lua/client/Just_Sleep.lua#L141)) |
| Needs Less Sleep | `CharacterTrait.NEEDS_LESS_SLEEP` | x 0.75 ([L142](../42/media/lua/client/Just_Sleep.lua#L142)) |
| Needs More Sleep | `CharacterTrait.NEEDS_MORE_SLEEP` | x 1.18 ([L143](../42/media/lua/client/Just_Sleep.lua#L143)) |

### Engine values

Java paths are in the decompiled Build 42 code, Lua paths in the game folder.

| Value | Source | Behaviour |
|-------|--------|-----------|
| Fatigue | `CharacterStat.FATIGUE`, `Stats.java:78-91` | 0 to 1. `set`, `add` and `remove` clamp to that range. |
| PAIN moodle level | Pain, `MoodleStat.java:20` | The number of thresholds 10, 20, 50, 75 the pain is above. Level 2 needs pain above 20. |
| PANIC moodle level | Panic, `MoodleStat.java:14` | Thresholds 6, 30, 65, 80. Level 1 needs panic above 6. |
| NOXIOUS_SMELL moodle level | `Moodle.java:552-569`, `BodyDamage.java:2466-2525`, `CorpseCount.java:45-100` | Highest level in a toxic building. Otherwise level 1 or more while the corpse sickness rate is above 0. That needs Decaying Corpse Health Impact other than None and more than 5 corpses, fresh ones included, in the 3 x 3 chunks (24 x 24 tiles) around the player on the same level. Inside a building only corpses in the same building count; outside, including in a vehicle, all do. With Zombie Health Impact on, living zombies count too. |
| Zombies near | `getNumVisibleZombies`, `getNumChasingZombies`, `getNumVeryCloseZombies`, `IsoPlayer.java:5767-5980`, `IsoZombie.java:3091` | Visible: a seen zombie within 7 tiles, at most one level below, not a ghost or fake dead, in the player's room or both outside, plus 2 for each newly spotted zombie within 4 tiles on the same level, or within 7 tiles once more than 4 are counted. Very close: a seen zombie within 3 tiles in any room. Chasing: zombies whose target is the player. No zombie is counted as visible or very close while the player is asleep. |
| `ZombRand(min, max)` | `LuaManager.java:6091`, `RandAbstract.java:33-50` | Truncates both bounds toward zero, then returns an integer in `[min, max)`. Returns `min` when they are equal. |
| `getBedQuality(player, bed)` | `media/lua/client/ISUI/ISWorldObjectContextMenu.lua:2951-3019` | `badBed` in a vehicle. Without a bed `floor`, otherwise the bed's `BedType` or `averageBed`. Gets the `Pillow` suffix for a pillow in a hand, in the vehicle seat, on the player's square without a bed, or on any square of the bed. Vanilla's tooltip uses a Java copy that skips the bed's last square ([below](#context-menu)). |
| Fatigue recovery while asleep | `IsoPlayer.java:3085-3127` | The engine's own recovery, scaled by the bed type: averageBedPillow 1.05, goodBed 1.1, goodBedPillow 1.15, badBed 0.9, badBedPillow 0.95, floor 0.6, floorPillow 0.75. |
| Wake-up time | `IsoPlayer.processWakingUp`, `IsoPlayer.java:3163-3203` | A wake-up time of 0 becomes 9. Wakes the sleeper when the time of day passes the wake-up time, after 16 hours asleep, on movement or aim input on a multiplayer client or in split-screen, or when `forceAwake` was called. A time of -1 is never passed. Sets the time back to -1 on waking. |
| Other wake-ups | `IsoGameCharacter.forceAwake` (`IsoGameCharacter.java:3179`) and its callers, `SleepingEvent.java:290-317` | Attacks and bites, damage at overall health 10 or less, fire, a hypothermia or hyperthermia moodle of 3 or more, a broken door, window or barricade of the player's building, alarm clocks. `SleepingEvent.update` runs for every local sleeper and wakes them with panic + 70 and stress + 0.5 when the very close count is above 0; nightmares and zombie intruders are only set up by `setPlayerFallAsleep`, so not on a multiplayer client. |
| Multiplayer fast forward | `GameServer.java:1031` | The server speeds up time while SleepAllowed is on, at least one player is online and all of them are asleep. |

### Constants

| Constant | Value | Code |
|----------|-------|------|
| Not tired enough | Fatigue 0.3 or less | [L26](../42/media/lua/client/Just_Sleep.lua#L26) |
| Too early | 1 hour since the last hour slept | [L29](../42/media/lua/client/Just_Sleep.lua#L29) |
| Sleeping pills | Tablet effect 2000 | [L31](../42/media/lua/client/Just_Sleep.lua#L31) |
| Pain doesn't block above | Fatigue 0.85 | [L32](../42/media/lua/client/Just_Sleep.lua#L32) |
| Sleep roll | `ZombRand(fatigue x 10, fatigue x 13) + 1` | [L136](../42/media/lua/client/Just_Sleep.lua#L136) |
| Bed adjustment to sleep hours | goodBed -1, badBed +1, floor x 0.7 | [L138](../42/media/lua/client/Just_Sleep.lua#L138) |
| Sleep length | 3 to 16 hours | [L144](../42/media/lua/client/Just_Sleep.lua#L144) |
| Multiplayer wake-up time with Auto-Wake in Multiplayer off | -1 | [L150](../42/media/lua/client/Just_Sleep.lua#L150) |
| Game speed once everyone sleeps | 3 | [L172](../42/media/lua/client/Just_Sleep.lua#L172) |
| Extra reduction interval | 10 in-game minutes | [Just_Sleep_Server.lua L3](../42/media/lua/server/Just_Sleep_Server.lua#L3) |
| Extra reduction step | Extra Fatigue Reduction / 100 | [Just_Sleep_Server.lua L12](../42/media/lua/server/Just_Sleep_Server.lua#L12) |

## Context menu

Vanilla builds the sleep option in Java (`ISWorldObjectContextMenuLogic.doSleepOption`, `ISWorldObjectContextMenuLogic.java:4055-4125`). The mod only changes options vanilla has already added:

| Option | Vanilla adds it when |
|--------|----------------------|
| Sleep, in a bed's submenu | A bed was clicked that isn't a chair, it is in the player's room, and in multiplayer SleepAllowed is on (`ISWorldObjectContextMenuLogic.java:1693-1705`, `4063`) |
| Sleep on Ground, or Sleep on Ground with Pillow | No bed was clicked and fatigue is above 0.9 (`ISWorldObjectContextMenuLogic.java:974`, `1662`). SleepAllowed isn't checked |
| None | The player is in a vehicle (`ISWorldObjectContextMenuLogic.java:4056`) |

`OnFillWorldObjectContextMenu` runs [fixSleepOptions](../42/media/lua/client/Just_Sleep.lua#L66) after vanilla built the menu. It skips the pass in which the game only tests whether the menu has entries ([L82](../42/media/lua/client/Just_Sleep.lua#L82)).

```mermaid
flowchart TD
    fill([OnFillWorldObjectContextMenu]):::engine --> test{"Only testing"}:::engine
    test -- yes --> nothing([Nothing changes])
    test -- no --> find["Each option that calls ISWorldObjectContextMenu.onSleep,<br>at the top level or in a submenu"]
    find --> reasons["Reasons without a vehicle"]
    reasons --> any{"Any reason"}
    any -- yes --> blocked["Not available, tooltip shows the last reason"]
    any -- no --> available[Available]
    blocked --> bed{"A bed was clicked"}:::engine
    available --> bed
    bed -- yes --> comfort["Tooltip adds Sleeping Comfort from getBedQuality"]
    bed -- no --> done([Option fixed])
    comfort --> done

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

- Options are found by their action ([L69](../42/media/lua/client/Just_Sleep.lua#L69)), also when vanilla wrapped them in a get-up option, which moves the action and the bed into `param1` and `param2` ([L71](../42/media/lua/client/Just_Sleep.lua#L71)).
- The tooltip shows the last reason ([L50](../42/media/lua/client/Just_Sleep.lua#L50)), because vanilla lets each failing check overwrite it.
- The vanilla tooltip is reused when there is one, otherwise a new one is added ([L57](../42/media/lua/client/Just_Sleep.lua#L57)). With nothing to show it is removed ([L61](../42/media/lua/client/Just_Sleep.lua#L61)).
- Smell isn't checked in the context menu, as in vanilla.
- Pain never blocks Sleep on Ground: vanilla offers it above 0.9 fatigue, and the pain check needs 0.85 or less.
- The comfort comes from the Lua `getBedQuality`, which the sleep itself also uses. Vanilla's tooltip uses the Java copy, which skips the bed's last square when looking for a pillow, so with a pillow there the mod shows "with Pillow" where vanilla didn't.

| Reasons | Bed clicked | Tooltip |
|---------|-------------|---------|
| None | No | None |
| None | Yes | Sleeping Comfort: Good |
| One or more | No | The last reason |
| One or more | Yes | The last reason `<BR>` Sleeping Comfort: Good |

## Vehicle radial menu

[ISVehicleMenu.showRadialMenu](../42/media/lua/client/Just_Sleep.lua#L91) is wrapped. Vanilla adds one sleep slice with the texture `vehicle_sleep.png`, either Sleep or the first failing check without an action (`media/lua/client/Vehicles/ISUI/ISVehicleMenu.lua:190-228`). After vanilla, the mod looks for that slice and sets:

- the text to the first reason with the vehicle ([L101](../42/media/lua/client/Just_Sleep.lua#L101)), or Sleep when there is none,
- the action to `ISVehicleMenu.onSleep` only when there is no reason ([L103](../42/media/lua/client/Just_Sleep.lua#L103)).

Nothing changes outside a vehicle ([L94](../42/media/lua/client/Just_Sleep.lua#L94)), when the key press closed the menu, or on a multiplayer client with SleepAllowed off, where vanilla adds no sleep slice. A moving car always blocks, and `ISVehicleMenu.onSleep` refuses again with a halo text if the car started moving before the click (`ISVehicleMenu.lua:1196`).

## Falling asleep

Confirming "Are you sure you want to sleep?" calls `ISWorldObjectContextMenu.onSleepWalkToComplete`: for a bed after walking to it, for Sleep on Ground at once (`ISWorldObjectContextMenu.lua:987-1032`), and in a vehicle without a bed (`ISVehicleMenu.lua:1215-1220`). The confirmation dialog doesn't block other UI, so the player's state can change before the click. The mod replaces the function ([L115](../42/media/lua/client/Just_Sleep.lua#L115)) with vanilla's (`ISWorldObjectContextMenu.lua:1034-1111`) plus the zombie, pain and panic options and the multiplayer wake-up time.

```mermaid
flowchart TD
    confirm([Sleep confirmed]):::engine --> zombies{"Zombie check fails<br>and Ignore Zombies Nearby off"}:::option
    zombies -- yes --> notSafe([Halo IGUI_Sleep_NotSafe, stays awake])
    zombies -- no --> pills{"Sleeping tablet effect below 2000"}:::engine
    pills -- yes --> pain{"Pain check fails<br>and Ignore Pain off"}:::option
    pain -- yes --> painHalo([Halo ContextMenu_PainNoSleep, stays awake])
    pain -- no --> panic{"Panic check fails<br>and Ignore Panic off"}:::option
    panic -- yes --> panicHalo([Halo ContextMenu_PanicNoSleep, stays awake])
    panic -- no --> exercise
    pills -- no --> exercise{"ExerciseEnded is false"}:::engine
    exercise -- yes --> nothing([Nothing happens])
    exercise -- no --> sleep["Action queue cleared, sleep hours rolled,<br>bed and bed type set, asleep"]
    sleep --> autoWake{"Multiplayer client and<br>Auto-Wake in Multiplayer off"}:::option
    autoWake -- yes --> noTime["Wake-up time -1"]:::constant
    autoWake -- no --> wakeHour[Wake-up time = wake hour]
    noTime --> client{"Multiplayer client with SleepAllowed"}:::engine
    wakeHour --> client
    client -- yes --> mp["Fade out, in a vehicle send player onVehicleSleep"]
    client -- no --> sp["setPlayerFallAsleep, fade out"]
    sp --> all{"All players asleep"}:::engine
    all -- yes --> speed[Game speed 3, save]

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

- The zombie check here doesn't depend on SleepNeeded ([L117](../42/media/lua/client/Just_Sleep.lua#L117)), as in vanilla. With SleepNeeded off and Ignore Zombies Nearby off, the menus offer Sleep near zombies, but confirming refuses.
- Pain and panic are separate checks here ([L122](../42/media/lua/client/Just_Sleep.lua#L122), [L126](../42/media/lua/client/Just_Sleep.lua#L126)), as in vanilla. Fatigue, too early and smell aren't checked again.
- The vehicle sound `VehicleGoToSleep` plays in a vehicle ([L154](../42/media/lua/client/Just_Sleep.lua#L154)).
- A multiplayer client with SleepAllowed stops after the fade ([L158](../42/media/lua/client/Just_Sleep.lua#L158)), as in vanilla, so `setPlayerFallAsleep` and the speed change don't happen there. Sleep on Ground confirmed on a client with SleepAllowed off takes the single-player branch, as in vanilla.
- Ignore Zombies Nearby doesn't stop the engine's own wake-up from very close zombies (see [Other wake-ups](#engine-values)).

### Sleep length

```mermaid
flowchart TD
    fatigue[Fatigue]:::engine --> roll["ZombRand(fatigue x 10, fatigue x 13) + 1"]
    spot["Bed, vehicle or ground, pillow"]:::engine --> bed{Bed type}
    roll --> bed
    bed -- "goodBed, goodBedPillow" --> minus["- 1"]:::constant
    bed -- "badBed, badBedPillow" --> plus["+ 1"]:::constant
    bed -- "floor, floorPillow" --> scale["x 0.7"]:::constant
    bed -- "averageBed, averageBedPillow" --> same[No change]
    minus & plus & scale & same --> sleepTraits["Insomniac x 0.5<br>Needs Less Sleep x 0.75<br>Needs More Sleep x 1.18"]:::trait
    sleepTraits --> clamp["3 to 16"]:::constant
    clamp --> hours[Sleep hours]
    hours --> wake["Wake hour = time of day + sleep hours, minus 24 past midnight"]
    timeOfDay[Time of day]:::engine --> wake

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

The formula is vanilla's. `setBed` and `setBedType` ([L147](../42/media/lua/client/Just_Sleep.lua#L147)) store the bed and the bed type, which scales the engine's fatigue recovery during the sleep. Examples with the lowest roll:

| Case | Sleep hours | Wake hour |
|------|-------------|-----------|
| Fatigue 0.5, average bed, 12:00 | 5 + 1 = 6 | 18 |
| Fatigue 0.5, good bed, 22:00 | 5 + 1 - 1 = 5 | 3 |
| Fatigue 0.5, car seat, 12:00 | 5 + 1 + 1 = 7 | 19 |
| Fatigue 0.5, floor, Insomniac | 6 x 0.7 x 0.5 = 2.1, raised to 3 | time of day + 3 |
| Fatigue 1, highest roll, car seat, Needs More Sleep | (12 + 1 + 1) x 1.18 = 16.52, lowered to 16 | time of day + 16 |

### Wake-up

| Game | Auto-Wake in Multiplayer | Wake-up time ([L150](../42/media/lua/client/Just_Sleep.lua#L150)) | The player wakes |
|------|--------------------------|-------------------------------------------------------------------|------------------|
| Single-player | Not read | Wake hour | At the wake hour, after 16 hours asleep or from another wake-up |
| Split-screen | Not read | Wake hour | Also on movement or aim input |
| Multiplayer client | Off, the default | -1 | On movement or aim input, after 16 hours asleep or from another wake-up |
| Multiplayer client | On | Wake hour | At the wake hour, on movement or aim input, after 16 hours asleep or from another wake-up |

With Auto-Wake in Multiplayer off, sleepers stay asleep while the server fast-forwards, until each of them moves. Nobody is woken by their own roll, so the players can wake up together.

## Extra fatigue reduction

[Just_Sleep_Server.lua](../42/media/lua/server/Just_Sleep_Server.lua) runs every ten in-game minutes ([L3](../42/media/lua/server/Just_Sleep_Server.lua#L3)). Multiplayer clients skip the engine's stat calculation and get their stats from the server, so a client does nothing ([L5](../42/media/lua/server/Just_Sleep_Server.lua#L5)). In single-player, split-screen and on the server, every sleeping player loses Extra Fatigue Reduction / 100 fatigue ([L12](../42/media/lua/server/Just_Sleep_Server.lua#L12)), on top of the engine's recovery and not below 0. The players are the server's online players or the local players ([L8](../42/media/lua/server/Just_Sleep_Server.lua#L8)).

```mermaid
flowchart LR
    tick([EveryTenMinutes]):::engine --> client{"Multiplayer client"}:::engine
    client -- yes --> nothing([Nothing happens])
    client -- no --> amount{"Extra Fatigue Reduction above 0"}:::option
    amount -- no --> nothing
    amount -- yes --> each[Each sleeping player]
    each --> remove["Fatigue - option / 100, not below 0"]

    classDef option fill:#dbeafe,stroke:#2563eb,color:#1e3a8a
    classDef trait fill:#ffedd5,stroke:#ea580c,color:#7c2d12
    classDef constant fill:#e5e7eb,stroke:#6b7280,color:#111827
    classDef engine fill:#dcfce7,stroke:#16a34a,color:#14532d
```

The ticks fall on the in-game clock's ten-minute marks, so the first one comes up to 10 minutes after falling asleep. Without the engine's recovery, a sleeper at fatigue 1 reaches:

| Ticks | At 10 | At 25 |
|-------|-------|-------|
| 1 | 0.9 | 0.75 |
| 2 | 0.8 | 0.5 |
| 3 | 0.7 | 0.25 |
| 4 | 0.6 | 0 |
| 10 | 0 | 0 |
