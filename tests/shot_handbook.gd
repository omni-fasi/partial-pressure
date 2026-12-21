extends Node
## Pictures of the handbook window on a few long articles. PPSHOT=id,id renders only those.
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/handbook-shots/"
const Menus := preload("res://tests/shot_menus.gd")
const Kit := preload("res://main/menu_kit.gd")
const PAGES := ["ch_first_day", "fd_first_room", "trimix", "power_budget", "bends", "dev_electrolyzer", "logic_chip_language", "logic_examples", "dev_wall_monitor", "hull_ratings", "em_not_working", "sea_hunters"]
var T

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var only := OS.get_environment("PPSHOT").split(",", false)
	Settings.path = "user://test_settings.cfg"; Settings.put("video/mode", "windowed"); Settings.apply()
	var bg := ColorRect.new(); bg.color = Color("0b1f26"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); var under := CanvasLayer.new(); under.layer = -5; under.add_child(bg); add_child(under)
	var host := Kit.Host.new(); add_child(host)
	Menus.stage(); Game.state = Game.State.PLAYING; Game.difficulty = "standard"
	var p := Menus.diver(self, Sim.base.to_world(Vector3(2.0, 0.1, 2.0))); Game.ui = host; p.set_process(false)
	for id: String in PAGES:
		if not only.is_empty() and not id in only: continue
		host.close_all(); await get_tree().process_frame
		host.open("handbook", {"article": id}); await T.shot(OUT + id + ".png", 14)
	host.close_all(); Game.ui = null; Game.player = null; Game.state = Game.State.MENU
	DirAccess.remove_absolute("user://test_settings.cfg")
