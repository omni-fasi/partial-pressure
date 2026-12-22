# Round 3: exploration, objects, light (read all of it, then CONTRACT.md and DESIGN.md)

The player's words: "We need exploration, not just farm and build. Caves, an underwater city, more objects, more things to find.
It needs to be a real game that makes sense to the player." And: every modern reflection and shading technique that the
hardware can run: specular occlusion, micro-shadowing, horizon occlusion, SSR, hierarchical-Z / stochastic SSR,
box-projected (parallax-corrected) reflection probes, planar reflections, hardware ray-traced reflections with a hybrid SSR/RT
fallback chain, glossy reflections, proper Fresnel.

The game already works: a full survival-engineering sim, 10 story sites, KESTREL, 8500 passing checks. Do not break it.
Run `tools/test_all.sh` only at the very end if your brief says so; otherwise run your own tests and the tests of files you touched.

## 0. The owner's second message (this outranks everything below)
"It needs to be balanced, fun to play, actually entertaining. Doesn't confuse the player. Like a real game: simple, understandable,
good looking. Good mechanics, good gameplay, mainly in the water. Not just a game, it's love. Every expedition outside brings something
nice to the player."
What that means in practice, for every agent:
- **Every trip out pays.** No dive should come back empty: something to pick up, scan, read or see on the way out and on the way back
  (a shell bed, a scrap of wreckage, a new fish, a view). Named places pay big (a blueprint, a rare mineral, a story beat). Rewards come
  with a small moment: a sound, a banner, a line on the radio, never silence.
- **Simple to read.** One new idea at a time. Every screen answers "what is this, what do I do with it" in one line. If a mechanic needs
  a paragraph to explain, simplify the mechanic. Hide numbers the player does not need; show the one that matters with a trend.
- **Fair danger.** The sea is the enemy, but it always warns first and there is always a way back (bailout gas, a pocket, a line home).
  Dying should feel like the player's mistake, never the game's.
- **Balanced pace.** First hour: small wins every few minutes. Costs should feel earned, never grindy: if a recipe needs ten trips for
  one plate, it is wrong. Gas and battery margins generous early, tighter deep.
- **Feel.** Swimming, picking up, building and switching a machine on must feel good: response, sound, light, a little motion.
- **No cutscenes.** Never take control away to show something. Story happens through play: radio lines, logs, what the player sees
  with their own eyes (the town's lights coming on while they stand in the street). Just gameplay.
- **Beauty in the water.** Light shafts, particles, life, the lamp cone in the dark, lit windows from outside. The water is the star.

**The owner's verdict on Haldane's first look:** "It doesn't look abandoned at all. It looks like people live there right now. And why are
there roads? We are underwater." They are right, and it is a rule for every place: ask who built this, how they moved (they swim), and what
decades of sea did to it. No roads, lane paint, kerbs or street lamps on the seabed. Abandoned places look abandoned, also with the
power back on. A dedicated agent is rebuilding Haldane's look (world/sites/city*): other agents leave those files alone and report
city problems instead of editing them.

**Worlds are randomly generated and everything must follow the seed.** Every new game has its own seed (Game.seed_). Places, caves,
finds, loot and town damage derive from it deterministically, sit on that world's ground, and never assume seed 1337. Text never states
a fixed distance, depth or bearing: compute it. Check work on several seeds (tests/test_seeds.gd).

## 1. Why explore (the design every agent serves)
The loop gains a second half: **hear of a place -> prepare (gas, light, reel, a way home) -> go -> find something you cannot make
-> come home -> build with it -> reach the next place.** Exploring pays in five currencies, and every place must pay in at least two:
1. **Blueprints.** Some gear and machines are unknown at the start. Things marked `"blueprint": "<bp id>"` in their data are locked
   until `Game.learn(bp, where)` runs. `Game.knows(id)` answers for any item/device/panel/recipe id (creative knows everything).
   `Events.learned(bp, from)` fires once per blueprint. Found blueprints are the main reward of named places.
2. **Rare materials** that only exist in caves or the town: `calcite_spar` (optical calcite, karst caves: lenses, sonar, camera),
   `rare_earth` (lava tubes: magnets for motors, ROV thrusters, scooter mk2). Defined by the caves agent in `data/items/caves.gd`;
   other agents may already use these ids in costs.
3. **Damaged data tapes** (`data_tape`, a plain stackable item from the progression agent): common loot. The research bench at home
   decodes one into the next blueprint from a tiered pool. This makes every crate worth opening.
4. **Knowledge**: logs (the story), species and minerals scanned, places on the map. The journal counts all of it.
5. **Air, shelter and shortcuts**: air pockets you can breathe (if the gas is good), dry rooms you can claim and repair, a cave route
   that skips half the wall.

Clarity rules (this is what "makes sense to the player" means):
- Every place is announced before it is required: radio, a log, a sonar echo, a survey chart, or a visible landmark (light, buoy line, wreck mast).
- Every lock says what opens it ("Blueprint not found: scooter. Cave divers used these at the Sink."). Never a silent grey item.
- The first find of each kind teaches itself with one short line (toast or radio), never a wall of text.
- Danger reads before it kills: a pocket's air must be measurable (scanner, gas analyser readout on the HUD) before you take the helmet off.
- The way home must be findable: guide reel line, chem lights, marker buoys, the compass, sonar.

## 2. The places
**Caves** (system `caves`, `world/caves/`): three systems, each with a look, a hazard, a reward. Ids: `sink`, `tubes`, `fissure`.
- **The Sink**: a blue hole on the shelf. Rim about 35 m, shaft to about 90 m, karst galleries with flowstone, stalactites, silt
  floors (kicked silt kills visibility), a dome chamber with a stale air pocket (low O2, high CO2), calcite spar, the remains of a cave
  diver at the rim (blueprint `bp_scooter`, log), a cache in the deepest gallery (`bp_rebreather`). Visible from the shelf: a ring of
  pale sand and a fixed line running down into the dark. First real exploration target; announced in chapter 2 of the story.
- **The lava tubes**: under the vent field, 200 to 330 m. Warm water, mineral glow, bacterial mats, a pocket of vent gas (CO2 and H2,
  no oxygen: lethal without a helmet), rare_earth, `bp_thermal`.
- **The Fissure**: a crack network in the wall, 400 to 700 m, a diver-only shortcut toward the trench. Restrictions, current, the
  old survey cache with `bp_hardsuit`.

**Haldane** (the sunken town; a site in `world/sites/city/` registered as site id `city`): a mining company town built in 1971 at
the slope foot, 220 to 300 m, abandoned in 1976 after a gas blowout. KESTREL's crew used it as a parts depot. 8 to 12 buildings made
of real Structures (sim rooms with gas and water), a geothermal power house fed by a vent, a tram tube, dormitories, mess, workshop,
materials lab, admin, a dome greenhouse gone wild, a dry dock with a derelict boat. Some rooms hold trapped air, most are flooded.
Restoring the power house is the town's puzzle: lights come on building by building, door actuators work again, pumps start.
Rewards: `bp_rov`, `bp_reactor`, `bp_composite`, tapes, logs, lots of salvage, a forward base to claim.

**Points of interest** (system `pois`, `world/pois/`): 40 to 70 small deterministic finds by biome. Trawler, light aircraft, lifeboat,
lost containers, survey camp, research lander, sonar array, salvage barge, cable repeater, mooring block, cave-diver cache, buoy
anchor, a 19th-century schooner, sunken car, debris fields. Each has loot and often a log line. Placed blueprints:
`bp_detector` (survey camp), `bp_pinger` (research lander), `bp_lift_bag` (salvage barge), `bp_sonar_mast` (sonar array),
`bp_chamber` (the dive support ship). Kinds (the `kind` in pois.list()): trawler, aircraft, lifeboat, containers, survey_camp,
research_lander, sonar_array, salvage_barge, dive_ship, cable_repeater, mooring, diver_cache, schooner, car, debris.
Pois also hides **buried caches** (found with the metal detector): `Game.sys("pois").buried_near(pos, radius) -> Array[Vector3]` and
`dig(pos) -> Dictionary` (items). Heavy crates need a lift bag: any node in group `liftable` with `lift(player) -> bool`; the gear agent
makes `world/finds/heavy_crate.gd` (a crate you raise and tow home), pois and city place them when that file exists.

## 3. Blueprint table (ids are fixed: use them exactly)
| blueprint | unlocks (ids) | where | placed by |
|---|---|---|---|
| bp_scooter | scooter | diver remains at the Sink rim | caves |
| bp_rebreather | rebreather | Sink, deepest gallery cache | caves |
| bp_thermal | suit_thermal | lava tubes | caves |
| bp_hardsuit | suit_hard | Fissure survey cache | caves |
| bp_detector | detector | POI survey camp | pois |
| bp_pinger | pinger | POI research lander | pois |
| bp_lift_bag | lift_bag | POI salvage barge | pois |
| bp_sonar_mast | sonar_mast | POI sonar array | pois |
| bp_chamber | recompression_chamber | POI dive support ship | pois |
| bp_rov | rov_dock, rov | Haldane workshop | city |
| bp_reactor | reactor, fuel_pellet | Haldane power house | city |
| bp_composite | composite, hull_syn | Haldane materials lab | city |
| bp_scooter2 | scooter_mk2 | research pool (tapes) | progression |
| (others) | as the progression agent decides | research pool | progression |
A place hands out a blueprint with one call when the player takes the tape / opens the case: `Game.learn("bp_rov", "Haldane workshop")`.
The progression agent shows the banner, the journal entry and the build-menu change; nobody else needs to.

## 4. Shared interfaces (new this round)
- **Air pockets**: `sim/air_pocket.gd` (class `AirPocket extends Compartment`, world coordinates, no Structure). Make with
  `AirPocket.make(centre, radius, roof_y, lip, [o2,n2,co2,he,h2 fractions], fill, name)`, register with `Sim.add_pocket(p)`, remove with
  `Sim.remove_pocket(p)`, save `to_data()` / `from_data()` yourself. `Sim.sample()` then reports the pocket as `medium.comp` (structure null):
  dry above its waterline, wet below with `surface_y` at the waterline. Breathing uses its gas up; CO2 slowly dissolves; extra gas spills.
  `Medium.in_pocket()`. Tested in tests/test_pocket.gd.
- **Blueprints**: `Game.knows(id)`, `Game.learn(bp, from)`, `Game.known` (saved), `Registry.blueprint_of(id)`, `Registry.blueprints()`,
  `Events.learned(bp, from)`. Mark a locked thing with `"blueprint": "bp_x"` in its data entry. A recipe is locked by its output's blueprint.
- **Places on the map**: `sites`, `pois` and `caves` each offer `list() -> Array[Dictionary]` with
  `{id, name, kind, pos: Vector3, radius: float, found: bool, heard: bool}` (`heard` = location known but not visited: from a log, the
  radio, a survey chart or the sonar mast), plus `discover(id)` (sets found, emits `Events.discovered(id)`) and `hear(id)`. Unfound
  names read as "Unknown echo" / "Large metal echo". Guard: the system may be missing.
- **Caves for others**: `Game.sys("caves").chambers_near(pos: Vector3, radius: float) -> Array[Dictionary]`
  `{pos, radius, kind: "karst"|"lava"|"fissure", floor_y, roof_y}` and `inside(pos) -> bool` (is this point in a cave). Fauna and
  flora use it to place cave life; env uses `inside()` to darken ambient light.
- **Logs**: every `data/logs/*.gd` file is merged (sites.gd loads the whole folder). Same format as data/logs/logs.gd; `site` may be a
  site id, a poi id or a cave id. Show a log through `Game.sys("sites").read(id)` (marks it read, toasts, journal).
- **Story chapters** (story agent): 1 Survive (the existing lessons), 2 Look around (the Sink, scanner, journal, research bench),
  3 Deeper (trimix, titanium, vents, the boat, the lava tubes), 4 Haldane (find the town, restore its power, take its blueprints),
  5 KESTREL (the existing ending). Objectives naming a place call `hear(id)` so it shows on the map.
- **Handbook**: add articles in your own file `data/handbook/h2x_<area>.gd` (loaded automatically). Same format as h12_sea_life.gd.
- **Data**: new items/devices/recipes/panels go in your own files `data/<kind>/<area>.gd` (Registry merges the folder). Never edit
  another agent's data file. The progression agent alone adds `"blueprint"` keys to the old shared files.
- **New systems** are already wired in main/game.gd (skipped while missing): `caves` (world/caves/caves.gd, after terrain),
  `pois` (world/pois/pois.gd, after sites), `probes` (art/reflection_probes.gd, after story), `rt` (render/rt/rt_reflections.gd, after probes).
  Order: terrain caves env resources flora fauna sites pois structures subs fx player builder hazards story probes rt ui.
- **Graphics options** (saved by main/settings.gd): `quality` low/medium/high/ultra, plus `reflections` off / screen / hybrid
  (hybrid = SSR first, hardware ray tracing where SSR has no answer, probes and sky last), `rt_supported` from
  `RenderingDevice.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE)` (true on this RTX 3050; SUPPORTS_RAY_QUERY is false:
  no inline ray queries, use a ray tracing pipeline). The `rt` system offers `supported() -> bool`, `set_mode(mode: int)` (0 off, 1 on),
  `stats() -> Dictionary` (ms, rays, blas count, VRAM). Env offers `set_quality(level)` as before plus `set_reflections(mode: String)`.

## 5. Light: who does what
- **rt agent**: hardware ray-traced reflections through `RenderingDevice` (blas/tlas/raytracing pipeline) inside a `CompositorEffect`,
  hybrid with SSR. Off when unsupported, never crashes, never stalls.
- **probes/env agent**: box-projected (parallax-corrected) interior ReflectionProbes fitted to every compartment, SSR tiers, specular
  occlusion setting, SSAO/SSIL, volumetric fog quality, upscaling, the settings window's graphics page, quality presets.
- **surface agent**: material shading: specular occlusion, micro-shadowing from AO/cavity, horizon occlusion for normal maps, Fresnel
  with roughness, wet surfaces, glass, enamel clear coat. Shaders and Mats.
- **water agent**: water surfaces: moon pools and flooded rooms (planar reflection from above, Snell's window and total internal
  reflection from below), the sea surface from below, caustics.
Budget on the RTX 3050 at 1920x1080: whole frame under 16.6 ms on High with hybrid reflections in the big-base scene; RT pass under 3 ms.
Measure with `tools/gd shot` (it renders on the RTX). Look at your pictures and judge them.

## 6. Laptop rules (the owner felt lag earlier: these matter)
- One Godot at a time through `tools/gd`; it waits for its turn and runs at idle priority. Never run `godot` directly. Never loop runs.
- Keep each run under about a minute (`GD_TIMEOUT` max 170 for big scenes). 7 GB of RAM shared by everything.
- Do not touch anything outside the project. Never run git.
