extends RefCounted
## Progression: blueprints, where they are found, the research bench and the journal.
static func data() -> Dictionary:
	var o := {}
	o["prog_blueprints"] = {"title": "Blueprints and the journal", "cat": "Machines", "order": 140, "links": ["dev_research_bench", "making_things", "gear_way_home"], "body": """Some things cannot be made until you have the plans. They stay on the lists, greyed, with a lock and a line on where such plans turn up.

[b]Where plans are found[/b]
[ul]
Wrecks, caches and old works on the seabed. Each one says what it holds when you get there.
The Sink, the lava tubes, the Fissure and Haldane hold the big ones: the scooter, the rebreather, the heated and hard suits, the reactor, composite.
Damaged data tapes. Pick them up wherever you find them and read them at a [url=dev_research_bench]research bench[/url].
[/ul]

A plan once found is yours for good, and is kept in your saves.

[b]The journal[/b]
{key:journal} opens it. Five pages:
[ul]
[b]Goals[/b]: the chapter, what is asked of you now, and leads worth following.
[b]Places[/b]: what you have found and what you have only heard of, with depth, distance and bearing.
[b]Blueprints[/b]: what you know and where each came from; what you do not, with a line on where to look.
[b]Logs[/b]: everything you have read, filed by the place it came from.
[b]Life and minerals[/b]: what the scanner has named.
[/ul]

Places heard of on the radio, in a log or on the sonar show on the map as a question mark in a ring. The ring is how sure anyone is."""}
	o["dev_research_bench"] = {"title": "Research bench", "cat": "Machines", "order": 141, "device": "research_bench", "links": ["prog_blueprints", "making_things", "dev_fabricator"], "body": """Reads damaged data tapes into blueprints. 300 W while reading, 12 W waiting. Indoors.

Load tapes with the second use key, or from its window. The rack holds six. It reads one tape at a time, three minutes each at full power, and starts the next by itself.

[b]What a tape gives[/b]
Tapes hold the plainer plans first: a twin set, a cargo rack, a battery bank. Then the plasma cutter, the amine scrubber and the seabed miner, then the rest. When the plans run out, a tape gives a scrap of an old Haldane record instead, and after that nothing. The window says how much is still on tapes. Once it reads zero the bench keeps your tapes and tells you so.

[b]Power and heat[/b]
On low power it reads slower. Most of what it draws ends up as heat in the room.

Taking the bench apart mid-tape gives the tape back. Empty the rack first.

See [url=prog_blueprints]Blueprints and the journal[/url]."""}
	return o
