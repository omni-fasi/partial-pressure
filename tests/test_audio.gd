extends Node
## Audio: every contract id exists as a stream, loops loop, buses and low-pass exist, the voice cap holds, hooks fire, beds cross-fade.
var T
const IDS := [
	"ui_click", "ui_open", "ui_close", "ui_error", "ui_good",
	"breath_in", "breath_out", "breath_fast", "heartbeat", "swim", "splash", "step_metal", "step_sand", "hurt", "gasp", "helmet_on", "helmet_off",
	"cutter_loop", "weld_loop", "scan", "build", "remove", "pickup", "craft_done", "flare", "spear",
	"door", "hatch", "creak_1", "creak_2", "creak_3", "creak_big", "breach", "rupture", "water_rush", "drip", "valve", "relay",
	"hum_power", "hum_pump", "hum_fan", "hum_turbine", "hum_reactor", "electrolysis", "smelter_loop", "bubbles", "thruster",
	"ambience_shallow", "ambience_deep", "ambience_trench", "ambience_room", "ambience_works",
	"alarm_caution", "alarm_danger", "sonar_ping", "radio_open",
	"whale", "far_boom", "creature_click", "creature_roar", "explosion", "quake", "storm", "knock", "ui_hover"]

## Every literal id any script plays or loops must be a stream (a typo would be silent in the game).
func _used_ids(dir: String, out: Dictionary) -> void:
	var re := RegEx.new(); re.compile("Sfx\\.(?:play|attach_loop)\\(\\s*\"([a-z0-9_]+)\"")
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not f.begins_with("test_"):
			for m in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))): out[m.get_string(1)] = dir.path_join(f)
	for sub in DirAccess.get_directories_at(dir):
		if sub != ".godot" and sub != "tests" and not sub.begins_with("."): _used_ids(dir.path_join(sub), out)

## Marigold's recordings are named after her exact words: a line rewritten in the game without a new recording would go silent.
func _voices() -> void:
	var src := ""
	for f: String in ["main/story.gd", "world/pois/pois.gd", "world/encounters/encounters.gd", "vehicles/sub_body.gd"]: src += FileAccess.get_file_as_string("res://" + f)
	var re := RegEx.new(); re.compile("_(?:say|moment)\\(\"([a-z_]+)\", \"([^\"]+)\"(?! %)"); var n := 0
	for m in re.search_all(src): n += 1; T.check(ResourceLoader.exists(Sfx.voice_path("Marigold", m.get_string(2))), "recorded: %s" % m.get_string(1))
	T.check(n > 15, "found her lines (%d)" % n)
	T.check(ResourceLoader.exists(Sfx.voice_path("Marigold", "Marigold to lander. You are down and level, seabed at 24 metres, pool open. Your air monitor is on the wall by the locker. Read it before anything else.")), "recorded: hello")

## A sound that is attached goes on until it is freed, so its file must loop.
func _attached(dir: String, out: Dictionary) -> void:
	var re := RegEx.new(); re.compile("attach_loop\\(\"([a-z0-9_]+)\"")
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))): out[m.get_string(1)] = true
	for sub in DirAccess.get_directories_at(dir):
		if sub not in ["tests", "build_out"] and not sub.begins_with("."): _attached(dir.path_join(sub), out)
func _loops() -> void:
	var ids := {}; _attached("res://", ids)
	for e: Array in Sfx.MACHINE_LOOPS.values(): ids[e[0]] = true
	T.check(ids.size() > 12, "found the loops (%d)" % ids.size())
	for id: String in ids: T.check(id in Sfx.LOOP_IDS, "%s loops" % id)

func run() -> void:
	_voices(); _loops()
	var used := {}; _used_ids("res://", used)
	T.check(used.size() > 25, "found the sounds the code uses (%d)" % used.size())
	for id: String in used:
		if id.ends_with("_"):                                    # the code adds the rest: "fit_" + part type
			if id == "fit_": for t: String in ["motor", "gearbox", "propeller", "pump", "rotor", "cells", "board", "gauges"]: T.check(Sfx.stream(id + t) != null, "%s%s exists" % [id, t])
		elif id != "no_such_sound": T.check(Sfx.stream(id) != null, "used by %s: %s exists" % [used[id], id])
	for id: String in IDS:
		var s := Sfx.stream(id)
		T.check(s != null, "stream exists: " + id)
		if s is AudioStreamOggVorbis:
			T.check((s as AudioStreamOggVorbis).loop == (id in Sfx.LOOP_IDS), "loop flag: " + id)
			T.check(s.get_length() > 0.05 and s.get_length() < 30.0, "length sane: " + id)
	T.check(Sfx.variants("step_metal") >= 4 and Sfx.variants("step_sand") >= 4 and Sfx.variants("swim") >= 3, "footstep and swim variants")
	T.check(Sfx.variants("creak_1") >= 2, "creak variants")
	T.check(Sfx.stream("no_such_sound") == null, "unknown id is null")
	Sfx.play("no_such_sound", Vector3.ONE)   # must be silent, not an error

	for b in ["Master", "World", "Machines", "UI", "Ambience", "Voice"]:
		T.check(AudioServer.get_bus_index(b) >= 0, "bus " + b)
	T.check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("World")) >= 1, "World has a low-pass")
	T.check(AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Machines")) >= 1, "Machines has a low-pass")
	T.check(Sfx.bus_of("ui_click") == "UI" and Sfx.bus_of("hum_fan") == "Machines" and Sfx.bus_of("ambience_deep") == "Ambience"
		and Sfx.bus_of("heartbeat") == "Voice" and Sfx.bus_of("creak_1") == "World", "bus routing")

	Sfx.set_volume("World", 0.5); T.near(Sfx.get_volume("World"), 0.5, 0.01, "volume round trip")
	Sfx.set_volume("World", 0.0); T.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("World")), "volume 0 mutes")
	Sfx.set_volume("World", 1.0); T.near(Sfx.get_volume("World"), 1.0, 0.01, "volume back to full")

	T.check(Sfx.cutoff_for(false, false) > 15000.0, "dry and bare: open")
	T.check(Sfx.cutoff_for(true, false) < Sfx.cutoff_for(false, true) and Sfx.cutoff_for(true, true) < Sfx.cutoff_for(true, false), "water and helmet close the filter")

	# muffling between sea and a room
	var sea := Medium.new(); var room := Medium.new(); room.comp = Compartment.new(); room.wet = false
	T.near(Sfx.muffle_between(sea, sea), 0.0, 0.001, "sea to sea is clear")
	T.near(Sfx.muffle_between(sea, room), 1.0, 0.001, "sea to room is muffled")
	T.near(Sfx.muffle_between(room, room), 0.0, 0.001, "same room is clear")

	# ambience cross-fades by depth and place
	var shallow: Dictionary = Sfx.bed_weights(8.0, false); var deep: Dictionary = Sfx.bed_weights(220.0, false); var trench: Dictionary = Sfx.bed_weights(750.0, false)
	T.check(shallow.shallow > 0.9 and shallow.deep < 0.1, "shallow bed at 8 m")
	T.check(deep.deep > 0.9 and deep.shallow < 0.05 and deep.trench < 0.1, "deep bed at 220 m")
	T.check(trench.trench > 0.9 and trench.deep < 0.05, "trench bed at 750 m")
	var inside: Dictionary = Sfx.bed_weights(40.0, true)
	T.check(inside.room == 1.0 and inside.shallow < Sfx.bed_weights(40.0, false).shallow * 0.5, "room bed replaces the sea inside a hull")
	var hull := Structure.new(); T.check(Sfx.works_level(hull) == 0.0, "a hull with no machines has no machine rumble")
	var level := 0.0
	for id: String in ["scrubber_lime", "gas_pump", "smelter"]:
		var m := Device.new(); m.def_id = id; m.def = Registry.devices[id]; m.on = true; m.active = true; hull.devices[hull.devices.size() + 1] = m
		var now := Sfx.works_level(hull); T.check(now > level and now < 1.0, "%s adds to the rumble (%.2f)" % [id, now]); level = now
	for m: Device in hull.devices.values(): m.active = false
	T.check(Sfx.works_level(hull) == 0.0, "the rumble dies when the machines stop")
	T.check(Sfx.bed_weights(10.0, false, "", 1.0).storm > 0.8 and Sfx.bed_weights(600.0, false, "", 1.0).storm < 0.01, "storm only near the surface")

	# voices: never more than the cap, however many sounds are requested
	for i in 80: Sfx.play(Sfx.CREAKS[i % 3], Vector3(i, -10, 0), 0.0)
	for i in 20: Sfx.play("ui_click")
	await get_tree().process_frame
	T.check(Sfx.voices() <= Sfx.MAX_VOICES, "voice cap (%d)" % Sfx.voices())
	T.check(Sfx.voices() > 10, "many voices really playing (%d)" % Sfx.voices())

	# attached loops: follow the node, fade, and are freed with it
	var host := Node3D.new(); add_child(host)
	var l := Sfx.attach_loop("hum_fan", host, -6.0)
	T.check(l != null and l.get_parent() == host and l.playing, "attach_loop plays under the node")
	T.check(l.stream is AudioStreamOggVorbis and (l.stream as AudioStreamOggVorbis).loop, "attached stream loops")
	l.volume_db = -20.0; l.pitch_scale = 1.2   # callers drive these directly
	await get_tree().create_timer(0.4).timeout
	T.near((l as Object).get("max_db"), 6.0, 0.1, "loop fade-in finished")
	var before := Sfx.voices()
	host.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	T.check(not is_instance_valid(l), "loop freed with its node")
	T.check(Sfx.voices() <= before, "loop leaves a short fade-out, not a leak")
	T.check(Sfx.attach_loop("no_such_sound", Node3D.new()) == null, "missing loop id gives null")

	# hooks
	await get_tree().create_timer(0.5).timeout     # let the earlier flood end
	Sfx._cool.clear()
	var v0 := Sfx.voices()
	Events.alarm.emit("co2", "CO2 high", 2); await get_tree().process_frame
	T.check(Sfx.voices() > v0, "alarm event plays")
	var v1 := Sfx.voices()
	Events.alarm.emit("co2", "CO2 high", 2); Events.alarm.emit("o2", "O2 low", 2); await get_tree().process_frame
	T.check(Sfx.voices() == v1, "alarm cooldown holds")
	Events.alarm.emit("co2", "", 0); Events.alarm.emit("o2", "", 0)
	T.check(Sfx._alarms.is_empty(), "cleared alarm stops repeating")
	var st := Structure.new()
	var v2 := Sfx.voices()
	Events.panel_creak.emit(st, Vector4i(0, 0, 0, 1), 0.8); await get_tree().process_frame
	T.check(Sfx.voices() > v2, "creak event plays")
	var v3 := Sfx.voices()
	Events.panel_creak.emit(st, Vector4i(1, 0, 0, 1), 0.8); await get_tree().process_frame
	T.check(Sfx.voices() == v3, "creak cooldown holds")
	Events.panel_breached.emit(st, Vector4i(0, 0, 0, 2)); Events.panel_ruptured.emit(st, Vector4i(0, 0, 0, 2))
	Events.explosion.emit(Vector3(0, -20, 5), 40.0); Events.crafted.emit("rope", 1); Events.radio.emit("Kestrel", "...")
	await get_tree().process_frame
	T.check(Sfx.voices() <= Sfx.MAX_VOICES, "hooks stay inside the cap")
	T.check(Sfx.volumes().has("Voice"), "volumes() lists the buses")
	await get_tree().create_timer(0.3).timeout
