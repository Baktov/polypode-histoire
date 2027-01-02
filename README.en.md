# Polypode History (Polypode Histoire)

*Version française : [README.md](README.md)*

**Shared chronological journal** of all your characters for
[Polypode](https://github.com/Baktov/polypode), as a separate addon: logins, logouts, team
groups, delves, dungeons, Mythic+ keys, raid bosses, achievements, levels and item level, filed by
year, month and day.

Requires **Polypode**.

> **Languages**: French, English, German, Spanish, Italian and Brazilian Portuguese, following the
> language chosen in Polypode (option "Langue / Language"). The translations were made with the help
> of Claude, Anthropic's AI: feedback from native speakers is very welcome
> ([GitHub issue](https://github.com/Baktov/polypode-histoire/issues)).

---

## Installation

1. Install **Polypode** first (required dependency).
2. Download **`Polypode_Histoire-<version>.zip`** from the
   [latest release](https://github.com/Baktov/polypode-histoire/releases/latest) (not "Source
   code") and unzip it into `World of Warcraft/_retail_/Interface/AddOns/` (and into
   `_forever_/Interface/AddOns/` for WoW Forever): it directly contains the two folders,
   `Polypode_Histoire` and `Polypode_Histoire_Archive`, to keep as they are.
3. From the sources (git repository): **also** put the `Polypode_Histoire_Archive` subfolder
   directly in `Interface/AddOns/` (WoW does not read an addon stored inside another one; a
   `mklink /J` junction works).
4. Enable "Polypode History" and "Polypode Histoire Archive" in the AddOns list, **on each
   character**: each one records its own events and shares them with the others.

---

## Usage

The **History** button (Polypode title bar) or `/poly histoire` opens the journal window
(**double-click** its title bar: back to the default size), from the most recent to the oldest,
laid out as a chronicle (same look as the Histoire v2 website):

- **Years** and **months**: underlined gold titles, with their number of events.
- **Days**: a large **gold number** on a **vertical thread** linking the days of the month, then the
  date, the number of events and the **time played** that day ("9 events · 5 h 21 played").
- **Events**: the time, the **icon** of the type (achievement, delve, boss, mount...) and the text,
  names in class color; logins and logouts more discreet (a dot on the thread).
- **Click** on a year, a month or a day: collapse or expand it (by default, only the current year,
  month and day are expanded; your choices are kept). **Collapse all** / **Expand all** acts on the
  whole tree. From the timeline, clicking an icon brings its day to the top of the list.

**Patch release** days (European server date) are shown **in green** right of the date, with the
patch name ("Wednesday, October 14  Patch 12.1.5 ..."), even with no event that day, in the months
shown; an announced upcoming patch is always shown, marked "(upcoming)". Each game has its own dates:
patches and expansions for Retail, the game launch (November 5, 2026) for WoW Forever. **Exp** chip
at the bottom right of the window: show these patch and expansion days or not (gold by default).

**Filters** (chips at the bottom left of the window, category icon and name, description on hover):
**Logins**, **Achievements**, **Delves**, **Dungeons** (with M+ keys), **Raids** (entries included),
**Collections** (toys, mounts, pets), **Professions** (lockpicking milestones on WoW Forever, new recipes learned, grouped by
profession), **Renown and reputation** and **Social** (friends, guilds,
communities). A click checks or unchecks (gold chip; the others fade). None checked (default): the
whole journal; otherwise, only the events of the checked categories, days without a kept event
being hidden. **Logins** works the other way round, as on the Histoire website: it is an exclusion
filter, on by default (red chip with a cross), hiding logins and logouts; a click shows them again.
The choice is kept. Narrow window: icons only, active chips keeping their name. With the Polypode
theme (Polypode 2.26 and later), active chips take the style's accent color.

With Polypode 2.28 and later, the window follows Polypode's **Window placement** option: as a
**drawer** (default), it opens against the Polypode window and follows it; with the **magnet**, it
sticks to it when dragged against an edge; as a **single window** (Polypode 2.29), it opens in place of
the module shown, with the column of modules on the side.
### Timeline

**List** / **Timeline** buttons at the top left of the window (choice kept). The **timeline** shows
the journal on a horizontal axis:

- **Scales** (buttons at the top right): **Day** (framed on the played range), **Week** (Monday to
  Sunday), **Month**, **All** (the whole current journal); **<** and **>**: previous or next period.
- **Event track**: one game icon per event, with a short text ("Lvl 84", "+12 ...", "Delve 11")
  when there is room; events too close together are grouped into one icon with a counter.
  **Hover**: the details (time of each character, full text); **click**: this day in the list.
- **Click elsewhere on the timeline** (area lit on hover, session bars included): in **Month**, the
  clicked week shows; in **Week**, the clicked day.
- **Presence**: an **All** row (gold, every character) then one track per character, in their class
  color, with the time played over the period next to the name. **Day** and **Week**: sessions at
  their time (hover: "from 21:06 to 00:20", duration); in Week, a darker background on the days
  played most and the day total under the bars when the track is tall enough. **Month** and **All**:
  one square per day (Month) or per week (All), darker when you played more (hover: time played;
  click: that week). Weekends slightly tinted.
- **Patch releases** (**Exp** box; WoW Forever: game launch): green line and icon with a green border.
- **Importance** (**?** button): the longer the period, the fewer details shown. Weights: 3 raid
  boss, M+ key, level, mount; 2 achievement, dungeon, renown, guild; 1 delve, toy, pet, reputation,
  item level, friends, communities, team; 0 instance entry. Threshold: Day 0, Week 1, Month 2,
  All 3. **A category checked at the bottom of the window takes over**: all its events are shown,
  whatever the scale.
- The timeline follows the **width of the window** (grip at the bottom right): grouping is redone.

Within a day, events are in time order:

| Event | Example |
|---|---|
| Login / logout (with the time played since login) | 21:05 Mordsith logs in · 23:10 Mordsith logs out (2 h 05) |
| Team grouped in full (recorded by its leader) | 21:07 Team "Midnight" groups up (5 characters) |
| Entering a delve, a dungeon or a raid | 21:15 Mordsith, Darà enter the delve "The Well" |
| Delve completed (with the section for a delve in several parts) | 21:40 Mordsith, Darà complete the delve "The Well": "..." (tier 8, 25 min) |
| Dungeon completed (WoW Forever: final boss killed — Mutanus, VanCleef... —, or every required boss in any order for dungeons with no set end, Ragefire Chasm and The Stockade; Retail: last boss of the Dungeon Journal, or all its bosses) | 22:10 ... complete the dungeon "..." (Heroic, 32 min) |
| Dungeon partly done: at least one boss killed, left without coming back within 15 minutes (or logout without coming back to the dungeon within 15 minutes, entering another instance, dungeon reset); noted at the time you left | 21:40 ... complete part of the dungeon "..." (2 bosses out of 4, 45 min) |
| Mythic+ key completed (duration: timer) | 22:45 ... complete the key "..." +10 (in time, 28 min) |
| Raid boss defeated | 23:20 ... defeat "..." (raid, difficulty, 12 min) |
| Achievement (**click**: open the game's achievement window on it) | Mordsith earns the achievement "..." |
| Level | Darà reaches level 90 |
| Item level (no decimals, only when it goes above the highest known) | Corwin reaches item level 245 (+3) |
| Toy, mount, pet obtained | Mordsith obtains the mount "..." |
| Renown level | Mordsith reaches renown 12 with "..." |
| Friend added or removed (character, or Battle.net: with no character name, the account being shared) | Mordsith adds "Bob-Elune" as a friend · Battle.net friend added: "Zed" |
| Guild or community joined or left | Mordsith joins the guild "..." · Mordsith leaves the community "..." |
| Reputation rank reached (friendship included; only when going up, the first reading of a faction being the reference) | Mordsith becomes "Revered" with "..." |

The **duration** in brackets starts at the instance entry, or at the previous completion in the
same instance (delve section, previous raid boss); coming back into the instance less than 15
minutes after leaving it (death, exit) does not count as a new entry. Within a day, events go from
the **most recent to the oldest**, like the days.

The same event lived by several characters less than 5 minutes apart fits on **one line**; **on
hover**, each one's exact time.

**Right-click** on a line: **delete** it from the journal, after confirmation (all the characters of
the line), here and on the logged-in clients.

**Shared journal**: each character sends its events to the other logged-in clients, and sends again
those of its session to each client that logs in; all clients thus keep the same journal. A logout
is recorded as soon as it is requested (menu, `/logout`, `/quit`) and removed if it is cancelled;
`/reload` is not one. A **logout-login of less than 3 minutes** is not recorded (the character stays
logged in in the journal), nor a **session of less than 3 minutes** (login then logout).

### Stats

**Stats** button (right of List / Timeline): the **statistics of all your characters**, those of
the Statistics tab of the character panel on WoW Forever, of the achievements' Statistics tab on
Retail, sorted by category
(headers collapse on click). One column per character, in its class colour (narrow window: a
single "All" column, the sum), then **7 d**: the progress over the last 7 days, all characters.
Only statistics that are non-zero for at least one character are listed; **Search** field at the
top left (Escape clears it).

**Hovering a row** shows a tooltip with the **chart of its progress**: one step line per character
(class colour), from the first reading to today, the value scale on the left and dates below;
under the chart, for each character, the current value and the progress over 7 and 30 days.

On Retail, amounts (gold looted, earned from quests…) are shown in gold coins, with the detail
(gold, silver, copper) in the tooltip; the few statistics that are text (a name) are shown as
they are, without a chart. Readings never happen in combat: they wait until it ends.

The game keeps **no history** of statistics: Polypode History reads them itself, at login, every 30
seconds at most while they change, and at logout (one point per day and per statistic, only when
the value changes). The charts therefore start on the day this version is installed ("Tracked
since...") and fill in over the days. Each character's readings are kept in its own file
(`PolypodeHistoireChar.stats`) and copied into the shared file (`PolypodeHistoireData.stats`) so
that all characters see them; they are exchanged between logged-in clients like the journal. The shared file also keeps the catalogue of
statistics (categories and names, in the game's language, `statCatalog`), so that the Polypode History
website can show them in its **Stats** tab.

### Dungeons: check before starting

A few seconds after entering a dungeon, a green chat message tells whether the addon knows it, how
many bosses it counts and on which boss it will note the completion. Ask again at any time with
`/poly donjon`.

**Unknown dungeon** (orange message, also in the middle of the screen): the completion will not be
noted. Before the first pull:

1. type `/poly donjon` in the dungeon: it also shows the instance, journal and boss numbers;
2. share these lines (screenshot) so the addon can be completed (`Donjons.lua` on WoW Forever,
   Dungeon Journal reading on Retail);
3. once the addon is updated, `/reload` then `/poly donjon`: the message must be green.

Bosses killed during the visit still count, even if the addon is updated after the first boss (after
a `/reload` in the dungeon).

### Charts

**Charts** button (right of Stats): your characters over time, like the Charts tab of the Histoire site,
on Retail and WoW Forever:

- **Level** and **item level**: one curve per character, in its class color, up to six; beyond that, the
  average. Hover: values of the day;
- **time played per week** (last 26 at most; hover: detail per character) and per character;
- breakdown by level, class and race.

**Choose...**, at the top right: all characters, one Polypode team or a single character. The charts read
the journal: after an export, the days moved to the archive are no longer there (the site keeps
everything). A character's race is known once it has logged in with version 1.36.0 or later.

### Guild

**Guild** button (right of Charts): your guild in the game, like on the Histoire site, on Retail and WoW
Forever. Four pages:

- **Chronicle**: message of the day, upcoming calendar events, then day by day the joins, departures,
  promotions, guild news, dungeon and raid runs, members' levels and professions. A time starting with
  "~" is approximate; no time: only the day is known.
- **Members**: name, level, race, rank, professions (WoW Forever: also lockpicking and Legacy, known only
  for your own characters). Click a title to sort; hover a member for details.
- **Timeline**: the same events by day, week, month or all, with **one lane per type** (members, levels,
  ranks, achievements, runs, professions, items, calendar; only lanes with events are shown), at every
  scale. **Members**: joins at the top (icon with a green edge), departures at the bottom (red edge);
  **ranks**: the same for promotions and demotions; **levels**: one line per character, in its class
  color, with its name and level when there is room. **Click a row**: it takes the full height (levels:
  every name on the right, scale, level of each point); click again for all rows. Elsewhere, one icon per day (Week, Month), per week or per month
  (All); below it, who and what, or the number and the names (hover for details). Invitations are only in
  the chronicle. Today and weekends are tinted; in Day, a golden line marks the current time. Click an icon:
  that day in the chronicle; click a date, below the rows:
  zoom in on that day, week or month. **Rank chips** above the rows, all checked at first: only the events
  of members of the checked ranks are shown (today's rank; "Former members": those who left the guild),
  also on an enlarged row; events of the whole guild and the calendar always stay.
- **Charts**: average level (gold, left scale) and number of members (blue, right scale) over the days,
  **average level by rank** (one line per rank; on hover, level and number of members of each that day),
  breakdown by level, class and race; same rank chips as the timeline, to choose who counts.

The guild shown is the one of the character you are playing. If your characters are in several guilds,
click its name, at the top right, to choose another one.

The view only shows what your own characters have read (the site merges the readings of every member).
Levels, professions and charts start with the first reading and fill in over the days on which one of your
characters in the guild is online (two years of charts and 90 days of changes are kept). It also works if
you refuse sharing: everything then stays on this PC.

### Guild chronicle (`/poly guilde`)

The Histoire site can show a **chronicle of your guild** (joins, departures, invitations, promotions
and demotions, guild news, calendar events, message of the day, members' level or profession
changes, **dungeon and raid runs**), visible **only to players who have a character in the guild**. It is built from the
readings of every member who shares, merged without duplicates.

- Sharing is **on by default**, without any message. To stop sharing: uncheck **"Share my
  guild's events"** in Options, AddOns, Polypode, History (also with a **right-click on the History
  button**), or `/poly guilde partage` (alias `/poly guild share`), which toggles it. Unchecking removes
  the readings from the file sent to the site; they stay on this PC, in the character's own file, for
  the **Guild** view (1.39.0).
- The addon reads what the game shows to any member (member log, news, calendar,
  message of the day, member list with race and professions, without notes), 15 seconds after login
  then every 15 minutes. With sharing on, the readings go to the site with the journal.
- **Guild runs** (1.34.0): when a character does a dungeon or a raid with at least one other member
  of its guild, the addon notes the instance, the difficulty, the start time and the last boss time,
  the bosses killed, the end (dungeon or raid completed, M+ key) or a partial run, the group size and
  the guild members present. Nothing is noted without a boss kill. One player of the group with the
  addon is enough; several readings of the same run are merged by the site.
- `/poly guilde`: immediate reading and summary in the chat.

### Journal size and export

The window header gives the number of events and the estimated size of the journal in its save
file. Beyond **2 MB**, it turns orange ("export advised") and a message reminds you at login; beyond
**5 MB**, red.

The **Export** button moves the days **before the previous month** (the current month and the
previous one are always kept) to the **archive**: the file
`WTF\Account\<account>\SavedVariables\Polypode_Histoire_Archive.lua`, held by the "Polypode
Histoire Archive" addon, loaded only at that moment (never at startup: it slows nothing down). The
archive is **added to** at each export, never replaced; the exported days are then removed from
the journal, here and on the logged-in clients. It is written at logout or `/reload` of the client
that exported.

### Data format

Journal (`PolypodeHistoireData`) and archive (`PolypodeHistoireArchive`) have the same format,
meant to be read by third-party software:

```lua
days = {
	["2026-10-11"] = {
		"1791745500~Mordsith-Elune~in",
		"1791747600~Mordsith-Elune~delve~Le Puits~8",
	},
},
deleted = { -- journal only (1.11.0): removed events, kept 120 days
	["1791746000~Mordsith-Elune~ach~1234"] = "D:1791750000", -- deleted by hand (right-click)
	["1791745400~Darà-Elune~in"] = "R:1791745500", -- removed automatically (session too short)
},
guilds = { -- journal only (1.18.0): current guild of each character, "" = no guild
	["Mordsith-Elune"] = { name = "Les Polypodes", realm = "Elune" },
	["Darà-Elune"] = "",
},
races = { -- journal only (1.36.0): race of each character (file, number, translated name)
	["Mordsith-Elune"] = { file = "BloodElf", id = 10, name = "Elfe de sang" },
},
playtimes = { -- journal only (1.41.0): in-game /played time (seconds) and time of the reading
	["Mordsith-Elune"] = { total = 1234567, at = 1791746000 },
},
```

Software keeping its own history must remove the events listed in `deleted`.

Each event: `time~character~type~fields`, time = seconds since 1970 (server time), character =
`name-realm`, day = local date. Types and fields:

| Type | Fields |
|---|---|
| `in` / `out` | — |
| `grp` | team, number of members |
| `lvl` | level |
| `ach` | achievement ID |
| `ilvl` | new item level, old one |
| `delve` | delve name, tier ("0" in old events: unknown, not shown), section, duration (seconds) |
| `enter` | instance name, difficulty ID, kind (`delve` / `party` / `raid`) |
| `dng` | dungeon name, difficulty ID, duration |
| `dngp` | dungeon name, difficulty ID, bosses killed, number of bosses (empty if unknown), duration (from entry to exit) |
| `mplus` | dungeon name, key level, in time (1 / 0), key upgrades, duration (timer) |
| `boss` | boss name, difficulty ID, raid name, duration |
| `toy` / `mount` / `pet` | ID (item, mount, pet species), name |
| `renown` | major faction ID, level, faction name |
| `friend` | name (BattleTag without number for a Battle.net friend), `+` / `-`, `c` (character) / `b` (Battle.net) |
| `guild` | guild name, `+` / `-` |
| `club` | community name, `+` / `-`, `c` / `b` |
| `rep` | faction ID, rank (text), faction name, rank number |

---

## License

Polypode History is free software, under the **GNU GPL version 3** ([`LICENSE`](LICENSE)
file): you may take it, modify it and redistribute it, as long as you keep this license and
credit the author. Copyright (C) 2026 Baktov.

## Languages

Polypode History follows the language chosen in Polypode ("Langue / Language" option,
`/poly language`), by default the game's: French, English, German, Spanish, Italian or Brazilian
Portuguese (English for any other language). Choosing the language requires Polypode 2.9; with an
older Polypode, the module stays in French. The `/poly histoire` command keeps its name.

---

## Versions

The full version history is in the [French README](README.md#version).
