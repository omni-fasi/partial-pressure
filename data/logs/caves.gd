extends RefCounted
## Written things in the caves (world/caves). Same format as logs.gd: id -> {title, author, date, site, text}; `site` is a cave id.
## The Sink team dived the blue hole in 1975 (their stage bottles are a poi, cache_note). Haldane's survey office went through the
## Fissure in 1972 and the power house crew into the lava tubes in 1973, before the town was built round the vent.
static func data() -> Dictionary:
	return {
		"sink_slate": {"title": "Wrist slate", "author": "B. Halloran, Sink team", "date": "June 1975", "site": "sink",
			"text": "Dive 9. Line laid to the deep room, 88 m. Rebreather left there, sorb spent. The dome at 52 m holds gas: do not breathe it. Pete did and went grey. The upper bell at 40 m is good air, we topped it up from a bottle. Scooter flat at the rim. Fifty minutes of stops, gas for thirty. The scooter drawings are in the case on my belt. Our own build. Someone should have them."},
		"sink_tag": {"title": "Tag on the case", "author": "Sink team", "date": "June 1975", "site": "sink",
			"text": "Rebreather, ours. Drawings in the lid. Built for this hole: one fill of gas lasts the whole dive. The sorb in it is spent. Do not dive it as it is."},
		"tubes_survey": {"title": "Survey sheet, tube 2", "author": "Haldane power house survey", "date": "October 1973", "site": "tubes",
			"text": "Tube 2 entered from the vent field side at 230 m. Water 31 degrees at the second bend. The high chamber holds vent gas: carbon dioxide and hydrogen, no oxygen at all. Bakker lifted his visor in it and went down in two breaths. We got him out. The heated suit drawings are in the case in the warm room off the side branch. Vent crews wear them in the cold outside. In here you cook."},
		"fissure_mark": {"title": "Paint on the wall", "author": "Haldane survey office", "date": "August 1972", "site": "fissure",
			"text": "HALDANE SURVEY 1972. LINE 3. CACHE AT SECOND CHAMBER. CURRENT UP THE CRACK."},
		"fissure_cache": {"title": "Survey card, second chamber", "author": "Haldane survey office", "date": "August 1972", "site": "fissure",
			"text": "Second chamber. Spare gas and the hard suit drawings left here, in the case on the ledge. The current runs up the crack from the trench side: easy going down, hard coming back. The squeeze below the first chamber is the worst of it. Go through flat, one bottle off. The crack goes on to the wall face at 640 m. Nobody has followed it."},
	}
