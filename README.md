# Forever Lantern

![Forever Lantern — quest planning for WoW Forever](docs/images/lantern.svg)

**0.8.0 · WoW Forever 1.60.1 · Linux and Windows**

Restart WoW after updating to 0.8.0. Open **Route → Guides** for leveling, dungeon preparation and professions.

[![Download for Windows x64 (ZIP)](docs/images/download-windows.svg)](https://github.com/iboware/ForeverLantern/releases/download/v0.8.0/ForeverLantern-0.8.0-windows-x64.zip) &nbsp; [![Download for Linux x64 (ZIP)](docs/images/download-linux.svg)](https://github.com/iboware/ForeverLantern/releases/download/v0.8.0/ForeverLantern-0.8.0-linux-x64.zip)

[Add-on only](https://github.com/iboware/ForeverLantern/releases/download/v0.8.0/ForeverLantern-0.8.0-addon.zip) · [Desktop installation](#optional-desktop-builds) · [Release notes and checksums](https://github.com/iboware/ForeverLantern/releases/tag/v0.8.0)

Plan a route through your open quests, from the next objective to the final hand-in. Choose the fastest estimated trip, put XP or gear upgrades first, or balance all three. The guide runs inside WoW without a desktop app or AI account.

[Install](#start-here) · [Controls](#your-guide) · [Guides](#guides) · [Session](#session-performance) · [Next zones](#next-zones) · [Assist](#assist) · [Route planning](#plan-your-current-log) · [Experimental chat](#experimental-chat) · [Build and test](#source-and-tests)

![The compact card shows six Dark Enforcers left. Combat mode shows just the counter. Route groups both objectives and the future hand-in under one quest.](docs/images/guide.svg)

*Illustrated previews use the add-on’s layout and sample quest data. Fonts and scale may vary in game.*

## Start here

For the in-game guide alone, use the same add-on ZIP on Windows and Linux. If you downloaded a desktop package above, follow the [desktop installation steps](#optional-desktop-builds) instead of steps 1 and 2.

1. Close WoW and download the [add-on ZIP](https://github.com/iboware/ForeverLantern/releases/download/v0.8.0/ForeverLantern-0.8.0-addon.zip).
2. Extract it into `_forever_/Interface/AddOns/`. Check that the file is at `_forever_/Interface/AddOns/ForeverLantern/ForeverLantern.toc`.
3. Install Questie for map markers. Add Shortest Path Forever for terrain and flights.
4. Start WoW and type `/lantern show`. Click **Route** to see your full itinerary.

### Map data and navigation

On each operating system, install the Forever editions of these add-ons separately and enable them for your character. Their code and data are outside this repository.

- **[Questie](https://www.curseforge.com/wow/addons/questie)** supplies objective and hand-in markers, nearby pickups, drop rates and fallback XP. The integration targets Questie 12.22.0. Without Questie, Lantern still reads the quest log but may have no locations to plan.
- **[Shortest Path Forever 1.59.5](https://github.com/cjber/shortest-path-forever/releases/tag/v1.59.5)** adds walking paths around terrain, transport plans and waypoint guidance. Lantern uses the [routing API](https://github.com/cjber/shortest-path-forever/blob/v1.59.5/docs/api.md) in version 2.15 or later in the 2.x series. Check your flight discoveries and transport settings in that add-on.
- **TomTom** can provide a waypoint arrow when Shortest Path Forever is unavailable.

## Your guide

- `/lantern show` opens the guide. `/lantern` toggles it. The compact card opens by default with the quest, the immediate task, progress and direction. Drag the title to move it. **Back** or `/lantern compact` returns to the card.
- Click the mode name to choose a plan directly. **Fastest** is the initial setting. Your selection is saved per character. **Solo** and **Explore** also suggest nearby quests.
- **Route** or `/lantern route` swaps the card for a scrollable itinerary. Adjacent steps for the same quest share a heading. Times are cumulative. Rewards appear at delivery. **Then turn in** is a preview until the quest is complete. Clicking a preview locks its next unfinished objective. Click any other step to lock it. Hover to see travel notes, observed pace and reward details.
- **Auto navigation** starts on by default and remembers each character’s choice. Lantern guides you to the current step through Shortest Path Forever or TomTom. **Pause** and **Resume** control automatic directions. You can also type `/lantern pause` or `/lantern resume`. Planning continues while paused. Changes to guidance wait until combat ends.
- **Pin** keeps a specific location through route changes until you choose **Unpin**, finish the step or defer it. Manual pins work while paused. Right-click **Pin** to clear Lantern’s marker and pause. Shift-click toggles automatic navigation. Lantern waits for other active journeys, map pins and TomTom targets to clear before starting a new automatic route.
- The automatic marker hides within 12 yards (11 m) of the current spot and returns if you move more than 20 yards (18 m) away. Your objective stays on the card. Manual pins remain visible on arrival.
- **…** or `/lantern details` opens the current task, location, travel notes, reward, XP, talent profile and controls. **Later** defers the current step for ten minutes. **Restore** clears deferrals and unlocks the route. **Log** opens the quest or map. **Ask AI** appears here when the experimental link is enabled.
- Click **Yards** in Details or type `/lantern units metric` for metres and kilometres. Click **m / km** or type `/lantern units yards` to switch back. Lantern remembers each character’s choice. This changes only the display in Lantern. Other navigation add-ons have their own units.
- Open **Settings** from Route, Details or Assist, or type `/lantern settings`. **Back** returns to the previous panel. Adjust **Scale** and **Background** here. **Combat mini** reduces the guide to a single line during combat and restores the previous view afterwards. These settings are saved per character. `/lantern reset` restores the default layout, removes the lock and clears deferrals.
- `/lantern stats` reports recorded turn-ins, quest XP and the last ten hand-ins. History begins at installation and is saved by WoW per character on logout or UI reload. There is no account-wide or Windows/Linux sync.

## Guides

Choose **Route → Guides** or type `/lantern guides`. Switch between **Level 1-60**, **Dungeons** and **Professions** at the bottom of the panel. **Back** returns to the list or route. Browsing keeps the current waypoint. Select a location to pin it and **Unpin** to resume normal guidance. These tools run locally in both the standalone and desktop editions.

### Leveling

`/lantern leveling` opens the chapter matching your level, with faction-specific starting areas, nearby work and a preview of later chapters. The 14 chapters cover both factions through level 60, including Zephras Isle. The guide uses your current zone and Questie's Journey index to suggest up to six available solo pickups. Earlier hand-ins, level requirements, quest tags and deferrals affect the list. Selecting a pickup pins its starter. After you accept, the normal planner handles objectives and delivery.

**Follow** starts off and is saved per character. Turn it on to look beyond the nearest starter when your log is empty. It leaves local pickups, locked or deferred steps and Log only mode alone. Unconfirmed travel between continents requires manual review. A full log or an active timer pauses pickup suggestions. At level 60 the final chapter remains available for browsing.

The chapter order is a flexible guide. The quests you see depend on Questie, your history and the current game build. If the area has no eligible pickups, check **Next zones** or finish existing chains. No route guarantees enough XP from quests alone.

### Dungeon preparation

`/lantern dungeons` groups 28 dungeons by suggested level. Open one to review your tracked quests, completed hand-ins and missing pickups. A locked quest can show a prerequisite to work on first. Click a mapped pickup to visit its giver, or a mapped active objective to lock that step. Click **Dungeon entrance** to pin the entrance. Check access before traveling to another faction's city.

The checklist uses Questie's character-specific zone groups, including alternate dungeon areas. Quests categorized under another zone or class can be absent. A prepared checklist only describes the indexed quests. Check keys, attunements, group size and entry requirements separately.

### Professions

`/lantern professions` puts learned skills first. Browse 1–300 checkpoints for the twelve professions and, on rogues, Lockpicking. Choose a skill to see your current stage, training reminder and nearest mapped friendly trainer. Confirm that trainer offers the rank you need. For Mining, Herbalism and Lockpicking, a local loop can show up to four possible locations from Questie. The guide cannot see whether a node is active.

Open your profession window to compare up to five known non-grey recipes. **Batch** cycles through 1, 5 and 10 crafts. Lantern checks bags and prioritizes recipes with the smallest material shortfall, then higher skill-up chances. Missing data, alternative reagents and currencies require a manual check. Recipe suggestions are estimates. One craft may give no skill gain. You choose and craft everything yourself.

The guide uses the installed Questie data at runtime. Reference material for the planning ranges includes [zone levels](https://games.gg/world-of-warcraft/guides/wow-forever-zone-levels-where-to-level-at-every-level-1-to-60/), [dungeon levels](https://allthings.how/wow-forever-dungeons-by-level/), [profession ranks](https://www.icy-veins.com/wow-forever/professions-overview/) and [profession guides](https://www.wow-professions.com/forever).

## Session performance

Open **Settings → Session** or type `/lantern performance`. After ten seconds the dashboard shows actual XP per hour across all sources, including kills and exploration. Time starts at login, UI reload or **Reset session** and continues while the card is hidden. Resetting the session takes two clicks and preserves character history and learned preferences.

Combat takes priority over movement. Travel counts sampled movement and taxi flights. Other covers everything else, including idle time. Step timing compares the first ETA with elapsed time when an objective or hand-in finishes while it is still the top step. Switching steps, hiding the guide or pinning a different destination interrupts the measurement. The error in seconds is the mean absolute difference. The percentage divides total absolute error by total observed time.

## Next zones

Choose **Route → Next zones** or type `/lantern next`. Compare the estimated quest XP per hour of your mapped route with nearby groups of new quests. Hover over a zone for its proposed pickups and follow-ups. Click it to pin the first quest giver immediately. **Unpin** returns to the current plan. If Lantern suggests finishing a few steps first, complete those before pinning. Opening the panel keeps your current route and navigation intact.

- **Smart Progression** checks Questie's visible solo NPC offers on your continent, up to 14,000 yards away and from six levels below to two above yours. It compares up to six local maps and eight eligible offers per map. With Shortest Path Forever it also checks up to three offers on each of two other-continent maps. They enter the comparison only when the provider supplies a route. A stop can bundle up to three pickups within 250 yards, limited by free log slots. Unpriced XP, deferred pickups, group content and known unreachable trips are skipped.
- A direct follow-up is a forecast. Questie must report a matching unmet prerequisite and no other unmet requirements. The estimate credits it only when the hand-in NPC also starts the next quest. Possible unlocks for the first twelve stops of your existing route appear separately. A short detour through an upcoming hand-in appears when it improves a pickup plan by at least 5% within the first five stops.
- Rates count quest rewards only. Lantern projects up to one level gain from earlier hand-ins using your remaining XP bar. It adjusts later payouts for older quests and shows the projected level in Route. Kill XP is excluded. The comparison with your current route requires known XP and a fully mapped itinerary. Before acceptance, objective counts and paths are uncertain. Each offer includes at least 75 seconds for local travel, increased for longer known hand-ins, and at least 105 seconds for work. A monster objective models eight kills at your estimated pace, an item objective 150 seconds and other objectives 75 seconds each. Shortest Path Forever can refine travel to the first pickup. Actual leveling speed will vary.

## Assist

Open **… → Assist** or type `/lantern assist` to see the nearest class trainer and spell list. Hover over a spell to check the source and requirements. **Settings** contains the three switches below. They start on and are saved per character. These features run locally without the desktop app.

- **Steady route** favors the current step when two plans are close. Changing the first step adds 12 seconds to the search cost. Moving to a different spawn for the same step adds 6 seconds. Solo and Explore use the equivalent distance at normal running speed. The displayed ETA excludes these preferences. Locks, deferrals and completed steps still take priority.
- **Learning** adjusts the planner after three timed solo kills of a creature or five readable loot checks for a creature and quest item. Details shows your observed pace and drop rate separately from the estimates used for routing. Switching learning off pauses both collection and use. In **Settings**, click **Forget samples** twice within five seconds to clear the data.
- **Level alerts** gives a short, out-of-combat reminder. Use `/lantern trainer` for the spell list, last observed prices and nearest known class trainer by straight-line distance. **Pin trainer** temporarily overrides automatic quest markers until you clear it or visit a class trainer. It requires a navigation provider. Questie supplies trainer locations.

**Smart Economy** compares your wallet with the last listed prices, counting the cheapest affordable ranks first. **Training budget** compares stopping now with visiting after each of the next five mapped steps. It weighs extra travel, an earlier visit, known hand-in money and usable gear upgrades. A detour over two minutes suggests waiting. Amounts earned from future hand-ins only count after the modeled delivery. Unknown prices and unverified ranks are excluded. Your nearest trainer may have a different selection. Buying, choosing rewards and pinning a trainer always require your input.

Open your class trainer with unlearned ranks visible to refresh the list. **Available now** shows lessons marked available at the last visit. **Check with trainer** separates unverified suggestions and unmet requirements. **Next unlock** groups the next known level. Prices use the last observed cost. A dash means the cost is unknown. **Spellbook** and **Estimate** use the spellbook and a partial list of class spells. The list can miss ranks or show a spell with additional requirements. Lantern never changes trainer filters or buys spells.

**Adaptive Hunting** temporarily favors other spawns around a recent solo kill. The first estimate is 30 seconds minus travel and elapsed time. If only a loot position is available, the wait penalty is capped at 20 seconds. A visible living creature of the same type clears the penalty. With enemy nameplates on, two observed returns after a visible gap let Lantern use your average for that creature. Wandering mobs and other players can affect the estimate. Leaving the patch or losing observation interrupts learning. The 32 most recent sites expire within five minutes and stay in memory only. Saved return times are aggregates for up to 128 creature types. The **Learning** and **Forget samples** controls also cover these observations.

Learning measures time from entering combat to a confirmed death of the same target. It skips groups, target changes, fights outside 1–120 seconds and unreadable events. Loot requires a readable source and at least one loot slot. Empty corpses are excluded, so the observed rate can be biased. Lantern blends those observations with Questie rates when available. It keeps per-character aggregates for up to 128 creature types and 128 creature/item pairs, gradually discounting older observations after 40 samples per entry. Individual fights and corpse IDs are never saved.

## Plan your current log

| Command | What it optimizes |
| --- | --- |
| `/lantern fastest` | Estimated time to finish mapped objectives and turn quests in. |
| `/lantern xp` | Earlier XP payouts, accounting for time until hand-in. |
| `/lantern items` | Earlier usable rewards, favoring stat upgrades for your class and talents. |
| `/lantern balanced` | Travel and completion time, XP and usable rewards together. |

When the quest log is empty, these modes suggest one nearby solo quest from a Questie NPC marker within 350 yards. Accept a quest to resume the selected plan automatically. With quests in your log, these modes ignore new pickups. The route uses your current location, unfinished objective counts, Questie markers and the NPC or object that actually accepts each hand-in. It respects deferred steps and updates outside combat. A hand-in preview requires mapped remaining objectives and a known destination. Unplaced objectives stay visible without an ETA. A missing future destination is omitted until it can be located. The totals cover mapped stops only. XP is counted once per mapped hand-in, including previews. A tilde marks an estimate, a trailing plus a partial total.

The planner compares all legal orders for up to eight stops with at most fourteen candidate locations in total. It retains up to six separated locations per goal. Larger plans use a bounded search that refines the order and compares alternative spawns. XP and Items use the expected time of each payout in addition to the time of the whole trip. They can accept a longer trip to deliver a valuable quest sooner.

### Timed quests

A readable timer for an accepted quest appears on the card. Mapped timed quests come first in deadline order, after any explicit lock. **Route** and **Details** compare time left with the estimated time through hand-in. **At risk** means the estimate exceeds the remaining time. If the delivery cannot be placed, only the countdown appears. Some timers apply only to an objective, so the hand-in warning can be conservative. **Next zones** pauses pickup suggestions while a quest timer is active.

### Terrain, flights and drops

The initial plan uses direct distances and a running speed of 7 yards per second when speed data is missing. In the background, Lantern asks Shortest Path Forever about upcoming legs and nearby alternatives, including flights available to the character. It checks walking paths for detours around obstacles such as mountains. The order can change as answers arrive. The itinerary shows the number of routed legs and flights. The distance next to the coordinates is still straight-line range. Unmeasured legs remain estimates. An unreachable marker is excluded from guidance. Neither planning nor placing a waypoint moves your character or buys a flight.

**Details → Travel** lists each leg of a mixed journey, including Hearthstone, boats, zeppelins and flights when Shortest Path Forever selects them. Bind location, cooldowns and available services depend on the provider. Lantern only considers a teleport from your current position. Missing intercontinental connections leave the remaining ETA unknown. You use the item or board the transport yourself.

With **Learning** on, Lantern remembers up to 128 directed detours between nearby map cells for 30 minutes in memory. It uses measured terrain or continuous movement toward the active same-map destination outside combat. A fresh route from the provider takes priority. Pausing Learning stops collection and use. **Forget samples** clears the detours. No travel history is saved to disk.

Lantern estimates work from the number of objectives left. When Questie supplies a drop percentage for the exact item and creature, it estimates the expected kills. Three missing items at 25% mean about 12 kills, assuming one item per successful drop. The baseline is 14 seconds per kill, with a higher allowance for difficult quests. Without a Questie rate or enough personal observations, Lantern uses a generic time per item. Travel and combat times, random drops, respawn delays and competition can all change the result.

### Class and specialization

![Illustrated Details and Assist panels with a Frost gear comparison, spell ranks and training prices](docs/images/details.svg)

Use `/lantern spec` to see the active profile, talent totals and the three trees for your class. The tree with the most points normally wins. A question mark indicates the class default when no invested points are available. For a hybrid build, use `/lantern spec 1`, `/lantern spec 2` or `/lantern spec 3` to choose a tree. Use `/lantern spec auto` to follow your talents again.

Open **Settings → Gear** or type `/lantern gear`. Left-click a stat to add 0.1, right-click to subtract 0.1 or Shift-click to restore automatic weighting. Set an exact value from 0 to 10 with `/lantern gear INTELLECT 1.2` or restore it with `/lantern gear INTELLECT auto`. Manual settings are per character and talent tree.

With **Learning** on, left-click a listed reward to favor its relevant stats or right-click to reduce their weights. Equipping a recognized choice within two minutes of its hand-in also counts as one positive vote. Each vote changes the base weight by 5%, up to 35% in either direction. A manual setting always wins, including zero. **Forget samples** removes votes and keeps manual weights.

XP comes from the game when available, with a Questie estimate as fallback. Lantern adds fixed rewards and the best single usable choice. It compares weighted stats with your equipped gear, using the lower score for two rings or trinkets. A positive `pts` difference suggests an upgrade. The 27 profiles in [Spec.lua](https://github.com/iboware/ForeverLantern/blob/main/addon/Spec.lua) are leveling estimates. They do not simulate procs, set bonuses, weapon combinations or exact damage. Item level provides a fallback when stats are missing. Unknown rewards receive no priority. All ranking runs inside WoW and requires no ChatGPT connection.

## Experimental chat

### Policy and the experimental desktop link

The [Blizzard EU license agreement](https://www.blizzard.com/en-gb/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement) restricts unauthorized software and data collection. See also the [UI add-on policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642) and [third-party software notice](https://eu.forums.blizzard.com/en/wow/t/prohibitions-on-third-party-software/583048). We have no confirmation from Blizzard that reading a visual request from the game window and writing a reply module during play is permitted. We recommend leaving the experimental link off. This project has no Blizzard endorsement and cannot guarantee account safety.

Starting with 0.3.1, the game and companion each start with the link **off**, even after a restart. The guide uses the game UI and add-on APIs. It does not operate the character, accept or turn in quests, choose rewards or send game inputs.

### Optional desktop builds

Use the Windows or Linux download at the top of this page, or [build from source](#source-and-tests). Both desktop packages include the optional experimental integration.

**Windows** — Extract the Windows zip. Run **ForeverLantern.exe**. The app opens its control panel in your browser. Close WoW, paste your actual `_forever_` path, for example `D:\BATTLE.NET\World of Warcraft\_forever_`, then choose **Install add-on**. The folder must contain Wow.exe and Interface\AddOns. Start the game again. Use windowed or borderless mode with WoW in front. The executable is an unsigned personal build.

**Linux** — If the guide was installed for you, fully restart the game once. For a fresh install, run `./forever-lantern --install "/absolute/path/to/World of Warcraft/_forever_"` with WoW closed. Use a game folder under your home directory. Open **Forever Lantern** in the application menu or run `./forever-lantern` to use the optional chat feature. It requires X11 or XWayland. Native Wine Wayland capture is unsupported.

For chat, keep the 96 small ForeverLantern_Rnnn modules installed and enabled. They are loaded on demand, separate from the main guide. A full game restart discovers new modules. The installer targets only Lantern's own folders under the selected Forever client. No Retail changes or synchronization between operating systems.

**Updating an existing installation** — Close WoW, quit the companion and replace the old executable. If the panel already recognizes the installation, run the new binary with the install option to update the embedded addon. On Windows, in PowerShell in the extracted folder, use `.\ForeverLantern.exe --install "D:\BATTLE.NET\World of Warcraft\_forever_"` with your own game path. Restart the game completely for the new Lua files.

### Using the link

The companion listens only on [the local control panel](http://127.0.0.1:23471). It does not read the game window at startup. The full build has two independent controls. The desktop **Resume link** action asks for confirmation before reading the game window. The in-game `/lantern link on` setting lasts only until the next UI reload or logout. Neither opt-in is saved. The guide-only package cannot enable the link.

**Pause link** or **Quit Lantern** stops desktop checks. Closing the browser tab leaves the desktop process running. Use `/lantern link off` to cancel any pending in-game request and return to **Details**. This command affects the in-game interface only.

The following describes the experimental integration when both controls are enabled.

1. With the game in front, type `/lantern test`. A small Lantern badge appears in the top-left corner. Its dark border carries the request to the desktop app. Leave the badge visible. The test stops after two missed replies (about six seconds outside combat). The expected reply begins with “Connected.” No model or login is needed for this test.
2. On the desktop panel choose **Continue with ChatGPT** and grant plan usage if you want AI answers. Review the selected model and your [usage limits](https://chatgpt.com/settings/usage). The first listed model is selected initially. Your eligible plan allowance or available credits apply. No API key, local model or access to existing ChatGPT conversations is needed.
3. Open **…** then click **Ask AI**, type a question and press Enter. **Explain step** asks about the current goal. Or use `/lantern Where do I hand this in?`. Scroll the answer with your mouse wheel. Each request is independent. Check important advice against your quest log.

Only the question (up to 440 UTF-8 bytes), class, level, zone, guide mode and up to three suggested steps are included in each AI request. Route details may be shortened to fit. Questions are sent only on request. Do not enter secrets. Cancelling stops waiting for a reply but cannot retract data already sent. The assistant does not play, press keys, click or read process memory.

Update both the desktop app and add-on together for the new badge. The program checks a 36 × 3 pixel marker in WoW's upper left corner. It reads a 288 × 96 patch only when the marker is present. No image is recorded or sent. The panel and game never receive credentials. The app uses the [OpenAI sign-in flow](https://developers.openai.com/siwc/token-sharing-open-source/sign-in) and [Responses API](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference). It keeps encrypted tokens in the app's config directory with a key in the OS keyring. Without keyring access a new login lasts only for this process. **Disconnect** revokes the session. Choose **Use a different account** to forget a disconnected registration.

Replies are written as escaped text in a preinstalled on-demand addon. They normally clear after 25 seconds without a request or at a clean shutdown. A crash may leave the last reply in the local module. One question may consume several of 96 slots. Use `/reload` to replenish them, outside combat. If the test times out, check the panel status, window mode, UI scaling and HDR. Keep the corner visible. If an update removes a module, close the game and run the installer again.

## Source and tests

Install Go 1.27.5 or later, LuaJIT and Python 3 on Linux. Run the following in the project root.

```sh
go test -race ./...
bash build.sh
(cd dist && sha256sum --check SHA256SUMS)
```

The build script runs the Go tests and all seven Lua suites (`guide.lua`, `route.lua`, `advanced.lua`, `coach.lua`, `planning.lua`, `insights.lua` and `guides.lua`) before creating the portable add-on archive and the Linux and Windows x64 companion archives. The desktop app embeds the Lua source. The offline checks use a synthetic game log, synthetic frames, mocked OAuth and a streamed test response. The optional `tests/window.c` fixture can display the Lua test output in an isolated X server or a Windows test session. Never display synthetic frames over an active game.

To remove, close the game and quit the companion after disconnecting. Remove only `ForeverLantern` and `ForeverLantern_R001` through `ForeverLantern_R096` under this client's Interface/AddOns. Remove the companion executable and its launcher if installed. Local settings are under the operating system's user configuration folder in `ForeverLantern`. WoW keeps per-character progress separately in its own SavedVariables.

## Automated releases

[Build and release](https://github.com/iboware/ForeverLantern/actions/workflows/release.yml) tests pull requests and pushes to `main`. Use **Run workflow** on `main` to build all packages and check the CurseForge token and WoW Forever version without publishing.

Push one new tag on a commit reachable from `main`. For example, after merging the changes and updating your local branch, use the following commands with the next unused version and a real changelog.

```sh
git tag -a v0.8.1 -m "Describe the changes for players here"
git push origin refs/tags/v0.8.1
```

- A stable tag such as `v0.8.0` publishes a GitHub release and a CurseForge release. A suffix such as `-beta.1` or `-alpha.1` creates a GitHub prerelease and the matching CurseForge channel.
- The tag sets the version in the packaged add-on, desktop panel and bundled README. The workflow never commits to `main`. Update the version and download links in the repository README when preparing a stable release. Annotated tag messages supply release notes for both sites. Lightweight tags use recent commit subjects. Keep notes suitable for CurseForge and omit external downloads.
- GitHub receives the standalone guide, Windows and Linux packages and `SHA256SUMS`. Only the standalone guide with its MIT license goes to [CurseForge](https://www.curseforge.com/wow/addons/forever-lantern). Leave CurseForge automatic packaging off to prevent duplicate uploads.
- The original repository uses its built-in GitHub token and the Actions secret `CURSEFORGE_TOKEN`. The CurseForge project is `1896006` for WoW Forever 1.60.1. Check the version mapping before supporting a new client.
- If the CurseForge upload fails, check the project’s Files tab first. If the file is absent, re-run **only the failed jobs** while the build artifact is available (seven days). Approval is separate from upload.
