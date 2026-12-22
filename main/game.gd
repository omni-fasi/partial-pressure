extends Node3D
## The playing scene. Creates every system in order; a missing file is skipped so the game always runs.
## Each system is a Node with an optional `start(is_new: bool)` called once all of them exist.
const SYSTEMS := [
	["terrain", "res://world/terrain.gd"], ["caves", "res://world/caves/caves.gd"], ["env", "res://world/sea_env.gd"],
	["resources", "res://world/resource_field.gd"], ["flora", "res://world/flora.gd"], ["fauna", "res://world/fauna.gd"],
	["sites", "res://world/sites.gd"], ["pois", "res://world/pois/pois.gd"], ["encounters", "res://world/encounters/encounters.gd"],
	["structures", "res://build/structure_manager.gd"], ["subs", "res://vehicles/sub_manager.gd"], ["fx", "res://art/fx.gd"],
	["player", "res://player/player.gd"], ["builder", "res://build/builder.gd"], ["hazards", "res://world/hazards.gd"],
	["story", "res://main/story.gd"], ["probes", "res://art/reflection_probes.gd"], ["rt", "res://render/rt/rt_reflections.gd"],
	["ui", "res://ui/ui_root.gd"],
]
var sys := {}
func _ready() -> void:
	Game.world = self; Sim.running = false
	WorldGen.setup(Game.seed_)
	var is_new := Game.pending_load.is_empty()
	Sim.reset(Vector3(0, WorldGen.height(0, 0) + 1.0, 0))
	for e in SYSTEMS:
		if not ResourceLoader.exists(e[1]): continue
		var s = load(e[1])
		if s == null or not s.can_instantiate(): push_error("system failed to load: " + e[1]); continue
		var n: Node = s.new(); n.name = String(e[0]).capitalize(); sys[e[0]] = n
		match e[0]:
			"player": Game.player = n
			"ui": Game.ui = n
			"env": Game.env = n
		add_child(n)
	if not is_new: Sim.from_data(Game.pending_load.sim)
	elif ResourceLoader.exists("res://main/starter_base.gd"): load("res://main/starter_base.gd").build(Sim.base)
	for e in SYSTEMS:
		if sys.has(e[0]) and sys[e[0]].has_method("start"): sys[e[0]].start(is_new)
	if not is_new: Events.game_loading.emit(Game.pending_load); Game.pending_load = {}
	if DisplayServer.get_name() != "headless":                # still behind the cover: what would make the first use of a key stumble
		AssemblyView.warm()
		for id in Sets.NAMES: Sets.plan(id)
	Game.state = Game.State.PLAYING; Sim.running = true
	Events.game_started.emit(is_new)

## Leaving: nothing may look for the models of this scene any more (sound does, twice a second, until the next game resets the simulation).
func _exit_tree() -> void:
	Sim.running = false
	for s: Structure in Sim.structures.values(): s.body = null
	if Game.world == self: Game.world = null; Game.player = null; Game.ui = null; Game.env = null
