# ![Forever Lantern](docs/images/lantern.jpg)

**A quest planner and leveling guide for WoW Forever.** Should you finish the hunt nearby or head back to town for a gear upgrade? Lantern uses your quest log, location and talents to suggest the next stop. It updates the route as you play.

[![Download the in-game add-on for Windows and Linux](docs/images/download-addon.svg)](https://github.com/iboware/ForeverLantern/releases/download/v0.13.0/ForeverLantern-0.13.0-addon.zip)

**0.13.0** · WoW Forever 1.60.1 and 1.60.2 (PTR target) · [Release notes and checksums](https://github.com/iboware/ForeverLantern/releases/tag/v0.13.0) · [Optional desktop builds](#optional-desktop-builds)

[Install](#start-here) · [Find a quest](#quest-finder) · [Choose a route](#plan-your-current-log) · [Leveling, dungeons and professions](#guides) · [Player guide](docs/player-guide.md) · [Build and test](#source-and-tests)

## Start here

The same add-on ZIP works on Windows and Linux. All route planning, reward comparisons and guides run in game without a desktop app or AI account.

1. **Close WoW.** Extract the [add-on ZIP](https://github.com/iboware/ForeverLantern/releases/download/v0.13.0/ForeverLantern-0.13.0-addon.zip) into `_forever_/Interface/AddOns/`. Check for `ForeverLantern/ForeverLantern.toc` directly inside that folder.
2. **Enable [Questie](https://www.curseforge.com/wow/addons/questie)** for WoW Forever. It supplies quest locations, pickups and drop rates. Without it, you can still track your log, but some steps will have no destination.
3. **Choose an arrow in Menu → Navigation.** Lantern Native works on its own for direct bearings. [Shortest Path Forever](https://github.com/cjber/shortest-path-forever/releases/tag/v1.59.5) adds turns around terrain and known flight paths. Auto also recognizes Daylight SPF and TomTom.
4. **Restart WoW fully** so it finds the new modules. Type `/lantern show` and select **Route** to see your itinerary.

## Your guide

![A compact card shows six Dark Enforcers remaining. In combat only the count stays visible. Route shows both objectives followed by a single 900 XP turn-in.](docs/images/guide.svg)

*Illustrated previews throughout this page use sample data. Fonts, prices, quest availability and routes vary in game.*

The illustrations show an earlier layout. The card now includes a spyglass for search and shows known item drop chances beside quest progress. The card gives you one step at a time. **Route** groups objectives by quest and shows cumulative travel and completion estimates. In the example above, both objectives lead to one reward. The 900 XP counts once, at delivery.

- **Keep quests within reach.** Lantern suggests quests up to one level above yours by default. Change the limit under **Settings → Quest level**. Known elite and group objectives stay off automatic routes. Open **Route → Set aside** to see why a step was skipped or lock it manually. Ready hand-ins stay eligible.
- **Match your UI.** Open **Settings → Appearance** or type `/lantern theme`. Choose one of seven themes or edit four colors with the game picker. [Appearance controls](docs/player-guide.md#appearance)
- **Want a custom arrow?** Open `/lantern nav`, choose **Lantern Native** and drag the preview. Set its color, size and opacity. Return Home to see distance, estimated time and objective progress. Choose **Daylight SPF** to keep your Daylight theme.
- **Taking a detour?** Use **Pin** to keep a destination, then **Unpin** to return to the plan. Automatic waypoints start on. Use `/lantern pause` or `/lantern resume` to control them. You move your character and interact with the game yourself.
- **Crowded spawn?** Click **Skip** on the card to defer the current step for ten minutes. When no steps remain, **Restore** brings them back. You can also restore them from **Menu → Details**.
- **Prefer metres?** Type `/lantern units metric` for metres and kilometres. Use `/lantern settings` to adjust scale, background and the combat counter.

## Quest Finder

Open the spyglass on the card or choose **Menu → Quest Finder**. Type part of a name or an ID, for example `/lantern search The Cult of the Damned`. **Save** bookmarks a quest for this character. Questie supplies results beyond your log.

Select a quest to see what unlocks it. **Navigate** pins one place. **Follow chain** starts at an available prerequisite and updates the route as you accept, complete and turn in quests. For an accepted quest use **Prioritize**. Click **Chain >** on the card to review the goal or stop following. [Finder controls and limits](docs/player-guide.md#quest-finder)

## Plan your current log

Click the mode name on the card or use a command. Lantern remembers your choice per character.

| Goal | Mode | Command |
| --- | --- | --- |
| Finish mapped tasks and turn-ins with less backtracking | **Fastest** (default) | `/lantern fastest` |
| Collect XP sooner | **XP** | `/lantern xp` |
| Prioritize usable upgrades for your class and talents | **Items** | `/lantern items` |
| Weigh completion time, XP and gear together | **Balanced** | `/lantern balanced` |
| Include nearby solo quests | **Solo** | `/lantern solo` |
| Favor new quests nearby | **Explore** | `/lantern explore` |

A countdown flags timed quests. **At risk** means the estimated trip through turn-in exceeds the time left. With **Learning** on, Lantern refines estimates using your solo kill times, loot checks and observed respawns. Large routes use a limited search, so the fastest suggestion is an estimate.

[How travel, drops and rewards affect your route](docs/player-guide.md#plan-your-current-log)

## Guides

Open **Route → Guides** or type `/lantern guides`. Browsing leaves your waypoint in place.

![A level 17 character checks available quests in the Barrens. The Wailing Caverns checklist shows two quests in the log and a prerequisite for a locked quest.](docs/images/guides.svg)

### Leveling

`/lantern leveling` opens the chapter for your level. **14 chapters cover levels 1–60** for both factions. Your location, completed quests and prerequisites determine which pickups appear. With an empty log, turn on **Follow** to look beyond nearby quest givers. It starts off per character.

### Dungeon preparation

`/lantern dungeons` shows **28 dungeons** by suggested level. Check which quests you already have, trace a missing prerequisite and pin a quest giver or entrance. The list depends on Questie’s index. Check keys, attunements and faction access separately.

### Professions

`/lantern professions` covers **12 professions plus Rogue Lockpicking** from skill 1 to 300. Open your profession window to compare known recipes with your bags. Switch **Batch** between 1, 5 and 10 crafts to see what you still need.

![Alchemy shows two missing Silverleaf for five potions. Session shows 6300 XP in 30 minutes, or 12600 XP per hour, with a breakdown of time spent.](docs/images/progress.svg)

## Session performance

The session shown above earned 6,300 XP in 30 minutes. That’s a pace of **12,600 XP per hour**.

### Next zones

Open `/lantern next` to compare *estimated quest XP per hour* across nearby zones. Check `/lantern performance` for *actual XP per hour* this session, including kills and exploration. Use the combat and travel breakdown to see where your time went.

## Training

Click **Train** on the card or **Training** beside the spellbook. Visit trainers with all ranks visible to populate **Class**, **Weapon**, **Pet** and **Profession**. Check what is available, browse future levels and skip ranks in your shopping list. The class budget compares your wallet with the last prices you saw and suggests when to visit. You buy skills manually.

**Home** returns to the compact card. **Back** retraces your steps. Use **Menu** to jump to guides, quest details, gear, session statistics or settings. Open `/lantern gear` to adjust stat weights for your specialization. A positive score suggests a potential upgrade. You choose the reward.

[See the gear and trainer panels](docs/player-guide.md#class-and-specialization) · [Training budgets and learning](docs/player-guide.md#training) · [Navigation controls](docs/player-guide.md#choose-an-arrow)

## Experimental chat

The optional desktop companion adds ChatGPT to the guide. **The link starts off. We recommend leaving it off.** We have no confirmation from Blizzard that this integration is permitted. The standalone ZIP above excludes the link.

### Optional desktop builds

[![Download the optional Windows x64 desktop companion](docs/images/download-windows.svg)](https://github.com/iboware/ForeverLantern/releases/download/v0.13.0/ForeverLantern-0.13.0-windows-x64.zip) [![Download the optional Linux x64 desktop companion](docs/images/download-linux.svg)](https://github.com/iboware/ForeverLantern/releases/download/v0.13.0/ForeverLantern-0.13.0-linux-x64.zip)

Each desktop package includes the add-on. Read the [installation instructions, policy notes and data handling details](docs/companion.md) before enabling the link. Windows builds are unsigned. Linux capture requires X11 or XWayland.

## Uninstall

Close WoW and quit the companion after disconnecting. Remove only `ForeverLantern` and `ForeverLantern_R001` through `ForeverLantern_R096` under this client's Interface/AddOns. Remove the companion executable and its launcher if installed. Local settings are under the operating system's user configuration folder in `ForeverLantern`. WoW keeps per-character progress separately in its own SavedVariables.

## Source and tests

Install Go 1.27.5 or later, LuaJIT and Python 3 on Linux. Run the following in the project root.

```sh
go test -race ./...
bash build.sh
(cd dist && sha256sum --check SHA256SUMS)
```

The build script runs the Go tests and all seven Lua suites (`guide.lua`, `route.lua`, `advanced.lua`, `coach.lua`, `planning.lua`, `insights.lua` and `guides.lua`) before creating the portable add-on archive and the Linux and Windows x64 companion archives. The desktop app embeds the Lua source. The offline checks use a synthetic game log, synthetic frames, mocked OAuth and a streamed test response. The optional `tests/window.c` fixture can display the Lua test output in an isolated X server or a Windows test session. Never display synthetic frames over an active game.

## Automated releases

See the [release checklist](docs/releases.md) for version tags, build checks and publishing to GitHub and CurseForge.
