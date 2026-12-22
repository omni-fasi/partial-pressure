extends Node
## The end of the story, played in the real game from a saved state: a diver in KESTREL's radio room with the shore cable
## closed. Load it, let the station clean its air, then knock on the pot (or call the shore) and watch the ending come up.
var T
const KES := preload("res://world/sites/kestrel.gd")

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func run() -> void:
	var saved := await _make_save()
	if saved.is_empty(): return
	await _play(saved, "open")
	await _play(saved, "radio")
	Game.pending_load = {}

## A new game, the lessons skipped, the trail followed: logs read, breaker closed, and the diver standing in the radio room.
func _make_save() -> Dictionary:
	Game.seed_ = 1337; Game.creative = false; Game.difficulty = "standard"; Game.flags = {"skip_tutorial": true}; Game.pending_load = {}
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(30)
	var st: Node = Game.sys("story"); var sites: Node = Game.sys("sites"); var p: Node3D = Game.player
	T.check(st != null and sites != null and p != null, "story, sites and player in the game")
	if st == null or sites == null or p == null: g.queue_free(); return {}
	var kes: Node = sites.site("kestrel"); var jun: Node = sites.site("junction")
	T.check(st.tutorial_skipped and st.chapter >= 2 and not st.current.is_empty(), "lessons skipped, the story opens on chapter %d (%s)" % [st.chapter, st.current.get("id")])
	sites.read("wren_letter"); sites.read("post_tape")
	jun.breaker.interact(p, "interact")
	T.check(jun.closed, "the breaker at the junction closes")
	var floor_at: Vector3 = kes.structure.to_world(Structure.cell_center(KES.RADIO[1]) + Vector3(-0.3, -Defs.CELL * 0.5 + 0.3, 0.2))
	p.teleport(floor_at)
	(p.get("physio") as Physiology).saturate(Defs.ATM)                 # came in by boat, at one atmosphere all the way
	(p.get("suit") as Suit).helmet = false
	await _frames(40)
	var m: Medium = p.get("medium")
	T.check(m != null and m.comp == kes.radio(), "the diver stands in KESTREL's radio room")
	T.check(st.done.has("logs") and st.done.has("junction"), "logs and junction ticked off")
	await _frames(40)
	T.check(st.done.has("reach") and st.chapter == 5 and st.current.get("id") == "restore", "the diver is at KESTREL: the story follows, whatever was left on the way (%s)" % st.current.get("id"))
	var data := {"version": Game.VERSION, "seed": Game.seed_, "difficulty": Game.difficulty, "creative": false, "flags": Game.flags.duplicate(true), "sim": Sim.to_data(), "meta": {"day": Game.day(), "when": "", "depth": int(-p.global_position.y)}}
	Events.game_saving.emit(data)
	T.check(data.has("story") and data.has("sites") and data.has("player"), "the state is saved")
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return data

func _play(saved: Dictionary, how: String) -> void:
	Game.pending_load = saved.duplicate(true); Game.seed_ = saved.seed; Game.flags = (saved.flags as Dictionary).duplicate(true)
	var g: Node = load("res://main/game.tscn").instantiate(); add_child(g)
	await _frames(30)
	var st: Node = Game.sys("story"); var sites: Node = Game.sys("sites"); var p: Node3D = Game.player
	var kes: Node = sites.site("kestrel")
	var m: Medium = p.get("medium")
	T.check(m != null and m.comp == kes.radio(), "%s: loaded back into the radio room" % how)
	T.check(sites.site("junction").closed and st.tutorial_skipped, "%s: the closed breaker and the story came back" % how)
	T.check(st.current.get("id") in ["reach", "restore"], "%s: the station is the objective (%s)" % [how, st.current.get("id")])
	# shore power runs the scrubber and the oxygen feed; the diver waits it out on a bunk's worth of time
	await Game.skip_time(720.0)
	await _frames(30)
	T.check(kes.powered() and kes.air_good(), "%s: power on and the hall air good (O2 %.1f, CO2 %.2f kPa)" % [how, kes.hall().partial(Defs.Gas.O2), kes.hall().partial(Defs.Gas.CO2)])
	T.check(st.current.get("id") == "choose", "%s: the last step is the choice (%s)" % [how, st.current.get("id")])
	T.check(str(kes._slate[0].text).contains("KNOCK"), "%s: the slate asks for three knocks" % how)
	var body: Physiology = p.get("physio")
	T.check(not p.get("dead") and body.health > 80.0, "%s: the diver is well (%.0f)" % [how, body.health])
	var knock: Node; var hand: Node
	for c in kes.get_children():
		if c is KES.Knock and c.title == "Pot window": knock = c
		elif c is KES.Handset: hand = c
	T.check(knock != null and hand != null, "%s: the pot window and the handset are there" % how)
	if knock == null or hand == null: g.queue_free(); return
	var hi: Dictionary = hand.interact_info(p)
	T.check(hi.actions.size() == 1 and str(hi.actions[0].text) == "Call the surface", "%s: the handset is ready: %s" % [how, str(hi.lines)])
	var ki: Dictionary = knock.interact_info(p)
	T.check(ki.actions.size() == 1 and str(ki.actions[0].text).begins_with("Knock"), "%s: the pot window takes a knock" % how)
	if how == "open": knock.interact(p, "interact")
	else: hand.interact(p, "interact")
	await get_tree().create_timer(7.0, true).timeout
	T.check(st.ending == how, "%s: the story ends that way (%s)" % [how, st.ending])
	T.check(st._card != null and st._card.visible and st._card_title.text == ("Three knocks" if how == "open" else "Ring the surface"), "%s: the last page is on its card" % how)
	T.check(not get_tree().paused and Game.state == Game.State.PLAYING, "%s: and the game goes on under it" % how)
	T.check(not st.current.is_empty() and st.current.get("id") != "choose", "%s: there is still something to do (%s)" % [how, st.current.get("id")])
	if how == "open":
		T.check(kes.opened and (kes.structure.panels[kes.pot_door()] as Panel3).open, "open: the pot door stands open")
	else:
		T.check(kes.rang and not kes.opened, "radio: the shore is called, the pot still shut")
	st._card.visible = false
	# the other way still works afterwards, without a second last page
	if how == "open": hand.interact(p, "interact")
	else: knock.interact(p, "interact")
	await get_tree().create_timer(3.0, true).timeout
	T.check(kes.rang and kes.opened and st.ending == how and not st._card.visible, "%s: the other ending afterwards only adds a line" % how)
	Game.pending_load = {}
	g.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
