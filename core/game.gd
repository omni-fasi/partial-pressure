extends Node
## Autoload "Game": session state, references to the big live objects, saving and loading.
const SAVE_DIR := "user://saves/"
const VERSION := 1
enum State { MENU, PLAYING, PAUSED, DEAD }

var state := State.MENU
var player: Node3D                ## Player, see docs/CONTRACT.md
var ui: Node                      ## UIRoot
var world: Node3D                 ## scene root while playing
var env: Node                     ## underwater environment controller
var seed_ := 1337
var difficulty := "standard"      ## relaxed | standard | hard
var creative := false             ## free building, no needs
var flags := {}                   ## small persistent facts (objectives, story)
var known := {}                   ## blueprint id -> {"from": where it was found, "t": Sim.time}. See knows() / learn().
var pending_load := {}            ## save data the game scene must apply after building the world

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputActions.register()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func day() -> int: return int(Sim.time / Defs.DAY_LENGTH) + 1
## 0..1 through the day; 0.25 = sunrise, 0.5 = noon.
func day_phase() -> float: return fposmod(Sim.time / Defs.DAY_LENGTH + 0.33, 1.0)
func sun() -> float: return clampf(sin((day_phase() - 0.25) * TAU) * 1.4 + 0.1, 0.02, 1.0)
func need_scale() -> float: return {"relaxed": 0.55, "standard": 1.0, "hard": 1.4}.get(difficulty, 1.0)

# ---- blueprints -----------------------------------------------------------------------------------------------------
## Can the player make or build `id` (an item, device, panel or recipe id)? Things marked `"blueprint": "<bp id>"` in their data
## stay locked until that blueprint is learned (several things may share one blueprint). Creative mode knows everything.
func knows(id: String) -> bool:
	if creative: return true
	var bp := Registry.blueprint_of(id)
	return bp == "" or known.has(bp)
## Learn a blueprint (found on a data tape, in a wreck, by research). Returns false if it was already known.
func learn(bp: String, from := "") -> bool:
	if bp == "" or known.has(bp): return false
	known[bp] = {"from": from, "t": Sim.time}
	Events.learned.emit(bp, from)
	return true

func save_path(slot: String) -> String: return SAVE_DIR + slot + ".ppsave"
func save_game(slot := "quick") -> bool:
	if state != State.PLAYING and state != State.PAUSED: return false
	var d := {"version": VERSION, "seed": seed_, "difficulty": difficulty, "creative": creative, "flags": flags.duplicate(true), "known": known.duplicate(true), "sim": Sim.to_data(),
		"meta": {"day": day(), "when": Time.get_datetime_string_from_system(false, true), "depth": -int(player.global_position.y) if player else 0}}
	Events.game_saving.emit(d)
	var tmp := save_path(slot) + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null: Events.toast.emit("Could not write the save file.", "bad"); return false
	f.store_var(d); f.close()
	return DirAccess.rename_absolute(tmp, save_path(slot)) == OK
func read_save(slot: String) -> Dictionary:
	var f := FileAccess.open_compressed(save_path(slot), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null: return {}
	var d = f.get_var()
	return d if d is Dictionary and d.get("version", 0) == VERSION else {}
func list_saves() -> Array:
	var out := []
	for f in DirAccess.get_files_at(SAVE_DIR):
		if f.ends_with(".ppsave"):
			var d := read_save(f.get_basename())
			if not d.is_empty(): out.append({"slot": f.get_basename(), "meta": d.meta, "difficulty": d.difficulty})
	return out

func start_new(seed_value: int, difficulty_ := "standard", creative_ := false) -> void:
	seed_ = seed_value; difficulty = difficulty_; creative = creative_; flags = {}; known = {}; pending_load = {}
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main/game.tscn")
func start_load(slot: String) -> bool:
	var d := read_save(slot)
	if d.is_empty(): return false
	seed_ = d.seed; difficulty = d.difficulty; creative = d.creative; flags = d.flags; known = d.get("known", {}); pending_load = d
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main/game.tscn")
	return true
func to_menu() -> void:
	Sim.running = false; state = State.MENU; get_tree().paused = false
	get_tree().change_scene_to_file("res://main/main.tscn")
## A system of the running game scene by name (terrain, env, player, builder, fauna, ui...), or null.
func sys(system_name: String) -> Node:
	return world.sys.get(system_name) if world and is_instance_valid(world) and "sys" in world else null

## Runs the simulation ahead (sleeping). Awaitable; yields to keep the window alive.
func skip_time(seconds: float) -> void:
	var was := Sim.running; Sim.running = false
	var left := seconds; var t0 := Time.get_ticks_msec()
	while left > 0.0:
		Sim.step(0.25); left -= 0.25
		if Time.get_ticks_msec() - t0 > 12: await get_tree().process_frame; t0 = Time.get_ticks_msec()
	Sim.running = was
