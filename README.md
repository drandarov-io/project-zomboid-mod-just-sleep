# Just Sleep

Sleep regardless of tiredness, pain, panic, zombies nearby, smell and time since last slept. In multiplayer nobody wakes up on a timer, so you can all wake up together. Intended for multiplayer servers with `SleepNeeded` on.

Supports **Build 42** (`42/`) and **Build 41** (root `media/`).

---

### Thumbnail

<img src="workshop/poster.png" alt="Thumbnail" width="800">

---

### Features (Build 42)

- Skips the vanilla sleep checks you choose in the bed menu, Sleep on Ground and the vehicle radial menu. A skipped check no longer greys out Sleep, and the tooltip shows only the bed comfort.
- Also skips them when the game checks zombies, pain and panic again as the character reaches the bed.
- Multiplayer: by default nobody wakes up on a timer. You sleep until you move, an alarm clock or something else wakes you, or 16 in-game hours have passed. Auto-Wake in Multiplayer brings back the vanilla wake-up.
- Extra Fatigue Reduction lowers fatigue faster while asleep.
- Single-player and split-screen keep the vanilla wake-up time.
- Sleep on Ground is still only offered above 90% fatigue, as in vanilla.

### Sandbox Options (Page: *Just Sleep*)

| Option | Default | Description |
|--------|---------|-------------|
| Ignore Last Slept | on | Go back to sleep right after waking up. |
| Ignore Pain | on | Sleep from the second pain moodle level on. |
| Ignore Panic | on | Sleep with the panic moodle. |
| Ignore Fatigue | on | Sleep in a bed or vehicle at 30% fatigue or less. |
| Ignore Zombies Nearby | on | Sleep while zombies can be seen, chase you or are very close. |
| Ignore Smell | on | Sleep in a vehicle with the smell moodle. |
| Extra Fatigue Reduction | 0 | Percentage points of fatigue removed every 10 in-game minutes asleep, 0 to 25. |
| Auto-Wake in Multiplayer | off | Wake up after the rolled sleep time in multiplayer, as in vanilla. |

In multiplayer vanilla only checks tiredness, zombies nearby and time since last slept in the menus when the server option `SleepNeeded` is on.

### Build 41

The root `media/` and `workshop/mod.info` are the published Build 41 version. It has no sandbox options and removes the tiredness, pain, panic and too-early checks from the sleep context menu.

---

### Development

`42/` is the Build 42 version. The root `media/` and `workshop/mod.info` are the Build 41 version.

| Prerequisite | Needed for |
|--------------|------------|
| PowerShell 7 | All scripts |
| [project-zomboid-mod-toolkit](https://github.com/drandarov-io/project-zomboid-mod-toolkit) cloned next to this repository | All scripts |
| LuaJIT on `PATH`: `winget install DEVCOM.LuaJIT`, then a new terminal | Unit tests |
| The toolkit's workspace `.emmyrc.json` in the folder above both repositories and its `setup-umbrella.ps1` run once, see [Tooling](https://github.com/drandarov-io/project-zomboid-mod-toolkit/blob/master/MODDING.md#tooling) | Static check |

#### Running the tests

```powershell
.\test.ps1                      # static check of the Build 42 Lua, then the unit tests
.\test.ps1 -Filter just_sleep   # only tests\just_sleep*_spec.lua
```

The static check runs `emmylua_check` against the Umbrella stubs and the vanilla Lua and skips the Build 41 `media/`. The unit tests in [tests/just_sleep_spec.lua](tests/just_sleep_spec.lua) load the real Build 42 Lua under LuaJIT with the game API faked in [tests/mocks.lua](tests/mocks.lua). [tests/SPEC.md](tests/SPEC.md) describes the behaviour they check. The script exits with 1 if the check reports an error or a test fails. The real menus, sleeping and waking, split-screen and multiplayer need the in-game tests in [tests/MANUALTESTS.md](tests/MANUALTESTS.md).

#### Deploying

```powershell
.\deploy_local.ps1            # copies the mod to %UserProfile%\Zomboid\Workshop\just-sleep
.\deploy_local.ps1 -Undeploy  # removes it again
```

The game lists the deployed copy as a local mod. The general debug tools, reload behaviour and log files are described in the toolkit's [MODDING.md](https://github.com/drandarov-io/project-zomboid-mod-toolkit/blob/master/MODDING.md#testing-in-debug-mode).

#### Testing on Build 42

The in-game tests, their setup and the debug tools they use are in [tests/MANUALTESTS.md](tests/MANUALTESTS.md).

#### Publishing

`workshop/workshop.txt` holds the Workshop item ID (2849442345), title, description, tags and visibility. Every upload replaces the title, description, tags, visibility and preview image of the Workshop page with these values, so edit them there and not in the uploader: the uploader only writes to the deployed copy, which the next deploy overwrites. Tags not listed in the game's `media/WorkshopTags.txt` are dropped.

1. Raise `modversion` in `42/mod.info`, and in `workshop/mod.info` when the Build 41 version changed.
2. Run `.\test.ps1`, then `.\deploy_local.ps1`.
3. Start the game through Steam. `-debug` isn't needed.
4. Main menu, WORKSHOP, Create and update items, select `just-sleep`, Next.
5. Check the details read from `workshop.txt`, Next.
6. Edit Change Notes, then Upload to Steam Workshop now!.

The uploader's pages and validation rules are in the toolkit's [Publishing to the Workshop](https://github.com/drandarov-io/project-zomboid-mod-toolkit/blob/master/MODDING.md#publishing-to-the-workshop).
