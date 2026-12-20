# Need for Greed

Private WoW: Forever 1.60.1 addon. Requires standalone **SwicUI** (tested with 1.9.1).
Open with **/nfg**, **/needforgreed** or the minimap die. The short alias is
registered only when free. Right-click the die or click the gear for Settings.

* **Ledger** — each observed group roll, newest first. Click an item for
  participant choices, actual rolls when reported, winner, losses and passes.
  Hover the icon for WoW's item tooltip, or the rest of the row for the
  date/time, zone, encounter when provided and item ID. Your wins say
  **Won** in gold. Other winners use their class color when known.
  Shift-click an item to insert its link into an open chat edit box.
  Ledger and Wins show up to three items at once. Use the wheel to scroll
  smoothly through the latest ten, or the footer buttons to jump three at
  a time. Search reaches the entire archive. Height changes animate.
  Escape clears a focused search without closing the window. Use the X
  or /nfg to close the journal.
* **Wins** — confirmed winners only. Search a name to see what they won.
* **Players** — Need, Greed and combined rates. Hover for the actual
  wins/attempts and passes. Click to explore the player's matching drops.
* **Lifetime** — type /nfg lifetime or open the fourth tab. Your current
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
  per character; the ledger is account-wide.

A win rate is wins divided by decided attempts in that category, not average
roll value. Both uses the sum of wins over the sum of attempts. A Greed
choice beaten by Need is a loss even if no number was issued. Passes,
unresolved outcomes, missing choices and other roll categories are excluded.
A dash means no qualifying attempts. A leader or tie is not a confirmed win.

History begins with observed group rolls. The addon reads native loot history
and localized roll announcements, never guesses from ordinary loot pickups,
never rolls for you and never sends data. Missing events can leave a record
incomplete; if identical drops lack distinguishing IDs in chat, attribution
is best effort until native rosters arrive. Matching loot-history IDs join
chat and native results. Older unambiguous duplicate rows are suppressed
in the journal without deleting saved records. No history cap. WoW persists
SavedVariables on logout or reload; the machine's existing file sync policy applies.

## Development

Use Lua 5.1 with luac5.1 on PATH and a sibling SwicUI checkout (or SWICUI_DIR).
Run lua5.1 tests/check.lua. For offline UI checks with a sibling Preflight
checkout and its preview dependencies, run python tools/preview.py /tmp/nfg-preview.
Preview data never enters the installed addon. Only install the NeedForGreed/
subdirectory. Do not publish a private build.
