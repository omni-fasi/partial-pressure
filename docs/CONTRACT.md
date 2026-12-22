# Engineering contract (read all of it before writing code)

Godot 4.7.2, GDScript, Forward+. Read docs/DESIGN.md too, and docs/research/godot.md for API pitfalls (section 7 is worth your time).

## Working rules
- Many agents work in this tree at once. **Create and edit only files you own** (your brief lists them). Core files (`core/ sim/*.gd art/mats.gd
  art/mesh_kit.gd art/visuals.gd art/device_visual.gd main/game.gd data/devices data/items data/recipes data/panels tools/ tests/runner.*`) are shared:
  do not change them unless your brief says so. If you need a change there, work around it and list it under "core_requests" in your report.
- Other agents' files may be missing or briefly broken. Guard cross-system calls: `Game.sys("fauna")` may be null; use `has_method`.
- Parallel agents never run `git` (the lead commits), never delete files they did not create, never touch anything outside this project (scratch files: user://shots/<your name>/, which on Linux is ~/.local/share/godot/app_userdata/PARTIAL PRESSURE/shots).
- **Run Godot only through `tools/gd`** (it limits memory and takes turns; RAM is scarce): `check file.gd...`, `test tests/x.gd`, `shot tests/shot_x.gd`.
  `check` before every `test`. Keep each run under about a minute. A run may wait for its turn. Never start the editor, never loop runs.
- Write your own `tests/test_<area>.gd` (headless logic) and, if you make anything visible, `tests/shot_<area>.gd` (renders PNGs into scratch; open them with the
  Read tool and *look*: judge them like an art director and fix what looks wrong). Test scripts: `extends Node` (or Node3D), `var T`, `func run()`; use `T.check(ok, "what")`,
  `T.near(a, b, tol, "what")`, `await T.shot("/abs/path.png")`. `tests/test_boot.gd` runs the whole game scene with whatever systems exist.
- Typed GDScript, tabs, short comments saying why. No `:=` on Variant values (`var x: float = d["k"]`). No prints in shipped code. No placeholder or TODO left behind.
- `class_name` only for types others use. Autoload names: Events Registry Sim Game Sfx.
- Performance target: 60 fps at 1080p on an RTX 3050 Mobile, 4 GB VRAM, with a 300-panel base. No per-frame allocation in hot paths, no per-frame tree scans.
  At most about 6 shadow-casting lights near the player.
- All geometry is made in code with MeshKit + Mats, or built from CC0 textures in assets/textures. Do not download anything unless your brief says so.
- Player-facing text: plain, dry, short, sentence case. No exclamation marks.

## World
Metres, Y up, sea surface at y = 0, depth = -y. Shelf at north (-Z), trench at south (+Z). `WorldGen` (static): `height(x,z) normal biome vents() nearest_vent ore_table`.
`Ocean` (static): `pressure temperature light current`. Units: kPa, K, mol, m3, W, J. Print with `Fmt`.
`Sim.sample(world_pos) -> Medium {wet, pressure, temp, structure, comp, surface_y, partial(gas)}` answers "what is here".
Time: `Sim.time`, `Game.day() day_phase() sun()`. One day is 24 minutes.

## Simulation (read sim/structure.gd, device.gd, net.gd, compartment.gd, gas_mix.gd, panel.gd)
- `Sim.structures`; `Sim.base` is the world-aligned seabed grid; each submarine is another Structure with `kind == "sub"` and a moving `xform`.
- Cell size 2.5 m. Panels sit on faces, key `Vector4i(x,y,z,axis)`. Sealed cells become a `Compartment` (starts full of sea water).
- `structure.set_panel / remove_panel / set_open / repair_panel / damage_panel / add_device / remove_device / add_line / remove_line`, and signals
  `panel_changed(key) compartments_changed device_added device_removed line_added line_removed nets_changed`. Views only listen, never own state.
- A Device is a RefCounted in `sim/devices/<script>.gd` extending `Device`. Everything a player can see or change goes through `readouts()` and `controls()`;
  the device window and the logic controller are generated from those. Set `status` to a short reason whenever it does not work ("No power", "Room is flooded"). Set `active`.
  Waste heat: `add_waste_heat(watts*dt)`. Devices in the open sea have `room() == null`. Persistent values live in `settings` / `state`.
- `on_use(player, action) -> bool`: handle a direct use (crank, bed, tap); for "interact", returning false opens the window; for "alt_interact" false does nothing.
- Networks: `net(i)` / `net_named("O2")` give a `Net` (gas: `mix volume pressure()`; water: `water volume water_space()`; power: `supply demand satisfaction stored`).
- `Sim.stepped(dt)` fires after each 0.1 s step.

## Scene (main/game.gd creates these in order; `Game.sys(name)` returns them)
| name | file | must offer |
|---|---|---|
| terrain | world/terrain.gd | mesh + collision around the player (layer L_TERRAIN) |
| env | world/sea_env.gd | WorldEnvironment, sun, water look, `set_effects(Dictionary)` (0..1 keys: narcosis hypoxia co2 cns tremor cold pain blackout), `flash(color, strength)`, `set_quality(level)`, `effect_strength` (0..1), `set_storm(0..1)`, `set_murk(0..1)`, `surface_height(pos)`, `visibility()`, `daylight(pos)`, `feed(ShaderMaterial)`, `haze_fade(BaseMaterial3D)` (call once per transparent material) |
| resources | world/resource_field.gd | ore nodes (L_RESOURCE) with `mine(work: float) -> Dictionary` (items yielded by this call, often {}), `scan_info()`; `nearest(pos, radius, item := "")` |
| flora | world/flora.gd | plants; harvestable ones on L_RESOURCE with `mine` too (kelp_fiber) |
| fauna | world/fauna.gd | creatures (L_CREATURE) with `hit(damage, from: Node)`, `creature_id`, `scan_info()`; `nearby(pos, radius) -> Array` |
| sites | world/sites.gd | wrecks, landmarks, loot; `list() -> Array[{id, name, pos, found}]` |
| structures | build/structure_manager.gd | one `StructureView` per Structure; sets `structure.body` to it. For subs the view follows `structure.xform` |
| subs | vehicles/sub_manager.gd | moves sub structures, docking; `list() -> Array` of SubBody |
| fx | art/fx.gd | listens to Events and leaks: bubbles, sparks, spray, implosion, blast. `burst(id, pos, dir, scale)` |
| player | player/player.gd | see below |
| builder | build/builder.gd | `select(kind, id, tier := 0)` kind = panel, device, line, remove; `cancel()`; `active: bool`; `hint: Dictionary {title, valid, reason, cost, lines}` for the HUD |
| hazards | world/hazards.gd | storms, quakes, tide, events |
| story | main/story.gd | objectives, radio; `current: Dictionary {id, title, text, progress, goal}` |
| ui | ui/ui_root.gd | `open(window_id, args := {})`, `close_all()`, `is_open() -> bool`, `open_device(device)`, `toast(text, kind)` |
`start(is_new: bool)` is called on each after all exist. Save and load through `Events.game_saving(data)` / `game_loading(data)`: add/read your own key.

### Player (`class_name Player extends CharacterBody3D`, layer L_PLAYER)
`camera: Camera3D`, `medium: Medium` (fresh each physics tick), `physio: Physiology`, `suit: Suit`, `inventory: Inventory` (32 slots, 0-7 = hotbar), `held_slot: int`,
`held() -> Dictionary`, `swimming: bool`, `aboard: Structure` (the sub the player is inside, else null; the player is then a child of `structure.body`),
`controlling: Object` (a helm target; receives `control(input: Dictionary, dt)` with `move: Vector3 (-1..1, x right, y up, z back), look: Vector2, boost, primary, secondary: bool`),
`begin_control(target, seat: Transform3D)`, `end_control()`, `give(id, n) -> int left over (dropped)`, `hurt(amount, cause)`, `heal(amount)`, `teleport(world_pos)`, `noise: float` (how loud, for creatures).
Input is ignored while `Game.ui.is_open()`.

### Looking at things
The player raycasts L_DEVICE|L_STRUCTURE|L_ITEM|L_RESOURCE|L_CREATURE. It walks up from the collider to the first node with
`interact_info(player) -> Dictionary {title, lines: Array[String], actions: [{action: "interact"|"alt_interact", text}], hold: float (seconds, optional)}` and
`interact(player, action: String)`. Keys come from `InputActions.key_name(action)`.

### Suit and body (sim/physiology.gd, player/suit.gd)
`Suit`: `helmet: bool`, `gear: Dictionary` of slots `tank tank2 breather body feet` (each {} or an item slot {id,count,meta}), `active_tank: String`. A gas bottle is an item slot whose
`meta = {"mix": GasMix.to_data()}`; pressure = mix in `litres/1000` m3. Slots are references: a bottle station may fill `slot.meta` in place.
`Suit.breath(medium) -> Dictionary {source: "room"|"tank"|"none", o2, n2, co2, he, h2 (kPa inspired), pressure}`; `Suit.consume(dt, litres_per_min, medium)`; `gas_minutes(medium) -> float`.
`Physiology`: `step(dt, breath, medium, exertion 0..1, insulation)`, fields `health food water core_temp o2_sat co2_load narcosis cns lung bends fatigue` (0..1 or as documented),
`tissues`, `ceiling_kpa()`, `effects() -> Dictionary` (keys of env.set_effects), `speed_factor()`, `metabolism() -> {o2, co2, heat}` mol/s and W, `warnings() -> Array[{id, text, level, eta}]`.

### Devices other agents call by name
`crafter.gd`: `recipes() -> Array[String]`, `start(recipe_id, from: Inventory, n := 1) -> bool` (pays at once), `queue: Array`, `progress: float`, `inventory()` = output.
`bottle_filler.gd`: `attach(slot: Dictionary)`, `detach()`, `bottle: Dictionary`, `target_kpa`. `battery.gd`: `state.charge` (J). `logic.gd`: `state.rules`, `state.source`, `compile() -> String` (error or ""), `data_devices() -> Array`.

### Sound ids: `Sfx.play(id, world_pos)`, `Sfx.attach_loop(id, node)`; missing ids are silent
UI: ui_click ui_open ui_close ui_error ui_good. Player: breath_in breath_out breath_fast heartbeat swim splash step_metal step_sand hurt gasp helmet_on helmet_off. Tools: cutter_loop weld_loop scan build remove
pickup craft_done flare spear. Structure: door hatch creak_1 creak_2 creak_3 creak_big breach rupture water_rush drip valve relay. Loops: hum_power hum_pump hum_fan hum_turbine hum_reactor electrolysis smelter_loop
bubbles thruster ambience_shallow ambience_deep ambience_trench ambience_room. Alerts: alarm_caution alarm_danger sonar_ping radio_open. World: whale far_boom creature_click creature_roar explosion quake storm.

## UI
`UITheme` (palette, fonts, `label()`, `box()`), `UIWindow` base. A window is `ui/windows/<id>.gd` extending UIWindow with `open(args)`.
Layout base 1920x1080, stretch canvas_items. Text at least 15 px. Everything usable with mouse and keyboard; Esc closes the top window.
