# Forever Lantern 0.2.0

A personal quest guide for WoW Forever 1.60.1, with an optional ChatGPT companion for Linux x86-64 and Windows x64. The guide runs entirely inside the game. It follows what your character actually does.

## Start here

**Windows** — Extract the Windows zip. Run **ForeverLantern.exe**. The app opens its control panel in your browser. Close WoW, paste your actual `_forever_` path, for example `D:\BATTLE.NET\World of Warcraft\_forever_`, then choose **Install add-on**. The folder must contain Wow.exe and Interface\AddOns. Start the game again. Use windowed or borderless mode with WoW in front. The executable is an unsigned personal build.

**Linux** — If the guide was installed for you, fully restart the game once. For a fresh install, run `./forever-lantern --install "/absolute/path/to/World of Warcraft/_forever_"` with WoW closed. Use a game folder under your home directory. Open **Forever Lantern** in the application menu or run `./forever-lantern` to use the optional chat feature. It requires X11 or XWayland. Native Wine Wayland capture is unsupported.

Use **Questie** for nearby pickups and map coordinates. **TomTom** is optional for arrow guidance. Keep the 96 small ForeverLantern_Rnnn modules installed and enabled. They are loaded on demand, separate from the main guide. A full game restart discovers new modules. The installer targets only Lantern's own folders under the selected Forever client. No Retail changes or synchronization between operating systems.

## Your guide

- `/lantern show` opens your guide. `/lantern` toggles it. Drag the panel to move it. `/lantern reset` restores the position, removes the lock and clears deferrals.
- Click the mode button at the top to switch between the four current-log plans and two pickup modes. **Fastest** is the initial setting. Your selection is saved per character.
- **Route** or `/lantern route` opens the scrollable itinerary. Each line shows the target, position, approximate cumulative time and known reward. `Turn in*` is a preview. Lantern will only send you to deliver once WoW reports that the quest is complete. Clicking a preview under **Up next** focuses its next unfinished objective.
- **Solo** and **Explore** still suggest new nearby quests. Solo filters some difficult pickups. Explore favors new ones.
- Click a row under **Up next** to focus that step. **Lock** keeps the current step until it finishes. **Later** defers it for ten minutes. **Restore** brings back deferred steps and unlocks the route.
- **Waypoint** temporarily marks one verified goal in TomTom. Shift-click it to toggle **Auto pin**. Leave this off if another arrow addon is already directing you. **Log** opens the quest or map where available.
- `/lantern stats` reports recorded turn-ins, quest XP and the last ten hand-ins. The XP bar shows progress toward the next level. History begins at installation and is saved by WoW per character on logout or UI reload. There is no account-wide or Windows/Linux sync.

## Plan your current log

| Command | What it optimizes |
| --- | --- |
| `/lantern fastest` | Estimated time to finish mapped objectives and turn quests in. |
| `/lantern xp` | Earlier XP payouts, accounting for time until hand-in. |
| `/lantern items` | Earlier usable rewards, favoring higher item levels relative to your gear. |
| `/lantern balanced` | Travel and completion time, XP and usable rewards together. |

These modes ignore new pickups. The route uses your current location, unfinished objective counts, Questie markers and the NPC or object that actually accepts each hand-in. It respects deferred steps and updates outside combat. A hand-in preview requires mapped remaining objectives and a known destination. Unplaced objectives stay visible without an ETA. A missing future destination is omitted until it can be located. The totals cover mapped stops only. XP is counted once per mapped hand-in, including previews. A tilde marks an estimate, a trailing plus a partial total.

The planner compares all legal orders for up to eight stops with at most fourteen candidate locations in total. It retains up to six separated locations per goal. Larger plans use a bounded search that refines the order and compares alternative spawns. Distance is straight-line within the same world instance at an assumed 7 yards per second. The time model adds rough estimates for remaining kills, pickups, events and turn-ins. Terrain, drop luck, mounts, flight paths and boats can change the best real route. XP and Items use the expected time of each payout in addition to the time of the whole trip. They can accept a longer trip to deliver a valuable quest sooner.

XP comes from the game when available, with a Questie estimate as fallback. Fixed item rewards and the best single usable choice are scored separately. A positive item-level difference is a possible upgrade. The comparison uses the lower of two equipped rings or trinkets. It cannot evaluate every specialization, set bonus, weapon pairing or stat preference. Unknown rewards receive no priority. Questie internals can change in future versions. All ranking runs inside WoW and requires no ChatGPT connection.

**Updating from 0.1.0** — Close WoW, quit the companion and replace the old executable. If the panel already recognizes the installation, run the new binary with the install option to update the embedded addon. On Windows, in PowerShell in the extracted folder, use `.\ForeverLantern.exe --install "D:\BATTLE.NET\World of Warcraft\_forever_"` with your own game path. Restart the game completely for the new Lua files.

## Chat

Open the desktop companion on the same machine. Its only listener is [the local control panel](http://127.0.0.1:23471). Closing the tab leaves the link running. Use **Pause link** or **Quit Lantern** to stop reading the marker. Launch the companion again to reopen the panel.

1. With the game in front, type `/lantern test`. A color patch flashes briefly in the top-left corner. The expected reply begins with “Connected.” No model or login is needed for this test.
2. On the desktop panel choose **Continue with ChatGPT** and grant plan usage if you want AI answers. Review the selected model and your [usage limits](https://chatgpt.com/settings/usage). The first listed model is selected initially. Your eligible plan allowance or available credits apply. No API key, local model or access to existing ChatGPT conversations is needed.
3. Click **Ask AI**, type a question and press Enter. **Explain step** asks about the current goal. Or use `/lantern Where do I hand this in?`. Scroll the answer with your mouse wheel. Each request is independent. Check important advice against your quest log.

Only the question (up to 440 UTF-8 bytes), class, level, zone, guide mode and up to three suggested steps are included in each AI request. Route details may be shortened to fit. Questions are sent only on request. Do not enter secrets. Cancelling stops waiting for a reply but cannot retract data already sent. The assistant does not play, press keys, click or read process memory.

The program checks a 36 × 3 pixel marker in WoW's upper left corner. It reads a 288 × 96 patch only when the marker is present. No image is recorded or sent. The panel and game never receive credentials. The app uses the [OpenAI sign-in flow](https://developers.openai.com/siwc/token-sharing-open-source/sign-in) and [Responses API](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference). It keeps encrypted tokens in the app's config directory with a key in the OS keyring. Without keyring access a new login lasts only for this process. **Disconnect** revokes the session. Choose **Use a different account** to forget a disconnected registration.

Replies are written as escaped text in a preinstalled on-demand addon. They normally clear after 25 seconds without a request or at a clean shutdown. A crash may leave the last reply in the local module. One question may consume several of 96 slots. Use `/reload` to replenish them, outside combat. If the test times out, check the panel status, window mode, UI scaling and HDR. Keep the corner visible. If an update removes a module, close the game and run the installer again. Keep the guide offline if you prefer to avoid the external link. This is a third-party project with no Blizzard endorsement. See [Blizzard's add-on policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642).

## Source and tests

Build with Go 1.27.5 or later. Run `go test -race ./...` and both Lua suites, `luajit tests/guide.lua` and `luajit tests/route.lua`. Run `bash build.sh` on Linux for both portable builds. The desktop app embeds the Lua source. The offline checks use a synthetic game log, synthetic frames, mocked OAuth and a streamed test response. The optional `tests/window.c` fixture can display the Lua test output in an isolated X server or a Windows test session. Never display synthetic frames over an active game.

To remove, close the game and quit the companion after disconnecting. Remove only `ForeverLantern` and `ForeverLantern_R001` through `ForeverLantern_R096` under this client's Interface/AddOns. Remove the companion executable and its launcher if installed. Local settings are under the operating system's user configuration folder in `ForeverLantern`. WoW keeps per-character progress separately in its own SavedVariables.
