# Forever Lantern player guide

[Install the add-on](../README.md#start-here) · [Controls](#your-guide) · [Quest Finder](#quest-finder) · [Guides](#guides) · [Session](#session-performance) · [Next zones](#next-zones) · [Training](#training) · [Route planning](#plan-your-current-log) · [Gear](#class-and-specialization)

## Map data and navigation

Lantern includes its own arrow. For additional map data, routing or presentation options, install the Forever editions of the following add-ons separately and enable them for your character. Their code and data are outside this repository.

- **[Questie](https://www.curseforge.com/wow/addons/questie)** supplies objective and hand-in markers, nearby pickups, drop rates and fallback XP. The integration targets Questie 12.22.0. Without Questie, Lantern still reads the quest log but may have no locations to plan.
- **[Shortest Path Forever 1.59.5](https://github.com/cjber/shortest-path-forever/releases/tag/v1.59.5)** adds walking paths around terrain, transport plans and waypoint guidance. Lantern uses the [routing API](https://github.com/cjber/shortest-path-forever/blob/v1.59.5/docs/api.md) in version 2.15 or later in the 2.x series. Check your flight discoveries and transport settings in that add-on.
- **TomTom** provides a waypoint arrow and map markers.
- **[Daylight SPF](https://www.curseforge.com/wow/addons/daylight-spf)** styles the Shortest Path Forever arrow and tracker. Enable Daylight UI, Shortest Path Forever and Daylight SPF together. Turn on **Show direction arrow** in Shortest Path Forever.

### Choose an arrow

Open **Menu → Navigation** or type `/lantern nav`. Each character remembers its own selection. You can also switch directly with a command.

| Command | What you see |
| --- | --- |
| `/lantern nav auto` | Default. Uses Shortest Path Forever with Daylight styling when loaded, then TomTom if SPF is unavailable, then Lantern Native. |
| `/lantern nav native` | Lantern's own arrow with distance, estimated time and objective counts when available. It follows SPF turns when supported. **Direct** indicates a straight line and an estimated running time. |
| `/lantern nav daylight` | Sends the destination to SPF and leaves its arrow and tracker to Daylight SPF. |
| `/lantern nav spf` | Sends the destination to SPF. Any installed Daylight theme still applies. |
| `/lantern nav tomtom` | Sends the destination to TomTom. |
| `/lantern nav off` | Clears Lantern guidance and disables manual and automatic pins. Route planning continues. |

Select **Lantern Native** and drag the preview to position the arrow. Adjust **Color**, **Size** and **Opacity**, then return **Home** for live directions. **Reset position** puts the arrow back at the top center. If another journey is active, finish it first. Lantern hides SPF's arrow only for its own guidance and returns control when it loses the bearing or the journey ends.

The native distance measures straight-line range to the goal. **Next** shows range to the next turn when the final distance is unknown. A routed time estimate comes from SPF. Without a known bearing, such as a destination on another continent without a route, the arrow may disappear. Move and interact with transports yourself.

## Your guide

- `/lantern show` opens the guide. `/lantern` toggles it. The compact card opens by default with the quest, the immediate task, progress and direction. Drag the title to move it. **Train** opens class training. **Menu** or `/lantern menu` opens the directory.
- Every expanded view has **Home**, **Route**, **Training** and **Menu** along the bottom. **Back** restores the previous page, selection and scroll offset where possible. **Home** or `/lantern compact` clears the in-session history and returns to the card.
- Click the mode name to choose a plan directly. **Fastest** is the initial setting. Your selection is saved per character. **Solo** and **Explore** also suggest nearby quests.
- **Settings → Quest level** limits automatic objectives and pickups to your level (**Mine**), one level higher (**+1**, default) or two levels higher (**+2**). The planner checks again when you level up. This applies in every mode, even for timed quests. A followed chain pauses at a step outside the limit.
- **Route → Set aside** lists difficult steps in your log. Click a row to lock just that step. Known elite, group, dungeon and raid objectives require a manual choice even when you outlevel them or join a party. Ready hand-ins stay eligible. Lantern uses the log and available Questie data, so unmarked threats can still occur. When nothing fits, try **Route → Next zones**.
- **Route** or `/lantern route` swaps the card for a scrollable itinerary. Adjacent steps for the same quest share a heading. Times are cumulative. Rewards appear at delivery. **Then turn in** is a preview until the quest is complete. Clicking a preview locks its next unfinished objective. Click any other step to lock it. Hover to see travel notes, observed pace and reward details.
- **Auto navigation** starts on by default and remembers each character’s choice. Lantern follows the current step using your selected arrow. **Pause** and **Resume** control automatic directions. You can also type `/lantern pause` or `/lantern resume`. Planning continues while paused. Changes to guidance wait until combat ends.
- **Pin** keeps a specific location through route changes until you choose **Unpin**, finish the step or defer it. Manual pins work while paused. Right-click **Pin** to clear Lantern’s marker and pause. Shift-click toggles automatic navigation. Lantern waits for other active journeys, map pins and TomTom targets to clear before starting a new automatic route.
- Within 12 yards (11 m), Lantern Native changes to a diamond marked **Here**. The arrow returns beyond 20 yards (18 m). Daylight SPF keeps its stop until the step changes. Other automatic markers hide within the same arrival radius and return on departure. The objective stays on the card.
- **Skip** on the compact card defers the current step for ten minutes and replans immediately. Your quest stays in the log. This clears the step lock and stops chain tracking. When no steps remain, **Restore** appears in its place. You can restore all steps anytime from **Menu → Details**.
- **Menu → Details** or `/lantern details` opens the current task, location, travel notes, reward, XP, talent profile and controls. **Later** defers the current step for ten minutes. **Restore** clears deferrals and unlocks the route. **Log** opens the quest or map. **Ask AI** appears here when the experimental link is enabled.
- Click **Yards** in Details or type `/lantern units metric` for metres and kilometres. Click **m / km** or type `/lantern units yards` to switch back. Lantern remembers each character’s choice. This changes only the display in Lantern. Other navigation add-ons have their own units.
- Open **Settings** from Menu, Route, Details or Training, or type `/lantern settings`. **Back** returns to the previous panel. Adjust **Scale** and **Background** here. **Combat mini** reduces the guide to a single line during combat and restores the previous view afterwards. These settings are saved per character. `/lantern reset` restores the default layout, removes the lock and clears deferrals.
- `/lantern stats` reports recorded turn-ins, quest XP and the last ten hand-ins. History begins at installation and is saved by WoW per character on logout or UI reload. There is no account-wide or Windows/Linux sync.

## Appearance

Open **Settings → Appearance** or type `/lantern theme`. Choose **Lantern**, **Emerald**, **Frost**, **Horde**, **Alliance**, **Arcane** or **Minimal**. Changes appear immediately and save for this character. The compact card keeps its existing size.

- Click **Background**, **Headings**, **Buttons** or **Accent** to edit the current theme with the game color picker. Confirming saves it as **Custom**, replacing your previous custom palette. Cancel restores your previous selection. Switching presets keeps your saved **Custom** palette.
- Lantern adjusts very bright surfaces and dim text to keep labels readable. The swatches retain your original colors. Use **Opacity** to change the panel background from 40% to 100%.
- **Match native arrow** applies the accent to the Lantern Native arrow and distance. It leaves Daylight, SPF and TomTom alone. Turn it off or click **Color · Theme** in Navigation to return to your manual color.
- **Defaults** restores Lantern, 95% opacity and manual arrow color. It keeps your custom palette, route, position and scale.

## Quest Finder

Open the spyglass on the compact card, **Menu → Quest Finder** or `/lantern search`. The initial list combines your quest log and saved quests. Type a partial name or an exact quest ID. For example, try `/lantern search A New Plague`. Press Enter to open a single match. With Questie enabled the search includes its catalog for your character. In its absence you can search your log and see saved titles.

- **All**, **In log**, **Saved** and **Done** select the list. Use **Filter** to combine current zone, dungeon and within three levels of your character. Click **Show results**. **X** clears the search and filters.
- Open a result to see status, quest ID, prerequisites and known follow-ups. **Do first** shows the next eligible step for a locked quest. Click a related quest for its details. **Back** returns to the previous view. **Save** and **Unsave** manage this character’s bookmarks.
- Known drop rates, progress and locations apply to the current objective. Rewards belong to the selected quest. Accepted quests can show item choices and gear comparisons from the live log. Other quests may have only a Questie XP estimate.
- **Navigate** pins one destination. **Follow chain** works toward the selected quest, including its prerequisites. **Prioritize** follows an already accepted quest through delivery. Manual pins take precedence. Clear them with **Unpin** before starting a chain. Automatic directions respect Pause and the selected navigation provider.
- **Chain >** on the card or `/lantern chain` opens the goal. Choose **Stop following** or use `/lantern chain stop` to return to regular planning. Turning in the goal ends guidance. Picking a different mode, locking a step, Later, Restore and reset also end the chain.

Lantern recalculates the next step from the current log. It checks all required parents and considers one eligible alternative where a single prerequisite suffices. Missing records, level limits, item starters, full logs and incomplete map data can prevent navigation. The client must confirm availability. You accept quests, choose rewards and move your character yourself.

## Guides

Choose **Route → Guides** or type `/lantern guides`. Switch between **Level 1-60**, **Dungeons** and **Professions** at the bottom of the panel. **Back** retraces your browsing history. Browsing keeps the current waypoint. Select a location to pin it and **Unpin** to resume normal guidance. These tools run locally in both the standalone and desktop editions.

### Leveling

`/lantern leveling` opens the chapter matching your level, with faction-specific starting areas, nearby work and a preview of later chapters. The 14 chapters cover both factions through level 60, including Zephras Isle. The guide uses your current zone and Questie's Journey index to suggest up to six available solo pickups. Earlier hand-ins, level requirements, quest tags and deferrals affect the list. Selecting a pickup pins its starter. After you accept, the normal planner handles objectives and delivery.

**Follow** starts off and is saved per character. Turn it on to look beyond the nearest starter when your log is empty. It leaves local pickups, locked or deferred steps alone. Unconfirmed travel between continents requires manual review. A full log or an active timer pauses pickup suggestions. At level 60 the final chapter remains available for browsing.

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

- **Smart Progression** checks Questie's visible solo NPC offers on your continent, up to 14,000 yards away and from six levels below yours up to your **Quest level** limit. It compares up to six local maps and eight eligible offers per map. With Shortest Path Forever it also checks up to three offers on each of two other-continent maps. They enter the comparison only when the provider supplies a route. A stop can bundle up to three pickups within 250 yards, limited by free log slots. Unpriced XP, deferred pickups, group content and known unreachable trips are skipped.
- A direct follow-up is a forecast. Questie must report a matching unmet prerequisite and no other unmet requirements. The estimate credits it only when the hand-in NPC also starts the next quest. Possible unlocks for the first twelve stops of your existing route appear separately. A short detour through an upcoming hand-in appears when it improves a pickup plan by at least 5% within the first five stops.
- Rates count quest rewards only. Lantern projects up to one level gain from earlier hand-ins using your remaining XP bar. It adjusts later payouts for older quests and shows the projected level in Route. Kill XP is excluded. The comparison with your current route requires known XP and a fully mapped itinerary. Before acceptance, objective counts and paths are uncertain. Each offer includes at least 75 seconds for local travel, increased for longer known hand-ins, and at least 105 seconds for work. A monster objective models eight kills at your estimated pace, an item objective 150 seconds and other objectives 75 seconds each. Shortest Path Forever can refine travel to the first pickup. Actual leveling speed will vary.

## Training

Click **Train** on the compact card, **Training** beside your spellbook (normally **P**) or type `/lantern training`. The older `/lantern assist` and `/lantern trainer` commands still work. The shortcut appears outside combat on supported spellbook layouts.

**First visit.** Open a trainer and show available, unavailable and learned lessons. Leave the window open for the list to load. Lantern records visible services per character and keeps your previous class listings. Visit other trainers for additional ranks. If a skill is missing, check the trainer’s filters and reopen the trainer. Some trainers only offer starter skills.

Choose **Class**, **Weapon**, **Pet** or **Profession**. In each category you can use the following views.

- **Now** puts skills listed as available at your last visit first. **Check with trainer** separates unmet requirements, spellbook hints and estimates. The compact card shows the class count. A question mark means only candidates to verify were found. Neither count guarantees you can afford a lesson.
- **Later** groups all recorded future levels. Scroll within a page and use the arrows for more pages. **Known** uses learned trainer rows and, for class training, active spells in the player spellbook.
- **List** starts with all last-listed available lessons in the category. Click a listed row to skip it or click it again in **Now** to include it. Your choices persist per character. Trainer prices may change. A dash means unknown and a question mark in a total means prices are missing. Pet training points (TP) are separate from coins. Lantern never changes filters or purchases anything.
- **Class → List** includes the training budget and suggested route detour when prices are available. **Pin trainer** uses the nearest mapped class trainer. Confirm that trainer offers the ranks you want.

Class suggestions before the first visit come from the client spellbook and a partial set of class hints. Other categories need a trainer visit. A cached list can miss skills, especially when trainer filters, pets or professions change. Revisit the trainer with the relevant pet or skill active to refresh it.

### Guidance settings

**Settings** contains the following switches. They start on and are saved per character. They work without the desktop app.

- **Steady route** favors the current step when two plans are close. Changing the first step adds 12 seconds to the search cost. Moving to a different spawn for the same step adds 6 seconds. Solo and Explore use the equivalent distance at normal running speed. The displayed ETA excludes these preferences. Locks, deferrals and completed steps still take priority.
- **Learning** adjusts the planner after three timed solo kills of a creature or five readable loot checks for a creature and quest item. Details shows your observed pace and drop rate separately from the estimates used for routing. Switching learning off pauses both collection and use. In **Settings**, click **Forget samples** twice within five seconds to clear the data.
- **Level alerts** gives a short, out-of-combat reminder. Use `/lantern trainer` for the spell list, last observed prices and nearest known class trainer by straight-line distance. **Pin trainer** temporarily overrides automatic quest markers until you clear it or visit a class trainer. It requires a navigation provider. Questie supplies trainer locations.

**Smart Economy** compares your wallet with the last listed prices, counting the cheapest affordable ranks first. **Training budget** compares stopping now with visiting after each of the next five mapped steps. It weighs extra travel, an earlier visit, known hand-in money and usable gear upgrades. A detour over two minutes suggests waiting. Amounts earned from future hand-ins only count after the modeled delivery. Unknown prices and unverified ranks are excluded. Your nearest trainer may have a different selection. Buying, choosing rewards and pinning a trainer always require your input.

**Adaptive Hunting** temporarily favors other spawns around a recent solo kill. The first estimate is 30 seconds minus travel and elapsed time. If only a loot position is available, the wait penalty is capped at 20 seconds. A visible living creature of the same type clears the penalty. With enemy nameplates on, two observed returns after a visible gap let Lantern use your average for that creature. Wandering mobs and other players can affect the estimate. Leaving the patch or losing observation interrupts learning. The 32 most recent sites expire within five minutes and stay in memory only. Saved return times are aggregates for up to 128 creature types. The **Learning** and **Forget samples** controls also cover these observations.

Learning measures time from entering combat to a confirmed death of the same target. It skips groups, target changes, fights outside 1–120 seconds and unreadable events. Loot requires a readable source and at least one loot slot. Empty corpses are excluded, so the observed rate can be biased. Lantern blends those observations with Questie rates when available. It keeps per-character aggregates for up to 128 creature types and 128 creature/item pairs, gradually discounting older observations after 40 samples per entry. Individual fights and corpse IDs are never saved.

## Plan your current log

| Command | What it optimizes |
| --- | --- |
| `/lantern fastest` | Estimated time to finish mapped objectives and turn quests in. |
| `/lantern xp` | Earlier XP payouts, accounting for time until hand-in. |
| `/lantern items` | Earlier usable rewards, favoring stat upgrades for your class and talents. |
| `/lantern balanced` | Travel and completion time, XP and usable rewards together. |

When the quest log is empty, these modes can suggest one nearby solo quest from a Questie NPC marker within 350 yards. When no local starter is visible, the optional [Follow setting](#leveling) can look farther away. Accept a quest to resume the selected plan automatically. With quests in your log, these modes ignore new pickups. The route uses your current location, unfinished objective counts, Questie markers and the NPC or object that actually accepts each hand-in. It respects deferred steps and updates outside combat. A hand-in preview requires mapped remaining objectives and a known destination. Unplaced objectives stay visible without an ETA. A missing future destination is omitted until it can be located. The totals cover mapped stops only. XP is counted once per mapped hand-in, including previews. A tilde marks an estimate, a trailing plus a partial total.

The planner compares all legal orders for up to eight stops with at most fourteen candidate locations in total. It retains up to six separated locations per goal. Larger plans use a bounded search that refines the order and compares alternative spawns. XP and Items use the expected time of each payout in addition to the time of the whole trip. They can accept a longer trip to deliver a valuable quest sooner.

### Timed quests

A readable timer for an accepted quest appears on the card. Mapped timed quests come first in deadline order, after any explicit lock. **Route** and **Details** compare time left with the estimated time through hand-in. **At risk** means the estimate exceeds the remaining time. If the delivery cannot be placed, only the countdown appears. Some timers apply only to an objective, so the hand-in warning can be conservative. **Next zones** pauses pickup suggestions while a quest timer is active.

### Terrain, flights and drops

The initial plan uses direct distances and a running speed of 7 yards per second when speed data is missing. In the background, Lantern asks Shortest Path Forever about upcoming legs and nearby alternatives, including flights available to the character. It checks walking paths for detours around obstacles such as mountains. The order can change as answers arrive. The itinerary shows the number of routed legs and flights. The distance next to the coordinates is still straight-line range. Unmeasured legs remain estimates. An unreachable marker is excluded from guidance. Neither planning nor placing a waypoint moves your character or buys a flight.

**Details → Travel** lists each leg of a mixed journey, including Hearthstone, boats, zeppelins and flights when Shortest Path Forever selects them. Bind location, cooldowns and available services depend on the provider. Lantern only considers a teleport from your current position. Missing intercontinental connections leave the remaining ETA unknown. You use the item or board the transport yourself.

With **Learning** on, Lantern remembers up to 128 directed detours between nearby map cells for 30 minutes in memory. It uses measured terrain or continuous movement toward the active same-map destination outside combat. A fresh route from the provider takes priority. Pausing Learning stops collection and use. **Forget samples** clears the detours. No travel history is saved to disk.

For item drops with a known estimate, the card shows progress and the rounded chance together, such as **4/10 · 35% drop**. Route shows the same chance beside the location. Timed quests keep their countdown on the card. Open **Details → Travel** for the estimated kills remaining and your observations.

Lantern estimates work from the number of objectives left. When Questie supplies a drop percentage for the exact item and creature, it estimates the expected kills. Three missing items at 25% mean about 12 kills, assuming one item per successful drop. The baseline is 14 seconds per kill, with a higher allowance for difficult quests. Without a Questie rate or enough personal observations, Lantern uses a generic time per item. Travel and combat times, random drops, respawn delays and competition can all change the result.

### Class and specialization

![Illustrated Details and Assist panels with a Frost gear comparison, spell ranks and training prices](images/details.svg)

*The 0.8 illustration uses sample characters, prices and rewards. In 0.9, open Training directly from the card and choose List for the budget.*

Use `/lantern spec` to see the active profile, talent totals and the three trees for your class. The tree with the most points normally wins. A question mark indicates the class default when no invested points are available. For a hybrid build, use `/lantern spec 1`, `/lantern spec 2` or `/lantern spec 3` to choose a tree. Use `/lantern spec auto` to follow your talents again.

Open **Settings → Gear** or type `/lantern gear`. Left-click a stat to add 0.1, right-click to subtract 0.1 or Shift-click to restore automatic weighting. Set an exact value from 0 to 10 with `/lantern gear INTELLECT 1.2` or restore it with `/lantern gear INTELLECT auto`. Manual settings are per character and talent tree.

With **Learning** on, left-click a listed reward to favor its relevant stats or right-click to reduce their weights. Equipping a recognized choice within two minutes of its hand-in also counts as one positive vote. Each vote changes the base weight by 5%, up to 35% in either direction. A manual setting always wins, including zero. **Forget samples** removes votes and keeps manual weights.

XP comes from the game when available, with a Questie estimate as fallback. Lantern adds fixed rewards and the best single usable choice. It compares weighted stats with your equipped gear, using the lower score for two rings or trinkets. A positive `pts` difference suggests an upgrade. The 27 profiles in [Spec.lua](https://github.com/iboware/ForeverLantern/blob/main/addon/Spec.lua) are leveling estimates. They do not simulate procs, set bonuses, weapon combinations or exact damage. Item level provides a fallback when stats are missing. Unknown rewards receive no priority. All ranking runs inside WoW and requires no ChatGPT connection.
