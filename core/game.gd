extends Node
## Autoload "Game": session state, references to the big live objects, saving and loading.
const VERSION := 1
const BACKUP := ".bak"               ## the save before the last one, kept beside it
const MAGIC: PackedByteArray = [0x47, 0x43, 0x50, 0x46]       ## GCPF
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
var save_dir := "user://saves/"   ## tests that play with files keep theirs elsewhere
var _ours := {}                   ## automatic save slots known to hold this game, see _spare()
var pending_load := {}            ## save data the game scene must apply after building the world

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	InputActions.register()
	DirAccess.make_dir_recursive_absolute(save_dir)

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

func save_path(slot: String) -> String: return save_dir + slot + ".ppsave"
func save_game(slot := "quick") -> bool:
	if state != State.PLAYING and state != State.PAUSED: return false
	var d := {"version": VERSION, "seed": seed_, "difficulty": difficulty, "creative": creative, "flags": flags.duplicate(true), "known": known.duplicate(true), "sim": Sim.to_data(),
		"meta": {"day": day(), "when": Time.get_datetime_string_from_system(false, true), "depth": -int(player.global_position.y) if player else 0}}
	Events.game_saving.emit(d)
	_spare(slot)
	return _write_save(save_path(slot), d)

## The game's own slots are shared by all games: the last save of another game moves to a numbered slot before this one takes its place.
func _spare(slot: String) -> void:
	if _ours.has(slot) or not slot in ["quick", "exit", "auto", "auto_1", "auto_2", "auto_3"]: return
	_ours[slot] = true
	var old := read_save(slot); var me := _who({"seed": seed_, "difficulty": difficulty, "creative": creative, "flags": flags})
	if old.is_empty() or _who(old) == me: return
	for f in DirAccess.get_files_at(save_dir):
		var other := f.get_slice(".ppsave", 0)
		if not f.ends_with(".ppsave") or other == slot: continue
		var d := read_save(other)
		if not d.is_empty() and _who(d) == _who(old) and float(d.sim.time) >= float(old.sim.time): return      # that game has a later save
	var i := 1
	while FileAccess.file_exists(save_path("save_%02d" % i)): i += 1
	var from := save_path(slot) if not _read_file(save_path(slot)).is_empty() else save_path(slot) + BACKUP
	DirAccess.rename_absolute(from, save_path("save_%02d" % i))
static func _who(d: Dictionary) -> Array: return [d.seed, d.difficulty, d.creative, (d.flags as Dictionary).get("game", "")]

## Never leaves the player without a save: the new file is written beside the old one and checked, the old one becomes the backup, and
## only then does the new one take its name. Whatever goes wrong in between, the file or its backup is whole.
func _write_save(path: String, d: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f: f.store_var(d); f.close()
	if f == null or not _whole(tmp):                        # a full disk only shows once the file is closed
		DirAccess.remove_absolute(tmp)
		Events.toast.emit("Could not write the save file. The last save is still there.", "bad"); return false
	if _whole(path): DirAccess.rename_absolute(path, path + BACKUP)       # a damaged file must not push out a good backup
	return DirAccess.rename_absolute(tmp, path) == OK
## Written to the end? Godot's compressed files start and end with the same four letters.
static func _whole(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 24 or f.get_buffer(4) != MAGIC: return false
	f.seek_end(-4)
	return f.get_buffer(4) == MAGIC
static func _read_file(path: String) -> Dictionary:
	if not _whole(path): return {}
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var d: Variant = f.get_var() if f else null
	return d if d is Dictionary and d.get("version", 0) == VERSION and d.has("sim") else {}
## The save in a slot, or its backup when the file is missing or damaged, or {}.
func read_save(slot: String) -> Dictionary:
	var d := _read_file(save_path(slot))
	return d if not d.is_empty() else _read_file(save_path(slot) + BACKUP)
func list_saves() -> Array:
	var slots := {}
	for f in DirAccess.get_files_at(save_dir):
		if f.ends_with(".ppsave") or f.ends_with(".ppsave" + BACKUP): slots[f.get_slice(".ppsave", 0)] = true
	var out := []
	for slot: String in slots:
		var d := read_save(slot)
		if not d.is_empty(): out.append({"slot": slot, "meta": d.meta, "difficulty": d.difficulty})
	return out
## Deletes a save for good, its backup too.
func delete_save(slot: String) -> void:
	for ext: String in ["", BACKUP, ".tmp"]:
		if FileAccess.file_exists(save_path(slot) + ext): DirAccess.remove_absolute(save_path(slot) + ext)

func start_new(seed_value: int, difficulty_ := "standard", creative_ := false) -> void:
	seed_ = seed_value; difficulty = difficulty_; creative = creative_; known = {}; pending_load = {}
	flags = {"game": "%d" % int(Time.get_unix_time_from_system())}; _ours = {}
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main/game.tscn")
func start_load(slot: String) -> bool:
	var d := read_save(slot)
	if d.is_empty(): return false
	seed_ = d.seed; difficulty = d.difficulty; creative = d.creative; flags = d.flags; known = d.get("known", {}); pending_load = d; _ours = {}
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
	var left := seconds; var t0 := Time.get_ticks_msec(); var played := state != State.MENU
	while left > 0.0:
		Sim.step(0.25); left -= 0.25
		if Time.get_ticks_msec() - t0 > 12: await get_tree().process_frame; t0 = Time.get_ticks_msec()
		if played and state == State.MENU: return                       # the game was left while asleep
	Sim.running = was
