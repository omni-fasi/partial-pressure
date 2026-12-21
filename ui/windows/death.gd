extends UIWindow
## What killed you, what would have prevented it, and the warnings you were given on the way there.
const Kit := preload("res://main/menu_kit.gd")
const Recorder := preload("res://main/recorder.gd")
const Saves := preload("res://ui/windows/saves.gd")
var _cause := ""
var _rise := false

func _init() -> void:
	super(); window_title = ""; min_size = Vector2(880, 520); pauses = true; esc_closes = false; show_strip = false

func open(args: Dictionary) -> void:
	header.visible = false
	var p := Game.player; var body: Physiology = p.get("physio") as Physiology if p else null
	_cause = str(args.get("cause", ""))
	if _cause == "" and body: _cause = body.cause
	if _cause == "" and p: _cause = str(p.get("death_cause"))
	var why := explain(_cause, p)
	content.add_theme_constant_override("separation", 14)
	content.add_child(UITheme.label("You died", "head", 22, UITheme.BAD))
	content.add_child(UITheme.text(why[0], 34, UITheme.TEXT, "head"))
	content.add_child(UITheme.text(why[1], 18, UITheme.DIM))
	var log_: Array = Recorder.it.log if Recorder.it else []
	var told := log_.filter(func(e: Array) -> bool: return Sim.time - float(e[0]) < 900.0)
	content.add_child(Kit.section("What you were told"))
	var v := UITheme.vbox(6); Kit.grow(v, true, true); content.add_child(v)
	for e: Array in told.slice(-5):
		var h := UITheme.hbox(14); v.add_child(h); var s := maxf(0.0, Sim.time - float(e[0]))
		h.add_child(Kit.cell("%s before" % Fmt.time(s), 150, "mono", 16, UITheme.DIM)); h.add_child(Kit.Lamp.new(UITheme.level_color(int(e[2]), UITheme.OK), 14.0)); h.add_child(UITheme.text(e[1], 17))
	if told.is_empty(): v.add_child(UITheme.text("Nothing. It was quick.", 17, UITheme.DIM))
	var rec: Node = Recorder.it
	var deepest := maxi(rec.deepest if rec else 0, int(-p.global_position.y) if p and p.is_inside_tree() else 0)
	content.add_child(UITheme.label("Day %d.  Deepest %d m.  %s" % [Game.day(), deepest, "First time." if not rec or rec.deaths <= 1 else "Death number %d." % rec.deaths], "body", 16, UITheme.DIM))
	if Game.difficulty == "hard" and not Game.creative: content.add_child(UITheme.text("What you carried is in a crate where you fell.", 16, UITheme.WARN))
	var b := UITheme.hbox(10); content.add_child(b)
	b.add_child(UITheme.button("Main menu", Game.to_menu)); b.add_child(UITheme.gap())
	var saves := Saves.sorted()
	if saves.size() > 0:
		var slot: String = saves[0].slot
		b.add_child(UITheme.button("Load the last save", func() -> void: Kit.veil("Going back down", func() -> void: Game.start_load(slot))))
	var go := UITheme.button("Wake up at the base", rise, "primary"); go.custom_minimum_size.y = 46; b.add_child(go)
	go.grab_focus.call_deferred()

func rise() -> void:
	_rise = true
	if Game.player and Game.player.has_method("respawn"): Game.player.respawn()
	close()
func close() -> void:                          ## nothing but a decision closes this
	if _rise or Game.player == null or not is_instance_valid(Game.player) or Game.player.get("dead") != true: super.close()

## The headline for a cause nobody wrote advice for. Physiology.cause is the noun phrase after "Killed by" ("a fall", "carbon dioxide");
## a cause that is a sentence of its own ("Bitten by a grey courser") is kept as it is.
static func killed_by(cause: String) -> String:
	var c := cause.strip_edges().trim_suffix(".")
	if c == "": return "You died."
	if c.to_lower().begins_with("killed by "): c = c.substr(10)
	elif c.to_lower().contains(" by "): return c.left(1).to_upper() + c.substr(1) + "."
	var first := c.get_slice(" ", 0)
	if first != first.to_upper(): c = c.left(1).to_lower() + c.substr(1)          # "Jelly sting" reads on, "CO2" keeps its capitals
	return "Killed by %s." % c

## [what happened, what would have prevented it]. `cause` is the text of Physiology.cause or of Player.hurt; Physiology.cause_id decides first.
static func explain(cause: String, p: Node) -> Array:
	var body: Physiology = p.get("physio") as Physiology if p else null
	var m: Medium = p.get("medium") as Medium if p else null
	var id_: String = body.cause_id if body else ""
	if id_ == "":
		for k: String in Physiology.CAUSES:
			if Physiology.CAUSES[k] == cause: id_ = k
	var dry := m != null and m.comp != null and not m.wet; var where := m.comp.name if dry else "the water"
	match id_:
		"hypoxia":
			if dry: return [("%s had %.1f kPa of oxygen left. A body needs 16." % [where, m.partial(Defs.Gas.O2)]) if m.partial(Defs.Gas.O2) < 15.0 else "You went too long without oxygen.", "Oxygen falls slowly and the gauge shows how fast. An electrolyser with its O2 pipe open to the room would have covered it."]
			return ["You ran out of gas %d m down." % int(maxf(1.0, -m.pos.y) if m else 1.0), "Turn back at half a bottle, not at the warning. An ampoule buys two more minutes."]
		"co2":
			if dry: return [("CO2 in %s reached %.1f kPa." % [where, m.partial(Defs.Gas.CO2)]) if m.partial(Defs.Gas.CO2) > 2.0 else "You breathed your own CO2 for too long.", "A lime scrubber with a fresh cartridge. CO2 gets you long before the oxygen runs out."]
			return ["The soda lime was spent and you breathed your own CO2.", "Pack a fresh cartridge before every dive on the rebreather, and come off the loop when it says so."]
		"cns": return ["The oxygen was too rich for the pressure, and you convulsed.", "Oxygen above 140 kPa ends in a seizure. Deeper means a thinner mix: less oxygen, more helium."]
		"lung": return ["Rich oxygen burned your lungs out over hours.", "Keep the rooms you live in under 50 kPa of oxygen. The regulator does that for you."]
		"bends": return ["You came up faster than the gas could leave your blood.", "Stay below the ceiling on the gauge until it clears. At the first itch, go back down."]
		"cold": return ["The water took your heat faster than you made it.", "Shorter dives, a thicker suit, or a heater to come home to. Helium takes heat four times as fast as air."]
		"heat": return ["The room was hotter than a body can shed.", "Machines give off every watt they use as heat. A heat pump, or fewer machines in one room."]
		"hunger": return ["You starved with an ocean full of food outside.", "Fish and an algae tank are enough. Eat before the gauge is empty."]
		"thirst": return ["You died of thirst, surrounded by water.", "A desalinator and a tap. Salt water does not count."]
		"crush": return ["The hard suit went deeper than it was built for.", "The suit creaks and the gauge turns amber well before its limit. That is when to stop."]
		"hpns": return ["Pure helium at that pressure shook your nerves apart.", "Five to ten percent nitrogen in the mix calms the tremor."]
	var low := cause.to_lower()
	if "explosion" in low: return ["Hydrogen and oxygen found a spark.", "Pipe the electrolyser's hydrogen to a tank or overboard. Never let it into a room."]
	if "hull" in low: return ["The hull gave way next to you.", "It creaks before it goes. Weld it, use a stronger plate, or let the room's pressure carry the load."]
	if "burn" in low: return ["The room was hot enough to cook in.", "Look at the temperature before you open the door. Vent it first."]
	if "fall" in low: return ["You fell. Of all things.", "There are ladders. There is also water."]
	if "electr" in low or "shock" in low: return ["The current went through you.", "Switch the circuit off at the breaker before you stand in the water with it."]
	if "reactor" in low or "radiation" in low: return ["The reactor got the better of you.", "Rods in, coolant running, and nobody in the room while it is hot."]
	if low == "": return ["You died, and nobody wrote down how.", "The warnings below may help."]
	return [killed_by(cause), "It heard you or saw your lamp. Go dark, go quiet, or carry something that makes it think again."]
