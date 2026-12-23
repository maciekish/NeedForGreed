# Need for Greed

A group loot tracker and searchable roll journal for **World of Warcraft: Forever**.
Find out who rolled Need, who passed, and where that sword went.

**[Install Need for Greed on CurseForge](https://www.curseforge.com/wow/addons/need-for-greed)**

## Install

In the CurseForge app, select **World of Warcraft: Forever** and install
**Need for Greed**. Make sure **[SwicUI](https://www.curseforge.com/wow/addons/swicui)** (1.10.0 or newer) is enabled too.

**Manual install:** Download the Forever ZIPs for
[Need for Greed](https://github.com/maciekish/NeedForGreed/releases/latest) and
[SwicUI](https://github.com/maciekish/SwicUI/releases/latest). Extract both
into `_forever_/Interface/AddOns`, with the two addon folders side by side.
In WowUp, you can also use **Install from URL** with each GitHub repository.
Restart the game after the first install.

With SwicUI 1.11.0 or later, enable **Theme → Use global theme** to
follow the account-wide choice. Open a run or a player to slide into
details. Back returns to your place, and Escape closes the large journal
without hiding the tracker.
Hover over the header to peek inside the drawer. Click the arrow to keep
it open, or turn off **Expand on hover** in General.

## Inspecting rolls

With an inspection-capable SwicUI, hover a live choice to see the whole
group, including undecided players. The role icon uses the assigned role or
an unambiguous talent role. With optional **Forever Leveling BiS**, a signed
percentage estimates the change in item score, not DPS. For your own gear,
the addon uses BiS's comparison against worn equipment, including a selected
custom profile that matches your main spec and setup. Teammates use their
largest talent tree, public weights and observed gear, never your custom
profile. For rings and trinkets, the percentage is relative to the item
that would be replaced. Weapon comparisons account for both hands, including the shield
or held item displaced by a two-hander. For Protection Paladins and Warriors,
**~** also marks a two-handed estimate against their weapon and shield.
It uses Protection weights for both sides, not a recommendation to drop
the shield. On-hit bonuses from other builds are not included.

A red **🚫** in place of a percentage means a confirmed class, race or
specialization restriction, not a warning about a roll. Missing inspections,
empty or zero-score slots, ambiguous comparisons and effects that cannot be
priced may prevent a percentage. With BiS installed, **—** marks gear
without a reliable comparison. At login, the last ten drops
retry missing comparisons. Hovering an older drop or previewing a report
does the same without requesting new inspections. **~** marks scores rebuilt
from cached gear, which may differ from what the player wore at the time.
Existing scores, including 0%, are never replaced.

Type **/nfg bis** for a private diagnostic summary of the latest roll:
the BiS API version, talent reads and reasons for any missing scores.
Only the last five summaries are retained per character. They contain no
player names or GUIDs and are never shared.

A **red circled exclamation mark** appears before the winner if their class
cannot use the item they rolled Need on, or a successful check found it
unequipped. Hover to see individual flags, even during a roll or when the
flagged player lost. A flag does not imply intent.

The first check is requested 45 seconds after the win.
Range, combat, manual inspection and the shared one-minute limit may delay
it. Incomplete gear reads do not create warnings. Rechecks stop on equip,
departure or detected completion. Trade materials are not flagged.
Hunters do not get an unequipped warning when switching between guns
and bows or crossbows would require a different type of ammunition.

SwicUI starts looking for nearby group members as soon as you join,
even outside a dungeon. New rolls prioritize missing or stale snapshots.
Overlapping rolls share one request per player. The scanner waits at least
three seconds between requests and a minute before asking for the same
player again. Open rolls update when new data arrives.

SwicUI keeps successful equipment and talent snapshots by character ID for
up to a week, account-wide. Equipment and talents stay local. Cached
comparisons can be stale. The journal keeps the roll-time estimates, not a
second copy of everyone's equipment. Missing integrations are reported once
per session in Settings. Older SwicUI builds still support the basic journal.

## At a glance

* **/nfg** or **/needforgreed** toggles the drawer. You can also use the
  chevron or the minimap die. Drag the header to any screen edge to dock
  it, or away from the edges to float. Scroll smoothly through the last
  ten drops, three at a time on screen. Newest is at the top
  unless docked to the top edge, where the newest row is at the bottom.
* New rolls open a closed drawer. The die shows how many other players chose
  **Need**, the coin shows **Greed**, and the red symbol shows **Pass**.
  These counts exclude you and update even before scores arrive.
  With zero votes the corresponding icon is dimmed and has no number.
  The **60-second** countdown starts only when the last roll has a winner
  or everyone passes. A new roll stops the countdown; a new result restarts
  it. A drawer you opened yourself stays open.
* Click the **book** in the header or type **/nfg journal** to open the full
  history, even with the drawer collapsed. Click any recent drop to inspect it.
* The header shows **your Need wins / decided Need rolls** for this dungeon
  visit, even after the drops scroll out of the last ten. With the latest
  SwicUI it starts at 0/0 and hides outside dungeons. Greed, passes and
  pending rolls never count. Click the fraction to open the journal.
  Reloads and corpse runs keep the count. You can also step out to repair
  or buy supplies and return to the same unfinished run. A confirmed reset
  starts a new visit on re-entry. On older SwicUI builds, the
  countdown temporarily replaces the count with seconds remaining out of 60.
* Use the gear, right-click the minimap die or type **/nfg settings** for
  preferences. Escape clears a focused search first. Otherwise it closes
  the journal or settings without closing the compact loot tracker.

## Inside the journal

* **Ledger** — each observed group roll, newest first. Click an item for
  participant choices, actual rolls when reported, winner, losses and passes.
  The item icon shows a die for a Need winner or a gold coin for Greed.
  No badge appears until the winning choice is known.
  Item names use WoW’s rarity colors in both the drawer and journal.
  Light themes add a thin outline to item names and colored winners.
  Hover the icon for WoW's item tooltip. Hover the rest of the row for
  every player's choice and roll, highest score first. Names use class
  colors when known. The actual winner is
  marked even when a higher Greed roll lost to Need. Missing scores show
  a dash and passes come last. The tooltip includes the time, location,
  encounter when known and item ID. Your wins say
  **Won** in gold. Other winners use their class color when known.
  Shift-click the **item icon** to insert its link into chat. Shift-click
  the **row** in a party to preview names, signed upgrades, choices, roll
  scores and the winner. Only confirmation sends it to that party, without
  flags. Changing groups cancels the report.
  Switch between all dates and today, your rolls and everyone’s, or newest
  and oldest first. Select **Item history** for every drop of the same item ID.
  Step through adjacent drops or click a participant to see their history.
  Back restores the previous search, page and scroll position.
* **Wins** — only confirmed wins by your current character, across all dates.
* **Dungeons** — type **/nfg dungeons** to see the current visit first,
  then past visits. Each shows its date, local time range and elapsed
  hours:minutes:seconds. With optional [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal)
  the clock uses its run start and marked final boss. Hover to check the
  source. When that data is unavailable, the clock uses entry through the
  dungeon finder completion signal or exit. Select a visit to browse its
  drops, newest first. Click a drop to inspect each roll; Back restores the list.
  The game exposes a map ID, not a unique run ID. A completed run, confirmed
  reset, difficulty or dungeon change, or a break over 30 minutes outside
  starts a fresh visit. A repeated boss after re-entry can also separate runs
  if a reset message was missed. Without any distinguishing signal an immediate
  re-entry and a repair trip can look identical.
  Older drops without visit IDs appear as **Earlier drops** for known
  dungeon locations. Other unclassified loot remains in Ledger.
* **Players** — most recently met first. Hover for Need, Greed and combined
  win rates, attempts and passes. Click for all recorded rolls across your
  account, ignoring the current search. Right-click a name to set or clear
  either flag. A split icon means both apply. Manual changes do not alter
  the evidence on a particular roll.
* **Need warnings** — automatic flags require at least four players,
  including you, inside a dungeon or raid. Other rolls still appear in
  your ledger, and manual reports work everywhere.
  Red roll warnings default on. Optional amber warnings
  show three consecutive Needs or more than half the group-roll drops in
  one visit. The percentage rule needs at least six recorded choices from
  that player in that visit. Exactly half never qualifies.
* **Group alerts** — two separate red findings in one finished visit or
  the same majority rule create a lasting ninja-loot flag. A streak alone
  creates a frequent-Need flag. A returning player triggers a private chat
  alert with a link to the last recorded run when available. Alerts default
  on; choose a sound, mute it or disable alerts entirely.
* **Lifetime** — type /nfg lifetime or open the Lifetime section. Your current
  character is always first. Choose **Edit favorites**, search by name or
  realm, click **Add** or **Remove**, then **Done**. Each character can
  save two other players. The totals include all recorded history, even
  before favoriting, and ignore journal filters. Each heading shows combined
  wins, losses and win rate; expand it for Need and Greed separately.
* **Search** — combine literal terms, e.g. "Iris greed lost", "#5194",
  "Deadmines 2026-12" or "from:2026-12-01 to:2026-12-20" (inclusive, local
  dates). Searches apply across all pages. In Players, rates describe the
  filtered sample; clear the search for lifetime rates.
* **Settings** — minimap toggle, shared window scale, independent window
  positions, 16 paired theme previews and class matching. Settings are
  per character; the ledger is account-wide. Follow the game language or
  choose English, German, Spanish, French, Polish, Brazilian Portuguese or
  Russian under **General**. With SwicUI 1.12.0 or later, compatible addons
  share your language choice for that character. Item names follow the game client.
* **Player flag sharing** — guild and party sharing both default on. Each
  can be turned off independently. Only a realm-qualified character name,
  the reason or clear, the change timestamp and
  eight-character tokens for the original party and reporting character
  when known are sent. No roster or raw ID is included. Hover Wi-Fi for
  details or uncheck **Shared** to hide reports. Settings shows delivery
  problems, reports received and distinct reporting characters since login
  or reload. These are not account or install counts. Peer reports are unverified. The addon slowly
  relays them between enabled groups without changing their source or date.
  **Bad manners**, **Butt pulling** and **Rage quitting** can only be
  reported or cleared manually by right-clicking a name. They never
  affect the loot ledger’s roll results.
  Newest shared change wins per flag. Your own right-click choice takes
  precedence on your account until changed or expired. Other users receive
  an ordinary report, not an override. A known flag that is cleared still triggers
  a **Previously flagged** alert for seven days. Login removes flags and
  clears older than six calendar months without deleting roll history.
  Your character and known alts cannot flag or clear themselves. Six live-test
  names are exempt from automatic flags and can test both self-actions:
  Zgonislaw Pudlowski, Major Flockup, Ninna Kitten, Reina Stormi, Gleli Lightoath
  and Glelo Lightoath. Manual reports and recorded rolls are unaffected.

A win rate is wins divided by decided attempts in that category, not average
roll value. Both uses the sum of wins over the sum of attempts. A Greed
choice beaten by Need is a loss even if no number was issued. Passes,
unresolved outcomes, missing choices and other roll categories are excluded.
A dash means no qualifying attempts. A leader or tie is not a confirmed win.

History begins with observed group rolls. The addon reads native loot history
and localized roll announcements, never guesses from ordinary loot pickups,
and never rolls for you. Missing events can leave a record
incomplete; if identical drops lack distinguishing IDs in chat, attribution
is best effort until native rosters arrive. Matching loot-history IDs join
chat and native results. Older unambiguous duplicate rows are suppressed
in the journal without deleting saved records. No history cap. WoW persists
SavedVariables on logout or reload; the machine's existing file sync policy applies.

## Screenshots

Offline examples with sample characters and loot. Amber warnings are enabled.

![Active roll with estimates, choices and Need counts](screenshots/roll-report.jpg)
![Players with a split warning and shared reports](screenshots/players.jpg)

## Sharing cadence

New first-hand reports take priority: at most 200 bytes per route every
three seconds, with a minute pause after six batches. Roster changes are
coalesced. Older reports and received changes use a rolling sync of up to
four records (200 bytes) every 22–32 seconds per enabled route. Guild and
party save their progress separately across reloads and restarts. An hourly
refresh lets the next pass reach players who came online later.
When the game reports a delivery error, only the affected route backs
off (10 seconds, doubling to 5 minutes). A successful send clears that
route's warning; a reload or login resets both retry timers and warnings.

A forwarded change keeps its original timestamp, party and reporter tokens.
For the same player, reason and source pair, repeats add no entries and
newer changes replace older ones. A clear wins a tie. Two independent
reports are not required yet. This is best-effort addon traffic, not a
verified identity system or a guarantee of delivery.

## Development

Use Lua 5.1 with luac5.1 on PATH and a sibling SwicUI checkout (or SWICUI_DIR).
Run `lua5.1 tests/check.lua`. To compare personal percentages with
the actual Forever Leveling BiS 1.22.0 tooltip, run
`FOREVER_BIS_DIR=/path/to/ForeverLevelingBiS lua5.1 tests/native_bis.lua`
in a separate process. With the same environment variable, run
`lua5.1 tests/native_matrix.lua` to sample all nine classes against the installed
item database, including all equipment types and a full level-60 trinket
pass. Add `--details` to see missing or approximate peer scores.
These optional replays use synthetic equipment, not SavedVariables, and
simulate game API calls. For offline UI checks with a sibling Preflight
checkout and its preview dependencies, run python tools/preview.py /tmp/nfg-preview.
CI tests SwicUI v1.12.0 and v1.11.0 and the offline renderer from Preflight v1.4.0.
For SwicUI builds supporting `hideProgress`, also run `lua5.1 tests/header.lua`
to verify the count-only drawer across themes and dock positions. The released
SwicUI 1.9.1 and 1.9.2 builds ignore this option.
Set PREFLIGHT_DIR to use a different checkout path. Preview data and
representative icons never enter the installed addon. Use only uncommon
(green) or better drops in sample data; never gray or white items. The tagged release
workflow packages only the NeedForGreed folder, plus separate WowUp metadata.
