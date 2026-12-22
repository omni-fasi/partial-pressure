extends RefCounted
## One overview of the furnishings and a short data sheet for each, made from data/devices/decor.gd so they cannot drift apart.
const Devices := preload("res://data/devices/decor.gd")
const NOTES := {
	"clock": "The hands keep the time of day. Point at it and press {key:interact} to have it read out with the day.",
	"radio": "Press {key:interact} to switch it on or off. It needs no cable.",
	"lamp": "Run a power cable to it. Press {key:interact} to switch it on or off.",
	"bell": "Press {key:interact} to ring it.",
	"darts": "Press {key:interact} to throw. The board keeps the best throw.",
	"kettle": "Press {key:interact} to put it on. It boils in under half a minute and says so.",
	"trophy": "It starts with one cup. Every blueprint you learn adds a keepsake, up to six.",
	"tank": "The fish look after themselves.",
}

static func data() -> Dictionary:
	var o := {}
	var list := ""
	var n := 0
	var devices: Dictionary = Devices.data()
	for id: String in devices:
		var d: Dictionary = devices[id]
		n += 1
		var where := "Hangs on a wall." if d.mount == "wall" else "Stands on a floor."
		var note: String = NOTES.get(d.get("does", ""), "")
		o["dev_" + id] = {"title": d.name, "cat": "Building", "order": 900 + n, "links": ["decor_overview"], "device": id,
			"body": "%s\n\n%s Goes inside a sealed, dry room. Taking it apart returns everything it cost.%s" % [d.desc, where, "" if note == "" else "\n\n" + note]}
		list += "[url=dev_%s]%s[/url]\n" % [id, d.name]
	o["decor_overview"] = {"title": "Furnishings", "cat": "Building", "order": 899, "links": ["dev_decor_mess_table"],
		"body": "Things that turn a steel box into somewhere to come home to.\n\nThey are cheap, need no upkeep and change nothing about air or power. Pick them in the build menu, turn them with {key:rotate}, and take them apart whenever you like.\n\n" + list.strip_edges()}
	return o
