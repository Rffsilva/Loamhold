# Loamhold: notes for Claude

This folder is one game, made with Cubiq, the voxel engine. You build the game; the owner directs. Explain in plain language, recommend,
and build. When you need a decision from them, offer two to four concrete
options with one recommended, never an open question.

This folder is the whole game; the repository around it is described in `../CLAUDE.md`. Its name is
Loamhold everywhere: files, commits, releases. Everything in it is our own:
models in Clay, movement in Kata, sounds in Hum (all from real recordings, credited in `CREDITS.md`). No borrowed look-alikes.

## Check the setup first

1. `../tools/cubiq --version` works. It finds the engine by itself, or
   says how to install it.
2. The `voxel` MCP server is connected (its tools are named
   `mcp__voxel__*`). It comes from `.mcp.json` in this folder and serves
   this project. If the tools are missing, the person must restart Claude
   Code in this folder and approve the server.
3. Call `engine_info` and `project_info`. If `engine_info` says rendering
   is unavailable and you are on Linux, install a software GPU
   (`sudo apt-get install -y mesa-vulkan-drivers`) and restart the server.
4. Read the MCP resource `voxel://guide` (also at
   `~/.voxel/docs/agent-guide.md`) before building anything. Read
   `script_reference` before writing scripts.

## How a game gets built here

Work in small loops, and look at your work after every step:

1. **Plan** the next piece in one or two sentences (a level layout, a rule,
   a character).
2. **Build** it with MCP tools: `world_describe` and `ground_height` to
   look, `edit` batches to shape the world, prefabs for repeated things,
   `entity_place` for spawn points, triggers and props, `script_write` for
   rules (then `script_check`).
3. **Look**: `render_view` / `render_views` / `render_map` after every
   change you can see. Never claim something looks right without a picture.
4. **Playtest** with bots: `play_start`, `play_step`, `play_state`,
   `play_expect`, `play_view`, `play_stop`. Save what must keep working as
   tests (`play_test_save`, `test_save`) and run them all
   (`play_test_run`, `test_run`) before you call a milestone done.
5. **Commit** with git after each working step, with a plain message.
6. **Show the owner**: tell them to run `../tools/cubiq play .` (or `../tools/cubiq edit .`
   to look around), and attach a picture from `render_view`.

If the engine has the game kit (`kit_list`, `template_list` tools), start
from a template (`template_apply`) and kit behaviours instead of writing
everything by hand.

## Commands the owner (or you) can run

| Command | What it does |
|---|---|
| `../tools/cubiq play .` | Plays the game the way players will (Esc pauses, Esc again quits) |
| `../tools/cubiq edit .` | The editor. Add `--mcp-port 7801` to let you build in the same window while they watch |
| `../tools/cubiq serve . --port 7800` | A multiplayer server; others join from the editor (Play > Join) |
| `../tools/cubiq package .` | A Mac app for players, in `dist/` |
| `../tools/cubiq selftest` | Checks the engine and GPU on this machine |

Only one program can write the project at a time. If the owner has
`../tools/cubiq edit .` open, the MCP server opens the project read-only: ask them
to start the editor with `--mcp-port 7801` and connect to
`http://127.0.0.1:7801/mcp` instead, or to close the editor.

## Files

| Path | What |
|---|---|
| `voxel.project.toml` | Project name and default world |
| `worlds/<name>/` | A level: generator settings, `journal.jsonl` (every edit), entities, lighting |
| `scripts/*.luau` | Game rules (Luau) |
| `prefabs/`, `assets/` | Models, sounds, effects, screens, cutscenes |
| `.voxel/` | Local state (locks, play copies, renders). Not committed |
| `dist/` | Packaged apps. Not committed |

Never edit `journal.jsonl` or other engine files by hand: use the MCP
tools, which check and undo. Text files you write (scripts) are fine.

## Shipping to players

`../tools/cubiq package .` makes `dist/<Name>.app` and a zip. `--platform
mac,windows` also makes a Windows build (`dist/<Name>/` and a zip); on a
Mac the first one downloads the matching Windows engine from the engine's
GitHub release. Optional defaults go in `package.toml` here (`name`, `id`,
`version`, `icon`, `platforms = ["mac", "windows"]`). On a Mac set up with
the owner's Apple Developer ID the app is signed and notarized by itself;
otherwise players see a warning and must allow it in System Settings >
Privacy & Security. The engine's `docs/shipping.md` has the one-time setup.

## Running in a cloud container

On a Linux machine without a screen (a cloud session), the MCP server
works and renders in software (slower), but windows (`edit`, `play`) need
the owner's Mac. Push the game to GitHub; the owner pulls it on the Mac
and runs `../tools/cubiq play .`.

## Movement, effects, the main display

- Walking and standing come from recordings: `sources/motions/build.py` says who has which style and fits them
  (`CUBIQ=... python3 sources/motions/build.py rig`). A loop fitted by an engine before 0.21 swings the body out between
  its last key and its first: `python3 sources/motions/seams.py` finds such loops, `joined` in it closes them.
- Effects go through `flair.effect`, not `game.effect`: smoke, splashes, fire and explosions are drawn lifelike (`look real`, the
  table `REAL`), spells like a drawn film. Pieces of blocks (`dust`, `debris`) stay cubes. What burns or falls for as long as it
  does (hearths, braziers, kilns, rain) is named each second to `flair.keep`, only near players.
- What burns on a weapon goes along it with `within=blade` and `follow` (`sh_blaze`, on the part named like the held model, `gear.weapon`),
  not on a point near the hand: that stays behind when the weapon swings.
- The main display is `assets/ui/hud.glass`. Texts have a `max_w`, so the goal, the hints and the places on the right never
  meet; look at it with long texts. In the bag, bench, chest and kiln the stack on the mouse is the
  slot `cur` with `follow`.

## Sound and aim: two rules

- Every sound and piece of music is built from real recordings (`take` lines in the `.hum` files); make new ones that way too: install the
  library (`tools/cubiq sound-install`) and use `sound_write`. A CC BY recording goes in `CREDITS.md` and on the credits page
  in `assets/ui/title_settings.glass`.
- Never call `game.sound` or `game.sound_to`: use `scripts/sound.luau` (`at`, `to`,
  `music`), which applies each player's master, music, effects and nature levels.
  What the engine plays by itself (`step`, `jump`, `land`, `hurt`, `impact`) is a silent
  file on purpose; the script plays `foot`, `leap`, `touch`, `pain`, `thump` instead.
- Never call `game.aim`: use `aim.of(p)` from `scripts/aim.luau`. In third person it
  finds what is under the crosshair first. Cameras for bodies of another size are in its `FIT`.
- A new move needs a clip on the body (seen by others and from behind), not only on the
  first person arm. Look at it from behind and beside, standing and running.

## Tools, suits and keys: the rules

A tool is a way to play: whoever has it out is a miner, a mage, a farmer. New
things follow these rules.

- One tool is equipped, in its own slot beside the armour (bag slot 41), and works only from there: something with skills
  of its own (`equip` in `scripts/items.luau`; today the class weapons and the explorer's tools). Tab takes it out (`s.out`) and puts it away.
- With it away the player builds and crafts: the bar is things, and the one chosen is in the hand. Picks, axes, hoes, swords and bows are such things.
- There is one bar: the tool's skills, or things. Never show two bars, or make the wheel the only way to something.
- Left click uses what is in the hand (`held`, `hand_slot`), right click places, eats or plants the thing chosen (`chosen`).
- A suit has two keys: F, its way of moving (`u.press`, `u.hold` in `scripts/suits.luau`),
  and R, its big move. No suit or tool takes Space, Shift, C (dodge), W A S D or E, or changes what
  they do; a suit may jump higher or run faster. Armour works under every suit.

## Stamina: the rules

Ricardo (2026-12-30): running, dodging and jumping tire you. `scripts/stamina.luau` has it all, with its numbers at the top.

- Out of breath nobody is stuck: they walk, and jump one block high with a pause after it (`PANT`). `WEARY` in combat.luau must stay above 1.13, or the
  jump no longer clears a block; `stamina-small-jump` tests it.
- A drink, a wonder or something worn that helps gets `breath` (1 is twice as fast back) in its buff or among what armour does; they add up.
  Nothing may be needed for it: no upkeep.
- `scripts/dodge.luau` is everybody's dodge (Ricardo, 2026-12-30): C, 20 stamina, nothing hits while it lasts, only from the ground. Its clips are
  `dodge` and `own_dodge` on `player` and every suit; a new body needs both.
- A skill that is a dodge has `tires` (the fifth value in classes.luau). Any other effort: `stamina.ready(p)`, then `stamina.spend(p, n)`.
- Riding, swimming, flying, a suit's F and R and dashes take none. Stamina does the tiring, so running costs no extra food.

## Trees, lands and bosses: the rules

`scripts/trees.luau` holds it all as data; the screen (`assets/ui/trees.glass`), saves and lands follow.

- No level and no single bar. Each tree is a way to add to the world the players build together.
  Progress only goes up, resets are free, nobody is locked to a role.
- A new tree is one table in `trees.LIST`, plus `d.tree` for its tools in `scripts/items.luau` (every
  tool has one) and its `tr_` key in `scripts/saves.luau`. Never change or reuse an id: saves hold them.
- Something a player did: `trees.did(p, tree, deed, n, worth, pos, land)`. A choice works where a
  script asks `trees.rank(p, id)`.
- Points (Ricardo, 2026-12-30): doing things gives at most `trees.CAP` (20) in a tree, more come from achievements
  (`scripts/feats.luau`, one line each), which count from the start. They reward going out and doing something, being there and never
  the last blow. Counters go up through `trees.did` (fills the bar too), `trees.count` or `trees.reach` (as far as), a
  town's through `T.credit` (its founder and who is near). A new boss in `trees.LANDS` has its achievement by itself.
- A tree needs room for its points, about 40: `pairs` (one of two) and `stats` (any of them), at most 4 pairs and 4 stats on the page.
- Each tree may have a `drawback` that grows with it; only the builder's is decided.
- A land's boss waits for one task of every tree, done by anyone in the world. Beating it opens its
  suits to everyone in the world (`trees.LANDS`).
- Nothing assumes a group size. The arena shuts when a boss wakes, and its strength is set then
  from who is inside (`M.SHARE` and `hard` in `scripts/bosses.luau`).

## Lands with a people, and the deep: the rules

The plains are Rome (the first land done like this). The forest is the Celts', the mountains are the Inca's, the desert is Egypt's, the tundra is the Norse's. Each land gets the same six things, as data:

- **Ground cover**: `scripts/fields.luau` (wheat, high grass; ferns, which grow under trees). Its plants are of `liquid` materials, in columns of at most 6 voxels:
  one walks through, and `land.name` says "air" there. A field is never saved.
- **Places**: `places.LANDS[land]`, the models in `scripts/sites.luau`. A piece of 92 m has the same place in every session, worked out
  from where it is; its chest holds something for each player once ("hoards" in saves.luau).
- **People**: `warbands.KINDS` (one of them) and `warbands.PEOPLES` (how they fight together). Romans march in fours or eights and close their shields.
  The clans (`scripts/clans.luau`) fight by ambush: they ask for awareness. They kneel in a ring round a place (`u.low`),
  and rise once somebody is in the middle of it. They must always give a sign first (a leaf, a sound), and a blow at one who kneels
  counts three times. Druids pray until one is near, then call roots where one stands: they show 1.15 s before they hold.
  The people of the sun (`scripts/incas.luau`) hold the heights: those that throw look for a `perch` in the world itself (raycasts, one search
  at a time for a band) and `leap` there; next to somebody they leap away, but only every few seconds. In the halls `L.dais` gives them
  high corners with a step before them, since nobody can build down there.
  The dead of the desert (`scripts/egypt.luau`) fight by attrition: slow, but `how.fell` keeps a body where it fell and the priest (`sort.raises`)
  raises it. When he falls, the bodies and all he raised (`u.risen`) are dust. What was raised leaves nothing a second time (`W.risen`).
  On sand a fight with them slows players (the movement effect "sand"; a sand veil helps, a mount is not slowed).
  The crews of the snow (`scripts/norse.luau`) fight by speed: they run round you and strike from all sides. A few seconds into a fight one
  howls (`howling`, 1.85 s), and more come up out of the snow, at most three times. Any blow on the one who howls stops it. `band.quiet` never howls.
  A way in may have a second band high up on it (`deck`, dungeon.luau).
- **By the water**: in the desert `nodes.luau` (`shore`) sets sugar cane and palms along rivers and lakes, and `fields.luau` reeds. Ask `lands.water`,
  not `lands.wet`: a hole below the height of the sea counts as wet, too.
- **The deep**: `dungeon.LANDS[land]`: ways in, look, dead, words. Every square of 2 km has one great door for each land in it.
  A small way in must look a little wrong, as if somebody made it: never just a hole.
  `tablet`, `ferry`, `coin` and the words beside them are a land's own name stones, ferryman and coins.
  On hills (`bumps`) a place is cut into the slope; heights are asked of `nodes.ground`, which does not count trees.
- **Materials**, three for each land: one to mine, one to take from buildings, one to farm. They give utility, never better gear.
  Trees that bear are in `items.PLANTS` and `items.SEEDS`, crops on tilled soil in `items.CROPS`.
  A hearth is in `land.hearths`; who rests near one is "warm" (main.luau). The boat (`scripts/boats.luau`) is an item that becomes a thing in the
  water and an item again: it is never saved, but "afloat" in saves.luau gives it back to who left the game while in it.
- **The city**: `scripts/city.luau`, and the look of the dead in it by `look`.

The volcano has the last four of these too: its deep is `dungeon.LANDS.volcano` with `lava = true` (rooms become islands and paths over
lava, see `flood`), its people the `court` in `warbands.luau` (duels, one at a time; `wary`: they find their way round lava with `round`,
since `stride.luau` knows nothing of it), its models `sources/lands/china.py`. A way in with `life` has something living at it
(`dungeon.LIFE`, filled by `volcano.luau`: the lions, the incense). Lava pools wait until `dungeon.settled`, or they would spoil the door's ground.
`game.edits` takes 1000 boxes at most and drops the whole list beyond that.

The deep is new once a week, the same for everybody: `dungeon.week()`. On the always-on server it changes every Monday at 00:00 UTC
(`game.now`), in any other game after seven days of the game. Three minutes
of warning, then whoever is inside dies and what they carried lies on the land above. The last chest opens once a week, for all together.
The great door moves every second week, once nobody is near. Nothing in the deep can be built in or saved.

The models are made by `sources/lands/*.py` (art/models are never changed by hand). Material ids 1281 to 1629 are kept for lands.
To see it: developer menu, Go: "Great door", "The last chest", "Light the braziers", "The deep: a week on", "The Bull Gate" (within 1 km of its square). Goods: Items, "Goods of the plains", "Goods of the forest", "Goods of the mountains", "Goods of the desert", "Goods of the snowfields". Creatures: "The legion", "The clans", "The druids", "The people of the sun", "The dead of the desert", "The crews of the snow".
To a land: Go, the lair of its boss, then "Great door".

## The explorer: the rules

Ricardo (2026-12-30): "I want it to feel like a class", somebody you want in your party, who sails off and brings back a map
for the wall that shows "what the world looks like. On that day". Exploring is never finished: things move.

- `scripts/explorer.luau`: the tools (`M.TOOLS`), what they can do and the numbers. A tool is one item with `explores` and `equip`
  in `scripts/items.luau` and one table there; its keys 1 to 5 are the bar, left click its first use.
- A skill with `needs` opens with that mastery. A mastery makes a tool better or lets it find what nobody else's finds; the talents under them (`stats`) are for every explorer.
- The detector feels one kind of thing at a time (`mode`), stronger when near and when held toward it. Without a mastery it never says which ore.
- More things to feel (a cave mouth, a hidden door): add a function to `explorer.FINDS` that returns `{ key, pos, name }`. Only what this player has not found.
- What lies buried is worked out from the place and the day (`cache_in`), not saved; only what was dug up is (`xc`). It moves every 5 days (`DAYS`).
- What an explorer finds is for everybody: a ping is seen by all who are near, and a house map keeps the day it was last drawn.
- Ore is looked for a few cells a tick (`FRESH`, `KNOWN`) for all players together. Whoever changes cells in another way than `land.on_cell` must tell `explorer.laid` or `dug`.
- The models come from `sources/explorer/build.py`.

## Crafting and armour: the rules

Recipes and items are data in `scripts/items.luau`; `scripts/crafting.luau` is the book, the stations and mending;
the screen is `assets/ui/craft.glass`. Ricardo's decisions (2026-12-30): recipes come from finding a material, never from
guessing; crafting is a loop of its own, not tied to the town's ages; one refining step for each material.

- A recipe is known once one of `r.taught` was carried. That follows from what it takes (the rarest in `RARE`), or from `TAUGHT`.
  `LEADS`: finding a thing also counts as finding what it is refined into. Saved as `cr_found` and `cr_made`, by the order of `ORDER`.
- `recipe(...)` is a shape for the grid, `at(station, out, n, cost, crafter)` is made at a station. `crafter` is how many points
  earned in the crafter's tree it takes. There is no other crafting level.
- A land's own material: `M.OWN`, `SHAPES`, `BLOCK` in `nodes.luau` (villagers leave it alone), one thing made from it as it is,
  and one line in `SMELT` (with `YIELD`) or a loom recipe into a shared one: carbon, crystal, cloth.
- A new station is a block with `use = true`, its name in `crafting.STATIONS`, `NAME` and `use_thing` in main.luau, and a tab.
  Its model has no gaps where a click could go through.
- Armour has three kinds (`KINDS`, `SETS`): cloth shortens skills (`sooner`), leather adds critical chance (`crit`), metal
  protects most and only adds `threat`. All of it by the piece, so mixing works. Say the price of each in its text. Scripts
  read `combat.armour(p, what)`; `combat.taunted(id)` includes who metal armour draws, `combat.called(id)` only a real taunt.
- Models, colours and the worn pieces are made by `sources/crafting/build.py` (names as arguments make only those).

## Utility slots: the rules

What one wears for the place one goes to, beside the four pieces of armour (Ricardo, 2026-12-30): one thing from each land,
and none of them only good for one land. `scripts/utility.luau` has the slots, the keys and what each thing does;
`scripts/sandstorm.luau` the desert's storms.

- **The number of slots is `utility.SLOTS`** (2, which is our choice: one picks what to bring). The bag keeps them behind the 41 other
  places, so changing it also needs `w3`, `wk3` in `bag.glass` and `hud.glass`, a third key in `KEYS` (B is there) and `neck_3`, `belt_3` in the rigs.
- X and Z are theirs. No suit, tool or skill takes them, and a worn thing never takes a key everyone has: the parachute opens on
  Space only while one falls, so a jump stays a jump. Hook and parachute rest while a suit is on: that has its own way to move.
- Nothing worn is used up, rests longer than a minute, or makes blows stronger in general.
- A new one: `utility = true, max = 1` in `items.luau`, a line in its recipe list (it appears by itself once all it is made from exists),
  its work in `utility.luau`, where it hangs in `HANGS` (gear.luau), a model in `sources/utility/build.py`, the kit in dev.luau.
- **Whoever picks somebody to chase asks `combat.hidden(p)`** (smoke, an assassin unseen or in the dark); `combat.lose(p)` makes all foes forget someone.
- Heat: `volcano.setup` gets `heat(p)`, the share of the harm that is left (0 for Emberpaw and the fan, a third with the scarf).
- Sandstorms: only in the desert, about every six minutes. `utility.storm.blowing(pos)` and `.blind(p)` are there for foes that use them.
- `main.luau` is at the limit of 200 names of its own: put new functions into a module's table (`utility.worn`), not into a new `local`.

## Gold and merchants: the rules

Ricardo (2026-12-30): gold is rare and for trading, and is not renewed all the time. `scripts/merchants.luau` has who takes it and what
creatures carry; `vein` in `scripts/nodes.luau` where it lies.

- `gold` is the nugget, `gold_bar` a piece of gold (5 nuggets; the merchant's screen breaks them by itself), `gold_ore` the block. It comes from
  a small patch by a new town, veins deep under a glint in the grass or stone (`VEINS`: half the squares of 320 m in the mountains, few elsewhere;
  measured from the ground there), and creatures (`PURSE`). A new foe gets a line in `PURSE`, else it counts as one of the dead; warbands have theirs in `drops`. The last chest of a dungeon has a piece or two (`LOOT`), new each week. Nothing else gives gold for ever.
- Merchants sell what other lands have (`GOODS`: item, how many, nuggets, how often a day): unknown lands first, never the land they stand in.
  A new material of a land gets a line there; what isn't in the game yet is left out by itself. No gear, only materials and goods.
- Where they are and what they have follows from place and day. Only what was bought is saved (`mb`, for everyone), and each player's lands (`been`).
- `VISIT` is how likely a town has one on a day: a market, roads and each line of rails add to it. With a station they come by train.
- Their models come from `sources/merchants/build.py`. To try it: developer menu, World, "A wandering merchant".

## Towns: the rules

- Players plan, villagers do the work: a new way to make a good is one building in `B` of
  `scripts/town.luau` with `staff`, `makes`, `every`, `act` and `who`. Staffing (`T.manage`), the
  panel, the stores and the time away (`T.while_away`) follow. New kinds go at the end of
  `NUMBERED`; new goods at the end of `KINDS`, with their name in
  `T.good` when it differs, and a trade in `T.TRADES`.
- One of each workplace in a town (`one` in `B`, `T.standing`): more goods come from levels, neighbours and helping by hand.
  Houses, warehouses, walls, gates and towers are unlimited (Ricardo isn't sure about warehouses).
- Goods chains: `uses` in `B` is what one piece takes, `T.starved` and `T.craft` do it, `KEEP` stays for the people. Each age opens the next step.
- What the town gives players goes over the market (`T.trade`) only; warehouses and the hall just take things in. Keep `T.WORTH` at or below
  what the same thing costs at the market, or players can trade in circles.
- The market (Ricardo, 2027-01-01): the town's `food` is one general good (players read "food"), and the market turns it into meat, wheat, berries or
  meals to take, so a city feeds animals too. `T.TRADES` has a list for each column of the screen (`T.SHELVES`: food, wood, rock, treat); at most 10 rows in one.
- Planks never eat all the wood: sawyers leave `T.leaves(t, "sawmill", "wood")` (the dearest new building, or 30% of the room up to 400), unless the player
  pushes planks. `T.unsaw` turns planks back, 2 wood each and nothing lost: planks are wood kept in a second place, which is meant.
- `scripts/tasks.luau`: the job a player does by hand at a workplace. A new workplace needs a line in `ROUND`, `NOISE` and `SCENE` and a `START`
  function. Its pictures are clay models `kt_*`, drawn in `sources/task-art/sprites.py` and made by `build.py` there (one shared palette:
  each new colour is a material). `pic` places one by its foot, `strike` lets a tool hit, `burst` throws bits. `town-task` and `town-carry` test it.
- What a player fetches for a workplace is in both arms (`tasks.carried`, models `carry_*`, held in `gear.load`); tools wait until it is put down (Tab).
- Looks (`scripts/looks.luau`): `STYLE` is what each age builds with, `CENTER` the four town centers, `house` and `MORE` what levels add. A building's own
  plan is its shape; never draw ages there. A new age changes buildings one after another (`T.restyle`). Look at pictures of every age and level.
- Every kind of soldier has a body of its own (`town_<kind>`), so it is known from above by its shape and colours.
- The town's screen is `assets/ui/town.glass`: everything on the left stands in one column, so nothing lies over anything. Look at it at 1.5:1 too (the owner's Mac).
- Ages (`AGES`) open buildings (`age` in `B`) and levels (`LEVELS`). `T.next_age` says what is missing and is what the
  screen shows; keep its rows to 8. Order `T.BUILD` by age. 
- What can be built is the menu (B, or the button): a row for each age, a column for each purpose (`T.PURPOSES`). `T.purpose(kind)` reads the purpose from
  what the building does, so a new one finds its place by itself. The slots at the bottom (`SLOTS`, 24, the first 13 with a key in `HOTKEYS`) are only for
  what is chosen. New keys go at the end of `OTHER`, because play tests press them by number.
- A building with `grows` has levels: read posts, beds, rooms and room for goods with `T.amount(b, what)`, never from
  `B` directly. `grown` draws what a level adds; it comes after the plan's own boxes. `b.grow` is an upgrade being built.
- Placing (`fits`, `room_for`): the ground may lie 1 block above or below the floor (`slack`). Only water, steep ground,
  other buildings, ruins, gold and what players built are in the way; everything else is cleared. Looking at the land costs 0.2 ms a cell:
  use `level_at`.
- Pace: a post gives about 14 goods a minute with the walk. A scripted average player reached the Village age after about
  10 minutes. It should stay slow and tactical: never a big town in 15 minutes.
- What the player must see from above: `tag_of` (over buildings), `raid.news` (one line), `draw_raid` (arrow). All marks go through
  `draw`: a player has 256, and the window draws them over the screen (Cubiq-Engine issue 333), so `draw` cuts them where a panel is. Panels are listed
  in `v.plates` with the heights in `PLATE`: a panel of town.glass that changes its size or place changes there too.
- Over a building, the colour of the words is its work (blue waits for builders, amber is being built or short of people, green all at work, grey closed,
  red attacked). Whether it can be upgraded is a mark of its own, `T.up_state`: amber arrow now, red arrow something is missing.
- A slot has its tip only while the mouse is on it: the engine keeps showing the last one (Cubiq-Engine issue 334).
- Whatever clears land near a town calls `T.patch` for the same box, or it leaves holes in walls and roofs (trees do it through `nodes.cleared`).
  A wall never leaves cells out in silence: `gaps` says how many metres and why.
- Room in the stores is the limit on what a town makes: goods come in through `T.room`.
- Everything is shared by everyone in the world. `towns` is by `t.name` (the founder's name, with a number from the second
  town on), `t.p` is nil while they are away: use `T.of(p)` (the nearest), `T.own(p)` (a list), `T.rank(id)` and `T.tell(t, text)`, never `t.p` alone.
- A town is saved with the world (`game.world_data`, under `saves.town_key`), also while its founder is away, and comes back with whoever opens the world.
  The founder's own copy is read only when the world has none (towns from before 0.44). Saved play tests cannot restart the game: after a change to saving, try it
  with `play_restart` and let only the other player press Play, with `scripts/on_server.luau` returning true in a copy of the project.
- What players place and dig is saved with the world too (land.luau, a value for each 16 x 16 m under `saves.land_key`), whoever did it, and a player's
  own `w1`.. from before is brought over once (`moved`). Scripts have 64 MB for everything: regions nobody looks at are let go and read again. Cubes of one
  material cost nothing then; every block with a model (planks, log, glass, a door) stays in `things` at about half a KB. `t.owner` is `land.WORLD` for what was there already.
- A barracks or range has a `line` (`T.LINES`, from the weakest kind) and `army` in `B`: beds, and `b.army` is how many the players want. `T.recruit` keeps
  the town at that with the best kind it can pay for (`T.best`), and swaps weaker ones; `T.heads(t, line)` counts a line. New kinds go at the end of `ROLES`. Looks: `rig`, `tool` in `U`; soldiers and villagers are counted apart (`T.heads(t, kind)`).
- Riders (`line = "horse"`) are the rig `horse` with a seated model (`rider` in `U`) on its spine; `pace` makes them faster. Horses are the good `horses`:
  horses.luau leads a fed one after a player who has a horse of their own already (the first is theirs, pets.luau), and a stable takes it in; raiders never steal them.
- Events (events.luau) are cards with one decision: a new kind is one function in `KINDS` and its name in `ORDER`. `t.event` and `t.slow` are not saved.
  The developer menu's "An event in the town" begins the next kind.
- `T.faster(t, b)` is everything that speeds one workplace up (houses, rich ground, masters): add new effects there, both the walking town and `T.produce` use it.
  Rich ground comes from the place alone (`T.rich_spots`), nothing is saved. `b.way == 2`: masters at level 3 (saved as level 4; 5 is on the way there).
- Wonders (`wonder(...)` in town.luau) have `wonder = land` instead of `land`; their gifts are buffs kept by wonders.luau (`GIFTS`), saved as seconds left.
- Trains (trains.luau): a line belongs to the town that laid it (`t.lines`, saved as `tk1` to `tk4` and, for what does not fit, `tk1_1`..). A long way is looked at every 32 m
  first, then the best at every knot, with a jog round what stands there. Only knots near players are laid, metres of one height as one box (the world has room for 200,000 changes), what a town sends is `t.send` (`tg`). Where a train is
  comes from sums alone; rails and wagons are only put there near players. Raids leave rails alone. A thing with a body is placed by its middle (`up` in `TRAIN`).
- What a raid is mostly made of is chosen at dusk (`LEANS` in raid.luau) and told with what helps against it.
- Houses: `T.wants` is what one lacks before its next level, `T.mood` how good or bad its neighbours are (it multiplies what `T.nearby` gives a
  workplace), `T.neighbour` which line the view from above draws. Every new kind of building should ask whether houses like it.
- Roads (roads.luau) are not buildings: the top 0.125 m of the ground turns to paving, and the old top is kept to put back. A building
  on a road lifts it. Townsfolk find and walk ways by them (`quick` in walk.luau), raiders don't.
- A town comes back in steps (`t.steps`, T.build_on): a big one takes longer than one tick may. Put new restoring work in a step.
- Walls, gates and towers have `tiers` in `B` instead of a cost: `b.level` is 1 wood, 2 half stone, 3 stone, `T.tier(t)` what the age builds,
  `T.up_all` raises them all. `T.BROUGHT` goods (starstone, horses) only come from players; iron comes from them too, and from the iron mine (Town age).
- **No cost of a town is in gold** (Ricardo, 2026-12-30: gold is for trading). Iron stands in its place (special buildings, the City age, wonders), and only from the
  Town age on, so that metal a crafter finds matters first and builders supply it later.
- Raids are sieges (siege.luau: only data and sums). `S.AGES` says for each age of the town which steps come, what they bring and how many gates at
  most. Every gate lets out one squad of `SQUAD` in every step, so **the number of raiders alone sets the size of a raid** (Ricardo): change `T.raiders`,
  not the squads. **What they bring follows what the town can build** (Ricardo): no ladders in the first age, nothing that breaks walls before the third.
  A new tool is a kind in void.luau, a letter in `KIND`, a `TIPS` line, a case in `think` of raid.luau, and a line in `FALLS`, `WORTH` and the voices.
- With someone near, raid.luau plays the raid: tame gates of void.luau stand around the town (`g.gates`), thieves steal with `T.steal` or carry off a villager
  (`T.seize`, `T.free`, `T.gone`; `u.held` is who holds them) and go home through a gate, which gives all of it back when broken. Who falls rises for them from the second age on
  (`T.fallen`, `void.fall`). Otherwise `T.raid_unseen` works it out, also in `T.while_away`.
  Keep the floors (`SAFE`, 3 villagers, `LEAVE`, no building falls unseen): **no town is ever gone because nobody played** (Ricardo).
- Nobody climbs by walking: `cross` moves a raider over a ladder by hand. Only who is really shut out (`how == "stuck"`, not `w.busy`) looks for one.
- The alarm (end of raid.luau) runs while `t.raid.group` is there: the bar at the top (`t_raidh`, `t_raid`, `t_raidn`; it stands where a foe's
  name does, so show that only through `combat.show_foe`), horn, bell, fight music (`raid.alarm(p)`) and the red light over the hall.
  Meanwhile every soldier defends the whole town (`T.defends`, `intruder`, `patrol` in town.luau), however far from where they stood, except those who
  follow a player or were told something since it began: what a player tells them goes through `T.order(t, u, job, true)`.
- Each land has a treat (`TREATS`, `LANDS`) and one building with `land` in `B`. A treat does its work while
  the town has 1 or more: read it with `treat(t, res, what, or_else)`.
- With nobody within `AWAKE` metres a town is asleep: nobody thinks or walks, `doze` runs `T.produce` each minute.
- Towns come back one a tick (`T.enter_next`), and before `land.restore`.
- The engine's limit is 3840 materials; 2240 are used since `project_clean {"share": true}` (it needs `keep` for names scripts
  put together: `carry_*`, `wp_*`). Run it again before a release that brings many models. New models: `style painted round=0 shade=0 light=0
  edges=0 grain=0 patina=0 warm=0` takes 1 to 6 instead of 30. Check `grep -c '^\[\[material' materials.toml`.
- The town does not shape the land; that is the crafter's.

## Friends and helpers

- `scripts/friends.luau` is the page "Play with friends". The game number is the host's
  address in digits; no password means the fixed key `loamhold`. Changing either breaks
  joining between versions.
- Summoned helpers (`scripts/companion.luau`) fight every kind in `combat.FOES`: add a new
  kind of foe there and nowhere else. They walk with `walk.luau`; the engine's walkers do not
  find a way over a step of a whole block.

## Animals: the rules

- One kind for each land (`pets.KINDS` in pets.luau), and a player has one of each: horse (plains, fastest), camel (desert, carries two,
  sand never slows it), llama (mountains, 27 slots), wolf (tundra, fights or guards), wildcat (forest, `cat` in the code), salamander (volcano).
  A new kind: an entry in `KINDS` and `ORDER`, its rig, its place in `HERDS` and its food in `FODDER`, its drops, `VOICES` and `CRIES` (main.luau).
- `HERDS` is what lives wild in each land. Every land keeps something to eat.
- Nothing harms a player's own animals: they have no health. Saved as one text, `pets` (`horse=follow;wolf=stay:x,y,z`), and `llama` (as a chest).
  `rest` means it is not in the world. A save with only the old `wolf` gets its wolf.
- Whoever walks behind its owner or stands guard is companion.luau; pets.luau has whose they are, riding and the hunts. While
  the prop `busy` is set, companion.luau leaves it alone.
- Riding: the mount has a fixed body and is moved each tick by our own code (`ride_on`), the riders sit with `game.sit`. The engine
  gives no body to anything it has ever walked itself (`walk_to`, `follow`), so big animals only walk by walk.luau.
  `game.move` on a rider does nothing: call `pets.off(p)` first (`suits.let_go` does). `moves.sat` keeps the legs round its back.
- What a player clicks passes their own and others' animals (`past`), except for E.
- The cat's hunts: each entry of `pets.FINDS` gives the nearest hidden thing, the first that has one wins. Dungeon doors come from
  `require("dungeon").entrances()`, a list of `{ pos, name, big }`; until there is such a script that entry finds nothing.
- The developer menu (Creatures) has all wild ones, "My ..." for one's own, and "Cat: seek".

## The void: the rules

- Nothing hostile appears by itself. What comes at night walks out of a gate (`scripts/void.luau`), and what lives
  in caves comes out of an old rift. Dead cities, bosses, ruin guards and the trial bell are as they were.
- A rift: found by who goes 8 m or more below ground (`host.cave_spot`, out of sight if it can), then it stays in
  `void.rifts` until broken. It lets out a void thief, gloomling, rattler or puffcap every 9 to 14 s, two at a
  time and one more for each friend, while someone is within 30 m. Broken, it takes them along, gives back what it
  took, and its cave (40 m round, 20 m up and down) is safe for good: the save key `rifts`.
- A gate: 20 s of warning (`void_rip`, a sound heard 110 m off, the line at the top says which way), then the gate
  with thieves and fighters. It shuts when all are beaten, when it is broken (what went through is thrown back), when
  it has taken its `quota` (the next within 150 m is bigger, up to 3 times), or at dawn. Peaceful worlds have none.
- One gate in the first night, two in later ones, 17 to 28 m from whoever is outside; never near a lantern, in a dead
  city or on a building. There is no bed while one is within 45 m.
- Thieves take what lies about, animals, ripe wheat, or up to 8 of what a player has most of; never a tool or armour.
  What they hold falls when they do. A new thing to steal is one more `offer` in `choose` and a case in `grab`.
- `void.open{ tame = true }` is a gate for someone else's creatures: it stays until `void.shut`; `void.body` makes a
  creature without a will of its own (the shooter and the breaker have none here: raid.luau leads them), and
  `void.shoot(id, who or place, damage)` lets a shooter draw and let go.
  `void.fall(e, gate, wait, o, risen)` lays down someone of a town who fell: with the gate still open after `wait`
  seconds they get up as `void_fallen` in the body they had (`shade_villager`, `shade_archer`, `shade_warrior`).
- Whoever walks by `stride.luau` or `walk.luau` is a table whose keys `k`, `way`, `to`, `at`, `near`, `speed`, `most`,
  `short`, `again` and `asked` belong to walk.luau.
- The colours are shared with the after-images; the whole of it uses no material of its own. Kinds in
  `combat.FIXED` (nest, gate) are never thrown or pulled.

## The dead and lit walls: the rules

`horde.luau` has the forces of the dead, `town.luau` ("what lit walls enclose") the light.

- **Only walls keep them out**: no torches or lanterns that do it (Ricardo: else you plant them all over the land). `T.look_light` floods from outside;
  what stays dry inside done walls, gates, buildings and water is lit. `T.lit(x, z)` is what everything asks. Set `t.relight = game.time()`
  when something that may close or open a ring changes. Walls worn below `T.overrun` count as a gap (looked at every second).
- Every step of the dead asks `w.shun` (walk.luau) so no way leads through lit land; whoever is caught in it leaves or crumbles (`burning`).
  `walk.luau` keeps its own values in the same table (`k, way, to, at, near, speed...`): give yours other names.
- **They are never gone for good**: `H.threat(land)` has a floor, and camps come back. **No town is ever lost**: `T.gnaw` stops at 20%, `T.dead_unseen`
  takes no goods, leaves three villagers and does nothing to a town in a closed ring.
- The threat (5 to 100, one for each `game.biome`) rises every dawn (`H.day`) unless enough fell there, and falls for a cleared camp. It says how big camps get
  (`most_size`: 1-2 a camp, 3-4 an outpost, 5 a stronghold) and how many there are around a place (`allowed`). `H.here(pos)` is what the screen shows.
- A stronghold raids on some nights, settled at dawn (`c.raids`). Never the void and the dead in one night: raid.luau asks `horde.raiding(t)`, `H.nightfall` looks at `t.raid`.
- The void only wants towns worth it (`T.envied`: 1000 goods, or the Town age) and small ones not every night (`T.tempts`): too big and the void comes,
  too small and the dead take the land.
- How a land's dead look: `H.LOOK[biome]` (rigs) and `H.STYLE[biome]` (home, mark, wall, high, hall), made by `sources/horde/build.py`.
- To try it: developer menu, World: "Lit walls round the town", "Camp of the dead" (again: it grows), "Threat of this land +20", "The dead come tonight".
- At most 16 lights show at once: only the lamps nearest to players light the ground, after dark.

## How dangerous it is: the rules

`danger.luau` has all the numbers (`D.LEVELS`: calm, uneasy, dangerous, deadly); `horde.luau` sets the hooks. Ricardo: monsters guard everything that has a chest;
at the highest level groups overlap, so pulling one brings the next, and you prepare for it or bring your town's army.

- **Every place with a chest is kept**: a kind in `places.luau` with a `chest` needs a `band` (how many when calm, more by level: `guards`). What another script
  builds gets `places.post(name, pos, n, people)`. Beaten, they are gone until the next day. Not kept: the buried chests of the explorer.
- **Packs** (`horde.luau`: `pack_at`, `wake`, `roam`) go about in the open by day, too: one may stand in each piece of 46 m, drawn anew every day, not saved.
- **They call each other** (`danger.call`): whoever sees somebody wakes the packs and bands within `call` metres. Never a chain without end: called ones only call once they see for themselves.
- **A foe's health** goes through `danger.body(hp, health)` (or times `danger.TOUGH`), never the bare number. Soldiers and towers strike with `danger.smite`,
  which makes up for it by the prop `tough`: all of it in calm land, half in deadly land. Raids and sieges on towns keep the numbers of level 1.
- Anybody who picks prey asks `combat.taunted`, `combat.hidden` and `danger.troops()` (soldiers more than 60 m from their town). Soldiers who follow or attack
  go on thinking while their town is asleep (`followers` in town.luau).
- Whoever comes back to a world stands unseen (`H.arrived`, a buff with `dark`) until they take a few steps or strike, 60 s at most.
- Peaceful worlds have no packs, no camps and no guards. To measure: how many are within 80 m on a walk (about 50 in deadly land, 1 before 0.42).

## The story: pages

- `scripts/tales.luau` holds ten pages of an old diary; `assets/ui/pages.glass` shows them (Esc, then Pages). Each
  ruin's chest and each freed dead city gives the next one, whichever comes first, so the story is told in order. The
  tenth lies under the Loam Heart. Save keys: `pages` (how many) and `page_last`.
- What it tells: the void is where the dead of this land go. They think they still live, and nothing grows there, so
  they come for ours. The Loam Heart is Ivo, the first who died here. Keep new texts true to that.

## Dying: the after-image

- What is equipped (the tool, armour) never drops, nor a pick, sword or the like chosen on the bar. Who falls in the wild with things in the bag leaves an after-image
  (`scripts/shade.luau`): their own body in the colours of the void, holding what was in the bag. It is weak (always the
  same life and blow), stays within 24 m of where it rose, and beaten it gives the things back.
- One at a time (the owner's rule, as in Dark Souls): falling again before that loses the first one and all it held, also with an
  empty bag. Lairs and dead cities drop nothing and lose nothing.
- A satchel takes its place in water, in a peaceful world, and when someone else beats it far from its owner.
  In a lair or a dead city things stay with the player.
- It is saved as `satchel` (the things), `satchel_at` and `satchel_look` (what its player wore: only for its looks).
- Players wake at the nearest finished town, or at their bed when it is in it; with no town, at home (`wake_up`).
- An after-image has the rig `shade_wayfarer`, whose clips are its own, dressed by `people.body(..., true)` as its player was: hair and
  clothes in seven shared colours (`v0` to `v3`, `bone`, `rift`, `stare`), the look of everything from the void.

## The map: the rules

- `scripts/map.luau`, screen `assets/ui/map.glass`. Known land is squares of 16 m, one character each (kind of land and height,
  looked at once: `game.ground` costs about 0.2 ms), 16 x 16 in one saved text: `mp1`.. for a player, `hm<slot>_1`.. for a house map.
  The land is painted on the canvas `land`, only the cells that changed; `glass_preview` can't show it, `play_view` with screens does.
- A player's map is theirs alone. Only the button on a house map shares it, and nothing is copied back to anyone's own map.
- What stands in the world shows only on squares that are known (`places` in main.luau's `map.setup`): add new kinds of places there.
  The after-image always shows.
- A house map belongs to who put it up and is in their save. What friends add while the owner is away waits in `kept`.
  Taken down, it keeps what is on it for the next one.
- The screen shows 200 things of a list, so land is drawn as boxes of one colour in 8 lists, with fewer heights when there are too many.
- How far a player draws is `sight` (the field map and the talent Far sight); a survey draws a strip (`M.survey`), some squares a tick.
- "Map table" is the table in a town center; this one is always called "house map".

## The new classes (shaman, wizard, assassin)

The owner designs them one at a time and the old class weapons stay until their class is
replaced. Build nothing for a class before its design is settled.

- `classes.luau`: `new = true` and `tiers` (item, label, strength, points of the crafter's tree). `scripts/shaman.luau`
  has all of the shaman: `SKILLS[skill][element]`, the clicks, the glow; `scripts/wizard.luau` the same for the wizard.
  What they share is `scripts/school.luau`: which version each skill is in, the page (`assets/ui/shaman.glass`), shots,
  the glow. A new class registers itself there (`school.CLASS.<id>`). Pictures and models of the wizard: `sources/wizard/build.py`.
- No luck in fights. Critical blows go through `combat.crit(p)`: one roll for each action, whatever it hits. At 10% the
  chance is 1 in 10, then 1 in 9, and so on, until one comes. What goes on by itself (rain, totems, burns) never rolls.
- Strength is for clicks only and Intelligence never makes a swing stronger, only magic added to it. Spirit shortens
  skills. They are in `trees.luau` (`stats`); `combat.of(p).stats` overrides them for a test.
- What is called stays where it was called. Totems have the kind `totem`: shots and aim pass through them.
- What drags or pushes a foe again and again uses `combat.drag`, or `combat.sweep` before the push: else it walks on against
  it. Ask `combat.heavy(id)` first: bosses are never moved or held. In a buff, `untouched` stops all damage and `light`
  lets somebody out of breath jump as high as the buff's `lift` says.
- Who becomes something is ONE thing: give the buff a `form`, a model drawn in place of the body and all it wears
  (`people.form`; it needs the parts of `player`, or `pe_none` for no body, with an effect in its place). In Flare never use `figure of=flame`
  or `of=glow` for that, nor `within=body` with big shapes: they draw one on every limb. `view` in the buff shows it to the player from outside.
- Foes' shots: put the id in `combat.hostile`, or the totem of air can't pull it in. Foes that choose whom to hit ask
  `combat.taunted(id)` first (it returns a player's id).
- First person with a new class's weapon is the real body (`scripts/own.luau`), shown by the engine (`body` of
  `game.set_camera`; `own.BODY` says where it stands to the camera). Effects hang on `hand_r` as in third person. Its upper body plays the clips
  `own_*` (`assets/motions/player`), and others see those too; a new body clip needs one in `own.CLIPS`. They start with
  `fade = 0`: a fade lets the leaning walk below show through, and the head or mace fills the view for a frame. No clip may lean
  the back forward, or the head comes into view. After a change: `motion_write` on `player`, `suit_cinderwing` and
  `suit_anvilgale`, then `tools/own-clips.py --clean`. Check it with pictures: standing, running, looking up and down.
- Not so in the Morel suit, an animal shape and water: there the engine's hand holds the mace, which is no part of the body,
  and `M.EYES` in `shaman.luau` says where its head is.
- The fifth skills of both carried weapons share one cooldown.
- The assassin (`scripts/assassin.luau`, pictures and models in `sources/assassin/build.py`): each skill has versions of its own, so
  `KINDS` is a list per skill. A skill gets a context `c`: `c.who` is the body that does it (the player or a shade), `c.k` the share of the
  damage, `c.roll` the one critical roll. Hurt only through `hit` (counts for marks) or `wound` (goes on by itself), and always start
  from `c.pos`, never from the player: twins and the shadows of the Surge do the same skill from where they stand (`perform`), and throws
  go through `throw` so that Storms can repeat them.
- Shades (shadow, twin, decoy) have the kind `ally`. A decoy calls foes with `combat.taunt`; a new kind of foe that asks
  `combat.taunted` first is fooled by it too.
- `combat.dim(id, key, share, seconds)`: a share of a foe's blows comes to nothing, with no luck in it. `flat` in a buff adds to each hit,
  `dark` hides from foes only.
- `game.move` does not turn a player's view. `title.turn(p, yaw)` does.

## The fighting simulator

- `scripts/arena.luau`: a ring opened from the main menu (`title_sim.glass`) to try classes in. To the rest of the game it
  is a world with `arena = true`; ask `arena.on()`. Nothing done there is saved (`saves.practise`), dug or won for good.
- Every class of `classes.LIST` is on the menu and on a stand by itself, those with `new = true` first. For an ally to
  play it, add a line to `PLAYS` under a role: skills that need no player to steer them.
- Players have a role (`arena.role`, kept per class as `me_role_<class>`; `MADE_FOR` is what a class starts with). `gather`
  brings a tank and a healer unless a player plays that, and damage for the rest. The tank taunts (`combat.taunt`), but
  never takes a foe from a player who taunted it.
- Allies have the kind `ally` and are in `combat.allies()`; `combat.friends` returns them and the hurt dummies too, so a
  heal for friends must go over `combat.friends`, never `kit.players`.
- The bosses are the real ones (`bosses.spar`), without trophies. `kit.players()` is a list all scripts share: clone it
  before adding to it.

## The land: the rules

- `worlds/main/world.toml` makes the land: ten kinds, each at its place in the climate (`climate`), so what lies between two in the climate lies between
  them in the world: woods before the forest, foothills before the mountains, sea between plains, desert and volcano. `biome_size_m` 15000 makes a land
  7 to 8 km across. Any change there moves the ground: `M.FIRST` in lands.luau (made with `M.around`) and the play tests' heights follow.
- Which land is it: `lands.of(x, z)`, one of the six, never `game.biome` (which also says woods, steppe, foothills and sea). `lands.exact` tells woods from forest.
- The plains are two entries, "plains" and "steppe": change both alike. The first look at a far place (`lands.of`, `game.ground`) can take 1 to 20 ms: `rest()` between them.
- Is it dry: `lands.wet(x, z, y)`, never only `y < 1`. `game.ground` is the bed, and rivers and lakes lie above the height of the sea.
- Natural caves never open in the ground one walks on (Ricardo, 2026-12-31: people fell into holes hidden by wheat): `min_depth_m` of
  `params.land.caves` stays 6 or more. They open only in cliffs; the ways down are the deep's own doors. Anything new that digs a hole
  needs a rim or a landmark, and nothing growing close to it.
- Ore depths in world.toml (`below_m`) are heights above the sea, not depths: the mountains reach 130 m.
- Worlds begin up to 70 km out. A key for a place is `(x + 524288) * 1048576 + z + 524288`, never a smaller one.
- Lairs and cities are kilometres apart (`SITES`); `lands.way` says where one lies, `signs.luau` tells it on the way into a land.
- One call runs at most 50 ms, and sorting thousands of things alone takes that: work through long lists with `rest()`.

## People and clothes: the rules

- `scripts/people.luau` puts a person together from pieces made by `sources/people/build.py`; the creator is the page "hero" of
  `scripts/title.luau` (`title_hero.glass`). Ricardo's decisions (2026-12-30): hair, face as a whole, body, male or female and skin are
  chosen there; clothes are not, everybody starts as a traveler, and the clothes of a land are made from its material and have a slot.
- It is only for looks: nobody plays better or worse for a body or for clothes.
- Everyone has the rig `player`; `people.body` draws another body over it, and gear.show carries head, hair, locks and beard on parts of
  that rig (`people.head`). After a suit or a spell changed the rig, `people.own_body(p)` brings theirs back; never `game.rig(p, "player")` alone.
- A look is a short text ("1.2.3.1.4.2.0", the rows of `people.ROWS` in order), kept with the person (`me_hero`) and with each world. A new
  choice goes at the end of a row and needs its colour or name there, its piece in build.py and, for skin and hair colour, a dot in `title_hero.glass`.
- All pieces share one palette (`pe_palette_*`). A new colour is one more material, so take one that is there. More than eight pieces in one
  model come out in coarser voxels.
- New clothes: a function in build.py (for men and women, three builds each, and `void`), a line in `BARE` there and in people.luau, an icon,
  an item `o_<name>` with `outfit`, a recipe in the table `OF_LAND` is made from in `scripts/items.luau`, a line in the kit in dev.luau.
- Under a breastplate, leggings or boots that show, `people.body` draws slim plain clothes (`pe_under`) instead of the outfit, or wide clothes
  would poke through. Armour is made for that body: new pieces need not mind outfits. Beards and braids in front lie on the plate (`FORWARD`).
- Slot `people.SLOT` is saved as `outfit`. Which pieces of armour are hidden (`s.hide`, right click in the bag) is saved as `hide`; a hidden piece
  protects all the same, everybody sees it hidden, and a helmet that shows hides the hair but not what hangs down.

## Worlds and the menus

- The engine has one map. A "world" is a far-off part of it that `scripts/lands.luau`
  finds, with its own save in `scripts/saves.luau`; `scripts/worlds.luau` opens and
  shuts them. Read and write saved values through `saves.data` / `saves.set_data`,
  never `game.data`, or worlds will share them.
- What builds things in the land has `place` / `clear`, called by `build_world`
  and `clear_world` in `main.luau`.
- New clips in `assets/rigs/player.toml` go in `person_dark` too, and in `person_bolt`, which is the same file with `wayfarer_bolt` for `wayfarer_dark`.
- `scripts/title.luau` and `assets/ui/title*.glass`, `pause.glass`: the menus.
  `scripts/dev.luau`: the developer menu (F3).
- A play test starts on the main menu: wait 30 ticks, each bot clicks `t_play`,
  wait 56 ticks.
- `scripts/foes.luau`: how foes strike. A blow is wound up (`foes.blow`, `foes.draw`) and
  only hurts when it lands. The kit's own touch damage is off (`reach = 0`, `attack = "none"`),
  except for the puffcap.
- `scripts/feel.luau`: all feedback to one player: being hit, hitting, digging, drops.
  `scripts/guide.luau`: the three quests and the line at the top left (screen value `goal`).
  Town and oath steps are kept in one saved value (`saves.add_step`).
- Villagers' work: table `WORK` in `scripts/town.luau` (clip, tool `tl_*`, when it lands).
  Clips from `assets/motions/<rig>/*.kata`; loads on the back are `ld_*`.
- Fighting breaks no buildings (Ricardo, 2026-12-30): never call `city.hit` from a weapon, a skill or a suit's slam. Kegs, the maul,
  breach charges, a giant Morel's walk and the dead still do. More items that break walls may come later.
- The volcano (`scripts/volcano.luau`: lava, pagodas, lions, the Monkey King) is the land of tight ground
  (Ricardo, 2026-12-30): lava a step down that you fall into, thin paths, fire left on the floor
  (`scripts/flames.luau`), foes that push you off. Its models come from `sources/volcano/build.py`.
- Each land gives one thing you mine, one you farm and one you take (Ricardo, 2026-12-30). The volcano: sulfur, tea,
  fire-washed cloth from shrines (`SHRINE` in `scripts/volcano.luau`). Several things of one land: a list in `OWN` in `scripts/nodes.luau`.
- A new crop is a line in `CROPS` in `scripts/items.luau` with its four blocks; `stays` for a bush that grows again when picked.
- `kinds` in `scripts/city.luau`: a city with dead of its own, `{ kind, share }` from `KINDS` in `zombies.luau`.
- Adding a kind of land shifts the ground a little everywhere, so play tests with fixed places need new ones.
