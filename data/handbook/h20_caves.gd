extends RefCounted
## Caves: how to dive them, what the air in them is, where they are.
static func data() -> Dictionary:
	var o := {}
	o["cave_diving"] = {"title": "Diving in caves", "cat": "Deep", "order": 250, "links": ["cave_air", "cave_places", "gear_reel", "narcosis"], "body": """Under rock there is no way straight up. Everything you do in a cave has to be undone on the way out.

[b]Thirds.[/b] A third of your gas to go in, a third to come out, a third for what goes wrong. Turn round on the gauge, not on how you feel.
[b]Line.[/b] Old guide lines are fixed in the Sink and the Fissure. Follow them, but do not trust them blind: lay your own reel from outside.
[b]Silt.[/b] The floors are soft. Fin close to them and the water turns to milk for minutes. Keep high, kick small.
[b]Restrictions.[/b] Some passages are barely wide enough for a diver. Go through slowly. A hard suit does not fit everywhere.
[b]Light.[/b] Past the first bend there is no daylight. Your lamp is all you have. Carry a second light.
[b]Current.[/b] Water moves through some caves. Easy going one way is hard going back.

Deep caves add narcosis to the dark. Breathe the right gas for the depth."""}
	o["cave_air"] = {"title": "Air pockets in caves", "cat": "Deep", "order": 251, "links": ["cave_diving", "co2_first", "hydrogen", "partial_pressure"], "body": """Gas collects under domed roofs. A pocket can save your life or end it.

What is in a pocket is whatever leaked in and stayed. Nothing refreshes it.
[ul]
Stale air: divers breathed it and nobody came back to vent it. Low oxygen, a lot of carbon dioxide. A few breaths give a headache, a few minutes put you down.
Vent gas: in volcanic rock it comes up through the floor. Carbon dioxide and hydrogen with no oxygen at all. One or two breaths and you are unconscious.
Good air: a pocket someone topped up from a bottle. Safe to breathe for a while, and it goes stale as you use it.
[/ul]

Measure before you lift the visor. The scanner and the gas readout tell you what the pocket holds. Read the oxygen and the carbon dioxide, not the pressure."""}
	o["cave_places"] = {"title": "The caves", "cat": "Deep", "order": 252, "links": ["cave_diving", "cave_air", "gear_pinger"], "body": """Three cave systems are known on this coast.

[b]The Sink.[/b] A blue hole on the shelf at about 35 m, inside a ring of pale sand. The shaft drops to about 90 m. Limestone galleries with flowstone and calcite spar. A dome with stale gas, a small bell of good air higher up. The Sink team left a line in it, and more.
[b]The lava tubes.[/b] Old lava channels under the vent field, 200 to 260 m. Warm water, bacterial mats, glowing seeps in the floor. Rare earth ore in the walls. A chamber of vent gas that kills.
[b]The Fissure.[/b] A crack in the wall from about 440 m down to 640 m. Narrow and tall, with a current running up it and one hard squeeze. The old survey left a cache in it.

A sonar ping hears cave mouths out to 80 m and marks them on the map."""}
	return o
